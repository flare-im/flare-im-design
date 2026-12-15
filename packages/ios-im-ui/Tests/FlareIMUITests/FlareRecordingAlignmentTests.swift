import XCTest
import ViewInspector
import SwiftUI
@testable import FlareIMUI

@MainActor
final class FlareRecordingAlignmentTests: XCTestCase {
    func testPeaksCrossFramesAndScaleTheWholeTake() {
        var peaks = FlareVoicePeaks()
        Array(repeating: Int16(0), count: 1599).withUnsafeBufferPointer { peaks.add($0) }
        [Int16.min, 16384].withUnsafeBufferPointer { peaks.add($0) }
        XCTAssertEqual(peaks.peaks, [1, 0.5])
        XCTAssertEqual(FlareVoicePeaks.bars(peaks.peaks, live: true).count, 32)
        let samples = peaks.peaks + Array(repeating: 0.0, count: 62)
        XCTAssertEqual(FlareVoicePeaks.bars(samples, live: false).first, 1)
        XCTAssertEqual(FlareVoicePeaks.bars(samples, live: true).first, 0)
    }

    func testSeekStepsAndAnnouncesElapsedAndRemainingTenths() {
        XCTAssertEqual(FlareVoiceSeekBar.stepped(1, by: 1, duration: 2), 1.1)
        XCTAssertEqual(FlareVoiceSeekBar.stepped(1.95, by: 1, duration: 2), 2)
        XCTAssertEqual(FlareVoiceSeekBar.stepped(0, by: -1, duration: 2), 0)
        let spoken = FlareVoiceSeekBar.spoken(position: 1.2, duration: 8, strings: .english)
        XCTAssertTrue(spoken.contains("0:01.2"))
        XCTAssertTrue(spoken.contains("0:06.8"))
    }
}
