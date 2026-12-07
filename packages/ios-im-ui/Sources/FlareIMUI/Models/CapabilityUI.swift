import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Plugin host capability components — pure rules shared by ``FlareCapabilityConsent``, ``FlareDocumentCapture`` and
/// ``FlarePaymentConfirmation`` (spec/capability-ui-vectors.json; flare-im-docs/docs/standards/plugin-client-delivery.md).
///
/// The kit draws what the engine asks the host (`plugin.capability_request`: consent, captureDocument,
/// confirmPayment). It never runs a request itself: the host listens, shows the component and answers the engine
/// with what the component hands back.
public enum FlareCapabilityConsentDecision: String, Sendable, CaseIterable {
    case once, always, deny

    /// What the host answers the engine's consent request with (`plugin.capability_complete` result):
    /// `{decision: "once" | "always" | "deny"}`. The engine keeps only "always"; "once" lets this request through
    /// and keeps nothing, so the host never revokes anything to emulate it.
    public var answer: [String: String] { ["decision": rawValue] }
}

public enum FlareCapabilityRules {
    /// The FlareStrings field naming what a plugin asks to use; an unknown capability is the generic line.
    public static func labelKey(capability: String, params: [String: PluginJSONValue]? = nil) -> String {
        switch capability {
        case "documentCapture": return "capabilityDocumentCapture"
        case "paymentConfirmation": return "capabilityPaymentConfirmation"
        case "locationOnce":
            return params?["precision"]?.stringValue == "fine" ? "capabilityLocationFine" : "capabilityLocationCoarse"
        case "camera": return "capabilityCamera"
        case "microphone": return "capabilityMicrophone"
        case "rtcSession": return "capabilityRtcSession"
        default: return "capabilityGeneric"
        }
    }

    /// The text of ``labelKey(capability:params:)`` in `strings`.
    public static func label(_ strings: FlareStrings, capability: String, params: [String: PluginJSONValue]? = nil) -> String {
        switch labelKey(capability: capability, params: params) {
        case "capabilityDocumentCapture": return strings.capabilityDocumentCapture
        case "capabilityPaymentConfirmation": return strings.capabilityPaymentConfirmation
        case "capabilityLocationFine": return strings.capabilityLocationFine
        case "capabilityLocationCoarse": return strings.capabilityLocationCoarse
        case "capabilityCamera": return strings.capabilityCamera
        case "capabilityMicrophone": return strings.capabilityMicrophone
        case "capabilityRtcSession": return strings.capabilityRtcSession
        default: return strings.capabilityGeneric
        }
    }

    /// Whether the consent offers "Always allow": a one-time location is confirmed every time.
    public static func allowsAlways(_ capability: String) -> Bool { capability != "locationOnce" }
}

// MARK: Payment confirmation

/// The order the engine hands the host (`confirmPayment.order`).
public struct FlarePaymentOrder: Codable, Equatable, Sendable {
    public let orderId: String
    /// Decimal string, up to 18 fraction digits.
    public let amount: String
    public let currency: String
    public let payee: String
    public let title: String
    /// Server clock.
    public let expiresAtMs: Int64
    /// The plugin's transient operation; the kit never reads it.
    public let operation: String?

    public init(orderId: String, amount: String, currency: String, payee: String, title: String, expiresAtMs: Int64,
                operation: String? = nil) {
        self.orderId = orderId; self.amount = amount; self.currency = currency; self.payee = payee; self.title = title
        self.expiresAtMs = expiresAtMs; self.operation = operation
    }
}

public enum FlarePaymentRules {
    /// The currency symbols the kit writes before an amount (R10); any other code goes after the number. One table for
    /// every amount (red packets read it too).
    public static let prefix = ["CNY": "¥", "USD": "$", "EUR": "€", "GBP": "£", "JPY": "JP¥", "HKD": "HK$"]

    /// The amount as the confirmation draws it: the currency's symbol (or the code after the number), the integer
    /// part grouped by three, the fraction exactly as written. Never a Double. nil: not a plain non-negative decimal.
    public static func amountText(_ amount: String, currency: String) -> String? {
        let parts = amount.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 1 || parts.count == 2 else { return nil }
        let whole = parts[0]
        guard !whole.isEmpty, whole.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        var fraction: Substring?
        if parts.count == 2 {
            let f = parts[1]
            guard !f.isEmpty, f.count <= 18, f.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
            fraction = f
        }
        var grouped = ""
        for (i, ch) in whole.enumerated() {
            if i > 0, (whole.count - i) % 3 == 0 { grouped.append(",") }
            grouped.append(ch)
        }
        let number = fraction.map { "\(grouped).\($0)" } ?? grouped
        let code = currency.trimmingCharacters(in: .whitespaces).uppercased()
        if let symbol = prefix[code] { return symbol + number }
        return code.isEmpty ? number : "\(number) \(code)"
    }

    /// What is left of an order: whole seconds rounded up, mm:ss under an hour, h:mm:ss from an hour on.
    public static func countdown(remainingMs: Int64) -> (text: String, expired: Bool) {
        guard remainingMs > 0 else { return ("00:00", true) }
        let total = (remainingMs + 999) / 1000
        let hours = total / 3600, minutes = (total % 3600) / 60, seconds = total % 60
        let two = { (n: Int64) in n < 10 ? "0\(n)" : "\(n)" }
        return (hours > 0 ? "\(hours):\(two(minutes)):\(two(seconds))" : "\(two(minutes)):\(two(seconds))", false)
    }
}

// MARK: Document capture

/// Which side of a document the capture takes.
public enum FlareDocumentSide: String, Codable, Sendable, CaseIterable {
    case front, back, holding

    /// The viewfinder frame's width over height: an ID-1 card for front and back, 3:4 portrait for holding.
    public var frameAspect: CGFloat { self == .holding ? 0.75 : 1.586 } // tokens component.documentFrameRatio (85.60 × 53.98 mm)
    public var fileName: String { "document-\(rawValue).jpg" }
}

/// The photo the capture hands the host: `captureDocument`'s `{file}`.
public struct FlareCapturedDocument: Equatable, Sendable {
    public let fileName: String
    public let contentType: String
    public let bytes: Data
    public init(fileName: String, contentType: String, bytes: Data) {
        self.fileName = fileName
        self.contentType = contentType
        self.bytes = bytes
    }

    /// The engine's `{file}` shape (bytes as a number list).
    public var json: [String: Any] { ["fileName": fileName, "contentType": contentType, "bytes": bytes.map { Int($0) }] }
}

public enum FlareDocumentProcessError: String, Error, Sendable { case tooLarge, failed, notAccepted }

public enum FlareDocumentRules {
    /// The (longest edge, JPEG quality) steps the kit tries until the photo fits; none fits: too large.
    public static let compressionPlan: [(edge: Int, quality: Double)] = [
        (2048, 0.86), (2048, 0.72), (2048, 0.58), (1600, 0.72), (1600, 0.58), (1280, 0.58), (1024, 0.5),
    ]

    /// Whether an accept list takes the kit's JPEG (an empty list takes anything).
    public static func acceptsJpeg(_ accept: [String]) -> Bool {
        accept.isEmpty || accept.contains { ["image/jpeg", "image/*", "*/*"].contains($0.trimmingCharacters(in: .whitespaces).lowercased()) }
    }

    /// One segment before the scan: its bytes `start..<end` from its 0xFF, and whether it may stay.
    private struct JpegSegment {
        let start: Int
        let end: Int
        let allowed: Bool
    }

    /// The segments before the scan and the scan's offset; nil when the bytes are not a well-formed JPEG header.
    private static func jpegSegments(_ bytes: [UInt8]) -> (segments: [JpegSegment], scan: Int)? {
        func at(_ i: Int) -> Int { i < bytes.count ? Int(bytes[i]) : -1 }
        func starts(_ from: Int, _ text: String) -> Bool {
            let ascii = Array(text.utf8)
            guard from + ascii.count <= bytes.count else { return false }
            return Array(bytes[from..<(from + ascii.count)]) == ascii
        }
        guard bytes.count >= 4, bytes[0] == 0xFF, bytes[1] == 0xD8 else { return nil }
        var segments: [JpegSegment] = []
        var i = 2
        while true {
            guard at(i) == 0xFF else { return nil }
            // 0xFF fill bytes may come before a marker.
            while at(i + 1) == 0xFF { i += 1 }
            let marker = at(i + 1)
            guard marker >= 0 else { return nil }
            if marker == 0xDA { return (segments, i) }
            guard i + 4 <= bytes.count else { return nil }
            let length = at(i + 2) << 8 | at(i + 3)
            guard length >= 2, i + 2 + length <= bytes.count else { return nil }
            let allowed: Bool
            switch marker {
            case 0xE0: allowed = starts(i + 4, "JFIF\0")
            case 0xE2: allowed = starts(i + 4, "ICC_PROFILE\0")
            case 0xEE: allowed = starts(i + 4, "Adobe")
            case 0xDB, 0xC4, 0xCC, 0xDD: allowed = true
            case 0xC0...0xCF: allowed = marker != 0xC8
            default: allowed = false
            }
            segments.append(JpegSegment(start: i, end: i + 2 + length, allowed: allowed))
            i += 2 + length
        }
    }

    /// Whether the data is a JPEG with nothing but image data before its scan: an APP0 JFIF header, an APP2 ICC
    /// profile, the APP14 Adobe segment, tables and the frame header (0xFF fill allowed). Exif or XMP, MPF, IPTC,
    /// comments and any other segment, a truncated header or no scan fail. The engine's own rule (jpeg_is_stripped).
    public static func jpegIsStripped(_ data: Data) -> Bool {
        guard let parsed = jpegSegments([UInt8](data)) else { return false }
        return parsed.segments.allSatisfy(\.allowed)
    }

    /// The JPEG with only the segments `jpegIsStripped` allows before its scan (and no fill bytes): ImageIO's own
    /// Exif (APP1) and Photoshop (APP13) segments go, the JFIF header, ICC profile and image data stay. Data that is
    /// not a well-formed JPEG header comes back unchanged.
    public static func strippingMetadata(_ data: Data) -> Data {
        let bytes = [UInt8](data)
        guard let parsed = jpegSegments(bytes) else { return data }
        var out: [UInt8] = [0xFF, 0xD8]
        for segment in parsed.segments where segment.allowed { out += bytes[segment.start..<segment.end] }
        out += bytes[parsed.scan...]
        return Data(out)
    }

    /// Re-encodes a photo to a JPEG that fits `maxBytes`. ImageIO makes an upright thumbnail of each step's edge
    /// (the orientation applied to the pixels) and writes it with no properties, so nothing of the original file
    /// (EXIF, GPS, TIFF, maker notes, thumbnails) survives. Runs off the main actor.
    public static func process(_ photo: Data, side: FlareDocumentSide, maxBytes: Int,
                               accept: [String] = []) async throws -> FlareCapturedDocument {
        guard acceptsJpeg(accept) else { throw FlareDocumentProcessError.notAccepted }
        let task = Task.detached(priority: .userInitiated) { () throws -> Data in
            guard let source = CGImageSourceCreateWithData(photo as CFData, nil),
                  CGImageSourceGetCount(source) > 0 else { throw FlareDocumentProcessError.failed }
            for step in compressionPlan {
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: step.edge,
                    kCGImageSourceShouldCacheImmediately: true,
                ]
                guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
                    throw FlareDocumentProcessError.failed
                }
                let out = NSMutableData()
                guard let destination = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil)
                else { throw FlareDocumentProcessError.failed }
                // Only the quality: no metadata dictionary, so no EXIF, GPS or TIFF block is written.
                CGImageDestinationAddImage(destination, image,
                                           [kCGImageDestinationLossyCompressionQuality: step.quality] as CFDictionary)
                guard CGImageDestinationFinalize(destination) else { throw FlareDocumentProcessError.failed }
                // ImageIO still writes its own Exif (APP1) and Photoshop (APP13) segments; drop them.
                let clean = strippingMetadata(out as Data)
                if clean.count <= maxBytes { return clean }
            }
            throw FlareDocumentProcessError.tooLarge
        }
        let bytes = try await task.value
        guard jpegIsStripped(bytes) else { throw FlareDocumentProcessError.failed }
        return FlareCapturedDocument(fileName: side.fileName, contentType: "image/jpeg", bytes: bytes)
    }
}

// MARK: Protected media

public enum FlarePluginProtectedMedia {
    /// The address of `url` a protected media block may draw: https (the server's grant address, `?grant=`) or
    /// data:image; never anything else.
    public static func source(_ url: String?) -> URL? {
        guard let url, !url.isEmpty else { return nil }
        if url.lowercased().hasPrefix("data:image/") { return URL(string: url) }
        guard let parsed = URL(string: url), parsed.scheme?.lowercased() == "https", parsed.host?.isEmpty == false
        else { return nil }
        return parsed
    }

    /// The address at `urlPath` (a JSON pointer) of a protected media action's result.
    public static func url(result: PluginJSONValue?, urlPath: String) -> String? {
        var value = result
        for key in urlPath.split(separator: "/", omittingEmptySubsequences: false).dropFirst() {
            value = value?[String(key)]
        }
        guard let text = value?.stringValue, !text.isEmpty else { return nil }
        return text
    }
}

// MARK: Location input

/// How precise a fix a location input takes.
public enum PluginLocationPrecision: String, Codable, Sendable, CaseIterable { case coarse, fine }

/// A location input's value (flare-im-plugin-sdk-protocol UiLocationValue): what the engine writes into the input when the
/// viewer's one-time location (locationOnce) completes, already truncated to the input's precision.
public struct PluginLocationValue: Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double
    public let accuracyM: Int
    public let precision: PluginLocationPrecision

    public init(latitude: Double, longitude: Double, accuracyM: Int, precision: PluginLocationPrecision) {
        self.latitude = latitude; self.longitude = longitude; self.accuracyM = accuracyM; self.precision = precision
    }

    private static func places(_ value: Double) -> Int {
        if value == value.rounded() { return 0 }
        let text = "\(abs(value))"
        if text.contains("e") { return 99 }
        guard let dot = text.firstIndex(of: ".") else { return 0 }
        return text.distance(from: dot, to: text.endIndex) - 1
    }

    /// `value` as a location of `precision` (UiLocationValue::fits): the same precision, a point on the globe, at most
    /// 2 (coarse) or 5 (fine) decimal places and a whole accuracy of at least 1000 m or 1 m. Else nil.
    public static func read(_ value: PluginJSONValue?, precision: PluginLocationPrecision?) -> PluginLocationValue? {
        guard let precision, let value, value["precision"]?.stringValue == precision.rawValue,
              let lat = value["latitude"]?.numberValue, let lng = value["longitude"]?.numberValue,
              let accuracy = value["accuracyM"]?.numberValue,
              lat.isFinite, lng.isFinite, accuracy.isFinite,
              (-90...90).contains(lat), (-180...180).contains(lng) else { return nil }
        let (maxPlaces, floor): (Int, Double) = precision == .coarse ? (2, 1000) : (5, 1)
        guard places(lat) <= maxPlaces, places(lng) <= maxPlaces, accuracy == accuracy.rounded(), accuracy >= floor,
              accuracy <= Double(Int.max / 2) else { return nil }
        return PluginLocationValue(latitude: lat, longitude: lng, accuracyM: Int(accuracy), precision: precision)
    }

    public var json: PluginJSONValue {
        .object(["latitude": .number(latitude), "longitude": .number(longitude), "accuracyM": .number(Double(accuracyM)),
                 "precision": .string(precision.rawValue)])
    }

    /// The fix as the input shows it: "31.23°N, 121.47°E".
    public var text: String {
        func degrees(_ v: Double) -> String {
            let a = abs(v)
            return a == a.rounded() ? String(Int(a)) : "\(a)"
        }
        return "\(degrees(latitude))°\(latitude < 0 ? "S" : "N"), \(degrees(longitude))°\(longitude < 0 ? "W" : "E")"
    }
}

/// What a location input shows while the host locates: the host's state by input id.
public struct PluginLocationState: Equatable, Sendable {
    /// The fix the engine wrote (`{kind: "input", input, value}`).
    public var value: PluginLocationValue?
    public var locating: Bool
    public var error: String?
    public init(value: PluginLocationValue? = nil, locating: Bool = false, error: String? = nil) {
        self.value = value; self.locating = locating; self.error = error
    }
}

/// A location input's key: `locate` asks the host to run the page's locationOnce action into this input; `clear`
/// empties it (the host drops its state).
public struct PluginLocationAction: Equatable, Sendable {
    public enum Kind: String, Sendable { case locate, clear }
    public let action: Kind
    public let inputId: String
    public let input: PluginInput
    public let formValues: [String: PluginJSONValue]

    public init(action: Kind, inputId: String, input: PluginInput, formValues: [String: PluginJSONValue]) {
        self.action = action
        self.inputId = inputId
        self.input = input
        self.formValues = formValues
    }
}
