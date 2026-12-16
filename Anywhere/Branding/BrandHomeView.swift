//
//  BrandHomeView.swift
//
//  Main screen of AirX3: service logo and name, a large connect button,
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

    private var isConnected: Bool { tunnelController.rawStatus == .connected }
    private var isTransitioning: Bool { tunnelController.rawStatus.isTransitioning }
    private var hasServers: Bool { configurationStore.hasConfigurations }

    private var isButtonDisabled: Bool {
        guard configurationStore.isLoaded else { return true }
        if !hasServers { return false } // opens "add subscription"
        return isTransitioning || !tunnelController.isManagerReady
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            background

            ScrollView {
                VStack(spacing: 28) {
                    header
                    connectSection
                        .padding(.top, 12)
                    VStack(spacing: 14) {
                        serverCard
                        if let subscription {
                            SubscriptionCard(subscription: subscription, provider: subscription.provider, tint: tint)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
                .frame(maxWidth: 560)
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
        .alert("VPN Error", isPresented: Binding(
            get: { tunnelController.startError != nil },
            set: { if !$0 { tunnelController.startError = nil } }
        )) {
            Button("OK") { tunnelController.startError = nil }
        } message: {
            Text(tunnelController.startError ?? "")
        }
    }

    // MARK: - Background

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.07, blue: 0.11), Color(red: 0.02, green: 0.03, blue: 0.05)],
                startPoint: .top, endPoint: .bottom
            )
            RadialGradient(
                colors: [tint.opacity(isConnected ? 0.45 : 0.18), .clear],
                center: UnitPoint(x: 0.5, y: 0.28),
                startRadius: 10, endRadius: 360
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
                .frame(width: 42, height: 42)
                .clipShape(.rect(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(.white.opacity(0.12)))
            Text(brand.name)
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
            Spacer(minLength: 0)
            Button {
                showingAddSheet = true
            } label: {
                Image(systemName: "plus")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.08), in: .circle)
            }
            .accessibilityLabel(Text("Add Subscription"))
        }
        .padding(.top, 8)
    }

    // MARK: - Connect

    private var connectSection: some View {
        VStack(spacing: 18) {
            ConnectButton(
                isConnected: isConnected,
                isTransitioning: isTransitioning,
                tint: tint
            ) {
                if hasServers {
                    operations.tunnel.toggle()
                } else {
                    showingAddSheet = true
                }
            }
            .disabled(isButtonDisabled)

            VStack(spacing: 6) {
                Text(hasServers ? tunnelController.status.localizedText : String(localized: "Add a subscription to connect"))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                if isConnected {
                    Text("Your traffic is protected")
                        .font(.subheadline)
                        .foregroundStyle(tint)
                } else if hasServers {
                    Text("Tap to connect")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            .multilineTextAlignment(.center)
        }
    }

    // MARK: - Server

    private var serverCard: some View {
        Button {
            if hasServers { showingProxiesView = true } else { showingAddSheet = true }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: hasServers ? "globe.europe.africa.fill" : "plus.circle.fill")
                    .font(.title2)
                    .foregroundStyle(tint)
                    .frame(width: 44, height: 44)
                    .background(tint.opacity(0.15), in: .rect(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 3) {
                    Text(hasServers ? String(localized: "Server") : String(localized: "No subscription"))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.55))
                    Text(hasServers
                         ? (proxySelection.selectedConfiguration?.name ?? String(localized: "Choose a server"))
                         : String(localized: "Add CrackVPN or VPN-X3 subscription"))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .padding(14)
            .brandCard()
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
                    .frame(width: 230, height: 230)
                Circle()
                    .stroke(
                        AngularGradient(colors: [tint, tint.opacity(0.2), tint], center: .center),
                        lineWidth: 3
                    )
                    .frame(width: 200, height: 200)
                    .opacity(isConnected ? 1 : 0.5)
                if isTransitioning {
                    Circle()
                        .trim(from: 0, to: 0.25)
                        .stroke(tint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .frame(width: 200, height: 200)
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
                    .frame(width: 168, height: 168)
                    .shadow(color: tint.opacity(isConnected ? 0.7 : 0), radius: 30)
                Image(systemName: "power")
                    .font(.system(size: 58, weight: .semibold))
                    .foregroundStyle(isConnected ? .white : .white.opacity(0.85))
            }
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact, trigger: isConnected)
        .accessibilityLabel(Text(isConnected ? "Disconnect" : "Connect"))
    }
}

// MARK: - Subscription card

private struct SubscriptionCard: View {
    let subscription: Subscription
    let provider: ServiceProvider?
    let tint: Color

    private var daysLeft: Int? {
        guard let expire = subscription.expire else { return nil }
        let calendar = Calendar.current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: .now), to: calendar.startOfDay(for: expire)).day
    }

    private var used: Int64? {
        guard subscription.upload != nil || subscription.download != nil else { return nil }
        return (subscription.upload ?? 0) + (subscription.download ?? 0)
    }

    private var total: Int64? {
        guard let total = subscription.total, total > 0 else { return nil }
        return total
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Subscription")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
                if let daysLeft {
                    Text(daysLeft < 0
                         ? String(localized: "Expired")
                         : String(localized: "\(daysLeft) days left"))
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background((daysLeft <= 3 ? Color.orange : tint).opacity(0.2), in: .capsule)
                        .foregroundStyle(daysLeft <= 3 ? .orange : tint)
                }
            }

            if let expire = subscription.expire {
                HStack(spacing: 8) {
                    Image(systemName: "calendar")
                        .foregroundStyle(.white.opacity(0.55))
                    Text("Valid until \(expire.formatted(date: .long, time: .omitted))")
                        .foregroundStyle(.white)
                }
                .font(.subheadline)
            }

            if let used {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "arrow.up.arrow.down")
                            .foregroundStyle(.white.opacity(0.55))
                        if let total {
                            Text("\(Formatting.formatBytes(used)) of \(Formatting.formatBytes(total)) used")
                        } else {
                            Text("\(Formatting.formatBytes(used)) used")
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    if let total {
                        ProgressView(value: min(Double(used) / Double(total), 1))
                            .tint(tint)
                    }
                }
            }

            if let provider {
                HStack(spacing: 10) {
                    Link(destination: provider.telegramBotURL) {
                        Label("Renew", systemImage: "paperplane.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(tint, in: .rect(cornerRadius: 14))
                            .foregroundStyle(.white)
                    }
                    Link(destination: provider.websiteURL) {
                        Label("Account", systemImage: "person.crop.circle")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(.white.opacity(0.1), in: .rect(cornerRadius: 14))
                            .foregroundStyle(.white)
                    }
                }
            }
        }
        .padding(16)
        .brandCard()
    }
}

// MARK: - Card style

private extension View {
    func brandCard() -> some View {
        background(
            RoundedRectangle(cornerRadius: 22)
                .fill(.white.opacity(0.06))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.08)))
        )
    }
}
