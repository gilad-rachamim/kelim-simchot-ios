import SwiftUI

enum SheetKind: Identifiable {
    case add, detail(Simcha), converter, contacts, settings, calendar, guide
    var id: String {
        switch self {
        case .add: return "add"
        case .detail(let s): return s.id.uuidString
        case .converter: return "converter"
        case .contacts: return "contacts"
        case .settings: return "settings"
        case .calendar: return "calendar"
        case .guide: return "guide"
        }
    }
}

struct WheelScreen: View {
    @EnvironmentObject var store: Store
    @State private var sheet: SheetKind?
    @State private var month: Int?

    var body: some View {
        let today = HebDate(store.today)
        let upcoming = store.upcoming
        let shown = month.map { m in upcoming.filter { $0.hebrew.month == m } } ?? upcoming

        VStack(spacing: 0) {
            header(today)
            ScrollView {
                VStack(spacing: 14) {
                    YearWheel(today: today, upcoming: upcoming, selected: $month)
                        .frame(maxWidth: 350)
                        .aspectRatio(1, contentMode: .fit)
                    if store.items.isEmpty {
                        emptyState
                    } else {
                        HStack {
                            Text(month.map { "בחודש \(HebDate.monthName($0, leap: HebDate.isLeap(today.year)))" } ?? "הקרובות")
                                .font(.title3.bold())
                                .foregroundStyle(Theme.ink)
                                .accessibilityAddTraits(.isHeader)
                            Spacer()
                            if month != nil {
                                Button("כל השנה") { month = nil }.font(.headline)
                            }
                        }
                        if shown.isEmpty {
                            Text("אין שמחות בחודש הזה").foregroundStyle(Theme.soft).padding(.vertical, 8)
                        }
                        ForEach(shown) { u in
                            Button { sheet = .detail(u.simcha) } label: { SimchaRow(item: u) }
                                .buttonStyle(.plain)
                        }
                        Button { sheet = .calendar } label: { Label("הכול ליומן האייפון", systemImage: "calendar.badge.plus") }
                            .font(.headline)
                            .frame(minHeight: 44)
                    }
                    Text("מיזם הכלים של גילעד רחמים · בחינם")
                        .font(.footnote)
                        .foregroundStyle(Theme.soft)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            Button { sheet = .add } label: { Label("הוספת שמחה", systemImage: "plus") }
                .buttonStyle(BigButton())
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
        .background(Theme.paper.ignoresSafeArea())
        .sheet(item: $sheet) { kind in
            Group {
                switch kind {
                case .add: EditView(existing: nil)
                case .detail(let s): DetailView(id: s.id)
                case .converter: ConverterView()
                case .contacts: ContactsView()
                case .settings: SettingsView()
                case .calendar: CalendarExportView(items: store.items)
                case .guide: GuideView { sheet = nil }
                }
            }
            .environmentObject(store)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "he_IL"))
        }
    }

    private func header(_ today: HebDate) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text("שמחות")
                    .font(.largeTitle.bold())
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                tool("questionmark.circle", "מדריך") { sheet = .guide }
                tool("bell", "תזכורות") { sheet = .settings }
                tool("person.crop.circle.badge.plus", "ייבוא מאנשי הקשר") { sheet = .contacts }
                tool("arrow.left.arrow.right.circle", "ממיר תאריך") { sheet = .converter }
            }
            Text("היום \(today.full)")
                .font(.subheadline)
                .foregroundStyle(Theme.soft)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
    }

    private func tool(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 24)).frame(width: 44, height: 44)
        }
        .accessibilityLabel(label)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Text("הגלגל עוד ריק").font(.title3.bold()).foregroundStyle(Theme.ink)
            Text("מוסיפים יום הולדת או יום נישואין, והוא יופיע כנקודה בחודש שלו.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.soft)
            Button("ייבוא מאנשי הקשר") { sheet = .contacts }.font(.headline).frame(minHeight: 44)
        }
        .padding(.top, 8)
    }
}

struct SimchaRow: View {
    let item: Upcoming
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                                              : AnyLayout(HStackLayout(spacing: 12))
        layout {
            Image(systemName: item.simcha.kind.symbol)
                .font(.title2)
                .foregroundStyle(Theme.leaf)
                .frame(minWidth: 34)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.simcha.name).font(.headline).foregroundStyle(Theme.ink)
                Text(detail).font(.subheadline).foregroundStyle(Theme.soft)
                if item.isMitzvah {
                    Text(item.simcha.mitzvahName + "!").font(.subheadline.bold()).foregroundStyle(Theme.leaf)
                }
            }
            if !size.isAccessibilitySize { Spacer(minLength: 4) }
            Text(Upcoming.when(item.days))
                .font(.subheadline.bold())
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(item.days <= 7 ? Theme.mango.opacity(0.4) : Theme.peach, in: Capsule())
        }
        .multilineTextAlignment(.leading)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18))
    }

    private var detail: String {
        let count = item.simcha.count(at: item.hebrew)
        return item.hebrew.dayMonth + " · " + CivilText.string(item.hebrew.date, "d.M") + (count.isEmpty ? "" : " · " + count)
    }
}

/// גלגל השנה העברית: פלח לכל חודש, נקודה לכל שמחה. מתקדם נגד כיוון השעון, כמו קריאה בעברית.
struct YearWheel: View {
    let today: HebDate
    let upcoming: [Upcoming]
    @Binding var selected: Int?

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let months = HebDate.months(in: today.year)
            let step = 360.0 / Double(months.count)
            ZStack {
                ForEach(Array(months.enumerated()), id: \.element) { index, m in
                    let mid = -90 - Double(index) * step
                    let count = upcoming.filter { $0.hebrew.month == m }.count
                    let slice = Slice(start: .degrees(mid - step / 2 + 1), end: .degrees(mid + step / 2 - 1))
                    Button {
                        selected = selected == m ? nil : m
                    } label: {
                        slice.fill(fill(m, index))
                    }
                    .buttonStyle(.plain)
                    .contentShape(slice)
                    .accessibilityLabel(Text(verbatim: "חודש \(HebDate.monthName(m, leap: HebDate.isLeap(today.year))), \(count) שמחות"))
                    .accessibilityAddTraits(selected == m ? .isSelected : [])

                    Text(HebDate.monthName(m, leap: HebDate.isLeap(today.year)))
                        .font(.system(size: side * 0.038, weight: m == today.month ? .heavy : .semibold))
                        .foregroundStyle(selected == m || m == today.month ? Color.white : Theme.ink)
                        .position(point(center, side * 0.43, mid))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)

                    ForEach(0..<min(count, 3), id: \.self) { i in
                        Circle()
                            .fill(Theme.mango)
                            .overlay(Circle().stroke(Theme.card, lineWidth: 1.5))
                            .frame(width: side * 0.036, height: side * 0.036)
                            .position(point(center, side * 0.355, mid + (Double(i) - Double(min(count, 3) - 1) / 2) * 6.5))
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                centerText
                    .frame(width: side * 0.55, height: side * 0.55)
                    .position(center)
                    .allowsHitTesting(false)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private var centerText: some View {
        VStack(spacing: 2) {
            if let next = upcoming.first {
                Image(systemName: next.days == 0 ? "party.popper.fill" : next.simcha.kind.symbol)
                    .font(.system(size: 30))
                    .foregroundStyle(Theme.mango)
                    .accessibilityHidden(true)
                Text(Upcoming.when(next.days)).font(.system(size: 26, weight: .heavy)).foregroundStyle(Theme.ink)
                Text(next.simcha.name).font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.soft)
            } else {
                Text(HebDate.letters(today.year)).font(.system(size: 30, weight: .heavy)).foregroundStyle(Theme.ink)
                Text("שנה של שמחות").font(.system(size: 16)).foregroundStyle(Theme.soft)
            }
        }
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.5)
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityElement(children: .combine)
    }

    private func fill(_ m: Int, _ index: Int) -> Color {
        if selected == m { return Theme.emerald }
        if m == today.month { return selected == nil ? Theme.emerald : Theme.emerald.opacity(0.7) }
        return index % 2 == 0 ? Theme.peach : Theme.card
    }

    private func point(_ center: CGPoint, _ radius: CGFloat, _ degrees: Double) -> CGPoint {
        CGPoint(x: center.x + radius * cos(degrees * .pi / 180), y: center.y + radius * sin(degrees * .pi / 180))
    }
}

struct Slice: Shape {
    let start: Angle
    let end: Angle
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var p = Path()
        p.addArc(center: c, radius: r, startAngle: start, endAngle: end, clockwise: false)
        p.addArc(center: c, radius: r * 0.62, startAngle: end, endAngle: start, clockwise: true)
        p.closeSubpath()
        return p
    }
}
