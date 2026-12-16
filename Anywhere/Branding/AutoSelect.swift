//
//  AutoSelect.swift
//
//  "Автовыбор": the panel's auto-select entry. The panel describes it as an
//  Xray balancer over a few servers; this app picks the fastest of those
//  servers itself, each time it connects and when the entry is tapped.
//

import SwiftUI
import AnywhereCore
import AnywhereData

@MainActor
enum AutoSelect {
    /// UserDefaults key (used with @AppStorage): the id of the subscription
    /// whose auto-select entry is chosen, or "" when a server was picked by hand.
    static let storageKey = "AutoSelectSubscriptionID"

    static func isOn(for subscription: Subscription, storedId: String) -> Bool {
        subscription.autoSelect != nil && storedId == subscription.id.uuidString
    }

    /// The servers of the subscription that the auto-select entry covers.
    static func members(of subscription: Subscription, in servers: [ProxyConfiguration]) -> [ProxyConfiguration] {
        guard let group = subscription.autoSelect else { return [] }
        let endpoints = Set(group.members)
        return servers.filter { endpoints.contains("\($0.serverAddress):\($0.serverPort)") }
    }

    /// Measures the members and returns the fastest one that answered.
    /// Results also show up next to the servers in the list.
    static func fastest(of members: [ProxyConfiguration], latencyCenter: LatencyCenter) async -> ProxyConfiguration? {
        guard !members.isEmpty else { return nil }
        for member in members { latencyCenter.latencyResults[member.id] = .testing }
        let results = await withTaskGroup(of: (UUID, LatencyResult).self) { group in
            for member in members {
                group.addTask { (member.id, await LatencyTester.test(member)) }
            }
            var collected: [UUID: LatencyResult] = [:]
            for await (id, result) in group { collected[id] = result }
            return collected
        }
        for (id, result) in results { latencyCenter.latencyResults[id] = result }
        let best = members
            .compactMap { member -> (ProxyConfiguration, Int)? in
                if case .success(let ms) = results[member.id] { return (member, ms) }
                return nil
            }
            .min { $0.1 < $1.1 }
        return best?.0 ?? members.first
    }
}

/// The "Автовыбор" row at the top of the server list.
struct AutoSelectRow: View {
    let name: String
    let current: ProxyConfiguration?
    let isSelected: Bool
    let isTesting: Bool
    let tint: Color
    let action: () -> Void

    var body: some View {
        let title = ServerName(name)
        Button(action: action) {
            HStack(spacing: 14) {
                Group {
                    if let flag = title.flag {
                        Text(flag).font(.system(size: 24))
                    } else {
                        Image(systemName: "bolt.fill")
                            .font(.title2)
                            .foregroundStyle(tint)
                    }
                }
                .frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.title)
                        .font(.subheadline.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Group {
                        if isSelected, let current {
                            Text("Now: \(ServerName(current.name).title)")
                        } else {
                            Text("Picks the fastest server")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                }
                Spacer(minLength: 4)
                if isTesting {
                    ProgressView().controlSize(.small).tint(.white)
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
