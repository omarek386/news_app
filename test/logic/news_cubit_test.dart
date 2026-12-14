import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:news_app/logic/news_cubit.dart';

import '../fixtures/news_fixtures.dart';

void main() {
  group('NewsCubit initial configuration & setters', () {
    late NewsCubit cubit;

    setUp(() {
      cubit = NewsCubit();
    });

    tearDown(() async {
      await cubit.close();
    });

    test('starts in NewsInitial with expected defaults and 7 aligned categories/logos', () {
      expect(cubit.state, isA<NewsInitial>());
      expect(cubit.newsList, isEmpty);
      expect(cubit.selectedCategory, 'general');
      expect(cubit.selectedLogo, 'assets/genral.json');

      expect(cubit.categories, const <String>[
        'general',
        'entertainment',
        'business',
        'health',
        'science',
        'sports',
        'technology',
      ]);
      expect(cubit.logo, hasLength(cubit.categories.length));

      // Verify every configured Lottie asset path actually exists in assets/.
      for (final assetPath in cubit.logo) {
        expect(
          File(assetPath).existsSync(),
          isTrue,
          reason: 'Expected asset "$assetPath" to exist on disk',
        );
      }
    });

    test('selectCategory and setSelectedLogo mutate fields without emitting state', () async {
      final emitted = <NewsState>[];
      final sub = cubit.stream.listen(emitted.add);

      cubit.selectCategory = 'sports';
      cubit.setSelectedLogo = 'assets/sports.json';
      await Future<void>.delayed(Duration.zero);

      expect(cubit.selectedCategory, 'sports');
      expect(cubit.selectedLogo, 'assets/sports.json');
      expect(emitted, isEmpty);

      await sub.cancel();
    });

    test('documents observation: NewsState subclasses do not implement value equality', () {
      expect(NewsError(message: 'boom') == NewsError(message: 'boom'), isFalse);
      expect(NewsLoaded() == NewsLoaded(), isFalse);
    });
  });

  group('NewsCubit.getNews() state transitions (offline HttpOverrides)', () {
    test('emits NewsLoading then NewsLoaded and populates newsList from fixture JSON', () async {
      final fakeHttp = FakeHttpOverrides(newsJson: sampleNewsResponseJson);

      await HttpOverrides.runZoned(() async {
        final cubit = NewsCubit();
        final emitted = <NewsState>[];
        final done = Completer<void>();

        final sub = cubit.stream.listen((state) {
          emitted.add(state);
          if (state is NewsLoaded || state is NewsError) {
            if (!done.isCompleted) done.complete();
          }
        });

        cubit.selectCategory = 'science';
        cubit.getNews();
        await done.future.timeout(const Duration(seconds: 5));

        expect(emitted, hasLength(2));
        expect(emitted[0], isA<NewsLoading>());
        expect(emitted[1], isA<NewsLoaded>());
        expect(cubit.newsList, hasLength(2));
        expect(cubit.newsList.first.title, 'Flutter Testing Deep Dive');

        expect(fakeHttp.requestedUris, hasLength(1));
        expect(
          fakeHttp.requestedUris.single.queryParameters['category'],
          'science',
        );

        await sub.cancel();
        await cubit.close();
      }, createHttpClient: fakeHttp.createHttpClient);
    });

    test('emits NewsLoading then NewsError on HTTP failure', () async {
      final fakeHttp = FakeHttpOverrides(
        newsJson: errorEnvelopeJson,
        newsStatusCode: 500,
      );

      await HttpOverrides.runZoned(() async {
        final cubit = NewsCubit();
        final emitted = <NewsState>[];
        final done = Completer<void>();

        final sub = cubit.stream.listen((state) {
          emitted.add(state);
          if (state is NewsLoaded || state is NewsError) {
            if (!done.isCompleted) done.complete();
          }
        });

        cubit.getNews();
        await done.future.timeout(const Duration(seconds: 5));

        expect(emitted, hasLength(2));
        expect(emitted[0], isA<NewsLoading>());
        expect(emitted[1], isA<NewsError>());
        expect((emitted[1] as NewsError).message, isNotEmpty);

        await sub.cancel();
        await cubit.close();
      }, createHttpClient: fakeHttp.createHttpClient);
    });

    test('emits NewsError on offline socket exception and retains prior newsList', () async {
      final successHttp = FakeHttpOverrides(newsJson: sampleNewsResponseJson);
      final offlineHttp = FakeHttpOverrides(throwOnNewsRequest: true);
      final cubit = NewsCubit();

      // First fetch succeeds.
      await HttpOverrides.runZoned(() async {
        final loaded = Completer<void>();
        final sub = cubit.stream.listen((state) {
          if (state is NewsLoaded && !loaded.isCompleted) loaded.complete();
        });
        cubit.getNews();
        await loaded.future.timeout(const Duration(seconds: 5));
        await sub.cancel();
      }, createHttpClient: successHttp.createHttpClient);

      expect(cubit.newsList, hasLength(2));

      // Second fetch fails offline: error emitted, stale newsList retained.
      await HttpOverrides.runZoned(() async {
        final errored = Completer<NewsError>();
        final sub = cubit.stream.listen((state) {
          if (state is NewsError && !errored.isCompleted) {
            errored.complete(state);
          }
        });
        cubit.selectCategory = 'business';
        cubit.getNews();
        final errorState =
            await errored.future.timeout(const Duration(seconds: 5));
        expect(errorState.message, contains('Simulated offline failure'));
        expect(cubit.newsList, hasLength(2));
        await sub.cancel();
      }, createHttpClient: offlineHttp.createHttpClient);

      await cubit.close();
    });
  });
}
