import Foundation

/// Ines's three months. She, Jonas and Ruth are invented, and so is everything
/// they say. This is the place to change the story.
enum Ines {
    static let moments = [principles, restless, comesBack, placing, smaller, sorting, season, morning, evening, together, quiet,
                          newForm, easier, milestone, month, today]

    // MARK: Words that come back

    static let first = "feeling restless. like I'm meant to be doing something else"
    static let stool = "Sand the kitchen stool, Thursday after work."
    static let commitment = "Repair one thing every week."
    static let newCommitment = "Saturday mornings at the repair shop."
    static let motive = "I want something at the end of the day I can point to."
    static let smallest = "Twenty minutes with the sandpaper."
    static let intention = "Fix the leg on the stool before dinner."
    static let quit = "I stopped. Every week started to feel like homework. Saturdays never did."
    static let craft = "A small thing done is still done."
    static let kindness = "I fix what I can reach."
    static let plainly = "If I can say it, I can start it."

    static let october: [TourArea: Double] = [.work: 0.35, .personal: 0.5, .social: 0.45, .recreation: 0.6, .making: 0.08]
    static let december: [TourArea: Double] = [.work: 0.64, .personal: 0.55, .social: 0.72, .recreation: 0.35, .making: 0.82]

    // MARK: Month one

    static let principles = TourMoment(
        id: "principles", date: "Sunday, September 27", title: "She says what she lives by",
        story: "Ines opens Lifeform on the couch. It asks what matters to her before it asks what she wants.",
        steps: [
            TourStep(caption: "Two sentences are enough.", detail: "She can type or speak. Any of this can be skipped.", place: "first launch", screen: [
                .label("What matters"),
                .title("What do you value, in a sentence or two?"),
                .answer("Finishing things. Being useful to someone by the end of the day."),
                .buttons("Next"),
            ]),
            TourStep(caption: "She picks words that are true for her.", detail: "One is her own. She says what each one means.", place: "first launch", screen: [
                .label("Your first principles"),
                .title("What do you live by?"),
                .chips(["Honesty", "Courage", "Family", "Kindness", "Curiosity", "Craft", "Patience", "Freedom", "Service", "Say it plainly"],
                       on: ["Craft", "Kindness", "Say it plainly"]),
                .label("Say it your way"),
                .facts([TourLine(note: "Craft", words: craft), TourLine(note: "Kindness", words: kindness), TourLine(note: "Say it plainly", words: plainly)]),
                .buttons("Keep them"),
            ]),
            TourStep(caption: "Three principles to begin with.", detail: "Each practice brings some of them back.", place: "first launch", screen: [
                .label("Your principles"),
                .title("Here's what you live by."),
                .lines([TourLine(note: "1, Craft", words: craft), TourLine(note: "2, Kindness", words: kindness), TourLine(note: "3, Say it plainly", words: plainly)]),
                .buttons("Next", ["Add another"]),
            ]),
        ])

    private static func asks(_ caption: String, _ detail: String = "", after: String? = nil, quoting: String? = nil,
                             _ question: String, _ answer: String, isStep: Bool = false) -> TourStep {
        var screen: [TourBlock] = [.quiet("Something to keep going with"), after == nil ? .words(first) : .quiet("“\(first)”")]
        if let after { screen.append(.quoted(after, note: "You said")) }
        screen.append(.question(question, quoting: quoting))
        screen.append(.answer(answer))
        if isStep {
            screen.append(.quiet("Ask me about it"))
            screen.append(.chips(["On Sunday", "In a week", "I'll come to it"], on: ["On Sunday"]))
        }
        screen.append(.buttons(isStep ? "Keep this step" : "Next", ["A different question", isStep ? "Stop here" : (after == nil ? "Not now" : "Stop here")]))
        return TourStep(caption: caption, detail: detail, device: .mac, place: "Today", screen: screen)
    }

    private static let missing = "Something at the end of the day I can point to."
    private static let chair = "Last winter, when I fixed my grandmother's chair."
    private static let hands = "To make things work again. With my hands."

    static let restless = TourMoment(
        id: "restless", date: "Monday, September 28", title: "One restless line",
        story: "At lunch she types what's really going on. It isn't a goal. It's a feeling.",
        steps: [
            TourStep(caption: "Today is one field.", detail: "Whatever she writes is kept exactly as written.", device: .mac, place: "Today", screen: [
                .greeting("Good afternoon, Ines"),
                .field(first),
                .buttons(nil, ["Today's practice"]),
            ]),
            asks("A feeling gets its own questions.", "It doesn't jump to a plan.", "What's missing right now?", missing),
            asks("The next question starts from her own words.", after: missing, quoting: "at the end of the day", "When did it last feel different?", chair),
            asks("It asks. She answers.", "Lifeform never suggests what to want.", after: chair, quoting: "I fixed my grandmother's chair", "What do you need right now?", hands),
            asks("One small step, in her words.", "She chooses when to be asked about it.", after: hands, quoting: "With my hands", "What small piece of this could you have this week?", stool, isStep: true),
            TourStep(caption: "The thought has its own page now.", detail: "Everything she said stays on it.", device: .mac, place: "My designed life", screen: [
                .quiet("Under way since September 28"),
                .title(first),
                .label("Next small step"),
                .card([.text(stool), .quiet("Asks again Sunday, October 4"), .buttons("Pick it up", ["Carry it to my next practice"])]),
                .label("What you've said"),
                .lines([
                    TourLine(note: "Sep 28, What small piece of this could you have this week?", words: stool),
                    TourLine(note: "Sep 28, What do you need right now?", words: hands),
                    TourLine(note: "Sep 28, When did it last feel different?", words: chair),
                    TourLine(note: "Sep 28, What's missing right now?", words: missing),
                    TourLine(note: "Sep 28, Your first words", words: first),
                ]),
            ]),
        ])

    static let comesBack = TourMoment(
        id: "comes-back", date: "Sunday, October 4", title: "It comes back on Sunday",
        story: "She sanded the stool on Thursday and forgot all about the app. That's how it's meant to go.",
        steps: [
            TourStep(caption: "Her own step is the notification.", detail: "It takes the place of one she'd already get.", place: "Lock Screen", screen: [
                .notification(stool, "How did it go?"),
            ]),
            TourStep(caption: "Today offers it once.", detail: "“Not today” is a fine answer.", place: "Today", screen: [
                .greeting("Good morning, Ines"),
                .field(""),
                .card([.quiet("Pick it up again"), .text(stool), .quiet("From “\(first)”"), .buttons("Pick it up", ["Not today"])]),
            ]),
            TourStep(caption: "It asks how it went.", detail: "It's a step she tried, so Lifeform also asks if she'd like it to become a habit.", place: "Today", screen: [
                .quiet("“\(first)”"),
                .question("How did it go?", quoting: stool),
                .answer(anHour),
                .buttons(nil, ["Next", "Stop here"]),
                .card([
                    .text("Would you like this to become a habit?"),
                    .quiet("It would be something tiny you do after a moment your day already has."),
                    .buttons("Make it a habit"),
                ]),
            ]),
            TourStep(caption: "Something tiny, after a moment her day already has.", detail: "She picks both halves. Only one habit grows at a time.", place: "Today", screen: [
                .title("Something tiny, after a moment your day already has"),
                .quoted(stool, note: "The step you tried"),
                .text("What already happens every day?"),
                .answer(clearing),
                .text("What's the smallest version, for your worst day?"),
                .answer("ten minutes with my hands"),
                .quoted(tenMinutes, note: "How it reads"),
                .buttons("Keep it", ["Not now"]),
            ]),
        ])

    static let placing = TourMoment(
        id: "placing", date: "Sunday, October 11", title: "She places each part of her life",
        story: "The stool made her wonder where the rest stands. She adds a part of her own and calls it Making.",
        steps: [
            TourStep(caption: "Nothing is placed yet.", detail: "An open petal is only an outline, not a low score.", device: .pad, place: "My designed life", screen: [
                .title("My designed life"),
                .wheel([:]),
                .quiet("Open a petal to set how close it feels to the life you want."),
            ]),
            TourStep(caption: "She sets each one by hand.", detail: "Lifeform never works it out for her. She leaves Impact open.", device: .pad, place: "My designed life", screen: [
                .title("My designed life"),
                .wheel(october),
                .quiet("The fuller a petal, the closer you feel to the life you want there."),
            ]),
        ])

    // MARK: The habit

    private static let anHour = "It took an hour. I never once looked at my phone."
    private static let clearing = "I clear the table"
    private static let toolbox = "the toolbox comes out"
    private static let tenMinutes = "After I clear the table, ten minutes with my hands"
    private static let habit = "After I clear the table, the toolbox comes out"
    private static let ahead = "Someone I don't know takes home something I fixed."
    private static let lamp = "The lamp works. She took it home, and I was the one who fixed it."
    private static let ruth = "Ruth let me get it wrong twice."

    private static let october4 = [
        TourLine(note: "Oct 12, Made it smaller", words: habit),
        TourLine(note: "Oct 12, Does it happen without thinking?", words: "Not really"),
        TourLine(note: "Oct 4, A micro habit", words: tenMinutes),
        TourLine(note: "Oct 4, How did it go?", words: anHour),
        TourLine(note: "Sep 28, What small piece of this could you have this week?", words: stool),
        TourLine(note: "Sep 28, Your first words", words: first),
    ]

    private static func page(_ ease: Habit.Ease?, _ caption: String, ahead: String? = nil, _ said: [TourLine]) -> [TourBlock] {
        var screen: [TourBlock] = [
            .quiet("Under way since September 28"),
            .title(first),
            .label("Growing"),
            .card([.circles(after: clearing, then: toolbox, ease), .quiet(caption), .buttons(nil, ["Change it", "It's mine now"])]),
        ]
        if let ahead {
            screen.append(.label("Looking out for"))
            screen.append(.card([.ahead(ahead), .buttons(nil, ["It happened", "Change it"])]))
        }
        screen.append(.label("What you've said"))
        screen.append(.lines(said))
        return screen
    }

    private static func easeChoices(_ on: Int) -> TourBlock {
        .choices([TourOption(title: "It just happens"), TourOption(title: "Sometimes"), TourOption(title: "Not really", detail: "That's useful to know")], on: on)
    }

    static let smaller = TourMoment(
        id: "smaller", date: "Monday, October 12", title: "The habit was too big",
        story: "Ten minutes sounded small on Sunday. By eight in the evening it wasn't, and most nights it didn't happen.",
        steps: [
            TourStep(caption: "Her habit is one line on Today.", detail: "She can tap “Did it” or leave it. Lifeform doesn't keep which days she did.", place: "Today", screen: [
                .greeting("Good evening, Ines"),
                .field(""),
                .habit(tenMinutes),
                .card([.quiet("Pick it up again"), .text("Does it happen without thinking?"), .quiet(tenMinutes), .buttons("Pick it up", ["Not today"])]),
            ]),
            TourStep(caption: "A week in, it asks one question.", detail: "“Not really” is a useful answer.", place: "Today", screen: [
                .card([.text(tenMinutes)]),
                .title("Does it happen without thinking?"),
                easeChoices(2),
                .buttons(nil, ["Not now"]),
            ]),
            TourStep(caption: "There's nothing to make up.", detail: "She can shrink it, move it, keep it or let it go.", place: "Today", screen: [
                .card([.text(tenMinutes)]),
                .title("What would help?"),
                .choices([
                    TourOption(title: "Make it smaller", detail: "So small it feels silly"),
                    TourOption(title: "Tie it to another moment", detail: "One that really does happen every day"),
                    TourOption(title: "Keep it as it is", detail: "A missed day doesn't undo it"),
                    TourOption(title: "Let it go", detail: "Maybe it isn't yours, or isn't for now"),
                ], on: 0),
            ]),
            TourStep(caption: "So small it feels silly.", detail: "All she has to do now is bring out the toolbox.", place: "Today", screen: [
                .card([.text(tenMinutes)]),
                .text("What's so small you'd do it on your worst day?"),
                .answer(toolbox),
                .quoted(habit, note: "How it reads"),
                .buttons("Keep it", ["Leave it as it was"]),
            ]),
            TourStep(caption: "Two circles, one for the moment and one for the habit.", detail: "They close in as it starts to happen without thinking. Only she moves them. Try it.", place: "My designed life",
                     screen: page(nil, "Does it happen without thinking? Say so once you know. Lifeform asks on October 19.", october4)),
        ])

    private static let chosen = "Fixing the jammed printer"

    static let sorting = TourMoment(
        id: "sorting", date: "Sunday, October 18", title: "She sorts her work by hand",
        story: "“I hate my job” turns out to be too simple. She opens an activity from the Work page to look closer.",
        steps: [
            TourStep(caption: "Every card is a part of her work.", detail: "She moves each one to where it belongs.", device: .mac, place: "Work", screen: [
                .label("Sort the cards"),
                .title("Why do you do each part of your work?"),
                .piles([
                    TourLine(note: "I'd do it anyway", words: "Calming someone nervous\n\(chosen)"),
                    TourLine(note: "Glad to be paid for it", words: "The morning schedule"),
                    TourLine(note: "Only for the pay", words: "Insurance calls\nReordering supplies"),
                ]),
                .buttons("Next"),
            ]),
            TourStep(caption: "She picks one to do more of.", detail: "It isn't the one she expected.", device: .mac, place: "Work", screen: [
                .label("More of this"),
                .title("Which would you like to do more of?"),
                .choices([TourOption(title: "Calming someone nervous"), TourOption(title: chosen)], on: 1),
                .text("What is it about this one?"),
                .answer("People light up when it works again."),
                .buttons("Next"),
            ]),
            TourStep(caption: "Every activity ends with one small thing.", detail: "She can carry it into her next practice.", device: .mac, place: "Work", screen: [
                .label("One small thing"),
                .title("What's one way to give it more room this week?"),
                .quoted(chosen, note: "You chose"),
                .answer("Ask Ruth if the repair shop needs a hand one Saturday."),
                .buttons("Next"),
            ]),
        ])

    // MARK: Month two

    private static func seasonScreen(_ form: String, changed: Bool) -> [TourBlock] {
        var screen: [TourBlock] = [
            .title("Learning with my hands"),
            .quiet("November to February, maybe"),
            .label("Declaration"),
            .title("I trust my hands."),
            .card([.label("What you carry"), .text(mindset)]),
            .card([
                .label("What it lives out"),
                .text("Craft"),
            ]),
            .card([
                .label("Commitment"),
                .text(form),
                .facts([TourLine(note: "Why I want it", words: motive), TourLine(note: "Still counts", words: smallest)]),
            ]),
        ]
        if changed {
            screen.append(.label("How it's been feeling"))
            screen.append(.lines([TourLine(note: "November 7", words: "clumsy, and happy about it"), TourLine(note: "November 22", words: "tired of trying to keep up")]))
            screen.append(.label("How it has changed"))
            screen.append(.lines([TourLine(note: "November 29", words: "From “\(commitment)” to “\(newCommitment)”")]))
            screen.append(.quiet(quit))
        }
        screen.append(.lines([
            TourLine(note: "It's for", words: "Making", areas: [.making]),
            TourLine(note: "Resting for now", words: "Impact. Back when you say", areas: [.impact]),
        ]))
        return screen
    }

    private static let mindset = "Slow is how it gets fixed."

    static let season = TourMoment(
        id: "season", date: "Sunday, November 1", title: "She names the season",
        story: "Ruth at the repair shop said yes to one Saturday. Ines decides this is a time in her life, and names it.",
        steps: [
            TourStep(caption: "One season, one declaration, one line to carry.", detail: "The declaration is how she wants to feel. The line should still be true on a day she does nothing.", place: "Season", screen: [
                .title("New season"),
                .text("Which part of your life do you want to design?"),
                .answer("Making"),
                .text("What season are you in with Making?"),
                .answer("Learning with my hands"),
                .text("How do you want to feel?"),
                .answer("I trust my hands."),
                .quoted(craft, note: "Craft"),
                .text("How would you say that to yourself on a hard day?"),
                .answer(mindset),
                .buttons("Next", ["Back"]),
            ]),
            TourStep(caption: "It says what the season is for, and what can rest.", detail: "She adds a commitment, too, and lets Impact rest without closing it.", place: "Season",
                     screen: seasonScreen(commitment, changed: false)),
        ])

    static let morning = TourMoment(
        id: "morning", date: "Wednesday, November 4, morning", title: "A morning, as her Mac unlocks",
        story: "She asked for reminders, so the practice opens when she first unlocks her Mac. It takes a few minutes, before email does.",
        steps: [
            TourStep(caption: "Three slow breaths.", device: .mac, place: "Today's practice", screen: [
                .breath,
                .text("Arrive here. Neither empty nor full. Three slow breaths, then begin."),
                .buttons("Begin"),
            ]),
            TourStep(caption: "One of her own principles, and a question.", detail: "There's no wrong answer.", device: .mac, place: "Today's practice", screen: [
                .label("1, Craft"),
                .title(craft),
                .text("What comes up for you?"),
                .answer("The stool rocks. I've stopped seeing it."),
                .buttons("Next"),
            ]),
            TourStep(caption: "One intention for the day.", detail: "Her season sits underneath as a reminder.", device: .mac, place: "Today's practice", screen: [
                .label("Intention"),
                .title("What one intention will you carry into today?"),
                .answer(intention),
                .label("This season"),
                .text(mindset),
                .buttons("Next"),
            ]),
            TourStep(caption: "Then she closes it and goes to work.", device: .mac, place: "Today's practice", screen: [
                .breath,
                .title("“\(intention)”"),
                .quiet("It is set in motion. Go gently, and go whole."),
                .buttons("Carry it with me"),
            ]),
        ])

    static let evening = TourMoment(
        id: "evening", date: "Wednesday, November 4, evening", title: "The same evening, on the couch",
        story: "The leg is fixed. She looks back for a minute before bed.",
        steps: [
            TourStep(caption: "Did she carry it? Only she says.", detail: "Yes, partly and no all count the same.", place: "Close the day", screen: [
                .label("Close the day"),
                .title("“\(intention)”"),
                .text("Did you carry it?"),
                .chips(["Yes", "Partly", "No"], on: ["Yes"]),
                .text("What did it touch?"),
                .areas(on: [.making, .personal]),
                .text("What gave you energy?"),
                .answer("Quiet hands. The radio on."),
                .text("What drained it?"),
                .answer("Insurance calls until two."),
                .buttons("Close the day"),
            ]),
            TourStep(caption: "Her days gather in Look back.", detail: "There are no streaks to keep alive.", place: "Look back", screen: [
                .title("Look back"),
                .lines([
                    TourLine(note: "Wed, Nov 4", words: intention, areas: [.personal, .making]),
                    TourLine(note: "Tue, Nov 3", words: "Leave at five.", areas: [.work, .personal]),
                    TourLine(note: "Sun, Nov 1, note", words: "Ruth said yes. Saturday at nine.", areas: [.making]),
                    TourLine(note: "Sat, Oct 31", words: "Call Mom before the trick-or-treaters.", areas: [.social]),
                    TourLine(note: "Thu, Oct 29", words: "Let the phone ring once.", areas: [.work]),
                ]),
            ]),
        ])

    private static let table = "Table first. Work talk after."
    private static let soup = "Tuesday, soup, phones in the drawer."

    static let together = TourMoment(
        id: "together", date: "Sunday, November 8", title: "She and Jonas design their weeknights",
        story: "Some of this life belongs to two people. They sit at the kitchen table and pass the iPad across.",
        steps: [
            TourStep(caption: "Jonas reads this before writing a word.", detail: "He can say no, and nothing about him is kept. The rest of her Lifeform stays locked while he has it.", device: .pad, place: "Jonas's turn", screen: [
                .people(["Jonas"], "For Jonas"),
                .title("Ines would like to think about “Our weeknights” with you."),
                .text("You'll each answer the same 2 questions, then see each other's words."),
                .text("What you write is kept on this iPad, under your name. It isn't sent anywhere. Ines can read it any time once you've all had a turn."),
                .text("You can leave any question open, or have your words taken out later. You'd ask Ines for that."),
                .buttons("I'm in", ["Not this time"]),
            ]),
            TourStep(caption: "They answered separately. Now they see both.", detail: "Lifeform doesn't compare them or take a side.", device: .pad, place: "Together", screen: [
                .people(["Ines", "Jonas"], "Our weeknights"),
                .title("What would you love this to be?"),
                .sides([TourLine(note: "Ines", words: "The table cleared, and both of us at it."), TourLine(note: "Jonas", words: "No work talk until we've eaten.")]),
                .title("What's behind that for you?"),
                .sides([TourLine(note: "Ines", words: "I want to hear about your day before I'm tired."), TourLine(note: "Jonas", words: "I bring the office home and I don't like it.")]),
                .quiet("Read them out if you like. What do they share? What's different?"),
                .buttons("Write a line together", ["Leave it open"]),
            ]),
            TourStep(caption: "They write one line together.", detail: "It's kept only when both have said yes.", device: .pad, place: "Together", screen: [
                .people(["Ines", "Jonas"], "Our weeknights"),
                .title("One line you'd both say yes to"),
                .answer(table),
                .text("One small step, if there is one"),
                .answer(soup),
                .chips(["Yes, from Ines", "Yes, from Jonas"], on: ["Yes, from Ines", "Yes, from Jonas"]),
                .buttons("Keep it", ["We're not there yet"]),
            ]),
            TourStep(caption: "It's kept, and either of them can open it again.", detail: "Ines unlocks the iPad to get back to her own pages.", device: .pad, place: "Together", screen: [
                .people(["Ines", "Jonas"], "Our weeknights"),
                .card([.title("“\(table)”"), .quiet("What you said together, November 8")]),
                .quoted(soup, note: "Next small step"),
                .buttons("Back to Ines's Lifeform"),
            ]),
        ])

    static let quiet = TourMoment(
        id: "quiet", date: "November 12 to 29", title: "Then she goes quiet",
        story: "The clinic is short-staffed and she stops opening the app. Seventeen days go by. Lifeform sends four notes, then nothing.",
        steps: [
            TourStep(caption: "It reaches out three mornings in a row.", detail: "It never mentions the days she missed.", place: "Lock Screen, November 13", screen: [
                .notification("Arrive whole.", kindness),
            ]),
            TourStep(caption: "A week in, one last note with her own reason.", detail: "Then it stops completely.", place: "Lock Screen, November 19", screen: [
                .notification(commitment, "What made you want this: “\(motive)” Is it still the life you want?"),
            ]),
            TourStep(caption: "On November 29 she comes back and says why.", detail: "No catching up. Lifeform suggests where her words belong, and she decides.", place: "Today", screen: [
                .words(quit),
                .quiet("Looks like a change to your commitment. Is that right?"),
                .choices([
                    TourOption(title: "A change to your commitment", detail: "Opens Change its form, with this as the reason"),
                    TourOption(title: "Something to keep going with", detail: "Its own page, and a question to begin"),
                    TourOption(title: "A note in Look back", detail: "Kept as it is, with no questions"),
                ], on: 0),
                .buttons("Open it", ["Edit"]),
            ]),
        ])

    // MARK: Month three

    static let newForm = TourMoment(
        id: "new-form", date: "Sunday, November 29", title: "She changes the form, not the promise",
        story: "The commitment wasn't wrong. Its shape was. She keeps the reason and lets the weekly rule go.",
        steps: [
            TourStep(caption: "Her reason comes first.", detail: "Then she says what form fits better.", device: .mac, place: "Season", screen: [
                .title("Change its form"),
                .label("For now"),
                .text(commitment),
                .label("Why you wanted it"),
                .text(motive),
                .text("What form fits better?"),
                .answer(newCommitment),
                .text("What made you change it?"),
                .answer(quit),
                .buttons("Save"),
            ]),
            TourStep(caption: "The old form stays in the season's story.", detail: "Changing her mind is part of it.", device: .mac, place: "Season",
                     screen: seasonScreen(newCommitment, changed: true)),
        ])

    private static let november30 = [
        TourLine(note: "Nov 30, What's made it easier?", words: "It lives under the table now."),
        TourLine(note: "Nov 30, Does it happen without thinking?", words: "It just happens"),
        TourLine(note: "Nov 2, Does it happen without thinking?", words: "Sometimes"),
        TourLine(note: "Oct 26, Does it happen without thinking?", words: "Sometimes"),
        TourLine(note: "Oct 19, Does it happen without thinking?", words: "Sometimes"),
    ] + october4
    private static let saidSo = "Does it happen without thinking? You said so on November 30. Lifeform asks again on December 21."

    static let easier = TourMoment(
        id: "easier", date: "Monday, November 30", title: "One thing never stopped",
        story: "She had put the app down, not the toolbox. It kept coming out after dinner, with nothing reminding her.",
        steps: [
            TourStep(caption: "It asks again, and her answer has changed.", detail: "The quiet weeks cost her nothing.", place: "Today", screen: [
                .card([.text(habit)]),
                .title("Does it happen without thinking?"),
                easeChoices(0),
                .buttons(nil, ["Not now"]),
            ]),
            TourStep(caption: "It asks what made it easier.", detail: "Her answer stays on the page.", place: "Today", screen: [
                .card([.text(habit)]),
                .title("What's made it easier?"),
                .answer("It lives under the table now."),
                .buttons("Keep it", ["Skip"]),
            ]),
            TourStep(caption: "The circles are almost one.", detail: "She said so, so they moved.", place: "My designed life",
                     screen: page(.justHappens, saidSo, november30)),
            TourStep(caption: "She names a moment to look out for.", detail: "It has no date and no progress. Lifeform won't keep asking if she's there.", place: "My designed life", screen: [
                .title("A moment to look out for"),
                .text("What would tell you you're there?"),
                .answer(ahead),
                .quiet("There's no date and nothing to track. It waits on this page until you say it happened."),
                .buttons("Save"),
            ]),
            TourStep(caption: "The moment waits on the page.", detail: "It stays there until she says it happened.", place: "My designed life",
                     screen: page(.justHappens, saidSo, ahead: ahead, november30)),
        ])

    static let milestone = TourMoment(
        id: "milestone", date: "Saturday, December 12", title: "A stranger's lamp",
        story: "It came into the repair shop with a torn cord. By noon it was lit, and its owner cried a little.",
        steps: [
            TourStep(caption: "She says what happened on Today.", detail: "Her words match the moment she named, so Lifeform fills that in. She can change it.", place: "Today", screen: [
                .words(lamp),
                .quiet("Looks like a moment worth marking. Is that right?"),
                .choices([
                    TourOption(title: "Something to keep going with", detail: "Its own page, and a question to begin"),
                    TourOption(title: "A note in Look back", detail: "Kept as it is, with no questions"),
                    TourOption(title: "A moment", detail: "One worth marking, beside where it began"),
                ], on: 2),
                .quoted(first, note: "What you said on September 28"),
                .card([.quiet("It's the one I was looking out for"), .ahead(ahead)]),
                .text("What made it possible?"),
                .answer(ruth),
                .buttons("Mark it", ["Edit", "Don't keep"]),
            ]),
            TourStep(caption: "The moment sits beside where it began.", detail: "In September this was one restless line.", place: "Look back", screen: [
                .milestone("Saturday, December 12", .making, lamp),
                .label("What made it possible"),
                .text(ruth),
                .label("Where it came from"),
                .quoted(first, note: "What you said on September 28"),
                .label("Part of"),
                .areas(on: [.making]),
            ]),
        ])

    static let month = TourMoment(
        id: "month", date: "Sunday, December 20", title: "She sees where December went",
        story: "Three Saturdays at the bench. Dinners at the table. Work took fewer of her evenings.",
        steps: [
            TourStep(caption: "A dot for each day a part of life was touched.", detail: "She marked them. There's no total and no right mix.", place: "Insights", screen: [
                .title("December"),
                .label("Where your attention went"),
                .days([.work: [1, 8, 16], .personal: [9, 12], .social: [2, 5, 12, 15, 19], .making: [5, 12, 19]], count: 31),
                .text("Does this look like the month you wanted?"),
                .quiet("There's no right mix. A season can lean one way on purpose."),
            ]),
            TourStep(caption: "She asks for a reflection.", detail: "Apple Intelligence writes it on the device, from her own entries.", place: "Insights", screen: [
                .card([
                    .label("Reflection"),
                    .text("You kept coming back to Saturdays. The lamp worked, and you noticed its owner's face before you noticed the lamp. Insurance calls came up on the days that drained you, and the table with Jonas on the days that didn't."),
                    .chips(["Saturdays", "People you help", "The table"], on: []),
                    .quiet("For the next month, notice what your hands already know."),
                ]),
                .label("What gave energy"),
                .text("“The lamp worked. She cried a little.”"),
                .text("“Soup, and nobody mentioned the clinic.”"),
                .label("What drained it"),
                .text("“Insurance calls, all afternoon.”"),
            ]),
        ])

    static let today = TourMoment(
        id: "today", date: "Sunday, December 27", title: "Three months in",
        story: "Ines still runs the front desk. She also has Saturdays, a table she eats at, and a line for almost every part of her life.",
        steps: [
            TourStep(caption: "It just happens now.", detail: "She has said so twice, weeks apart, so Lifeform offers to stop asking.", place: "Today", screen: [
                .circles(after: clearing, then: toolbox, .justHappens, movable: false),
                .title("It just happens now."),
                .quiet("You said so on November 30, too. Lifeform can stop asking."),
                .buttons("It's mine now", ["Let it grow", "Keep asking"]),
            ]),
            TourStep(caption: "Making has a page of its own.", detail: "It holds the season, the moment she marked and the habit that's hers now.", device: .mac, place: "Making", screen: [
                .title("Making"),
                .card([.text("Saturday mornings at the bench.")]),
                .label("This season"),
                .card([.quiet("Learning with my hands"), .text("I trust my hands."), .quiet(newCommitment)]),
                .label("Moments"),
                .milestone("December 12", .making, lamp),
                .label("Yours now"),
                .lines([TourLine(note: "Since December 27", words: habit)]),
            ]),
            TourStep(caption: "This is where she started.", detail: "October 11, when she first placed each part.", device: .mac, place: "My designed life", screen: [
                .wheel(october),
            ]),
            TourStep(caption: "And this is where she is.", detail: "She set every petal herself. Making filled out. Recreation shrank to make room, and she knows it. Impact is still open, and that's allowed.", device: .mac, place: "My designed life", screen: [
                .wheel(december),
                .lifeLines([
                    .work: "Keep the people part. Hand off the phones.",
                    .personal: "Home before I'm empty.",
                    .social: "Jonas and I eat at the table.",
                    .recreation: "Swim when it rains.",
                    .making: "Saturday mornings at the bench.",
                ]),
            ]),
        ])
}
