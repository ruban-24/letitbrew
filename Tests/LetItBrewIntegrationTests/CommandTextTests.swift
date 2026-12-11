import Darwin
import Foundation
import Testing

@Suite struct CommandTextTests {
    @Test func helpTextSaysSnoozyAndNamesNoInternalVariables() throws {
        let output = try run(["help"], environment: [:])
        #expect(output.contains("snoozy install"))
        #expect(!output.contains("LETITBREW"))
    }

    @Test func aBadTestHomeErrorNamesNoInternalVariable() throws {
        let output = try run(["install", "claude"], environment: ["LETITBREW_TEST_HOME": "relative"])
        #expect(output.contains("absolute path"))
        #expect(!output.contains("LETITBREW"))
    }

    private func run(_ arguments: [String], environment extra: [String: String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: try binary())
        process.arguments = arguments
        process.environment = ProcessInfo.processInfo.environment.merging(extra) { $1 }
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }

    private func binary() throws -> String {
        var info = Dl_info()
        guard dladdr(unsafeBitCast(imageAnchor, to: UnsafeRawPointer.self), &info) != 0,
              let image = info.dli_fname
        else { throw CommandTextError() }
        var bundle = URL(fileURLWithPath: String(cString: image))
        while bundle.pathExtension != "xctest", bundle.pathComponents.count > 1 {
            bundle.deleteLastPathComponent()
        }
        return bundle.deletingLastPathComponent().appendingPathComponent("snoozy").path
    }
}

private struct CommandTextError: Error {}

private let imageAnchor: @convention(c) () -> Void = {}
