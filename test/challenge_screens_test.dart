import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tikaddis/core/api_service.dart';
import 'package:tikaddis/models/models.dart';
import 'package:tikaddis/providers/auth_provider.dart';
import 'package:tikaddis/screens/challenges/challenge_detail_screen.dart';
import 'package:tikaddis/screens/challenges/challenges_screen.dart';
import 'package:tikaddis/screens/challenges/tiktok_connect_card.dart';

/// Answers `"METHOD path"` with a canned JSON body and records requests.
/// Routes can be changed between requests.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.routes);
  final Map<String, (int, Object?)> routes;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, body) =
        routes['${options.method} ${options.path}'] ??
        (404, {'message': 'Not found'});
    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _base = '/user/challenge/secure';

Map<String, Object?> _challenge(
  String status, {
  bool joined = false,
  String? winnerName,
}) => {
  'publicId': 'c1',
  'title': 'Dance challenge',
  'description': 'Make a dance video',
  'criteria': 'Use our song',
  'startAt': '2030-01-01T09:00:00Z',
  'endAt': '2030-01-10T21:30:00Z',
  'prizeEtb': 5000,
  'status': status,
  'participantCount': 3,
  'joined': joined,
  'winnerName': winnerName,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({'pid': 'me'}));

  Future<_Adapter> pumpScreen(
    WidgetTester tester,
    Widget screen,
    Map<String, (int, Object?)> routes,
  ) async {
    // Tall surface so every lazily built section is on screen.
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = ApiService();
    final adapter = _Adapter(routes);
    api.dio.httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiServiceProvider.overrideWithValue(api)],
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
    return adapter;
  }

  /// Lets the toast timer run out so no timer is pending at the end.
  Future<void> settleToasts(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  group('TikTok connect URL checks', () {
    test('accepts https tiktok.com and its subdomains only', () {
      expect(isTikTokAuthUrl('https://www.tiktok.com/v2/auth/authorize/?a=1'),
          isTrue);
      expect(isTikTokAuthUrl('https://tiktok.com/auth'), isTrue);
      expect(isTikTokAuthUrl('  https://WWW.TikTok.com/x  '), isTrue);
      expect(isTikTokAuthUrl('http://www.tiktok.com/auth'), isFalse);
      expect(isTikTokAuthUrl('https://evil.com/?r=tiktok.com'), isFalse);
      expect(isTikTokAuthUrl('https://nottiktok.com/auth'), isFalse);
      expect(isTikTokAuthUrl('https://tiktok.com.evil.com/auth'), isFalse);
      expect(isTikTokAuthUrl('https://user:pw@www.tiktok.com/auth'), isFalse);
      expect(isTikTokAuthUrl('https://www.tiktok.com@evil.com/'), isFalse);
      expect(isTikTokAuthUrl('https://www.tiktok.com:8443/auth'), isFalse);
      expect(isTikTokAuthUrl('javascript:alert(1)'), isFalse);
      expect(isTikTokAuthUrl(''), isFalse);
      expect(isTikTokAuthUrl(null), isFalse);
    });

    test('reads the URL from a string or an object', () {
      expect(connectUrlFrom('https://www.tiktok.com/a'), 'https://www.tiktok.com/a');
      expect(connectUrlFrom({'url': 'https://www.tiktok.com/b'}),
          'https://www.tiktok.com/b');
      expect(connectUrlFrom({'other': 1}), isNull);
      expect(connectUrlFrom(42), isNull);
    });
  });

  test('results take the winner name or the row flagged winner', () {
    final a = ChallengeResults.fromJson({
      'winnerName': 'Abebe',
      'finalRanking': [
        {'rank': 1, 'participantName': 'Abebe'},
      ],
    });
    expect(a.winnerName, 'Abebe');
    expect(a.rows, hasLength(1));
    final b = ChallengeResults.fromJson([
      {'rank': 1, 'participantName': 'Sara', 'winner': true},
    ]);
    expect(b.winnerName, 'Sara');
    expect(ChallengeResults.fromJson(const []).winnerName, isNull);
  });

  group('ChallengesScreen', () {
    testWidgets('shows the empty-list message', (tester) async {
      await pumpScreen(tester, const ChallengesScreen(tikTokCard: SizedBox()), {
        'GET $_base/list-open': (200, {'content': [], 'totalElements': 0}),
      });
      expect(find.textContaining('No challenges are available'), findsOneWidget);
    });

    testWidgets('shows a load error with retry, then the list in EAT',
        (tester) async {
      final adapter = await pumpScreen(
        tester,
        const ChallengesScreen(tikTokCard: SizedBox()),
        {'GET $_base/list-open': (500, {'message': 'Server down'})},
      );
      expect(find.text('Server down'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      adapter.routes['GET $_base/list-open'] = (
        200,
        {
          'content': [_challenge('UPCOMING')],
        },
      );
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Dance challenge'), findsOneWidget);
      expect(find.text('Starts 2030-01-01 12:00 EAT'), findsOneWidget);
      expect(find.text('Ends 2030-01-11 00:30 EAT'), findsOneWidget);
      expect(find.text('ETB 5000'), findsOneWidget);
    });
  });

  group('ChallengeDetailScreen', () {
    const screen = ChallengeDetailScreen(
      challengeId: 'c1',
      tikTokCard: SizedBox(),
    );

    testWidgets('404 shows the not-found view', (tester) async {
      await pumpScreen(tester, screen, {});
      expect(find.textContaining('Challenge not found'), findsOneWidget);
      expect(find.text('Dance challenge'), findsNothing);
    });

    testWidgets('join is offered for an open challenge and posts the join',
        (tester) async {
      final adapter = await pumpScreen(tester, screen, {
        'GET $_base/get-challenge/c1': (200, _challenge('UPCOMING')),
        'POST $_base/join-challenge/c1': (200, {'joined': true}),
      });
      expect(find.text('Starts (EAT)'), findsOneWidget);
      expect(find.text('2030-01-01 12:00'), findsOneWidget);
      adapter.routes['GET $_base/get-challenge/c1'] = (
        200,
        _challenge('UPCOMING', joined: true),
      );
      await tester.tap(find.text('Join challenge'));
      await tester.pumpAndSettle();
      expect(
        adapter.requests.where(
          (r) => r.method == 'POST' && r.path == '$_base/join-challenge/c1',
        ),
        hasLength(1),
      );
      expect(find.text('You have joined this challenge.'), findsOneWidget);
      expect(find.text('Join challenge'), findsNothing);
      // Joined but not started: no submit form yet.
      expect(find.byKey(const Key('challenge-link-field')), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('no join for a closed challenge the user has not joined',
        (tester) async {
      await pumpScreen(tester, screen, {
        'GET $_base/get-challenge/c1': (200, _challenge('GRACE_PERIOD')),
      });
      expect(find.text('Join challenge'), findsNothing);
      expect(
        find.text('This challenge is closed to new participants.'),
        findsOneWidget,
      );
      expect(find.text('Ranking'), findsNothing);
    });

    testWidgets('a failed submit keeps the typed link and shows the error',
        (tester) async {
      await pumpScreen(tester, screen, {
        'GET $_base/get-challenge/c1': (200, _challenge('ACTIVE', joined: true)),
        'GET /user/tiktok/secure/status': (200, {'connected': true}),
        'POST $_base/submit-link/c1': (
          409,
          {'message': 'This link is already submitted.'},
        ),
      });
      expect(find.text('You have not submitted a video yet.'), findsOneWidget);
      const link = 'https://www.tiktok.com/@me/video/123';
      await tester.enterText(find.byKey(const Key('challenge-link-field')), link);
      await tester.tap(find.text('Submit link'));
      await tester.pumpAndSettle();
      expect(find.text('This link is already submitted.'), findsOneWidget);
      expect(find.text(link), findsOneWidget);
    });

    testWidgets('grace period shows own metrics and the ranking',
        (tester) async {
      await pumpScreen(tester, screen, {
        'GET $_base/get-challenge/c1': (
          200,
          _challenge('GRACE_PERIOD', joined: true),
        ),
        'GET $_base/my-submission/c1': (
          200,
          {
            'publicId': 's1',
            'url': 'https://www.tiktok.com/@me/video/1',
            'currentViews': 1500,
            'currentLikes': 20,
            'hasSnapshot': true,
            'rank': 2,
          },
        ),
        'GET $_base/ranking/c1': (
          200,
          [
            {'rank': 1, 'submissionPublicId': 's2', 'participantName': 'Sara', 'views': 3000, 'likes': 5},
            {'rank': 2, 'submissionPublicId': 's1', 'participantName': 'Me', 'views': 1500, 'likes': 20},
          ],
        ),
      });
      expect(find.text('1,500'), findsOneWidget);
      expect(find.text('#2'), findsWidgets);
      expect(find.text('Ranking'), findsOneWidget);
      expect(find.text('Sara'), findsOneWidget);
      expect(find.text('Me (you)'), findsOneWidget);
      expect(find.byKey(const Key('challenge-link-field')), findsNothing);
      expect(find.text('Final results'), findsNothing);
    });

    testWidgets('completed challenge shows the winner and final results',
        (tester) async {
      final adapter = await pumpScreen(tester, screen, {
        'GET $_base/get-challenge/c1': (
          200,
          _challenge('COMPLETED', joined: true),
        ),
        'GET $_base/my-submission/c1': (200, {'publicId': 's1', 'url': 'x'}),
        'GET $_base/results/c1': (
          200,
          {
            'winnerName': 'Sara',
            'rows': [
              {'rank': 1, 'submissionPublicId': 's2', 'participantName': 'Sara', 'winner': true},
            ],
          },
        ),
      });
      expect(find.text('Final results'), findsOneWidget);
      expect(find.text('Winner: Sara'), findsOneWidget);
      expect(find.text('Winner'), findsOneWidget);
      expect(find.text('Ranking'), findsNothing);
      expect(
        adapter.requests.any((r) => r.path == '$_base/ranking/c1'),
        isFalse,
      );
    });
  });

  group('TikTokConnectCard', () {
    Widget card(List<Uri> opened) => Scaffold(
      body: TikTokConnectCard(
        launcher: (uri) async {
          opened.add(uri);
          return true;
        },
      ),
    );

    testWidgets('opens a TikTok connect URL', (tester) async {
      final opened = <Uri>[];
      await pumpScreen(tester, card(opened), {
        'GET /user/tiktok/secure/status': (200, {'connected': false}),
        'GET /user/tiktok/secure/connect-url': (
          200,
          {'url': 'https://www.tiktok.com/v2/auth/authorize/?state=s'},
        ),
      });
      await tester.tap(find.text('Connect TikTok'));
      await tester.pumpAndSettle();
      expect(opened.single.host, 'www.tiktok.com');
    });

    testWidgets('does not open a URL that is not on tiktok.com',
        (tester) async {
      final opened = <Uri>[];
      await pumpScreen(tester, card(opened), {
        'GET /user/tiktok/secure/status': (200, {'connected': false}),
        'GET /user/tiktok/secure/connect-url': (
          200,
          'https://evil.example/tiktok.com',
        ),
      });
      await tester.tap(find.text('Connect TikTok'));
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      expect(find.textContaining('not a TikTok link'), findsOneWidget);
    });

    testWidgets('shows the connected account', (tester) async {
      await pumpScreen(tester, card([]), {
        'GET /user/tiktok/secure/status': (
          200,
          {'connected': true, 'displayName': 'dancer'},
        ),
      });
      expect(find.textContaining('Connected as dancer'), findsOneWidget);
      expect(find.text('Disconnect'), findsOneWidget);
    });
  });
}
