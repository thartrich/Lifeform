import SwiftUI

/// The parts of a life, to add to, put in order or set aside. Setting one
/// aside keeps everything in it.
struct PartsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var store = AreaStore.shared
    @State private var adding = false
    @State private var newName = ""

    var body: some View {
        #if os(macOS)
        screen
            .environment(\.screenHost, .sheet)
            .tint(Theme.tealLabel)
            .frame(minWidth: 460, minHeight: 540)
        #else
        NavigationStack {
            screen
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                }
                // Shows the handles, so it's plain that they move.
                .environment(\.editMode, .constant(.active))
        }
        .tint(Theme.tealLabel)
        #endif
    }

    private var screen: some View {
        List {
            Section {
                ForEach(store.all, id: \.self) { area in
                    row(area) {
                        Button("Set aside") { withAnimation { store.setAside(area) } }.disabled(store.all.count == 1)
                    }
                    .contextMenu {
                        Button("Move up") { withAnimation { store.move(area, by: -1) } }.disabled(area == store.all.first)
                        Button("Move down") { withAnimation { store.move(area, by: 1) } }.disabled(area == store.all.last)
                    }
                }
                .onMove { store.move(from: $0, to: $1) }
                Button("Add a part", systemImage: "plus") {
                    newName = ""
                    adding = true
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.tealLabel)
            } footer: {
                Text("Drag to change the order. It's the order they show everywhere.")
            }
            if !store.aside.isEmpty {
                Section {
                    ForEach(store.aside, id: \.self) { area in
                        row(area, isHollow: true) { Button("Bring back") { withAnimation { store.bringBack(area) } } }
                    }
                } header: {
                    Text("Set aside")
                } footer: {
                    Text("Everything in them is kept.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .modifier(ScreenBars("Parts of life", leave: "Done"))
        .alert("Add a part", isPresented: $adding) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Add") { _ = store.add(newName) }
        } message: {
            Text("A part of your life, such as Home or Learning.")
        }
    }

    private func row<Action: View>(_ area: String, isHollow: Bool = false, @ViewBuilder action: () -> Action) -> some View {
        HStack(spacing: 12) {
            AreaName(area: area, isHollow: isHollow)
            Spacer(minLength: 12)
            action()
                .buttonStyle(.borderless)
                .font(.lfCallout)
                .foregroundStyle(Theme.tealLabel)
        }
        .padding(.vertical, 4)
    }
}

/// The ones set aside, still there to open.
struct AsideParts: View {
    @State private var store = AreaStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Set aside").eyebrow()
            VStack(spacing: 0) {
                ForEach(store.aside, id: \.self) { area in
                    NavigationLink(value: LifeStop.area(area)) {
                        HStack {
                            AreaName(area: area, isHollow: true)
                            Spacer(minLength: 12)
                            Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.secondary).accessibilityHidden(true)
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
            }
        }
    }
}

extension Note {
    /// No part of life holds it, not even one that's set aside.
    var hasNoPart: Bool { !areas.contains(where: AreaStore.shared.every.contains) }
}

extension WorkbookPage {
    /// Made with an activity that's for any part, or for the whole life.
    var hasNoPart: Bool { activity.area.map { !AreaStore.shared.every.contains($0) } ?? true }
}
