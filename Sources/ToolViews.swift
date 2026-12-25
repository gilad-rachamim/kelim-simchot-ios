import SwiftUI

struct ConverterView: View {
    @State private var date = AppClock.now
    @State private var sunset = false
    @State private var copied = false

    var body: some View {
        Page(title: "ממיר תאריך") {
            Box {
                CivilPicker(date: $date, afterSunset: $sunset)
            }
            Button(copied ? "הועתק" : "העתקת התאריך העברי") {
                UIPasteboard.general.string = HebDate.from(civil: date, afterSunset: sunset).full
                copied = true
            }
            .buttonStyle(BigButton())
            .onChange(of: date) { _, _ in copied = false }
            .onChange(of: sunset) { _, _ in copied = false }
            Text("היום העברי מתחיל בשקיעה. מי שנולד אחרי השקיעה שייך כבר ליום הבא; סמוך לשקיעה שואלים רב.")
                .font(.footnote)
                .foregroundStyle(Theme.soft)
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: Store

    private let choices = [(14, "שבועיים לפני"), (7, "שבוע לפני"), (1, "יום לפני"), (0, "ביום עצמו")]

    var body: some View {
        Page(title: "תזכורות") {
            Box {
                Text("מתי להזכיר").font(.headline).foregroundStyle(Theme.ink)
                ForEach(choices, id: \.0) { days, title in
                    Toggle(title, isOn: Binding(
                        get: { store.reminders.daysBefore.contains(days) },
                        set: { on in
                            if on { store.reminders.daysBefore.insert(days) } else { store.reminders.daysBefore.remove(days) }
                        }))
                }
                Picker("באיזו שעה", selection: $store.reminders.hour) {
                    ForEach(6...22, id: \.self) { Text(verbatim: "\($0):00").tag($0) }
                }
            }
            if store.notificationsDenied {
                Box {
                    Text("ההתראות כבויות בהגדרות האייפון.").foregroundStyle(Theme.ink)
                    Button("פתיחת ההגדרות") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    .font(.headline)
                }
            }
            Button("אישור התראות") { store.reschedule(ask: true) }
                .buttonStyle(BigButton())
            Text("האייפון שומר עד 64 תזכורות קדימה. כניסה לאפליקציה מדי פעם מחדשת אותן.")
                .font(.footnote)
                .foregroundStyle(Theme.soft)
        }
    }
}
