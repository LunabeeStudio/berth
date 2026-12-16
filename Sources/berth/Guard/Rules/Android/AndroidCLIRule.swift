struct AndroidCLIRule: DeviceCommandRule {
    private static let emulatorLifecycle: Set<String> = ["start", "stop", "remove"]

    private struct Invocation {
        private(set) var words: [String] = []
        private(set) var isTargeted: Bool = false
        private(set) var asksHelp: Bool = false

        init(arguments: [String]) {
            var rest: ArraySlice<String> = arguments.prefix { $0 != "--" }
            while let argument = rest.popFirst() {
                switch argument {
                case "-h", "--help":
                    asksHelp = true
                case "--sdk":
                    rest = rest.dropFirst()
                case "--device":
                    isTargeted = isTargeted || rest.popFirst()?.isEmpty == false
                case _ where argument.hasPrefix("--device="):
                    isTargeted = isTargeted || argument != "--device="
                case _ where !argument.hasPrefix("-"):
                    words.append(argument)
                default:
                    continue
                }
            }
        }
    }

    func verdict(for command: SimpleCommand, environment: [String: String]) -> GuardVerdict? {
        guard command.name == "android" else { return nil }
        let invocation: Invocation = .init(arguments: command.arguments)
        guard !invocation.asksHelp, let subcommand = invocation.words.first else { return .allow }
        let action: String? = invocation.words.dropFirst().first

        switch (subcommand, action) {
        case let ("emulator", action?) where Self.emulatorLifecycle.contains(action):
            return .deny("berth: android emulator \(action) bypasses berth, which starts and stops emulators itself. Use berth claim / berth release / berth stop-all, or berth run -- <cmd>.")
        case ("device", "hub"):
            return .deny("berth: android device hub can open another agent's device. Use berth mirror <serial> on a leased device.")
        case ("profiler", "session") where invocation.words.dropFirst(2).first == "list":
            return .allow
        case ("run", _), ("install", _), ("layout", _), ("input", _), ("profiler", _), ("screen", "capture"):
            guard !invocation.isTargeted else { return .allow }
            return .deny("berth: android \(subcommand) ignores ANDROID_SERIAL and, without --device, targets whatever device is connected. Claim one: SERIAL=$(berth claim), then add --device=\"$SERIAL\" to the command.")
        default:
            return .allow
        }
    }
}
