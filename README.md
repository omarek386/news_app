<p align="center">
  <img src="https://capsule-render.vercel.app/api?type=waving&color=0:21384A,55:396685,100:79ADAD&height=210&section=header&text=Newsify&fontSize=56&fontColor=FFFFFF&fontAlignY=38&desc=Flutter%20News%20Application%20%E2%80%A2%20BLoC%20%2F%20Cubit%20%26%20NewsAPI&descAlignY=60&descSize=16" alt="Newsify Header Banner" width="100%" />
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-Cross--Platform-396685?style=for-the-badge&logo=flutter&logoColor=79ADAD&labelColor=21384A" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-%5E3.6.0-396685?style=for-the-badge&logo=dart&logoColor=79ADAD&labelColor=21384A" alt="Dart ^3.6.0" />
  <img src="https://img.shields.io/badge/flutter__bloc-%5E9.0.0-79ADAD?style=for-the-badge&labelColor=21384A" alt="flutter_bloc ^9.0.0" />
  <img src="https://img.shields.io/badge/Dio-%5E5.7.0-396685?style=for-the-badge&labelColor=21384A" alt="Dio ^5.7.0" />
  <img src="https://img.shields.io/badge/Lottie-%5E3.3.1-79ADAD?style=for-the-badge&labelColor=21384A" alt="Lottie ^3.3.1" />
  <img src="https://img.shields.io/badge/ScreenUtil-%5E5.9.3-396685?style=for-the-badge&labelColor=21384A" alt="flutter_screenutil ^5.9.3" />
  <img src="https://img.shields.io/badge/Skeletonizer-%5E1.4.3-79ADAD?style=for-the-badge&labelColor=21384A" alt="Skeletonizer ^1.4.3" />
  <img src="https://img.shields.io/badge/NewsAPI-v2-396685?style=for-the-badge&labelColor=21384A" alt="NewsAPI v2" />
</p>

---

## 📰 Overview

**Newsify** (`news_app`) is a Flutter news reader application that fetches US top-headline articles from the [NewsAPI](https://newsapi.org/) `v2/top-headlines` endpoint across seven news categories.

Built with **Cubit** (`flutter_bloc`) for state management and **Dio** for HTTP networking, the app pairs category-specific **Lottie** animations with **Skeletonizer** loading placeholders, responsive sizing via **flutter_screenutil**, and centralized named routing.

---

## ✨ Features

- 🚀 **Splash Screen Flow** — Displays the Newsify splash screen (`assets/splash.png`) on launch and transitions automatically to the Home screen after 3 seconds.
- 🎬 **Animated Welcome & Category Headers** — Shows a Lottie welcome animation (`assets/hellow.json`) on initial state and updates the header Lottie animation whenever the user switches categories.
- 🗂️ **7 News Categories** — Browse US top headlines across `general`, `entertainment`, `business`, `health`, `science`, `sports`, and `technology` via a horizontal category selector with active-selection highlighting.
- 🗞️ **Headlines Feed** — Renders fetched articles inside a `CustomScrollView` with `BouncingScrollPhysics`, showing thumbnail imagery, author info, ellipsized headlines, and publication dates (`YYYY-MM-DD`).
- ⏳ **Skeleton Loading States** — Displays `Skeletonizer` placeholders while articles are loading and while card thumbnails load or fail to load.
- 📄 **Article Details Screen** — Tapping any article opens `DetailsScreen` with the header image, author row, publication date, full headline, and description.
- 📱 **Responsive Layout Scaling** — Configured with `ScreenUtilInit` (`360 × 690` design size, `minTextAdapt`, `splitScreenMode`) for scaled typography, dimensions, and radii.
- 🧭 **Centralized Named Routing** — Manages routes (`/splash`, `/`, `/details`) through `AppRouter.onGenerateRoute`, `Routes`, and a `BuildContext` navigation extension.

---

## 🛠️ Tech Stack

| Category | Technology | Version / Constraint | Role in Project |
| :--- | :--- | :--- | :--- |
| **Language** | Dart | `^3.6.0` | Application language |
| **Framework** | Flutter | SDK | Cross-platform UI framework (Material 3) |
| **State Management** | `flutter_bloc` | `^9.0.0` | `NewsCubit` & `NewsState` reactive state flow |
| **Networking** | `dio` | `^5.7.0` | REST requests to NewsAPI `v2/top-headlines` |
| **Responsive UI** | `flutter_screenutil` | `^5.9.3` | Screen-adaptive sizing (`.w`, `.h`, `.r`, `.sp`) |
| **Animations** | `lottie` | `^3.3.1` | JSON vector animations for welcome & categories |
| **Loading UX** | `skeletonizer` | `^1.4.3` | Skeleton placeholders for loading states |
| **Icons** | `cupertino_icons` | `^1.0.8` | Cupertino icon set |
| **Linting** | `flutter_lints` | `^5.0.0` | Static analysis rules (`analysis_options.yaml`) |
| **Data Source** | NewsAPI | `v2` | US top-headline articles by category |

---

## 📁 Project Structure

```text
news_app/
├── assets/
│   ├── splash.png                       # App splash screen graphic
│   ├── hellow.json                      # Initial welcome Lottie animation
│   ├── genral.json                      # General category Lottie animation
│   ├── entertament.json                 # Entertainment category Lottie animation
│   ├── business.json                    # Business category Lottie animation
│   ├── health.json                      # Health category Lottie animation
│   ├── science.json                     # Science category Lottie animation
│   ├── sports.json                      # Sports category Lottie animation
│   └── tech.json                        # Technology category Lottie animation
├── docs/
│   ├── code-review.md                   # Detailed factual code review & suggestions
│   └── deep-review.md                   # File-by-file deep technical review & prioritized suggestions
├── lib/
│   ├── main.dart                        # Entry point, ScreenUtilInit & MaterialApp setup
│   ├── Routers/
│   │   ├── routes.dart                  # Named route constants (/splash, /, /details)
│   │   └── app_router.dart              # Route generator & BlocProvider wiring
│   ├── extensions/
│   │   └── navigation.dart              # BuildContext navigation helper extension
│   ├── logic/
│   │   ├── news_cubit.dart              # NewsCubit (categories, logos, getNews)
│   │   └── news_state.dart              # NewsInitial, NewsLoading, NewsLoaded, NewsError
│   ├── models/
│   │   ├── news.dart                    # News API response model
│   │   ├── articles.dart                # Article data model & JSON serialization
│   │   └── source.dart                  # Article Source data model
│   ├── services/
│   │   └── news_service.dart            # Dio client for NewsAPI top-headlines
│   ├── themes/
│   │   └── font_style.dart              # Shared TextStyle definitions (MyFontStyle)
│   └── presentation/
│       ├── screens/
│       │   ├── splash_screen.dart       # 3-second splash screen
│       │   ├── home_screen.dart         # Category switcher & headlines feed
│       │   └── details_screen.dart      # Individual article details view
│       └── widgets/
│           ├── article_card.dart        # Headline card with image & metadata
│           ├── articles_list_view.dart  # Article list builder & navigation tap handler
│           ├── author_details.dart      # Author avatar & name row
│           ├── category_list_widget.dart# Horizontal category selector buttons
│           ├── loading_data.dart        # Skeletonizer loading list placeholder
│           └── title_image.dart         # Rounded article header image
├── test/
│   ├── fixtures/news_fixtures.dart      # Offline JSON fixtures & HTTP/Dio fakes
│   ├── models/models_test.dart          # Source, Article, News parsing & edge-case tests
│   ├── services/news_service_test.dart  # NewsService tests with fake Dio adapter
│   ├── logic/news_cubit_test.dart       # NewsCubit state-transition & offline error tests
│   └── widget_test.dart                 # Widget smoke, navigation & date-formatting tests
├── android/ ios/ web/ linux/ macos/ windows/
├── analysis_options.yaml                # Flutter lints configuration
└── pubspec.yaml                         # Dependencies & asset manifest
```

---

## 📸 Screenshots

| Home Screen | Details Screen |
| :---: | :---: |
| <img src="https://github.com/user-attachments/assets/a18d2825-48b2-4193-92cb-03c1b906f84f" alt="Home Screen" width="280" /> | <img src="https://github.com/user-attachments/assets/f27ade9c-d24c-4125-ba75-c7a782b6cf32" alt="Details Screen" width="280" /> |

---

## 🚀 Getting Started

### Prerequisites

- **Flutter SDK** (supporting Dart SDK `^3.6.0`)
- An IDE or CLI setup with an emulator, simulator, or physical device
- A free API key from [NewsAPI](https://newsapi.org/)

### Setup & Run

1. **Clone the repository**

   ```bash
   git clone https://github.com/omarek386/news_app.git
   cd news_app
   ```

2. **Install dependencies**

   ```bash
   flutter pub get
   ```

3. **Configure your NewsAPI key**

   `lib/services/news_service.dart` currently defines `apiKey1` as an empty string (`''`) and appends it to the `https://newsapi.org/v2/top-headlines` request. Add your local NewsAPI key to `apiKey1` before running (avoid committing your key to version control):

   ```dart
   String apiKey1 = 'YOUR_NEWSAPI_KEY';
   ```

4. **Run the application**

   ```bash
   flutter run
   ```

5. **Run static analysis** *(optional)*

   ```bash
   flutter analyze
   ```

6. **Run the offline test suite** *(no live network or API key required)*

   ```bash
   flutter test
   ```

---

## 🔍 Code Review Notes & Tests

A concise, factual summary based on inspecting the repository codebase (full details are documented in [`docs/code-review.md`](docs/code-review.md) and [`docs/deep-review.md`](docs/deep-review.md)):

### ✅ Strengths
- **Layered structure**: Clear separation across `models/`, `services/`, `logic/`, `presentation/`, `Routers/`, `extensions/`, and `themes/`.
- **Reactive state flow**: `NewsCubit` with immutable `NewsState` variants cleanly separates API calls from UI widgets.
- **UX polish**: Category-specific Lottie animations and `Skeletonizer` placeholders provide engaging feedback during transitions and loading.
- **Defensive model defaults**: `Article.fromMap` and `Source.fromMap` handle nullable fields (`author`, `description`, `urlToImage`, `publishedAt`, `content`, `source.id`).

### ⚠️ Key Risks & Findings
- **API key handling & history**: `apiKey1` is empty in `HEAD` (and `apiKey2` is unused), while earlier commits in git history included non-empty API keys directly in `news_service.dart`.
- **Sliver layout mismatch**: `ArticlesListView` and `LoadingData` wrap their `ListView.builder` in `Expanded`, which is placed inside `SliverToBoxAdapter` in `HomeScreen` (invalid outside a `Flex`/`Row`/`Column`).
- **Unsafe string slicing**: `article.publishedAt.substring(0, 10)` in `ArticleCard` and `DetailsScreen` will throw a `RangeError` if `publishedAt` is empty (`''` default) or shorter than 10 characters.
- **Side effects in `build()` & unguarded async context**: `HomeScreen` schedules a 5-second `Future.delayed` fetch inside `BlocBuilder.builder`, and `SplashScreen` navigates after `Future.delayed` without checking `mounted`.
- **Release & test gaps**: `android/app/src/main/AndroidManifest.xml` omits the `INTERNET` permission needed for Android release builds, `DetailsScreen` is not scrollable, `LoadingData` renders 0 items on the initial empty `newsList`, and `test/widget_test.dart` still contains the default Flutter counter test.

### 💡 Suggested Improvements *(Suggestions Only)*
- Rotate any previously committed API keys and inject the NewsAPI key via `--dart-define` or a gitignored `.env` configuration.
- Replace `Expanded` + `shrinkWrap` lists inside `SliverToBoxAdapter` with `SliverList.builder` (using a fixed placeholder item count while loading) and wrap `DetailsScreen` in a `SingleChildScrollView`.
- Trigger initial news loading during Cubit creation/initialization rather than inside `BlocBuilder.builder`, and guard delayed navigation in `SplashScreen` with `if (!mounted) return;`.
- Parse `publishedAt` safely (e.g., `DateTime.tryParse`), add a retry control to `NewsError`, add `INTERNET` permission to the main Android manifest, and replace `test/widget_test.dart` with tests covering `NewsCubit` and the real screens.

👉 See [`docs/code-review.md`](docs/code-review.md) for the summary review notes, [`docs/deep-review.md`](docs/deep-review.md) for the file-by-file deep technical review, and the offline test suite in [`test/models/models_test.dart`](test/models/models_test.dart), [`test/services/news_service_test.dart`](test/services/news_service_test.dart), [`test/logic/news_cubit_test.dart`](test/logic/news_cubit_test.dart), and [`test/widget_test.dart`](test/widget_test.dart).

---

## 👤 Author

**Omar Khalifa**

<p align="left">
  <a href="https://github.com/omarek386">
    <img src="https://img.shields.io/badge/GitHub-omarek386-396685?style=for-the-badge&logo=github&logoColor=79ADAD&labelColor=21384A" alt="GitHub" />
  </a>
  <a href="https://omarkhalifa.me">
    <img src="https://img.shields.io/badge/Website-omarkhalifa.me-79ADAD?style=for-the-badge&logo=googlechrome&logoColor=21384A&labelColor=21384A" alt="Website" />
  </a>
  <a href="https://linkedin.omarkhalifa.me">
    <img src="https://img.shields.io/badge/LinkedIn-Omar%20Khalifa-396685?style=for-the-badge&logo=linkedin&logoColor=79ADAD&labelColor=21384A" alt="LinkedIn" />
  </a>
  <a href="mailto:omar@omarkhalifa.me">
    <img src="https://img.shields.io/badge/Email-omar%40omarkhalifa.me-79ADAD?style=for-the-badge&logo=gmail&logoColor=21384A&labelColor=21384A" alt="Email" />
  </a>
</p>

- **GitHub:** [github.com/omarek386](https://github.com/omarek386)
- **Website:** [omarkhalifa.me](https://omarkhalifa.me)
- **LinkedIn:** [linkedin.omarkhalifa.me](https://linkedin.omarkhalifa.me)
- **Email:** [omar@omarkhalifa.me](mailto:omar@omarkhalifa.me)

<p align="center">
  <img src="https://capsule-render.vercel.app/api?type=waving&color=0:79ADAD,45:396685,100:21384A&height=120&section=footer" alt="Newsify Footer Banner" width="100%" />
</p>
