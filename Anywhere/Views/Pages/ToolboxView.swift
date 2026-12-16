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

    private static let horizontalPadding: CGFloat = 20
    private static let sectionSpacing: CGFloat = 26
    private static let cardSpacing: CGFloat = 10
    private static let columns = [GridItem(.adaptive(minimum: 160), spacing: cardSpacing)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    ForEach(ToolSection.allCases) { section in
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
