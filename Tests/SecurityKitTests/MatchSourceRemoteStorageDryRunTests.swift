import Foundation
import Path
import Testing
@testable import SecurityKit

struct MatchSourceRemoteStorageDryRunTests {
    @Test
    func `given mixed bucket when dry run certificates then matched unmatched partitioned`() async throws {
        // GIVEN
        let storage = RemoteFilesStorageMock()
        storage.lsAsyncReturnValue = [
            "match/certs/distribution/AppStore.cer",
            "match/certs/development/Dev.cer",
            "match/profiles/AppStore/com.example/foo.mobileprovision"
        ]
        let regex = MatchRegexMock()
        regex.certsReturnValue = ".*/certs/distribution/.*\\.cer$"
        let sut = MatchSourceFactory.makeRemoteStorage(
            s3Storage: storage,
            encryptionService: EncryptionServiceMock(),
            matchRegex: regex,
            password: "secret",
            logger: NoopLoggerWrapper(),
            verbose: false
        )

        // WHEN
        let report = try await sut.dryRunCertificates(
            appName: nil,
            type: .appstore,
            into: AbsolutePath(validating: "/tmp/match-dryrun"),
            platforms: [.iOS],
            formats: [.cer]
        )

        // THEN
        #expect(report.kind == .certificates)
        #expect(report.pattern == ".*/certs/distribution/.*\\.cer$")
        #expect(report.matched == ["match/certs/distribution/AppStore.cer"])
        #expect(Set(report.unmatched) == Set([
            "match/certs/development/Dev.cer",
            "match/profiles/AppStore/com.example/foo.mobileprovision"
        ]))
        #expect(report.localFiles.map(\.pathString) == [
            "/tmp/match-dryrun/match/certs/distribution/AppStore.cer"
        ])
    }

    @Test
    func `given mixed bucket when dry run profiles then matched unmatched partitioned`() async throws {
        // GIVEN
        let storage = RemoteFilesStorageMock()
        storage.lsAsyncReturnValue = [
            "profiles/AppStore/com.example/foo.mobileprovision",
            "profiles/AppStore/com.other/bar.mobileprovision",
            "certs/distribution/AppStore.cer"
        ]
        let regex = MatchRegexMock()
        regex.profilesReturnValue = ".*/AppStore/com\\.example/.*\\.(mobileprovision|provisionprofile)$"
        let sut = MatchSourceFactory.makeRemoteStorage(
            s3Storage: storage,
            encryptionService: EncryptionServiceMock(),
            matchRegex: regex,
            password: "pw",
            logger: NoopLoggerWrapper(),
            verbose: false
        )

        // WHEN
        let report = try await sut.dryRunProfiles(
            appName: "com.example",
            type: .appstore,
            into: AbsolutePath(validating: "/tmp/match-dryrun"),
            formats: [.mobileProvision]
        )

        // THEN
        #expect(report.kind == .profiles)
        #expect(report.pattern == ".*/AppStore/com\\.example/.*\\.(mobileprovision|provisionprofile)$")
        #expect(report.matched == ["profiles/AppStore/com.example/foo.mobileprovision"])
        #expect(Set(report.unmatched) == Set([
            "profiles/AppStore/com.other/bar.mobileprovision",
            "certs/distribution/AppStore.cer"
        ]))
        #expect(regex.profilesReceivedInvocations.first?.appName == "com.example")
    }

    @Test
    func `given no matches when dry run certificates then returns empty matched without throwing`(
    ) async throws {
        // GIVEN
        let storage = RemoteFilesStorageMock()
        storage.lsAsyncReturnValue = [
            "unrelated/key1.txt",
            "unrelated/key2.txt"
        ]
        let regex = MatchRegexMock()
        regex.certsReturnValue = ".*/certs/distribution/.*\\.cer$"
        let sut = MatchSourceFactory.makeRemoteStorage(
            s3Storage: storage,
            encryptionService: EncryptionServiceMock(),
            matchRegex: regex,
            password: nil,
            logger: NoopLoggerWrapper(),
            verbose: false
        )

        // WHEN
        let report = try await sut.dryRunCertificates(
            appName: nil,
            type: .appstore,
            into: AbsolutePath(validating: "/tmp/match-dryrun"),
            platforms: [.iOS],
            formats: [.cer]
        )

        // THEN
        #expect(report.matched.isEmpty)
        #expect(Set(report.unmatched) == Set(["unrelated/key1.txt", "unrelated/key2.txt"]))
        #expect(report.localFiles.isEmpty)
    }

    @Test
    func `given no matches when dry run profiles then returns empty matched without throwing`() async throws {
        // GIVEN
        let storage = RemoteFilesStorageMock()
        storage.lsAsyncReturnValue = ["unrelated/key.txt"]
        let regex = MatchRegexMock()
        regex.profilesReturnValue = ".*/AppStore/com\\.missing/.*\\.mobileprovision$"
        let sut = MatchSourceFactory.makeRemoteStorage(
            s3Storage: storage,
            encryptionService: EncryptionServiceMock(),
            matchRegex: regex,
            password: nil,
            logger: NoopLoggerWrapper(),
            verbose: false
        )

        // WHEN
        let report = try await sut.dryRunProfiles(
            appName: "com.missing",
            type: .appstore,
            into: AbsolutePath(validating: "/tmp/match-dryrun"),
            formats: [.mobileProvision]
        )

        // THEN
        #expect(report.matched.isEmpty)
        #expect(report.unmatched == ["unrelated/key.txt"])
        #expect(report.localFiles.isEmpty)
    }

    @Test
    func `given empty bucket when dry run certificates then both lists empty`() async throws {
        // GIVEN
        let storage = RemoteFilesStorageMock()
        storage.lsAsyncReturnValue = []
        let regex = MatchRegexMock()
        regex.certsReturnValue = ".*"
        let sut = MatchSourceFactory.makeRemoteStorage(
            s3Storage: storage,
            encryptionService: EncryptionServiceMock(),
            matchRegex: regex,
            password: nil,
            logger: NoopLoggerWrapper(),
            verbose: false
        )

        // WHEN
        let report = try await sut.dryRunCertificates(
            appName: nil,
            type: .appstore,
            into: AbsolutePath(validating: "/tmp/match-dryrun"),
            platforms: [.iOS],
            formats: [.cer]
        )

        // THEN
        #expect(report.matched.isEmpty)
        #expect(report.unmatched.isEmpty)
        #expect(report.localFiles.isEmpty)
        #expect(report.pattern == ".*")
    }

    @Test
    func `given dry run then pattern returned verbatim for diagnostics`() async throws {
        // GIVEN
        let storage = RemoteFilesStorageMock()
        storage.lsAsyncReturnValue = []
        let regex = MatchRegexMock()
        regex.certsReturnValue = "^certs/distribution/[A-Z]+\\.cer$"
        let sut = MatchSourceFactory.makeRemoteStorage(
            s3Storage: storage,
            encryptionService: EncryptionServiceMock(),
            matchRegex: regex,
            password: nil,
            logger: NoopLoggerWrapper(),
            verbose: false
        )

        // WHEN
        let report = try await sut.dryRunCertificates(
            appName: nil,
            type: .development,
            into: AbsolutePath(validating: "/tmp/match-dryrun"),
            platforms: [.iOS],
            formats: [.cer]
        )

        // THEN
        #expect(report.pattern == "^certs/distribution/[A-Z]+\\.cer$")
    }
}
