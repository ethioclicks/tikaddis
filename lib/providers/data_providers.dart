import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import 'auth_provider.dart';

final notificationPromotionProvider = FutureProvider.autoDispose
    .family<PromotionRequest, String>((ref, id) async {
      final response = await ref
          .read(apiServiceProvider)
          .getPromotionRequest(id);
      return PromotionRequest.fromJson(response.data as Map<String, dynamic>);
    });

/// Current user's profile (GET /user).
final profileProvider = FutureProvider.autoDispose<UserProfile>((ref) async {
  final api = ref.read(apiServiceProvider);
  final pid = ref.read(authProvider).pid;
  if (pid == null) {
    throw Exception('Not signed in');
  }
  final res = await api.getProfile(pid);
  final data = res.data;
  if (data is Map<String, dynamic>) {
    return UserProfile.fromJson(data);
  }
  throw Exception('Could not load profile');
});

/// Approved influencer accounts for the Browse screen.
final approvedAccountsProvider =
    FutureProvider.autoDispose<List<InfluencerAccount>>((ref) async {
      final api = ref.read(apiServiceProvider);
      final res = await api.getApprovedAccounts();
      final page = PageResult.fromJson<InfluencerAccount>(
        res.data,
        InfluencerAccount.fromJson,
      );
      return page.content;
    });

/// Single account detail by public id.
final accountDetailProvider = FutureProvider.autoDispose
    .family<InfluencerAccount, String>((ref, accountPublicId) async {
      final api = ref.read(apiServiceProvider);
      final res = await api.getAccountDetail(accountPublicId);
      final data = res.data;
      if (data is Map<String, dynamic>) {
        return InfluencerAccount.fromJson(data);
      }
      throw Exception('Account not found');
    });

/// The signed-in influencer's own accounts (GET /influencer/get-influencer-account-list).
final myAccountsProvider = FutureProvider.autoDispose<List<InfluencerAccount>>((
  ref,
) async {
  final api = ref.read(apiServiceProvider);
  final pid = ref.read(authProvider).pid;
  if (pid == null) return [];
  final res = await api.getMyAccounts(pid);
  final page = PageResult.fromJson<InfluencerAccount>(
    res.data,
    InfluencerAccount.fromJson,
  );
  return page.content;
});

/// Account categories for the create-account picker.
final categoriesProvider = FutureProvider.autoDispose<List<AccountCategory>>((
  ref,
) async {
  final api = ref.read(apiServiceProvider);
  final res = await api.getCategories();
  final data = res.data;
  final list = data is List ? data : (data['content'] as List? ?? const []);
  final categories = list
      .map((e) => AccountCategory.fromJson(e as Map<String, dynamic>))
      .toList();
  categories.sort((a, b) {
    final order = (a.displayOrder ?? 0).compareTo(b.displayOrder ?? 0);
    return order != 0
        ? order
        : (a.categoryName ?? '').compareTo(b.categoryName ?? '');
  });
  return categories;
});

final platformsProvider = FutureProvider.autoDispose<List<AccountType>>((
  ref,
) async {
  final res = await ref.read(apiServiceProvider).getPlatforms();
  return (res.data as List)
      .map((e) => AccountType.fromJson(e as Map<String, dynamic>))
      .toList();
});

final adminCategoriesProvider =
    FutureProvider.autoDispose<List<AccountCategory>>((ref) async {
      final res = await ref.read(apiServiceProvider).adminGetCategories();
      final list = (res.data as List)
          .map((e) => AccountCategory.fromJson(e as Map<String, dynamic>))
          .toList();
      list.sort((a, b) => (a.displayOrder ?? 0).compareTo(b.displayOrder ?? 0));
      return list;
    });

final adminPlatformsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final res = await ref.read(apiServiceProvider).getPlatforms(admin: true);
      return (res.data as List).cast<Map<String, dynamic>>();
    });

/// Promotion requests coming in to the influencer's accounts
/// (GET /influencer/get-influencer-promotion-request-list, header userPublicId).
final influencerRequestsProvider =
    FutureProvider.autoDispose<List<PromotionRequest>>((ref) async {
      final api = ref.read(apiServiceProvider);
      final pid = ref.read(authProvider).pid;
      if (pid == null) return [];
      final res = await api.getPromotionRequests(pid);
      final page = PageResult.fromJson<PromotionRequest>(
        res.data,
        PromotionRequest.fromJson,
      );
      return page.content
          .where(
            (r) => const {
              PromotionStatus.adminApproved,
              PromotionStatus.ownerApproved,
              PromotionStatus.ownerRejected,
              PromotionStatus.running,
              PromotionStatus.fulfilled,
            }.contains(r.status),
          )
          .toList();
    });

// ---------------- Admin providers ----------------

/// All users (admin), keyword search (default empty).
final adminUsersProvider = FutureProvider.autoDispose<List<AdminUser>>((
  ref,
) async {
  final api = ref.read(apiServiceProvider);
  final res = await api.adminUserList();
  final page = PageResult.fromJson<AdminUser>(res.data, AdminUser.fromJson);
  return page.content;
});

/// Users filtered by role, server-side (admin). role: CANDIDATE/INFLUENCER/USER.
/// Used by the Users screen tabs so large user bases stay paginated server-side.
final adminUsersByRoleProvider = FutureProvider.autoDispose
    .family<List<AdminUser>, String>((ref, role) async {
      final api = ref.read(apiServiceProvider);
      final pid = ref.read(authProvider).pid;
      if (pid == null) return [];
      final res = await api.adminUsersByRole(role, pid);
      final page = PageResult.fromJson<AdminUser>(res.data, AdminUser.fromJson);
      return page.content;
    });

/// Key for [adminAccountsProvider]: (approval status, sort expression).
/// Status is ALL / APPROVED / DISAPPROVED; sort is e.g. `title,asc`.
typedef AdminAccountsQuery = (String status, String sort);

/// Influencer accounts for the admin, filtered by approval status and sorted
/// by the server (default: channel name A to Z).
final adminAccountsProvider = FutureProvider.autoDispose
    .family<List<InfluencerAccount>, AdminAccountsQuery>((ref, query) async {
      final api = ref.read(apiServiceProvider);
      final res = await api.adminAccountsByStatus(query.$1, sort: query.$2);
      final page = PageResult.fromJson<InfluencerAccount>(
        res.data,
        InfluencerAccount.fromJson,
      );
      return page.content;
    });

/// Approved channels an admin has featured (top of Browse).
final featuredAccountsProvider =
    FutureProvider.autoDispose<List<InfluencerAccount>>((ref) async {
      final api = ref.read(apiServiceProvider);
      final res = await api.getFeaturedAccounts();
      final page = PageResult.fromJson<InfluencerAccount>(
        res.data,
        InfluencerAccount.fromJson,
      );
      return page.content;
    });

/// Creators who run approved channels (the "Creator profiles" rail on Browse).
final creatorsProvider = FutureProvider.autoDispose<List<CreatorCard>>((
  ref,
) async {
  final res = await ref.read(apiServiceProvider).getCreators();
  final data = res.data;
  if (data is! List) return const <CreatorCard>[];
  return data
      .whereType<Map>()
      .map((e) => CreatorCard.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

/// One user as an admin reviews them (the applicant detail page).
final adminUserDetailProvider = FutureProvider.autoDispose
    .family<AdminUserDetail, String>((ref, userPublicId) async {
      final res = await ref.read(apiServiceProvider).adminUserDetail(userPublicId);
      return AdminUserDetail.fromJson(Map<String, dynamic>.from(res.data as Map));
    });

/// One creator's full public profile (the creator profile page).
final creatorProfileProvider = FutureProvider.autoDispose
    .family<CreatorProfile, String>((ref, userPublicId) async {
      final res = await ref.read(apiServiceProvider).getCreator(userPublicId);
      return CreatorProfile.fromJson(Map<String, dynamic>.from(res.data as Map));
    });

/// All promotion requests (admin), optional status filter.
final adminPromotionsProvider = FutureProvider.autoDispose
    .family<List<PromotionRequest>, String?>((ref, status) async {
      final api = ref.read(apiServiceProvider);
      final res = await api.adminPromotionList(status: status);
      final page = PageResult.fromJson<PromotionRequest>(
        res.data,
        PromotionRequest.fromJson,
      );
      return page.content;
    });

/// Business owner's own promotion requests, optionally filtered by status.
final myPromotionsProvider = FutureProvider.autoDispose
    .family<List<PromotionRequest>, String?>((ref, status) async {
      final api = ref.read(apiServiceProvider);
      final pid = ref.read(authProvider).pid;
      if (pid == null) return [];
      final res = await api.getMyPromotions(pid, status: status);
      final page = PageResult.fromJson<PromotionRequest>(
        res.data,
        PromotionRequest.fromJson,
      );
      return page.content;
    });

// ---------------- Challenges ----------------

Map<String, dynamic> _asJsonMap(dynamic data, String error) {
  if (data is Map) return Map<String, dynamic>.from(data);
  throw Exception(error);
}

/// First page of open challenges (UPCOMING and ACTIVE, earliest start first).
final openChallengesProvider = FutureProvider.autoDispose<List<Challenge>>((
  ref,
) async {
  final res = await ref.read(apiServiceProvider).getOpenChallenges();
  return PageResult.fromJson<Challenge>(res.data, Challenge.fromJson).content;
});

/// One challenge by public id, including the scoring rule text.
final challengeProvider = FutureProvider.autoDispose.family<Challenge, String>((
  ref,
  challengeId,
) async {
  final res = await ref.read(apiServiceProvider).getChallenge(challengeId);
  return Challenge.fromJson(_asJsonMap(res.data, 'Challenge not found'));
});

/// The signed-in participant's own submission, or null if none is posted yet.
final myChallengeSubmissionProvider = FutureProvider.autoDispose
    .family<ChallengeSubmission?, String>((ref, challengeId) async {
      final Response res;
      try {
        res = await ref
            .read(apiServiceProvider)
            .getMyChallengeSubmission(challengeId);
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) return null;
        rethrow;
      }
      final data = res.data;
      if (data is! Map || data.isEmpty) return null;
      return ChallengeSubmission.fromJson(Map<String, dynamic>.from(data));
    });

/// Ranking visible to the caller for the challenge's current phase.
/// Accepts a plain list, a Spring page, or an object with `rows`.
final challengeRankingProvider = FutureProvider.autoDispose
    .family<List<RankingRow>, String>((ref, challengeId) async {
      final res = await ref
          .read(apiServiceProvider)
          .getChallengeRanking(challengeId);
      return rankingRowsFromJson(res.data);
    });

/// Winner and final ranking of a COMPLETED challenge.
final challengeResultsProvider = FutureProvider.autoDispose
    .family<ChallengeResults, String>((ref, challengeId) async {
      final res = await ref
          .read(apiServiceProvider)
          .getChallengeResults(challengeId);
      return ChallengeResults.fromJson(res.data);
    });

/// Whether the signed-in user has connected a TikTok account.
final tikTokStatusProvider = FutureProvider.autoDispose<TikTokStatus>((
  ref,
) async {
  final res = await ref.read(apiServiceProvider).getTikTokStatus();
  return TikTokStatus.fromJson(
    _asJsonMap(res.data, 'Could not load TikTok status'),
  );
});
