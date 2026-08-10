import AppKit

@main
struct MytokenBarApp {
    @MainActor private static var retainedDelegate: AppDelegate?

    @MainActor
    static func main() {
        let application = NSApplication.shared

        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--selftest") {
            let directory = index + 1 < arguments.count ? arguments[index + 1] : FileManager.default.temporaryDirectory.path
            application.setActivationPolicy(.prohibited)
            SelfTest.run(outputDirectory: directory)
        }

        let delegate = AppDelegate()
        retainedDelegate = delegate
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        application.run()
    }
}
