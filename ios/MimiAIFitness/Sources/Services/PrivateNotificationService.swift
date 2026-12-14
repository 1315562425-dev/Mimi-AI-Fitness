import Foundation
#if canImport(UserNotifications)
import UserNotifications
#endif

/// 私密提醒服务（所有通知文案严格使用中性描述，不在锁屏暴露任何私密内容）
public enum PrivateNotificationService {
    public static func scheduleNeutralReminder(_ reminder: PrivateReminder) async -> Bool {
        #if canImport(UserNotifications)
        let center = UNUserNotificationCenter.current()
        let identifier = "mimi_private_reminder_\(reminder.kind.rawValue)"
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard reminder.isEnabled else { return true }

        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return false }

        let content = UNMutableNotificationContent()
        content.title = "咪咪个人记录提醒"
        content.body = "有一项个人记录待更新，请打开应用查看。"
        content.sound = .default

        let seconds = TimeInterval(max(1, reminder.intervalDays) * 86400)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: true)
        let req = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        do {
            try await center.add(req)
            return true
        } catch {
            return false
        }
        #else
        return false
        #endif
    }

    public static func cancelReminder(kind: PrivateReminderKind) {
        #if canImport(UserNotifications)
        let identifier = "mimi_private_reminder_\(kind.rawValue)"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
        #endif
    }
}
