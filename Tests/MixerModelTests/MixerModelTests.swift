import Testing
@testable import Hlasitost

@MainActor struct MixerModelTests {
    private func model() -> MixerModel {
        let model = MixerModel(preview: true)
        model.onlyPlayingApps = false
        model.playingAppsFirst = false
        model.apps = [
            .init(id: "a", name: "Browser", icon: nil, processes: [], active: false),
            .init(id: "b", name: "Music", icon: nil, processes: [], active: true),
            .init(id: "c", name: "Calls", icon: nil, processes: [], active: true),
            .init(id: "s", name: "System Sounds", icon: nil, processes: [], active: true, isSystem: true)
        ]
        return model
    }

    @Test func searchIsCaseInsensitiveAndConfinedToTheGivenList() {
        let m = model()
        #expect(m.matchingApps(m.regularApps, query: "  MUS ").map(\.id) == ["b"])
        #expect(m.matchingApps(m.regularApps, query: "system").isEmpty)
        #expect(m.matchingApps(m.systemApps, query: "system").map(\.id) == ["s"])
        #expect(m.matchingApps(m.regularApps, query: " ").count == 3)
    }

    @Test func playingFirstAndOnlyPlayingAreIndependentOfSavedVolume() {
        let m = model()
        m.setVolume("a", 0.25)
        m.playingAppsFirst = true
        #expect(m.regularApps.map(\.id) == ["b", "c", "a"])
        m.onlyPlayingApps = true
        #expect(m.regularApps.map(\.id) == ["b", "c"])
        #expect(m.volume("a") == 0.25)
        #expect(m.systemApps.map(\.id) == ["s"])
    }

    @Test func presetsUnmuteAndResetRestoresAllSavedApps() {
        let m = model()
        m.setVolume("a", 0.25)
        m.toggleMute("a")
        #expect(m.muted.contains("a"))
        m.setVolume("a", 0.75)
        #expect(!m.muted.contains("a"))
        #expect(m.volume("a") == 0.75)
        m.setVolume("offline.app", 0.5)
        m.toggleMute("s")
        #expect(m.hasSavedMix)
        m.resetMix()
        #expect(!m.hasSavedMix)
        #expect(m.muted.isEmpty)
        #expect(m.volume("a") == 1)
        #expect(m.volume("offline.app") == 1)
        #expect(m.volume("s") == 1)
    }
}
