// Widget smoke tests and date-formatting tests for Newsify (`news_app`).
//
// Note on toolchain scope: `pubspec.yaml` pins `skeletonizer: ^1.4.3`, which
// fails to compile on Flutter 3.32+ / 3.50.0 because `SkeletonizerCanvas` and
// `UnitingCanvas` do not implement `Canvas.clipRSuperellipse` /
// `Canvas.drawRSuperellipse` (documented in `docs/deep-review.md`).
// Because application code and `pubspec.yaml` are intentionally left untouched,
// these tests cover all UI screens, widgets, and navigation helpers that do not
// transitively import `package:skeletonizer/skeletonizer.dart`.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:news_app/Routers/routes.dart';
import 'package:news_app/extensions/navigation.dart';
import 'package:news_app/logic/news_cubit.dart';
import 'package:news_app/models/articles.dart';
import 'package:news_app/models/source.dart';
import 'package:news_app/presentation/screens/details_screen.dart';
import 'package:news_app/presentation/screens/splash_screen.dart';
import 'package:news_app/presentation/widgets/author_details.dart';
import 'package:news_app/presentation/widgets/category_list_widget.dart';
import 'package:news_app/presentation/widgets/title_image.dart';

import 'fixtures/news_fixtures.dart';

Widget _wrapWithScreenUtil(Widget child, {Map<String, WidgetBuilder>? routes}) {
  return ScreenUtilInit(
    designSize: const Size(360, 690),
    minTextAdapt: true,
    splitScreenMode: true,
    builder: (_, __) => MaterialApp(
      home: routes == null ? child : null,
      initialRoute: routes != null ? Routes.splash : null,
      routes: routes ?? const <String, WidgetBuilder>{},
    ),
  );
}

Article _makeArticle({
  String publishedAt = '2026-12-14T15:45:00Z',
  String author = 'Jane Doe',
  String title = 'Flutter Testing Deep Dive',
  String description = 'Deterministic widget tests without live network.',
  String urlToImage = 'https://example.com/images/header.png',
  String content = 'Unused full article content.',
}) {
  return Article(
    source: Source(id: 'tech-daily', name: 'Tech Daily'),
    author: author,
    title: title,
    description: description,
    url: 'https://example.com/articles/1',
    urlToImage: urlToImage,
    publishedAt: publishedAt,
    content: content,
  );
}

void main() {
  late FakeHttpOverrides fakeHttp;
  HttpOverrides? previousOverrides;

  setUpAll(() {
    previousOverrides = HttpOverrides.current;
    fakeHttp = FakeHttpOverrides();
    HttpOverrides.global = fakeHttp;
  });

  setUp(() {
    fakeHttp
      ..newsJson = sampleNewsResponseJson
      ..newsStatusCode = 200
      ..failImages = false
      ..throwOnNewsRequest = false
      ..requestedUris.clear();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  });

  tearDownAll(() {
    HttpOverrides.global = previousOverrides;
  });

  group('DetailsScreen & publishedAt date formatting', () {
    testWidgets('renders formatted YYYY-MM-DD date and article metadata',
        (WidgetTester tester) async {
      final article = _makeArticle();

      await tester.pumpWidget(
        _wrapWithScreenUtil(DetailsScreen(article: article)),
      );
      await tester.pump();

      expect(find.text('Details Screen'), findsOneWidget);
      expect(find.text('Updated: 2026-12-14'), findsOneWidget);
      expect(find.text('Jane Doe'), findsOneWidget);
      expect(find.text('Flutter Testing Deep Dive'), findsOneWidget);
      expect(
        find.text('Deterministic widget tests without live network.'),
        findsOneWidget,
      );
      expect(find.byType(TitleImage), findsOneWidget);
      expect(find.byType(AuthorDetails), findsOneWidget);
      // Documented observation: Article.content is parsed but not rendered.
      expect(find.text('Unused full article content.'), findsNothing);
    });

    testWidgets(
        'documents bug: empty publishedAt throws RangeError via substring(0, 10)',
        (WidgetTester tester) async {
      final article = _makeArticle(publishedAt: '');

      await tester.pumpWidget(
        _wrapWithScreenUtil(DetailsScreen(article: article)),
      );

      final exception = tester.takeException();
      expect(exception, isA<RangeError>());
    });

    testWidgets(
        'documents bug: short publishedAt (< 10 chars) throws RangeError',
        (WidgetTester tester) async {
      final article = _makeArticle(publishedAt: '2026-12');

      await tester.pumpWidget(
        _wrapWithScreenUtil(DetailsScreen(article: article)),
      );

      final exception = tester.takeException();
      expect(exception, isA<RangeError>());
    });
  });

  group('AuthorDetails & TitleImage widget smoke tests', () {
    testWidgets('AuthorDetails renders author text and ClipOval network image',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrapWithScreenUtil(
          Scaffold(body: AuthorDetails(article: _makeArticle())),
        ),
      );
      await tester.pump();

      expect(find.text('Jane Doe'), findsOneWidget);
      expect(find.byType(ClipOval), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets(
        'documents bug: AuthorDetails shows infinite CircularProgressIndicator on image error',
        (WidgetTester tester) async {
      fakeHttp.failImages = true;

      await tester.pumpWidget(
        _wrapWithScreenUtil(
          Scaffold(body: AuthorDetails(article: _makeArticle())),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('TitleImage renders ClipRRect with BoxFit.fill Image.network',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrapWithScreenUtil(
          const Scaffold(
            body: TitleImage(urlToImage: 'https://example.com/hero.png'),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ClipRRect), findsOneWidget);
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.fit, BoxFit.fill);
    });
  });

  group('CategoryListWidget smoke & selection tests', () {
    testWidgets('highlights active category and updates NewsCubit on tap',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 690);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final cubit = NewsCubit();

      await tester.pumpWidget(
        BlocProvider<NewsCubit>.value(
          value: cubit,
          child: _wrapWithScreenUtil(
            const Scaffold(body: CategoryListWidget()),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('general'), findsOneWidget);
      expect(find.text('entertainment'), findsOneWidget);

      final generalBtn = tester.widget<MaterialButton>(
        find.ancestor(
          of: find.text('general'),
          matching: find.byType(MaterialButton),
        ),
      );
      final entertainmentBtn = tester.widget<MaterialButton>(
        find.ancestor(
          of: find.text('entertainment'),
          matching: find.byType(MaterialButton),
        ),
      );
      expect(generalBtn.color, Colors.blue);
      expect(entertainmentBtn.color, Colors.white);

      await tester.scrollUntilVisible(
        find.text('business'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();

      await tester.tap(find.text('business'));
      // Flush Dio's async request timers triggered by cubit.getNews().
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(cubit.selectedCategory, 'business');
      expect(cubit.selectedLogo, 'assets/business.json');
      expect(cubit.state, isA<NewsLoaded>());
      expect(cubit.newsList, hasLength(2));

      await cubit.close();
    });
  });

  group('SplashScreen & Navigation smoke tests', () {
    testWidgets(
        'SplashScreen displays splash asset and navigates to homeScreen after 3s',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrapWithScreenUtil(
          const SizedBox.shrink(),
          routes: <String, WidgetBuilder>{
            Routes.splash: (_) => const SplashScreen(),
            Routes.homeScreen: (_) => const Scaffold(body: Text('Home Stub')),
          },
        ),
      );

      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Home Stub'), findsNothing);

      // Advance past the 3-second Future.delayed navigation timer.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('Home Stub'), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);
    });

    testWidgets('Routes constants and Navigation BuildContext extension work',
        (WidgetTester tester) async {
      expect(Routes.homeScreen, '/');
      expect(Routes.details, '/details');
      expect(Routes.splash, '/splash');

      late BuildContext capturedContext;
      await tester.pumpWidget(
        MaterialApp(
          initialRoute: '/first',
          routes: <String, WidgetBuilder>{
            '/first': (context) {
              capturedContext = context;
              return const Scaffold(body: Text('First Page'));
            },
            '/second': (context) => const Scaffold(body: Text('Second Page')),
          },
        ),
      );

      expect(find.text('First Page'), findsOneWidget);

      capturedContext.pushNamed('/second');
      await tester.pumpAndSettle();
      expect(find.text('Second Page'), findsOneWidget);

      capturedContext.pop();
      await tester.pumpAndSettle();
      expect(find.text('First Page'), findsOneWidget);
    });
  });
}
