import XCTest

/// "עכשיו" קבוע: יום שישי 8.1.2027 (כ״ט בטבת תשפ״ז)
final class SimchotUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    private func person(_ n: Int, _ name: String, _ day: Int, _ month: Int, _ year: Int, _ kind: String = "birthday", _ child: String = "none") -> String {
        "{\"id\":\"00000000-0000-0000-0000-00000000000\(n)\",\"name\":\"\(name)\",\"kind\":\"\(kind)\",\"day\":\(day),\"month\":\(month),\"year\":\(year),\"child\":\"\(child)\"}"
    }

    private var family: [String] {
        [person(1, "נועה", 29, 4, 5775, "birthday", "girl"),
         person(2, "איתי", 3, 5, 5775, "birthday", "boy"),
         person(3, "דנה ויוסי", 15, 5, 5772, "anniversary"),
         person(4, "סבתא רחל", 20, 8, 0),
         person(5, "אורי", 30, 2, 5785)]
    }

    private func launch(seed: [String] = [], guide: Bool = false, contacts: Bool = false) {
        var env = ["TZ": "Asia/Jerusalem", "UITEST_NOW": "2027-01-08T08:00:00Z", "UITEST_RESET": "1"]
        if !seed.isEmpty { env["UITEST_SEED"] = "[" + seed.joined(separator: ",") + "]" }
        if contacts { env["UITEST_CONTACTS"] = "1" }
        app.launchEnvironment = env
        // ארגומנט הפעלה גובר על UserDefaults, ולכן "NO" היה משאיר את המדריך לתמיד
        app.launchArguments = guide ? [] : ["-seenGuide", "YES"]
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func audit(_ name: String) {
        shot(name)
        do {
            try app.performAccessibilityAudit { issue in
                print("AUDIT \(name): \(issue.compactDescription) | \(issue.element?.label ?? "-")")
                return true
            }
        } catch { print("AUDIT \(name): failed to run \(error)") }
    }

    /// ‏SwiftUI עוטף ערכים משובצים בתווי כיווניות בלתי נראים
    private func loose(_ s: String) -> String {
        String(String.UnicodeScalarView(s.unicodeScalars.filter { !(0x2066...0x2069).contains($0.value) }))
    }

    private func has(_ part: String, _ wait: TimeInterval = 15) -> Bool {
        let end = Date().addingTimeInterval(wait)
        repeat {
            for q in [app.staticTexts, app.buttons] {
                if q.allElementsBoundByIndex.contains(where: { $0.exists && loose($0.label).contains(part) }) { return true }
            }
            Thread.sleep(forTimeInterval: 0.5)
        } while Date() < end
        return false
    }

    private func scrollTo(_ e: XCUIElement) {
        XCTAssertTrue(e.waitForExistence(timeout: 15), "missing \(e)")
        for _ in 0..<8 where !e.isHittable { app.swipeUp() }
    }

    private func tap(_ label: String) {
        let button = app.buttons[label].firstMatch
        scrollTo(button)
        button.tap()
    }

    private func row(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", name, "·")).firstMatch
    }

    private func close() { app.buttons["סגור"].firstMatch.tap() }

    func testGuideThenEmptyWheel() {
        launch(guide: true)
        XCTAssertTrue(has("כל השמחות"))
        audit("0-guide")
        tap("הבא")
        tap("הבא")
        tap("מתחילים")
        XCTAssertTrue(has("הגלגל עוד ריק"))
        audit("1-empty")
    }

    func testAddByGregorianDate() {
        launch()
        tap("הוספת שמחה")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("מיכל\n")
        XCTAssertTrue(has("כ״ט בטבת תשפ״ז"), "today's Hebrew date should be shown")
        shot("2-add")
        tap("שמירה")
        XCTAssertTrue(row("מיכל").waitForExistence(timeout: 10))
        XCTAssertTrue(has("היום!"))
    }

    func testWheelDetailCardAndCalendar() {
        launch(seed: family)
        XCTAssertTrue(has("היום!"))
        audit("3-wheel")
        app.swipeUp()
        shot("4-list")
        app.swipeDown()
        app.swipeDown()

        let shvat = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "חודש שבט")).firstMatch
        XCTAssertTrue(shvat.waitForExistence(timeout: 10))
        // לחיצה על הפלח עצמו (המרכז של המסגרת הוא מרכז הגלגל)
        XCTAssertTrue(shvat.label.contains("2"), shvat.label)
        tapSlice(month: 4)
        XCTAssertTrue(has("בחודש שבט"))
        XCTAssertFalse(row("נועה").exists)
        shot("5-month")
        tap("כל השנה")

        let noa = row("נועה")
        scrollTo(noa)
        noa.tap()
        XCTAssertTrue(has("בת מצווה"))
        audit("6-detail")
        tap("כרטיס ברכה")
        XCTAssertTrue(app.buttons["שיתוף הכרטיס"].waitForExistence(timeout: 15))
        audit("7-card")
        close()
        tap("הוספה ליומן")
        XCTAssertTrue(has("10 אירועים"))
        audit("8-calendar")
    }

    /// פלח מספר `index` (תשרי=0) בשנה מעוברת, נגד כיוון השעון מלמעלה
    private func tapSlice(month index: Int) {
        let slices = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "חודש "))
        var frame = CGRect.null
        for s in slices.allElementsBoundByIndex { frame = frame.union(s.frame) }
        let angle = (-90 - Double(index) * 360 / 13) * .pi / 180
        let r = min(frame.width, frame.height) / 2 * 0.72
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX + r * cos(angle), dy: frame.midY + r * sin(angle)))
            .tap()
    }

    func testConverterSunset() {
        launch()
        tap("ממיר תאריך")
        XCTAssertTrue(has("בלוח העברי: כ״ט בטבת תשפ״ז"))
        app.switches["אחרי השקיעה"].switches.firstMatch.tap()
        XCTAssertTrue(has("בלוח העברי: א׳ בשבט תשפ״ז"))
        audit("9-converter")
    }

    func testContactsImportAndSettings() {
        launch(contacts: true)
        app.buttons["ייבוא מאנשי הקשר"].firstMatch.tap()
        tap("קריאת אנשי הקשר")
        XCTAssertTrue(has("אבי כהן"))
        audit("10-contacts")
        tap("הוספת 2 שמחות")
        XCTAssertTrue(row("תמר לוי").waitForExistence(timeout: 10))
        tap("תזכורות")
        XCTAssertTrue(has("מתי להזכיר"))
        audit("11-settings")
        close()
    }
}
