// Bundled copy: no network is required to read the policy.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'text.dart';

const privacyBaseUrl = 'https://wonjongseo.github.io/puzmori/privacy.html';
const privacyLanguages = ['en', 'ko', 'ja', 'zh-Hans', 'es'];
const privacyTitles = [
  "Privacy policy",
  "개인정보 처리방침",
  "プライバシーポリシー",
  "隐私政策",
  "Política de privacidad",
];
const privacyWebLabels = [
  "Open privacy policy in browser",
  "웹에서 개인정보 처리방침 보기",
  "ブラウザでポリシーを開く",
  "在浏览器中查看隐私政策",
  "Abrir política en el navegador",
];
const privacyDates = [
  "Effective: 3 December 2026",
  "시행일: 2026년 12월 3일",
  "施行日：2026年12月3日",
  "生效日期：2026年12月3日",
  "Vigente desde el 3 de diciembre de 2026",
];
const privacySections = [
  [
    [
      "Scope and contact",
      "This policy applies to Puzmori (com.wonjongseo.puzmori), operated by its developer. Contact: visionwill3322@gmail.com.",
    ],
    [
      "Local data",
      "No Puzmori account is required. Game saves, scores, preferences, favorites and reward records are stored on your device. The developer does not receive these records through a Puzmori server. Device backups are governed by your OS settings.",
    ],
    [
      "Nearby multiplayer",
      "Bluetooth and local network permissions enable discovery and connection. On some Android versions, discovery requires location permission; the app does not use it to track your movements. Your nickname, room information, local network address and game state may be visible to participants. Use a trusted network; direct LAN traffic is not encrypted by Puzmori. Google Nearby Connections may collect usage diagnostics on Android under Google settings.",
    ],
    [
      "Advertising",
      "Google Mobile Ads and User Messaging Platform (UMP) may process IP addresses (including approximate location), device/advertising identifiers, ad interactions, diagnostic and performance data, and consent choices for advertising, measurement, fraud prevention and service operation. Data may be shared with Google and its advertising partners and processed internationally. Choices and applicable law affect processing. See Google's privacy and advertising policies. No custom Puzmori analytics or remote game database is included.",
    ],
    [
      "Your choices and security",
      "You can manage applicable ad privacy choices in Settings, change OS permissions, reset local game data in Settings or uninstall. OS backups may require separate deletion. Refusing optional permissions leaves solo games available. No system can guarantee absolute security.",
    ],
    [
      "Support, retention and rights",
      "Email support is voluntary: your email address, message and any attachments you choose to send are received to respond to your request. Local data remains until reset or removal. Support correspondence is retained only as needed to resolve the request and meet legal obligations; third-party retention follows their policies. Contact the developer to request access, correction, deletion or other applicable privacy rights. Do not include sensitive information or another person's data.",
    ],
    [
      "Children and updates",
      "Parents or guardians should contact the developer with concerns about a child's data. We do not request a date of birth or create user accounts. The store age rating is not an assurance about ads. This policy may be updated when features or data handling change; the effective date will be updated.",
    ],
  ],
  [
    [
      "적용 범위 및 연락처",
      "이 방침은 개발자가 운영하는 Puzmori(com.wonjongseo.puzmori)에 적용됩니다. 문의: visionwill3322@gmail.com.",
    ],
    [
      "기기 내 데이터",
      "Puzmori 계정 가입은 필요하지 않습니다. 게임 진행, 점수, 설정, 즐겨찾기, 보상 기록은 기기에 저장됩니다. 개발자는 Puzmori 서버를 통해 이 기록을 수신하지 않습니다. 기기 백업은 운영체제 설정을 따릅니다.",
    ],
    [
      "근거리 멀티플레이",
      "블루투스 및 로컬 네트워크 권한은 주변 기기 검색과 연결에 사용됩니다. 일부 Android 버전은 검색에 위치 권한이 필요하지만 앱은 이동 경로 추적에 사용하지 않습니다. 닉네임, 방 정보, 로컬 네트워크 주소 및 게임 상태가 참가자에게 공유될 수 있습니다. 신뢰할 수 있는 네트워크를 이용하세요. 직접 LAN 통신은 앱에서 암호화하지 않습니다. Android의 Google Nearby Connections는 Google 설정에 따라 이용 진단 정보를 수집할 수 있습니다.",
    ],
    [
      "광고",
      "Google Mobile Ads와 User Messaging Platform(UMP)은 광고 제공, 측정, 부정 이용 방지 및 서비스 운영을 위해 IP 주소(대략적 위치 포함), 기기·광고 식별자, 광고 상호작용, 진단·성능 정보, 동의 선택을 처리할 수 있습니다. Google 및 광고 파트너와 공유되거나 해외에서 처리될 수 있으며 동의 및 관련 법률에 따라 달라집니다. Google 개인정보 및 광고 정책을 참고하세요. 별도의 Puzmori 분석 SDK나 원격 게임 DB는 포함하지 않습니다.",
    ],
    [
      "사용자 선택 및 보안",
      "설정에서 해당되는 광고 개인정보 선택을 관리하거나 로컬 게임 데이터를 초기화할 수 있으며 운영체제 권한 변경 및 앱 삭제도 가능합니다. OS 백업은 별도 삭제가 필요할 수 있습니다. 선택적 권한을 거부해도 싱글 게임은 이용할 수 있습니다. 절대적인 보안은 보장할 수 없습니다.",
    ],
    [
      "고객 지원·보관·권리",
      "메일 문의는 자발적이며 이메일 주소, 문의 내용 및 직접 첨부한 파일을 답변 목적으로 수신합니다. 로컬 데이터는 초기화 또는 삭제 시까지 보관됩니다. 문의 메일은 해결 및 법적 의무 이행에 필요한 기간만 보관하며 외부 서비스의 보관은 각 정책을 따릅니다. 열람·정정·삭제 등 적용되는 개인정보 권리 행사는 개발자에게 문의하세요. 민감정보나 타인 정보를 보내지 마세요.",
    ],
    [
      "아동 및 변경",
      "아동의 데이터에 우려가 있는 보호자는 개발자에게 문의해 주세요. 생년월일을 요청하거나 사용자 계정을 생성하지 않습니다. 스토어 연령 등급이 광고 적합성을 보장하지는 않습니다. 기능 또는 데이터 처리 변경 시 방침과 시행일을 갱신합니다.",
    ],
  ],
  [
    [
      "適用範囲・連絡先",
      "本方針は開発者が運営する Puzmori（com.wonjongseo.puzmori）に適用されます。連絡先：visionwill3322@gmail.com。",
    ],
    [
      "端末内データ",
      "Puzmori のアカウント登録は不要です。ゲームの進行状況、得点、設定、お気に入り、報酬記録は端末内に保存され、開発者の Puzmori サーバーへ送信されません。端末のバックアップは OS の設定に従います。",
    ],
    [
      "近距離対戦",
      "Bluetooth とローカルネットワーク権限は端末の検索・接続に使用します。一部の Android では検索に位置情報権限が必要ですが、移動経路の追跡には使用しません。ニックネーム、部屋情報、ローカルネットワークアドレス、ゲーム状態が参加者に共有されることがあります。信頼できるネットワークを利用してください。直接 LAN 通信をアプリで暗号化していません。Android の Google Nearby Connections は Google の設定に応じて利用状況の診断情報を収集する場合があります。",
    ],
    [
      "広告",
      "Google Mobile Ads と User Messaging Platform（UMP）は広告配信、測定、不正防止、サービス運営のため、IP アドレス（おおよその位置を含む）、端末・広告識別子、広告操作、診断・性能情報、同意の選択を処理することがあります。Google や広告パートナーと共有され、国外で処理される場合があります。処理は同意や適用法令により異なります。Google のプライバシー・広告ポリシーをご覧ください。独自の分析 SDK やリモートゲーム DB は含みません。",
    ],
    [
      "選択・安全性",
      "設定から該当する広告のプライバシー選択や端末内データの初期化を行えます。OS 権限の変更、アプリの削除も可能です。OS バックアップは別途削除が必要な場合があります。任意の権限を拒否しても一人用ゲームは利用できます。完全な安全性は保証できません。",
    ],
    [
      "サポート・保存・権利",
      "メール問い合わせは任意です。返信のためメールアドレス、本文、任意の添付ファイルを受領します。端末内データは初期化または削除まで、問い合わせは解決および法的義務に必要な期間のみ保存します。外部サービスの保存は各方針に従います。開示・訂正・削除等の権利については開発者へお問い合わせください。機微情報や第三者の情報は送らないでください。",
    ],
    [
      "子ども・変更",
      "お子様のデータについて懸念がある保護者は開発者へご連絡ください。生年月日の要求やアカウント作成は行いません。ストアの年齢区分は広告の適切性を保証しません。機能やデータ処理の変更に応じて方針と施行日を更新します。",
    ],
  ],
  [
    [
      "适用范围与联系",
      "本政策适用于开发者运营的 Puzmori（com.wonjongseo.puzmori）。联系：visionwill3322@gmail.com。",
    ],
    [
      "本地数据",
      "无需注册 Puzmori 账号。游戏进度、分数、设置、收藏和奖励记录保存在设备上，不会通过 Puzmori 服务器发送给开发者。系统备份遵循操作系统设置。",
    ],
    [
      "附近联机",
      "蓝牙和本地网络权限用于发现及连接设备。部分 Android 版本需要定位权限以发现设备，但应用不会用它跟踪移动轨迹。昵称、房间信息、本地网络地址和游戏状态可能与参与者共享。请使用可信网络；应用不加密直接 LAN 通信。Android 上的 Google Nearby Connections 可能依据 Google 设置收集使用诊断信息。",
    ],
    [
      "广告",
      "Google Mobile Ads 和 User Messaging Platform（UMP）可能处理 IP 地址（包括大致位置）、设备和广告标识符、广告互动、诊断与性能数据及同意选择，用于广告投放、衡量、防欺诈和服务运行。数据可能与 Google 及广告合作伙伴共享，并在境外处理。处理取决于同意及适用法律。请参阅 Google 隐私及广告政策。应用不含自有分析 SDK 或远程游戏数据库。",
    ],
    [
      "选择与安全",
      "您可在设置中管理适用的广告隐私选择、重置本地游戏数据，或修改系统权限及卸载应用。系统备份可能需单独删除。拒绝可选权限不影响单人游戏。无法保证绝对安全。",
    ],
    [
      "支持、保留与权利",
      "邮件咨询为自愿行为。开发者为回复咨询接收邮箱地址、正文及您主动附加的文件。本地数据保留至重置或删除，咨询邮件仅在解决问题及履行法律义务所需期间保留。第三方保留期遵循其政策。访问、更正、删除等适用权利请联系开发者。不要发送敏感信息或他人信息。",
    ],
    [
      "儿童与更新",
      "监护人如对儿童数据有疑虑，请联系开发者。应用不要求出生日期，也不创建账号。商店年龄评级不保证广告适宜性。功能或数据处理变化时将更新政策及生效日期。",
    ],
  ],
  [
    [
      "Alcance y contacto",
      "Esta política se aplica a Puzmori (com.wonjongseo.puzmori), operado por su desarrollador. Contacto: visionwill3322@gmail.com.",
    ],
    [
      "Datos locales",
      "No se requiere una cuenta de Puzmori. Las partidas, puntuaciones, preferencias, favoritos y recompensas se guardan en el dispositivo. El desarrollador no recibe estos datos a través de un servidor de Puzmori. Las copias de seguridad dependen de los ajustes del sistema.",
    ],
    [
      "Multijugador cercano",
      "Los permisos de Bluetooth y red local permiten detectar y conectar dispositivos. Algunas versiones de Android requieren permiso de ubicación para detectar dispositivos, pero la aplicación no lo usa para rastrear desplazamientos. El apodo, la sala, la dirección de red local y el estado del juego pueden compartirse con participantes. Usa redes de confianza; Puzmori no cifra el tráfico LAN directo. Google Nearby Connections en Android puede recopilar diagnósticos de uso según los ajustes de Google.",
    ],
    [
      "Publicidad",
      "Google Mobile Ads y User Messaging Platform (UMP) pueden tratar direcciones IP (incluida ubicación aproximada), identificadores de dispositivo y publicidad, interacciones, diagnósticos, rendimiento y elecciones de consentimiento para publicidad, medición, prevención del fraude y funcionamiento. Los datos pueden compartirse con Google y socios publicitarios y tratarse internacionalmente. El consentimiento y la ley aplicable influyen en el tratamiento. Consulta las políticas de privacidad y publicidad de Google. No se incluye un SDK de análisis propio ni una base de datos remota de partidas.",
    ],
    [
      "Opciones y seguridad",
      "En Ajustes puedes gestionar las opciones de privacidad publicitaria aplicables y borrar los datos locales. También puedes cambiar permisos del sistema o desinstalar la aplicación. Las copias del sistema pueden requerir eliminación aparte. Rechazar permisos opcionales no impide jugar en solitario. No se garantiza una seguridad absoluta.",
    ],
    [
      "Soporte, conservación y derechos",
      "El correo de soporte es voluntario. Se reciben la dirección, el mensaje y los archivos adjuntos que elijas para responder. Los datos locales se conservan hasta su borrado; los correos, solo mientras sean necesarios para resolver la consulta y cumplir obligaciones legales. Los terceros siguen sus propias políticas. Contacta al desarrollador para ejercer los derechos aplicables de acceso, rectificación o eliminación. No envíes datos sensibles ni de otras personas.",
    ],
    [
      "Menores y cambios",
      "Los padres o tutores pueden contactar al desarrollador si les preocupan los datos de un menor. No se solicita fecha de nacimiento ni se crean cuentas. La clasificación de edad de la tienda no garantiza la idoneidad de los anuncios. Se actualizarán esta política y su fecha cuando cambien las funciones o el tratamiento.",
    ],
  ],
];
const _channel = MethodChannel('puzmori/support');

Uri privacyUri(int language) => Uri.parse(privacyBaseUrl).replace(
  fragment:
      privacyLanguages[language >= 0 && language < privacyLanguages.length
          ? language
          : 0],
);

Future<void> showPrivacyPolicy(BuildContext context, int language) async {
  final i = language >= 0 && language < privacyLanguages.length ? language : 0;
  await Navigator.of(
    context,
  ).push<void>(MaterialPageRoute(builder: (_) => _PolicyPage(language: i)));
}

class _PolicyPage extends StatefulWidget {
  const _PolicyPage({required this.language});
  final int language;
  @override
  State<_PolicyPage> createState() => _PolicyPageState();
}

class _PolicyPageState extends State<_PolicyPage> {
  bool opening = false;
  bool failed = false;
  Future<void> _open() async {
    if (opening) return;
    setState(() {
      opening = true;
      failed = false;
    });
    var opened = false;
    try {
      opened =
          await _channel.invokeMethod<bool>('openPrivacy', {
            'uri': privacyUri(widget.language).toString(),
          }) ??
          false;
    } on PlatformException {
      // The full policy remains available offline.
    } on MissingPluginException {
      // The full policy remains available offline.
    }
    if (mounted)
      setState(() {
        opening = false;
        failed = !opened;
      });
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.language;
    return Scaffold(
      appBar: AppBar(title: Text(privacyTitles[i])),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(privacyDates[i]),
                const SizedBox(height: 12),
                for (final section in privacySections[i]) ...[
                  Text(
                    section[0],
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  SelectableText(section[1]),
                  const SizedBox(height: 18),
                ],
                FilledButton.tonalIcon(
                  onPressed: opening ? null : _open,
                  icon: const Icon(Icons.open_in_browser),
                  label: Text(privacyWebLabels[i]),
                ),
                SelectableText(privacyUri(i).toString()),
                if (failed) Text(tr('privacyWebUnavailable', i)),
                OutlinedButton(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: privacyUri(i).toString()),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(tr('supportCopied', i))),
                      );
                    }
                  },
                  child: Text(tr('supportCopyAddress', i)),
                ),
                const SizedBox(height: 12),
                const SelectableText(
                  'https://policies.google.com/privacy\nhttps://policies.google.com/technologies/ads',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
