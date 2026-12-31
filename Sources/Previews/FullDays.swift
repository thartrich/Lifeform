#if DEBUG
import Foundation

/// What Ines wrote on her days. All of it is made up.
extension FullDays {
    struct Belief {
        let id: String
        let title: String
        let line: String
        let questions: [String]
    }

    static let principles = [
        Belief(id: "craft", title: "Craft", line: "A small thing done is still done.",
               questions: ["What will you finish today?", "What are your hands on?", "What comes up for you?"]),
        Belief(id: "kindness", title: "Kindness", line: "I fix what I can reach.",
               questions: ["Who's within reach today?", "What could you make a little easier?"]),
        Belief(id: "plainly", title: "Say it plainly", line: "If I can say it, I can start it.",
               questions: ["What's the plain version?", "What haven't you said yet?"]),
        Belief(id: "patience", title: "Patience", line: "Glue sets when it sets.",
               questions: ["What are you hurrying?", "What can wait?"]),
        Belief(id: "family", title: "Family", line: "I pick up when they call.",
               questions: ["Who would you like to hear from?", "What do they need from you today?"]),
    ]

    /// Day, intention, how it went, what it touched, what gave and what drained.
    /// Days with no look back were simply never closed.
    static let lines: [Line] = [
        Line(day: "9-28", intention: "Say what's actually wrong."),
        Line(day: "9-29", intention: "One thing at a time at the desk.", carried: .partly, areas: ["Work"], gave: "A man thanked me twice.", drained: "Two lines ringing at once."),
        Line(day: "10-01", intention: "Sand the stool. Nothing else.", carried: .yes, areas: ["Making"], gave: "The first smooth corner."),
        Line(day: "10-02", intention: "Lunch away from the desk.", carried: .no, areas: ["Work"], drained: "Lunch at the desk."),
        Line(day: "10-05", intention: "Walk home the long way.", carried: .yes, areas: ["Personal", "Recreation"], gave: "The light on the river."),
        Line(day: "10-06", intention: "Call Mom back.", carried: .yes, areas: ["Social"], gave: "She laughed at the stool."),
        Line(day: "10-08", intention: "Bring the small screwdriver.", carried: .yes, areas: ["Work", "Making"], gave: "The waiting room chair holds.", drained: "Forms, forms, forms."),
        Line(day: "10-09", intention: "Leave at five.", carried: .partly, areas: ["Work", "Personal"], drained: "The last call was the long one."),
        Line(day: "10-13", intention: "Ten kind minutes with the new hire."),
        Line(day: "10-15", intention: "Don't answer on the first ring.", carried: .yes, areas: ["Work"], gave: "Nobody noticed. I did."),
        Line(day: "10-17", intention: "Do nothing before ten.", carried: .yes, areas: ["Personal", "Recreation"], gave: "Coffee while it was hot."),
        Line(day: "10-20", intention: "Ask Ruth about Saturdays.", carried: .partly, areas: ["Making"], gave: "I wrote it down, at least."),
        Line(day: "10-22", intention: "Fix the printer before I complain about it.", carried: .yes, areas: ["Work"], gave: "Everyone cheered. For a printer."),
        Line(day: "10-24", intention: "Dinner with Jonas, no screens.", carried: .no, areas: ["Social"], drained: "We both brought work."),
        Line(day: "10-27", intention: "Say no to the extra shift.", carried: .yes, areas: ["Work", "Personal"], gave: "Saying it once, and stopping."),
        Line(day: "10-29", intention: "Let the phone ring once.", carried: .yes, areas: ["Work"], gave: "A breath between people."),
        Line(day: "10-31", intention: "Call Mom before the trick-or-treaters.", carried: .yes, areas: ["Social"], gave: "Her witch voice."),
        Line(day: "11-02", intention: "Glue first, then dinner.", carried: .partly, areas: ["Making"], gave: "Half of it held."),
        Line(day: "11-03", intention: "Leave at five.", carried: .yes, areas: ["Work", "Personal"], gave: "The train with seats on it."),
        Line(day: "11-04", intention: "Fix the leg on the stool before dinner.", carried: .yes, areas: ["Making", "Personal"], gave: "Quiet hands. The radio on.", drained: "Insurance calls until two."),
        Line(day: "11-06", intention: "Look up when someone comes in.", carried: .partly, areas: ["Work"], gave: "The boy with the dinosaur.", drained: "Short two people."),
        Line(day: "11-07", intention: "Listen more than I talk at the shop.", carried: .yes, areas: ["Making"], gave: "Ruth explaining a joint with her hands."),
        Line(day: "11-10", intention: "Soup on Tuesday.", carried: .yes, areas: ["Social"], gave: "Phones in the drawer."),
        Line(day: "11-12", intention: "Just get through today.", carried: .yes, areas: ["Work"], drained: "All of it."),
        // Seventeen days with nothing written. The clinic was short-staffed.
        Line(day: "11-29", intention: "Begin again with Saturdays.", carried: .yes, areas: ["Making"], gave: "Changing the plan instead of dropping it."),
        Line(day: "12-01", intention: "One call at a time.", carried: .partly, areas: ["Work"], drained: "Insurance calls, all afternoon."),
        Line(day: "12-02", intention: "Get home for the soup.", carried: .yes, areas: ["Social"], gave: "Soup, and nobody mentioned the clinic."),
        Line(day: "12-04", intention: "Leave the desk clear for Monday."),
        Line(day: "12-05", intention: "Learn the soldering iron.", carried: .yes, areas: ["Making", "Social"], gave: "Only one burnt finger."),
        Line(day: "12-08", intention: "Hand off the phones for an hour.", carried: .yes, areas: ["Work"], gave: "An hour of faces.", drained: "The second hour."),
        Line(day: "12-09", intention: "Go to bed when I'm tired.", carried: .yes, areas: ["Personal"], gave: "Ten hours."),
        Line(day: "12-10", intention: "Write down what Ruth said about cords."),
        Line(day: "12-12", intention: "Stay with the lamp until it works.", carried: .yes, areas: ["Making", "Social", "Personal"], gave: "The lamp worked. She cried a little."),
        Line(day: "12-15", intention: "Ask Jonas about his day first.", carried: .yes, areas: ["Social"], gave: "He had a good one."),
        Line(day: "12-16", intention: "Don't carry the desk up the stairs.", carried: .partly, areas: ["Work"], drained: "Insurance calls, then more of them."),
        Line(day: "12-18", intention: "Bring cookies for the night shift."),
        Line(day: "12-19", intention: "Teach the new volunteer the glue trick.", carried: .yes, areas: ["Making", "Social"], gave: "Being the one who knew."),
        Line(day: "12-21", intention: "Finish the wrapping before dinner.", carried: .yes, areas: ["Personal"], gave: "Paper scraps everywhere, and done."),
        Line(day: "12-22", intention: "Be easy on whoever calls.", carried: .yes, areas: ["Work"], gave: "Someone wished me a quiet night.", drained: "Holiday hours, forty times."),
        Line(day: "12-23", intention: "Find out about the pool.", carried: .yes, areas: ["Recreation"], gave: "My old goggles still fit."),
        Line(day: "12-24", intention: "Be at the table, not in the kitchen.", carried: .partly, areas: ["Social"], gave: "Mom's kitchen after everyone had gone."),
        Line(day: "12-26", intention: "A slow Saturday at the bench.", carried: .yes, areas: ["Making"], gave: "Ruth's radio and a box of clocks."),
        Line(day: "12-27", intention: "Decide nothing today.", carried: .yes, areas: ["Personal", "Social"], gave: "Leftovers. Jonas asleep on the couch."),
        // The days since, as many as have gone by.
        Line(day: "12-28", intention: "One song before I go up.", carried: .yes, areas: ["Work", "Personal"], gave: "Walking in with my shoulders down.", drained: "Monday phones."),
        Line(day: "12-29", intention: "Eat lunch with someone.", carried: .yes, areas: ["Work", "Social"], gave: "The new hire is funny."),
        Line(day: "12-30", intention: "Look at the small clock again.", carried: .partly, areas: ["Making"], gave: "It ticked for a minute.", drained: "Insurance calls until four."),
        Line(day: "12-31", intention: "Leave on time and mean it.", carried: .yes, areas: ["Personal"], gave: "The street before the lights came on."),
        Line(day: "12-32", intention: "Pack the goggles.", carried: .yes, areas: ["Recreation"], gave: "Ten minutes in the water. It counted."),
        Line(day: "12-33", intention: "Open the shop with Ruth.", carried: .yes, areas: ["Making", "Social"], gave: "The key was in my hand."),
    ]

    /// Each one is used once, oldest first.
    static let answers: [String: [String]] = [
        "craft": ["The stool, before the weekend.", "Nothing yet. I'd like that to change.", "One corner, sanded properly.", "I want to see an edge come clean.",
                  "The waiting room chair. It takes two minutes.", "I finished a form and nobody will ever know.", "Glue, clamps, and leaving it alone.",
                  "The stool rocks. I've stopped seeing it.", "A drawer that sticks. I know why now.", "Half a joint. It's still half more than yesterday.",
                  "The cord, if I can find the break.", "Same lamp. Different mistake.", "Writing the label so the next person understands.",
                  "Clock parts, in the order they came out.", "The handle on the blue mug.", "Only the first screw.", "The box of clocks. One of them.",
                  "A spring the size of an eyelash.", "The table, wiped down before I start.", "One spring back where it lives.",
                  "The kitchen light that flickers.", "Whatever comes in on Saturday.", "Oil, a cloth, five minutes.",
                  "The button on Jonas's coat.", "The clock that only runs lying down.", "The lid that never closed."],
        "kindness": ["The woman who comes early because she's scared.", "The new hire looks lost by ten.", "I could turn the chairs so nobody faces the door.",
                     "Jonas. He's tired too.", "Myself, which feels like cheating.", "Someone will be rude before nine. They'll be in pain.",
                     "Hold the door and mean it.", "The night shift gets nothing. I could leave something.", "Whoever's on hold.",
                     "The volunteer who's afraid of the drill.", "Someone who came in alone.", "The delivery man, every single day.",
                     "Me again. It's allowed.", "Whoever sits by the window."],
        "plainly": ["I'm bored and I'm calling it tired.", "I want Saturdays.", "I don't want the extra shift.", "I miss my own evenings.",
                    "I stopped because it felt like homework.", "I'm good at this. There, I said it.", "I'd like an hour without the phones.",
                    "I want to be home by six.", "I'm happy, mostly.",
                    "I need help with the wiring.", "I want this to keep going.", "The phones are too much for one person.",
                    "I'd rather be at the bench.", "I liked today."],
        "patience": ["I keep picking the piece up before it's dry.", "The answer from Ruth. She'll say when she says.", "My own hands. They're new at this.",
                     "The inbox can wait until I've sat down.", "I'm hurrying the weekend.", "It took my grandfather years. I've had weeks.",
                     "Dinner. It's soup. It'll keep.", "Nothing is late yet.",
                     "The clock stopped for years. One more week is fine.", "The call that hasn't come.", "My shoulders, coming down.",
                     "Learning the wiring before touching it.", "The spring will come when it comes."],
        "family": ["Mom. It's been a week.", "Jonas needs me to ask, not fix.", "My sister, even if it's only a photo.", "They need me to stop saying soon.",
                   "Mom wants to know what a clamp is.", "A real dinner. That's all he asked for.", "Whoever calls first gets the good story.",
                   "Someone to wash up while I dry.",
                   "My sister, for once without a reason.", "Jonas. Just him, no plans.", "Mom, about the tin of screws.",
                   "They need me home, not perfect.", "My aunt. She writes real letters.", "Anyone who wants to see the clock."],
    ]
}
#endif
