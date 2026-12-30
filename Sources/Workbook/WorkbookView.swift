import SwiftData
import SwiftUI

/// The workbook: activities to open whenever one fits, pages to pick up again
/// and pages to reread. Nothing is assigned and nothing is counted.
struct WorkbookView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkbookPage.updatedAt, order: .reverse) private var pages: [WorkbookPage]

    @State private var opened: ActivityStart?
    @State private var letGo: WorkbookPage?

    private var begun: [WorkbookPage] { pages.filter { $0.keptAt == nil } }
    private var kept: [WorkbookPage] { pages.filter { $0.keptAt != nil } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Here and there.").font(.lfDisplay)
                        Text("Open one when it fits. Stop when you like, and pick it up another day.")
                            .font(.lfCallout)
                            .foregroundStyle(.secondary)
                            .lineSpacing(3)
                    }
                    if !begun.isEmpty {
                        section("Pick up again") {
                            ForEach(begun) { page in
                                Button { opened = ActivityStart(activity: page.activity, page: page) } label: { PageCard(page: page) }
                                    .buttonStyle(.plain)
                                    .contextMenu { deleteButton(page) }
                            }
                        }
                    }
                    section("Activities") {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12, alignment: .top)],
                                  alignment: .leading, spacing: 12) {
                            ForEach(Activity.allCases) { activity in
                                Button { opened = ActivityStart(activity: activity) } label: { ActivityCard(activity: activity) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                    if !kept.isEmpty {
                        section("Your pages") {
                            ForEach(kept) { page in
                                NavigationLink(value: page) { PageCard(page: page) }
                                    .buttonStyle(.plain)
                                    .contextMenu { deleteButton(page) }
                            }
                        }
                    }
                }
                .column()
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .background(Paper())
            .navigationTitle("Workbook")
            .navigationDestination(for: WorkbookPage.self) { WorkbookPageView(page: $0) }
        }
        .sheet(item: $opened) { ActivityView(start: $0) }
        .confirmationDialog("Delete this page?", isPresented: isLettingGo, titleVisibility: .visible, presenting: letGo) { page in
            Button("Delete", role: .destructive) {
                context.delete(page)
                try? context.save()
            }
        } message: { _ in
            Text("What you wrote on it will be gone.")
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

struct ActivityCard: View {
    let activity: Activity

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PrincipleIcon(symbol: activity.symbol).padding(.bottom, 6)
            Text(activity.title).font(.lfTitle3.weight(.bold))
            Text(activity.summary).font(.lfBody).lineSpacing(3)
            Text(activity.moment)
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
                ForEach(page.answers.filter { !$0.text.trimmed.isEmpty }) { answer in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(answer.label).eyebrow()
                        Text(answer.question).font(.lfBodyMedium)
                        Text(answer.text).font(.lfBody).lineSpacing(4).textSelection(.enabled)
                    }
                }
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
