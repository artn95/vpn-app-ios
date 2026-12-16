//
//  AboutView.swift
//  CrackX3
//
//  Only the app's name and version. A one-line license note stays at the
//  bottom: CrackX3 is based on Anywhere (GPL-3.0), which requires it.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct AboutView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        ZStack {
            SiteTheme.background.ignoresSafeArea()
            VStack(spacing: 14) {
                Spacer()
                Image("Logo-AirX3")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .clipShape(.rect(cornerRadius: 24))
                    .overlay(RoundedRectangle(cornerRadius: 24).stroke(SiteTheme.border))
                Text("CrackX3")
                    .font(.title.weight(.bold))
                    .foregroundStyle(.white)
                Text("Version \(version)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(SiteTheme.textSecondary)
                Spacer()
                Text("Based on Anywhere (GPL-3.0)")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.3))
                    .padding(.bottom, 12)
            }
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}
