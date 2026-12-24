import AppKit

let app = NSApplication.shared
let gilbert = GilbertApp()
app.delegate = gilbert
app.setActivationPolicy(.accessory)  // No Dock icon.
app.run()
