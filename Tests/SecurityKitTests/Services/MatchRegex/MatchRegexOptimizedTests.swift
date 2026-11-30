import Foundation
import Testing
@testable import SecurityKit

// MARK: - MatchRegexOptimized — profiles

/// Tests for `MatchRegexOptimized.profiles`. The optimized flavor is strictly
/// `formats`-scoped — only files whose extension matches one of the requested
/// `ProvisioningProfileFormat`s are accepted, unlike the default/fastlane flavors
/// which accept either `.mobileprovision` or `.provisionprofile` regardless.
@Suite("MatchRegexOptimized.profiles")
struct MatchRegexOptimizedProfilesTests {
    private let sut: any MatchRegex = MatchRegexFactory.make(regexType: .optimized)

    @Test
    func `given each format when profiles then returns compileable pattern`() throws {
        for format in ProvisioningProfileFormat.allCases {
            let pattern = sut.profiles(
                type: .appstore,
                appName: "MyApp",
                teamID: nil,
                formats: [format]
            )
            _ = try NSRegularExpression(pattern: pattern)
        }
    }

    struct OptimizedProfileCase: Sendable {
        let format: ProvisioningProfileFormat
        let path: String
        let expected: Bool
    }

    static let happyPathCases: [OptimizedProfileCase] = [
        OptimizedProfileCase(
            format: .mobileProvision,
            path: "/match/AppStore/MyApp/abc.mobileprovision",
            expected: true
        ),
        OptimizedProfileCase(
            format: .provisionProfile,
            path: "/match/AppStore/MyApp/abc.provisionprofile",
            expected: true
        )
    ]

    @Test(
        arguments: happyPathCases
    )
    func `optimized profiles pattern: matches direct child under <Type>/<AppName>/ for matching format`(
        testCase: OptimizedProfileCase
    ) {
        let pattern = sut.profiles(
            type: .appstore,
            appName: "MyApp",
            teamID: nil,
            formats: [testCase.format]
        )
        #expect(
            testCase.path.matches(regex: pattern) == testCase.expected,
            "format=\(testCase.format.rawValue) path=\(testCase.path)"
        )
    }

    /// Asking for mobileProvision must not match .provisionprofile, and vice versa.
    /// This is the defining behavior of `MatchRegexOptimized` versus the other flavors.
    static let mismatchCases: [OptimizedProfileCase] = [
        OptimizedProfileCase(
            format: .mobileProvision,
            path: "/match/AppStore/MyApp/abc.provisionprofile",
            expected: false
        ),
        OptimizedProfileCase(
            format: .provisionProfile,
            path: "/match/AppStore/MyApp/abc.mobileprovision",
            expected: false
        ),
        OptimizedProfileCase(
            format: .mobileProvision,
            path: "/match/AppStore/MyApp/abc.cer",
            expected: false
        ),
        OptimizedProfileCase(
            format: .mobileProvision,
            path: "/match/AppStore/MyApp/abc.txt",
            expected: false
        )
    ]

    @Test(
        arguments: mismatchCases
    )
    func `optimized profiles pattern: rejects mismatched extension`(testCase: OptimizedProfileCase) {
        let pattern = sut.profiles(
            type: .appstore,
            appName: "MyApp",
            teamID: nil,
            formats: [testCase.format]
        )
        #expect(
            testCase.path.matches(regex: pattern) == testCase.expected,
            "format=\(testCase.format.rawValue) path=\(testCase.path)"
        )
    }

    @Test(
        arguments: [
            ("/match/Development/MyApp/abc.mobileprovision", false, "wrong type folder"),
            ("/match/AppStore/OtherApp/abc.mobileprovision", false, "wrong app name"),
            (
                "/match/AppStore/MyApp/sub/abc.mobileprovision",
                false,
                "nested folder past appName — pattern requires direct child"
            )
        ]
    )
    func `optimized profiles pattern: rejects wrong type, wrong app, and nested children`(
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

    @Test(
        arguments: MatchCertType.allCases
    )
    func `optimized profiles pattern: cert type appears verbatim in the layout`(type: MatchCertType) {
        let pattern = sut.profiles(
            type: type,
            appName: "MyApp",
            teamID: nil,
            formats: [.mobileProvision]
        )
        let path = "/match/\(type.rawValue)/MyApp/abc.mobileprovision"
        #expect(path.matches(regex: pattern))
    }

    @Test
    func `optimized profiles pattern: teamID scopes the pattern to that team`() {
        let withoutTeam = sut.profiles(
            type: .appstore,
            appName: "MyApp",
            teamID: nil,
            formats: [.mobileProvision]
        )
        let withTeam = sut.profiles(
            type: .appstore,
            appName: "MyApp",
            teamID: "TEAM123",
            formats: [.mobileProvision]
        )
        #expect(withoutTeam != withTeam)
        #expect(!"OTHER_TEAM/AppStore/MyApp/abc.mobileprovision".matches(regex: withTeam))
    }

    @Test
    func `optimized profiles pattern: each ProvisioningProfileFormat produces a distinct pattern`() {
        let patternMobile = sut.profiles(
            type: .appstore,
            appName: "MyApp",
            teamID: nil,
            formats: [.mobileProvision]
        )
        let patternProvision = sut.profiles(
            type: .appstore,
            appName: "MyApp",
            teamID: nil,
            formats: [.provisionProfile]
        )
        #expect(patternMobile != patternProvision, "format must change the emitted pattern")
    }
}

// MARK: - MatchRegexOptimized — certs

/// Tests for `MatchRegexOptimized.certs`. The bucket layout under verification is
/// `<prefix>/certs/<Type>/<cert-kind>.<ext>` — e.g.
/// `FBZ344S5M3/certs/AppStore/distribution.cer`. The optimized flavor narrows the
/// `<Type>` folder to `MatchCertType.certificateFolder` and the extension group to
/// exactly the requested `CertificateFormat`s.
@Suite("MatchRegexOptimized.certs")
struct MatchRegexOptimizedCertsTests {
    private let sut: any MatchRegex = MatchRegexFactory.make(regexType: .optimized)

    @Test
    func `optimized certs pattern: ends with a properly closed extension group + $ anchor`() {
        let pattern = sut.certs(
            type: .development,
            platforms: [.iOS],
            teamID: nil,
            formats: [.cer]
        )
        #expect(pattern.hasSuffix("\\.(cer)$"), "pattern was: \(pattern)")
    }

    struct OptimizedCertsCase: Sendable {
        let type: MatchCertType
        let format: CertificateFormat
    }

    static let compileCases: [OptimizedCertsCase] = [
        OptimizedCertsCase(type: .development, format: .cer),
        OptimizedCertsCase(type: .development, format: .p12),
        OptimizedCertsCase(type: .appstore, format: .cer),
        OptimizedCertsCase(type: .appstore, format: .p12),
        OptimizedCertsCase(type: .notary, format: .cer),
        OptimizedCertsCase(type: .notary, format: .p12)
    ]

    @Test(
        arguments: compileCases
    )
    func `optimized certs pattern: NSRegularExpression compiles the emitted output`(
        testCase: OptimizedCertsCase
    ) throws {
        let pattern = sut.certs(
            type: testCase.type,
            platforms: [.iOS],
            teamID: nil,
            formats: [testCase.format]
        )
        _ = try NSRegularExpression(pattern: pattern)
    }

    struct OptimizedCertsMatchCase: Sendable {
        let type: MatchCertType
        let platforms: Set<MatchPlatform>
        let format: CertificateFormat
        let path: String
        let expected: Bool
    }

    /// Real bucket keys we know exist after the recent S3 reorganisation (see
    /// `Scripts/check_match_s3_fetch.sh`): `<team>/certs/<Type>/<cert-kind>.<ext>`.
    static let matchCases: [OptimizedCertsMatchCase] = [
        OptimizedCertsMatchCase(
            type: .appstore,
            platforms: [.iOS],
            format: .cer,
            path: "FBZ344S5M3/certs/AppStore/distribution.cer",
            expected: true
        ),
        OptimizedCertsMatchCase(
            type: .appstore,
            platforms: [.iOS],
            format: .p12,
            path: "FBZ344S5M3/certs/AppStore/distribution.p12",
            expected: true
        ),
        OptimizedCertsMatchCase(
            type: .development,
            platforms: [.iOS],
            format: .cer,
            path: "FBZ344S5M3/certs/Development/development.cer",
            expected: true
        ),
        OptimizedCertsMatchCase(
            type: .notary,
            platforms: [.macOS],
            format: .cer,
            path: "FBZ344S5M3/certs/Notary/developer_id_application.cer",
            expected: true
        ),
        // Wrong type folder for the requested cert kind — must not match.
        OptimizedCertsMatchCase(
            type: .development,
            platforms: [.iOS],
            format: .cer,
            path: "FBZ344S5M3/certs/AppStore/distribution.cer",
            expected: false
        ),
        // Wrong extension — must not match (the optimized variant narrows to the requested format).
        OptimizedCertsMatchCase(
            type: .appstore,
            platforms: [.iOS],
            format: .cer,
            path: "FBZ344S5M3/certs/AppStore/distribution.p12",
            expected: false
        )
    ]

    @Test(
        arguments: matchCases
    )
    func `optimized certs pattern: matches the new <team>/certs/<Type>/<kind>.<ext> layout`(
        testCase: OptimizedCertsMatchCase
    ) {
        let pattern = sut.certs(
            type: testCase.type,
            platforms: testCase.platforms,
            teamID: nil,
            formats: [testCase.format]
        )
        #expect(
            testCase.path.matches(regex: pattern) == testCase.expected,
            "type=\(testCase.type.rawValue) path=\(testCase.path)"
        )
    }
}

// MARK: - MatchRegexOptimized — teamID scoping

@Suite("MatchRegexOptimized teamID scoping")
struct MatchRegexOptimizedTeamIDTests {
    private let sut: any MatchRegex = MatchRegexFactory.make(regexType: .optimized)

    @Test
    func `optimized patterns with a teamID match only that team's keys`() {
        let teamACert = "TEAM_A/certs/AppStore/distribution.cer"
        let teamBCert = "TEAM_B/certs/AppStore/distribution.cer"
        let teamAProfile = "TEAM_A/AppStore/MyApp/abc.mobileprovision"
        let teamBProfile = "TEAM_B/AppStore/MyApp/abc.mobileprovision"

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

// MARK: - MatchRegexOptimized via factory

@Suite("MatchRegexOptimized via factory")
struct MatchRegexOptimizedFactoryTests {
    @Test
    func `given optimized when make then returns optimized flavor`() {
        // Differentiator: only the optimized flavor emits a profile pattern whose
        // file-extension group narrows to the requested formats. Default + fastlane allow
        // `(mobileprovision|provisionprofile)` regardless of the `formats` argument.
        let pattern = MatchRegexFactory.make(regexType: .optimized)
            .profiles(
                type: .appstore,
                appName: "MyApp",
                teamID: nil,
                formats: [.mobileProvision]
            )
        #expect(pattern.contains("(mobileprovision)"))
        #expect(!pattern.contains("(mobileprovision|provisionprofile)"))
        #expect(!pattern.contains("(provisionprofile|mobileprovision)"))
    }
}

// MARK: - Test helpers

extension String {
    fileprivate func matches(regex: String) -> Bool {
        range(of: regex, options: .regularExpression) != nil
    }
}
