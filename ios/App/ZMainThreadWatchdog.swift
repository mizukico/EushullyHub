import Foundation
import QuartzCore
import UIKit

/// Main-thread stall watchdog (2026-12-07). The user reports the gamepad, modifier and guide pages sometimes freeze for
/// seconds; that can only be the main thread blocked, so this records it: a background timer heartbeats every 50 ms, a
/// main-run-loop timer refreshes "last activity", and a gap over 300 ms is logged with the label of the operation that
/// was running. Observation only: it changes no behaviour.
final class ZMainThreadWatchdog {
    static let shared = ZMainThreadWatchdog()

    private let queue = DispatchQueue(label: "zcontrol.main-thread-watchdog", qos: .utility)
    private let lock = NSLock()
    private var source: DispatchSourceTimer?
    private var mainTimer: Timer?
    private var lastMain: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()
    private var label = "idle"
    private var started = false
    private var pingSerial = 0
    private var pending: [Int: CFAbsoluteTime] = [:]
    private var reported = false

    private init() {}

    func start() {
        lock.lock()
        if started {
            lock.unlock()
            return
        }
        started = true
        lock.unlock()

        // A round-trip probe: the background side stamps a ping, hops to the main queue and stamps it again. If the main
        // thread is blocked, the second half never runs and the gap is the stall. This does not depend on any UI pass,
        // which is why it catches a frozen main thread the old timer-based version missed (2026-12-08: 12 s with 0 lines).
        let source = DispatchSource.makeTimerSource(queue: queue)
        source.schedule(deadline: .now() + 0.2, repeating: 0.2)
        source.setEventHandler { [weak self] in self?.ping() }
        source.resume()
        self.source = source
        NSLog("[ZControl] main thread watchdog started ping=200ms threshold=300ms")
    }

    private func ping() {
        lock.lock()
        pingSerial += 1
        let serial = pingSerial
        let during = label
        pending[serial] = CFAbsoluteTimeGetCurrent()
        let now = CFAbsoluteTimeGetCurrent()
        let stale = pending.min { $0.value < $1.value }
        let backlog = pending.count
        lock.unlock()
        // An earlier ping that never came back is the proof: the main queue is not draining.
        if let oldest = stale, now - oldest.value > 0.3 {
            NSLog("[ZControl] main stall ms=%d during=%@ pendingPings=%d",
                  Int((now - oldest.value) * 1000), during, backlog)
        }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            self.pending.removeValue(forKey: serial)
            self.lock.unlock()
        }
    }
    /// The operation now running on the main thread; the stall line reports it.
    func begin(_ label: String) {
        lock.lock()
        self.label = label
        lastMain = CFAbsoluteTimeGetCurrent()
        lock.unlock()
    }

'    /// The operation currently running, for the frame-gap lines.
    var currentLabel: String {
        lock.lock()
        defer { lock.unlock() }
        return label
    }

    func end() {'
        lock.lock()
        label = "idle"
        lastMain = CFAbsoluteTimeGetCurrent()
        lock.unlock()
    }

    private func touchMain() {
        lock.lock()
        lastMain = CFAbsoluteTimeGetCurrent()
        lock.unlock()
    }

    private func check() {
        lock.lock()
        let last = lastMain
        let during = label
        lock.unlock()
        let gap = (CFAbsoluteTimeGetCurrent() - last) * 1000
        guard gap > 300 else { return }
        NSLog("[ZControl] main stall ms=%d during=%@", Int(gap), during)
    }
}

/// Times the pages' layout passes: one line per pass over 4 ms, and a two-second summary, so "a scroll runs dozens of
/// layouts per second" can be told apart from "the blur re-composites" with numbers (2026-12-08).
final class ZLayoutStats {
    static let shared = ZLayoutStats()

    private let lock = NSLock()
    private var count = 0
    private var total = 0.0
    private var maxMs = 0.0
    private var timer: Timer?

    private init() {}

    func record(_ ms: Double, page: String) {
        lock.lock()
        count += 1
        total += ms
        maxMs = max(maxMs, ms)
        lock.unlock()
        if ms > 4 {
            NSLog("[ZControl] layout cost ms=%.1f page=%@", ms, page)
        }
        guard timer == nil else { return }
        let created = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.flush() }
        RunLoop.main.add(created, forMode: .common)
        timer = created
    }

    private func flush() {
        lock.lock()
        let passes = count
        let sum = total
        let worst = maxMs
        count = 0
        total = 0
        maxMs = 0
        lock.unlock()
        guard passes > 0 else { return }
        NSLog("[ZControl] layout stats count=%d totalMs=%.1f maxMs=%.1f", passes, sum, worst)
    }
}

func ZMeasure<T>(_ label: String, _ body: () -> T) -> T {
    let started = CFAbsoluteTimeGetCurrent()
    ZMainThreadWatchdog.shared.begin(label)
    defer {
        ZMainThreadWatchdog.shared.end()
        let ms = (CFAbsoluteTimeGetCurrent() - started) * 1000
        if ms >= 50 {
            NSLog("[ZControl] op %@ ms=%.1f", label, ms)
        }
    }
    return body()
}

/// Times one phase and always logs it: the staged measurements that decide what the multi-second stall really is
/// (user, 2026-12-07). No threshold: a phase that costs 3 ms is information too.
@discardableResult
func ZTimed<T>(_ label: String, _ body: () -> T) -> T {
    let started = CFAbsoluteTimeGetCurrent()
    let value = body()
    let ms = (CFAbsoluteTimeGetCurrent() - started) * 1000
    NSLog("[ZControl] timing %@ ms=%.1f", label, ms)
    return value
}
