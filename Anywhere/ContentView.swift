//
//  ContentView.swift
//  Anywhere
//
//  Created by NodePassProject on 8/3/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct ContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(AppSettings.self) private var settings
    @Environment(Operations.self) private var operations
    @Environment(MITMRuleSetStore.self) private var mitmRuleSetStore
    @Environment(RoutingRuleSetStore.self) private var ruleSetStore
    @Environment(ConfigurationStore.self) private var configurationStore
    @Environment(ChainStore.self) private var chainStore
    @Environment(DeepLinkManager.self) private var deepLinkManager
    // The onboarding pages are skipped: defaults are applied on first launch.
    @State private var showingOnboarding = false
    @State private var showingDeepLinkAddSheet = false
    @State private var showingManualAddSheet = false
    @State private var pendingDeepLinkURL: String?
    @State private var showingImportRuleSetSheet = false
    @State private var pendingRuleSetLink: URL?
    @State private var showingImportModuleSheet = false
    @State private var pendingModuleLink: URL?
    
    private var showOrphanedAlert: Binding<Bool> {
        Binding(
            get: { !appState.orphanedRuleSetNames.isEmpty },
            set: { if !$0 { appState.orphanedRuleSetNames = [] } }
        )
    }
    
    #if DEBUG
    @Environment(SubscriptionStore.self) private var demoSubscriptionStore
    private var subscriptionStoreIsEmpty: Bool { demoSubscriptionStore.subscriptions.isEmpty }
    #endif

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        HomeView()
            .task {
                // While the app is open: check the subscriptions every hour.
                while !Task.isCancelled {
                    await SubscriptionAutoRefresh.refreshDue()
                    try? await Task.sleep(for: .seconds(15 * 60))
                }
            }
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .active:
                    Task { await SubscriptionAutoRefresh.refreshDue() }
                case .background:
                    SubscriptionAutoRefresh.scheduleBackgroundRefresh()
                default:
                    break
                }
            }
            .providerBranding()
            .preferredColorScheme(.dark)
            #if DEBUG
            .overlay {
                if UserDefaults.standard.bool(forKey: "CrackX3ControlPreview") {
                    ControlPreviewView()
                }
            }
            #endif
            .task {
                #if DEBUG
                // Screenshot demo: a sample subscription with a few servers.
                if UserDefaults.standard.bool(forKey: "AirX3Demo"), subscriptionStoreIsEmpty {
                    let subscription = Subscription(name: "CrackVPN", url: "https://sub.cracknet.ru/sub/demo", upload: 12_000_000, download: 830_000_000, total: 0, expire: Calendar.current.date(byAdding: .day, value: 22, to: .now))
                    let names = ["🇪🇺 Автовыбор", "🇳🇱 Амстердам №1", "🇳🇱 Амстердам №2", "🇩🇪 Германия", "🇺🇸 США", "🇫🇮 Финляндия"]
                    let servers = names.enumerated().map { index, name in
                        ProxyConfiguration(name: name, serverAddress: "203.0.113.\(index + 1)", serverPort: 443, outbound: .socks5(SOCKS5Configuration()))
                    }
                    let added = operations.subscriptions.add(subscription, result: SubscriptionFetcher.Result(
                        configurations: servers, name: "CrackVPN", upload: 12_000_000, download: 830_000_000,
                        total: 0, expire: Calendar.current.date(byAdding: .day, value: 22, to: .now)
                    ))
                    if let first = added.first { operations.selection.select(first) }
                }
                #endif
                // Country bypass, ad blocking and power mode are handled on the
                // VPN servers, so the app never asks about them and keeps them off.
                AWCore.setOnboardingCompleted(true)
                let key = "airx3.serverSideRouting.v1"
                guard !UserDefaults.standard.bool(forKey: key) else { return }
                operations.routingRuleSets.setBypassCountryCode("")
                if let adBlock = ruleSetStore.adBlockRuleSet {
                    operations.routingRuleSets.updateAssignment(adBlock, configurationId: nil)
                }
                UserDefaults.standard.set(true, forKey: key)
            }
            .sheet(isPresented: $showingDeepLinkAddSheet, onDismiss: { pendingDeepLinkURL = nil }) {
                DynamicSheet(animation: .snappy(duration: 0.3, extraBounce: 0)) {
                    AddProxyView(showingManualAddSheet: $showingManualAddSheet, deepLinkURL: pendingDeepLinkURL)
                        .environment(operations)
                }
            }
            .sheet(isPresented: $showingManualAddSheet) {
                ProxyEditorView { configuration in
                    operations.configurations.add(configuration)
                    operations.selection.selectIfNone(configuration)
                }
            }
            .sheet(isPresented: $showingImportRuleSetSheet, onDismiss: { pendingRuleSetLink = nil }) {
                if let link = pendingRuleSetLink {
                    ImportRuleSetView(link: link)
                        .environment(operations)
                        .environment(mitmRuleSetStore)
                        .environment(configurationStore)
                        .environment(chainStore)
                }
            }
            .sheet(isPresented: $showingImportModuleSheet, onDismiss: { pendingModuleLink = nil }) {
                if let link = pendingModuleLink {
                    ImportModuleView(link: link)
                        .environment(operations)
                        .environment(mitmRuleSetStore)
                        .environment(configurationStore)
                        .environment(chainStore)
                }
            }
            .alert(String(localized: "Routing Rules Updated"), isPresented: showOrphanedAlert) {
                Button(String(localized: "OK")) {}
            } message: {
                let names = appState.orphanedRuleSetNames.joined(separator: ", ")
                Text("The proxy used by the following routing rules was deleted. They have been reset to Default: \(names)")
            }
            .onOpenURL { url in
                guard !showingOnboarding else { return }
                deepLinkManager.handle(url: url)
            }
            .onChange(of: deepLinkManager.url) { _, newValue in
                if let url = newValue {
                    pendingDeepLinkURL = url
                    deepLinkManager.url = nil
                    showingDeepLinkAddSheet = true
                }
            }
            .onChange(of: deepLinkManager.ruleSetLink) { _, newValue in
                if let link = newValue {
                    pendingRuleSetLink = link
                    deepLinkManager.ruleSetLink = nil
                    showingImportRuleSetSheet = true
                }
            }
            .onChange(of: deepLinkManager.moduleLink) { _, newValue in
                if let link = newValue {
                    pendingModuleLink = link
                    deepLinkManager.moduleLink = nil
                    showingImportModuleSheet = true
                }
            }
    }
}
