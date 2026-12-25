import SwiftUI

struct CardStyle: Identifiable {
    let id: Int
    let name: String
    let back: [Color]
    let text: Color
    let dots: Color

    static let all = [
        CardStyle(id: 0, name: "אזמרגד", back: [Color(red: 0.04, green: 0.42, blue: 0.31), Color(red: 0.02, green: 0.24, blue: 0.19)],
                  text: .white, dots: Color(red: 1, green: 0.60, blue: 0.38)),
        CardStyle(id: 1, name: "מנגו", back: [Color(red: 1, green: 0.72, blue: 0.45), Color(red: 1, green: 0.55, blue: 0.40)],
                  text: Color(red: 0.07, green: 0.19, blue: 0.16), dots: .white),
        CardStyle(id: 2, name: "שמנת", back: [Color(red: 1, green: 0.96, blue: 0.92), Color(red: 1, green: 0.88, blue: 0.80)],
                  text: Color(red: 0.07, green: 0.19, blue: 0.16), dots: Color(red: 0.04, green: 0.42, blue: 0.31))
    ]
}

struct CardArt: View {
    let style: CardStyle
    let heading: String
    let message: String
    let dateLine: String
    let symbol: String

    var body: some View {
        ZStack {
            LinearGradient(colors: style.back, startPoint: .top, endPoint: .bottom)
            // טבעת נקודות, כמו גלגל השנה
            ForEach(0..<24, id: \.self) { i in
                Circle()
                    .fill(style.dots.opacity(i % 2 == 0 ? 0.95 : 0.55))
                    .frame(width: i % 2 == 0 ? 36 : 20, height: i % 2 == 0 ? 36 : 20)
                    .offset(y: -480)
                    .rotationEffect(.degrees(Double(i) * 15))
            }
            VStack(spacing: 34) {
                Image(systemName: symbol).font(.system(size: 130)).foregroundStyle(style.dots)
                Text(heading).font(.system(size: 92, weight: .heavy))
                Text(message).font(.system(size: 48, weight: .medium))
                Text(dateLine).font(.system(size: 40, weight: .semibold))
            }
            .foregroundStyle(style.text)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.4)
            .frame(width: 760, height: 780)
        }
        .frame(width: 1080, height: 1080)
        .clipped()
        .environment(\.layoutDirection, .rightToLeft)
    }
}

struct CardView: View {
    let simcha: Simcha
    @EnvironmentObject var store: Store
    @State private var style = 0
    @State private var message = ""
    @State private var image: UIImage?
    @FocusState private var typing: Bool

    static func heading(_ s: Simcha, _ o: HebDate) -> String {
        if s.mitzvah == o { return "מזל טוב ל\(s.mitzvahName)!" }
        switch s.kind {
        case .birthday: return "יום הולדת שמח!"
        case .anniversary: return "מזל טוב!"
        case .other: return "שמחה גדולה!"
        }
    }

    private var next: HebDate { simcha.upcoming(from: store.today, count: 1)[0] }

    var body: some View {
        Page(title: "כרטיס ברכה") {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .accessibilityLabel("תצוגה של כרטיס הברכה")
            }
            Picker("צבע", selection: $style) {
                ForEach(CardStyle.all) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.segmented)
            TextField("הברכה שלכם", text: $message, axis: .vertical)
                .lineLimit(2...5)
                .focused($typing)
                .padding(10)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
            if typing {
                Button("סיום כתיבה") { typing = false }.font(.headline)
            }
            if let image {
                ShareLink(item: Image(uiImage: image), preview: SharePreview("כרטיס ברכה", image: Image(uiImage: image))) {
                    Label("שיתוף הכרטיס", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(BigButton())
            }
        }
        .onAppear {
            if message.isEmpty {
                message = "\(simcha.name), שתמיד יהיו לכם בריאות, שמחה וברכה"
            }
            render()
        }
        .onChange(of: style) { _, _ in render() }
        .onChange(of: message) { _, _ in render() }
    }

    @MainActor private func render() {
        let o = next
        let art = CardArt(style: CardStyle.all[style], heading: CardView.heading(simcha, o), message: message,
                          dateLine: o.full, symbol: simcha.kind.symbol)
        let renderer = ImageRenderer(content: art)
        renderer.scale = 1
        image = renderer.uiImage
    }
}
