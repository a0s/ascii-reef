// `check metrics SEEDS MINUTES [FIRST]`: what the animals do over long runs, as numbers a change that is meant to
// alter what they do is held to (`check metrics-diff`, MetricsDiff.swift).
import Foundation
#if canImport(simd)
import simd
#endif

/// Values seen, as counts in bins half a percent wide either side of 0: enough for a percentile, and the same
/// however the runs are put together.
struct Histogram {
    private static let ratio = 1.005, least = 1e-6, perSign = 5540
    private static let logRatio = log(ratio)
    private(set) var count = 0
    private(set) var low = Float.infinity
    private(set) var high = -Float.infinity
    private var sum: Double = 0
    private var bins: [UInt32] = []

    var mean: Double? { count > 0 ? sum / Double(count) : nil }

    mutating func add(_ v: Float) {
        guard v.isFinite else { return }
        if bins.isEmpty { bins = [UInt32](repeating: 0, count: 2 * Histogram.perSign + 1) }
        count += 1
        sum += Double(v)
        low = min(low, v)
        high = max(high, v)
        bins[Histogram.bin(v)] += 1
    }

    mutating func merge(_ o: Histogram) {
        guard o.count > 0 else { return }
        if bins.isEmpty { bins = [UInt32](repeating: 0, count: 2 * Histogram.perSign + 1) }
        count += o.count
        sum += o.sum
        low = min(low, o.low)
        high = max(high, o.high)
        for i in bins.indices { bins[i] += o.bins[i] }
    }

    private static func bin(_ v: Float) -> Int {
        let a = Double(abs(v))
        if a < least { return perSign }
        let k = min(Int(log(a / least) / logRatio), perSign - 1)
        return v > 0 ? perSign + 1 + k : perSign - 1 - k
    }

    private static func value(_ i: Int) -> Float {
        if i == perSign { return 0 }
        let k = i > perSign ? i - perSign - 1 : perSign - 1 - i
        let a = Float(least * pow(ratio, Double(k) + 0.5))
        return i > perSign ? a : -a
    }

    /// The value at this share of all of them, from the lowest: 1 is the highest seen.
    func at(_ p: Double) -> Float? {
        guard count > 0 else { return nil }
        if p >= 1 { return high }
        let rank = max(Int((p * Double(count)).rounded(.up)), 1)
        var seen = 0
        for (i, n) in bins.enumerated() where n > 0 {
            seen += Int(n)
            if seen >= rank { return min(max(Histogram.value(i), low), high) }
        }
        return high
    }
}

/// How far something went where it should not, and how often.
struct Excess {
    /// how many times it was looked at, and how many of those it was more than a thousandth over
    var seen = 0
    var over = 0
    var most: Float = 0

    mutating func add(_ v: Float) {
        seen += 1
        if v > 1e-3 { over += 1 }
        most = max(most, v)
    }

    mutating func merge(_ o: Excess) {
        seen += o.seen
        over += o.over
        most = max(most, o.most)
    }
}

/// One species over a run or many.
struct Animals {
    var animals = 0
    /// animal-ticks: each of them, once each tick
    var ticks = 0
    var speed = Histogram(), jitter = Histogram()
    var below = Excess(), clam = Excess(), glass = Excess(), room = Excess()
    var inView = 0
    var travelling = 0, stuckTicks = 0, stuckEpisodes = 0
    var moodChanges = 0, peeringAlarms = 0, bolts = 0, turn = Histogram()
    var bursts = 0, pauses = 0, walking = 0, alarms = 0, steps = 0, digs = 0, metres: Double = 0, forward = Histogram()
    var beatHz = Histogram(), pulledIn = Histogram(), beatTravel = Histogram(), axisY = Histogram(), height = Histogram()
    /// ticks with the middle under its own size over the sand, and the longest such stay of each animal, in seconds
    var lowTicks = 0, lowLongest = Histogram()

    mutating func merge(_ o: Animals) {
        animals += o.animals
        ticks += o.ticks
        speed.merge(o.speed)
        jitter.merge(o.jitter)
        below.merge(o.below)
        clam.merge(o.clam)
        glass.merge(o.glass)
        room.merge(o.room)
        inView += o.inView
        travelling += o.travelling
        stuckTicks += o.stuckTicks
        stuckEpisodes += o.stuckEpisodes
        moodChanges += o.moodChanges
        peeringAlarms += o.peeringAlarms
        bolts += o.bolts
        turn.merge(o.turn)
        bursts += o.bursts
        pauses += o.pauses
        walking += o.walking
        alarms += o.alarms
        steps += o.steps
        digs += o.digs
        metres += o.metres
        forward.merge(o.forward)
        beatHz.merge(o.beatHz)
        pulledIn.merge(o.pulledIn)
        beatTravel.merge(o.beatTravel)
        axisY.merge(o.axisY)
        height.merge(o.height)
        lowTicks += o.lowTicks
        lowLongest.merge(o.lowLongest)
    }
}

/// Everything measured in one scene with one set of options: one run, or all its seeds.
struct Sheet {
    static let species = ["fish", "crab", "jelly", "probe"]
    static let pairs = ["fish-fish", "fish-crab", "fish-jelly", "crab-crab", "crab-jelly", "jelly-jelly", "probe-any"]
    var kinds = [Animals](repeating: Animals(), count: Sheet.species.count)
    var overlap = [Histogram](repeating: Histogram(), count: Sheet.pairs.count)
    var overlapOver = [Int](repeating: 0, count: Sheet.pairs.count)
    var notNumbers = 0
    var ticks = 0
    var siltRaised = 0
    var siltPeak = 0
    var tickTime = Histogram()

    mutating func merge(_ o: Sheet) {
        for i in kinds.indices { kinds[i].merge(o.kinds[i]) }
        for i in overlap.indices {
            overlap[i].merge(o.overlap[i])
            overlapOver[i] += o.overlapOver[i]
        }
        notNumbers += o.notNumbers
        ticks += o.ticks
        siltRaised += o.siltRaised
        siltPeak = max(siltPeak, o.siltPeak)
        tickTime.merge(o.tickTime)
    }

    /// One line a measure: its name and its value, "-" where there was nothing to measure.
    func lines() -> [(String, String)] {
        var out: [(String, String)] = []
        func put(_ name: String, _ v: Double?) { out.append((name, v.map { String(format: "%.4f", $0) } ?? "-")) }
        func put(_ name: String, _ v: Float?) { put(name, v.map(Double.init)) }
        func share(_ n: Int, of all: Int) -> Double? { all > 0 ? Double(n) / Double(all) : nil }
        // how high it keeps, and how long it stays down within its own size of the sand
        func low(_ k: Animals, _ name: String) {
            put("\(name).height.p50", k.height.at(0.5))
            put("\(name).low.share", share(k.lowTicks, of: k.ticks))
            put("\(name).lowStay.max", k.lowLongest.at(1))
            put("\(name).lowStay.p95", k.lowLongest.at(0.95))
        }
        let minutes = Double(ticks) / 3600
        for (i, name) in Sheet.pairs.enumerated() where overlap[i].count > 0 {
            put("overlap.\(name).max", overlap[i].high)
            put("overlap.\(name).p99", overlap[i].at(0.99))
            put("overlap.\(name).over02", share(overlapOver[i], of: overlap[i].count))
        }
        put("nan.count", Double(notNumbers))
        put("silt.raisedPerMin", minutes > 0 ? Double(siltRaised) / minutes : nil)
        put("silt.peak", Double(siltPeak))
        for (i, name) in Sheet.species.enumerated() {
            let k = kinds[i]
            put("\(name).animals", Double(k.animals))
            guard k.ticks > 0 else { continue }
            let perMinute = Double(k.ticks) / 3600
            put("\(name).speed.p50", k.speed.at(0.5))
            put("\(name).speed.p95", k.speed.at(0.95))
            put("\(name).speed.p100", k.speed.at(1))
            put("\(name).jitter.p99", k.jitter.at(0.99))
            put("\(name).inView.share", share(k.inView, of: k.ticks))
            for (what, e) in [("belowFloor", k.below), ("inClam", k.clam), ("pastGlass", k.glass), ("outsideRoom", k.room)]
                where e.seen > 0 {
                put("\(name).\(what).max", e.most)
                put("\(name).\(what).share", share(e.over, of: e.seen))
            }
            put("\(name).travelling.share", share(k.travelling, of: k.ticks))
            put("\(name).stuck.episodes", Double(k.stuckEpisodes))
            put("\(name).stuck.seconds", Double(k.stuckTicks) / 60)
            switch name {
            case "fish":
                put("fish.moodChanges.per10min", Double(k.moodChanges) / perMinute * 10)
                put("fish.alarmsWhilePeering", Double(k.peeringAlarms))
                put("fish.boltWithin1s.share", share(k.bolts, of: k.peeringAlarms))
                put("fish.turnRate.p99", k.turn.at(0.99))
                low(k, name)
            case "crab":
                put("crab.bursts.perMin", Double(k.bursts) / perMinute)
                put("crab.pauses.perMin", Double(k.pauses) / perMinute)
                put("crab.walking.share", share(k.walking, of: k.ticks))
                put("crab.forward.p95", k.forward.at(0.95))
                put("crab.alarms.perMin", Double(k.alarms) / perMinute)
                put("crab.stepCues.perMin", Double(k.steps) / perMinute)
                put("crab.digCues.perMin", Double(k.digs) / perMinute)
                put("crab.stepCues.perMetre", k.metres > 0 ? Double(k.steps) / k.metres : nil)
                put("crab.digCues.perMetre", k.metres > 0 ? Double(k.digs) / k.metres : nil)
            case "jelly":
                put("jelly.beatHz.p05", k.beatHz.at(0.05))
                put("jelly.beatHz.p50", k.beatHz.at(0.5))
                put("jelly.beatHz.p95", k.beatHz.at(0.95))
                put("jelly.pulledIn.p95", k.pulledIn.at(0.95))
                put("jelly.beatTravel.p50", k.beatTravel.at(0.5))
                put("jelly.beatTravel.mean", k.beatTravel.mean)
                put("jelly.axisY.p05", k.axisY.at(0.05))
                put("jelly.height.p05", k.height.at(0.05))
                low(k, name)
            default: break
            }
        }
        put("timing.tick.mean.us", tickTime.mean)
        put("timing.tick.p99.us", tickTime.at(0.99))
        return out.sorted { $0.0 < $1.0 }
    }
}

/// One animal as the run follows it from tick to tick.
private final class Track {
    let kind: Int
    let animal: Creature
    var last = V3.zero, before = V3.zero
    var ticks = 0
    /// where it was each of the last five seconds' ticks, and for how many ticks running it has been on its way
    var trail: [V3] = []
    var onItsWay = 0
    var stuck = false
    var mood = ""
    var heading: Float = 0
    var alarm: Float = 0
    var bursting = false, pausing = false
    /// ticks left for the fish to bolt from an alarm that rose while it was looking at the crab
    var boltLeft = 0
    var beatHz: Float = 0
    var beatAt: V3?
    var lowFor = 0, lowLongest = 0

    init(kind: Int, animal: Creature) {
        self.kind = kind
        self.animal = animal
    }
}

/// A trunk as `Body` has it: a rod from its front to its back, `radius` thick.
private func trunk(_ a: Creature) -> (front: V3, back: V3, radius: Float) {
    let f = norm(a.facing, V3(1, 0, 0)) * a.reach
    return (a.pos + f, a.pos - f, a.radius)
}

/// The nearest points of two segments, either of which may be a single point.
func closest(_ p1: V3, _ q1: V3, _ p2: V3, _ q2: V3) -> (V3, V3) {
    let d1 = q1 - p1, d2 = q2 - p2, r = p1 - p2
    let a = simd_dot(d1, d1), e = simd_dot(d2, d2), f = simd_dot(d2, r)
    let tiny: Float = 1e-8
    if a <= tiny && e <= tiny { return (p1, p2) }
    var s: Float = 0, t: Float = 0
    if a <= tiny {
        t = clamp01(f / e)
    } else {
        let c = simd_dot(d1, r)
        if e <= tiny {
            s = clamp01(-c / a)
        } else {
            let b = simd_dot(d1, d2)
            let den = a * e - b * b
            s = den > tiny ? clamp01((b * f - c * e) / den) : 0
            t = (b * s + f) / e
            if t < 0 {
                t = 0
                s = clamp01(-c / a)
            } else if t > 1 {
                t = 1
                s = clamp01((b - c) / a)
            }
        }
    }
    return (p1 + d1 * s, p2 + d2 * t)
}

private func finite(_ v: V3) -> Bool { v.x.isFinite && v.y.isFinite && v.z.isFinite }

/// The option sets the measures are taken with: as a scene begins, five of each of the three species, and those
/// with nine probes besides.
func metricSets(of kind: SceneKind) -> [(name: String, options: SceneOptions)] {
    let defaults = kind.defaults
    var full = defaults
    full.fish = true
    full.crab = true
    full.jelly = true
    full.fishCount = 5
    full.crabCount = 5
    full.jellyCount = 5
    var crowd = full
    var p = SpeciesOptions()
    p.on = true
    p.count = 9
    crowd.set(p, for: Probe.species)
    return [("defaults", defaults), ("full", full), ("crowd", crowd)]
}

/// One scene with one set of options and one seed, followed tick by tick.
private final class Run {
    static let fish = 0, crab = 1, jelly = 2, probe = 3
    /// which of `Sheet.pairs` two species make, by their places in `Sheet.species`
    static let pair = [0, 1, 2, 6, 1, 3, 4, 6, 2, 4, 5, 6, 6, 6, 6, 6]
    static let onTheirWay: Set<String> = ["cruise", "toRest", "approach", "visit"]
    /// how long on its way with no way made is stuck, and how long a scene settles before it is measured
    static let stuckTicks = 300
    static let warmUp = 60

    let scene: ReefScene
    var sheet = Sheet()
    private var tracks: [Track] = []
    private let tank: (wall: Float, back: Float, front: Float, top: Float)?
    private let clam: (mid: V3, half: V3)?
    private var cuesSeen = 0
    private var siltBefore = 0
    private var notNumbers = 0
    private var peeringAlarms = 0
    private var bolts = 0

    init(_ kind: SceneKind, _ options: SceneOptions, seed: UInt64) {
        guard let layout = Layout(width: 1512, height: 982, charSize: 1) else { fatalError("no layout for 1512x982") }
        scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: seed, kind: kind,
                          density: layout.density, scattered: true)
        scene.showHUD = false
        scene.keepsCues = true
        options.apply(to: scene)
        for _ in 0..<Run.warmUp { scene.advance(1 / 60) }
        for t in scene.troupes {
            let k = Sheet.species.firstIndex(of: t.species.key) ?? Run.probe
            for a in t.active { tracks.append(Track(kind: k, animal: a)) }
            sheet.kinds[k].animals += t.active.count
        }
        let b = scene.place.bounds
        // the glass is a little way beyond where the fish turn
        tank = b.wall.map { ($0, b.zLo - 0.45, b.zHi + 0.4, b.top) }
        clam = (scene.place as? Aquarium)?.clam.map { c in
            let box = c.bounds
            return ((box.lo + box.hi) / 2, (box.hi - box.lo) / 2)
        }
        cuesSeen = scene.cues.count
        siltBefore = scene.siltRaised
    }

    func run(minutes: Int) -> Sheet {
        for _ in 0..<(minutes * 3600) { tick() }
        sheet.notNumbers += notNumbers
        sheet.kinds[Run.fish].peeringAlarms += peeringAlarms
        sheet.kinds[Run.fish].bolts += bolts
        for t in tracks where t.kind == Run.fish || t.kind == Run.jelly {
            sheet.kinds[t.kind].lowLongest.add(Float(t.lowLongest) / 60)
        }
        return sheet
    }

    private func tick() {
        let started = ProcessInfo.processInfo.systemUptime
        scene.advance(1 / 60)
        sheet.tickTime.add(Float((ProcessInfo.processInfo.systemUptime - started) * 1e6))
        sheet.ticks += 1
        scene.place.look(scene.time)

        // the fish that saw an alarm rise: whether they have left off looking at the crab
        for t in tracks where t.boltLeft > 0 {
            if t.animal.mood != "peering" {
                bolts += 1
                t.boltLeft = 0
            } else {
                t.boltLeft -= 1
            }
        }
        for t in tracks { follow(t, &sheet.kinds[t.kind]) }
        overlaps()

        let cues = scene.cues
        while cuesSeen < cues.count {
            if cues[cuesSeen].kind == "step" { sheet.kinds[Run.crab].steps += 1 }
            if cues[cuesSeen].kind == "dig" { sheet.kinds[Run.crab].digs += 1 }
            cuesSeen += 1
        }
        sheet.siltRaised += scene.siltRaised - siltBefore
        siltBefore = scene.siltRaised
        sheet.siltPeak = max(sheet.siltPeak, scene.siltCount)
    }

    private func follow(_ t: Track, _ k: inout Animals) {
        let a = t.animal
        let p = a.pos, size = a.size
        guard finite(p) && finite(a.vel) && finite(a.facing) && size.isFinite && a.radius.isFinite && a.reach.isFinite else {
            notNumbers += 1
            return
        }
        k.ticks += 1
        if t.ticks >= 1 {
            k.speed.add(simd_length(p - t.last) * 60 / size)
            if t.kind == Run.crab { k.metres += Double(simd_length(V3(p.x - t.last.x, 0, p.z - t.last.z))) }
        }
        if t.ticks >= 2 { k.jitter.add(simd_length(p - 2 * t.last + t.before) / size) }

        let cam = scene.place.cam
        if simd_dot(p - cam.pos, cam.fwd) > 0.05 {
            let s = cam.project(p)
            if s.x >= 0, s.y >= 0, s.x < Float(scene.cols), s.y < Float(scene.rows) { k.inView += 1 }
        }
        let (front, back, radius) = trunk(a)
        let seabed = scene.place.seabed
        if t.kind == Run.crab {
            k.below.add(max(seabed.height(p.x, p.z) - p.y, 0))
            let s = scene.room.stand(p, radius: radius)
            k.room.add(simd_length(V3(s.x - p.x, 0, s.z - p.z)))
        } else {
            let under = max(seabed.height(front.x, front.z) - front.y, seabed.height(p.x, p.z) - p.y,
                            seabed.height(back.x, back.z) - back.y) + radius
            k.below.add(max(under, 0))
            k.room.add(simd_length(scene.room.fit(p, radius: radius) - p))
        }
        if let g = tank {
            func past(_ e: V3) -> Float {
                max(abs(e.x) + radius - g.wall, e.z + radius - g.front, g.back - (e.z - radius), e.y + radius - g.top)
            }
            k.glass.add(max(past(front), past(back), 0))
        }
        if let c = clam {
            // in the ellipsoid that fits the box round it at rest, measured along its shortest axis
            var nearest = Float.infinity
            for n in 0...8 { nearest = min(nearest, simd_length((lerp(front, back, Float(n) / 8) - c.mid) / c.half)) }
            k.clam.add(max(min(c.half.x, c.half.y, c.half.z) * (1 - nearest) + radius, 0))
        }

        let mood = a.mood
        let onItsWay: Bool
        switch t.kind {
        case Run.fish:
            onItsWay = Run.onTheirWay.contains(mood)
            if t.ticks >= 1 && mood != t.mood { k.moodChanges += 1 }
            let heading = atan2(a.facing.z, a.facing.x)
            if t.ticks >= 1 { k.turn.add(abs(wrapAngle(heading - t.heading)) * 60) }
            t.heading = heading
        case Run.crab:
            let c = a as? Crab
            let walking = c?.walking ?? false
            onItsWay = walking && a.alarm < 0.3
            if walking { k.walking += 1 }
            let pausing = walking && (c?.pauseLeft ?? 0) > 0, bursting = walking && !pausing
            if t.ticks >= 1 && bursting && !t.bursting { k.bursts += 1 }
            if t.ticks >= 1 && pausing && !t.pausing { k.pauses += 1 }
            t.bursting = bursting
            t.pausing = pausing
            if walking && simd_length(a.vel) > 0.02 { k.forward.add(abs(simd_dot(norm(a.vel), norm(a.facing)))) }
            if t.ticks >= 1 && t.alarm <= 0.5 && a.alarm > 0.5 {
                k.alarms += 1
                alarmed(a)
            }
            t.alarm = a.alarm
        case Run.jelly:
            onItsWay = mood == "swim"
            if let j = a as? Jellyfish {
                if !(j.beatHz.isFinite && j.pulledIn.isFinite) { notNumbers += 1 }
                // a beat begins when the next is decided
                if t.ticks >= 1 && j.beatHz != t.beatHz {
                    k.beatHz.add(j.beatHz)
                    if let was = t.beatAt { k.beatTravel.add(simd_length(p - was) / size) }
                    t.beatAt = p
                }
                t.beatHz = j.beatHz
                k.pulledIn.add(j.pulledIn)
            }
            k.axisY.add(norm(a.facing).y)
        default:
            onItsWay = mood != "rest"
        }
        if t.kind == Run.fish || t.kind == Run.jelly {
            let high = (p.y - seabed.height(p.x, p.z)) / size
            k.height.add(high)
            if high < 1 { k.lowTicks += 1 }
            t.lowFor = high < 1 ? t.lowFor + 1 : 0
            t.lowLongest = max(t.lowLongest, t.lowFor)
        }
        t.mood = mood
        if onItsWay { k.travelling += 1 }

        // on its way for five seconds and no further on than a twentieth of itself
        t.onItsWay = onItsWay ? t.onItsWay + 1 : 0
        if t.trail.isEmpty { t.trail = [V3](repeating: p, count: Run.stuckTicks) }
        let then = t.trail[t.ticks % Run.stuckTicks]
        t.trail[t.ticks % Run.stuckTicks] = p
        let stuck = t.onItsWay >= Run.stuckTicks && t.ticks >= Run.stuckTicks && simd_length(p - then) < 0.05 * size
        if stuck {
            k.stuckTicks += 1
            if !t.stuck { k.stuckEpisodes += 1 }
        }
        t.stuck = stuck
        t.before = t.last
        t.last = p
        t.ticks += 1
    }

    /// A crab's claws have just gone up: every fish looking at it, the nearest crab it has, has a second to bolt.
    private func alarmed(_ crab: Creature) {
        for f in tracks where f.kind == Run.fish && f.boltLeft == 0 && f.animal.mood == "peering" {
            let at = f.animal.pos
            var nearest: Creature?
            for c in tracks where c.kind == Run.crab {
                if nearest == nil || simd_length(c.animal.pos - at) < simd_length(nearest!.pos - at) { nearest = c.animal }
            }
            guard nearest === crab else { continue }
            peeringAlarms += 1
            f.boltLeft = 60
        }
    }

    /// How deep the trunks of each two are in one another: of two that walk, across the floor only.
    private func overlaps() {
        var deepest = [Float](repeating: -1, count: Sheet.pairs.count)
        for i in tracks.indices {
            let a = tracks[i], ta = trunk(a.animal)
            for j in (i + 1)..<tracks.count {
                let b = tracks[j], tb = trunk(b.animal)
                let (pa, pb) = closest(ta.front, ta.back, tb.front, tb.back)
                var gap = pb - pa
                if a.kind == Run.crab && b.kind == Run.crab { gap.y = 0 }
                let depth = ta.radius + tb.radius - simd_length(gap)
                let pair = Run.pair[min(a.kind, 3) * 4 + min(b.kind, 3)]
                deepest[pair] = max(deepest[pair], depth.isNaN ? 1e6 : max(depth, 0))
            }
        }
        for (i, d) in deepest.enumerated() where d >= 0 {
            sheet.overlap[i].add(min(d, 1e6))
            if d > 0.02 { sheet.overlapOver[i] += 1 }
        }
    }
}

/// Every scene with every set of options and every seed, the runs spread over the processors; the report is the same
/// whichever order they end in.
func printMetrics(seeds: Int, minutes: Int, first: UInt64) {
    // n and n + 1 begin the place's dice alike for odd n: every other seed, so that no two do
    let list = (0..<seeds).map { first + 2 * UInt64($0) }
    var combos: [(kind: SceneKind, set: String, options: SceneOptions)] = []
    for kind in [SceneKind.reef, .aquarium, .forest] {
        for s in metricSets(of: kind) { combos.append((kind, s.name, s.options)) }
    }
    let runs = combos.indices.flatMap { c in list.map { (combo: c, seed: $0) } }
    let lock = NSLock()
    var sheets = [Sheet?](repeating: nil, count: runs.count)
    let began = ProcessInfo.processInfo.systemUptime
    DispatchQueue.concurrentPerform(iterations: runs.count) { r in
        let run = runs[r]
        let c = combos[run.combo]
        let sheet = Run(c.kind, c.options, seed: run.seed).run(minutes: minutes)
        lock.lock()
        sheets[r] = sheet
        lock.unlock()
    }
    print("# ascii-reef metrics: seeds \(list.map(String.init).joined(separator: " ")), \(minutes) min each at 60 Hz after 1 s, "
          + "scattered, 1512x982")
    print("# lines named timing.* depend on the machine and the load; metrics-diff leaves them out")
    print("# run: seeds=\(seeds) minutes=\(minutes) first=\(first)")
    for (c, combo) in combos.enumerated() {
        var all = Sheet()
        for (r, run) in runs.enumerated() where run.combo == c { if let s = sheets[r] { all.merge(s) } }
        for (name, value) in all.lines() { print("\(combo.kind.rawValue) \(combo.set) \(name) \(value)") }
    }
    print("# timing.total.seconds \(String(format: "%.1f", ProcessInfo.processInfo.systemUptime - began))")
}
