# Puzmori 멀티플레이 개발 및 배포

## 구조

자체 서버, 원격 DB, 상시 운영 VM 없이 참가 기기 한 대가 방의 권한을 맡는다.
같은 Wi-Fi는 TCP/Bonjour·NSD, 주변 기기는 Google Nearby Connections,
인터넷 대전은 Epic Online Services(EOS) Lobby 및 P2P/Relay를 사용한다.
인터넷 연결에는 EOS 서비스가 필요하며 무료 정책은 변경될 수 있다.
2026-12-02 공식 무료 라이선스 확인: 상업 게임의 EOS 가입/로비/P2P/relay는
호스팅료·사용자 수 과금 없이 사용 가능하다. 유료 기업용 보안 지원,
유료 중계, 별도 서버/DB, 과금 기반 서비스 및 유료 fallback을 사용하지 않는다.
API 사용 한도는 초과 과금이 아니라 요청 거절/제한으로 처리된다.
앱도 로그인/방 생성/검색/참가 각각 프로세스 단위 1분에 30건으로 제한하며(기존 자체 12건 제한 완화),
초과 시 롤링 윈도 만료까지 신규 온라인 요청을 중지한다. EOS 쿼터 오류 시
온라인 요청을 1분 쉬도록 한다. 일일 플레이 제한이나 과금 한도가 아니다.
온라인 화면에 제한 원인과 남은 앱 대기 시간, Bluetooth·근거리 및 같은 Wi-Fi
전환 버튼을 표시한다. 진행 중 게임을 중단하지 않으며, 사용자가 직접
재시도하거나 로컬 모드를 선택한다. 대기 만료 후 서비스가 여전히 요청을
제한할 수 있다.

## EOS 없이 실행 (근거리/같은 Wi-Fi/싱글)

```bash
flutter pub get
(cd ios && pod install) # macOS에서
flutter run --dart-define=ADMOB_TEST_MODE=true
```

기기 둘에서 멀티플레이 → 동일한 연결 종류 → 한 기기에서 방 생성,
다른 기기에서 발견된 방 선택 또는 방 코드 참가. 가까운 기기 연결은 양쪽
화면의 인증 코드를 비교한 뒤 확인한다. 같은 Wi-Fi에서 검색이 실패하면
호스트 화면의 IP:포트를 직접 입력한다. 권한이 차단되면 시스템 설정에서
Bluetooth/로컬 네트워크/주변 기기 등의 권한을 승인한 뒤 다시 시도한다.
공유기의 AP isolation이나 방화벽이 기기 간 연결을 차단할 수 있다.

## 인터넷 대전 활성화 (개발자 설정 및 매 릴리즈 무료 정책 확인)

1. [EOS 개발자 포털](https://dev.epicgames.com/portal/)에서 제품과 Sandbox,
   Deployment, 최소 권한의 **게임 클라이언트** 정책/자격증명을 설정한다.
   EOS Connect Device ID 로그인 및 Lobby 참가/생성/검색, 소유 로비 관리,
   P2P 네트워크 사용 권한을 확인한다. 서버용 관리자 키를 앱에 넣지 않는다.
2. 포털에서 공식 Android/iOS EOS SDK를 직접 내려받아 SDK 라이선스를 준수한다.
   SDK는 Git에 포함하지 않는다. 아래 구조로 SDK 파일을 배치한다
   (배포 버전마다 압축 내부 경로가 다를 수 있다).

```text
native/eos/sdk/
  android/
    eos-sdk.aar
    include/          # eos_sdk.h 및 전체 의존 헤더
    jni/
      arm64-v8a/libEOSSDK.so
      x86_64/libEOSSDK.so
  ios/
    EOSSDK.xcframework/
    include/          # eos_sdk.h 및 전체 의존 헤더
```

Android AAR 안의 네이티브 라이브러리를 CMake가 참조할 수 있게 추출한다.
```bash
cd native/eos/sdk/android
unzip -o eos-sdk.aar 'jni/*/libEOSSDK.so'
cd ../../../..
```
Android Studio SDK Manager에서 Flutter가 요구하는 NDK 및 CMake를 설치한다.
iOS는 Xcode/SPM 및 CocoaPods를 설치한다. 사용하는 SDK가 위 ABI/프레임워크
및 최소 OS 버전을 제공하는지 확인한다. SDK 버전 변경 시 네이티브 브리지
API 호환성을 확인한다.

3. `cp eos.local.example.json eos.local.json` 후 실제 값으로 변경한다.
   [무료 라이선스](https://onlineservices.epicgames.com/licensing)와 자신의
   계약/클라이언트 권한을 확인해 무료 서비스만 사용함을 확인했을 때만
   `"EOS_FREE_SERVICES_CONFIRMED": true`로 바꾼다(기본값 false).
   동의 플래그 또는 필수 자격증명이 하나라도 없으면 온라인 네이티브 초기화/호출은
   실행되지 않는다. 유료 조건이 도입되면 플래그를 false로 설정하고
   온라인 비활성 빌드를 배포한다. 현재 플래그가 향후 정책을 자동 감지하는
   것은 아니며 매 릴리즈 검토가 필요하다.
   제품 및 Deployment ID는 참가 기기 간 같아야 한다. 클라이언트 자격증명은
   앱 바이너리에서 추출될 수 있으므로 최소 권한이어야 하며 저장소에 올리지 않는다.
4. Android (환경 변수의 값은 파일에 설정한 EOS_CLIENT_ID와 동일하게 한다):

```bash
export ORG_GRADLE_PROJECT_eosClientId='YOUR_CLIENT_ID'
flutter run --dart-define-from-file=eos.local.json --dart-define=ADMOB_TEST_MODE=true
```

5. iOS (macOS에서):

```bash
flutter clean
flutter pub get
(cd ios && pod install)
flutter run --dart-define-from-file=eos.local.json --dart-define=ADMOB_TEST_MODE=true
```

   Xcode로 확인하려면 Runner.xcworkspace를 연다. 배포에도 동일한 define 파일을
   적용한다. 무료 확인 플래그 및 ID가 없으면 온라인 버튼은 비활성화되며 오프라인/근거리는
   자체 서버 없이 사용할 수 있다. SDK 및 프로젝트를 제공받지 않은 상태에서
   EOS 실제 인터넷 연결과 네이티브 SDK 컴파일은 검증하지 못했다.

## 검증 체크리스트

- 2~4대에서 같은 방 코드, 공개 검색/무작위 참가, 잘못된 코드/정원 초과,
  같은 게임/시드, 준비 상태 및 공통 시작, 뒤늦은 입력 무시, 결과 순위/파티 총점.
- 동일 Wi-Fi / 주변 기기: Android↔iOS 포함, 권한 거절 후 승인, Wi-Fi 격리,
  BT 끄기, 화면 전환, 이탈 및 재참가. 온라인: 서로 다른 Wi-Fi/셀룰러,
  NAT 제한/relay, EOS 장애 및 인증 실패. 호스트 종료 시 게임 중단.
- 서로 다른 해상도 및 영/한/일, 기존 50종 조작/소리/햅틱, 중간 광고 없음,
  대전 뒤 종료/광고 빈도, 오프라인 상태에서 싱글 게임.
- LAN은 평문 TCP로 신뢰하는 네트워크를 전제로 한다. 코드는 강력한 비밀키가
  아니며 공개 검색은 보안 인증이 아니다. 보드 규칙은 호스트에서 검증하지만
  기록 경쟁은 클라이언트 보고값을 사용하므로 상금 경쟁/공식 랭킹 용도 금지.
- EOS 약관 및 외부 서비스 무료 정책 확인:
  https://onlineservices.epicgames.com/licensing
- Google Nearby 공식 문서: https://developers.google.com/nearby/connections/overview
- EOS 공식 문서: https://dev.epicgames.com/docs/

- [EOS 공식 SDK 사용 제한](https://dev.epicgames.com/docs/epic-online-services/working-with-the-eos-sdk/conventions-and-limitations)
- 무료 정책 미승인/공란 자격증명/요청 제한 시 EOS 초기화를 차단하고
  로컬 모드가 계속 이용 가능한지 검증한다. 실제 EOS SDK/계정 통합은
  별도 실기기 테스트 필요.

- 이용 제한 UI 검증: 제한 종류/남은 시간 표시, 온라인 요청 비활성화,
  두 로컬 전환 버튼 동작, 모드 재진입 시 대기시간 유지, 만료 후
  설정이 완료된 온라인 빌드 재활성화. 실제 기기에서 EOS 한도 오류 및
  로컬 연결 대체 동작 확인 필요.
