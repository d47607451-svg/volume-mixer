import Foundation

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
