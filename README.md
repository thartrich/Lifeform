# Lifeform

A quiet place on iPhone, iPad and Mac to say what's going on in your life and shape the life you want. Write or speak a thought on Today, keep going with it if it matters, and begin a short practice built on your own principles. Your words stay on your device, and Apple Intelligence helps there when it's available.

![Drawing of My designed life on the Mac: a wheel with one petal for each part of life](docs/preview.png)

*A design preview of My designed life on the Mac, with example placements. It's a drawing, not a capture from the app.*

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

The commits up to December 30, 2026 were added from saved versions of the app, so their dates are when they were added here, not when the work was done.

## How it works

- **Today.** One field for whatever is on your mind. Apple Intelligence, when it's on, suggests where your words belong, on this device. You can change it, and your words are kept exactly as written.
- **Something to keep going with.** A thought can have its own page: a question that follows the last answer, one small step, and a day to be asked again. The questions are in `Sources/Practice/Questions.swift`. The season's commitment is one of these pages, a Workbook activity can start from one, and a planned notification can carry its step.
- **My designed life.** A wheel with a petal, a line and a page for each part of your life. You set how full each petal is. Seasons, the Log, Insights and the Workbook all use the same areas.
- **Workbook.** Hands-on activities for your whole life or one part of it. Each ends with one small thing to try.
- **Season.** Name the time of life you're in and one commitment for it. Changing the commitment's form keeps the old form, the date and your reason.
- **Rhythm.** Daily, weekly, monthly or in your own time. How often Lifeform notifies you is a separate choice, from twice a day to never. It asks for permission only once you choose to be notified.
- **Practice.** Three breaths, a few principles, one intention.
- **Look back.** Whether you carried it, which life areas it touched, what gave energy and what drained it. No scores.
- **Principles.** Edit them in the app under Season. The starting set is `Sources/Principles/principles.json`.
- **Appearance.** Light, Dark or System, in Settings. Minimal is white and black with teal buttons, and Warm is softer. Colors live in `Sources/Theme/Theme.swift`.
- **Mac.** If you've chosen regular notifications, the practice opens the first time you unlock your Mac.

## Next steps

- **Sync between iPhone and Mac.** Today each device keeps its own log. Adding the iCloud capability in Xcode and switching `cloudKitDatabase: .none` to `.automatic` in `LifeformApp.swift` makes it one shared log (needs a paid Apple Developer account).
- **Siri / Shortcuts.** An App Intent ("Begin my morning practice") would let you start it by voice.
