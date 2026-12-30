#if DEBUG
    import AppKit
    import RemoteCore
    import ScreenCaptureKit
    import SwiftUI

    /// Documentation export only. No device discovery or keystrokes. Capture
    /// just the view's own window, so native glass is composited by macOS.
    enum Snapshots {
        private enum PracticeError: Error { case didNotStart, didNotStop }

        static func run(directory: String) {
            let domain = "preview." + UUID().uuidString
            let defaults = UserDefaults(suiteName: domain)!
            let hub = Hub(defaults: defaults)
            hub.prepareControls()
            Task {
                do {
                    try await render(hub, directory: directory)
                    defaults.removePersistentDomain(forName: domain)
                    NSApp.terminate(nil)
                } catch {
                    print(error)
                    exit(1)
                }
            }
        }

        private static func render(_ hub: Hub, directory: String) async throws {
            let folder = URL(fileURLWithPath: directory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for dark in [false, true] {
                NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                hub.paused = false
                hub.previewConnectedDevice()
                if CommandLine.arguments.contains("--models") {
                    try await gallery(in: folder, dark: dark)
                }
                // Match the three README windows to the tallest tab in this language.
                let tabHeight = Hub.Section.allCases.map { section in
                    hub.section = section
                    let view = NSHostingView(rootView: SettingsView(hub: hub))
                    view.safeAreaRegions = []
                    return view.fittingSize.height
                }.max()
                for index in 0...4 {
                    let root: AnyView
                    let isMenu = index == 4
                    if isMenu {
                        hub.setControlLink(nil, transmitter: nil)
                        hub.practicing = false
                        hub.paused = true
                        root = AnyView(
                            Panel(hub: hub, open: { _ in })
                                .background(Color(nsColor: .windowBackgroundColor), in: .rect(cornerRadius: 16)))
                    } else {
                        if index == 3 {
                            hub.previewCalibration()
                        } else {
                            hub.section = Hub.Section.allCases[index]
                        }
                        root = AnyView(SettingsView(hub: hub)
                            .frame(height: index < 3 ? tabHeight : nil, alignment: .top))
                    }
                    let view = NSHostingView(rootView: root)
                    view.safeAreaRegions = []
                    let rect = NSRect(origin: NSPoint(x: -3000, y: -3000), size: view.fittingSize)
                    let window = NSWindow(
                        contentRect: rect,
                        styleMask: isMenu ? [.borderless] : [.titled, .closable, .fullSizeContentView],
                        backing: .buffered, defer: false)
                    window.titleVisibility = .hidden
                    window.titlebarAppearsTransparent = true
                    window.backgroundColor = isMenu ? .clear : .windowBackgroundColor
                    window.isOpaque = !isMenu
                    window.isReleasedWhenClosed = false
                    window.ignoresMouseEvents = true
                    window.isExcludedFromWindowsMenu = true
                    view.sizingOptions = []
                    window.contentView = view
                    window.setFrame(rect, display: true)
                    window.orderBack(nil)
                    if index == 2 {
                        try await Task.sleep(for: .milliseconds(900))
                        hub.tap()
                        try await Task.sleep(for: .milliseconds(1000))
                        hub.tap() // Confirm the first highlighted action.
                    }
                    try await Task.sleep(for: .milliseconds(370))
                    view.layoutSubtreeIfNeeded()
                    let page = ["Device", "Shortcuts", "Practice", "Calibration", "Menu"][index]
                    let url = folder.appendingPathComponent(page + (dark ? "-dark.png" : ".png"))
                    if isMenu {
                        // A borderless offscreen extra has no desktop background.
                        // It contains no glass controls and can draw directly.
                        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)
                        else { throw CocoaError(.fileWriteUnknown) }
                        view.cacheDisplay(in: view.bounds, to: bitmap)
                        try bitmap.representation(using: .png, properties: [:])?.write(to: url)
                    } else {
                        try await export(window, to: url)
                    }
                    if index == 2 {
                        // Exercise the one-press stop before showing the calibration targets.
                        guard hub.practiceListening else { throw PracticeError.didNotStart }
                        hub.tap()
                        try await Task.sleep(for: .milliseconds(370))
                        guard !hub.practiceListening, hub.result == .dictate else { throw PracticeError.didNotStop }
                        if CommandLine.arguments.contains("--model-windows") {
                            let models = folder.appendingPathComponent("Models")
                            try FileManager.default.createDirectory(at: models, withIntermediateDirectories: true)
                            for model in MicModel.allCases {
                                hub.preview(model)
                                try await Task.sleep(for: .milliseconds(1050))
                                view.layoutSubtreeIfNeeded()
                                try await export(window, to: models.appendingPathComponent(model.rawValue + (dark ? "-dark.png" : ".png")))
                            }
                            hub.preview(nil)
                        }
                    }
                    window.orderOut(nil)
                    window.contentView = nil
                    window.close()
                }
                let setup = CodexSetup(shortcut: hub.bindings[.dictate], onClose: {})
                let panel = setup.preview(examples: false)
                panel.setFrameOrigin(NSPoint(x: -3000, y: -3000))
                panel.ignoresMouseEvents = true
                panel.orderBack(nil)
                try await Task.sleep(for: .milliseconds(300))
                let guide = folder.appendingPathComponent(dark ? "Guide-dark.png" : "Guide.png")
                try await export(panel, to: guide)
                setup.close()
            }
        }

        // Reuse the app's actual Metal views and camera for the README.
        private static func gallery(in folder: URL, dark: Bool) async throws {
            let view = NSHostingView(rootView: Grid(verticalSpacing: 24) {
                ForEach([0, 3], id: \.self) { index in
                    GridRow {
                        ForEach(MicModel.allCases[index..<(index + 3)], id: \.self) { model in
                            VStack(spacing: 0) {
                                PracticeMic(model: model, count: 0, tap: {})
                                Text(verbatim: model.title).font(.headline)
                            }
                        }
                    }
                }
            }.padding(24))
            view.safeAreaRegions = []
            let rect = NSRect(origin: NSPoint(x: -3000, y: -3000), size: view.fittingSize)
            let window = NSWindow(contentRect: rect, styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                window.standardWindowButton(button)?.isHidden = true
            }
            window.isExcludedFromWindowsMenu = true
            window.isReleasedWhenClosed = false
            window.ignoresMouseEvents = true
            window.backgroundColor = .windowBackgroundColor
            view.sizingOptions = []
            window.contentView = view
            window.setFrame(rect, display: true)
            window.orderBack(nil)
            defer { window.close() }
            try await Task.sleep(for: .milliseconds(1350))
            try await export(window, to: folder.appendingPathComponent(dark ? "Models-dark.png" : "Models.png"))
        }

        private static func export(_ window: NSWindow, to file: URL) async throws {
            // WindowServer can register an offscreen window one transaction late.
            for delay in [0, 150, 350] {
                try await Task.sleep(for: .milliseconds(delay))
                do {
                    try await capture(window, to: file)
                    return
                } catch where delay < 350 {
                    window.displayIfNeeded()
                }
            }
        }

        private static func capture(_ window: NSWindow, to file: URL) async throws {
            let content = try await SCShareableContent.currentProcess
            guard
                let item = content.windows.first(where: {
                    $0.windowID == window.windowNumber && $0.owningApplication?.processID == getpid()
                })
            else { throw CocoaError(.fileNoSuchFile) }
            let filter = SCContentFilter(desktopIndependentWindow: item)
            let config = SCStreamConfiguration()
            config.width = Int(window.frame.width * 2)
            config.height = Int(window.frame.height * 2)
            config.showsCursor = false
            config.capturesAudio = false
            config.ignoreShadowsSingleWindow = true
            config.ignoreGlobalClipSingleWindow = true
            config.shouldBeOpaque = false
            let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
            guard let bytes = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
            else { throw CocoaError(.fileWriteUnknown) }
            try bytes.write(to: file)
        }
    }
#endif
