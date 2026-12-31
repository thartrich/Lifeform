# Lifeform

A quiet place on iPhone, iPad and Mac to design your life one season at a time. Lifeform opens by asking which part of your life you want to design and what season you're in there. Say what's going on on Today, begin one tiny habit, and notice how it feels as you go. Your words stay on your device, and Apple Intelligence helps there when it's available.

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

## App icon

The icon is `Sources/Lifeform.icon`, which opens in Icon Composer. To use another, replace it with your own `.icon` file and keep the name `Lifeform.icon`.

## How it works

- **Season.** What you're working on in one part of your life for this time, from a few months to a year. The first thing the app asks about: which part of your life you want to design, what season you're in there, and how long it might last. One is open at a time. When something bigger comes up it can rest, as it is, and be picked up later. It takes the color of its part of life and leads that part's page, Today and My designed life. It runs from what you live by to a declaration (how you want to feel), a mindset (one line to carry), a micro habit, and how it feels as you go. A new season takes a few short steps, any of which can be left empty, and without principles that step isn't there. After “Did it”, or any time, you can say how it feels in a word or two. From the day you look back, a short look back on the week waits on Today for four days. Rewording the declaration or the mindset keeps the earlier words. A commitment is still there for anyone who wants one. When a season closes, the mindset, or a line you kept coming back to, can join what you live by if you say so. The rules are in `Sources/Season/SeasonPath.swift`, the steps in `SeasonSetup.swift` and Today's cards in `SeasonToday.swift`.
- **Today.** One field for whatever is on your mind. Apple Intelligence, when it's on, suggests where your words belong, on this device. You can change it, and your words are kept exactly as written.
- **Talking on Today.** Say what's going on and Apple Intelligence asks one short question back, on this device. Lifeform decides which question comes next (`Sources/Practice/Talk.swift`) and the model only fits it to what was just said. With no season, it goes from what's going on, to how you'd like to feel, to what the next few months are about, and then you can name the season you're in. Inside a season, it moves something in that season along, and anything else is kept with its own part of life. Words that sound low or lonely are met with company, not a goal. Dashes in what the model writes become periods (`Sources/Help/PlainWords.swift`). Anything it offers to keep is in your exact words, and nothing is kept until you tap. When the model declines, is slow or is off, a set question stands in. It asks six at most, and “Just keep this” is always there. Words that may mean danger bring help first and never reach the model. The "…" menu still lets you choose where your words go, and so does picking a place first with the plus. In builds run from Xcode, Settings has "Try the conversation", which shows what it was asked, what it answered and how long it took.
- **Share a card.** From a season's page, open or finished. It opens a preview with the post you'd write above the card, and nothing leaves until you choose where. There are seven pictures, one for each of the five parts of life and two for any season, and each has 576 looks. Apple Intelligence, when it's on, drafts the post and picks the first look, on this device, from what the card shows and its part of life. Words that sound hard are never sent to it. The card is drawn at 1080 by 1350 with 30 pixel corners that are clear in the picture. The code is in `Sources/Share`, the drawings in `Assets.xcassets/Cards`, and the typefaces are open source (SIL Open Font License) and come with the app, with their license beside them in `Sources/Share/Fonts`.
- **Something to keep going with.** A thought can have its own page: a question that follows the last answer, one small step, and a day to be asked again. A feeling opens with its own questions, and the part of life can be chosen later. The questions are in `Sources/Practice/Questions.swift`, and the ones that open a feeling are in `Feeling.swift` beside it. The season's commitment is one of these pages, an activity can start from one, and a planned notification can carry its step.
- **Design something together.** Two to six people share one page on one device: everyone answers alone, then sees every answer, then writes one line. Joint pages have their own store (`Sources/Together`), the questions are in `JointQuestions.swift`, and Apple Intelligence never reads them. While someone else has the device, the turn is all the app shows, and leaving it takes Face ID, Touch ID or the passcode. Face ID needs `NSFaceIDUsageDescription` in the target's Info.
- **Next steps.** A page can offer one next step, starting from your own words: an activity's small thing can become a page, a step that worked can become a habit, a habit that's yours can point to a moment to look out for, and what made a moment possible can be kept going. "Not now" keeps it quiet until you say something new there. The questions and the rules are in `Sources/Growing/NextStep.swift`.
- **Places nearby.** When a step is about going somewhere, its page can offer to look for a few places near the town in your profile. Apart from a card you choose to share, it's the only thing in Lifeform that goes online, and only when you tap it. Apple Maps gets a kind of place, such as "quiet restaurant", and the area around your town, never your words. You choose one place or none, and can add it to your calendar. The rule for which steps count and every search are in `Sources/Nearby/Outing.swift`. It needs three sentences in the target's Info (`NSLocationWhenInUseUsageDescription`, `NSLocationUsageDescription`, `NSCalendarsWriteOnlyAccessUsageDescription`) and, on the Mac, the network, location and calendar entries in `Config/Lifeform-macOS.entitlements`.
- **Moments.** One worth marking, in your own words, from Today or a page. One can be named ahead, with no date and no progress. They show on the page, its part of life, in Look back and when a season closes. (The code calls them milestones.) The code is in `Sources/Growing`.
- **Micro habits.** A step you tried can become a habit: something tiny, tied to a moment your day already has. One grows at a time. "Did it" clears the line on Today for that day only. What's remembered is decided in one place, `doneOn` in `Growing/Habit.swift`.
- **A guided month.** In Settings. Four parts (Notice, Choose, Try, Keep), one question to carry at a time, and one longer thing to do in each. It moves on when the person does and can be left at any point. Every question and line is in `Sources/Month/MonthWords.swift`, and the rules for what comes next are in `Month.swift` beside it.
- **Three months with Lifeform.** A guided tour of an invented person, Ines, opened from the first onboarding and from Settings. It only draws what's written in `Sources/Tour/Ines.swift`, so it never reads or changes anyone's own pages.
- **Full view.** Only in builds run from Xcode (Debug): a switch at the bottom of Settings, always off when the app opens, that fills every screen with the made-up life in `Sources/Previews/FullLife.swift` and `FullDays.swift`. Everything saved goes through `Sources/App/Keeping.swift`, which gives it an in-memory log and choices of its own, so it never touches your pages. A Release, TestFlight or App Store copy doesn't contain it.
- **Getting around.** Three places: Today, Life and Look back (`Log` in the code), which also holds Insights. On every step, the button that goes forward is at the far right and the way out is plain words at the far left (`StepButtons` in `Sources/Theme/ScreenBars.swift`). Life opens with your season and what you live by, then shows all your parts of life or one of them, from a row at the top on iPhone and from the sidebar on Mac and iPad.
- **My designed life.** A wheel that shows how close each part feels to the life you want, set by you, with a line and a page for each part of your life: what's under way, something to try, and so far. "All activities" is one tap from any of them. Parts can be added, renamed, reordered or set aside, and setting one aside keeps everything in it. Seasons, Look back and Insights use the same parts.
- **Rhythm.** Daily, weekly, monthly or in your own time. How often Lifeform notifies you is a separate choice, from twice a day to never. It asks for permission only once you choose to be notified.
- **Practice.** Three breaths, a few principles, one intention.
- **How it went.** At the end of the day: whether you carried it, which life areas it touched, what gave energy and what drained it. No scores.
- **Principles.** Edit them under "What I live by", at the top of My designed life, or in Settings. The starting set is `Sources/Principles/principles.json`.
- **Apple Intelligence.** One switch in Settings turns it off everywhere. You then choose where your words go and write your own reflections. The code is in `Sources/Help`.
- **Appearance.** Light, Dark or System, in Settings, each with a small picture of the app in that look. Minimal is white and black with teal buttons, and Warm is softer. Colors live in `Sources/Theme/Theme.swift`.
- **Mac.** If you've chosen regular notifications, the practice opens the first time you unlock your Mac.

## Next steps

- **Sync between iPhone and Mac.** Today each device keeps its own log. Adding the iCloud capability in Xcode and switching `cloudKitDatabase: .none` to `.automatic` in `LifeformApp.swift` makes it one shared log (needs a paid Apple Developer account).
- **Siri / Shortcuts.** An App Intent ("Begin my morning practice") would let you start it by voice.
