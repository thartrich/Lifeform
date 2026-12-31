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

The commits so far were added from saved versions of the app, so their dates are when they were added here, not when the work was done.

## How it works

- **Today.** One field for whatever is on your mind. Apple Intelligence, when it's on, suggests where your words belong, on this device. You can change it, and your words are kept exactly as written.
- **Something to keep going with.** A thought can have its own page: a question that follows the last answer, one small step, and a day to be asked again. A feeling opens with its own questions, and the part of life can be chosen later. The questions are in `Sources/Practice/Questions.swift`, and the ones that open a feeling are in `Feeling.swift` beside it. The season's commitment is one of these pages, a Workbook activity can start from one, and a planned notification can carry its step.
- **Design something together.** Two to six people share one page on one device: everyone answers alone, then sees every answer, then writes one line. Joint pages have their own store (`Sources/Together`), the questions are in `JointQuestions.swift`, and Apple Intelligence never reads them. While someone else has the device, the turn is all the app shows, and leaving it takes Face ID, Touch ID or the passcode. Face ID needs `NSFaceIDUsageDescription` in the target's Info.
- **Milestones.** A moment worth marking, in your own words, from Today or a page. One can be named ahead, with no date and no progress. They show on the page, its part of life, in the Log and when a season closes. The code is in `Sources/Growing`.
- **Micro habits.** A step you tried can become a habit: something tiny, tied to a moment your day already has. One grows at a time. "Did it" clears the line on Today for that day only. What's remembered is decided in one place, `doneOn` in `Growing/Habit.swift`.
- **A guided month.** Offered after the first two questions of setup, and in Settings. Four parts (Notice, Choose, Try, Keep), one question to carry at a time, and one longer thing to do in each. It moves on when the person does and can be left at any point. Every question and line is in `Sources/Month/MonthWords.swift`, and the rules for what comes next are in `Month.swift` beside it.
- **Three months with Lifeform.** A guided tour of an invented person, Ines, opened from the first onboarding and from Settings. It only draws what's written in `Sources/Tour/Ines.swift`, so it never reads or changes anyone's own pages.
- **Full view.** Only in builds run from Xcode (Debug): a switch at the bottom of Settings, always off when the app opens, that fills every screen with the made-up life in `Sources/Previews/FullLife.swift` and `FullDays.swift`. Everything saved goes through `Sources/App/Keeping.swift`, which gives it an in-memory log and choices of its own, so it never touches your pages. A Release, TestFlight or App Store copy doesn't contain it.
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
