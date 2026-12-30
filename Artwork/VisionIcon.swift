// Makes the two layers of the Vision Pro icon from the shared icon: swift Artwork/VisionIcon.swift
import AppKit

let size = 1024
/// visionOS cuts the icon to a circle, which would come too close to the corners of the drawing.
let scale = 0.82
let stack = "iPhone/Assets.xcassets/VisionIcon.solidimagestack"
let space = CGColorSpace(name: CGColorSpace.displayP3)!

func save(_ layer: String, opaque: Bool, draw: (CGContext) -> Void) throws {
    let alpha: CGImageAlphaInfo = opaque ? .noneSkipLast : .premultipliedLast
    let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: alpha.rawValue
    )!
    context.interpolationQuality = .high
    draw(context)
    let data = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
    try data.write(to: URL(filePath: "\(stack)/\(layer).solidimagestacklayer/Content.imageset/\(layer).png"))
}

// The same colors as the light background in AppIcon.icon.
try save("Back", opaque: true) { context in
    let colors = [[0.94236, 0.94236, 0.94236, 1], [0.83992, 0.82869, 0.94236, 1]].map {
        CGColor(colorSpace: space, components: $0.map { CGFloat($0) })!
    }
    let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: [0, 1])!
    context.drawLinearGradient(
        gradient, start: .zero, end: CGPoint(x: 0, y: Double(size) * 0.7),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
}

let file = URL(filePath: "Shared/AppIcon.icon/Assets/1 Panels.png") as CFURL
let panels = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(file, nil)!, 0, nil)!
try save("Front", opaque: false) { context in
    let side = Double(size) * scale, inset = (Double(size) - side) / 2
    context.draw(panels, in: CGRect(x: inset, y: inset, width: side, height: side))
}
