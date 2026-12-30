import SwiftUI
import AppKit
import PDFKit
import PDFRelayCore

private let accent = Color(red: 0.79, green: 0.25, blue: 0.13)

struct WorkspaceView: View {
    @ObservedObject var model: Workspace
    var body: some View {
        HSplitView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Image(systemName: "text.bubble.fill").foregroundStyle(accent)
                    Text("PDF Relay").font(.system(size: 17, weight: .semibold))
                    Spacer()
                }.padding(20)
                HStack {
                    Text("REVIEWS").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
                    Spacer()
                    Button(action: model.newReview) { Image(systemName: "plus") }
                        .buttonStyle(.plain).help("New screen review").accessibilityLabel("New screen review")
                }.padding(.horizontal, 20).padding(.bottom, 8)
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(model.reviews) { review in
                            Button { model.select(review.id) } label: {
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: review.document == nil ? "viewfinder" : "doc.text")
                                        .foregroundStyle(model.selectedID == review.id ? accent : .secondary)
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(review.title).font(.system(size: 12, weight: .medium)).lineLimit(2)
                                        Text("\(review.annotations.count) comments").font(.system(size: 11)).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                                    .background(model.selectedID == review.id ? Color.primary.opacity(0.06) : .clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }.buttonStyle(.plain)
                        }
                    }.padding(.horizontal, 8)
                }
                Spacer(minLength: 12)
                VStack(alignment: .leading, spacing: 10) {
                    Label("Local on your Mac", systemImage: "lock").font(.system(size: 11, weight: .medium))
                    Text("No account. No browser extension.\nYour originals stay unchanged.")
                        .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Button("Add window context…", action: model.enableContext).font(.system(size: 11)).buttonStyle(.link)
                }.padding(20)
            }.frame(minWidth: 200, idealWidth: 220, maxWidth: 260)
                .background(Color(nsColor: .controlBackgroundColor))

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.current?.title ?? "A shorter path from PDF to feedback")
                            .font(.system(size: 16, weight: .semibold)).lineLimit(1)
                        Text(model.current?.document.map { "\($0.pageCount) pages · Original PDF attached" } ?? "Attach a PDF once to include the full document in your export")
                            .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Button("Open PDF…", action: model.openPDF)
                    Button(action: model.capture) {
                        Label(model.capturing ? "Selecting…" : "Capture · ⌘⇧2", systemImage: "viewfinder")
                    }.disabled(model.capturing).buttonStyle(.borderedProminent).tint(accent)
                }.padding(20)
                Divider()
                HSplitView {
                    if let document = model.document {
                        VStack(spacing: 0) {
                            HStack {
                                Picker("Selection", selection: $model.useRegionTool) {
                                    Text("Text").tag(false); Text("Region").tag(true)
                                }.pickerStyle(.segmented).frame(width: 150)
                                Spacer()
                                Button("Comment on selection", action: model.annotateSelection)
                                    .disabled(!model.hasSelection || model.useRegionTool)
                            }.padding(12)
                            PDFCanvas(document: document, model: model).frame(maxWidth: .infinity, maxHeight: .infinity)
                        }.frame(minWidth: 360)
                    } else {
                        VStack(alignment: .leading, spacing: 24) {
                            Image(systemName: "text.bubble").font(.system(size: 46, weight: .ultraLight)).foregroundStyle(accent)
                            Text("Point. Comment.\nPass it on.").font(.system(size: 34, weight: .semibold, design: .rounded))
                            VStack(alignment: .leading, spacing: 14) {
                                instruction("1", "Keep your PDF open", "Preview, Chrome, Safari, or another app.")
                                instruction("2", "Press ⌘⇧2 and select a region", "Write your feedback. Enter saves; Shift-Enter adds a line.")
                                instruction("3", "Export for your agent", "One package with comments, marked images and any attached PDF.")
                            }
                            Button("Open a PDF to include its context…", action: model.openPDF).buttonStyle(.link)
                            Text("You can also select text and regions in the built-in viewer. Scanned PDFs work with region selection.")
                                .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }.padding(36).frame(minWidth: 360, maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                            .background(Color(red: 0.985, green: 0.975, blue: 0.955))
                    }
                    VStack(spacing: 0) {
                        HStack {
                            Text("Feedback").font(.system(size: 13, weight: .semibold))
                            Spacer(); Text("\(model.current?.annotations.count ?? 0)").foregroundStyle(.secondary)
                        }.padding(16)
                        Divider()
                        if let review = model.current, !review.annotations.isEmpty {
                            ScrollView {
                                LazyVStack(alignment: .leading, spacing: 0) {
                                    ForEach(Array(review.annotations.enumerated()), id: \.element.id) { index, annotation in
                                        AnnotationRow(number: index + 1, annotation: annotation, model: model, reviewID: review.id)
                                        Divider()
                                    }
                                }
                            }
                        } else {
                            VStack(spacing: 12) {
                                Image(systemName: "bubble.left").font(.system(size: 25, weight: .light))
                                Text("Your feedback will appear here.").font(.system(size: 12))
                                Text("Capture a region or select text\nin an attached PDF to begin.")
                                    .font(.system(size: 11)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                            }.padding(20).frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        Divider()
                        VStack(spacing: 9) {
                            Button("Export for agent…", action: model.export).buttonStyle(.borderedProminent).tint(accent).frame(maxWidth: .infinity)
                            Button("Copy feedback text", action: model.copyFeedback).buttonStyle(.link)
                            Text("Copying text does not attach images.\nExport the package for full context.")
                                .font(.system(size: 10)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }.padding(16).disabled(model.current?.annotations.isEmpty ?? true)
                    }.frame(minWidth: 260, idealWidth: 290, maxWidth: 360)
                }
                Divider()
                HStack {
                    Image(systemName: "checkmark.circle").foregroundStyle(.secondary)
                    Text(model.status).lineLimit(2)
                    Spacer()
                }.font(.system(size: 11)).padding(.horizontal, 16).padding(.vertical, 10)
            }.frame(minWidth: 700)
        }
        .alert("PDF Relay", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("OK") { model.error = nil }
        } message: { Text(model.error ?? "") }
    }
    private func instruction(_ number: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number).font(.system(size: 11, weight: .semibold)).frame(width: 22, height: 22)
                .background(Color.primary.opacity(0.06)).clipShape(Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }
}

struct AnnotationRow: View {
    var number: Int
    var annotation: Annotation
    @ObservedObject var model: Workspace
    var reviewID: UUID
    @State private var editing = false
    @State private var note = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(String(format: "%02d", number)).font(.system(size: 11, weight: .semibold, design: .monospaced)).foregroundStyle(accent)
                Text(annotation.page.map { "Page \($0)" } ?? "Page not identified").font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                Menu {
                    Button("Edit comment") { note = annotation.note; editing = true }
                    Button("Copy region image") { model.copyImage(annotation) }
                    Button("Remove comment…") { model.remove(annotation) }
                } label: { Image(systemName: "ellipsis") }.menuStyle(.borderlessButton).frame(width: 20)
            }
            if let url = try? model.store.file(annotation.image, in: reviewID), let image = NSImage(contentsOf: url) {
                Image(nsImage: image).resizable().scaledToFit().frame(maxHeight: 140).frame(maxWidth: .infinity)
                    .background(Color.white).clipShape(RoundedRectangle(cornerRadius: 5))
            }
            if editing {
                TextEditor(text: $note).frame(height: 90).font(.system(size: 12))
                HStack {
                    Button("Save") { model.edit(annotation, note: note); if !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { editing = false } }
                    Button("Cancel") { editing = false }
                }
            } else {
                Text(annotation.note).font(.system(size: 13)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            }
            if annotation.kind == "screenRegion" {
                Text(annotation.documentAssociation == "userAttached" ? "Screen capture · PDF match unverified" : "Screen capture · no PDF attached")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
            }
        }.padding(16)
    }
}

struct DraftEditor: View {
    var draft: Draft
    var onSave: (String, Int?) throws -> Void
    var onCancel: () -> Void
    @State private var note = ""
    @State private var manualPage = ""
    @State private var error: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Feedback for your agent", systemImage: "text.bubble").font(.system(size: 15, weight: .semibold))
                Spacer()
                if draft.segments.count > 1 { Text("\(draft.segments.count) pages").font(.caption).foregroundStyle(.secondary) }
            }
            Text("Adding to: \(draft.reviewTitle)").font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            if let first = draft.segments.first {
                Image(nsImage: first.image).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: 150)
                    .background(Color.white).clipShape(RoundedRectangle(cornerRadius: 6))
                if let page = first.page {
                    Text("Page \(page) · PDF and selection included").font(.system(size: 11)).foregroundStyle(.secondary)
                } else {
                    HStack {
                        Text("Page, if known").font(.system(size: 11)).foregroundStyle(.secondary)
                        TextField("Optional", text: $manualPage).frame(width: 76).textFieldStyle(.roundedBorder)
                        Spacer()
                    }
                }
            }
            Text("What should change?").font(.system(size: 12, weight: .medium))
            FeedbackInput(text: $note, onSubmit: commit, onCancel: onCancel)
                .frame(minHeight: 100).background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(0.12)))
            if let error { Text(error).font(.system(size: 11)).foregroundStyle(.red) }
            HStack {
                Text("Enter saves · Shift-Enter adds a line").font(.system(size: 10)).foregroundStyle(.secondary)
                Spacer()
                Button("Cancel", action: onCancel).keyboardShortcut(.cancelAction)
                Button("Save feedback", action: commit).buttonStyle(.borderedProminent).tint(accent)
            }
        }.padding(20).frame(width: 440)
    }
    private func commit() {
        guard !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { error = "Write a comment before saving."; return }
        var page: Int?
        if !manualPage.trimmingCharacters(in: .whitespaces).isEmpty {
            guard let value = Int(manualPage.trimmingCharacters(in: .whitespaces)), value > 0 else {
                error = "Enter a page number of 1 or higher, or leave it empty."; return
            }
            page = value
        }
        do { try onSave(note, page) } catch { self.error = error.localizedDescription }
    }
}

final class SubmitTextView: NSTextView {
    var submit: (() -> Void)?
    var cancel: (() -> Void)?
    override func insertNewline(_ sender: Any?) {
        if NSEvent.modifierFlags.contains(.shift) { super.insertNewline(sender) } else { submit?() }
    }
    override func cancelOperation(_ sender: Any?) { cancel?() }
}

struct FeedbackInput: NSViewRepresentable {
    @Binding var text: String
    var onSubmit: () -> Void
    var onCancel: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView(); scroll.hasVerticalScroller = true; scroll.drawsBackground = false
        let view = SubmitTextView(frame: .zero)
        view.isRichText = false; view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false; view.isAutomaticTextReplacementEnabled = false
        view.font = .systemFont(ofSize: 14); view.textContainerInset = NSSize(width: 8, height: 9)
        view.isVerticallyResizable = true; view.isHorizontallyResizable = false
        view.autoresizingMask = [.width]; view.textContainer?.widthTracksTextView = true
        view.delegate = context.coordinator; view.submit = onSubmit; view.cancel = onCancel
        scroll.documentView = view
        DispatchQueue.main.async { view.window?.makeFirstResponder(view) }
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let view = scroll.documentView as? SubmitTextView else { return }
        if view.string != text { view.string = text }
        view.submit = onSubmit; view.cancel = onCancel
    }
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: FeedbackInput
        init(_ parent: FeedbackInput) { self.parent = parent }
        func textDidChange(_ notification: Notification) {
            if let view = notification.object as? NSTextView { parent.text = view.string }
        }
    }
}

final class SelectionOverlay: NSView {
    var rectangle: NSRect? { didSet { needsDisplay = true } }
    override var isOpaque: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func draw(_ dirtyRect: NSRect) {
        guard let rectangle else { return }
        NSColor.systemOrange.withAlphaComponent(0.18).setFill(); rectangle.fill()
        NSColor.systemOrange.setStroke(); let path = NSBezierPath(rect: rectangle); path.lineWidth = 2; path.stroke()
    }
}

final class RelayPDFView: PDFView {
    private let overlay = SelectionOverlay()
    var regionMode = false { didSet { overlay.isHidden = !regionMode; window?.invalidateCursorRects(for: self) } }
    var onRegion: ((PDFPage, NSRect) -> Void)?
    private var start: NSPoint?
    private var finish: NSPoint?
    override init(frame: NSRect) {
        super.init(frame: frame)
        overlay.isHidden = true; addSubview(overlay, positioned: .above, relativeTo: nil)
    }
    required init?(coder: NSCoder) { fatalError("PDF Relay creates its PDF view programmatically.") }
    override func layout() { super.layout(); overlay.frame = bounds }
    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        return regionMode && hit != nil ? self : hit
    }
    override func resetCursorRects() {
        super.resetCursorRects()
        if regionMode { addCursorRect(bounds, cursor: .crosshair) }
    }
    private func redrawSelection() {
        guard let start, let finish else { overlay.rectangle = nil; return }
        overlay.rectangle = NSRect(x: min(start.x, finish.x), y: min(start.y, finish.y),
            width: abs(finish.x-start.x), height: abs(finish.y-start.y))
    }
    override func mouseDown(with event: NSEvent) {
        guard regionMode else { super.mouseDown(with: event); return }
        start = convert(event.locationInWindow, from: nil); finish = start; redrawSelection()
    }
    override func mouseDragged(with event: NSEvent) {
        guard regionMode else { super.mouseDragged(with: event); return }
        finish = convert(event.locationInWindow, from: nil); redrawSelection()
    }
    override func mouseUp(with event: NSEvent) {
        guard regionMode, let start else { super.mouseUp(with: event); return }
        let end = convert(event.locationInWindow, from: nil)
        let rect = NSRect(x: min(start.x, end.x), y: min(start.y, end.y), width: abs(end.x-start.x), height: abs(end.y-start.y))
        self.start = nil; finish = nil; redrawSelection()
        guard rect.width > 4, rect.height > 4, let page = page(for: start, nearest: false) else { return }
        let converted = convert(rect, to: page).intersection(page.bounds(for: .cropBox))
        if !converted.isEmpty { onRegion?(page, converted) }
    }
}

struct PDFCanvas: NSViewRepresentable {
    var document: PDFDocument
    @ObservedObject var model: Workspace
    func makeNSView(context: Context) -> RelayPDFView {
        let view = RelayPDFView(frame: .zero); view.autoScales = true; view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical; view.displaysPageBreaks = true
        view.backgroundColor = NSColor(white: 0.91, alpha: 1)
        view.document = document; view.regionMode = model.useRegionTool
        view.onRegion = { [weak model] page, rect in model?.annotateRegion(page: page, region: rect) }
        model.pdfView = view
        return view
    }
    func updateNSView(_ view: RelayPDFView, context: Context) {
        if view.document !== document { view.document = document }
        view.regionMode = model.useRegionTool; model.pdfView = view
    }
}
