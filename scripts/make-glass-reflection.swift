import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// A reflected two-bay window. Rasterize the light once, then reuse it on the Field.
let width = 384
let height = 512
let period = 174.0

func step(_ edge: Double, _ feather: Double, _ value: Double) -> Double {
    let t = min(1, max(0, (value - edge) / feather))
    return t * t * (3 - 2 * t)
}

func band(_ low: Double, _ high: Double, _ feather: Double, _ value: Double) -> Double {
    step(low - feather, 2 * feather, value) * (1 - step(high - feather, 2 * feather, value))
}

var pixels = [UInt8](repeating: 0, count: width * height * 4)
for y in 0..<height {
    for x in 0..<width {
        let u = Double(x) / Double(width)
        let v = Double(y) / Double(height) * period
        let projectedX = u - (v / period - 0.5) * 0.08
        var light = 0.0
        // The repeats at either end keep sampling continuous through the tile boundary.
        for tile in -1...1 {
            let projectedY = v - Double(tile) * period - (u - 0.78) * 26
            let tall = band(13, 144, 9, projectedY)
            let left = band(0.65, 0.735, 0.015, projectedX)
            let right = band(0.756, 0.96, 0.022, projectedX)
            let mullion = 1 - 0.87 * band(59, 64, 1.6, projectedY)
            let falloff = 0.70 + 0.30 * step(0.72, 0.24, u)
            light += (0.65 * left + right) * tall * mullion * falloff
        }
        let spill = band(0.57, 1.08, 0.13, projectedX) * 0.055
        let alpha = UInt8(min(1, light * 0.93 + spill) * 255)
        let i = (y * width + x) * 4
        pixels[i] = alpha
        pixels[i + 1] = alpha
        pixels[i + 2] = alpha
        pixels[i + 3] = alpha
    }
}

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                    bytesPerRow: width * 4, space: space,
                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                    provider: CGDataProvider(data: Data(pixels) as CFData)!, decode: nil,
                    shouldInterpolate: true, intent: .defaultIntent)!
let output = URL(fileURLWithPath: CommandLine.arguments[1])
let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(destination, image, nil)
precondition(CGImageDestinationFinalize(destination))
