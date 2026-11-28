import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Original reflection alpha maps. The warped lobes have no straight boundaries
// or repeated motifs. Feathered accents follow different, finite curves.
let width = 384
let height = 512

func lobe(_ x: Double, _ y: Double, centerX: Double, centerY: Double,
          radiusX: Double, radiusY: Double, tilt: Double) -> Double {
    let dy = (y - centerY) / radiusY
    let dx = (x - centerX - tilt * (y - centerY)) / radiusX
    return exp(-(dx * dx + dy * dy) * 1.6)
}

func streak(_ x: Double, _ y: Double, center: Double, start: Double,
            length: Double, direction: Double) -> Double {
    let t = (y - start) / length
    let curve = center + direction * t + 0.028 * sin(t * 3.8)
    let feather = (x - curve) / (0.010 + 0.007 * exp(-t * t))
    return exp(-feather * feather - t * t * 2.1)
}

for (variant, accent) in [("diffuse", 0.0), ("streaked", 0.52), ("mixed", 0.27)] {
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    for y in 0..<height {
        for x in 0..<width {
            let u = Double(x) / Double(width)
            let v = Double(y) / Double(height)
            let warped = u + 0.034 * sin(v * 8.4 + u * 4.2) + 0.016 * sin(v * 17.2 - u * 5)
            let primary = lobe(warped, v, centerX: 0.72, centerY: 0.27,
                               radiusX: 0.19, radiusY: 0.29, tilt: 0.24)
            let secondary = lobe(warped, v, centerX: 0.58, centerY: 0.73,
                                 radiusX: 0.19, radiusY: 0.31, tilt: -0.30)
            let returnLight = lobe(warped, v, centerX: 0.83, centerY: 0.61,
                                   radiusX: 0.10, radiusY: 0.30, tilt: 0.10)
            let fineLight = streak(u, v, center: 0.72, start: 0.38, length: 0.29, direction: 0.12)
                + 0.63 * streak(u, v, center: 0.54, start: 0.68, length: 0.18, direction: -0.12)
            let light = 0.88 * primary + 0.62 * secondary + 0.36 * returnLight + accent * fineLight
            let alpha = UInt8(min(1, light) * 255)
            let index = (y * width + x) * 4
            for channel in 0..<4 { pixels[index + channel] = alpha }
        }
    }

    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                        bytesPerRow: width * 4, space: space,
                        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                        provider: CGDataProvider(data: Data(pixels) as CFData)!, decode: nil,
                        shouldInterpolate: true, intent: .defaultIntent)!
    let output = URL(fileURLWithPath: CommandLine.arguments[1])
        .appendingPathComponent("GlassReflection-\(variant).imageset/reflection.png")
    let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, nil)
    precondition(CGImageDestinationFinalize(destination))
}
