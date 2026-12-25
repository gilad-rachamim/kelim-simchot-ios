import XCTest
@testable import Simchot

final class SimchotTests: XCTestCase {
    private let zone = TimeZone(identifier: "Asia/Jerusalem")!

    private func civil(_ s: String) -> Date {
        let f = DateFormatter()
        f.calendar = HebDate.civil
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: s)!.addingTimeInterval(12 * 3600)
    }

    // חודשים: תשרי=1 חשוון=2 כסלו=3 טבת=4 שבט=5 אדר א׳=6 אדר/אדר ב׳=7 ניסן=8

    func testMatchesHebcalReference() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "reference", withExtension: "json"))
        let rows = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [[Any]])
        XCTAssertGreaterThan(rows.count, 4000)
        var bad: [String] = []
        for row in rows {
            let d = row[0] as! Int, m = row[1] as! Int, y = row[2] as! Int, target = row[3] as! Int
            let got = HebDate.anniversary(day: d, month: m, in: target).date
            if got != civil(row[4] as! String) { bad.append("\(d)/\(m)/\(y) -> \(target)") }
        }
        XCTAssertEqual(bad.count, 0, bad.prefix(20).joined(separator: ", "))
    }

    func testLeapYearsAndMonthLengths() {
        XCTAssertTrue(HebDate.isLeap(5784))
        XCTAssertFalse(HebDate.isLeap(5785))
        XCTAssertTrue(HebDate.isLeap(5787))
        XCTAssertEqual(HebDate.months(in: 5785).count, 12)
        XCTAssertEqual(HebDate.months(in: 5787).count, 13)
        XCTAssertEqual(HebDate.length(of: 2, 5785), 30) // שנה שלמה
        XCTAssertEqual(HebDate.length(of: 2, 5786), 29)
        XCTAssertEqual(HebDate.length(of: 3, 5784), 29) // שנה חסרה
    }

    func testAdarRules() {
        // אדר של שנה רגילה ואדר ב׳: אדר ב׳ במעוברת, אדר ברגילה
        XCTAssertEqual(HebDate.anniversary(day: 10, month: 7, in: 5787), HebDate(day: 10, month: 7, year: 5787))
        XCTAssertEqual(HebDate.anniversary(day: 10, month: 7, in: 5787).monthName, "אדר ב׳")
        XCTAssertEqual(HebDate.anniversary(day: 10, month: 7, in: 5786).monthName, "אדר")
        // אדר א׳
        XCTAssertEqual(HebDate.anniversary(day: 10, month: 6, in: 5787), HebDate(day: 10, month: 6, year: 5787))
        XCTAssertEqual(HebDate.anniversary(day: 10, month: 6, in: 5786), HebDate(day: 10, month: 7, year: 5786))
        // ל׳ באדר א׳ בשנה רגילה
        XCTAssertEqual(HebDate.anniversary(day: 30, month: 6, in: 5786), HebDate(day: 1, month: 8, year: 5786))
    }

    func testThirtiethOfCheshvanAndKislev() {
        XCTAssertEqual(HebDate.anniversary(day: 30, month: 2, in: 5785), HebDate(day: 30, month: 2, year: 5785))
        XCTAssertEqual(HebDate.anniversary(day: 30, month: 2, in: 5786), HebDate(day: 1, month: 3, year: 5786))
        XCTAssertEqual(HebDate.anniversary(day: 30, month: 3, in: 5784), HebDate(day: 1, month: 4, year: 5784))
        XCTAssertEqual(HebDate.anniversary(day: 30, month: 3, in: 5785), HebDate(day: 30, month: 3, year: 5785))
    }

    func testSunsetAndLetters() {
        let day = civil("2027-01-08")
        XCTAssertEqual(HebDate.from(civil: day, afterSunset: false, zone: zone), HebDate(day: 29, month: 4, year: 5787))
        XCTAssertEqual(HebDate.from(civil: day, afterSunset: true, zone: zone), HebDate(day: 1, month: 5, year: 5787))
        XCTAssertEqual(HebDate(day: 29, month: 4, year: 5787).full, "כ״ט בטבת תשפ״ז")
        XCTAssertEqual(HebDate.letters(15), "ט״ו")
        XCTAssertEqual(HebDate.letters(16), "ט״ז")
        XCTAssertEqual(HebDate.letters(5), "ה׳")
        XCTAssertEqual(HebDate.letters(30), "ל׳")
        XCTAssertEqual(HebDate.letters(5775), "תשע״ה")
    }

    func testUpcomingAndMitzvah() {
        let today = civil("2027-01-08")
        let boy = Simcha(name: "א", day: 29, month: 4, year: 5775, child: .boy)
        let next = boy.upcoming(from: today, count: 3)
        XCTAssertEqual(next.map(\.year), [5787, 5788, 5789])
        XCTAssertEqual(boy.count(at: next[0]), "גיל 12")
        XCTAssertEqual(boy.mitzvah?.year, 5788)
        let girl = Simcha(name: "ב", day: 10, month: 7, year: 5775, child: .girl)
        XCTAssertEqual(girl.mitzvah, HebDate(day: 10, month: 7, year: 5787)) // נולדה באדר רגיל, בת מצווה באדר ב׳
        XCTAssertNil(Simcha(name: "ג", day: 1, month: 1).mitzvah)
        // שנה לא ידועה, והתאריך כבר עבר השנה
        XCTAssertEqual(Simcha(name: "ד", day: 1, month: 1).upcoming(from: today, count: 1)[0].year, 5788)
    }

    func testNotificationPlan() {
        let now = civil("2027-01-08")
        let many = (1...40).map { Simcha(name: "n\($0)", day: ($0 % 29) + 1, month: 8) }
        let plan = Store.plan(many, Reminders(daysBefore: [7, 1, 0], hour: 9), now: now, zone: zone)
        XCTAssertEqual(plan.count, 60)
        XCTAssertEqual(plan.map(\.fire), plan.map(\.fire).sorted())
        XCTAssertTrue(plan.allSatisfy { $0.fire > now && $0.when.hour == 9 })
        XCTAssertEqual(Set(plan.map(\.id)).count, 60)
        XCTAssertTrue(Store.plan(many, Reminders(daysBefore: [], hour: 9), now: now, zone: zone).isEmpty)
    }

    func testCalendarEntriesAndContacts() {
        let s = ContactsImport.simcha(name: "ה", kind: .birthday, civil: DateComponents(year: 2015, month: 3, day: 10))!
        XCTAssertEqual(HebDate(day: s.day, month: s.month, year: s.year).date, civil("2015-03-10"))
        XCTAssertNil(ContactsImport.simcha(name: "ו", kind: .birthday, civil: DateComponents(month: 3, day: 10)))
        let entries = CalendarPlan.entries([s], today: civil("2027-01-08"), years: 10)
        XCTAssertEqual(entries.count, 10)
        XCTAssertEqual(Set(entries.compactMap(\.day.year)).count, 10)
    }

    func testStoreRequirements() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertEqual(info["CFBundleDisplayName"] as? String, "שמחות")
        // אפל דוחה העלאה בלי ארבעת הכיוונים
        XCTAssertEqual((info["UISupportedInterfaceOrientations"] as? [String])?.count, 4)
        XCTAssertNotNil(info["NSContactsUsageDescription"])
        XCTAssertNotNil(info["NSCalendarsWriteOnlyAccessUsageDescription"])
    }
}
