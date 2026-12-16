import Testing

@testable import berth

@Suite
struct AndroidCLIRuleTests {
    private static let deviceCommands: [String] = [
        "android run app.apk",
        "android install app.apk",
        "android layout",
        "android input tap text=OK",
        "android screen capture -o a.png",
        "android profiler heapdump capture",
    ]

    private static func reason(for line: String, environment: [String: String] = [:]) -> String? {
        guard case let .deny(reason) = DeviceCommandGuard(environment: environment).verdict(for: line) else { return nil }
        return reason
    }

    @Test(arguments: deviceCommands)
    func `a device command without --device is denied and the message names --device`(command: String) throws {
        let reason: String = try #require(Self.reason(for: command))
        #expect(reason.hasPrefix("berth: "))
        #expect(!reason.contains("\n"))
        #expect(reason.contains("--device=\"$SERIAL\""))
    }

    @Test(arguments: deviceCommands, ["--device=\"$SERIAL\"", "--device \"$SERIAL\""])
    func `a device command with --device is allowed`(command: String, device: String) {
        #expect(Self.reason(for: "\(command) \(device)") == nil)
    }

    @Test(arguments: [
        "android layout --device=",
        "android layout --device",
        "android layout --device \"\"",
        "android --sdk=/sdk layout",
        "android --sdk /sdk layout",
        "android -v layout",
        "android run app.apk -- --device=x",
        "android run app.apk -- --help",
        "/opt/homebrew/bin/android layout",
        "sh -c 'android layout'",
    ])
    func `a command that names no device is denied`(command: String) {
        #expect(Self.reason(for: command) != nil)
    }

    @Test(arguments: ["android input --device=\"$SERIAL\" tap text=OK", "android --sdk /sdk layout --device=\"$SERIAL\"", "android run --device \"$SERIAL\" :app -- --info"])
    func `--device counts anywhere before the separator`(command: String) {
        #expect(Self.reason(for: command) == nil)
    }

    @Test
    func `ANDROID_SERIAL never counts as a target`() {
        #expect(Self.reason(for: "ANDROID_SERIAL=emulator-5554 android layout") != nil)
        #expect(Self.reason(for: "export ANDROID_SERIAL=emulator-5554; android layout") != nil)
        #expect(Self.reason(for: "android layout", environment: ["ANDROID_SERIAL": "emulator-5554"]) != nil)
    }

    @Test(arguments: [
        "android emulator start Pixel_9",
        "android emulator stop",
        "android emulator stop --device=emulator-5554",
        "android emulator remove Pixel_9",
        "android --sdk /sdk emulator start Pixel_9",
    ])
    func `emulator lifecycle is denied and the message names the berth commands`(command: String) throws {
        let reason: String = try #require(Self.reason(for: command))
        #expect(reason.contains("berth claim"))
        #expect(reason.contains("berth release"))
        #expect(reason.contains("berth stop-all"))
    }

    @Test(arguments: ["android device hub", "android device hub --device=emulator-5554"])
    func `device hub is denied and the message names berth mirror`(command: String) throws {
        let reason: String = try #require(Self.reason(for: command))
        #expect(reason.contains("berth mirror"))
    }

    @Test(arguments: [
        "android",
        "android --version",
        "android emulator list",
        "android emulator create medium_phone",
        "android emulator start --help",
        "android screen resolve --screenshot a.png --string \"#1\"",
        "android preview render",
        "android device remote list",
        "android profiler session list",
        "android layout --help",
        "android layout -h",
        "android help layout",
        "android docs search x",
        "android docs search layout",
    ])
    func `a command that touches no local device is allowed`(command: String) {
        #expect(Self.reason(for: command) == nil)
    }
}
