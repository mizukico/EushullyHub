import Foundation

/// Pauses the game's presentation while a control surface is open (#W1912).
///
/// The user's call: with the real-time glass there is no way around the cost of compositing a translucent layer against a
/// new game frame every tick, so the engine stops presenting while a menu is open. The engine keeps simulating; only the
/// presented frame stops changing, and the menu keeps its live material the whole time.
///
/// Reference counted: the last surface to close resumes. The guide window never calls this — the game keeps running behind
/// it. A failing call is logged once and never blocks the menu.
enum ZRenderPause {
    private static var depth = 0

    static func begin(reason: String) {
        depth += 1
        guard depth == 1 else {
            NSLog("[ZControl] render pause=1 surfaces=%d reason=%@", depth, reason)
            return
        }
        let code = ome_render_pause(1)
        if code < 0 {
            NSLog("[ZControl] render pause failed code=%d", code)
            depth = 0
            return
        }
        NSLog("[ZControl] render pause=1 surfaces=%d reason=%@", depth, reason)
    }

    static func end() {
        guard depth > 0 else { return }
        depth -= 1
        if depth == 0 {
            let code = ome_render_pause(0)
            if code < 0 { NSLog("[ZControl] render pause failed code=%d", code) }
        }
        NSLog("[ZControl] render pause=0 surfaces=%d", depth)
    }
}
