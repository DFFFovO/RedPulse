import UIKit
import UserNotifications
import BackgroundTasks

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        registerForPushNotifications()
        HashtagsValueTransformer.register()
        registerBackgroundTasks()
        return true
    }

    private func registerForPushNotifications() {
        let authOptions: UNAuthorizationOptions = [.alert, .badge, .sound]
        UNUserNotificationCenter.current().requestAuthorization(options: authOptions) { granted, error in
            if granted {
                DispatchQueue.main.async {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            }
        }
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let tokenParts = deviceToken.map { data in String(format: "%02.2hhx", data) }
        let token = tokenParts.joined()
        #if DEBUG
        print("设备推送令牌: \(token)")
        #endif
        KeychainManager.savePushToken(token)
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        print("推送注册失败: \(error.localizedDescription)")
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        handleNotification(userInfo: userInfo)
        completionHandler()
    }

    private func handleNotification(userInfo: [AnyHashable: Any]) {
        guard let type = userInfo["type"] as? String else { return }

        var deepLink: String?

        switch type {
        case "alert", "monitor":
            if let alertId = userInfo["alertId"] as? String {
                deepLink = "redpulse://monitor/\(alertId)"
            } else {
                deepLink = "redpulse://monitor"
            }
        case "dashboard":
            deepLink = "redpulse://dashboard"
        default:
            deepLink = "redpulse://monitor"
        }

        if let link = deepLink, let url = URL(string: link) {
            NotificationCenter.default.post(name: NSNotification.Name("DeepLinkNotification"), object: url)
        }
    }

    private func registerBackgroundTasks() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: "com.redpulse.wordbank.update", using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else { return }
            self.handleWordBankUpdate(task: refreshTask)
        }
        scheduleWordBankUpdate()
    }

    private func handleWordBankUpdate(task: BGAppRefreshTask) {
        task.expirationHandler = {
            task.setTaskCompleted(success: false)
        }

        WordBankUpdateManager.shared.update { success in
            task.setTaskCompleted(success: success)
        }

        scheduleWordBankUpdate()
    }

    private func scheduleWordBankUpdate() {
        let request = BGAppRefreshTaskRequest(identifier: "com.redpulse.wordbank.update")
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        let targetDate = Calendar.current.date(bySettingHour: 0, minute: 0, second: 0, of: tomorrow) ?? tomorrow
        request.earliestBeginDate = targetDate

        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            print("BGTaskScheduler 词库更新任务提交失败: \(error)")
        }
    }
}
