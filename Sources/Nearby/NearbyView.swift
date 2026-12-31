import MapKit
import SwiftData
import SwiftUI

/// Why the sheet opened: to look for places, or to change a plan.
enum NearbyStart: Identifiable {
    case look(Outing)
    case change(OutingPlan)

    var id: String {
        switch self {
        case .look: "look"
        case .change: "change"
        }
    }
}

/// From a step to a plan: what sort of evening, up to three places Apple Maps
/// returned, and one to choose or none. Lifeform never names a place itself.
struct NearbyView: View {
    let note: Note
    let start: NearbyStart

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var stage: Stage
    @State private var day: Date
    @State private var isOtherDay = false
    @State private var sort: Outing.Sort = .different
    @State private var maps = AppleMaps()
    @State private var ideas: [PlaceIdea] = []
    @State private var did: [String] = []
    @State private var card: MKMapItem?
    @State private var cardID = ""
    @State private var plan: OutingPlan
    @State private var trouble = ""
    @State private var isAdding = false
    @State private var showsCalendar = false
    @State private var search: Task<Void, Never>?

    private enum Stage: Equatable { case asking, looking, found, nothing(furtherOut: Bool), unreachable, plan }

    private let days: [Date]
    private let opened = Date()

    init(note: Note, start: NearbyStart) {
        self.note = note
        self.start = start
        let days = OutingDay.choices()
        self.days = days
        _day = State(initialValue: days.first ?? Date())
        switch start {
        case .look:
            _stage = State(initialValue: .asking)
            _plan = State(initialValue: OutingPlan(place: "", address: "", latitude: 0, longitude: 0, when: Date(), note: ""))
        case .change(let plan):
            _stage = State(initialValue: .plan)
            _plan = State(initialValue: plan)
        }
    }

    private var outing: Outing? {
        if case .look(let outing) = start { return outing }
        return nil
    }
    private var town: Town? { ProfileStore.shared.town }

    var body: some View {
        #if os(macOS)
        screen
            .environment(\.screenHost, .sheet)
            .frame(minWidth: 540, minHeight: 600)
        #else
        NavigationStack {
            screen
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                }
        }
        .sheet(isPresented: $showsCalendar) {
            CalendarSheet(plan: tidied) { added in
                showsCalendar = false
                if added { keep(inCalendar: true) }
            }
            .ignoresSafeArea()
        }
        #endif
    }

    private var screen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                switch stage {
                case .asking: asking
                case .looking: lookingNow
                case .found: found
                case .nothing(let furtherOut): nothing(furtherOut)
                case .unreachable: unreachable
                case .plan: planning
                }
            }
            .column()
        }
        .scrollDismissesKeyboard(.interactively)
        .modifier(ScreenBars(stage == .plan ? "A plan to change" : "Places nearby", leave: "Close"))
        .tint(Theme.tealLabel)
        .onDisappear { search?.cancel() }
    }

    private func title(_ words: String) -> some View {
        Text(words).font(.lfTitle.weight(.bold)).lineSpacing(4).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
    }

    private func quiet(_ words: String) -> some View {
        Text(words).font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3)
    }

    // MARK: What sort

    @ViewBuilder
    private var asking: some View {
        VStack(alignment: .leading, spacing: 10) {
            quiet(note.step)
            title(outing?.question ?? "What sort of outing?")
        }
        VStack(alignment: .leading, spacing: 12) {
            WrapLayout(spacing: 8) {
                ForEach(days, id: \.self) { choice in
                    chip(choice.formatted(.dateTime.weekday(.wide).month(.wide).day()), !isOtherDay && day == choice) {
                        isOtherDay = false
                        day = choice
                    }
                }
                chip("Another day", isOtherDay) { isOtherDay = true }
            }
            if isOtherDay {
                DatePicker("Which day", selection: $day, in: opened..., displayedComponents: [.date]).font(.lfBody)
            }
            WrapLayout(spacing: 8) {
                ForEach(Outing.Sort.allCases) { choice in chip(choice.title, sort == choice) { sort = choice } }
            }
        }
        VStack(alignment: .leading, spacing: 14) {
            Text("What Lifeform will use").eyebrow()
            VStack(alignment: .leading, spacing: 3) {
                Text("“\(note.step)”").font(.lfBodyMedium).lineSpacing(3)
                quiet("This step, and nothing else on the page")
            }
            if let town {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Near \(town.short)").font(.lfBodyMedium)
                    quiet("The town in your profile. You can change it there.")
                }
            } else {
                TownField(town: Binding { ProfileStore.shared.town } set: { ProfileStore.shared.choose($0) }, label: "Where should it look?")
            }
        }
        quiet("Your words stay on this device. Apple Maps gets a kind of place, such as “quiet restaurant”, and the area around your town.")
        StepButtons {
            Button("Look for places") { look() }
                .buttonStyle(InkButtonStyle(isSmall: true))
                .disabled(town == nil)
        }
    }

    private func chip(_ title: String, _ isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(ChipStyle(isOn: isOn))
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: Looking

    private func look(furtherOut: Bool = false) {
        guard let outing, let town else { return }
        let step = note.step, sort = sort
        let reach = furtherOut ? Outing.Sort.furtherOut : sort.reach
        stage = .looking
        search?.cancel()
        search = Task { @MainActor in
            var searches = await Placer.searches(for: step, outing, sort: sort)
            let isRead = !searches.isEmpty
            if !isRead { searches = outing.searches(sort) }
            guard !Task.isCancelled else { return }
            do {
                var places = try await maps.find(searches, around: town, within: reach)
                guard !Task.isCancelled else { return }
                guard !places.isEmpty else {
                    stage = .nothing(furtherOut: furtherOut)
                    return
                }
                if sort == .near { places.sort { $0.distance < $1.distance } }
                var picks: [Int] = []
                if places.count > 3 {
                    picks = await Placer.picks(for: step, outing, sort: sort, from: places.map { "\($0.name)\($0.kind.isEmpty ? "" : ", \($0.kind)")" })
                }
                guard !Task.isCancelled else { return }
                ideas = picks.isEmpty ? Array(places.prefix(3)) : picks.map { places[$0] }
                did = [
                    isRead ? "Read your step, on this device" : "Noticed your step is about going somewhere, on this device",
                    "Searched Apple Maps for \(searches.map { "“\($0)”" }.formatted(.list(type: .and))), within \(far(reach)) of \(town.short)",
                    picks.isEmpty ? (sort == .near ? "Kept the ones closest to town" : "Kept the first ones Apple Maps returned")
                        : "Picked from the \(places.count) places Apple Maps returned, on this device",
                ]
                stage = .found
            } catch {
                if !Task.isCancelled { stage = .unreachable }
            }
        }
    }

    private func far(_ meters: Double) -> String { Outing.far(meters) }

    private var lookingNow: some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small)
            quiet("Looking near \(town?.short ?? "your town")")
        }
    }

    // MARK: What it found

    @ViewBuilder
    private var found: some View {
        VStack(alignment: .leading, spacing: 10) {
            quiet(day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
            title(ideas.count == 1 ? "One place that could fit" : "\(ideas.count == 2 ? "Two" : "Three") places that could fit")
            quiet(ideas.count == 1 ? "Choose it, or not." : "Choose one, or none.")
        }
        VStack(alignment: .leading, spacing: 14) {
            ForEach(ideas) { idea in place(idea) }
        }
        Button("None of these") { stage = .asking }.buttonStyle(OutlineButtonStyle(isSmall: true))
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(did, id: \.self) { line in quiet(line) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 10)
        } label: {
            Text("What Lifeform did").font(.lfBodyMedium).foregroundStyle(Theme.ink)
        }
        .tint(Theme.tealLabel)
    }

    private func place(_ idea: PlaceIdea) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(idea.name).font(.lfTitle3.weight(.bold)).lineSpacing(3)
                let detail = [idea.kind, idea.address].filter { !$0.isEmpty }.joined(separator: ". ")
                if !detail.isEmpty { Text(detail).font(.lfBody).lineSpacing(3) }
                if idea.distance >= 5_000 { quiet("About \(far(idea.distance)) from the middle of \(town?.short ?? "town").") }
                quiet("From \(idea.source). Its place card has the hours, when Apple knows them.")
            }
            StepButtons {
                Button("Choose this") { choose(idea) }.buttonStyle(InkButtonStyle(isSmall: true))
            } other: {
                Button("See its place card") {
                    cardID = idea.id
                    card = maps.item(for: idea)
                }
                .buttonStyle(OutlineButtonStyle(isSmall: true))
                .modifier(PlaceCardDetail(item: Binding { cardID == idea.id ? card : nil } set: { card = $0 }))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
    }

    @ViewBuilder
    private func nothing(_ furtherOut: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            title("Nothing nearby fit “\(sort.title.lowercased())”.")
            quiet(furtherOut ? "That was \(far(Outing.Sort.furtherOut)) around \(town?.short ?? "your town"). The step is still yours to do your own way."
                  : "You could look a little further out, or stay in and call it yours.")
        }
        StepButtons(out: "Leave it") {
            dismiss()
        } main: {
            if furtherOut {
                Button("Try another sort") { stage = .asking }.buttonStyle(InkButtonStyle(isSmall: true))
            } else {
                Button("Look further out") { look(furtherOut: true) }.buttonStyle(InkButtonStyle(isSmall: true))
            }
        }
    }

    @ViewBuilder
    private var unreachable: some View {
        VStack(alignment: .leading, spacing: 10) {
            title("Apple Maps can't be reached right now.")
            quiet("Lifeform can look for places once you're back online. Your step is still on the page.")
        }
        StepButtons(out: "Leave it") {
            dismiss()
        } main: {
            Button("Try again") { look() }.buttonStyle(InkButtonStyle(isSmall: true))
        }
    }

    // MARK: The plan

    private func choose(_ idea: PlaceIdea) {
        let when = OutingDay.at(outing?.hour ?? .evening, on: day)
        plan = OutingPlan(place: idea.name, address: idea.address, latitude: idea.latitude, longitude: idea.longitude, when: max(when, Date()), note: note.step)
        trouble = ""
        stage = .plan
    }

    @ViewBuilder
    private var planning: some View {
        VStack(alignment: .leading, spacing: 8) {
            title(plan.place)
            if !plan.address.isEmpty { quiet(plan.address) }
        }
        DatePicker("When", selection: $plan.when, in: Calendar.current.startOfDay(for: opened)..., displayedComponents: [.date, .hourAndMinute]).font(.lfBody)
        LineField(label: "A note for the day", prompt: "Anything you want to remember", text: $plan.note)
        if plan.inCalendar { quiet("It's in your calendar already. If you change it here, change it there too.") }
        if !trouble.isEmpty { Text(trouble).font(.lfCallout).lineSpacing(3) }
        StepButtons {
            if CalendarHelper.isReady, !plan.inCalendar {
                Button("Add to calendar") { addToCalendar() }
                    .buttonStyle(InkButtonStyle(isSmall: true))
                    .disabled(isAdding)
            } else {
                Button("Keep this plan") { keep(inCalendar: plan.inCalendar) }.buttonStyle(InkButtonStyle(isSmall: true))
            }
        } other: {
            if CalendarHelper.isReady, !plan.inCalendar {
                Button("I'll remember") { keep() }.buttonStyle(OutlineButtonStyle(isSmall: true))
            }
        }
        quiet("Lifeform doesn't book or pay. If it needs a table, you'd call or book it.")
    }

    private var tidied: OutingPlan {
        var plan = plan
        plan.note = plan.note.trimmed
        return plan
    }

    private func addToCalendar() {
        #if os(macOS)
        isAdding = true
        Task { @MainActor in
            trouble = await CalendarHelper.add(tidied) ?? ""
            isAdding = false
            if trouble.isEmpty { keep(inCalendar: true) }
        }
        #else
        showsCalendar = true
        #endif
    }

    private func keep(inCalendar: Bool = false) {
        var kept = tidied
        kept.inCalendar = inCalendar
        note.keep(kept)
        try? context.save()
        Task { await Reminders.shared.reschedule() }
        dismiss()
    }
}

/// Apple's own card for a place, with its hours and directions.
private struct PlaceCardDetail: ViewModifier {
    @Binding var item: MKMapItem?

    func body(content: Content) -> some View {
        #if os(macOS)
        content.mapItemDetailPopover(item: $item, displaysMap: true)
        #else
        content.mapItemDetailSheet(item: $item, displaysMap: true)
        #endif
    }
}

/// The plan on its page, until the day is over.
struct PlanCard: View {
    let plan: OutingPlan
    let change: () -> Void
    let letGo: () -> Void

    @State private var confirms = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your plan").eyebrow()
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(plan.place).font(.lfTitle3).lineSpacing(3)
                    Text(plan.whenText).font(.lfBody)
                    if !plan.address.isEmpty { Text(plan.address).font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3) }
                    if !plan.note.isEmpty { Text("“\(plan.note)”").font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3).padding(.top, 4) }
                }
                .textSelection(.enabled)
                WrapLayout(spacing: 10) {
                    if let url = plan.mapsURL { Link("See it in Maps", destination: url).buttonStyle(OutlineButtonStyle(isSmall: true)) }
                    Button("Change it", action: change).buttonStyle(OutlineButtonStyle(isSmall: true))
                    Button("Let it go") { confirms = true }.buttonStyle(OutlineButtonStyle(isSmall: true))
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(SoftFill())
        }
        .confirmationDialog("Let this plan go?", isPresented: $confirms, titleVisibility: .visible) {
            Button("Let it go", role: .destructive, action: letGo)
        } message: {
            Text(plan.inCalendar ? "Your step stays on the page. The event stays in your calendar until you remove it there." : "Your step stays on the page.")
        }
    }
}
