import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var feedbackChannel: FlutterMethodChannel?
  private var audioPlayers: [String: AVAudioPlayer] = [:]
  private var musicPlayer: AVAudioPlayer?
  private var audioMode: Bool?
  private let selection = UISelectionFeedbackGenerator()
  private let light = UIImpactFeedbackGenerator(style: .light)
  private let medium = UIImpactFeedbackGenerator(style: .medium)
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

  private func registerFeedback(_ messenger: FlutterBinaryMessenger) {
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
            case "move", "hint", "swipe", "drop", "bounce", "ready": self.light.impactOccurred()
            case "match": self.medium.impactOccurred()
            case "win": self.notification.notificationOccurred(.success)
            case "loss": self.notification.notificationOccurred(.warning)
            default: break
            }
            self.selection.prepare()
            self.light.prepare()
            self.medium.prepare()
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
