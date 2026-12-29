import Foundation
import Testing
@testable import Hlasitost

struct InstanceLockTests {
    @Test func rejectsSecondInstanceAndAllowsRelaunch() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("instance.lock")
        func firstLaunch() {
            guard case .acquired(let lock) = InstanceLock.acquire(at: file) else {
                Issue.record("First instance must acquire lock")
                return
            }
            withExtendedLifetime(lock) {
                guard case .alreadyRunning = InstanceLock.acquire(at: file) else {
                    Issue.record("Second instance must be rejected")
                    return
                }
            }
        }
        firstLaunch()
        guard case .acquired(let next) = InstanceLock.acquire(at: file) else {
            Issue.record("Relaunch after release must acquire lock")
            return
        }
        withExtendedLifetime(next) {}
    }

    @Test func unavailableLockPathDoesNotCrash() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("missing.lock")
        guard case .unavailable = InstanceLock.acquire(at: file) else {
            Issue.record("Missing directory should be reported as unavailable")
            return
        }
    }
}
