import Foundation
import Path
import SecurityKit
import Testing

@Suite("Encryption with the real openssl binary")
final class EncryptionFunctionalTests {
    private let directory: TemporaryDirectory
    private let openSSL: any OpenSSLService
    private let sut: any EncryptionService
    private let password = "functional-secret"

    init() throws {
        let logger = NoopLoggerWrapper()
        self.directory = try TemporaryDirectory()
        self.openSSL = SecurityKitFactory.makeOpenSSLService(
            logger: logger,
            openSSLCommand: SecurityKitFactory.makeOpenSSLCommand(logger: logger)
        )
        self.sut = EncryptionServiceFactory.make(logger: logger, openSSL: openSSL)
    }

    deinit {
        directory.remove()
    }

    @Test
    func `given a file when encrypted then decrypted then the original content is restored`() async throws {
        let file = try directory.write("certificate-bytes", to: "development.cer")

        try await sut.encrypt(path: file, using: password)
        #expect(openSSL.isEncrypted(at: file))
        #expect(try directory.read(file) != "certificate-bytes")

        try await sut.decrypt(path: file, using: password)
        #expect(!openSSL.isEncrypted(at: file))
        #expect(try directory.read(file) == "certificate-bytes")
    }

    @Test
    func `given a folder when encrypted then every file in it is encrypted`() async throws {
        let first = try directory.write("first", to: "bucket/first.cer")
        let second = try directory.write("second", to: "bucket/second.p12")

        try await sut.encrypt(path: first.parentDirectory, using: password)

        #expect(openSSL.isEncrypted(at: first))
        #expect(openSSL.isEncrypted(at: second))
    }

    @Test
    func `given no password when encrypting then it throws`() async throws {
        let file = try directory.write("content", to: "file.cer")

        await #expect(throws: SecurityError.notFoundEncryptionPassword) {
            try await self.sut.encrypt(path: file, using: nil)
        }
    }

    @Test
    func `given a wrong password when decrypting then it throws`() async throws {
        let file = try directory.write("content", to: "file.cer")
        try await sut.encrypt(path: file, using: password)

        await withKnownIssue("Decrypt failures are logged, not thrown: #13") {
            await #expect(throws: (any Error).self) {
                try await self.sut.decrypt(path: file, using: "wrong-secret")
            }
        }
    }
}
