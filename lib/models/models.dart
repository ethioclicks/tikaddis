// Dart models mirroring the EthioPromo backend entities & enums.
// Field names match the Java JSON exactly so Dio responses parse directly.

/// Account platform type — mirrors backend AccountTypeEnum.
/// Built-in platforms retain their wire codes; admins can add more platforms.
class AccountType {
  static const telegram = AccountType('TELEGRAM', 'Telegram');
  static const youtube = AccountType('YOUTUBE', 'YouTube');
  static const tiktok = AccountType('TIKTOK', 'TikTok');
  static const facebook = AccountType('FACEBOOK', 'Facebook');
  static const instagram = AccountType('INSTAGRAM', 'Instagram');
  static const values = [telegram, youtube, tiktok, facebook, instagram];

  const AccountType(this.wire, this.label);
  final String wire; // exact enum name sent/received
  final String label; // human label

  static AccountType? fromWire(String? v) {
    if (v == null) return null;
    for (final t in AccountType.values) {
      if (t.wire == v) return t;
    }
    return AccountType(v, v.replaceAll('_', ' '));
  }

  factory AccountType.fromJson(Map<String, dynamic> j) =>
      AccountType(j['code'] as String, j['name'] as String);

  @override
  bool operator ==(Object other) => other is AccountType && other.wire == wire;

  @override
  int get hashCode => wire.hashCode;
}

/// Mirrors backend PriceTypeEnum.
enum PriceType {
  perClick('PER_CLICK', 'Per click'),
  perView('PER_VIEW', 'Per view'),
  perDay('PER_DAY', 'Per day');

  const PriceType(this.wire, this.label);
  final String wire;
  final String label;

  static PriceType? fromWire(String? v) {
    if (v == null) return null;
    for (final t in PriceType.values) {
      if (t.wire == v) return t;
    }
    return null;
  }
}

/// Mirrors backend PromotionRequestStatus (full lifecycle).
enum PromotionStatus {
  requested('REQUESTED', 'Requested'),
  adminApproved('ADMIN_APPROVED', 'Admin approved'),
  adminRejected('ADMIN_REJECTED', 'Admin rejected'),
  ownerApproved('ACCOUNT_OWNER_APPROVED', 'Owner approved'),
  ownerRejected('ACCOUNT_OWNER_REJECTED', 'Owner rejected'),
  businessCanceled('BUSINESS_OWNER_CANCELED', 'Canceled'),
  running('RUNNING', 'Running'),
  fulfilled('FULFILLED', 'Fulfilled');

  const PromotionStatus(this.wire, this.label);
  final String wire;
  final String label;

  static PromotionStatus? fromWire(String? v) {
    if (v == null) return null;
    for (final s in PromotionStatus.values) {
      if (s.wire == v) return s;
    }
    return null;
  }
}

class UserAddress {
  final String? street;
  final String? city;

  UserAddress({this.street, this.city});

  factory UserAddress.fromJson(Map<String, dynamic> j) =>
      UserAddress(street: j['street'] as String?, city: j['city'] as String?);

  String get display =>
      [street, city].where((e) => (e ?? '').isNotEmpty).join(', ');
}

/// Mirrors backend UserProfileModel returned by GET /user.
class UserProfile {
  final String? userPublicId;
  final String? firstName;
  final String? lastName;
  final String? userName; // phone
  final String? email;
  final UserAddress? address;
  final List<String> roles;

  /// Creator profile (what other people see). All optional.
  final String? headline;
  final String? biography;
  final String? profileImageUrl;
  final List<String> galleryImages;

  UserProfile({
    this.userPublicId,
    this.firstName,
    this.lastName,
    this.userName,
    this.email,
    this.address,
    this.roles = const [],
    this.headline,
    this.biography,
    this.profileImageUrl,
    this.galleryImages = const [],
  });

  /// True once the user has written anything for their creator profile.
  bool get hasCreatorProfile =>
      (headline ?? '').isNotEmpty ||
      (biography ?? '').isNotEmpty ||
      (profileImageUrl ?? '').isNotEmpty ||
      galleryImages.isNotEmpty;

  String get fullName =>
      [firstName, lastName].where((e) => (e ?? '').isNotEmpty).join(' ').trim();

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
    userPublicId: j['userPublicId'] as String?,
    firstName: j['firstName'] as String?,
    lastName: j['lastName'] as String?,
    userName: j['userName'] as String?,
    email: j['email'] as String?,
    address: j['address'] is Map<String, dynamic>
        ? UserAddress.fromJson(j['address'] as Map<String, dynamic>)
        : null,
    roles: (j['roles'] as List?)?.map((e) => e.toString()).toList() ?? const [],
    headline: j['headline'] as String?,
    biography: j['biography'] as String?,
    profileImageUrl: j['profileImageUrl'] as String?,
    galleryImages:
        (j['galleryImages'] as List?)?.map((e) => e.toString()).toList() ??
        const [],
  );
}

/// A creator in the Browse "Creator profiles" rail. Mirrors the backend
/// CreatorCard: public profile fields, how many approved channels they run,
/// and one channel to open.
class CreatorCard {
  final String? userPublicId;
  final String? name;
  final String? headline;
  final String? profileImageUrl;
  final int channelCount;
  final int totalAudience;
  final String? accountPublicId;

  const CreatorCard({
    this.userPublicId,
    this.name,
    this.headline,
    this.profileImageUrl,
    this.channelCount = 0,
    this.totalAudience = 0,
    this.accountPublicId,
  });

  factory CreatorCard.fromJson(Map<String, dynamic> j) => CreatorCard(
    userPublicId: j['userPublicId'] as String?,
    name: j['name'] as String?,
    headline: j['headline'] as String?,
    profileImageUrl: j['profileImageUrl'] as String?,
    channelCount: (j['channelCount'] as num?)?.toInt() ?? 0,
    totalAudience: (j['totalAudience'] as num?)?.toInt() ?? 0,
    accountPublicId: j['accountPublicId'] as String?,
  );
}
/// A channel owner's published creator profile, as shown on the channel page.
/// Mirrors the backend CreatorSummary (name, headline, bio and photos only).
class CreatorSummary {
  final String? userPublicId;
  final String? name;
  final String? headline;
  final String? biography;
  final String? profileImageUrl;
  final List<String> galleryImages;

  const CreatorSummary({
    this.userPublicId,
    this.name,
    this.headline,
    this.biography,
    this.profileImageUrl,
    this.galleryImages = const [],
  });

  bool get isEmpty =>
      (headline ?? '').isEmpty &&
      (biography ?? '').isEmpty &&
      (profileImageUrl ?? '').isEmpty &&
      galleryImages.isEmpty;

  factory CreatorSummary.fromJson(Map<String, dynamic> j) => CreatorSummary(
    userPublicId: j['userPublicId'] as String?,
    name: j['name'] as String?,
    headline: j['headline'] as String?,
    biography: j['biography'] as String?,
    profileImageUrl: j['profileImageUrl'] as String?,
    galleryImages:
        (j['galleryImages'] as List?)?.map((e) => e.toString()).toList() ??
        const [],
  );
}

/// Admin-facing user summary (from GET /admin/user-list).
class AdminUser {
  final String? userPublicId;
  final String? firstName;
  final String? lastName;
  final String? userName; // phone
  final String? email;
  final List<String> roles;
  final bool enabled;
  final bool locked;

  AdminUser({
    this.userPublicId,
    this.firstName,
    this.lastName,
    this.userName,
    this.email,
    this.roles = const [],
    this.enabled = true,
    this.locked = false,
  });

  String get fullName =>
      [firstName, lastName].where((e) => (e ?? '').isNotEmpty).join(' ').trim();

  bool get isCandidate => roles.contains('CANDIDATE');
  bool get isInfluencer => roles.contains('INFLUENCER');
  bool get isAdmin => roles.contains('ADMIN');

  factory AdminUser.fromJson(Map<String, dynamic> j) {
    final rawRoles = j['roles'];
    final roles = <String>[];
    if (rawRoles is List) {
      for (final r in rawRoles) {
        if (r is Map && r['name'] != null) {
          roles.add(r['name'].toString());
        } else if (r != null) {
          roles.add(r.toString());
        }
      }
    }
    return AdminUser(
      userPublicId: j['userPublicId'] as String?,
      firstName: j['firstName'] as String?,
      lastName: j['lastName'] as String?,
      userName: j['userName'] as String?,
      email: j['email'] as String?,
      roles: roles,
      enabled: j['enabled'] as bool? ?? j['isEnabled'] as bool? ?? true,
      locked: j['locked'] as bool? ?? j['isLocked'] as bool? ?? false,
    );
  }
}

class AccountCategory {
  final int? id;
  final String? categoryName;
  final String? categoryImageUrl;
  final int? displayOrder;

  AccountCategory({
    this.id,
    this.categoryName,
    this.categoryImageUrl,
    this.displayOrder,
  });

  factory AccountCategory.fromJson(Map<String, dynamic> j) => AccountCategory(
    id: (j['id'] as num?)?.toInt(),
    categoryName: j['categoryName'] as String?,
    categoryImageUrl: j['categoryImageUrl'] as String?,
    displayOrder: (j['displayOrder'] as num?)?.toInt(),
  );

  // Value equality by id so dropdowns match across different instances
  // (e.g. a pre-filled category vs. one from the fetched list).
  @override
  bool operator ==(Object other) => other is AccountCategory && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class PriceOptions {
  final int? id;
  final PriceType? priceType;
  final double cost;
  final String? remark;

  PriceOptions({this.id, this.priceType, this.cost = 0, this.remark});

  factory PriceOptions.fromJson(Map<String, dynamic> j) => PriceOptions(
    id: (j['id'] as num?)?.toInt(),
    priceType: PriceType.fromWire(j['priceType'] as String?),
    cost: (j['cost'] as num?)?.toDouble() ?? 0,
    remark: j['remark'] as String?,
  );

  Map<String, dynamic> toJson() => {
    if (priceType != null) 'priceType': priceType!.wire,
    'cost': cost,
    if (remark != null) 'remark': remark,
  };
}

/// A single "top viewed post" entry: a post/video link and its view count.
/// Mirrors the backend TopViewCount / RecentViewCount value entities
/// ({count, url}). The backend carries these in the topViews and
/// recentViewCounts collections on InfluencerAccount.
class ViewPost {
  final String url;
  final int count;

  const ViewPost({required this.url, required this.count});

  Map<String, dynamic> toJson() => {'url': url, 'count': count};

  factory ViewPost.fromJson(Map<String, dynamic> j) => ViewPost(
    url: (j['url'] ?? '') as String,
    count: (j['count'] as num?)?.toInt() ?? 0,
  );

  static ViewPost? firstOf(dynamic list) {
    if (list is List && list.isNotEmpty && list.first is Map) {
      return ViewPost.fromJson(
        Map<String, dynamic>.from(list.first as Map),
      );
    }
    return null;
  }
}

class InfluencerAccount {
  final int? id;
  final String? accountPublicId;
  final String? title;
  final String? description;
  final String? accountURL;
  final String? imageURL;
  final AccountType? accountType;
  final int audienceCount;
  final int minViewPerPostCount;
  final int maxViewPerPostCount;
  final List<PriceOptions> priceOptions;
  final bool approved;
  final bool verified;
  final AccountCategory? category;

  /// Highest-viewed post of all time (link + count).
  final ViewPost? topViewedPost;

  /// Highest-viewed post this week (link + count).
  final ViewPost? weeklyTopViewedPost;

  /// Set by an admin; featured channels are highlighted on Browse.
  final bool featured;

  /// The owner's published creator profile (only present on a single-channel read).
  final CreatorSummary? creator;

  InfluencerAccount({
    this.id,
    this.accountPublicId,
    this.title,
    this.description,
    this.accountURL,
    this.imageURL,
    this.accountType,
    this.audienceCount = 0,
    this.minViewPerPostCount = 0,
    this.maxViewPerPostCount = 0,
    this.priceOptions = const [],
    this.approved = false,
    this.verified = false,
    this.category,
    this.topViewedPost,
    this.weeklyTopViewedPost,
    this.featured = false,
    this.creator,
  });

  double? get lowestCost {
    if (priceOptions.isEmpty) return null;
    return priceOptions.map((p) => p.cost).reduce((a, b) => a < b ? a : b);
  }

  /// Body for the update endpoint (keeps accountPublicId + id so the
  /// backend can locate the record).
  Map<String, dynamic> toUpdateJson() => {
    if (id != null) 'id': id,
    if (accountPublicId != null) 'accountPublicId': accountPublicId,
    'title': title,
    'description': description,
    'accountURL': accountURL,
    if (imageURL != null) 'imageURL': imageURL,
    if (accountType != null) 'accountType': accountType!.wire,
    'audienceCount': audienceCount,
    'minViewPerPostCount': minViewPerPostCount,
    'maxViewPerPostCount': maxViewPerPostCount,
    'priceOptions': priceOptions.map((p) => p.toJson()).toList(),
  };

  factory InfluencerAccount.fromJson(Map<String, dynamic> j) =>
      InfluencerAccount(
        id: (j['id'] as num?)?.toInt(),
        accountPublicId: j['accountPublicId'] as String?,
        title: j['title'] as String?,
        description: j['description'] as String?,
        accountURL: j['accountURL'] as String?,
        imageURL: j['imageURL'] as String?,
        accountType: j['platform'] is Map<String, dynamic>
            ? AccountType.fromJson(j['platform'] as Map<String, dynamic>)
            : AccountType.fromWire(j['accountType'] as String?),
        audienceCount: (j['audienceCount'] as num?)?.toInt() ?? 0,
        minViewPerPostCount: (j['minViewPerPostCount'] as num?)?.toInt() ?? 0,
        maxViewPerPostCount: (j['maxViewPerPostCount'] as num?)?.toInt() ?? 0,
        priceOptions: ((j['priceOptions'] as List?) ?? const [])
            .map((e) => PriceOptions.fromJson(e as Map<String, dynamic>))
            .toList(),
        approved: j['approved'] as bool? ?? false,
        verified: j['verified'] as bool? ?? false,
        category: j['category'] is Map<String, dynamic>
            ? AccountCategory.fromJson(j['category'] as Map<String, dynamic>)
            : null,
        topViewedPost: ViewPost.firstOf(j['topViews']),
        weeklyTopViewedPost: ViewPost.firstOf(j['recentViewCounts']),
        featured: j['featured'] as bool? ?? false,
        creator: j['creator'] is Map
            ? CreatorSummary.fromJson(
                Map<String, dynamic>.from(j['creator'] as Map),
              )
            : null,
      );
}

class PromotionAttachment {
  final String id;
  final String fileName;
  final String contentType;
  final int byteSize;
  PromotionAttachment({
    required this.id,
    required this.fileName,
    required this.contentType,
    required this.byteSize,
  });
  factory PromotionAttachment.fromJson(Map<String, dynamic> j) =>
      PromotionAttachment(
        id: j['id'] as String,
        fileName: j['fileName'] as String,
        contentType: j['contentType'] as String,
        byteSize: (j['byteSize'] as num).toInt(),
      );
}

class PromotionRequest {
  final int? id;
  final String? promotionRequestPublicId;
  final InfluencerAccount? influencerAccount;
  final List<DateTime> dateList;
  final String? promotionText;
  final String? promoImageURL;
  final String? feedback;
  final PromotionStatus? status;
  final Map<String, String> brief;
  final double? proposedBudget;
  final List<PromotionAttachment> attachments;

  PromotionRequest({
    this.id,
    this.promotionRequestPublicId,
    this.influencerAccount,
    this.dateList = const [],
    this.promotionText,
    this.promoImageURL,
    this.feedback,
    this.status,
    this.brief = const {},
    this.proposedBudget,
    this.attachments = const [],
  });

  factory PromotionRequest.fromJson(Map<String, dynamic> j) => PromotionRequest(
    id: (j['id'] as num?)?.toInt(),
    promotionRequestPublicId: j['promotionRequestPublicId'] as String?,
    influencerAccount: j['influencerAccount'] is Map<String, dynamic>
        ? InfluencerAccount.fromJson(
            j['influencerAccount'] as Map<String, dynamic>,
          )
        : null,
    dateList: ((j['dateList'] as List?) ?? const [])
        .map((e) => DateTime.tryParse(e.toString()))
        .whereType<DateTime>()
        .toList(),
    promotionText: j['promotionText'] as String?,
    promoImageURL: j['promoImageURL'] as String?,
    feedback: j['feedback'] as String?,
    status: PromotionStatus.fromWire(j['promotionRequestStatus'] as String?),
    brief: {
      for (final key in [
        'campaignTitle',
        'brandName',
        'objective',
        'targetAudience',
        'deliverables',
        'callToAction',
      ])
        if (j[key] is String && (j[key] as String).trim().isNotEmpty)
          key: j[key] as String,
    },
    proposedBudget: (j['proposedBudget'] as num?)?.toDouble(),
    attachments: ((j['attachments'] as List?) ?? const [])
        .map((a) => PromotionAttachment.fromJson(a as Map<String, dynamic>))
        .toList(),
  );
}

/// Generic parser for Spring Data's `Page<T>` JSON shape.
/// Falls back to a plain List if the server returns an array.
class PageResult<T> {
  final List<T> content;
  final int totalElements;
  final int totalPages;
  final int number; // current page index
  final bool last;

  PageResult({
    required this.content,
    this.totalElements = 0,
    this.totalPages = 0,
    this.number = 0,
    this.last = true,
  });

  static PageResult<T> fromJson<T>(
    dynamic data,
    T Function(Map<String, dynamic>) itemFromJson,
  ) {
    if (data is List) {
      final items = data
          .map((e) => itemFromJson(e as Map<String, dynamic>))
          .toList();
      return PageResult<T>(
        content: items,
        totalElements: items.length,
        totalPages: 1,
        last: true,
      );
    }
    final map = data as Map<String, dynamic>;
    final rawContent = (map['content'] as List?) ?? const [];
    return PageResult<T>(
      content: rawContent
          .map((e) => itemFromJson(e as Map<String, dynamic>))
          .toList(),
      totalElements: (map['totalElements'] as num?)?.toInt() ?? 0,
      totalPages: (map['totalPages'] as num?)?.toInt() ?? 0,
      number: (map['number'] as num?)?.toInt() ?? 0,
      last: map['last'] as bool? ?? true,
    );
  }
}

/// A creator's full public profile: their own details plus every approved
/// channel they run. Mirrors the backend CreatorProfile.
class CreatorProfile {
  final String? name;
  final String? headline;
  final String? biography;
  final String? profileImageUrl;
  final List<String> galleryImages;
  final List<InfluencerAccount> channels;

  const CreatorProfile({
    this.name,
    this.headline,
    this.biography,
    this.profileImageUrl,
    this.galleryImages = const [],
    this.channels = const [],
  });

  int get totalAudience =>
      channels.fold(0, (sum, c) => sum + c.audienceCount);

  factory CreatorProfile.fromJson(Map<String, dynamic> j) => CreatorProfile(
    name: j['name'] as String?,
    headline: j['headline'] as String?,
    biography: j['biography'] as String?,
    profileImageUrl: j['profileImageUrl'] as String?,
    galleryImages:
        (j['galleryImages'] as List?)?.map((e) => e.toString()).toList() ??
        const [],
    channels:
        (j['channels'] as List?)
            ?.whereType<Map>()
            .map((e) => InfluencerAccount.fromJson(Map<String, dynamic>.from(e)))
            .toList() ??
        const [],
  );
}

/// One user as an admin reviews them (GET /admin/user/{id}): contact details,
/// account state, the creator profile they wrote and their channels.
class AdminUserDetail {
  final String? userPublicId;
  final String? firstName;
  final String? lastName;
  final String? phone;
  final String? email;
  final List<String> roles;
  final bool enabled;
  final bool locked;
  final DateTime? createdOn;
  final String? headline;
  final String? biography;
  final String? profileImageUrl;
  final List<String> galleryImages;
  final List<InfluencerAccount> channels;

  const AdminUserDetail({
    this.userPublicId,
    this.firstName,
    this.lastName,
    this.phone,
    this.email,
    this.roles = const [],
    this.enabled = true,
    this.locked = false,
    this.createdOn,
    this.headline,
    this.biography,
    this.profileImageUrl,
    this.galleryImages = const [],
    this.channels = const [],
  });

  String get fullName =>
      [firstName, lastName].where((e) => (e ?? '').isNotEmpty).join(' ').trim();

  bool get isCandidate => roles.contains('CANDIDATE');
  bool get isInfluencer => roles.contains('INFLUENCER');
  bool get isAdmin => roles.contains('ADMIN');

  /// True once the applicant wrote anything for their creator profile.
  bool get hasProfile =>
      (headline ?? '').isNotEmpty ||
      (biography ?? '').isNotEmpty ||
      (profileImageUrl ?? '').isNotEmpty ||
      galleryImages.isNotEmpty;

  factory AdminUserDetail.fromJson(Map<String, dynamic> j) => AdminUserDetail(
    userPublicId: j['userPublicId'] as String?,
    firstName: j['firstName'] as String?,
    lastName: j['lastName'] as String?,
    phone: j['phone'] as String?,
    email: j['email'] as String?,
    roles: (j['roles'] as List?)?.map((e) => e.toString()).toList() ?? const [],
    enabled: j['enabled'] as bool? ?? true,
    locked: j['locked'] as bool? ?? false,
    createdOn: j['createdOn'] == null
        ? null
        : DateTime.tryParse(j['createdOn'].toString()),
    headline: j['headline'] as String?,
    biography: j['biography'] as String?,
    profileImageUrl: j['profileImageUrl'] as String?,
    galleryImages:
        (j['galleryImages'] as List?)?.map((e) => e.toString()).toList() ??
        const [],
    channels:
        (j['channels'] as List?)
            ?.whereType<Map>()
            .map((e) => InfluencerAccount.fromJson(Map<String, dynamic>.from(e)))
            .toList() ??
        const [],
  );
}

// ---------------------------------------------------------------------------
// Influencer challenges. Mirrors the backend challenge DTO records.
// Ids are publicId strings. Times arrive as ISO-8601 UTC strings and are
// parsed into UTC DateTime values; show them with Fmt.eatDateTime.
// ---------------------------------------------------------------------------

DateTime? _utcOrNull(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toUtc();

int _intOr0(dynamic v) => (v as num?)?.toInt() ?? 0;

/// Mirrors backend ChallengeStatus.
enum ChallengeStatus {
  upcoming('UPCOMING', 'Upcoming'),
  active('ACTIVE', 'Active'),
  gracePeriod('GRACE_PERIOD', 'Grace period'),
  completed('COMPLETED', 'Completed'),
  canceled('CANCELED', 'Canceled');

  const ChallengeStatus(this.wire, this.label);
  final String wire;
  final String label;

  static ChallengeStatus? fromWire(String? v) {
    if (v == null) return null;
    for (final s in ChallengeStatus.values) {
      if (s.wire == v) return s;
    }
    return null;
  }
}

class Challenge {
  final String publicId;
  final String? title;
  final String? description;
  final String? criteria;
  final DateTime? startAt;
  final DateTime? endAt;
  final double prizeEtb;
  final ChallengeStatus? status;
  final String? ownerName;
  final int participantCount;

  /// True when the signed-in user has joined this challenge.
  final bool joined;

  /// How submissions are ranked, as text from the backend.
  final String? scoringRule;
  final DateTime? graceEndsAt;
  final String? cancelReason;
  final String? winnerName;

  const Challenge({
    required this.publicId,
    this.title,
    this.description,
    this.criteria,
    this.startAt,
    this.endAt,
    this.prizeEtb = 0,
    this.status,
    this.ownerName,
    this.participantCount = 0,
    this.joined = false,
    this.scoringRule,
    this.graceEndsAt,
    this.cancelReason,
    this.winnerName,
  });

  factory Challenge.fromJson(Map<String, dynamic> j) => Challenge(
    publicId: (j['publicId'] ?? '').toString(),
    title: j['title'] as String?,
    description: j['description'] as String?,
    criteria: j['criteria'] as String?,
    startAt: _utcOrNull(j['startAt']),
    endAt: _utcOrNull(j['endAt']),
    prizeEtb: (j['prizeEtb'] as num?)?.toDouble() ?? 0,
    status: ChallengeStatus.fromWire(j['status'] as String?),
    ownerName: j['ownerName'] as String?,
    participantCount: _intOr0(j['participantCount']),
    joined: j['joined'] as bool? ?? false,
    scoringRule: j['scoringRule'] as String?,
    graceEndsAt: _utcOrNull(j['graceEndsAt']),
    cancelReason: j['cancelReason'] as String?,
    winnerName: j['winnerName'] as String?,
  );
}

/// The signed-in Participant's own Submission and its latest counts.
class ChallengeSubmission {
  final String publicId;
  final String? challengePublicId;
  final String? url;
  final DateTime? submittedAt;
  final int currentViews;
  final int currentLikes;

  /// False until the first metrics snapshot is stored.
  final bool hasSnapshot;

  /// The video was deleted or made private.
  final bool unavailable;

  /// Today's collection could not read the metrics.
  final bool metricsUnavailable;
  final String? failureReason;
  final bool disqualified;
  final String? disqualifyReason;

  /// Current position in the ranking, or the final rank once completed.
  final int? rank;

  const ChallengeSubmission({
    required this.publicId,
    this.challengePublicId,
    this.url,
    this.submittedAt,
    this.currentViews = 0,
    this.currentLikes = 0,
    this.hasSnapshot = false,
    this.unavailable = false,
    this.metricsUnavailable = false,
    this.failureReason,
    this.disqualified = false,
    this.disqualifyReason,
    this.rank,
  });

  factory ChallengeSubmission.fromJson(Map<String, dynamic> j) =>
      ChallengeSubmission(
        publicId: (j['publicId'] ?? '').toString(),
        challengePublicId: j['challengePublicId'] as String?,
        url: j['url'] as String?,
        submittedAt: _utcOrNull(j['submittedAt']),
        currentViews: _intOr0(j['currentViews']),
        currentLikes: _intOr0(j['currentLikes']),
        hasSnapshot: j['hasSnapshot'] as bool? ?? false,
        unavailable: j['unavailable'] as bool? ?? false,
        metricsUnavailable: j['metricsUnavailable'] as bool? ?? false,
        failureReason: j['failureReason'] as String?,
        disqualified: j['disqualified'] as bool? ?? false,
        disqualifyReason: j['disqualifyReason'] as String?,
        rank: (j['rank'] as num?)?.toInt(),
      );
}

/// One row of a ranking or a Daily_Report. The change fields are set only in
/// Daily_Report rows (current minus previous-day count).
class RankingRow {
  final int rank;
  final String? submissionPublicId;
  final String? participantName;
  final String? url;
  final int views;
  final int likes;
  final int? viewsChange;
  final int? likesChange;
  final bool metricsUnavailable;
  final bool disqualified;
  final bool winner;

  const RankingRow({
    this.rank = 0,
    this.submissionPublicId,
    this.participantName,
    this.url,
    this.views = 0,
    this.likes = 0,
    this.viewsChange,
    this.likesChange,
    this.metricsUnavailable = false,
    this.disqualified = false,
    this.winner = false,
  });

  factory RankingRow.fromJson(Map<String, dynamic> j) => RankingRow(
    rank: _intOr0(j['rank']),
    submissionPublicId: j['submissionPublicId'] as String?,
    participantName: j['participantName'] as String?,
    url: j['url'] as String?,
    views: _intOr0(j['views']),
    likes: _intOr0(j['likes']),
    viewsChange: (j['viewsChange'] as num?)?.toInt(),
    likesChange: (j['likesChange'] as num?)?.toInt(),
    metricsUnavailable: j['metricsUnavailable'] as bool? ?? false,
    disqualified: j['disqualified'] as bool? ?? false,
    winner: j['winner'] as bool? ?? false,
  );
}

/// Reads ranking rows from a ranking or results response: a plain list, or an
/// object that holds the rows under `rows`, `ranking`, `finalRanking` or
/// `content`.
List<RankingRow> rankingRowsFromJson(dynamic data) {
  List? list;
  if (data is List) {
    list = data;
  } else if (data is Map) {
    for (final k in const ['rows', 'ranking', 'finalRanking', 'content']) {
      if (data[k] is List) {
        list = data[k] as List;
        break;
      }
    }
  }
  return (list ?? const [])
      .whereType<Map>()
      .map((e) => RankingRow.fromJson(Map<String, dynamic>.from(e)))
      .toList();
}

/// Final results of a COMPLETED challenge (GET /results/{id}).
class ChallengeResults {
  /// Null when no Winner was selected.
  final String? winnerName;
  final List<RankingRow> rows;

  const ChallengeResults({this.winnerName, this.rows = const []});

  /// Accepts a plain list of rows or an object with `winnerName` and rows.
  /// Falls back to the row flagged `winner` when no name is sent.
  factory ChallengeResults.fromJson(dynamic data) {
    final rows = rankingRowsFromJson(data);
    String? name;
    if (data is Map) {
      final w = data['winnerName'];
      if (w is String && w.trim().isNotEmpty) name = w;
    }
    if (name == null) {
      for (final r in rows) {
        if (r.winner) {
          name = r.participantName;
          break;
        }
      }
    }
    return ChallengeResults(winnerName: name, rows: rows);
  }
}

/// One stored Daily_Report for a challenge and EAT calendar date.
class DailyReport {
  final String? challengePublicId;

  /// EAT calendar date as sent by the backend (`YYYY-MM-DD`).
  final String? reportDate;
  final DateTime? createdAt;
  final List<RankingRow> rows;

  const DailyReport({
    this.challengePublicId,
    this.reportDate,
    this.createdAt,
    this.rows = const [],
  });

  /// True when no Submissions were posted by the report date.
  bool get isEmpty => rows.isEmpty;

  factory DailyReport.fromJson(Map<String, dynamic> j) => DailyReport(
    challengePublicId: j['challengePublicId'] as String?,
    reportDate: j['reportDate']?.toString(),
    createdAt: _utcOrNull(j['createdAt']),
    rows:
        (j['rows'] as List?)
            ?.whereType<Map>()
            .map((e) => RankingRow.fromJson(Map<String, dynamic>.from(e)))
            .toList() ??
        const [],
  );
}

/// Whether the signed-in user has connected a TikTok account
/// (GET /user/tiktok/secure/status).
class TikTokStatus {
  final bool connected;
  final String? displayName;

  const TikTokStatus({this.connected = false, this.displayName});

  factory TikTokStatus.fromJson(Map<String, dynamic> j) => TikTokStatus(
    connected: j['connected'] as bool? ?? false,
    displayName: j['displayName'] as String?,
  );
}
