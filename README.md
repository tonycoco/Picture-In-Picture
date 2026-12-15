# Picture-In-Picture for Safari

Toggle any HTML video's presentation mode from inline to picture-in-picture.

## Installation

To install Picture-In-Picture for Safari, download it from the Mac App Store. Then, open the app and follow the instructions.

[![Download on the Mac App Store](https://developer.apple.com/assets/elements/icons/download-on-the-mac-app-store/download-on-the-mac-app-store.svg)](https://apps.apple.com/app/picture-in-picture/id6475380719)

You will need to enable the extension in Safari's Extensions preferences. To do so, open Safari, go to Safari > Preferences, click on the Extensions tab, and check the box next to the Picture-In-Picture icon.

## Development

The app and Safari extension target macOS 12 or later. Open
`Picture-In-Picture.xcodeproj` in Xcode and select the Picture-In-Picture scheme.
For local Safari testing, configure signing for both targets, run the app,
and enable the extension in Safari Settings (Preferences on macOS 12).

Run the regression tests with Node.js 24 and build without signing from the
repository root. The tests use Node's built-in test runner and require no npm
install.

```sh
node --test Tests/*.test.js
xcodebuild -scheme Picture-In-Picture -configuration Release -destination 'generic/platform=macOS' CODE_SIGNING_ALLOWED=NO build
```

The tests simulate Safari messaging and video elements. To check playback in
Safari, open two windows with different videos and verify that the button
controls the clicked window. Try a page with a muted preview and an unmuted
playing video. Pause the PiP player and click again to exit. Navigate away
and back to check that the toolbar button becomes available again.
