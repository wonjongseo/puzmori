import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:get/get.dart';

class Ads extends GetxController with WidgetsBindingObserver {
  static const production = bool.fromEnvironment(
    'ADMOB_PRODUCTION_ENABLED',
    defaultValue: kReleaseMode,
  );
  static const overrideTest = bool.fromEnvironment('ADMOB_TEST_MODE');
  static const enabledForAds = bool.fromEnvironment(
    'ADMOB_ENABLED',
    defaultValue: true,
  );
  bool get testMode => kDebugMode || overrideTest;
  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  bool get ios => defaultTargetPlatform == TargetPlatform.iOS;
  static const _prefix = 'ca-app-pub-3940256099942544/';
  String get bannerId => testMode
      ? '$_prefix${ios ? '2934735716' : '6300978111'}'
      : ios
      ? const String.fromEnvironment(
          'ADMOB_IOS_BANNER',
          defaultValue: 'ca-app-pub-9712392194582442/9223733297',
        )
      : const String.fromEnvironment(
          'ADMOB_ANDROID_BANNER',
          defaultValue: 'ca-app-pub-9712392194582442/7076082102',
        );
  String get interstitialId => testMode
      ? '$_prefix${ios ? '4411468910' : '1033173712'}'
      : ios
      ? const String.fromEnvironment(
          'ADMOB_IOS_INTERSTITIAL',
          defaultValue: 'ca-app-pub-9712392194582442/6050775043',
        )
      : const String.fromEnvironment(
          'ADMOB_ANDROID_INTERSTITIAL',
          defaultValue: 'ca-app-pub-9712392194582442/2686245106',
        );
  String get rewardedId => testMode
      ? '$_prefix${ios ? '1712485313' : '5224354917'}'
      : ios
      ? const String.fromEnvironment(
          'ADMOB_IOS_REWARDED',
          defaultValue: 'ca-app-pub-9712392194582442/1084941711',
        )
      : const String.fromEnvironment(
          'ADMOB_ANDROID_REWARDED',
          defaultValue: 'ca-app-pub-9712392194582442/7747000092',
        );
  final allowed = false.obs,
      rewardReady = false.obs,
      privacyRequired = false.obs;
  final overlay = false.obs;
  // Enable only after both store product setup and sandbox verification.
  static const purchaseEnabled = bool.fromEnvironment('IAP_ENABLED');
  static const _purchaseChannel = MethodChannel('puzmori/purchase');
  final adFree = false.obs;
  final purchaseBusy = false.obs;
  final purchasePrice = ''.obs;

  @override
  void onInit() {
    super.onInit();
    if (!purchaseEnabled || !supported) return;
    WidgetsBinding.instance.addObserver(this);
    _purchaseChannel.setMethodCallHandler((call) async {
      if (call.method == 'ownershipChanged' && call.arguments is bool) {
        await _applyOwnership(call.arguments as bool);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && purchaseEnabled && supported) {
      unawaited(purchaseOperation('status'));
    }
  }

  Future<void> _applyOwnership(bool owned) async {
    final changed = adFree.value != owned;
    adFree.value = owned;
    if (owned) {
      allowed.value = false;
      privacyRequired.value = false;
      _disposeAds();
    } else if (changed) {
      await _initializeAds();
    }
  }

  Future<String> purchaseOperation(String method) async {
    if (!purchaseEnabled || !supported || purchaseBusy.value || overlay.value) {
      return 'unavailable';
    }
    if (!const {'status', 'restore', 'buy'}.contains(method)) return 'unavailable';
    purchaseBusy.value = true;
    try {
      final result = await _purchaseChannel.invokeMapMethod<String, dynamic>(method)
          .timeout(Duration(seconds: method == 'buy' ? 180 : 25));
      if (result == null) return 'unavailable';
      if (result['owned'] is bool) await _applyOwnership(result['owned'] as bool);
      purchasePrice.value = result['price'] is String ? result['price'] as String : '';
      return result['status'] is String ? result['status'] as String : 'unavailable';
    } catch (_) {
      return 'unavailable';
    } finally {
      purchaseBusy.value = false;
    }
  }
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  bool _initialized = false, _loadingI = false, _loadingR = false;
  int _rounds = 0;
  DateTime _last = DateTime.now();
  bool _valid(String id) =>
      RegExp(r'^ca-app-pub-\d+/\d+$').hasMatch(id) &&
      (testMode || !id.startsWith(_prefix));
  Future<void> initialize() async {
    if (purchaseEnabled && supported) await purchaseOperation('status');
    await _initializeAds();
  }

  Future<void> _initializeAds() async {
    if (adFree.value || !supported ||
        !enabledForAds ||
        (!testMode && !production) ||
        ![bannerId, interstitialId, rewardedId].every(_valid)) {
      return;
    }
    try {
      // Only request ads after UMP has reported permission. Sample mode also uses UMP.
      final c = Completer<void>();
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () {
          ConsentForm.loadAndShowConsentFormIfRequired((error) {
            if (!c.isCompleted) c.complete();
          });
        },
        (error) {
          if (!c.isCompleted) c.complete();
        },
      );
      await c.future.timeout(const Duration(seconds: 25));
      await _updateConsent();
    } catch (_) {
      allowed.value = false;
    }
  }

  Future<void> _updateConsent() async {
    try {
      if (adFree.value) return;
      privacyRequired.value =
          await ConsentInformation.instance
              .getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
      if (!await ConsentInformation.instance.canRequestAds()) {
        allowed.value = false;
        _disposeAds();
        return;
      }
      if (!_initialized) {
        await MobileAds.instance.initialize();
        _initialized = true;
      }
      if (adFree.value) return;
      allowed.value = true;
      _load();
    } catch (_) {
      allowed.value = false;
      _disposeAds();
    }
  }

  Future<void> privacy() async {
    if (!supported || adFree.value) return;
    final c = Completer<void>();
    allowed.value = false;
    _disposeAds();
    try {
      ConsentForm.showPrivacyOptionsForm((error) {
        if (!c.isCompleted) c.complete();
      });
      await c.future.timeout(const Duration(seconds: 25));
      await _updateConsent();
    } catch (_) {}
  }

  void _load() {
    if (!allowed.value) return;
    if (_interstitial == null && !_loadingI) {
      _loadingI = true;
      unawaited(
        InterstitialAd.load(
          adUnitId: interstitialId,
          request: const AdRequest(),
          adLoadCallback: InterstitialAdLoadCallback(
            onAdLoaded: (ad) {
              _loadingI = false;
              if (allowed.value) {
                _interstitial = ad;
              } else {
                ad.dispose();
              }
            },
            onAdFailedToLoad: (_) {
              _loadingI = false;
            },
          ),
        ),
      );
    }
    if (_rewarded == null && !_loadingR) {
      _loadingR = true;
      unawaited(
        RewardedAd.load(
          adUnitId: rewardedId,
          request: const AdRequest(),
          rewardedAdLoadCallback: RewardedAdLoadCallback(
            onAdLoaded: (ad) {
              _loadingR = false;
              if (allowed.value) {
                _rewarded = ad;
                rewardReady.value = true;
              } else {
                ad.dispose();
              }
            },
            onAdFailedToLoad: (_) {
              _loadingR = false;
            },
          ),
        ),
      );
    }
  }

  void recordRound() {
    _rounds++;
    _load();
  }

  Future<void> transition() async {
    if (!allowed.value ||
        overlay.value ||
        _rounds < 3 ||
        DateTime.now().difference(_last) < const Duration(minutes: 5)) {
      _load();
      return;
    }
    final ad = _interstitial;
    if (ad == null) {
      _load();
      return;
    }
    _interstitial = null;
    final c = Completer<void>();
    overlay.value = true;
    void finish() {
      ad.dispose();
      overlay.value = false;
      if (!c.isCompleted) c.complete();
      _load();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdShowedFullScreenContent: (_) {
        _rounds = 0;
        _last = DateTime.now();
      },
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, _) => finish(),
    );
    try {
      await ad.show();
      await c.future;
    } catch (_) {
      finish();
    }
  }

  Future<bool> reward() async {
    final ad = _rewarded;
    if (!allowed.value || ad == null || overlay.value) {
      _load();
      return false;
    }
    _rewarded = null;
    rewardReady.value = false;
    overlay.value = true;
    final c = Completer<bool>();
    var earned = false;
    void finish() {
      ad.dispose();
      overlay.value = false;
      if (!c.isCompleted) c.complete(earned);
      _load();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, _) => finish(),
    );
    try {
      await ad.show(onUserEarnedReward: (_, _) => earned = true);
      return await c.future;
    } catch (_) {
      finish();
      return false;
    }
  }

  void _disposeAds() {
    _interstitial?.dispose();
    _rewarded?.dispose();
    _interstitial = null;
    _rewarded = null;
    rewardReady.value = false;
  }

  @override
  void onClose() {
    if (purchaseEnabled && supported) {
      WidgetsBinding.instance.removeObserver(this);
      _purchaseChannel.setMethodCallHandler(null);
    }
    _disposeAds();
    super.onClose();
  }
}
