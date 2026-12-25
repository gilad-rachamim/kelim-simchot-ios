import Foundation
import UserNotifications

struct Reminders: Equatable {
    var daysBefore: Set<Int>
    var hour: Int
}

/// כל הנתונים נשמרים במכשיר בלבד (UserDefaults)
@MainActor
final class Store: ObservableObject {
    @Published var items: [Simcha] = [] { didSet { save() } }
    @Published var reminders = Reminders(daysBefore: [1, 0], hour: 9) { didSet { saveReminders() } }
    @Published var notificationsDenied = false

    private let defaults = UserDefaults.standard

    init() {
        if let data = defaults.data(forKey: "simchot"), let list = try? JSONDecoder().decode([Simcha].self, from: data) {
            items = list
        }
        if let days = defaults.array(forKey: "daysBefore") as? [Int] {
            reminders = Reminders(daysBefore: Set(days), hour: defaults.integer(forKey: "hour"))
        }
    }

    var today: Date { HebDate.noon(AppClock.now) }

    var upcoming: [Upcoming] { Upcoming.list(items, today: today) }

    func upsert(_ s: Simcha) {
        if let i = items.firstIndex(where: { $0.id == s.id }) { items[i] = s } else { items.append(s) }
        reschedule(ask: true)
    }

    func add(_ list: [Simcha]) {
        items.append(contentsOf: list)
        reschedule(ask: true)
    }

    func remove(_ s: Simcha) {
        items.removeAll { $0.id == s.id }
        reschedule()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) { defaults.set(data, forKey: "simchot") }
    }

    private func saveReminders() {
        defaults.set(Array(reminders.daysBefore), forKey: "daysBefore")
        defaults.set(reminders.hour, forKey: "hour")
        reschedule()
    }

    /// התראות מקומיות. אייפון שומר עד 64 ממתינות, לכן רק הקרובות; מתחדש בכל פתיחה.
    nonisolated static func plan(_ items: [Simcha], _ r: Reminders, now: Date, zone: TimeZone = .current, limit: Int = 60) -> [(id: String, when: DateComponents, fire: Date, title: String, body: String)] {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = zone
        let today = HebDate.noon(now, zone: zone)
        var out: [(id: String, when: DateComponents, fire: Date, title: String, body: String)] = []
        for s in items {
            for o in s.upcoming(from: today, count: 2) {
                for before in r.daysBefore {
                    let day = HebDate.civil.date(byAdding: .day, value: -before, to: o.date)!
                    var c = HebDate.civil.dateComponents([.year, .month, .day], from: day)
                    c.hour = r.hour
                    c.minute = 0
                    guard let fire = local.date(from: c), fire > now else { continue }
                    let lead = before == 0 ? "היום" : before == 1 ? "מחר" : before == 7 ? "בעוד שבוע" : "בעוד \(before) ימים"
                    let mitzvah = s.mitzvah == o ? " – \(s.mitzvahName)!" : ""
                    let count = s.count(at: o)
                    out.append(("\(s.id)-\(o.year)-\(before)", c, fire, "\(lead): \(s.title)\(mitzvah)",
                                "\(o.dayMonth)" + (count.isEmpty ? "" : " · \(count)")))
                }
            }
        }
        return Array(out.sorted { $0.fire < $1.fire }.prefix(limit))
    }

    func reschedule(ask: Bool = false) {
        #if DEBUG
        if ProcessInfo.processInfo.environment["UITEST_RESET"] != nil { return }
        #endif
        let list = Store.plan(items, reminders, now: Date())
        Task {
            let center = UNUserNotificationCenter.current()
            if ask && !list.isEmpty {
                _ = try? await center.requestAuthorization(options: [.alert, .sound])
            }
            let status = await center.notificationSettings().authorizationStatus
            notificationsDenied = status == .denied
            center.removeAllPendingNotificationRequests()
            for n in list {
                let content = UNMutableNotificationContent()
                content.title = n.title
                content.body = n.body
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: n.when, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: n.id, content: content, trigger: trigger))
            }
        }
    }
}
