import AppKit
import Foundation
import SwiftUI
import Testing

@testable import BerthBar
@testable import BerthCore

@MainActor
@Suite
struct StatusPanelRenderTests {
    private static let now: Date = .init(timeIntervalSince1970: 1_800_000_000)

    private static func busy() -> StatusState {
        let lease: Lease = .mock(
            owner: .mock(pid: 4242, name: "claude"),
            label: "demo",
            grantedAt: now.addingTimeInterval(-9),
            expiresAt: now.addingTimeInterval(59 * 60)
        )
        let slot: Slot = .mock(serial: "emulator-5554", model: "Pixel_8", state: .leased, lease: lease)
        let waiter: WaiterInfo = .mock(
            owner: .mock(pid: 4343, name: "codex"),
            label: "checkout",
            model: "Pixel_Tablet",
            enqueuedAt: now.addingTimeInterval(-5)
        )
        return .live(.mock(slots: [slot], queue: [waiter], generatedAt: now))
    }

    private static func windowed() -> StatusState {
        let lease: Lease = .mock(
            owner: .mock(pid: 99, name: "berth-bar"),
            label: "you",
            grantedAt: now.addingTimeInterval(-120),
            expiresAt: .distantFuture,
            manual: true
        )
        let own: Slot = .mock(serial: "emulator-5556", model: "Pixel_9", state: .leased, lease: lease, windowed: true)
        let agent: Slot = .mock(
            serial: "emulator-5554",
            model: "Pixel_8",
            state: .leased,
            lease: .mock(owner: .mock(pid: 4242, name: "claude"), label: "demo", grantedAt: now.addingTimeInterval(-9), expiresAt: now.addingTimeInterval(59 * 60))
        )
        let pool: [PoolEntry] = [PoolEntry(name: "Pixel_8", maxInstances: 1), PoolEntry(name: "Pixel_9", maxInstances: 1), PoolEntry(name: "iPhone 17", platform: .ios, maxInstances: 1)]
        return .live(.mock(slots: [agent, own], pool: pool, generatedAt: now))
    }

    private static func mirrorable() -> StatusState {
        let lease: Lease = .mock(owner: .mock(pid: 4242, name: "claude"), label: "demo", grantedAt: now.addingTimeInterval(-9), expiresAt: now.addingTimeInterval(59 * 60))
        let free: Slot = .mock(serial: "emulator-5554", model: "Pixel_8", state: .free)
        let leased: Slot = .mock(serial: "emulator-5556", model: "Pixel_9", state: .leased, lease: lease)
        let windowed: Slot = .mock(serial: "emulator-5558", model: "Pixel_9", state: .leased, lease: .mock(owner: .mock(pid: 99, name: "berth-bar"), label: "you", grantedAt: now.addingTimeInterval(-120), expiresAt: .distantFuture, manual: true), windowed: true)
        let simulator: Slot = .mock(serial: "UDID-1", model: "iPhone 17", state: .free)
        let resetting: Slot = .mock(serial: "emulator-5560", model: "Pixel_8", state: .resetting)
        let pool: [PoolEntry] = [.init(name: "Pixel_8", maxInstances: 2), .init(name: "Pixel_9", maxInstances: 2), .init(name: "iPhone 17", platform: .ios, maxInstances: 1)]
        return .live(.mock(slots: [free, leased, windowed, simulator, resetting], pool: pool, generatedAt: now))
    }

    private static func clipboardRows() -> StatusState {
        let lease: Lease = .mock(owner: .mock(pid: 4242, name: "claude"), label: "demo", grantedAt: now.addingTimeInterval(-9), expiresAt: now.addingTimeInterval(59 * 60))
        let free: Slot = .mock(serial: "emulator-5554", model: "Pixel_8", state: .free)
        let leased: Slot = .mock(serial: "emulator-5556", model: "Pixel_9", state: .leased, lease: lease)
        let windowed: Slot = .mock(serial: "emulator-5558", model: "Pixel_9", state: .leased, lease: .mock(owner: .mock(pid: 99, name: "berth-bar"), label: "you", grantedAt: now.addingTimeInterval(-120), expiresAt: .distantFuture, manual: true), windowed: true)
        let simulator: Slot = .mock(serial: "UDID-1", model: "iPhone 17", state: .free)
        let booting: Slot = .mock(serial: "emulator-5560", model: "Pixel_8", state: .booting)
        let pool: [PoolEntry] = [.init(name: "Pixel_8", maxInstances: 2), .init(name: "Pixel_9", maxInstances: 2), .init(name: "iPhone 17", platform: .ios, maxInstances: 1)]
        let phone: PhysicalDevice = .mock()
        let wifi: PhysicalDevice = .mock(serial: "192.168.100.200:5555", model: "Pixel_Fold")
        let offline: PhysicalDevice = .mock(serial: "ZX1G22KLMN", model: "Pixel_3a", state: .offline)
        let locked: PhysicalDevice = .mock(serial: "0A1B2C3D4E5F", model: nil, state: .unauthorized)
        return .live(.mock(slots: [free, leased, windowed, simulator, booting], pool: pool, generatedAt: now, devices: [phone, wifi, offline, locked]))
    }

    private static func screenshotRows() -> StatusState {
        let lease: Lease = .mock(owner: .mock(pid: 4242, name: "claude"), label: "demo", grantedAt: now.addingTimeInterval(-9), expiresAt: now.addingTimeInterval(59 * 60))
        let free: Slot = .mock(serial: "emulator-5554", model: "Pixel_8", state: .free)
        let leased: Slot = .mock(serial: "emulator-5556", model: "Pixel_9", state: .leased, lease: lease)
        let windowed: Slot = .mock(serial: "emulator-5558", model: "Pixel_9", state: .leased, lease: .mock(owner: .mock(pid: 99, name: "berth-bar"), label: "you", grantedAt: now.addingTimeInterval(-120), expiresAt: .distantFuture, manual: true), windowed: true)
        let simulator: Slot = .mock(serial: "UDID-1", model: "iPhone 17", state: .free)
        let booting: Slot = .mock(serial: "emulator-5560", model: "Pixel_8", state: .booting)
        let pool: [PoolEntry] = [.init(name: "Pixel_8", maxInstances: 2), .init(name: "Pixel_9", maxInstances: 2), .init(name: "iPhone 17", platform: .ios, maxInstances: 1)]
        let offline: PhysicalDevice = .mock(serial: "ZX1G22KLMN", model: "Pixel_3a", state: .offline)
        return .live(.mock(slots: [free, leased, windowed, simulator, booting], pool: pool, generatedAt: now, devices: [.mock(), offline], iosDevices: [.mock()]))
    }

    private static func devices() -> StatusState {
        let phone: PhysicalDevice = .mock()
        let locked: PhysicalDevice = .mock(serial: "adb-9A2B3C4D5E._adb-tls-connect._tcp", model: nil, state: .unauthorized)
        let wifi: PhysicalDevice = .mock(serial: "192.168.100.200:5555", model: "Pixel_Fold")
        let cloud: PhysicalDevice = .mock(serial: "localhost:44767", model: "Pixel_10")
        let emulator: PhysicalDevice = .mock(serial: "emulator-5554", model: "Pixel_9")
        let booting: PhysicalDevice = .mock(serial: "emulator-5556", model: "sdk_gphone64_arm64", state: .offline)
        let usbOffline: PhysicalDevice = .mock(serial: "ZX1G22KLMN", model: "Pixel_3a", state: .offline)
        let usbLocked: PhysicalDevice = .mock(serial: "0A1B2C3D4E5F", model: nil, state: .unauthorized)
        return .live(.mock(generatedAt: now, devices: [phone, locked, wifi, cloud, emulator, booting, usbOffline, usbLocked]))
    }

    private static func iosDevices() -> StatusState {
        let trusted: IOSDevice = .mock()
        let unknown: IOSDevice = .mock(udid: "57b8a6479f5932013538f1b3e20612501df259b8", name: nil, productType: nil, osVersion: nil, trusted: false)
        return .live(.mock(generatedAt: now, devices: [.mock()], iosDevices: [trusted, unknown]))
    }

    private static func render(
        _ state: StatusState,
        named name: String,
        appearance: NSAppearance.Name = .aqua,
        mirror: MirrorController = .init(),
        wifiActions: WifiDeviceActions = .init(),
        clipboardActions: ClipboardActions = .init(clipboard: FakeDeviceClipboard(.success(nil)), pasteboard: FakeMacPasteboard()),
        screenshotActions: ScreenshotActions = Self.screenshotActions(),
        pairWindow: PairWindowController = .init(),
        adbRestart: AdbRestartAction = .init(server: FakeAdbServer()),
        avdList: AVDList = .init(load: { [] }),
        autoUpdate: AutoUpdateSetting? = nil,
        limitActions: RunningLimitActions = .init(actions: StubActions(failure: nil))
    ) throws -> NSBitmapImageRep {
        let model: StatusModel = .init(state: state, now: now)
        let login: LaunchAtLogin = .init(
            agent: .temporary(label: "com.berth.bar.render"),
            executable: "/opt/berth-bar",
            environment: [:]
        )
        let setting: AutoUpdateSetting = try autoUpdate ?? Self.setting(autoUpdate: true)
        let host: NSHostingView<StatusPanel> = .init(rootView: StatusPanel(model: model, launchAtLogin: login, autoUpdate: setting, limitActions: limitActions, launcher: .init(), wifiActions: wifiActions, clipboardActions: clipboardActions, screenshotActions: screenshotActions, pairWindow: pairWindow, adbRestart: adbRestart, avdList: avdList, mirror: mirror))
        host.appearance = NSAppearance(named: appearance)
        host.frame = NSRect(origin: .zero, size: host.fittingSize)
        host.layoutSubtreeIfNeeded()
        let image: NSBitmapImageRep = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: image)
        try PanelPNG.write(image, named: name)
        return image
    }

    private static func screenshotActions(capture: any ScreenCapture = FakeScreenCapture(result: .success(Data()))) -> ScreenshotActions {
        let missing: URL = FileManager.default.temporaryDirectory.appendingPathComponent("berth-missing-\(UUID().uuidString).json")
        return .init(folder: .init(configURL: missing), pasteboard: FakeMacPasteboard(), screenCapture: { _ in capture })
    }

    private static func setting(autoUpdate: Bool) throws -> AutoUpdateSetting {
        let url: URL = FileManager.default.temporaryDirectory.appendingPathComponent("berth-render-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Config(autoUpdate: autoUpdate).save(to: url)
        return .init(configURL: url)
    }

    private static func expectPanelSized(_ image: NSBitmapImageRep) {
        #expect(image.pixelsHigh > 0)
        #expect(image.size.width == 710)
    }

    private static func expectOpaque(_ image: NSBitmapImageRep) {
        let translucent: Int = (0 ..< image.pixelsHigh).reduce(0) { total, y in
            total + (0 ..< image.pixelsWide).count { x in image.colorAt(x: x, y: y)?.alphaComponent != 1 }
        }
        #expect(translucent == 0)
    }

    @Test
    func `connecting renders the panel`() throws {
        Self.expectPanelSized(try Self.render(.connecting, named: "connecting"))
    }

    @Test
    func `disconnected renders the panel`() throws {
        Self.expectPanelSized(try Self.render(.disconnected("socket not found at /tmp/bb5/berth.sock"), named: "disconnected"))
    }

    @Test
    func `live with no emulator and no queue renders the panel`() throws {
        Self.expectPanelSized(try Self.render(.live(.mock(generatedAt: Self.now)), named: "live-empty"))
    }

    @Test
    func `long model names keep their instance number in the panel`() throws {
        let slots: [Slot] = [.mock(serial: "emulator-5554", model: "Pixel_9_Pro_XL", state: .free, instance: 2), .mock(serial: "UDID-1", model: "iPhone 17 Pro", state: .free, instance: 1)]
        Self.expectPanelSized(try Self.render(.live(.mock(slots: slots, generatedAt: Self.now)), named: "live-long-names"))
    }

    @Test(arguments: [(NSAppearance.Name.aqua, "live-busy"), (.darkAqua, "live-busy-dark")])
    func `panel is opaque in every appearance`(appearance: NSAppearance.Name, name: String) throws {
        let image: NSBitmapImageRep = try Self.render(Self.busy(), named: name, appearance: appearance)
        Self.expectPanelSized(image)
        Self.expectOpaque(image)
    }

    @Test
    func `unstable adb renders the notice in the panel`() throws {
        let state: StatusState = .live(.mock(generatedAt: Self.now, adbRestartedAt: Self.now.addingTimeInterval(-12)))
        Self.expectPanelSized(try Self.render(state, named: "live-adb-unstable"))
    }

    @Test(arguments: [(NSAppearance.Name.aqua, "live-snapshot-issues"), (.darkAqua, "live-snapshot-issues-dark")])
    func `snapshot issues render in every appearance`(appearance: NSAppearance.Name, name: String) throws {
        let issues: [SnapshotIssue] = [
            .mock(avd: "OS6_95_API35", status: .rebuilding),
            .mock(avd: "OS6_95_API36", status: .stale),
            .mock(status: .failed, reason: "emulator-5554: boot timed out, see /Users/me/Library/Logs/berth/prepare-Pixel_9.log")
        ]
        Self.expectPanelSized(try Self.render(.live(.mock(generatedAt: Self.now, snapshotIssues: issues)), named: name, appearance: appearance))
    }

    @Test
    func `live with a windowed emulator and android pool entries renders the panel`() throws {
        Self.expectPanelSized(try Self.render(Self.windowed(), named: "live-windowed"))
    }

    @Test(arguments: [(NSAppearance.Name.aqua, "live-mirror"), (.darkAqua, "live-mirror-dark")])
    func `mirror button rows render in every appearance`(appearance: NSAppearance.Name, name: String) throws {
        Self.expectPanelSized(try Self.render(Self.mirrorable(), named: name, appearance: appearance))
    }

    @Test(arguments: [(NSAppearance.Name.aqua, "live-ios-devices"), (.darkAqua, "live-ios-devices-dark")])
    func `iOS device rows render in every appearance`(appearance: NSAppearance.Name, name: String) throws {
        Self.expectPanelSized(try Self.render(Self.iosDevices(), named: name, appearance: appearance))
    }

    @Test
    func `none connected shows only when no Android and no iOS device is listed`() {
        #expect(StateSnapshot.mock().hasNoDevices)
        #expect(!StateSnapshot.mock(devices: [.mock()]).hasNoDevices)
        #expect(!StateSnapshot.mock(iosDevices: [.mock()]).hasNoDevices)
    }

    @Test(arguments: [(NSAppearance.Name.aqua, "live-devices"), (.darkAqua, "live-devices-dark")])
    func `device rows render in every appearance`(appearance: NSAppearance.Name, name: String) throws {
        Self.expectPanelSized(try Self.render(Self.devices(), named: name, appearance: appearance))
    }

    @Test(arguments: [(NSAppearance.Name.aqua, "auto-update-off"), (.darkAqua, "auto-update-off-dark")])
    func `auto update unchecked renders in every appearance`(appearance: NSAppearance.Name, name: String) throws {
        let setting: AutoUpdateSetting = try Self.setting(autoUpdate: false)
        Self.expectPanelSized(try Self.render(.connecting, named: name, appearance: appearance, autoUpdate: setting))
    }

    @Test(arguments: [(NSAppearance.Name.aqua, "auto-update-disabled"), (.darkAqua, "auto-update-disabled-dark")])
    func `auto update disabled without a config renders in every appearance`(appearance: NSAppearance.Name, name: String) throws {
        let missing: URL = FileManager.default.temporaryDirectory.appendingPathComponent("berth-missing-\(UUID().uuidString).json")
        let setting: AutoUpdateSetting = .init(configURL: missing)
        Self.expectPanelSized(try Self.render(.connecting, named: name, appearance: appearance, autoUpdate: setting))
    }

    @Test(arguments: [(NSAppearance.Name.aqua, "auto-update-homebrew"), (.darkAqua, "auto-update-homebrew-dark")])
    func `auto update managed by homebrew renders in every appearance`(appearance: NSAppearance.Name, name: String) throws {
        let url: URL = FileManager.default.temporaryDirectory.appendingPathComponent("berth-render-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Config(autoUpdate: true).save(to: url)
        let setting: AutoUpdateSetting = .init(configURL: url, isManagedByHomebrew: true)
        Self.expectPanelSized(try Self.render(.connecting, named: name, appearance: appearance, autoUpdate: setting))
    }

    @Test
    func `live with a mirror caption renders the panel`() throws {
        let mirror: MirrorController = .init(
            launcher: FakeMirrorLauncher(),
            locator: .init(environment: [:], fallbackDirectories: [])
        )
        mirror.open(.mock(), platform: .android)

        Self.expectPanelSized(try Self.render(Self.mirrorable(), named: "live-mirror-caption", mirror: mirror))
        #expect(mirror.caption == "scrcpy not found: brew install scrcpy")
    }

    @Test(arguments: [(NSAppearance.Name.aqua, "live-preparing"), (.darkAqua, "live-preparing-dark")])
    func `a preparing row renders in every appearance`(appearance: NSAppearance.Name, name: String) throws {
        let preparing: Slot = .mock(serial: "emulator-5554", model: "Pixel_Fresh", state: .preparing, stateSince: Self.now.addingTimeInterval(-42))
        let state: StatusState = .live(.mock(slots: [preparing], generatedAt: Self.now))
        Self.expectPanelSized(try Self.render(state, named: name, appearance: appearance))
    }

    @Test
    func `live with a wifi caption renders the panel`() async throws {
        let adb: FakeWifiAdb = .init(.init(failure: .failed(line: "error: no such device '192.168.100.200:5555'")))
        let wifiActions: WifiDeviceActions = .init(adb: adb)
        await wifiActions.disconnect(serial: "192.168.100.200:5555").value

        Self.expectPanelSized(try Self.render(Self.devices(), named: "live-devices-wifi-caption", wifiActions: wifiActions))
        #expect(wifiActions.caption == "error: no such device '192.168.100.200:5555'")
    }

    @Test(arguments: [(NSAppearance.Name.aqua, "live-clipboard"), (.darkAqua, "live-clipboard-dark")])
    func `clipboard buttons render on android rows and on devices in state device`(appearance: NSAppearance.Name, name: String) throws {
        Self.expectPanelSized(try Self.render(Self.clipboardRows(), named: name, appearance: appearance))
    }

    @Test(arguments: [(NSAppearance.Name.aqua, "live-screenshot"), (.darkAqua, "live-screenshot-dark")])
    func `screenshot buttons render on android and simulator slots and on devices in state device but not on a USB iPhone`(appearance: NSAppearance.Name, name: String) throws {
        Self.expectPanelSized(try Self.render(Self.screenshotRows(), named: name, appearance: appearance))
    }

    @Test
    func `live with a screenshot caption renders the panel`() async throws {
        let failure: ScreenCaptureError = .failed(tool: "adb", line: "error: device offline")
        let screenshotActions: ScreenshotActions = Self.screenshotActions(capture: FakeScreenCapture(result: .failure(failure)))
        await screenshotActions.capture(.init(device: .mock())).value

        Self.expectPanelSized(try Self.render(Self.screenshotRows(), named: "live-screenshot-caption", screenshotActions: screenshotActions))
        #expect(screenshotActions.caption == "adb: error: device offline")
    }

    @Test
    func `live with a clipboard caption renders the panel`() async throws {
        let clipboardActions: ClipboardActions = .init(clipboard: FakeDeviceClipboard(.success("hello")), pasteboard: FakeMacPasteboard())
        await clipboardActions.copy(serial: "emulator-5554").value

        Self.expectPanelSized(try Self.render(Self.clipboardRows(), named: "live-clipboard-caption", clipboardActions: clipboardActions))
        #expect(clipboardActions.caption == "Copied clipboard of emulator-5554")
    }

    @Test
    func `live with a clipboard read in progress renders the panel`() throws {
        let clipboard: GatedDeviceClipboard = .init(text: nil)
        let clipboardActions: ClipboardActions = .init(clipboard: clipboard, pasteboard: FakeMacPasteboard())
        clipboardActions.copy(serial: "emulator-5554")
        defer { clipboard.open() }

        Self.expectPanelSized(try Self.render(Self.clipboardRows(), named: "live-clipboard-caption-reading", clipboardActions: clipboardActions))
        #expect(clipboardActions.caption == "Reading clipboard of emulator-5554…")
    }

    @Test
    func `live with a clipboard error caption renders the panel`() async throws {
        let clipboardActions: ClipboardActions = .init(clipboard: FakeDeviceClipboard(.failure(.scrcpyNotFound)), pasteboard: FakeMacPasteboard())
        await clipboardActions.copy(serial: "emulator-5554").value

        Self.expectPanelSized(try Self.render(Self.clipboardRows(), named: "live-clipboard-caption-error", clipboardActions: clipboardActions))
        #expect(clipboardActions.caption == "scrcpy not found: brew install scrcpy")
    }

    @Test
    func `the launch and prepare menus render with disk AVDs`() async throws {
        let list: AVDList = .init(load: { [AVD(name: "Pixel_9", prepared: true), AVD(name: "Pixel_Fresh", prepared: false)] })
        await list.refresh()
        let pool: [PoolEntry] = [.init(name: "Pixel_9", maxInstances: 2)]

        Self.expectPanelSized(try Self.render(.live(.mock(pool: pool, generatedAt: Self.now)), named: "live-avd-menus", avdList: list))
    }

    @Test(arguments: [(NSAppearance.Name.aqua, "live-adb-restart"), (.darkAqua, "live-adb-restart-dark")])
    func `the restart adb button renders in every appearance`(appearance: NSAppearance.Name, name: String) throws {
        Self.expectPanelSized(try Self.render(.live(.mock(generatedAt: Self.now)), named: name, appearance: appearance))
    }

    @Test
    func `live with a restart in progress renders the panel`() throws {
        let (gate, release) = AsyncStream.makeStream(of: Void.self)
        let adbRestart: AdbRestartAction = .init(server: FakeAdbServer(gate: gate))
        adbRestart.restart()
        defer { release.yield() }

        Self.expectPanelSized(try Self.render(.live(.mock(generatedAt: Self.now)), named: "live-adb-restarting", adbRestart: adbRestart))
        #expect(adbRestart.isRestarting)
    }

    @Test
    func `live with a restart error caption renders the panel`() async throws {
        let adbRestart: AdbRestartAction = .init(server: FakeAdbServer(.init(killFailure: .timedOut)))
        await adbRestart.restart().value

        Self.expectPanelSized(try Self.render(.live(.mock(generatedAt: Self.now)), named: "live-adb-restart-caption", adbRestart: adbRestart))
        #expect(adbRestart.caption == "adb restart timed out")
    }

    private static func limited(limits: RunningLimits?) -> StatusState {
        let emulator: Slot = .mock(serial: "emulator-5554", model: "Pixel_9")
        let simulator: Slot = .mock(serial: "UDID-1", model: "iPhone 17")
        let pool: [PoolEntry] = [.init(name: "Pixel_9", maxInstances: 2), .init(name: "iPhone 17", platform: .ios, maxInstances: 2)]
        return .live(.mock(slots: [emulator, simulator], maxRunning: 5, limits: limits, pool: pool, generatedAt: now))
    }

    @Test(arguments: [(NSAppearance.Name.aqua, "live-limits"), (.darkAqua, "live-limits-dark")])
    func `running limits render in every appearance`(appearance: NSAppearance.Name, name: String) throws {
        Self.expectPanelSized(try Self.render(Self.limited(limits: .init(android: 4, ios: 1)), named: name, appearance: appearance))
    }

    @Test
    func `an older daemon renders the shared count without steppers`() throws {
        Self.expectPanelSized(try Self.render(Self.limited(limits: nil), named: "live-limits-old-daemon"))
    }

    @Test
    func `a refused limit renders its reason`() async throws {
        let limitActions: RunningLimitActions = .init(actions: StubActions(failure: "cannot save the limit"))
        await limitActions.set(5, for: .android).value

        Self.expectPanelSized(try Self.render(Self.limited(limits: .init()), named: "live-limits-error", limitActions: limitActions))
        #expect(limitActions.caption == "cannot save the limit")
    }
}
