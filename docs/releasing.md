# Public release checklist

Source is published at `raphyy-xyz/pdf-relay` with the project owner's approval. Mac development builds are being prepared for the owner to test; a notarized public app release remains separate. No hosted service or signing identity has been selected.

1. Choose the repository owner/name and final app identity. The working name and `org.pdfrelay.app` identifier are provisional.
2. Review and retain the MIT license if it fits the intended release. Verify ownership of any future contributed assets.
3. Run all native acceptance checks on both CPU families where available. Fix failures before publishing a binary.
4. Build release bundles on a Mac. For public binaries, sign the executable and bundle with the publisher's Developer ID Application identity and hardened runtime, then verify the signature. Keep signing credentials outside the repository and logs.
5. Submit signed ZIPs through Apple's notarization service with `xcrun notarytool`, wait for acceptance, staple tickets with `xcrun stapler`, validate, and recreate the ZIP. Stop on a rejected signature/notarization result; never disable Gatekeeper or instruct users to bypass a rejection.
6. Test the final download on a separate Mac, including quarantine/first-launch behaviour, Screen Recording and optional Accessibility permissions. Confirm it runs locally with no network service.
7. Publish source and final binaries only to the user's named destination, with release notes, checksums, minimum macOS version, permission explanations and actual known limitations.

The included GitHub workflow produces development build artifacts only; it does not sign with Developer ID, notarize or publish releases.
