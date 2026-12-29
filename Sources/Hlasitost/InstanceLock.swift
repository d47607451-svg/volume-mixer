import Foundation
import Darwin

/// A per-user, process-lifetime advisory lock; never unlink the lock file,
/// since another process may already be waiting on its inode.
final class InstanceLock {
    enum Result {
        case acquired(InstanceLock)
        case alreadyRunning
        case unavailable
    }

    private let descriptor: Int32
    private init(descriptor: Int32) { self.descriptor = descriptor }
    deinit { close(descriptor) }

    static func acquire(bundleIdentifier: String) -> Result {
        guard let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return .unavailable
        }
        let directory = support.appendingPathComponent(bundleIdentifier, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                     attributes: [.posixPermissions: 0o700])
        } catch { return .unavailable }
        return acquire(at: directory.appendingPathComponent("instance.lock"))
    }

    static func acquire(at url: URL) -> Result {
        let fd = url.withUnsafeFileSystemRepresentation { path in
            guard let path else { return Int32(-1) }
            return Darwin.open(path, O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0o600)
        }
        guard fd >= 0 else { return .unavailable }
        var info = stat()
        guard fstat(fd, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG,
              info.st_uid == getuid() else {
            close(fd)
            return .unavailable
        }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            let code = errno
            close(fd)
            return code == EWOULDBLOCK ? .alreadyRunning : .unavailable
        }
        return .acquired(InstanceLock(descriptor: fd))
    }
}
