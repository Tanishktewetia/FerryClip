import SwiftUI
import AppKit

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}

/// Dark tokens from `windows/ClipSync.Windows/MainUI/Theme/Tokens.xaml`.
enum Theme {
    static let base = Color(hex: 0x15181C)
    static let surface = Color(hex: 0x1A1D21)
    static let content = Color(hex: 0x1C1F23)
    static let card = Color(hex: 0x23272D)
    static let raised = Color(hex: 0x2A2F36)
    static let raisedHover = Color(hex: 0x323840)
    static let line = Color(hex: 0x2F343B)
    static let text = Color(hex: 0xF2F4F7)
    static let muted = Color.white.opacity(0.70)
    static let faint = Color.white.opacity(0.45)
    static let accent = Color(hex: 0x9EC5FF)
    static let accentText = Color(hex: 0x0B2A52)
    static let danger = Color(hex: 0xFF8A8A)
    static let connected = Color(hex: 0x3DDC97)
    static let paused = Color(red: 234 / 255, green: 187 / 255, blue: 98 / 255)
    static let idle = Color(red: 171 / 255, green: 181 / 255, blue: 195 / 255)
    static let phoneBadge = Color(hex: 0x1D4A4A)
    static let phoneBadgeText = Color(hex: 0x7FE0D0)
    static let macBadge = Color(hex: 0x263B52)

    static let logo: NSImage? = {
        if let url = Bundle.main.url(forResource: "ferryclip_logo", withExtension: "png"), let img = NSImage(contentsOf: url) { return img }
        // `swift run` from the repo: fall back to the branding folder.
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../branding/FerryClip-logo.png").standardized
        return NSImage(contentsOf: repo)
    }()
}

struct LogoView: View {
    var size: CGFloat
    var body: some View {
        if let img = Theme.logo {
            Image(nsImage: img).resizable().interpolation(.high).aspectRatio(contentMode: .fit).frame(width: size, height: size)
        } else {
            Image(systemName: "link").font(.system(size: size * 0.6, weight: .semibold)).foregroundColor(Theme.accent).frame(width: size, height: size)
        }
    }
}

// MARK: Buttons

struct FCButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, danger, ghost, outline }
    var kind: Kind = .secondary
    var compact = false
    var textColor: Color? = nil
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        StyledButton(configuration: configuration, kind: kind, compact: compact, enabled: enabled, textColor: textColor)
    }

    private struct StyledButton: View {
        let configuration: ButtonStyle.Configuration
        let kind: Kind, compact: Bool, enabled: Bool
        let textColor: Color?
        @State private var hover = false
        var body: some View {
            configuration.label
                .font(.system(size: compact ? 13 : 14.5, weight: kind == .primary ? .medium : .regular))
                .foregroundColor(foreground)
                .padding(.horizontal, kind == .ghost ? 2 : (compact ? 12 : 20))
                .padding(.vertical, kind == .ghost ? 2 : (compact ? 6 : 10))
                .background(RoundedRectangle(cornerRadius: 8).fill(background))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(border, lineWidth: 1))
                .opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
                .contentShape(Rectangle())
                .onHover { hover = $0 }
        }
        var foreground: Color {
            if let textColor { return hover && kind == .ghost ? textColor.opacity(0.8) : textColor }
            switch kind {
            case .primary: return Theme.accentText
            case .danger: return Theme.danger
            case .ghost: return hover ? Theme.accent.opacity(0.85) : Theme.accent
            default: return Theme.text
            }
        }
        var background: Color {
            switch kind {
            case .primary: return hover ? Color(hex: 0xBEDBFF) : Theme.accent
            case .secondary: return hover ? Theme.raisedHover : Theme.raised
            case .danger, .outline: return hover ? Theme.raised : .clear
            case .ghost: return .clear
            }
        }
        var border: Color {
            switch kind {
            case .primary: return Color.white.opacity(0.25)
            case .danger: return Theme.danger.opacity(0.8)
            case .outline: return Theme.line
            default: return .clear
            }
        }
    }
}

struct IconButton: View {
    var systemName: String
    var help: String
    var active = false
    var bordered = false
    var action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15))
                .foregroundColor(active ? Theme.accent : (hover ? Theme.text : Theme.muted))
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 7).fill(hover || bordered ? Theme.raised : .clear))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(bordered ? Theme.line : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { hover = $0 }
    }
}

// MARK: Toggle

struct FCToggleStyle: ToggleStyle {
    /// The whole switch is clickable. (The old version drew the "off" track with a clear fill, and clear areas
    /// don't receive clicks, so an off switch only reacted to its thin outline or the knob.)
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 10) {
                configuration.label
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule().fill(configuration.isOn ? Theme.accent : Theme.card)
                        .overlay(Capsule().strokeBorder(configuration.isOn ? Color.clear : Theme.muted, lineWidth: 1.2))
                        .frame(width: 44, height: 22)
                    Circle().fill(configuration.isOn ? Theme.accentText : Theme.text)
                        .frame(width: configuration.isOn ? 14 : 12, height: configuration.isOn ? 14 : 12)
                        .padding(.horizontal, 5)
                }
                .animation(.easeOut(duration: 0.12), value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: Containers

struct Card<Content: View>: View {
    var padding: CGFloat = 24
    var tint: Color? = nil
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(tint ?? Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.line.opacity(0.6), lineWidth: 1))
    }
}

struct StatusDot: View {
    var color: Color
    var size: CGFloat = 9
    var body: some View { Circle().fill(color).frame(width: size, height: size) }
}

struct PageScaffold<Content: View, Accessory: View>: View {
    var title: String
    var accessory: Accessory
    var content: Content
    init(title: String, @ViewBuilder accessory: () -> Accessory, @ViewBuilder content: () -> Content) {
        self.title = title; self.accessory = accessory(); self.content = content()
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 10) {
                    Text(title).font(.system(size: 32, weight: .semibold)).foregroundColor(Theme.text)
                    Spacer()
                    accessory
                }
                .padding(.bottom, 14)
                content
            }
            .padding(.horizontal, 48).padding(.top, 36).padding(.bottom, 40)
            .frame(maxWidth: 1300, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }
}

extension PageScaffold where Accessory == EmptyView {
    init(title: String, @ViewBuilder content: () -> Content) { self.init(title: title, accessory: { EmptyView() }, content: content) }
}

extension Text {
    func title() -> some View { self.font(.system(size: 17, weight: .semibold)).foregroundColor(Theme.text) }
    func body() -> some View { self.font(.system(size: 14)).foregroundColor(Theme.muted) }
    func caption() -> some View { self.font(.system(size: 12.5)).foregroundColor(Theme.muted) }
}

// MARK: Time

enum TimeText {
    static func format(_ date: Date?, now: Date = Date()) -> String {
        guard let date else { return "Not available" }
        let elapsed = now.timeIntervalSince(date)
        if elapsed < 60 { return "Just now" }
        if elapsed < 3600 { return "\(Int(elapsed / 60)) min ago" }
        let cal = Calendar.current
        let hm = DateFormatter.cached("HH:mm")
        if cal.isDate(date, inSameDayAs: now) { return "Today, " + hm.string(from: date) }
        if let y = cal.date(byAdding: .day, value: -1, to: now), cal.isDate(date, inSameDayAs: y) { return "Yesterday, " + hm.string(from: date) }
        return DateFormatter.cached(cal.component(.year, from: date) == cal.component(.year, from: now) ? "d MMM, HH:mm" : "d MMM yyyy").string(from: date)
    }
    static func full(_ date: Date?) -> String {
        guard let date else { return "Not available" }
        return DateFormatter.cached("d MMMM yyyy, HH:mm:ss ZZZZZ").string(from: date)
    }
}

extension DateFormatter {
    private static var cache: [String: DateFormatter] = [:]
    static func cached(_ format: String) -> DateFormatter {
        if let f = cache[format] { return f }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = format
        cache[format] = f
        return f
    }
}

// MARK: Popup menus

/// A styled button that opens a native menu. SwiftUI's `Menu` on macOS drops custom label styling (background, frame),
/// which shrank the device "⋯" and Settings pickers to a tiny click target. The whole label is clickable here.
struct PopupMenuButton<Label: View>: View {
    let items: [(title: String, checked: Bool, action: () -> Void)]
    @ViewBuilder var label: Label
    var body: some View {
        Button { MenuPopup.show(items) } label: { label.contentShape(Rectangle()) }
            .buttonStyle(.plain)
    }
}

@MainActor
final class MenuPopup: NSObject {
    private static var current: MenuPopup?
    private let actions: [() -> Void]
    private init(_ actions: [() -> Void]) { self.actions = actions }

    static func show(_ items: [(title: String, checked: Bool, action: () -> Void)]) {
        let target = MenuPopup(items.map(\.action))
        current = target
        let menu = NSMenu()
        menu.autoenablesItems = false
        for (i, item) in items.enumerated() {
            let entry = NSMenuItem(title: item.title, action: #selector(choose(_:)), keyEquivalent: "")
            entry.target = target; entry.tag = i; entry.state = item.checked ? .on : .off
            menu.addItem(entry)
        }
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    /// Runs after menu tracking ends so SwiftUI state changes never happen inside the menu's modal loop.
    @objc private func choose(_ sender: NSMenuItem) {
        let action = actions[sender.tag]
        DispatchQueue.main.async { action(); MenuPopup.current = nil }
    }
}

/// Lets the first click on an inactive FerryClip window hit the control under the pointer
/// instead of only activating the window (which looked like buttons "not working").
final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
