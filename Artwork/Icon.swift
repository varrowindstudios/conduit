import AppKit
import simd
// Traces a wormhole made of separate glass panes into a PNG with a transparent background: glass <out.png> [name=value ...]
// The icon has two: "1 Panels.png", and "1 Panels Dark.png" with dark=1.
typealias V = SIMD3<Double>
var options: [String: Double] = [
    "size": 1024, "over": 2, "rows": 4, "spokes": 10, "neck": 0.52, "height": 0.76, "flare": 0.7,
    "tilt": 21, "distance": 10, "zoom": 388, "lift": 28,
    "gap": 0.06, "thick": 0.066, "corner": 0.165, "chamfer": 0.01,
    "dark": 0, "inner": 0.8, "glint": 0.38, "bright": 1.12, "gloss": 0.26, "spread": 647, "gone": 0.1, "full": 1
]
for argument in CommandLine.arguments.dropFirst(2) {
    let parts = argument.split(separator: "="); options[String(parts[0])] = Double(parts[1])!
}
let rows = options["rows"]!, spokes = options["spokes"]!, neck = options["neck"]!, height = options["height"]!, flare = options["flare"]!
let tilt = options["tilt"]! * .pi / 180, distance = options["distance"]!, focal = options["zoom"]! * distance, lift = options["lift"]!
let gap = options["gap"]!, thick = options["thick"]!, corner = options["corner"]!, chamfer = options["chamfer"]!
let isDark = options["dark"]! > 0, clear = options["clear"] ?? (isDark ? 0.06 : 0.22), ghost = options["ghost"] ?? 0.45, bright = options["bright"]!, inner = options["inner"]!, glint = options["glint"]!, spread = options["spread"]!, gloss = options["gloss"]!, gone = options["gone"]!, full = options["full"]!, rim = 1.0

func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }
func mix(_ a: V, _ b: V, _ t: Double) -> V { a + (b - a) * t }
func color(_ hex: Int) -> V { V(Double(hex >> 16 & 255), Double(hex >> 8 & 255), Double(hex & 255)) / 255 }
// In dark mode, the background gets added to the glass, so it's less clear and has its own colors.
// All of them are deeper than they look in the end, because the background shines through.
let white = V(1, 1, 1)
let pink = color(isDark ? 0xFF14B4 : 0xEB0A72), purple = color(isDark ? 0x7F28F0 : 0x5A14C8), green = color(isDark ? 0x00E6AF : 0x00C07E)
func hue(_ x: Double, _ y: Double) -> V {   // pink at the top left, green at the bottom right
    let t = min(1, max(0, (x + y - 1024) / spread + 0.5))
    return t < 0.5 ? mix(pink, purple, t * 2) : mix(purple, green, t * 2 - 1)
}
/// Between the camera, which looks down a little, and the wormhole, which stands upright.
func turned(_ p: V, _ angle: Double) -> V {
    V(p.x, p.y * cos(angle) + p.z * sin(angle), p.z * cos(angle) - p.y * sin(angle))
}
func hue(at p: V) -> V {
    let q = turned(p, -tilt), k = focal / (distance - q.z)
    return hue(512 + q.x * k, 512 - lift - q.y * k)
}

// The tube's outline: its radius at each height, as points with their distance along the curve from the waist.
// It goes on straight past both rims, so the panes there keep their shape up to the edge.
func radius(_ y: Double) -> Double { rim - (rim - neck) * pow(max(0, 1 - y * y / (height * height)), flare) }
struct Bend { var point: SIMD2<Double>; var along: Double }
let curve: [Bend] = {
    var list = [Bend(point: SIMD2(neck, 0), along: 0)]
    for i in 1...600 {
        let y = sin(Double(i) / 600 * .pi / 2) * height, next = SIMD2(radius(y), y), last = list[list.count - 1]
        list.append(Bend(point: next, along: last.along + simd_length(next - last.point)))
    }
    let end = list[600], way = simd_normalize(end.point - list[590].point)
    list.append(Bend(point: end.point + way * 0.5, along: end.along + 0.5))
    return list
}()
let half = curve[600].along
/// How far along the curve a point is, and how far off it. Looked up in a table, because it's needed all the time.
let across = 420, up = 400, cell = 1.4 / Double(across - 1)
let table: [SIMD2<Double>] = {
    var list = [SIMD2<Double>](repeating: .zero, count: across * up)
    list.withUnsafeMutableBufferPointer { buffer in
        let out = UnsafeMutableBufferPointer(rebasing: buffer[...])
        DispatchQueue.concurrentPerform(iterations: up) { j in
            for i in 0..<across {
                let p = SIMD2(Double(i), Double(j)) * cell
                var best = 1e9, value = SIMD2<Double>.zero
                for k in 0..<curve.count - 1 {
                    let a = curve[k].point, b = curve[k + 1].point, way = b - a, long = simd_length(way)
                    let t = min(1, max(0, simd_dot(p - a, way) / (long * long))), away = p - (a + way * t), far = simd_length(away)
                    if far < best { best = far; value = SIMD2(curve[k].along + long * t, (away.x * way.y - away.y * way.x) < 0 ? -far : far) }
                }
                out[j * across + i] = value
            }
        }
    }
    return list
}()
func onCurve(_ r: Double, _ y: Double) -> SIMD2<Double> {
    let x = min(Double(across) - 1.001, r / cell), z = min(Double(up) - 1.001, abs(y) / cell)
    let i = Int(x), j = Int(z), s = x - Double(i), t = z - Double(j)
    return table.withUnsafeBufferPointer { b in
        (b[j * across + i] * (1 - s) + b[j * across + i + 1] * s) * (1 - t) + (b[(j + 1) * across + i] * (1 - s) + b[(j + 1) * across + i + 1] * s) * t
    }
}
/// The distance to the nearest pane. Each one is a block of glass with round corners and chamfered edges, bent along the tube.
func away(_ p: V) -> Double {
    let r = hypot(p.x, p.z), at = onCurve(r, p.y), long = 2 * half / rows
    let place = (p.y < 0 ? -at.x : at.x) + half, row = min(rows - 1, max(0, (place / long).rounded(.down)))
    let turn = atan2(p.x, p.z) / (2 * .pi) * spokes, wide = 2 * .pi * r / spokes
    let box = SIMD2(long - gap, max(0.02, wide - gap)) / 2, round = corner * min(box.x, box.y) * 2
    let q = simd_abs(SIMD2(place - (row + 0.5) * long, (turn - turn.rounded()) * wide)) - box + round
    let flat = simd_length(simd_max(q, .zero)) + min(0, max(q.x, q.y)) - round
    let e = SIMD2(flat, abs(at.y) - thick / 2)
    return max(simd_length(simd_max(e, .zero)) + min(0, max(e.x, e.y)), (e.x + e.y + chamfer) * 0.5.squareRoot())
}
func normal(_ p: V) -> V {
    let e = 8e-4
    return simd_normalize(V(away(p + V(e, 0, 0)) - away(p - V(e, 0, 0)), away(p + V(0, e, 0)) - away(p - V(0, e, 0)), away(p + V(0, 0, e)) - away(p - V(0, 0, e))))
}
/// The next point where a ray gets into the glass, or out of it.
func hit(_ o: V, _ d: V, inside: Bool = false) -> V? {
    let b = simd_dot(o, d), q = b * b - simd_length_squared(o) + 1.9
    guard q > 0 else { return nil }
    var t = max(0, -b - q.squareRoot()); let end = -b + q.squareRoot()
    for _ in 0..<260 {
        if t > end { return nil }
        let p = o + d * t, near = inside ? -away(p) : away(p)
        if near < 4e-4 { return p }
        t += near * 0.8
    }
    return nil
}
// Studio lights: a tall window on the left and a slim one on the right, stretched along the curve of the glass.
func lights(_ p: V) -> Double {
    let turn = atan2(p.x, p.z), row = onCurve(hypot(p.x, p.z), p.y).x / half * 6
    func strip(_ center: Double, _ size: Double, _ soft: Double, _ end: Double) -> Double {
        let away = abs(turn - center), taper = size * (1 - 0.35 * smooth(0, end, row))
        return (1 - smooth(taper - soft, taper + soft, away)) * (1 - smooth(end * 0.25, end, row))
    }
    return strip(-0.62, 0.13, 0.11, 9) + 0.18 * strip(-0.32, 0.03, 0.03, 7) + 0.50 * strip(0.90, 0.06, 0.06, 8) + 0.16 * strip(-0.45, 0.5, 0.45, 9)
}
let sun = simd_normalize(V(-0.45, 0.80, 0.55))
/// The way out of the tube, at right angles to its wall.
func outward(_ p: V) -> V {
    let e = 4e-3
    func off(_ p: V) -> Double { onCurve(hypot(p.x, p.z), p.y).y }
    return V(off(p + V(e, 0, 0)) - off(p - V(e, 0, 0)), off(p + V(0, e, 0)) - off(p - V(0, e, 0)), off(p + V(0, 0, e)) - off(p - V(0, 0, e)))
}
/// The middle of the pane that a point is on. The whole pane turns the same face to the camera as its middle does.
func center(_ p: V) -> V {
    let long = 2 * half / rows, row = min(rows - 1, max(0, ((place(p) + 1) * half / long).rounded(.down)))
    let along = (row + 0.5) * long - half, i = max(1, curve.firstIndex { $0.along >= abs(along) } ?? 600), a = curve[i - 1], b = curve[i]
    let at = a.point + (b.point - a.point) * (abs(along) - a.along) / (b.along - a.along)
    let turn = (atan2(p.x, p.z) / (2 * .pi) * spokes).rounded() / spokes * 2 * .pi
    return V(sin(turn) * at.x, along < 0 ? -at.y : at.y, cos(turn) * at.x)
}
/// 1 where the glass is parallel to the tube's wall, as a pane's face is, and 0 on its chamfer and sides.
func flatness(_ n: V, _ up: V) -> Double { smooth(0.85, 0.93, abs(simd_dot(n, up))) }
/// How high up the tube a point is, from -1 at the bottom to 1 at the top.
func place(_ p: V) -> Double { onCurve(hypot(p.x, p.z), p.y).x * (p.y < 0 ? -1 : 1) / half }
/// `alpha` is how much of the background the glass hides. The color is multiplied by it already.
func look(_ o: V, _ d: V, layer: Int = 0) -> (color: V, alpha: Double) {
    guard layer < 3, let p = hit(o, d) else { return (.zero, 0) }
    let n = normal(p), base = hue(at: p), facing = max(0, -simd_dot(n, d)), lit = max(0, simd_dot(n, sun))
    let r = hypot(p.x, p.z), at = onCurve(r, p.y), isInner = simd_dot(d, outward(p)) > 0
    // A pane has a face, cut sides that show how thick it is, and a chamfer between them.
    let up = simd_normalize(outward(p)), face = flatness(n, up), cut = smooth(0.35, 0.45, abs(simd_dot(n, up))) * (1 - face)
    let shine = pow(max(0, simd_dot(simd_reflect(d, n), sun)), 24)
    var front = base * (0.8 + 0.2 * lit)
    front = mix(front, mix(base, white, 0.25), 0.3 * pow(1 - facing, 2.4))
    if !isInner { front = mix(front, mix(base, white, 0.86), min(1, lights(p) * gloss * 0.62)) }
    // Every cut side is as bright as the way it faces makes it, in the glass's own color.
    func side(_ n: V) -> V {
        let lit = smooth(-0.5, 0.9, simd_dot(n, sun))
        return mix(base * (0.58 + 0.62 * lit), white, 0.16 * lit)
    }
    // Looking through the face, the pane's own far sides show.
    let out = hit(p + d * 4e-3, d, inside: true) ?? p
    let far = normal(out)
    front = mix(front, side(far), inner * (1 - flatness(far, simd_normalize(outward(out)))))
    var color = mix(side(n), front, face) * bright
    // Bright colors ease towards full strength together, so pink stays pink and green stays green.
    let peak = simd_reduce_max(color)
    if peak > 0.75 { color *= (0.75 + 0.25 * (1 - exp(-(peak - 0.75) / 0.25))) / peak }
    color = mix(color, mix(base, white, 0.75), min(1, shine * 0.25))
    // Light catches on the chamfer above a cut side that points at the camera, and fades as the edge turns away.
    let across = n - up * simd_dot(n, up)
    // The chamfer behind that side stays plain, or it would look like a second outline.
    let isNear = at.y * simd_dot(outward(center(p)), d) < 0 && layer == 0
    let toCamera = -simd_dot(across / max(1e-6, simd_length(across)), d)
    color = mix(color, mix(base, white, 0.85), isNear ? glint * cut * smooth(0.2, 0.65, toCamera) : 0)
    // The faces are clear. The cut sides aren't as much, and neither is glass that's seen from the side.
    // Seen from the inside, the panes fade into the background on their way down.
    let solid = 1 - clear * (0.35 + 0.65 * face) * (1 - pow(1 - facing, 3))
    let alpha = min(1, solid + shine * 0.3) * (isInner ? smooth(gone, full, place(p)) : 1)
    // The panes behind show through faintly, so they don't muddy the ones in front.
    let behind = look(out + d * 4e-3, d, layer: layer + 1)
    let rest = (1 - alpha) * ghost
    return (simd_clamp(color, V.zero, white) * alpha + behind.color * rest, alpha + behind.alpha * rest)
}

let size = Int(options["size"]!), over = Int(options["over"]!), scale = 1024 / Double(size)
var pixels = [UInt8](repeating: 255, count: size * size * 4)
_ = table
pixels.withUnsafeMutableBufferPointer { buffer in
    let out = UnsafeMutableBufferPointer(rebasing: buffer[...]), o = turned(V(0, 0, distance), tilt)
    DispatchQueue.concurrentPerform(iterations: size) { y in
        for x in 0..<size {
            var sum = V.zero, cover = 0.0
            for j in 0..<over { for i in 0..<over {
                let px = (Double(x) + (Double(i) + 0.5) / Double(over)) * scale, py = (Double(y) + (Double(j) + 0.5) / Double(over)) * scale
                let d = turned(simd_normalize(V((px - 512) / focal, -(py - 512 + lift) / focal, -1)), tilt)
                let seen = look(o, d)
                sum += seen.color; cover += seen.alpha
            } }
            let c = SIMD4(sum, cover) / Double(over * over) * 255
            for k in 0..<4 { out[(y * size + x) * 4 + k] = UInt8(max(0, min(255, c[k].rounded()))) }
        }
    }
}
let context = CGContext(
    data: &pixels, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!
try! NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(filePath: CommandLine.arguments[1]))
