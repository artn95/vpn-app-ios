//
//  VPNToggleControl.swift
//  Anywhere
//
//  Created by NodePassProject on 4/6/26.
//

import AppIntents
import NetworkExtension
import SwiftUI
import WidgetKit
import AnywhereCore

struct VPNToggleControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: "ru.cracknet.vpnapp.Widget.VPNToggle",
            provider: VPNStatusProvider()
        ) { isOn in
            ControlWidgetToggle(
                "CrackX3",
                isOn: isOn,
                action: ToggleVPNIntent()
            ) { isOn in
                Label(
                    isOn ? "Connected" : "Disconnected",
                    image: "crackx3.shield"
                )
            }
            // Blue (as the logo) when connected; iOS shows it grey when off.
            .tint(Color(red: 0.16, green: 0.52, blue: 0.98))
        }
        .displayName("CrackX3 VPN")
        .description("Toggle VPN connection on or off.")
    }
}

/// The app's VPN profile. iOS lists only this app's own profiles, and a
/// re-signed copy has other bundle ids, so the first one is taken.
private func loadManager() async throws -> NETunnelProviderManager? {
    try await NETunnelProviderManager.loadAllFromPreferences().first
}

struct VPNStatusProvider: ControlValueProvider {
    var previewValue: Bool { false }

    func currentValue() async throws -> Bool {
        guard let manager = try await loadManager() else { return false }
        let status = manager.connection.status
        return status == .connected || status == .connecting
    }
}

struct ToggleVPNIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Toggle VPN"
    static let isDiscoverable = false

    @Parameter(title: "VPN Enabled")
    var value: Bool

    func perform() async throws -> some IntentResult {
        guard let manager = try await loadManager() else { return .result() }

        if value {
            let alwaysOn = AWCore.getAlwaysOnEnabled()
            if !manager.isEnabled || manager.isOnDemandEnabled != alwaysOn {
                manager.isEnabled = true
                if alwaysOn {
                    let rule = NEOnDemandRuleConnect()
                    rule.interfaceTypeMatch = .any
                    manager.onDemandRules = [rule]
                    manager.isOnDemandEnabled = true
                } else {
                    manager.isOnDemandEnabled = false
                    manager.onDemandRules = nil
                }
                try await manager.saveToPreferences()
                try await manager.loadFromPreferences()
            }
            // The app passes the chosen server along, as the extension may not
            // read the shared storage in a re-signed copy.
            if let data = AWCore.getActiveConfigurationData() {
                try manager.connection.startVPNTunnel(options: ["AirX3ActiveConfiguration": data as NSData])
            } else {
                try manager.connection.startVPNTunnel()
            }
        } else {
            if manager.isOnDemandEnabled {
                manager.isOnDemandEnabled = false
                try? await manager.saveToPreferences()
            }
            manager.connection.stopVPNTunnel()
        }

        return .result()
    }
}
