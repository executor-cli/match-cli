import CommandLineKit
import Testing
@testable import SecurityKit

@Suite("CommandRunner.Command.redactedCommandLine")
struct CommandRunnerRedactionTests {
    @Test
    func `given keychain password after dash p when redacted then password is masked`() {
        let command = CommandRunner.Command(
            "/usr/bin/security",
            arguments: ["unlock-keychain", "-p", "s3cr$t pw", "/tmp/Build.keychain-db"]
        )

        #expect(command
            .redactedCommandLine == "/usr/bin/security unlock-keychain -p *** /tmp/Build.keychain-db")
    }

    @Test
    func `given p 12 password after dash P when redacted then password is masked`() {
        let command = CommandRunner.Command(
            "/usr/bin/security",
            arguments: ["import", "/tmp/cert.p12", "-k", "/tmp/Build.keychain-db", "-P", "p12pw", "-A"]
        )

        #expect(
            command.redactedCommandLine
                == "/usr/bin/security import /tmp/cert.p12 -k /tmp/Build.keychain-db -P *** -A"
        )
    }

    @Test
    func `given generic password after dash w when redacted then password is masked`() {
        let command = CommandRunner.Command(
            "/usr/bin/security",
            arguments: ["add-generic-password", "-a", "ci", "-s", "test", "-w", "supersecret"]
        )

        #expect(command.redactedCommandLine == "/usr/bin/security add-generic-password -a ci -s test -w ***")
    }

    @Test
    func `given set key partition list when redacted then dash k password is masked`() {
        let command = CommandRunner.Command(
            "/usr/bin/security",
            arguments: [
                "set-key-partition-list",
                "-S",
                "apple:",
                "-s",
                "-k",
                "secret",
                "/tmp/Build.keychain-db"
            ]
        )

        #expect(
            command.redactedCommandLine
                == "/usr/bin/security set-key-partition-list -S apple: -s -k *** /tmp/Build.keychain-db"
        )
    }

    @Test
    func `given openssl pass argument when redacted then password is masked`() {
        let command = CommandRunner.Command(
            "/usr/bin/openssl",
            arguments: ["enc", "-aes-256-cbc", "-pass", "pass:rotate-me", "-in", "/tmp/a"]
        )

        #expect(command.redactedCommandLine == "/usr/bin/openssl enc -aes-256-cbc -pass pass:*** -in /tmp/a")
    }

    @Test
    func `given command without secrets when redacted then it is unchanged`() {
        let command = CommandRunner.Command(
            "/usr/bin/security",
            arguments: ["find-identity", "-p", "basic", "/tmp/Build.keychain-db"]
        )

        #expect(command
            .redactedCommandLine == "/usr/bin/security find-identity -p basic /tmp/Build.keychain-db")
    }
}
