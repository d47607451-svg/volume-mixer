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
    @State private var dragging = false
    @State private var direction: CGFloat = 0
    @State private var lastX: CGFloat?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.mixerAnimationsEnabled) private var animationsEnabled
    var body: some View {
        GeometryReader { geo in
            let motion = animationsEnabled && !reduceMotion
            let travel = max(1, geo.size.width - 24)
            let center = 12 + travel * value
            let thumbWidth: CGFloat = motion && dragging ? 33 + abs(direction) * 5 : 24
            let thumbHeight: CGFloat = motion && dragging ? 19 : (hovering ? 17 : 15)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.12)).frame(height: 5)
                Capsule().fill(.white.opacity(0.9)).frame(width: center, height: 5)
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(LinearGradient(colors: [.white, .white.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.9), lineWidth: 0.6))
                    .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
                    .frame(width: thumbWidth, height: thumbHeight)
                    .offset(x: min(max(0, center - thumbWidth / 2 + direction * 3), max(0, geo.size.width - thumbWidth)))
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { gesture in
                if !dragging {
                    withAnimation(motion ? .easeOut(duration: 0.12) : nil) { dragging = true }
                }
                let delta = gesture.location.x - (lastX ?? gesture.location.x)
                if motion && abs(delta) > 0.2 { direction = min(1, max(-1, delta / 5)) }
                lastX = gesture.location.x
                let next = min(1, max(0, (gesture.location.x - 12) / travel))
                if value != next { value = next }
            }.onEnded { _ in
                lastX = nil
                withAnimation(motion ? .spring(response: 0.24, dampingFraction: 0.8) : nil) {
                    dragging = false
                    direction = 0
                }
            })
            .onHover { hover in
                withAnimation(motion ? .easeOut(duration: 0.12) : nil) { hovering = hover }
            }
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
    private enum SidePage: Equatable { case settings, system }
    @State private var sidePage: SidePage?
    @State private var sideVisible = false
    @State private var sideGeneration = 0
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    private let sideWidth: CGFloat = 240
    private let sideHeight: CGFloat = 365

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            mainCard
            if let sidePage {
                sideCard(sidePage)
                    .allowsHitTesting(sideVisible)
                    .accessibilityHidden(!sideVisible)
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
                Text("Volume").font(.system(size: 19, weight: .semibold))
                Spacer()
                Button { toggleSide(.settings) } label: {
                    Image(systemName: "gearshape").font(.system(size: 16))
                        .foregroundStyle(sidePage == .settings && sideVisible ? .white : .secondary)
                }
                .buttonStyle(.plain).help("Settings").accessibilityLabel("Settings")
            }.padding(.bottom, 11)
            Divider().overlay(.white.opacity(0.08))
            mixerPage
        }
        .padding(15)
        .frame(width: 270)
        .fixedSize(horizontal: false, vertical: true)
        .modifier(GlassSurface(transparency: model.transparency))
    }

    private func sideCard(_ page: SidePage) -> some View {
        // Keep the native window and glass material at their finished size.
        // Reveal a rounded mask and transform only the lightweight contents.
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: page == .settings ? "gearshape" : "gearshape.2.fill").font(.system(size: 17))
                Text(page == .settings ? "Settings" : "System").font(.system(size: 19, weight: .semibold))
                Spacer()
                Button { setSide(nil) } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 16))
                }
                .buttonStyle(.plain).accessibilityLabel(page == .settings ? "Close Settings" : "Close System")
            }.padding(.bottom, 11)
            Divider()
            if page == .settings {
                ScrollView { settingsPage }.scrollIndicators(.automatic)
            } else if model.systemApps.isEmpty {
                Text("No system audio right now.").font(.system(size: 12))
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 16)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(model.systemApps) { app in
                            appRow(app)
                            if app.id != model.systemApps.last?.id { Divider().overlay(.white.opacity(0.04)) }
                        }
                    }
                }.scrollIndicators(.automatic)
            }
        }
        .padding(15)
        .frame(width: sideWidth, height: sideHeight, alignment: .topLeading)
        .scaleEffect(sideVisible ? 1 : 0.92, anchor: .topLeading)
        .modifier(GlassSurface(transparency: model.transparency))
        .mask(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .frame(width: sideWidth, height: sideHeight)
                .scaleEffect(sideVisible ? 1 : 0.28, anchor: .topLeading)
        }
        .opacity(sideVisible ? 1 : 0)
    }

    private var motionEnabled: Bool { model.animationsEnabled && !reduceMotion }

    private func withoutMotion(_ changes: () -> Void) {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction, changes)
    }

    private func toggleSide(_ page: SidePage) {
        setSide(sidePage == page && sideVisible ? nil : page)
    }

    private func setSide(_ page: SidePage?) {
        sideGeneration += 1
        let generation = sideGeneration
        let animated = motionEnabled
        if let page {
            withoutMotion {
                sidePage = page
                sideVisible = !animated
            }
            // Let AppKit reserve the entire side panel before the reveal.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.025) {
                guard generation == sideGeneration else { return }
                withAnimation(animated ? .timingCurve(0.20, 0.78, 0.25, 1, duration: 0.27) : nil) { sideVisible = true }
                if page == .settings {
                    DispatchQueue.main.asyncAfter(deadline: .now() + (animated ? 0.30 : 0)) {
                        guard generation == sideGeneration else { return }
                        model.refreshLogin()
                    }
                }
            }
        } else if animated {
            withAnimation(.easeIn(duration: 0.16)) { sideVisible = false }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                guard generation == sideGeneration else { return }
                withoutMotion { sidePage = nil }
            }
        } else {
            withoutMotion { sideVisible = false; sidePage = nil }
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
                toggleSide(.system)
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "gearshape.2.fill").font(.system(size: 16))
                        .frame(width: 28, height: 28)
                        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                    Text("System").font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("\(model.systemApps.count)").font(.system(size: 12)).foregroundStyle(.secondary)
                    Image(systemName: sidePage == .system && sideVisible ? "chevron.left" : "chevron.right").font(.system(size: 12, weight: .semibold))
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
