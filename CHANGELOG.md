# Changelog

## [1.16.1](https://github.com/JongHyun070105/how-about-this/compare/v1.16.0...v1.16.1) (2027-01-02)


### Bug Fixes

* **a11y:** improve contrast, large-font safety, button semantics, and input selection ([6f1d03c](https://github.com/JongHyun070105/how-about-this/commit/6f1d03c324d97530cddb29abb27e9875030e6984))
* **a11y:** improve ReviewActionButton/HistoryCard/CacheClearTile/RestaurantList contrast, touch targets, and dialog ref safety ([b851357](https://github.com/JongHyun070105/how-about-this/commit/b8513579faf011d5758caba5754e2ea21bbb579a))
* **android,ui:** bump google-services to 4.4.2 for Crashlytics v3 and preserve ChoiceChip semantics ([c683feb](https://github.com/JongHyun070105/how-about-this/commit/c683feb05c37e118e6da7be1492ce12ea42e125a))
* **android:** keep ic_stat_notification drawable from release resource shrinking ([5f0fdf3](https://github.com/JongHyun070105/how-about-this/commit/5f0fdf305197e55a71133c2e8fcc0d05fc437070))
* **app:** harden in-app update, NotificationService init, SettingsSheet, HistoryScreen, and FoodInsight payload ([6e09d43](https://github.com/JongHyun070105/how-about-this/commit/6e09d4377a8a7fd2bd3391eea5647b03ddf37523))
* **auth:** clear in-flight request on token invalidation, preserve AuthException errors, and guard missing image files ([58cffa1](https://github.com/JongHyun070105/how-about-this/commit/58cffa1a960988cf04c6f887265bf8ba9ef86eae))
* **auth:** harden AuthService refresh races and transient errors, bound AppAttestation timeouts, and validate ConfigService Firebase keys ([1e5e552](https://github.com/JongHyun070105/how-about-this/commit/1e5e55216ca415cb2296b24c48b44018d618f302))
* **ci:** resolve npm audit vulnerabilities in ci-tools (tar ^8.2.3) ([5777a00](https://github.com/JongHyun070105/how-about-this/commit/5777a006666ff9540954a5517fe0329a5a2e9cdc))
* **ci:** update glob override and resolve ci-tools npm audit vulnerabilities ([4440a49](https://github.com/JongHyun070105/how-about-this/commit/4440a49d83c28957b4bd312a04532121819bcc2e))
* **ci:** update tar override to ^8.2.3 and resolve npm audit vulnerabilities in ci-tools ([4788b75](https://github.com/JongHyun070105/how-about-this/commit/4788b75fe6c477923c6a5911f600e47d20fbbcd4))
* core startup/Crashlytics hardening, data/parser resilience, UI navigation fixes, and Worker streaming decode ([4ff51f7](https://github.com/JongHyun070105/how-about-this/commit/4ff51f72233b86e8142bdb83e81c6b20ab0aa121))
* **core:** harden ErrorWidget layout, filter cached recommendations, and bound NetworkUtils probes ([578da78](https://github.com/JongHyun070105/how-about-this/commit/578da78aa97685738f7b2d65e9266a7ba93b0238))
* **core:** prevent Firebase duplicate-app retry crash, pre-init Crashlytics crash, and broken iOS store link ([2921445](https://github.com/JongHyun070105/how-about-this/commit/292144568b1e7b20e2c1e8500d7980571714fc72))
* **core:** type runBoundedStartupTasks callbacks as Future&lt;void&gt; Function() ([e3a77fc](https://github.com/JongHyun070105/how-about-this/commit/e3a77fcd4392132d820b77802db6fee858d740d8))
* **data:** harden ErrorHandler, recommendation cache fallback, and GeminiResponseParser ([804c6f1](https://github.com/JongHyun070105/how-about-this/commit/804c6f1ef04f36309fb17c5cc898b103dce04462))
* **flow:** prevent offline SplashScreen false security block and preserve ApiException in image validation ([3155a19](https://github.com/JongHyun070105/how-about-this/commit/3155a19d589f536c6b8a26e049ca83d9eea58e22))
* harden AdService/RemoteConfig/SplashScreen/Worker I/O, keep Android notification icon, and fix dark-mode contrast ([ee90ecd](https://github.com/JongHyun070105/how-about-this/commit/ee90ecd4015639db968a17b7f2338ebbeba00235))
* harden Auth/Attestation/Config/Storage/Time/Quota services, fix modal races, dark-mode contrast, and layout overflows ([24a52e7](https://github.com/JongHyun070105/how-about-this/commit/24a52e7430b5c6958779148aff4978b62ccf75b8))
* harden auth/proxy errors, location & dialog flows, release logging, Worker JWKS, and deps ([3d4958f](https://github.com/JongHyun070105/how-about-this/commit/3d4958fdb35c9fa65bb492aca96ec2d14a0e639b))
* harden screens, a11y contrast/targets, Config/Usage services, and migrate notifications v20 ([df48c9a](https://github.com/JongHyun070105/how-about-this/commit/df48c9a429cc3998abb7afb25f7067cefeac7108))
* harden storage, services, caching, and UI/a11y reliability ([399902c](https://github.com/JongHyun070105/how-about-this/commit/399902c48f681d29ac06dd09c87e6f87591200af))
* **location:** map LocationException to noLocation, guard permission dialog re-entry, and fix EditReviewDialog/SettingsSheet overflow ([4cf03a9](https://github.com/JongHyun070105/how-about-this/commit/4cf03a9b9d2d6c51c7db6eff7baf8f344cd1ae2e))
* **screens:** prevent Onboarding/SecurityBlock overflow and block Back dismissal on Splash error dialogs ([3661548](https://github.com/JongHyun070105/how-about-this/commit/3661548fc4443f7ab43b7b6bea4abd24f2e5deb1))
* **security:** suppress release logcat stack leaks, redact JSON secrets, and bound Splash startup ([3b41936](https://github.com/JongHyun070105/how-about-this/commit/3b41936e07dad06526d483067a3ce4752bb239ad))
* **services:** add ConfigService failure backoff and defer UsageTrackingService cache mutations ([e685490](https://github.com/JongHyun070105/how-about-this/commit/e685490143524c49c009c9edf79dfec56af36a08))
* **services:** prevent storage read-error wipes, sleep-stale TTLs, offline quota bypass, and harden ApiProxyService and DeliveryAppLauncher ([92f9772](https://github.com/JongHyun070105/how-about-this/commit/92f9772d4d9ea5859be5e0a13029b276f848c670))
* **services:** recover AdService on show error, guard RemoteConfigService pre-init, and count only liked category stats ([87006c4](https://github.com/JongHyun070105/how-about-this/commit/87006c41faf1e2ef735c00d7f76579f3470c82f4))
* **services:** serialize notification/review operations and guard WeatherViewModel refresh races ([dadf0aa](https://github.com/JongHyun070105/how-about-this/commit/dadf0aa2a9df45f447a6e1e02ab946fb7b5d9416))
* **storage:** guard ReviewHistoryNotifier against load-failure wipe and defer UserPreferenceService cache updates ([62c0bff](https://github.com/JongHyun070105/how-about-this/commit/62c0bff77b3218f091bfc52d8e496ae85fb7a944))
* **ui:** fix dark-mode and pastel foreground contrast across buttons, cards, charts, and security block screen ([84d88bf](https://github.com/JongHyun070105/how-about-this/commit/84d88bf61a6d9afa485584b83ecd924b57bf12bb))
* **ui:** fix SettingsSheet modal feedback, NotificationTile dark switch contrast, and RecommendationDialogButtons error handling ([830cf84](https://github.com/JongHyun070105/how-about-this/commit/830cf840084d5a97cf1f8becad526aef6a95fea4))
* **ui:** guard TodayRecommendation modal flow, surface AI labeling errors, and fix dark contrast and overflows ([c4a3bf0](https://github.com/JongHyun070105/how-about-this/commit/c4a3bf08fe61bc3ad9afbbbd71aa932063553265))
* **ui:** hide loading overlay behind dialog, bound PieChart/DeliveryAppOptionList layouts, and harden AnimatedLoadingIndicator ([f1af043](https://github.com/JongHyun070105/how-about-this/commit/f1af0433e193a4478d5b470edb63fd3fca8515a7))
* **ui:** improve RestaurantSearchScreen resume/stale state, ReviewSelectionScreen back navigation, and OnboardingScreen theming ([da19391](https://github.com/JongHyun070105/how-about-this/commit/da19391903468cc8fe987a92e2f46cb7f7f4d842))
* **worker:** bypass edge cache on forced JWKS refresh and preserve 504 timeout handling on Gemini body read ([5ae835f](https://github.com/JongHyun070105/how-about-this/commit/5ae835f86cc8dd0ad86e45375f1a56983e6c019c))
* **worker:** bypass edge-cached App Check JWKS on key rotation and add dev wrangler bindings ([c37a252](https://github.com/JongHyun070105/how-about-this/commit/c37a2522f3d670e7d6e42d091e046e50983fd87b))
* **worker:** remove cross-request JWKS I/O sharing, fail-closed App Check default, stream GeminiProxyV2, and surface JWT config errors ([8cccac4](https://github.com/JongHyun070105/how-about-this/commit/8cccac4cf256c214a42e71fd9e9db678e1d845d7))


### Performance Improvements

* **worker:** eliminate duplicate 6MB JSON parse and base64 regex validation in GeminiProxyV2 ([313c3f6](https://github.com/JongHyun070105/how-about-this/commit/313c3f628ac48a9d6bbabf5886ad31f7455d9274))
* **worker:** stream-decode JSON in readJsonWithLimit, short-circuit base64 length check, and tighten deviceId validation ([9528ce8](https://github.com/JongHyun070105/how-about-this/commit/9528ce8973ed8c9a10a9a7487795c26c80c60424))

## [1.16.0](https://github.com/JongHyun070105/how-about-this/compare/v1.15.0...v1.16.0) (2026-12-22)


### Features

* **worker:** enable App Check enforcement and clean up unused KV/header config ([d31fe3b](https://github.com/JongHyun070105/how-about-this/commit/d31fe3b7ca517201fc1d8a3892be5205b2344734))


### Bug Fixes

* **android:** remove broad io.flutter keep rule that broke R8 deferred-components stripping ([02aaf4b](https://github.com/JongHyun070105/how-about-this/commit/02aaf4b246ab2346d5a6780727f9e2c43081bbe2))
* app bugs, UI rebuild/memory perf, Worker App Check hardening, and Android/CI cleanup ([a2513d7](https://github.com/JongHyun070105/how-about-this/commit/a2513d7187074ccd9637ef6f166298c487bd2a3c))
* **app,worker:** dependency bumps, UTF-8 JSON decoding, auth/cache/client lifecycle & rate-limiter error handling ([ae89336](https://github.com/JongHyun070105/how-about-this/commit/ae893365222acc800c48c432cf8c231060952ab3))
* **app,worker:** harden App Check JWKS rotation, atomic storage writes, cache & config guards ([219fcd2](https://github.com/JongHyun070105/how-about-this/commit/219fcd2e96c99b81acfa21879a567219cad6fc63))
* **app,worker:** harden App Check JWKS rotation, atomic storage writes, cache & config guards ([425568c](https://github.com/JongHyun070105/how-about-this/commit/425568c9a518e140117312543940b68bdd3b11f9))
* **app,worker:** preserve UTF-8 JSON decoding, guard auth/cache/client lifecycle, and handle rate-limiter errors ([0f906fd](https://github.com/JongHyun070105/how-about-this/commit/0f906fd89fe8682510387a580256fb383ca62be5))
* **app:** close HTTP clients on dispose, guard ad lifecycle, and remove sync disk I/O in UI ([d30741b](https://github.com/JongHyun070105/how-about-this/commit/d30741bd6dfe4588d1e0d3ee68d7594c7edf52a0))
* **app:** enforce image validation, sync notification history, guard security errors, and dedup weather fetch ([d0d1f4c](https://github.com/JongHyun070105/how-about-this/commit/d0d1f4c00ff6aacfcf647525d87c2932dcf859b0))
* **app:** guard async lifecycle, prevent false Crashlytics/file deletion, and batch preference writes ([c7f99ba](https://github.com/JongHyun070105/how-about-this/commit/c7f99bacb2994cfdac9c005f30884a5d48b4232a))
* **app:** guard async lifecycle, prevent false Crashlytics/file deletion, and batch preference writes ([87d6a20](https://github.com/JongHyun070105/how-about-this/commit/87d6a20a0416be7b4d500b9c3461f4952723f5fa))
* **app:** keep httpClientProvider alive for consumers and fix AdService showAd completer race ([880b25d](https://github.com/JongHyun070105/how-about-this/commit/880b25d27298744cb24cc2352e66c3747143eba2))
* **app:** normalize empty streak categories, add store/map launch fallbacks, and guard screen lifecycles ([bb88f8b](https://github.com/JongHyun070105/how-about-this/commit/bb88f8b541be8c89d56903554577063bdb1b505e))
* **app:** normalize empty streak categories, add store/map launch fallbacks, guard screen lifecycles & bump CLI deps ([c824a8d](https://github.com/JongHyun070105/how-about-this/commit/c824a8d84ce2524c52ebc0dc555214259f8c31ce))
* **app:** prevent history race/data-loss, guard disposed providers, and batch daily usage writes ([ebc092d](https://github.com/JongHyun070105/how-about-this/commit/ebc092d4e50778814a900a030ef9d10e3b93fd76))
* **auth,network,storage:** serialize auth storage, add 401 retry, and harden service caches ([8693700](https://github.com/JongHyun070105/how-about-this/commit/86937008bd25de28b06c4a704edc3fa90cc51d0b))
* **ci,platform:** harden CI test concurrency, worker delete gate, release notes script, and mobile manifests ([4527529](https://github.com/JongHyun070105/how-about-this/commit/4527529de2e95a6ee22648a3ce5bfbf5b2b22769))
* compare app update versions by semantic precedence ([507ee93](https://github.com/JongHyun070105/how-about-this/commit/507ee93173294351aebeb889f81f4b00cdde06c8))
* defer notification permission and remove dead widgets ([11f1d09](https://github.com/JongHyun070105/how-about-this/commit/11f1d09890a381da67ff51feff3d0ce55aeda24d))
* encode JWT payloads as UTF-8 ([3ad482d](https://github.com/JongHyun070105/how-about-this/commit/3ad482d24c39265c7e971c87d4d0c2fbdd33d730))
* harden update/config parsing, splash lifecycle, and bump compatible deps ([bfbc71e](https://github.com/JongHyun070105/how-about-this/commit/bfbc71e2d079ff38feffa1d6f4b4e765bbd025b1))
* harden update/config parsing, splash lifecycle, and bump compatible deps ([bb70d1b](https://github.com/JongHyun070105/how-about-this/commit/bb70d1bf450950c07c193f387fd637f21db57c9c))
* harden Worker, CI/CD, mobile manifests, services, UI lifecycle, and test suite ([16b0e87](https://github.com/JongHyun070105/how-about-this/commit/16b0e87a125223ca55c6ebe05f0f41a9add1ba93))
* history race & disposed provider safety, batched usage writes, and tooling updates ([5de979b](https://github.com/JongHyun070105/how-about-this/commit/5de979b71ceaa889cad26a3f0b5b5133fec91cf4))
* keep usage date fallback on Korea time ([912aa9a](https://github.com/JongHyun070105/how-about-this/commit/912aa9ab9a7314b883ee285d3b41e3ff89ba7cb7))
* **media,parser,notification:** fix square image resize, JSON trailing commas, notification persistence, and helpers ([6285640](https://github.com/JongHyun070105/how-about-this/commit/62856404d7a56ca0a46eacb9b785e08d5b69dc39))
* **presentation:** block loading overlay taps, fix WeatherViewModel, SplashScreen, and recommendation flow ([0081c49](https://github.com/JongHyun070105/how-about-this/commit/0081c499d40dcbb3abdf599e2a3485aecdff107e))
* refresh food insights for changed history ([69c6a43](https://github.com/JongHyun070105/how-about-this/commit/69c6a43ee903f445c7726bb8fc710790cfd4bdf8))
* refresh food insights when history changes ([943d522](https://github.com/JongHyun070105/how-about-this/commit/943d5226a975c489ea198246ad6eb54c370e9258))
* refresh food insights when history changes ([6da683b](https://github.com/JongHyun070105/how-about-this/commit/6da683b288f1fd35c34f38a16819a6813942e113))
* request notifications only when enabled ([d8cd815](https://github.com/JongHyun070105/how-about-this/commit/d8cd815ab2d06cd8e9048af4ac86b31534ce1145))
* **review:** address Codex PR [#195](https://github.com/JongHyun070105/how-about-this/issues/195) findings on App Check, AuthService, and ReviewViewModel ([a71ec05](https://github.com/JongHyun070105/how-about-this/commit/a71ec05abc20aedbe7d0047ac69c10bba7c0d7e6))
* **security,ci,ui:** deep hardening across Worker, Flutter auth/quota/storage, UI, and CI/CD ([1f19d2e](https://github.com/JongHyun070105/how-about-this/commit/1f19d2e1a48452b540a93d937ec2d2765f256223))
* **security,ci,ui:** deep hardening across Worker, Flutter auth/quota/storage, UI, and CI/CD ([c565c13](https://github.com/JongHyun070105/how-about-this/commit/c565c13d875809485e80805e3345ee9701a4df69))
* **services:** guard ServerTimeService cache writes with generation counter ([980d0e4](https://github.com/JongHyun070105/how-about-this/commit/980d0e41840fa44eb96676a051a53448ed952ab1))
* **services:** harden weather, server-time, and cache services and bump firebase-tools ([741c4cd](https://github.com/JongHyun070105/how-about-this/commit/741c4cd8c9023051e6409d6df81096d79d4322de))
* **services:** harden weather, server-time, and cache services and bump firebase-tools ([853e93f](https://github.com/JongHyun070105/how-about-this/commit/853e93ff82236192096a26b49ede8d5b3c9792d1))
* stabilize AI insight cache key ([0f8c514](https://github.com/JongHyun070105/how-about-this/commit/0f8c5145aef358bca9dbdb575fb8733674f0cfaf))
* **state,concurrency:** harden AdService, search/review state, preferences, insight, and settings ([e746655](https://github.com/JongHyun070105/how-about-this/commit/e746655980fc1df48a91e2acf15cdca3d3b83b63))
* **state,concurrency:** harden AdService, search/review state, preferences, insight, and settings ([ea6ec57](https://github.com/JongHyun070105/how-about-this/commit/ea6ec57a25e9566891a48bc9deb41342e8761909))
* **ui,review:** harden ReviewViewModel, ReviewScreen, ReviewSelectionScreen, stats chart, and widget perf ([7b42a74](https://github.com/JongHyun070105/how-about-this/commit/7b42a74f36a8e74f7c74ccc83a60e93cc8d48ebc))
* **ui:** fix invisible settings icon, clipboard newlines, null chip color, empty roulette guard & stale insight race ([1f361b6](https://github.com/JongHyun070105/how-about-this/commit/1f361b6bc841a1443b674c6901e50941e76ef039))
* **ui:** fix invisible settings icon, clipboard newlines, null chip color, empty roulette guard, and stale insight race ([f0dc37e](https://github.com/JongHyun070105/how-about-this/commit/f0dc37e826435a00b71d733f75a931f2ce56f0cb))
* **ui:** harden dialogs and recommendation tap lifecycle guards ([18c7856](https://github.com/JongHyun070105/how-about-this/commit/18c78560a53e354e0c94cb39892ef12989ca7871))
* **ui:** harden dialogs and recommendation tap lifecycle guards ([bb3dcce](https://github.com/JongHyun070105/how-about-this/commit/bb3dcce30dfc1650567630af81d52528c63a3bdc))
* update worker tooling and production deploy target ([765945d](https://github.com/JongHyun070105/how-about-this/commit/765945dde6099621c62d71cdbac84bc2a90aad46))
* use Korea date for daily usage reset ([e2cd513](https://github.com/JongHyun070105/how-about-this/commit/e2cd513ccb95f39a5324c8c7f6f22f2df4b446bd))
* **viewmodel:** abort recommendation flow when context unmounts across awaits ([998caef](https://github.com/JongHyun070105/how-about-this/commit/998caef7850a7eae210b26de9a5b2234d35bcd38))
* **worker:** harden App Check JWKS backoff/config/logging, food-insight trim, cache isolation, and stream cleanup ([17b9ee4](https://github.com/JongHyun070105/how-about-this/commit/17b9ee49b09f381669cf72e0136a33f36b890eed))
* **worker:** harden async error handling, upstream status mapping, validation, and App Check ([0a9b432](https://github.com/JongHyun070105/how-about-this/commit/0a9b4322fd75dabfbd1205a4d6a206c4291229ba))
* **worker:** isolate food insight cache keys and enforce upstream fetch timeouts ([f679395](https://github.com/JongHyun070105/how-about-this/commit/f6793950a4dafbf2c351c75e55d13bf3551d0458))
* **worker:** record JWKS forced-refresh attempt before fetch to enforce cooldown on failures ([5352c14](https://github.com/JongHyun070105/how-about-this/commit/5352c14d119b08658248923a38580e66e5ad008e))


### Performance Improvements

* **app:** parallelize auth init, reuse regexes, and improve cache LRU eviction ([8c6a797](https://github.com/JongHyun070105/how-about-this/commit/8c6a797a000dddb5849d6a0f17fc9623fd93ca9e))
* **assets:** optimize embedded PNGs in category SVGs and remove unused images ([e46479f](https://github.com/JongHyun070105/how-about-this/commit/e46479fb686d195dbe406a33f512015dd5fde9fa))
* **ui:** avoid ReviewScreen keystroke rebuilds, stop SplashScreen SVG string leak, and cache AppTheme ([5ef1077](https://github.com/JongHyun070105/how-about-this/commit/5ef10777ebc3384798b754b04e2a75d0ced6ead8))
* **ui:** share single shimmer AnimationController in SkeletonList/SkeletonGrid ([6ccb3fb](https://github.com/JongHyun070105/how-about-this/commit/6ccb3fbf0f8a37f913ad84cd9f66afb8967754f5))

## [1.15.0](https://github.com/JongHyun070105/how-about-this/compare/v1.14.0...v1.15.0) (2026-10-17)


### Features

* Add Gemini AI release notes generation to CI/CD & remove unused Cloudflare staging worker ([678685e](https://github.com/JongHyun070105/how-about-this/commit/678685e67994ab76e5a0fba5bc3b7f547286dac0))
* add platform attestation and atomic rate limits ([#119](https://github.com/JongHyun070105/how-about-this/issues/119)) ([321c92e](https://github.com/JongHyun070105/how-about-this/commit/321c92e810289ba6c5b02779bfc683a3f1720e1f))
* Gemini 3.5 Flash-Lite 모델 전환 및 보안/버그 패치 (v1.8.2) ([f54c936](https://github.com/JongHyun070105/how-about-this/commit/f54c936794b4b3bcbd264809cd57a8aa925b6747))
* **security:** harden API proxy, sanitize prompt inputs, and optimize memory caches ([ca02704](https://github.com/JongHyun070105/how-about-this/commit/ca02704bdbdedb6a76ba9bb7d27ad790774947ab))
* 광고 시청 중 AI 리뷰 병렬 사전생성(Prefetch) 및 리뷰 선택 카드 모던 리디자인 ([e06a747](https://github.com/JongHyun070105/how-about-this/commit/e06a747e6f33b7f6f12323ca568e64a6ed844a66))
* 추천 다이얼로그 좋아요 선택 시 근처 음식점 검색 화면 자동 이동 연동 ([237d9ef](https://github.com/JongHyun070105/how-about-this/commit/237d9ef1dcafef5af62aac674d955cec0e504758))


### Bug Fixes

* Android 15+ 16 KB 메모리 페이지 크기 지원 (rootbeer-lib 최신화) ([#106](https://github.com/JongHyun070105/how-about-this/issues/106)) ([d5fe8a8](https://github.com/JongHyun070105/how-about-this/commit/d5fe8a8bc19a3aae6b949d8f65bc8346835157a7))
* **android:** Support 16 KB page sizes for Android 15+ by updating rootbeer-lib to 0.1.1 ([5bb6699](https://github.com/JongHyun070105/how-about-this/commit/5bb66995c5aeceb4ae523fef33eb16240cb0434a))
* CI/CD Fastlane Play Store en-US 메타데이터 오류 해결 및 개인맞춤형 선호도 정합성 보완 ([1c45815](https://github.com/JongHyun070105/how-about-this/commit/1c45815fceeb5608158358ca902e0a3ac260c4af))
* **ci:** fall back when AI release notes contain invalid values ([1220ef2](https://github.com/JongHyun070105/how-about-this/commit/1220ef24a2ff4f2f12e48424e3d6264737501aa9))
* **ci:** pin bundled Wrangler action ([#127](https://github.com/JongHyun070105/how-about-this/issues/127)) ([9801d7f](https://github.com/JongHyun070105/how-about-this/commit/9801d7f1342dee6bf28aba8ab33eb07362179c2c))
* **ci:** restore compatible dependencies for firebase-tools ([1e338ce](https://github.com/JongHyun070105/how-about-this/commit/1e338cec4b849e83b2195fa2e42829b2bedc86f9))
* **ci:** restore compatible dependencies for firebase-tools ([860ff99](https://github.com/JongHyun070105/how-about-this/commit/860ff990d9813ff27d713c4159e8248d91b00340))
* harden rate-limit cleanup and optimize Worker hot paths ([ce22d5f](https://github.com/JongHyun070105/how-about-this/commit/ce22d5fbe06ba67c0f54bdd9223a3bf928761988))
* harden rate-limit cleanup and optimize Worker hot paths ([4ac6011](https://github.com/JongHyun070105/how-about-this/commit/4ac6011b67392a7debd25dc11a09bd99dbe3a79a))
* integrate develop release note safeguards ([0b900f8](https://github.com/JongHyun070105/how-about-this/commit/0b900f84e42596b96eeb0e315197a7184830b1d6))
* integrate develop safeguards and reviewed action updates ([d49ccd7](https://github.com/JongHyun070105/how-about-this/commit/d49ccd7b2e80e03cd330789c42b80181ba8504dd))
* Resolve image validation false-positive, remove info tip button, and clean button spinner ([93cdb2b](https://github.com/JongHyun070105/how-about-this/commit/93cdb2b0a377f40e5a21899cdf265d53c770d0a6))
* **security:** harden request and release pipelines ([#125](https://github.com/JongHyun070105/how-about-this/issues/125)) ([d6df3f4](https://github.com/JongHyun070105/how-about-this/commit/d6df3f41e4d0e2de5f8cc527bd290d50f5cc4570))
* 추천 다이얼로그 pop 전 Navigator 인스턴스 사전 참조 확보로 안전한 화면 전환 보장 ([5963600](https://github.com/JongHyun070105/how-about-this/commit/596360084f973c49e39ca1d2620131b9dd79048d))

## [1.14.0](https://github.com/JongHyun070105/how-about-this/compare/v1.13.0...v1.14.0) (2026-07-12)


### Features

* add repository aquarium ([#98](https://github.com/JongHyun070105/how-about-this/issues/98)) ([82ca8e2](https://github.com/JongHyun070105/how-about-this/commit/82ca8e2ac8512360dacb09edeaf88aa0dfa9e736))

## [1.13.0](https://github.com/JongHyun070105/how-about-this/compare/v1.12.4...v1.13.0) (2026-06-16)


### Features

* **permission:** 메인 진입 후 위치/알림 권한 요청하도록 변경 ([212487c](https://github.com/JongHyun070105/how-about-this/commit/212487cb28222cf36f4838187f1d0d8e16f681b2))
* **permission:** 메인 진입 후 위치/알림 권한 요청하도록 변경 ([39c47d8](https://github.com/JongHyun070105/how-about-this/commit/39c47d87e17c3f6388dbcd833bdf34a655463384))
* show permissions on main screen after onboarding ([5c2a6d9](https://github.com/JongHyun070105/how-about-this/commit/5c2a6d9e814cb5f6e815b0b50cb2cf9e875d6ce7))


### Bug Fixes

* **test:** weather_viewmodel tests align with error-state handling ([a46f52f](https://github.com/JongHyun070105/how-about-this/commit/a46f52fad1bda05f76f4d901c125a33e71a28d4f))

## [1.12.4](https://github.com/JongHyun070105/how-about-this/compare/v1.12.3...v1.12.4) (2026-06-08)


### Bug Fixes

* handle wrapped review JSON responses ([9b26567](https://github.com/JongHyun070105/how-about-this/commit/9b2656719a389fc172242b78d0bb44bb602a8794))
* handle wrapped review JSON responses ([d7ee84b](https://github.com/JongHyun070105/how-about-this/commit/d7ee84b96aaef6e2824115a7b1867e5c42b918cf))
* tolerate trailing commas in Gemini JSON ([e216e25](https://github.com/JongHyun070105/how-about-this/commit/e216e251af6fd128dcfdf3ca0335a3883a405fa4))
* tolerate trailing commas in Gemini JSON ([38bf934](https://github.com/JongHyun070105/how-about-this/commit/38bf934c60305713f23c2ab2281d4cf91124e6c5))

## [1.12.4](https://github.com/JongHyun070105/how-about-this/compare/v1.12.3...v1.12.4) (2026-06-06)


### Bug Fixes

* tolerate trailing commas in Gemini JSON ([e216e25](https://github.com/JongHyun070105/how-about-this/commit/e216e251af6fd128dcfdf3ca0335a3883a405fa4))
* tolerate trailing commas in Gemini JSON ([38bf934](https://github.com/JongHyun070105/how-about-this/commit/38bf934c60305713f23c2ab2281d4cf91124e6c5))

## [1.12.3](https://github.com/JongHyun070105/how-about-this/compare/v1.12.2...v1.12.3) (2026-06-04)


### Bug Fixes

* classify config fallback as non-error ([8104f15](https://github.com/JongHyun070105/how-about-this/commit/8104f15b6e6ca3e59a5f07dab17ab16cbc13bf4b))
* classify config fallback as non-error ([a695922](https://github.com/JongHyun070105/how-about-this/commit/a6959220ec01b5868d15ef4719ede851df1ab827))
* handle Gemini markdown fence variants ([7538f79](https://github.com/JongHyun070105/how-about-this/commit/7538f7949db6f3194fab689803aba1e025102c89))
* handle Gemini markdown fence variants ([38ca9ff](https://github.com/JongHyun070105/how-about-this/commit/38ca9ff8dcdb9695dc941fd88a256ed8cb5c4797))
* parse Gemini JSON wrapped in prose ([c253960](https://github.com/JongHyun070105/how-about-this/commit/c2539604df501419441a8264e03f2129d2c66028))
* parse Gemini JSON wrapped in prose ([3e9ee99](https://github.com/JongHyun070105/how-about-this/commit/3e9ee99993bca7fbb05ca3dd47c5a3798666724e))

## [1.12.2](https://github.com/JongHyun070105/how-about-this/compare/v1.12.1...v1.12.2) (2026-06-01)


### Bug Fixes

* satisfy CI QA formatting ([9e2d357](https://github.com/JongHyun070105/how-about-this/commit/9e2d357d41242f2da78d14f537ac6579438a7e9a))
* satisfy CI QA formatting ([028074a](https://github.com/JongHyun070105/how-about-this/commit/028074a8b4ac183b580919f3cfb002ce6e0a140b))

## [1.12.1](https://github.com/JongHyun070105/how-about-this/compare/v1.12.0...v1.12.1) (2026-05-26)


### Bug Fixes

* cicd.yml Firebase App Distribution 배포 CLI 전환 ([2982c5a](https://github.com/JongHyun070105/how-about-this/commit/2982c5a7e7acddf234e914d1697a13a8cca5ed93))

## [1.12.0](https://github.com/JongHyun070105/how-about-this/compare/v1.11.0...v1.12.0) (2026-05-17)


### Features

* test 파일 추가 및 기타 작업 진행 ([9bb3ec2](https://github.com/JongHyun070105/how-about-this/commit/9bb3ec2592a573caf79a8f1689eeeb7bed673919))
* test 파일 추가 및 기타 작업 진행 ([3d13d54](https://github.com/JongHyun070105/how-about-this/commit/3d13d54d7811d3c17039ab7d13373f2bee4ff4fe))

## [1.11.0](https://github.com/JongHyun070105/how-about-this/compare/v1.10.0...v1.11.0) (2026-05-11)


### Features

* Cloudflare Worker 리팩토링 ([4dec854](https://github.com/JongHyun070105/how-about-this/commit/4dec85438f7ecd9dc0f36f2de73c1e3d08f05297))
* Cloudflare Worker 리팩토링 ([ae06a2d](https://github.com/JongHyun070105/how-about-this/commit/ae06a2d253d3ed0d3bdab2ece8c3ce3607d17860))

## [1.10.0](https://github.com/JongHyun070105/how-about-this/compare/v1.9.0...v1.10.0) (2026-05-02)


### Features

* API 캐싱 적용 ([c951b87](https://github.com/JongHyun070105/how-about-this/commit/c951b8730bf8a0ae954d2b4286c513097e300021))
* API 캐싱 적용 ([298b4fb](https://github.com/JongHyun070105/how-about-this/commit/298b4fba019563728841d86e0f57bec54650b25c))
* 보안 차단 화면 구현 및 스플래시 화면 Race Condition 수정 ([86d5248](https://github.com/JongHyun070105/how-about-this/commit/86d5248dd677ff476ffe53c46d2adfbc72fcca85))
* 보안 차단 화면 구현 및 스플래시 화면 Race Condition 수정 ([615dbf1](https://github.com/JongHyun070105/how-about-this/commit/615dbf16335af679e011d9e952f5497d2575b473))

## [1.9.0](https://github.com/JongHyun070105/how-about-this/compare/v1.8.2...v1.9.0) (2026-04-30)


### Features

* flutter_jailbreak_detection 패키지 도입 ([7db394e](https://github.com/JongHyun070105/how-about-this/commit/7db394e30df60d164feefb4ca12ed1e1be2ffb9f))
* flutter_jailbreak_detection 패키지 도입 ([4417197](https://github.com/JongHyun070105/how-about-this/commit/4417197b9891051264e8a2740fe8a914f16232a5))
* 관심사 로직 분리 및 BannerAdWidget 컴포넌트 캡슐화, 단위 테스트 작성 ([1dda27a](https://github.com/JongHyun070105/how-about-this/commit/1dda27a7e1eff8de2691f8161d2d33d143052e85))

## [1.8.2](https://github.com/JongHyun070105/how-about-this/compare/v1.8.1...v1.8.2) (2026-04-21)


### Bug Fixes

* .toml 파일 재수정 ([8593d70](https://github.com/JongHyun070105/how-about-this/commit/8593d70d6d84309d3d36a0ad71f8e4671ee76672))
* **worker:** 해결을 위해 워크플로우 디버깅 단계 추가 및 wrangler 설정 최적화 ([c4ae452](https://github.com/JongHyun070105/how-about-this/commit/c4ae45255cb8e37530a8d4231ea450d43ab486c0))

## [1.8.1](https://github.com/JongHyun070105/how-about-this/compare/v1.8.0...v1.8.1) (2026-04-21)


### Bug Fixes

* 설정 파일 문법 오류 수정 ([914d86b](https://github.com/JongHyun070105/how-about-this/commit/914d86bbbbac29c16acb5d9b0a23178648dcda37))

## [1.8.0](https://github.com/JongHyun070105/how-about-this/compare/v1.7.0...v1.8.0) (2026-04-21)


### Features

* worker.js 업데이트 ([353590e](https://github.com/JongHyun070105/how-about-this/commit/353590ea11338288f99a4721b86fef60aaf7b2e7))
* worker.js 업데이트 ([603088b](https://github.com/JongHyun070105/how-about-this/commit/603088b34148d4de233cb6063a29a94bedb8e969))

## [1.7.0](https://github.com/JongHyun070105/how-about-this/compare/v1.6.0...v1.7.0) (2026-04-20)


### Features

* 온보딩 추가 ([25c0246](https://github.com/JongHyun070105/how-about-this/commit/25c024675ced8722a913aa7f9552b28cf0ccb976))


### Bug Fixes

* 루팅 감지 코드 수정등 ([7eadb07](https://github.com/JongHyun070105/how-about-this/commit/7eadb077dd235317d76437db2eeac3616c8ed7d0))

## [1.6.0](https://github.com/JongHyun070105/how-about-this/compare/v1.5.0...v1.6.0) (2026-03-09)


### Features

* 코드 리뷰 반영 ([ad64127](https://github.com/JongHyun070105/how-about-this/commit/ad64127e26a267be7d0ad36b4888b46facda3ae2))
* 코드 리뷰 반영 ([e303602](https://github.com/JongHyun070105/how-about-this/commit/e303602f4b3cb79c23eee9ac7d88efa36d16b05b))

## [1.5.0](https://github.com/JongHyun070105/how-about-this/compare/v1.4.0...v1.5.0) (2026-03-08)


### Features

* Firebase Remote Config를 도입하여 앱 리뷰 쿨다운 및 일일 사용량 제한 값을 원격 구성으로 관리… ([f2a477a](https://github.com/JongHyun070105/how-about-this/commit/f2a477a50622ec30da76693c130c8ef23e82fc05))
* Firebase Remote Config를 도입하여 앱 리뷰 쿨다운 및 일일 사용량 제한 값을 원격 구성으로 관리합니다. ([bcb73c5](https://github.com/JongHyun070105/how-about-this/commit/bcb73c567de14aae1668da6dd5767a5ac43d853d))

## [1.4.0](https://github.com/JongHyun070105/how-about-this/compare/v1.3.0...v1.4.0) (2026-03-07)


### Features

* Android 인앱 업데이트 기능 추가 ([1f6ea1f](https://github.com/JongHyun070105/how-about-this/commit/1f6ea1fc42cc9f406ec055eabe1d9cabfebd620b))
* Android 인앱 업데이트 기능 추가 ([74b46b0](https://github.com/JongHyun070105/how-about-this/commit/74b46b0dc2c9ae51524b34d411adfbd799dd02e5))
* 리뷰 및 오늘의 추천 뷰모델 로직을 개선했습니다. ([337daa6](https://github.com/JongHyun070105/how-about-this/commit/337daa6b4b4fdaa3b76bcadb711f6767a421adee))
* 리뷰 및 오늘의 추천 뷰모델 로직을 개선했습니다. ([dfa848d](https://github.com/JongHyun070105/how-about-this/commit/dfa848df8ff4d59a7f8215d152c69175dd5439ef))

## [1.3.0](https://github.com/JongHyun070105/how-about-this/compare/v1.2.0...v1.3.0) (2026-03-01)


### Features

* 인앱 리뷰 서비스를 추가하고 추천 로드 성공 시 리뷰 요청 로직을 연동합니다. ([3dfeee6](https://github.com/JongHyun070105/how-about-this/commit/3dfeee63706d7ad690ee5c1aa3e60830b15e017e))
* 인앱 리뷰 서비스를 추가하고 추천 로드 성공 시 리뷰 요청 로직을 연동합니다. ([7ae5ea0](https://github.com/JongHyun070105/how-about-this/commit/7ae5ea0748c17454754a5aa4f1bba2a5b35384ef))

## [1.2.0](https://github.com/JongHyun070105/how-about-this/compare/v1.1.0...v1.2.0) (2026-02-27)


### Features

* 캐시 관리 및 통합 크래시 리포팅 서비스를 추가하고, 알림 설정 시트를 앱 설정 시트로 확장 ([e2949d7](https://github.com/JongHyun070105/how-about-this/commit/e2949d73808613cb6a192d0aa0547cb2159e51e2))
* 캐시 관리 및 통합 크래시 리포팅 서비스를 추가하고, 알림 설정 시트를 앱 설정 시트로 확장 ([637c9d9](https://github.com/JongHyun070105/how-about-this/commit/637c9d9b2f7c36a18376464e1880ed1c51031e5e))

## [1.1.0](https://github.com/JongHyun070105/how-about-this/compare/v1.0.0...v1.1.0) (2026-02-25)


### Features

* codecov.yml 파일 추가 ([1ff89a7](https://github.com/JongHyun070105/how-about-this/commit/1ff89a70af4451271cbc8397a30f772654124c1d))
* codecov.yml 파일 추가 ([ba8f3f5](https://github.com/JongHyun070105/how-about-this/commit/ba8f3f522763c4ff2a55303b6b404ed2d365d234))

## 1.0.0 (2026-02-25)


### Features

* AI 개인화 인사이트 서비스 구현 ([1a532d7](https://github.com/JongHyun070105/how-about-this/commit/1a532d74370e43a7f2a4ba54f281451d8f95fc03))
* AI 기반 음식명 생성 기능 추가 및 UI/UX 개선 ([dc6081a](https://github.com/JongHyun070105/how-about-this/commit/dc6081a0e127a4f83568ee048d38da187e986e93))
* Allow review generation without ad in debug mode ([a0e4267](https://github.com/JongHyun070105/how-about-this/commit/a0e4267f10e2722a62bba34bbb27802f3bd46a2a))
* Apply SCDream font, enhance data persistence and security, add app update check, and improve overall performance and bug fixes. ([493e9b4](https://github.com/JongHyun070105/how-about-this/commit/493e9b42bddb96f03760d0e5d1d6cdecc9998c20))
* CICD 워크플로우에 ReviewDog 및 Codecov 통합을 추가하고, 자동 릴리스를 위한 release-please 워크플로우를 생성 ([fa5fad4](https://github.com/JongHyun070105/how-about-this/commit/fa5fad4b932aa4b1df76671123bd18e1eda90a0a))
* Configure splash screen to display app icon ([aa71a32](https://github.com/JongHyun070105/how-about-this/commit/aa71a326bc8e75ebd19a10fac91f62ea04061399))
* Core app features, fixes, and refactorings ([ae5e167](https://github.com/JongHyun070105/how-about-this/commit/ae5e1679b952c1959753ec70bb4ad9af2147e62a))
* equatable 패키지 추가 & 앱 버전 업그레이드 ([4ad5961](https://github.com/JongHyun070105/how-about-this/commit/4ad596123011e1738464306740683b20e0016fc1))
* Extensive refactoring and dependency management for iOS build issues\n\nThis commit includes significant refactoring across various parts of the application,\nincluding food providers, review screens, and recommendation logic.\nNew features like Clarity integration and user statistics have been added.\n\nKey changes and troubleshooting for iOS build:\n- Downgraded google_mobile_ads to version 5.1.0 in an attempt to resolve persistent Null check operator used on a null value error during iOS build.\n- image_picker temporarily commented out for build isolation.\n- Removed flutter_local_notifications and its related service.\n- Added new dependencies: clarity_flutter, fl_chart, timezone, geolocator, geocoding, permission_handler.\n- Updated various platform-specific generated files (android/, linux/, macos/, windows/) due to dependency changes.\n- Applied manual Xcode adjustments (e.g., embedding GoogleMobileAds.framework) to address native build issues.\n\nThe Null check operator used on a null value error in xcode_backend.dart persists,\nindicating a deeper issue with Flutter's native asset embedding process,\nlikely triggered by google_mobile_ads in this environment.\nFurther investigation and a bug report to the Flutter team are recommended. ([8ca583b](https://github.com/JongHyun070105/how-about-this/commit/8ca583bcebb875508260697338f5bfc35bfc2be8))
* Firebase Analytics, Crashlytics, Performance 플러그인 추가 ([b4afe8d](https://github.com/JongHyun070105/how-about-this/commit/b4afe8d64097b9b3beca0b5145660614ab614c8d))
* Firebase Core, Crashlytics, Analytics, Performance를 설정하고 초기화합니다. ([4d2868b](https://github.com/JongHyun070105/how-about-this/commit/4d2868b37ee707c8eea40e0e0999f3a3121a06ef))
* Implement ad load retry and fallback for review generation ([64da5c4](https://github.com/JongHyun070105/how-about-this/commit/64da5c4d22dd5fde3243a1fd8050fb87efce7625))
* Implement app name change, custom loading screen with image precaching and network check ([ccb48b2](https://github.com/JongHyun070105/how-about-this/commit/ccb48b2e341a4f3d5f09a0cec4a46d1f4803672f))
* Implement core features and UI enhancements ([231db59](https://github.com/JongHyun070105/how-about-this/commit/231db59d47448c88be01f9e1593b8d03156473dd))
* Implement core review generation logic and UI, remove test app ([15522f8](https://github.com/JongHyun070105/how-about-this/commit/15522f8a4474c8714f31ee9d16b1d0cd500f5968))
* Implement various UI/UX improvements and fixes ([8d7a8df](https://github.com/JongHyun070105/how-about-this/commit/8d7a8dfb3a33e9b3dbf13b3a195d76cff6b7b640))
* Implement various UI/UX improvements and fixes ([9e49682](https://github.com/JongHyun070105/how-about-this/commit/9e49682754aa318b7e74b567b1ecad993ec375d4))
* Implement various UI/UX improvements and fixes ([248e2c3](https://github.com/JongHyun070105/how-about-this/commit/248e2c3cb2f06fddeaa369a04bf38312644a3874))
* Implement various UI/UX improvements and fixes ([c99b56e](https://github.com/JongHyun070105/how-about-this/commit/c99b56ef9c60adec8618045e65db29959294de08))
* Integrate native security verification for Android and iOS ([97de28b](https://github.com/JongHyun070105/how-about-this/commit/97de28bc3bd962a6db679b237de5938d0e64fb18))
* Integrate native splash screen ([300b59f](https://github.com/JongHyun070105/how-about-this/commit/300b59fee67480d0d743166f4f1b0a4384a7b5ae))
* main/develop 브랜치별 안드로이드 빌드/배포 로직을 분리하고 CI/CD 트리거 조건을 확장 ([f22e4ca](https://github.com/JongHyun070105/how-about-this/commit/f22e4ca7e84be5662fdc705c915da82dda511fb2))
* Prevent immediate ad load failure dialog on screen entry ([3e923f0](https://github.com/JongHyun070105/how-about-this/commit/3e923f0206dae773c3560bdf88bbc5377704a752))
* Replace SnackBar with AlertDialog for ad/error messages and filter technical ad errors ([ec8738b](https://github.com/JongHyun070105/how-about-this/commit/ec8738bf8bec51380dd4b57b6dfd19989b95d2dd))
* setup CI/CD pipeline with Fastlane and GitHub Actions ([e0469d8](https://github.com/JongHyun070105/how-about-this/commit/e0469d889b568e3a3f4ff7e903c9b5fe321079f7))
* test 파일 삭제 ([fa5fe79](https://github.com/JongHyun070105/how-about-this/commit/fa5fe79535f0e7ea467428ffb60cb83e55c88085))
* Update AdMob ad unit IDs to production IDs ([28a30cf](https://github.com/JongHyun070105/how-about-this/commit/28a30cff018252c56caa83b1d4dddcbaaef0add0))
* Update app icon to PNG and generate launcher icons ([c36154c](https://github.com/JongHyun070105/how-about-this/commit/c36154cf4f9f463f3e84368bb9a21e73bd0337ea))
* version up ([9032630](https://github.com/JongHyun070105/how-about-this/commit/903263022a0beacdf480a6c50b6137ea499943a9))
* 리뷰 및 추천 기능 개선과 플랫폼별 설정 업데이트 ([fe45c44](https://github.com/JongHyun070105/how-about-this/commit/fe45c4428cea9b3adeb1e68a957c5816d1d8989a))
* 모델 및 서비스에 대한 단위 테스트를 추가 및 종속성 업데이트 ([edadcc2](https://github.com/JongHyun070105/how-about-this/commit/edadcc217018da32103affc345e1ef974864f062))
* 버전업그레이드 ([ac1aa93](https://github.com/JongHyun070105/how-about-this/commit/ac1aa9303cb65a581a1f50c08bd37ee65f818d88))
* 사용자 통계 다이얼로그 리팩토링 ([46ccd6c](https://github.com/JongHyun070105/how-about-this/commit/46ccd6c295361c7349cad718891af6698e343f5f))
* 사용자 통계에 요일별 선호 카테고리 분석 및 표시 기능을 추가하고, 음식 선택 기록 로직을 개선 ([84b8e9e](https://github.com/JongHyun070105/how-about-this/commit/84b8e9eb980766fb2af70f5ebda1f57a6ecc8e3a))
* 새로운 로거 서비스 도입 & 추천 기능에 대한 단위 테스트 및 CI/CD 배포 워크플로우 추가 ([a46eac1](https://github.com/JongHyun070105/how-about-this/commit/a46eac10e8800c8e9f053dfac62d68d8bf3ca4b2))
* 성능 개선 ([8290ca7](https://github.com/JongHyun070105/how-about-this/commit/8290ca7c417945e33f5a0b64797f40c8f2b55d56))
* 시스템 테마 모드에 따른 다크 모드 지원 & 테마 설정 리팩토링 ([a8b3c8a](https://github.com/JongHyun070105/how-about-this/commit/a8b3c8a24ba4a36e65fbbc408c1768e403925879))
* 알림 권한 확인 및 요청 로직을 개선 & 프롬프트 수정 ([a8b8727](https://github.com/JongHyun070105/how-about-this/commit/a8b8727d2fbdf70a2c4cf725330936ee0d0c51e0))
* 알림 아이콘을 추가 및 리뷰 기록 기반 알림 개인화 기능 구현 ([068c757](https://github.com/JongHyun070105/how-about-this/commit/068c757a87a209c3a486fa43ed5b926f239e1ab6))
* 앱 버전을 1.2.0으로 업데이트하고, CI/CD 워크플로우에 Flutter 캐싱을 추가하며 Android 빌드 번호 오프셋을 조정 ([0341e1a](https://github.com/JongHyun070105/how-about-this/commit/0341e1a69b486db057dbfdfef39de8f662150752))
* 앱 안정화 및 배포 준비 ([ccd289a](https://github.com/JongHyun070105/how-about-this/commit/ccd289a5138f16d4314db83b742f488f890ebfc3))
* 앱 업데이트 확인 타임아웃 추가, 인증 오류 메시지 개선, 추천 서비스 캐싱 및 필터링 로직 강화, iOS 플랫폼 버전 및 광고 SDK 업데이트 ([2e2e538](https://github.com/JongHyun070105/how-about-this/commit/2e2e53857640de4f7ac32149109cf4f615a333e5))
* 앱 이름 변경 및 히스토리 화면 ui 개선 ([0537eb2](https://github.com/JongHyun070105/how-about-this/commit/0537eb230d295a5604170522aa72a815c7982808))
* 앱 초기화 및 스플래시 화면 추가 & 불필요한 플랫폼 관련 파일 제거 & 핵심 서비스 및 데이터 계층 수정 ([f43a5c5](https://github.com/JongHyun070105/how-about-this/commit/f43a5c52caa9e6c1d01cb07325523dd0ca542100))
* 영어주석 한글화 ([8ebac33](https://github.com/JongHyun070105/how-about-this/commit/8ebac33753e629248331142fd51f519a5b221869))
* 요일별 선호도 기능 제거 & 알림 설정 및 히스토리 카드 UI 개선 ([baa5797](https://github.com/JongHyun070105/how-about-this/commit/baa57971fd574fa8a517c2725e2e8148a1eaa431))
* 인증 서비스 로깅 개선, HTTP 요청 타임아웃 추가 및 여러 서비스에 대한 테스트 코드 작성 ([5256d68](https://github.com/JongHyun070105/how-about-this/commit/5256d68ab9c9662aff0de177be7bfe4d523e62e2))
* 접근성 향상을 위해 UI 요소에 Semantics 위젯과 툴팁을 추가했습니다. ([86670cb](https://github.com/JongHyun070105/how-about-this/commit/86670cb27ceeb1d848ba28f7cff995459eafdb01))
* 주석 제거 ([bcff7a6](https://github.com/JongHyun070105/how-about-this/commit/bcff7a631f8696e09cac3fe5100b73e688a18149))
* 주석 제거 ([bda1e1e](https://github.com/JongHyun070105/how-about-this/commit/bda1e1e21a524c9cb09e27323ce5de85e28829cf))
* 추천 로직을 UseCase 및 Repository 계층으로 이동하고 로컬 캐싱을 추가 & FoodInsightCard 위젯을 리팩토링 ([9a0d0dc](https://github.com/JongHyun070105/how-about-this/commit/9a0d0dcf9afff29869cb1bae2c4c77443cacef55))
* 클린 아키텍처 기반 리뷰 및 추천 기능 구현과 UI 개선 및 테스트 코드 추가 ([58ca411](https://github.com/JongHyun070105/how-about-this/commit/58ca4111c3e02f765956719554854c71eb60107d))
* 테스트 파일 제거 ([62cd7c3](https://github.com/JongHyun070105/how-about-this/commit/62cd7c33038bbfe09990766e724f875cad1c8006))
* 푸시 알림 기능과 관련 설정 UI 추가 ([dbe37ce](https://github.com/JongHyun070105/how-about-this/commit/dbe37cece16989a3b099d512e40ecac57a6c9614))
* 프로젝트 전체 리팩토링 및 기능 추가 ([d511e2e](https://github.com/JongHyun070105/how-about-this/commit/d511e2e06993b54115c88ae6d7e7149ea062767d))


### Bug Fixes

* Android AAB 파일 경로 수정 ([9b12018](https://github.com/JongHyun070105/how-about-this/commit/9b120185c64393271f83e1a0b7639b252f5e00bf))
* CI/CD Firebase 앱 배포 시 앱 ID 인수에 큰따옴표 추가 ([c71b9c8](https://github.com/JongHyun070105/how-about-this/commit/c71b9c8d2ff8269a3360e5fe7bfde7ae6820d368))
* correct AAB path in Fastfile and add debug step ([1bbeab0](https://github.com/JongHyun070105/how-about-this/commit/1bbeab02de321e408bae36f39c39a821f6d7a723))
* Correct precaching method for SVG assets in LoadingScreen ([9c78afb](https://github.com/JongHyun070105/how-about-this/commit/9c78afbbf66ebaeb587698c6da51710c2142ec18))
* Define showAlertDialog and ensure precachePicture import in loading_screen.dart ([4da6bf4](https://github.com/JongHyun070105/how-about-this/commit/4da6bf4f40a0737e895f9bffacde00da6d7c7986))
* Enforce ad viewing for reviews and fix banner ad visibility ([e039519](https://github.com/JongHyun070105/how-about-this/commit/e039519394f7f1aef424aea777b40c517d2e208a))
* Ensure all imports are correct in today_recommendation_screen.dart and user_stats_dialog.dart ([7c4ffcc](https://github.com/JongHyun070105/how-about-this/commit/7c4ffcc3fedc8a02213efe45fc7a1cccf5ccd503))
* place service_account.json in android root directory ([9f04ed6](https://github.com/JongHyun070105/how-about-this/commit/9f04ed663786eb93916353fc804a9635c0344123))
* Resolve Undefined name 'kDebugMode' error ([1a347c0](https://github.com/JongHyun070105/how-about-this/commit/1a347c07355fa60767fd97fb6c2c717dac3fe796))
* Revert precacheImage to precachePicture and add explicit painting.dart import ([c809dbb](https://github.com/JongHyun070105/how-about-this/commit/c809dbbc9946d156dad9a68cfc37acfc62bc3829))
* setup Ruby and Gemfile for Fastlane execution ([4bfdfb6](https://github.com/JongHyun070105/how-about-this/commit/4bfdfb6d2c469e53e5bca2831fe7f4849c3235b3))
* update AAB path to standard Flutter build output location ([8744d5d](https://github.com/JongHyun070105/how-about-this/commit/8744d5da02105917720112ef6b96656c3e28ff92))
* update Java version to 17 for Android Gradle Plugin compatibility ([a5ab369](https://github.com/JongHyun070105/how-about-this/commit/a5ab369056ef6587d372586fb3ab4367b1249b60))
* Update package imports after app name change ([6fed698](https://github.com/JongHyun070105/how-about-this/commit/6fed698ebd40f0798adfa4c22ad4d4dd6692aebf))
* use APK for firebase distribution and finalize system enhancements ([f730499](https://github.com/JongHyun070105/how-about-this/commit/f7304997ff9e2e43374058460bd03ce619d01126))
* Use dynamic version code in Gradle and auto-increment in CI ([5bc4c55](https://github.com/JongHyun070105/how-about-this/commit/5bc4c558753322a8cf4d3005777662f5791c77e7))
* Use PaintingBinding.instance.precacheImage for SVG precaching in LoadingScreen ([953799f](https://github.com/JongHyun070105/how-about-this/commit/953799fdaf2d66d566d97de870204366454962a8))
* 빌드 번호 충돌 해결을 위해 오프셋을 200으로 상향 ([0247319](https://github.com/JongHyun070105/how-about-this/commit/0247319425f6f212b81033c04325ca7c1ae407ea))
* 음식명 중복 입력 수정 ([9fb5d64](https://github.com/JongHyun070105/how-about-this/commit/9fb5d641614ea0072c16d3dc899549c1a2fe2430))
* 패키지 버전 롤백 ([55312ee](https://github.com/JongHyun070105/how-about-this/commit/55312eecc19e4fc9a867443dddabd15ed2d9a1da))
