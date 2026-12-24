import AVFoundation
import Foundation

/// The ambient and holiday music player. One player for the whole process,
/// however many screens are showing the saver.
///
/// Outside the holiday season (or if holiday tracks fail to open/play), plays
/// the original `ambient.m4a` loop. During the holiday season, rotates through
/// bundled carols with 6-second crossfades and persists the next track index
/// beside `settings.plist` right after a track starts playing (since macOS
/// screen saver hosts often terminate via `exit(0)` on dismissal).
final class Music {
    static let shared = Music()

    private static let carolNames = [
        "carol-silent-night",
        "carol-first-noel",
        "carol-what-child",
    ]
    private static let crossfadeDuration: TimeInterval = 6.0

    private var active: AVAudioPlayer?
    private var outgoing: AVAudioPlayer?
    private var festiveMode = false
    private var targetVolume: Float = 0.6
    private var activeFadeUntil: CFTimeInterval = 0
    private var outgoingFadeUntil: CFTimeInterval = 0
    private var users = 0
    private var stopWork: DispatchWorkItem?
    private var outgoingStopWork: DispatchWorkItem?
    private var crossfadeTimer: Timer?
    private var currentTrackIndex = 0
    private var crossfadeStartedForActive = false

    private static var indexFile: URL {
        Settings.file.deletingLastPathComponent().appendingPathComponent("carol-index.txt")
    }

    private func carolURLs() -> [URL] {
        let bundle = Bundle(for: Music.self)
        return Music.carolNames.compactMap { bundle.url(forResource: $0, withExtension: "m4a") }
    }

    private func ambientURL() -> URL? {
        Bundle(for: Music.self).url(forResource: "ambient", withExtension: "m4a")
    }

    private func readSavedIndex(count: Int) -> Int {
        guard count > 0,
              let text = try? String(contentsOf: Music.indexFile, encoding: .utf8),
              let n = Int(text.trimmingCharacters(in: .whitespacesAndNewlines))
        else { return 0 }
        return ((n % count) + count) % count
    }

    private func saveNextIndex(_ next: Int) {
        let url = Music.indexFile
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? "\(next)\n".write(to: url, atomically: true, encoding: .utf8)
    }

    /// Opens, prepares, and starts a player at volume 0. Returns nil if any step fails.
    private func startPlayer(url: URL, loops: Int, randomOffset: Bool) -> AVAudioPlayer? {
        do {
            let p = try AVAudioPlayer(contentsOf: url)
            p.numberOfLoops = loops
            guard p.prepareToPlay() else {
                NSLog("AsciiReef: prepareToPlay failed for \(url.lastPathComponent)")
                return nil
            }
            if randomOffset && p.duration > 30 {
                p.currentTime = Double.random(in: 0..<(p.duration - 10))
            }
            p.volume = 0
            guard p.play() else {
                NSLog("AsciiReef: play() failed for \(url.lastPathComponent)")
                return nil
            }
            return p
        } catch {
            NSLog("AsciiReef: cannot open the music (\(url.lastPathComponent)): \(error)")
            return nil
        }
    }

    /// Tries each bundled carol at most once starting at `startIndex`.
    /// Only commits the next persisted index after a player actually starts playing.
    private func startPlayableCarol(startingAt startIndex: Int) -> (player: AVAudioPlayer, index: Int)? {
        let carols = carolURLs()
        guard !carols.isEmpty else { return nil }
        let base = ((startIndex % carols.count) + carols.count) % carols.count
        for offset in 0..<carols.count {
            let idx = (base + offset) % carols.count
            if let p = startPlayer(url: carols[idx], loops: 0, randomOffset: false) {
                saveNextIndex((idx + 1) % carols.count)
                return (p, idx)
            }
        }
        return nil
    }

    private func startAmbientPlayer() -> AVAudioPlayer? {
        guard let url = ambientURL() else {
            NSLog("AsciiReef: ambient.m4a is missing from the bundle")
            return nil
        }
        return startPlayer(url: url, loops: -1, randomOffset: true)
    }

    private func startFresh(festive: Bool, fadeIn: TimeInterval) {
        stopCrossfadeTimer()
        let carols = festive ? carolURLs() : []
        if festive && !carols.isEmpty {
            let idx = readSavedIndex(count: carols.count)
            if let started = startPlayableCarol(startingAt: idx) {
                festiveMode = true
                currentTrackIndex = started.index
                active = started.player
                crossfadeStartedForActive = false
                rampActive(to: targetVolume, duration: fadeIn)
                startCrossfadeTimer()
                return
            }
        }
        festiveMode = false
        guard let p = startAmbientPlayer() else { return }
        active = p
        crossfadeStartedForActive = false
        rampActive(to: targetVolume, duration: fadeIn)
    }

    private func rampActive(to volume: Float, duration: TimeInterval) {
        guard let p = active, p.isPlaying else { return }
        p.setVolume(volume, fadeDuration: duration)
        activeFadeUntil = CACurrentMediaTime() + duration
    }

    private func startCrossfadeTimer() {
        stopCrossfadeTimer()
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.tickCrossfade()
        }
        RunLoop.main.add(t, forMode: .common)
        crossfadeTimer = t
    }

    private func stopCrossfadeTimer() {
        crossfadeTimer?.invalidate()
        crossfadeTimer = nil
    }

    private func tickCrossfade() {
        guard users > 0, festiveMode, let cur = active else {
            stopCrossfadeTimer()
            return
        }
        let remaining = cur.duration - cur.currentTime
        if !cur.isPlaying || (!crossfadeStartedForActive && remaining <= Music.crossfadeDuration) {
            crossfadeStartedForActive = true
            let fade = cur.isPlaying ? min(Music.crossfadeDuration, max(remaining, 0.5)) : 2.0
            advanceCarol(fade: fade)
        }
    }

    private func advanceCarol(fade: TimeInterval) {
        if let started = startPlayableCarol(startingAt: currentTrackIndex + 1) {
            currentTrackIndex = started.index
            transition(toStarted: started.player, fade: fade)
            crossfadeStartedForActive = false
            return
        }
        // Every carol failed to open/play: fall back cleanly to ambient and stop retrying.
        stopCrossfadeTimer()
        festiveMode = false
        if let ambient = startAmbientPlayer() {
            transition(toStarted: ambient, fade: fade)
            crossfadeStartedForActive = false
        }
    }

    /// Transitions from `active` to `next` (which has already started playing at volume 0).
    private func transition(toStarted next: AVAudioPlayer, fade: TimeInterval) {
        outgoingStopWork?.cancel()
        outgoing?.stop()
        outgoing = active

        if let prev = outgoing, prev.isPlaying {
            prev.setVolume(0, fadeDuration: fade)
            outgoingFadeUntil = CACurrentMediaTime() + fade
            let work = DispatchWorkItem { [weak self] in
                guard let self = self, self.outgoing === prev else { return }
                prev.stop()
                self.outgoing = nil
                self.outgoingFadeUntil = 0
            }
            outgoingStopWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + fade + 0.1, execute: work)
        } else {
            outgoing = nil
            outgoingFadeUntil = 0
        }

        active = next
        rampActive(to: targetVolume, duration: fade)
    }

    /// A screen started showing the saver.
    func acquire(volume: Float, festive: Bool = false) {
        users += 1
        targetVolume = volume
        stopWork?.cancel()
        stopWork = nil
        let wantFestive = festive && !carolURLs().isEmpty
        if let cur = active, cur.isPlaying {
            if festiveMode == wantFestive {
                rampActive(to: volume, duration: 4)
                if festiveMode && crossfadeTimer == nil { startCrossfadeTimer() }
                return
            }
            update(volume: volume, festive: festive)
            return
        }
        startFresh(festive: wantFestive, fadeIn: 4)
    }

    /// Unified live update for both volume and festive mode without clobbering crossfades.
    func update(volume: Float, festive: Bool) {
        let prevTarget = targetVolume
        targetVolume = volume
        let wantFestive = festive && !carolURLs().isEmpty

        guard users > 0 else {
            if !wantFestive {
                festiveMode = false
                stopCrossfadeTimer()
            }
            return
        }

        // Mode change takes priority: perform a single smooth transition to the requested volume.
        if wantFestive != festiveMode {
            let fade: TimeInterval = 2.0
            if wantFestive {
                let carols = carolURLs()
                let idx = readSavedIndex(count: carols.count)
                if let started = startPlayableCarol(startingAt: idx) {
                    festiveMode = true
                    currentTrackIndex = started.index
                    crossfadeStartedForActive = false
                    if active?.isPlaying == true {
                        transition(toStarted: started.player, fade: fade)
                    } else {
                        active = started.player
                        rampActive(to: volume, duration: fade)
                    }
                    startCrossfadeTimer()
                    return
                }
                // No playable carol: stay off festive mode.
                festiveMode = false
                stopCrossfadeTimer()
            } else {
                stopCrossfadeTimer()
                festiveMode = false
                if let ambient = startAmbientPlayer() {
                    crossfadeStartedForActive = false
                    if active?.isPlaying == true {
                        transition(toStarted: ambient, fade: fade)
                    } else {
                        active = ambient
                        rampActive(to: volume, duration: fade)
                    }
                    return
                }
            }
        }

        // No mode change: apply volume changes cleanly to active and outgoing players.
        guard abs(volume - prevTarget) > 0.0005 else { return }
        let now = CACurrentMediaTime()
        if let p = active, p.isPlaying {
            // If an active fade-in is underway, steer its remaining duration toward the new target
            // rather than snapping it to 0.2s — unless the user is muting / cutting volume sharply.
            let remainingFade = max(0, activeFadeUntil - now)
            let dur = (volume < prevTarget || remainingFade < 0.25) ? 0.2 : remainingFade
            rampActive(to: volume, duration: dur)
        }
        if let o = outgoing, o.isPlaying {
            if volume <= 0.001 {
                o.setVolume(0, fadeDuration: 0.15)
            } else if volume < prevTarget {
                let remainingOut = max(0.15, min(0.25, outgoingFadeUntil - now))
                o.setVolume(0, fadeDuration: remainingOut)
            }
        }
    }

    /// A screen stopped showing it.
    func release() {
        users = max(users - 1, 0)
        if users == 0 { fadeOut(0.6) }
    }

    func setVolume(_ v: Float) {
        update(volume: v, festive: festiveMode)
    }

    /// Stop no matter who is still counted as a user.
    func stopAll(fade: TimeInterval) {
        users = 0
        fadeOut(fade)
    }

    private func fadeOut(_ t: TimeInterval) {
        stopCrossfadeTimer()
        outgoingStopWork?.cancel()
        outgoingStopWork = nil
        let a = active
        let o = outgoing
        if let a = a, a.isPlaying { a.setVolume(0, fadeDuration: t) }
        if let o = o, o.isPlaying { o.setVolume(0, fadeDuration: t) }
        activeFadeUntil = 0
        outgoingFadeUntil = 0
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.users == 0 else { return }
            a?.stop()
            o?.stop()
            if self.outgoing === o { self.outgoing = nil }
        }
        stopWork?.cancel()
        stopWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + t + 0.05, execute: work)
    }
}
