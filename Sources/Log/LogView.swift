import SwiftData
import SwiftUI

/// Every entry, newest first.
struct LogView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]

    var body: some View {
        NavigationStack {
            Group {
                if entries.isEmpty {
                    ContentUnavailableView("Nothing here yet",
                                           systemImage: "sunrise",
                                           description: Text("Your first practice will appear here."))
                } else {
                    List {
                        ForEach(entries) { entry in
                            NavigationLink(value: entry) {
                                EntryRow(entry: entry)
                            }
                            .listRowBackground(Color.clear)
                        }
                        .onDelete { offsets in
                            for index in offsets { context.delete(entries[index]) }
                            try? context.save()
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .scrollEdgeEffectStyle(.soft, for: .top)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Paper())
            .navigationTitle("Log")
            .navigationDestination(for: Entry.self) { EntryDetailView(entry: $0) }
        }
    }
}

struct EntryRow: View {
    let entry: Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                .eyebrow()
            Text(entry.intention.isEmpty ? (entry.answers.first?.text ?? "—") : entry.intention)
                .font(.lfBodyMedium)
                .lineLimit(2)
            HStack(spacing: 6) {
                ForEach(entry.answers, id: \.principleID) { answer in
                    CapsuleTag(text: answer.principleTitle)
                }
            }
            .lineLimit(1)
        }
        .padding(.vertical, 4)
    }
}

struct EntryDetailView: View {
    let entry: Entry
    @State private var lookingBack = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text(entry.date.formatted(date: .complete, time: .shortened))
                    .eyebrow()

                ForEach(entry.answers, id: \.principleID) { answer in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(answer.principleTitle)
                            .eyebrow()
                        Text(answer.question)
                            .font(.lfBodyMedium)
                        Text(answer.text.isEmpty ? "A quiet moment." : answer.text)
                            .font(.lfBody)
                            .lineSpacing(4)
                            .foregroundStyle(answer.text.isEmpty ? .secondary : .primary)
                            .textSelection(.enabled)
                    }
                }

                if !entry.intention.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Intention")
                            .eyebrow()
                        Text("“\(entry.intention)”")
                            .font(.lfTitle3)
                            .lineSpacing(3)
                            .textSelection(.enabled)
                    }
                }

                lookBack

                Text("\(max(1, entry.durationSeconds / 60)) min of practice")
                    .font(.lfCaption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Paper())
        .navigationTitle(entry.date.formatted(.dateTime.month(.abbreviated).day()))
        .sheet(isPresented: $lookingBack) { CloseView(entry: entry, isPast: true) }
    }

    @ViewBuilder
    private var lookBack: some View {
        if entry.isClosed {
            VStack(alignment: .leading, spacing: 18) {
                Text("Looking back").eyebrow()
                if let carried = entry.carried { said("Did you carry it?", carried.title) }
                if !entry.areas.isEmpty { said("What did it touch?", entry.areas.joined(separator: ", ")) }
                if !entry.gave.isEmpty { said("What gave you energy?", entry.gave) }
                if !entry.drained.isEmpty { said("What drained it?", entry.drained) }
                Button("Edit") { lookingBack = true }.buttonStyle(.outline)
            }
        } else {
            Button("Look back") { lookingBack = true }.buttonStyle(.outline)
        }
    }

    private func said(_ question: String, _ answer: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(question).font(.lfBodyMedium)
            Text(answer).font(.lfBody).lineSpacing(4).textSelection(.enabled)
        }
    }
}
