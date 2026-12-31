# Lifeform

A quiet place on iPhone, iPad and Mac to say what's going on in your life and shape the life you want. Write or speak a thought on Today, keep going with it if it matters, and begin a short practice built on your own principles. Your words stay on your device, and Apple Intelligence helps there when it's available.

![Drawing of My designed life on the Mac: a wheel with one petal for each part of life](docs/preview.png)

*A design preview of My designed life on the Mac, with example placements. It's an earlier drawing, not a capture from the app, and the sidebar has changed since.*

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
- **Something to keep going with.** A thought can have its own page: a question that follows the last answer, one small step, and a day to be asked again. A feeling opens with its own questions, and the part of life can be chosen later. The questions are in `Sources/Practice/Questions.swift`, and the ones that open a feeling are in `Feeling.swift` beside it. The season's commitment is one of these pages, an activity can start from one, and a planned notification can carry its step.
- **Design something together.** Two to six people share one page on one device: everyone answers alone, then sees every answer, then writes one line. Joint pages have their own store (`Sources/Together`), the questions are in `JointQuestions.swift`, and Apple Intelligence never reads them. While someone else has the device, the turn is all the app shows, and leaving it takes Face ID, Touch ID or the passcode. Face ID needs `NSFaceIDUsageDescription` in the target's Info.
- **Next steps.** A page can offer one next step, starting from your own words: an activity's small thing can become a page, a step that worked can become a habit, a habit that's yours can point to a moment to look out for, and what made a milestone possible can be kept going. "Not now" keeps it quiet until you say something new there. The questions and the rules are in `Sources/Growing/NextStep.swift`.
- **Places nearby.** When a step is about going somewhere, its page can offer to look for a few places near the town in your profile. It's the only thing in Lifeform that goes online, and only when you tap it. Apple Maps gets a kind of place, such as "quiet restaurant", and the area around your town, never your words. You choose one place or none, and can add it to your calendar. The rule for which steps count and every search are in `Sources/Nearby/Outing.swift`. It needs three sentences in the target's Info (`NSLocationWhenInUseUsageDescription`, `NSLocationUsageDescription`, `NSCalendarsWriteOnlyAccessUsageDescription`) and, on the Mac, the network, location and calendar entries in `Config/Lifeform-macOS.entitlements`.
- **Milestones.** A moment worth marking, in your own words, from Today or a page. One can be named ahead, with no date and no progress. They show on the page, its part of life, in Look back and when a season closes. The code is in `Sources/Growing`.
- **Micro habits.** A step you tried can become a habit: something tiny, tied to a moment your day already has. One grows at a time. "Did it" clears the line on Today for that day only. What's remembered is decided in one place, `doneOn` in `Growing/Habit.swift`.
- **A guided month.** Offered after the first two questions of setup, and in Settings. Four parts (Notice, Choose, Try, Keep), one question to carry at a time, and one longer thing to do in each. It moves on when the person does and can be left at any point. Every question and line is in `Sources/Month/MonthWords.swift`, and the rules for what comes next are in `Month.swift` beside it.
- **Three months with Lifeform.** A guided tour of an invented person, Ines, opened from the first onboarding and from Settings. It only draws what's written in `Sources/Tour/Ines.swift`, so it never reads or changes anyone's own pages.
- **Full view.** Only in builds run from Xcode (Debug): a switch at the bottom of Settings, always off when the app opens, that fills every screen with the made-up life in `Sources/Previews/FullLife.swift` and `FullDays.swift`. Everything saved goes through `Sources/App/Keeping.swift`, which gives it an in-memory log and choices of its own, so it never touches your pages. A Release, TestFlight or App Store copy doesn't contain it.
- **Getting around.** Three places: Today, Life and Look back (`Log` in the code), which also holds Insights. On every step, the button that goes forward is at the far right and the way out is plain words at the far left (`StepButtons` in `Sources/Theme/ScreenBars.swift`). Life opens with your season and what you live by, then shows all your parts of life or one of them, from a row at the top on iPhone and from the sidebar on Mac and iPad.
- **My designed life.** A wheel that shows how close each part feels to the life you want, set by you, with a line and a page for each part of your life: what's under way, something to try, and so far. "All activities" is one tap from any of them. Parts can be added, renamed, reordered or set aside, and setting one aside keeps everything in it. Seasons, Look back and Insights use the same parts.
- **Season.** First in My designed life, and one tap from Today. Name what you're focusing on, the parts of life it's for, how you want to feel by the end, and one commitment. How you want to feel is the season's milestone. It shows on each of those parts, with the pages, habits and activities you've said help. When it's true you mark it, and it stays with those parts after the season ends. The code is in `Sources/Season/SeasonHelp.swift`. Changing the commitment's form keeps the old form, the date and your reason.
- **Rhythm.** Daily, weekly, monthly or in your own time. How often Lifeform notifies you is a separate choice, from twice a day to never. It asks for permission only once you choose to be notified.
- **Practice.** Three breaths, a few principles, one intention.
- **How it went.** At the end of the day: whether you carried it, which life areas it touched, what gave energy and what drained it. No scores.
- **Principles.** Edit them under "What I live by", at the top of My designed life, or in Settings. The starting set is `Sources/Principles/principles.json`.
- **Apple Intelligence.** One switch in Settings turns it off everywhere. You then choose where your words go and write your own reflections. The code is in `Sources/Help`.
- **Appearance.** Light, Dark or System, in Settings. Minimal is white and black with teal buttons, and Warm is softer. Colors live in `Sources/Theme/Theme.swift`.
- **Mac.** If you've chosen regular notifications, the practice opens the first time you unlock your Mac.

## Next steps

- **Sync between iPhone and Mac.** Today each device keeps its own log. Adding the iCloud capability in Xcode and switching `cloudKitDatabase: .none` to `.automatic` in `LifeformApp.swift` makes it one shared log (needs a paid Apple Developer account).
- **Siri / Shortcuts.** An App Intent ("Begin my morning practice") would let you start it by voice.
