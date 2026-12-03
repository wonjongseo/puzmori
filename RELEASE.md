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
- [ ] 최신 코드 Flutter/Dart 정적 분석(기존 버전 통과 이력만 있음)
- [ ] 최신 코드 50개 규칙 엔진 생성/랜덤 입력/저장 복구 회귀
- [ ] 최신 코드 50개 화면 360×720 렌더링 회귀
- [ ] 최신 코드 SQLite 재실행 복구/중복 XP 회귀
- [ ] Android APK/AAB 및 iOS 실기기/서명된 IPA
- [ ] 각 게임의 인터랙션/승패/레벨 다양성 및 60fps 실기기 QA
- [ ] 모든 언어의 폰트/레이아웃 및 접근성 QA
- [ ] 실제 광고 테스트/운영 구성/동의 정책/권한
- [ ] 개인정보 문서 URL, 스토어 이미지, 등급, 심사, 출시


## 멀티플레이 출시 게이트
- [ ] iOS Swift Package 해석 및 Android Google Play Services 의존성 빌드.
- [ ] 2~4대 실제 기기, Bluetooth/로컬 네트워크 권한, 동일 Wi-Fi 검색/수동 IP, Android↔iOS.
- [ ] 방 코드, 참가 거부/시간초과, 준비/보드 턴/점수 결과/5라운드, 배경 전환·이탈·재입장, 게임 중 광고 없음.
- [ ] Google Nearby 관련 권한 및 데이터 처리, 닉네임·주소 공유 사실을 개인정보 처리방침 및 플랫폼 데이터 공개 항목에 반영.
- 앱 용량 문제로 EOS SDK와 인터넷 대전은 제거했다. 향후 앱 크기와 무료 정책을 검토해 재도입 가능. 기존 설치 파일은 로컬에서 삭제하고 Flutter/CocoaPods를 다시 빌드한다.
- [ ] 변경 후 분석·자동 테스트·APK/AAB/IPA 빌드 및 용량 비교. 현재 미검증.


## 2026-12-03 출시 준비 갱신
- [STORE_LISTING.md](STORE_LISTING.md) 5개 언어 스토어 등록 초안, [RELEASE_COMPLIANCE.md](RELEASE_COMPLIANCE.md) 데이터 공개·웹 게시·광고·빌드 체크리스트 참고.
- 앱 설정에 개인정보 처리방침 5개 언어 및 웹 링크 추가. 웹 페이지 및 app-ads.txt는 별도 기존 사이트 저장소 feat/puzmori-release-site 브랜치에 준비(게시 전), 앱 저장소 docs/release-site에 원본 보존.
- CI 실행 47126251902에서 Android Gradle 8.14, iOS 자동 SwiftPM migration, Dart format 실패 확인. Flutter 3.50용 도구 버전 및 CI 수정, iOS 최소 15.0(Flutter 요구). 현재 재검증 필요. 앱의 수동 Nearby Swift Package는 유지. GitHub Actions 결과에서 최신 커밋의 분석·테스트·Android 및 iOS 빌드 성공을 확인해야 한다.
- 신규 iOS 앱 업로드 Xcode 26+ / SDK 26+, Android target API 36 이상 확인. 실제 스토어 서명·정책·신고·웹 게시 및 광고 계정 승인은 개발자 환경에서 완료한다.


## 1.4.0-dev 추가 검증
- 이전 fix/release-ci에서 Dart 분석 통과 및 98개 테스트 통과 이력은 있으나 포맷 실패, Android 광고 SDK/Gradle 9 비호환 빌드 실패가 있었다. 이번 브랜치는 google_mobile_ads 8.0.0, AGP 9.2.1, Gradle 9.4.1로 설정을 변경했으며 검증 완료가 아니다.
- flutter pub get / dart format lib test / flutter analyze / flutter test 후 pubspec.lock 변경을 반영한다. CocoaPods 잠금에 기존 광고 SDK가 남아 pod install이 실패하면 정확한 충돌 Pod를 확인해 업데이트하고 다시 빌드한다.
- 매치3 별 연쇄 및 무한 종료, 스테이지 이동, 2층 마작, 기하 탱그램, 3개 노노그램 크기, 정렬 색수, 체스 정답, 벽돌/핀볼 목숨·보너스와 저장 회귀를 검증한다.
- 연습 모드에서 광고·XP·기록이 발생하지 않는지, BGM 전환 및 무음, 고대비, iPad 공유, 재대결, Android/iOS 알림 허용/거부/취소/재부팅/시각 변경, 스토어 평가 요청을 실제 기기에서 확인한다.
- 알림은 사용자가 활성화할 때 권한을 요청하며 19시 현지 시간 기준 로컬 예약(정확한 시각 보장 없음), 스토어 공유와 평가 기능은 OS/스토어 서비스를 사용한다. 알림 언어는 활성화 시 설정 언어를 사용한다. 실제 SDK·스토어 개인정보 공개와 정책 페이지 검토 필요.
- 광고 제거 상품은 미구현 상태다. 상품 등록·가격·구매/복원·환불 및 영수증 검증·광고 entitlement 연동이 완료되기 전 구매 버튼을 노출하지 않는다.
- 최신 자동 테스트 및 Android/iOS 실제 빌드 결과는 미확인. 실기기만 남았다고 판단하지 않는다.


## 1.5.0-dev — 광고 제거 및 최신 검증
- Play Console / App Store Connect에서 비소모성 상품 `puzmori_remove_ads` 생성, 가격·판매 지역·심사 정보 등록. 광고 제거는 일회성 구매이며 별도 구독이 아니다. Android 공개 라이선스 키를 로컬 ~/.gradle/gradle.properties에 `puzmoriBillingKey=...`로 입력(서비스 계정이나 비밀키 금지). iOS StoreKit 2 검증 사용.
- 테스트/출시 빌드에서 명시적으로 `--dart-define=IAP_ENABLED=true` 지정. 기본값 false로 상품 준비 전에 결제 화면 노출을 차단한다. 실제 상품 가격 조회/구매/취소/보류/복원/중복 구매/환불/계정 변경/오프라인 상태, 광고 제거 및 무료 힌트 검증 필요. 서버를 두지 않아 Android 서명 검증과 캐시의 부정 사용 및 오프라인 환불 확인에 한계가 있다.
- 구매 활성화 전에 개인정보 정책과 스토어 등록 자료의 구매 항목을 갱신·검토한다. 기존 광고 ID 및 UMP 정책 유지.
- iOS SDK 업그레이드 시 프로젝트 루트에서 flutter pub get 및 flutter precache --ios 후 `(cd ios && pod update google_mobile_ads Google-Mobile-Ads-SDK GoogleUserMessagingPlatform --repo-update)`. 업데이트된 ios/Podfile.lock 및 pubspec.lock을 실제 도구 결과로 커밋한다. CI 동일 단계 반영. CocoaPods 잠금 파일을 수동으로 조작하지 않는다.
- 1.5.0-dev 매치 특수 조합/순차 해금/SQLite 재오픈, 모든 새 모드/기존 저장, 연속 물리 및 드래그, UI 접근성, 음악/햅틱, 연습 모드, 구매 연동을 검증한다. 최신 전체 자동 테스트 및 양 플랫폼 빌드 성공 확인 전 출시 금지.
