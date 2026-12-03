# Puzmori

**A little play, every day.** — 50 original offline puzzle and mini-game modes for Android and iOS.

- Flutter + GetX, SQLite local progress, English / 한국어 / 日本語 / 简体中文 / Español (device-language detection and in-app selection)
- Daily challenges, XP, palette collection, favorites, offline gameplay and local two-player games
- Original garden characters, match/drop animations, ten synthesized sound cues, two original bundled background music tracks, native haptics, and localized first-play guides for all 50 games
- Swipe/flick board controls, animated Number Grove tiles, drag-to-steer paddles and cars
- Optional Google AdMob monetization; development uses Google test ads

## Run

Previous baseline tested with Flutter 3.50.1 (Dart 3.14.0); the game-feel update requires a fresh build and test run. Use a configured Android/iOS device.

```bash
flutter pub get
flutter run --dart-define=ADMOB_TEST_MODE=true
flutter analyze
flutter test
```

- [제품 사양 / SPEC](SPEC.md)
- [운영 광고·서명·배포 체크리스트](RELEASE.md)
- [개발 협업 규칙](AGENTS.md)

This development build implements all 50 game entries. Rebuild the native app (not just hot reload) after this update. Native device validation and store submission are not yet complete. See the specification for simplified game modes and remaining quality checks.


- [Store listing drafts](STORE_LISTING.md)
- [Release compliance and publication](RELEASE_COMPLIANCE.md)
