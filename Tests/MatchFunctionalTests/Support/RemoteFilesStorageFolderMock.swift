import Foundation
import Path
import RemoteFilesStorage

/// A ``RemoteFilesStorage`` backed by a local folder, so the S3 code paths run without S3.
/// Keys are paths relative to `root`; `get(key:into:)` writes to `<into>/<key>` like the S3 client.
struct RemoteFilesStorageFolderMock: RemoteFilesStorage {
    let root: AbsolutePath

    func ls(key: String?) async throws -> [String] {
        listKeys(prefix: key)
    }

    func ls(key: String?) throws -> [String] {
        listKeys(prefix: key)
    }

    func get(key: String, into: String) async throws {
        try download(key: key, into: into)
    }

    func get(key: String, into: String) throws {
        try download(key: key, into: into)
    }

    func get(key: String) async throws -> Data {
        try contents(of: key)
    }

    func get(key: String) throws -> Data {
        try contents(of: key)
    }

    func put(key: String, data: Data, acl _: ACL?) async throws {
        try upload(data, to: key)
    }

    func put(key: String, data: Data, acl _: ACL?) throws {
        try upload(data, to: key)
    }

    func put(path: String, into: String, acl _: ACL?) async throws {
        try upload(Data(contentsOf: URL(fileURLWithPath: path)), to: into)
    }

    func put(path: String, into: String, acl _: ACL?) throws {
        try upload(Data(contentsOf: URL(fileURLWithPath: path)), to: into)
    }

    func delete(key: String) async throws {
        try remove(key: key)
    }

    func delete(key: String) throws {
        try remove(key: key)
    }

    func shutdown() async throws {}

    // MARK: - Folder operations

    private func listKeys(prefix: String?) -> [String] {
        let fileManager = FileManager.default
        guard let enumerator = fileManager.enumerator(atPath: root.pathString) else {
            return []
        }

        return enumerator
            .compactMap { $0 as? String }
            .filter { relativePath in
                var isDirectory: ObjCBool = false
                fileManager.fileExists(
                    atPath: "\(root.pathString)/\(relativePath)",
                    isDirectory: &isDirectory
                )
                return !isDirectory.boolValue && relativePath.hasPrefix(prefix ?? "")
            }
            .sorted()
    }

    private func download(key: String, into: String) throws {
        let fileManager = FileManager.default
        let source = try AbsolutePath(validating: key, relativeTo: root)
        let destination = try AbsolutePath(validating: key, relativeTo: AbsolutePath(validating: into))
        try fileManager.createDirectory(
            atPath: destination.parentDirectory.pathString,
            withIntermediateDirectories: true
        )
        if fileManager.fileExists(atPath: destination.pathString) {
            try fileManager.removeItem(atPath: destination.pathString)
        }
        try fileManager.copyItem(atPath: source.pathString, toPath: destination.pathString)
    }

    private func contents(of key: String) throws -> Data {
        try Data(contentsOf: URL(fileURLWithPath: AbsolutePath(validating: key, relativeTo: root).pathString))
    }

    private func upload(_ data: Data, to key: String) throws {
        let destination = try AbsolutePath(validating: key, relativeTo: root)
        try FileManager.default.createDirectory(
            atPath: destination.parentDirectory.pathString,
            withIntermediateDirectories: true
        )
        try data.write(to: URL(fileURLWithPath: destination.pathString))
    }

    private func remove(key: String) throws {
        try FileManager.default.removeItem(atPath: AbsolutePath(validating: key, relativeTo: root).pathString)
    }
}
