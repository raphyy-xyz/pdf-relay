# Verification

Status: implementation preview. **No downloadable Mac app has been built or verified yet.**

Checked on 30 December 2026 in the Linux workspace using the official Swift 6.0.3 Ubuntu 24.04 toolchain. The server lacked compiler headers/linker libraries, so those were unpacked into a temporary local toolchain directory; no system packages were installed. This toolchain is not part of the project or delivery archive.

## Passed

- 10 core XCTest tests, 0 failures: persistence round-trip, portable export contents, unknown page/document evidence, copy attachment warning, user-attached uncertainty, empty comments, missing images, missing PDFs, existing export protection, corrupt review preservation, traversal and symlink rejection. Some behaviours are covered together in one test.
- Core module and tests compiled and ran on Linux. Native platform code is excluded from that build.
- Swift frontend syntax parsing of the native application, SwiftUI views and native rendering code.
- `bash -n scripts/build-app.sh`.
- Parsing the bundle Info.plist and checking bundle/document type metadata.
- Source review found and fixed an export path issue where resolving a non-existent leaf did not reject a symlink parent. The failing test then passed after explicit linked-component validation.

The effective local test command was `swift test -Xswiftc -sdk -Xswiftc <temporary-local-Linux-SDK>`, with local compiler/runtime paths configured outside the project. A standard configured Swift development machine can use `swift test` directly. Linux toolchain discovery printed warnings about its temporary SDK layout; the final build and XCTest run exited successfully.

## Not checked, not claimed

- Full macOS typechecking or compilation against AppKit, SwiftUI, PDFKit and Carbon.
- Mac GUI rendering, menu-bar lifecycle, global shortcut delivery and shortcut conflicts.
- Screen Recording permission prompts/denials, native region selection, full-screen Spaces and multiple displays.
- Preview/Chrome/Safari Accessibility metadata or automatic local-document attachment.
- Native selection/crop matching, including rotated and offset crop boxes. Two macOS-only rendering tests are provided but were not executed here.
- Clipboard behaviour, Finder Open With, save-panel replacement and ZIP execution on a Mac.
- A signed/notarized installable app or public GitHub release. The GitHub workflow is prepared but has not run.

The required next gate is a macOS build followed by the real Preview/Chrome interaction checks in `mac-acceptance.md`. Native errors must be fixed before describing the product as working or installable.
