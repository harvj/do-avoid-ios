import Foundation
import CoreGraphics
import ImageIO

func bytes(_ path: String) -> (Int, [UInt8]) {
    let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil)!
    let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
    let width = image.width
    var bytes = [UInt8](repeating: 0, count: width * image.height * 4)
    bytes.withUnsafeMutableBytes {
        let context = CGContext(data: $0.baseAddress, width: width, height: image.height, bitsPerComponent: 8,
                                bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: image.height))
    }
    return (width, bytes)
}
let a = bytes(CommandLine.arguments[1])
let b = bytes(CommandLine.arguments[2])
precondition(a.0 == b.0)
func changed(in rect: CGRect) -> Int {
    var count = 0
    for y in Int(rect.minY)..<Int(rect.maxY) {
        for x in Int(rect.minX)..<Int(rect.maxX) {
            let i = (y * a.0 + x) * 4
            if a.1[i..<(i+3)] != b.1[i..<(i+3)] { count += 1 }
        }
    }
    return count
}
let face = changed(in: CGRect(x: 2173, y: 265, width: 95, height: 70))
let top = changed(in: CGRect(x: 2153, y: 236, width: 135, height: 20))
let sides = changed(in: CGRect(x: 2153, y: 265, width: 9, height: 70))
          + changed(in: CGRect(x: 2279, y: 265, width: 9, height: 70))
let bottom = changed(in: CGRect(x: 2153, y: 346, width: 135, height: 15))
let adjacent = changed(in: CGRect(x: 2016, y: 236, width: 130, height: 117))
print("Changed pixels — face \(face) / 6650, top \(top), sides \(sides), bottom \(bottom), adjacent \(adjacent).")
precondition(face == 0 && top > 0 && sides > 0 && bottom > 0 && adjacent == 0)
