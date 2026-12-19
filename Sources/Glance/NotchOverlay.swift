import AppKit
import Observation
import SwiftUI

/// Size of the notch (or a stand-in on screens without one) and of the reminder that grows out of it.
struct NotchGeometry: Equatable {
    var notchWidth: CGFloat
    var notchHeight: CGFloat
    var hasNotch: Bool

    static let sideWidth: CGFloat = 92  // room for the icon and the digits beside the notch
    static let lineHeight: CGFloat = 30  // the text line under the notch
    static let ear: CGFloat = 8  // the outward curve where the shape meets the top edge

    init(screen: NSScreen) {
        let top = screen.safeAreaInsets.top
        if top > 0, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            notchWidth = screen.frame.width - left.width - right.width
            notchHeight = top
            hasNotch = true
        } else {
            notchWidth = 180
            notchHeight = max(NSStatusBar.system.thickness, 24)
            hasNotch = false
        }
    }

    var collapsed: CGSize {
        hasNotch ? CGSize(width: notchWidth, height: notchHeight) : CGSize(width: notchWidth * 0.6, height: 0)
    }

    var expanded: CGSize {
        CGSize(width: notchWidth + 2 * Self.sideWidth, height: notchHeight + Self.lineHeight)
    }

    /// The window is a little larger than the shape so the spring can overshoot.
    var windowSize: CGSize {
        CGSize(width: expanded.width + 2 * Self.ear + 24, height: expanded.height + 16)
    }
}

@MainActor @Observable
final class OverlayState {
    var expanded = false
    var geometry: NotchGeometry?
    var hovering = false
}

/// Shows the break reminder growing out of the notch, without taking focus.
@MainActor
final class NotchOverlayController {
    private let engine: TimerEngine
    private let state = OverlayState()
    private var panel: OverlayPanel?
    private var isShowing = false
    private var hideWork: DispatchWorkItem?

    init(engine: TimerEngine) {
        self.engine = engine
    }

    func show() {
        hideWork?.cancel()
        hideWork = nil
        guard let screen = Self.targetScreen() else { return }
        let geometry = NotchGeometry(screen: screen)

        let panel = self.panel ?? makePanel()
        self.panel = panel
        state.geometry = geometry
        let size = geometry.windowSize
        panel.setFrame(
            NSRect(x: screen.frame.midX - size.width / 2, y: screen.frame.maxY - size.height,
                   width: size.width, height: size.height),
            display: false)

        if !isShowing {
            isShowing = true
            engine.addTickClient()
            state.expanded = false
            panel.orderFrontRegardless()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { [weak self] in
                withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) { self?.state.expanded = true }
            }
        }
    }

    func hide() {
        guard isShowing else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.95)) { state.expanded = false }
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.isShowing else { return }
            self.isShowing = false
            self.panel?.orderOut(nil)
            self.engine.removeTickClient()
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: work)
    }

    private func makePanel() -> OverlayPanel {
        let panel = OverlayPanel()
        let host = NSHostingView(rootView: NotchOverlayView(engine: engine, state: state))
        host.sizingOptions = []
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        return panel
    }

    /// The built-in display if it has a notch, otherwise the screen with the mouse on it.
    private static func targetScreen() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        let underMouse = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
        if let s = underMouse, s.safeAreaInsets.top > 0 { return s }
        return NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? underMouse ?? NSScreen.main
    }
}

final class OverlayPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isMovable = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        isReleasedWhenClosed = false
    }

    // Allow the window to sit in the menu bar area.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

struct NotchOverlayView: View {
    let engine: TimerEngine
    let state: OverlayState

    var body: some View {
        if let g = state.geometry {
            let size = state.expanded ? g.expanded : g.collapsed
            ZStack(alignment: .top) {
                NotchShape(ear: NotchGeometry.ear, radius: state.expanded ? 18 : 9)
                    .fill(.black)
                    .frame(width: size.width + 2 * NotchGeometry.ear, height: size.height)

                content(g)
                    .frame(width: size.width, height: size.height, alignment: .top)
                    .clipped()
                    .opacity(state.expanded ? 1 : 0)
                    .blur(radius: state.expanded ? 0 : 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .onHover { state.hovering = $0 }
            .environment(\.colorScheme, .dark)
        }
    }

    private func content(_ g: NotchGeometry) -> some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "eye")
                    .font(.system(size: 14, weight: .semibold))
                    .symbolEffect(.bounce, value: state.expanded)
                    .foregroundStyle(.mint)
                Spacer()
                CountdownText(seconds: engine.displaySeconds, size: 15, compact: true)
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 22)
            .frame(height: g.notchHeight)

            ZStack {
                if state.hovering {
                    Button("Skip break") { engine.skip() }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .transition(.blurReplace)
                } else {
                    Text("Look at something far away")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .transition(.blurReplace)
                }
            }
            .animation(.smooth(duration: 0.25), value: state.hovering)
            .frame(height: NotchGeometry.lineHeight - 8)
        }
    }
}

/// The notch outline: square top with small outward curves, rounded bottom corners.
struct NotchShape: Shape {
    var ear: CGFloat
    var radius: CGFloat

    var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        guard w > 0, h > 0 else { return Path() }
        let e = min(ear, h, w / 4)
        let r = max(0, min(radius, (w - 2 * e) / 2, h - e))
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 0))
        p.addQuadCurve(to: CGPoint(x: e, y: e), control: CGPoint(x: e, y: 0))
        p.addLine(to: CGPoint(x: e, y: h - r))
        p.addQuadCurve(to: CGPoint(x: e + r, y: h), control: CGPoint(x: e, y: h))
        p.addLine(to: CGPoint(x: w - e - r, y: h))
        p.addQuadCurve(to: CGPoint(x: w - e, y: h - r), control: CGPoint(x: w - e, y: h))
        p.addLine(to: CGPoint(x: w - e, y: e))
        p.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w - e, y: 0))
        p.closeSubpath()
        return p
    }
}
