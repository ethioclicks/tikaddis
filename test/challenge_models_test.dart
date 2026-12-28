import 'package:flutter_test/flutter_test.dart';
import 'package:tikaddis/core/format.dart';
import 'package:tikaddis/models/models.dart';

void main() {
  group('Fmt.eatDateTime', () {
    test('adds 3 hours to UTC', () {
      expect(
        Fmt.eatDateTime(DateTime.utc(2025, 3, 9, 7, 5)),
        '2025-03-09 10:05',
      );
    });

    test('rolls over to the next EAT day at 21:00 UTC', () {
      expect(
        Fmt.eatDateTime(DateTime.utc(2024, 12, 31, 21, 0)),
        '2025-01-01 00:00',
      );
    });

    test('ignores the zone of a local DateTime', () {
      final utc = DateTime.utc(2025, 6, 1, 12, 30);
      expect(Fmt.eatDateTime(utc.toLocal()), '2025-06-01 15:30');
    });
  });

  group('challenge models', () {
    test('Challenge.fromJson parses status, ids and UTC times', () {
      final c = Challenge.fromJson({
        'publicId': 'ch-1',
        'title': 'Dance',
        'startAt': '2025-03-09T07:00:00Z',
        'endAt': '2025-03-16T07:00:00Z',
        'prizeEtb': 1500.5,
        'status': 'GRACE_PERIOD',
        'participantCount': 4,
        'joined': true,
      });
      expect(c.publicId, 'ch-1');
      expect(c.status, ChallengeStatus.gracePeriod);
      expect(c.startAt, DateTime.utc(2025, 3, 9, 7));
      expect(c.startAt!.isUtc, isTrue);
      expect(c.prizeEtb, 1500.5);
      expect(c.participantCount, 4);
      expect(c.joined, isTrue);
    });

    test('unknown status and missing fields fall back safely', () {
      final c = Challenge.fromJson({'publicId': 'x', 'status': 'NEW'});
      expect(c.status, isNull);
      expect(c.startAt, isNull);
      expect(c.participantCount, 0);
    });

    test('ChallengeSubmission.fromJson parses counts beyond 32 bits', () {
      final s = ChallengeSubmission.fromJson({
        'publicId': 's-1',
        'url': 'https://www.tiktok.com/@a/video/1',
        'currentViews': 999999999999,
        'currentLikes': 12,
        'hasSnapshot': true,
        'rank': 2,
      });
      expect(s.currentViews, 999999999999);
      expect(s.hasSnapshot, isTrue);
      expect(s.rank, 2);
    });

    test('DailyReport.fromJson parses rows with signed changes', () {
      final r = DailyReport.fromJson({
        'challengePublicId': 'ch-1',
        'reportDate': '2025-03-10',
        'rows': [
          {
            'rank': 1,
            'participantName': 'Abebe',
            'views': 100,
            'likes': 10,
            'viewsChange': -5,
            'likesChange': 0,
            'metricsUnavailable': true,
          },
        ],
      });
      expect(r.isEmpty, isFalse);
      expect(r.rows.single.viewsChange, -5);
      expect(r.rows.single.metricsUnavailable, isTrue);
      expect(const DailyReport().isEmpty, isTrue);
    });
  });
}
