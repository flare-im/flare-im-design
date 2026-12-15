import AVFoundation

/// 16 kHz mono PCM16, one absolute peak per 100 ms, including a final partial window.
struct FlareVoicePeaks {
    private var count = 0
    private(set) var peaks: [Double] = []

    mutating func add(_ samples: UnsafeBufferPointer<Int16>) {
        for sample in samples where count < 65 * 16_000 {
            if count % 1600 == 0 { peaks.append(0) }
            let index = count / 1600
            peaks[index] = max(peaks[index], Double(sample.magnitude) / 32768)
            count += 1
        }
    }

    static func read(_ clips: [URL]) async throws -> [Double] {
        var result = Self()
        for clip in clips {
            let input = try AVAudioFile(forReading: clip, commonFormat: .pcmFormatInt16, interleaved: false)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: input.processingFormat, frameCapacity: 4096),
                  let samples = buffer.int16ChannelData else { throw CocoaError(.fileReadUnknown) }
            while input.framePosition < input.length {
                try Task.checkCancellation()
                try input.read(into: buffer)
                guard buffer.frameLength > 0 else { throw CocoaError(.fileReadUnknown) }
                result.add(UnsafeBufferPointer(start: samples[0], count: Int(buffer.frameLength)))
            }
        }
        return result.peaks
    }

    static func bars(_ levels: [Double], live: Bool) -> [Double] {
        if live { return Array(repeating: 0, count: max(0, 32 - levels.count)) + levels.suffix(32) }
        guard levels.count > 32 else { return levels }
        var folded = Array(repeating: 0.0, count: 32)
        for (i, peak) in levels.enumerated() {
            let index = i * 32 / levels.count
            folded[index] = max(folded[index], peak)
        }
        return folded
    }
}
