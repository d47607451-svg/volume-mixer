import SwiftUI
import AppKit

private struct MixerAnimationsKey: EnvironmentKey {
    static let defaultValue = true
}
extension EnvironmentValues {
    var mixerAnimationsEnabled: Bool {
        get { self[MixerAnimationsKey.self] }
        set { self[MixerAnimationsKey.self] = newValue }
    }
}

struct GlassSurface: ViewModifier {
    var transparency: Double
    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    Group {
                        if #available(macOS 26.0, *) {
                            RoundedRectangle(cornerRadius: 26).fill(.clear)
                                .glassEffect(.clear, in: RoundedRectangle(cornerRadius: 26))
                        } else { VisualEffect() }
                    }
                    .opacity(0.88 - transparency * 0.64)
                    Color.black.opacity(0.94 - transparency * 0.80)
                    LinearGradient(colors: [.white.opacity(0.07), .clear, .white.opacity(0.025)], startPoint: .topLeading, endPoint: .bottomTrailing)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white.opacity(0.19), lineWidth: 0.75))
            .preferredColorScheme(.dark)
    }
}
struct VisualEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow; view.blendingMode = .behindWindow; view.state = .active
        return view
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

struct GlassSlider: View {
    @Binding var value: Double
    var label: String
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.mixerAnimationsEnabled) private var animationsEnabled
    var body: some View {
        GeometryReader { geo in
            let travel = max(1, geo.size.width - 22)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.12)) .frame(height: 5)
                Capsule().fill(.white.opacity(0.9)).frame(width: 11 + travel * value, height: 5)
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(LinearGradient(colors: [.white, .white.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.9), lineWidth: 0.6))
                    .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
                    .frame(width: 22, height: hovering ? 17 : 15)
                    .offset(x: travel * value)
            }
            .frame(height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { gesture in
                value = min(1, max(0, (gesture.location.x - 11) / travel))
            })
            .onHover { hovering = $0 }
            .animation(animationsEnabled && !reduceMotion ? .easeOut(duration: 0.15) : nil, value: hovering)
        }
        .frame(height: 22)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue("\(Int(value * 100)) percent")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(1, value + 0.05)
            case .decrement: value = max(0, value - 0.05)
            @unknown default: break
            }
        }
        .focusable()
        .onKeyPress(.leftArrow) { value = max(0, value - 0.01); return .handled }
        .onKeyPress(.rightArrow) { value = min(1, value + 0.01); return .handled }
    }
}

struct MixerView: View {
    @ObservedObject var model: MixerModel
    var onSizeChange: (CGSize) -> Void = { _ in }
    @State var settings = false
    @State private var showSystem = false
    @State private var systemVisible = false
    @State private var pageVisible = true
    @State private var pageGeneration = 0
    @State private var systemGeneration = 0
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            mainCard
            if showSystem && !settings {
                systemCard
                    .opacity(systemVisible ? 1 : 0)
                    .allowsHitTesting(systemVisible)
            }
        }
        .fixedSize(horizontal: true, vertical: true)
        .environment(\.mixerAnimationsEnabled, model.animationsEnabled)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { newSize in
            onSizeChange(newSize)
        }
    }

    private var mainCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if settings {
                    Button { changePage() } label: { Image(systemName: "chevron.left").font(.system(size: 14, weight: .medium)) }
                        .buttonStyle(.plain).help("Back to mixer")
                }
                Text(settings ? "Settings" : "Volume").font(.system(size: 19, weight: .semibold))
                Spacer()
                if !settings {
                    Button { changePage() } label: { Image(systemName: "gearshape").font(.system(size: 16)) }
                        .buttonStyle(.plain).help("Settings").accessibilityLabel("Settings")
                }
            }.padding(.bottom, 11)
            Divider().overlay(.white.opacity(0.08))
            Group {
                if settings { settingsPage } else { mixerPage }
            }
            .opacity(pageVisible ? 1 : 0)
            .offset(y: pageVisible ? 0 : 3)
            .clipped()
        }
        .padding(15)
        .frame(width: 270)
        .fixedSize(horizontal: false, vertical: true)
        .modifier(GlassSurface(transparency: model.transparency))
    }

    private var systemCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "gearshape.2.fill").font(.system(size: 17))
                Text("System").font(.system(size: 19, weight: .semibold))
                Spacer()
                Button { setSystem(open: false) } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 16)) }
                    .buttonStyle(.plain).accessibilityLabel("Close System")
            }.padding(.bottom, 11)
            Divider()
            if model.systemApps.isEmpty {
                Text("No system audio right now.").font(.system(size: 12))
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 16)
            } else {
                appList(model.systemApps)
            }
        }
        .padding(15)
        .frame(width: 270)
        .fixedSize(horizontal: false, vertical: true)
        .modifier(GlassSurface(transparency: model.transparency))
    }

    private var motionEnabled: Bool { model.animationsEnabled && !reduceMotion }

    private func withoutMotion(_ changes: () -> Void) {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction, changes)
    }

    private func changePage() {
        pageGeneration += 1
        let generation = pageGeneration
        systemGeneration += 1
        let animated = motionEnabled
        // Size the destination immediately; only animate its pixels after
        // layout. This avoids an animated NSPanel frame fighting SwiftUI.
        withoutMotion {
            showSystem = false
            systemVisible = false
            settings.toggle()
            pageVisible = !animated
        }
        DispatchQueue.main.async {
            guard generation == pageGeneration else { return }
            withAnimation(animated ? .easeOut(duration: 0.16) : nil) {
                pageVisible = true
            }
            if settings { model.refreshLogin() }
        }
    }

    private func setSystem(open: Bool) {
        systemGeneration += 1
        let generation = systemGeneration
        let animated = motionEnabled
        if open {
            withoutMotion {
                showSystem = true
                systemVisible = !animated
            }
            DispatchQueue.main.async {
                guard generation == systemGeneration else { return }
                withAnimation(animated ? .easeOut(duration: 0.16) : nil) { systemVisible = true }
            }
        } else if animated {
            withAnimation(.easeIn(duration: 0.11)) { systemVisible = false }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                guard generation == systemGeneration else { return }
                withoutMotion { showSystem = false }
            }
        } else {
            withoutMotion { systemVisible = false; showSystem = false }
        }
    }

    private func appList(_ apps: [AudioApp]) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(apps) { app in
                    appRow(app)
                    if app.id != apps.last?.id { Divider().overlay(.white.opacity(0.04)) }
                }
            }
        }.scrollIndicators(.hidden)
        .frame(height: min(CGFloat(apps.count) * 62 + CGFloat(apps.filter { model.errors[$0.id] != nil }.count) * 62, 330))
    }
    private var mixerPage: some View {
        VStack(spacing: 0) {
            if model.regularApps.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "waveform").font(.system(size: 32)).foregroundStyle(.secondary)
                    Text("Nothing playing yet").font(.headline)
                    Text("Play audio in an app.\nAdjust its volume here.").font(.system(size: 13)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.frame(maxWidth: .infinity).padding(.vertical, 19)
            } else {
                appList(model.regularApps)
            }
            Divider().overlay(.white.opacity(0.08))
            Button {
                setSystem(open: !systemVisible)
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "gearshape.2.fill").font(.system(size: 16))
                        .frame(width: 28, height: 28)
                        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                    Text("System").font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("\(model.systemApps.count)").font(.system(size: 12)).foregroundStyle(.secondary)
                    Image(systemName: systemVisible ? "chevron.left" : "chevron.right").font(.system(size: 12, weight: .semibold))
                }
                .contentShape(Rectangle())
                .padding(.vertical, 7)
            }.buttonStyle(.plain).accessibilityLabel("System").accessibilityValue("\(model.systemApps.count) processes")
            if model.requestingAudioPermission {
                Text("Allow system audio access in the macOS prompt.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .padding(.top, 6)
            }
            if let message = model.permissionMessage {
                Text(message).font(.system(size: 11)).foregroundStyle(.orange)
                    .padding(.top, 6)
                Button("Open permissions") { model.openAudioPermissionSettings() }
                    .font(.system(size: 11)).buttonStyle(.plain)
            }
            HStack(spacing: 5) {
                Image(systemName: "hifispeaker.fill")
                Text(model.outputName).lineLimit(1)
                Spacer()
            }.font(.system(size: 11)).foregroundStyle(.tertiary).padding(.top, 8)
        }
    }
    private func appRow(_ app: AudioApp) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Group {
                    if let icon = app.icon { Image(nsImage: icon).resizable() }
                    else { Image(systemName: "app.fill").resizable().foregroundStyle(.secondary) }
                }.frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(app.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                        Spacer(minLength: 4)
                        Text("\(Int((model.muted.contains(app.id) ? 0 : model.volume(app.id)) * 100)) %")
                            .font(.system(size: 12, weight: .medium, design: .rounded)).monospacedDigit().foregroundStyle(.secondary)
                    }
                    GlassSlider(value: Binding(get: { model.muted.contains(app.id) ? 0 : model.volume(app.id) }, set: { model.setVolume(app.id, $0) }), label: "Volume for \(app.name)")
                }
                Button { model.toggleMute(app.id) } label: {
                    Image(systemName: model.muted.contains(app.id) ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 13)).frame(width: 25, height: 25)
                        .background(.white.opacity(model.muted.contains(app.id) ? 0.2 : 0.07), in: RoundedRectangle(cornerRadius: 10))
                }.buttonStyle(.plain).help(model.muted.contains(app.id) ? "Unmute" : "Mute")
                    .accessibilityLabel("\(model.muted.contains(app.id) ? "Unmute" : "Mute") \(app.name)")
            }
            if let error = model.errors[app.id] {
                Text(error).font(.system(size: 11)).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                Button("Retry") { model.retry() }.font(.system(size: 11)).buttonStyle(.plain)
            }
        }.padding(.vertical, 8)
    }
    private var settingsPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                sectionLabel("GENERAL")
                settingToggle("Launch at login", symbol: "power", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLogin($0) }))
                if let message = model.loginMessage { Text(message).font(.caption).foregroundStyle(.orange) }
                settingToggle("Only playing apps", symbol: "waveform", isOn: $model.onlyPlayingApps)
                Text("Hide idle apps. Saved volumes stay the same.")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
            }
            Divider().opacity(0.55)
            VStack(alignment: .leading, spacing: 10) {
                sectionLabel("APPEARANCE")
                settingToggle("Animations", symbol: "sparkles", isOn: $model.animationsEnabled)
                if reduceMotion {
                    Text("Reduce Motion is enabled in macOS.")
                        .font(.system(size: 10)).foregroundStyle(.secondary)
                }
                HStack {
                    Text("Transparency").font(.system(size: 12))
                    Spacer()
                    Text("\(Int(model.transparency * 100)) %")
                        .font(.system(size: 11, weight: .medium, design: .rounded)).monospacedDigit().foregroundStyle(.secondary)
                }
                GlassSlider(value: $model.transparency, label: "Panel transparency")
                HStack { Text("Solid"); Spacer(); Text("Clear") }.font(.system(size: 10)).foregroundStyle(.secondary)
            }
            Divider().opacity(0.55)
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 8) {
                    Text("System audio access lets Volume Mixer adjust each app. Your microphone stays unchanged.")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                    Button("Request permission") { model.requestAudioPermission() }
                        .disabled(model.requestingAudioPermission || model.preview)
                    Button("Open System Settings") { model.openAudioPermissionSettings() }
                    if let message = model.permissionMessage { Text(message).font(.caption).foregroundStyle(.orange) }
                }.padding(.top, 6).font(.system(size: 11))
            } label: {
                Label("Audio access", systemImage: "lock.shield").font(.system(size: 12))
            }
            Divider().opacity(0.55)
            HStack {
                Text("Volume Mixer \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0")")
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }.buttonStyle(.plain).foregroundStyle(.secondary)
            }.font(.system(size: 10))
        }.padding(.top, 14)
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title).font(.system(size: 9, weight: .semibold)).tracking(1).foregroundStyle(.tertiary)
    }

    private func settingToggle(_ title: String, symbol: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Label(title, systemImage: symbol).font(.system(size: 12))
            Spacer()
            Toggle(title, isOn: isOn).labelsHidden()
                .toggleStyle(.switch).controlSize(.mini).accessibilityLabel(title)
        }
    }
}
