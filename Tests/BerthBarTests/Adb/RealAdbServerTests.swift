import BerthCore
import Foundation
import Testing

@testable import BerthBar

@MainActor
@Suite
struct RealAdbServerTests {
    nonisolated private static let port: String? = ProcessInfo.processInfo.environment["ANDROID_ADB_SERVER_PORT"].flatMap { $0 == "5037" ? nil : $0 }

    nonisolated private static func listenerPid(port: String) async throws -> String? {
        let result: ShellResult = try await Shell.run("/usr/sbin/lsof", ["-nP", "-t", "-iTCP:\(port)", "-sTCP:LISTEN"])
        return result.trimmedOutput.split(whereSeparator: \.isNewline).first.map(String.init)
    }

    @Test(.enabled(if: port != nil, "set ANDROID_ADB_SERVER_PORT=<private port, not 5037> to restart a real adb server"))
    func `a restart replaces a running private adb server and starts one when none runs`() async throws {
        let port: String = try #require(Self.port)
        let server: SdkAdbServer = .init()
        let action: AdbRestartAction = .init(server: server)
        do {
            try await server.kill()
            #expect(try await Self.listenerPid(port: port) == nil)

            await action.restart().value
            let started: String? = try await Self.listenerPid(port: port)
            #expect(started != nil)
            #expect(action.caption == nil)

            await action.restart().value
            let restarted: String? = try await Self.listenerPid(port: port)
            #expect(restarted != nil)
            #expect(restarted != started)
            #expect(action.caption == nil)
        } catch {
            try? await server.kill()
            throw error
        }
        try await server.kill()
    }
}
