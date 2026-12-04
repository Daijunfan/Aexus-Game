import AppKit
import Foundation

if ProcessInfo.processInfo.arguments.contains("--self-test") {
    let ok = GameApplicationController.runHeadlessSelfTest()
    if ok {
        print("APP_SELF_TEST_OK")
        fflush(stdout)
        exit(0)
    } else {
        fputs("APP_SELF_TEST_FAILED\n", stderr)
        exit(1)
    }
}

let app = NSApplication.shared
let controller = GameApplicationController()
app.delegate = controller
withExtendedLifetime(controller) {
    app.run()
}
