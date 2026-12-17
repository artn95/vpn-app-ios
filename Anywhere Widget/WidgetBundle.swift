//
//  WidgetBundle.swift
//  Anywhere
//
//  Created by NodePassProject on 4/6/26.
//

import WidgetKit
import SwiftUI
import AnywhereCore

@main
struct AnywhereWidgetBundle: WidgetBundle {
    var body: some Widget {
        // Only the VPN switch: routing modes are set on the server.
        VPNToggleControl()
    }
}
