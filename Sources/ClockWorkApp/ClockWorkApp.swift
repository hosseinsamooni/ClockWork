import AppKit
import ClockWorkCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let viewModel = ClockWorkViewModel()
    private var panelController: MenuBarPanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        panelController = MenuBarPanelController(viewModel: viewModel)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            viewModel.handleURL(url)
        }
    }
}

@main
struct ClockWorkApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
private final class MenuBarPanelController: NSObject {
    private let viewModel: ClockWorkViewModel
    private let statusItem: NSStatusItem
    private let panel: GlassMenuBarPanel
    private let hostingView: SizingHostingView<PopoverContentView>

    private var topAnchorY: CGFloat?
    private var anchorVisibleFrame: NSRect?
    private var buttonMidX: CGFloat?

    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var localKeyMonitor: Any?
    private var resignActiveObserver: NSObjectProtocol?
    private var resignKeyObserver: NSObjectProtocol?

    private let menuBarGap: CGFloat = 6
    private let screenEdgePadding: CGFloat = 8
    private let defaultWidth: CGFloat = 396
    private var isClosing = false

    init(viewModel: ClockWorkViewModel) {
        self.viewModel = viewModel
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.panel = GlassMenuBarPanel(contentRect: NSRect(x: 0, y: 0, width: 396, height: 480))

        var sizeChangeHandler: ((CGSize) -> Void)?
        let (container, hosting) = GlassPanelContainerFactory.makeContainer(
            rootView: PopoverContentView(viewModel: viewModel),
            onIntrinsicSizeChange: { newSize in
                sizeChangeHandler?(newSize)
            }
        )
        self.hostingView = hosting

        super.init()

        sizeChangeHandler = { [weak self] newSize in
            Task { @MainActor [weak self] in
                self?.handlePreferredSizeChange(newSize)
            }
        }

        panel.contentView = container
        panel.onCancelOperation = { [weak self] in
            self?.closePanel()
        }

        configureStatusItem()
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        let image = Bundle.main.image(forResource: "MenuBarIcon")
            ?? NSImage(systemSymbolName: "clock", accessibilityDescription: "ClockWork")
        image?.isTemplate = true
        image?.accessibilityDescription = "ClockWork"
        button.image = image
        button.target = self
        button.action = #selector(togglePanel(_:))
    }

    @objc private func togglePanel(_ sender: Any?) {
        if panel.isVisible && !isClosing {
            closePanel()
        } else {
            openPanel()
        }
    }

    private func openPanel() {
        isClosing = false
        updateAnchorFromStatusItem()

        hostingView.layoutSubtreeIfNeeded()
        let fittingSize = hostingView.fittingSize
        let initialSize = CGSize(
            width: fittingSize.width > 0 ? fittingSize.width : defaultWidth,
            height: fittingSize.height > 0 ? fittingSize.height : 480
        )

        let targetFrame = frameForSize(initialSize)
        installDismissMonitors()

        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.setFrame(targetFrame, display: true)
            panel.makeKeyAndOrderFront(nil)
            return
        }

        let startFrame = NSRect(
            x: targetFrame.origin.x,
            y: targetFrame.origin.y + 8,
            width: targetFrame.width,
            height: max(120, targetFrame.height - 10)
        )
        panel.setFrame(startFrame, display: true)
        panel.makeKeyAndOrderFront(nil)

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
            panel.animator().setFrame(targetFrame, display: true)
        }
    }

    private func closePanel() {
        guard panel.isVisible, !isClosing else { return }
        tearDownDismissMonitors()

        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.orderOut(nil)
            topAnchorY = nil
            anchorVisibleFrame = nil
            buttonMidX = nil
            return
        }

        isClosing = true
        let currentFrame = panel.frame
        let endFrame = NSRect(
            x: currentFrame.origin.x,
            y: currentFrame.origin.y + 6,
            width: currentFrame.width,
            height: max(120, currentFrame.height - 8)
        )

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.12
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(endFrame, display: true)
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.isClosing else { return }
                self.isClosing = false
                self.panel.orderOut(nil)
                self.topAnchorY = nil
                self.anchorVisibleFrame = nil
                self.buttonMidX = nil
            }
        })
    }

    private func updateAnchorFromStatusItem() {
        guard let button = statusItem.button,
              let buttonWindow = button.window
        else {
            let fallbackVisibleFrame = NSScreen.main?.visibleFrame
                ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            topAnchorY = fallbackVisibleFrame.maxY - menuBarGap
            anchorVisibleFrame = fallbackVisibleFrame
            buttonMidX = fallbackVisibleFrame.midX
            return
        }

        let buttonRectInWindow = button.convert(button.bounds, to: nil)
        let buttonScreenRect = buttonWindow.convertToScreen(buttonRectInWindow)
        let screen = buttonWindow.screen ?? NSScreen.main ?? NSScreen.screens.first
        let visibleFrame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        topAnchorY = buttonScreenRect.minY - menuBarGap
        anchorVisibleFrame = visibleFrame
        buttonMidX = buttonScreenRect.midX
    }

    private func frameForSize(_ size: CGSize) -> NSRect {
        let visibleFrame = anchorVisibleFrame
            ?? NSScreen.main?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let topY = topAnchorY ?? (visibleFrame.maxY - menuBarGap)
        let midX = buttonMidX ?? visibleFrame.midX

        let desiredX = midX - size.width / 2
        let minX = visibleFrame.minX + screenEdgePadding
        let maxX = max(minX, visibleFrame.maxX - size.width - screenEdgePadding)
        let originX = max(minX, min(desiredX, maxX))
        let originY = topY - size.height

        return NSRect(x: originX, y: originY, width: size.width, height: size.height)
    }

    private func handlePreferredSizeChange(_ newSize: CGSize) {
        guard panel.isVisible else { return }
        let targetFrame = frameForSize(newSize)
        let currentFrame = panel.frame
        guard abs(targetFrame.width - currentFrame.width) > 0.5
            || abs(targetFrame.height - currentFrame.height) > 0.5
            || abs(targetFrame.origin.x - currentFrame.origin.x) > 0.5
            || abs(targetFrame.origin.y - currentFrame.origin.y) > 0.5
        else { return }

        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.setFrame(targetFrame, display: true)
        } else {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                panel.animator().setFrame(targetFrame, display: true)
            }
        }
    }

    private func installDismissMonitors() {
        tearDownDismissMonitors()

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.closePanel()
            }
        }

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            guard let self else { return event }
            if event.window === self.panel || event.window === self.statusItem.button?.window {
                return event
            }
            self.closePanel()
            return event
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.keyCode == 53 else { return event }
            self.closePanel()
            return nil
        }

        resignActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: NSApp,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.closePanel()
            }
        }

        resignKeyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.closePanel()
            }
        }
    }

    private func tearDownDismissMonitors() {
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
            self.localMouseMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
        if let resignActiveObserver {
            NotificationCenter.default.removeObserver(resignActiveObserver)
            self.resignActiveObserver = nil
        }
        if let resignKeyObserver {
            NotificationCenter.default.removeObserver(resignKeyObserver)
            self.resignKeyObserver = nil
        }
    }
}
