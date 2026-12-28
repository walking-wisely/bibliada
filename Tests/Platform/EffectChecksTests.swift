import Foundation
import Testing

/// Runs the repository's own effect and manifest checks, so `xcodebuild test` fails when a rule
/// is broken or a planted fault goes unflagged.
struct EffectChecksTests {
    /// The repository root, found from this file's path.
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Runs `script` from the repository root, with Homebrew on the path; its exit status and output.
    private static func run(_ script: String) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [Self.root.appendingPathComponent(script).path]
        process.currentDirectoryURL = Self.root
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (environment["PATH"] ?? "/usr/bin:/bin")
        process.environment = environment
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: output, as: UTF8.self))
    }

    @Test func everyWrapperMemberHasAManifestRowAndEveryTargetIsAGraphNode() throws {
        let result = try Self.run("scripts/check-manifest.sh")
        #expect(result.status == 0, Comment(rawValue: result.output))
    }

    @Test func everyBanRuleFlagsItsPlantedFaultAndSparesTheWrapperFiles() throws {
        let result = try Self.run("scripts/check-effects.sh")
        #expect(result.status == 0, Comment(rawValue: result.output))
    }

    @Test func theSeamChecksPassAsAWhole() throws {
        let result = try Self.run("scripts/check-seams.sh")
        #expect(result.status == 0, Comment(rawValue: result.output))
    }
}
