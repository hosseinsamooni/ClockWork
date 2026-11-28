import AppKit
import ClockWorkCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var onOpenURL: ((URL) -> Void)? {
        didSet {
            guard let onOpenURL, !pendingURLs.isEmpty else { return }
            let urls = pendingURLs
            pendingURLs.removeAll()
            for url in urls {
                onOpenURL(url)
            }
        }
    }

    private var pendingURLs: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if let onOpenURL {
            for url in urls {
                onOpenURL(url)
            }
        } else {
            pendingURLs.append(contentsOf: urls)
        }
    }
}

@main
struct ClockWorkApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var viewModel = ClockWorkViewModel()

    var body: some Scene {
        MenuBarExtra {
            PopoverContentView(viewModel: viewModel)
        } label: {
            Image(systemName: "clock")
                .onAppear {
                    appDelegate.onOpenURL = { url in
                        viewModel.handleURL(url)
                    }
                }
                .onOpenURL { url in
                    viewModel.handleURL(url)
                }
        }
        .menuBarExtraStyle(.window)
    }
}
