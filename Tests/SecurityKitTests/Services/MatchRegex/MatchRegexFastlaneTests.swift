import Foundation
import Testing
@testable import SecurityKit

// MARK: - MatchRegexFastlane — profiles

@Suite("MatchRegexFastlane.profiles")
struct MatchRegexFastlaneProfilesTests {
    private let sut: any MatchRegex = MatchRegexFactory.make(regexType: .fastlane)

    @Test
    func `given fastlane profiles pattern when compiled then valid regex`() throws {
        let pattern = sut.profiles(
            type: .appstore,
            appName: "MyApp",
            teamID: nil,
            formats: [.mobileProvision]
        )
        _ = try NSRegularExpression(pattern: pattern)
    }

    /// Fastlane match layout: `profiles/<Type>/<anything>-<AppName>-<anything>.<ext>`.
    /// The pattern is `<teamID>/profiles/<Type>/.*<AppName>[^/]*\.(provisionprofile|mobileprovision)$`
    /// — the `.*` before AppName is permissive enough to allow a nested folder, and
    /// `[^/]*` after AppName allows arbitrary filename suffixes.
    @Test(
        arguments: [
            ("/match/profiles/AppStore/MyApp.mobileprovision", true, "direct filename match"),
            (
                "/match/profiles/AppStore/AppStore_MyApp_fr.intech.bundle.provisionprofile",
                true,
                "prefix + suffix around AppName"
            ),
            ("/match/profiles/AppStore/MyApp-Distribution.provisionprofile", true, "suffix only"),
            ("/match/profiles/Development/MyApp.mobileprovision", false, "wrong type folder"),
            ("/match/profiles/AppStore/OtherApp.mobileprovision", false, "AppName missing from basename"),
            ("/match/profiles/AppStore/MyApp.cer", false, "wrong extension")
        ]
    )
    func `fastlane profiles pattern: positive and negative path matching (teamID: nil)`(
        path: String,
        expected: Bool,
        _ label: String
    ) {
        let pattern = sut.profiles(
            type: .appstore,
            appName: "MyApp",
            teamID: nil,
            formats: [.mobileProvision]
        )
        #expect(path.matches(regex: pattern) == expected, "\(label) — \(path)")
    }
}

// MARK: - MatchRegexFastlane — certs

@Suite("MatchRegexFastlane.certs")
struct MatchRegexFastlaneCertsTests {
    private let sut: any MatchRegex = MatchRegexFactory.make(regexType: .fastlane)

    @Test
    func `given fastlane certs pattern when compiled then valid regex`() throws {
        let pattern = sut.certs(
            type: .appstore,
            platforms: [.iOS],
            teamID: nil,
            formats: [.cer]
        )
        _ = try NSRegularExpression(pattern: pattern)
    }

    struct FastlaneCertCase: Sendable {
        let type: MatchCertType
        let platforms: Set<MatchPlatform>
        let path: String
        let expected: Bool
    }

    static let cases: [FastlaneCertCase] = [
        FastlaneCertCase(
            type: .development,
            platforms: [.iOS],
            path: "/match/certs/development/dev.cer",
            expected: true
        ),
        FastlaneCertCase(
            type: .appstore,
            platforms: [.iOS],
            path: "/match/certs/distribution/cert.cer",
            expected: true
        ),
        FastlaneCertCase(
            type: .appstore,
            platforms: [.iOS],
            path: "/match/certs/development/cert.cer",
            expected: false
        )
    ]

    @Test(
        arguments: cases
    )
    func `fastlane certs pattern: smoke matches for each cert type (teamID: nil)`(testCase: FastlaneCertCase) {
        let pattern = sut.certs(
            type: testCase.type,
            platforms: testCase.platforms,
            teamID: nil,
            formats: [.cer]
        )
        #expect(testCase.path.matches(regex: pattern) == testCase.expected)
    }
}

// MARK: - MatchRegexFastlane — teamID scoping

@Suite("MatchRegexFastlane teamID scoping")
struct MatchRegexFastlaneTeamIDTests {
    private let sut: any MatchRegex = MatchRegexFactory.make(regexType: .fastlane)

    @Test
    func `fastlane patterns with a teamID match only that team's keys`() {
        let teamACert = "TEAM_A/certs/distribution/cert.cer"
        let teamBCert = "TEAM_B/certs/distribution/cert.cer"
        let teamAProfile = "TEAM_A/profiles/AppStore/AppStore_MyApp.mobileprovision"
        let teamBProfile = "TEAM_B/profiles/AppStore/AppStore_MyApp.mobileprovision"

        let scopedCerts = sut.certs(type: .appstore, platforms: [.iOS], teamID: "TEAM_A", formats: [.cer])
        let unscopedCerts = sut.certs(type: .appstore, platforms: [.iOS], teamID: nil, formats: [.cer])
        let scopedProfiles = sut.profiles(
            type: .appstore,
            appName: "MyApp",
            teamID: "TEAM_A",
            formats: [.mobileProvision]
        )
        let unscopedProfiles = sut.profiles(
            type: .appstore,
            appName: "MyApp",
            teamID: nil,
            formats: [.mobileProvision]
        )

        #expect(teamACert.matches(regex: scopedCerts))
        #expect(!teamBCert.matches(regex: scopedCerts))
        #expect(teamACert.matches(regex: unscopedCerts))
        #expect(teamBCert.matches(regex: unscopedCerts))
        #expect(teamAProfile.matches(regex: scopedProfiles))
        #expect(!teamBProfile.matches(regex: scopedProfiles))
        #expect(teamAProfile.matches(regex: unscopedProfiles))
        #expect(teamBProfile.matches(regex: unscopedProfiles))
    }
}

// MARK: - teamID prefix

@Suite("MatchRegex teamID prefix")
struct MatchRegexTeamIDTests {
    // When `teamID` is `nil`, both implementations fall back to `.*` so the
    // pattern accepts any prefix (the historical, unscoped behavior). When
    // `teamID` is non-`nil` it is interpolated as a literal prefix, restricting
    // matches to paths under `<teamID>/...`.
    //
    // These tests pin both branches across both flavors. The negative cases
    // guard against a future "always pass teamID" refactor that would also
    // accidentally accept paths under a different team ID.

    @Test(
        arguments: [
            MatchRegexFactory.MatchRegexType.default,
            .fastlane
        ]
    )
    func `teamID nil: profile pattern accepts any prefix`(flavor: MatchRegexFactory.MatchRegexType) {
        let sut = MatchRegexFactory.make(regexType: flavor)
        let pattern = sut.profiles(
            type: .appstore,
            appName: "MyApp",
            teamID: nil,
            formats: [.mobileProvision]
        )
        let path = flavor == .fastlane
            ? "TEAM999/profiles/AppStore/MyApp.mobileprovision"
            : "TEAM999/AppStore/MyApp/abc.mobileprovision"
        #expect(path.matches(regex: pattern))
    }

    @Test(
        arguments: [
            MatchRegexFactory.MatchRegexType.default,
            .fastlane
        ]
    )
    func `teamID nil: cert pattern accepts any prefix`(flavor: MatchRegexFactory.MatchRegexType) {
        let sut = MatchRegexFactory.make(regexType: flavor)
        let pattern = sut.certs(
            type: .appstore,
            platforms: [.iOS],
            teamID: nil,
            formats: [.cer]
        )
        #expect("TEAM999/certs/distribution/cert.cer".matches(regex: pattern))
    }
}

// MARK: - MatchRegexFactory

@Suite("MatchRegexFactory")
struct MatchRegexFactoryTests {
    @Test
    func `given no argument when make then returns default flavour`() {
        // The default layout requires the file to live directly under
        // <Type>/<AppName>/ (slash-bounded), whereas fastlane allows an arbitrary
        // nested prefix before the appName. Use that asymmetry to distinguish.
        let pattern = MatchRegexFactory.make().profiles(
            type: .appstore,
            appName: "MyApp",
            teamID: nil,
            formats: [.mobileProvision]
        )
        #expect(pattern.contains("/MyApp/"))
        #expect(!pattern.contains(".*MyApp"))
    }

    @Test
    func `given fastlane when make then returns fastlane flavour`() {
        let pattern = MatchRegexFactory.make(regexType: .fastlane)
            .profiles(
                type: .appstore,
                appName: "MyApp",
                teamID: nil,
                formats: [.mobileProvision]
            )
        #expect(pattern.contains(".*MyApp"))
        #expect(!pattern.contains("/MyApp/"))
    }

    @Test
    func `given each regex type when iterated then factory returns distinct profile patterns`() {
        // Sanity check: every case in `MatchRegexType` produces a profile pattern
        // distinct from the others. Guards against a future case being added
        // without a `switch` branch in `make(...)`.
        let patterns = Set(
            MatchRegexFactory.MatchRegexType.allCases.map {
                MatchRegexFactory.make(regexType: $0).profiles(
                    type: .appstore,
                    appName: "MyApp",
                    teamID: nil,
                    formats: [.mobileProvision]
                )
            }
        )
        #expect(patterns.count == MatchRegexFactory.MatchRegexType.allCases.count)
    }
}

// MARK: - Cross-flavor parity

@Suite("MatchRegex cross-flavor parity")
struct MatchRegexParityTests {
    /// The cert layout (`certs/<subfolder>/file.cer|p12`) is identical between
    /// default and fastlane match. The two `certs(type:platforms:teamID:formats:)`
    /// implementations are duplicated in source; this guard catches accidental divergence.
    @Test(
        arguments: MatchCertType.allCases
    )
    func `default and fastlane produce identical certs patterns`(type: MatchCertType) {
        let defaultPattern = MatchRegexFactory.make(regexType: .default).certs(
            type: type,
            platforms: [.iOS],
            teamID: nil,
            formats: [.cer]
        )
        let fastlanePattern = MatchRegexFactory.make(regexType: .fastlane).certs(
            type: type,
            platforms: [.iOS],
            teamID: nil,
            formats: [.cer]
        )
        #expect(defaultPattern == fastlanePattern, "diverged for type=\(type.rawValue)")
    }

    @Test(
        arguments: MatchCertType.allCases
    )
    func `default and fastlane produce identical certs patterns with a teamID set`(type: MatchCertType) {
        let defaultPattern = MatchRegexFactory.make(regexType: .default).certs(
            type: type,
            platforms: [.iOS],
            teamID: "TEAM123",
            formats: [.cer]
        )
        let fastlanePattern = MatchRegexFactory.make(regexType: .fastlane).certs(
            type: type,
            platforms: [.iOS],
            teamID: "TEAM123",
            formats: [.cer]
        )
        #expect(defaultPattern == fastlanePattern, "diverged for type=\(type.rawValue) with teamID set")
    }
}

// MARK: - Edge cases

@Suite("MatchRegex edge cases (regex metacharacters in app name)")
struct MatchRegexEdgeCaseTests {
    // Documents the current "no escaping" behavior: regex metacharacters in
    // `appName` are interpolated raw into the pattern (`teamID` is escaped). Callers
    // are responsible for sanitizing names. These tests pin the behavior so a
    // future escape fix is intentional (it will break these assertions and we'll
    // know to update them) instead of accidental.

    @Test
    func `dots in app name are treated as regex any-char and over-match`() {
        // `appName = "App.Name"` is interpolated as `/App.Name/`. The `.` is a
        // regex any-char — so a path with `/AppXName/` between the type and the
        // profile file would (incorrectly) match too.
        let pattern = MatchRegexFactory.make(regexType: .default)
            .profiles(
                type: .appstore,
                appName: "App.Name",
                teamID: nil,
                formats: [.mobileProvision]
            )
        let trueMatch = "/match/AppStore/App.Name/abc.mobileprovision"
        let bogusMatch = "/match/AppStore/AppXName/abc.mobileprovision"
        #expect(trueMatch.matches(regex: pattern))
        #expect(bogusMatch.matches(regex: pattern), "dot is currently NOT escaped — bogus path matches")
    }

    @Test
    func `parentheses in app name form a regex capture group and do not match the literal path`() {
        // `appName = "App(Group)"` interpolates `App(Group)` into the pattern.
        // In regex syntax `(Group)` is a capturing group that matches "Group" (no parens),
        // so the pattern looks for `AppGroup/` in the S3 key, NOT `App(Group)/`.
        // A path with literal parens in the folder name therefore does not match.
        let pattern = MatchRegexFactory.make(regexType: .default)
            .profiles(
                type: .appstore,
                appName: "App(Group)",
                teamID: nil,
                formats: [.mobileProvision]
            )
        let path = "/match/AppStore/App(Group)/abc.mobileprovision"
        #expect(!path.matches(regex: pattern))
    }

    @Test
    func `unbalanced regex metacharacters in app name produce an invalid pattern`() {
        // `appName = "App["` interpolates an unterminated character class into
        // the pattern. NSRegularExpression should refuse to compile it.
        let pattern = MatchRegexFactory.make(regexType: .default)
            .profiles(
                type: .appstore,
                appName: "App[",
                teamID: nil,
                formats: [.mobileProvision]
            )
        #expect(throws: (any Error).self) {
            _ = try NSRegularExpression(pattern: pattern)
        }
    }

    @Test
    func `dots in teamID are matched literally`() {
        let pattern = MatchRegexFactory.make(regexType: .default)
            .profiles(
                type: .appstore,
                appName: "MyApp",
                teamID: "T.A.M",
                formats: [.mobileProvision]
            )
        let trueMatch = "T.A.M/AppStore/MyApp/abc.mobileprovision"
        let bogusMatch = "TXAXM/AppStore/MyApp/abc.mobileprovision"
        #expect(trueMatch.matches(regex: pattern))
        #expect(!bogusMatch.matches(regex: pattern))
    }
}

// MARK: - Test helpers

extension String {
    fileprivate func matches(regex: String) -> Bool {
        range(of: regex, options: .regularExpression) != nil
    }
}
