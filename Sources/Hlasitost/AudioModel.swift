import AppKit
import CoreAudio
import AudioBridge
import ServiceManagement
import Darwin

enum HAL {
    static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        .init(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
    }
    static func scalar<T: FixedWidthInteger>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ initial: T) -> T {
        var a = address(selector), value = initial
        var size = UInt32(MemoryLayout<T>.size)
        guard AudioObjectGetPropertyData(object, &a, 0, nil, &size, &value) == noErr else { return initial }
        return value
    }
    static func string(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var a = address(selector), value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &a, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }
    static func objects(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> [AudioObjectID] {
        var a = address(selector), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &a, 0, nil, &size) == noErr, size > 0 else { return [] }
        var result = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(object, &a, 0, nil, &size, &result) == noErr else { return [] }
        return result
    }
    static func processBundle(_ process: AudioObjectID, running: NSRunningApplication?) -> String? {
        if let identifier = string(process, kAudioProcessPropertyBundleID), !identifier.isEmpty { return identifier }
        return running?.bundleIdentifier
    }
    static func webKitOwner(pid: pid_t, bundle: String, executable: String?) -> NSRunningApplication? {
        guard ProcessIdentity.isWebKitHelper(bundle: bundle, executable: executable),
              let ownerPID = ProcessIdentity.responsiblePID(for: pid),
              let app = NSRunningApplication(processIdentifier: ownerPID), !app.isTerminated,
              ProcessIdentity.canAdoptWebKitOwner(helperPID: pid, ownerPID: ownerPID,
                  ownerBundle: app.bundleIdentifier, regular: app.activationPolicy == .regular) else { return nil }
        return app
    }
    static var output: AudioObjectID { scalar(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, AudioObjectID(0)) }
}

struct AudioApp: Identifiable {
    let id: String
    var name: String
    var icon: NSImage?
    var processes: [AudioObjectID]
    var active: Bool
    var isSystem: Bool = false
}

@MainActor final class MixerModel: ObservableObject {
    @Published var apps: [AudioApp] = []
    var regularApps: [AudioApp] { visibleApps(system: false) }
    var systemApps: [AudioApp] { visibleApps(system: true) }
    private func visibleApps(system: Bool) -> [AudioApp] {
        let visible = apps.filter { $0.isSystem == system && (!onlyPlayingApps || $0.active || errors[$0.id] != nil) }
        guard playingAppsFirst else { return visible }
        // Stable partition: preserve alphabetical order within each group.
        return visible.filter(\.active) + visible.filter { !$0.active }
    }
    func matchingApps(_ values: [AudioApp], query: String) -> [AudioApp] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return values }
        return values.filter { $0.name.localizedStandardContains(term) }
    }
    @Published var showPlayingIndicator: Bool {
        didSet { if !preview { UserDefaults.standard.set(showPlayingIndicator, forKey: "showPlayingIndicator") } }
    }
    @Published var playingAppsFirst: Bool {
        didSet { if !preview { UserDefaults.standard.set(playingAppsFirst, forKey: "playingAppsFirst") } }
    }
    @Published var showVolumePercentages: Bool {
        didSet { if !preview { UserDefaults.standard.set(showVolumePercentages, forKey: "showVolumePercentages") } }
    }
    @Published var showOutputDevice: Bool {
        didSet { if !preview { UserDefaults.standard.set(showOutputDevice, forKey: "showOutputDevice") } }
    }
    @Published var openMixerAtLaunch: Bool {
        didSet { if !preview { UserDefaults.standard.set(openMixerAtLaunch, forKey: "openMixerAtLaunch") } }
    }
    @Published var animationsEnabled: Bool {
        didSet { if !preview { UserDefaults.standard.set(animationsEnabled, forKey: "animationsEnabled") } }
    }
    @Published var onlyPlayingApps: Bool {
        didSet { if !preview { UserDefaults.standard.set(onlyPlayingApps, forKey: "onlyPlayingApps") } }
    }
    @Published var volumes: [String: Double]
    @Published var muted: Set<String>
    @Published var errors: [String: String] = [:]
    @Published var outputName = "Speakers"
    @Published var launchAtLogin = false
    @Published var loginMessage: String?
    @Published var requestingAudioPermission = false
    @Published var permissionMessage: String?
    private var initialPermissionPending = false
    private static let permissionAttemptKey = "systemAudioPermissionPromptAttemptedV1"
    @Published var transparency: Double {
        didSet { if !preview { UserDefaults.standard.set(transparency, forKey: "transparency") } }
    }
    private var routes: [String: OpaquePointer] = [:]
    private var routedProcesses: [String: [AudioObjectID]] = [:]
    private var routeStarted: [String: Date] = [:]
    private var output: AudioObjectID = 0
    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []
    private var sleeping = false
    let preview: Bool

    init(preview: Bool = false) {
        self.preview = preview
        animationsEnabled = UserDefaults.standard.object(forKey: "animationsEnabled") as? Bool ?? true
        onlyPlayingApps = UserDefaults.standard.bool(forKey: "onlyPlayingApps")
        playingAppsFirst = UserDefaults.standard.bool(forKey: "playingAppsFirst")
        showPlayingIndicator = UserDefaults.standard.object(forKey: "showPlayingIndicator") as? Bool ?? true
        showVolumePercentages = UserDefaults.standard.object(forKey: "showVolumePercentages") as? Bool ?? true
        showOutputDevice = UserDefaults.standard.object(forKey: "showOutputDevice") as? Bool ?? true
        openMixerAtLaunch = UserDefaults.standard.object(forKey: "openMixerAtLaunch") as? Bool ?? true
        volumes = UserDefaults.standard.dictionary(forKey: "volumes") as? [String: Double] ?? [:]
        muted = Set(UserDefaults.standard.stringArray(forKey: "muted") ?? [])
        transparency = UserDefaults.standard.object(forKey: "transparency") as? Double ?? 0.55
        if preview {
            apps = [("com.roblox.RobloxPlayer", "Roblox"), ("com.apple.FaceTime", "FaceTime"), ("com.apple.Safari", "Safari")].map { id, name in
                AudioApp(id: id, name: name, icon: NSWorkspace.shared.urlForApplication(withBundleIdentifier: id).map { NSWorkspace.shared.icon(forFile: $0.path) }, processes: [], active: true)
            }
            apps.append(AudioApp(id: "com.apple.systemsoundserverd", name: "System Sounds", icon: nil, processes: [], active: true, isSystem: true))
            apps.append(AudioApp(id: "com.apple.CoreSpeech", name: "Core Speech", icon: nil, processes: [], active: true, isSystem: true))
            volumes = [apps[0].id: 0.2, apps[1].id: 0.85, apps[2].id: 0.4]
            muted = []
            return
        }
        initialPermissionPending = !UserDefaults.standard.bool(forKey: Self.permissionAttemptKey)
        refreshLogin()
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        let center = NSWorkspace.shared.notificationCenter
        observers.append(center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.sleeping = true; self?.stopAll() }
        })
        observers.append(center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.sleeping = false; self?.refresh() }
        })
    }
    func volume(_ id: String) -> Double { volumes[id] ?? 1 }
    func setVolume(_ id: String, _ value: Double) {
        volumes[id] = min(1, max(0, value))
        muted.remove(id)
        save(); errors[id] = nil
        if let app = apps.first(where: { $0.id == id }) { apply(app) }
    }
    func toggleMute(_ id: String) {
        if muted.contains(id) { muted.remove(id) } else { muted.insert(id) }
        save(); errors[id] = nil
        if let app = apps.first(where: { $0.id == id }) { apply(app) }
    }
    var hasSavedMix: Bool { !muted.isEmpty || volumes.values.contains { $0 != 1 } }
    func resetMix() {
        // Explicit user action only; release routes before forgetting saved gain.
        stopAll()
        volumes.removeAll()
        muted.removeAll()
        errors.removeAll()
        save()
    }
    private func save() {
        guard !preview else { return }
        UserDefaults.standard.set(volumes, forKey: "volumes")
        UserDefaults.standard.set(Array(muted), forKey: "muted")
    }
    func stopAll() {
        for route in routes.values { HMRouteDestroy(route) }
        routes.removeAll(); routedProcesses.removeAll(); routeStarted.removeAll()
    }
    func shutdown() {
        timer?.invalidate(); stopAll()
        for observer in observers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        observers.removeAll()
    }
    private func removeRoute(_ id: String) {
        if let route = routes.removeValue(forKey: id) { HMRouteDestroy(route) }
        routedProcesses[id] = nil
        routeStarted[id] = nil
    }
    func refresh() {
        guard !preview, !sleeping else { return }
        let newOutput = HAL.output
        if newOutput != output {
            stopAll(); output = newOutput; errors.removeAll()
        }
        let currentOutputName = HAL.string(output, kAudioObjectPropertyName) ?? "No audio output"
        if outputName != currentOutputName { outputName = currentOutputName }
        let previousApps = Dictionary(uniqueKeysWithValues: apps.map { ($0.id, $0) })
        var grouped: [String: AudioApp] = [:]
        // A shared calling service is labelled FaceTime only while the
        // actual FaceTime app is running. Keep stable keys for other daemons.
        let faceTimeID = "com.apple.FaceTime"
        let faceTimeRunning = NSRunningApplication.runningApplications(withBundleIdentifier: faceTimeID).first
        let faceTimeURL = faceTimeRunning?.bundleURL ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: faceTimeID)
        for process in HAL.objects(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList) {
            let pid = HAL.scalar(process, kAudioProcessPropertyPID, pid_t(0))
            guard pid > 0, pid != ProcessInfo.processInfo.processIdentifier else { continue }
            let running = NSRunningApplication(processIdentifier: pid)
            let bundle = HAL.processBundle(process, running: running) ?? "process.\(pid)"
            let active = HAL.scalar(process, kAudioProcessPropertyIsRunningOutput, UInt32(0)) != 0
            // Some background services don't have an NSRunningApplication URL.
            var pathBuffer = [CChar](repeating: 0, count: 4096)
            let executablePath: String? = running?.executableURL?.path ?? pathBuffer.withUnsafeMutableBufferPointer { buf in
                proc_pidpath(pid, buf.baseAddress, UInt32(buf.count)) > 0 ? String(cString: buf.baseAddress!) : nil
            }
            // Embedded helpers should follow their containing user-facing app.
            let webOwner = HAL.webKitOwner(pid: pid, bundle: bundle, executable: executablePath)
            var url = webOwner?.bundleURL ?? running?.bundleURL
            if let path = url?.path ?? executablePath, let range = path.range(of: ".app/") {
                url = URL(fileURLWithPath: String(path[..<range.lowerBound]) + ".app")
            }
            let owner = url.flatMap { Bundle(url: $0) }
            let ownerKey = webOwner?.bundleIdentifier ?? owner?.bundleIdentifier ?? bundle
            let name = webOwner?.localizedName ?? (owner?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                ?? (owner?.object(forInfoDictionaryKey: "CFBundleName") as? String)
                ?? running?.localizedName ?? executablePath.map { URL(fileURLWithPath: $0).lastPathComponent } ?? bundle
            let isConferenceService = ProcessIdentity.leaf(name) == "avconferenced"
                || ProcessIdentity.leaf(bundle) == "avconferenced" || executablePath?.hasSuffix("/avconferenced") == true
            let showAsFaceTime = ownerKey == faceTimeID || (isConferenceService && faceTimeRunning != nil)
            let key = showAsFaceTime ? faceTimeID : ownerKey
            guard active || volumes[key] != nil || volumes[ownerKey] != nil || muted.contains(key) || muted.contains(ownerKey)
                || apps.contains(where: { $0.id == key || $0.id == ownerKey }) else { continue }
            if showAsFaceTime && ownerKey != key {
                // Migrate old service volume once, without overriding an
                // already configured FaceTime volume or removing its old value.
                if volumes[key] == nil, let old = volumes[ownerKey] {
                    volumes[key] = old
                    if muted.contains(ownerKey) { muted.insert(key) }
                    save()
                } else if volumes[key] == nil && muted.contains(ownerKey) {
                    volumes[key] = 1; muted.insert(key); save()
                }
            }
            let appOwner = url?.pathExtension == "app" && !(url?.path.hasPrefix("/System/Library/") ?? false)
            let isSystem = webOwner == nil && !showAsFaceTime && ProcessIdentity.isSystem(bundle: bundle, name: name,
                executable: executablePath, appOwner: appOwner, regular: running?.activationPolicy == .regular)
            let displayName = showAsFaceTime ? "FaceTime" : (isSystem ? ProcessIdentity.friendlySystemName(
                bundle: bundle, name: name, executable: executablePath) : name)
            if grouped[key] == nil {
                // App icons are expensive to resolve and usually unchanged.
                let previous = previousApps[key]
                let displayIcon: NSImage?
                if let previous, previous.name == displayName, previous.isSystem == isSystem,
                   let icon = previous.icon {
                    displayIcon = icon
                } else {
                    displayIcon = showAsFaceTime ? (faceTimeURL.map { NSWorkspace.shared.icon(forFile: $0.path) } ?? faceTimeRunning?.icon)
                        : (isSystem ? NSImage(systemSymbolName: "gearshape.fill", accessibilityDescription: displayName)
                                   : (webOwner?.icon ?? url.map { NSWorkspace.shared.icon(forFile: $0.path) } ?? running?.icon))
                }
                grouped[key] = AudioApp(id: key, name: displayName, icon: displayIcon, processes: [], active: false, isSystem: isSystem)
            }
            grouped[key]?.processes.append(process)
            let wasActive = grouped[key]?.active ?? false
            grouped[key]?.active = wasActive || active
        }
        for id in Array(routes.keys) where grouped[id] == nil { removeRoute(id); errors[id] = nil }
        let updatedApps = grouped.values.map { app -> AudioApp in
            var result = app
            result.processes.sort()
            return result
        }.sorted {
            let comparison = $0.name.localizedCaseInsensitiveCompare($1.name)
            return comparison == .orderedSame ? $0.id < $1.id : comparison == .orderedAscending
        }
        // Avoid publishing an identical list on each poll: SwiftUI otherwise
        // rebuilds the glass/rows while the menu is opening or being animated.
        if apps.count != updatedApps.count || !zip(apps, updatedApps).allSatisfy({ old, new in
            old.id == new.id && old.name == new.name && old.active == new.active
                && old.isSystem == new.isSystem && old.processes == new.processes
                && (old.icon != nil) == (new.icon != nil)
        }) {
            apps = updatedApps
        }
        for app in updatedApps where app.active {
            if let route = routes[app.id], let started = routeStarted[app.id], Date().timeIntervalSince(started) > 5,
               HMRouteCallbacks(route) == 0 || HMRouteFailures(route) > 20 {
                removeRoute(app.id)
                errors[app.id] = "Audio processing could not start. Original playback was restored. Check the system audio permission."
            }
        }
        for app in updatedApps { if errors[app.id] == nil { apply(app) } }
    }
    private func apply(_ app: AudioApp) {
        guard !preview, !initialPermissionPending else { return }
        let gain = muted.contains(app.id) ? Float(0) : Float(volume(app.id))
        if gain >= 1 { removeRoute(app.id); return }
        let processes = app.processes.sorted()
        if let existing = routes[app.id], routedProcesses[app.id] == processes {
            HMRouteSetGain(existing, gain); return
        }
        removeRoute(app.id)
        guard output != 0, !processes.isEmpty else { return }
        var status: Int32 = 0
        let route = processes.withUnsafeBufferPointer { HMRouteCreate($0.baseAddress, UInt32($0.count), output, gain, &status) }
        if let route {
            routes[app.id] = route; routedProcesses[app.id] = processes; routeStarted[app.id] = Date()
        } else {
            switch status {
            case -70001: errors[app.id] = "This output is not supported yet. Select the built-in speakers."
            case -70002: errors[app.id] = "Unsupported audio format. Original playback was preserved."
            default: errors[app.id] = "Could not change the volume (\(status)). Check the system audio recording permission."
            }
        }
    }
    func requestAudioPermissionOnFirstLaunch() {
        guard initialPermissionPending else { return }
        requestAudioPermission()
    }
    func requestAudioPermission() {
        guard !preview, !requestingAudioPermission else { return }
        requestingAudioPermission = true
        permissionMessage = nil
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let status = HMRequestSystemAudioPermission()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.requestingAudioPermission = false
                self.initialPermissionPending = false
                if status == 0 {
                    // This records the completed request attempt, not consent.
                    // macOS owns and remembers the actual permission.
                    UserDefaults.standard.set(true, forKey: Self.permissionAttemptKey)
                } else {
                    self.permissionMessage = "Could not request permission (\(status)). Check System Settings."
                }
                NSLog("Hlasitost: system audio permission probe start status=%d", status)
                self.retry()
            }
        }
    }
    func openAudioPermissionSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }
    func retry() { errors.removeAll(); refresh() }
    func refreshLogin() {
        guard !preview else { return }
        let enabled = SMAppService.mainApp.status == .enabled
        if launchAtLogin != enabled { launchAtLogin = enabled }
    }
    func setLogin(_ enabled: Bool) {
        guard !preview else { launchAtLogin = enabled; return }
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            refreshLogin()
            loginMessage = SMAppService.mainApp.status == .requiresApproval ? "Allow launch at login in System Settings > General > Login Items." : nil
        } catch { refreshLogin(); loginMessage = error.localizedDescription }
    }
}
