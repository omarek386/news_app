# Deep Code Review — `news_app` (Newsify)

> **Scope & Method:** Factual, line-by-line static and test-backed review of every Dart source file under `lib/` (20 files), platform manifests/entitlements, dependency/build configuration, and test setup in `omarek386/news_app`. Application source code under `lib/` and `pubspec.yaml` was **not** modified. All remediation items are explicitly labeled as **Suggestions**.
>
> **Companion Document:** Builds upon the summary notes in [`docs/code-review.md`](code-review.md) with deeper architectural, API, security, serialization, caching/offline, UI/accessibility, performance, and toolchain verification findings.

---

## 1. File-by-File Inventory

| File | Role | Key Factual Observations |
| :--- | :--- | :--- |
| `lib/main.dart` | Entry point, `ScreenUtilInit`, `MaterialApp` | `main()` is marked `async` without any `await` (`L6`); `title: 'Flutter Demo'` (`L24`); `initialRoute: Routes.splash` (`L32`); `ThemeData` defines only a light `ColorScheme.fromSeed` (`L26–L29`) with no `darkTheme`. |
| `lib/Routers/routes.dart` | Named route constants | PascalCase directory `Routers/`; defines `homeScreen = '/'`, `details = '/details'`, `splash = '/splash'` (`L2–L4`). |
| `lib/Routers/app_router.dart` | Route factory & `BlocProvider` wiring | Stores mutable `NewsCubit newsCubit = NewsCubit()` field (`L12`) and passes it to `BlocProvider(create: ...)` (`L17–L18`); unchecked cast `settings.arguments as Article` (`L20`). |
| `lib/extensions/navigation.dart` | `BuildContext` navigation helpers | Defines `pushReplacementNamed`, `pushNamed`, `pushNamedAndRemoveUntil`, `pop`; only `pushReplacementNamed` is called (`splash_screen.dart:18`). |
| `lib/logic/news_cubit.dart` | State management (`Cubit<NewsState>`) | Mutable `newsList`, `categories` (7), `logo` (7), `selectedLogo`, `selectedCategory` held on the Cubit (`L13–L33`); `getNews()` returns `void` (`L43`), instantiates `NewsService(dio: Dio())` per call (`L47`), has no `isClosed` guard or request cancellation, and emits raw `e.toString()` (`L50`). |
| `lib/logic/news_state.dart` | `NewsState` hierarchy (`part of`) | `abstract class NewsState` (`L4`, not `sealed`); `NewsLoaded` carries no data payload (`L10–L12`); no value equality (`==`/`hashCode`). |
| `lib/services/news_service.dart` | HTTP client for NewsAPI v2 | Non-`final` `Dio dio` (`L7`); empty `apiKey1` and unused `apiKey2` (`L8–L9`); raw string interpolation for query params (`L13`); no timeouts, status checks, or `CancelToken`. |
| `lib/models/news.dart` | Top-level API response model | Mutable fields (`L7–L9`); unchecked casts for `status`, `totalResults`, and `articles` (`L27–L30`); no `==`/`hashCode`. |
| `lib/models/articles.dart` | Article data model | Mutable fields (`L7–L14`); unchecked casts for `source`, `title`, `url` (`L42, L44, L48`); typo `'mo description'` (`L47`); third-party fallback image URL (`L51`); `publishedAt` defaults to `''` (`L53`); `content` and `url` are never displayed. |
| `lib/models/source.dart` | Source sub-model | Mutable fields (`L5–L6`); guards nullable `id` (`L22`), but unchecked `map['name'] as String` (`L23`). |
| `lib/themes/font_style.dart` | Shared text styles | `static TextStyle` fields evaluate `.sp` once on first access (`L5–L16`); `Colors.grey` on white (`L12, L15`) fails WCAG AA contrast. |
| `lib/presentation/screens/splash_screen.dart` | 3-second launch screen | `Future.delayed(Duration(seconds: 3))` calls `context.pushReplacementNamed(Routes.homeScreen)` without `mounted` check (`L17–L19`, flagged by `flutter analyze`). |
| `lib/presentation/screens/home_screen.dart` | Main headlines feed | Schedules `Future.delayed(Duration(seconds: 5), () => cubit.getNews())` inside `BlocBuilder.builder` (`L30–L33`); wraps `LoadingData`/`ArticlesListView` (which return `Expanded`) in `SliverToBoxAdapter` (`L54–L56`); `NewsError` shows raw `state.message` with no retry or category bar (`L59–L60`); bare `PopScope` no-op (`L19`). |
| `lib/presentation/screens/details_screen.dart` | Article details screen | Non-scrollable `Column` (`L23–L38`); unchecked `article.publishedAt.substring(0, 10)` (`L30`); ignores `article.content` and `article.url`. |
| `lib/presentation/widgets/article_card.dart` | Feed list item card | Fixed `height: 120.h`, `width: 350.w` (`L14–L15`); opaque `Colors.grey.withAlpha(255)` shadow (`L23`); infinite `Skeletonizer` on image error (`L48–L55`); unchecked `article.publishedAt.substring(0, 10)` (`L81`). |
| `lib/presentation/widgets/articles_list_view.dart` | Feed list builder | Root `Expanded` inside `SliverToBoxAdapter` (`L15`); `shrinkWrap: true` + `NeverScrollableScrollPhysics` (`L17–L18`); uses `GestureDetector` (`L23`) and `Navigator.pushNamed` (`L25`) instead of `context.pushNamed`. |
| `lib/presentation/widgets/author_details.dart` | Author avatar & name row | Hardcoded third-party SoundCloud avatar URL (`L27`); infinite `CircularProgressIndicator` in `errorBuilder` (`L22–L23`); `22.w` × `22.h` oval distortion (`L24–L25`); `Text` omits `overflow: TextOverflow.ellipsis` (`L31–L38`). |
| `lib/presentation/widgets/category_list_widget.dart` | Horizontal category chips | Fixed `height: 40.h` (`L15`); mutates Cubit setters and calls `getNews()` on tap (`L24–L28`); reads Cubit via `context.read` (`L13, L37`). |
| `lib/presentation/widgets/loading_data.dart` | Skeleton loading placeholder list | Root `Expanded` (`L18`); `itemCount: newsList.length` (`L25`) renders `0` items on initial load; builds real `ArticleCard`s that trigger `Image.network` requests (`L28–L39`). |
| `lib/presentation/widgets/title_image.dart` | Details screen header image | `Image.network` with `BoxFit.fill` (`L20`), no `loadingBuilder`, and no `errorBuilder` (`L16–L21`). |
| `test/widget_test.dart` (baseline) | Existing test file | Unmodified Flutter counter test (`find.text('0')`, `Icons.add`) targeting `MyApp`; does not match app UI and fails to compile under Flutter 3.50.0 due to `skeletonizer 1.4.3`. |

---

## 2. Architecture & State Management

### Current Architecture
The app follows a 3-layer folder layout (`models/` → `services/` → `logic/` → `presentation/`), with routing (`Routers/`), styling (`themes/`), and context helpers (`extensions/`). There is no repository abstraction between `NewsCubit` and `NewsService`.

### Verified Issues
1. **Mutable state outside `NewsState` (`lib/logic/news_cubit.dart:13-41`, `lib/logic/news_state.dart:10-12`):**
   - `NewsLoaded` carries no articles or active category metadata; widgets read mutable fields (`newsList`, `selectedCategory`, `selectedLogo`) directly off `NewsCubit` via `context.read<NewsCubit>()`.
   - Setters `setSelectedLogo` (`L35–L37`) and `selectCategory` (`L39–L41`) mutate fields without emitting a state or validating that the category/logo pair match.
   - `NewsState` is `abstract class` rather than `sealed class` and does not implement value equality (`==`/`hashCode`), preventing compiler exhaustiveness checks and fine-grained rebuild filtering.
2. **Tight coupling to `Dio()` inside `NewsCubit` (`lib/logic/news_cubit.dart:46-47`):**
   - `getNews()` hardcodes `NewsService(dio: Dio()).getData(category: selectedCategory)`. There is no constructor injection for `NewsService` or `Dio`, making unit testing with fakes impossible without intercepting `dart:io` `HttpOverrides`.
   - `news_cubit.dart:2` imports `package:flutter/material.dart` solely for `@immutable`, coupling the logic layer to Flutter's Material library instead of `package:meta/meta.dart`.
3. **Async lifecycle, race conditions & missing `isClosed` guard (`lib/logic/news_cubit.dart:43-52`):**
   - `getNews()` has return type `void` (`void getNews() async`) instead of `Future<void>`, so callers and tests cannot `await` completion.
   - Rapid category taps spawn overlapping requests with no cancellation or request-ID tracking; out-of-order responses overwrite `newsList` with articles from a stale category while `selectedCategory` points to the newer category.
   - Neither `emit(NewsLoaded())` (`L48`) nor `emit(NewsError(...))` (`L50`) checks `isClosed`. If the Cubit is closed mid-request, `emit(NewsLoaded())` throws `StateError`, which enters `catch (e)` and calls `emit(NewsError(...))` on the closed Cubit, throwing an unhandled `StateError`.
4. **Route stack & `BlocProvider` ownership bug (`lib/main.dart:32`, `lib/Routers/routes.dart:2-4`, `lib/Routers/app_router.dart:12-18`, `lib/presentation/screens/splash_screen.dart:18`):**
   - `MaterialApp` sets `initialRoute: Routes.splash` (`'/splash'`) while `Routes.homeScreen` is `'/'`. Flutter's `Navigator.defaultGenerateInitialRoutes` interprets a leading-slash multi-segment path by building the root route `'/'` underneath `'/splash'`.
   - Consequently, `HomeScreen` is instantiated immediately beneath `SplashScreen`, and after 3 seconds `SplashScreen` calls `pushReplacementNamed('/')`, pushing a *second* `HomeScreen` route onto the stack.
   - Both routes pass the **same** `AppRouter.newsCubit` field into `BlocProvider(create: (context) => newsCubit)` (`app_router.dart:17-18`). Because `BlocProvider(create: ...)` closes its Cubit when disposed, popping one `HomeScreen` closes the shared `NewsCubit` still referenced by the other route (or any subsequent visit to `'/'`).
5. **Side effect inside `BlocBuilder.builder` (`lib/presentation/screens/home_screen.dart:30-33`):**
   - While `state is NewsInitial`, every rebuild schedules a new `Future.delayed(const Duration(seconds: 5), () => cubit.getNews())`. Combined with the duplicate `'/'` route above, this queues redundant delayed network calls.
6. **Unchecked route argument cast (`lib/Routers/app_router.dart:19-20`):**
   - `Routes.details` executes `settings.arguments as Article` without null or type validation, throwing a `TypeError` on invalid navigation arguments.

---

## 3. API Layer

### Implemented Request Path (`lib/services/news_service.dart:6-20`)
- Endpoint: `GET https://newsapi.org/v2/top-headlines?country=us&apiKey=$apiKey1&category=$category` (`L12–L13`).
- Client: `Dio` (`^5.7.0`), invoked via `dio.get(...)` with default options.
- Parsing: Directly passes `response.data` to `News.fromMap(response.data)` (`L15`) and returns `news.articles` (`L16–L17`), discarding `news.status` and `news.totalResults`.

### Verified Issues
1. **Unencoded URL string interpolation (`lib/services/news_service.dart:13`):**
   - `country`, `apiKey`, and `category` are concatenated into a raw string rather than passed through Dio's `queryParameters` map (or headers for the key). Unencoded special characters in `category` can corrupt query parsing.
2. **No timeout, retry, or cancellation configuration (`lib/services/news_service.dart:10-13`, `lib/logic/news_cubit.dart:47`):**
   - `Dio()` uses default unlimited/platform timeouts (`connectTimeout`, `receiveTimeout`, `sendTimeout` are not configured) and accepts no `CancelToken`. Slow or stalled connections can leave `NewsLoading` active indefinitely.
3. **Unchecked response shape & API error payloads (`lib/services/news_service.dart:15`):**
   - Assumes `response.data` is always a `Map<String, dynamic>` matching the happy-path NewsAPI schema. Non-JSON responses (e.g., captive-portal HTML string) or NewsAPI error envelopes (`{"status": "error", "code": "...", "message": "..."}` with missing `totalResults`/`articles`) fail with an opaque `TypeError` instead of a structured domain exception.
4. **Raw exception propagation to UI (`lib/logic/news_cubit.dart:49-50`, `lib/presentation/screens/home_screen.dart:59-60`):**
   - `DioException.toString()` is rendered directly in `Center(child: Text(state.message))`, exposing technical error internals (and potentially the request URL containing the query string) to end users.
5. **Hardcoded scope & dead code (`lib/services/news_service.dart:9, 13-14, 18`):**
   - Country is hardcoded to `us`; pagination (`page`, `pageSize`) is unsupported; `apiKey2` is unused; commented-out `log(...)` and `return response.data;` statements remain.

---

## 4. API-Key Handling (Generic Assessment — No Secrets Printed)

- **Current state in `HEAD` (`lib/services/news_service.dart:8-9`):** Two mutable instance fields (`apiKey1`, `apiKey2`) are initialized to empty strings (`''`). Because `apiKey1` is empty, live requests to NewsAPI fail authentication until a developer manually edits tracked source code. `apiKey2` is never referenced anywhere in the repository.
- **Git history exposure risk:** Earlier commits in the repository's history committed non-empty credential values directly into `lib/services/news_service.dart`. Any credential ever pushed to a public git repository must be considered compromised and revoked/rotated with the provider.
- **Transport exposure (`lib/services/news_service.dart:13`):** Sending the API key as a URL query parameter (`apiKey=...`) instead of an HTTP request header (`X-Api-Key`, supported by NewsAPI v2) increases accidental leakage into proxy logs, analytics, and `DioException` error strings surfaced directly in `HomeScreen` (`home_screen.dart:60`).
- **No build-time or environment injection:** Neither `String.fromEnvironment` (`--dart-define` / `--dart-define-from-file`) nor a gitignored `.env` loader is configured.

---

## 5. Model Parsing & Date Handling

### `News` (`lib/models/news.dart:6-41`)
- `News.fromMap` (`L25–L35`) performs unchecked casts: `map['status'] as String`, `map['totalResults'] as int`, and `map['articles'] as List`. Any missing/null field throws `TypeError`.
- Each element of `articles` is passed directly to `Article.fromMap(x)` (`L31`). One malformed element aborts parsing of the entire response.

### `Source` (`lib/models/source.dart:4-31`)
- `Source.fromMap` (`L20–L25`) handles `id == null`, but casts `map['name'] as String` (`L23`) without a null or type guard.

### `Article` (`lib/models/articles.dart:6-62`)
- **Unchecked required fields:** `map['source'] as Map<String, dynamic>` (`L42`), `map['title'] as String` (`L44`), and `map['url'] as String` (`L48`) throw `TypeError` when `null` or missing.
- **Type safety gap on guarded fields:** Checks like `map['author'] != null ? map['author'] as String : 'no author'` (`L43`) guard `null` only; non-String values (e.g., `int` or `Map`) still throw `TypeError`, and empty/whitespace strings (`""`) bypass fallback defaults (notably `urlToImage: ""` bypasses the fallback URL).
- **Typo in fallback text:** `description` defaults to `'mo description'` (`L47`) instead of `'No description'`.
- **Hardcoded external fallback URL:** `urlToImage` defaults to a third-party SoundCloud avatar URL (`L51`), introducing an unowned external dependency that fails offline.
- **Unused parsed fields:** `Article.content` (`L14, L54`) and `Article.url` (`L11, L48`) are deserialized and stored on every article but never rendered or linked anywhere in the UI.
- **Unsafe date slicing (`lib/models/articles.dart:52-53`, `lib/presentation/widgets/article_card.dart:81`, `lib/presentation/screens/details_screen.dart:30`):**
  - `Article.fromMap` defaults `null` `publishedAt` to `''` (`L53`).
  - Both `ArticleCard` (`L81`) and `DetailsScreen` (`L30`) unconditionally evaluate `article.publishedAt.substring(0, 10)`.
  - **Verified bug:** Whenever `publishedAt` is `''` (from a `null` JSON field) or any string shorter than 10 characters, rendering either widget throws a `RangeError` at build time (verified in automated tests under `test/`).
  - Even for valid ISO-8601 timestamps (e.g., `2026-12-14T10:30:00Z`), raw slicing ignores timezone conversion and locale formatting.

---

## 6. Caching & Offline Behavior (As Implemented)

| Dimension | Implemented Behavior | Evidence |
| :--- | :--- | :--- |
| **Disk / Persistent Cache** | **None.** No local database, key-value store, or HTTP cache package is declared or used. | `pubspec.yaml:30-43` |
| **In-Memory Category Cache** | **None.** `NewsCubit` holds a single `List<Article> newsList` overwritten on every `getNews()` call; switching back to a previously visited category re-fetches from the network. | `lib/logic/news_cubit.dart:13, 46-47` |
| **Image Caching** | Ephemeral Flutter in-memory `ImageCache` only via `Image.network`; no disk caching (`cached_network_image` / `flutter_cache_manager` absent). | `article_card.dart:35`, `title_image.dart:16`, `author_details.dart:21` |
| **Offline Feed Handling** | `Dio` throws a connection exception → `NewsCubit` emits `NewsError(message: e.toString())` → `HomeScreen` replaces the entire screen (including `CategoryListWidget`) with raw exception text. **No retry button, no pull-to-refresh, no cached fallback.** | `news_cubit.dart:49-51`, `home_screen.dart:59-60` |
| **Offline / Failed Images** | `ArticleCard` renders an infinite `Skeletonizer` shimmer (`L48–L55`); `AuthorDetails` renders an infinite `CircularProgressIndicator` (`L22–L23`); `TitleImage` has no `errorBuilder` (`L16–L21`), throwing unhandled `NetworkImageLoadException`. | `article_card.dart:48-55`, `author_details.dart:22-23`, `title_image.dart:16-21` |
| **Android Release Networking** | `<uses-permission android:name="android.permission.INTERNET"/>` exists only in `debug` and `profile` manifests, **not** in `main/AndroidManifest.xml`. Release APKs/AABs cannot access the network. | `android/app/src/main/AndroidManifest.xml`, `debug/AndroidManifest.xml:6`, `profile/AndroidManifest.xml:6` |
| **macOS Sandboxed Networking** | Neither `DebugProfile.entitlements` nor `Release.entitlements` declares `com.apple.security.network.client`, blocking outbound network calls on sandboxed macOS builds. | `macos/Runner/DebugProfile.entitlements`, `macos/Runner/Release.entitlements` |

---

## 7. UI, Layout & Accessibility

### Layout & Visual Defects
1. **`Expanded` inside `SliverToBoxAdapter` (`home_screen.dart:54-56`, `articles_list_view.dart:15`, `loading_data.dart:18`):**
   - Both `LoadingData` and `ArticlesListView` return `Expanded` at their root, placed inside `SliverToBoxAdapter` in `CustomScrollView`. `Expanded` requires a `Flex` (`Row`/`Column`/`Flex`) parent; Flutter throws an `Incorrect use of ParentDataWidget` error in debug mode.
2. **Initial loading displays 0 skeletons (`loading_data.dart:25`):**
   - `itemCount: BlocProvider.of<NewsCubit>(context).newsList.length` evaluates to `0` on the first fetch before any articles are loaded, leaving the feed area blank until data arrives.
3. **Non-scrollable `DetailsScreen` (`details_screen.dart:23-38`):**
   - Uses a plain `Column` inside `Padding`; long titles, long descriptions, landscape mode, or enlarged accessibility text cause a `RenderFlex` bottom overflow.
4. **Tight fixed card dimensions (`article_card.dart:14-17, 68, 79`, `articles_list_view.dart:22`):**
   - `ArticlesListView` applies `20.w` horizontal padding on a `360.w` design width (`340.w` available), constraining `ArticleCard`'s `350.w` container; subtracting `20.w` internal padding leaves `320.w`, which is filled exactly by `130.w` (image) + `10.w` (spacing) + `180.w` (title box) = `320.w` with zero slack.
   - Fixed `height: 120.h` (`90.h` inner height after `30.h` vertical padding) overflows vertically when OS font scaling exceeds `1.0x`.
5. **Aspect-ratio distortion & clipping (`title_image.dart:20`, `author_details.dart:24-25, 31-38`, `article_card.dart:23`):**
   - `TitleImage` uses `BoxFit.fill`, stretching non-matching image ratios.
   - `AuthorDetails` uses `width: 22.w, height: 22.h` (non-square on non-design aspect ratios) and omits `overflow: TextOverflow.ellipsis` on the 1-line author `Text`.
   - `ArticleCard` sets `Colors.grey.withAlpha(255)` (100% opaque solid grey shadow).
6. **Stale static `ScreenUtil` text styles (`lib/themes/font_style.dart:5-16`):**
   - `MyFontStyle` stores `TextStyle` values in `static` fields rather than getters; `.sp` is computed once on first access and does not update on orientation, split-screen, or window size changes.
7. **Unpadded heading & unused `PopScope` (`home_screen.dart:19, 45-53`):**
   - `'News For You'` sits flush against the left edge without horizontal padding; `PopScope` is configured with defaults only (no-op).
   - `home_screen.dart:43` suppresses `prefer_const_constructors` on `CategoryListWidget()` because `CategoryListWidget` uses `context.read<NewsCubit>()` instead of `watch`—making it `const` would stop active-chip highlighting from updating.

### Accessibility (WCAG 2.1 / Material Guidelines)
1. **Insufficient color contrast (`lib/themes/font_style.dart:11-16`, `details_screen.dart:30-31, 36`):**
   - `Colors.grey` (`#9E9E9E`) on `Colors.white` (`#FFFFFF`) yields a contrast ratio of **2.68:1**, failing WCAG 2.1 AA for both normal text (4.5:1) and large text (3.0:1).
2. **Undersized touch targets (`lib/presentation/widgets/category_list_widget.dart:15, 18`):**
   - `SizedBox(height: 40.h)` minus `vertical: 5.h` padding (`10.h` total) yields category buttons roughly **30 dp** tall, below the Material 48×48 dp and iOS 44×44 pt minimums.
3. **Missing semantics & keyboard/assistive navigation:**
   - `ArticlesListView` (`L23`) uses `GestureDetector` rather than `InkWell` or `Semantics(button: true)`, providing no ripple feedback, focus traversal, keyboard activation, or button role announcement.
   - `CategoryListWidget` (`L23–L44`) conveys active selection by color alone (`Colors.blue` vs `Colors.white`) with no `Semantics(selected: ...)` and displays uncapitalized raw API keys (`'general'`, `'entertainment'`).
   - Decorative Lottie animations (`home_screen.dart:35, 42`) and repeated placeholder author avatars (`author_details.dart:21`) are not excluded from the semantics tree (`ExcludeSemantics`).
   - Content images (`splash_screen.dart:27`, `title_image.dart:16`, `article_card.dart:35`) lack `semanticLabel` descriptions, and the `'News For You'` heading (`home_screen.dart:48`) lacks `Semantics(header: true)`.
4. **Dynamic text scaling & theme adaptation:**
   - Fixed heights (`ArticleCard` `120.h`, `CategoryListWidget` `40.h`) and non-scrollable `DetailsScreen` clip or overflow under elevated OS font scales.
   - Hardcoded `Colors.white` / `Colors.black` across screens and widgets prevent dark-mode or high-contrast theme support.

---

## 8. Performance

1. **8 seconds of hardcoded startup delay (`splash_screen.dart:17`, `home_screen.dart:31`):**
   - `SplashScreen` waits 3 seconds before routing to `HomeScreen`, and `HomeScreen` waits another 5 seconds in `NewsInitial` before calling `cubit.getNews()`.
2. **Eager list layout via `shrinkWrap: true` (`articles_list_view.dart:18`, `loading_data.dart:24`):**
   - `shrinkWrap: true` inside `SliverToBoxAdapter` disables sliver virtualization, forcing Flutter to instantiate, lay out, and kick off `Image.network` requests for every article in `newsList` simultaneously.
3. **Per-request `Dio` allocation (`news_cubit.dart:47`):**
   - Creating `new Dio()` on each fetch tears down HTTP keep-alive connection pooling and TLS session reuse.
4. **Unnecessary network image requests & unresized decoding:**
   - `LoadingData` (`loading_data.dart:28-39`) renders real `ArticleCard` instances with `Image.network` URLs just to paint skeleton placeholders.
   - `AuthorDetails` (`author_details.dart:21-27`) requests a remote SoundCloud avatar on every card despite NewsAPI supplying no author avatars.
   - None of the `Image.network` calls specify `cacheWidth`/`cacheHeight`, decoding full-resolution publisher images into GPU/RAM memory for small thumbnails (`130.w × 90.h` and `22.w × 22.h`).
5. **Infinite animations on image errors (`article_card.dart:48-55`, `author_details.dart:22-23`):**
   - Broken/offline images continuously animate `Skeletonizer` and `CircularProgressIndicator`, consuming CPU/GPU frames indefinitely.
6. **Large uncompressed Lottie JSON assets (`assets/`):**
   - Bundled assets total **2.2 MB**, led by `assets/science.json` (**750 KB**), `assets/hellow.json` (**361 KB**), `assets/tech.json` (**333 KB**), `assets/sports.json` (**230 KB**), `assets/business.json` (**196 KB**), and `assets/splash.png` (**144 KB**). Parsing large JSON animations on the UI thread during category switches can cause jank.

---

## 9. Toolchain, Dependencies & Static Analysis Findings

Verified locally with **Flutter 3.50.0 / Dart 3.14.0**:

1. **`skeletonizer: ^1.4.3` compilation failure on Flutter 3.32+ / 3.50.0 (`pubspec.yaml:41`):**
   - Running `flutter test` against any file transitively importing `package:skeletonizer/skeletonizer.dart` (`article_card.dart`, `loading_data.dart`, `articles_list_view.dart`, `home_screen.dart`, `app_router.dart`, `main.dart`) fails compilation:
     - `SkeletonizerCanvas` and `UnitingCanvas` in `skeletonizer-1.4.3` implement `Canvas` without `Canvas.clipRSuperellipse` and `Canvas.drawRSuperellipse`.
   - `skeletonizer` `3.0.0` is available on pub.dev.
2. **Static analysis (`flutter analyze`):**
   - `lib/presentation/screens/splash_screen.dart:18:7` — `info • use_build_context_synchronously`: `BuildContext` used after `Future.delayed` without checking `mounted`.
   - 15 `deprecated_member_use` infos under Flutter 3.50.0 regarding `package:flutter/material.dart` (deprecated after v3.47.0-0.0.pre).
3. **Unused dependency & placeholder metadata:**
   - `cupertino_icons: ^1.0.8` (`pubspec.yaml:36`) is never imported in `lib/`.
   - Placeholder identifiers remain across `pubspec.yaml:2` (`"A new Flutter project."`), `lib/main.dart:24` (`'Flutter Demo'`), `android/app/build.gradle:9,24,37` (`com.example.news_app`, debug signing for release), `android/app/src/main/AndroidManifest.xml:3` (`news_app`), and `web/index.html` / `web/manifest.json`.
   - Misspelled asset filenames (`assets/genral.json`, `assets/entertament.json`, `assets/hellow.json`) are whitelisted in `.vscode/settings.json:2`.

---

## 10. Prioritized Fixes *(Suggestions Only)*

> All items below are **suggestions** — no application code was altered in this review.

### P0 — Critical (Security, Crashes & Build Blockers)
1. **Rotate previously committed credentials & externalize API key** *(Suggestion — `lib/services/news_service.dart:8-13`)*:
   - Revoke/rotate any NewsAPI keys that appeared in prior git commits.
   - Remove unused `apiKey2`, read the key via `const String.fromEnvironment('NEWS_API_KEY')` (or a gitignored `.env`), and send it via the `X-Api-Key` HTTP header rather than the URL query string.
2. **Upgrade `skeletonizer` constraint for modern Flutter SDKs** *(Suggestion — `pubspec.yaml:41`)*:
   - Upgrade `skeletonizer` from `^1.4.3` to a version supporting `Canvas.clipRSuperellipse`/`drawRSuperellipse` (e.g., `^2.0.0` or `^3.0.0`) so the app and full widget test suite compile on Flutter 3.32+.
3. **Add `INTERNET` permission / network client entitlement** *(Suggestion — `android/app/src/main/AndroidManifest.xml`, `macos/Runner/*.entitlements`)*:
   - Add `<uses-permission android:name="android.permission.INTERNET"/>` to `android/app/src/main/AndroidManifest.xml` and `com.apple.security.network.client` to macOS entitlements.
4. **Fix `publishedAt.substring(0, 10)` crash** *(Suggestion — `article_card.dart:81`, `details_screen.dart:30`)*:
   - Introduce a small pure date-formatting helper using `DateTime.tryParse` (or safe length bounds) with a readable fallback (e.g., `'Unknown date'`).
5. **Fix `Expanded` inside `SliverToBoxAdapter` & `AppRouter` route/Cubit lifecycle** *(Suggestion — `home_screen.dart:54-56`, `articles_list_view.dart:15`, `loading_data.dart:18`, `app_router.dart:12-24`, `main.dart:32`)*:
   - Replace `SliverToBoxAdapter(child: Expanded(child: ListView.builder(shrinkWrap: true)))` with `SliverList.builder`.
   - Instantiate `NewsCubit` inside `BlocProvider(create: (_) => NewsCubit(...))` instead of sharing a field on `AppRouter`, validate `settings.arguments` before casting to `Article`, and avoid the implicit `'/'` + `'/splash'` double-route stack (e.g., use `'splash'` without a leading slash or configure `onGenerateInitialRoutes`).

### P1 — High (Reliability, Data Safety & Core UX)
6. **Inject `NewsService` / shared `Dio` & harden `NewsCubit`** *(Suggestion — `news_cubit.dart`, `news_state.dart`, `news_service.dart`)*:
   - Inject `NewsService` (sharing a single configured `Dio` instance with `BaseOptions`, timeouts, and `queryParameters`) into `NewsCubit`.
   - Change `getNews()` to `Future<void>`, guard `emit` with `if (isClosed) return;`, cancel or ignore superseded requests via `CancelToken`, and embed `articles`, `selectedCategory`, and `selectedLogo` inside `sealed class NewsState` variants.
   - Trigger initial load outside `BlocBuilder.builder` (e.g., on Cubit creation or `initState`) and remove the 5-second artificial delay in `HomeScreen` (and guard `SplashScreen` navigation with `if (!mounted) return;`).
7. **Harden model parsing & error UX** *(Suggestion — `models/*.dart`, `home_screen.dart:59-60`, `loading_data.dart:25`)*:
   - Safely validate/coerce all JSON fields in `News.fromMap`, `Article.fromMap`, and `Source.fromMap`; skip malformed articles instead of failing the full list; fix `'mo description'` → `'No description'`.
   - Keep `CategoryListWidget` visible during `NewsError`, map exceptions to user-friendly messages, and add a **Retry** button and `RefreshIndicator`.
   - Use a fixed placeholder count (e.g., `6`) and non-network placeholder boxes in `LoadingData`.
8. **Make `DetailsScreen` scrollable & fix broken image fallbacks** *(Suggestion — `details_screen.dart`, `title_image.dart`, `author_details.dart`, `article_card.dart`)*:
   - Wrap `DetailsScreen` body in `SingleChildScrollView`; consider showing `article.content` and a link/action for `article.url`.
   - Replace external SoundCloud fallback URLs and infinite error spinners/shimmers with local assets or static Material icons (`Icons.person`, `Icons.broken_image_outlined`), add `errorBuilder` + `BoxFit.cover` to `TitleImage`, and specify `cacheWidth`/`cacheHeight`.

### P2 — Medium (Accessibility, Caching & Performance)
9. **Fix WCAG contrast, touch targets, semantics & dynamic text scaling** *(Suggestion — `font_style.dart`, `category_list_widget.dart`, `article_card.dart`, `articles_list_view.dart`, `home_screen.dart`)*:
   - Darken grey text (`Colors.grey.shade700` / `#616161` gives 6.2:1 on white) to pass WCAG AA.
   - Increase category chip touch height to >= 48 dp, add `Semantics(selected: ...)` and capitalized labels, replace `GestureDetector` with `InkWell`, add `semanticLabel` / `ExcludeSemantics`, and convert `ArticleCard` from fixed `120.h` to flexible height so large OS fonts do not overflow.
   - Convert `MyFontStyle` static fields to getters so `.sp` recalculates on resize/orientation changes, and pull colors from `Theme.of(context).colorScheme`.
10. **Add basic caching & offline resilience** *(Suggestion — `logic/`, `services/`)*:
    - Cache fetched articles per category in memory (with TTL / manual pull-to-refresh) and optionally persist recent headlines locally so the app remains usable offline.
11. **Optimize Lottie assets** *(Suggestion — `assets/`)*:
    - Compress or replace heavy Lottie JSON files (especially `science.json` at 750 KB) with optimized `.lottie` bundles or lighter animations.

### P3 — Low (Maintainability & Metadata Polish)
12. **Clean up conventions, metadata & unused packages** *(Suggestion)*:
    - Rename `lib/Routers/` → `lib/routers/`, standardize misspelled asset filenames (`general.json`, `entertainment.json`, `hello.json`), remove unused `cupertino_icons` (if not needed), fix `ArticleCard` shadow alpha (`withValues(alpha: 0.2)`), and update placeholder titles/descriptions/application IDs (`Newsify`).
