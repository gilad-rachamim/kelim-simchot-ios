import Foundation

/// תאריך עברי. מספור החודשים של Foundation: תשרי=1 ... שבט=5, אדר א׳=6, אדר / אדר ב׳=7, ניסן=8 ... אלול=13.
/// בשנה שאינה מעוברת חודש 6 לא קיים.
struct HebDate: Equatable {
    var day: Int
    var month: Int
    var year: Int

    static let civil: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    static func isLeap(_ year: Int) -> Bool { (7 * year + 1) % 19 < 7 }

    static func months(in year: Int) -> [Int] {
        (1...13).filter { $0 != 6 || isLeap(year) }
    }

    // חשבון המולד והדחיות. לא משתמשים בלוח העברי של Foundation: הוא טועה בשנים 5806–5807.

    private static func elapsed(_ year: Int) -> Int {
        let months = (235 * year - 234) / 19
        let day = 29 * months + (12084 + 13753 * months) / 25920
        return (3 * (day + 1)) % 7 < 3 ? day + 1 : day
    }

    private static func newYear(_ year: Int) -> Int {
        let before = elapsed(year - 1), this = elapsed(year), after = elapsed(year + 1)
        return this + (after - this == 356 ? 2 : this - before == 382 ? 1 : 0)
    }

    static func length(of month: Int, _ year: Int) -> Int {
        let days = newYear(year + 1) - newYear(year)
        switch month {
        case 2: return days % 10 == 5 ? 30 : 29
        case 3: return days % 10 == 3 ? 29 : 30
        case 6: return isLeap(year) ? 30 : 0
        case 1, 5, 8, 10, 12: return 30
        default: return 29
        }
    }

    /// א׳ בתשרי תשפ״ז = 12.9.2026
    private static let anchor = civil.date(from: DateComponents(year: 2026, month: 9, day: 12, hour: 12))!
    private static let anchorDay = newYear(5787)

    init(day: Int, month: Int, year: Int) {
        self.day = day
        self.month = month
        self.year = year
    }

    init(_ date: Date) {
        let number = HebDate.anchorDay + Int((date.timeIntervalSince(HebDate.anchor) / 86400).rounded())
        var y = 5787 + Int(Double(number - HebDate.anchorDay) / 365.2468) + 1
        while HebDate.newYear(y) > number { y -= 1 }
        var rest = number - HebDate.newYear(y)
        var m = 1
        while rest >= HebDate.length(of: m, y) {
            rest -= HebDate.length(of: m, y)
            m += 1
        }
        day = rest + 1
        month = m
        year = y
    }

    /// היום הלועזי (צהריים UTC) שבו חל התאריך
    var date: Date {
        let before = (1..<month).reduce(0) { $0 + HebDate.length(of: $1, year) }
        let offset = HebDate.newYear(year) - HebDate.anchorDay + before + day - 1
        return HebDate.civil.date(byAdding: .day, value: offset, to: HebDate.anchor)!
    }

    /// תאריך לועזי לעברי. אחרי השקיעה כבר היום העברי הבא.
    static func from(civil date: Date, afterSunset: Bool, zone: TimeZone = .current) -> HebDate {
        let noon = HebDate.noon(date, zone: zone)
        return HebDate(afterSunset ? civil.date(byAdding: .day, value: 1, to: noon)! : noon)
    }

    /// צהרי ה-UTC של היום שמופיע בשעון המקומי
    static func noon(_ date: Date, zone: TimeZone = .current) -> Date {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = zone
        var c = local.dateComponents([.year, .month, .day], from: date)
        c.hour = 12
        return civil.date(from: c)!
    }

    /// מתי חוגגים בשנה `target` את מה שקרה ב-day בחודש month:
    /// אדר של שנה רגילה ואדר ב׳ – באדר ב׳ (או באדר בשנה רגילה); אדר א׳ – באדר א׳, ובשנה רגילה באדר;
    /// ל׳ באדר א׳ בשנה רגילה – א׳ בניסן; ל׳ בחשוון / בכסלו בשנה שאין בה – א׳ בחודש שאחריו.
    static func anniversary(day: Int, month: Int, in target: Int) -> HebDate {
        var result = HebDate(day: day, month: month, year: target)
        if month == 6 && !isLeap(target) {
            result.month = 7
            if day == 30 {
                result.day = 1
                result.month = 8
            }
        } else if (month == 2 || month == 3) && day == 30 && length(of: month, target) < 30 {
            result.day = 1
            result.month = month + 1
        }
        return result
    }

    // MARK: כתיב

    static func letters(_ number: Int) -> String {
        let values = [400, 300, 200, 100, 90, 80, 70, 60, 50, 40, 30, 20, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1]
        let names = Array("תשרקצפעסנמלכיטחזוהדגבא").map(String.init)
        var rest = number % 1000 == 0 ? number : number % 1000
        var text = ""
        for (value, name) in zip(values, names) {
            while rest >= value {
                if rest == 15 || rest == 16 {
                    text += rest == 15 ? "טו" : "טז"
                    rest = 0
                    break
                }
                text += name
                rest -= value
            }
        }
        guard text.count > 1 else { return text + "׳" }
        text.insert("״", at: text.index(before: text.endIndex))
        return text
    }

    static func monthName(_ month: Int, leap: Bool) -> String {
        switch month {
        case 6: return "אדר א׳"
        case 7: return leap ? "אדר ב׳" : "אדר"
        default:
            return ["תשרי", "חשוון", "כסלו", "טבת", "שבט", "", "", "ניסן", "אייר", "סיוון", "תמוז", "אב", "אלול"][month - 1]
        }
    }

    var monthName: String { HebDate.monthName(month, leap: HebDate.isLeap(year)) }
    var dayMonth: String { "\(HebDate.letters(day)) ב\(monthName)" }
    var full: String { "\(dayMonth) \(HebDate.letters(year))" }
}

enum CivilText {
    static func string(_ date: Date, _ template: String = "EEEE d MMMM yyyy") -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "he_IL")
        f.calendar = HebDate.civil
        f.timeZone = TimeZone(identifier: "UTC")
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: date)
    }
}
