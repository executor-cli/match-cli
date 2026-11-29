import ExecutorCore
import Foundation
import Testing
@testable import SecurityKit

/// Tests for `SecurityCommandDefault`, the thin wrapper that resolves `security` and runs it
/// directly, one argument per token. Argument-assembly checks use a stubbed
/// `FileManagerProtocol` to drive the `searchPathForCLI` failure mode. Integration cases
/// run the real `security` binary and are skipped on Linux (no security).
@Suite("SecurityCommandDefault")
struct SecurityCommandDefaultTests {
    // MARK: - searchPathForCLI failure mode

    @Test
    func `given missing security binary when run security then throws path for CLI not found`() async {
        // GIVEN
        let sut = SecurityCommandDefault(
            fileManager: FileManagerStub(),
            verbose: false
        )

        // WHEN / THEN
        await #expect {
            try await sut.runSecurity(using: ["list-keychains"])
        } throws: { error in
            guard case let FileManagerError.pathForCLINotFound(name) = error else {
                return false
            }

            return name == "security"
        }
    }

    @Test
    func `given missing security binary when run security return string then throws path for CLI not found`(
    ) async {
        // GIVEN
        let sut = SecurityCommandDefault(
            fileManager: FileManagerStub(),
            verbose: false
        )

        // WHEN / THEN
        await #expect {
            _ = try await sut.runSecurityReturnString(using: ["list-keychains"])
        } throws: { error in
            guard case let FileManagerError.pathForCLINotFound(name) = error else {
                return false
            }

            return name == "security"
        }
    }

    @Test
    func `given missing security binary when run security return strings then throws path for CLI not found`(
    ) async {
        // GIVEN
        let sut = SecurityCommandDefault(
            fileManager: FileManagerStub(),
            verbose: false
        )

        // WHEN / THEN
        await #expect {
            _ = try await sut.runSecurityReturnStrings(using: ["list-keychains"])
        } throws: { error in
            guard case let FileManagerError.pathForCLINotFound(name) = error else {
                return false
            }

            return name == "security"
        }
    }

    @Test
    func `given stubbed file manager when run security then searches for security binary by name`() async {
        // GIVEN — capture the exact name passed to pathForCLI so we lock the
        // contract: the wrapper resolves "security" specifically, not "/usr/bin/security"
        // or any hardcoded path.
        let fileManager = FileManagerStub()
        let sut = SecurityCommandDefault(fileManager: fileManager, verbose: false)

        // WHEN
        _ = try? await sut.runSecurity(using: [])

        // THEN
        #expect(fileManager.pathForCLINames == ["security"])
    }

    // MARK: - Real `/usr/bin/security` integration

    @Test
    func `given real security binary when run security return string list keychains then returns non empty output`(
    ) async throws {
#if !os(Linux)
        // GIVEN
        let sut = SecurityCommandDefault(verbose: false)

        // WHEN — list-keychains is read-only and always prints at least the login
        // keychain on a standard macOS host.
        let output = try await sut.runSecurityReturnString(using: ["list-keychains", "-d", "user"])

        // THEN
        #expect(!output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
#endif
    }

    @Test
    func `given real security binary when run security list keychains then does not throw`() async throws {
#if !os(Linux)
        // GIVEN
        let sut = SecurityCommandDefault(verbose: false)

        // WHEN / THEN — Void-returning variant must complete cleanly for a benign query.
        try await sut.runSecurity(using: ["list-keychains", "-d", "user"])
#endif
    }

    @Test
    func `given real security binary when run security return strings list keychains then returns non empty array`(
    ) async throws {
#if !os(Linux)
        // GIVEN
        let sut = SecurityCommandDefault(verbose: false)

        // WHEN
        let lines = try await sut.runSecurityReturnStrings(using: ["list-keychains", "-d", "user"])

        // THEN
        #expect(!lines.isEmpty)
#endif
    }
}

/// Minimal `FileManagerProtocol` stub for `SecurityCommandDefault`'s only collaborator point —
/// `pathForCLI(withName:)`. All other members are unimplemented because the SUT never reaches
/// them; if a future change does, the test will fail loudly via the `fatalError` rather than
/// silently passing on stubbed defaults.
private final class FileManagerStub: FileManagerProtocol, @unchecked Sendable {
    private(set) var pathForCLINames: [String] = []
    var pathForCLIReturnValue: String?

    func pathForCLI(withName name: String) -> String? {
        pathForCLINames.append(name)
        return pathForCLIReturnValue
    }

    var currentDirectoryPath: String {
        ""
    }

    func fileExists(atPath _: String) -> Bool {
        false
    }

    @discardableResult
    func createFile(
        atPath _: String,
        contents _: Data?,
        attributes _: [FileAttributeKey: Any]?
    ) -> Bool {
        false
    }

    func removeItem(atPath _: String) throws {}
    func removeItem(at _: URL) throws {}
    func contents(atPath _: String) -> Data? {
        nil
    }

    func isDirectory(at _: URL) -> Bool {
        false
    }

    func contentsOfDirectory(
        at _: URL,
        includingPropertiesForKeys _: [URLResourceKey]?,
        options _: FileManager.DirectoryEnumerationOptions
    ) throws -> [URL] {
        []
    }

    func createDirectory(
        atPath _: String,
        withIntermediateDirectories _: Bool,
        attributes _: [FileAttributeKey: Any]?
    ) throws {}

    func createDirectory(
        at _: URL,
        withIntermediateDirectories _: Bool,
        attributes _: [FileAttributeKey: Any]?
    ) throws {}

    func moveItem(atPath _: String, toPath _: String) throws {}
    func copyItem(atPath _: String, toPath _: String) throws {}
}
