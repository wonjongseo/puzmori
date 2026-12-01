# Puzmori

**A little play, every day.** — 50 original offline puzzle and mini-game modes for Android and iOS.

- Flutter + GetX, SQLite local progress, English / 한국어 / 日本語
- Daily challenges, XP, palette collection, favorites, offline gameplay and local two-player games
- Optional Google AdMob monetization; development uses Google test ads

## Run

Tested with Flutter 3.50.1 (Dart 3.14.0). Use a configured Android/iOS device.

```bash
flutter pub get
flutter run --dart-define=ADMOB_TEST_MODE=true
flutter analyze
flutter test
```

- [제품 사양 / SPEC](SPEC.md)
- [운영 광고·서명·배포 체크리스트](RELEASE.md)
- [개발 협업 규칙](AGENTS.md)

This development build implements all 50 game entries. Native device validation and store submission are not yet complete. See the specification for simplified game modes and remaining quality checks.
