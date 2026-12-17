//
//  ControlPreviewView.swift
//
//  DEBUG only: draws the Control Center button with the same symbol and
//  colors, so it can be shown on a simulator screenshot.
//

#if DEBUG
import SwiftUI

struct ControlPreviewView: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.18), Color(white: 0.05)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 40) {
                Text(verbatim: "Пункт управления: кнопка CrackX3")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.8))
                HStack(spacing: 28) {
                    item(caption: "Выключено", isOn: false, tint: .gray)
                    item(caption: "CrackVPN", isOn: true, tint: Color(red: 0.0, green: 0.9, blue: 0.0))
                    item(caption: "VPN-X3", isOn: true, tint: Color(red: 0.12, green: 0.53, blue: 0.95))
                }
            }
        }
    }

    private func item(caption: String, isOn: Bool, tint: Color) -> some View {
        VStack(spacing: 10) {
            Image("crackx3.shield")
                .font(.system(size: 34))
                .foregroundStyle(isOn ? tint : .white)
                .frame(width: 84, height: 84)
                .background(isOn ? Color.white : Color.white.opacity(0.16), in: .circle)
            Text(verbatim: caption)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.7))
        }
    }
}
#endif
