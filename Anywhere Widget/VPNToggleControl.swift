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
        ) { state in
            ControlWidgetToggle(
                "CrackX3",
                isOn: state.isOn,
                action: ToggleVPNIntent()
            ) { isOn in
                Label {
                    Text(isOn ? "Connected" : "Disconnected")
                } icon: {
                    Image("crackx3.shield")
                        .symbolRenderingMode(.monochrome)
                }
            }
            // When on: green for CrackVPN, blue for VPN-X3 (grey when off).
            .tint(state.provider == .crackVPN
                  ? Color(red: 0.0, green: 0.9, blue: 0.0)
                  : Color(red: 0.12, green: 0.53, blue: 0.95))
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

struct VPNControlState {
    var isOn: Bool
    var provider: ServiceProvider?
}

struct VPNStatusProvider: ControlValueProvider {
    var previewValue: VPNControlState { VPNControlState(isOn: false, provider: nil) }

    func currentValue() async throws -> VPNControlState {
        let provider = AWCore.getControlProvider()
        guard let manager = try await loadManager() else {
            return VPNControlState(isOn: false, provider: provider)
        }
        let status = manager.connection.status
        return VPNControlState(isOn: status == .connected || status == .connecting, provider: provider)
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
