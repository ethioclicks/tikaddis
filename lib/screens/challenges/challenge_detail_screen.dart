import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/links.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/data_providers.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_toast.dart';
import 'challenge_ui.dart';
import 'tiktok_connect_card.dart';

String _eat(DateTime? d) => d == null ? '—' : Fmt.eatDateTime(d);

/// One challenge for an influencer: details, join, submit or replace the
/// video link, own metrics and rank, the ranking during the Grace_Period and
/// the final results once completed.
class ChallengeDetailScreen extends ConsumerStatefulWidget {
  const ChallengeDetailScreen({
    super.key,
    required this.challengeId,
    this.tikTokCard,
  });
  final String challengeId;

  /// Replaces the TikTok card (tests).
  final Widget? tikTokCard;

  @override
  ConsumerState<ChallengeDetailScreen> createState() =>
      _ChallengeDetailScreenState();
}

class _ChallengeDetailScreenState extends ConsumerState<ChallengeDetailScreen> {
  final _link = TextEditingController();
  bool _joining = false;
  bool _submitting = false;
  String? _linkError;

  String get _id => widget.challengeId;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _reloadAll() {
    ref.invalidate(challengeProvider(_id));
    ref.invalidate(myChallengeSubmissionProvider(_id));
    ref.invalidate(challengeRankingProvider(_id));
    ref.invalidate(challengeResultsProvider(_id));
    ref.invalidate(tikTokStatusProvider);
  }

  Future<void> _refresh() async {
    _reloadAll();
    try {
      await ref.read(challengeProvider(_id).future);
    } catch (_) {
      // The error view or banner takes over.
    }
  }

  Future<void> _join() async {
    setState(() => _joining = true);
    try {
      await ref.read(apiServiceProvider).joinChallenge(_id);
      if (!mounted) return;
      AppToast.success(context, 'You joined the challenge.');
      ref.invalidate(challengeProvider(_id));
      ref.invalidate(myChallengeSubmissionProvider(_id));
      ref.invalidate(openChallengesProvider);
    } catch (e) {
      if (!mounted) return;
      AppToast.error(
        context,
        challengeErrorMessage(e, 'Could not join the challenge. Try again.'),
      );
      // A 409 (already joined, closed) means the shown state is stale.
      if (httpStatusOf(e) == 409) ref.invalidate(challengeProvider(_id));
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  Future<void> _submit({required bool replacing}) async {
    final problem = challengeLinkProblem(_link.text);
    if (problem != null) {
      setState(() => _linkError = problem);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _linkError = null;
    });
    try {
      await ref
          .read(apiServiceProvider)
          .submitChallengeLink(_id, _link.text.trim());
      if (!mounted) return;
      _link.clear();
      ref.invalidate(myChallengeSubmissionProvider(_id));
      AppToast.success(
        context,
        replacing ? 'Your video link was replaced.' : 'Your video link was saved.',
      );
    } catch (e) {
      // Keep the typed link so the user can fix it or retry (Req 13.5).
      if (mounted) {
        setState(
          () => _linkError = challengeErrorMessage(
            e,
            'Could not save your link. Try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(challengeProvider(_id));
    final challenge = async.valueOrNull;
    final error = async.hasError ? async.error : null;

    Widget body;
    if (error != null && httpStatusOf(error) == 404) {
      body = const _NotFound();
    } else if (challenge == null) {
      body = error != null
          ? ErrorView(
              message: challengeErrorMessage(
                error,
                'Could not load this challenge.',
              ),
              onRetry: () => ref.invalidate(challengeProvider(_id)),
            )
          : const LoadingView();
    } else {
      body = RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _refresh,
        child: ListView(
          physics: const ClampingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
          children: _content(challenge, error),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/challenges'),
        ),
        title: const Text(
          'Challenge',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.4),
        ),
      ),
      body: body,
    );
  }

  List<Widget> _content(Challenge c, Object? error) {
    final open =
        c.status == ChallengeStatus.upcoming ||
        c.status == ChallengeStatus.active;
    const gap = SizedBox(height: 14);

    return [
      // Keep the details on screen when a reload fails (Req 3.6).
      if (error != null) ...[
        InlineErrorBanner(
          message: challengeErrorMessage(error, 'Could not load this challenge.'),
          onRetry: () => ref.invalidate(challengeProvider(_id)),
        ),
        gap,
      ],
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              c.title ?? 'Untitled challenge',
              style: const TextStyle(
                color: challengeInk,
                fontSize: 26,
                height: 1.15,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.7,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: ChallengeStatusPill(status: c.status),
          ),
        ],
      ),
      if (c.ownerName != null && c.ownerName!.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(
          'By ${c.ownerName}',
          style: const TextStyle(color: AppColors.neutral500, fontSize: 14),
        ),
      ],
      const SizedBox(height: 16),
      ChallengeSection(
        title: 'Details',
        child: Column(
          children: [
            _Fact('Prize', Fmt.birr(c.prizeEtb)),
            _Fact('Starts (EAT)', _eat(c.startAt)),
            _Fact('Ends (EAT)', _eat(c.endAt)),
            if (c.graceEndsAt != null)
              _Fact('Winner announced (EAT)', _eat(c.graceEndsAt)),
            _Fact('Participants', groupedNumber(c.participantCount)),
            const SizedBox(height: 6),
            if (c.joined)
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'You have joined this challenge.',
                  style: TextStyle(
                    color: Color(0xFF047857),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            else if (open)
              PrimaryButton(
                label: 'Join challenge',
                loading: _joining,
                onPressed: _join,
              )
            else
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'This challenge is closed to new participants.',
                  style: TextStyle(color: AppColors.neutral500),
                ),
              ),
          ],
        ),
      ),
      gap,
      ChallengeSection(
        title: 'About this challenge',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Paragraph('Description', c.description),
            _Paragraph('Criteria', c.criteria),
            _Paragraph(
              'How the winner is chosen',
              (c.scoringRule ?? '').trim().isEmpty
                  ? defaultScoringRule
                  : c.scoringRule,
            ),
            if (c.status == ChallengeStatus.canceled &&
                (c.cancelReason ?? '').isNotEmpty)
              _Paragraph('Cancellation reason', c.cancelReason),
          ],
        ),
      ),
      if (c.joined) ...[gap, _yourVideo(c)],
      if (c.joined && c.status == ChallengeStatus.gracePeriod) ...[
        gap,
        _RankingSection(challenge: c),
      ],
      if (c.joined && c.status == ChallengeStatus.completed) ...[
        gap,
        _ResultsSection(challenge: c),
      ],
    ];
  }

  Widget _yourVideo(Challenge c) {
    final sub = ref.watch(myChallengeSubmissionProvider(_id));
    final s = sub.valueOrNull;
    final hasSubmission = s != null && (s.url ?? '').isNotEmpty;

    Widget current;
    if (!sub.hasValue) {
      current = sub.hasError
          ? InlineErrorBanner(
              message: challengeErrorMessage(
                sub.error!,
                'Could not load your submission.',
              ),
              onRetry: () =>
                  ref.invalidate(myChallengeSubmissionProvider(_id)),
            )
          : const SizedBox(height: 48, child: LoadingView());
    } else if (!hasSubmission) {
      current = const Text(
        'You have not submitted a video yet.',
        style: TextStyle(color: AppColors.neutral600),
      );
    } else {
      current = _SubmissionView(submission: s);
    }

    Widget action;
    if (c.status == ChallengeStatus.active) {
      final tiktok = ref.watch(tikTokStatusProvider).valueOrNull;
      action = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (tiktok != null && !tiktok.connected) ...[
            const _Notice(
              'Connect your TikTok account before you submit. Only videos '
              'from the connected account count.',
            ),
            const SizedBox(height: 10),
            widget.tikTokCard ?? const TikTokConnectCard(),
            const SizedBox(height: 10),
          ],
          TextField(
            key: const Key('challenge-link-field'),
            controller: _link,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            maxLength: maxChallengeLinkLength,
            autocorrect: false,
            enabled: !_submitting,
            onSubmitted: (_) => _submit(replacing: hasSubmission),
            decoration: InputDecoration(
              labelText: hasSubmission
                  ? 'Replace your TikTok video link'
                  : 'TikTok video link',
              hintText: 'https://www.tiktok.com/@you/video/1234567890',
              errorText: _linkError,
              errorMaxLines: 3,
              counterText: '',
              fillColor: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          PrimaryButton(
            label: hasSubmission ? 'Replace link' : 'Submit link',
            loading: _submitting,
            onPressed: () => _submit(replacing: hasSubmission),
          ),
        ],
      );
    } else if (c.status == ChallengeStatus.upcoming) {
      action = const Text(
        'You can submit your video once the challenge starts.',
        style: TextStyle(color: AppColors.neutral500),
      );
    } else {
      action = const Text(
        'This challenge no longer accepts submissions.',
        style: TextStyle(color: AppColors.neutral500),
      );
    }

    return ChallengeSection(
      title: 'Your video',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          current,
          const Divider(height: 28, color: AppColors.neutral200),
          action,
        ],
      ),
    );
  }
}

class _SubmissionView extends StatelessWidget {
  const _SubmissionView({required this.submission});
  final ChallengeSubmission submission;

  @override
  Widget build(BuildContext context) {
    final s = submission;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinkText(url: s.url, maxLines: 2),
        const SizedBox(height: 4),
        Text(
          'Submitted ${_eat(s.submittedAt)} EAT',
          style: const TextStyle(color: AppColors.neutral500, fontSize: 12.5),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _Metric('Views', groupedNumber(s.currentViews))),
            const SizedBox(width: 8),
            Expanded(child: _Metric('Likes', groupedNumber(s.currentLikes))),
            const SizedBox(width: 8),
            Expanded(
              child: _Metric(
                'Your rank',
                s.rank != null && s.rank! > 0 ? '#${s.rank}' : '—',
              ),
            ),
          ],
        ),
        if (s.disqualified) ...[
          const SizedBox(height: 10),
          _Notice(
            'Disqualified${(s.disqualifyReason ?? '').isNotEmpty ? ': ${s.disqualifyReason}' : '.'}',
            danger: true,
          ),
        ],
        if (s.unavailable) ...[
          const SizedBox(height: 10),
          const _Notice(
            'The video is deleted or private. Its last counts are kept.',
          ),
        ] else if (s.metricsUnavailable) ...[
          const SizedBox(height: 10),
          const _Notice(
            "Today's views and likes could not be collected. The last known "
            'counts are shown.',
          ),
        ],
        if (!s.hasSnapshot && !s.metricsUnavailable) ...[
          const SizedBox(height: 8),
          const Text(
            'Views and likes appear after the first collection.',
            style: TextStyle(color: AppColors.neutral500, fontSize: 12.5),
          ),
        ],
      ],
    );
  }
}

/// Ranking of every non-disqualified Submission, shown only during the
/// Grace_Period.
class _RankingSection extends ConsumerWidget {
  const _RankingSection({required this.challenge});
  final Challenge challenge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = challenge.publicId;
    final ranking = ref.watch(challengeRankingProvider(id));
    final mine = ref
        .watch(myChallengeSubmissionProvider(id))
        .valueOrNull
        ?.publicId;
    final grace = challenge.graceEndsAt;

    return ChallengeSection(
      title: 'Ranking',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'The challenge has ended. The owner is verifying results and the '
            'winner is announced '
            '${grace != null ? 'after ${_eat(grace)} EAT' : 'after 2 days'}.',
            style: const TextStyle(color: AppColors.neutral600),
          ),
          const SizedBox(height: 12),
          _rows(
            ranking,
            mine,
            'Could not load the ranking.',
            () => ref.invalidate(challengeRankingProvider(id)),
            (rows) => rows,
          ),
        ],
      ),
    );
  }
}

/// Final results and the Winner of a COMPLETED challenge.
class _ResultsSection extends ConsumerWidget {
  const _ResultsSection({required this.challenge});
  final Challenge challenge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = challenge.publicId;
    final results = ref.watch(challengeResultsProvider(id));
    final mine = ref
        .watch(myChallengeSubmissionProvider(id))
        .valueOrNull
        ?.publicId;
    final value = results.valueOrNull;
    final winner = value?.winnerName ?? challenge.winnerName;

    return ChallengeSection(
      title: 'Final results',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (value != null) ...[
            Row(
              children: [
                const Icon(
                  Icons.emoji_events,
                  color: AppColors.accent,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    winner != null && winner.isNotEmpty
                        ? 'Winner: $winner'
                        : 'No winner was selected.',
                    style: const TextStyle(
                      color: challengeInk,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          _rows(
            results,
            mine,
            'Could not load the results.',
            () => ref.invalidate(challengeResultsProvider(id)),
            (r) => r.rows,
          ),
        ],
      ),
    );
  }
}

Widget _rows<T>(
  AsyncValue<T> async,
  String? mine,
  String errorText,
  VoidCallback retry,
  List<RankingRow> Function(T) rowsOf,
) {
  final value = async.valueOrNull;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (async.hasError) ...[
        InlineErrorBanner(
          message: challengeErrorMessage(async.error!, errorText),
          onRetry: retry,
        ),
        const SizedBox(height: 10),
      ],
      if (value == null)
        async.hasError
            ? const SizedBox.shrink()
            : const SizedBox(height: 60, child: LoadingView())
      else if (rowsOf(value).isEmpty)
        const Text(
          'No eligible submissions.',
          style: TextStyle(color: AppColors.neutral500),
        )
      else
        for (final r in rowsOf(value))
          _RankRow(
            row: r,
            mine: mine != null && r.submissionPublicId == mine,
          ),
    ],
  );
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.row, required this.mine});
  final RankingRow row;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final r = row;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: mine ? const Color(0xFFEAF3FF) : Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 40,
            child: Text(
              '#${r.rank}',
              style: const TextStyle(
                color: challengeInk,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${r.participantName ?? '—'}${mine ? ' (you)' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: challengeInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (r.winner) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Winner',
                          style: TextStyle(
                            color: Color(0xFF047857),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if ((r.url ?? '').isNotEmpty) ...[
                  const SizedBox(height: 2),
                  LinkText(url: r.url, style: const TextStyle(fontSize: 13)),
                ],
                const SizedBox(height: 4),
                Text(
                  '${groupedNumber(r.views)} views  ·  '
                  '${groupedNumber(r.likes)} likes',
                  style: const TextStyle(
                    color: AppColors.neutral600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) {
    return EmptyView(
      icon: Icons.search_off,
      message:
          'Challenge not found. It does not exist or is no longer open.',
      action: OutlinedButton(
        onPressed: () =>
            context.canPop() ? context.pop() : context.go('/challenges'),
        child: const Text('Back to challenges'),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppColors.neutral500),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: challengeInk,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _Paragraph extends StatelessWidget {
  const _Paragraph(this.label, this.text);
  final String label;
  final String? text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.neutral500,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            (text ?? '').trim().isEmpty ? '—' : text!,
            style: const TextStyle(
              color: challengeInk,
              fontSize: 14.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.neutral500, fontSize: 12),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: challengeInk,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, {this.danger = false});
  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = danger
        ? (const Color(0xFFFEF2F2), const Color(0xFFB91C1C))
        : (const Color(0xFFFFF7ED), const Color(0xFF9A3412));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(text, style: TextStyle(color: fg, fontSize: 13.5)),
    );
  }
}
