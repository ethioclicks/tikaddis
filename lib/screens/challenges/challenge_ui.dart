import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/models.dart';

const Color challengeInk = Color(0xFF111111);

/// Shown when the backend sends no scoring rule text.
const String defaultScoringRule =
    'Score equals the view count of the video. Ties are broken by like count '
    '(higher first), then by earlier submission date and time.';

/// Mirrors the backend limit; the backend does the real validation.
const int maxChallengeLinkLength = 2048;

/// HTTP status of a dio error, if any.
int? httpStatusOf(Object error) =>
    error is DioException ? error.response?.statusCode : null;

/// Readable message for a failed challenge request. Uses the backend message
/// when one is sent, and a connection message for timeouts and no network.
String challengeErrorMessage(Object error, String fallback) {
  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return 'Cannot connect. Check your internet connection and try again.';
      default:
        break;
    }
    final data = error.response?.data;
    if (data is Map && data['message'] is String) {
      final text = (data['message'] as String)
          .replaceFirst('Cause by:', '')
          .trim();
      if (text.isNotEmpty) return text;
    }
    if (data is String) {
      final text = data.trim();
      if (text.isNotEmpty && !text.contains('<') && text.length <= 300) {
        return text;
      }
    }
    if (error.response?.statusCode == 401) {
      return 'Your session expired. Please sign in again.';
    }
  }
  return fallback;
}

/// Client-side check of a video link before it is sent, or null when fine.
String? challengeLinkProblem(String value) {
  final v = value.trim();
  if (v.isEmpty) return 'Paste the link of your TikTok video.';
  if (v.length > maxChallengeLinkLength) {
    return 'The link must be at most $maxChallengeLinkLength characters.';
  }
  return null;
}

/// Number with thousands separators: 1234567 -> "1,234,567".
String groupedNumber(int n) {
  final s = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}

/// Pill with the challenge status label.
class ChallengeStatusPill extends StatelessWidget {
  const ChallengeStatusPill({super.key, required this.status});
  final ChallengeStatus? status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      ChallengeStatus.active => (
        const Color(0xFFECFDF5),
        const Color(0xFF047857),
      ),
      ChallengeStatus.upcoming => (
        const Color(0xFFEFF6FF),
        const Color(0xFF1D4ED8),
      ),
      ChallengeStatus.gracePeriod => (
        const Color(0xFFFFF7ED),
        AppColors.accentHover,
      ),
      ChallengeStatus.canceled => (
        const Color(0xFFFEF2F2),
        const Color(0xFFB91C1C),
      ),
      ChallengeStatus.completed || null => (
        AppColors.neutral100,
        AppColors.neutral700,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status?.label ?? 'Unknown',
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Inline error line with a retry action, used when content is already on
/// screen and must stay visible (Req 3.6).
class InlineErrorBanner extends StatelessWidget {
  const InlineErrorBanner({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 18, color: Color(0xFFB91C1C)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 13.5),
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

/// White rounded section with a title.
class ChallengeSection extends StatelessWidget {
  const ChallengeSection({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.neutral100,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: challengeInk,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
