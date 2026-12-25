import SwiftUI
import EventKit

struct CalendarEntry: Equatable {
    let title: String
    let day: DateComponents
    let notes: String
}

enum CalendarPlan {
    /// אירוע של יום שלם לכל שמחה בכל שנה
    static func entries(_ items: [Simcha], today: Date, years: Int) -> [CalendarEntry] {
        items.flatMap { s in
            s.upcoming(from: today, count: years).map { o in
                let count = s.count(at: o)
                var title = s.title
                if s.mitzvah == o { title += " – \(s.mitzvahName)" }
                return CalendarEntry(title: title,
                                     day: HebDate.civil.dateComponents([.year, .month, .day], from: o.date),
                                     notes: [o.full, count, "מתחיל בערב שלפני"].filter { !$0.isEmpty }.joined(separator: " · "))
            }
        }
    }
}

struct CalendarExportView: View {
    let items: [Simcha]
    @EnvironmentObject var store: Store
    @State private var years = 10
    @State private var message = ""
    @State private var confirmAgain = false

    var body: some View {
        Page(title: "הוספה ליומן") {
            Box {
                Text("התאריך הלועזי של יום הולדת עברי משתנה כל שנה. נוסיף ליומן האייפון אירוע נפרד לכל שנה.")
                    .foregroundStyle(Theme.ink)
                Picker("לכמה שנים", selection: $years) {
                    Text("5 שנים").tag(5)
                    Text("10 שנים").tag(10)
                    Text("20 שנים").tag(20)
                }
                .pickerStyle(.segmented)
                Text("\(items.count * years) אירועים יתווספו").font(.subheadline).foregroundStyle(Theme.soft)
            }
            Button("הוספה ליומן") {
                if items.contains(where: { exported.contains($0.id.uuidString) }) { confirmAgain = true } else { add() }
            }
            .buttonStyle(BigButton())
            if !message.isEmpty {
                Text(message).font(.headline).foregroundStyle(Theme.ink)
            }
        }
        .confirmationDialog("כבר הוספתם ליומן. הוספה נוספת תיצור אירועים כפולים.", isPresented: $confirmAgain, titleVisibility: .visible) {
            Button("להוסיף בכל זאת") { add() }
            Button("ביטול", role: .cancel) {}
        }
    }

    private var exported: [String] { UserDefaults.standard.stringArray(forKey: "exported") ?? [] }

    private func add() {
        let entries = CalendarPlan.entries(items, today: store.today, years: years)
        Task {
            let events = EKEventStore()
            guard (try? await events.requestWriteOnlyAccessToEvents()) == true,
                  let calendar = events.defaultCalendarForNewEvents else {
                message = "אין הרשאה ליומן. אפשר לאשר בהגדרות האייפון."
                return
            }
            var local = Calendar(identifier: .gregorian)
            local.timeZone = .current
            do {
                for entry in entries {
                    guard let date = local.date(from: entry.day) else { continue }
                    let event = EKEvent(eventStore: events)
                    event.calendar = calendar
                    event.title = entry.title
                    event.notes = entry.notes
                    event.isAllDay = true
                    event.startDate = date
                    event.endDate = date
                    try events.save(event, span: .thisEvent, commit: false)
                }
                try events.commit()
                UserDefaults.standard.set(exported + items.map(\.id.uuidString), forKey: "exported")
                message = "נוספו \(entries.count) אירועים ליומן"
            } catch {
                message = "ההוספה ליומן נכשלה"
            }
        }
    }
}
