#if canImport(PDFKit) && canImport(AppKit)
import AppKit
import PDFKit

public enum PDFRegionRenderer {
    /// Input is PDF page space, not screen space. PDFKit's transform accounts for crop origin and rotation.
    public static func image(page: PDFPage, region input: CGRect) -> NSImage? {
        let region = input.intersection(page.bounds(for: .cropBox))
        guard !region.isNull, !region.isEmpty else { return nil }
        let transformed = region.applying(page.transform(for: .cropBox))
        let scale = min(2, 2400 / max(transformed.width, transformed.height))
        let width = max(1, Int(ceil(transformed.width * scale)))
        let height = max(1, Int(ceil(transformed.height * scale)))
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.setFillColor(NSColor.white.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -transformed.minX, y: -transformed.minY)
        page.draw(with: .cropBox, to: context)
        guard let cg = context.makeImage() else { return nil }
        return NSImage(cgImage: cg, size: transformed.size)
    }
}
#endif
