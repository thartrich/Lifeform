import SwiftUI
#if os(macOS)
import ServiceManagement
#endif

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.appearance) private var appearance: Appearance = .system
    @AppStorage(SettingsKey.style) private var style: Style = .minimal
    @AppStorage(SettingsKey.rhythm) private var rhythm: Rhythm = .daily
    @AppStorage(SettingsKey.frequency) private var frequency: Frequency = .never
    @AppStorage(SettingsKey.notifyWeekday) private var notifyWeekday = 2
    @AppStorage(SettingsKey.showsWords) private var showsWords = true
    @AppStorage(SettingsKey.setWeekday) private var setWeekday = 2
    @AppStorage(SettingsKey.lookBackWeekday) private var lookBackWeekday = 1
    @AppStorage(SettingsKey.principlesPerDay) private var principlesPerDay = 3
    @AppStorage(SettingsKey.reminderHour) private var hour = 7
    @AppStorage(SettingsKey.reminderMinute) private var minute = 30
    @AppStorage(SettingsKey.lookBackHour) private var lookBackHour = 21
    @AppStorage(SettingsKey.lookBackMinute) private var lookBackMinute = 0
    #if os(macOS)
    @AppStorage(SettingsKey.nudgeOnUnlock) private var nudgeOnUnlock = true
    @AppStorage(SettingsKey.unlockOpensPractice) private var unlockOpensPractice = true
    @AppStorage(SettingsKey.limitToMorning) private var limitToMorning = false
    @AppStorage(SettingsKey.morningStartHour) private var startHour = 5
    @AppStorage(SettingsKey.morningEndHour) private var endHour = 12
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    #endif

    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var isBlocked = false

    /// Anything here that changes the reminders, in one value to watch.
    private var schedule: [Int] {
        [setWeekday, lookBackWeekday, notifyWeekday, hour, minute, lookBackHour, lookBackMinute]
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") { AppearancePicker(selection: $appearance) }
                rhythmSection
                if Keeping.isFullView { heldNotifications } else { notificationSection }
                #if os(macOS)
                if !Keeping.isFullView, rhythm != .own && frequency.isRegular { macSection }
                #endif
                practiceSection
                monthSection
                intelligenceSection
                nearbySection
                welcomeSection
                #if DEBUG
                fullViewSection
                #endif
            }
            .formStyle(.grouped)
            // Warm keeps its colors behind the groups. Otherwise it's the system's own.
            .scrollContentBackground(style == .warm ? .hidden : .automatic)
            .background { if style == .warm { Paper() } }
            .navigationTitle("Settings")
            #if os(iOS)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            #endif
        }
        #if os(macOS)
        .environment(\.screenHost, .settings)
        #endif
        .tint(Theme.tealLabel)
        .onChange(of: appearance) { _, choice in choice.apply() }
        .onChange(of: rhythm) {
            // Some choices only make sense with a day, week or month to mark.
            if !Frequency.options(for: rhythm).contains(frequency) { frequency = .never }
            Reminders.shared.markHere()
        }
        .onChange(of: frequency) { frequencyChanged() }
        .onChange(of: schedule) { Reminders.shared.markHere() }
        .onChange(of: showsWords) { Task { await Reminders.shared.reschedule() } }
        .task(id: scenePhase) { isBlocked = await Reminders.shared.isBlocked() }
        #if os(macOS)
        .frame(height: 640)
        #endif
    }

    /// One switch for all of it. Off here is off on every screen.
    private var intelligenceSection: some View {
        section(footer: intelligenceFooter) {
            Toggle(isOn: Binding { Assist.shared.isOn && Placer.canEverRun } set: { Assist.shared.isOn = $0 }) {
                HStack(spacing: 10) {
                    SettingsTile(symbol: "sparkles")
                    Text("Apple Intelligence")
                }
            }
            .toggleStyle(.switch)
            .tint(Theme.teal)
            .disabled(!Placer.canEverRun)
            #if os(macOS)
            if Placer.isOff, let url = URL(string: "x-apple.systempreferences:com.apple.Siri-Settings.extension") {
                Button("Open System Settings") { openURL(url) }
            }
            #endif
        }
    }

    private var intelligenceFooter: String {
        if Placer.canEverRun, !Assist.shared.isOn {
            return "Off everywhere in Lifeform. You choose where your words go and write your own reflections. Everything else works the same."
        }
        return Placer.deviceReason
            ?? "Suggests where your words go, picks a question to ask next and reflects on your week. It runs on this device, and you always decide."
    }

    private var rhythmSection: some View {
        section("Rhythm") {
            Picker("How often", selection: $rhythm) {
                ForEach(Rhythm.allCases) { Text($0.title).tag($0) }
            }
            if rhythm == .weekly {
                weekdayPicker("Set an intention on", $setWeekday)
                weekdayPicker("Look back on", $lookBackWeekday)
            }
        }
    }

    private var notificationSection: some View {
        section("Notifications", footer: notificationFooter) {
            Picker("How often", selection: $frequency) {
                ForEach(Frequency.options(for: rhythm)) { Text($0.title(for: rhythm)).tag($0) }
            }
            if frequency == .weekly {
                weekdayPicker("On", $notifyWeekday)
            }
            if frequency == .rhythm {
                if !unlockSetsIntention { timeRow("Set an intention at", hour: $hour, minute: $minute) }
                timeRow("Look back at", hour: $lookBackHour, minute: $lookBackMinute)
            } else if frequency != .never {
                timeRow("At", hour: $hour, minute: $minute)
            }
            if frequency != .never { switchRow("Show my words", $showsWords) }
            if isBlocked {
                Button {
                    if let url = Reminders.systemSettingsURL { openURL(url) }
                } label: {
                    Text("Notifications are off for Lifeform. Open system settings")
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(Theme.tealLabel)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var notificationFooter: String {
        switch frequency {
        case .never:
            return "Lifeform sends nothing and waits for you."
        case .quiet:
            return "One note with your own reason if you've been away a while, then nothing. Turn off Show my words to keep them off a locked screen."
        default:
            let quiet = rhythm == .own ? "" : " Later, one last note brings back your own reason."
            return "If three in a row bring nothing, they stop.\(quiet) Turn off Show my words to keep them off a locked screen."
        }
    }

    /// The full view sends nothing, and can't change what's really planned.
    private var heldNotifications: some View {
        section("Notifications") {
            Text("The full view sends nothing. Notifications already planned from your own pages still arrive.")
        }
    }

    #if DEBUG
    @State private var hasSomethingOpen = false

    /// Only in builds run from Xcode.
    private var fullViewSection: some View {
        section("Just for you", footer: "Three months of a made-up life on every screen. Your own pages stay closed and unchanged, and anything you write here is thrown away when it's off. It turns off by itself when Lifeform quits or a new day begins. Only copies of Lifeform run from Xcode have this switch.") {
            NavigationLink("What it finds in my words") { OwnWordsCheck() }
            switchRow("Full view", Binding { FullView.shared.isOn } set: { setFullView($0) })
            if hasSomethingOpen {
                Text("Finish what's open in the main window first, then try again.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func setFullView(_ on: Bool) {
        #if os(iOS)
        dismiss()
        #endif
        Task {
            #if os(iOS)
            // Settings is a sheet here, and has to leave first.
            try? await Task.sleep(for: .seconds(0.6))
            #endif
            if on { hasSomethingOpen = await !FullView.shared.turnOn() } else { await FullView.shared.turnOff() }
        }
    }
    #endif

    /// On the Mac, opening at the first unlock takes the place of that note.
    private var unlockSetsIntention: Bool {
        #if os(macOS)
        return nudgeOnUnlock
        #else
        return false
        #endif
    }

    private var practiceSection: some View {
        section("Practice", footer: "Three principles take about four minutes. They rotate, so each one comes up equally.") {
            Stepper("Principles each time: \(principlesPerDay)", value: $principlesPerDay,
                    in: 1...max(1, PrincipleStore.shared.all.count))
            NavigationLink("Edit principles") { PrincipleListView() }
        }
    }

    /// Offered to anyone, and quiet about it.
    private var monthSection: some View {
        let hasMonth = MonthStore.shared.month != nil
        return section("A guided month", footer: hasMonth
                       ? "You can change its pace or leave it from there. Everything you've written stays."
                       : "One small question at a time for a month or so, each picking up from what you say. It uses what you've already done and sets your rhythm and reminders while it lasts.") {
            if hasMonth { welcomeRow("See your month", .month) } else { welcomeRow("Begin a guided month", .monthOpening) }
        }
    }

    /// The one thing that goes online, and what it sends.
    private var nearbySection: some View {
        section("Places nearby", footer: "Lifeform looks only when you ask it to, from a step that's about going somewhere. Apple Maps gets a kind of place, such as “quiet restaurant”, and the area around your town. The words on your pages stay on this device.") {
            LabeledContent("Town near me") {
                Text(ProfileStore.shared.town?.name ?? "Choose it in your profile").foregroundStyle(.secondary)
            }
        }
    }

    private var welcomeSection: some View {
        section("Welcome", footer: "Trying it as a new person starts with nothing filled in and saves nothing. Your principles, season and entries stay as they are.") {
            welcomeRow("How Lifeform works", .intro)
            welcomeRow("See three months with Lifeform", .tour)
            welcomeRow("Go through setup again", .setup)
            welcomeRow("Try it as a new person", .tryAsNew)
        }
    }

    private func open(_ sheet: AppSheet) {
        #if os(iOS)
        // Settings is a sheet here, and has to leave before the next one comes.
        dismiss()
        Task {
            try? await Task.sleep(for: .seconds(0.6))
            Reminders.shared.open(sheet)
        }
        #else
        Reminders.shared.open(sheet)
        #endif
    }

    private func welcomeRow(_ title: String, _ sheet: AppSheet) -> some View {
        Button { open(sheet) } label: {
            HStack {
                Text(title)
                Spacer()
                Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.tertiary)
            }
            .foregroundStyle(Theme.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    #if os(macOS)
    private var macSection: some View {
        section("This Mac", footer: "Happens the first time you get onto your Mac, only if you haven't set an intention yet. Keep Lifeform open at login so it can notice.") {
            switchRow("When I first unlock my Mac", $nudgeOnUnlock)
                .onChange(of: nudgeOnUnlock) { Task { await Reminders.shared.reschedule() } }
            if nudgeOnUnlock {
                Picker("Then", selection: $unlockOpensPractice) {
                    Text("Open the practice").tag(true)
                    Text("Send a notification").tag(false)
                }
                switchRow("Only in the morning", $limitToMorning)
                if limitToMorning {
                    hourPicker("Morning starts", $startHour, 3..<12)
                    hourPicker("Morning ends", $endHour, 9..<18)
                }
            }
            switchRow("Open at login", $launchAtLogin)
                .onChange(of: launchAtLogin) { _, on in setLaunchAtLogin(on) }
        }
        .onAppear { launchAtLogin = SMAppService.mainApp.status == .enabled }
    }

    private func hourPicker(_ title: String, _ selection: Binding<Int>, _ hours: Range<Int>) -> some View {
        Picker(title, selection: selection) {
            ForEach(hours, id: \.self) { Text(hourLabel($0)).tag($0) }
        }
    }

    private func hourLabel(_ h: Int) -> String {
        let date = Calendar.current.date(bySettingHour: h, minute: 0, second: 0, of: Date()) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    private func setLaunchAtLogin(_ on: Bool) {
        guard on != (SMAppService.mainApp.status == .enabled) else { return }
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
    #endif

    // MARK: Pieces

    /// A group like the ones in Apple's own Settings.
    private func section<Content: View>(_ title: String = "", footer: String = "",
                                        @ViewBuilder content: () -> Content) -> some View {
        Section {
            content()
        } header: {
            if !title.isEmpty { Text(title) }
        } footer: {
            if !footer.isEmpty {
                Text(footer)
                    #if os(macOS)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    #endif
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Apple's own switch, in the app's teal.
    private func switchRow(_ title: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn).toggleStyle(.switch).tint(Theme.teal)
    }

    private func weekdayPicker(_ title: String, _ selection: Binding<Int>) -> some View {
        Picker(title, selection: selection) {
            ForEach(1...7, id: \.self) { Text(Calendar.current.weekdaySymbols[$0 - 1]).tag($0) }
        }
    }

    private func timeRow(_ title: String, hour: Binding<Int>, minute: Binding<Int>) -> some View {
        let time = Binding<Date> {
            Calendar.current.date(bySettingHour: hour.wrappedValue, minute: minute.wrappedValue, second: 0, of: Date()) ?? Date()
        } set: { newValue in
            let c = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            hour.wrappedValue = c.hour ?? 0
            minute.wrappedValue = c.minute ?? 0
        }
        return DatePicker(title, selection: time, displayedComponents: .hourAndMinute)
    }

    private func frequencyChanged() {
        Task {
            await Reminders.shared.frequencyChanged()
            isBlocked = await Reminders.shared.isBlocked()
            #if os(macOS)
            launchAtLogin = SMAppService.mainApp.status == .enabled
            #endif
        }
    }
}

/// A small symbol in a filled square, as beside a row in Apple's Settings.
private struct SettingsTile: View {
    let symbol: String

    #if os(macOS)
    private let side: CGFloat = 22
    #else
    private let side: CGFloat = 30
    #endif

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: side * 0.55, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: side, height: side)
            .background(Theme.teal, in: RoundedRectangle(cornerRadius: side * 0.26))
            .accessibilityHidden(true)
    }
}

/// Three small pages: white, black, and half of each. Under them, the style.
struct AppearancePicker: View {
    @Binding var selection: Appearance
    @AppStorage(SettingsKey.style) private var style: Style = .minimal

    var body: some View {
        Group {
            pages.padding(.vertical, 6)
            HStack {
                Text("Style")
                Spacer(minLength: 12)
                Picker("Style", selection: dissolvingStyle) {
                    ForEach(Style.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .buttonBorderShape(.capsule)
                // The darker teal, so the white label reads in dark mode too.
                .tint(Theme.teal)
                .labelsHidden()
                .fixedSize()
            }
        }
    }

    /// Wide like a Mac's screen, or tall like an iPhone's.
    #if os(macOS)
    private static let size = CGSize(width: 72, height: 50), corner: CGFloat = 9
    #else
    private static let size = CGSize(width: 64, height: 86), corner: CGFloat = 13
    #endif

    private var dissolvingStyle: Binding<Style> {
        Binding { style } set: { new in
            guard new != style else { return }
            Dissolve.to { style = new }
        }
    }

    private func choose(_ option: Appearance) {
        guard option != selection else { return }
        Dissolve.to {
            selection = option
            option.apply()
        }
    }

    private var pages: some View {
        HStack {
            ForEach(Appearance.allCases) { option in
                let isOn = selection == option
                Button { choose(option) } label: {
                    VStack(spacing: 10) {
                        page(option)
                            .padding(4)
                            .overlay(RoundedRectangle(cornerRadius: Self.corner + 4)
                                .strokeBorder(isOn ? Theme.tealLabel : .clear, lineWidth: 2))
                        Text(option.title)
                            .font(.lfCallout.weight(isOn ? .semibold : .regular))
                            .foregroundStyle(Theme.ink)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    @ViewBuilder
    private func paper(dark: Bool) -> some View {
        if style == .warm {
            Style.warmFade(dark: dark)
        } else {
            dark ? Color.black : Color.white
        }
    }

    private func page(_ option: Appearance) -> some View {
        HStack(spacing: 0) {
            paper(dark: option == .dark)
            paper(dark: option != .light)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .overlay(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 7) {
                Capsule().frame(width: 26, height: 8)
                Capsule().frame(width: 42, height: 5)
                Capsule().frame(width: 42, height: 5)
            }
            .foregroundStyle(.gray)
            .padding(Self.corner - 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: Self.corner))
        .overlay(RoundedRectangle(cornerRadius: Self.corner).strokeBorder(Color.gray.opacity(0.4), lineWidth: 1))
    }
}
