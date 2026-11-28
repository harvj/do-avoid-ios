import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

private struct Frame: Decodable {
    let file: String
    let day: Int
    let caption: String
}

private enum EncodeFailure: Error {
    case image, video, contactSheet
}

private func image(at url: URL) throws -> CGImage {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw EncodeFailure.image }
    return image
}

private func video(frames: [Frame], from root: URL, to url: URL) throws {
    let sample = try image(at: root.appendingPathComponent(frames[0].file))
    let width = sample.width
    let height = sample.height
    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 320_000]
    ])
    let pixels = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
        kCVPixelBufferCGImageCompatibilityKey as String: true
    ])
    writer.add(input)
    writer.shouldOptimizeForNetworkUse = true
    guard writer.startWriting() else { throw writer.error ?? EncodeFailure.video }
    writer.startSession(atSourceTime: .zero)
    guard let pool = pixels.pixelBufferPool else { throw EncodeFailure.video }

    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    var time: Int64 = 0
    for frame in frames {
        let picture = try image(at: root.appendingPathComponent(frame.file))
        var buffer: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess,
              let buffer else { throw EncodeFailure.video }
        CVPixelBufferLockBaseAddress(buffer, [])
        let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height,
                                bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: space,
                                bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue)
        context?.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
        CVPixelBufferUnlockBaseAddress(buffer, [])
        guard context != nil else { throw EncodeFailure.video }
        let hold = frame.caption.isEmpty ? 7 : 37
        for _ in 0..<hold {
            while !input.isReadyForMoreMediaData {
                guard writer.status == .writing else { throw writer.error ?? EncodeFailure.video }
                Thread.sleep(forTimeInterval: 0.004)
            }
            guard pixels.append(buffer, withPresentationTime: CMTime(value: time, timescale: 20)) else {
                throw writer.error ?? EncodeFailure.video
            }
            time += 1
        }
    }
    input.markAsFinished()
    writer.endSession(atSourceTime: CMTime(value: time, timescale: 20))
    let finished = DispatchSemaphore(value: 0)
    writer.finishWriting { finished.signal() }
    finished.wait()
    guard writer.status == .completed else { throw writer.error ?? EncodeFailure.video }
    print("\(url.lastPathComponent): \(Double(time) / 20) seconds")
}

private func contactSheet(frames: [Frame], root: URL, output: URL) throws {
    let keyFrames = frames.filter { !$0.caption.isEmpty && !$0.caption.hasPrefix("Continue ·") }
    let columns = 4
    let rows = (keyFrames.count + columns - 1) / columns
    let tileWidth = 300
    let tileHeight = 688
    let gap = 10
    let width = columns * (tileWidth + gap) + gap
    let height = rows * (tileHeight + gap) + gap
    guard let canvas = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                 bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                 bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
        throw EncodeFailure.contactSheet
    }
    canvas.setFillColor(CGColor(gray: 0.89, alpha: 1))
    canvas.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let selected = output.appendingPathComponent("milestones")
    try FileManager.default.createDirectory(at: selected, withIntermediateDirectories: false)
    for (index, frame) in keyFrames.enumerated() {
        let source = root.appendingPathComponent(frame.file)
        let x = gap + (index % columns) * (tileWidth + gap)
        let y = height - gap - tileHeight - (index / columns) * (tileHeight + gap)
        canvas.draw(try image(at: source), in: CGRect(x: x, y: y, width: tileWidth, height: tileHeight))
        try FileManager.default.copyItem(at: source, to: selected.appendingPathComponent("day-\(frame.day)-\(frame.file)"))
    }
    let url = output.appendingPathComponent("contact-sheet.png")
    guard let image = canvas.makeImage(),
          let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw EncodeFailure.contactSheet
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { throw EncodeFailure.contactSheet }
}

let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let output = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
let manifest = root.appendingPathComponent("frames.json")
private let frames = try JSONDecoder().decode([Frame].self, from: Data(contentsOf: manifest))
for style in ["flat", "glass"] {
    try video(frames: frames, from: root.appendingPathComponent(style),
              to: output.appendingPathComponent("progression-\(style).mp4"))
}
try contactSheet(frames: frames, root: root.appendingPathComponent("glass"), output: output)
for name in ["verification.md", "frames.json"] {
    try FileManager.default.copyItem(at: root.appendingPathComponent(name), to: output.appendingPathComponent(name))
}
