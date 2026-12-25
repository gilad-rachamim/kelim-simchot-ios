import SwiftUI
import Contacts

struct Candidate: Identifiable {
    let id = UUID()
    let simcha: Simcha
    let source: String
}

enum ContactsImport {
    /// ממיר יום לועזי (עם שנה) לשמחה
    static func simcha(name: String, kind: Kind, civil: DateComponents) -> Simcha? {
        guard let y = civil.year, y > 1800, let m = civil.month, let d = civil.day,
              let date = HebDate.civil.date(from: DateComponents(year: y, month: m, day: d, hour: 12)) else { return nil }
        let h = HebDate(date)
        return Simcha(name: name, kind: kind, day: h.day, month: h.month, year: h.year)
    }

    static func read() throws -> (found: [Candidate], noYear: Int) {
        #if DEBUG
        if ProcessInfo.processInfo.environment["UITEST_CONTACTS"] != nil {
            let dates = [("אבי כהן", DateComponents(year: 2015, month: 3, day: 10)), ("תמר לוי", DateComponents(year: 1990, month: 11, day: 2))]
            return (dates.compactMap { name, c in
                simcha(name: name, kind: .birthday, civil: c).map { Candidate(simcha: $0, source: "\(c.day!).\(c.month!).\(c.year!)") }
            }, 1)
        }
        #endif
        let keys: [CNKeyDescriptor] = [
            CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
            CNContactBirthdayKey as CNKeyDescriptor,
            CNContactNonGregorianBirthdayKey as CNKeyDescriptor,
            CNContactDatesKey as CNKeyDescriptor
        ]
        var found: [Candidate] = []
        var noYear = 0
        try CNContactStore().enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { contact, _ in
            guard let name = CNContactFormatter.string(from: contact, style: .fullName), !name.isEmpty else { return }
            func take(_ c: DateComponents, _ kind: Kind) {
                if let s = simcha(name: name, kind: kind, civil: c) {
                    found.append(Candidate(simcha: s, source: "\(c.day!).\(c.month!).\(c.year!)"))
                } else {
                    noYear += 1
                }
            }
            // תאריך עברי ששמור באיש הקשר עדיף על חישוב מהלועזי
            if let h = contact.nonGregorianBirthday, h.calendar?.identifier == .hebrew, let d = h.day, let m = h.month {
                found.append(Candidate(simcha: Simcha(name: name, day: d, month: m, year: h.year ?? 0), source: "תאריך עברי מאנשי הקשר"))
            } else if let b = contact.birthday {
                take(b, .birthday)
            }
            for date in contact.dates where date.label == CNLabelDateAnniversary {
                take(date.value as DateComponents, .anniversary)
            }
        }
        return (found.sorted { $0.simcha.name < $1.simcha.name }, noYear)
    }
}

struct ContactsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var found: [Candidate]?
    @State private var chosen: Set<UUID> = []
    @State private var noYear = 0
    @State private var denied = false
    @State private var busy = false

    var body: some View {
        Page(title: "ייבוא מאנשי הקשר") {
            if let found {
                list(found)
            } else {
                Box {
                    Text("נקרא מאנשי הקשר רק ימי הולדת וימי נישואין. שום דבר לא יוצא מהטלפון.")
                        .foregroundStyle(Theme.ink)
                }
                Button(busy ? "קורא…" : "קריאת אנשי הקשר", action: load)
                    .buttonStyle(BigButton())
                    .disabled(busy)
                if denied {
                    Text("אין גישה לאנשי הקשר. אפשר לאשר בהגדרות האייפון.").foregroundStyle(Theme.ink)
                    Button("פתיחת ההגדרות") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    .font(.headline)
                }
            }
        }
    }

    @ViewBuilder private func list(_ items: [Candidate]) -> some View {
        if items.isEmpty {
            Text("לא נמצאו תאריכים חדשים עם שנה באנשי הקשר.").foregroundStyle(Theme.ink)
        } else {
            Text("מסמנים את מי להוסיף. מי שנולד אחרי השקיעה – מתקנים אחר כך בעריכה.")
                .font(.subheadline)
                .foregroundStyle(Theme.soft)
            ForEach(items) { c in
                Toggle(isOn: Binding(
                    get: { chosen.contains(c.id) },
                    set: { on in if on { chosen.insert(c.id) } else { chosen.remove(c.id) } })) {
                    VStack(alignment: .leading) {
                        Text(c.simcha.name).font(.headline).foregroundStyle(Theme.ink)
                        // verbatim: תווי הבידוד של SwiftUI היו משאירים את השורה בלי אות חזקה, וכיוונה נהפך
                        Text(verbatim: "\(c.simcha.kind.title): \(c.simcha.originLabel) (\(c.source))")
                            .font(.subheadline)
                            .foregroundStyle(Theme.soft)
                    }
                }
                .padding(12)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
            }
            Button("הוספת \(chosen.count) שמחות") {
                store.add(items.filter { chosen.contains($0.id) }.map(\.simcha))
                dismiss()
            }
            .buttonStyle(BigButton())
            .disabled(chosen.isEmpty)
        }
        if noYear > 0 {
            Text("ל-\(noYear) תאריכים אין שנה, ולכן אי אפשר לחשב תאריך עברי. אפשר להוסיף אותם ידנית.")
                .font(.footnote)
                .foregroundStyle(Theme.soft)
        }
    }

    private func load() {
        busy = true
        Task {
            var allowed = true
            #if DEBUG
            let fake = ProcessInfo.processInfo.environment["UITEST_CONTACTS"] != nil
            #else
            let fake = false
            #endif
            if !fake {
                allowed = (try? await CNContactStore().requestAccess(for: .contacts)) ?? false
            }
            if allowed, let result = try? await Task.detached(operation: { try ContactsImport.read() }).value {
                // לא להציע שוב את מי שכבר ברשימה
                let fresh = result.found.filter { c in
                    !store.items.contains { $0.name == c.simcha.name && $0.kind == c.simcha.kind }
                }
                noYear = result.noYear
                chosen = Set(fresh.map(\.id))
                found = fresh
            } else {
                denied = true
            }
            busy = false
        }
    }
}
