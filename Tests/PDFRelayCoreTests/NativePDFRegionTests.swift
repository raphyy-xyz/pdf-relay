#if canImport(PDFKit) && canImport(AppKit)
import AppKit
import PDFKit
import XCTest
@testable import PDFRelayCore

final class NativePDFRegionTests: XCTestCase {
    func testRotationsAndCropOffsetsKeepTheSelectedContent() throws {
        let source = NSImage(size: NSSize(width: 400, height: 300))
        source.lockFocus()
        NSColor.white.setFill(); NSRect(x: 0, y: 0, width: 400, height: 300).fill()
        NSColor.red.setFill(); NSRect(x: 40, y: 60, width: 80, height: 40).fill()
        source.unlockFocus()
        let page = try XCTUnwrap(PDFPage(image: source))
        for angle in [0, 90, 180, 270] {
            page.rotation = angle
            page.setBounds(CGRect(x: 10, y: 20, width: 360, height: 260), for: .cropBox)
            let crop = try XCTUnwrap(PDFRegionRenderer.image(page: page, region: CGRect(x: 45, y: 65, width: 70, height: 30)))
            let bitmap = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(crop.tiffRepresentation)))
            let center = try XCTUnwrap(bitmap.colorAt(x: bitmap.pixelsWide / 2, y: bitmap.pixelsHigh / 2)?.usingColorSpace(.deviceRGB))
            XCTAssertGreaterThan(center.redComponent, 0.8, "rotation \(angle)")
            XCTAssertLessThan(center.greenComponent, 0.2, "rotation \(angle)")
            XCTAssertLessThan(center.blueComponent, 0.2, "rotation \(angle)")
            let expectedWidth: CGFloat = angle == 90 || angle == 270 ? 30 : 70
            XCTAssertEqual(crop.size.width, expectedWidth, accuracy: 0.01)
        }
    }
    func testOutsideRegionDoesNotCreateAnImage() throws {
        let image = NSImage(size: NSSize(width: 100, height: 100))
        image.lockFocus()
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: 100, height: 100).fill()
        image.unlockFocus()
        let page = try XCTUnwrap(PDFPage(image: image))
        XCTAssertNil(PDFRegionRenderer.image(page: page, region: CGRect(x: -200, y: -200, width: 20, height: 20)))
    }
}
#endif
