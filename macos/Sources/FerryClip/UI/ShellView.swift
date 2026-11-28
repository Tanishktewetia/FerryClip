import SwiftUI
import FerryClipCore

struct RootView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        ZStack {
            Theme.base.ignoresSafeArea()
            if model.showOnboarding { OnboardingView() } else { ShellView() }
            ToastOverlay()
            if let dialog = model.dialog { DialogOverlay(dialog: dialog) }
        }
        .preferredColorScheme(.dark)
        .frame(minWidth: 960, minHeight: 640)
    }
}

struct ShellView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        HStack(spacing: 0) {
            Sidebar().frame(width: 280)
            Group {
                switch model.page {
                case .dashboard: DashboardView()
                case .devices: DevicesView()
                case .history: HistoryView()
                case .settings: SettingsView()
                case .help: HelpView()
                case .about: AboutView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.content)
        }
    }
}

struct Sidebar: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                LogoView(size: 46)
                Text("FerryClip").font(.system(size: 26, weight: .semibold)).foregroundColor(Theme.text)
            }
            .padding(.leading, 20).padding(.top, 42).padding(.bottom, 44)

            VStack(spacing: 8) {
                ForEach(Page.allCases) { page in NavItem(page: page) }
            }
            .padding(.horizontal, 20)

            Spacer()
            Rectangle().fill(Theme.line).frame(height: 1).padding(.horizontal, 20)
            HStack(alignment: .top, spacing: 14) {
                StatusDot(color: model.statusColor).padding(.top, 13).padding(.leading, 6)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.statusTitle).font(.system(size: 16, weight: .medium)).foregroundColor(model.state == .noDevices ? Theme.muted : model.statusColor)
                    Text(model.deviceCountText).font(.system(size: 12)).foregroundColor(Theme.muted)
                    Button { Links.open(Links.site) } label: {
                        Text("v\(AppModel.version) - ferryclip.app ↗").font(.system(size: 13)).foregroundColor(Theme.muted)
                    }
                    .buttonStyle(.plain).padding(.top, 12)
                }
            }
            .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 32)
        }
        .frame(maxHeight: .infinity)
        .background(Theme.surface)
    }
}

struct NavItem: View {
    @EnvironmentObject var model: AppModel
    let page: Page
    @State private var hover = false
    var selected: Bool { model.page == page }
    var body: some View {
        Button { model.page = page } label: {
            HStack(spacing: 14) {
                Image(systemName: page.icon).font(.system(size: 18)).frame(width: 26)
                Text(page.rawValue).font(.system(size: 16))
                Spacer()
            }
            .foregroundColor(selected ? Theme.accent : Theme.text)
            .padding(.horizontal, 14).frame(height: 46)
            .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Theme.raised : (hover ? Theme.raised.opacity(0.5) : .clear)))
            .overlay(alignment: .leading) {
                if selected { RoundedRectangle(cornerRadius: 2).fill(Theme.accent).frame(width: 3, height: 22).padding(.leading, 6) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

// MARK: Overlays

struct ToastOverlay: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        VStack {
            Spacer()
            if let toast = model.toast {
                HStack(spacing: 16) {
                    Text(toast.text).font(.system(size: 14)).foregroundColor(Theme.text)
                    if let action = toast.actionLabel {
                        Button(action) { model.runToastAction() }.buttonStyle(FCButtonStyle(kind: .ghost))
                    }
                    Button { model.toast = nil } label: { Image(systemName: "xmark").font(.system(size: 11)).foregroundColor(Theme.muted) }.buttonStyle(.plain)
                }
                .padding(.horizontal, 20).padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.raised))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.line))
                .shadow(color: .black.opacity(0.35), radius: 16, y: 6)
                .padding(.bottom, 28)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(toast.id)
            }
        }
        .animation(.easeOut(duration: 0.18), value: model.toast)
        .allowsHitTesting(model.toast != nil)
    }
}

struct DialogOverlay: View {
    @EnvironmentObject var model: AppModel
    let dialog: ConfirmDialog
    @State private var option = false
    @State private var text = ""
    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea().onTapGesture { model.dialog = nil }
            VStack(alignment: .leading, spacing: 14) {
                Text(dialog.title).font(.system(size: 21, weight: .semibold)).foregroundColor(Theme.text)
                Text(dialog.message).font(.system(size: 14.5)).foregroundColor(Theme.text.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
                if dialog.textField != nil {
                    TextField("", text: $text)
                        .textFieldStyle(.plain).font(.system(size: 14.5)).foregroundColor(Theme.text)
                        .padding(10).background(RoundedRectangle(cornerRadius: 7).fill(Theme.raised))
                        .onSubmit(confirm)
                }
                HStack(spacing: 10) {
                    if let label = dialog.optionLabel {
                        Toggle(isOn: $option) { EmptyView() }.toggleStyle(FCToggleStyle())
                        Text(label).font(.system(size: 14.5)).foregroundColor(Theme.text)
                    }
                    Spacer()
                    Button("Cancel") { model.dialog = nil }.buttonStyle(FCButtonStyle(kind: .secondary)).keyboardShortcut(.cancelAction)
                    Button(dialog.confirmLabel, action: confirm)
                        .buttonStyle(FCButtonStyle(kind: dialog.destructive ? .secondary : .primary, textColor: dialog.destructive ? Theme.danger : nil))
                        .keyboardShortcut(.defaultAction)
                }
                .padding(.top, 10)
            }
            .padding(26)
            .frame(width: 520)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line))
            .shadow(color: .black.opacity(0.5), radius: 30, y: 10)
        }
        .onAppear { text = dialog.textField ?? "" }
    }
    func confirm() {
        model.dialog = nil
        dialog.onConfirm(option, text)
    }
}

// MARK: Shared pieces

/// "Pair a new device" card body, shared by the Dashboard, Devices and onboarding (mirrors `PairingPanel.xaml`).
struct PairingPanel: View {
    @EnvironmentObject var model: AppModel
    var showHeader = true
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(alignment: .leading, spacing: 0) {
                if showHeader {
                    Text("Pair a new device").title()
                    Text("Create a one-time code to connect your phone").body().padding(.top, 6)
                }
                if model.pairingActive, let code = model.pairingCode, let deadline = model.pairingDeadline {
                    HStack(spacing: 14) {
                        Text("\(code.prefix(3)) \(code.suffix(3))")
                            .font(.system(size: 46, weight: .regular, design: .monospaced)).foregroundColor(Theme.text)
                            .textSelection(.enabled)
                        Button("Copy") { model.copyPairingCode() }.buttonStyle(FCButtonStyle(kind: .secondary))
                    }
                    .padding(.top, 14)
                    let left = max(0, Int(deadline.timeIntervalSince(context.date).rounded(.up)))
                    Text(String(format: "Expires in %02d:%02d", left / 60, left % 60)).font(.system(size: 14)).foregroundColor(Theme.text.opacity(0.9)).padding(.top, 8)
                    Button("Regenerate") { model.beginPairing() }.buttonStyle(FCButtonStyle(kind: .secondary)).padding(.top, 16)
                    Text("Enter the code on your phone to start syncing.").font(.system(size: 14.5)).foregroundColor(Theme.text.opacity(0.9)).padding(.top, 18)
                } else {
                    if model.lastCodeExpired {
                        Text("Last code expired").font(.system(size: 13)).foregroundColor(Theme.paused).padding(.top, 14)
                    }
                    Button("Generate code") { model.beginPairing() }.buttonStyle(FCButtonStyle(kind: .primary)).padding(.top, model.lastCodeExpired ? 10 : 26)
                }
            }
        }
    }
}

struct DeviceRow: View {
    @EnvironmentObject var model: AppModel
    let device: SyncServer.Phone
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "iphone").font(.system(size: 18)).foregroundColor(Theme.text)
                .frame(width: 40, height: 40).background(RoundedRectangle(cornerRadius: 8).fill(Theme.raised))
            VStack(alignment: .leading, spacing: 3) {
                Text(device.name).font(.system(size: 15.5, weight: .medium)).foregroundColor(Theme.text)
                HStack(spacing: 0) {
                    Text(device.connected ? "Connected" : "Not connected").foregroundColor(device.connected ? Theme.connected : Theme.muted)
                    Text(" · " + TimeText.format(device.last ?? device.since)).foregroundColor(Theme.text.opacity(0.85))
                }
                .font(.system(size: 13)).help(TimeText.full(device.last ?? device.since))
            }
            Spacer()
            Button { model.page = .devices } label: { Image(systemName: "chevron.right").foregroundColor(Theme.muted).padding(8).contentShape(Rectangle()) }.buttonStyle(.plain)
            Toggle(isOn: Binding(get: { !device.paused }, set: { model.setDeviceSync(device.id, $0) })) { EmptyView() }
                .toggleStyle(FCToggleStyle()).help("Enable or pause sync for \(device.name)")
        }
    }
}

struct EmptyState: View {
    var title: String
    var detail: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 15.5, weight: .medium)).foregroundColor(Theme.text)
            Text(detail).font(.system(size: 14.5)).foregroundColor(Theme.text.opacity(0.85))
        }
    }
}
