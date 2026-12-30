import SwiftUI
#if os(macOS)
import ServiceManagement
#endif

struct SettingsView: View {
    @AppStorage(SettingsKey.appearance) private var appearance: Appearance = .system
    @AppStorage(SettingsKey.rhythm) private var rhythm: Rhythm = .daily
    @AppStorage(SettingsKey.reachOut) private var reachOut = false
    @AppStorage(SettingsKey.setWeekday) private var setWeekday = 2
    @AppStorage(SettingsKey.lookBackWeekday) private var lookBackWeekday = 1
    @AppStorage(SettingsKey.principlesPerDay) private var principlesPerDay = 3
    @AppStorage(SettingsKey.scheduledReminderOn) private var scheduledOn = true
    @AppStorage(SettingsKey.reminderHour) private var hour = 7
    @AppStorage(SettingsKey.reminderMinute) private var minute = 30
    @AppStorage(SettingsKey.lookBackReminderOn) private var lookBackOn = true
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

    /// Anything here that changes the reminders, in one value to watch.
    private var schedule: [Int] {
        [setWeekday, lookBackWeekday, hour, minute, lookBackHour, lookBackMinute, scheduledOn ? 1 : 0, lookBackOn ? 1 : 0]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    section("Appearance") {
                        AppearancePicker(selection: $appearance)
                    }
                    rhythmSection
                    if rhythm != .own { reachSection }
                    #if os(macOS)
                    if rhythm != .own && reachOut { macSection }
                    #endif
                    practiceSection
                    welcomeSection
                }
                .column()
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .background(Paper())
            .navigationTitle("Settings")
        }
        #if os(macOS)
        .environment(\.inSettingsWindow, true)
        #endif
        .tint(Theme.tealLabel)
        .onChange(of: appearance) { _, choice in choice.apply() }
        .onChange(of: rhythm) { reachChanged() }
        .onChange(of: reachOut) { reachChanged() }
        .onChange(of: schedule) { Task { await Reminders.shared.reschedule() } }
        #if os(macOS)
        .frame(height: 640)
        #endif
    }

    private var rhythmSection: some View {
        section("Rhythm") {
            CardGroup {
                row("How often") {
                    Picker("How often", selection: $rhythm) {
                        ForEach(Rhythm.allCases) { Text($0.title).tag($0) }
                    }
                }
                if rhythm == .weekly {
                    row("Set an intention on") { weekdayPicker("Set an intention on", $setWeekday) }
                    row("Look back on") { weekdayPicker("Look back on", $lookBackWeekday) }
                }
            }
        }
    }

    private var reachSection: some View {
        section("Reaching out", footer: reachOut
                ? "Look back reminders quote the intention you set. If you're away for a while, reminders stop by themselves."
                : "Lifeform sends nothing and waits for you.") {
            CardGroup {
                switchRow("Reach out to me", $reachOut)
                if reachOut {
                    switchRow(rhythm == .daily ? "Morning" : "Set an intention", $scheduledOn)
                    if scheduledOn { timeRow("At", hour: $hour, minute: $minute) }
                    switchRow(rhythm == .daily ? "Evening" : "Look back", $lookBackOn)
                    if lookBackOn { timeRow("At", hour: $lookBackHour, minute: $lookBackMinute) }
                }
            }
        }
    }

    private var practiceSection: some View {
        section("Practice", footer: "Three principles take about four minutes. They rotate, so each one comes up equally.") {
            CardGroup {
                Stepper("Principles each time: \(principlesPerDay)", value: $principlesPerDay,
                        in: 1...max(1, PrincipleStore.shared.all.count))
                NavigationLink {
                    PrincipleListView()
                } label: {
                    HStack {
                        Text("Edit principles")
                        Spacer()
                        Image(systemName: "chevron.right").font(.lfCaption).foregroundStyle(.tertiary)
                    }
                    .foregroundStyle(Theme.ink)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var welcomeSection: some View {
        section("Welcome", footer: "Trying it as a new person starts with nothing filled in and saves nothing. Your principles, season and entries stay as they are.") {
            CardGroup {
                welcomeRow("How Lifeform works", .intro)
                welcomeRow("Go through setup again", .setup)
                welcomeRow("Try it as a new person", .tryAsNew)
            }
        }
    }

    private func welcomeRow(_ title: String, _ sheet: AppSheet) -> some View {
        Button { Reminders.shared.open(sheet) } label: {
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
            CardGroup {
                switchRow("When I first unlock my Mac", $nudgeOnUnlock)
                if nudgeOnUnlock {
                    row("Then") {
                        Picker("Then", selection: $unlockOpensPractice) {
                            Text("Open the practice").tag(true)
                            Text("Send a notification").tag(false)
                        }
                    }
                    switchRow("Only in the morning", $limitToMorning)
                    if limitToMorning {
                        row("Morning starts") { hourPicker("Morning starts", $startHour, 3..<12) }
                        row("Morning ends") { hourPicker("Morning ends", $endHour, 9..<18) }
                    }
                }
                switchRow("Open at login", $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in setLaunchAtLogin(on) }
            }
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

    private func section<Content: View>(_ title: String, footer: String? = nil,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).eyebrow()
            content()
            if let footer {
                Text(footer)
                    .font(.lfCaption)
                    .foregroundStyle(.secondary)
                    .lineSpacing(2)
            }
        }
    }

    private func row<Control: View>(_ title: String, @ViewBuilder control: () -> Control) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            control()
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
        }
    }

    /// Apple's own switch at the end of the row, in the app's teal.
    private func switchRow(_ title: String, _ isOn: Binding<Bool>) -> some View {
        row(title) {
            Toggle(title, isOn: isOn)
                .toggleStyle(.switch)
                .tint(Theme.teal)
        }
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
        return row(title) {
            DatePicker(title, selection: time, displayedComponents: .hourAndMinute)
        }
    }

    private func reachChanged() {
        Task {
            await Reminders.shared.reachOutChanged()
            #if os(macOS)
            launchAtLogin = SMAppService.mainApp.status == .enabled
            #endif
        }
    }
}

private struct InSettingsWindowKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True for screens opened inside the Mac's Settings window.
    var inSettingsWindow: Bool {
        get { self[InSettingsWindowKey.self] }
        set { self[InSettingsWindowKey.self] = newValue }
    }
}

/// The Mac centers every toolbar button in a Settings window, the back button
/// included. There, this puts Back on the left, in line with the content, and
/// anything else on the right. Everywhere else it changes nothing.
struct SettingsWindowBar<Trailing: View>: ViewModifier {
    @ViewBuilder let trailing: Trailing

    @Environment(\.inSettingsWindow) private var inSettingsWindow
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        if inSettingsWindow {
            content
                .navigationBarBackButtonHidden(true)
                .safeAreaBar(edge: .top) {
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.left")
                                .font(.lfBodyMedium)
                                .foregroundStyle(Theme.ink)
                                .frame(width: 18, height: 18)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .keyboardShortcut("[")
                        .accessibilityLabel("Back")
                        Spacer()
                        trailing
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 8)
                }
        } else {
            content
        }
    }
}

/// Three small pages: white, black, and half of each. Under them, the style.
struct AppearancePicker: View {
    @Binding var selection: Appearance
    @AppStorage(SettingsKey.style) private var style: Style = .minimal

    var body: some View {
        VStack(spacing: 18) {
            pages
            Rectangle().fill(Theme.line).frame(height: 1)
            HStack {
                Text("Style")
                Spacer(minLength: 12)
                Picker("Style", selection: $style) {
                    ForEach(Style.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
        }
        .card()
    }

    private var pages: some View {
        HStack {
            ForEach(Appearance.allCases) { option in
                let isOn = selection == option
                Button { selection = option } label: {
                    VStack(spacing: 10) {
                        page(option)
                            .padding(4)
                            .overlay(RoundedRectangle(cornerRadius: 17)
                                .strokeBorder(isOn ? Theme.tealLabel : .clear, lineWidth: 2))
                        Text(option.title)
                            .font(.lfCallout.weight(isOn ? .medium : .regular))
                            .foregroundStyle(isOn ? Color.white : Theme.tealLabel)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(isOn ? Theme.teal : .clear, in: Capsule())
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
        .frame(width: 64, height: 86)
        .overlay(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 7) {
                Capsule().frame(width: 26, height: 8)
                Capsule().frame(width: 42, height: 5)
                Capsule().frame(width: 42, height: 5)
            }
            .foregroundStyle(.gray)
            .padding(11)
        }
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Color.gray.opacity(0.4), lineWidth: 1))
    }
}
