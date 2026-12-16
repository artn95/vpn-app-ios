//
//  ToolboxView.swift
//  Anywhere
//
//  Created by NodePassProject on 8/29/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct ToolboxView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(SubscriptionStore.self) private var subscriptionStore

    /// Services to show links for: those with a subscription, else all.
    private var providers: [ServiceProvider] {
        let used = ServiceProvider.allCases.filter { provider in
            subscriptionStore.subscriptions.contains { $0.provider == provider }
        }
        return used.isEmpty ? ServiceProvider.allCases : used
    }

    private static let horizontalPadding: CGFloat = 20
    private static let sectionSpacing: CGFloat = 26
    private static let cardSpacing: CGFloat = 10
    private static let columns = [GridItem(.adaptive(minimum: 160), spacing: cardSpacing)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    helpCard
                    ForEach(ToolSection.allCases.filter { !$0.tools.isEmpty }) { section in
                        VStack(spacing: 0) {
                            SiteSectionTitle(text: section.title)
                                .padding(.horizontal, 20)
                                .padding(.top, 18)
                                .padding(.bottom, 14)
                            Rectangle().fill(SiteTheme.border).frame(height: 1)
                            ForEach(Array(section.tools.enumerated()), id: \.element) { index, tool in
                                if index > 0 {
                                    Rectangle().fill(SiteTheme.border).frame(height: 1)
                                        .padding(.leading, 76)
                                }
                                NavigationLink {
                                    destination(for: tool)
                                } label: {
                                    ToolRow(tool: tool)
                                }
                                .buttonStyle(ToolRowButtonStyle())
                            }
                        }
                        .siteCard()
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 28)
                .padding(.horizontal, 16)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .background(SiteTheme.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .toolbarBackground(SiteTheme.background, for: .navigationBar)
        }
    }

    // MARK: - Help

    private var helpCard: some View {
        let provider = providers.first ?? .crackVPN
        return VStack(spacing: 0) {
            SiteSectionTitle(text: String(localized: "Help"))
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 14)
            Rectangle().fill(SiteTheme.border).frame(height: 1)
            NavigationLink {
                InstructionView(provider: provider)
            } label: {
                HelpRow(title: String(localized: "Instructions"), subtitle: String(localized: "How to connect in 4 steps"), symbol: "list.number", tint: .green, trailing: "chevron.right")
            }
            .buttonStyle(ToolRowButtonStyle())
            Rectangle().fill(SiteTheme.border).frame(height: 1).padding(.leading, 76)
            Link(destination: provider.telegramBotURL) {
                HelpRow(title: String(localized: "Invite a Friend"), subtitle: String(localized: "Your invite link is in the bot"), symbol: "person.2.fill", tint: .orange, trailing: "arrow.up.right")
            }
            .buttonStyle(ToolRowButtonStyle())
        }
        .siteCard()
    }

    // MARK: - Destinations

    @ViewBuilder
    private func destination(for tool: Tool) -> some View {
        switch tool {
        case .energy:
            EnergyView()
        case .data:
            DataView()
        case .personalization:
            PersonalizationView()
        case .tunnel:
            TunnelView()
        case .purify:
            PurifyView()
        case .routing:
            RoutingView()
        case .mitm:
            MITMView()
        case .modules:
            ModulesView()
        case .certificates:
            CertificatesView()
        case .scenes:
            ScenesView()
        case .diagnosis:
            DiagnosisView()
        case .about:
            AboutView()
        }
    }
}

// MARK: - Help rows

private struct HelpRow: View {
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color
    let trailing: String

    var body: some View {
        HStack(spacing: 16) {
            SiteIconTile(symbol: symbol, tint: tint, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(SiteTheme.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: trailing)
                .font(.footnote.weight(.bold))
                .foregroundStyle(.white.opacity(0.5))
                .frame(width: 30, height: 30)
                .background(SiteTheme.cardRaised, in: .circle)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(.rect)
    }
}

// MARK: - Instructions

private struct InstructionView: View {
    let provider: ServiceProvider

    private struct Step: Identifiable {
        let id: Int
        let title: String
        let text: String
    }

    private var steps: [Step] {
        [
            Step(id: 1, title: String(localized: "Get a subscription"),
                 text: String(localized: "Buy or renew it in the Telegram bot. The bot gives you a subscription link.")),
            Step(id: 2, title: String(localized: "Add it to the app"),
                 text: String(localized: "Copy the link and tap + on the Home screen: the app picks it up from the clipboard. You can also scan its QR code.")),
            Step(id: 3, title: String(localized: "Turn on the VPN"),
                 text: String(localized: "Tap the big button. The first time, iOS asks to add a VPN configuration: tap Allow.")),
            Step(id: 4, title: String(localized: "Choose a server"),
                 text: String(localized: "Auto-select picks the fastest server. You can choose any other in the list.")),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 0) {
                    SiteSectionTitle(text: String(localized: "Connection"))
                        .padding(.horizontal, 20)
                        .padding(.top, 18)
                        .padding(.bottom, 14)
                    ForEach(steps) { step in
                        Rectangle().fill(SiteTheme.border).frame(height: 1)
                        HStack(alignment: .top, spacing: 14) {
                            Text("\(step.id)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.8))
                                .frame(width: 30, height: 30)
                                .overlay(Circle().stroke(.white.opacity(0.3)))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(step.title)
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                Text(step.text)
                                    .font(.subheadline)
                                    .foregroundStyle(SiteTheme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(16)
                    }
                }
                .siteCard()

                VStack(alignment: .leading, spacing: 10) {
                    SiteSectionTitle(text: String(localized: "Not working?"))
                    Text("Tap Update on the subscription card, check that the subscription has not expired, and choose another server. If it still does not work, write to support.")
                        .font(.subheadline)
                        .foregroundStyle(SiteTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Link(destination: provider.telegramBotURL) {
                        Label("Open the Bot", systemImage: "paperplane.fill")
                    }
                    .buttonStyle(SitePrimaryButtonStyle(tint: SiteTheme.green))
                    .padding(.top, 4)
                }
                .siteCard(padding: 20)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
        .background(SiteTheme.background.ignoresSafeArea())
        .navigationTitle(String(localized: "Instructions"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Row

private struct ToolRow: View {
    let tool: Tool

    var body: some View {
        HStack(spacing: 16) {
            SiteIconTile(symbol: tool.symbol, tint: tool.tint, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(tool.name)
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(tool.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(SiteTheme.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(.white.opacity(0.5))
                .frame(width: 30, height: 30)
                .background(SiteTheme.cardRaised, in: .circle)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(.rect)
    }
}

private struct ToolRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Color.white.opacity(0.05) : .clear)
    }
}
