import CoreGraphics
import Foundation

var failures = 0, checks = 0
func eq(_ a: String?, _ b: String?, _ what: String) {
    checks += 1
    if a != b { failures += 1; print("FAIL: \(what): got \(a ?? "nil"), expected \(b ?? "nil")") }
}

let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080), visible = CGRect(x: 0, y: 30, width: 1920, height: 970)
func window(_ owner: String, _ layer: Int, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, pid: pid_t = 5, alpha: Double = 1) -> FileDrop.Window {
    .init(owner: owner, pid: pid, layer: layer, alpha: alpha, frame: CGRect(x: x, y: y, width: w, height: h))
}
// As the VM's macOS 26 lists them, front to back.
let above = [window("Control Center", 25, 1787, 0, 133, 30), window("Window Server", 24, 0, 0, 1920, 30), window("Dock", 20, 0, 0, 1920, 1080)]
let below = [window("Window Server", -2147483602, 0, 0, 1920, 91), window("Finder", -2147483603, 0, 0, 1920, 1080),
             window("Dock", -2147483624, 0, 0, 1920, 1080), window("Wallpaper", -2147483625, 0, 0, 1920, 1080)]
func under(_ x: CGFloat, _ y: CGFloat, _ windows: [FileDrop.Window] = []) -> String? {
    FileDrop.target(at: CGPoint(x: x, y: y), in: above + windows + below, screen: screen, visible: visible, own: 99)?.owner
}
eq(under(900, 500), "Finder", "the desktop, through the Dock's window over all of it")
eq(under(900, 60), "Finder", "the desktop just below the menu bar")
eq(under(900, 10), nil, "the menu bar")
eq(under(1800, 10), nil, "a menu bar item")
eq(under(900, 1060), nil, "the Dock's bar")
let mail = window("Mail", 0, 100, 100, 800, 600)
eq(under(200, 200, [mail]), "Mail", "an app's window")
eq(under(1000, 200, [mail]), "Finder", "beside it")
eq(under(200, 200, [window("Notes", 3, 150, 150, 100, 100), mail]), "Notes", "a floating window over it")
eq(under(200, 200, [window("Ghost", 0, 0, 0, 1920, 1080, alpha: 0), mail]), "Mail", "through one nobody sees")
eq(under(200, 200, [window("Sill", 0, 0, 0, 1920, 1080, pid: 99), mail]), "Mail", "through Sill's own")
eq(under(200, 200, [window("Notification Center", 21, 150, 150, 200, 200), mail]), nil, "a notification over it")
eq(under(900, 1060, [window("Preview", 0, 0, 0, 1920, 1080)]), "Preview", "an app in full screen, where the Dock would be")
eq(under(900, 1060, [window("Preview", 0, 0, 30, 1920, 1050)]), nil, "a large window behind the Dock's bar")

print("file-drop: \(checks - failures)/\(checks) checks passed")
exit(failures == 0 ? 0 : 1)
