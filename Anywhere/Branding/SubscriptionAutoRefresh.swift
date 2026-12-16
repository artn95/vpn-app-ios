//
//  SubscriptionAutoRefresh.swift
//
//  Updates subscriptions automatically about once an hour: while the app
//  is open, each time it comes to the foreground, and in the background
//  when iOS allows it (Background App Refresh).
//

import Foundation
import BackgroundTasks
import AnywhereCore
import AnywhereData

@MainActor
enum SubscriptionAutoRefresh {
    static let taskIdentifier = "ru.cracknet.vpnapp.subscription-refresh"
    static let interval: TimeInterval = 60 * 60

    /// Set at launch, used by the background task.
    static var operations: Operations?
    static var store: SubscriptionStore?

    private static var isRunning = false

    /// Updates every subscription last updated more than ~an hour ago.
    static func refreshDue(force: Bool = false) async {
        guard !isRunning, let operations, let store else { return }
        isRunning = true
        defer { isRunning = false }
        for subscription in store.subscriptions {
            let age = subscription.lastUpdate.map { Date.now.timeIntervalSince($0) } ?? .infinity
            guard force || age > interval - 5 * 60 else { continue }
            try? await operations.subscriptions.refresh(subscription)
        }
    }

    /// Asks iOS to wake the app for an update in about an hour.
    static func scheduleBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = Date.now.addingTimeInterval(interval)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func runBackgroundRefresh() async {
        scheduleBackgroundRefresh()
        await refreshDue()
    }
}
