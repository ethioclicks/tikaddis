import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'session_token.dart';
import 'session_credentials.dart';

class ApiService {
  /// Hosted backend by default. For a local test build, pass another address:
  /// `flutter run --dart-define=API_URL=https://xxxx.trycloudflare.com`
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://tikaddis-app-w6zbh.ondigitalocean.app',
  );
  late final Dio _dio;
  final Future<void> Function()? onSessionExpired;
  final void Function(Map<String, dynamic>)? onSessionRenewed;
  final SessionCredentials credentials;
  Future<bool>? _renewing;
  Future<void> _storage = Future.value();
  int _sessionVersion = 0;

  ApiService({
    this.onSessionExpired,
    this.onSessionRenewed,
    this.credentials = const SessionCredentials(),
  }) {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        headers: {'Content-Type': 'application/json'},
        connectTimeout: const Duration(seconds: 15),
        // Fail slow responses so screens can show an error with Retry.
        receiveTimeout: const Duration(seconds: 30),
      ),
    );
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final prefs = await SharedPreferences.getInstance();
          var token = prefs.getString('token');
          if (!options.path.startsWith('/public/') &&
              token != null &&
              isSessionTokenExpired(token) &&
              options.extra['sessionInternal'] != true) {
            final renewed = await renewSession();
            token = prefs.getString('token');
            if (!renewed || token == null || isSessionTokenExpired(token)) {
              handler.reject(
                DioException(
                  requestOptions: options,
                  type: DioExceptionType.cancel,
                  error:
                      'Could not renew your session. Reconnect or verify your account.',
                ),
              );
              return;
            }
          }
          if (token != null &&
              token.isNotEmpty &&
              !options.path.startsWith('/public/')) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (error, handler) async {
          // Failed requests never clear login state or redirect the user.
          final sent = error.requestOptions.headers['Authorization'];
          if (error.response?.statusCode == 401 &&
              error.requestOptions.extra['sessionInternal'] != true &&
              sent is String &&
              sent.startsWith('Bearer ')) {
            final prefs = await SharedPreferences.getInstance();
            if (sent == 'Bearer ${prefs.getString('token')}') {
              // Renew credentials for the next attempt. Do not automatically
              // replay a mutation or an upload after an ambiguous failure.
              await renewSession();
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  Dio get dio => _dio;

  Future<void> _serialize(Future<void> Function() action) {
    final next = _storage.then((_) => action());
    _storage = next.catchError((Object _) {});
    return next;
  }

  Future<void> storeSession(String token, {String? refreshToken}) {
    final version = ++_sessionVersion;
    return _serialize(() async {
      if (version != _sessionVersion) return;
      // A new login must never inherit another account's renewal credential.
      if (refreshToken == null) {
        await credentials.clear();
      } else {
        await credentials.write(refreshToken);
      }
      final prefs = await SharedPreferences.getInstance();
      if (version == _sessionVersion) await prefs.setString('token', token);
    });
  }

  Future<void> clearSession() {
    ++_sessionVersion; // Invalidate in-flight renewal before any await.
    return _serialize(() async {
      String? secret;
      try {
        secret = await credentials.read();
      } catch (_) {}
      try {
        await credentials.clear();
      } catch (_) {}
      final prefs = await SharedPreferences.getInstance();
      for (final key in [
        'token',
        'pid',
        'firstName',
        'lastName',
        'email',
        'roles',
      ]) {
        await prefs.remove(key);
      }
      if (secret != null) {
        // Local sign-out succeeds offline as well; never retain credentials.
        try {
          await _dio.post(
            '/public/session/logout',
            data: {'refreshToken': secret},
            options: Options(
              sendTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
            ),
          );
        } catch (_) {}
      }
    });
  }

  Future<bool> renewSession() {
    if (_renewing != null) return _renewing!;
    final pending = _renewSession();
    _renewing = pending;
    return pending.whenComplete(() {
      if (identical(_renewing, pending)) _renewing = null;
    });
  }

  Future<bool> _renewSession() async {
    final version = _sessionVersion;
    final prefs = await SharedPreferences.getInstance();
    final previous = prefs.getString('token');
    if (previous == null || previous.isEmpty) return false;
    try {
      final secret = await credentials.read();
      if (secret == null && isSessionTokenExpired(previous)) {
        if (version == _sessionVersion) await onSessionExpired?.call();
        return false;
      }
      // Upgrade a still-valid legacy login without asking for its password.
      final response = await _dio.post(
        secret == null ? '/account/session' : '/public/session/refresh',
        data: secret == null ? null : {'refreshToken': secret},
        options: Options(
          extra: {'sessionInternal': true},
          sendTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
        ),
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      if (data['token'] is! String || data['refreshToken'] is! String) {
        return false;
      }
      var saved = false;
      await _serialize(() async {
        if (version != _sessionVersion ||
            prefs.getString('token') != previous) {
          return;
        }
        final owner = prefs.getString('pid');
        if (owner != null && owner != data['pid']) return;
        await credentials.write(data['refreshToken'] as String);
        if (version != _sessionVersion) return;
        if (data['roles'] is List) {
          await prefs.setStringList(
            'roles',
            (data['roles'] as List).map((r) => r.toString()).toList(),
          );
        }
        if (version != _sessionVersion) return;
        await prefs.setString('token', data['token'] as String);
        if (version != _sessionVersion) return;
        saved = true;
        onSessionRenewed?.call(data);
      });
      return saved;
    } on DioException catch (error) {
      if (error.response?.statusCode == 401 &&
          version == _sessionVersion &&
          prefs.getString('token') == previous) {
        await onSessionExpired?.call();
      }
      return false;
    } catch (_) {
      // Offline/key-store errors are retryable; preserve all session state.
      return false;
    }
  }

  Future<Response> getNotifications({
    String filter = 'ALL',
    int page = 0,
    int size = 20,
  }) => _dio.get(
    '/account/notifications',
    queryParameters: {'filter': filter, 'page': page, 'size': size},
  );
  Future<Response> getNotificationSnapshot() =>
      _dio.get('/account/notifications/snapshot');
  Future<Response> getPromotionRequest(String id) => _dio.get(
    '/user/promotion/secure/get-promotion-request/${Uri.encodeComponent(id)}',
  );
  Future<Response> setNotificationRead(int id, bool value) =>
      _dio.put('/account/notifications/$id/read', data: {'value': value});
  Future<Response> setNotificationArchived(int id, bool value) =>
      _dio.put('/account/notifications/$id/archive', data: {'value': value});
  Future<Response> markAllNotificationsRead() =>
      _dio.post('/account/notifications/read-all');
  Future<Response> saveNotificationPreferences(
    Map<String, dynamic> preferences,
  ) => _dio.put('/account/notifications/preferences', data: preferences);
  Future<Response<ResponseBody>> openNotificationStream(CancelToken cancel) =>
      _dio.get<ResponseBody>(
        '/account/notifications/stream',
        cancelToken: cancel,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: Duration.zero,
          headers: {'Accept': 'text/event-stream'},
        ),
      );

  // Auth
  Future<Response> login(String userName, String password) => _dio.post(
    '/public/authenticate',
    data: {'userName': userName, 'password': password},
  );

  Future<Response> register(Map<String, dynamic> data) =>
      _dio.post('/public/create-user', data: data);

  Future<Response> checkPhoneNumber(String phone) =>
      _dio.post('/public/phone-number-check', data: {'phoneNumber': phone});

  Future<Response> resetPassword(
    String phone,
    String otp,
    String newPassword,
  ) => _dio.post(
    '/public/user-password-reset',
    data: {'phoneNumber': phone, 'otp': otp, 'userPassword': newPassword},
  );

  // User Profile
  Future<Response> deleteOwnAccount(String currentPassword) => _dio.delete(
    '/account/me',
    data: {'password': currentPassword, 'confirmDeletion': true},
  );

  Future<Response> getProfile(String pid) =>
      _dio.get('/user', options: Options(headers: {'pid': pid}));

  Future<Response> becomeInfluencer(String pid) => _dio.post(
    '/user/become-influencer',
    options: Options(headers: {'pid': pid}),
  );

  // Influencer Accounts
  Future<Response> createInfluencerAccount(
    String pid,
    int categoryId,
    Map<String, dynamic> data,
  ) => _dio.post(
    '/influencer/create-influencer-account/$categoryId',
    data: data,
    options: Options(headers: {'pid': pid}),
  );

  Future<Response> getMyAccounts(String pid) => _dio.get(
    '/influencer/get-influencer-account-list',
    options: Options(headers: {'pid': pid}),
  );

  Future<Response> getApprovedAccounts({int page = 0, int size = 20}) =>
      _dio.get(
        '/influencer/get-approved-influencer-accounts',
        queryParameters: {'page': page, 'size': size},
      );

  Future<Response> getAccountDetail(String accountPublicId) => _dio.get(
    '/influencer/get-influencer-account/$accountPublicId',
    // Backend returns 302 (FOUND) with the body for this endpoint;
    // accept it as success instead of treating it as a redirect error.
    options: Options(
      validateStatus: (s) => s != null && s >= 200 && s < 400,
      followRedirects: false,
    ),
  );

  Future<Response> updateInfluencerAccount(
    String pid,
    Map<String, dynamic> data,
  ) => _dio.post(
    '/influencer/update-influencer-account',
    data: data,
    options: Options(headers: {'pid': pid}),
  );

  Future<Response> deleteInfluencerAccount(
    String accountPublicId,
    String pid,
  ) => _dio.delete(
    '/influencer/delete-influencer-account/$accountPublicId',
    options: Options(headers: {'pid': pid}),
  );

  Future<Response> getPromotionRequests(String userPublicId) => _dio.get(
    '/influencer/get-influencer-promotion-request-list',
    options: Options(headers: {'userPublicId': userPublicId}),
  );

  Future<Response> approveRejectPromotion(
    String promotionRequestPublicId,
    String option,
  ) => _dio.post(
    '/influencer/approve-reject-promotion-request-as-account-owner?approvalOptionsDto=$option',
    options: Options(
      headers: {'promotionRequestPublicId': promotionRequestPublicId},
    ),
  );

  // Promotion Requests
  Future<Response> createPromotionBrief(
    String accountPublicId,
    Map<String, dynamic> brief,
    List<MultipartFile> files,
  ) => _dio.post(
    '/user/promotion/secure/brief',
    data: FormData.fromMap({
      'brief': MultipartFile.fromString(
        jsonEncode(brief),
        contentType: DioMediaType('application', 'json'),
      ),
      'files': files,
    }, ListFormat.multi),
    options: Options(
      headers: {'accountPublicId': accountPublicId},
      contentType: 'multipart/form-data',
      sendTimeout: const Duration(minutes: 2),
    ),
  );

  Future<Response<List<int>>> downloadPromotionAttachment(String id) =>
      _dio.get<List<int>>(
        '/promotion-files/$id',
        options: Options(responseType: ResponseType.bytes),
      );

  Future<Response> createPromotion(
    String userPublicId,
    String accountPublicId,
    Map<String, dynamic> data,
  ) => _dio.post(
    '/user/promotion/secure/create-promotion-request-as-business-owner',
    data: data,
    options: Options(
      headers: {
        'userPublicId': userPublicId,
        'accountPublicId': accountPublicId,
      },
    ),
  );

  Future<Response> getMyPromotions(
    String pid, {
    String? status,
    int page = 0,
    int size = 20,
  }) {
    final query = <String, dynamic>{'page': page, 'size': size};
    if (status != null) query['status'] = status;
    return _dio.get(
      '/user/promotion/secure/get-my-promotion-requests',
      options: Options(headers: {'pid': pid}),
      queryParameters: query,
    );
  }

  // Challenges. The backend identifies the caller from the JWT, so these
  // calls never send `pid` or `userPublicId` headers.
  static const String _challenges = '/user/challenge/secure';

  /// UPCOMING and ACTIVE challenges, earliest start first (size at most 20).
  Future<Response> getOpenChallenges({int page = 0, int size = 20}) => _dio.get(
    '$_challenges/list-open',
    queryParameters: {'page': page, 'size': size},
  );

  Future<Response> getChallenge(String challengeId) => _dio.get(
    '$_challenges/get-challenge/${Uri.encodeComponent(challengeId)}',
  );

  Future<Response> getMyChallengeSubmission(String challengeId) => _dio.get(
    '$_challenges/my-submission/${Uri.encodeComponent(challengeId)}',
  );

  Future<Response> getChallengeRanking(String challengeId) =>
      _dio.get('$_challenges/ranking/${Uri.encodeComponent(challengeId)}');

  Future<Response> joinChallenge(String challengeId) => _dio.post(
    '$_challenges/join-challenge/${Uri.encodeComponent(challengeId)}',
    data: const <String, dynamic>{},
  );

  /// Creates or replaces the caller's Submission link.
  Future<Response> submitChallengeLink(String challengeId, String url) =>
      _dio.post(
        '$_challenges/submit-link/${Uri.encodeComponent(challengeId)}',
        data: {'url': url},
      );

  /// Winner and final ranking of a COMPLETED challenge.
  Future<Response> getChallengeResults(String challengeId) =>
      _dio.get('$_challenges/results/${Uri.encodeComponent(challengeId)}');

  Future<Response> getTikTokStatus() => _dio.get('/user/tiktok/secure/status');

  /// TikTok authorize URL, as a plain string or `{url}`.
  Future<Response> getTikTokConnectUrl() =>
      _dio.get('/user/tiktok/secure/connect-url');

  Future<Response> disconnectTikTok() =>
      _dio.delete('/user/tiktok/secure/disconnect');

  // Categories
  Future<Response> getCategories() =>
      _dio.get('/user/category/secure/account-categories');

  // ---------------- Admin ----------------
  Future<Response> adminUserList({
    String keyword = '',
    int page = 0,
    int size = 30,
  }) => _dio.get(
    '/admin/user-list',
    queryParameters: {'keyword': keyword, 'page': page, 'size': size},
  );

  /// Users filtered by role, server-side paginated (GET /admin/user-list/{role}).
  /// Requires the admin's pid header. Role is e.g. CANDIDATE, INFLUENCER, USER.
  Future<Response> adminUsersByRole(
    String role,
    String adminPid, {
    int page = 0,
    int size = 30,
  }) => _dio.get(
    '/admin/user-list/$role',
    queryParameters: {'page': page, 'size': size},
    options: Options(headers: {'pid': adminPid}),
  );

  /// [sort] is a Spring sort expression, e.g. `title,asc` or `id,desc`.
  Future<Response> adminAccountsByStatus(
    String approvalStatus, {
    int page = 0,
    int size = 100,
    String sort = 'title,asc',
  }) => _dio.get(
    '/admin/account-list-by-approval-status',
    queryParameters: {
      'approvalStatus': approvalStatus,
      'page': page,
      'size': size,
      'sort': sort,
    },
  );

  /// Features or un-features an approved channel (admin only).
  Future<Response> adminFeatureAccount(
    String accountPublicId,
    bool featured,
  ) => _dio.post(
    '/admin/feature-account',
    queryParameters: {'featured': featured},
    options: Options(headers: {'accountPublicId': accountPublicId}),
  );

  /// Channels an admin has featured (shown at the top of Browse).
  Future<Response> getFeaturedAccounts({int page = 0, int size = 10}) =>
      _dio.get(
        '/influencer/get-featured-influencer-accounts',
        queryParameters: {'page': page, 'size': size},
      );

  /// Creators who run approved channels, with their public profile.
  Future<Response> getCreators() => _dio.get('/influencer/get-creators');

  /// One user's contact details, creator profile and channels (admin only).
  Future<Response> adminUserDetail(String userPublicId) =>
      _dio.get('/admin/user/${Uri.encodeComponent(userPublicId)}');

  /// One creator's public profile and approved channels.
  Future<Response> getCreator(String userPublicId) =>
      _dio.get('/influencer/get-creator/${Uri.encodeComponent(userPublicId)}');

  /// Uploads a JPG/PNG (max 5 MB). Returns `{id, url, ...}`; `url` is a path
  /// such as `/public/images/<id>` that can be stored on a profile or channel.
  Future<Response> uploadImage(List<int> bytes, String filename) =>
      _dio.post(
        '/account/images',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: filename),
        }),
        options: Options(
          contentType: 'multipart/form-data',
          sendTimeout: const Duration(minutes: 2),
        ),
      );

  /// Updates the signed-in user's profile. Only the keys present are changed.
  Future<Response> updateProfile(String pid, Map<String, dynamic> data) =>
      _dio.post('/user', data: data, options: Options(headers: {'pid': pid}));

  Future<Response> adminPromotionList({
    String? status,
    int page = 0,
    int size = 30,
  }) {
    final q = <String, dynamic>{'page': page, 'size': size};
    if (status != null) q['status'] = status;
    return _dio.get('/admin/promotion-request-list', queryParameters: q);
  }

  Future<Response> adminApproveAccount(String accountPublicId, String option) =>
      _dio.post(
        '/admin/approve-disapprove-user-account?approvalOptions=$option',
        options: Options(headers: {'accountPublicId': accountPublicId}),
      );

  Future<Response> adminApproveInfluencer(
    String userPid,
    String option,
  ) => _dio.post(
    '/admin/approve-disapprove-user-to-be-influencer?approvalOptions=$option',
    options: Options(headers: {'pid': userPid}),
  );

  Future<Response> adminApproveRejectPromotion(
    String promotionRequestPublicId,
    String option,
  ) => _dio.post(
    '/admin/approve-reject-promotion-request-as-admin?approvalOptionsDto=$option',
    options: Options(
      headers: {'promotionRequestPublicId': promotionRequestPublicId},
    ),
  );

  Future<Response> adminTransitionRunning(String promotionRequestPublicId) =>
      _dio.post(
        '/admin/promotion-request-transition-to-running',
        options: Options(
          headers: {'promotionRequestPublicId': promotionRequestPublicId},
        ),
      );

  Future<Response> adminTransitionFulfilled(String promotionRequestPublicId) =>
      _dio.post(
        '/admin/promotion-request-transition-to-fulfilled',
        options: Options(
          headers: {'promotionRequestPublicId': promotionRequestPublicId},
        ),
      );

  Future<Response> adminCreateCategory(Map<String, dynamic> data) =>
      _dio.post('/admin/account-category', data: data);

  Future<Response> adminGetCategories() => _dio.get('/admin/account-category');

  Future<Response> adminUpdateCategory(int id, Map<String, dynamic> data) =>
      _dio.put('/admin/account-category/$id', data: data);

  Future<Response> adminDeleteCategory(int id) =>
      _dio.delete('/admin/account-category/$id');

  Future<Response> getPlatforms({bool admin = false}) =>
      _dio.get(admin ? '/admin/channel-platforms' : '/user/channel-platforms');

  Future<Response> adminSavePlatform(
    Map<String, dynamic> data, {
    String? code,
  }) => code == null
      ? _dio.post('/admin/channel-platforms', data: data)
      : _dio.put('/admin/channel-platforms/$code', data: data);

  Future<Response> adminDeletePlatform(String code) =>
      _dio.delete('/admin/channel-platforms/$code');
}
