import Foundation
import Path
import Testing
@testable import SecurityKit

@Suite("MatchOrchestratorDefault")
struct MatchOrchestratorDefaultTests {
    @Test
    func `given no keychain when run install then skips keychain management`() async throws {
        // GIVEN
        let keychainService = KeychainServicesMock()
        let matchService = MatchServicesMock()

        // WHEN
        try await runInstall(keychain: nil, keychainService: keychainService, matchService: matchService)

        // THEN
        #expect(keychainService.existsCallsCount == 0)
        #expect(keychainService.createKeychainCallsCount == 0)
        #expect(keychainService.deleteKeychainCallsCount == 0)
        #expect(keychainService.setDefaultKeychainCallsCount == 0)
        #expect(keychainService.setKeyPartitionListCallsCount == 0)
        #expect(matchService.installCertificatesCallsCount == 1)
        #expect(matchService.installCertificatesReceivedKeychains == [nil])
        #expect(matchService.installProfilesCallsCount == 1)
    }

    @Test
    func `given named keychain when run install then creates and sets up keychain`() async throws {
        // GIVEN
        let keychainService = KeychainServicesMock()
        keychainService.existsReturnValue = false
        let matchService = MatchServicesMock()

        // WHEN
        try await runInstall(keychain: "build", keychainService: keychainService, matchService: matchService)

        // THEN
        #expect(keychainService.createKeychainReceivedInvocations.map(\.name) == ["build"])
        #expect(keychainService.setKeyPartitionListReceivedInvocations.map(\.keychain) == ["build"])
        #expect(keychainService.setDefaultKeychainReceivedInvocations.map(\.name) == ["build", "build"])
        #expect(matchService.installCertificatesReceivedKeychains == ["build"])
    }

    private func runInstall(
        keychain: String?,
        keychainService: KeychainServicesMock,
        matchService: MatchServicesMock
    ) async throws {
        let orchestrator = MatchOrchestratorDefault(
            source: MatchSourceMock(),
            logger: NoopLoggerWrapper(),
            matchDryRunPrinter: MatchDryRunPrinterDefault(),
            openSSLService: OpenSSLServiceMock(),
            matchService: matchService,
            keychainService: keychainService
        )
        try await orchestrator.runInstall(
            appName: "com.example.app",
            directory: AbsolutePath.root.appending(component: "tmp"),
            shared: OrchestratorParameter(teamID: nil, type: .appstore),
            keychainArgs: OrchestratorMatchParameters(
                keychain: keychain,
                keychainPassword: "keychain-password",
                p12Password: "p12-password"
            ),
            dryRun: false,
            verbose: false,
            platforms: [.iOS],
            certificateFormats: [.p12],
            profileFormats: [.mobileProvision]
        )
    }
}
