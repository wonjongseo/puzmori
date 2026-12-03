# Puzmori release compliance and publication checklist

## Website publication (free hosting)
- Existing repository: https://github.com/wonjongseo/wonjongseo.github.io
- Branch: feat/puzmori-release-site. Adds only puzmori/ pages and root app-ads.txt; preserves existing home site. Merge into main, then check Pages settings for the actual publishing source (main / root). Do not overwrite unrelated website or publisher entries.
- Required endpoints after publication:
  - https://wonjongseo.github.io/puzmori/
  - https://wonjongseo.github.io/puzmori/privacy.html
  - https://wonjongseo.github.io/puzmori/support.html
  - https://wonjongseo.github.io/app-ads.txt
- The last must return HTTP 200 and plain text: google.com, pub-9712392194582442, DIRECT, f08c47fec0942fa0. Confirm line matches AdMob console. AdMob crawls the hostname root, not /puzmori/app-ads.txt.
- The developer must confirm the policy reflects actual handling of support email, retention, age audience, SDKs, business identity and applicable laws before public release. The policy is an authored draft, not legal certification.
- In Play Store developer website / App Store marketing URL use the app website; in both set privacy URL and support/contact. Request app-ads.txt verification and check AdMob app readiness.

## Data safety / App Privacy working inventory (not pre-filled official declarations)
| Data | Source / purpose | Handling to verify |
|---|---|---|
| Game saves, favorites, progress, scores, preferences, XP | SQLite | Local only, OS backup possible; reset in settings |
| Nickname, room, local address, gameplay state | LAN / Nearby | Shared to peers for connection/gameplay, trusted LAN only; direct TCP is plaintext |
| Device/IP identifiers, approximate location, ad interactions, performance/diagnostics | Google Mobile Ads + UMP | Advertising, analytics/measurement, consent, fraud prevention; SDK may share with partners |
| Nearby usage diagnostics | Google Play services Nearby | Google SDK collection and OS Usage & diagnostics choice |
| Email address, inquiry, voluntarily attached screenshot | User-initiated mail | Support response; voluntary, retention and deletion policy owner confirmation |
| Bluetooth / local-network / location permission on older Android | Discovery and connectivity | Not GPS movement tracking in app; do not mark as no location without checking SDK/permission behavior |

- Determine actual age audience and answer Families/child-directed / COPPA questions; no automatic child-directed designation has been made.
- iOS: no explicit ATT permission prompt currently. Do not track without permission; review Google ad configuration and actual SDK/privacy manifest output. If any cross-app tracking is used, implement ATT and truthful disclosures before release. SKAdNetwork attribution is not an ATT substitute.
- Generate Xcode archive privacy report; inspect all SDK manifests/signatures and required-reason APIs. Do not declare reasons not actually used. SDK documentation: https://developer.apple.com/support/third-party-SDK-requirements/
- Android: confirm target API >=36 for new apps as of 2026-12-03 and 16 KB native page-size support. Flutter 3.50 default compile/target 36, min 24; verify merged manifest and bundle. Inspect generated SDK dependency manifests and permissions.
- App Store: as of 2026-04-28 requires Xcode 26+ with iOS/iPadOS 26+ SDK. Minimum deployment target is distinct from build SDK; Flutter 3.50 raised app minimum to iOS 15.
- No EOS, paid relay or custom server. No user account creation; local reset available. Confirm OS backup behavior and support email handling.
- Review UMP messages in AdMob console for applicable markets, age policy, SDK settings and ads readiness. Never click live ads during verification.

## Official references (checked 2026-12-03)
- https://developer.apple.com/app-store/review/guidelines/
- https://developer.apple.com/app-store/app-privacy-details/
- https://developer.apple.com/support/upcoming-requirements/requirement-20260428a/
- https://support.google.com/googleplay/android-developer/answer/10144311
- https://support.google.com/googleplay/android-developer/answer/11926878
- https://support.google.com/admob/answer/9363762
- https://developers.google.com/admob/android/privacy/play-data-disclosure
- https://developers.google.com/admob/ios/privacy/data-disclosure
- https://developers.google.com/admob/ios/quick-start
- https://developers.google.com/nearby/connections/overview
- https://docs.flutter.dev/release/breaking-changes/android-build-tool-minimum-versions

## CI and actual release
- Main commit 33a74d0b41e775d132e4b3db465e42d31931906d run 47126251902: formatting failed (7 files), analyze/test skipped, Android failed because Gradle 8.14 < 9.3.1; iOS failed parsing project during automatic SwiftPM migration.
- Release branch addresses observed toolchain mismatch: Gradle 9.3.1, AGP 9.1.1, Kotlin 2.4.10, legacy DSL/Kotlin flags retained, Flutter's automatic SwiftPM integration disabled while manually added Nearby Swift package remains, iOS min 15.0. CI runs analysis and tests before format gate and adds release AAB/unsigned iOS checks. This does not constitute a passing run.
- Run flutter pub get, dart format lib test, flutter analyze, flutter test, flutter build appbundle --release --dart-define=ADMOB_TEST_MODE=true, flutter build ios --release --no-codesign --dart-define=ADMOB_TEST_MODE=true. Commit formatter changes separately. Release signing, actual production advertising verification and external console approvals are not simulated.
- App privacy policy, support, metadata and source tests are prepared. Pages publication, AdMob verification, store submission, screenshots from actual builds, final CI and actual devices remain release gates.


## Optional non-consumable ad removal (1.5.0-dev)
The feature is gated off by default. Before enabling it, register and approve the store product, verify purchase / restoration / cancellation / refund in both stores, review actual SDK disclosure and publish updated policies in all five languages. Purchases are processed by Apple or Google; the app handles product identifier, transaction entitlement and on Android a signed purchase receipt and signature in local app storage. The developer does not collect these records through a custom server. Android local validation does not provide the same assurance as secure backend validation, and refund detection is limited when offline. Do not embed a private key or service-account credentials. Verify purchase data handling and backup behavior with actual store builds.
