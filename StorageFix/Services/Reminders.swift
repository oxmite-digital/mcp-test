import UserNotifications

/// Optional weekly reminder. Permission is requested only when the user turns it on.
enum Reminders {
    private static let id = "weekly-storage-check"

    static func enable() async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        let content = UNMutableNotificationContent()
        content.title = "Storage check"
        content.body = "Take a moment to check your iPhone storage."
        var when = DateComponents()
        when.weekday = 1
        when.hour = 18
        let request = UNNotificationRequest(identifier: id, content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: true))
        return (try? await center.add(request)) != nil
    }

    static func disable() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}
