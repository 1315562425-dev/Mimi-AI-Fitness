import Foundation
#if canImport(UserNotifications)
import UserNotifications
#endif

/// 本地定时与智能提醒服务
public enum NotificationService {
    public static func requestPermission() async -> Bool {
        #if canImport(UserNotifications)
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
        #else
        return false
        #endif
    }

    public static func scheduleWorkoutReminder(planName: String, hour: Int, minute: Int) async -> Bool {
        #if canImport(UserNotifications)
        let granted = await requestPermission()
        guard granted else { return false }
        let content = UNMutableNotificationContent()
        content.title = "咪咪 AI 健身提醒"
        content.body = "今日训练计划「\(planName)」已安排，记得热身并记录训练成绩。"
        content.sound = .default

        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let req = UNNotificationRequest(identifier: "mimi_workout_daily", content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(req)
            return true
        } catch {
            return false
        }
        #else
        return false
        #endif
    }

    public static func cancelWorkoutReminder() {
        #if canImport(UserNotifications)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["mimi_workout_daily"])
        #endif
    }
}
