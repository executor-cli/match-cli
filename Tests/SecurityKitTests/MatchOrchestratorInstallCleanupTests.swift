import Foundation
import Path
import Testing
@testable import SecurityKit

struct MatchOrchestratorInstallCleanupTests {
    private struct InstallError: Error, Equatable {}

    private let fileManager = FileManager.default

    @Test
    func `successful install removes working directory`() async throws {
        let directory = try makeDirectory()
        defer { try? fileManager.removeItem(atPath: directory.pathString) }
        let matchService = MatchServicesMock()

        try await runInstall(matchService: matchService, directory: directory, dryRun: false)

        let workingDirectory = try #require(matchService.installCertificatesReceivedDirectory)
        #expect(workingDirectory.parentDirectory == directory)
        #expect(matchService.installProfilesReceivedDirectory == workingDirectory)
        #expect(!fileManager.fileExists(atPath: workingDirectory.pathString))
        #expect(fileManager.fileExists(atPath: directory.pathString))
    }

    @Test
    func `failing install removes working directory and rethrows`() async throws {
        let directory = try makeDirectory()
        defer { try? fileManager.removeItem(atPath: directory.pathString) }
        let userFile = directory.appending(component: "keep.txt")
        fileManager.createFile(atPath: userFile.pathString, contents: Data("keep".utf8))
        let matchService = MatchServicesMock()
        matchService.installProfilesThrowableError = InstallError()

        await #expect(throws: InstallError()) {
            try await runInstall(matchService: matchService, directory: directory, dryRun: false)
        }

        let workingDirectory = try #require(matchService.installCertificatesReceivedDirectory)
        #expect(!fileManager.fileExists(atPath: workingDirectory.pathString))
        #expect(fileManager.fileExists(atPath: userFile.pathString))
    }

    @Test
    func `dry run fetches into directory and deletes nothing`() async throws {
        let directory = try makeDirectory()
        defer { try? fileManager.removeItem(atPath: directory.pathString) }
        let userFile = directory.appending(component: "keep.txt")
        fileManager.createFile(atPath: userFile.pathString, contents: Data("keep".utf8))
        let source = MatchSourceMock()
        let matchService = MatchServicesMock()

        try await runInstall(source: source, matchService: matchService, directory: directory, dryRun: true)

        #expect(source.dryRunCertificatesReceivedInvocations.map(\.directory) == [directory])
        #expect(source.dryRunProfilesReceivedInvocations.map(\.directory) == [directory])
        #expect(matchService.installCertificatesReceivedDirectory == nil)
        #expect(fileManager.fileExists(atPath: userFile.pathString))
        #expect(try fileManager.contentsOfDirectory(atPath: directory.pathString) == ["keep.txt"])
    }

    private func makeDirectory() throws -> AbsolutePath {
        let directory = AbsolutePath.temporary
            .appending(component: "match-install-tests-\(UUID().uuidString)")
        try fileManager.createDirectory(atPath: directory.pathString, withIntermediateDirectories: true)
        return directory
    }

    private func runInstall(
        source: MatchSourceMock = MatchSourceMock(),
        matchService: MatchServicesMock,
        directory: AbsolutePath,
        dryRun: Bool
    ) async throws {
        let keychainService = KeychainServicesMock()
        keychainService.isDefaultKeychainReturnValue = true
        let sut = MatchOrchestratorDefault(
            source: source,
            logger: NoopLoggerWrapper(),
            matchDryRunPrinter: .default,
            openSSLService: OpenSSLServiceMock(),
            matchService: matchService,
            keychainService: keychainService
        )

        try await sut.runInstall(
            appName: "com.example.app",
            directory: directory,
            shared: OrchestratorParameter(teamID: nil, type: .appstore),
            keychainArgs: OrchestratorMatchParameters(
                keychain: nil,
                keychainPassword: "kc",
                p12Password: "p12"
            ),
            dryRun: dryRun,
            verbose: false,
            platforms: [.iOS],
            certificateFormats: [.p12],
            profileFormats: [.mobileProvision]
        )
    }
}
