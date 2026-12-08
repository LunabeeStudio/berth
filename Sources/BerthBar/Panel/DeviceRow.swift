import BerthCore
import SwiftUI

struct DeviceRow: View {
    let device: PhysicalDevice
    let launcher: EmulatorLauncher
    let wifiActions: WifiDeviceActions
    let clipboardActions: ClipboardActions
    let screenshotActions: ScreenshotActions
    let mirror: MirrorController

    var body: some View {
        HStack(spacing: PanelColumns.spacing) {
            Text(device.serial).monospaced().frame(width: PanelColumns.serial, alignment: .leading).help(device.serial)
            Text(device.model ?? "—").frame(width: PanelColumns.model, alignment: .leading)
            Text(device.state.word).frame(width: PanelColumns.detailSpan - PanelColumns.kill - PanelColumns.spacing, alignment: .leading)
            Color.clear.frame(width: PanelColumns.kill, height: 1).overlay { actionButton }
            Color.clear.frame(width: PanelColumns.mirror, height: 1).overlay { mirrorButton }
            Color.clear.frame(width: PanelColumns.clipboard, height: 1).overlay { clipboardButton }
            Color.clear.frame(width: PanelColumns.screenshot, height: 1).overlay { screenshotButton }
        }
        .lineLimit(1)
        .font(.callout)
    }

    @ViewBuilder
    private var actionButton: some View {
        if KillEligibility.showsKillButton(device) {
            Button { launcher.kill(serial: device.serial) } label: { Image(systemName: "xmark.circle") }
                .buttonStyle(.borderless)
                .help("Kill emulator — an agent may still be using it")
        } else if WifiEligibility.showsDisconnectButton(device) {
            Button { wifiActions.disconnect(serial: device.serial) } label: { Image(systemName: "wifi.slash") }
                .buttonStyle(.borderless)
                .help("Disconnect (adb disconnect)")
        } else if WifiEligibility.showsSwitchToWifiButton(device) {
            Button { wifiActions.switchToWifi(serial: device.serial) } label: { Image(systemName: "wifi") }
                .buttonStyle(.borderless)
                .help("Switch to Wi-Fi")
        }
    }

    @ViewBuilder
    private var mirrorButton: some View {
        if MirrorEligibility.showsMirrorButton(device) {
            Button { mirror.open(device) } label: { Image(systemName: "play.display") }
                .buttonStyle(.borderless)
                .help("Mirror")
        }
    }

    @ViewBuilder
    private var clipboardButton: some View {
        if ClipboardEligibility.showsCopyButton(device) {
            ClipboardButton(serial: device.serial, actions: clipboardActions)
        }
    }

    @ViewBuilder
    private var screenshotButton: some View {
        if ScreenshotEligibility.showsScreenshotButton(device) {
            ScreenshotButton(target: .init(device: device), actions: screenshotActions)
        }
    }
}
