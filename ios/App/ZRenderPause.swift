import Foundation

/// Pauses the game's presentation while a control surface is open (#W1539).
///
/// The device runs showed the cost is not the material but the recomposition: our translucent menu has to be recomposited
/// against a new game frame every tick, which is why a page whose picture is still does not stutter and one whose picture
/// moves does. The engine keeps simulating (steps keep advancing) but does not present; the menu is then composed against
/// a still frame and the material can stay whatever it is.
///
/// Reference counted: the last surface to close resumes. The guide window never calls this — the user wants the game
/// running behind the guide. A failing call is logged once and never blocks the menu.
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
