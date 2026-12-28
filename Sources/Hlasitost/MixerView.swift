import SwiftUI
import AppKit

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
            .animation(.easeOut(duration: 0.15), value: hovering)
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
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            mainCard
            if showSystem && !settings { systemCard }
        }
        .fixedSize(horizontal: true, vertical: true)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { newSize in
            onSizeChange(newSize)
        }
    }

    private var mainCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if settings {
                    Button { changePage() } label: { Image(systemName: "chevron.left").font(.system(size: 14, weight: .medium)) }
                        .buttonStyle(.plain).help("Späť na hlasitosť")
                } else { Image(systemName: "speaker.wave.2.fill").font(.system(size: 17)) }
                Text(settings ? "Nastavenia" : "Volume").font(.system(size: 19, weight: .semibold))
                Spacer()
                if !settings {
                    Button { model.refreshLogin(); changePage() } label: { Image(systemName: "gearshape").font(.system(size: 16)) }
                        .buttonStyle(.plain).help("Nastavenia").accessibilityLabel("Nastavenia")
                }
            }.padding(.bottom, 11)
            Divider().overlay(.white.opacity(0.08))
            if settings { settingsPage.transition(.opacity) } else { mixerPage.transition(.opacity) }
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
                Button { showSystem = false } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 16)) }
                    .buttonStyle(.plain).accessibilityLabel("Zatvoriť System")
            }.padding(.bottom, 11)
            Divider()
            if model.systemApps.isEmpty {
                Text("Momentálne žiadny systémový zvuk.").font(.system(size: 12))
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

    private func changePage() {
        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.88)) {
            showSystem = false
            settings.toggle()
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
                    Text("Zatiaľ je tu ticho").font(.headline)
                    Text("Spusti zvuk v aplikácii.\nJej hlasitosť potom nastavíš tu.").font(.system(size: 13)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.frame(maxWidth: .infinity).padding(.vertical, 19)
            } else {
                appList(model.regularApps)
            }
            Divider().overlay(.white.opacity(0.08))
            Button {
                showSystem.toggle()
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "gearshape.2.fill").font(.system(size: 16))
                        .frame(width: 28, height: 28)
                        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                    Text("System").font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("\(model.systemApps.count)").font(.system(size: 12)).foregroundStyle(.secondary)
                    Image(systemName: showSystem ? "chevron.left" : "chevron.right").font(.system(size: 12, weight: .semibold))
                }
                .contentShape(Rectangle())
                .padding(.vertical, 7)
            }.buttonStyle(.plain).accessibilityLabel("System").accessibilityValue("\(model.systemApps.count) procesov")
            if model.requestingAudioPermission {
                Text("Potvrď povolenie systémového zvuku od macOS.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .padding(.top, 6)
            }
            if let message = model.permissionMessage {
                Text(message).font(.system(size: 11)).foregroundStyle(.orange)
                    .padding(.top, 6)
                Button("Otvoriť povolenia") { model.openAudioPermissionSettings() }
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
                    GlassSlider(value: Binding(get: { model.muted.contains(app.id) ? 0 : model.volume(app.id) }, set: { model.setVolume(app.id, $0) }), label: "Hlasitosť \(app.name)")
                }
                Button { model.toggleMute(app.id) } label: {
                    Image(systemName: model.muted.contains(app.id) ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 13)).frame(width: 25, height: 25)
                        .background(.white.opacity(model.muted.contains(app.id) ? 0.2 : 0.07), in: RoundedRectangle(cornerRadius: 10))
                }.buttonStyle(.plain).help(model.muted.contains(app.id) ? "Zapnúť zvuk" : "Stíšiť")
                    .accessibilityLabel("\(model.muted.contains(app.id) ? "Zapnúť zvuk" : "Stíšiť") \(app.name)")
            }
            if let error = model.errors[app.id] {
                Text(error).font(.system(size: 11)).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                Button("Skúsiť znova") { model.retry() }.font(.system(size: 11)).buttonStyle(.plain)
            }
        }.padding(.vertical, 8)
    }
    private var settingsPage: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Spustiť pri prihlásení", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLogin($0) }))
                .toggleStyle(.switch).font(.system(size: 14)).padding(.top, 12)
            if let message = model.loginMessage { Text(message).font(.caption).foregroundStyle(.orange) }
            Divider()
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("Priehľadnosť panela").font(.system(size: 14, weight: .medium))
                    Spacer()
                    Text("\(Int(model.transparency * 100)) %").font(.system(size: 12)).monospacedDigit()
                }
                GlassSlider(value: $model.transparency, label: "Priehľadnosť panela")
                HStack { Text("Menej"); Spacer(); Text("Viac") }.font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Divider()
            VStack(alignment: .leading, spacing: 5) {
                Button("Vyžiadať povolenie zvuku") { model.requestAudioPermission() }
                    .disabled(model.requestingAudioPermission)
                Button("Otvoriť systémové povolenia") { model.openAudioPermissionSettings() }
                if let message = model.permissionMessage {
                    Text(message).font(.caption).foregroundStyle(.orange)
                }
            }.font(.system(size: 12))
            Divider()
            HStack {
                Text("Volume 0.1.0 · beta").foregroundStyle(.tertiary)
                Spacer()
                Button("Ukončiť") { NSApplication.shared.terminate(nil) }.buttonStyle(.plain).foregroundStyle(.secondary)
            }.font(.system(size: 11))
        }
    }
}
