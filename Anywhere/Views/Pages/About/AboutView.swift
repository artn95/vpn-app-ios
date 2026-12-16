//
//  AboutView.swift
//  Anywhere
//
//  Created by NodePassProject on 8/21/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct AboutView: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(ServiceProvider.allCases, id: \.self) { provider in
                        Link(destination: provider.telegramBotURL) {
                            HStack(spacing: 12) {
                                Image(provider.logoImageName)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 30, height: 30)
                                    .clipShape(.rect(cornerRadius: 8))
                                Text(provider.displayName)
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .font(.footnote.bold())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("Services")
                }

                Section {
                    NavigationLink {
                        AcknowledgementsView()
                    } label: {
                        TextWithColorfulIcon(title: "Acknowledgements", systemName: "doc.text.fill", foregroundStyle: .white, backgroundStyle: .gray.gradient)
                    }
                    Text("AirX3 is based on Anywhere by NodePassProject and is distributed under the GPL-3.0 license.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } footer: {
                    NavigationLink {
                        AdvancedSettingsView()
                    } label: {
                        HStack {
                            Text("Advanced Settings")
                                .font(.body)
                            Image(systemName: "chevron.right")
                                .font(.footnote.bold())
                        }
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle("About")
        }
    }
}
