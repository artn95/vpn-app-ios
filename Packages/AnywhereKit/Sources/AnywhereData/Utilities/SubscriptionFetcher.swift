//
//  SubscriptionFetcher.swift
//  Anywhere
//
//  Created by NodePassProject on 3/1/26.
//

import Foundation
import AnywhereCore

package nonisolated struct SubscriptionFetcher {
    package struct Result {
        package let configurations: [ProxyConfiguration]
        package let stableKeys: [UUID: String]
        package let name: String?
        package let upload: Int64?
        package let download: Int64?
        package let total: Int64?
        package let expire: Date?
        package let iconLight: Data?
        package let iconDark: Data?
        package var announce: String? = nil
        package var supportURL: String? = nil
        package var webPageURL: String? = nil
        /// The panel's "auto-select" entry (an Xray balancer), if it has one.
        package var autoSelect: AutoSelectGroup? = nil
        package var renewURL: String? = nil

        package init(configurations: [ProxyConfiguration], stableKeys: [UUID: String] = [:], name: String? = nil, upload: Int64? = nil, download: Int64? = nil, total: Int64? = nil, expire: Date? = nil, iconLight: Data? = nil, iconDark: Data? = nil) {
            self.configurations = configurations
            self.stableKeys = stableKeys
            self.name = name
            self.upload = upload
            self.download = download
            self.total = total
            self.expire = expire
            self.iconLight = iconLight
            self.iconDark = iconDark
        }
    }

    package static func fetch(url urlString: String) async throws -> Result {
        // Auto-select (Happ format) first, the main request last: the panel
        // shows the app name of the device's last request.
        let autoSelect = ServiceProvider.match(subscriptionURL: urlString) != nil
            ? await fetchAutoSelect(url: urlString) : nil
        let (result, response) = try await fetchRaw(url: urlString)
        var enriched = result
        enriched.announce = parseText(from: response, field: "announce")
        enriched.supportURL = parseLink(from: response, field: "support-url")
        enriched.webPageURL = parseLink(from: response, field: "profile-web-page-url")
        enriched.autoSelect = autoSelect
        // Payment page that signs the client in by the subscription link (no login needed).
        enriched.renewURL = parseLink(from: response, field: "sub-expire-button-link")
        return enriched
    }

    // MARK: - Auto-select (Xray balancer)

    /// Remnawave gives its "auto-select" entry only in the Xray JSON format
    /// (an outbound balancer), which the share links do not carry. Ask for
    /// that format separately and remember the entry's name and servers;
    /// the app then picks the fastest of them itself. Best effort.
    private static func fetchAutoSelect(url urlString: String) async -> AutoSelectGroup? {
        guard let url = URL(string: urlString) else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        // "Happ" first: the panel answers it with the Xray JSON format.
        request.setValue("Happ/3.0 \(DeviceHeaders.appAgent)", forHTTPHeaderField: "User-Agent")
        request.setValue(AWCore.getRemnawaveHWID(), forHTTPHeaderField: "x-hwid")
        for (field, value) in DeviceHeaders.values {
            request.setValue(value, forHTTPHeaderField: field)
        }
        let data: Data
        do {
            if AWCore.getAllowInsecure() {
                let session = URLSession(configuration: .default, delegate: InsecureSessionDelegate(), delegateQueue: nil)
                defer { session.finishTasksAndInvalidate() }
                data = try await session.data(for: request).0
            } else {
                data = try await URLSession.shared.data(for: request).0
            }
        } catch {
            return nil
        }
        return AutoSelectGroup.parse(xrayJSON: data)
    }

    private static func parseText(from response: HTTPURLResponse?, field: String) -> String? {
        guard var value = response?.value(forHTTPHeaderField: field)?.trimmingCharacters(in: .whitespaces),
              !value.isEmpty else { return nil }
        if value.hasPrefix("base64:") {
            let encoded = String(value.dropFirst("base64:".count))
            if let data = Data(base64Encoded: encoded), let text = String(data: data, encoding: .utf8) {
                value = text
            }
        }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func parseLink(from response: HTTPURLResponse?, field: String) -> String? {
        guard let text = parseText(from: response, field: field),
              let url = URL(string: text), let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" || scheme == "tg" else { return nil }
        return text
    }

    private static func fetchRaw(url urlString: String) async throws -> (Result, HTTPURLResponse?) {
        guard let url = URL(string: urlString) else {
            throw AnywhereError.subscription(.invalidURL)
        }
        // Only subscriptions of our own services are accepted.
        guard ServiceProvider.match(subscriptionURL: urlString) != nil else {
            throw AnywhereError.subscription(.unsupportedProvider)
        }

        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        // The panel lists the device with this app name ("CrackX3/3.0").
        request.setValue(DeviceHeaders.appAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(AJSONParser.formatHeaderValue, forHTTPHeaderField: "X-Anywhere-Format")
        // Our panels are Remnawave with a device limit, so the HWID is always sent.
        request.setValue(AWCore.getRemnawaveHWID(), forHTTPHeaderField: "x-hwid")
        for (field, value) in DeviceHeaders.values {
            request.setValue(value, forHTTPHeaderField: field)
        }

        let allowInsecure = AWCore.getAllowInsecure()
        let (data, response): (Data, URLResponse)
        do {
            if let viaUpstream = try await fetchViaConfiguredDNS(request, allowInsecure: allowInsecure) {
                (data, response) = viaUpstream
            } else if allowInsecure {
                let session = URLSession(configuration: .default, delegate: InsecureSessionDelegate(), delegateQueue: nil)
                defer { session.finishTasksAndInvalidate() }
                (data, response) = try await session.data(for: request)
            } else {
                (data, response) = try await URLSession.shared.data(for: request)
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw error
        } catch {
            throw AnywhereError.subscription(.fetchFailed(underlying: error))
        }

        let httpResponse = response as? HTTPURLResponse

        let profileTitle = parseProfileTitle(from: httpResponse)
        let userInfo = parseSubscriptionUserInfo(from: httpResponse)
        let iconLight = parseIcon(from: httpResponse, field: "aw-icon-light")
        let iconDark = parseIcon(from: httpResponse, field: "aw-icon-dark")

        if let rawString = String(data: data, encoding: .utf8), AJSONParser.looksLikeDocument(rawString) {
            let document = try AJSONParser.parse(rawString)
            guard !document.configurations.isEmpty else {
                throw AnywhereError.subscription(.noConfigurations)
            }
            return (Result(
                configurations: document.configurations,
                stableKeys: document.stableKeys,
                name: document.name ?? profileTitle,
                upload: document.upload ?? userInfo.upload,
                download: document.download ?? userInfo.download,
                total: document.total ?? userInfo.total,
                expire: document.expire ?? userInfo.expire,
                iconLight: document.iconLight ?? iconLight,
                iconDark: document.iconDark ?? iconDark
            ), httpResponse)
        }

        let bodyString: String
        if let decoded = Data(base64Encoded: data, options: .ignoreUnknownCharacters),
           let decodedString = String(data: decoded, encoding: .utf8),
           ProxyConfiguration.subscriptionEntryPrefixes.contains(where: { decodedString.contains($0) }) {
            bodyString = decodedString
        } else if let rawString = String(data: data, encoding: .utf8) {
            bodyString = rawString
        } else {
            throw AnywhereError.subscription(.noConfigurations)
        }

        if bodyString.contains("proxies:") {
            let result = try ClashProxyParser.parse(yaml: bodyString)
            guard !result.configurations.isEmpty else {
                throw AnywhereError.subscription(.noConfigurations)
            }
            return (Result(
                configurations: result.configurations,
                stableKeys: [:],
                name: profileTitle,
                upload: userInfo.upload,
                download: userInfo.download,
                total: userInfo.total,
                expire: userInfo.expire,
                iconLight: iconLight,
                iconDark: iconDark
            ), httpResponse)
        }

        let configurations = bodyString
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { ProxyConfiguration.canParseSubscriptionEntry($0) }
            .compactMap { try? ProxyConfiguration.parseSubscriptionEntry(url: $0) }

        guard !configurations.isEmpty else {
            throw AnywhereError.subscription(.noConfigurations)
        }

        return (Result(
            configurations: configurations,
            stableKeys: [:],
            name: profileTitle,
            upload: userInfo.upload,
            download: userInfo.download,
            total: userInfo.total,
            expire: userInfo.expire,
            iconLight: iconLight,
            iconDark: iconDark
        ), httpResponse)
    }

    // MARK: - Configured DNS
    
    private static func fetchViaConfiguredDNS(_ request: URLRequest, allowInsecure: Bool) async throws -> (Data, URLResponse)? {
        let upstream = AWCore.getSubscriptionDNSUpstream()
        guard !upstream.isSystem else { return nil }

        let result = try await ResolvedHostFetcher.fetch(request, allowInsecure: allowInsecure) { host in
            try await DNSUpstreamClient.resolve(host, via: upstream).first
        }
        return (result.data, result.response)
    }

    // MARK: - Header Parsing

    private static func parseProfileTitle(from response: HTTPURLResponse?) -> String? {
        guard let value = response?.value(forHTTPHeaderField: "profile-title") else { return nil }
        let decoded: String
        if value.hasPrefix("base64:") {
            let encoded = String(value.dropFirst("base64:".count))
            if let data = Data(base64Encoded: encoded),
               let utf8 = String(data: data, encoding: .utf8) {
                decoded = utf8
            } else {
                decoded = value
            }
        } else {
            decoded = value
        }
        let trimmed = decoded.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? nil : decoded
    }

    private static func parseIcon(from response: HTTPURLResponse?, field: String) -> Data? {
        guard let value = response?.value(forHTTPHeaderField: field) else { return nil }
        return Data(iconBase64: value)
    }

    private static func parseSubscriptionUserInfo(from response: HTTPURLResponse?) -> (upload: Int64?, download: Int64?, total: Int64?, expire: Date?) {
        guard let value = response?.value(forHTTPHeaderField: "subscription-userinfo") else {
            return (nil, nil, nil, nil)
        }

        var upload: Int64?
        var download: Int64?
        var total: Int64?
        var expire: Date?

        // Format: upload=X; download=Y; total=Z; expire=T
        for part in value.split(separator: ";") {
            let trimmed = part.trimmingCharacters(in: .whitespaces)
            let keyValue = trimmed.split(separator: "=", maxSplits: 1)
            guard keyValue.count == 2 else { continue }
            let key = keyValue[0].trimmingCharacters(in: .whitespaces)
            let valueString = keyValue[1].trimmingCharacters(in: .whitespaces)

            switch key {
            case "upload":
                upload = Int64(valueString)
            case "download":
                download = Int64(valueString)
            case "total":
                total = Int64(valueString)
            case "expire":
                if let timestamp = TimeInterval(valueString) {
                    expire = Date(timeIntervalSince1970: timestamp)
                }
            default:
                break
            }
        }

        return (upload, download, total, expire)
    }
}

nonisolated private final class InsecureSessionDelegate: NSObject, URLSessionDelegate {
    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = challenge.protectionSpace.serverTrust {
            return (.useCredential, URLCredential(trust: trust))
        }
        return (.performDefaultHandling, nil)
    }
}


// MARK: - Device headers (shown in the Remnawave device list)

nonisolated private enum DeviceHeaders {
    /// "CrackX3/3.0": the app name the panel shows for the device.
    static var appAgent: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "3.0"
        return "CrackX3/\(version)"
    }

    static var values: [(String, String)] {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let osVersion = "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
        #if os(iOS)
        let platform = "iOS"
        #elseif os(tvOS)
        let platform = "tvOS"
        #else
        let platform = "macOS"
        #endif
        return [
            ("x-device-os", platform),
            ("x-ver-os", osVersion),
            ("x-device-model", modelName),
        ]
    }

    /// "iPhone 16 Pro Max" for known models, else the raw id ("iPhone17,2").
    private static var modelName: String {
        let id = modelIdentifier
        let names: [String: String] = [
            "iPhone12,1": "iPhone 11", "iPhone12,3": "iPhone 11 Pro", "iPhone12,5": "iPhone 11 Pro Max",
            "iPhone12,8": "iPhone SE (2nd gen)",
            "iPhone13,1": "iPhone 12 mini", "iPhone13,2": "iPhone 12", "iPhone13,3": "iPhone 12 Pro", "iPhone13,4": "iPhone 12 Pro Max",
            "iPhone14,4": "iPhone 13 mini", "iPhone14,5": "iPhone 13", "iPhone14,2": "iPhone 13 Pro", "iPhone14,3": "iPhone 13 Pro Max",
            "iPhone14,6": "iPhone SE (3rd gen)",
            "iPhone14,7": "iPhone 14", "iPhone14,8": "iPhone 14 Plus", "iPhone15,2": "iPhone 14 Pro", "iPhone15,3": "iPhone 14 Pro Max",
            "iPhone15,4": "iPhone 15", "iPhone15,5": "iPhone 15 Plus", "iPhone16,1": "iPhone 15 Pro", "iPhone16,2": "iPhone 15 Pro Max",
            "iPhone17,3": "iPhone 16", "iPhone17,4": "iPhone 16 Plus", "iPhone17,1": "iPhone 16 Pro", "iPhone17,2": "iPhone 16 Pro Max",
            "iPhone17,5": "iPhone 16e",
            "iPhone18,3": "iPhone 17", "iPhone18,1": "iPhone 17 Pro", "iPhone18,2": "iPhone 17 Pro Max", "iPhone18,4": "iPhone Air",
        ]
        return names[id] ?? id
    }

    private static var modelIdentifier: String {
        var info = utsname()
        uname(&info)
        let machine = withUnsafeBytes(of: &info.machine) { raw in
            String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
        }
        return machine.isEmpty ? "iPhone" : machine
    }
}
