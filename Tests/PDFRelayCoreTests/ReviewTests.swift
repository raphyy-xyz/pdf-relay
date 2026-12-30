import XCTest
@testable import PDFRelayCore

final class ReviewTests: XCTestCase {
    var temp: URL!
    override func setUpWithError() throws {
        temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: temp) }
    func testRoundTripAndPortablePackage() throws {
        let store = try ReviewStore(root: temp.appendingPathComponent("reviews"))
        var review = Review(title: "Contract", document: DocumentReference(name: "contract.pdf", sha256: "abc123", pageCount: 9))
        var annotation = Annotation(note: "Clarify the cancellation period.", kind: "pdfText", image: "regions/one.png", page: 4, pageEvidence: "pdfDocument", documentAssociation: "exact")
        annotation.selectedText = "Thirty days"; annotation.region = Region(x: 10, y: 20, width: 90, height: 12)
        review.annotations = [annotation]
        try store.save(review)
        let crop = try store.file(annotation.image, in: review.id)
        try FileManager.default.createDirectory(at: crop.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data([1, 2, 3]).write(to: crop)
        try Data("pdf fixture".utf8).write(to: store.file("document.pdf", in: review.id))
        XCTAssertEqual(try store.load(), [review])
        let output = temp.appendingPathComponent("portable")
        try store.export(review, to: output, includePDF: true)
        XCTAssertEqual(try Data(contentsOf: output.appendingPathComponent("regions/one.png")), Data([1, 2, 3]))
        XCTAssertEqual(try Data(contentsOf: output.appendingPathComponent("document.pdf")), Data("pdf fixture".utf8))
        let markdown = try String(contentsOf: output.appendingPathComponent("feedback.md"))
        XCTAssertTrue(markdown.contains("Physical page: 4 (pdfDocument)"))
        XCTAssertTrue(markdown.contains("PDF included: document.pdf"))
        XCTAssertTrue(markdown.contains("> Thirty days"))
        let manifest = try JSONDecoder().decode(Review.self, from: Data(contentsOf: output.appendingPathComponent("manifest.json")))
        XCTAssertEqual(manifest, review)
    }
    func testCaptureNeverClaimsExactPageOrDocument() throws {
        var review = Review(title: "Unidentified PDF")
        review.annotations = [Annotation(note: "Change this heading", kind: "screenRegion", image: "regions/crop.png")]
        let md = review.markdown()
        XCTAssertTrue(md.contains("Original PDF not attached"))
        XCTAssertTrue(md.contains("Page: unknown"))
        XCTAssertTrue(md.contains("Document association: unknown"))
        XCTAssertFalse(md.contains("PDF included:"))
    }
    func testCopyWarnsThatFilesAreNotAttached() {
        let review = Review(title: "Notes", document: DocumentReference(name: "notes.pdf", sha256: "a", pageCount: 1))
        XCTAssertTrue(review.markdown().contains("PDF is NOT attached by copying this text."))
    }
    func testUserAttachedCapturePreservesUncertainty() {
        var review = Review(title: "Contract")
        review.annotations = [Annotation(note: "Move this", kind: "screenRegion", image: "regions/a.png", page: 2,
                                         pageEvidence: "userEntered", documentAssociation: "userAttached")]
        XCTAssertTrue(review.markdown().contains("not been automatically matched"))
        XCTAssertTrue(review.markdown().contains("Physical page: 2 (userEntered)"))
    }
    func testUnsafeImagePathsAndSymlinksAreRejected() throws {
        let store = try ReviewStore(root: temp.appendingPathComponent("reviews"))
        let id = UUID()
        for path in ["../secret", "/etc/passwd", "regions/../../secret", "regions//x", "regions/./x", "regions\\x", ""] {
            XCTAssertThrowsError(try store.file(path, in: id))
        }
        try FileManager.default.createDirectory(at: store.directory(for: id), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: store.directory(for: id).appendingPathComponent("regions"), withDestinationURL: temp)
        XCTAssertThrowsError(try store.file("regions/outside.png", in: id))
    }
    func testFailedExportDoesNotCreatePartialPackage() throws {
        let store = try ReviewStore(root: temp.appendingPathComponent("reviews"))
        var review = Review(title: "Missing image")
        review.annotations = [Annotation(note: "Fix", kind: "screenRegion", image: "regions/missing.png")]
        let output = temp.appendingPathComponent("export")
        XCTAssertThrowsError(try store.export(review, to: output, includePDF: false))
        XCTAssertFalse(FileManager.default.fileExists(atPath: output.path))
    }
    func testMissingOriginalPDFCannotBeSilentlyOmitted() throws {
        let store = try ReviewStore(root: temp.appendingPathComponent("reviews"))
        let review = Review(title: "Missing PDF", document: DocumentReference(name: "source.pdf", sha256: "a", pageCount: 1))
        XCTAssertThrowsError(try store.export(review, to: temp.appendingPathComponent("export"), includePDF: true))
    }
    func testEmptyCommentsAreRejected() throws {
        let store = try ReviewStore(root: temp.appendingPathComponent("reviews"))
        var review = Review(title: "Empty")
        review.annotations = [Annotation(note: " \n", kind: "screenRegion", image: "regions/a.png")]
        XCTAssertThrowsError(try store.save(review))
    }
    func testExistingExportsAreNeverOverwrittenByStore() throws {
        let store = try ReviewStore(root: temp.appendingPathComponent("reviews"))
        let review = Review(title: "Empty")
        let output = temp.appendingPathComponent("existing")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        XCTAssertThrowsError(try store.export(review, to: output, includePDF: false))
    }
    func testCorruptReviewIsReportedAndPreserved() throws {
        let store = try ReviewStore(root: temp.appendingPathComponent("reviews"))
        let review = Review(title: "Broken")
        try store.save(review)
        let path = store.directory(for: review.id).appendingPathComponent("review.json")
        try Data("broken".utf8).write(to: path)
        XCTAssertThrowsError(try store.load())
        XCTAssertEqual(try String(contentsOf: path), "broken")
    }
}
