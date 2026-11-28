import SwiftUI
import FerryClipCore

struct HelpView: View {
    @EnvironmentObject var model: AppModel
    @State private var troubleExpanded = false

    let guides: [(String, String, String, String)] = [
        ("Quick start", "Install and connect in minutes", "doc.text", Links.docs + "#install"),
        ("Pairing your phone", "Connect with a six-digit code", "iphone.radiowaves.left.and.right", Links.docs + "#setup"),
        ("Troubleshooting", "Firewall and network fixes", "text.bubble", Links.docs + "#troubleshooting"),
        ("FAQ", "Common questions answered", "questionmark.circle", Links.site + "/#faq"),
        ("Privacy & security", "How local transfer stays private", "checkmark.shield", Links.docs + "#privacy"),
        ("Release notes", "What's new in each version", "list.bullet.rectangle", Links.github + "/releases"),
    ]

    var body: some View {
        PageScaffold(title: "Help & Docs", accessory: {
            Button("Show welcome guide again") { model.showOnboarding = true }.buttonStyle(FCButtonStyle(kind: .outline, compact: true))
            Button { Links.open(Links.site) } label: { Label("ferryclip.app", systemImage: "globe") }.buttonStyle(FCButtonStyle(kind: .outline, compact: true))
            Button { Links.open(Links.github) } label: { Label("GitHub", systemImage: "arrow.up.forward.square") }.buttonStyle(FCButtonStyle(kind: .outline, compact: true))
        }) {
            trouble
            Text("Guides").font(.system(size: 22, weight: .semibold)).foregroundColor(Theme.text).padding(.top, 8)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 14) {
                ForEach(guides, id: \.0) { g in GuideTile(title: g.0, detail: g.1, icon: g.2, url: g.3) }
            }
            Card(padding: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Still stuck?").title()
                        Text("Share an issue or copy safe diagnostic details.").font(.system(size: 14)).foregroundColor(Theme.text.opacity(0.9))
                    }
                    Spacer()
                    Button("Report a problem") { Links.open(Links.github + "/issues") }.buttonStyle(FCButtonStyle(kind: .secondary))
                    Button("Copy app info") { model.copyAppInfo() }.buttonStyle(FCButtonStyle(kind: .secondary))
                }
            }
            Text("FerryClip v\(AppModel.version) - ferryclip.app").font(.system(size: 13)).foregroundColor(Theme.text.opacity(0.9)).frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder var trouble: some View {
        let connected = model.state == .connected
        Card(padding: 22) {
            Button { troubleExpanded.toggle() } label: {
                HStack {
                    Text(connected ? "Connected. Need help anyway?" : "Can’t connect? Try these steps").font(.system(size: 15.5, weight: .semibold)).foregroundColor(Theme.text)
                    Spacer()
                    Image(systemName: (connected && !troubleExpanded) ? "chevron.down" : "chevron.up").foregroundColor(Theme.muted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if !connected || troubleExpanded {
                HStack(alignment: .top, spacing: 14) {
                    step("1", "Same Wi-Fi network", "Connect your Mac and phone to the same Wi-Fi.", "wifi")
                    step("2", "Allow FerryClip", "Allow Local Network access and incoming connections in System Settings.", "checkmark.shield")
                    step("3", "Pair again", "Generate a new code if your phone was reset or replaced.", "arrow.clockwise")
                }
                .padding(.top, 16)
            }
        }
    }

    func step(_ n: String, _ title: String, _ detail: String, _ icon: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.system(size: 16)).foregroundColor(Theme.accent).frame(width: 34, height: 34).background(Circle().fill(Theme.raised))
            VStack(alignment: .leading, spacing: 4) {
                Text("\(n). \(title)").font(.system(size: 14.5, weight: .semibold)).foregroundColor(Theme.text)
                Text(detail).font(.system(size: 13.5)).foregroundColor(Theme.text.opacity(0.88)).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct GuideTile: View {
    let title: String, detail: String, icon: String, url: String
    @State private var hover = false
    var body: some View {
        Button { Links.open(url) } label: {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: icon).font(.system(size: 18)).foregroundColor(Theme.text)
                    .frame(width: 46, height: 46).background(RoundedRectangle(cornerRadius: 8).fill(Theme.raised))
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.system(size: 16.5, weight: .semibold)).foregroundColor(Theme.text).lineLimit(1)
                    Text(detail).font(.system(size: 13.5)).foregroundColor(Theme.text.opacity(0.88)).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "arrow.up.forward.square").foregroundColor(Theme.muted)
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 10).fill(hover ? Theme.raised : Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.line.opacity(0.6)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

struct AboutView: View {
    @EnvironmentObject var model: AppModel
    @State private var showNotices = false

    var body: some View {
        PageScaffold(title: "About") {
            Card {
                HStack(spacing: 22) {
                    LogoView(size: 82)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("FerryClip").font(.system(size: 30, weight: .semibold)).foregroundColor(Theme.text)
                        Text("Version \(AppModel.version)").font(.system(size: 14)).foregroundColor(Theme.text.opacity(0.9))
                        Text("Clipboard sync for your Mac and phone. Local, private, text-only.").font(.system(size: 15.5)).foregroundColor(Theme.text).padding(.top, 6)
                    }
                    Spacer()
                    linkButton("Website", Links.site)
                    linkButton("GitHub", Links.github)
                    linkButton("Release notes", Links.github + "/releases")
                }
            }
            Text("Private by design").font(.system(size: 22, weight: .semibold)).foregroundColor(Theme.text).padding(.top, 6)
            HStack(spacing: 14) {
                feature("lock", "Encrypted on your network", "TLS 1.3 between your Mac and phone")
                feature("icloud.slash", "No cloud needed", "No internet, account or cloud clipboard")
                feature("doc.plaintext", "Text only", "Plain-text clipboard sync between macOS and Android")
            }
            .fixedSize(horizontal: false, vertical: true)
            Card {
                Text("Legal & info").font(.system(size: 22, weight: .semibold)).foregroundColor(Theme.text).padding(.bottom, 12)
                legal("info.circle", "License", "MIT License · view notices", trailing: "arrow.up.forward.square") { Links.open(Links.github + "/blob/main/LICENSE") }
                legal("doc.text", "Third-party notices", "View notices for bundled dependencies", trailing: showNotices ? "chevron.down" : "chevron.right") { showNotices.toggle() }
                if showNotices {
                    Text("FerryClip for macOS bundles no third-party code. It uses only Apple system frameworks (SwiftUI, AppKit, Network, Security, CryptoKit).")
                        .font(.system(size: 13.5)).foregroundColor(Theme.text.opacity(0.9)).padding(.leading, 40).padding(.vertical, 6)
                }
                legal("checkmark.shield", "Privacy", "How FerryClip handles clipboard data", trailing: "arrow.up.forward.square") { Links.open(Links.docs + "#privacy") }
                HStack(spacing: 16) {
                    Image(systemName: "doc.on.doc").font(.system(size: 17)).foregroundColor(Theme.muted).frame(width: 24)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Copy app info").font(.system(size: 15.5, weight: .medium)).foregroundColor(Theme.text)
                        Text("Version, macOS version and connection state only").font(.system(size: 14)).foregroundColor(Theme.text.opacity(0.88))
                    }
                    Spacer()
                    Button("Copy") { model.copyAppInfo() }.buttonStyle(FCButtonStyle(kind: .ghost))
                }
                .padding(.vertical, 10)
            }
            Text("(c) 2026 FerryClip").font(.system(size: 13)).foregroundColor(Theme.text.opacity(0.9)).frame(maxWidth: .infinity)
        }
    }

    func linkButton(_ title: String, _ url: String) -> some View {
        Button { Links.open(url) } label: { HStack(spacing: 6) { Text(title); Image(systemName: "arrow.up.forward.square") } }
            .buttonStyle(FCButtonStyle(kind: .secondary, compact: true))
    }

    func feature(_ icon: String, _ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon).font(.system(size: 22)).foregroundColor(Theme.accent).padding(.bottom, 6)
            Text(title).font(.system(size: 16, weight: .semibold)).foregroundColor(Theme.text)
            Text(detail).font(.system(size: 14.5)).foregroundColor(Theme.text.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.line.opacity(0.6)))
    }

    func legal(_ icon: String, _ title: String, _ detail: String, trailing: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: icon).font(.system(size: 17)).foregroundColor(Theme.muted).frame(width: 24)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 15.5, weight: .medium)).foregroundColor(Theme.text)
                    Text(detail).font(.system(size: 14)).foregroundColor(Theme.text.opacity(0.88))
                }
                Spacer()
                Image(systemName: trailing).foregroundColor(Theme.muted)
            }
            .padding(.vertical, 10).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
