# Product decisions

## Goal

The user should be able to point at a PDF segment, type feedback and hand an agent the feedback with usable document context. Manual screenshot gathering and matching each image to a chat message should disappear.

The app must be usable while a PDF is open in Preview or a browser, primarily Chrome. The user does not want to maintain a custom browser extension. The latest direction prefers a lightweight downloadable Mac app, local execution and source suitable for public release. A services-server deployment is permitted if necessary, but it is unnecessary for this design.

## Chosen shape

A native Swift Mac app with a global shortcut and a menu-bar entry. System capture handles arbitrary visible PDF viewers; a native PDFKit viewer provides exact text/page anchors when available. No server, account, extension, Electron runtime or automatic external send.

The trade-off is explicit: a screen capture can reliably carry a picture, but no universal interface guarantees the underlying PDF and current page across every app. Instead of inventing that context, attach readable local files where exposed, let the user attach a PDF once otherwise, and mark source association and page evidence precisely. This first version implements region capture in external apps; it does not inject native text-highlighting controls into Preview or Chrome.

## Main flow

```mermaid
flowchart TD
  A[PDF open in any Mac viewer] --> B[Press Command-Shift-2]
  B --> C{Screen capture permitted?}
  C -->|No| D[Explain Mac permission and stop capture]
  C -->|Yes| E[Drag over the segment]
  E -->|Escape| F[Cancel with no comment]
  E --> G[Feedback panel with selected image and review name]
  G --> H[Type feedback and press Enter]
  H --> I[Save comment and crop locally]
  I --> B
  I --> J[Export for agent]
  J --> K[ZIP with notes, images and attached PDF]
  K --> L[User attaches ZIP in agent chat]
```

## Actions and surfaces

| Starting state | Action and context | Result | Surface |
| --- | --- | --- | --- |
| First launch | Read short instructions or open PDF | Clear shortcut and document context path | Main workspace |
| PDF in external viewer | Shortcut, system region selection | Image draft; only exposed source metadata included | System selector and floating panel |
| Screen permission denied | Explain permission; no alternate capture method | No image/comment saved | Permission message |
| Draft has empty comment | Enter | Inline explanation; draft retained | Floating panel |
| Draft has feedback | Enter | Comment and image persisted | Floating panel |
| Draft has unknown page | Leave optional field empty or enter physical page | Honest unknown or user-entered evidence | Floating panel |
| PDF attached | Select text, then Comment on selection | Exact page/text draft, one image per selected page | Native viewer |
| Scanned or visual region | Switch Region tool and drag | Exact page/region draft, text only if PDFKit supplies it | Native viewer |
| Existing comment | Edit, save, copy image or confirm removal | Updated local review; PDF untouched | Feedback sidebar |
| Review contains comments | Export for agent | Portable package, user chooses destination | Save dialog and Finder |
| User copies text | Copy | Text plus explicit missing-attachments instruction | Clipboard |

## Scenario checks from implementation review

- A first-time user has an empty state and global capture entry without importing a PDF.
- Cancellation does not create an annotation. The feedback panel stays open on validation or save failure.
- Importing an unrelated PDF creates a different review when the existing review already has a document. Identical PDF hashes reopen the existing review.
- Attaching a PDF to an unattached capture review marks the association as user-attached, not exact.
- The feedback panel displays its destination review to reduce accidental cross-document comments.
- Locked PDFs report that an unlocked copy is required. Scans support region selection without pretending OCR is present.
- Copying text cannot silently imply that an agent received image files.
- Export validates source files before making a package. Missing images/PDFs produce an error.
- Saved comments can be resumed after a relaunch; drafts not yet saved with Enter are not crash-persistent.

These are source-level findings, not claims that the Mac interaction has passed runtime testing. See the acceptance checklist.

## Delivery boundaries

This source is an implementation preview. Native compilation and interaction checks are required before distributing a working app. Public releases also require a publisher-controlled bundle identifier and signing/notarization.
