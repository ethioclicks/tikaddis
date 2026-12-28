import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart'
    show Glados3, ExploreConfig, any, IntAnys;
import 'package:tikaddis/core/format.dart';

const _msPerMinute = 60 * 1000;
const _msPerDay = 24 * 60 * _msPerMinute;
const _eatOffsetMs = 3 * 60 * _msPerMinute;

/// Days since 1970-01-01 for 1900-01-01 and 2101-01-01 (exclusive bound).
const _minDay = -25567;
const _maxDayExclusive = 47847;

String _two(int v) => v.toString().padLeft(2, '0');

/// Converts days since the Unix epoch to a proleptic Gregorian
/// (year, month, day), using Howard Hinnant's `civil_from_days` algorithm.
/// It uses only integer arithmetic, so it does not depend on [DateTime].
(int, int, int) _civilFromDays(int days) {
  final z = days + 719468;
  final era = (z >= 0 ? z : z - 146096) ~/ 146097;
  final doe = z - era * 146097;
  final yoe = (doe - doe ~/ 1460 + doe ~/ 36524 - doe ~/ 146096) ~/ 365;
  final doy = doe - (365 * yoe + yoe ~/ 4 - yoe ~/ 100);
  final mp = (5 * doy + 2) ~/ 153;
  final d = doy - (153 * mp + 2) ~/ 5 + 1;
  final m = mp < 10 ? mp + 3 : mp - 9;
  final y = yoe + era * 400 + (m <= 2 ? 1 : 0);
  return (y, m, d);
}

/// Expected `YYYY-MM-DD HH:mm` in EAT for an instant given as epoch millis.
String _expectedEat(int epochMs) {
  final eatMs = epochMs + _eatOffsetMs;
  final day = (eatMs / _msPerDay).floor();
  final msOfDay = eatMs - day * _msPerDay;
  final minuteOfDay = msOfDay ~/ _msPerMinute;
  final (y, m, d) = _civilFromDays(day);
  return '${y.toString().padLeft(4, '0')}-${_two(m)}-${_two(d)} '
      '${_two(minuteOfDay ~/ 60)}:${_two(minuteOfDay % 60)}';
}

void main() {
  test('oracle sanity: epoch and a known EAT day boundary', () {
    expect(_expectedEat(0), '1970-01-01 03:00');
    // 2024-12-31T21:00:00Z is 2025-01-01 00:00 EAT.
    expect(_expectedEat(1735678800000), '2025-01-01 00:00');
    // 1900-01-01T00:00:00Z (before the epoch).
    expect(_expectedEat(-2208988800000), '1900-01-01 03:00');
  });

  // Feature: influencer-challenges, Property 6: East Africa Time formatting
  // **Validates: Requirements 3.4**
  Glados3<int, int, int>(
    any.intInRange(_minDay, _maxDayExclusive),
    any.intInRange(0, 24 * 60), // minute of the UTC day, covers EAT midnight
    any.intInRange(0, _msPerMinute), // seconds and millis within the minute
    ExploreConfig(numRuns: 200),
  ).test('Property 6: East Africa Time formatting', (day, minute, subMs) {
    final epochMs = day * _msPerDay + minute * _msPerMinute + subMs;
    final expected = _expectedEat(epochMs);

    final utc = DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true);
    final local = DateTime.fromMillisecondsSinceEpoch(epochMs);

    expect(Fmt.eatDateTime(utc), expected, reason: 'UTC input $epochMs');
    expect(Fmt.eatDateTime(local), expected, reason: 'local input $epochMs');
  });
}
