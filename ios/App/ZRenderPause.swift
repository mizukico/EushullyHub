import Foundation

/// Records that a control surface is open. It used to freeze the engine's presentation (#W1912).
///
/// The user's call on 2026-12-10: a control menu that pauses the game defeats the purpose, so nothing is paused any more.
/// This type keeps the reference count (the call sites did not change) and says once, in the log, that the pause is gone.
///
/// The engine side of the pause stays in `native/` for the day it is wanted again; Swift never calls it.
enum ZRenderPause {
    private static var depth = 0
    private static var logged = false

    static func begin(reason: String) {
        depth += 1
        guard !logged else { return }
        logged = true
        NSLog("[ZControl] render pause skipped (user: no pause)")
    }

    static func end() {
        guard depth > 0 else { return }
        depth -= 1
    }
}
