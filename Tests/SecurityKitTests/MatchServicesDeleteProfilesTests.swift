import Foundation
import Path
import Testing
@testable import SecurityKit

@Suite("MatchServicesDeleteProfiles")
struct MatchServicesDeleteProfilesTests {
    private let directory: AbsolutePath

    init() throws {
        self.directory = try AbsolutePath(
            validating: FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .path
        )
    }

    @Test
    func `given files in profiles directory when profiles to delete then lists them and keeps them`() throws {
        try FileManager.default.createDirectory(
            atPath: directory.pathString,
            withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(atPath: directory.pathString) }
        let files = ["b.mobileprovision", "a.provisionprofile"].map { directory.appending(component: $0) }
        for file in files {
            FileManager.default.createFile(atPath: file.pathString, contents: Data())
        }

        let profiles = try makeSUT().profilesToDelete()

        #expect(profiles == files.sorted { $0.pathString < $1.pathString })
        #expect(files.allSatisfy { FileManager.default.fileExists(atPath: $0.pathString) })
    }

    @Test
    func `given missing profiles directory when listing and deleting then returns empty and does not throw`(
    ) throws {
        let sut = makeSUT()

        #expect(try sut.profilesToDelete().isEmpty)
        #expect(throws: Never.self) { try sut.deleteProfiles() }
    }

    private func makeSUT() -> MatchServicesDefault {
        MatchServicesDefault(
            keychainService: KeychainServicesMock(),
            matchSource: MatchSourceMock(),
            openSSL: OpenSSLServiceMock(),
            fileManager: FileManager.default,
            logger: NoopLoggerWrapper(),
            verbose: false,
            profilesDirectory: directory
        )
    }
}
