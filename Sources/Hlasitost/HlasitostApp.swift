import SwiftUI
import AppKit
import CoreAudio
import AudioBridge

@main struct HlasitostApp {
    @MainActor static func main() {
        if CommandLine.arguments.contains("--diagnose") {
            let output = HAL.output
            print("Output: \(output) \(HAL.string(output, kAudioObjectPropertyName) ?? "unknown")")
            for id in HAL.objects(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList) {
                print("Process: \(id) pid=\(HAL.scalar(id, kAudioProcessPropertyPID, pid_t(0))) output=\(HAL.scalar(id, kAudioProcessPropertyIsRunningOutput, UInt32(0))) bundle=\(HAL.string(id, kAudioProcessPropertyBundleID) ?? "unknown")")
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
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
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

@MainActor final class PanelPresentation: ObservableObject {
    @Published var visible = false
    @Published var anchor = UnitPoint(x: 0.5, y: 0)
}

struct PresentedMixer: View {
    @ObservedObject var model: MixerModel
    @ObservedObject var presentation: PanelPresentation
    var onSizeChange: (CGSize) -> Void

    var body: some View {
        MixerView(model: model, onSizeChange: onSizeChange)
            .scaleEffect(presentation.visible ? 1 : 0.84, anchor: presentation.anchor)
            .offset(y: presentation.visible ? 0 : -6)
            .opacity(presentation.visible ? 1 : 0)
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var item: NSStatusItem!
    private var panel: MixerPanel!
    private var model: MixerModel!
    private var preferredSize = NSSize(width: 270, height: 230)
    private var outsideMonitor: Any?
    private let presentation = PanelPresentation()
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
        panel = MixerPanel(contentRect: NSRect(origin: .zero, size: preferredSize),
                           styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.delegate = self
        panel.onEscape = { [weak self] in self?.hide() }
        let controller = NSHostingController(rootView: PresentedMixer(model: model, presentation: presentation, onSizeChange: { [weak self] size in
            self?.resize(to: size)
        }))
        controller.sizingOptions = []
        panel.contentViewController = controller
        DispatchQueue.main.async {
            self.show()
            self.model.requestAudioPermissionOnFirstLaunch()
        }
        if !preview && !UserDefaults.standard.bool(forKey: "loginConfigured") {
            model.setLogin(true)
            if model.launchAtLogin { UserDefaults.standard.set(true, forKey: "loginConfigured") }
        }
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
        let newSize = NSSize(width: ceil(size.width), height: ceil(size.height))
        guard abs(newSize.height - preferredSize.height) > 0.5 || abs(newSize.width - preferredSize.width) > 0.5 else { return }
        preferredSize = newSize
        if let frame = anchoredFrame(size: preferredSize) {
            panel.setFrame(frame, display: panel.isVisible)
            updatePresentationAnchor(frame: frame)
        }
        panel.invalidateShadow()
    }

    @objc private func toggle() {
        if wantsVisible { hide() } else { show() }
    }

    private func updatePresentationAnchor(frame: NSRect) {
        if let button = item.button, let window = button.window {
            let icon = window.convertToScreen(button.convert(button.bounds, to: nil))
            presentation.anchor = UnitPoint(x: min(1, max(0, (icon.midX - frame.minX) / frame.width)), y: 0)
        }
    }

    private func show() {
        closeTask?.cancel()
        closeTask = nil
        model.refresh()
        guard let frame = anchoredFrame(size: preferredSize) else { return }
        let wasVisible = panel.isVisible
        wantsVisible = true
        updatePresentationAnchor(frame: frame)
        panel.setFrame(frame, display: true)
        if !wasVisible { presentation.visible = false }
        panel.makeKeyAndOrderFront(nil)
        panel.contentView?.layoutSubtreeIfNeeded()
        DispatchQueue.main.async { [weak self] in
            guard let self, self.wantsVisible else { return }
            withAnimation(self.shouldAnimate ? .spring(response: 0.29, dampingFraction: 0.86) : nil) {
                self.presentation.visible = true
            }
        }
        if outsideMonitor == nil {
            outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                DispatchQueue.main.async { self?.hide() }
            }
        }
    }

    private func hide(immediately: Bool = false) {
        guard wantsVisible || immediately else { return }
        wantsVisible = false
        closeTask?.cancel()
        if let monitor = outsideMonitor { NSEvent.removeMonitor(monitor); outsideMonitor = nil }
        let animated = !immediately && shouldAnimate
        withAnimation(animated ? .easeIn(duration: 0.14) : nil) { presentation.visible = false }
        if animated {
            closeTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 150_000_000)
                guard !Task.isCancelled, let self, !self.wantsVisible else { return }
                self.panel.orderOut(nil)
            }
        } else { panel?.orderOut(nil) }
    }

    func windowDidResignKey(_ notification: Notification) {
        if panel?.isVisible == true { hide() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return true
    }
    func applicationWillTerminate(_ notification: Notification) { hide(immediately: true); model?.shutdown() }
}
