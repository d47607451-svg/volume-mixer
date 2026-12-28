import XCTest
import AudioBridge
import CoreAudio

final class RenderTests: XCTestCase {
    func render(_ samples: [Float], gain: Float, initial: Float? = nil, step: Float = 1) -> ([Float], Float, Bool) {
        var source = samples, output = [Float](repeating: 99, count: samples.count)
        var current = initial ?? gain
        let success = source.withUnsafeMutableBytes { input in
            output.withUnsafeMutableBytes { destination in
                var src = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 2, mDataByteSize: UInt32(input.count), mData: input.baseAddress))
                var dst = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 2, mDataByteSize: UInt32(destination.count), mData: destination.baseAddress))
                return HMRender(&src, &dst, gain, &current, step)
            }
        }
        return (output, current, success)
    }
    func testUnityPreservesSamplesExactly() {
        let source: [Float] = [0, 0.1, -0.5, 0.99, -1, 0.25]
        let result = render(source, gain: 1)
        XCTAssertTrue(result.2); XCTAssertEqual(result.0, source)
    }
    func testAttenuationPreservesStereoAndPolarity() {
        XCTAssertEqual(render([1, -1, 0.5, -0.25], gain: 0.2).0, [0.2, -0.2, 0.1, -0.05])
    }
    func testMuteProducesSilence() {
        XCTAssertEqual(render([1, -1, 0.5, -0.25], gain: 0).0, [0, 0, 0, 0])
    }
    func testSmoothRampDoesNotJumpOrOvershoot() {
        let result = render([Float](repeating: 1, count: 8), gain: 0, initial: 1, step: 0.25)
        XCTAssertEqual(result.0, [0.75, 0.75, 0.5, 0.5, 0.25, 0.25, 0, 0]); XCTAssertEqual(result.1, 0)
    }
    func testGainIsClamped() {
        XCTAssertEqual(render([1, -1], gain: 4, initial: 1).0, [1, -1])
        XCTAssertEqual(render([1, -1], gain: -4, initial: 0).0, [0, 0])
    }
    func testChannelMismatchClearsOutputAndRejects() {
        var source: [Float] = [1, 1], output: [Float] = [99, 99]
        var current: Float = 1
        source.withUnsafeMutableBytes { input in
            output.withUnsafeMutableBytes { destination in
                var src = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 1, mDataByteSize: 8, mData: input.baseAddress))
                var dst = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 2, mDataByteSize: 8, mData: destination.baseAddress))
                XCTAssertFalse(HMRender(&src, &dst, 1, &current, 1))
            }
        }
        XCTAssertEqual(output, [0, 0])
    }
}
