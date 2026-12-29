import Foundation

/// Reads and writes backup files. Call these off the main thread, because
/// iCloud Drive can be slow to respond.
enum BackupFile {
    static func name(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HHmm"
        return "hans backup \(formatter.string(from: date))"
    }

    static func read(_ url: URL) throws -> Data {
        try withAccess(to: url) {
            var coordinationError: NSError?
            var result: Result<Data, Error> = .failure(CocoaError(.fileReadUnknown))
            NSFileCoordinator().coordinate(readingItemAt: url, error: &coordinationError) { readableURL in
                result = Result { try Data(contentsOf: readableURL) }
            }
            if let coordinationError { throw coordinationError }
            return try result.get()
        }
    }

    static func write(_ data: Data, named name: String, to folder: URL) throws {
        try withAccess(to: folder) {
            let file = folder.appending(path: "\(name).json")
            var coordinationError: NSError?
            var result: Result<Void, Error> = .failure(CocoaError(.fileWriteUnknown))
            NSFileCoordinator().coordinate(
                writingItemAt: file, options: .forReplacing, error: &coordinationError
            ) { writableURL in
                result = Result { try data.write(to: writableURL, options: .atomic) }
            }
            if let coordinationError { throw coordinationError }
            try result.get()
        }
    }

    /// Files and folders picked by the user are only readable inside this.
    static func withAccess<Value>(to url: URL, _ work: () throws -> Value) rethrows -> Value {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
        return try work()
    }
}
