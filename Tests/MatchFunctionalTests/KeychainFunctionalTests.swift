#if os(macOS)
import Foundation
import Path
import SecurityKit
import Testing

/// Uses the real `/usr/bin/security` on keychains created in a temp folder, so the login
/// keychain and the default keychain are never touched.
@Suite("Keychain and certificate install with the real security binary", .serialized, .timeLimit(.minutes(2)))
final class KeychainFunctionalTests {
    private let keychains: TemporaryDirectory
    private let workspace: TemporaryDirectory
    private let logger = NoopLoggerWrapper()
    private let keychainService: any KeychainServices
    private let keychainPassword = "functional-keychain"
    private let encryptionSecret = "functional-secret"

    init() throws {
        self.keychains = try TemporaryDirectory(prefix: "match-keychains")
        self.workspace = try TemporaryDirectory(prefix: "match-workspace")
        self.keychainService = SecurityKitFactory.makeKeychainServices(
            logger: logger,
            keychainsDirectory: keychains.path
        )
    }

    deinit {
        keychains.remove()
        workspace.remove()
    }

    @Test
    func `given a locked keychain when unlocked then it is unlocked`() async throws {
        try await withTemporaryKeychain { name in
            #expect(keychainService.exists(name: name))

            // Never probe a locked keychain: on a runner with a GUI session it opens an unlock dialog and
            // hangs.
            try await keychainService.lockKeychain(name: name)
            try await keychainService.unlockKeychain(name: name, using: keychainPassword)
            #expect(try await keychainService.checkKeychainUnlocked(name: name))
        }
    }

    @Test
    func `given a keychain when deleted then it no longer exists`() async throws {
        let name = "match-functional-\(UUID().uuidString.prefix(8))"
        try await keychainService.createKeychain(name: name, using: keychainPassword)

        try await keychainService.deleteKeychain(name: name)

        #expect(!keychainService.exists(name: name))
    }

    @Test
    func `given an encrypted identity in the bucket when installing certificates then it is in the keychain`(
    ) async throws {
        let identity = try await SigningIdentityFixture.make(in: workspace.path)
        let bucket = try TemporaryDirectory(prefix: "match-bucket")
        defer { bucket.remove() }
        let openSSL = SecurityKitFactory.makeOpenSSLService(
            logger: logger,
            openSSLCommand: SecurityKitFactory.makeOpenSSLCommand(logger: logger)
        )
        let encryption = EncryptionServiceFactory.make(logger: logger, openSSL: openSSL)
        for (source, key) in [
            (identity.cer, "TEAM123/certs/Development/development.cer"),
            (identity.p12, "TEAM123/certs/Development/development.p12")
        ] {
            let stored = try bucket.write("", to: key)
            try FileManager.default.removeItem(atPath: stored.pathString)
            try FileManager.default.copyItem(atPath: source.pathString, toPath: stored.pathString)
            try await encryption.encrypt(path: stored, using: encryptionSecret)
        }
        let matchService = MatchServicesFactory.make(
            keychainService: keychainService,
            matchSource: MatchSourceFactory.makeRemoteStorage(
                s3Storage: RemoteFilesStorageFolderMock(root: bucket.path),
                encryptionService: encryption,
                matchRegex: MatchRegexFactory.make(regexType: .optimized),
                password: encryptionSecret,
                logger: logger
            ),
            logger: logger,
            openSSL: openSSL
        )
        let downloads = try TemporaryDirectory(prefix: "match-downloads")
        defer { downloads.remove() }

        try await withTemporaryKeychain { name in
            let report = try await matchService.installCertificates(
                appName: nil,
                type: .development,
                directory: downloads.path,
                keychain: name,
                keychainPassword: keychainPassword,
                p12Password: identity.p12Password,
                platforms: [.iOS],
                formats: [.cer, .p12]
            )

            #expect(report.keychain == keychainService.keychainPath(name: name))
            #expect(report.imported.map(\.basename).sorted() == ["development.cer", "development.p12"])
            let identities = try await keychainService.listCertificates(in: report.keychain)
            #expect(identities.matching.contains { $0.name == identity.commonName })
        }
    }

    // MARK: - Helpers

    /// Creates a keychain, runs `body`, and deletes the keychain whether `body` throws or not.
    private func withTemporaryKeychain(_ body: (String) async throws -> Void) async throws {
        let name = "match-functional-\(UUID().uuidString.prefix(8))"
        try await keychainService.createKeychain(name: name, using: keychainPassword)
        do {
            try await body(name)
        } catch {
            try? await keychainService.deleteKeychain(name: name)
            throw error
        }
        try await keychainService.deleteKeychain(name: name)
    }
}
#endif
