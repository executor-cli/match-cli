import Foundation
import Testing
@testable import SecurityKit

// FBZ344S5M3/certs/development/development.cer
// FBZ344S5M3/certs/development/development.p12
// FBZ344S5M3/certs/distribution/distribution.cer
// FBZ344S5M3/certs/distribution/distribution.p12
// FBZ344S5M3/certs/mac_installer_distribution/developerID_application.cer
// FBZ344S5M3/certs/mac_installer_distribution/developerID_application.p12
// FBZ344S5M3/certs/mac_installer_distribution/developerID_installer.cer
// FBZ344S5M3/certs/mac_installer_distribution/developerID_installer.p12
// FBZ344S5M3/certs/mac_installer_distribution/mac_installer.p12
// FBZ344S5M3/profiles/AppStore/copytomarkdown/AppStore_frintechconsultingcopytomarkdown.provisionprofile
// FBZ344S5M3/profiles/AppStore/copytomarkdown/AppStore_frintechconsultingcopytomarkdownsfext.provisionprofile
// FBZ344S5M3/profiles/AppStore/jeunetracker/match_AppStore_frintechconsultingjeunetracker.mobileprovision
// FBZ344S5M3/profiles/AppStore/markpages/match_AppStore_frintechconsultingmarkpages_macos.provisionprofile
// FBZ344S5M3/profiles/AppStore/markpages/match_AppStore_frintechconsultingmarkpages.mobileprovision
// FBZ344S5M3/profiles/AppStore/markpages/match_AppStore_frintechconsultingmarkpagesmarkpagessafariextension_macos.provisionprofile
// FBZ344S5M3/profiles/AppStore/markpages/match_AppStore_frintechconsultingmarkpagesmarkpagessafariextension.mobileprovision
// FBZ344S5M3/profiles/AppStore/markpages/match_AppStore_frintechconsultingmarkpagesmarkpagesshared_macos.provisionprofile
// FBZ344S5M3/profiles/AppStore/markpages/match_AppStore_frintechconsultingmarkpagesmarkpagesshared.mobileprovision
// FBZ344S5M3/profiles/AppStore/pass-application/DevID_comintechconsultingPassApplication.provisionprofile
// FBZ344S5M3/profiles/AppStore/pass-application/DevID_comintechconsultingPassApplicationsfext.provisionprofile
// FBZ344S5M3/profiles/AppStore/qrcodeeditor/AppStore_frintechconsultingqrcodeeditor_macos.provisionprofile
// FBZ344S5M3/profiles/AppStore/qrcodeeditor/AppStore_frintechconsultingqrcodeeditor.mobileprovision
// FBZ344S5M3/profiles/Development/jeunetracker/match_Development_frintechconsultingjeunetracker.mobileprovision
// FBZ344S5M3/profiles/Development/markpages/match_Dev_frintechconsultingmarkpagesmark_sf.mobileprovision
// FBZ344S5M3/profiles/Development/markpages/match_Dev_frintechconsultingmarkpagesmark_sfm.provisionprofile
// FBZ344S5M3/profiles/Development/markpages/match_Dev_frintechconsultingmarkpagesmark_shr.mobileprovision
// FBZ344S5M3/profiles/Development/markpages/match_Dev_frintechconsultingmarkpagesmark_shrm.provisionprofile
// FBZ344S5M3/profiles/Development/markpages/match_Development_frintechconsultingmarkpages_m.provisionprofile
// FBZ344S5M3/profiles/Development/markpages/match_Development_frintechconsultingmarkpages.mobileprovision
//

// MARK: - MatchRegexDefault — profiles

@Suite("MatchRegexDefault.profiles")
struct MatchRegexDefaultProfilesTests {
    private let sut: any MatchRegex = MatchRegexFactory.make(regexType: .default)

    @Test
    func `given appstore when profiles then returns compileable pattern`() throws {
        let pattern = sut.profiles(
            type: .appstore,
            appName: "MyApp",
            teamID: nil,
            formats: [.mobileProvision]
        )
        _ = try NSRegularExpression(pattern: pattern)
    }

    @Test(
        arguments: [
            // (path, expected, label)
            (
                "FBZ344S5M3/profiles/AppStore/markpages/match_AppStore_frintechconsultingmarkpages_macos.provisionprofile",
                true
            ),
            (
                "FBZ344S5M3/profiles/AppStore/markpages/match_AppStore_frintechconsultingmarkpages.mobileprovision",
                true
            ),
            (
                "FBZ344S5M3/profiles/AppStore/markpages/match_AppStore_frintechconsultingmarkpagesmarkpagessafariextension_macos.provisionprofile",
                true
            ),
            (
                "FBZ344S5M3/profiles/AppStore/markpages/match_AppStore_frintechconsultingmarkpagesmarkpagessafariextension.mobileprovision",
                true
            ),
            (
                "FBZ344S5M3/profiles/AppStore/markpages/match_AppStore_frintechconsultingmarkpagesmarkpagesshared_macos.provisionprofile",
                true
            ),
            (
                "FBZ344S5M3/profiles/AppStore/markpages/match_AppStore_frintechconsultingmarkpagesmarkpagesshared.mobileprovision",
                true
            )
        ]
    )
    func `default profiles pattern: positive and negative path matching (teamID: nil)`(
        path: String,
        expected: Bool
    ) {
        let pattern = sut.profiles(
            type: .appstore,
            appName: "markpages",
            teamID: nil,
            formats: [.mobileProvision]
        )
        #expect(path.matches(regex: pattern) == expected, "\(path)")
    }

    @Test(
        arguments: [
            // (path, expected, label)
            ("TEAM123/AppStore/MyApp/abc.mobileprovision", true, "mobileprovision under <Type>/<AppName>/"),
            (
                "/Users/x/match/AppStore/MyApp/abc.mobileprovision",
                true,
                "absolute path with leading segments"
            ),
            (
                "/match/AppStore/MyApp/macos-profile.provisionprofile",
                true,
                "provisionprofile under <Type>/<AppName>/"
            ),
            ("/match/AppStore/MyApp/.dotfile.mobileprovision", true, "dotfile basename"),
            ("/match/AppStore/OtherApp/abc.mobileprovision", false, "wrong app name"),
            (
                "/match/AppStore/MyApp/sub/profile.mobileprovision",
                false,
                "nested folder past appName (pattern requires direct child)"
            ),
            ("/match/AppStore/MyApp/abc.cer", false, "wrong extension (.cer)"),
            ("/match/AppStore/MyApp/abc.txt", false, "unknown extension"),
            ("/match/Development/MyApp/abc.mobileprovision", false, "wrong type folder")
        ]
    )
    func `profiles matching`(path: String, expected: Bool, _ label: String) {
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
    func `default profiles pattern: cert type appears verbatim in the layout`(type: MatchCertType) {
        let pattern = sut.profiles(
            type: type,
            appName: "MyApp",
            teamID: nil,
            formats: [.mobileProvision]
        )
        let path = "/match/\(type.rawValue)/MyApp/abc.mobileprovision"
        #expect(path.matches(regex: pattern))
    }
}

// MARK: - MatchRegexDefault — certs

struct DefaultCertCase: Sendable {
    let type: MatchCertType
    let platforms: Set<MatchPlatform>
    let path: String
    let expected: Bool
}

@Suite("MatchRegexDefault.certs")
struct MatchRegexDefaultCertsTests {
    private let sut: any MatchRegex = MatchRegexFactory.make(regexType: .default)

    @Test
    func `given certs pattern when compiled then valid regex`() throws {
        let pattern = sut.certs(
            type: .development,
            platforms: [.iOS],
            teamID: nil,
            formats: [.cer]
        )
        _ = try NSRegularExpression(pattern: pattern)
    }

    static let realCases: [DefaultCertCase] = [
        DefaultCertCase(
            type: .development,
            platforms: [.iOS],
            path: "FBZ344S5M3/certs/development/development.cer",
            expected: true
        ),
        DefaultCertCase(
            type: .development,
            platforms: [.iOS],
            path: "FBZ344S5M3/certs/development/development.p12",
            expected: true
        ),
        DefaultCertCase(
            type: .appstore,
            platforms: [.iOS],
            path: "FBZ344S5M3/certs/distribution/distribution.cer",
            expected: true
        ),
        DefaultCertCase(
            type: .appstore,
            platforms: [.iOS],
            path: "FBZ344S5M3/certs/distribution/distribution.p12",
            expected: true
        ),
        DefaultCertCase(
            type: .appstore,
            platforms: [.macOS],
            path: "FBZ344S5M3/certs/mac_installer_distribution/developerID_application.cer",
            expected: true
        ),
        DefaultCertCase(
            type: .appstore,
            platforms: [.macOS],
            path: "FBZ344S5M3/certs/mac_installer_distribution/developerID_application.p12",
            expected: true
        ),
        DefaultCertCase(
            type: .appstore,
            platforms: [.macOS],
            path: "FBZ344S5M3/certs/mac_installer_distribution/developerID_installer.cer",
            expected: true
        ),
        DefaultCertCase(
            type: .appstore,
            platforms: [.macOS],
            path: "FBZ344S5M3/certs/mac_installer_distribution/developerID_installer.p12",
            expected: true
        ),
        DefaultCertCase(
            type: .appstore,
            platforms: [.macOS],
            path: "FBZ344S5M3/certs/mac_installer_distribution/mac_installer.p12",
            expected: true
        )
    ]

    /// `MatchCertType.development` restricts the cert-type subfolder to development cert kinds,
    /// while `.appstore` allows distribution kinds (extended with `mac_*_distribution` when a Mac
    /// platform is requested).
    @Test(
        arguments: realCases
    )
    func `default certs pattern: matrix of cert type × candidate path (teamID: nil)`(
        testCase: DefaultCertCase
    ) {
        let pattern = sut.certs(
            type: testCase.type,
            platforms: testCase.platforms,
            teamID: nil,
            formats: [.cer]
        )
        #expect(
            testCase.path.matches(regex: pattern) == testCase.expected,
            "type=\(testCase.type.rawValue) path=\(testCase.path)"
        )
    }

    static let matrixCases: [DefaultCertCase] = [
        // .development on iOS — only the development cert kinds are allowed.
        DefaultCertCase(
            type: .development,
            platforms: [.iOS],
            path: "/match/certs/development/abc.cer",
            expected: true
        ),
        DefaultCertCase(
            type: .development,
            platforms: [.iOS],
            path: "/match/certs/development/abc.p12",
            expected: true
        ),
        DefaultCertCase(
            type: .development,
            platforms: [.iOS],
            path: "/match/certs/distribution/abc.cer",
            expected: false
        ),
        DefaultCertCase(
            type: .development,
            platforms: [.iOS],
            path: "/match/certs/mac_installer_distribution/abc.p12",
            expected: false
        ),

        // .appstore on macOS — distribution + mac_installer_distribution kinds.
        DefaultCertCase(
            type: .appstore,
            platforms: [.macOS],
            path: "/match/certs/distribution/cert.cer",
            expected: true
        ),
        DefaultCertCase(
            type: .appstore,
            platforms: [.macOS],
            path: "/match/certs/mac_installer_distribution/inst.p12",
            expected: true
        ),
        DefaultCertCase(
            type: .appstore,
            platforms: [.macOS],
            path: "/match/certs/development/abc.cer",
            expected: false
        ),

        // .appstore on iOS — distribution allowed, mac-only kinds rejected.
        DefaultCertCase(
            type: .appstore,
            platforms: [.iOS],
            path: "/match/certs/distribution/abc.cer",
            expected: true
        ),
        DefaultCertCase(
            type: .appstore,
            platforms: [.iOS],
            path: "/match/certs/development/abc.cer",
            expected: false
        ),

        // Unknown extension — never matches.
        DefaultCertCase(
            type: .appstore,
            platforms: [.iOS],
            path: "/match/certs/distribution/abc.txt",
            expected: false
        ),

        // Outside the certs/ root — never matches.
        DefaultCertCase(
            type: .appstore,
            platforms: [.iOS],
            path: "/match/profiles/distribution/abc.cer",
            expected: false
        )
    ]

    @Test(
        arguments: matrixCases
    )
    func `certs matching`(testCase: DefaultCertCase) {
        let pattern = sut.certs(
            type: testCase.type,
            platforms: testCase.platforms,
            teamID: nil,
            formats: [.cer]
        )
        #expect(
            testCase.path.matches(regex: pattern) == testCase.expected,
            "type=\(testCase.type.rawValue) path=\(testCase.path)"
        )
    }
}

// MARK: - MatchRegexDefault — teamID scoping

@Suite("MatchRegexDefault teamID scoping")
struct MatchRegexDefaultTeamIDTests {
    private let sut: any MatchRegex = MatchRegexFactory.make(regexType: .default)

    @Test
    func `default patterns with a teamID match only that team's keys`() {
        let teamACerts = [
            "TEAM_A/certs/distribution/distribution.cer",
            "some/prefix/TEAM_A/certs/distribution/distribution.p12"
        ]
        let otherCerts = [
            "TEAM_B/certs/distribution/distribution.cer",
            "TEAM_AB/certs/distribution/distribution.cer",
            "XTEAM_A/certs/distribution/distribution.cer"
        ]
        let teamAProfiles = [
            "TEAM_A/profiles/AppStore/MyApp/abc.mobileprovision",
            "some/prefix/TEAM_A/profiles/AppStore/MyApp/abc.provisionprofile"
        ]
        let otherProfiles = [
            "TEAM_B/profiles/AppStore/MyApp/abc.mobileprovision",
            "TEAM_AB/profiles/AppStore/MyApp/abc.mobileprovision",
            "XTEAM_A/profiles/AppStore/MyApp/abc.mobileprovision"
        ]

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

        for key in teamACerts {
            #expect(key.matches(regex: scopedCerts), "\(key)")
            #expect(key.matches(regex: unscopedCerts), "\(key)")
        }
        for key in otherCerts {
            #expect(!key.matches(regex: scopedCerts), "\(key)")
            #expect(key.matches(regex: unscopedCerts), "\(key)")
        }
        for key in teamAProfiles {
            #expect(key.matches(regex: scopedProfiles), "\(key)")
            #expect(key.matches(regex: unscopedProfiles), "\(key)")
        }
        for key in otherProfiles {
            #expect(!key.matches(regex: scopedProfiles), "\(key)")
            #expect(key.matches(regex: unscopedProfiles), "\(key)")
        }
    }
}

// MARK: - Test helpers

extension String {
    /// Returns `true` when the receiver contains a substring matching `regex`
    /// (Foundation's `range(of:options:.regularExpression)` — unanchored). The
    /// patterns under test end with `$` and start with either a `.*` (when
    /// `teamID` is nil) or a literal team prefix, so anchoring is handled by
    /// the patterns themselves where it matters.
    fileprivate func matches(regex: String) -> Bool {
        range(of: regex, options: .regularExpression) != nil
    }
}
