# Lifeform

A quiet morning practice for iPhone, iPad and Mac. Each morning it takes you through a few principles of your creed, asks one short question for each, lets you speak your answers, and ends with one intention. Everything is kept in a log, and Apple Intelligence reflects on each day, week and month, on device.

![Drawing of the Today screen on the Mac, with principles shown as cards](docs/preview.png)

*A design preview of Today on the Mac, not a capture from the app. Some details have changed since.*

## Run it

You need a Mac with **Xcode 26** (for Apple Intelligence's Foundation Models framework).

1. In Xcode, choose **Integrate → Clone…** and paste `https://github.com/thartrich/lifeform.git`.
2. Double-click `Lifeform.xcodeproj`.
3. Select the **Lifeform** target → *Signing & Capabilities* → choose your Team. If Xcode says the bundle ID is taken, change `com.lifeform.app` to something of your own.
4. Pick **My Mac** or your iPhone as the run destination and press ⌘R.

To look at screens without running the app, open `Sources/Previews/PreviewData.swift` and show the canvas (⌥⌘↩). It has previews of every screen filled with example mornings.

`project.yml` is only there if you'd rather regenerate the project with XcodeGen. You can ignore it.

To get later changes, choose **Integrate → Pull…** in Xcode. The app's entries are stored on each device, not in this repository.

## About the history

The commits up to this README were rebuilt on December 30, 2026 from saved versions of the app, so their dates are when they were added here, not when the work was done.

## How it works

- **Season.** Name the time of life you're in and one commitment for it. Changing the commitment's form keeps the old form, the date and your reason.
- **Rhythm.** Daily, weekly, monthly or in your own time. How often Lifeform notifies you is a separate choice, from twice a day to never. It asks for permission only once you choose to be notified.
- **Practice.** Three breaths, a few principles, one intention.
- **Look back.** Whether you carried it, which life areas it touched, what gave energy and what drained it. No scores.
- **Principles.** Edit them in the app under Season. The starting set is `Sources/Principles/principles.json`.
- **Appearance.** Light, Dark or System, in Settings. White and black, with teal buttons. Colors live in `Sources/Theme/Theme.swift`.
- **Mac.** If you've chosen regular notifications, the practice opens the first time you unlock your Mac.

## Next steps

- **Sync between iPhone and Mac.** Today each device keeps its own log. Adding the iCloud capability in Xcode and switching `cloudKitDatabase: .none` to `.automatic` in `LifeformApp.swift` makes it one shared log (needs a paid Apple Developer account).
- **Siri / Shortcuts.** An App Intent ("Begin my morning practice") would let you start it by voice.
