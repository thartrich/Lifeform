import SwiftData
import SwiftUI

/// The workbook: activities to open whenever one fits, pages to pick up again
/// and pages to reread. Nothing is assigned and nothing is counted.
struct WorkbookView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkbookPage.updatedAt, order: .reverse) private var pages: [WorkbookPage]

    @State private var areas = AreaStore.shared
    /// nil shows everything.
    @State private var area: String?
    @State private var search = ""
    @State private var opened: ActivityStart?
    @State private var letGo: WorkbookPage?
    @State private var isAdding = false
    @State private var newArea = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("What's calling you today?").font(.lfDisplay)
                        Text("Open one when it fits. Stop when you like, and pick it up another day.")
                            .font(.lfCallout)
                            .foregroundStyle(.secondary)
                            .lineSpacing(3)
                    }
                    tabs
                    if isBrowsing { begun }
                    if words.isEmpty { life }
                    ForEach(groups) { group in
                        section(group.title) { grid(group.activities) }
                    }
                    kept
                    if groups.isEmpty && keptPages.isEmpty { nothing }
                }
                .column()
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollEdgeEffectStyle(.soft, for: .top)
            .background(Paper())
            .navigationTitle("Workbook")
            .searchable(text: $search, prompt: "Search activities")
            .navigationDestination(for: WorkbookPage.self) { WorkbookPageView(page: $0) }
        }
        .sheet(item: $opened) { ActivityView(start: $0) }
        .confirmationDialog("Delete this page?", isPresented: isLettingGo, titleVisibility: .visible, presenting: letGo) { page in
            Button("Delete", role: .destructive) {
                context.delete(page)
                try? context.save()
            }
        } message: { _ in
            Text("What you made on it will be gone.")
        }
        .alert("Add an area", isPresented: $isAdding) {
            TextField("Name", text: $newArea)
            Button("Cancel", role: .cancel) {}
            Button("Add") {
                if let name = areas.add(newArea) { area = name }
            }
        } message: {
            Text("A part of your life, such as Home or Learning.")
        }
    }

    // MARK: Tabs and search

    private var words: String { search.trimmed }
    private var isBrowsing: Bool { area == nil && words.isEmpty }

    private var tabs: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                tab("All", isOn: area == nil) { area = nil }
                ForEach(areas.all, id: \.self) { name in
                    tab(name, isOn: area == name, color: Theme.area(name)) { area = name }
                }
                Button {
                    newArea = ""
                    isAdding = true
                } label: {
                    // The empty words keep it as tall as the others.
                    ZStack {
                        Text(" ")
                        Image(systemName: "plus")
                    }
                }
                .buttonStyle(ChipStyle(isOn: false))
                .accessibilityLabel("Add an area")
            }
            .padding(.vertical, 1)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    /// All is teal. Each area takes the color of its dot on My designed life.
    private func tab(_ name: String, isOn: Bool, color: AreaColor = .teal, action: @escaping () -> Void) -> some View {
        Button(name, action: action)
            .buttonStyle(ChipStyle(isOn: isOn, color: color))
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var groups: [ActivityGroup] {
        let found = words.isEmpty ? Activity.offered : Activity.offered.filter { $0.matches(words) }
        return ActivityGroup.arrange(found, area: area)
    }

    private var nothing: some View {
        Text(area.map { "Nothing matches “\(words)” in \($0). Try another word or All." } ?? "Nothing matches “\(words)”. Try another word.")
            .font(.lfBody)
            .foregroundStyle(.secondary)
    }

    private func grid(_ activities: [Activity]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12, alignment: .top)],
                  alignment: .leading, spacing: 12) {
            ForEach(activities) { activity in
                Button { opened = ActivityStart(activity: activity) } label: { ActivityCard(activity: activity) }
                    .buttonStyle(.plain)
            }
        }
    }

    // MARK: The whole life

    /// The way in to every line, or on an area's tab, that area's own line.
    @ViewBuilder
    private var life: some View {
        if let area {
            let line = LifeLines.shared.line(for: area).trimmed
            NavigationLink { LifeView() } label: {
                LifeCard(title: line.isEmpty ? "Open for now" : line, detail: LifeView.title, color: Theme.area(area).label)
            }
            .buttonStyle(.plain)
        } else {
            NavigationLink { LifeView() } label: {
                LifeCard(title: LifeView.title, detail: LifeView.summary, color: nil)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Pages

    @ViewBuilder
    private var begun: some View {
        let begun = pages.filter { $0.keptAt == nil }
        if !begun.isEmpty {
            section("Pick up again") {
                ForEach(begun) { page in
                    Button { opened = ActivityStart(activity: page.activity, page: page) } label: { PageCard(page: page) }
                        .buttonStyle(.plain)
                        .contextMenu { deleteButton(page) }
                }
            }
        }
    }

    /// Kept pages: all of them, an area's, or the ones with the words in.
    private var keptPages: [WorkbookPage] {
        pages.filter { page in
            guard page.keptAt != nil else { return false }
            if let area, page.activity.area != area { return false }
            return words.isEmpty || page.contains(words)
        }
    }

    @ViewBuilder
    private var kept: some View {
        if !keptPages.isEmpty {
            section("Your pages") {
                ForEach(keptPages) { page in
                    NavigationLink(value: page) { PageCard(page: page) }
                        .buttonStyle(.plain)
                        .contextMenu { deleteButton(page) }
                }
            }
        }
    }

    private var isLettingGo: Binding<Bool> {
        Binding { letGo != nil } set: { if !$0 { letGo = nil } }
    }

    private func deleteButton(_ page: WorkbookPage) -> some View {
        Button("Delete…", systemImage: "trash", role: .destructive) { letGo = page }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).eyebrow().padding(.bottom, 2)
            content()
        }
    }
}

/// Activities under one heading.
struct ActivityGroup: Identifiable {
    let title: String
    let activities: [Activity]

    var id: String { title }

    /// By need on All. On an area, what was made for it comes first, then what
    /// else helps there.
    static func arrange(_ found: [Activity], area: String?) -> [ActivityGroup] {
        let whole = ActivityGroup(title: "Your whole life", activities: found.filter { $0.home == .wholeLife })
        var groups: [ActivityGroup] = []
        if let area {
            let made = found.filter { $0.area == area }
            let also = found.filter { $0.alsoFor.contains(area) }
            groups.append(ActivityGroup(title: "Made for \(area)", activities: made))
            groups.append(ActivityGroup(title: "Also good for \(area)", activities: also))
            // An area someone added gets everything that works for any area.
            if !Activity.offered.contains(where: { $0.area == area }) {
                groups.append(ActivityGroup(title: "Good for \(area)", activities: found.filter { $0.home == .any }))
            }
            groups.append(whole)
        } else {
            groups.append(whole)
            for need in Activity.Need.allCases {
                groups.append(ActivityGroup(title: need.rawValue, activities: found.filter { $0.need == need && $0.home != .wholeLife }))
            }
        }
        return groups.filter { !$0.activities.isEmpty }
    }
}

/// The card that opens My designed life.
private struct LifeCard: View {
    let title: String
    let detail: String
    /// The area's color, on an area's own card.
    let color: Color?

    var body: some View {
        HStack(spacing: 14) {
            if let color {
                Circle().fill(color).frame(width: 11, height: 11)
            } else {
                PrincipleIcon(symbol: "circle.grid.cross")
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.lfTitle3).multilineTextAlignment(.leading)
                Text(detail).font(.lfCallout).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.secondary)
        }
        .foregroundStyle(Theme.ink)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}

struct ActivityCard: View {
    let activity: Activity

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PrincipleIcon(symbol: activity.symbol).padding(.bottom, 6)
            Text(activity.title).font(.lfTitle3.weight(.bold))
            Text(activity.summary).font(.lfBody).lineSpacing(3)
            Text(activity.board.move)
                .font(.lfCaption)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(Theme.ink)
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .modifier(SoftFill())
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}

/// A page in a list: which activity, when, and the first words on it.
struct PageCard: View {
    let page: WorkbookPage

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            PrincipleIcon(symbol: page.activity.symbol)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(page.activity.title).font(.lfBodyMedium)
                    Spacer(minLength: 12)
                    Text(page.startedAt.formatted(.dateTime.month(.abbreviated).day()))
                        .font(.lfCaption)
                        .foregroundStyle(.secondary)
                }
                if !page.excerpt.isEmpty {
                    Text(page.excerpt)
                        .font(.lfCallout)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SoftFill())
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}

/// A kept page, to reread.
struct WorkbookPageView: View {
    let page: WorkbookPage

    @AppStorage(SettingsKey.nextIntention) private var nextIntention = ""
    @State private var opened: ActivityStart?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(page.startedAt.formatted(date: .complete, time: .omitted)).eyebrow()
                    Text(page.activity.title).font(.lfDisplay)
                }
                PageContents(page: page)
                if !page.smallTry.trimmed.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("One small thing").eyebrow()
                        Text("“\(page.smallTry.trimmed)”").font(.lfTitle3).lineSpacing(3).textSelection(.enabled)
                        if nextIntention == page.smallTry.trimmed {
                            Text("Waiting for your next practice.").font(.lfCallout).foregroundStyle(.secondary)
                        } else {
                            Button("Carry it") { nextIntention = page.smallTry.trimmed }.buttonStyle(.outline)
                        }
                    }
                }
                Button("Edit") { opened = ActivityStart(activity: page.activity, page: page) }
                    .buttonStyle(.outline)
            }
            .column()
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle(page.activity.title)
        .sheet(item: $opened) { ActivityView(start: $0) }
    }
}
