import Foundation
import UIKit

/// Logs on disk, for a phone with no Mac attached (2026-12-08). `NSLog` and the engine's stderr writes both go to
/// `STDERR_FILENO`, so that descriptor is pointed at a pipe: a background reader copies every line into
/// `Documents/Logs/zcontrol-<stamp>.log` and echoes it to the original stderr, so a console still sees it.
/// A file is capped at 2 MB and only the newest five are kept.
final class ZLogFiles {
    static let shared = ZLogFiles()

    private let queue = DispatchQueue(label: "zcontrol.logfile", qos: .utility)
    private var handle: FileHandle?
    private var reader: FileHandle?
    private var originalStderr: Int32 = -1
    private var written = 0
    private let maxBytes = 2 * 1024 * 1024
    private let maxFiles = 5

    private(set) var current: URL?

    private init() {}

    /// Directory the logs live in, created on first use.
    static var directory: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return documents.appendingPathComponent("Logs", isDirectory: true)
    }

    func start() {
        guard handle == nil else { return }
        let folder = ZLogFiles.directory
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        prune(folder)
        guard openNewFile(in: folder) else { return }

        var descriptors: [Int32] = [0, 0]
        guard pipe(&descriptors) == 0 else { return }
        originalStderr = dup(STDERR_FILENO)
        dup2(descriptors[1], STDERR_FILENO)
        close(descriptors[1])
        let reader = FileHandle(fileDescriptor: descriptors[0], closeOnDealloc: false)
        self.reader = reader
        reader.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let self else { return }
            if self.originalStderr >= 0 {
                data.withUnsafeBytes { buffer in
                    _ = write(self.originalStderr, buffer.baseAddress, data.count)
                }
            }
            self.queue.async { self.append(data) }
        }
        NSLog("[ZControl] log file %@", current?.path ?? "none")
    }

    /// The newest log, for the export sheet.
    func newest() -> URL? {
        current ?? (try? FileManager.default.contentsOfDirectory(at: ZLogFiles.directory,
                                                                  includingPropertiesForKeys: nil))?
            .filter { $0.pathExtension == "log" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
            .first
    }

    // MARK: - private

    private func append(_ data: Data) {
        guard let handle else { return }
        handle.write(data)
        written += data.count
        if written > maxBytes {
            let folder = ZLogFiles.directory
            handle.closeFile()
            self.handle = nil
            _ = openNewFile(in: folder)
            prune(folder)
        }
    }

    @discardableResult
    private func openNewFile(in folder: URL) -> Bool {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        var url = folder.appendingPathComponent("zcontrol-\(formatter.string(from: Date())).log")
        var index = 1
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("zcontrol-\(formatter.string(from: Date()))-\(index).log")
            index += 1
        }
        FileManager.default.createFile(atPath: url.path, contents: nil)
        guard let file = try? FileHandle(forWritingAtPath: url.path) else { return false }
        handle = file
        current = url
        written = 0
        return true
    }

    private func prune(_ folder: URL) {
        guard let files = try? FileManager.default.contentsOfDirectory(at: folder,
                                                                       includingPropertiesForKeys: nil) else { return }
        let logs = files.filter { $0.pathExtension == "log" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
        for old in logs.dropFirst(maxFiles) {
            try? FileManager.default.removeItem(at: old)
        }
    }
}
