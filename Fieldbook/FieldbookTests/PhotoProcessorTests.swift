import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import Fieldbook

final class PhotoProcessorTests: XCTestCase {
    private func makeSUT() -> PhotoProcessor {
        PhotoProcessor()
    }

    func test_process_png_returnsDecodableJPEG() throws {
        let sut = makeSUT()
        let input = try makeImage(width: 120, height: 80)

        let output = try sut.process(input)

        let source = try XCTUnwrap(CGImageSourceCreateWithData(output as CFData, nil))
        XCTAssertEqual(CGImageSourceGetType(source) as String?, UTType.jpeg.identifier)
        XCTAssertNotNil(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    func test_process_largeLandscape_limitsWidthAndPreservesAspectRatio() throws {
        try assertSize(width: 1920, height: 1080, expectedWidth: 960, expectedHeight: 540)
    }

    func test_process_largePortrait_limitsHeightAndPreservesAspectRatio() throws {
        try assertSize(width: 1200, height: 1800, expectedWidth: 640, expectedHeight: 960)
    }

    func test_process_atLimit_preservesDimensions() throws {
        try assertSize(width: 960, height: 960, expectedWidth: 960, expectedHeight: 960)
    }

    func test_process_smallImage_doesNotUpscale() throws {
        try assertSize(width: 160, height: 120, expectedWidth: 160, expectedHeight: 120)
    }

    func test_process_rotatedJPEG_appliesOrientationToPixels() throws {
        let sut = makeSUT()
        let input = try makeImage(width: 800, height: 600, orientation: .right)

        let output = try sut.process(input)

        let source = try XCTUnwrap(CGImageSourceCreateWithData(output as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.width, 600)
        XCTAssertEqual(image.height, 800)
        // A second rotation by a metadata-aware viewer would turn the photo sideways.
        let metadata = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let orientation = metadata?[kCGImagePropertyOrientation] as? UInt32
        XCTAssertEqual(orientation ?? 1, CGImagePropertyOrientation.up.rawValue)
    }

    func test_process_emptyData_throws() {
        let sut = makeSUT()
        XCTAssertThrowsError(try sut.process(Data()))
    }

    func test_process_invalidData_throws() {
        let sut = makeSUT()
        XCTAssertThrowsError(try sut.process(Data("invalid image".utf8)))
    }

    private func assertSize(
        width: Int, height: Int, expectedWidth: Int, expectedHeight: Int,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let sut = makeSUT()
        let input = try makeImage(width: width, height: height)

        let output = try sut.process(input)

        let source = try XCTUnwrap(CGImageSourceCreateWithData(output as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.width, expectedWidth, file: file, line: line)
        XCTAssertEqual(image.height, expectedHeight, file: file, line: line)
    }

    /// Generate fixtures in memory so tests never need photo library access.
    private func makeImage(
        width: Int, height: Int, orientation: CGImagePropertyOrientation? = nil
    ) throws -> Data {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        let image = try XCTUnwrap(context.makeImage())
        let data = NSMutableData()
        let type: UTType = orientation == nil ? .png : .jpeg
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil))
        var metadata: [CFString: Any] = [:]
        if let orientation {
            metadata[kCGImagePropertyOrientation] = orientation.rawValue
        }
        CGImageDestinationAddImage(destination, image, metadata as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
        return data as Data
    }
}
