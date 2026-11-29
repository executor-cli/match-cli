import ExecutorCore
import Foundation
import Path
import Testing
@testable import SecurityKit

/// Unit tests for `KeychainServicesDefault`. Drives a stubbed `SecurityCommand` to assert
/// the exact argv the wrapper hands to the `security` CLI, plus the pure path/name logic.
/// The login-keychain guard on `deleteKeychain` is exercised here because it is
/// safety-critical: a regression would let the tool wipe user credentials.
@Suite("KeychainServicesDefault")
struct KeychainServicesDefaultTests {
    // MARK: - Pure functions

    @Test
    func `given name when keychain path then appends keychain db suffix to keychains directory`() throws {
        // GIVEN
        let directory = try AbsolutePath(validating: "/tmp/keychains-fixture")
        let sut = makeSUT(keychainsDirectory: directory)

        // WHEN
        let path = sut.keychainPath(name: "Build")

        // THEN
        #expect(path.pathString == "/tmp/keychains-fixture/Build.keychain-db")
    }

    @Test
    func `given lowercase login when is default keychain then returns true`() throws {
        // GIVEN
        let sut = makeSUT()

        // WHEN / THEN — the login keychain is the macOS user default and must always
        // be flagged so callers refuse to delete or recreate it.
        #expect(try sut.isDefaultKeychain(name: "login"))
    }

    @Test
    func `given mixed case login when is default keychain then returns true`() throws {
        // GIVEN
        let sut = makeSUT()

        // WHEN / THEN — the check is documented as case-insensitive.
        #expect(try sut.isDefaultKeychain(name: "Login"))
        #expect(try sut.isDefaultKeychain(name: "LOGIN"))
    }

    @Test
    func `given non login name when is default keychain then returns false`() throws {
        // GIVEN
        let sut = makeSUT()

        // WHEN / THEN
        #expect(try sut.isDefaultKeychain(name: "Build") == false)
        #expect(try sut.isDefaultKeychain(name: "loginx") == false)
    }

    @Test
    func `given file manager reports existence when exists then returns value for keychain db path`() throws {
        // GIVEN
        let fileManager = FileManagerStub()
        let directory = try AbsolutePath(validating: "/tmp/keychains-fixture")
        fileManager.fileExistsAtPathClosure = { path in
            path == "/tmp/keychains-fixture/Build.keychain-db"
        }
        let sut = makeSUT(keychainsDirectory: directory, fileManager: fileManager)

        // WHEN
        let exists = sut.exists(name: "Build")

        // THEN
        #expect(exists)
        #expect(fileManager.fileExistsAtPathReceivedPaths == ["/tmp/keychains-fixture/Build.keychain-db"])
    }

    // MARK: - createKeychain

    @Test
    func `given name and password when create keychain then returns keychain path and passes expected args`(
    ) async throws {
        // GIVEN
        let command = SecurityCommandMock()
        command.runSecurityReturnStringUsingReturnValue = "ok"
        let directory = try AbsolutePath(validating: "/tmp/keychains-fixture")
        let sut = makeSUT(keychainsDirectory: directory, securityCommand: command)

        // WHEN
        let path = try await sut.createKeychain(name: "Build", using: "secret")

        // THEN
        #expect(path.pathString == "/tmp/keychains-fixture/Build.keychain-db")
        #expect(command.runSecurityReturnStringUsingCallsCount == 1)
        #expect(command.runSecurityReturnStringUsingReceivedInvocations.first == [
            "create-keychain",
            "-p", "secret",
            "/tmp/keychains-fixture/Build.keychain-db"
        ])
    }

    // MARK: - unlockKeychain / staysUnlockKeychain / lockKeychain

    @Test
    func `given name and password when unlock keychain then passes unlock args`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let directory = try AbsolutePath(validating: "/tmp/keychains-fixture")
        let sut = makeSUT(keychainsDirectory: directory, securityCommand: command)

        // WHEN
        try await sut.unlockKeychain(name: "Build", using: "secret")

        // THEN
        #expect(command.runSecurityReturnStringUsingReceivedInvocations.first == [
            "unlock-keychain",
            "-p", "secret",
            "/tmp/keychains-fixture/Build.keychain-db"
        ])
    }

    @Test
    func `given timeout when stays unlock keychain then passes set keychain settings args`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let directory = try AbsolutePath(validating: "/tmp/keychains-fixture")
        let sut = makeSUT(keychainsDirectory: directory, securityCommand: command)

        // WHEN
        try await sut.staysUnlockKeychain(name: "Build", timeout: 3_600)

        // THEN — the keychain path is its own argument, so paths with spaces stay one token.
        #expect(command.runSecurityReturnStringUsingReceivedInvocations.first == [
            "set-keychain-settings",
            "-t", "3600",
            "-l", "/tmp/keychains-fixture/Build.keychain-db"
        ])
    }

    @Test
    func `given name when lock keychain then passes lock keychain args`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let directory = try AbsolutePath(validating: "/tmp/keychains-fixture")
        let sut = makeSUT(keychainsDirectory: directory, securityCommand: command)

        // WHEN
        try await sut.lockKeychain(name: "Build")

        // THEN
        #expect(command.runSecurityReturnStringUsingReceivedInvocations.first == [
            "lock-keychain",
            "/tmp/keychains-fixture/Build.keychain-db"
        ])
    }

    // MARK: - deleteKeychain login-keychain guard

    @Test
    func `given login keychain when delete keychain then throws cannot delete default keychain`() async {
        // GIVEN — safety-critical: deleting the login keychain wipes user credentials.
        let command = SecurityCommandMock()
        let sut = makeSUT(securityCommand: command)

        // WHEN / THEN
        await #expect {
            try await sut.deleteKeychain(name: "login")
        } throws: { error in
            guard case let SecurityError.cannotDeleteDefaultKeychain(name) = error else {
                return false
            }

            return name == "login"
        }
        // And the wrapper must never reach `security delete-keychain` for the login case.
        #expect(command.runSecurityReturnStringUsingCallsCount == 0)
    }

    @Test
    func `given non login keychain when delete keychain then passes delete keychain args`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let directory = try AbsolutePath(validating: "/tmp/keychains-fixture")
        let sut = makeSUT(keychainsDirectory: directory, securityCommand: command)

        // WHEN
        try await sut.deleteKeychain(name: "Build")

        // THEN
        #expect(command.runSecurityReturnStringUsingReceivedInvocations.first == [
            "delete-keychain",
            "/tmp/keychains-fixture/Build.keychain-db"
        ])
    }

    // MARK: - setDefaultKeychain / setSearchList

    @Test
    func `given name and domain when set default keychain then passes default keychain set args`(
    ) async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let directory = try AbsolutePath(validating: "/tmp/keychains-fixture")
        let sut = makeSUT(keychainsDirectory: directory, securityCommand: command)

        // WHEN
        try await sut.setDefaultKeychain(name: "Build", domain: .user)

        // THEN
        #expect(command.runSecurityReturnStringsUsingReceivedInvocations.first == [
            "default-keychain",
            "-d", "user",
            "-s", "/tmp/keychains-fixture/Build.keychain-db"
        ])
    }

    @Test
    func `given paths when set search list then passes list keychains with paths`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let sut = makeSUT(securityCommand: command)
        let paths = try [
            AbsolutePath(validating: "/tmp/login.keychain-db"),
            AbsolutePath(validating: "/tmp/Build.keychain-db")
        ]

        // WHEN
        try await sut.setSearchList(paths, domain: .user)

        // THEN
        #expect(command.runSecurityReturnStringUsingReceivedInvocations.first == [
            "list-keychains",
            "-d", "user",
            "-s",
            "/tmp/login.keychain-db",
            "/tmp/Build.keychain-db"
        ])
    }

    // MARK: - setKeyPartitionList

    @Test
    func `given list when set key partition list then passes set key partition list args`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let directory = try AbsolutePath(validating: "/tmp/keychains-fixture")
        let sut = makeSUT(keychainsDirectory: directory, securityCommand: command)

        // WHEN
        try await sut.setKeyPartitionList(
            ["apple:", "codesign:"],
            for: "Build",
            using: "secret"
        )

        // THEN
        #expect(command.runSecurityUsingReceivedInvocations.first == [
            "set-key-partition-list",
            "-S", "apple:,codesign:",
            "-s",
            "-k", "secret",
            "/tmp/keychains-fixture/Build.keychain-db"
        ])
    }

    @Test
    func `given apple tools when set key partition list for apple tools then forwards apple partition list`(
    ) async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let directory = try AbsolutePath(validating: "/tmp/keychains-fixture")
        let sut = makeSUT(keychainsDirectory: directory, securityCommand: command)

        // WHEN
        try await sut.setKeyPartitionListForAppleTools(for: "Build", using: "secret")

        // THEN — apple-tool:, apple:, codesign: is the partition list every Apple signing
        // tool checks before reading the private key without prompting for a password.
        #expect(command.runSecurityUsingReceivedInvocations.first == [
            "set-key-partition-list",
            "-S", "apple-tool:,apple:,codesign:",
            "-s",
            "-k", "secret",
            "/tmp/keychains-fixture/Build.keychain-db"
        ])
    }

    // MARK: - importCertificate / importP12

    @Test
    func `given empty applications when import certificate then emits dash A flag`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let sut = makeSUT(securityCommand: command)
        let file = try AbsolutePath(validating: "/tmp/cert.cer")
        let keychain = try AbsolutePath(validating: "/tmp/Build.keychain-db")

        // WHEN
        try await sut.importCertificate(file: file, into: keychain, password: "p", applications: [])

        // THEN
        #expect(command.runSecurityReturnStringUsingReceivedInvocations.first == [
            "import", "/tmp/cert.cer",
            "-k", "/tmp/Build.keychain-db",
            "-A"
        ])
    }

    @Test
    func `given application list when import certificate then emits dash T per application`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let sut = makeSUT(securityCommand: command)
        let file = try AbsolutePath(validating: "/tmp/cert.cer")
        let keychain = try AbsolutePath(validating: "/tmp/Build.keychain-db")

        // WHEN
        try await sut.importCertificate(
            file: file,
            into: keychain,
            password: "p",
            applications: ["/usr/bin/codesign", "/usr/bin/security"]
        )

        // THEN
        #expect(command.runSecurityReturnStringUsingReceivedInvocations.first == [
            "import", "/tmp/cert.cer",
            "-k", "/tmp/Build.keychain-db",
            "-T", "/usr/bin/codesign",
            "-T", "/usr/bin/security"
        ])
    }

    @Test
    func `given empty applications when import P 12 then emits dash A flag and p 12 password`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let sut = makeSUT(securityCommand: command)
        let file = try AbsolutePath(validating: "/tmp/cert.p12")
        let keychain = try AbsolutePath(validating: "/tmp/Build.keychain-db")

        // WHEN
        try await sut.importP12(file: file, into: keychain, p12Password: "p12pw", applications: [])

        // THEN — `-P "<p12pw>"` is the .p12 export password, not the keychain password.
        #expect(command.runSecurityReturnStringUsingReceivedInvocations.first == [
            "import", "/tmp/cert.p12",
            "-k", "/tmp/Build.keychain-db",
            "-P", "p12pw",
            "-A"
        ])
    }

    @Test
    func `given application list when import P 12 then emits dash T per application`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let sut = makeSUT(securityCommand: command)
        let file = try AbsolutePath(validating: "/tmp/cert.p12")
        let keychain = try AbsolutePath(validating: "/tmp/Build.keychain-db")

        // WHEN
        try await sut.importP12(
            file: file,
            into: keychain,
            p12Password: "p12pw",
            applications: ["/usr/bin/codesign"]
        )

        // THEN
        #expect(command.runSecurityReturnStringUsingReceivedInvocations.first == [
            "import", "/tmp/cert.p12",
            "-k", "/tmp/Build.keychain-db",
            "-P", "p12pw",
            "-T", "/usr/bin/codesign"
        ])
    }

    // MARK: - findCertificate (error-swallowing)

    @Test
    func `given security succeeds when find certificate then returns true`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let sut = makeSUT(securityCommand: command)
        let keychain = try AbsolutePath(validating: "/tmp/Build.keychain-db")

        // WHEN
        let found = await sut.findCertificate(named: "My Cert", in: keychain)

        // THEN
        #expect(found)
        #expect(command.runSecurityUsingReceivedInvocations.first == [
            "find-certificate",
            "-c", "My Cert",
            "/tmp/Build.keychain-db"
        ])
    }

    @Test
    func `given security throws when find certificate then returns false`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        command.runSecurityUsingThrowableError = StubError.notFound
        let sut = makeSUT(securityCommand: command)
        let keychain = try AbsolutePath(validating: "/tmp/Build.keychain-db")

        // WHEN
        let found = await sut.findCertificate(named: "Missing", in: keychain)

        // THEN — swallowed error path: contract is to return false, not propagate.
        #expect(found == false)
    }

    // MARK: - checkKeychainUnlocked (error-swallowing)

    @Test
    func `given add find delete succeed when check keychain unlocked then returns true`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let sut = makeSUT(securityCommand: command)

        // WHEN
        let unlocked = try await sut.checkKeychainUnlocked(name: "Build")

        // THEN — wrapper must run add-generic-password, find-generic-password, then
        // delete-generic-password in that order before reporting "unlocked".
        #expect(unlocked)
        #expect(command.runSecurityUsingCallsCount == 3)
        #expect(command.runSecurityUsingReceivedInvocations[0].first == "add-generic-password")
        #expect(command.runSecurityUsingReceivedInvocations[1].first == "find-generic-password")
        #expect(command.runSecurityUsingReceivedInvocations[2].first == "delete-generic-password")
    }

    @Test
    func `given security throws when check keychain unlocked then returns false`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        command.runSecurityUsingThrowableError = StubError.notFound
        let sut = makeSUT(securityCommand: command)

        // WHEN
        let unlocked = try await sut.checkKeychainUnlocked(name: "Build")

        // THEN — swallowed error path: contract is to return false, not propagate.
        #expect(unlocked == false)
    }

    // MARK: - deleteCertificateAndIdentity

    @Test
    func `given delete identity throws when delete certificate and identity then still runs delete certificate`(
    ) async throws {
        // GIVEN — first call (delete-identity) throws, second (delete-certificate) succeeds.
        // The wrapper is documented as idempotent: either may have nothing to delete.
        let command = SecurityCommandMock()
        var seenSubcommands: [String] = []
        command.runSecurityUsingClosure = { parameters in
            guard let first = parameters.first else { return }

            seenSubcommands.append(first)
            if first == "delete-identity" {
                throw StubError.notFound
            }
        }
        let sut = makeSUT(securityCommand: command)
        let keychain = try AbsolutePath(validating: "/tmp/Build.keychain-db")

        // WHEN — must not propagate the swallowed delete-identity failure.
        try await sut.deleteCertificateAndIdentity(named: "My Cert", from: keychain)

        // THEN
        #expect(seenSubcommands == ["delete-identity", "delete-certificate"])
    }

    // MARK: - listKeychain / defaultKeychain / listKeychains / listCertificates

    @Test
    func `given nil specified keychains when list keychain then passes list keychains with domain`(
    ) async throws {
        // GIVEN
        let command = SecurityCommandMock()
        command.runSecurityReturnStringsUsingReturnValue = ["\"/tmp/login.keychain-db\""]
        let sut = makeSUT(securityCommand: command)

        // WHEN
        let result = try await sut.listKeychain(keychainDomain: .user, specifiedKeychains: nil, folder: nil)

        // THEN — quotes and surrounding whitespace are stripped from each output line.
        #expect(result == ["/tmp/login.keychain-db"])
        #expect(command.runSecurityReturnStringsUsingReceivedInvocations.first == [
            "list-keychains",
            "-d", "user"
        ])
    }

    @Test
    func `given specified keychains when list keychain then appends dash s per keychain path`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        let directory = try AbsolutePath(validating: "/tmp/keychains-fixture")
        let sut = makeSUT(keychainsDirectory: directory, securityCommand: command)

        // WHEN
        _ = try await sut.listKeychain(
            keychainDomain: .user,
            specifiedKeychains: ["Build", "Another"],
            folder: nil
        )

        // THEN
        #expect(command.runSecurityReturnStringsUsingReceivedInvocations.first == [
            "list-keychains",
            "-d", "user",
            "-s", "/tmp/keychains-fixture/Build.keychain-db",
            "-s", "/tmp/keychains-fixture/Another.keychain-db"
        ])
    }

    @Test
    func `given security output with leading whitespace and quotes when list keychain then strips both`(
    ) async throws {
        // GIVEN — reproduces the exact line shape `security list-keychains -d user` prints:
        // four leading spaces, the path wrapped in double quotes. The mix-and-match below
        // exercises every variation a real CLI invocation can produce on the same call.
        let command = SecurityCommandMock()
        command.runSecurityReturnStringsUsingReturnValue = [
            "    \"/Users/amine/Library/Keychains/login.keychain-db\"",
            "\t  \"/Users/amine/Library/Keychains/build.keychain-db\"  ",
            "/Users/amine/Library/Keychains/no-leading-space.keychain-db",
            "    /Users/amine/Library/Keychains/unquoted.keychain-db    "
        ]
        let sut = makeSUT(securityCommand: command)

        // WHEN
        let result = try await sut.listKeychain(
            keychainDomain: .user,
            specifiedKeychains: nil,
            folder: nil
        )

        // THEN — trimmingCharacters(.whitespacesAndNewlines) strips the leading 4-space
        // indent + any trailing whitespace, and replacingOccurrences("\"") strips the
        // surrounding quotes. Unquoted lines pass through untouched after trimming.
        #expect(result == [
            "/Users/amine/Library/Keychains/login.keychain-db",
            "/Users/amine/Library/Keychains/build.keychain-db",
            "/Users/amine/Library/Keychains/no-leading-space.keychain-db",
            "/Users/amine/Library/Keychains/unquoted.keychain-db"
        ])
    }

    @Test
    func `given security returns quoted path when default keychain then returns unquoted absolute path`(
    ) async throws {
        // GIVEN
        let command = SecurityCommandMock()
        command.runSecurityReturnStringUsingReturnValue = "    \"/tmp/login.keychain-db\"\n"
        let sut = makeSUT(securityCommand: command)

        // WHEN
        let path = try await sut.defaultKeychain(
            keychainDomain: .user,
            specifiedKeychains: nil,
            folder: nil
        )

        // THEN
        #expect(path.pathString == "/tmp/login.keychain-db")
        #expect(command.runSecurityReturnStringUsingReceivedInvocations.first == [
            "default-keychain",
            "-d", "user"
        ])
    }

    @Test
    func `given domain when list keychains then passes list keychains with domain`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        command.runSecurityReturnStringsUsingReturnValue = ["a", "b"]
        let sut = makeSUT(securityCommand: command)

        // WHEN
        let result = try await sut.listKeychains(for: .system)

        // THEN
        #expect(result == ["a", "b"])
        #expect(command.runSecurityReturnStringsUsingReceivedInvocations.first == [
            "list-keychains",
            "-d", "system"
        ])
    }

    @Test
    func `given security output when list certificates then delegates to identities use case`() async throws {
        // GIVEN
        let command = SecurityCommandMock()
        command.runSecurityReturnStringUsingReturnValue = "raw find-identity output"
        let parser = SecurityIdentitiesUseCaseMock()
        let expected = IdentityListing(
            matching: [Identity(index: 1, hash: "AAA", name: "Apple Dev")],
            valid: [Identity(index: 1, hash: "AAA", name: "Apple Dev")]
        )
        parser.parseIdentitiesFromReturnValue = expected
        let sut = makeSUT(securityCommand: command, identitiesUseCase: parser)
        let keychain = try AbsolutePath(validating: "/tmp/Build.keychain-db")

        // WHEN
        let listing = try await sut.listCertificates(in: keychain)

        // THEN
        #expect(listing == expected)
        #expect(parser.parseIdentitiesFromReceivedOutput == "raw find-identity output")
        #expect(command.runSecurityReturnStringUsingReceivedInvocations.first == [
            "find-identity",
            "-p", "basic",
            "/tmp/Build.keychain-db"
        ])
    }

    // MARK: - Helpers

    private func makeSUT(
        keychainsDirectory: AbsolutePath = AbsolutePath.temporary,
        securityCommand: any SecurityCommand = SecurityCommandMock(),
        identitiesUseCase: any SecurityIdentitiesUseCase = SecurityIdentitiesUseCaseMock(),
        fileManager: any FileManagerProtocol = FileManagerStub()
    ) -> KeychainServicesDefault {
        KeychainServicesDefault(
            logger: NoopLoggerWrapper(),
            verbose: false,
            securityCommand: securityCommand,
            identitiesUseCase: identitiesUseCase,
            keychainsDirectory: keychainsDirectory,
            fileManager: fileManager
        )
    }
}

private enum StubError: Error, Equatable {
    case notFound
}

/// Minimal `FileManagerProtocol` stub. Only `fileExists(atPath:)` is recorded — the SUT
/// never reaches the other members for the cases exercised here.
private final class FileManagerStub: FileManagerProtocol, @unchecked Sendable {
    private(set) var fileExistsAtPathReceivedPaths: [String] = []
    var fileExistsAtPathClosure: ((String) -> Bool)?
    var fileExistsAtPathReturnValue: Bool = false

    func fileExists(atPath path: String) -> Bool {
        fileExistsAtPathReceivedPaths.append(path)
        return fileExistsAtPathClosure.map { $0(path) } ?? fileExistsAtPathReturnValue
    }

    var currentDirectoryPath: String {
        ""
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
    func pathForCLI(withName _: String) -> String? {
        nil
    }
}
