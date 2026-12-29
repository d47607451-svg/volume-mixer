import Foundation
import Darwin

// Keep regular Apple apps (Safari, FaceTime, Music, etc.) out of System.
// Classification describes the owner/path rather than the current gain.
enum ProcessIdentity {
    private static let systemNames: [String: String] = [
        "systemsoundserverd": "System Sounds",
        "corespeech": "Core Speech",
        "corespeechd": "Core Speech",
        "coreaudiod": "Core Audio",
        "audioaccessoryd": "Audio Accessories",
        "avconferenced": "Call Audio",
        "voiceover": "VoiceOver",
        "speechsynthesisserver": "Speech Synthesis",
        "mediaserverd": "Media Service"
    ]

    // Safari and standalone web apps can each have an identically-named
    // WebKit GPU process. Never infer ownership just because Safari is open.
    static func isWebKitHelper(bundle: String, executable: String?) -> Bool {
        let prefix = "com.apple.webkit."
        if bundle.lowercased().hasPrefix(prefix) { return true }
        guard let path = executable?.lowercased() else { return false }
        return path.contains("/webkit.framework/") && URL(fileURLWithPath: path).lastPathComponent.hasPrefix(prefix)
    }

    static func canAdoptWebKitOwner(helperPID: pid_t, ownerPID: pid_t,
                                   ownerBundle: String?, regular: Bool) -> Bool {
        guard ownerPID > 0, ownerPID != helperPID, let ownerBundle, !ownerBundle.isEmpty else { return false }
        return regular || ownerBundle.caseInsensitiveCompare("com.apple.Safari") == .orderedSame
    }

    // macOS does not expose a public equivalent for XPC responsibility
    // (these helpers have launchd as parent). Resolve the optional SPI at
    // runtime; on unsupported versions, leave an unknown helper ungrouped.
    private typealias ResponsiblePID = @convention(c) (pid_t) -> pid_t
    private static let responsibilityLookup: ResponsiblePID? = {
        guard let handle = dlopen("/usr/lib/system/libquarantine.dylib", RTLD_LAZY | RTLD_LOCAL) else { return nil }
        guard let symbol = dlsym(handle, "responsibility_get_pid_responsible_for_pid") else {
            dlclose(handle)
            return nil
        }
        // Keep the handle alive for the process so the function pointer stays valid.
        return unsafeBitCast(symbol, to: ResponsiblePID.self)
    }()

    static func responsiblePID(for pid: pid_t) -> pid_t? {
        guard let responsible = responsibilityLookup?(pid), responsible > 0, responsible != pid else { return nil }
        return responsible
    }

    static func leaf(_ value: String) -> String {
        value.split(separator: ".").last.map(String.init)?.lowercased() ?? value.lowercased()
    }

    static func isSystem(bundle: String, name: String, executable: String?, appOwner: Bool, regular: Bool) -> Bool {
        if regular || appOwner { return false }
        let path = executable?.lowercased() ?? ""
        if path.hasPrefix("/system/library/") || path.hasPrefix("/usr/libexec/")
            || path.hasPrefix("/usr/sbin/") || path.contains("/cryptexes/os/system/library/") {
            return true
        }
        let b = bundle.lowercased()
        return b.hasPrefix("com.apple.") || systemNames[leaf(bundle)] != nil
            || systemNames[leaf(name)] != nil || systemNames[URL(fileURLWithPath: path).lastPathComponent] != nil
    }

    static func friendlySystemName(bundle: String, name: String, executable: String?) -> String {
        if let n = systemNames[leaf(bundle)] ?? systemNames[leaf(name)] { return n }
        if let executable, let n = systemNames[URL(fileURLWithPath: executable).lastPathComponent.lowercased()] { return n }
        if name.hasPrefix("com.apple.") { return String(name.dropFirst("com.apple.".count)) }
        if name.hasPrefix("process."), let executable { return URL(fileURLWithPath: executable).lastPathComponent }
        return name
    }
}
