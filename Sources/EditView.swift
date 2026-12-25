import SwiftUI

/// עמוד בגיליון: כותרת, "סגור" וגלילה
struct Page<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) { content }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.paper.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("סגור") { dismiss() } }
            }
        }
    }
}

struct Box<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18))
    }
}

/// תאריך לועזי + "אחרי השקיעה", ומתחתיהם התאריך העברי
struct CivilPicker: View {
    @Binding var date: Date
    @Binding var afterSunset: Bool

    var body: some View {
        DatePicker("תאריך לועזי", selection: $date, in: ...Date.distantFuture, displayedComponents: .date)
            .datePickerStyle(.compact)
        Toggle("אחרי השקיעה", isOn: $afterSunset)
        let h = HebDate.from(civil: date, afterSunset: afterSunset)
        Text("בלוח העברי: \(h.full)")
            .font(.title3.bold())
            .foregroundStyle(Theme.leaf)
            .accessibilityIdentifier("hebrewResult")
    }
}

struct EditView: View {
    let existing: Simcha?
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var kind = Kind.birthday
    @State private var child = Child.none
    @State private var hebrewMode = false
    @State private var civil = AppClock.now
    @State private var sunset = false
    @State private var day = 1
    @State private var month = 1
    @State private var year = 0
    @FocusState private var typing: Bool

    private var thisYear: Int { HebDate(store.today).year }

    var body: some View {
        Page(title: existing == nil ? "שמחה חדשה" : "עריכה") {
            Box {
                TextField("שם (למשל: נועה)", text: $name)
                    .font(.title3)
                    .focused($typing)
                    .submitLabel(.done)
                    .padding(10)
                    .background(Theme.paper, in: RoundedRectangle(cornerRadius: 12))
                Picker("סוג", selection: $kind) {
                    ForEach(Kind.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
                if kind == .birthday {
                    Picker("בר / בת מצווה", selection: $child) {
                        Text("מבוגר").tag(Child.none)
                        Text("בן").tag(Child.boy)
                        Text("בת").tag(Child.girl)
                    }
                    .pickerStyle(.segmented)
                }
            }
            Box {
                Picker("איך מזינים", selection: $hebrewMode) {
                    Text("לפי לועזי").tag(false)
                    Text("לפי עברי").tag(true)
                }
                .pickerStyle(.segmented)
                if hebrewMode {
                    Picker("יום", selection: $day) {
                        ForEach(1...maxDay, id: \.self) { Text(HebDate.letters($0)).tag($0) }
                    }
                    Picker("חודש", selection: $month) {
                        ForEach(monthChoices, id: \.self) { m in
                            Text(m == 7 && year == 0 ? "אדר / אדר ב׳" : HebDate.monthName(m, leap: year > 0 && HebDate.isLeap(year))).tag(m)
                        }
                    }
                    Picker("שנה", selection: $year) {
                        Text("לא ידועה").tag(0)
                        ForEach((5660...thisYear).reversed(), id: \.self) { Text(HebDate.letters($0)).tag($0) }
                    }
                } else {
                    CivilPicker(date: $civil, afterSunset: $sunset)
                }
            }
            Button("שמירה", action: save)
                .buttonStyle(BigButton())
                .disabled(trimmed.isEmpty)
                .opacity(trimmed.isEmpty ? 0.5 : 1)
            if trimmed.isEmpty {
                Text("כותבים שם ואז שומרים").font(.footnote).foregroundStyle(Theme.soft)
            }
        }
        .onAppear(perform: load)
        .onChange(of: year) { _, _ in clamp() }
        .onChange(of: month) { _, _ in clamp() }
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var monthChoices: [Int] { year > 0 ? HebDate.months(in: year) : Array(1...13) }

    private var maxDay: Int {
        if year > 0 { return HebDate.months(in: year).contains(month) ? HebDate.length(of: month, year) : 30 }
        return [1, 2, 3, 5, 6, 8, 10, 12].contains(month) ? 30 : 29
    }

    private func clamp() {
        if !monthChoices.contains(month) { month = 7 }
        if day > maxDay { day = maxDay }
    }

    private func load() {
        guard let s = existing, name.isEmpty else { return }
        name = s.name
        kind = s.kind
        child = s.child
        day = s.day
        month = s.month
        year = s.year
        hebrewMode = true
    }

    private func save() {
        var s = existing ?? Simcha(name: "", day: 1, month: 1)
        s.name = trimmed
        s.kind = kind
        s.child = kind == .birthday ? child : .none
        if hebrewMode {
            s.day = day
            s.month = month
            s.year = year
        } else {
            let h = HebDate.from(civil: civil, afterSunset: sunset)
            s.day = h.day
            s.month = h.month
            s.year = h.year
        }
        store.upsert(s)
        dismiss()
    }
}

struct DetailView: View {
    let id: UUID
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var card = false
    @State private var export = false

    var body: some View {
        Page(title: "השמחה") {
            if let s = store.items.first(where: { $0.id == id }) {
                content(s)
                    .sheet(isPresented: $editing) { sheetContent(EditView(existing: s)) }
                    .sheet(isPresented: $card) { sheetContent(CardView(simcha: s)) }
                    .sheet(isPresented: $export) { sheetContent(CalendarExportView(items: [s])) }
                    .confirmationDialog("למחוק את \(s.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
                        Button("מחיקה", role: .destructive) {
                            store.remove(s)
                            dismiss()
                        }
                        Button("ביטול", role: .cancel) {}
                    }
            }
        }
    }

    private func sheetContent<V: View>(_ view: V) -> some View {
        view.environmentObject(store)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "he_IL"))
    }

    @ViewBuilder private func content(_ s: Simcha) -> some View {
        Box {
            Text(s.title).font(.title2.bold()).foregroundStyle(Theme.ink)
            Text("התאריך העברי: \(s.originLabel)").foregroundStyle(Theme.soft)
            if let m = s.mitzvah {
                Text(verbatim: "\(s.mitzvahName): \(m.full), \(CivilText.string(m.date))")
                    .font(.headline)
                    .foregroundStyle(Theme.leaf)
            }
        }
        Box {
            Text("בשנים הקרובות").font(.headline).foregroundStyle(Theme.ink)
            ForEach(s.upcoming(from: store.today, count: 5), id: \.year) { o in
                VStack(alignment: .leading, spacing: 2) {
                    Text([o.full, s.count(at: o)].filter { !$0.isEmpty }.joined(separator: " · "))
                        .foregroundStyle(Theme.ink)
                    Text(CivilText.string(o.date)).font(.subheadline).foregroundStyle(Theme.soft)
                }
                .accessibilityElement(children: .combine)
            }
            Text("כל תאריך עברי מתחיל בשקיעה של הערב שלפניו.").font(.footnote).foregroundStyle(Theme.soft)
        }
        Button { card = true } label: { Label("כרטיס ברכה", systemImage: "gift") }
            .buttonStyle(BigButton())
        Button { export = true } label: { Label("הוספה ליומן", systemImage: "calendar.badge.plus") }
            .buttonStyle(BigButton())
        Button { editing = true } label: { Label("עריכה", systemImage: "pencil") }
            .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
        Button(role: .destructive) { confirmDelete = true } label: { Label("מחיקה", systemImage: "trash") }
            .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
    }
}
