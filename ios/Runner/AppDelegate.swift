import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var audioPlayers: [AVAudioPlayer] = []
  private let selection = UISelectionFeedbackGenerator()
  private let light = UIImpactFeedbackGenerator(style: .light)
  private let medium = UIImpactFeedbackGenerator(style: .medium)
  private let notification = UINotificationFeedbackGenerator()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let registrar = self.registrar(forPlugin: "PuzmoriFeedback") {
      let channel = FlutterMethodChannel(name: "puzmori/feedback", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { [weak self] call, result in
        guard let self = self else { result(nil); return }
        switch call.method {
        case "stop":
          self.stopSounds()
        case "play":
          guard let args = call.arguments as? [String: Any],
                let cue = args["cue"] as? String else {
            result(FlutterError(code: "invalid", message: "Invalid feedback arguments", details: nil))
            return
          }
          if args["haptic"] as? Bool == true {
            switch cue {
            case "select": self.selection.selectionChanged()
            case "move", "hint": self.light.impactOccurred()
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
            self.playSound(bytes.data)
          }
        default:
          result(FlutterMethodNotImplemented); return
        }
        result(nil)
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func playSound(_ data: Data) {
    // Ambient respects the silent switch and does not interrupt existing music.
    do {
      audioPlayers.removeAll { !$0.isPlaying }
      if audioPlayers.count >= 4 { audioPlayers.removeFirst().stop() }
      try AVAudioSession.sharedInstance().setCategory(.ambient)
      let player = try AVAudioPlayer(data: data)
      player.prepareToPlay()
      if player.play() { audioPlayers.append(player) }
    } catch {
      // A system audio interruption must not break gameplay.
    }
  }

  private func stopSounds() {
    audioPlayers.forEach { $0.stop() }
    audioPlayers.removeAll()
  }

  override func applicationWillResignActive(_ application: UIApplication) {
    stopSounds()
    super.applicationWillResignActive(application)
  }
}
