import SwiftUI
import AppKit
import QuartzCore
import CoreAudio
import AudioBridge

@main struct HlasitostApp {
    @MainActor static func main() {
        if CommandLine.arguments.contains("--diagnose") {
            let output = HAL.output
            print("Output: \(output) \(HAL.string(output, kAudioObjectPropertyName) ?? "unknown")")
            for id in HAL.objects(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList) {
                let pid = HAL.scalar(id, kAudioProcessPropertyPID, pid_t(0))
                let running = NSRunningApplication(processIdentifier: pid)
                let bundle = HAL.processBundle(id, running: running) ?? "unknown"
                let owner = HAL.webKitOwner(pid: pid, bundle: bundle, executable: running?.executableURL?.path)
                let ownerDescription = owner.map { " owner=\($0.bundleIdentifier ?? "unknown") (\($0.localizedName ?? "unknown"))" } ?? ""
                print("Process: \(id) pid=\(pid) output=\(HAL.scalar(id, kAudioProcessPropertyIsRunningOutput, UInt32(0))) bundle=\(bundle)\(ownerDescription)")
            }
            return
        }
        if let argument = CommandLine.arguments.firstIndex(of: "--probe-pid"), CommandLine.arguments.count > argument + 1,
           let pid = Int32(CommandLine.arguments[argument + 1]) {
            let processes = HAL.objects(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList).filter {
                HAL.scalar($0, kAudioProcessPropertyPID, pid_t(0)) == pid
            }
            guard !processes.isEmpty else { print("PROBE: no audio process"); return }
            var error: Int32 = 0
            let route = processes.withUnsafeBufferPointer { HMRouteCreate($0.baseAddress, UInt32($0.count), HAL.output, 0.5, &error) }
            guard let route else { print("PROBE: creation failed \(error)"); return }
            Thread.sleep(forTimeInterval: 3)
            print("PROBE: callbacks=\(HMRouteCallbacks(route)) failures=\(HMRouteFailures(route))")
            HMRouteDestroy(route)
            print("PROBE: route destroyed")
            return
        }
        // Check before creating any windows or audio routes.
        let identifier = Bundle.main.bundleIdentifier ?? "io.github.d47607451-svg.hlasitost"
        let instanceLock: InstanceLock?
        switch InstanceLock.acquire(bundleIdentifier: identifier) {
        case .alreadyRunning:
            return
        case .acquired(let lock):
            instanceLock = lock
        case .unavailable:
            // If the filesystem is unavailable, still detect another registered app.
            let pid = ProcessInfo.processInfo.processIdentifier
            guard !NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
                .contains(where: { $0.processIdentifier != pid && !$0.isTerminated }) else { return }
            instanceLock = nil
        }
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        withExtendedLifetime(instanceLock) {
            withExtendedLifetime(delegate) { application.run() }
        }
    }
}

// A genuinely transparent window around the SwiftUI glass. NSPopover paints
// its own rectangular chrome behind rounded SwiftUI content.
@MainActor final class MixerPanel: NSPanel {
    var onEscape: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { onEscape?() }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var item: NSStatusItem!
    private var panel: MixerPanel!
    private var sidePanel: MixerPanel!
    private let presentation = MixerPresentation()
    private var sideGeneration = 0
    private var systemRowCenter: CGFloat = 140
    private var sideCloseTask: Task<Void, Never>?
    private var model: MixerModel!
    private var preferredSize = NSSize(width: 270, height: 230)
    private var outsideMonitor: Any?
    private var resizeQueued = false
    private var pendingSize: NSSize?
    private var wantsVisible = false
    private var closeTask: Task<Void, Never>?
    private var shouldAnimate: Bool {
        model.animationsEnabled && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let preview = CommandLine.arguments.contains("--preview")
        model = MixerModel(preview: preview)
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "speaker.wave.2", accessibilityDescription: "Volume")
            button.toolTip = "Volume"
            button.target = self
            button.action = #selector(toggle)
            button.sendAction(on: [.leftMouseUp])
        }
        panel = makePanel(size: preferredSize)
        sidePanel = makePanel(size: NSSize(width: MixerView.sideWidth, height: presentation.sideHeight))
        let controller = NSHostingController(rootView: MixerView(model: model, presentation: presentation,
            onSizeChange: { [weak self] size in self?.resize(to: size) },
            onSystemRow: { [weak self] center in
                guard let self, abs(self.systemRowCenter - center) > 0.5 else { return }
                self.systemRowCenter = center
                if self.presentation.sidePage == .system { self.positionSide() }
            }, onToggleSide: { [weak self] page in self?.toggleSide(page) }))
        controller.sizingOptions = []
        panel.contentViewController = controller
        let sideController = NSHostingController(rootView: MixerView(model: model, presentation: presentation, isSide: true,
            onToggleSide: { [weak self] page in self?.toggleSide(page) }))
        sideController.sizingOptions = []
        sidePanel.contentViewController = sideController
        DispatchQueue.main.async {
            if preview || self.model.openMixerAtLaunch { self.show() }
            self.model.requestAudioPermissionOnFirstLaunch()
        }
        if !preview && !UserDefaults.standard.bool(forKey: "loginConfigured") {
            model.setLogin(true)
            if model.launchAtLogin { UserDefaults.standard.set(true, forKey: "loginConfigured") }
        }
    }

    private func makePanel(size: NSSize) -> MixerPanel {
        let window = MixerPanel(contentRect: NSRect(origin: .zero, size: size),
                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isFloatingPanel = true
        window.level = .popUpMenu
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient, .ignoresCycle]
        window.appearance = NSAppearance(named: .darkAqua)
        window.delegate = self
        window.onEscape = { [weak self] in self?.hide() }
        return window
    }

    private func positionSide() {
        guard let page = presentation.sidePage, let panel, let sidePanel,
              let screen = panel.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame.insetBy(dx: 6, dy: 6)
        let width = MixerView.sideWidth
        let preferredTop = page == .system
            ? panel.frame.maxY - systemRowCenter + MixerView.sideHeaderCenter
            : panel.frame.maxY
        let top = min(visible.maxY, max(visible.minY + 125, preferredTop))
        let height = min(365, max(125, top - visible.minY))
        let right = panel.frame.maxX + 12
        let x = right + width <= visible.maxX ? right : max(visible.minX, panel.frame.minX - width - 12)
        if abs(presentation.sideHeight - height) > 0.5 { presentation.sideHeight = height }
        sidePanel.setFrame(NSRect(x: x, y: top - height, width: width, height: height), display: false, animate: false)
    }

    private func toggleSide(_ requested: MixerSidePage?) {
        guard wantsVisible else { return }
        if requested == nil || (requested == presentation.sidePage && presentation.sideVisible) {
            closeSide(animated: shouldAnimate)
            return
        }
        guard let requested else { return }
        sideGeneration += 1
        let generation = sideGeneration
        sideCloseTask?.cancel()
        let animated = shouldAnimate
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            presentation.sidePage = requested
            presentation.sideVisible = !animated
        }
        positionSide()
        sidePanel.alphaValue = 1
        sidePanel.contentView?.layoutSubtreeIfNeeded()
        sidePanel.orderFrontRegardless()
        DispatchQueue.main.async { [weak self] in
            guard let self, self.wantsVisible, self.sideGeneration == generation else { return }
            withAnimation(animated ? .timingCurve(0.20, 0.78, 0.25, 1, duration: 0.27) : nil) {
                self.presentation.sideVisible = true
            }
            if requested == .settings {
                DispatchQueue.main.asyncAfter(deadline: .now() + (animated ? 0.30 : 0)) { [weak self] in
                    guard let self, self.sideGeneration == generation else { return }
                    self.model.refreshLogin()
                }
            }
        }
    }

    private func closeSide(animated: Bool) {
        sideGeneration += 1
        let generation = sideGeneration
        sideCloseTask?.cancel()
        guard presentation.sidePage != nil else { return }
        withAnimation(animated ? .easeIn(duration: 0.16) : nil) { presentation.sideVisible = false }
        let finish = { [weak self] in
            guard let self, self.sideGeneration == generation else { return }
            let wasKey = self.sidePanel.isKeyWindow
            self.sidePanel.orderOut(nil)
            self.presentation.sidePage = nil
            if wasKey && self.wantsVisible { self.panel.makeKey() }
        }
        if animated {
            sideCloseTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 180_000_000)
                guard !Task.isCancelled else { return }
                finish()
            }
        } else { finish() }
    }

    private func anchoredFrame(size: NSSize) -> NSRect? {
        guard let button = item?.button, let window = button.window else { return nil }
        let anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        let visible = (window.screen ?? NSScreen.main)?.visibleFrame ?? anchor
        let x = min(max(anchor.midX - 135, visible.minX + 6), visible.maxX - size.width - 6)
        let y = max(visible.minY + 6, anchor.minY - size.height - 5)
        return NSRect(x: x, y: y, width: size.width, height: size.height)
    }

    private func resize(to size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        pendingSize = NSSize(width: ceil(size.width), height: ceil(size.height))
        guard !resizeQueued else { return }
        resizeQueued = true
        // Coalesce layout notifications instead of resizing the native window
        // repeatedly during a SwiftUI update.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.resizeQueued = false
            guard let newSize = self.pendingSize else { return }
            self.pendingSize = nil
            guard abs(newSize.height - self.preferredSize.height) > 0.5
                    || abs(newSize.width - self.preferredSize.width) > 0.5 else { return }
            self.preferredSize = newSize
            if let frame = self.anchoredFrame(size: newSize) {
                self.panel.setFrame(frame, display: self.panel.isVisible, animate: false)
                if self.presentation.sidePage != nil { self.positionSide() }
            }
        }
    }

    @objc private func toggle() {
        if wantsVisible { hide() } else { show() }
    }

    private func setPanelOpacity(_ opacity: CGFloat, duration: TimeInterval) {
        if duration == 0 {
            panel.alphaValue = opacity
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            panel.animator().alphaValue = opacity
        }
    }

    private func show() {
        closeTask?.cancel()
        closeTask = nil
        // The model already refreshes at launch and every 1.5 seconds.
        // Never block the opening animation on synchronous CoreAudio discovery.
        guard let frame = anchoredFrame(size: preferredSize) else { return }
        let wasVisible = panel.isVisible
        // Every new opening starts with the Volume card only.
        if !wantsVisible {
            closeSide(animated: false)
            presentation.resetSearch()
        }
        wantsVisible = true
        panel.setFrame(frame, display: false, animate: false)
        if !wasVisible { panel.alphaValue = shouldAnimate ? 0 : 1 }
        panel.makeKeyAndOrderFront(nil)
        // Animate window opacity, not the live glass and every child view.
        setPanelOpacity(1, duration: shouldAnimate ? 0.18 : 0)
        if outsideMonitor == nil {
            outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                DispatchQueue.main.async { self?.hide() }
            }
        }
    }

    private func hide(immediately: Bool = false) {
        guard wantsVisible || immediately else { return }
        wantsVisible = false
        closeSide(animated: !immediately && shouldAnimate)
        closeTask?.cancel()
        if let monitor = outsideMonitor { NSEvent.removeMonitor(monitor); outsideMonitor = nil }
        let animated = !immediately && shouldAnimate
        setPanelOpacity(0, duration: animated ? 0.12 : 0)
        if animated {
            closeTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 140_000_000)
                guard !Task.isCancelled, let self, !self.wantsVisible else { return }
                self.panel.orderOut(nil)
            }
        } else { panel?.orderOut(nil) }
    }

    func windowDidResignKey(_ notification: Notification) {
        // Changing focus between the two panels is not a dismissal.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.wantsVisible else { return }
            if self.panel.isKeyWindow || self.sidePanel.isKeyWindow { return }
            self.hide()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return true
    }
    func applicationWillTerminate(_ notification: Notification) { hide(immediately: true); model?.shutdown() }
}
