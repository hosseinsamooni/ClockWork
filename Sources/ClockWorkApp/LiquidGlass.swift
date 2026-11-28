import AppKit
import SwiftUI

/// Configures the hosting `MenuBarExtra` window with soft continuous corners and a transparent backing
/// so translucent/liquid-glass surfaces can refract the desktop behind the popover.
struct SoftWindowCornerAccessor: NSViewRepresentable {
    let cornerRadius: CGFloat

    func makeNSView(context: Context) -> WindowObserverView {
        let view = WindowObserverView()
        view.cornerRadius = cornerRadius
        return view
    }

    func updateNSView(_ nsView: WindowObserverView, context: Context) {
        nsView.cornerRadius = cornerRadius
        nsView.applyWindowStyling()
    }
}

final class WindowObserverView: NSView {
    var cornerRadius: CGFloat = 32

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyWindowStyling()
    }

    override func layout() {
        super.layout()
        applyWindowStyling()
    }

    func applyWindowStyling() {
        guard let window else { return }
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true

        if let contentView = window.contentView {
            roundLayer(of: contentView, radius: cornerRadius)
            if let superview = contentView.superview {
                roundLayer(of: superview, radius: cornerRadius)
            }
        }
        window.invalidateShadow()
    }

    private func roundLayer(of view: NSView, radius: CGFloat) {
        view.wantsLayer = true
        view.layer?.cornerRadius = radius
        view.layer?.cornerCurve = .continuous
        view.layer?.masksToBounds = true
    }
}

/// Behind-window blur fallback for macOS 14–25.
struct VisualEffectSurface: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
    }
}

/// Groups sibling Liquid Glass tiles so macOS 26+ can blend and refract light across them.
struct LiquidGlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

/// Applies Liquid Glass (optical refraction + specular rim) on macOS 26+, with a refractive-rim material fallback on macOS 14–25.
struct LiquidGlassTileModifier: ViewModifier {
    let cornerRadius: CGFloat
    let tint: Color
    let borderColor: Color
    let isInteractive: Bool

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        if #available(macOS 26.0, *) {
            content
                .glassEffect(
                    isInteractive
                        ? .regular.tint(tint).interactive()
                        : .regular.tint(tint),
                    in: shape
                )
                .overlay(
                    shape
                        .strokeBorder(refractionRimGradient, lineWidth: 0.75)
                )
        } else {
            content
                .background(
                    ZStack {
                        VisualEffectSurface(material: .hudWindow, blendingMode: .withinWindow)
                        tint
                    }
                    .clipShape(shape)
                )
                .overlay(
                    shape
                        .strokeBorder(refractionRimGradient, lineWidth: 0.9)
                )
        }
    }

    private var refractionRimGradient: LinearGradient {
        let highlight = Color.white.opacity(colorScheme == .dark ? 0.28 : 0.65)
        let mid = borderColor
        let shadow = borderColor.opacity(0.45)
        return LinearGradient(
            colors: [highlight, mid, shadow],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

extension View {
    func liquidGlassTile(
        cornerRadius: CGFloat = 20,
        tint: Color,
        borderColor: Color,
        isInteractive: Bool = false
    ) -> some View {
        modifier(
            LiquidGlassTileModifier(
                cornerRadius: cornerRadius,
                tint: tint,
                borderColor: borderColor,
                isInteractive: isInteractive
            )
        )
    }

    @ViewBuilder
    func clearWindowContainerBackground() -> some View {
        if #available(macOS 15.0, *) {
            self.containerBackground(.clear, for: .window)
        } else {
            self
        }
    }
}
