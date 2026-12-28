import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../providers/data_providers.dart';
import 'challenge_ui.dart';
import 'tiktok_connect_card.dart';

/// Open TikTok challenges (UPCOMING and ACTIVE) the influencer can join,
/// with the TikTok connection card on top. Times are East Africa Time.
class ChallengesScreen extends ConsumerWidget {
  const ChallengesScreen({super.key, this.tikTokCard});

  /// Replaces the TikTok card (tests).
  final Widget? tikTokCard;

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(openChallengesProvider);
    ref.invalidate(tikTokStatusProvider);
    try {
      await ref.read(openChallengesProvider.future);
    } catch (_) {
      // The error banner or view takes over.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challenges = ref.watch(openChallengesProvider);
    final items = challenges.valueOrNull;
    final error = challenges.hasError ? challenges.error : null;

    final List<Widget> list;
    if (items == null) {
      list = [
        if (error != null)
          SizedBox(
            height: 320,
            child: ErrorView(
              message: challengeErrorMessage(
                error,
                'Could not load challenges.',
              ),
              onRetry: () => ref.invalidate(openChallengesProvider),
            ),
          )
        else
          const Padding(padding: EdgeInsets.only(top: 48), child: LoadingView()),
      ];
    } else {
      list = [
        // Keep the list on screen when a reload fails (Req 3.6).
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InlineErrorBanner(
              message: challengeErrorMessage(
                error,
                'Could not load challenges.',
              ),
              onRetry: () => ref.invalidate(openChallengesProvider),
            ),
          ),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: EmptyView(
              icon: Icons.emoji_events_outlined,
              message:
                  'No challenges are available right now. Check back later.',
            ),
          )
        else
          for (final c in items) ...[
            _ChallengeCard(challenge: c),
            const SizedBox(height: 12),
          ],
      ];
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/browse'),
        ),
        title: const Text(
          'Challenges',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.4),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => _refresh(ref),
        child: ListView(
          physics: const ClampingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            const Text(
              'Open TikTok challenges you can join. Times are East Africa '
              'Time (EAT).',
              style: TextStyle(color: AppColors.neutral500, fontSize: 14),
            ),
            const SizedBox(height: 16),
            tikTokCard ?? const TikTokConnectCard(),
            const SizedBox(height: 20),
            ...list,
          ],
        ),
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({required this.challenge});
  final Challenge challenge;

  @override
  Widget build(BuildContext context) {
    final c = challenge;
    String eat(DateTime? d) => d == null ? '—' : Fmt.eatDateTime(d);

    Widget fact(IconData icon, String text) => Row(
      children: [
        Icon(icon, size: 15, color: AppColors.neutral500),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.neutral600, fontSize: 13),
          ),
        ),
      ],
    );

    return Material(
      color: AppColors.neutral100,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: c.publicId.isEmpty
            ? null
            : () => context.push(
                '/challenge/${Uri.encodeComponent(c.publicId)}',
              ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      c.title ?? 'Untitled challenge',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: challengeInk,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ChallengeStatusPill(status: c.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                Fmt.birr(c.prizeEtb),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              fact(Icons.play_arrow_rounded, 'Starts ${eat(c.startAt)} EAT'),
              const SizedBox(height: 4),
              fact(Icons.flag_outlined, 'Ends ${eat(c.endAt)} EAT'),
              const SizedBox(height: 4),
              fact(
                Icons.group_outlined,
                '${groupedNumber(c.participantCount)} joined'
                '${c.joined ? '  ·  You joined' : ''}',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
