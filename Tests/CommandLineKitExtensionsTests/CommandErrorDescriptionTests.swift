import CommandLineKit
import CommandLineKitExtensions
import Foundation
import Testing

struct CommandErrorDescriptionTests {
    @Test
    func `given non zero exit with stderr when interpolated then contains status and stderr`() {
        let error: any Error = CommandError.nonZeroExit(
            CommandResult(exitCode: 1, stderr: Data("bad decrypt\n".utf8))
        )

        #expect("\(error)" == "Command exited with status 1: bad decrypt")
    }

    @Test
    func `given non zero exit without stderr when interpolated then contains status only`() {
        let error: any Error = CommandError.nonZeroExit(CommandResult(exitCode: 3))

        #expect("\(error)" == "Command exited with status 3")
    }

    @Test
    func `given executable not found when interpolated then names executable`() {
        let error: any Error = CommandError.executableNotFound("openssl")

        #expect("\(error)" == "Executable 'openssl' not found.")
    }
}
