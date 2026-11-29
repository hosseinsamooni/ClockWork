import AppKit
import SwiftUI

/// Quiet neutral card surface with a 1px hairline border.
struct SurfaceCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let background: Color
    let borderColor: Color

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(background, in: shape)
            .overlay(
                shape.strokeBorder(borderColor, lineWidth: 1)
            )
    }
}

extension View {
    func surfaceCard(
        cornerRadius: CGFloat = 10,
        background: Color,
        borderColor: Color
    ) -> some View {
        modifier(
            SurfaceCardModifier(
                cornerRadius: cornerRadius,
                background: background,
                borderColor: borderColor
            )
        )
    }
}

/// Borderless, non-activating menu bar panel that can become key for text input
/// and keyboard navigation without stealing application activation.
@MainActor
final class GlassMenuBarPanel: NSPanel {
    var onCancelOperation: (() -> Void)?

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .statusBar
        collectionBehavior = [.transient, .ignoresCycle, .moveToActiveSpace]
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onCancelOperation?()
    }
}

/// `NSHostingView` subclass that notifies when SwiftUI's intrinsic content size changes.
@MainActor
final class SizingHostingView<Content: View>: NSHostingView<Content> {
    var onIntrinsicSizeChange: ((CGSize) -> Void)?
    private var lastReportedSize: CGSize = .zero

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        let nextSize = intrinsicContentSize
        guard nextSize.width > 0, nextSize.height > 0 else { return }
        guard abs(nextSize.width - lastReportedSize.width) > 0.5
            || abs(nextSize.height - lastReportedSize.height) > 0.5
        else { return }
        lastReportedSize = nextSize
        onIntrinsicSizeChange?(nextSize)
    }
}

/// Builds the panel's root container view using native `NSGlassEffectView` on macOS 26+
/// and `NSVisualEffectView` (`.hudWindow`, `.behindWindow`, `.active`) on earlier macOS.
@MainActor
enum GlassPanelContainerFactory {
    static let cornerRadius: CGFloat = 20

    static func makeContainer<Content: View>(
        rootView: Content,
        onIntrinsicSizeChange: @escaping (CGSize) -> Void
    ) -> (container: NSView, hostingView: SizingHostingView<Content>) {
        let hostingView = SizingHostingView(rootView: rootView)
        hostingView.sizingOptions = [.intrinsicContentSize]
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        hostingView.autoresizingMask = [.width, .height]
        hostingView.onIntrinsicSizeChange = onIntrinsicSizeChange

        if #available(macOS 26.0, *) {
            let glassView = NSGlassEffectView()
            glassView.cornerRadius = cornerRadius
            glassView.style = .regular
            glassView.clipsToBounds = true
            glassView.contentView = hostingView
            return (glassView, hostingView)
        } else {
            let effectView = NSVisualEffectView()
            effectView.material = .hudWindow
            effectView.blendingMode = .behindWindow
            effectView.state = .active
            effectView.wantsLayer = true
            effectView.layer?.cornerRadius = cornerRadius
            effectView.layer?.masksToBounds = true
            effectView.layer?.cornerCurve = .continuous
            hostingView.frame = effectView.bounds
            effectView.addSubview(hostingView)
            return (effectView, hostingView)
        }
    }
}
