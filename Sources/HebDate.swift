import Foundation

/// תאריך עברי. מספור החודשים של Foundation: תשרי=1 ... שבט=5, אדר א׳=6, אדר / אדר ב׳=7, ניסן=8 ... אלול=13.
/// בשנה שאינה מעוברת חודש 6 לא קיים.
struct HebDate: Equatable {
    var day: Int
    var month: Int
    var year: Int

    private static func make(_ id: Calendar.Identifier) -> Calendar {
        var c = Calendar(identifier: id)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }
    static let hebrew = make(.hebrew)
    static let civil = make(.gregorian)

    static func isLeap(_ year: Int) -> Bool { (7 * year + 1) % 19 < 7 }

    static func months(in year: Int) -> [Int] {
        (1...13).filter { $0 != 6 || isLeap(year) }
    }

    /// צהרי היום (UTC) של א׳ בחודש
    private static func start(of month: Int, _ year: Int) -> Date {
        hebrew.date(from: DateComponents(year: year, month: month, day: 1, hour: 12))!
    }

    static func length(of month: Int, _ year: Int) -> Int {
        hebrew.range(of: .day, in: .month, for: start(of: month, year))!.count
    }

    init(day: Int, month: Int, year: Int) {
        self.day = day
        self.month = month
        self.year = year
    }

    init(_ date: Date) {
        let c = HebDate.hebrew.dateComponents([.year, .month, .day], from: date)
        day = c.day!
        month = c.month!
        year = c.year!
    }

    /// היום הלועזי (צהריים UTC) שבו חל התאריך
    var date: Date {
        HebDate.civil.date(byAdding: .day, value: day - 1, to: HebDate.start(of: month, year))!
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
