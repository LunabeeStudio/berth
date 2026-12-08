import ArgumentParser
import BerthCore
import Foundation

struct ScreenshotCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "screenshot",
        abstract: "Screenshot a leased device, sized for an agent, and print the file path.",
        discussion: """
        The image is scaled to a 1568 px long edge by default (--max-size 0 keeps device resolution). \
        Files go to $TMPDIR/berth/screenshots/ unless -o is given.
        """
    )

    @Argument(help: "Serial (emulator-5554) or simulator UDID of a leased device.")
    var serial: String

    @OptionGroup
    var options: ScreenshotOptions

    func run() async throws {
        try await runClient {
            let snapshot: StateSnapshot = try await DaemonClient.snapshot(autoSpawn: false)
            let line: String
            do {
                let leased: LeasedSlot = try LeasedSlotResolver.resolve(serial: serial, in: snapshot)
                let report: ScreenshotReport = try await ScreenshotFlow().run(
                    leased,
                    area: options.area,
                    maxSize: options.maxSize,
                    format: options.format,
                    destination: .init(output: options.output)
                )
                report.notices.forEach { printError("berth: \($0)") }
                line = try ScreenshotOutput.render(report, json: options.json)
            } catch {
                printError("berth: \(error)")
                throw ExitCode.failure
            }
            print(line)
        }
    }
}
