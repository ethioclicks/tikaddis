import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tikaddis/core/api_service.dart';
import 'package:tikaddis/providers/auth_provider.dart';
import 'package:tikaddis/providers/data_providers.dart';

/// Answers each path with a canned JSON body and records the requests.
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
    final (status, body) = routes[options.path] ?? (404, {'message': 'x'});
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({'pid': 'owner'}));

  const base = '/user/challenge/secure';

  (ProviderContainer, _Adapter) setup(Map<String, (int, Object?)> routes) {
    final api = ApiService();
    final adapter = _Adapter(routes);
    api.dio.httpClientAdapter = adapter;
    final container = ProviderContainer(
      overrides: [apiServiceProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
    return (container, adapter);
  }

  test('dio waits at most 30 seconds for a response', () {
    expect(ApiService().dio.options.receiveTimeout, const Duration(seconds: 30));
  });

  test('challenge providers call the member endpoints without pid headers',
      () async {
    final (c, adapter) = setup({
      '$base/list-open': (
        200,
        {
          'content': [
            {'publicId': 'c1', 'title': 'Dance', 'status': 'ACTIVE'},
          ],
          'totalElements': 1,
        },
      ),
      '$base/get-challenge/c1': (200, {'publicId': 'c1', 'joined': true}),
      '$base/my-submission/c1': (200, {'publicId': 's1', 'rank': 2}),
      '$base/ranking/c1': (
        200,
        [
          {'rank': 1, 'views': 10},
        ],
      ),
      '/user/tiktok/secure/status': (
        200,
        {'connected': true, 'displayName': 'me'},
      ),
    });

    final open = await c.read(openChallengesProvider.future);
    expect(open.single.title, 'Dance');
    expect((await c.read(challengeProvider('c1').future)).joined, isTrue);
    expect((await c.read(myChallengeSubmissionProvider('c1').future))?.rank, 2);
    expect(
      (await c.read(challengeRankingProvider('c1').future)).single.views,
      10,
    );
    final status = await c.read(tikTokStatusProvider.future);
    expect(status.connected, isTrue);
    expect(status.displayName, 'me');

    expect(adapter.requests, hasLength(5));
    for (final r in adapter.requests) {
      expect(r.headers.containsKey('pid'), isFalse);
      expect(r.headers.containsKey('userPublicId'), isFalse);
    }
    expect(adapter.requests.first.queryParameters, {'page': 0, 'size': 20});
  });

  test('missing submission is null; ranking accepts an object with rows',
      () async {
    final (c, _) = setup({
      '$base/ranking/c1': (
        200,
        {
          'rows': [
            {'rank': 1},
            {'rank': 2},
          ],
        },
      ),
    });
    expect(await c.read(myChallengeSubmissionProvider('c1').future), isNull);
    expect(await c.read(challengeRankingProvider('c1').future), hasLength(2));
  });
}
