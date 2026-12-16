//
//  AutoSelectGroup.swift
//
//  The panel's "auto-select" entry: a name and the servers it balances
//  between, read from the Xray JSON form of a subscription.
//

import Foundation

package nonisolated struct AutoSelectGroup: Codable, Hashable, Sendable {
    /// Display name, e.g. "🇪🇺Автовыбор" (a trailing "⌛️ост 21 дней" is cut off).
    package var name: String
    /// Servers as "address:port".
    package var members: [String]

    package init(name: String, members: [String]) {
        self.name = name
        self.members = members
    }

    /// Finds the first config with a routing balancer and lists the
    /// outbounds it selects. Returns nil when there is none.
    package static func parse(xrayJSON data: Data) -> AutoSelectGroup? {
        guard let object = try? JSONSerialization.jsonObject(with: data) else { return nil }
        let configs: [[String: Any]]
        if let array = object as? [[String: Any]] {
            configs = array
        } else if let single = object as? [String: Any] {
            configs = [single]
        } else {
            return nil
        }
        for config in configs {
            guard let routing = config["routing"] as? [String: Any],
                  let balancers = routing["balancers"] as? [[String: Any]],
                  !balancers.isEmpty,
                  let outbounds = config["outbounds"] as? [[String: Any]] else { continue }
            let selectors = balancers.flatMap { ($0["selector"] as? [String]) ?? [] }
            var members: [String] = []
            for outbound in outbounds {
                guard let tag = outbound["tag"] as? String,
                      selectors.contains(where: { tag.hasPrefix($0) }),
                      let endpoint = endpoint(of: outbound) else { continue }
                if !members.contains(endpoint) { members.append(endpoint) }
            }
            guard !members.isEmpty else { continue }
            let rawName = (config["remarks"] as? String) ?? "Auto"
            return AutoSelectGroup(name: cleanName(rawName), members: members)
        }
        return nil
    }

    private static func endpoint(of outbound: [String: Any]) -> String? {
        guard let settings = outbound["settings"] as? [String: Any] else { return nil }
        let server = ((settings["vnext"] as? [[String: Any]]) ?? (settings["servers"] as? [[String: Any]]))?.first
            ?? (settings["address"] != nil ? settings : nil)
        guard let server, let address = server["address"] as? String else { return nil }
        let port = (server["port"] as? Int) ?? Int((server["port"] as? String) ?? "") ?? 0
        guard port > 0 else { return nil }
        return "\(address):\(port)"
    }

    /// "🇪🇺Автовыбор ⌛️ост 21 дней" -> "🇪🇺Автовыбор": the days left are shown elsewhere.
    private static func cleanName(_ raw: String) -> String {
        var name = raw
        if let range = name.range(of: "⌛") {
            name = String(name[..<range.lowerBound])
        }
        name = name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? raw : name
    }
}
