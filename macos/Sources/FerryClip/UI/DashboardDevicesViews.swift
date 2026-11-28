import SwiftUI
import FerryClipCore

struct DashboardView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        PageScaffold(title: "Dashboard") {
            StatusCard()
            HStack(alignment: .top, spacing: 22) {
                Card { PairingPanel() }.frame(maxHeight: .infinity, alignment: .top)
                Card {
                    Text("Your devices").title()
                    if model.devices.isEmpty {
                        EmptyState(title: "No devices paired yet", detail: "Generate a code and enter it on your phone to start syncing.").padding(.top, 20)
                    } else {
                        VStack(spacing: 14) { ForEach(model.devices, id: \.id) { DeviceRow(device: $0) } }.padding(.top, 18)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
            }
            .fixedSize(horizontal: false, vertical: true)
            Card {
                Text("Recent clipboard").title()
                RecentClips().padding(.top, 20)
                Button { model.page = .history } label: {
                    HStack(spacing: 8) { Text("View all history"); Image(systemName: "chevron.right").font(.system(size: 11)) }
                }
                .buttonStyle(FCButtonStyle(kind: .ghost, textColor: Theme.text)).padding(.top, 18)
            }
        }
    }
}

struct StatusCard: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        let color = model.paused ? Theme.paused : (model.state == .connected ? Theme.connected : Theme.idle)
        Card(padding: 20, tint: model.state == .connected || model.paused ? color.opacity(0.08).blendedOver(Theme.card) : Theme.card) {
            HStack(spacing: 16) {
                StatusDot(color: color, size: 10)
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.state == .unreachable ? "Not connected" : model.statusTitle).font(.system(size: 17, weight: .semibold)).foregroundColor(Theme.text)
                    Text("\(model.deviceCountText) on your local network").font(.system(size: 14)).foregroundColor(Theme.text.opacity(0.9))
                }
                Spacer()
                if model.paused || model.connectedCount > 0 {
                    Button { model.setPaused(!model.paused) } label: {
                        Label(model.paused ? "Resume sync" : "Pause sync", systemImage: model.paused ? "play.fill" : "pause")
                    }
                    .buttonStyle(FCButtonStyle(kind: model.paused ? .primary : .outline, textColor: model.paused ? nil : Theme.accent))
                }
            }
        }
    }
}

extension Color {
    /// Approximates an alpha tint on top of a solid background for card fills.
    func blendedOver(_ background: Color) -> Color {
        let a = NSColor(self).usingColorSpace(.sRGB) ?? .black, b = NSColor(background).usingColorSpace(.sRGB) ?? .black
        let t = a.alphaComponent
        return Color(.sRGB, red: a.redComponent * t + b.redComponent * (1 - t), green: a.greenComponent * t + b.greenComponent * (1 - t), blue: a.blueComponent * t + b.blueComponent * (1 - t))
    }
}

struct RecentClips: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        if model.historyError != nil {
            EmptyState(title: "Clipboard history could not be read", detail: HistoryStore.failure)
        } else if !model.settings.history.save {
            EmptyState(title: "Clipboard history is off", detail: "Enable Save history in Settings to keep recent clips.")
        } else if model.history.isEmpty {
            EmptyState(title: "No recent clipboard items", detail: "Copied and received text will appear here.")
        } else {
            VStack(spacing: 10) { ForEach(model.history.prefix(3)) { HistoryRow(entry: $0, compact: true) } }
        }
    }
}

// MARK: Devices

struct DevicesView: View {
    @EnvironmentObject var model: AppModel
    @State private var addingDevice = false
    var body: some View {
        PageScaffold(title: "Devices") {
            if model.devices.isEmpty {
                Card {
                    Text("Pair your first device").title()
                    PairingSteps().padding(.top, 14)
                    PairingPanel(showHeader: false)
                }
            } else {
                ForEach(model.devices, id: \.id) { DeviceCard(device: $0) }
                Text("Replacing your phone? Forget the old device, then pair your new phone.").font(.system(size: 13.5)).foregroundColor(Theme.text.opacity(0.9))
                if addingDevice || model.pairingActive {
                    Card {
                        HStack { Text("Add a device").title(); Spacer(); Button("Close") { addingDevice = false; model.cancelPairing() }.buttonStyle(FCButtonStyle(kind: .secondary, compact: true)) }
                        PairingSteps().padding(.top, 12)
                        PairingPanel(showHeader: false)
                    }
                } else {
                    HStack(spacing: 16) {
                        Image(systemName: "plus").font(.system(size: 16)).foregroundColor(Theme.accent)
                            .frame(width: 40, height: 40).background(Circle().fill(Theme.raised))
                        Text("Link another phone to start syncing").font(.system(size: 15)).foregroundColor(Theme.text)
                        Spacer()
                        Button("Add device") { addingDevice = true; model.beginPairing() }.buttonStyle(FCButtonStyle(kind: .secondary))
                    }
                    .padding(.horizontal, 22).padding(.vertical, 10)
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                }
            }
        }
    }
}

struct PairingSteps: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("1   Open FerryClip on your phone")
            Text("2   Tap Add a PC")
            Text("3   Enter the six-digit code")
        }
        .font(.system(size: 14)).foregroundColor(Theme.text.opacity(0.9))
    }
}

struct DeviceCard: View {
    @EnvironmentObject var model: AppModel
    let device: SyncServer.Phone
    var body: some View {
        Card {
            HStack(spacing: 14) {
                Image(systemName: "iphone").font(.system(size: 22)).foregroundColor(Theme.text)
                    .frame(width: 48, height: 48).background(RoundedRectangle(cornerRadius: 9).fill(Theme.raised))
                VStack(alignment: .leading, spacing: 5) {
                    Text(device.name).font(.system(size: 23, weight: .medium)).foregroundColor(Theme.text)
                    HStack(spacing: 7) {
                        StatusDot(color: device.connected ? Theme.connected : Theme.idle, size: 8)
                        Text(device.connected ? "Connected · \(TimeText.format(device.since))" : "Not connected · Last seen \(TimeText.format(device.last))")
                            .font(.system(size: 14, weight: .medium)).foregroundColor(device.connected ? Theme.connected : Theme.muted)
                    }
                }
                Spacer()
                Text("Sync").font(.system(size: 15)).foregroundColor(Theme.text)
                Toggle(isOn: Binding(get: { !device.paused }, set: { model.setDeviceSync(device.id, $0) })) { EmptyView() }.toggleStyle(FCToggleStyle())
                PopupMenuButton(items: [("Rename", false, { model.rename(device) }), ("Forget device", false, { model.forget(device) })]) {
                    Image(systemName: "ellipsis").font(.system(size: 16, weight: .bold)).foregroundColor(Theme.text)
                        .frame(width: 44, height: 40).background(RoundedRectangle(cornerRadius: 8).fill(Theme.raised))
                }
                .help("More options for \(device.name)")
                .padding(.leading, 18)
            }
            Rectangle().fill(Theme.line).frame(height: 1).padding(.vertical, 20)
            Text("Connection details").font(.system(size: 16, weight: .semibold)).foregroundColor(Theme.text)
            HStack(spacing: 0) {
                detail("IP address", device.address ?? "Not available")
                Rectangle().fill(Theme.line).frame(width: 1)
                detail(device.connected ? "Connected since" : "Last seen", TimeText.format(device.connected ? device.since : device.last), help: TimeText.full(device.connected ? device.since : device.last))
                Rectangle().fill(Theme.line).frame(width: 1)
                detail("Network", "Local network", icon: "wifi")
            }
            .fixedSize(horizontal: false, vertical: true)
            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.base.opacity(0.35)))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.line))
            .padding(.top, 14)
        }
    }

    func detail(_ label: String, _ value: String, icon: String? = nil, help: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.system(size: 13)).foregroundColor(Theme.text.opacity(0.85))
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.system(size: 13)).foregroundColor(Theme.muted) }
                Text(value).font(.system(size: 16)).foregroundColor(Theme.text).textSelection(.enabled)
            }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .help(help ?? "")
    }
}
