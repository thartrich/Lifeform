import Foundation

/// Every activity in the workbook.
///
/// To add one, describe it here and put it in `offered`. To drop one, move it
/// from `offered` to `retired`: it leaves the workbook, and pages already made
/// with it still open as they were.
///
/// Every heading in the workbook holds at least two, and an even number so no
/// row is left half empty. `need`, `home` and `alsoFor` decide the headings.
extension Activity {
    static let offered: [Activity] = [
        whereIStand, gaveDrained, whatMovesMe,
        workAnyway, whatRefillsMe, theLastTime, whoItReaches, usedToLove,
        mineToMove, aClearing,
        ifOneGrows, partsOfMyJob, promisesToMyself, myPeople, bothersMeEnough, weekendByHand,
        whatItTaughtMe, aSmallTry, howIWantToFeel,
    ]

    static let retired: [Activity] = []

    /// The activity a page was made with. A page from one this version doesn't
    /// know still opens, with its cards and answers.
    static func known(_ id: String) -> Activity {
        (offered + retired).first { $0.id == id } ?? Activity(
            id: id, title: "A page", summary: "", goodFor: "", whatYouDo: "", whatYouLeaveWith: "", symbol: "book.pages",
            need: .lookBack, home: .any, board: .piles([]), boardQuestion: "Your cards", cardPrompts: ["Another card"],
            steps: [], smallTryQuestion: "What's one small thing to try?")
    }

    // MARK: Your whole life

    static let whereIStand = Activity(
        id: "whereIStand",
        title: "Where I stand",
        summary: "Set each part of your life near or far from where you want it.",
        goodFor: "The start of a season, or any time life feels blurry.",
        whatYouDo: "Move your life areas closer to or further from the life you want. Write a line on the one that asks for something.",
        whatYouLeaveWith: "A picture of now, and one small thing to bring an area closer.",
        symbol: "location",
        need: .seeWhere, home: .wholeLife,
        board: .rings(center: "The life\nI want", names: []),
        boardQuestion: "How close is each part to the life you want?",
        cardPrompts: ["Another part of your life"],
        starter: .areas,
        steps: [ActivityStep(id: "asking", label: "Reading it back", choosing: "Which one is asking for something from you?",
                             writing: "What is it asking for?")],
        smallTryQuestion: "What's one small thing that would bring it closer?")

    // MARK: Any part of life

    static let gaveDrained = Activity(
        id: "gaveDrained",
        title: "What gave, what drained",
        summary: "Lay your week's moments between the two.",
        goodFor: "The end of a week.",
        whatYouDo: "Place moments from your evenings along the line. Look at who and what sits at each end.",
        whatYouLeaveWith: "One thing to do more of, and one to change next week.",
        symbol: "bolt",
        need: .seeWhere, home: .any, alsoFor: ["Work", "Personal", "Recreation"],
        board: .line(from: "Drained me", to: "Gave me energy"),
        boardQuestion: "Where does each moment of your week sit?",
        cardPrompts: ["A moment from your week"],
        starter: .evenings,
        steps: [ActivityStep(id: "gave", label: "What gave", choosing: "Which would you like more of?",
                             writing: "What was around it? Where were you, and with whom?"),
                ActivityStep(id: "drained", label: "What drained", choosing: "Which would you change?",
                             writing: "What was around that one?")],
        smallTryQuestion: "What one thing could you change next week?")

    static let whatMovesMe = Activity(
        id: "whatMovesMe",
        title: "What moves me",
        summary: "Sort your reasons, then pick one for a hard day.",
        goodFor: "A commitment that's losing its pull.",
        whatYouDo: "Write each reason on a card. Sort them: from within, from outside, or both. Choose one.",
        whatYouLeaveWith: "The reason to see again on a hard day.",
        symbol: "flame",
        need: .hard, home: .any, alsoFor: ["Work"],
        board: .piles(["From within", "From outside", "Both"]),
        boardQuestion: "Where does each reason come from?",
        cardPrompts: ["A reason you want it", "Another reason, big or small", "One you'd keep if nobody knew"],
        starter: .motive,
        lead: PageAnswer(id: "commitment", label: "The commitment", question: "Which commitment is this about?"),
        steps: [ActivityStep(id: "hard day", label: "On a hard day", choosing: "Which one would get you going on a hard day?")],
        smallTryQuestion: "What one change would give this commitment more of that?")

    static let mineToMove = Activity(
        id: "mineToMove",
        title: "Mine to move",
        summary: "What's in your hands, and what isn't?",
        goodFor: "Worry that goes round and round.",
        whatYouDo: "Put each worry inside or outside the circle of what you can change.",
        whatYouLeaveWith: "One thing to act on, and a few to leave alone.",
        symbol: "hand.raised",
        need: .hard, home: .any, alsoFor: ["Personal", "Social", "Impact"],
        board: .circle(inside: "In my hands", outside: "Not in my hands"),
        boardQuestion: "Which of these can you change?",
        cardPrompts: ["Something on your mind", "What else is going round?"],
        steps: [ActivityStep(id: "act", label: "In your hands", choosing: "Which one will you act on?", from: .place("In my hands")),
                ActivityStep(id: "leave", label: "The rest", writing: "What would help you leave the others alone for now?")],
        smallTryQuestion: "What's the first small move?")

    static let aClearing = Activity(
        id: "aClearing",
        title: "A clearing",
        summary: "Set things down until there's room.",
        goodFor: "The start of a season, before you commit.",
        whatYouDo: "Lay out everything that wants your time. Put down what isn't for this season and watch the space open.",
        whatYouLeaveWith: "A short list of what this season isn't for.",
        symbol: "wind",
        need: .choose, home: .any, alsoFor: ["Work", "Recreation"],
        board: .clearing(setDown: "This season isn't for"),
        boardQuestion: "What wants your time?",
        cardPrompts: ["Something that wants your time", "What else are you holding?"],
        steps: [ActivityStep(id: "room", label: "The space", writing: "What is the open space for?")],
        smallTryQuestion: "What's one thing you could say no to this week?")

    // MARK: One part of life

    static let workAnyway = Activity(
        id: "workAnyway",
        title: "The work I'd do anyway",
        summary: "Sort your work by why you'd do it.",
        goodFor: "Finding the work inside your job that's yours.",
        whatYouDo: "Put each thing you do on a card. Sort: I'd do it anyway, glad to be paid for it, only for the pay.",
        whatYouLeaveWith: "One kind of work to do more of.",
        symbol: "briefcase",
        need: .knowYourself, home: .area("Work"),
        board: .piles(["I'd do it anyway", "Glad to be paid for it", "Only for the pay"]),
        boardQuestion: "Why do you do each part of your work?",
        cardPrompts: ["Something you do at work", "A part nobody sees", "Something you did last week"],
        steps: [ActivityStep(id: "more", label: "More of this", choosing: "Which would you like to do more of?",
                             from: .place("I'd do it anyway"), writing: "What is it about this one?")],
        smallTryQuestion: "What's one way to give it more room this week?")

    static let whatRefillsMe = Activity(
        id: "whatRefillsMe",
        title: "What refills me",
        summary: "Rest for five minutes, an hour or a day.",
        goodFor: "Feeling tired and reaching for your phone.",
        whatYouDo: "Write what truly rests you. Sort it by how long it takes.",
        whatYouLeaveWith: "A short list to use when you're tired.",
        symbol: "cup.and.saucer",
        need: .seeWhere, home: .area("Personal"),
        board: .piles(["Five minutes", "An hour", "A day"]),
        boardQuestion: "How long does each one take?",
        cardPrompts: ["Something that truly rests you", "Something quiet", "Something with someone else"],
        steps: [ActivityStep(id: "next", label: "Next time you're tired", choosing: "Which one will you reach for first?")],
        smallTryQuestion: "When could you have it this week?")

    static let theLastTime = Activity(
        id: "theLastTime",
        title: "The last time",
        summary: "Lay out people by when you last really talked.",
        goodFor: "Friends you think about and don't call.",
        whatYouDo: "Place people along a line from this week to long ago. Notice who surprises you.",
        whatYouLeaveWith: "One person to call.",
        symbol: "phone",
        need: .seeWhere, home: .area("Social"),
        board: .line(from: "This week", to: "Long ago"),
        boardQuestion: "When did you last really talk?",
        cardPrompts: ["Someone's name", "Someone you think about", "Someone who knew you before"],
        steps: [ActivityStep(id: "who", label: "Who surprised you", choosing: "Who would you like to hear from?",
                             writing: "What would you want to ask them?")],
        smallTryQuestion: "When could you call, or write?")

    static let whoItReaches = Activity(
        id: "whoItReaches",
        title: "Who it reaches",
        summary: "See how far the things you do travel.",
        goodFor: "Wondering whether what you do matters.",
        whatYouDo: "Place what you do on the ripples: one person, people nearby, your field, people you'll never meet.",
        whatYouLeaveWith: "The ripple you want to spend more time in.",
        symbol: "dot.radiowaves.left.and.right",
        need: .seeWhere, home: .area("Impact"),
        board: .rings(center: "", names: ["One person", "People nearby", "Your field", "People you'll never meet"]),
        boardQuestion: "How far does each thing you do reach?",
        cardPrompts: ["Something you do", "Something you did for one person", "Something you made"],
        steps: [ActivityStep(id: "ripple", label: "Your ripple", choosing: "Which ripple do you want to spend more time in?",
                             from: .places, writing: "What draws you there?")],
        smallTryQuestion: "What's one small thing you could do in that ripple?")

    static let usedToLove = Activity(
        id: "usedToLove",
        title: "Things I used to love",
        summary: "Bring it back, remember it or let it be.",
        goodFor: "Having forgotten what you do for fun.",
        whatYouDo: "Write what you loved at 10, at 20 and last year. Sort the cards.",
        whatYouLeaveWith: "One thing to try again.",
        symbol: "guitars",
        need: .knowYourself, home: .area("Recreation"),
        board: .piles(["Bring it back", "Remember it", "Let it be"]),
        boardQuestion: "What did you love, and what now?",
        cardPrompts: ["Something you loved at 10", "Something you loved at 20", "Something from last year"],
        steps: [ActivityStep(id: "again", label: "One to try again", choosing: "Which would you try again?",
                             from: .place("Bring it back"), writing: "What did you love about it?")],
        smallTryQuestion: "What's the smallest way back into it?")

    // MARK: More for your whole life

    static let ifOneGrows = Activity(
        id: "ifOneGrows",
        title: "If one grows",
        summary: "Make one part of life bigger and see what gives.",
        goodFor: "Before you say yes to more.",
        whatYouDo: "Draw your life as it is. Then grow an area and watch the others shrink to make room.",
        whatYouLeaveWith: "A size for each area you can live with this season.",
        symbol: "circle.hexagongrid",
        need: .choose, home: .wholeLife,
        board: .sizes(now: "As it is", wanted: "As I'd like it"),
        boardQuestion: "How much room does each part take?",
        cardPrompts: ["Another part of your life"],
        starter: .areas,
        steps: [ActivityStep(id: "giving up", label: "What gives", writing: "What would you really be giving up?")],
        smallTryQuestion: "What's one small way to make that room?")

    // MARK: More for any part of life

    static let whatItTaughtMe = Activity(
        id: "whatItTaughtMe",
        title: "What it taught me",
        summary: "Keep the lesson. Leave the rest.",
        goodFor: "After something went wrong.",
        whatYouDo: "Break what happened into pieces. Sort them: keep, repair or leave behind.",
        whatYouLeaveWith: "One lesson in a sentence.",
        symbol: "lightbulb",
        need: .hard, home: .any, alsoFor: ["Social"],
        board: .piles(["Keep", "Repair", "Leave behind"]),
        boardQuestion: "What happened, piece by piece?",
        cardPrompts: ["One piece of what happened", "Something you said or did", "Something you learned"],
        steps: [ActivityStep(id: "lesson", label: "The lesson", choosing: "Which piece do you want to keep?",
                             from: .place("Keep"), writing: "What did it teach you, in one sentence?")],
        smallTryQuestion: "What's one thing you could repair, or do differently next time?")

    static let aSmallTry = Activity(
        id: "aSmallTry",
        title: "A small try",
        summary: "Shrink an idea until you could do it this week.",
        goodFor: "An idea about your life you haven't tested.",
        whatYouDo: "Make the idea smaller, step by step, until it needs no permission and no money.",
        whatYouLeaveWith: "One conversation or one afternoon to try.",
        symbol: "arrow.down.right.and.arrow.up.left",
        need: .makeReal, home: .any, alsoFor: ["Work", "Impact"],
        board: .shrinking,
        boardQuestion: "How small could it be and still be real?",
        cardPrompts: ["The idea, as big as it is", "The same idea, a size smaller", "Smaller. No permission needed",
                      "Smaller. No money needed", "Small enough for one afternoon"],
        steps: [ActivityStep(id: "find out", label: "What it's for", writing: "What would you find out by trying it?")],
        smallTryQuestion: "When will you do it, and with whom?")

    static let howIWantToFeel = Activity(
        id: "howIWantToFeel",
        title: "How I want to feel",
        summary: "Put a feeling into words you could look back on.",
        goodFor: "A season that hasn't got a declaration yet.",
        whatYouDo: "Write how you'd like to feel, one feeling on each card. Sort them by how often you feel that way now.",
        whatYouLeaveWith: "One line in your own words to head for this season.",
        symbol: "figure.mind.and.body",
        need: .choose, home: .any,
        board: .piles(["Already", "Now and then", "Not yet"]),
        boardQuestion: "How often do you feel each one?",
        cardPrompts: ["How you'd like to feel getting up", "How you'd like to feel after a long day", "One you'd keep if nobody could see it"],
        steps: [ActivityStep(id: "feeling", label: "The one to head for", choosing: "Which would you most like more of?"),
                ActivityStep(id: "milestone", label: "In your own words",
                             writing: "If you felt this way by the end of the season, how would you say it?")],
        smallTryQuestion: "What's one thing this week that would feel a little like that?")

    // MARK: More for one part of life

    static let partsOfMyJob = Activity(
        id: "partsOfMyJob",
        title: "The parts of my job",
        summary: "Draw each part the size it is, then the size you want.",
        goodFor: "A job that's changed around you.",
        whatYouDo: "Make each part of your work as big as the space it takes. Then resize it.",
        whatYouLeaveWith: "One part to grow, and one to hand off or shrink.",
        symbol: "chart.pie",
        need: .seeWhere, home: .area("Work"),
        board: .sizes(now: "As it is", wanted: "As I'd like it"),
        boardQuestion: "How much room does each part take?",
        cardPrompts: ["A part of your work", "Something that takes a lot of time", "Something you wish took more"],
        steps: [ActivityStep(id: "grow", label: "The part to grow", choosing: "Which part would you most like to grow?",
                             writing: "What would have to shrink, or go to someone else?")],
        smallTryQuestion: "What's one thing you could hand off or cut short this week?")

    static let promisesToMyself = Activity(
        id: "promisesToMyself",
        title: "Promises to myself",
        summary: "Keep it, reword it or release it.",
        goodFor: "Old plans that still make you feel guilty.",
        whatYouDo: "Write the promises you've made to yourself. Sort each one.",
        whatYouLeaveWith: "One promise in words you can keep.",
        symbol: "envelope.open",
        need: .hard, home: .area("Personal"),
        board: .piles(["Keep it", "Reword it", "Release it"]),
        boardQuestion: "Which promises are you still carrying?",
        cardPrompts: ["Something you promised yourself", "One from years ago", "One that makes you feel guilty"],
        steps: [ActivityStep(id: "promise", label: "One promise", choosing: "Which would you like to say differently?",
                             from: .place("Reword it"), writing: "How would you say it now, so you can keep it?")],
        smallTryQuestion: "What's one small way to keep it this week?")

    static let myPeople = Activity(
        id: "myPeople",
        title: "My people",
        summary: "Who's close, and who do you wish were closer?",
        goodFor: "Friendships and family that drift without a decision.",
        whatYouDo: "Put people nearer or further from you, as it is now. Move one to where you'd like them.",
        whatYouLeaveWith: "One person to reach out to.",
        symbol: "person.2",
        need: .seeWhere, home: .area("Social"),
        board: .rings(center: "Me", names: []),
        boardQuestion: "How close is each person right now?",
        cardPrompts: ["Someone's name", "Someone you see every week", "Someone you miss"],
        steps: [ActivityStep(id: "closer", label: "Closer", choosing: "Who do you wish were closer?",
                             writing: "What would closer look like?")],
        smallTryQuestion: "How could you reach out this week?")

    static let bothersMeEnough = Activity(
        id: "bothersMeEnough",
        title: "What bothers me enough",
        summary: "Two problems at a time, until one is yours.",
        goodFor: "Caring about too much to begin.",
        whatYouDo: "Write the problems you care about. Hold up two, keep the one you'd work on, and go again.",
        whatYouLeaveWith: "One problem to learn about this season.",
        symbol: "scalemass",
        need: .choose, home: .area("Impact"),
        board: .versus,
        boardQuestion: "Which one would you work on?",
        cardPrompts: ["A problem you care about", "Something that isn't right near you", "One you keep coming back to"],
        steps: [ActivityStep(id: "why this", label: "Why this one", writing: "What is it about this one?")],
        smallTryQuestion: "Who or what could teach you more about it?")

    static let weekendByHand = Activity(
        id: "weekendByHand",
        title: "A weekend by hand",
        summary: "Paint two days with nothing useful in them.",
        goodFor: "Weekends that turn into errands.",
        whatYouDo: "Paint a weekend you'd enjoy. Then mark one piece you could have this Saturday.",
        whatYouLeaveWith: "One piece of it to look forward to.",
        symbol: "paintbrush",
        need: .makeReal, home: .area("Recreation"),
        board: .painting(columns: ["Saturday", "Sunday"], rows: ["Early", "Morning", "Midday", "Afternoon", "Evening", "Night"]),
        boardQuestion: "What would a weekend you'd enjoy look like?",
        cardPrompts: ["Something you'd enjoy", "Something slow", "Someone to spend it with"],
        steps: [ActivityStep(id: "piece", label: "This Saturday", choosing: "Which piece could you have this Saturday?")],
        smallTryQuestion: "What would make sure it happens?")
}
