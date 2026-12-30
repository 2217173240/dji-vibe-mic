import AppKit
import Observation
import SwiftUI

/// Own the order-in, while letting AppKit own menu tracking. MenuBarExtra
/// can order its window on the previous display before invoking onAppear.
final class StatusMenu: NSObject, NSWindowDelegate {
    private let hub: Hub
    private let open: (Hub.Section) -> Void
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private lazy var locator = MenuLocator { [weak item] in item?.button?.window }
    private var panel: MenuWindow?

    init(hub: Hub, open: @escaping (Hub.Section) -> Void) {
        self.hub = hub
        self.open = open
        super.init()
        updateLabel()
        #if DVM_SDK_27 || (SWIFT_PACKAGE && compiler(>=6.4))
            if #available(macOS 27, *) {
                item.expandedInterfaceDelegate = self
                return
            }
        #endif
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
    }

    private func updateLabel() {
        guard let button = item.button else { return }
        withObservationTracking {
            if let image = NSImage(named: hub.menuIconName) {
                if button.image !== image {
                    image.isTemplate = true
                    button.image = image
                }
            } else {
                // SwiftPM builds without packaged resources.
                button.title = "DJI"
            }
            button.setAccessibilityLabel(hub.menuAccessibilityLabel)
        } onChange: { [weak self] in
            Task { @MainActor in self?.updateLabel() }
        }
    }

    @objc private func toggle() {
        if hub.menuVisible {
            dismiss()
        } else {
            item.button?.highlight(true)
            begin()
        }
    }

    private func begin() {
        guard !hub.menuVisible else { return }
        let type = NSApp.currentEvent?.type
        let click = type == .keyDown || type == .keyUp ? nil : MenuPlacement.Click(at: NSEvent.mouseLocation)
        hub.setMenuVisible(true)
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification,
            object: nil)
        locator.resolve(click) { [weak self] placement in
            guard let self, hub.menuVisible else { return }
            guard let placement else { return dismiss() }
            hub.refresh()
            let menu = MenuWindow(placement: placement)
            menu.delegate = self
            panel = menu
            menu.prepare(hub: hub) { [weak self] section in
                guard let self else { return }
                dismiss()
                DispatchQueue.main.async { [open] in open(section) }
            }
            menu.makeKeyAndOrderFront(nil)
        }
    }

    @objc private func screensChanged() {
        dismiss()
    }

    func windowDidResignKey(_ notification: Notification) {
        if notification.object as? NSWindow === panel { dismiss() }
    }

    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === panel { dismiss() }
    }

    func dismiss() {
        guard hub.menuVisible else { return }
        end()
        #if DVM_SDK_27 || (SWIFT_PACKAGE && compiler(>=6.4))
            if #available(macOS 27, *) { item.expandedInterfaceSession?.cancel() }
        #endif
    }

    private func end() {
        // A local dismissal also ends the AppKit tracking session.
        guard hub.menuVisible else { return }
        locator.cancel()
        NotificationCenter.default.removeObserver(
            self, name: NSApplication.didChangeScreenParametersNotification, object: nil)
        panel?.delegate = nil
        panel?.orderOut(nil)
        panel = nil
        hub.setMenuVisible(false)
        item.button?.highlight(false)
    }

    func stop() {
        dismiss()
        NSStatusBar.system.removeStatusItem(item)
    }
}

#if DVM_SDK_27 || (SWIFT_PACKAGE && compiler(>=6.4))
    @available(macOS 27, *)
    extension StatusMenu: NSStatusItemExpandedInterfaceDelegate {
        func statusItem(_ statusItem: NSStatusItem, didBegin session: NSStatusItemExpandedInterfaceSession) {
            begin()
        }

        func statusItemDidEndExpandedInterfaceSession(_ statusItem: NSStatusItem, animated: Bool) {
            end()
        }
    }
#endif

/// All geometry and layout are ready before the first order-in. A later
/// change in the SwiftUI content size stays attached to the same button.
final class MenuWindow: NSPanel {
    private let placement: MenuPlacement
    private var openingWidth: CGFloat?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(placement: MenuPlacement) {
        self.placement = placement
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: true)
        animationBehavior = .none
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        hidesOnDeactivate = false
        isMovable = false
        acceptsMouseMovedEvents = true
    }

    func prepare(hub: Hub, open: @escaping (Hub.Section) -> Void) {
        let content = Panel(hub: hub, open: open)
            .environment(\.locale, AppLanguage.shared.locale)
            .onGeometryChange(for: CGSize.self) {
                $0.size
            } action: { [weak self] size in
                guard let self, isVisible, size.width > 0, size.height > 0 else { return }
                let next = placement.frame(for: size, openingWidth: openingWidth)
                if frame.size != next.size { setFrame(next, display: true, animate: false) }
            }
        let host = NSHostingView(rootView: content)
        host.safeAreaRegions = []
        let target = placement.frame(for: host.fittingSize)
        openingWidth = target.width
        host.sizingOptions = []
        let glass = NSGlassEffectView(frame: CGRect(origin: .zero, size: target.size))
        glass.cornerRadius = 16
        glass.contentView = host
        setFrame(target, display: false, animate: false)
        contentView = glass
        // Glass rounds the material, but the key panel's shadow can still
        // outline its rectangular bounds. Clip before the first order-in.
        glass.wantsLayer = true
        glass.layer?.cornerCurve = .continuous
        glass.layer?.cornerRadius = glass.cornerRadius
        glass.layer?.masksToBounds = true
        glass.layoutSubtreeIfNeeded()
    }

    override func cancelOperation(_ sender: Any?) {
        close()
    }
}
