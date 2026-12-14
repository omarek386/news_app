import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:news_app/services/news_service.dart';

import '../fixtures/news_fixtures.dart';

void main() {
  group('NewsService', () {
    test('requests top-headlines for given category and parses fixture JSON', () async {
      final adapter = FakeDioAdapter(
        (options) async => jsonResponseBody(sampleNewsResponseJson),
      );
      final dio = Dio()..httpClientAdapter = adapter;
      final service = NewsService(dio: dio);

      expect(service.apiKey1, '');
      expect(service.apiKey2, '');

      final articles = await service.getData(category: 'technology');

      expect(articles, hasLength(2));
      expect(articles.first.title, 'Flutter Testing Deep Dive');
      expect(articles.first.source.name, 'Tech Daily');
      expect(articles[1].description, 'mo description');

      expect(adapter.recordedRequests, hasLength(1));
      final uri = adapter.recordedRequests.single.uri;
      expect(uri.scheme, 'https');
      expect(uri.host, 'newsapi.org');
      expect(uri.path, '/v2/top-headlines');
      expect(uri.queryParameters['country'], 'us');
      expect(uri.queryParameters['category'], 'technology');
      expect(uri.queryParameters['apiKey'], '');
    });

    test('forwards each supported category query parameter', () async {
      final adapter = FakeDioAdapter(
        (options) async => jsonResponseBody(emptyNewsResponseJson),
      );
      final dio = Dio()..httpClientAdapter = adapter;
      final service = NewsService(dio: dio);

      const categories = <String>[
        'general',
        'entertainment',
        'business',
        'health',
        'science',
        'sports',
        'technology',
      ];

      for (final category in categories) {
        final articles = await service.getData(category: category);
        expect(articles, isEmpty);
      }

      expect(
        adapter.recordedRequests
            .map((req) => req.uri.queryParameters['category'])
            .toList(),
        categories,
      );
    });

    test('propagates DioException on non-2xx HTTP responses', () async {
      final adapter = FakeDioAdapter(
        (options) async => jsonResponseBody(errorEnvelopeJson, statusCode: 401),
      );
      final dio = Dio()..httpClientAdapter = adapter;
      final service = NewsService(dio: dio);

      await expectLater(
        () => service.getData(category: 'general'),
        throwsA(isA<DioException>()),
      );
    });

    test('documents bug: HTTP 200 error envelope throws TypeError', () async {
      final adapter = FakeDioAdapter(
        (options) async => jsonResponseBody(errorEnvelopeJson, statusCode: 200),
      );
      final dio = Dio()..httpClientAdapter = adapter;
      final service = NewsService(dio: dio);

      await expectLater(
        () => service.getData(category: 'general'),
        throwsA(isA<TypeError>()),
      );
    });

    test('documents bug: non-Map response body throws TypeError', () async {
      final adapter = FakeDioAdapter(
        (options) async => ResponseBody.fromString(
          '<html>Service Unavailable</html>',
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>['text/html'],
          },
        ),
      );
      final dio = Dio()..httpClientAdapter = adapter;
      final service = NewsService(dio: dio);

      await expectLater(
        () => service.getData(category: 'general'),
        throwsA(isA<TypeError>()),
      );
    });
  });
}
