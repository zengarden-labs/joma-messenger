import BackgroundTasks
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  let notify = Notify()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    notify.launch()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    notify.attach(engineBridge.applicationRegistrar.messenger())
  }
}

/// Notifications for the Dart side (lib/notify.dart), on the channel `copper/notify`, as
/// Android's Notify.kt: `ask`, `show`, `request`, `cancel`, `ready`; to Dart `open`,
/// `reply` and `wake`.
///
/// Copper has no push on iOS (that needs a paid developer account), so it notifies while
/// it runs: open, the half minute iOS gives after you leave it, and when iOS wakes it for
/// a background refresh (now and then, iOS decides when), where libjami reconnects and
/// fetches what came meanwhile.
final class Notify: NSObject, UNUserNotificationCenterDelegate {
  static let refresh = "copper.refresh"
  private var channel: FlutterMethodChannel?
  private var ready = false
  private var pending: String?
  private var grace: UIBackgroundTaskIdentifier = .invalid

  func launch() {
    let center = UNUserNotificationCenter.current()
    center.delegate = self
    let reply = UNTextInputNotificationAction(
      identifier: "reply", title: "Reply", options: [], textInputButtonTitle: "Send", textInputPlaceholder: "")
    center.setNotificationCategories([
      UNNotificationCategory(identifier: "message", actions: [reply], intentIdentifiers: [], options: [])
    ])
    BGTaskScheduler.shared.register(forTaskWithIdentifier: Notify.refresh, using: nil) { [weak self] task in
      self?.woken(task)
    }
    let nc = NotificationCenter.default
    nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
      self?.left()
    }
    nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
      self?.endGrace()
      self?.channel?.invokeMethod("wake", arguments: nil)
    }
  }

  func attach(_ messenger: FlutterBinaryMessenger) {
    let ch = FlutterMethodChannel(name: "copper/notify", binaryMessenger: messenger)
    ch.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      let a = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "start":
        self.schedule()
        result(nil)
      case "ask":
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        result(nil)
      case "show":
        self.show(a)
        result(nil)
      case "request":
        self.post(id: a["id"] as? String ?? "request", thread: "requests", title: a["title"] as? String ?? "",
                  subtitle: nil, body: a["text"] as? String ?? "", chat: "", category: nil)
        result(nil)
      case "cancel":
        self.cancel(a["tag"] as? String ?? "")
        result(nil)
      case "ready":
        self.ready = true
        result(self.pending)
        self.pending = nil
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    channel = ch
  }

  /// The newest line of a conversation's unread ones; iOS groups them by conversation.
  /// Your own reply is not posted (iOS shows it as sent).
  private func show(_ a: [String: Any]) {
    guard let chat = a["chat"] as? String, let lines = a["lines"] as? [[String: Any]],
          let last = lines.last, (last["mine"] as? Bool) != true else { return }
    let group = a["group"] as? Bool ?? false
    let who = last["who"] as? String ?? ""
    let time = (last["time"] as? NSNumber)?.int64Value ?? 0
    post(id: "\(chat)-\(time)", thread: chat, title: group ? (a["title"] as? String ?? who) : who,
         subtitle: group ? who : nil, body: last["text"] as? String ?? "", chat: chat, category: "message")
  }

  private func post(id: String, thread: String, title: String, subtitle: String?, body: String, chat: String,
                    category: String?) {
    let c = UNMutableNotificationContent()
    c.title = title
    if let subtitle { c.subtitle = subtitle }
    c.body = body
    c.sound = .default
    c.threadIdentifier = thread
    c.userInfo = ["chat": chat]
    if let category { c.categoryIdentifier = category }
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
  }

  /// A conversation's notifications (its thread), or one by its id.
  private func cancel(_ tag: String) {
    let center = UNUserNotificationCenter.current()
    center.getDeliveredNotifications { list in
      let ids = list.filter { $0.request.content.threadIdentifier == tag || $0.request.identifier == tag }
        .map { $0.request.identifier }
      center.removeDeliveredNotifications(withIdentifiers: ids)
    }
  }

  // Dart decides when to notify (not for the conversation on screen): show it as it comes.
  func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                              withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
    done([.banner, .list, .sound])
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                              withCompletionHandler done: @escaping () -> Void) {
    let chat = response.notification.request.content.userInfo["chat"] as? String ?? ""
    if let text = response as? UNTextInputNotificationResponse {
      // Sent from the background: keep running a little while libjami sends it.
      let t = UIApplication.shared.beginBackgroundTask(withName: "copper.reply")
      channel?.invokeMethod("wake", arguments: nil)
      channel?.invokeMethod("reply", arguments: ["chat": chat, "text": text.userText])
      DispatchQueue.main.asyncAfter(deadline: .now() + 20) { UIApplication.shared.endBackgroundTask(t) }
    } else if response.actionIdentifier == UNNotificationDefaultActionIdentifier, !chat.isEmpty {
      if ready, let channel { channel.invokeMethod("open", arguments: chat) } else { pending = chat }
    }
    done()
  }

  /// Ask iOS to wake Copper in a while (15 minutes at the earliest; iOS picks the time).
  private func schedule() {
    let r = BGAppRefreshTaskRequest(identifier: Notify.refresh)
    r.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
    try? BGTaskScheduler.shared.submit(r)
  }

  /// Woken for a refresh: libjami reconnects and has about half a minute to fetch.
  /// Only an app iOS kept suspended has its engine; launched from nothing it has none
  /// until a screen opens, and the refresh passes.
  private func woken(_ task: BGTask) {
    schedule()
    var done = false
    let finish = { (ok: Bool) in
      if done { return }
      done = true
      task.setTaskCompleted(success: ok)
    }
    task.expirationHandler = { finish(false) }
    guard let channel else { return finish(false) }
    channel.invokeMethod("wake", arguments: nil)
    DispatchQueue.main.asyncAfter(deadline: .now() + 25) { finish(true) }
  }

  /// Left the app: the half minute iOS gives, then a refresh later.
  private func left() {
    schedule()
    endGrace()
    grace = UIApplication.shared.beginBackgroundTask(withName: "copper.grace") { [weak self] in self?.endGrace() }
  }

  private func endGrace() {
    if grace != .invalid {
      UIApplication.shared.endBackgroundTask(grace)
      grace = .invalid
    }
  }
}
