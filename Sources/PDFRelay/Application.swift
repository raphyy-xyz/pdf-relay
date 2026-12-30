import AppKit
import SwiftUI
import PDFKit
import CryptoKit
import Carbon
import ApplicationServices
import UniformTypeIdentifiers
import PDFRelayCore

struct CaptureContext {
    var app: String?
    var title: String?
    var documentURL: URL?
}

struct DraftSegment: Identifiable {
    var id = UUID()
    var image: NSImage
    var kind: String
    var page: Int?
    var pageLabel: String?
    var text: String?
    var surroundingText: String?
    var region: Region?
    var context = CaptureContext()
}

struct Draft: Identifiable {
    var id = UUID()
    var reviewID: UUID
    var reviewTitle: String = ""
    var segments: [DraftSegment]
}

@MainActor final class Workspace: ObservableObject {
    let store: ReviewStore
    @Published var reviews: [Review] = []
    @Published var selectedID: UUID?
    @Published var document: PDFDocument?
    @Published var useRegionTool = false
    @Published var status = "Saved on this Mac. Nothing is uploaded."
    @Published var error: String?
    @Published var capturing = false
    @Published var shortcutAvailable = true
    @Published var hasSelection = false
    weak var pdfView: RelayPDFView?
    var mainWindow: NSWindow?
    private var draftPanel: NSPanel?
    private var captureProcess: Process?
    private var pendingOpen: URL?
    private var captureScratch: URL?
    private var hotKey: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var observation: NSObjectProtocol?
    private var tray: NSStatusItem?

    init(store: ReviewStore) {
        self.store = store
        do { reviews = try store.load() } catch { self.error = error.localizedDescription }
        selectedID = reviews.first?.id
        reloadDocument()
        observation = NotificationCenter.default.addObserver(forName: .PDFViewSelectionChanged,
            object: nil, queue: .main) { [weak self] notification in
                DispatchQueue.main.async {
                    guard let view = notification.object as? PDFView else { return }
                    self?.hasSelection = !(view.currentSelection?.string ?? "").isEmpty
                }
            }
    }
    var current: Review? { reviews.first { $0.id == selectedID } }
    func select(_ id: UUID?) { selectedID = id; reloadDocument() }
    func reloadDocument() {
        hasSelection = false
        if let review = current, review.document != nil {
            do { document = PDFDocument(url: try store.file("document.pdf", in: review.id)) }
            catch { document = nil; self.error = error.localizedDescription }
        } else { document = nil }
    }
    func persist(_ input: Review) throws {
        var review = input; review.updatedAt = Date()
        try store.save(review)
        if let index = reviews.firstIndex(where: { $0.id == review.id }) { reviews[index] = review }
        else { reviews.insert(review, at: 0) }
    }
    func show() { mainWindow?.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true) }
    func openPDF() {
        guard draftPanel == nil, !capturing else { status = "Finish or cancel the current comment first."; return }
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.pdf]; panel.allowsMultipleSelection = false
        panel.message = "The PDF stays on this Mac. Your original file is never edited."
        if panel.runModal() == .OK, let url = panel.url { importPDF(url) }
    }
    func importPDF(_ url: URL) {
        guard draftPanel == nil, !capturing else { pendingOpen = url; return }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            guard let pdf = PDFDocument(data: data), pdf.pageCount > 0 else {
                throw NSError(domain: "PDFRelay", code: 1, userInfo: [NSLocalizedDescriptionKey: "This file could not be opened as a PDF."])
            }
            guard !pdf.isLocked else {
                throw NSError(domain: "PDFRelay", code: 2, userInfo: [NSLocalizedDescriptionKey: "This PDF is locked. Open an unlocked copy to attach its contents."])
            }
            let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            if let existing = reviews.first(where: { $0.document?.sha256 == hash }) { select(existing.id); show(); return }
            let reference = DocumentReference(name: url.lastPathComponent, sha256: hash, pageCount: pdf.pageCount)
            var review = current?.document == nil ? (current ?? Review(title: url.deletingPathExtension().lastPathComponent))
                                                 : Review(title: url.deletingPathExtension().lastPathComponent)
            review.title = url.deletingPathExtension().lastPathComponent
            review.document = reference
            for index in review.annotations.indices where review.annotations[index].kind == "screenRegion" {
                review.annotations[index].documentAssociation = "userAttached"
            }
            let folder = store.directory(for: review.id)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: folder.appendingPathComponent("document.pdf"), options: .atomic)
            try persist(review); select(review.id)
            status = "PDF attached. Select text here, or capture it in any app with ⌘⇧2."
            show()
        } catch { self.error = error.localizedDescription }
    }
    func newReview() {
        guard draftPanel == nil, !capturing else { status = "Finish or cancel the current comment first."; return }
        do {
            let review = Review(title: "Screen feedback · " + Date().formatted(date: .abbreviated, time: .shortened))
            try persist(review); select(review.id)
        } catch { self.error = error.localizedDescription }
    }
    func capture() {
        guard !capturing, draftPanel == nil else { return }
        let context = frontContext()
        if let source = context.documentURL, source.isFileURL, source.pathExtension.lowercased() == "pdf",
           FileManager.default.isReadableFile(atPath: source.path) {
            importPDF(source)
        }
        if selectedID == nil { newReview() }
        guard let id = selectedID else { return }
        // Request capture consent explicitly. A denial is never worked around.
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
            error = "Allow PDF Relay in System Settings → Privacy & Security → Screen & System Audio Recording, then reopen the app. No capture was saved."
            return
        }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("pdf-relay-" + UUID().uuidString, isDirectory: true)
        do { try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true) }
        catch { self.error = error.localizedDescription; return }
        let output = tmp.appendingPathComponent("region.png")
        capturing = true; captureScratch = tmp
        mainWindow?.orderOut(nil)
        let process = Process(); process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-i", "-s", "-x", "-t", "png", output.path]
        process.terminationHandler = { [weak self] process in
            DispatchQueue.main.async {
                guard let self else { return }
                self.capturing = false; self.captureProcess = nil
                if process.terminationStatus == 0, let image = NSImage(contentsOf: output) {
                    self.present(Draft(reviewID: id, segments: [DraftSegment(image: image, kind: "screenRegion", context: context)]))
                } else {
                    self.status = "Capture cancelled. Nothing was added."
                    self.processPendingOpen()
                }
                try? FileManager.default.removeItem(at: tmp)
                self.captureScratch = nil
            }
        }
        captureProcess = process
        // Let this app's window leave the screen before the system selector starts.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            do { try process.run() }
            catch {
                self?.capturing = false; self?.captureProcess = nil
                try? FileManager.default.removeItem(at: tmp)
                self?.error = error.localizedDescription; self?.show()
            }
        }
    }
    private func frontContext() -> CaptureContext {
        guard let app = NSWorkspace.shared.frontmostApplication else { return CaptureContext() }
        var result = CaptureContext(app: app.localizedName)
        // Accessibility is optional. Only read the active window title/document, never other windows.
        guard AXIsProcessTrusted() else { return result }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        var raw: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &raw) == .success,
              let raw, CFGetTypeID(raw) == AXUIElementGetTypeID() else { return result }
        let window = unsafeBitCast(raw, to: AXUIElement.self)
        var title: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &title) == .success {
            result.title = title as? String
        }
        var document: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, kAXDocumentAttribute as CFString, &document) == .success,
           let value = document as? String { result.documentURL = URL(string: value) }
        return result
    }
    func enableContext() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        status = "Optional Accessibility access adds the active window title and document link when the app exposes them."
    }
    func annotateSelection() {
        guard draftPanel == nil, !capturing, let review = current, let view = pdfView,
              let selection = view.currentSelection, let pdf = document else { return }
        var segments: [DraftSegment] = []
        for page in selection.pages {
            let rect = selection.bounds(for: page).insetBy(dx: -8, dy: -8).intersection(page.bounds(for: .cropBox))
            guard !rect.isEmpty, let image = Self.image(page: page, region: rect) else { continue }
            let lines = selection.selectionsByLine().filter { $0.pages.contains(page) }.compactMap { $0.string }
            segments.append(DraftSegment(image: image, kind: "pdfText", page: pdf.index(for: page) + 1,
                pageLabel: page.label, text: lines.joined(separator: "\n"), surroundingText: String((page.string ?? "").prefix(6000)),
                region: Region(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height)))
        }
        if !segments.isEmpty { present(Draft(reviewID: review.id, segments: segments)) }
    }
    func annotateRegion(page: PDFPage, region: NSRect) {
        guard draftPanel == nil, !capturing, let review = current, let pdf = document,
              let image = Self.image(page: page, region: region) else { return }
        let segment = DraftSegment(image: image, kind: "pdfRegion", page: pdf.index(for: page) + 1,
            pageLabel: page.label, text: page.selection(for: region)?.string,
            surroundingText: String((page.string ?? "").prefix(6000)),
            region: Region(x: region.minX, y: region.minY, width: region.width, height: region.height))
        present(Draft(reviewID: review.id, segments: [segment]))
    }
    static func image(page: PDFPage, region: NSRect) -> NSImage? {
        PDFRegionRenderer.image(page: page, region: region)
    }
    func present(_ input: Draft) {
        guard draftPanel == nil else { return }
        var draft = input
        draft.reviewTitle = reviews.first(where: { $0.id == draft.reviewID })?.title ?? "Current review"
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 440, height: 480),
                            styleMask: [.titled, .closable, .utilityWindow], backing: .buffered, defer: false)
        panel.title = "Add feedback"; panel.level = .floating; panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: DraftEditor(draft: draft,
            onSave: { [weak self] note, page in try self?.save(draft: draft, note: note, manualPage: page) },
            onCancel: { [weak self] in self?.dismissDraft() }))
        panel.delegate = appDelegate
        draftPanel = panel
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) {
            let frame = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: min(max(NSEvent.mouseLocation.x - 220, frame.minX), max(frame.minX, frame.maxX - 440)),
                                         y: max(frame.minY, min(NSEvent.mouseLocation.y - 480, frame.maxY - 480))))
        } else { panel.center() }
        panel.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
    }
    private func save(draft: Draft, note: String, manualPage: Int?) throws {
        guard let index = reviews.firstIndex(where: { $0.id == draft.reviewID }) else { return }
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !note.isEmpty else { throw ReviewError.emptyNote }
        var review = reviews[index]
        if let page = manualPage, let doc = review.document, page > doc.pageCount {
            throw NSError(domain: "PDFRelay", code: 3, userInfo: [NSLocalizedDescriptionKey: "This PDF has \(doc.pageCount) pages. Enter a page within that range."])
        }
        for segment in draft.segments {
            let id = UUID(), relative = "regions/\(UUID().uuidString).png"
            guard let tiff = segment.image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                  let png = rep.representation(using: .png, properties: [:]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            let target = try store.file(relative, in: review.id)
            try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try png.write(to: target, options: .atomic)
            let exact = segment.kind != "screenRegion"
            var item = Annotation(note: note, kind: segment.kind, image: relative,
                page: segment.page ?? manualPage,
                pageEvidence: exact ? "pdfDocument" : (manualPage == nil ? "unknown" : "userEntered"),
                documentAssociation: exact ? "exact" : (review.document == nil ? "unknown" : "userAttached"))
            item.id = id; item.groupID = draft.id; item.selectedText = segment.text
            item.nearbyText = segment.surroundingText; item.pageLabel = segment.pageLabel; item.region = segment.region
            item.coordinateSpace = exact ? "PDF page points, crop box, bottom-left origin" : nil
            item.sourceApp = segment.context.app; item.sourceTitle = segment.context.title
            item.sourceURL = segment.context.documentURL?.absoluteString
            review.annotations.append(item)
        }
        try persist(review)
        status = "Feedback saved. Use ⌘⇧2 for another region, or export when ready."
        dismissDraft()
    }
    func dismissDraft() {
        draftPanel?.delegate = nil; draftPanel?.close(); draftPanel = nil
        processPendingOpen()
    }
    private func processPendingOpen() {
        if let url = pendingOpen { pendingOpen = nil; importPDF(url) }
    }
    func windowShouldClose(_ window: NSWindow) -> Bool {
        if window === draftPanel { dismissDraft(); return false }
        return true
    }
    func copyFeedback() {
        guard let review = current, !review.annotations.isEmpty else { return }
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(review.markdown(), forType: .string)
        status = "Feedback copied. Export the package too so your agent receives the images and PDF."
    }
    func copyImage(_ annotation: Annotation) {
        guard let review = current else { return }
        do {
            guard let image = NSImage(contentsOf: try store.file(annotation.image, in: review.id)) else { throw CocoaError(.fileReadUnknown) }
            NSPasteboard.general.clearContents(); NSPasteboard.general.writeObjects([image])
            status = "Region image copied."
        } catch { self.error = error.localizedDescription }
    }
    func edit(_ annotation: Annotation, note: String) {
        guard var review = current, let index = review.annotations.firstIndex(where: { $0.id == annotation.id }) else { return }
        review.annotations[index].note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        do { try persist(review); status = "Comment updated." } catch { self.error = error.localizedDescription }
    }
    func remove(_ annotation: Annotation) {
        guard var review = current else { return }
        let alert = NSAlert(); alert.messageText = "Remove this comment?"
        alert.informativeText = "Your PDF and other comments will stay unchanged."
        alert.addButton(withTitle: "Remove comment"); alert.addButton(withTitle: "Keep comment")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        review.annotations.removeAll { $0.id == annotation.id }
        do { try persist(review); status = "Comment removed." } catch { self.error = error.localizedDescription }
    }
    func export() {
        guard let review = current, !review.annotations.isEmpty else { return }
        let panel = NSSavePanel(); panel.allowedContentTypes = [.zip]
        panel.nameFieldStringValue = "PDF-feedback.zip"
        panel.message = review.document == nil ? "Includes your comments and marked images. No PDF is attached to this review." : "Includes the full PDF, your comments and marked images. Share it with your agent."
        guard panel.runModal() == .OK, let output = panel.url else { return }
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent("pdf-relay-export-" + UUID().uuidString)
        let folder = temp.appendingPathComponent("PDF-feedback")
        do {
            try store.export(review, to: folder, includePDF: true)
            let zip = temp.appendingPathComponent("feedback.zip")
            let process = Process(); process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            process.arguments = ["-c", "-k", "--sequesterRsrc", "--keepParent", folder.path, zip.path]
            try process.run(); process.waitUntilExit()
            guard process.terminationStatus == 0 else { throw CocoaError(.fileWriteUnknown) }
            // Atomic destination write also preserves an existing archive if preparation failed.
            try Data(contentsOf: zip).write(to: output, options: .atomic)
            status = "Package exported. Attach \(output.lastPathComponent) in your agent’s chat."
            NSWorkspace.shared.activateFileViewerSelecting([output])
        } catch { self.error = error.localizedDescription }
        try? FileManager.default.removeItem(at: temp)
    }
    func installShortcuts() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, _, data in
            guard let data else { return OSStatus(eventNotHandledErr) }
            let model = Unmanaged<Workspace>.fromOpaque(data).takeUnretainedValue()
            DispatchQueue.main.async { model.capture() }
            return noErr
        }
        let install = InstallEventHandler(GetApplicationEventTarget(), callback, 1, &eventType, pointer, &eventHandler)
        let id = EventHotKeyID(signature: OSType(0x50524446), id: 1)
        let registration = RegisterEventHotKey(UInt32(kVK_ANSI_2), UInt32(cmdKey | shiftKey), id, GetApplicationEventTarget(), 0, &hotKey)
        shortcutAvailable = install == noErr && registration == noErr
        if !shortcutAvailable { status = "⌘⇧2 is unavailable. Use Capture from the menu bar, or free that shortcut in System Settings." }
        tray = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        tray?.button?.image = NSImage(systemSymbolName: "text.bubble", accessibilityDescription: "PDF Relay")
        let menu = NSMenu()
        menu.addItem(withTitle: "Capture PDF region  ⌘⇧2", action: #selector(AppDelegate.capture), keyEquivalent: "")
        menu.addItem(withTitle: "Open PDF Relay", action: #selector(AppDelegate.showWorkspace), keyEquivalent: "")
        menu.addItem(.separator()); menu.addItem(withTitle: "Quit PDF Relay", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        for item in menu.items where item.action != #selector(NSApplication.terminate(_:)) { item.target = appDelegate }
        tray?.menu = menu
    }
    func cleanup() {
        captureProcess?.terminate()
        if let captureScratch { try? FileManager.default.removeItem(at: captureScratch) }
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let eventHandler { RemoveEventHandler(eventHandler) }
        if let observation { NotificationCenter.default.removeObserver(observation) }
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var workspace: Workspace?
    var initialURLs: [URL] = []
    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            let root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                .appendingPathComponent("PDFRelay/Reviews", isDirectory: true)
            let model = Workspace(store: try ReviewStore(root: root)); workspace = model
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1180, height: 780),
                styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            window.title = "PDF Relay"; window.minSize = NSSize(width: 940, height: 600)
            window.isReleasedWhenClosed = false; window.center(); window.delegate = self
            window.contentView = NSHostingView(rootView: WorkspaceView(model: model))
            model.mainWindow = window; buildMenu(); model.installShortcuts(); model.show()
            for url in initialURLs { model.importPDF(url) }; initialURLs = []
        } catch {
            let alert = NSAlert(error: error); alert.runModal(); NSApp.terminate(nil)
        }
    }
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let workspace else { initialURLs += urls; return }
        urls.forEach { workspace.importPDF($0) }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool { workspace?.show(); return true }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) { workspace?.cleanup() }
    func windowShouldClose(_ sender: NSWindow) -> Bool { workspace?.windowShouldClose(sender) ?? true }
    @objc func capture() { workspace?.capture() }
    @objc func showWorkspace() { workspace?.show() }
    @objc func openPDF() { workspace?.openPDF() }
    @objc func annotateSelection() { workspace?.annotateSelection() }
    @objc func exportFeedback() { workspace?.export() }
    func buildMenu() {
        let menu = NSMenu(), appItem = NSMenuItem(), fileItem = NSMenuItem(), editItem = NSMenuItem()
        let appMenu = NSMenu(); appMenu.addItem(withTitle: "About PDF Relay", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator()); appMenu.addItem(withTitle: "Quit PDF Relay", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu; menu.addItem(appItem)
        let file = NSMenu(title: "File")
        for (title, action, key) in [("Open PDF…", #selector(openPDF), "o"), ("Comment on selection", #selector(annotateSelection), "\r"), ("Export feedback…", #selector(exportFeedback), "e")] {
            let item = file.addItem(withTitle: title, action: action, keyEquivalent: key); item.target = self
        }
        fileItem.submenu = file; menu.addItem(fileItem)
        let edit = NSMenu(title: "Edit")
        for (title, action, key) in [("Undo", Selector(("undo:")), "z"), ("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"), ("Paste", #selector(NSText.paste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a")] {
            edit.addItem(withTitle: title, action: action, keyEquivalent: key)
        }
        editItem.submenu = edit; menu.addItem(editItem); NSApp.mainMenu = menu
    }
}

@MainActor var appDelegate: AppDelegate!
@main enum PDFRelayApplication {
    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        appDelegate = AppDelegate(); app.delegate = appDelegate; app.run()
    }
}
