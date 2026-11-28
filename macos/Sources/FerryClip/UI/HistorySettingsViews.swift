import SwiftUI
import FerryClipCore

struct HistoryView: View {
    @EnvironmentObject var model: AppModel
    enum Filter { case all, mac, phone }
    @State private var query = ""
    @State private var filter: Filter = .all
    @State private var dateFilter: HistoryDateFilter = .any
    @State private var customFrom = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
    @State private var customTo = Date()
    @State private var pinnedOnly = false
    @FocusState private var searchFocused: Bool

    var counts: (all: Int, mac: Int, phone: Int) {
        (model.history.count, model.history.filter { !$0.fromPhone }.count, model.history.filter(\.fromPhone).count)
    }

    var filtered: [HistoryEntry] {
        model.history.filter { e in
            (filter == .all || (filter == .phone) == e.fromPhone)
                && (!pinnedOnly || e.pinned)
                && dateFilter.contains(e.at)
                && (query.isEmpty || (!e.sensitive && e.text.localizedCaseInsensitiveContains(query)))
        }
    }

    var groups: [(String, [HistoryEntry])] {
        let cal = Calendar.current
        var pinned: [HistoryEntry] = [], today: [HistoryEntry] = [], yesterday: [HistoryEntry] = [], earlier: [HistoryEntry] = []
        for e in filtered {
            if e.pinned { pinned.append(e) } else if cal.isDateInToday(e.at) { today.append(e) } else if cal.isDateInYesterday(e.at) { yesterday.append(e) } else { earlier.append(e) }
        }
        return [("Pinned", pinned), ("Today", today), ("Yesterday", yesterday), ("Earlier", earlier)].filter { !$0.1.isEmpty }
    }

    enum Row: Identifiable {
        case header(String), clip(HistoryEntry)
        var id: String {
            switch self { case .header(let t): return "h:" + t; case .clip(let e): return "c:\(e.id)" }
        }
    }
    var filtersActive: Bool { filter != .all || dateFilter != .any || pinnedOnly || !query.isEmpty }

    func clearFilters() { filter = .all; dateFilter = .any; pinnedOnly = false; query = "" }

    var rows: [Row] { groups.flatMap { [Row.header($0.0)] + $0.1.map(Row.clip) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("History").font(.system(size: 32, weight: .semibold)).foregroundColor(Theme.text).padding(.bottom, 34)
            HStack(spacing: 10) {
                HStack {
                    TextField("", text: $query, prompt: Text("Search clipboard…  ⌘F").foregroundColor(Theme.text.opacity(0.85)))
                        .textFieldStyle(.plain).font(.system(size: 15)).foregroundColor(Theme.text).focused($searchFocused)
                    if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundColor(Theme.muted) }.buttonStyle(.plain) }
                }
                .padding(.horizontal, 14).frame(height: 44)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.raised))
                chip("All (\(counts.all))", .all)
                chip("From Mac (\(counts.mac))", .mac)
                chip("From phone (\(counts.phone))", .phone)
            }
            filterBar.padding(.top, 12)
            content.padding(.top, 18)
            Rectangle().fill(Theme.line).frame(height: 1)
            HStack {
                Text((filtersActive ? "\(filtered.count) shown · " : "") + "\(model.history.count) of \(model.settings.history.limit) items")
                    .font(.system(size: 15)).foregroundColor(Theme.text.opacity(0.9))
                Spacer()
                Button("Clear history") { model.confirmClearHistory() }.buttonStyle(FCButtonStyle(kind: .ghost, textColor: Theme.danger))
                    .disabled(model.history.isEmpty)
            }
            .padding(.top, 18)
        }
        .padding(.horizontal, 48).padding(.top, 36).padding(.bottom, 28)
        .frame(maxWidth: 1300).frame(maxWidth: .infinity)
        .onChange(of: model.historySearchRequest) { _ in searchFocused = true }
    }

    @ViewBuilder var content: some View {
        if model.historyError != nil {
            centered("History is unavailable", HistoryStore.failure)
        } else if model.history.isEmpty && !model.settings.history.save {
            centered("Clipboard history is off", "Turn on history to save new clips. Existing clips are kept.")
        } else if model.history.isEmpty {
            centered("No clipboard history yet", "Text you copy on your Mac or receive from your phone will appear here.")
        } else if filtered.isEmpty {
            centered("No results", "No clips match these filters. Try another date range or search.") {
                Button("Clear filters", action: clearFilters).buttonStyle(FCButtonStyle(kind: .secondary)).padding(.top, 8)
            }
        } else {
            ScrollView {
                // One flat list with stable ids. Nested ForEach groups left stale rows behind when a clip moved
                // between "Pinned" and "Today" (the pin icon showed the old state).
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(rows) { row in
                        switch row {
                        case .header(let title):
                            Text(title).font(.system(size: 15, weight: .semibold)).foregroundColor(Theme.text).padding(.top, 4)
                        case .clip(let entry):
                            HistoryRow(entry: entry).id("\(entry.id)-\(entry.pinned)")
                        }
                    }
                }
                .padding(.bottom, 16)
            }
        }
    }

    var filterBar: some View {
        HStack(spacing: 10) {
            PopupMenuButton(items: (HistoryDateFilter.presets.map { preset in (preset.title, preset == dateFilter, { dateFilter = preset }) })
                            + [("Custom range…", dateFilter.isCustom, { dateFilter = .custom(from: customFrom, to: customTo) })]) {
                HStack(spacing: 8) {
                    Image(systemName: "calendar").font(.system(size: 14))
                    Text(dateFilter.title).font(.system(size: 14.5)).lineLimit(1).fixedSize()
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold))
                }
                .foregroundColor(dateFilter == .any ? Theme.text : Theme.accent)
                .padding(.horizontal, 14).frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.raised))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(dateFilter == .any ? .clear : Theme.accent))
            }
            .help("Filter by date")
            if dateFilter.isCustom {
                Text("From").font(.system(size: 14)).foregroundColor(Theme.muted)
                DatePicker("From", selection: Binding(get: { customFrom }, set: { customFrom = $0; dateFilter = .custom(from: $0, to: customTo) }), displayedComponents: .date)
                    .labelsHidden().datePickerStyle(.field).fixedSize()
                Text("to").font(.system(size: 14)).foregroundColor(Theme.muted)
                DatePicker("To", selection: Binding(get: { customTo }, set: { customTo = $0; dateFilter = .custom(from: customFrom, to: $0) }), displayedComponents: .date)
                    .labelsHidden().datePickerStyle(.field).fixedSize()
            }
            Button { pinnedOnly.toggle() } label: {
                HStack(spacing: 7) {
                    Image(systemName: pinnedOnly ? "pin.fill" : "pin").font(.system(size: 13))
                    Text("Pinned only").font(.system(size: 14.5))
                }
                .foregroundColor(pinnedOnly ? Theme.accent : Theme.text)
                .padding(.horizontal, 14).frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.raised))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(pinnedOnly ? Theme.accent : .clear))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Spacer()
            if filtersActive {
                Button("Clear filters", action: clearFilters).buttonStyle(FCButtonStyle(kind: .ghost, compact: true))
            }
        }
    }

    func centered<Extra: View>(_ title: String, _ detail: String, @ViewBuilder extra: () -> Extra = { EmptyView() }) -> some View {
        VStack(spacing: 10) {
            Spacer()
            Text(title).font(.system(size: 24, weight: .semibold)).foregroundColor(Theme.text)
            Text(detail).font(.system(size: 15)).foregroundColor(Theme.text.opacity(0.9)).multilineTextAlignment(.center).frame(maxWidth: 520)
            extra()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    func chip(_ title: String, _ value: Filter) -> some View {
        Button { filter = value } label: {
            Text(title).font(.system(size: 15)).foregroundColor(filter == value ? Theme.accent : Theme.text)
                .padding(.horizontal, 14).frame(height: 44)
                .background(RoundedRectangle(cornerRadius: 8).fill(filter == value ? Theme.raised.opacity(0.4) : Theme.raised))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(filter == value ? Theme.accent : .clear))
        }
        .buttonStyle(.plain)
    }
}

struct HistoryRow: View {
    @EnvironmentObject var model: AppModel
    let entry: HistoryEntry
    var compact = false
    @State private var expanded = false
    @State private var revealed = false

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Group {
                    if entry.sensitive && !revealed {
                        Text("•••••••• (sensitive)").foregroundColor(Theme.muted)
                    } else {
                        Text(entry.text).lineLimit(expanded ? nil : 2).foregroundColor(Theme.text).textSelection(.enabled)
                    }
                }
                .font(.system(size: 15.5))
                Text(TimeText.format(entry.at)).font(.system(size: 13.5)).foregroundColor(Theme.text.opacity(0.85)).help(TimeText.full(entry.at))
            }
            .contentShape(Rectangle())
            .onTapGesture { if entry.text.count > 140 || entry.text.contains("\n") { expanded.toggle() } }
            Spacer(minLength: 16)
            Text(entry.fromPhone ? "From phone" : "From Mac")
                .font(.system(size: 13.5)).foregroundColor(entry.fromPhone ? Theme.phoneBadgeText : Theme.accent)
                .padding(.horizontal, 8).padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 4).fill(entry.fromPhone ? Theme.phoneBadge : Theme.macBadge))
            if entry.sensitive {
                IconButton(systemName: revealed ? "eye.slash" : "eye", help: revealed ? "Hide sensitive clip" : "Reveal sensitive clip for 10 seconds") {
                    revealed.toggle()
                    if revealed { DispatchQueue.main.asyncAfter(deadline: .now() + 10) { revealed = false } }
                }
            }
            IconButton(systemName: "doc.on.doc", help: "Copy clip", bordered: true) { model.copyClip(entry) }
            if !compact {
                IconButton(systemName: entry.pinned ? "pin.fill" : "pin", help: entry.pinned ? "Unpin clip" : "Pin clip", active: entry.pinned) { model.pin(entry) }
                IconButton(systemName: "trash", help: "Delete clip") { model.delete(entry) }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 8).fill(compact ? Theme.raised.opacity(0.35) : Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line.opacity(0.7)))
    }
}

// MARK: Settings

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @State private var showFirewall = false

    var body: some View {
        PageScaffold(title: "Settings") {
            section("General", "Manage startup and window behavior") {
                toggleRow("power", "Open at login", "Starts FerryClip quietly in the menu bar using macOS Login Items.",
                          Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
                divider
                toggleRow("menubar.arrow.down.rectangle", "Close to menu bar", "Keep FerryClip running when its window is closed.",
                          Binding(get: { model.settings.closeToMenuBar }, set: { v in model.update { $0.closeToMenuBar = v } }))
            }
            section("Sync", "Control clipboard synchronization") {
                toggleRow("doc.on.clipboard", "Auto-copy received clips", "Apply incoming text to the Mac clipboard automatically.",
                          Binding(get: { model.settings.autoCopyReceived }, set: { v in model.update { $0.autoCopyReceived = v } }))
                divider
                toggleRow("pause", "Pause syncing", "Temporarily stop clipboard sync with all devices",
                          Binding(get: { model.paused }, set: { model.setPaused($0) }))
            }
            section("Clipboard history", "Choose what is saved and for how long") {
                toggleRow("clock.arrow.circlepath", "Save clipboard history", "Store encrypted clipboard text on this Mac.",
                          Binding(get: { model.settings.history.save }, set: { v in model.update { $0.history.save = v } }))
                divider
                row("square.stack.3d.up", "History limit", "Keep up to this many saved clips.") {
                    picker(Binding(get: { model.settings.history.limit }, set: { v in model.update { $0.history.limit = v } }),
                           [(50, "50 items"), (100, "100 items"), (500, "500 items")])
                }
                divider
                row("timer", "Auto-delete", "Remove saved clips after the selected period.") {
                    picker(Binding(get: { model.settings.history.retentionHours }, set: { v in model.update { $0.history.retentionHours = v } }),
                           [(0, "Never"), (24, "After 24 hours"), (168, "After 7 days")])
                }
                divider
                row("trash", "Clear history", "Remove saved clips after confirmation; pinned clips stay.", iconColor: Theme.danger) {
                    Button("Clear history") { model.confirmClearHistory() }.buttonStyle(FCButtonStyle(kind: .danger))
                }
            }
            section("Privacy & security", "Control what is saved and how it travels") {
                toggleRow("checkmark.shield", "Skip sensitive clips", "Exclude recognized sensitive text (codes, card numbers, password-manager copies) from saved clipboard history.",
                          Binding(get: { model.settings.history.skipSensitive }, set: { v in model.update { $0.history.skipSensitive = v } }))
                divider
                row("lock", "Encrypted, local-only transport", "FerryClip uses mutually authenticated TLS 1.3 on your local network; clipboard text is not routed through a cloud service.") { EmptyView() }
            }
            section("Network", "Connection and troubleshooting options") {
                row("shield", "Firewall & troubleshooting", "Connection help for private local networks.") {
                    Button(showFirewall ? "Hide firewall help" : "Show firewall help") { showFirewall.toggle() }.buttonStyle(FCButtonStyle(kind: .secondary))
                }
                if showFirewall {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("If your phone can’t find this Mac: allow FerryClip in System Settings → Privacy & Security → Local Network, and if the macOS firewall is on, allow incoming connections for FerryClip (TCP port \(SyncServer.defaultPort)). Keep both devices on the same local network, then retry pairing.")
                            .font(.system(size: 13.5)).foregroundColor(Theme.text.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 10) {
                            Button("Open Local Network settings") { Links.open("x-apple.systempreferences:com.apple.preference.security?Privacy_LocalNetwork") }.buttonStyle(FCButtonStyle(kind: .secondary, compact: true))
                            Button("Open Firewall settings") { Links.open("x-apple.systempreferences:com.apple.Network-Settings.extension?Firewall") }.buttonStyle(FCButtonStyle(kind: .secondary, compact: true))
                            Button("Open troubleshooting guide") { Links.open(Links.docs + "#troubleshooting") }.buttonStyle(FCButtonStyle(kind: .secondary, compact: true))
                            Button("Open log folder") { NSWorkspace.shared.open(Log.shared.folder) }.buttonStyle(FCButtonStyle(kind: .secondary, compact: true))
                        }
                    }
                    .padding(.leading, 40).padding(.top, 12)
                }
            }
            section("Updates", "Check FerryClip version and releases") {
                row("info.circle", "FerryClip version", "Installed version \(AppModel.version)") {
                    Button("View latest release") { Links.open(Links.github + "/releases/latest") }.buttonStyle(FCButtonStyle(kind: .secondary))
                }
            }
        }
    }

    var divider: some View { Rectangle().fill(Theme.line).frame(height: 1).padding(.vertical, 2) }

    func section<C: View>(_ title: String, _ subtitle: String, @ViewBuilder _ content: () -> C) -> some View {
        Card {
            Text(title).title()
            Text(subtitle).body().padding(.top, 6).padding(.bottom, 14)
            VStack(alignment: .leading, spacing: 0) { content() }
        }
    }

    func row<Trailing: View>(_ icon: String, _ title: String, _ detail: String, iconColor: Color = Theme.muted, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon).font(.system(size: 17)).foregroundColor(iconColor).frame(width: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 15.5, weight: .medium)).foregroundColor(Theme.text)
                Text(detail).font(.system(size: 14)).foregroundColor(Theme.text.opacity(0.88)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 20)
            trailing()
        }
        .padding(.vertical, 14)
    }

    func toggleRow(_ icon: String, _ title: String, _ detail: String, _ binding: Binding<Bool>) -> some View {
        // Clicking anywhere on the row flips the switch, like macOS System Settings rows.
        row(icon, title, detail) { Toggle(isOn: binding) { EmptyView() }.toggleStyle(FCToggleStyle()) }
            .contentShape(Rectangle())
            .onTapGesture { binding.wrappedValue.toggle() }
    }

    func picker(_ selection: Binding<Int>, _ options: [(Int, String)]) -> some View {
        PopupMenuButton(items: options.map { option in (option.1, option.0 == selection.wrappedValue, { selection.wrappedValue = option.0 }) }) {
            HStack(spacing: 30) {
                Text(options.first { $0.0 == selection.wrappedValue }?.1 ?? "").font(.system(size: 15)).foregroundColor(Theme.text)
                Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.text)
            }
            .padding(.horizontal, 16).frame(height: 40)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.raised))
        }
        .fixedSize()
    }
}
