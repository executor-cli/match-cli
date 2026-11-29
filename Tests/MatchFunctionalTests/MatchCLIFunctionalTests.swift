import Foundation
import Testing

/// Runs the built `match` executable as a user would.
@Suite("match executable")
final class MatchCLIFunctionalTests {
    private let directory: TemporaryDirectory

    init() throws {
        self.directory = try TemporaryDirectory()
    }

    deinit {
        directory.remove()
    }

    @Test
    func `given the version flag when running match then it prints a semantic version`() async throws {
        let result = try await MatchBinary.run(["--version"])

        #expect(result.exitCode == 0)
        #expect(result.output.trimmingCharacters(in: .whitespacesAndNewlines)
            .range(of: #"^\d+\.\d+\.\d+$"#, options: .regularExpression) != nil)
    }

    @Test
    func `given the help flag when running match then every subcommand is listed`() async throws {
        let result = try await MatchBinary.run(["--help"])

        #expect(result.exitCode == 0)
        for subcommand in [
            "certs",
            "profiles",
            "install",
            "delete-profiles",
            "keychain",
            "encrypt",
            "decrypt",
            "push"
        ] {
            #expect(result.output.contains(subcommand), "missing \(subcommand)")
        }
    }

    @Test
    func `given an unknown subcommand when running match then it exits with an error`() async throws {
        let result = try await MatchBinary.run(["not-a-command"])

        #expect(result.exitCode != 0)
    }

    @Test
    func `given a file when encrypted then decrypted with the cli then the content is restored`(
    ) async throws {
        let file = try directory.write("profile-bytes", to: "app.mobileprovision")

        let encrypt = try await MatchBinary.run(["encrypt", file.pathString, "--password", "cli-secret"])
        #expect(encrypt.exitCode == 0, "\(encrypt.output)")
        #expect(try directory.read(file).hasPrefix("U2FsdGVkX1"))

        let decrypt = try await MatchBinary.run(["decrypt", file.pathString, "--password", "cli-secret"])
        #expect(decrypt.exitCode == 0, "\(decrypt.output)")
        #expect(try directory.read(file) == "profile-bytes")
    }

    @Test
    func `given ENCRYPTION_SECRET when encrypting without password then the env var is used`() async throws {
        let file = try directory.write("cert-bytes", to: "development.cer")
        let environment = ["ENCRYPTION_SECRET": "env-secret"]

        let encrypt = try await MatchBinary.run(["encrypt", file.pathString], environment: environment)
        #expect(encrypt.exitCode == 0, "\(encrypt.output)")

        let decrypt = try await MatchBinary.run(["decrypt", file.pathString, "--password", "env-secret"])
        #expect(decrypt.exitCode == 0, "\(decrypt.output)")
        #expect(try directory.read(file) == "cert-bytes")
    }

    @Test
    func `given install without bundle id when running match then it fails with usage`() async throws {
        let result = try await MatchBinary.run(["install", "remote-storage"])

        #expect(result.exitCode != 0)
        #expect(result.output.contains("app-name"))
    }
}
