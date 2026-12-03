import AVFoundation
import Flutter
import UIKit
import StoreKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var lanDiscovery: LanDiscovery?
  private var nearbyDiscovery: NearbyDiscovery?
  private var feedbackChannel: FlutterMethodChannel?
  private var supportChannel: FlutterMethodChannel?
  private var purchaseChannel: FlutterMethodChannel?
  private var purchaseUpdates: Task<Void, Never>?
  private let removeAdsProduct = "puzmori_remove_ads"
  private var audioPlayers: [String: AVAudioPlayer] = [:]
  private var musicPlayer: AVAudioPlayer?
  private var audioMode: Bool?
  private let selection = UISelectionFeedbackGenerator()
  private let light = UIImpactFeedbackGenerator(style: .light)
  private let medium = UIImpactFeedbackGenerator(style: .medium)
  private let heavy = UIImpactFeedbackGenerator(style: .heavy)
  private let notification = UINotificationFeedbackGenerator()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    let launched = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    // Bind to the actual engine after launch. Keep the registrar fallback for
    // hosts that embed Flutter without a root FlutterViewController.
    if let controller = window?.rootViewController as? FlutterViewController {
      registerFeedback(controller.binaryMessenger)
    } else if let registrar = self.registrar(forPlugin: "PuzmoriFeedback") {
      registerFeedback(registrar.messenger())
    }
    return launched
  }

  private func hasRemoveAds() async -> Bool {
    for await entry in Transaction.currentEntitlements {
      if case .verified(let transaction) = entry,
         transaction.productID == removeAdsProduct,
         transaction.revocationDate == nil,
         !transaction.isUpgraded {
        return true
      }
    }
    return false
  }

  private func registerFeedback(_ messenger: FlutterBinaryMessenger) {
    purchaseChannel = FlutterMethodChannel(name: "puzmori/purchase", binaryMessenger: messenger)
    purchaseChannel?.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      guard ["status", "restore", "buy"].contains(call.method) else {
        result(FlutterMethodNotImplemented); return
      }
      Task { @MainActor in
        var status = "ready"
        if call.method == "restore" {
          do { try await AppStore.sync() } catch { status = "unavailable" }
        }
        let product = try? await Product.products(for: [self.removeAdsProduct]).first
        if call.method == "buy" {
          if let product = product, product.type == .nonConsumable {
            do {
              switch try await product.purchase() {
              case .success(let verification):
                if case .verified(let transaction) = verification,
                   transaction.productID == self.removeAdsProduct,
                   transaction.revocationDate == nil {
                  await transaction.finish()
                  status = "purchased"
                } else { status = "unavailable" }
              case .pending: status = "pending"
              case .userCancelled: status = "cancelled"
              @unknown default: status = "unavailable"
              }
            } catch { status = "unavailable" }
          } else { status = "unavailable" }
        }
        let owned = await self.hasRemoveAds()
        result(["owned": owned, "price": product?.displayPrice as Any? ?? NSNull(), "status": status])
      }
    }
    purchaseUpdates?.cancel()
    purchaseUpdates = Task { [weak self] in
      for await update in Transaction.updates {
        guard let self = self else { return }
        if case .verified(let transaction) = update,
           transaction.productID == self.removeAdsProduct {
          await transaction.finish()
          let owned = await self.hasRemoveAds()
          await MainActor.run {
            self.purchaseChannel?.invokeMethod("ownershipChanged", arguments: owned)
          }
        }
      }
    }
    supportChannel = FlutterMethodChannel(name: "puzmori/support", binaryMessenger: messenger)
    supportChannel?.setMethodCallHandler { call, result in
      if call.method == "setReminder" {
        let args = call.arguments as? [String: Any] ?? [:]
        let center = UNUserNotificationCenter.current()
        let id = "puzmori.daily"
        if args["enabled"] as? Bool != true {
          center.removePendingNotificationRequests(withIdentifiers: [id])
          center.removeDeliveredNotifications(withIdentifiers: [id])
          result(true)
          return
        }
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
          guard granted else {
            DispatchQueue.main.async { result(false) }
            return
          }
          let content = UNMutableNotificationContent()
          content.title = args["title"] as? String ?? "Puzmori"
          content.body = args["body"] as? String ?? ""
          content.sound = .default
          let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 19, minute: 0), repeats: true)
          center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger)) { error in
            DispatchQueue.main.async { result(error == nil) }
          }
        }
        return
      }
      if call.method == "shareResult" {
        guard let args = call.arguments as? [String: Any],
              let text = args["text"] as? String, !text.isEmpty else {
          result(false); return
        }
        DispatchQueue.main.async {
          guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
                let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
            result(false); return
          }
          var presenter = root
          while let next = presenter.presentedViewController { presenter = next }
          let share = UIActivityViewController(activityItems: [text], applicationActivities: nil)
          if let popover = share.popoverPresentationController {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 1, height: 1)
            popover.permittedArrowDirections = []
          }
          presenter.present(share, animated: true)
          result(true)
        }
        return
      }
      if call.method == "requestReview" {
        DispatchQueue.main.async {
          if let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) {
            if #available(iOS 18.0, *) {
              AppStore.requestReview(in: scene)
            } else {
              SKStoreReviewController.requestReview(in: scene)
            }
          }
          result(nil)
        }
        return
      }
      guard call.method == "openEmail" || call.method == "openPrivacy" else {
        result(FlutterMethodNotImplemented); return
      }
      guard let args = call.arguments as? [String: Any],
            let raw = args["uri"] as? String,
            let url = URL(string: raw) else {
        result(false); return
      }
      let valid = call.method == "openEmail"
        ? url.scheme == "mailto"
        : url.scheme == "https" && url.host == "wonjongseo.github.io" &&
          url.path == "/puzmori/privacy.html"
      guard valid else { result(false); return }
      DispatchQueue.main.async {
        UIApplication.shared.open(url, options: [:]) { opened in result(opened) }
      }
    }
    lanDiscovery = LanDiscovery(messenger)
    nearbyDiscovery = NearbyDiscovery(messenger)
    let channel = FlutterMethodChannel(name: "puzmori/feedback", binaryMessenger: messenger)
    feedbackChannel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      let args = call.arguments as? [String: Any] ?? [:]
      let playInSilent = args["playInSilent"] as? Bool ?? true
      do {
        switch call.method {
        case "stop":
          self.stopSounds()
        case "stopMusic":
          self.stopMusic()
        case "stopEffects":
          self.stopEffects()
        case "startMusic":
          guard let bytes = args["bytes"] as? FlutterStandardTypedData else {
            result(FlutterError(code: "music_data", message: "Missing music asset", details: nil))
            return
          }
          try self.startMusic(bytes.data, playInSilent: playInSilent)
        case "play":
          guard let cue = args["cue"] as? String else {
            result(FlutterError(code: "invalid", message: "Invalid feedback arguments", details: nil))
            return
          }
          if args["haptic"] as? Bool == true {
            switch cue {
            case "select": self.selection.selectionChanged()
            case "drop": self.heavy.impactOccurred()
            case "bounce": self.medium.impactOccurred()
            case "move":
              if (args["game"] as? String) == "nuts_bolts" { self.medium.impactOccurred() }
              else { self.light.impactOccurred() }
            case "hint", "swipe", "ready": self.light.impactOccurred()
            case "match": self.medium.impactOccurred()
            case "win": self.notification.notificationOccurred(.success)
            case "loss": self.notification.notificationOccurred(.warning)
            default: break
            }
            self.selection.prepare()
            self.light.prepare()
            self.medium.prepare()
            self.heavy.prepare()
            self.notification.prepare()
          }
          if let bytes = args["sound"] as? FlutterStandardTypedData {
            try self.playSound(cue, bytes.data, playInSilent: playInSilent)
          }
        default:
          result(FlutterMethodNotImplemented); return
        }
        result(nil)
      } catch {
        result(FlutterError(code: "audio_error", message: error.localizedDescription, details: nil))
      }
    }
  }

  private func prepareAudio(_ playInSilent: Bool) throws {
    let session = AVAudioSession.sharedInstance()
    let expectedCategory: AVAudioSession.Category = playInSilent ? .playback : .ambient
    if audioMode != playInSilent || session.category != expectedCategory {
      if playInSilent {
        // Explicit in-app choice: game audio may play even if iPhone is silent.
        // Existing external music is allowed to continue.
        try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
      } else {
        try session.setCategory(.ambient, mode: .default)
      }
      audioMode = playInSilent
    }
    try session.setActive(true)
  }

  private func playSound(_ cue: String, _ data: Data, playInSilent: Bool) throws {
    try prepareAudio(playInSilent)
    let player: AVAudioPlayer
    if let cached = audioPlayers[cue] {
      player = cached
      player.stop()
      player.currentTime = 0
    } else {
      player = try AVAudioPlayer(data: data)
      audioPlayers[cue] = player
    }
    player.volume = 0.92
    player.prepareToPlay()
    if !player.play() {
      throw NSError(domain: "PuzmoriAudio", code: 1, userInfo: [NSLocalizedDescriptionKey: "Effect playback did not start"])
    }
  }

  private func startMusic(_ data: Data, playInSilent: Bool) throws {
    stopMusic()
    try prepareAudio(playInSilent)
    let player = try AVAudioPlayer(data: data)
    player.numberOfLoops = -1
    player.volume = 0.40
    player.prepareToPlay()
    if player.play() { musicPlayer = player }
    else {
      throw NSError(domain: "PuzmoriAudio", code: 2, userInfo: [NSLocalizedDescriptionKey: "Music playback did not start"])
    }
  }

  private func stopMusic() {
    musicPlayer?.stop()
    musicPlayer = nil
  }

  private func stopEffects() {
    for player in audioPlayers.values { player.stop() }
  }

  private func stopSounds() {
    stopMusic()
    stopEffects()
    audioMode = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
  }

  override func applicationWillResignActive(_ application: UIApplication) {
    stopSounds()
    super.applicationWillResignActive(application)
  }
}

// Bonjour discovery for the direct TCP transport. All game packets are in Dart.
private final class LanDiscovery: NSObject, NetServiceBrowserDelegate, NetServiceDelegate {
  private let channel: FlutterMethodChannel
  private var publisher: NetService?
  private var browser: NetServiceBrowser?
  private var resolving: [String: NetService] = [:]
  private var addresses: [String: String] = [:]
  init(_ messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "puzmori/lan", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "advertise":
        self.stop()
        guard let name = args["name"] as? String, let port = args["port"] as? Int else {
          result(FlutterError(code: "lan", message: "Missing address", details: nil)); return
        }
        let service = NetService(domain: "local.", type: "_puzmori._tcp.", name: name, port: Int32(port))
        self.publisher = service
        service.delegate = self
        service.publish()
      case "discover":
        self.stop()
        let browser = NetServiceBrowser()
        self.browser = browser
        browser.delegate = self
        browser.searchForServices(ofType: "_puzmori._tcp.", inDomain: "local.")
      case "stop": self.stop()
      default: result(FlutterMethodNotImplemented); return
      }
      result(nil)
    }
  }
  func stop() {
    publisher?.stop(); publisher = nil
    browser?.stop(); browser = nil
    resolving.values.forEach { $0.stop() }
    resolving.removeAll(); addresses.removeAll()
  }
  func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
    guard browser === self.browser else { return }
    resolving[service.name] = service
    service.delegate = self
    service.resolve(withTimeout: 6)
  }
  func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
    guard browser === self.browser else { return }
    resolving.removeValue(forKey: service.name)?.stop()
    if let addr = addresses.removeValue(forKey: service.name) {
      channel.invokeMethod("lost", arguments: ["id": addr])
    }
  }
  func netServiceDidResolveAddress(_ sender: NetService) {
    guard resolving[sender.name] === sender else { return }
    for data in sender.addresses ?? [] where data.count >= MemoryLayout<sockaddr_in>.size {
      var address = sockaddr_in()
      _ = withUnsafeMutableBytes(of: &address) { data.copyBytes(to: $0) }
      guard address.sin_family == sa_family_t(AF_INET) else { continue }
      var IP = address.sin_addr
      var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
      guard inet_ntop(AF_INET, &IP, &buffer, socklen_t(INET_ADDRSTRLEN)) != nil else { continue }
      let id = "\(String(cString: buffer)):\(sender.port)"
      addresses[sender.name] = id
      channel.invokeMethod("found", arguments: ["id": id, "name": sender.name])
      return
    }
  }
  func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
    channel.invokeMethod("error", arguments: ["reason": "Local network discovery failed"])
  }
  func netService(_ sender: NetService, didNotPublish errorDict: [String: NSNumber]) {
    channel.invokeMethod("error", arguments: ["reason": "Local network publishing failed"])
  }
}

import NearbyConnections

/// Uses Google Nearby SDK on both platforms. BLE and LAN only, so no special
/// hotspot entitlements or location prompts are needed on iOS.
private final class NearbyDiscovery: NSObject, AdvertiserDelegate, DiscovererDelegate, ConnectionManagerDelegate {
  private let channel: FlutterMethodChannel
  private let serviceID = "com.wonjongseo.puzmori.nearby.v1"
  private let mediums: Set<Medium> = [.ble, .wifiLAN]
  private var manager: ConnectionManager?
  private var advertiser: Advertiser?
  private var discoverer: Discoverer?
  private var pending: [String: (Bool) -> Void] = [:]
  private var peers = Set<String>()
  init(_ messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "puzmori/nearby", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      let args = call.arguments as? [String: Any] ?? [:]
      let id = args["id"] as? String ?? ""
      let completion: (Error?) -> Void = { error in
        DispatchQueue.main.async {
          if let error = error { result(FlutterError(code: "nearby", message: error.localizedDescription, details: nil)) }
          else { result(nil) }
        }
      }
      switch call.method {
      case "host", "discover":
        self.stop()
        let manager = ConnectionManager(serviceID: self.serviceID, strategy: .star)
        self.manager = manager
        manager.delegate = self
        if call.method == "host" {
          let advertiser = Advertiser(connectionManager: manager)
          self.advertiser = advertiser
          advertiser.delegate = self
          advertiser.startAdvertising(using: Data((args["name"] as? String ?? "Puzmori").utf8), mediums: self.mediums, completionHandler: completion)
        } else {
          let discoverer = Discoverer(connectionManager: manager)
          self.discoverer = discoverer
          discoverer.delegate = self
          discoverer.startDiscovery(mediums: self.mediums, completionHandler: completion)
        }
      case "join":
        guard let discoverer = self.discoverer else { result(FlutterError(code: "join", message: "Search first", details:nil));return }
        discoverer.requestConnection(to: id, using: Data("Puzmori".utf8), mediums: self.mediums, completionHandler: completion)
      case "confirm":
        self.pending.removeValue(forKey: id)?(args["accept"] as? Bool == true)
        result(nil)
      case "send":
        guard let manager = self.manager, let raw = args["data"] as? String, raw.utf8.count <= 16384 else {
          result(FlutterError(code: "send", message: "Invalid packet", details:nil));return
        }
        _ = manager.send(Data(raw.utf8), to: [id], completionHandler: completion)
      case "disconnect":
        self.manager?.disconnect(from: id)
        result(nil)
      case "stop":
        self.stop(); result(nil)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }
  func stop() {
    pending.values.forEach { $0(false) }; pending.removeAll()
    advertiser?.stopAdvertising(); discoverer?.stopDiscovery()
    for id in peers { manager?.disconnect(from: id) }
    peers.removeAll()
    advertiser = nil; discoverer = nil; manager = nil
  }
  func discoverer(_ discoverer: Discoverer, didFind endpointID: EndpointID, with context: Data) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, self.discoverer === discoverer, let name = String(data: context, encoding: .utf8) else { return }
      self.channel.invokeMethod("found", arguments: ["id": endpointID,"name": name])
    }
  }
  func discoverer(_ discoverer: Discoverer, didLose endpointID: EndpointID) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, self.discoverer === discoverer else { return }
      self.channel.invokeMethod("lost", arguments: ["id": endpointID])
    }
  }
  func advertiser(_ advertiser: Advertiser, didReceiveConnectionRequestFrom endpointID: EndpointID, with context: Data, connectionRequestHandler: @escaping (Bool) -> Void) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, self.advertiser === advertiser else {connectionRequestHandler(false);return}
      connectionRequestHandler(self.pending.count + self.peers.count < 3)
    }
  }
  func connectionManager(_ connectionManager: ConnectionManager, didReceive verificationCode: String, from endpointID: EndpointID, verificationHandler: @escaping (Bool) -> Void) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, self.manager === connectionManager else {verificationHandler(false);return}
      self.pending[endpointID] = verificationHandler
      self.channel.invokeMethod("verify", arguments: ["id": endpointID,"code":verificationCode])
    }
  }
  func connectionManager(_ connectionManager: ConnectionManager, didReceive data: Data, withID payloadID: PayloadID, from endpointID: EndpointID) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, self.manager === connectionManager, data.count <= 16384, let raw = String(data:data,encoding:.utf8) else {return}
      self.channel.invokeMethod("message", arguments:["id":endpointID,"data":raw])
    }
  }
  func connectionManager(_ connectionManager: ConnectionManager, didReceive stream: InputStream, withID payloadID: PayloadID, from endpointID: EndpointID, cancellationToken token: CancellationToken) { stream.close() }
  func connectionManager(_ connectionManager: ConnectionManager, didStartReceivingResourceWithID payloadID: PayloadID, from endpointID: EndpointID, at localURL: URL, withName name: String, cancellationToken token: CancellationToken) {}
  func connectionManager(_ connectionManager: ConnectionManager, didReceiveTransferUpdate update: TransferUpdate, from endpointID: EndpointID, forPayload payloadID: PayloadID) {}
  func connectionManager(_ connectionManager: ConnectionManager, didChangeTo state: ConnectionState, for endpointID: EndpointID) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, self.manager === connectionManager else {return}
      switch state {
      case .connecting: break
      case .connected:
        self.peers.insert(endpointID)
        self.channel.invokeMethod("connected",arguments:["id":endpointID])
      case .disconnected, .rejected:
        self.pending.removeValue(forKey:endpointID)
        self.peers.remove(endpointID)
        self.channel.invokeMethod("disconnected",arguments:["id":endpointID])
      @unknown default: break
      }
    }
  }
}
