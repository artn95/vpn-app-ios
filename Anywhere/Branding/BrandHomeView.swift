//
//  BrandHomeView.swift
//
//  Main screen of CrackX3: service logo and name, a large connect button,
//  the selected server and the subscription with renew buttons.
//

import SwiftUI
import NetworkExtension
import AnywhereCore
import AnywhereData

struct BrandHomeView: View {
    @Environment(Operations.self) private var operations
    @Environment(TunnelController.self) private var tunnelController
    @Environment(ProxySelection.self) private var proxySelection
    @Environment(LatencyCenter.self) private var latencyCenter
    @Environment(ConfigurationStore.self) private var configurationStore
    @Environment(ChainStore.self) private var chainStore
    @Environment(GroupStore.self) private var groupStore
    @Environment(SubscriptionStore.self) private var subscriptionStore

    @State private var showingProxiesView = false
    @State private var showingAddSheet = false
    @State private var showingManualAddSheet = false
    @State private var wasStarting = false
    /// Set right on tap, before iOS reports "connecting", so the button
    /// shows progress at once and ignores repeated taps.
    @State private var isStarting = false
    @State private var startingTask: Task<Void, Never>?
    @AppStorage(AutoSelect.storageKey) private var autoSelectId = ""
    /// Cards the user folded or unfolded by hand (id -> folded).
    @State private var foldOverrides: [UUID: Bool] = [:]

    // MARK: - State

    private var provider: ServiceProvider? {
        ProviderBranding.activeProvider(
            subscriptions: subscriptionStore.subscriptions,
            selected: proxySelection.selectedConfiguration
        )
    }

    private var brand: BrandIdentity { BrandIdentity(provider: provider) }

    private var tint: Color { provider?.tintColor ?? Color(red: 0.23, green: 0.56, blue: 1.0) }

    private var subscription: Subscription? {
        if let id = proxySelection.selectedConfiguration?.subscriptionId,
           let match = subscriptionStore.subscriptions.first(where: { $0.id == id }) {
            return match
        }
        return subscriptionStore.subscriptions.first
    }

    /// With several subscriptions the active one is open and the others
    /// are folded, unless the user opened or folded a card by hand.
    private func isFolded(_ item: Subscription) -> Bool {
        foldOverrides[item.id] ?? (item.id != subscription?.id)
    }

    private var isConnected: Bool { tunnelController.rawStatus == .connected }
    private var isTransitioning: Bool { tunnelController.rawStatus.isTransitioning }
    private var hasServers: Bool { configurationStore.hasConfigurations }

    private var isButtonDisabled: Bool {
        guard configurationStore.isLoaded else { return true }
        if !hasServers { return false } // opens "add subscription"
        return isTransitioning
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            background

            ScrollView {
                VStack(spacing: 16) {
                    header
                    connectSection
                    if subscriptionStore.subscriptions.isEmpty {
                        emptyPanel
                    } else {
                        let all = subscriptionStore.subscriptions
                        ForEach(all) { item in
                            SubscriptionPanel(
                                subscription: item,
                                tint: item.provider?.tintColor ?? tint,
                                isFoldable: all.count > 1,
                                isFolded: all.count > 1 && isFolded(item)
                            ) {
                                withAnimation(.snappy) {
                                    foldOverrides[item.id] = !isFolded(item)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)

                Text("CrackX3 \(Self.appVersion)")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.3))
                    .padding(.bottom, 20)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .animation(.snappy, value: isConnected)
        .animation(.snappy, value: brand)
        .sheet(isPresented: $showingProxiesView) {
            ProxiesView()
                .environment(operations)
                .environment(proxySelection)
                .environment(latencyCenter)
                .environment(configurationStore)
                .environment(chainStore)
                .environment(groupStore)
                .environment(subscriptionStore)
        }
        .sheet(isPresented: $showingAddSheet) {
            DynamicSheet(animation: .snappy(duration: 0.3, extraBounce: 0)) {
                AddProxyView(showingManualAddSheet: $showingManualAddSheet)
                    .environment(operations)
            }
        }
        .onChange(of: tunnelController.rawStatus) { _, new in
            switch new {
            case .connecting, .reasserting:
                wasStarting = true
            case .connected:
                wasStarting = false
                isStarting = false
            case .disconnected, .invalid:
                if wasStarting { isStarting = false }
                if wasStarting {
                    wasStarting = false
                    Task { await showLastDisconnectReason() }
                }
            default:
                break
            }
        }
        .onChange(of: tunnelController.startError) { _, error in
            if error != nil { isStarting = false }
        }
        .alert("VPN Error", isPresented: Binding(
            get: { tunnelController.startError != nil },
            set: { if !$0 { tunnelController.startError = nil } }
        )) {
            Button("OK") { tunnelController.startError = nil }
        } message: {
            Text(tunnelController.startError ?? "")
        }
    }

    private func beginStarting() {
        isStarting = true
        startingTask?.cancel()
        startingTask = Task {
            // Safety net: never stay in "starting" for more than 20 s.
            try? await Task.sleep(for: .seconds(20))
            if !Task.isCancelled { isStarting = false }
        }
    }

    /// The VPN service did not answer at launch: ask it again and say why.
    private func diagnoseVPNUnavailable() async {
        let result = await withTaskGroup(of: String?.self) { group in
            group.addTask {
                do {
                    _ = try await NETunnelProviderManager.loadAllFromPreferences()
                    return nil
                } catch {
                    let nsError = error as NSError
                    return "\(nsError.localizedDescription) (\(nsError.domain) \(nsError.code))"
                }
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(6))
                return String(localized: "iOS VPN service does not respond.")
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        if tunnelController.isManagerReady {
            operations.tunnel.toggle()
            return
        }
        tunnelController.startError = String(localized: "VPN is not available for this copy of the app. Its signature probably lacks the Network Extension permission.") + "\n\n" + (result ?? String(localized: "iOS VPN service did not finish loading."))
    }

    /// Shows why the system stopped the tunnel while it was starting.
    private func showLastDisconnectReason() async {
        guard let managers = try? await NETunnelProviderManager.loadAllFromPreferences(),
              let manager = managers.first else { return }
        do {
            try await manager.connection.fetchLastDisconnectError()
            tunnelController.startError = String(localized: "The VPN stopped right after starting.")
                + "\n\nApp Group: \(AWCore.Identifier.appGroupSuite)\nExtension: \(AWCore.Identifier.providerBundle)"
        } catch {
            let nsError = error as NSError
            var text = "\(nsError.localizedDescription) (\(nsError.domain) \(nsError.code))"
            if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError {
                text += "\n\(underlying.localizedDescription) (\(underlying.domain) \(underlying.code))"
            }
            tunnelController.startError = text
                + "\n\nApp Group: \(AWCore.Identifier.appGroupSuite)\nExtension: \(AWCore.Identifier.providerBundle)"
        }
    }

    static var appVersion: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    // MARK: - Background

    private var background: some View {
        ZStack {
            SiteTheme.background
            RadialGradient(
                colors: [tint.opacity(isConnected ? 0.35 : 0.16), .clear],
                center: UnitPoint(x: 0.5, y: 0.2),
                startRadius: 10, endRadius: 380
            )
        }
        .ignoresSafeArea()
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            Image(brand.logoImageName)
                .resizable()
                .scaledToFit()
                .frame(width: 36, height: 36)
                .clipShape(.rect(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(SiteTheme.border))
            Text(brand.name)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
            Spacer(minLength: 0)
            Button {
                showingAddSheet = true
            } label: {
                Image(systemName: "plus")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(tint)
                    .frame(width: 38, height: 38)
                    .background(SiteTheme.card, in: .circle)
                    .overlay(Circle().stroke(SiteTheme.border))
            }
            .accessibilityLabel(Text("Add Subscription"))
        }
        .padding(.top, 8)
    }

    // MARK: - Connect

    private var connectSection: some View {
        VStack(spacing: 10) {
            ConnectButton(
                isConnected: isConnected,
                isTransitioning: isTransitioning || isStarting,
                tint: tint
            ) {
                // A second tap while it is still starting must not turn it off.
                guard !isStarting, !isTransitioning else { return }
                if hasServers, tunnelController.isManagerReady, !isConnected {
                    beginStarting()
                }
                if hasServers {
                    if tunnelController.isManagerReady {
                        if !isConnected, !isTransitioning,
                           let subscription, AutoSelect.isOn(for: subscription, storedId: autoSelectId) {
                            // Автовыбор: connect to the fastest of its servers.
                            let members = AutoSelect.members(of: subscription, in: configurationStore.configurations(for: subscription))
                            Task {
                                if let best = await AutoSelect.fastest(of: members, latencyCenter: latencyCenter) {
                                    operations.selection.select(best)
                                }
                                operations.tunnel.toggle()
                            }
                        } else {
                            operations.tunnel.toggle()
                        }
                    } else {
                        Task { await diagnoseVPNUnavailable() }
                    }
                } else {
                    showingAddSheet = true
                }
            }
            .disabled(isButtonDisabled)

            VStack(spacing: 4) {
                Text(!hasServers ? String(localized: "Add a subscription to connect")
                     : (isStarting && !isTransitioning && !isConnected) ? String(localized: "Connecting…")
                     : tunnelController.status.localizedText)
                    .font(.headline)
                    .foregroundStyle(.white)
                if isConnected {
                    Text(proxySelection.selectedConfiguration.map { ServerName($0.name).title } ?? String(localized: "Your traffic is protected"))
                        .font(.subheadline)
                        .foregroundStyle(tint)
                } else if isStarting || isTransitioning {
                    Text("Please wait")
                        .font(.subheadline)
                        .foregroundStyle(SiteTheme.textSecondary)
                } else if hasServers {
                    Text("Tap to connect")
                        .font(.subheadline)
                        .foregroundStyle(SiteTheme.textSecondary)
                }
            }
            .multilineTextAlignment(.center)
        }
    }

    // MARK: - No subscription

    private var emptyPanel: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [tint.opacity(0.45), .clear], center: .center, startRadius: 4, endRadius: 60))
                    .frame(width: 120, height: 120)
                Image(systemName: "key.horizontal.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 68, height: 68)
                    .background(
                        LinearGradient(colors: [tint, Color(red: 0.42, green: 0.36, blue: 0.95)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: .rect(cornerRadius: 22)
                    )
                    .shadow(color: tint.opacity(0.5), radius: 14, y: 6)
            }
            .frame(height: 100)

            VStack(spacing: 6) {
                Text("No subscription yet")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text("Copy the subscription link in the bot and add it here. It takes a few seconds.")
                    .font(.subheadline)
                    .foregroundStyle(SiteTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                showingAddSheet = true
            } label: {
                Label("Add Subscription", systemImage: "plus.circle.fill")
                    .font(.headline)
            }
            .buttonStyle(SitePrimaryButtonStyle(tint: SiteTheme.green))
        }
        .padding(.horizontal, 22)
        .padding(.top, 6)
        .padding(.bottom, 22)
        .frame(maxWidth: .infinity)
        .siteCard()
    }
}

// MARK: - Server name

/// Splits a leading flag emoji off a server name ("🇳🇱 Амстердам").
struct ServerName {
    let flag: String?
    let title: String

    init(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        if let first = trimmed.first,
           first.unicodeScalars.count == 2,
           first.unicodeScalars.allSatisfy({ (0x1F1E6...0x1F1FF).contains($0.value) }) {
            flag = String(first)
            title = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
        } else {
            flag = nil
            title = trimmed
        }
    }
}

// MARK: - Subscription panel

private struct SubscriptionPanel: View {
    let subscription: Subscription
    let tint: Color
    /// More than one subscription: the card can be folded to one line.
    var isFoldable = false
    var isFolded = false
    var onToggleFold: () -> Void = {}

    @Environment(Operations.self) private var operations
    @Environment(ProxySelection.self) private var proxySelection
    @Environment(LatencyCenter.self) private var latencyCenter
    @Environment(ConfigurationStore.self) private var configurationStore
    @Environment(TunnelController.self) private var tunnelController

    @State private var isRefreshing = false
    @State private var refreshError: String?
    @State private var showingDeleteConfirmation = false
    @State private var showingPingVPNAlert = false
    @State private var isPinging = false
    @State private var isAutoTesting = false
    @AppStorage(AutoSelect.storageKey) private var autoSelectId = ""

    private var provider: ServiceProvider? { subscription.provider }
    private var servers: [ProxyConfiguration] { configurationStore.configurations(for: subscription) }
    private var autoMembers: [ProxyConfiguration] { AutoSelect.members(of: subscription, in: servers) }
    private var isAuto: Bool { AutoSelect.isOn(for: subscription, storedId: autoSelectId) && !autoMembers.isEmpty }

    private var daysLeft: Int? {
        guard let expire = subscription.expire else { return nil }
        let calendar = Calendar.current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: .now), to: calendar.startOfDay(for: expire)).day
    }

    /// "22 дн. 5 ч." (or "5 ч. 12 мин." on the last day).
    private var timeLeftText: String {
        guard let expire = subscription.expire else { return "" }
        let seconds = max(0, Int(expire.timeIntervalSinceNow))
        let days = seconds / 86_400
        let hours = (seconds % 86_400) / 3_600
        let minutes = (seconds % 3_600) / 60
        if days > 0 { return String(localized: "\(days) d. \(hours) h.") }
        return String(localized: "\(hours) h. \(minutes) min.")
    }

    private var used: Int64? {
        guard subscription.upload != nil || subscription.download != nil else { return nil }
        return (subscription.upload ?? 0) + (subscription.download ?? 0)
    }

    var body: some View {
        Group {
            if isFolded {
                foldedRow
            } else {
                expandedCard
            }
        }
        .siteCard()
        .alert("Turn off the VPN for an accurate ping?", isPresented: $showingPingVPNAlert) {
            Button("Turn Off and Test") {
                Task { await pingWithVPNOff() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("While the VPN is on, the ping of servers cannot be measured exactly. The app will turn the VPN off, test all servers and turn it back on.")
        }
        .confirmationDialog(
            "Delete this subscription?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete Subscription", role: .destructive) {
                operations.subscriptions.delete(subscription)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Its servers will be removed from the app. You can add it again with the link.")
        }
        .alert("Update Failed", isPresented: Binding(
            get: { refreshError != nil },
            set: { if !$0 { refreshError = nil } }
        )) {
            Button("OK") { refreshError = nil }
        } message: {
            Text(refreshError ?? "")
        }
    }

    /// One line: logo, name, time left; tap to open.
    private var foldedRow: some View {
        Button(action: onToggleFold) {
            HStack(spacing: 12) {
                logo(size: 32)
                Text(subscription.name)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                if let daysLeft {
                    Text("· " + (daysLeft < 0 ? String(localized: "Expired") : timeLeftText))
                        .font(.subheadline)
                        .foregroundStyle(daysLeft <= 3 ? .orange : SiteTheme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.down")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(SiteTheme.textSecondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func logo(size: CGFloat) -> some View {
        Image(provider?.logoImageName ?? "Logo-AirX3")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: size * 0.27))
            .overlay(RoundedRectangle(cornerRadius: size * 0.27).stroke(SiteTheme.border))
    }

    private var expandedCard: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                titleRow
                if let announce = subscription.announce {
                    AnnounceView(text: announce, tint: tint)
                }
                if subscription.expire != nil || used != nil {
                    statsRow
                }
                if let provider {
                    HStack(spacing: 8) {
                        Link(destination: subscription.paymentURL ?? provider.renewURL) {
                            Label("Renew", systemImage: "creditcard.fill")
                        }
                        .buttonStyle(SitePrimaryButtonStyle(tint: tint))
                        Link(destination: provider.telegramBotURL) {
                            Label {
                                Text("Bot")
                            } icon: {
                                RobotIcon()
                                    .frame(width: 17, height: 17)
                            }
                        }
                        .buttonStyle(SitePrimaryButtonStyle(tint: SiteTheme.telegram))
                        Link(destination: subscription.supportURL.flatMap(URL.init(string:)) ?? provider.supportURL) {
                            Label("Support", systemImage: "bubble.left.and.bubble.right")
                        }
                        .buttonStyle(SiteOutlineButtonStyle())
                    }
                    .labelStyle(CompactLabelStyle())
                }
            }
            .padding(16)

            Rectangle().fill(SiteTheme.border).frame(height: 1)

            VStack(spacing: 2) {
                HStack {
                    SiteSectionTitle(text: String(localized: "Servers"))
                    PillButton(title: String(localized: "Ping"), symbol: "gauge.with.needle", tint: tint, isSpinning: isPinging) {
                        pingTapped()
                    }
                    .disabled(isPinging)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 4)

                if let group = subscription.autoSelect, !autoMembers.isEmpty {
                    AutoSelectRow(
                        name: group.name,
                        current: proxySelection.selectedConfiguration,
                        isSelected: isAuto,
                        isTesting: isAutoTesting,
                        tint: tint,
                        action: chooseAutoSelect
                    )
                }

                ForEach(servers) { server in
                    ServerRow(
                        server: server,
                        isSelected: !isAuto && proxySelection.selectedConfiguration?.id == server.id,
                        latency: latencyCenter.latencyResults[server.id],
                        tint: tint
                    ) {
                        autoSelectId = ""
                        operations.selection.select(server)
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 12)
        }
    }

    private var titleRow: some View {
        HStack(spacing: 12) {
            Button {
                if isFoldable { onToggleFold() }
            } label: {
                HStack(spacing: 12) {
                    logo(size: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(subscription.name)
                                .font(.headline)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if isFoldable {
                                Image(systemName: "chevron.up")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(SiteTheme.textSecondary)
                            }
                        }
                        Text("Servers: \(servers.count)")
                            .font(.subheadline)
                            .foregroundStyle(SiteTheme.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            PillButton(
                title: String(localized: "Update"),
                symbol: "arrow.clockwise",
                tint: .white,
                isSpinning: isRefreshing,
                action: refresh
            )
            .disabled(isRefreshing)
            Menu {
                Button {
                    refresh()
                } label: {
                    Label("Update Subscription", systemImage: "arrow.clockwise")
                }
                Button {
                    pingTapped()
                } label: {
                    Label("Test Ping", systemImage: "gauge.with.needle")
                }
                Divider()
                Button(role: .destructive) {
                    showingDeleteConfirmation = true
                } label: {
                    Label("Delete Subscription", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(SiteTheme.cardRaised, in: .circle)
            }
            .accessibilityLabel(Text("More"))
        }
    }

    private var statsRow: some View {
        HStack(spacing: 8) {
            if let daysLeft {
                SiteStatChip(
                    value: daysLeft < 0 ? String(localized: "Expired") : timeLeftText,
                    caption: String(localized: "left"),
                    tint: daysLeft <= 3 ? .orange : SiteTheme.blue
                )
            }
            if let expire = subscription.expire {
                SiteStatChip(
                    value: expire.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year()),
                    caption: String(localized: "valid until")
                )
            }
            if let used {
                SiteStatChip(
                    value: Formatting.formatBytes(used),
                    caption: subscription.total.flatMap { $0 > 0 ? String(localized: "of \(Formatting.formatBytes($0))") : nil }
                        ?? String(localized: "traffic")
                )
            }
        }
    }

    /// Turns on Автовыбор and switches to the fastest of its servers now.
    private func chooseAutoSelect() {
        autoSelectId = subscription.id.uuidString
        guard !isAutoTesting else { return }
        isAutoTesting = true
        let members = autoMembers
        Task {
            if let best = await AutoSelect.fastest(of: members, latencyCenter: latencyCenter) {
                operations.selection.select(best)
            }
            isAutoTesting = false
        }
    }

    private func pingTapped() {
        switch tunnelController.rawStatus {
        case .connected, .connecting, .reasserting:
            // Exact ping needs the VPN off: do it automatically and turn it back on.
            Task { await pingWithVPNOff() }
        default:
            operations.latency.testAll(servers)
        }
    }

    /// Turns the VPN off, pings every server, then turns the VPN back on.
    private func pingWithVPNOff() async {
        isPinging = true
        defer { isPinging = false }
        operations.tunnel.disconnect()
        for _ in 0..<50 where tunnelController.rawStatus != .disconnected {
            try? await Task.sleep(for: .milliseconds(100))
        }
        try? await Task.sleep(for: .milliseconds(300))
        operations.latency.testAll(servers)
        try? await Task.sleep(for: .milliseconds(300))
        for _ in 0..<100 {
            let testing = servers.contains { latencyCenter.latencyResults[$0.id] == .testing }
            if !testing { break }
            try? await Task.sleep(for: .milliseconds(100))
        }
        operations.tunnel.connect()
    }

    private func refresh() { refresh(silently: false) }

    private func refresh(silently: Bool) {
        guard !isRefreshing else { return }
        isRefreshing = true
        Task {
            do {
                try await operations.subscriptions.refresh(subscription)
            } catch {
                if !silently { refreshError = error.localizedDescription }
            }
            isRefreshing = false
        }
    }
}

private struct ServerRow: View {
    let server: ProxyConfiguration
    let isSelected: Bool
    let latency: LatencyResult?
    let tint: Color
    let action: () -> Void

    var body: some View {
        let name = ServerName(server.name)
        Button(action: action) {
            HStack(spacing: 14) {
                Group {
                    if let flag = name.flag {
                        Text(flag).font(.system(size: 24))
                    } else {
                        Image(systemName: "globe.europe.africa.fill")
                            .font(.title2)
                            .foregroundStyle(tint)
                    }
                }
                .frame(width: 32)
                Text(name.title)
                    .font(.subheadline.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                if latency != nil {
                    LatencyLabel(latency: latency)
                }
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? tint : .white.opacity(0.3))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(isSelected ? tint.opacity(0.14) : .clear, in: .rect(cornerRadius: 14))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Connect button

private struct ConnectButton: View {
    let isConnected: Bool
    let isTransitioning: Bool
    let tint: Color
    let action: () -> Void

    @State private var spin = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(tint.opacity(isConnected ? 0.18 : 0.06))
                    .frame(width: 168, height: 168)
                Circle()
                    .stroke(
                        AngularGradient(colors: [tint, tint.opacity(0.2), tint], center: .center),
                        lineWidth: 3
                    )
                    .frame(width: 146, height: 146)
                    .opacity(isConnected ? 1 : 0.5)
                if isTransitioning {
                    Circle()
                        .trim(from: 0, to: 0.25)
                        .stroke(tint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .frame(width: 146, height: 146)
                        .rotationEffect(.degrees(spin ? 360 : 0))
                        .onAppear {
                            withAnimation(.linear(duration: 1).repeatForever(autoreverses: false)) { spin = true }
                        }
                        .onDisappear { spin = false }
                }
                Circle()
                    .fill(
                        isConnected
                        ? AnyShapeStyle(LinearGradient(colors: [tint, tint.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                        : AnyShapeStyle(Color.white.opacity(0.07))
                    )
                    .frame(width: 122, height: 122)
                    .shadow(color: tint.opacity(isConnected ? 0.7 : 0), radius: 30)
                Image(systemName: "power")
                    .font(.system(size: 42, weight: .semibold))
                    .foregroundStyle(isConnected ? .white : .white.opacity(0.85))
            }
            .contentShape(.circle)
        }
        .buttonStyle(PressableCircleStyle())
        .accessibilityLabel(Text(isConnected ? "Disconnect" : "Connect"))
    }
}


/// Icon above a short title, for three buttons in one row.
private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.font(.footnote)
            configuration.title
        }
    }
}


/// Small capsule button with an icon and a caption ("Обновить", "Пинг").
private struct PillButton: View {
    let title: String
    let symbol: String
    let tint: Color
    var isSpinning = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.caption.weight(.bold))
                    .rotationEffect(.degrees(isSpinning ? 360 : 0))
                    .animation(isSpinning ? .linear(duration: 0.8).repeatForever(autoreverses: false) : .default, value: isSpinning)
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(tint.opacity(0.12), in: .capsule)
            .overlay(Capsule().stroke(tint.opacity(0.3)))
        }
        .buttonStyle(.plain)
    }
}

/// The provider's message to the client, as "Сообщение провайдера" in 4net.
private struct AnnounceView: View {
    let text: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("Provider message", systemImage: "megaphone.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(tint.opacity(0.08), in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(tint.opacity(0.25)))
    }
}


/// A small robot head for the "Bot" button, drawn in the button's color.
struct RobotIcon: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                // Antenna
                Capsule()
                    .frame(width: w * 0.09, height: h * 0.2)
                    .position(x: w / 2, y: h * 0.14)
                Circle()
                    .frame(width: w * 0.2, height: w * 0.2)
                    .position(x: w / 2, y: h * 0.07)
                // Ears
                RoundedRectangle(cornerRadius: w * 0.04)
                    .frame(width: w * 0.1, height: h * 0.26)
                    .position(x: w * 0.05, y: h * 0.6)
                RoundedRectangle(cornerRadius: w * 0.04)
                    .frame(width: w * 0.1, height: h * 0.26)
                    .position(x: w * 0.95, y: h * 0.6)
                // Head with eyes and mouth cut out
                RoundedRectangle(cornerRadius: w * 0.22)
                    .frame(width: w * 0.8, height: h * 0.66)
                    .position(x: w / 2, y: h * 0.6)
                    .overlay {
                        ZStack {
                            Circle()
                                .frame(width: w * 0.17, height: w * 0.17)
                                .position(x: w * 0.26, y: h * 0.28)
                            Circle()
                                .frame(width: w * 0.17, height: w * 0.17)
                                .position(x: w * 0.54, y: h * 0.28)
                            Capsule()
                                .frame(width: w * 0.3, height: h * 0.07)
                                .position(x: w * 0.4, y: h * 0.48)
                        }
                        .blendMode(.destinationOut)
                    }
            }
            .compositingGroup()
        }
        .accessibilityHidden(true)
    }
}


/// Clear press feedback without vibration: the button shrinks and dims
/// while the finger is on it.
private struct PressableCircleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .brightness(configuration.isPressed ? -0.08 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}
