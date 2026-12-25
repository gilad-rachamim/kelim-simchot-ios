import Foundation

enum Kind: String, Codable, CaseIterable, Identifiable {
    case birthday, anniversary, other
    var id: String { rawValue }
    var title: String {
        switch self {
        case .birthday: return "יום הולדת"
        case .anniversary: return "יום נישואין"
        case .other: return "שמחה אחרת"
        }
    }
    var symbol: String {
        switch self {
        case .birthday: return "birthday.cake.fill"
        case .anniversary: return "heart.fill"
        case .other: return "star.fill"
        }
    }
}

enum Child: String, Codable, CaseIterable, Identifiable {
    case none, boy, girl
    var id: String { rawValue }
}

struct Simcha: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var kind: Kind = .birthday
    var day: Int
    var month: Int
    /// השנה העברית של המאורע, 0 אם לא ידועה
    var year: Int = 0
    var child: Child = .none

    var originLabel: String {
        let leap = year > 0 && HebDate.isLeap(year)
        let base = "\(HebDate.letters(day)) ב\(HebDate.monthName(month, leap: leap))"
        return year > 0 ? "\(base) \(HebDate.letters(year))" : base
    }

    var title: String {
        switch kind {
        case .birthday: return "יום ההולדת של \(name)"
        case .anniversary: return "יום הנישואין של \(name)"
        case .other: return "\(name)"
        }
    }

    func occurrence(in hebrewYear: Int) -> HebDate {
        HebDate.anniversary(day: day, month: month, in: hebrewYear)
    }

    /// המופעים הקרובים, מהיום והלאה
    func upcoming(from today: Date, count: Int) -> [HebDate] {
        var out: [HebDate] = []
        var y = max(HebDate(today).year - 1, year)
        while out.count < count {
            let o = occurrence(in: y)
            if o.date >= today && (year == 0 || y >= year) { out.append(o) }
            y += 1
        }
        return out
    }

    /// שנת בר / בת המצווה, אם ידועה שנת הלידה
    var mitzvah: HebDate? {
        guard kind == .birthday, year > 0, child != .none else { return nil }
        return occurrence(in: year + (child == .boy ? 13 : 12))
    }

    var mitzvahName: String { child == .boy ? "בר מצווה" : "בת מצווה" }

    /// "גיל 7" / "12 שנות נישואין", או ריק כשהשנה לא ידועה
    func count(at o: HebDate) -> String {
        let n = o.year - year
        guard year > 0, n > 0 else { return "" }
        switch kind {
        case .birthday: return "גיל \(n)"
        case .anniversary: return n == 1 ? "שנה לנישואין" : "\(n) שנות נישואין"
        case .other: return n == 1 ? "שנה" : "\(n) שנים"
        }
    }
}

struct Upcoming: Identifiable {
    let simcha: Simcha
    let hebrew: HebDate
    let days: Int
    var id: UUID { simcha.id }

    var isMitzvah: Bool { simcha.mitzvah == hebrew }

    static func when(_ days: Int) -> String {
        switch days {
        case 0: return "היום!"
        case 1: return "מחר"
        case 2: return "בעוד יומיים"
        default: return "בעוד \(days) ימים"
        }
    }

    static func list(_ items: [Simcha], today: Date) -> [Upcoming] {
        items.map { s in
            let o = s.upcoming(from: today, count: 1)[0]
            return Upcoming(simcha: s, hebrew: o, days: Int((o.date.timeIntervalSince(today) / 86400).rounded()))
        }
        .sorted { ($0.days, $0.simcha.name) < ($1.days, $1.simcha.name) }
    }
}
