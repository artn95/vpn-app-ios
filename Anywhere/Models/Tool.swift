//
//  Tool.swift
//  Anywhere
//
//  Created by NodePassProject on 12/9/26.
//

import SwiftUI

enum Tool: String, CaseIterable, Identifiable {
    case energy
    case data
    case personalization
    case tunnel
    case purify
    case routing
    case mitm
    case modules
    case certificates
    case scenes
    case diagnosis
    case about

    var id: Self { self }

    var name: String {
        switch self {
        case .energy: String(localized: "Energy")
        case .data: String(localized: "Data")
        case .personalization: String(localized: "Personalization")
        case .tunnel: String(localized: "Tunnel")
        case .purify: String(localized: "Purify")
        case .routing: String(localized: "Routing")
        case .mitm: String(localized: "MITM")
        case .modules: String(localized: "Modules")
        case .certificates: String(localized: "Certificates")
        case .scenes: String(localized: "Scenes")
        case .diagnosis: String(localized: "Diagnosis")
        case .about: String(localized: "About")
        }
    }

    var subtitle: String {
        switch self {
        case .energy: String(localized: "Performance and battery")
        case .data: String(localized: "Backup and restore")
        case .personalization: String(localized: "Colors and appearance")
        case .tunnel: String(localized: "VPN connection options")
        case .purify: String(localized: "Ad blocking")
        case .routing: String(localized: "Routing rules")
        case .mitm: String(localized: "HTTPS inspection rules")
        case .modules: String(localized: "Installed modules")
        case .certificates: String(localized: "Trusted certificates")
        case .scenes: String(localized: "Automation by network")
        case .diagnosis: String(localized: "Logs and connection check")
        case .about: String(localized: "Version, services and support")
        }
    }

    var symbol: String {
        switch self {
        case .energy: "bolt.fill"
        case .data: "cylinder.split.1x2.fill"
        case .personalization: "paintpalette.fill"
        case .tunnel: "hammer.fill"
        case .purify: "drop.fill"
        case .routing: "arrow.triangle.branch"
        case .mitm: "key.horizontal.fill"
        case .modules: "shippingbox.fill"
        case .certificates: "checkmark.seal.fill"
        case .scenes: "network"
        case .diagnosis: "stethoscope"
        case .about: "info.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .energy: .green
        case .data: .cyan
        case .personalization: .pink
        case .tunnel: .green
        case .purify: .blue
        case .routing: .purple
        case .mitm: .teal
        case .modules: .orange
        case .certificates: .green
        case .scenes: .blue
        case .diagnosis: .blue
        case .about: .indigo
        }
    }
}

enum ToolSection: CaseIterable, Identifiable {
    case app
    case vpn
    case security
    case more

    var id: Self { self }

    var title: String {
        switch self {
        case .app: String(localized: "App")
        case .vpn: String(localized: "VPN")
        case .security: String(localized: "Security")
        case .more: String(localized: "More")
        }
    }

    var tools: [Tool] {
        switch self {
        case .app: [.data, .personalization]
        case .vpn: [.tunnel, .mitm, .modules]
        case .security: [.certificates, .scenes]
        case .more: [.diagnosis, .about]
        }
    }
}
