// Generates underwater-ambient Christmas carol tracks for ASCII Reef's seasonal mode.
// Each track pairs a warm celesta + glass-harp melody over slow holiday chord pads,
// soft underwater ambience, spacious reverb, and gentle sleigh-bell shimmer.
//
//   reef-carols silent-night out.wav
//   reef-carols first-noel out.wav
//   reef-carols what-child out.wav

import Foundation

let SR = 44100.0
let TWO_PI = 2.0 * Double.pi

struct RNG {
    private var s: UInt64
    init(_ seed: UInt64) {
        s = (seed &+ 0x9E37_79B9_7F4A_7C15) | 1
        for _ in 0..<8 { _ = next() }
    }
    mutating func next() -> UInt64 {
        s ^= s >> 12
        s ^= s << 25
        s ^= s >> 27
        return s &* 2_685_821_657_736_338_717
    }
    mutating func uni() -> Double { Double(next() >> 11) / 9_007_199_254_740_992 }
    mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * uni() }
    mutating func int(_ n: Int) -> Int { Int(next() >> 33) % max(n, 1) }
}

final class Bus {
    let count: Int
    var l: [Float]
    var r: [Float]

    init(count: Int) {
        self.count = count
        l = [Float](repeating: 0, count: count)
        r = [Float](repeating: 0, count: count)
    }

    @inline(__always) func add(_ i: Int, _ x: Float, _ pan: Float) {
        guard i >= 0 && i < count else { return }
        let a = (pan + 1) * 0.25 * Float.pi
        l[i] += x * cos(a)
        r[i] += x * sin(a)
    }

    func mix(into o: Bus, gain: Float) {
        for i in 0..<count {
            o.l[i] += l[i] * gain
            o.r[i] += r[i] * gain
        }
    }

    func rms() -> Double {
        var s = 0.0
        for i in 0..<count { s += Double(l[i] * l[i] + r[i] * r[i]) }
        return (s / Double(2 * count)).squareRoot()
    }
}

func hz(_ midi: Double) -> Double { 440.0 * pow(2.0, (midi - 69.0) / 12.0) }

struct Note {
    let beats: Double
    let midi: Double
}

struct ChordBar {
    let beats: Double
    let bass: Double      // root MIDI (in low register ~36..48)
    let voicing: [Double] // upper chord tones (~48..67)
}

struct SongSpec {
    let name: String
    let seed: UInt64
    let bpm: Double           // units per minute (quarter notes for 3/4, eighth notes for 6/8)
    let beatsPerBar: Double
    let transpose: Double
    let pickupBeats: Double
    let melody: [Note]
    let chords: [ChordBar]
    let echoBeats: Double
}

// MARK: - Song definitions (public domain traditional carols)

func silentNightSpec() -> SongSpec {
    let p1: [Note] = [
        Note(beats: 1.5, midi: 67), Note(beats: 0.5, midi: 69), Note(beats: 1.0, midi: 67), Note(beats: 3.0, midi: 64),
        Note(beats: 1.5, midi: 67), Note(beats: 0.5, midi: 69), Note(beats: 1.0, midi: 67), Note(beats: 3.0, midi: 64),
        Note(beats: 2.0, midi: 74), Note(beats: 1.0, midi: 74), Note(beats: 3.0, midi: 71),
        Note(beats: 2.0, midi: 72), Note(beats: 1.0, midi: 72), Note(beats: 3.0, midi: 67),
    ]
    let p2: [Note] = [
        Note(beats: 2.0, midi: 69), Note(beats: 1.0, midi: 69),
        Note(beats: 1.5, midi: 72), Note(beats: 0.5, midi: 71), Note(beats: 1.0, midi: 69),
        Note(beats: 1.5, midi: 67), Note(beats: 0.5, midi: 69), Note(beats: 1.0, midi: 67), Note(beats: 3.0, midi: 64),
    ]
    let p3: [Note] = [
        Note(beats: 2.0, midi: 74), Note(beats: 1.0, midi: 74),
        Note(beats: 1.5, midi: 77), Note(beats: 0.5, midi: 74), Note(beats: 1.0, midi: 71),
        Note(beats: 3.0, midi: 72), Note(beats: 3.0, midi: 76),
        Note(beats: 1.5, midi: 72), Note(beats: 0.5, midi: 67), Note(beats: 1.0, midi: 64),
        Note(beats: 1.5, midi: 67), Note(beats: 0.5, midi: 65), Note(beats: 1.0, midi: 62),
        Note(beats: 6.0, midi: 60),
    ]
    // Lush, consonant holiday voicings in C (transposed -2 -> Bb major)
    let Cmaj  = ChordBar(beats: 3, bass: 36, voicing: [48, 52, 55, 62]) // Cadd9
    let Cwarm = ChordBar(beats: 3, bass: 36, voicing: [48, 55, 60, 64]) // C
    let G7    = ChordBar(beats: 3, bass: 43, voicing: [50, 55, 59, 62]) // G
    let Gdom  = ChordBar(beats: 3, bass: 43, voicing: [50, 53, 59, 62]) // G7
    let Fmaj  = ChordBar(beats: 3, bass: 41, voicing: [48, 53, 57, 60]) // F
    let Fadd9 = ChordBar(beats: 3, bass: 41, voicing: [48, 55, 57, 60]) // Fadd9
    let chords: [ChordBar] = [
        Cmaj, Cwarm, Cmaj, Cwarm,       // 1-4: Silent night, holy night
        G7, G7, Cmaj, Cwarm,            // 5-8: All is calm, all is bright
        Fmaj, Fadd9, Cmaj, Cwarm,       // 9-12: Round yon Virgin Mother and Child
        Fmaj, Fadd9, Cmaj, Cwarm,       // 13-16: Holy Infant so tender and mild
        G7, Gdom, Cwarm, Cmaj,          // 17-20: Sleep in heavenly peace
        Cwarm, Gdom, Cmaj, Cwarm,       // 21-24: Sleep in heavenly peace
    ]
    return SongSpec(
        name: "silent-night", seed: 20261224,
        bpm: 64.0, beatsPerBar: 3.0, transpose: -2.0,
        pickupBeats: 0.0,
        melody: p1 + p2 + p2 + p3,
        chords: chords,
        echoBeats: 0.5
    )
}

func firstNoelSpec() -> SongSpec {
    let pickup: [Note] = [Note(beats: 0.5, midi: 64), Note(beats: 0.5, midi: 62)]
    let verseBody: [Note] = [
        Note(beats: 1.5, midi: 60), Note(beats: 0.5, midi: 62), Note(beats: 0.5, midi: 64), Note(beats: 0.5, midi: 65),
        Note(beats: 2.0, midi: 67), Note(beats: 0.5, midi: 69), Note(beats: 0.5, midi: 71),
        Note(beats: 1.0, midi: 72), Note(beats: 1.0, midi: 71), Note(beats: 1.0, midi: 69),
        Note(beats: 2.0, midi: 67), Note(beats: 0.5, midi: 69), Note(beats: 0.5, midi: 71),
        Note(beats: 1.0, midi: 72), Note(beats: 1.0, midi: 71), Note(beats: 1.0, midi: 69),
        Note(beats: 1.0, midi: 67), Note(beats: 1.0, midi: 69), Note(beats: 1.0, midi: 71),
        Note(beats: 1.0, midi: 72), Note(beats: 1.0, midi: 67), Note(beats: 1.0, midi: 65),
        Note(beats: 2.0, midi: 64),
    ]
    let refrainBody: [Note] = [
        Note(beats: 1.5, midi: 60), Note(beats: 0.5, midi: 62), Note(beats: 0.5, midi: 64), Note(beats: 0.5, midi: 65),
        Note(beats: 2.0, midi: 67), Note(beats: 0.5, midi: 72), Note(beats: 0.5, midi: 71),
        Note(beats: 2.0, midi: 69), Note(beats: 1.0, midi: 69),
        Note(beats: 3.0, midi: 67),
        Note(beats: 1.0, midi: 72), Note(beats: 1.0, midi: 71), Note(beats: 1.0, midi: 69),
        Note(beats: 1.0, midi: 67), Note(beats: 1.0, midi: 69), Note(beats: 1.0, midi: 71),
        Note(beats: 1.0, midi: 72), Note(beats: 1.0, midi: 67), Note(beats: 1.0, midi: 65),
        Note(beats: 3.0, midi: 64),
    ]
    let melody = pickup + verseBody + pickup + verseBody + pickup + refrainBody

    let Cmaj  = ChordBar(beats: 3, bass: 36, voicing: [48, 52, 55, 62]) // Cadd9
    let G_B   = ChordBar(beats: 3, bass: 35, voicing: [50, 55, 59, 62]) // G/B
    let Am7   = ChordBar(beats: 3, bass: 45, voicing: [48, 52, 55, 60]) // Am7
    let Em7   = ChordBar(beats: 3, bass: 40, voicing: [47, 50, 55, 59]) // Em7
    let Fmaj  = ChordBar(beats: 3, bass: 41, voicing: [48, 53, 57, 60]) // F
    let G6    = ChordBar(beats: 3, bass: 43, voicing: [50, 55, 59, 62]) // G
    let Dm7   = ChordBar(beats: 3, bass: 38, voicing: [48, 53, 57, 62]) // Dm7
    let Cend  = ChordBar(beats: 3, bass: 36, voicing: [48, 52, 55, 60]) // C

    let verseChords = [Cmaj, G_B, Am7, Em7, Fmaj, G6, Dm7, Cend]
    let refrainChords = [Cmaj, G_B, Fmaj, Cmaj, Am7, G6, Dm7, Cend]
    return SongSpec(
        name: "first-noel", seed: 20261225,
        bpm: 72.0, beatsPerBar: 3.0, transpose: 2.0,
        pickupBeats: 1.0,
        melody: melody,
        chords: verseChords + verseChords + refrainChords,
        echoBeats: 0.5
    )
}

func whatChildSpec() -> SongSpec {
    let pickup: [Note] = [Note(beats: 1.0, midi: 69)]
    let A: [Note] = [
        Note(beats: 2.0, midi: 72), Note(beats: 1.0, midi: 74),
        Note(beats: 1.5, midi: 76), Note(beats: 0.5, midi: 77), Note(beats: 1.0, midi: 76),
        Note(beats: 2.0, midi: 74), Note(beats: 1.0, midi: 71),
        Note(beats: 1.5, midi: 67), Note(beats: 0.5, midi: 69), Note(beats: 1.0, midi: 71),
    ]
    let B: [Note] = [
        Note(beats: 2.0, midi: 72), Note(beats: 1.0, midi: 69),
        Note(beats: 1.5, midi: 69), Note(beats: 0.5, midi: 68), Note(beats: 1.0, midi: 69),
        Note(beats: 2.0, midi: 71), Note(beats: 1.0, midi: 68),
        Note(beats: 2.0, midi: 64), Note(beats: 1.0, midi: 69),
    ]
    let C: [Note] = [
        Note(beats: 1.5, midi: 72), Note(beats: 0.5, midi: 71), Note(beats: 1.0, midi: 69),
        Note(beats: 1.5, midi: 68), Note(beats: 0.5, midi: 66), Note(beats: 1.0, midi: 68),
        Note(beats: 6.0, midi: 69),
    ]
    let D: [Note] = [
        Note(beats: 3.0, midi: 79),
        Note(beats: 1.5, midi: 79), Note(beats: 0.5, midi: 78), Note(beats: 1.0, midi: 76),
        Note(beats: 2.0, midi: 74), Note(beats: 1.0, midi: 71),
        Note(beats: 1.5, midi: 67), Note(beats: 0.5, midi: 69), Note(beats: 1.0, midi: 71),
    ]
    let E: [Note] = [
        Note(beats: 2.0, midi: 72), Note(beats: 1.0, midi: 69),
        Note(beats: 1.5, midi: 69), Note(beats: 0.5, midi: 68), Note(beats: 1.0, midi: 69),
        Note(beats: 2.0, midi: 71), Note(beats: 1.0, midi: 68),
        Note(beats: 3.0, midi: 64),
    ]
    let melody = pickup + A + B + A + C + D + E + D + C

    // In A minor (transposed -7 -> D minor, matching ASCII Reef's native key!)
    let Am9  = ChordBar(beats: 6, bass: 45, voicing: [52, 57, 60, 64]) // Am
    let G6   = ChordBar(beats: 6, bass: 43, voicing: [50, 55, 59, 62]) // G
    let Emaj = ChordBar(beats: 6, bass: 40, voicing: [52, 56, 59, 64]) // E
    let Am3  = ChordBar(beats: 3, bass: 45, voicing: [52, 57, 60, 64])
    let E3   = ChordBar(beats: 3, bass: 40, voicing: [52, 56, 59, 64])
    let C3   = ChordBar(beats: 3, bass: 48, voicing: [52, 55, 60, 64])
    let Em3  = ChordBar(beats: 3, bass: 40, voicing: [52, 55, 59, 64])

    let chords: [ChordBar] = [
        Am9, G6, Am9, Emaj,         // A + B
        Am9, G6, Am3, E3, Am9,      // A + C
        C3, Em3, G6, Am9, Emaj,     // D + E
        C3, Em3, G6, Am3, E3, Am9,  // D + C
    ]
    return SongSpec(
        name: "what-child", seed: 20261226,
        bpm: 126.0, beatsPerBar: 6.0, transpose: -7.0,
        pickupBeats: 1.0,
        melody: melody,
        chords: chords,
        echoBeats: 1.5
    )
}

// MARK: - Synthesis engine

func synthesize(_ spec: SongSpec, to path: String) {
    var rng = RNG(spec.seed)
    let secPerBeat = 60.0 / spec.bpm
    let barBeats = spec.beatsPerBar

    // Form: 2-bar intro pad -> pass 1 -> 2-bar breathing interlude -> pass 2 (richer harp/sparkle) -> 4-bar outro
    let introBeats = barBeats * 2.0
    let chordTotalBeats = spec.chords.reduce(0.0) { $0 + $1.beats }
    let gapBeats = barBeats * 2.0
    let outroBeats = barBeats * 4.0

    let pass1Bar0 = introBeats
    let pass2Bar0 = pass1Bar0 + chordTotalBeats + gapBeats
    let totalBeats = pass2Bar0 + chordTotalBeats + outroBeats
    let totalSec = totalBeats * secPerBeat + 6.0 // tail room for reverb
    let N = Int(ceil(totalSec * SR))

    let pads = Bus(count: N)
    let bass = Bus(count: N)
    let melodyBus = Bus(count: N)
    let glassHarp = Bus(count: N)
    let arpeggio = Bus(count: N)
    let water = Bus(count: N)
    let bubbles = Bus(count: N)
    let shimmer = Bus(count: N)

    // --- Helper voices ---

    func addPadChord(startBeat: Double, durBeats: Double, bar: ChordBar, gainScale: Double) {
        let start = startBeat * secPerBeat
        let hold = max(0.2, durBeats * secPerBeat - 0.6)
        let attack = 1.2
        let release = 2.6
        let total = attack + hold + release
        let count = Int(total * SR)
        let i0 = Int(start * SR)

        // Pure warm root bass below ~150 Hz
        do {
            let f0 = hz(bar.bass + spec.transpose)
            let dph = TWO_PI * f0 / SR
            var ph = rng.range(0, TWO_PI)
            for n in 0..<count {
                let t = Double(n) / SR
                let env: Double
                if t < attack {
                    let x = sin(0.5 * Double.pi * t / attack); env = x * x
                } else if t < attack + hold {
                    env = 1.0
                } else {
                    let x = cos(0.5 * Double.pi * (t - attack - hold) / release); env = x * x
                }
                let s = sin(ph) * 0.72 + sin(2.0 * ph) * 0.20
                bass.add(i0 + n, Float(s * env * 0.34 * gainScale), 0.0)
                ph += dph
                if ph > TWO_PI { ph -= TWO_PI }
            }
        }

        // Lush detuned upper pad voices
        for (k, rawMidi) in bar.voicing.enumerated() {
            let midi = rawMidi + spec.transpose
            let f0 = hz(midi)
            let voiceGain = (0.28 - 0.025 * Double(k)) * gainScale
            let bright = max(0.0, min(1.0, (74.0 - midi) / 36.0))
            let harm: [Double] = [1.0, 0.34 * bright, 0.16 * bright, 0.06 * bright]
            for osc in 0..<3 {
                let cents = (Double(osc) - 1.0) * 5.0 + rng.range(-1.4, 1.4)
                let f = f0 * pow(2.0, cents / 1200.0)
                let pan = Float((Double(osc) - 1.0) * 0.52 + rng.range(-0.18, 0.18))
                var ph = rng.range(0, TWO_PI)
                let dph = TWO_PI * f / SR
                let lfoF = rng.range(0.08, 0.18), lfoP = rng.range(0, TWO_PI)
                let stagger = Double(k) * 0.09
                let iStart = i0 + Int(stagger * SR)
                for n in 0..<count {
                    let t = Double(n) / SR
                    let env: Double
                    if t < attack {
                        let x = sin(0.5 * Double.pi * t / attack); env = x * x
                    } else if t < attack + hold {
                        env = 1.0
                    } else {
                        let x = cos(0.5 * Double.pi * (t - attack - hold) / release); env = x * x
                    }
                    let mod = 0.84 + 0.16 * sin(TWO_PI * lfoF * t + lfoP)
                    var s = 0.0
                    for (h, a) in harm.enumerated() where a > 0.001 {
                        s += a * sin(ph * Double(h + 1))
                    }
                    pads.add(iStart + n, Float(s * env * mod * voiceGain / 3.0), pan)
                    ph += dph
                    if ph > TWO_PI { ph -= TWO_PI }
                }
            }
        }
    }

    func addCelesta(at sec: Double, midi: Double, durSec: Double, vel: Double, pan: Double, into target: Bus) {
        let f = hz(midi)
        // Shorten decay slightly on fast/passing notes so consecutive half-step phrases stay clear
        let decayScale = min(1.0, max(0.55, durSec / 1.35))
        let dur = max(2.2, min(6.5, durSec + 2.4 * decayScale))
        let count = Int(dur * SR)
        let i0 = Int(sec * SR)
        // Crisp musical celesta spectrum, zero start phase for clean attack
        let parts: [(ratio: Double, amp: Double, tau: Double)] = [
            (1.0,    1.00, 1.85 * decayScale),
            (1.0015, 0.50, 1.65 * decayScale),
            (2.0,    0.22, 0.85 * decayScale),
            (4.0,    0.10, 0.32 * decayScale),
            (5.4,    0.035, 0.055),
        ]
        for n in 0..<count {
            let t = Double(n) / SR
            let attack = t < 0.006 ? 0.5 - 0.5 * cos(Double.pi * t / 0.006) : 1.0
            var s = 0.0
            for p in parts {
                s += p.amp * exp(-t / p.tau) * sin(TWO_PI * f * p.ratio * t)
            }
            let tail = t > dur - 0.6 ? max(0.0, (dur - t) / 0.6) : 1.0
            target.add(i0 + n, Float(s * attack * tail * vel * 0.42), Float(pan))
        }
    }

    func addGlassHarp(at sec: Double, midi: Double, durSec: Double, vel: Double, pan: Double) {
        let f = hz(midi)
        let attack = 0.25
        let release = min(1.8, max(0.8, durSec * 0.6))
        let total = max(attack + 0.15, durSec + release)
        let count = Int(total * SR)
        let i0 = Int(sec * SR)
        let hold = max(0.0, durSec - attack)
        let vibF = rng.range(3.8, 4.6)
        var ph = 0.0
        for n in 0..<count {
            let t = Double(n) / SR
            let env: Double
            if t < attack {
                let x = sin(0.5 * Double.pi * t / attack); env = x * x
            } else if t < attack + hold {
                env = 1.0
            } else {
                let x = cos(0.5 * Double.pi * min(1.0, (t - attack - hold) / release)); env = x * x
            }
            let vib = 1.0 + 0.0022 * sin(TWO_PI * vibF * t) * min(1.0, t / 0.6)
            ph += TWO_PI * f * vib / SR
            let s = sin(ph) + 0.12 * sin(2.0 * ph)
            glassHarp.add(i0 + n, Float(s * env * vel * 0.24), Float(pan))
        }
    }

    func addSleighGrain(at sec: Double, gain: Double, pan: Double) {
        let dur = 0.28
        let count = Int(dur * SR)
        let i0 = Int(sec * SR)
        // Resonant shimmer around 5.6 - 7.8 kHz
        let freqs = [5620.0, 6340.0, 7110.0, 7790.0]
        let phases = freqs.map { _ in rng.range(0, TWO_PI) }
        for n in 0..<count {
            let t = Double(n) / SR
            let env = (t < 0.012 ? t / 0.012 : 1.0) * exp(-t / 0.065)
            var s = 0.0
            for (k, f) in freqs.enumerated() {
                s += sin(TWO_PI * f * t + phases[k]) * (0.25 + 0.15 * rng.range(-1, 1))
            }
            shimmer.add(i0 + n, Float(s * env * gain), Float(pan))
        }
    }

    // --- Lay out intro, passes, interlude, outro ---

    let tonic = spec.chords[0]
    let outroChord = spec.chords.last ?? tonic
    addPadChord(startBeat: 0.0, durBeats: introBeats, bar: tonic, gainScale: 0.85)
    addPadChord(startBeat: pass1Bar0 + chordTotalBeats, durBeats: gapBeats, bar: outroChord, gainScale: 0.80)
    addPadChord(startBeat: pass2Bar0 + chordTotalBeats, durBeats: outroBeats, bar: outroChord, gainScale: 0.90)

    // Delicate intro sparkle (tonic fifth & octave)
    for k in 0..<3 {
        let beat = 0.75 + Double(k) * (barBeats * 0.5)
        let m = tonic.voicing[min(k + 1, tonic.voicing.count - 1)] + spec.transpose + 12.0
        addCelesta(at: beat * secPerBeat, midi: m, durSec: 2.2, vel: 0.36 + 0.06 * Double(k), pan: -0.25 + 0.25 * Double(k), into: arpeggio)
    }

    func renderPass(bar0: Double, isSecond: Bool) {
        // 1. Chords + gentle bar-1 shimmer + optional second-pass harp arpeggio
        var curBeat = bar0
        for (idx, bar) in spec.chords.enumerated() {
            addPadChord(startBeat: curBeat, durBeats: bar.beats, bar: bar, gainScale: isSecond ? 1.05 : 0.95)

            // Gentle sleigh-bell dust on beat 1 of every other bar
            if idx % 2 == 0 {
                let baseSec = curBeat * secPerBeat
                for g in 0..<4 {
                    addSleighGrain(
                        at: baseSec + Double(g) * 0.055 + rng.range(-0.008, 0.008),
                        gain: (isSecond ? 0.009 : 0.0065) * (1.0 - 0.18 * Double(g)),
                        pan: rng.range(-0.55, 0.55)
                    )
                }
            }

            // Second pass adds soft underwater harp/celesta arpeggio beneath the melody
            if isSecond {
                let step = spec.beatsPerBar == 6.0 ? 1.5 : 1.0
                var b = 0.0
                var noteIdx = 0
                while b < bar.beats - 0.01 {
                    let raw = bar.voicing[noteIdx % bar.voicing.count]
                    let m = raw + spec.transpose + (noteIdx % 2 == 0 ? 0.0 : 12.0)
                    let tSec = (curBeat + b) * secPerBeat + rng.range(-0.010, 0.010)
                    let pan = (noteIdx % 2 == 0 ? -0.38 : 0.38) + rng.range(-0.08, 0.08)
                    addCelesta(at: tSec, midi: m, durSec: step * secPerBeat, vel: 0.24 * rng.range(0.88, 1.12), pan: pan, into: arpeggio)
                    b += step
                    noteIdx += 1
                }
            }
            curBeat += bar.beats
        }

        // 2. Melody (octave up on celesta + warm glass-harp octave below)
        var mBeat = bar0 - spec.pickupBeats
        for (idx, note) in spec.melody.enumerated() {
            let tSec = max(0.0, mBeat * secPerBeat + rng.range(-0.012, 0.012))
            let durSec = note.beats * secPerBeat
            let transposed = note.midi + spec.transpose
            // Slight phrase contour: longer notes sing a touch fuller
            let emphasis = note.beats >= 2.0 ? 1.08 : (note.beats <= 0.5 ? 0.86 : 0.98)
            let vel = emphasis * rng.range(0.90, 1.10) * (isSecond ? 1.04 : 0.96)
            let pan = 0.22 * sin(Double(idx) * 0.45) + rng.range(-0.06, 0.06)

            addCelesta(at: tSec, midi: transposed + 12.0, durSec: durSec, vel: vel, pan: pan, into: melodyBus)
            addGlassHarp(at: tSec, midi: transposed, durSec: durSec, vel: vel * (isSecond ? 1.08 : 0.92), pan: -pan * 0.7)
            mBeat += note.beats
        }
    }

    renderPass(bar0: pass1Bar0, isSecond: false)
    renderPass(bar0: pass2Bar0, isSecond: true)

    // Final quiet tonic chime on outro
    let endChimeSec = (pass2Bar0 + chordTotalBeats + barBeats * 0.5) * secPerBeat
    addCelesta(at: endChimeSec, midi: tonic.voicing[0] + spec.transpose + 24.0, durSec: 5.0, vel: 0.42, pan: 0.1, into: arpeggio)

    // --- Underwater ambient bed (water + sparse soft bubbles) ---
    do {
        var bl = 0.0, br = 0.0, bl2 = 0.0, br2 = 0.0
        var hl1 = 0.0, hl2 = 0.0, hr1 = 0.0, hr2 = 0.0
        let kLow = 1.0 - exp(-TWO_PI * 220.0 / SR)
        for i in 0..<N {
            let t = Double(i) / SR
            let nl = rng.range(-1, 1), nr = rng.range(-1, 1)
            bl += kLow * (nl - bl); bl2 += kLow * (bl - bl2)
            br += kLow * (nr - br); br2 += kLow * (br - br2)
            let fc = 780.0 + 260.0 * sin(TWO_PI * t / 48.0)
            let f = 2.0 * sin(Double.pi * fc / SR)
            let hpL = nl - hl2 - 0.9 * hl1; hl1 += f * hpL; hl2 += f * hl1
            let hpR = nr - hr2 - 0.9 * hr1; hr1 += f * hpR; hr2 += f * hr1
            let rumble = 0.78 + 0.22 * sin(TWO_PI * t / 24.0)
            water.l[i] = Float(bl2 * 0.9 * rumble + hl1 * 0.08)
            water.r[i] = Float(br2 * 0.9 * rumble + hr1 * 0.08)
        }

        var t = 4.0
        while t < totalSec - 5.0 {
            let pan = rng.range(-0.75, 0.75)
            let big = rng.range(0, 1)
            var at = t
            for _ in 0..<(2 + rng.int(5)) {
                let f0 = rng.range(520, 920) + 600 * rng.uni() * (1 - big)
                let tau = rng.range(0.012, 0.026) * (0.6 + 0.7 * big)
                let rise = rng.range(0.12, 0.28)
                let amp = rng.range(0.15, 0.42)
                let count = Int(tau * 7.0 * SR)
                let i0 = Int(at * SR)
                var ph = 0.0
                for n in 0..<count {
                    let x = Double(n) / SR
                    let f = f0 * (1.0 + rise * x / (tau * 4.0))
                    ph += TWO_PI * f / SR
                    let att = min(1.0, x / 0.002)
                    bubbles.add(i0 + n, Float(sin(ph) * exp(-x / tau) * att * amp), Float(pan))
                }
                at += rng.range(0.04, 0.22)
            }
            t += rng.range(10.0, 20.0)
        }
    }

    // --- Filtering: keep pads clean above 160 Hz and warm below 1800 Hz ---
    let padsFiltered = Bus(count: N)
    do {
        var lpL1 = 0.0, lpL2 = 0.0, lpR1 = 0.0, lpR2 = 0.0
        var hpL = 0.0, hpR = 0.0
        let kHP = 1.0 - exp(-TWO_PI * 160.0 / SR)
        for i in 0..<N {
            let t = Double(i) / SR
            let cut = 1450.0 + 380.0 * sin(TWO_PI * t / 36.0)
            let kLP = 1.0 - exp(-TWO_PI * cut / SR)
            lpL1 += kLP * (Double(pads.l[i]) - lpL1); lpL2 += kLP * (lpL1 - lpL2)
            lpR1 += kLP * (Double(pads.r[i]) - lpR1); lpR2 += kLP * (lpR1 - lpR2)
            hpL += kHP * (lpL2 - hpL)
            hpR += kHP * (lpR2 - hpR)
            padsFiltered.l[i] = Float(lpL2 - hpL)
            padsFiltered.r[i] = Float(lpR2 - hpR)
        }
    }

    // Keep bass strictly warm below 180 Hz
    let bassLP = Bus(count: N)
    do {
        var l1 = 0.0, l2 = 0.0
        let k = 1.0 - exp(-TWO_PI * 170.0 / SR)
        for i in 0..<N {
            l1 += k * (Double(bass.l[i]) - l1)
            l2 += k * (l1 - l2)
            bassLP.l[i] = Float(l2)
            bassLP.r[i] = Float(l2)
        }
    }

    // --- Ping-pong echo on celesta melody (half beat, feedback 0.30) ---
    let melodyEcho = Bus(count: N)
    do {
        let d = max(1, Int(spec.echoBeats * secPerBeat * SR))
        var bufL = [Float](repeating: 0, count: d), bufR = [Float](repeating: 0, count: d)
        var w = 0
        var lpL: Float = 0, lpR: Float = 0
        for i in 0..<N {
            let inL = melodyBus.l[i], inR = melodyBus.r[i]
            let outL = bufL[w], outR = bufR[w]
            lpL += 0.32 * (outL - lpL)
            lpR += 0.32 * (outR - lpR)
            bufL[w] = inR * 0.42 + lpR * 0.30
            bufR[w] = inL * 0.42 + lpL * 0.30
            w = (w + 1) % d
            melodyEcho.l[i] = inL + outL * 0.65
            melodyEcho.r[i] = inR + outR * 0.65
        }
    }

    // --- Householder FDN Reverb (RT60 = 3.8s for harmonic clarity) ---
    func reverb(_ send: Bus) -> Bus {
        let out = Bus(count: N)
        let lens = [1931, 2237, 2551, 2857, 3169, 3491, 3823, 4153]
        let rt60 = 3.8
        let gains = lens.map { Float(pow(10.0, -3.0 * Double($0) / (rt60 * SR))) }
        var lines = lens.map { [Float](repeating: 0, count: $0) }
        var idx = [Int](repeating: 0, count: 8)
        var damp = [Float](repeating: 0, count: 8)
        let dampK: Float = 0.35

        let apLens = [347, 113, 241, 167]
        var ap = apLens.map { [Float](repeating: 0, count: $0) }
        var apIdx = [Int](repeating: 0, count: 4)
        @inline(__always) func allpass(_ k: Int, _ x: Float) -> Float {
            let d = ap[k][apIdx[k]]
            let y = d - 0.58 * x
            ap[k][apIdx[k]] = x + 0.58 * y
            apIdx[k] = (apIdx[k] + 1) % apLens[k]
            return y
        }

        let pre = Int(0.032 * SR)
        var preL = [Float](repeating: 0, count: pre), preR = [Float](repeating: 0, count: pre)
        var pw = 0
        var v = [Float](repeating: 0, count: 8)

        for i in 0..<N {
            let dl = preL[pw], dr = preR[pw]
            preL[pw] = send.l[i]
            preR[pw] = send.r[i]
            pw = (pw + 1) % pre
            let inL = allpass(1, allpass(0, dl))
            let inR = allpass(3, allpass(2, dr))

            var sum: Float = 0
            for k in 0..<8 {
                let x = lines[k][idx[k]]
                damp[k] += dampK * (x - damp[k])
                v[k] = damp[k]
                sum += v[k]
            }
            let h = sum * 0.25
            var oL: Float = 0, oR: Float = 0
            for k in 0..<8 {
                let fb = (v[k] - h) * gains[k]
                lines[k][idx[k]] = fb + (k & 1 == 0 ? inL : inR)
                idx[k] = (idx[k] + 1) % lens[k]
                if k & 1 == 0 { oL += v[k] } else { oR += v[k] }
            }
            out.l[i] = oL * 0.28
            out.r[i] = oR * 0.28
        }
        return out
    }

    // Normalize stems to known relative targets before mixing so every carol balances consistently
    func scaleTo(_ b: Bus, targetDB: Double) -> Float {
        let cur = b.rms()
        guard cur > 1e-9 else { return 0 }
        return Float(pow(10.0, targetDB / 20.0) / cur)
    }

    let send = Bus(count: N)
    padsFiltered.mix(into: send, gain: scaleTo(padsFiltered, targetDB: -28.0) * 0.40)
    melodyEcho.mix(into: send, gain: scaleTo(melodyEcho, targetDB: -23.0) * 0.55)
    glassHarp.mix(into: send, gain: scaleTo(glassHarp, targetDB: -29.0) * 0.45)
    arpeggio.mix(into: send, gain: scaleTo(arpeggio, targetDB: -31.0) * 0.55)
    bubbles.mix(into: send, gain: scaleTo(bubbles, targetDB: -38.0) * 0.35)
    let wet = reverb(send)

    let master = Bus(count: N)
    padsFiltered.mix(into: master, gain: scaleTo(padsFiltered, targetDB: -26.5))
    bassLP.mix(into: master, gain: scaleTo(bassLP, targetDB: -28.5))
    melodyEcho.mix(into: master, gain: scaleTo(melodyEcho, targetDB: -22.5))
    glassHarp.mix(into: master, gain: scaleTo(glassHarp, targetDB: -28.5))
    arpeggio.mix(into: master, gain: scaleTo(arpeggio, targetDB: -31.5))
    water.mix(into: master, gain: scaleTo(water, targetDB: -36.5))
    bubbles.mix(into: master, gain: scaleTo(bubbles, targetDB: -40.0))
    wet.mix(into: master, gain: scaleTo(wet, targetDB: -26.0))

    // Underwater warmth: gentle 6.5 kHz low-pass + 40 Hz sub-sonic high-pass
    do {
        var l1 = 0.0, l2 = 0.0, r1 = 0.0, r2 = 0.0
        var hl = 0.0, hr = 0.0
        let kLP = 1.0 - exp(-TWO_PI * 6500.0 / SR)
        let kHP = 1.0 - exp(-TWO_PI * 40.0 / SR)
        for i in 0..<N {
            let sl = Double(master.l[i]), sr = Double(master.r[i])
            l1 += kLP * (sl - l1); l2 += kLP * (l1 - l2)
            r1 += kLP * (sr - r1); r2 += kLP * (r1 - r2)
            hl += kHP * (l2 - hl); hr += kHP * (r2 - hr)
            master.l[i] = Float(l2 - hl)
            master.r[i] = Float(r2 - hr)
        }
    }

    // Add delicate sleigh-bell shimmer AFTER master low-pass (~ -48 dB RMS so >5 kHz stays gentle)
    shimmer.mix(into: master, gain: scaleTo(shimmer, targetDB: -48.0))

    // Gentle fade-in (1.6 s) and fade-out (3.0 s) so 6 s crossfades stay warm without an energy dip
    let fadeInN = Int(1.6 * SR)
    let fadeOutN = Int(3.0 * SR)
    for i in 0..<min(fadeInN, N) {
        let x = sin(0.5 * Double.pi * Double(i) / Double(fadeInN))
        let e = Float(x * x)
        master.l[i] *= e; master.r[i] *= e
    }
    for i in 0..<min(fadeOutN, N) {
        let idx = N - 1 - i
        let x = sin(0.5 * Double.pi * Double(i) / Double(fadeOutN))
        let e = Float(x * x)
        master.l[idx] *= e; master.r[idx] *= e
    }

    // Master to -22 dB RMS with soft knee (aligns integrated LUFS with ambient.m4a's -19.5 LUFS)
    let rmsBefore = master.rms()
    let g = Float(pow(10.0, -22.0 / 20.0) / max(rmsBefore, 1e-9))
    @inline(__always) func soft(_ x: Float) -> Float {
        let a = abs(x)
        if a <= 0.5 { return x }
        let y = 0.5 + 0.208 * tanh((a - 0.5) / 0.208)
        return x < 0 ? -y : y
    }
    var clipped = 0
    var peak: Float = 0
    for i in 0..<N {
        let a = master.l[i] * g, b = master.r[i] * g
        if abs(a) > 0.5 || abs(b) > 0.5 { clipped += 1 }
        master.l[i] = soft(a)
        master.r[i] = soft(b)
        peak = max(peak, max(abs(master.l[i]), abs(master.r[i])))
    }

    FileHandle.standardError.write(String(
        format: "%@: %.1f s, master RMS %.1f dB, peak %.1f dB, knee %.3f%%\n",
        spec.name, totalSec, 20 * log10(max(master.rms(), 1e-9)), 20 * log10(Double(max(peak, 1e-9))),
        100.0 * Double(clipped) / Double(N)
    ).data(using: .utf8)!)

    // Write 16-bit stereo WAV with triangular dither
    var data = Data(capacity: 44 + N * 4)
    func put32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
    func put16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
    data.append(contentsOf: Array("RIFF".utf8))
    put32(UInt32(36 + N * 4))
    data.append(contentsOf: Array("WAVEfmt ".utf8))
    put32(16); put16(1); put16(2)
    put32(UInt32(SR)); put32(UInt32(SR) * 4); put16(4); put16(16)
    data.append(contentsOf: Array("data".utf8))
    put32(UInt32(N * 4))
    var pcm = [Int16](repeating: 0, count: N * 2)
    for i in 0..<N {
        let dl = Float(rng.uni() - rng.uni()), dr = Float(rng.uni() - rng.uni())
        pcm[2 * i]     = Int16(max(-32768, min(32767, (master.l[i] * 32767 + dl).rounded())))
        pcm[2 * i + 1] = Int16(max(-32768, min(32767, (master.r[i] * 32767 + dr).rounded())))
    }
    pcm.withUnsafeBytes { data.append(contentsOf: $0) }
    try! data.write(to: URL(fileURLWithPath: path))
}

let args = Array(CommandLine.arguments.dropFirst())
guard args.count >= 2 else {
    FileHandle.standardError.write("usage: reef-carols <silent-night|first-noel|what-child> <out.wav>\n".data(using: .utf8)!)
    exit(2)
}

let spec: SongSpec
switch args[0] {
case "silent-night": spec = silentNightSpec()
case "first-noel":   spec = firstNoelSpec()
case "what-child":   spec = whatChildSpec()
default:
    FileHandle.standardError.write("unknown carol: \(args[0])\n".data(using: .utf8)!)
    exit(2)
}
synthesize(spec, to: args[1])
