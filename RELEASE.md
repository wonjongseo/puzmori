# Puzmori 출시 준비

## 재현 가능한 검증
- Flutter 3.50.1 / Dart 3.14.0 기준 pub get 성공, 정적 분석 문제 없음, 자동 테스트 94개 통과 (1.3.2-dev). Android SDK 및 Xcode 부재로 네이티브 빌드 미검증. 아래 멀티플레이 출시 게이트도 함께 확인한다.
- GitHub Actions의 Android debug APK, iOS unsigned debug 빌드 확인 필요.
- 로컬 Android SDK / Xcode가 있는 환경에서 실행:

```bash
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=ADMOB_TEST_MODE=true
flutter build apk --debug --dart-define=ADMOB_TEST_MODE=true
# macOS + Xcode에서
flutter build ios --debug --no-codesign --dart-define=ADMOB_TEST_MODE=true
```

CI Linux SQLite 테스트는 libsqlite3.so.0를 사용한다. Windows 테스트에는 별도 SQLite 환경이 필요할 수 있다.

## iOS 의존성 설정 (Xcode 직접 실행 시)

병합 후 기존 Xcode 창을 닫고 프로젝트 루트에서 실행한다.

```bash
flutter clean &&
flutter pub get &&
(cd ios && pod install) &&
open ios/Runner.xcworkspace
```

`Runner.xcodeproj`가 아니라 `Runner.xcworkspace`를 열어야 한다. Debug/Release/Profile 각각의 Flutter xcconfig는 해당 Pods-Runner 설정을 포함한다. CocoaPods가 설치되지 않은 Mac은 먼저 설치한다. GeneratedPluginRegistrant 파일은 생성물이므로 직접 수정하지 않는다. 필요 시 CLI에서 `flutter run --dart-define=ADMOB_TEST_MODE=true`로 기기 빌드를 시도한다. iOS 빌드 성공은 실제 Mac/기기에서 확인해야 한다.

## AdMob
- Android/iOS 앱 식별자는 `com.wonjongseo.puzmori`이며, 운영용 App ID 및 3개 광고 단위가 기본값으로 등록되어 있다.
- 디버그: Google 공식 샘플 광고 단위만 사용. Release/Profile에서 테스트하려면 `--dart-define=ADMOB_TEST_MODE=true`. 네이티브 App ID는 실제 Puzmori ID를 사용한다.
- Release는 운영 광고 기본 활성화. Profile은 기본 비활성화이며 별도 테스트 또는 운영 플래그 필요. 운영 광고 없는 빌드: `--dart-define=ADMOB_ENABLED=false` 또는 Release에서 `--dart-define=ADMOB_PRODUCTION_ENABLED=false`(명시적 테스트 모드는 별도).
- 광고 ID는 기존 ADMOB_ANDROID_* / ADMOB_IOS_* 환경 변수로 필요한 경우 재정의 가능. 잘못된 형식 또는 Google 샘플 광고 단위는 운영에서 거부하며 UMP canRequestAds를 확인한다.
- Android App ID: `ca-app-pub-9712392194582442~6789141649` (Gradle 기본값, admobAppId로 재정의 가능). iOS App ID: `ca-app-pub-9712392194582442~6804172258` (Info.plist).
- 운영 광고 단위 및 보상형 상품명 Reward:

| 플랫폼 | 배너 | 전면 | 보상형 |
|---|---|---|---|
| Android | ca-app-pub-9712392194582442/7076082102 | ca-app-pub-9712392194582442/2686245106 | ca-app-pub-9712392194582442/7747000092 |
| iOS | ca-app-pub-9712392194582442/9223733297 | ca-app-pub-9712392194582442/6050775043 | ca-app-pub-9712392194582442/1084941711 |

- 운영 빌드 (서명 준비 및 운영 승인 후):

```bash
flutter build appbundle --release
# macOS / Xcode / Apple 서명 준비 이후
flutter build ipa --release
```

- 테스트 광고 빌드:

```bash
flutter run --dart-define=ADMOB_TEST_MODE=true
flutter build apk --release --dart-define=ADMOB_TEST_MODE=true
flutter build ipa --release --dart-define=ADMOB_TEST_MODE=true
```

- UMP: AdMob Privacy & messaging에서 적용 지역 메시지 설정·게시. EEA/UK/스위스 등 대상 지역 테스트, SDK 요구 개인정보 옵션 제공 확인.
- Google 테스트 기기로 로드/닫기/실패/보상 완료, 광고 빈도 제한, 인터넷 끊김, 앱 배경 복귀, 언어 변경을 검증한다. 직접 운영 광고를 클릭하지 않는다.
- iOS SDK의 SKAdNetwork 목록 및 ATT 정책(추적을 하지 않는 경우 ATT를 무조건 요구하지 않음), 실제 광고 데이터 공개 요건 확인.
- 앱-ads.txt 인증, 실제 스토어 연결 및 AdMob 앱 심사 상태 확인.
- 광고 기능/정책 공식 출처: https://developers.google.com/admob/flutter/quick-start
  https://developers.google.com/admob/flutter/privacy
  https://developers.google.com/admob/flutter/test-ads

## Android 서명
1. Play Console 앱을 생성하기 전에 식별자 `com.wonjongseo.puzmori`가 실제 소유자의 고유 ID인지 확인한다. 출시 후 변경하면 기존 앱 업데이트가 아닌 별도 앱이 된다.
2. 실제 Android 업로드 키를 안전한 로컬에 생성한다. `android/key.properties.example`을 `android/key.properties`로 복사해 경로/비밀번호를 로컬에 입력한다.
3. Gradle release signing이 해당 키를 사용하는지 확인한다. 키 파일이 없으면 로컬 테스트를 위해 debug signing으로 대체되며 Play 배포에는 부적절하다.
4. 서명된 .aab를 내부 테스트 트랙에 먼저 배포한다. keystore와 비밀번호는 절대 Git에 올리지 않는다.
5. Play App Signing, 데이터 보안, 광고 포함, 타깃 연령 및 콘텐츠 등급, 개인정보 처리방침, 스토어 목록 확인.

## iOS 서명
1. Xcode에서 실제 Apple Developer 팀 선택, Bundle ID 등록.
2. CocoaPods 또는 사용 SDK의 Flutter 연동, 최소 지원 iOS, 최신 Xcode 정책에 맞게 빌드 검증.
3. Release archive, TestFlight 내부 테스트, App Store Connect 연령 등급·개인정보·광고 관련 항목 입력.
4. AppIcon과 세로/가로 iPhone/iPad 화면, UMP 및 추적 선택 확인.
5. 실제 심사 제출/출시는 계정 소유자 인증과 승인 이후 진행.

## 개인정보 처리방침 준비 (게시 전 검토·수정)
- 앱 핵심 게임은 회원가입 없이 실행하며, 게임 진행·선호 설정·점수·XP는 SQLite로 기기에 저장한다.
- 광고 기능을 켜면 Google Mobile Ads 및 UMP SDK가 광고 제공·측정·동의 처리를 위해 정보를 처리할 수 있다. 실제 수집 항목/처리 목적/국가/보존기간은 사용한 SDK, AdMob 설정, 실제 빌드에 따라 검토한다.
- 게임 내부 설정의 초기화로 로컬 게임 진행과 기록을 삭제할 수 있다. 광고 동의는 별도 개인정보 선택 항목에서 관리한다.
- 게시용 문서에는 실제 개발자/사업자 이름, 연락처, 적용 정책, Google 광고 관련 정보, 연령 타깃 등을 정확히 반영한다.
- 정책 안내: https://policies.google.com/privacy 및 https://policies.google.com/technologies/ads
- 스토어 제출 전 실제 접근 가능한 개인정보 처리방침 URL을 게시하고 앱/스토어에 연결한다. 이 문서는 법률 자문이나 배포용 최종 정책이 아니다.

## QA 출시 게이트
- [x] Flutter/Dart 정적 분석
- [x] 50개 규칙 엔진 생성/랜덤 입력/저장 복구
- [x] 50개 화면 360×720 렌더링 위젯 테스트
- [x] 실제 SQLite 재실행 복구/중복 XP 테스트
- [ ] Android APK/AAB 및 iOS 실기기/서명된 IPA
- [ ] 각 게임의 인터랙션/승패/레벨 다양성 및 60fps 실기기 QA
- [ ] 모든 언어의 폰트/레이아웃 및 접근성 QA
- [ ] 실제 광고 테스트/운영 구성/동의 정책/권한
- [ ] 개인정보 문서 URL, 스토어 이미지, 등급, 심사, 출시


## 멀티플레이 출시 게이트 (1.3.0-dev)
- [x] Dart 자동 테스트 89개(신규 멀티플레이 6개 포함), 실제 로컬 TCP 소켓 연결 및 정적 분석
- [MULTIPLAYER.md](MULTIPLAYER.md)의 SDK 및 플랫폼별 설치/테스트 절차를 따른다.
- [ ] iOS Swift Package 해석 및 Android Google Play Services 의존성 빌드
- [ ] 2~4대 실제 네트워크, Bluetooth/로컬 네트워크 권한, 동일 Wi-Fi 검색/수동 IP, Android↔iOS
- [ ] EOS 정식 SDK와 개발자 프로젝트 설정, 네이티브 빌드 및 서로 다른 인터넷망·relay 경유 연결
- [ ] 공개/코드 방, 참가 거부/시간초과, 준비/보드 턴/점수 결과/5라운드, 배경 전환·이탈·재입장, 게임 중 광고 없음
- [ ] EOS/Google 권한 및 데이터 처리, 닉네임·주소 공유 사실을 개인정보 처리방침 및 플랫폼 데이터 공개 항목에 반영
- 온라인 기능을 실제 검증하지 못한 빌드는 온라인 기능이 비활성화된 상태로만 검토하며, 전체 멀티플레이 출시 완료로 표시하지 않는다.


## 무과금 멀티플레이 출시 확인 (1.3.1-dev)
- [ ] 매 릴리즈 공식 EOS 무료 정책 및 실제 개발자 계약/클라이언트 권한 확인 후에만 EOS_FREE_SERVICES_CONFIRMED=true 적용.
- [ ] 이용량/중계 증가 시 자동 유료 과금 서비스 미포함; 별도 서버/DB 및 기업 유료 계약 없음.
- [x] 무료 설정 누락 시 EOS 초기화 호출 0건(더미 자격증명 빌드 포함), 요청 제한 정책 테스트, 근거리/Wi-Fi 진입 UI 및 TCP 회귀 테스트. 총 93개 통과.
- [ ] 실제 EOS SDK 연결 및 요청 제한 오류 시 유료 fallback 없이 중단 확인, Android/iOS 실기기 근거리 통신 QA.
- EOS 정책은 향후 바뀔 수 있으며 앱이 가격 변경을 자동 감지하는 것은 아니다. 유료 조건이 도입되면 온라인 비활성 빌드를 배포한다.


## 온라인 이용 제한 UX (1.3.2-dev)
- [x] 정적 분석 문제 없음, 전체 테스트 94개 및 무료 승인 더미 설정 별도 위젯 테스트 통과(제한 표시/카운트다운/로컬 전환/재활성화; 실제 EOS 미호출).
- [ ] 실제 EOS 요청 빈도/서비스 할당량 제한 발생 시 현지화 카드·초 단위 재시도 안내 및 대체 모드 행동 검증.
- [ ] 재시도 대기 중 신규 온라인 요청 차단, 기존 게임 유지, Bluetooth·Wi-Fi 전환은 독립 동작, 대기 만료 시 사용자 수동 재시도.
- 일일 사용량 제한/추가 과금이라는 잘못된 안내는 표시하지 않는다.
