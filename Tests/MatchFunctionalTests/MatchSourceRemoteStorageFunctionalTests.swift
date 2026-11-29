import Foundation
import Path
import SecurityKit
import Testing

/// Runs the S3 match source end to end (list, regex, download, real openssl decrypt)
/// against a local folder instead of a bucket.
@Suite("Remote-storage match source on a local bucket")
final class MatchSourceRemoteStorageFunctionalTests {
    private let bucket: TemporaryDirectory
    private let workspace: TemporaryDirectory
    private let encryption: any EncryptionService
    private let logger = NoopLoggerWrapper()
    private let password = "functional-secret"

    init() throws {
        self.bucket = try TemporaryDirectory(prefix: "match-bucket")
        self.workspace = try TemporaryDirectory(prefix: "match-workspace")
        self.encryption = EncryptionServiceFactory.make(
            logger: logger,
            openSSL: SecurityKitFactory.makeOpenSSLService(
                logger: logger,
                openSSLCommand: SecurityKitFactory.makeOpenSSLCommand(logger: logger)
            )
        )
    }

    deinit {
        bucket.remove()
        workspace.remove()
    }

    // MARK: - Certificates

    @Test
    func `given an optimized bucket when fetching development certificates then only they are downloaded and decrypted`(
    ) async throws {
        try await store("dev-cer", at: "TEAM123/certs/Development/development.cer")
        try await store("dev-p12", at: "TEAM123/certs/Development/development.p12")
        try await store("dist-cer", at: "TEAM123/certs/AppStore/distribution.cer")

        let files = try await makeSource(.optimized).fetchCertificates(
            appName: nil,
            type: .development,
            into: workspace.path,
            platforms: [.iOS],
            formats: [.cer, .p12]
        )

        #expect(files.map(\.basename).sorted() == ["development.cer", "development.p12"])
        #expect(try files.map { try workspace.read($0) }.sorted() == ["dev-cer", "dev-p12"])
    }

    @Test
    func `given a certificate format filter when fetching then other formats are skipped`() async throws {
        try await store("dev-cer", at: "TEAM123/certs/Development/development.cer")
        try await store("dev-p12", at: "TEAM123/certs/Development/development.p12")

        let files = try await makeSource(.optimized).fetchCertificates(
            appName: nil,
            type: .development,
            into: workspace.path,
            platforms: [.iOS],
            formats: [.p12]
        )

        #expect(files.map(\.basename) == ["development.p12"])
    }

    // MARK: - Profiles

    @Test
    func `given profiles for several bundles when fetching one bundle then sibling bundles are not selected`(
    ) async throws {
        try await store("app", at: "TEAM123/Development/com.example.app/app.mobileprovision")
        try await store("widget", at: "TEAM123/Development/com.example.app.widget/widget.mobileprovision")
        try await store("store", at: "TEAM123/AppStore/com.example.app/store.mobileprovision")

        let files = try await makeSource(.optimized).fetchProfiles(
            appName: "com.example.app",
            type: .development,
            into: workspace.path,
            formats: [.mobileProvision]
        )

        #expect(files.map(\.basename) == ["app.mobileprovision"])
        #expect(try workspace.read(#require(files.first)) == "app")
    }

    @Test
    func `given iOS and macOS profiles when fetching macOS only then the provisionprofile is selected`(
    ) async throws {
        try await store("ios", at: "TEAM123/Development/com.example.app/app.mobileprovision")
        try await store("mac", at: "TEAM123/Development/com.example.app/app.provisionprofile")

        let files = try await makeSource(.optimized).fetchProfiles(
            appName: "com.example.app",
            type: .development,
            into: workspace.path,
            formats: [.provisionProfile]
        )

        #expect(files.map(\.basename) == ["app.provisionprofile"])
    }

    @Test
    func `given no profile for the bundle when fetching then it throws empty file`() async throws {
        try await store("other", at: "TEAM123/Development/com.other.app/other.mobileprovision")

        await #expect(throws: SecurityError.emptyFile) {
            try await self.makeSource(.optimized).fetchProfiles(
                appName: "com.example.app",
                type: .development,
                into: self.workspace.path,
                formats: [.mobileProvision]
            )
        }
    }

    // MARK: - Dry run

    @Test
    func `given a bucket when dry running profiles then the report lists matched and unmatched keys`(
    ) async throws {
        try await store("app", at: "TEAM123/Development/com.example.app/app.mobileprovision")
        try await store("cer", at: "TEAM123/certs/Development/development.cer")

        let report = try await makeSource(.optimized).dryRunProfiles(
            appName: "com.example.app",
            type: .development,
            into: workspace.path,
            formats: [.mobileProvision]
        )

        #expect(report.matched == ["TEAM123/Development/com.example.app/app.mobileprovision"])
        #expect(report.unmatched == ["TEAM123/certs/Development/development.cer"])
        #expect(try report.localFiles.map { try workspace.read($0) } == ["app"])
    }

    @Test
    func `given no matching profile when dry running then the report is empty instead of throwing`(
    ) async throws {
        try await store("cer", at: "TEAM123/certs/Development/development.cer")

        let report = try await makeSource(.optimized).dryRunProfiles(
            appName: "com.example.app",
            type: .development,
            into: workspace.path,
            formats: [.mobileProvision]
        )

        #expect(report.matched.isEmpty)
        #expect(report.localFiles.isEmpty)
    }

    // MARK: - Known gaps

    @Test
    func `given a bucket written by fastlane when fetching profiles then the fastlane layout is found`(
    ) async throws {
        try await store(
            "fastlane",
            at: "TEAM123/profiles/development/Development_com.example.app.mobileprovision"
        )

        await withKnownIssue("fastlane profile folders are lower-case: #14") {
            let files = try await makeSource(.fastlane).fetchProfiles(
                appName: "com.example.app",
                type: .development,
                into: workspace.path,
                formats: [.mobileProvision]
            )
            #expect(files.count == 1)
        }
    }

    @Test
    func `given a wrong encryption secret when fetching then it throws`() async throws {
        try await store("dev-cer", at: "TEAM123/certs/Development/development.cer")

        await withKnownIssue("Decrypt failures are logged, not thrown: #13") {
            await #expect(throws: (any Error).self) {
                try await self.makeSource(.optimized, password: "wrong-secret").fetchCertificates(
                    appName: nil,
                    type: .development,
                    into: self.workspace.path,
                    platforms: [.iOS],
                    formats: [.cer]
                )
            }
        }
    }

    // MARK: - Helpers

    private func makeSource(
        _ layout: MatchRegexFactory.MatchRegexType,
        password: String? = nil
    ) -> any MatchSource {
        MatchSourceFactory.makeRemoteStorage(
            s3Storage: RemoteFilesStorageFolderMock(root: bucket.path),
            encryptionService: encryption,
            matchRegex: MatchRegexFactory.make(regexType: layout),
            password: password ?? self.password,
            logger: logger
        )
    }

    private func store(_ contents: String, at key: String) async throws {
        let file = try bucket.write(contents, to: key)
        try await encryption.encrypt(path: file, using: password)
    }
}
