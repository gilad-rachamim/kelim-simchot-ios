import SwiftUI

enum Theme {
    static func pair(_ light: UInt, _ dark: UInt) -> Color {
        Color(UIColor { trait in
            let v = trait.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
                           blue: CGFloat(v & 0xff) / 255, alpha: 1)
        })
    }
    static let paper = pair(0xFFF4EC, 0x081C17)
    static let card = pair(0xFFFFFF, 0x12302A)
    static let ink = pair(0x12302A, 0xF4FBF8)
    static let soft = pair(0x45615A, 0xB9D3CB)
    static let emerald = pair(0x0B6B50, 0x0E7C5E)
    static let leaf = pair(0x0B6B50, 0x6FDDB6)
    static let mango = pair(0xFF9A62, 0xFF9A62)
    static let peach = pair(0xFFE0CC, 0x1D453B)
}

enum AppClock {
    static var now: Date {
        #if DEBUG
        if let s = ProcessInfo.processInfo.environment["UITEST_NOW"], let d = ISO8601DateFormatter().date(from: s) { return d }
        #endif
        return Date()
    }
}

enum TestHooks {
    static func run() {
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        guard env["UITEST_RESET"] != nil, let id = Bundle.main.bundleIdentifier else { return }
        UserDefaults.standard.removePersistentDomain(forName: id)
        if let seed = env["UITEST_SEED"] { UserDefaults.standard.set(Data(seed.utf8), forKey: "simchot") }
        #endif
    }
}

struct BigButton: ButtonStyle {
    var fill = Theme.emerald
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, 12)
            .foregroundStyle(.white)
            .background(fill, in: Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

@main
struct SimchotApp: App {
    init() { TestHooks.run() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "he_IL"))
                .tint(Theme.leaf)
        }
    }
}

struct RootView: View {
    @StateObject private var store = Store()
    @AppStorage("seenGuide") private var seenGuide = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if seenGuide {
                WheelScreen().environmentObject(store)
            } else {
                GuideView { seenGuide = true }
            }
        }
        .onChange(of: phase) { _, new in
            if new == .active { store.reschedule() }
        }
    }
}

struct GuideView: View {
    var done: () -> Void
    @State private var page = 0

    private let pages: [(String, String, String)] = [
        ("circle.hexagongrid.fill", "כל השמחות על גלגל השנה", "ימי הולדת, ימי נישואין ובר ובת מצווה לפי התאריך העברי. כל שמחה היא נקודה על הגלגל, ונגיעה בחודש מראה מי חוגג בו."),
        ("plus.circle.fill", "מוסיפים פעם אחת", "מקלידים תאריך לועזי או עברי, או מייבאים ימי הולדת מאנשי הקשר. נולד אחרי השקיעה? מסמנים, והתאריך העברי מחושב נכון."),
        ("bell.fill", "לא שוכחים אף אחד", "תזכורת לפני כל שמחה, הוספה ליומן האייפון לשנים קדימה וכרטיס ברכה לשיתוף. רשות להתראות נבקש רק כשתוסיפו שמחה. הנתונים נשארים בטלפון.")
    ]

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Spacer()
                Button("דלג", action: done).font(.headline)
            }
            ScrollView {
                VStack(spacing: 20) {
                    Image(systemName: pages[page].0)
                        .font(.system(size: 76))
                        .foregroundStyle(Theme.mango)
                        .padding(.top, 40)
                        .accessibilityHidden(true)
                    Text(pages[page].1)
                        .font(.title.bold())
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.ink)
                    Text(pages[page].2)
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.soft)
                }
                .frame(maxWidth: .infinity)
            }
            Text("\(page + 1) מתוך \(pages.count)").font(.footnote).foregroundStyle(Theme.soft)
            Button(page < pages.count - 1 ? "הבא" : "מתחילים") {
                if page < pages.count - 1 { page += 1 } else { done() }
            }
            .buttonStyle(BigButton())
        }
        .padding(24)
        .background(Theme.paper.ignoresSafeArea())
    }
}
