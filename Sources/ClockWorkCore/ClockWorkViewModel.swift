import AppKit
import Foundation
import Observation

@MainActor
@Observable
public final class ClockWorkViewModel {
    private let service: any ClockWorkServiceProtocol

    public var state: SystemTimeState
    public var now: Date = Date()
    public var manualDate: Date = Date()
    public var isApplying: Bool = false
    public var errorMessage: String?
    public var isEditingNTP: Bool = false

    public private(set) var timeZoneCities: [TimeZoneCity]
    public private(set) var regions: [RegionOption]

    private var timer: Timer?
    private var notificationObservers: [NSObjectProtocol] = []
    private let postWriteRefreshDelay: Duration
    private var delayedRefreshTask: Task<Void, Never>?

    public init(
        service: any ClockWorkServiceProtocol = ClockWorkService(),
        startTimer: Bool = true,
        observeNotifications: Bool = true,
        postWriteRefreshDelay: Duration = .seconds(1)
    ) {
        self.service = service
        self.postWriteRefreshDelay = postWriteRefreshDelay
        let initialState = service.readState()
        self.state = initialState
        self.now = initialState.currentDate
        self.manualDate = initialState.currentDate
        let initialLocale = Locale(identifier: initialState.regionIdentifier)
        self.timeZoneCities = ClockWorkService.allTimeZoneCities(locale: initialLocale)
        self.regions = ClockWorkService.allRegions(displayLocale: initialLocale)

        if startTimer {
            startClockTimer()
        }
        if observeNotifications {
            observeSystemNotifications()
        }
    }

    public var menuBarTimeString: String {
        let formatter = DateFormatter()
        formatter.timeZone = currentTimeZone
        formatter.locale = currentLocale
        formatter.dateFormat = state.is24HourTime ? "HH:mm" : "h:mm a"
        return formatter.string(from: now)
    }

    public var detailedDateTimeString: String {
        let formatter = DateFormatter()
        formatter.timeZone = currentTimeZone
        formatter.locale = currentLocale
        formatter.setLocalizedDateFormatFromTemplate(state.is24HourTime ? "yMMMdHHmmss" : "yMMMdhmmss")
        return formatter.string(from: now)
    }

    public var utcOffsetString: String {
        Self.utcOffsetString(for: currentTimeZone, at: now)
    }

    /// Formats a UTC offset string (e.g. `"UTC-5"`, `"UTC+5:30"`) for the given time zone and date.
    public static func utcOffsetString(for timeZone: TimeZone, at date: Date = Date()) -> String {
        let seconds = timeZone.secondsFromGMT(for: date)
        let hours = seconds / 3600
        let minutes = abs(seconds % 3600) / 60
        if minutes == 0 {
            return String(format: "UTC%+d", hours)
        }
        let sign = seconds >= 0 ? "+" : "-"
        return String(format: "UTC%@%d:%02d", sign, abs(hours), minutes)
    }

    public var currentTimeZone: TimeZone {
        TimeZone(identifier: state.timeZoneIdentifier) ?? .autoupdatingCurrent
    }

    public var currentLocale: Locale {
        Locale(identifier: state.regionIdentifier)
    }

    public func refresh() {
        let previousAutoTime = state.autoTimeEnabled
        let previousRegion = state.regionIdentifier
        let refreshed = service.readState()
        state = refreshed
        now = Date()
        if !refreshed.autoTimeEnabled {
            isEditingNTP = false
        }
        if !isApplying && (refreshed.autoTimeEnabled || previousAutoTime) {
            manualDate = now
        }
        if refreshed.regionIdentifier != previousRegion {
            let updatedLocale = currentLocale
            timeZoneCities = ClockWorkService.allTimeZoneCities(locale: updatedLocale)
            regions = ClockWorkService.allRegions(displayLocale: updatedLocale)
        }
    }

    public func dismissError() {
        errorMessage = nil
    }

    public func setAutoTime(_ enabled: Bool) {
        performUpdate(isPrivileged: true) { service in
            try service.setAutoTime(enabled)
        }
    }

    public func setNTPServer(_ server: String) {
        performUpdate(isPrivileged: true) { service in
            try service.setNTPServer(server)
        }
    }

    public func setManualDate(_ date: Date) {
        performUpdate(isPrivileged: true, syncManualDateOnSuccess: true) { service in
            try service.setManualDate(date)
        }
    }

    public func set24HourTime(_ enabled: Bool) {
        performUpdate { service in
            try service.set24HourTime(enabled)
        }
    }

    public func setAutoTimeZone(_ enabled: Bool) {
        performUpdate(isPrivileged: true) { service in
            try service.setAutoTimeZone(enabled)
        }
    }

    public func setTimeZone(_ identifier: String) {
        performUpdate(isPrivileged: true) { service in
            try service.setTimeZone(identifier)
        }
    }

    public func setRegion(_ localeIdentifier: String) {
        performUpdate { service in
            try service.setRegion(localeIdentifier)
        }
    }

    public func openSystemSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Date-Time-Settings.extension") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    public func handleURL(_ url: URL) {
        guard url.scheme?.lowercased() == "clockwork" else { return }
        let action = (url.host ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))).lowercased()
        switch action {
        case "refresh":
            refresh()
        case "open":
            refresh()
            NSApp.activate(ignoringOtherApps: true)
        default:
            refresh()
        }
    }

    private func performUpdate(
        isPrivileged: Bool = false,
        syncManualDateOnSuccess: Bool = false,
        _ operation: @escaping @Sendable (any ClockWorkServiceProtocol) throws -> Void
    ) {
        guard !isApplying else { return }
        isApplying = true
        errorMessage = nil
        let service = self.service

        Task.detached(priority: .userInitiated) { [weak self] in
            do {
                try operation(service)
                await MainActor.run {
                    guard let self else { return }
                    self.isApplying = false
                    self.refresh()
                    if syncManualDateOnSuccess {
                        self.manualDate = self.now
                    }
                    if isPrivileged {
                        self.scheduleDelayedRefresh()
                    }
                }
            } catch ClockWorkError.authorizationCancelled {
                await MainActor.run {
                    self?.isApplying = false
                    self?.refresh()
                }
            } catch {
                await MainActor.run {
                    self?.isApplying = false
                    self?.errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                    self?.refresh()
                }
            }
        }
    }

    private func scheduleDelayedRefresh() {
        delayedRefreshTask?.cancel()
        let delay = postWriteRefreshDelay
        delayedRefreshTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.refresh()
        }
    }

    private func startClockTimer() {
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.now = Date()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func observeSystemNotifications() {
        let center = NotificationCenter.default
        let systemNames: [Notification.Name] = [
            .NSSystemClockDidChange,
            .NSSystemTimeZoneDidChange,
            NSLocale.currentLocaleDidChangeNotification,
        ]
        for name in systemNames {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.refresh()
                }
            }
            notificationObservers.append(token)
        }

        let distCenter = DistributedNotificationCenter.default()
        let distNames = [
            "AppleTimePreferencesChangedNotification",
            "AppleDatePreferencesChangedNotification",
            "AppleIntlPreferencesChangedNotification",
        ]
        for name in distNames {
            let token = distCenter.addObserver(
                forName: NSNotification.Name(name),
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.refresh()
                }
            }
            notificationObservers.append(token)
        }
    }
}
