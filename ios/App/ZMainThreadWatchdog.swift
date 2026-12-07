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

        // Main side: refresh the activity stamp. If the main thread stalls, this stops firing and the background side sees
        // the gap; the log is written from the background thread, which is never blocked.
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in self?.touchMain() }
        RunLoop.main.add(timer, forMode: .common)
        mainTimer = timer

        let source = DispatchSource.makeTimerSource(queue: queue)
        source.schedule(deadline: .now() + 0.05, repeating: 0.05)
        source.setEventHandler { [weak self] in self?.check() }
        source.resume()
        self.source = source
        NSLog("[ZControl] main thread watchdog started interval=50ms threshold=300ms")
    }

    /// The operation now running on the main thread; the stall line reports it.
    func begin(_ label: String) {
        lock.lock()
        self.label = label
        lastMain = CFAbsoluteTimeGetCurrent()
        lock.unlock()
    }

    func end() {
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

/// Measures one labelled operation on the main thread and logs its duration, so a stall can be attributed even when it is
/// shorter than the watchdog threshold.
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
