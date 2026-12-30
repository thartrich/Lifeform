import PhotosUI
import SwiftData
import SwiftUI

/// The person's photo in a circle, their initials, or a plain figure.
struct Avatar: View {
    let name: String
    let photo: CGImage?
    var size: CGFloat = 28

    private var initials: String {
        let words = name.split(separator: " ")
        let letters = [words.first, words.count > 1 ? words.last : nil].compactMap { $0?.first }
        return String(letters).uppercased()
    }

    var body: some View {
        Group {
            if let photo {
                Image(decorative: photo, scale: 1).resizable().scaledToFill()
            } else if initials.isEmpty {
                Image(systemName: "person.fill").font(.system(size: size * 0.44, weight: .medium))
            } else {
                Text(initials).font(.system(size: size * 0.38, weight: .semibold))
            }
        }
        .foregroundStyle(Theme.tealLabel)
        .frame(width: size, height: size)
        .background(Theme.tealLabel.opacity(0.12))
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// Opens on the profile, or straight on the fields when there isn't one yet.
struct ProfileSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var startsEmpty = ProfileStore.shared.isEmpty

    var body: some View {
        NavigationStack {
            Group {
                if startsEmpty { ProfileEditView() } else { ProfileView() }
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(startsEmpty ? "Cancel" : "Done") { dismiss() }
                }
            }
            #endif
        }
        .environment(\.screenHost, .sheet)
        .tint(Theme.tealLabel)
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 600)
        #endif
    }
}

/// Who the person is, with what they've already told Lifeform gathered below.
/// Anything unwritten stays away.
struct ProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.values) private var values = ""
    @Query(sort: \Season.startedAt, order: .reverse) private var seasons: [Season]
    @State private var confirmRemove = false

    private let profile = ProfileStore.shared
    private var season: Season? { seasons.first { $0.endedAt == nil } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(spacing: 14) {
                    Avatar(name: profile.name, photo: profile.photo, size: 104)
                    if !profile.name.isEmpty {
                        Text(profile.name).font(.lfDisplay).multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)

                words("Who I am", profile.about)
                words("What a full life looks like to me", profile.fullLife)
                words("What I value", values)
                principles
                section("Areas of my life") {
                    WrapLayout {
                        ForEach(AreaStore.shared.all, id: \.self) { CapsuleTag(text: $0) }
                    }
                }
                if let season {
                    section("This season") {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(season.title).font(.lfBodyMedium)
                            if !season.commitment.isEmpty {
                                Text(season.commitment).font(.lfBody).lineSpacing(3)
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Kept with the app on this device. No account.")
                        .font(.lfCaption)
                        .foregroundStyle(.secondary)
                    Button("Remove profile") { confirmRemove = true }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.tealLabel)
                }
            }
            .column()
        }
        .modifier(ScreenBars("Profile", leave: "Done") {
            NavigationLink("Edit") { ProfileEditView() }
        })
        .confirmationDialog("Remove your profile?", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                profile.remove()
                dismiss()
            }
        } message: {
            Text("Your name, photo and the words about you will be gone. Your values, principles, areas and seasons stay.")
        }
    }

    @ViewBuilder
    private var principles: some View {
        let store = PrincipleStore.shared
        if !store.all.isEmpty {
            let icons = store.icons
            section("What I live by") {
                ForEach(store.all) { principle in
                    HStack(spacing: 12) {
                        PrincipleIcon(symbol: icons[principle.id] ?? SymbolMatcher.fallback, size: 28)
                        Text(principle.title).font(.lfBody)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func words(_ title: String, _ text: String) -> some View {
        if !text.trimmed.isEmpty {
            section(title) { Text(text).font(.lfBody).lineSpacing(4).textSelection(.enabled) }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).eyebrow()
            content()
        }
    }
}

struct ProfileEditView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.values) private var savedValues = ""
    @State private var draft = ProfileDraft(.shared)
    @State private var values = UserDefaults.standard.string(forKey: SettingsKey.values) ?? ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                PhotoField(name: draft.name, photo: $draft.photo)
                LineField(label: "Name", prompt: "What you like to be called", text: $draft.name)
                LineField(label: "Who I am", prompt: "A sentence or two", text: $draft.about)
                LineField(label: "What a full life looks like to me", prompt: "In your own words", text: $draft.fullLife)
                LineField(label: "What I value", prompt: "A sentence or two", text: $values)
                Text("All of it is optional, and it's kept with the app on this device.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
            }
            .column()
        }
        .modifier(ScreenBars(ProfileStore.shared.isEmpty ? "Your profile" : "Edit profile") {
            SaveButton(canSave: true) {
                ProfileStore.shared.save(draft)
                savedValues = values.trimmed
                dismiss()
            }
        })
    }
}

/// The photo, with Apple's own picker. Lifeform only receives the one picture
/// that's chosen and never sees the rest of the library.
struct PhotoField: View {
    let name: String
    @Binding var photo: CGImage?

    @State private var picked: PhotosPickerItem?
    @State private var isLoading = false
    @State private var failed = false

    var body: some View {
        HStack(spacing: 18) {
            Avatar(name: name, photo: photo, size: 88)
                .overlay { if isLoading { ProgressView() } }
            VStack(alignment: .leading, spacing: 10) {
                PhotosPicker(photo == nil ? "Choose a photo" : "Change photo", selection: $picked, matching: .images)
                    .buttonStyle(OutlineButtonStyle(isSmall: true))
                if photo != nil {
                    Button("Remove photo") {
                        photo = nil
                        picked = nil
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.tealLabel)
                }
                if failed {
                    Text("That photo couldn't be opened. Try another.")
                        .font(.lfCaption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task { await load(item) }
        }
    }

    @MainActor
    private func load(_ item: PhotosPickerItem) async {
        isLoading = true
        failed = false
        let data = try? await item.loadTransferable(type: Data.self)
        // Another was chosen, or it was removed, while this one loaded.
        guard item == picked else {
            if picked == nil { isLoading = false }
            return
        }
        isLoading = false
        if let image = data.flatMap(ProfilePhoto.shrink) { photo = image } else { failed = true }
    }
}
