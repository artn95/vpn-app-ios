//
//  PersonalizationView.swift
//  Anywhere
//
//  Created by NodePassProject on 6/20/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct PersonalizationView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(VoyagerStore.self) private var voyagerStore

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            List {
                // The app icon follows the subscription's service (see ProviderBranding).
                Section {
                    NavigationLink {
                        CustomizeThemeView()
                    } label: {
                        TextWithColorfulIcon(title: "Theme", systemName: "paintbrush.fill", foregroundStyle: .white, backgroundStyle: .pink.gradient)
                    }
                }
            }
            .navigationTitle("Personalization")
        }
    }
}
