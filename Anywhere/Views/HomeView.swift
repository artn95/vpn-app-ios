//
//  HomeView.swift
//  Anywhere
//
//  Created by NodePassProject on 3/1/26.
//

import SwiftUI
import NetworkExtension
import AnywhereCore
import AnywhereData

struct HomeView: View {
    private enum Tab: Hashable { case home, settings }

    @State private var selectedTab: Tab =
        UserDefaults.standard.string(forKey: "AirX3StartTab") == "settings" ? .settings : .home

    // Two tabs only: the main screen and the settings (toolbox).
    // Only the main screen: no tab bar (the settings were empty).
    var body: some View {
        BrandHomeView()
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Connected") {
    let container = AppContainer.preview()
    container.selection.select(ProxyConfiguration(
        name: "🇺🇸 Los Angeles",
        serverAddress: "203.0.113.10",
        serverPort: 443,
        outbound: .socks5(SOCKS5Configuration())
    ))
    container.tunnel.setStatusForPreview(.connected)

    return HomeView()
        .environment(AppSettings())
        .environment(Operations(container: container))
        .environment(container.tunnel)
        .environment(container.selection)
        .environment(container.latency)
        .environment(container.configurationStore)
        .environment(container.chainStore)
        .environment(container.groupStore)
        .environment(container.subscriptionStore)
        .environment(ConnectionStats.previewSeeded())
}
#endif
