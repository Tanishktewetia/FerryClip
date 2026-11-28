import SwiftUI
import FerryClipCore

/// Five-step welcome guide (mirrors `OnboardingPage.xaml`; step 5 explains the menu bar instead of the tray).
struct OnboardingView: View {
    @EnvironmentObject var model: AppModel
    @State private var step: Int
    init(startStep: Int = 0) { _step = State(initialValue: startStep) }
    @State private var initialDevices: Set<String> = []
    @State private var pairAnother = false

    let labels = ["Welcome", "Android app", "Pair", "Use it", "Menu bar"]

    var newDevice: SyncServer.Phone? { model.devices.first { !initialDevices.contains($0.id) } }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                LogoView(size: 36)
                Text("FerryClip").font(.system(size: 22, weight: .semibold)).foregroundColor(Theme.text)
                Rectangle().fill(Theme.line).frame(width: 1, height: 24)
                Text("Getting started").font(.system(size: 17)).foregroundColor(Theme.text.opacity(0.9))
                Spacer()
                Button("Skip setup") { model.completeOnboarding() }.buttonStyle(FCButtonStyle(kind: .ghost, textColor: Theme.text))
            }
            .padding(.horizontal, 40).padding(.top, 30).padding(.bottom, 24)
            Rectangle().fill(Theme.line).frame(height: 1)

            HStack(alignment: .top, spacing: 40) {
                rail
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Step \(step + 1) of 5").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.accent)
                        Text(title).font(.system(size: 40, weight: .semibold)).foregroundColor(Theme.text).padding(.top, 14).fixedSize(horizontal: false, vertical: true)
                        Text(description).font(.system(size: 18)).foregroundColor(Theme.text.opacity(0.92)).padding(.top, 10).fixedSize(horizontal: false, vertical: true)
                        Group {
                            switch step {
                            case 0: welcome
                            case 1: download
                            case 2: pair
                            case 3: useIt
                            default: menuBar
                            }
                        }
                        .padding(.top, 30)
                    }
                    .padding(.vertical, 20).padding(.trailing, 40)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.leading, 40)

            Rectangle().fill(Theme.line).frame(height: 1)
            HStack(spacing: 14) {
                Spacer()
                if step > 0 { Button("Back") { step -= 1 }.buttonStyle(FCButtonStyle(kind: .outline)) }
                Button(step == 0 ? "Get started" : (step == 4 ? "Finish" : "Continue")) {
                    if step == 4 { model.completeOnboarding() } else { step += 1 }
                }
                .buttonStyle(FCButtonStyle(kind: .primary)).keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 40).padding(.vertical, 18)
        }
        .frame(maxWidth: 1320)
        .background(Theme.surface)
        .onAppear { initialDevices = Set(model.devices.map(\.id)) }
    }

    // MARK: Rail

    var rail: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Your route").font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.text)
            Text("Five short steps.").font(.system(size: 18, weight: .semibold)).foregroundColor(Theme.text).padding(.top, 14)
            Text("Your clips stay on your local network.").font(.system(size: 14.5)).foregroundColor(Theme.text.opacity(0.9)).padding(.top, 8)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(0..<5, id: \.self) { i in
                    Button { step = i } label: {
                        HStack(spacing: 12) {
                            ZStack {
                                Circle().fill(i < step ? Theme.connected : (i == step ? Theme.accent : Theme.raised))
                                    .overlay(Circle().strokeBorder(i == step ? Color.white.opacity(0.4) : .clear, lineWidth: 2))
                                Text(i < step ? "✓" : "\(i + 1)").font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(i < step ? Theme.accentText : (i == step ? Theme.accentText : Theme.text))
                            }
                            .frame(width: 34, height: 34)
                            Text(labels[i]).font(.system(size: 16.5, weight: i == step ? .semibold : .regular)).foregroundColor(Theme.text)
                        }
                        .frame(height: 72, alignment: .center).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 26)
            Spacer()
            Text("Local by design").font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.text)
        }
        .padding(28)
        .frame(width: 280).frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.content)
        .padding(.vertical, 20)
    }

    // MARK: Copy

    var title: String {
        switch step {
        case 0: return "Copy here. Paste there."
        case 1: return "Get FerryClip on\nyour phone"
        case 2:
            if let d = newDevice { return d.connected ? "Phone connected" : "Phone paired" }
            if model.devices.isEmpty { return "Connect your phone" }
            return model.devices.contains(where: \.connected) ? "Your phone is connected" : "Your phone is paired"
        case 3: return "Two ways to send text"
        default: return "FerryClip lives in your menu bar"
        }
    }

    var description: String {
        switch step {
        case 0: return "Share clipboard text between this Mac and Android over your local network—no account or cloud."
        case 1: return "Install FerryClip on Android, then return here. Already installed? Continue."
        case 2:
            if newDevice != nil { return "The new phone has been paired with this Mac." }
            if model.devices.isEmpty { return "Pairing starts only when you choose Generate code. Keep both devices reachable on the same Wi-Fi, hotspot, or local VPN." }
            return "This Mac already has a paired phone. You can check its connection or add another phone."
        case 3: return "Copy on one device, then send or paste on the other. Here is exactly what to do."
        default: return "FerryClip keeps running in the menu bar when its window is closed."
        }
    }

    // MARK: Steps

    var welcome: some View {
        VStack(alignment: .leading, spacing: 34) {
            HStack(spacing: 0) {
                Spacer()
                endpoint("desktopcomputer", "This Mac")
                VStack(spacing: 8) {
                    Text("Direct link").font(.system(size: 12.5, weight: .medium)).foregroundColor(Theme.text)
                    HStack(spacing: 6) {
                        StatusDot(color: Theme.accent, size: 9)
                        Rectangle().fill(Theme.line).frame(width: 60, height: 2)
                        Text("↔").foregroundColor(Theme.text)
                        Rectangle().fill(Theme.line).frame(width: 60, height: 2)
                        StatusDot(color: Theme.accent, size: 9)
                    }
                    Text("Local network").font(.system(size: 12.5)).foregroundColor(Theme.text)
                }
                .padding(.horizontal, 40)
                endpoint("iphone", "Your phone")
                Spacer()
            }
            HStack { Spacer()
                Text("Same Wi-Fi, hotspot or local VPN").font(.system(size: 16, weight: .medium)).foregroundColor(Theme.text)
                    .padding(.horizontal, 20).padding(.vertical, 18).background(RoundedRectangle(cornerRadius: 6).fill(Theme.raised))
                Spacer() }
            HStack(alignment: .top, spacing: 0) {
                fact("TLS 1.3", "Encrypted in transit")
                Rectangle().fill(Theme.line).frame(width: 1, height: 54)
                fact("Local only", "No cloud relay").padding(.leading, 30)
                Rectangle().fill(Theme.line).frame(width: 1, height: 54)
                fact("No account", "Nothing to sign up for").padding(.leading, 30)
            }
        }
    }

    func endpoint(_ icon: String, _ label: String) -> some View {
        VStack(spacing: 22) {
            Image(systemName: icon).font(.system(size: 54, weight: .light)).foregroundColor(Theme.accent)
            Text(label).font(.system(size: 18, weight: .semibold)).foregroundColor(Theme.text)
        }
        .frame(width: 196, height: 190)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line))
    }

    func fact(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 17, weight: .semibold)).foregroundColor(Theme.text)
            Text(detail).font(.system(size: 15)).foregroundColor(Theme.text.opacity(0.9))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    var download: some View {
        VStack(alignment: .leading, spacing: 0) {
            numbered(1, "Open ferryclip.app on your phone", "You can copy the address and send it to yourself, for example in a message.") {
                HStack(spacing: 10) {
                    Button("Open ferryclip.app") { Links.open(Links.site) }.buttonStyle(FCButtonStyle(kind: .primary))
                    Button("Copy link") { model.clipboard.write(Links.site); model.notify("Link copied") }.buttonStyle(FCButtonStyle(kind: .secondary))
                }
                .padding(.top, 12)
            }
            Rectangle().fill(Theme.line).frame(height: 1).padding(.vertical, 18)
            numbered(2, "Download and open the Android app", "The app supports Android 7 and newer. Secure clipboard sync requires Android 10 or newer (TLS 1.3).") { EmptyView() }
            Rectangle().fill(Theme.line).frame(height: 1).padding(.vertical, 18)
            numbered(3, "Allow the install if Android asks", "Allow installs from this source. You can switch that permission off again afterwards.") { EmptyView() }
        }
    }

    func numbered<Extra: View>(_ n: Int, _ title: String, _ detail: String, @ViewBuilder extra: () -> Extra) -> some View {
        HStack(alignment: .center, spacing: 22) {
            Text("\(n)").font(.system(size: 15, weight: .semibold)).foregroundColor(n == 1 ? Theme.accentText : Theme.text)
                .frame(width: 36, height: 36).background(Circle().fill(n == 1 ? Theme.accent : Theme.raised))
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 19, weight: .semibold)).foregroundColor(Theme.text)
                Text(detail).font(.system(size: 15.5)).foregroundColor(Theme.text.opacity(0.9))
                extra()
            }
        }
    }

    @ViewBuilder var pair: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let d = newDevice {
                Text("✓  \(d.name) · \(d.connected ? "Connected" : "Paired")").font(.system(size: 17, weight: .semibold)).foregroundColor(Theme.connected)
            }
            if model.devices.isEmpty || pairAnother {
                VStack(alignment: .leading, spacing: 10) {
                    pairStep(1, "On this Mac, choose Generate code.")
                    pairStep(2, "On your phone, open FerryClip and enter the six digits in Code from your PC.")
                    pairStep(3, "Wait for Connected.")
                }
                Card { PairingPanel() }.frame(maxWidth: 560)
            }
            if !model.devices.isEmpty {
                VStack(spacing: 12) { ForEach(model.devices, id: \.id) { DeviceRow(device: $0) } }.frame(maxWidth: 620)
                if !pairAnother {
                    Button("Pair another phone") { pairAnother = true; initialDevices = Set(model.devices.map(\.id)) }.buttonStyle(FCButtonStyle(kind: .secondary))
                }
            }
        }
    }

    func pairStep(_ n: Int, _ text: String) -> some View {
        HStack(spacing: 14) {
            Text("\(n)").font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.text).frame(width: 28, height: 28).background(Circle().fill(Theme.raised))
            Text(text).font(.system(size: 15.5)).foregroundColor(Theme.text)
        }
    }

    var useIt: some View {
        VStack(alignment: .leading, spacing: 18) {
            flow("From Mac to phone", ["Copy on Mac", "FerryClip sends it", "Paste on Android"], note: nil)
            flow("From phone to Mac", ["Copy on Android", "Tap “Send to PC”", "Paste on Mac"], note: "in the FerryClip notification or Quick Settings tile")
            VStack(alignment: .leading, spacing: 10) {
                check("Auto-copy: received text is on by default. Change it in Settings → Sync.")
                check("History is optional and per device")
                check("Sensitive clips can be skipped in history")
            }
            .padding(.top, 6)
        }
    }

    func flow(_ title: String, _ steps: [String], note: String?) -> some View {
        Card(padding: 20) {
            Text(title).font(.system(size: 16, weight: .semibold)).foregroundColor(Theme.text)
            HStack(spacing: 12) {
                ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                    if i > 0 { Text("›").font(.system(size: 20)).foregroundColor(Theme.muted) }
                    Text(s).font(.system(size: 15)).foregroundColor(Theme.text)
                        .padding(.horizontal, 14).padding(.vertical, 10).background(RoundedRectangle(cornerRadius: 6).fill(Theme.raised))
                }
            }
            .padding(.top, 12)
            if let note { Text(note).font(.system(size: 13)).foregroundColor(Theme.muted).padding(.top, 8) }
        }
    }

    func check(_ text: String) -> some View {
        HStack(spacing: 10) { Text("✓").foregroundColor(Theme.connected); Text(text).foregroundColor(Theme.text) }.font(.system(size: 15))
    }

    var menuBar: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 18) {
                Text("Menu bar").font(.system(size: 13)).foregroundColor(Theme.muted)
                Spacer()
                Image(systemName: "wifi").foregroundColor(Theme.muted)
                Image(systemName: "doc.on.clipboard.fill").foregroundColor(Theme.text)
                    .padding(6).background(RoundedRectangle(cornerRadius: 5).fill(Theme.raised))
                Image(systemName: "battery.75").foregroundColor(Theme.muted)
                Text("12:30").font(.system(size: 13)).foregroundColor(Theme.muted)
            }
            .padding(.horizontal, 18).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.card))
            .overlay(alignment: .bottomTrailing) {
                Text(model.tooltip).font(.system(size: 12)).foregroundColor(Theme.text)
                    .padding(.horizontal, 10).padding(.vertical, 6).background(RoundedRectangle(cornerRadius: 5).fill(Theme.raised))
                    .offset(x: -60, y: 34)
            }
            .frame(maxWidth: 620)
            .padding(.bottom, 26)

            HStack(spacing: 14) {
                hint("CLICK", "Open the Dashboard")
                hint("RIGHT-CLICK", "Menu: Open FerryClip, \(model.paused ? "Resume sync" : "Pause sync"), Pair new device, Quit")
            }
            .fixedSize(horizontal: false, vertical: true)
            Text("Can’t see the icon? A crowded menu bar can hide it behind the camera notch—quit a few menu bar apps or hold ⌘ and drag icons to make room.")
                .font(.system(size: 14)).foregroundColor(Theme.text.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
            Card(padding: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Open FerryClip at login").font(.system(size: 16, weight: .semibold)).foregroundColor(Theme.text)
                        Text("Start quietly in the menu bar when you log in.").font(.system(size: 14)).foregroundColor(Theme.text.opacity(0.9))
                    }
                    Spacer()
                    Text(model.launchAtLogin ? "On" : "Off").font(.system(size: 14)).foregroundColor(Theme.muted)
                    Toggle(isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) })) { EmptyView() }.toggleStyle(FCToggleStyle())
                }
            }
            .frame(maxWidth: 620)
            Text("Change sync, history, and startup options later in Settings.").font(.system(size: 14)).foregroundColor(Theme.text.opacity(0.9))
            Text("You can replay this guide any time from Help & Docs.").font(.system(size: 14)).foregroundColor(Theme.text.opacity(0.9))
        }
    }

    func hint(_ label: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.accent)
            Text(text).font(.system(size: 15)).foregroundColor(Theme.text).fixedSize(horizontal: false, vertical: true)
        }
        .padding(18).frame(maxWidth: 300, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.card))
    }
}
