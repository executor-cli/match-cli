import Foundation
import Path

/// A uniquely named folder under the system temp directory, removed by ``remove()``.
struct TemporaryDirectory: Sendable {
    let path: AbsolutePath

    init(prefix: String = "match-functional") throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        self.path = try AbsolutePath(validating: url.resolvingSymlinksInPath().path)
    }

    @discardableResult
    func write(_ contents: String, to relativePath: String) throws -> AbsolutePath {
        let file = try AbsolutePath(validating: relativePath, relativeTo: path)
        try FileManager.default.createDirectory(
            atPath: file.parentDirectory.pathString,
            withIntermediateDirectories: true
        )
        try Data(contents.utf8).write(to: URL(fileURLWithPath: file.pathString))
        return file
    }

    func read(_ file: AbsolutePath) throws -> String {
        try String(contentsOfFile: file.pathString, encoding: .utf8)
    }

    func remove() {
        try? FileManager.default.removeItem(atPath: path.pathString)
    }
}
