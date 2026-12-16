import CoreGraphics
import Foundation

/// A picture's placeholder from its blurhash (https://blurha.sh): decoded once per hash at ``decodeSize`` square and
/// stretched over the picture's frame — the hash holds only low frequencies, so stretching is exact. The four kits run
/// the same decoder against `spec/blurhash-vectors.json`.
enum FlareBlurhash {
    static let decodeSize = 32

    private static let alphabet = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz#$%*+,-.:;=?@[]^_{|}~")
    private static let digits: [Character: Int] = Dictionary(uniqueKeysWithValues: alphabet.enumerated().map { ($1, $0) })

    private static func decode83(_ text: Substring) -> Int? {
        var value = 0
        for char in text {
            guard let digit = digits[char] else { return nil }
            value = value * 83 + digit
        }
        return value
    }

    private static func toLinear(_ value: Int) -> Double {
        let v = Double(value) / 255
        return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }

    private static func toSRGB(_ value: Double) -> UInt8 {
        let v = min(1, max(0, value))
        return UInt8(((v <= 0.0031308 ? v * 12.92 : 1.055 * pow(v, 1 / 2.4) - 0.055) * 255 + 0.5).rounded(.towardZero))
    }

    /// RGB pixels, row by row, of `hash` drawn at `width` × `height`; nil when it is not a valid blurhash.
    static func pixels(_ hash: String, width: Int, height: Int, punch: Double = 1) -> [UInt8]? {
        let chars = Array(hash)
        guard chars.count >= 6, let sizeFlag = decode83(Substring(String(chars[0]))) else { return nil }
        let numY = sizeFlag / 9 + 1, numX = sizeFlag % 9 + 1
        guard chars.count == 4 + 2 * numX * numY, let quantMax = decode83(Substring(String(chars[1]))) else { return nil }
        let maximum = Double(quantMax + 1) / 166
        func slice(_ from: Int, _ to: Int) -> Substring { Substring(String(chars[from..<to])) }
        var colors: [(Double, Double, Double)] = []
        for i in 0..<(numX * numY) {
            if i == 0 {
                guard let dc = decode83(slice(2, 6)) else { return nil }
                colors.append((toLinear(dc >> 16), toLinear((dc >> 8) & 255), toLinear(dc & 255)))
            } else {
                guard let ac = decode83(slice(4 + i * 2, 6 + i * 2)) else { return nil }
                func component(_ q: Int) -> Double {
                    let v = Double(q - 9) / 9
                    return (v < 0 ? -1 : 1) * v * v * maximum * punch
                }
                colors.append((component(ac / 361), component((ac / 19) % 19), component(ac % 19)))
            }
        }
        var pixels = [UInt8](repeating: 0, count: width * height * 3)
        for y in 0..<height {
            for x in 0..<width {
                var r = 0.0, g = 0.0, b = 0.0
                for j in 0..<numY {
                    for i in 0..<numX {
                        let basis = cos(Double.pi * Double(x * i) / Double(width)) * cos(Double.pi * Double(y * j) / Double(height))
                        let color = colors[i + j * numX]
                        r += color.0 * basis; g += color.1 * basis; b += color.2 * basis
                    }
                }
                let at = (y * width + x) * 3
                pixels[at] = toSRGB(r); pixels[at + 1] = toSRGB(g); pixels[at + 2] = toSRGB(b)
            }
        }
        return pixels
    }

    @MainActor private static let memo = FlareMemoryCache<CGImage>(countLimit: 256)
    /// How many hashes have been decoded; a hash drawn again comes from memory.
    @MainActor private(set) static var decodes = 0

    /// The placeholder image for `hash`, decoded on first use and remembered; nil for no hash or an invalid one.
    @MainActor static func image(_ hash: String?) -> CGImage? {
        guard let key = hash?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty else { return nil }
        if let known = memo[key] { return known }
        decodes += 1
        guard let rgb = pixels(key, width: decodeSize, height: decodeSize) else { return nil }
        var rgba = [UInt8](repeating: 255, count: decodeSize * decodeSize * 4)
        for i in 0..<(decodeSize * decodeSize) {
            rgba[i * 4] = rgb[i * 3]; rgba[i * 4 + 1] = rgb[i * 3 + 1]; rgba[i * 4 + 2] = rgb[i * 3 + 2]
        }
        guard let provider = CGDataProvider(data: Data(rgba) as CFData),
              let image = CGImage(width: decodeSize, height: decodeSize, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: decodeSize * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        memo.set(image, for: key)
        return image
    }
}
