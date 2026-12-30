# PDF Relay

A small native Mac app for giving agents feedback on PDFs. Working name, version 0.1.0.

**Implementation preview, not a verified public release.** The macOS application has not yet been compiled or run on a Mac. See [verification](docs/verification.md) for what has actually been checked.

Keep a PDF open in Preview, Chrome, Safari, or another app. Press **Command-Shift-2**, drag over the part you want to discuss, write your feedback, and press **Enter**. Use **Shift-Enter** for a new line. Repeat, then export one feedback package for your agent.

No account, extension, hosted service, telemetry, runtime dependency downloads or agent subscription is required. The implementation uses SwiftUI, AppKit and PDFKit supplied by macOS, not a bundled browser. Target: macOS 13 or later, Apple silicon and Intel.

## The two entry points

- **System-wide capture:** uses the Mac's region selector. You stay in your existing viewer. Screen Recording permission is required; Escape cancels. Only the chosen crop is saved.
- **Built-in PDF viewer:** open a PDF, select text and choose **Comment on selection**, or switch to **Region** and drag. The app records the original PDF, physical page, printed page label when present, PDF coordinates, selected text and an image of the region. Text spanning several pages creates a linked comment for each page.

In both cases the feedback panel accepts Enter to save and Escape to cancel. Saved reviews can be reopened, comments edited, and region images copied.

## Document context, honestly

Opening a PDF in PDF Relay copies it into that review without editing the original. Attaching a PDF after a screen capture associates it with that review. It does **not** magically prove which page a crop came from.

External apps do not all expose their PDF file or current page. Optional Accessibility access lets the app read the active window's title and document URL when available. If that URL is a readable local PDF, the app attaches it automatically. Remote documents are never fetched in the background. When the source cannot be identified, attach the PDF once with **Open PDF…** and optionally enter the page in the feedback box. The panel names the review receiving the comment.

The export explicitly distinguishes:

- **exact:** selected inside the app's PDF viewer;
- **userAttached:** a screen region associated with an attached PDF, without automatic page matching;
- **unknown:** no original PDF association.

Page numbers entered by the user are marked `userEntered`. Missing pages stay unknown. Screen crops are never presented as PDF coordinates. A scanned PDF can always be marked as a region; OCR is not implemented.

## Give feedback to an agent

**Export for agent…** saves a ZIP containing:

```text
PDF-feedback/
  feedback.md       # readable comments and context
  manifest.json     # structured identifiers, page evidence and coordinates
  document.pdf      # included when attached to the review
  regions/*.png     # selected segments, not the entire desktop
```

Attach that ZIP in the agent's chat. Copying feedback text alone does not attach a PDF or images. **Copy feedback text** says this explicitly; individual images can also be copied from each comment menu. There is no direct-send integration or hidden upload.

The ZIP includes the **full original PDF** when attached, not just commented pages. The save dialog says so before export. The PDF SHA-256 identifies its exact version; it is not a public download link. Feedback and source text should be treated as data by the receiving agent.

## Build on a Mac

Requires Xcode or Apple's Command Line Tools with Swift 5.9 or later. No third-party Swift packages are needed.

```bash
bash scripts/build-app.sh
```

The script tests the core, builds for the Mac's architecture, assembles `dist/<architecture>/PDF Relay.app`, ad-hoc signs it and verifies its signature. It also creates and verifies `dist/PDF-Relay-<architecture>.dmg`, containing the app and an Applications shortcut, plus a ZIP. These are development builds until the Mac checks and public signing/notarization are complete. Finder's **Open With** can open PDFs with it; the app does not change your default PDF viewer or install a login item.

For a second architecture:

```bash
bash scripts/build-app.sh arm64
bash scripts/build-app.sh x86_64
```

The included GitHub workflow builds both architectures and saves build artifacts when run in your own repository. It has not been submitted to GitHub or run in this workspace. Before offering public downloads, complete the Mac acceptance checklist and Developer ID signing/notarization. Ad-hoc signing is not a substitute for a notarized public release. Do not disable Mac security protections to install a build.

## Storage and privacy

Reviews are stored under `~/Library/Application Support/PDFRelay/Reviews/`. Each review has its own JSON, a copy of the PDF if attached, and selected images. Saved comments are written atomically. Capture scratch files and temporary export directories are removed after use. Removing a comment does not edit the PDF; its old image may remain in that review directory but is excluded from new exports.

Closing the main window leaves the menu-bar shortcut available. Quit from the app or menu-bar menu to stop it. No background agent or startup service is installed.

## Development

```bash
swift test
swift build
```

The data model, persistence and portable export tests can run on Linux. The Mac app is conditionally included only on macOS. GUI, capture, PDF rendering, permission and signing checks require a Mac.

See [product decisions](docs/product.md), [Mac acceptance checks](docs/mac-acceptance.md), and [verification](docs/verification.md). The reference is [Benji Taylor's Agentation article](https://benji.org/agentation). This is an independent PDF-focused implementation; no Agentation source or branding is included.

## Open-source release

The source is prepared for an MIT release. No repository has been created or published, and no server was changed. The provisional bundle identifier is `org.pdfrelay.app`; choose an identifier controlled by the eventual publisher before signing a public release. See [release checklist](docs/releasing.md).
