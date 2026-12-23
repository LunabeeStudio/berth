import AppKit
import BerthCore
import SwiftUI

struct StatusPanel: View {
    let model: StatusModel
    @Bindable var launchAtLogin: LaunchAtLogin
    @Bindable var autoUpdate: AutoUpdateSetting
    let limitActions: RunningLimitActions
    let launcher: EmulatorLauncher
    let wifiActions: WifiDeviceActions
    let clipboardActions: ClipboardActions
    let screenshotActions: ScreenshotActions
    let pairWindow: PairWindowController
    let adbRestart: AdbRestartAction
    let avdList: AVDList
    let mirror: MirrorController

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch model.state {
            case .connecting:
                Text("connecting…").font(.headline)
            case let .live(snapshot):
                content(snapshot)
            case let .disconnected(reason):
                Text("daemon not running").font(.headline)
                Text(reason).font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack(spacing: 16) {
                Toggle("Launch at login", isOn: $launchAtLogin.isEnabled)
                    .toggleStyle(.checkbox)
                Toggle("Auto update", isOn: $autoUpdate.isEnabled)
                    .toggleStyle(.checkbox)
                    .disabled(!autoUpdate.isAvailable)
                    .help(autoUpdate.isManagedByHomebrew ? "Updated by Homebrew: brew upgrade berth" : "")
            }
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        .padding(12)
        .frame(width: 710)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder
    private func content(_ snapshot: StateSnapshot) -> some View {
        RunningHeader(snapshot: snapshot, actions: limitActions)
            .font(.headline)
        if let caption = limitActions.caption {
            Text(caption).font(.caption).foregroundStyle(.secondary)
        }
        if let notice = snapshot.adbNotice(now: model.now) {
            Text(notice).font(.caption).foregroundStyle(.orange)
        }
        ForEach(snapshot.snapshotIssues) { issue in
            Text(issue.notice)
                .font(.caption)
                .foregroundStyle(issue.status == .failed ? .red : .orange)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        Text("Emulators").font(.subheadline.bold())
        if snapshot.slots.isEmpty {
            Text("none running").foregroundStyle(.secondary)
        }
        ForEach(snapshot.slots) { slot in
            EmulatorRow(slot: slot, now: model.now, pool: snapshot.pool, launcher: launcher, clipboardActions: clipboardActions, screenshotActions: screenshotActions, mirror: mirror)
        }
        Text("Devices").font(.subheadline.bold())
        if snapshot.hasNoDevices {
            Text("none connected").foregroundStyle(.secondary)
        }
        ForEach(snapshot.devices) { device in
            DeviceRow(device: device, launcher: launcher, wifiActions: wifiActions, clipboardActions: clipboardActions, screenshotActions: screenshotActions, mirror: mirror)
        }
        ForEach(snapshot.iosDevices) { device in
            IOSDeviceRow(device: device)
        }
        Text("Queue").font(.subheadline.bold())
        if snapshot.queue.isEmpty {
            Text("empty").foregroundStyle(.secondary)
        }
        ForEach(Array(snapshot.queue.enumerated()), id: \.element.id) { index, waiter in
            QueueRow(position: index + 1, waiter: waiter, now: model.now)
        }
        menus(snapshot.pool)
    }

    @ViewBuilder
    private func menus(_ pool: [PoolEntry]) -> some View {
        PanelActions(items: AVDMenuItems(avds: avdList.avds, pool: pool), launcher: launcher, pairWindow: pairWindow, adbRestart: adbRestart)
        if let error = launcher.error {
            Text(error).font(.caption).foregroundStyle(.secondary)
        }
        if let caption = mirror.caption {
            Text(caption).font(.caption).foregroundStyle(.secondary)
        }
        if let caption = wifiActions.caption {
            Text(caption).font(.caption).foregroundStyle(.secondary)
        }
        if let caption = clipboardActions.caption {
            Text(caption).font(.caption).foregroundStyle(.secondary)
        }
        if let caption = screenshotActions.caption {
            Text(caption).font(.caption).foregroundStyle(.secondary)
        }
        if let caption = adbRestart.caption {
            Text(caption).font(.caption).foregroundStyle(.secondary)
        }
    }
}
