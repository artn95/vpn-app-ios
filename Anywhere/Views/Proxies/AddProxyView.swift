//
//  AddProxyView.swift
//  Anywhere
//
//  Created by NodePassProject on 2/16/26.
//

import SwiftUI
import UniformTypeIdentifiers
import AnywhereCore
import AnywhereData

nonisolated private let fileImportAllowedContentTypes: [UTType] = [UTType(filenameExtension: "ajson") ?? .data]

fileprivate enum Method: String, CaseIterable, Identifiable {
    var id: String { self.rawValue }

    case qrCode = "qrCode"
    case link = "link"

    var image: String {
        switch self {
        case .qrCode: "qrcode.viewfinder"
        case .link: "link"
        }
    }

    var title: String {
        switch self {
        case .qrCode: String(localized: "QR Code")
        case .link: String(localized: "Link")
        }
    }
}

struct AddProxyView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(Operations.self) private var operations
    @Binding var showingManualAddSheet: Bool
    var deepLinkURL: String?

    @State private var selectedMethod: Method?
    @State private var showingQRScanner = false
    @State private var showingFileImporter = false
    @State private var linkURL = ""
    @State private var isLoading = false
    @State private var showingError = false
    @State private var errorMessage = ""
    @State private var showingRemnawaveHWIDAlert = false
    @State private var pendingSubscriptionURL = ""

    init(showingManualAddSheet: Binding<Bool>, deepLinkURL: String? = nil) {
        _showingManualAddSheet = showingManualAddSheet
        if let deepLinkURL {
            _selectedMethod = State(initialValue: .link)
            _linkURL = State(initialValue: deepLinkURL)
        }
    }

    @FocusState private var linkFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header

            HStack(spacing: 12) {
                MethodTile(
                    symbol: "doc.on.clipboard.fill",
                    title: String(localized: "Paste Link"),
                    colors: [Color(red: 0.23, green: 0.51, blue: 0.96), Color(red: 0.42, green: 0.36, blue: 0.95)]
                ) {
                    pasteFromClipboard()
                }
                MethodTile(
                    symbol: "qrcode.viewfinder",
                    title: String(localized: "Scan QR"),
                    colors: [Color(red: 0.13, green: 0.77, blue: 0.37), Color(red: 0.05, green: 0.6, blue: 0.55)]
                ) {
                    showingQRScanner = true
                }
            }
            .disabled(isLoading)

            linkInputField

            continueButton
        }
        .padding(22)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .preferredColorScheme(.dark)
        .qrScanner(isScanning: $showingQRScanner) { code in
            importFromString(code)
        }
        .fileImporter(
            isPresented: $showingFileImporter,
            allowedContentTypes: fileImportAllowedContentTypes
        ) { result in
            importFromFile(result)
        }
        .task {
            // Opened by a "crackx3://add?url=…" button on the website or in
            // the bot: add the subscription at once, no extra tap.
            if let deepLinkURL, !isLoading,
               ServiceProvider.match(subscriptionURL: deepLinkURL.trimmingCharacters(in: .whitespacesAndNewlines)) != nil {
                importFromString(deepLinkURL)
            }
        }
        .alert("Import Failed", isPresented: $showingError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .alert("Remnawave HWID", isPresented: $showingRemnawaveHWIDAlert) {
            Button("Enable") {
                fetchSubscription(url: pendingSubscriptionURL)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Enable \("Remnawave HWID") to continue.")
        }
    }

    private var isContinueDisabled: Bool {
        linkURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoading
    }

    @ViewBuilder
    var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Add Subscription")
                    .font(.title2.weight(.bold))
                Text("Take the link in the bot or in your account")
                    .font(.subheadline)
                    .foregroundStyle(SiteTheme.textSecondary)
            }
            Spacer(minLength: 0)
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.1), in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Close"))
        }
    }

    // MARK: - Link Input

    private var linkInputField: some View {
        HStack(spacing: 10) {
            Image(systemName: "link")
                .foregroundStyle(SiteTheme.textSecondary)
            TextField(String(localized: "Subscription link"), text: $linkURL)
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)
                .autocorrectionDisabled()
                .focused($linkFocused)
                .submitLabel(.go)
                .onSubmit { if !isContinueDisabled { importFromString(linkURL) } }
            if !linkURL.isEmpty {
                Button {
                    linkURL = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(SiteTheme.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(Color.white.opacity(0.06), in: .rect(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(linkFocused ? SiteTheme.blue : SiteTheme.border, lineWidth: linkFocused ? 1.5 : 1)
        )
    }

    // MARK: - Continue Button

    private var continueButton: some View {
        Button {
            importFromString(linkURL)
        } label: {
            Group {
                if isLoading {
                    ProgressView().tint(.black)
                } else {
                    Label("Add", systemImage: "plus.circle.fill")
                }
            }
            .font(.headline)
        }
        .buttonStyle(SitePrimaryButtonStyle(tint: SiteTheme.green))
        .opacity(isContinueDisabled && !isLoading ? 0.45 : 1)
        .disabled(isContinueDisabled)
    }

    // MARK: - Actions

    private func checkClipboard() {
        guard let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
        let candidate = DeepLinkManager.extractAddProxyLink(from: clip) ?? clip
        if ServiceProvider.match(subscriptionURL: candidate) != nil {
            linkURL = clip
        }
    }

    /// Puts the copied link in the field and adds it at once when it is a
    /// subscription link; otherwise opens the field for typing.
    private func pasteFromClipboard() {
        guard let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !clip.isEmpty else {
            linkFocused = true
            return
        }
        linkURL = clip
        importFromString(clip)
    }

    private func importFromString(_ string: String) {
        var trimmedURL = string.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if let embedded = DeepLinkManager.extractAddProxyLink(from: trimmedURL) {
            trimmedURL = embedded
        } else if trimmedURL.lowercased().hasPrefix("crackx3://"),
                  let embedded = DeepLinkManager.extractSubscriptionLink(from: trimmedURL) {
            trimmedURL = embedded
        }
        
        // Single proxy links (vless://, ss://, ...) and foreign subscriptions are rejected:
        // only CrackVPN and VPN-X3 subscriptions can be added.
        guard ServiceProvider.match(subscriptionURL: trimmedURL) != nil else {
            errorMessage = AnywhereError.subscription(.unsupportedProvider).localizedDescription
            showingError = true
            return
        }
        fetchSubscription(url: trimmedURL)
    }

    private func importFromFile(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            guard url.pathExtension.lowercased() == "ajson" else {
                errorMessage = String(localized: "Invalid AJSON File.")
                showingError = true
                return
            }
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            guard let body = String(data: try Data(contentsOf: url), encoding: .utf8) else {
                errorMessage = String(localized: "Invalid AJSON File.")
                showingError = true
                return
            }
            let document = try AJSONParser.parse(body)
            guard !document.configurations.isEmpty else {
                throw AnywhereError.subscription(.noConfigurations)
            }
            let imported = operations.configurations.importStandalone(document)
            if let first = imported.first { operations.selection.selectIfNone(first) }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
    }

    private func fetchSubscription(url: String) {
        isLoading = true
        Task {
            defer { isLoading = false }
            do {
                let result = try await SubscriptionFetcher.fetch(url: url)
                var subscription = Subscription(
                    name: result.name ?? URL(string: url)?.host ?? String(localized: "Subscription"),
                    url: url,
                    lastUpdate: Date(),
                    upload: result.upload,
                    download: result.download,
                    total: result.total,
                    expire: result.expire,
                    iconLight: result.iconLight,
                    iconDark: result.iconDark
                )
                subscription.announce = result.announce
                subscription.supportURL = result.supportURL
                subscription.webPageURL = result.webPageURL
                subscription.autoSelect = result.autoSelect
                subscription.renewURL = result.renewURL
                if let first = operations.subscriptions.add(subscription, result: result).first {
                    operations.selection.selectIfNone(first)
                }
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showingError = true
            }
            isLoading = false
        }
    }
}

private struct LinkTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .padding(16)
            .background(.gray.opacity(0.1), in: .capsule)
    }
}

/// Large colored tile for a way to add a subscription.
private struct MethodTile: View {
    let symbol: String
    let title: String
    let colors: [Color]
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: symbol)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(.white.opacity(0.18), in: .rect(cornerRadius: 14))
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                in: .rect(cornerRadius: 20)
            )
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.12)))
            .shadow(color: colors[0].opacity(0.35), radius: 12, y: 6)
        }
        .buttonStyle(PressableTileStyle())
    }
}

private struct PressableTileStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
