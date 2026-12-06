import AppKit
import Foundation

// TRACK 10B EXCLUSIVE ENTRY POINT: Sources/TempleApp/main.swift
// Supports silent headless `--self-test` (`ActivationPolicy.prohibited`, zero window/audio) and full 120Hz interactive app.

if CommandLine.arguments.contains("--self-test") {
    let status = TempleApplicationController.runHeadlessSelfTest()
    exit(status)
}

let app = NSApplication.shared
let controller = TempleApplicationController()
app.delegate = controller
app.run()
