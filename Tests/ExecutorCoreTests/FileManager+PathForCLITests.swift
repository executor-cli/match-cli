import Foundation
import Testing
@testable import ExecutorCore

@Suite("FileManager.pathForCLI(withName:)")
struct FileManagerPathForCLITests {
    private let fileManager = FileManager.default

    @Test
    func `returns a path for a CLI guaranteed to exist on macOS`() throws {
        // GIVEN
        let name = "ls"

        // WHEN
        let path = fileManager.pathForCLI(withName: name)

        // THEN
        let resolved = try #require(path)
        #expect(fileManager.fileExists(atPath: resolved))
        #expect(resolved.hasSuffix("/\(name)"))
    }

    @Test
    func `returned path is one of the well-known search locations`() throws {
        // GIVEN
        let name = "sh"
        let homeDirectory = fileManager.homeDirectoryForCurrentUser.path()
        let expectedCandidates: Set = [
            "/bin/\(name)",
            "/usr/bin/\(name)",
            "/usr/sbin/\(name)",
            "/usr/local/bin/\(name)",
            "/opt/homebrew/bin/\(name)",
            "/usr/local/opt/\(name)",
            "\(homeDirectory).local/share/swiftly/bin/\(name)",
            "\(homeDirectory).local/bin/\(name)",
            "\(homeDirectory).local/sbin/\(name)"
        ]

        // WHEN
        let path = fileManager.pathForCLI(withName: name)

        // THEN
        let resolved = try #require(path)
        #expect(expectedCandidates.contains(resolved))
    }

    @Test
    func `returns the first match when several search locations could resolve`() throws {
        // GIVEN — `sh` is shipped at /bin/sh on every macOS install and /bin appears
        // first in the search order, so the function must return that path even if a
        // copy is also installed via Homebrew at /usr/local/bin or /opt/homebrew/bin.
        let name = "sh"
        let primary = "/bin/\(name)"
        try #require(fileManager.fileExists(atPath: primary))

        // WHEN
        let path = fileManager.pathForCLI(withName: name)

        // THEN
        #expect(path == primary)
    }

    @Test
    func `returns nil when the CLI does not exist in any search location`() {
        // GIVEN — a UUID-based name guarantees no real binary will ever match.
        let name = "executor-missing-\(UUID().uuidString)"

        // WHEN
        let path = fileManager.pathForCLI(withName: name)

        // THEN
        #expect(path == nil)
    }

    @Test
    func `searchPathForCLI surfaces the resolved path for an existing binary`() throws {
        // GIVEN
        let name = "ls"

        // WHEN
        let path = try fileManager.searchPathForCLI(withName: name)

        // THEN
        #expect(fileManager.fileExists(atPath: path))
        #expect(path.hasSuffix("/\(name)"))
    }

    @Test
    func `searchPathForCLI throws pathForCLINotFound when nothing matches`() {
        // GIVEN
        let name = "executor-missing-\(UUID().uuidString)"

        // WHEN / THEN
        #expect {
            try fileManager.searchPathForCLI(withName: name)
        } throws: { error in
            guard case let FileManagerError.pathForCLINotFound(reported) = error else {
                return false
            }

            return reported == name
        }
    }
}
