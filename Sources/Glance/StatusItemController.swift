import AppKit
import Observation
import SwiftUI

/// The menu bar icon and the panel it opens.
@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let engine: TimerEngine
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()

    init(engine: TimerEngine, settings: Settings) {
        self.engine = engine
        super.init()

        let host = NSHostingController(rootView: PanelView(settings: settings, engine: engine, login: LoginItem()))
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self

        if let button = item.button {
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        trackIcon()
    }

    /// Left click opens the panel; right click (or Control-click) shows the Quit menu.
    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            togglePanel()
        }
    }

    private func showMenu() {
        popover.performClose(nil)
        let menu = NSMenu()
        let quit = NSMenuItem(title: "Quit Glance", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
        // Attach the menu just for this click so a left click keeps opening the panel.
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    private func togglePanel() {
        guard let button = item.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    func popoverWillShow(_ notification: Notification) { engine.addTickClient() }
    func popoverDidClose(_ notification: Notification) { engine.removeTickClient() }

    /// Redraws the icon only when the phase or pause state changes, never on ticks.
    private func trackIcon() {
        withObservationTracking {
            updateIcon()
        } onChange: { [weak self] in
            DispatchQueue.main.async { self?.trackIcon() }
        }
    }

    private func updateIcon() {
        let name: String
        let label: String
        if engine.isPaused {
            name = "eye.slash"; label = "Glance (paused)"
        } else if engine.phase == .rest {
            name = "eye.fill"; label = "Glance (break)"
        } else {
            name = "eye"; label = "Glance"
        }
        let image = NSImage(systemSymbolName: name, accessibilityDescription: label)
        image?.isTemplate = true
        item.button?.image = image
    }
}
