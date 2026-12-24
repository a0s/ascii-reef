// Renders frames of the scene off screen: a PNG to look at, or plain text.
//
//   reef-render [--size 1512x982] [--scale 2] [--times 5,12,30] [--seed 7]
//               [--out frame.png] [--text] [--no-hud] [--lowest 0] [--no-fish] [--no-crab] [--char-size 1]
//               [--outlined] [--still]       the crab's legs outlined and filled, not strokes; the crab without its restless fits
//               [--no-jelly] [--jellies 1..9] [--jelly-size 0] [--jelly-spread 0] [--tentacles 0] [--arms 0] [--weight 0]
//               [--crabs 1..9] [--crab-spread 0] [--spread 0]   how many crabs and how far from one size; --spread: every other spread at once
//               [--scatter]                  the fish and the crab begin anywhere, as they do in the saver
//               [--hide anemone,fans,stones,grass,clam,kelp]   leave these out of the scene
//               [--drift 0..10]              the OLED drift: how many characters the eye flies either way
//               [--defaults]                 everyone as the scene has them by default, whatever the flags above say
//               [--knob tilt=0]              one of the scene's own knobs (the surface: tilt, sun, waves), as often as needed
//               [--scene reef|aquarium|forest|surface]   which scene; [--crab-only] the crab close up on bare sand, [--jelly-only] a jellyfish in open water
//   reef-render --size 1920x1080 --scale 1 --video 2,30,30 | ffmpeg -f rawvideo -pix_fmt bgra ...

import AppKit
import ImageIO
import Metal
import simd
import UniformTypeIdentifiers

var width = 1512, height = 982
var scale: CGFloat = 2
var times: [Float] = [8]
var seed: UInt64 = 7
var out = "frame.png"
/// draw with the processor (common/Kit/Raster.swift) instead of Metal
var cpu = false
var asText = false
var hud = true
var lowest: Float = 0
var charSize: CGFloat = 1
var debug = false
var showFish = true, showCrab = true, showJelly = true
var jellies = 1
var jellySize: Float = 0, jellySpread: Float = 0, tentacles: Float = 0, mouthArms: Float = 0, weight: Float = 0
var crabs = 1, crabSpread: Float = 0, spread: Float = 0
var kind = SceneKind.reef
var outline = false, fidget = true
var scattered = false
var hidden: Set<Scenery> = []
var video: (start: Double, length: Double, fps: Double)?
var cuesPath: String?
var drift: Float = 0
/// everyone as the scene has them until the user says otherwise, whatever the other flags say
var asDefault = false
var holiday = Holiday.auto, day = 172
var knobs: [(key: String, value: Float)] = []

var args = Array(CommandLine.arguments.dropFirst())
while !args.isEmpty {
    let a = args.removeFirst()
    func value() -> String { args.isEmpty ? "" : args.removeFirst() }
    switch a {
    case "--size":
        let p = value().split(separator: "x").compactMap { Int($0) }
        if p.count == 2 { width = p[0]; height = p[1] }
    case "--scale": scale = CGFloat(Double(value()) ?? 2)
    case "--times": times = value().split(separator: ",").compactMap { Float($0) }
    case "--seed": seed = UInt64(value()) ?? 7
    case "--out": out = value()
    case "--cpu": cpu = true
    case "--text": asText = true
    case "--no-hud": hud = false
    case "--lowest": lowest = Float(value()) ?? 0
    case "--char-size": charSize = CGFloat(Double(value()) ?? 1)
    case "--debug": debug = true
    case "--no-fish": showFish = false
    case "--no-crab": showCrab = false
    case "--no-jelly": showJelly = false
    case "--jellies": jellies = Int(value()) ?? 1
    case "--jelly-size": jellySize = Float(value()) ?? 0
    case "--jelly-spread": jellySpread = Float(value()) ?? 0
    case "--tentacles": tentacles = Float(value()) ?? 0
    case "--arms": mouthArms = Float(value()) ?? 0
    case "--weight": weight = Float(value()) ?? 0
    case "--crabs": crabs = Int(value()) ?? 1
    case "--crab-spread": crabSpread = Float(value()) ?? 0
    case "--spread": spread = Float(value()) ?? 0
    case "--crab-only": kind = .stage
    case "--jelly-only": kind = .water
    case "--drift": drift = Preferences.drift.snap(Float(value()) ?? 0)
    case "--scene": kind = SceneKind(rawValue: value()) ?? .reef
    case "--strokes": outline = false
    case "--outlined": outline = true
    case "--still": fidget = false
    case "--scatter": scattered = true
    case "--defaults": asDefault = true
    case "--holiday": holiday = Holiday(rawValue: value()) ?? .on
    case "--day": day = Int(value()) ?? 172
    case "--knob":
        // one of the place's own knobs, key=value: --knob tilt=0
        let p = value().split(separator: "=")
        if p.count == 2, let v = Float(p[1]) { knobs.append((String(p[0]), v)) }
    case "--hide": hidden = Set(value().split(separator: ",").compactMap { Scenery(rawValue: String($0)) })
    // with --video: when a claw snapped, a foot came down or the sand was dug, in seconds from the first frame
    case "--cues": cuesPath = value()
    case "--video":
        // start,duration,fps: raw BGRA frames on standard output, for ffmpeg
        let p = value().split(separator: ",").compactMap { Double($0) }
        if p.count == 3 { video = (p[0], p[1], p[2]) }
    default:
        FileHandle.standardError.write("unknown option \(a)\n".data(using: .utf8)!)
        exit(2)
    }
}

guard let device = MTLCreateSystemDefaultDevice(),
      let renderer = ReefRenderer(device: device, pixelFormat: .bgra8Unorm)
else {
    FileHandle.standardError.write("no Metal device\n".data(using: .utf8)!)
    exit(1)
}

let pw = Int(CGFloat(width) * scale), ph = Int(CGFloat(height) * scale)
renderer.layout(pixels: CGSize(width: pw, height: ph), scale: scale, charSize: charSize)
let scene = ReefScene(cols: renderer.cols, rows: renderer.rows, cellAspect: renderer.cellAspect, seed: seed, kind: kind,
                      density: renderer.density, scattered: scattered, hidden: hidden)
let crab = scene.troupe(Crab.species.key)
if let t = crab {
    t.set("outline", choice: outline ? "outlined" : "strokes")
    t.count = crabs
    t.spread = crabSpread
    t.set("fits", choice: fidget ? "restless" : "still")
}
scene.showHUD = hud
scene.clock = Clock(day: day, holiday: holiday)
scene.drift = drift
let fish = scene.troupe(Fish.species.key)
if let t = fish {
    t.set("lowest", to: lowest)
    t.set("lowest", spread: spread)
}
if kind != .stage && kind != .water {
    fish?.shown = showFish
    crab?.shown = showCrab
}
let jelly = scene.troupe(Jellyfish.species.key)
if let t = jelly {
    if kind != .stage { t.shown = showJelly }
    t.count = jellies
    t.scale = 1 + jellySize
    t.spread = jellySpread
    for (knob, value) in [("tentacles", tentacles), ("arms", mouthArms), ("weight", weight)] {
        t.set(knob, to: value)
        t.set(knob, spread: spread)
    }
}
if asDefault { kind.defaults.apply(to: scene) }
for k in knobs { scene.set(k.key, to: k.value) }
FileHandle.standardError.write("grid \(renderer.cols)x\(renderer.rows), cell \(renderer.cellW)x\(renderer.cellH) px\n".data(using: .utf8)!)

let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: pw, height: ph, mipmapped: false)
td.usage = [.renderTarget, .shaderRead]
td.storageMode = .shared
let target = device.makeTexture(descriptor: td)!

if let v = video {
    let step = Float(1 / v.fps)
    var t = 0.0
    while t < v.start {
        scene.advance(step)
        t += 1 / v.fps
    }
    scene.keepsCues = cuesPath != nil
    let began = scene.time
    let out = FileHandle.standardOutput
    var pixels = [UInt8](repeating: 0, count: pw * ph * 4)
    for _ in 0..<Int((v.length * v.fps).rounded()) {
        scene.advance(step)
        scene.render()
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        guard let cmd = renderer.draw(scene: scene, pass: pass, present: nil) else { exit(1) }
        cmd.waitUntilCompleted()
        target.getBytes(&pixels, bytesPerRow: pw * 4, from: MTLRegionMake2D(0, 0, pw, ph), mipmapLevel: 0)
        out.write(Data(pixels))
    }
    if let path = cuesPath {
        let lines = scene.cues.map { String(format: "%.3f %@ %.2f %.2f", $0.time - began, String(describing: $0.kind), $0.force, $0.pan) }
        try? (lines.joined(separator: "\n") + "\n").write(toFile: path, atomically: true, encoding: .utf8)
    }
    exit(0)
}

var now: Float = 0
var spent: Double = 0
var frames = 0
for (index, t) in times.sorted().enumerated() {
    while now < t {
        scene.advance(1 / 30)
        now += 1 / 30
        // render every frame too, to time the whole path
        let t0 = CFAbsoluteTimeGetCurrent()
        scene.render()
        spent += CFAbsoluteTimeGetCurrent() - t0
        frames += 1
    }
    scene.render()
    if debug {
        if let f = fish?.animals.first as? Fish {
            FileHandle.standardError.write(String(format: "t=%.1f pos=(%.2f, %.2f, %.2f) yaw=%.0f° pitch=%.0f° speed=%.2f %@\n",
                t, f.pos.x, f.pos.y, f.pos.z, f.yaw * 180 / .pi, f.pitch * 180 / .pi, f.speed, f.mood).data(using: .utf8)!)
        }
        if let c = crab?.animals.first as? Crab {
            FileHandle.standardError.write(String(format: "       crab=(%.2f, %.2f, %.2f) yaw=%.0f° rear=%.2f\n",
                c.pos.x, c.pos.y, c.pos.z, c.yaw * 180 / .pi, c.rear).data(using: .utf8)!)
        }
        for (i, j) in (jelly?.active ?? []).compactMap({ $0 as? Jellyfish }).enumerated() {
            FileHandle.standardError.write(String(format: "       jelly %d=(%.2f, %.2f, %.2f) speed=%.3f up=%.2f in=%.2f %.2f Hz %@\n",
                i, j.pos.x, j.pos.y, j.pos.z, simd_length(j.vel), j.axis.y, j.pulledIn, j.beatHz, j.mood).data(using: .utf8)!)
        }
    }
    if asText {
        print(scene.text())
        continue
    }
    var pixels = [UInt8](repeating: 0, count: pw * ph * 4)
    if cpu {
        guard let layout = Layout(width: pw, height: ph, scale: Double(scale), charSize: Double(charSize)),
              let atlas = ReefRenderer.glyphs(cw: layout.cellW, ch: layout.cellH),
              let hudAtlas = ReefRenderer.glyphs(cw: layout.base, ch: layout.base * 2) else { exit(1) }
        let raster = Raster(width: pw, height: ph, layout: layout, atlas: atlas, hudAtlas: hudAtlas)
        let t0 = CFAbsoluteTimeGetCurrent()
        raster.draw(scene)
        FileHandle.standardError.write(String(format: "raster: %.1f ms\n", (CFAbsoluteTimeGetCurrent() - t0) * 1000).data(using: .utf8)!)
        raster.pixels.withUnsafeBytes { pixels = Array($0) }
    } else {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        guard let cmd = renderer.draw(scene: scene, pass: pass, present: nil) else {
            FileHandle.standardError.write("draw failed\n".data(using: .utf8)!)
            exit(1)
        }
        cmd.waitUntilCompleted()
        target.getBytes(&pixels, bytesPerRow: pw * 4, from: MTLRegionMake2D(0, 0, pw, ph), mipmapLevel: 0)
    }
    let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
    let image = pixels.withUnsafeMutableBytes { raw -> CGImage? in
        CGContext(data: raw.baseAddress, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: pw * 4,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info)?.makeImage()
    }
    var path = out
    if times.count > 1 {
        let url = URL(fileURLWithPath: out)
        let stem = url.deletingPathExtension().path
        path = "\(stem)_\(index).\(url.pathExtension.isEmpty ? "png" : url.pathExtension)"
    }
    guard let image = image,
          let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { exit(1) }
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
    FileHandle.standardError.write("wrote \(path) (t=\(t))\n".data(using: .utf8)!)
}
if frames > 0 {
    FileHandle.standardError.write(String(format: "scene: %.2f ms per frame\n", spent / Double(frames) * 1000).data(using: .utf8)!)
}
