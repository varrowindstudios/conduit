#if os(iOS)
import BackgroundTasks
import UserNotifications

/// Follows a build or an upload after someone leaves the app, and tells them how it ended.
@MainActor
final class CDTBuildWatch {
    private static let interval = Duration.seconds(5)
    private static let progressUnits: Int64 = 10_000

    /// iOS ends a task as failed when its progress stands still for about half a minute.
    private enum Pulse {
        static let interval = Duration.seconds(1)
        /// How many to send while the Mac doesn't answer. After that, iOS is right to end it.
        static let mostUnanswered = 180
    }

    /// Has to start while the app is on screen, right after someone starts it.
    func follow(_ work: CDTFollowedWork, of project: CDTProject, on mac: CDTMac) async {
        // Each needs a name of its own, because iOS doesn't allow the same one twice.
        let name = "\(Bundle.main.bundleIdentifier!).build.\(UUID().uuidString)"
        let isRegistered = BGTaskScheduler.shared.register(forTaskWithIdentifier: name, using: .main) { task in
            guard let task = task as? BGContinuedProcessingTask else { return }
            MainActor.assumeIsolated { self.run(task, following: work, of: project, on: mac) }
        }
        guard isRegistered else { return NSLog("Conduit's background task isn't in its Info.plist") }
        let request = BGContinuedProcessingTaskRequest(
            identifier: name, title: project.name, subtitle: String(localized: work.step(in: project))
        )
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            NSLog("Conduit can't follow it in the background: \(error)")
        }
        do {
            try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        } catch {
            NSLog("Conduit couldn't ask to send notifications: \(error)")
        }
    }

    private func run(
        _ task: BGContinuedProcessingTask, following work: CDTFollowedWork, of project: CDTProject, on mac: CDTMac
    ) {
        task.progress.totalUnitCount = Self.progressUnits
        let pulse = Task { await keepAlive(task.progress, on: mac) }
        let watch = Task {
            defer { pulse.cancel() }
            let ending = await ending(of: work, in: project, on: mac) { current in
                task.updateTitle(current.name, subtitle: String(localized: work.step(in: current)))
                let units = Int64(work.progress(in: current) * Double(Self.progressUnits))
                // The pulse can be slightly ahead, and the bar shouldn't go back.
                task.progress.completedUnitCount = max(task.progress.completedUnitCount, units)
            }
            if let ending { await announce(ending, of: project) }
            task.setTaskCompleted(success: ending != nil)
        }
        // Someone dismissed it, or iOS needs the resources. The Mac keeps building either way.
        task.expirationHandler = { watch.cancel() }
    }

    /// Moves the bar a little between the Mac's answers, which can be slow or missing on a poor connection.
    private func keepAlive(_ progress: Progress, on mac: CDTMac) async {
        var unanswered = 0
        while unanswered < Pulse.mostUnanswered {
            try? await Task.sleep(for: Pulse.interval)
            guard !Task.isCancelled else { return }
            unanswered = mac.isReachable ? 0 : unanswered + 1
            // Only the end fills the bar.
            progress.completedUnitCount = min(progress.completedUnitCount + 1, progress.totalUnitCount - 1)
        }
    }

    /// Waits until it's over and says how it went. Nil when there's nothing to follow anymore.
    private func ending(
        of work: CDTFollowedWork, in project: CDTProject, on mac: CDTMac, report: (CDTProject) -> Void
    ) async -> LocalizedStringResource? {
        while !Task.isCancelled {
            guard let current = mac.projects.first(where: { $0.id == project.id }) else { return nil }
            guard work.isRunning(in: current) else { return work.ending(in: current) }
            report(current)
            try? await Task.sleep(for: Self.interval)
            await mac.refresh()
        }
        return nil
    }

    /// iOS doesn't show it while the app is on screen.
    private func announce(_ ending: LocalizedStringResource, of project: CDTProject) async {
        let content = UNMutableNotificationContent()
        content.title = project.name
        content.body = String(localized: ending)
        content.sound = .default
        let request = UNNotificationRequest(identifier: project.id.uuidString, content: content, trigger: nil)
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            NSLog("Conduit couldn't announce the end: \(error)")
        }
    }
}
#endif
