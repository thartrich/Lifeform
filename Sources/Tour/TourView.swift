import SwiftUI

/// Three months with Lifeform, as an invented person lived them. It opens
/// from the first onboarding and from Settings. Nothing is saved.
struct TourView: View {
    /// The last button: "Start mine" before someone has begun.
    var ending = "Done"

    @Environment(\.dismiss) private var dismiss
    @State private var moment = 0
    @State private var step = 0
    @State private var width: CGFloat = 0

    private var moments: [TourMoment] { Ines.moments }
    private var current: TourMoment { moments[moment] }
    private var shown: TourStep { current.steps[step] }
    private var isFirst: Bool { moment == 0 && step == 0 }
    private var isLast: Bool { moment == moments.count - 1 && step == current.steps.count - 1 }

    var body: some View {
        ZStack {
            Paper()
            ScrollView {
                Group {
                    if width > 760 {
                        HStack(alignment: .top, spacing: 40) {
                            story.frame(width: 280, alignment: .leading)
                            screen.frame(maxWidth: 560)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 28) {
                            story
                            screen
                        }
                        .frame(maxWidth: 560)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            // Each step begins at its top.
            .id("\(moment) \(step)")
            .safeAreaBar(edge: .top) { topBar }
            .safeAreaBar(edge: .bottom) { bottomBar }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .tint(Theme.tealLabel)
        #if os(macOS)
        .frame(minWidth: 880, minHeight: 600)
        #endif
    }

    // MARK: The story

    private var story: some View {
        VStack(alignment: .leading, spacing: 14) {
            if isFirst {
                Text("Three months with Lifeform").eyebrow()
                Text("Meet Ines. She runs the front desk at a dental clinic and feels meant for something else. She's invented, and nothing here touches your own pages.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                    .padding(.bottom, 10)
            }
            Text(current.date).font(.lfCallout).foregroundStyle(.secondary)
            Text(current.title)
                .font(.title.weight(.heavy))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if step == 0 { Text(current.story).font(.lfBody).lineSpacing(4) }
            Rectangle().fill(Theme.line).frame(height: 1).padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 5) {
                Text(shown.caption).font(.lfBodyMedium).lineSpacing(3)
                if !shown.detail.isEmpty { Text(shown.detail).font(.lfBody).foregroundStyle(.secondary).lineSpacing(3) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var screen: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("\(shown.device.name), \(shown.place)", systemImage: shown.device.symbol)
                .font(.lfCaption)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 18) {
                TourScreen(blocks: shown.screen, next: next)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(FieldSurface(isActive: false))
        }
    }

    // MARK: Moving through

    private var topBar: some View {
        HStack {
            Button("Close", systemImage: "xmark") { dismiss() }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .keyboardShortcut(.cancelAction)
                .frame(width: 32, alignment: .leading)
            Spacer()
            ProgressDots(current: moment, total: moments.count)
            Spacer()
            Menu {
                ForEach(Array(moments.enumerated()), id: \.element.id) { index, each in
                    Button("\(each.date): \(each.title)") { go(to: index) }
                }
            } label: {
                Image(systemName: "list.bullet").contentShape(Rectangle())
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(.borderless)
            .frame(width: 32, alignment: .trailing)
            .accessibilityLabel("Go to another moment")
        }
        .padding()
    }

    private var bottomBar: some View {
        HStack {
            if !isFirst {
                Button("Back", action: back)
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.tealLabel)
            }
            Spacer()
            Button(isLast ? ending : "Next", action: next).buttonStyle(.ink)
        }
        .padding()
    }

    private func next() {
        if step < current.steps.count - 1 { step += 1 } else if isLast { dismiss() } else { go(to: moment + 1) }
    }

    private func back() {
        guard !isFirst else { return }
        if step > 0 { step -= 1 } else {
            moment -= 1
            step = current.steps.count - 1
        }
    }

    private func go(to index: Int) {
        moment = index
        step = 0
    }
}

/// Draws a screen of the story with the app's own pieces.
struct TourScreen: View {
    let blocks: [TourBlock]
    let next: () -> Void

    var body: some View {
        ForEach(Array(blocks.enumerated()), id: \.offset) { TourPiece(block: $0.element, next: next) }
    }
}

private struct TourPiece: View {
    let block: TourBlock
    let next: () -> Void

    var body: some View {
        switch block {
        case .greeting(let words): greeting(words)
        case .label(let words): Text(words).eyebrow()
        case .title(let words): Text(words).font(.lfTitle.weight(.bold)).lineSpacing(3)
        case .words(let words): Text("“\(words)”").font(.lfTitle3).lineSpacing(4)
        case .text(let words): Text(words).font(.lfBody).lineSpacing(4)
        case .quiet(let words): Text(words).font(.lfCallout).foregroundStyle(.secondary).lineSpacing(3)
        case .question(let words, let quote): question(words, quote)
        case .answer(let words): box(words)
        case .field(let words): field(words)
        case .quoted(let words, let note): Quoted(words: words, note: note)
        case .facts(let all): facts(all)
        case .card(let inside): card(inside)
        case .chips(let all, let on): chips(all, on)
        case .areas(let on): areas(on)
        case .choices(let all, let on): choices(all, on)
        case .piles(let all): piles(all)
        case .lines(let all): lines(all)
        case .notification(let title, let words): notification(title, words)
        case .breath: BreathingCircle().frame(maxWidth: .infinity)
        case .wheel(let places): TourWheel(places: places)
        case .lifeLines(let all): lifeLines(all)
        case .days(let touched, let count): days(touched, count)
        case .circles(let moment, let action, let ease, let movable):
            TourCircles(moment: moment, action: action, movable: movable, ease: ease)
        case .habit(let words): TourHabit(words: words)
        case .ahead(let words): ahead(words)
        case .milestone(let date, let area, let words): milestone(date, area, words)
        case .people(let names, let title): people(names, title)
        case .sides(let all): sides(all)
        case .buttons(let main, let rest): buttons(main, rest)
        }
    }

    private func card(_ inside: [TourBlock]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            TourScreen(blocks: inside, next: next)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
    }

    private func greeting(_ words: String) -> some View {
        HStack(spacing: 12) {
            LifeformMark().fill(Theme.tealLabel).frame(width: 38, height: 28).accessibilityHidden(true)
            Text(words).font(.title.weight(.heavy))
        }
        .frame(maxWidth: .infinity)
    }

    private func question(_ words: String, _ quote: String?) -> some View {
        let all = quote.map { Text("\(Text("“\($0)”").foregroundStyle(Theme.tealLabel)) \(Text(words))") } ?? Text(words)
        return all.font(.lfTitle3.weight(.bold)).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
    }

    private func box(_ words: String) -> some View {
        Text(words)
            .font(.lfBody)
            .lineSpacing(4)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line, lineWidth: 1))
    }

    private func field(_ words: String) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(words.isEmpty ? "What's going on in your life?" : words)
                .font(.lfTitle3.weight(.regular))
                .foregroundStyle(words.isEmpty ? .secondary : .primary)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
            HStack(spacing: 16) {
                Image(systemName: "plus")
                Spacer(minLength: 0)
                Image(systemName: "mic")
                Image(systemName: "arrow.up")
                    .foregroundStyle(words.isEmpty ? Color.secondary : Color.white)
                    .frame(width: 34, height: 34)
                    .background(words.isEmpty ? Theme.line : Theme.teal, in: Circle())
            }
            .foregroundStyle(Theme.tealLabel)
            .accessibilityHidden(true)
        }
        .padding(16)
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Theme.fieldLine, lineWidth: 1))
    }

    private func facts(_ all: [TourLine]) -> some View {
        VStack(spacing: 10) {
            ForEach(all, id: \.self) { fact in
                HStack(alignment: .firstTextBaseline) {
                    Text(fact.note).foregroundStyle(.secondary)
                    Spacer(minLength: 16)
                    Text(fact.words).fontWeight(.medium).multilineTextAlignment(.trailing)
                }
                .font(.lfCallout)
            }
        }
    }

    private func chip(_ words: String, isOn: Bool, color: AreaColor = .teal) -> some View {
        Text(words)
            .font(.lfCallout.weight(.medium))
            .foregroundStyle(isOn ? Color.white : color.label)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(isOn ? color.fill : Color.clear, in: Capsule())
            .overlay(Capsule().strokeBorder(isOn ? Color.clear : color.label.opacity(0.5), lineWidth: 1))
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func chips(_ all: [String], _ on: Set<String>) -> some View {
        WrapLayout(spacing: 8) { ForEach(all, id: \.self) { chip($0, isOn: on.contains($0)) } }
    }

    private func areas(_ on: Set<TourArea>) -> some View {
        WrapLayout(spacing: 8) { ForEach(TourArea.allCases) { chip($0.rawValue, isOn: on.contains($0), color: $0.color) } }
    }

    private func choices(_ all: [TourOption], _ on: Int?) -> some View {
        VStack(spacing: 8) {
            ForEach(Array(all.enumerated()), id: \.offset) { index, option in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(option.title).font(.lfBodyMedium)
                        if !option.detail.isEmpty { Text(option.detail).font(.lfCallout).foregroundStyle(.secondary) }
                    }
                    Spacer(minLength: 0)
                    if index == on { Image(systemName: "checkmark").foregroundStyle(Theme.tealLabel) }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .overlay(RoundedRectangle(cornerRadius: 15)
                    .strokeBorder(index == on ? Theme.tealLabel : Theme.line, lineWidth: index == on ? 1.5 : 1))
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(index == on ? .isSelected : [])
            }
        }
    }

    /// Each pile's name, then its cards.
    private func piles(_ all: [TourLine]) -> some View {
        VStack(spacing: 10) {
            ForEach(all, id: \.self) { pile in
                VStack(alignment: .leading, spacing: 10) {
                    Text(pile.note).font(.lfBodyMedium)
                    WrapLayout(spacing: 8) {
                        ForEach(pile.words.split(separator: "\n").map(String.init), id: \.self) { card in
                            Text(card)
                                .font(.lfCallout)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line, lineWidth: 1))
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(SoftFill())
            }
        }
    }

    private func dots(_ areas: [TourArea]) -> some View {
        HStack(spacing: 5) { ForEach(areas) { dot($0) } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(areas.map(\.rawValue).joined(separator: ", "))
    }

    private func dot(_ area: TourArea, size: CGFloat = 11) -> some View {
        Circle().fill(area.color.label).frame(width: size, height: size)
    }

    private func sun(_ area: TourArea?, isAhead: Bool = false) -> some View {
        Image(systemName: isAhead ? "sun.horizon" : "sun.horizon.fill")
            .font(.lfTitle3)
            .foregroundStyle(area?.color.label ?? Theme.tealLabel)
            .frame(width: 30)
            .accessibilityHidden(true)
    }

    private func lines(_ all: [TourLine]) -> some View {
        VStack(spacing: 0) {
            ForEach(all, id: \.self) { line in
                Rectangle().fill(Theme.line).frame(height: 1)
                HStack(alignment: .top, spacing: 10) {
                    if line.isMilestone { sun(line.areas.first) }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(line.note).font(.lfCaption).foregroundStyle(.secondary)
                        Text(line.words).font(.lfBody).lineSpacing(3)
                    }
                    Spacer(minLength: 8)
                    if !line.isMilestone, !line.areas.isEmpty { dots(line.areas) }
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func notification(_ title: String, _ words: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            LifeformMark().fill(Color.white)
                .frame(width: 24, height: 18)
                .frame(width: 40, height: 40)
                .background(Theme.teal, in: RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.lfBodyMedium)
                Text(words).font(.lfCallout).lineSpacing(2)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .modifier(SoftFill())
        .padding(.vertical, 24)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Notification. \(title) \(words)")
    }

    private func lifeLines(_ all: [TourArea: String]) -> some View {
        VStack(spacing: 0) {
            ForEach(TourArea.allCases) { area in
                Rectangle().fill(Theme.line).frame(height: 1)
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    Text(area.rawValue).font(.lfCallout.weight(.medium)).foregroundStyle(area.color.label).frame(width: 96, alignment: .leading)
                    Text(all[area] ?? "Open for now")
                        .font(.lfBody)
                        .foregroundStyle(all[area] == nil ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func days(_ touched: [TourArea: [Int]], _ count: Int) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(TourArea.allCases) { area in
                let marked = touched[area] ?? []
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        dot(area)
                        Text(area.rawValue).font(.lfBodyMedium)
                    }
                    HStack(spacing: 0) {
                        ForEach(1...count, id: \.self) { day in
                            ZStack {
                                if marked.contains(day) { dot(area, size: 8) } else { Circle().fill(Theme.line).frame(width: 4, height: 4) }
                            }
                            .frame(maxWidth: .infinity, minHeight: 12)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(area.rawValue)
                .accessibilityValue(marked.isEmpty ? "Not marked" : "Marked on the \(marked.map(String.init).joined(separator: ", "))")
            }
        }
    }

    private func ahead(_ words: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            sun(nil, isAhead: true)
            VStack(alignment: .leading, spacing: 4) {
                Text(words).font(.lfTitle3).lineSpacing(3)
                Text("No date. You'll know it when it happens.").font(.lfCallout).foregroundStyle(.secondary)
            }
        }
    }

    private func milestone(_ date: String, _ area: TourArea, _ words: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            sun(area)
            VStack(alignment: .leading, spacing: 4) {
                if !date.isEmpty { Text(date).font(.lfCaption).foregroundStyle(.secondary) }
                Text(words).font(.lfTitle3).lineSpacing(3)
            }
        }
    }

    private func person(_ name: String) -> some View {
        Text(String(name.prefix(1)))
            .font(.lfCallout.weight(.bold))
            .frame(width: 30, height: 30)
            .background(Theme.paper, in: Circle())
            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 1.5))
            .accessibilityHidden(true)
    }

    private func people(_ names: [String], _ title: String) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: -8) { ForEach(names, id: \.self) { person($0) } }
            Text(title).font(.lfBodyMedium)
        }
    }

    /// Each person's answer, with the name above it.
    private func sides(_ all: [TourLine]) -> some View {
        VStack(spacing: 10) {
            ForEach(all, id: \.self) { side in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        person(side.note)
                        Text(side.note).font(.lfCallout.weight(.medium))
                    }
                    Text(side.words).font(.lfTitle3).lineSpacing(3)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(SoftFill())
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// The ways out of a step, which the app keeps at the left in plain words.
    private static let waysOut: Set<String> = ["Stop here", "Not now", "Not this time", "Skip", "Keep asking", "Don't keep",
                                               "Leave it open", "Leave it as it was", "We're not there yet"]

    /// As the app has them: a step's main button at the right, and a page's
    /// own buttons in a row from the left.
    @ViewBuilder
    private func buttons(_ main: String?, _ rest: [String]) -> some View {
        let out = rest.first(where: Self.waysOut.contains)
        let others = rest.filter { $0 != out }
        if main == "Pick it up" || (main == nil && out == nil) {
            WrapLayout(spacing: 10) {
                if let main { Button(main, action: next).buttonStyle(InkButtonStyle(isSmall: true)) }
                ForEach(others, id: \.self) { drawn($0) }
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    drawnWayOut(out)
                    Spacer(minLength: 24)
                    ForEach(others, id: \.self) { drawn($0) }
                    if let main { Button(main, action: next).buttonStyle(InkButtonStyle(isSmall: true)) }
                }
                VStack(alignment: .trailing, spacing: 12) {
                    ForEach(others, id: \.self) { drawn($0) }
                    HStack(spacing: 10) {
                        drawnWayOut(out)
                        Spacer(minLength: 24)
                        if let main { Button(main, action: next).buttonStyle(InkButtonStyle(isSmall: true)) }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func drawnWayOut(_ words: String?) -> some View {
        if let words { Text(words).font(.lfBodyMedium).foregroundStyle(.secondary).padding(.vertical, 8) }
    }

    /// Only drawn, so it reads as part of the picture.
    private func drawn(_ words: String) -> some View {
        Text(words)
            .font(.lfBodyMedium)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
    }
}

/// The two circles, which can be tried here. They go back when the page turns.
private struct TourCircles: View {
    let moment: String
    let action: String
    let movable: Bool
    @State var ease: Habit.Ease?

    var body: some View {
        VStack(spacing: 14) {
            TwoCircles(ease: ease, color: TourArea.making.color.label)
            HStack(alignment: .top, spacing: 18) {
                half("After", moment)
                half("Then", action)
            }
            if movable {
                Picker("Does it happen without thinking?", selection: $ease) {
                    ForEach(Habit.Ease.allCases) { Text($0.title).tag(Habit.Ease?.some($0)) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 380)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func half(_ title: String, _ words: String) -> some View {
        VStack(spacing: 3) {
            Text(title).font(.lfCaption).foregroundStyle(.secondary)
            Text(words).font(.lfBodyMedium)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

/// The line on Today, to try. Nothing is kept here either.
private struct TourHabit: View {
    let words: String
    @State private var isDone = false

    var body: some View {
        HStack(spacing: 14) {
            Text(isDone ? "Done for today." : words).lineSpacing(3).foregroundStyle(isDone ? .secondary : .primary)
            Spacer(minLength: 0)
            Button(isDone ? "Undo" : "Did it") { withAnimation { isDone.toggle() } }
                .buttonStyle(OutlineButtonStyle(isSmall: true))
        }
        .font(.lfCallout)
        .padding(.vertical, 14)
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
    }
}

/// Ines's wheel, drawn like the one on My designed life.
private struct TourWheel: View {
    let places: [TourArea: Double]

    private func words(_ area: TourArea) -> String {
        guard let place = places[area] else { return "Not placed yet" }
        return place > 0.66 ? "Close to the life she wants" : (place > 0.33 ? "Between near and far" : "Far from the life she wants")
    }

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            ZStack {
                ForEach(Array(TourArea.allCases.enumerated()), id: \.element) { index, area in
                    Petal(outline: PetalOutline(index: index, count: TourArea.allCases.count), name: area.rawValue, symbol: area.symbol,
                          color: area.color, closeness: places[area], showsName: true, isQuiet: false, bloom: .settled, size: size)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(area.rawValue)
                        .accessibilityValue(words(area))
                }
            }
            .frame(width: size, height: size)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 400)
        .frame(maxWidth: .infinity)
    }
}
