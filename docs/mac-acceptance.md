# Mac acceptance checklist

Not yet executed. These checks are required before claiming that the Mac app works or distributing a public release.

## Build and installation

- [ ] Run `bash scripts/build-app.sh arm64` on a Mac; build/typecheck the entire SwiftUI/AppKit target.
- [ ] Run `bash scripts/build-app.sh x86_64`; verify architecture with `file` and signature with `codesign --verify --deep --strict`.
- [ ] Launch the app bundle, not just `swift run`; confirm native workspace, menu-bar item and Dock reopening.
- [ ] Open a PDF with Finder → Open With → PDF Relay; default PDF viewer stays unchanged.
- [ ] Quit stops the shortcut and menu-bar item; closing only the main window leaves capture available.

## The user's primary workflow

- [ ] Open a known PDF in Preview; press Command-Shift-2, select a region, type, Enter. Comment and matching crop appear in the intended review.
- [ ] Repeat in Chrome, Safari and another browser's PDF viewer, including a downloaded file and an authenticated remote document. Do not claim automatic source access if unavailable.
- [ ] Test Retina and non-Retina displays, a secondary display, different display origins and a full-screen viewer. The system selector and floating panel must appear on the correct Space/display.
- [ ] Escape cancels the selector; Escape and the panel close button cancel the draft without a saved comment.
- [ ] Shift-Enter adds a line; Enter saves; empty text shows an inline error and retains the draft.
- [ ] Shortcut conflict produces the visible fallback message; menu-bar Capture still works.
- [ ] Screen Recording denial produces an actionable error, with no fallback attempting to bypass it.
- [ ] After granting permission and restarting, capture works. Optional Accessibility is independently optional.
- [ ] Optional context captures only the front window's title/document URL. Confirm actual fields exposed by Preview and Chrome; absent fields remain absent.
- [ ] A readable local AXDocument PDF attaches to the right review; remote URLs are not automatically downloaded.
- [ ] Active review is visible in the comment panel; opening another PDF during a draft is deferred until the draft is saved/cancelled.

## PDF anchors and image accuracy

- [ ] Select one line, several lines and text across pages. Confirm one-based physical page, printed label, selected text and image match.
- [ ] Check crop-box offsets and page rotations of 0, 90, 180 and 270 degrees. Rendering is not accepted until selected PDF regions match images pixel-for-pixel in these fixtures.
- [ ] Test a scanned PDF, a two-column PDF, ligatures, Unicode and an empty area. Region mode works; no invented text or page identifiers.
- [ ] Drag a region backwards, partly beyond a page, or across two pages. Only the start page's intersecting region is recorded; visual overlay matches that scope.
- [ ] Text selection, trackpad scrolling, zoom and Region mode do not fight PDFKit's internal subviews.
- [ ] Try a locked PDF; error is clear and existing review stays unchanged.

## Persistence and handoff

- [ ] Relaunch; comments and attached PDFs return with their original associations.
- [ ] Save on a read-only/full destination; show an error and retain the draft.
- [ ] Edit and remove one comment; original PDF hash stays unchanged; other comments remain.
- [ ] Export ZIP; open it in a different folder/machine. Every Markdown image path resolves, the PDF hash matches and manifest page evidence is correct.
- [ ] Copy feedback text; paste into an agent chat and verify the missing-attachments wording. Copy an individual crop separately.
- [ ] Export to an existing ZIP, cancel replacement, and confirm the old archive remains untouched.
- [ ] No network requests occur while capturing, importing, editing or exporting.

## Public release gate

- [ ] Complete `docs/releasing.md`, including Developer ID signing, notarization and first-launch testing on a separate Mac.
