import AppKit
import SwiftUI
import KeepAliveCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var item: NSStatusItem?
    private let panel = NSPopover()
    private let controller = Controller()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.item = item
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        let host = NSHostingController(rootView: Panel(model: controller))
        host.sizingOptions = [.preferredContentSize]
        panel.contentViewController = host
        panel.behavior = .transient
        controller.changed = { [weak self] in self?.updateIcon() }
        controller.refresh()
        updateIcon()
    }

    private func updateIcon() {
        let icon = controller.active ? "cup.and.saucer.fill" : "cup.and.saucer"
        let status = controller.active ? controller.summary : "Desligado"
        item?.button?.image = NSImage(systemSymbolName: icon, accessibilityDescription: "Mac KeepAlive • " + status)
        item?.button?.image?.isTemplate = true
        item?.button?.toolTip = "Mac KeepAlive • \(status)\nClique secundário para ligar ou desligar."
    }

    @objc private func clicked() {
        guard let button = item?.button else { return }
        controller.refresh()
        if NSApp.currentEvent?.type == .rightMouseUp {
            controller.toggle()
            if controller.problem == nil { return }
        } else if panel.isShown {
            panel.performClose(nil)
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        panel.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        panel.contentViewController?.view.window?.makeKey()
    }

    func applicationWillTerminate(_ notification: Notification) { controller.shutdown() }
}

@main
struct MacKeepAlive {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
