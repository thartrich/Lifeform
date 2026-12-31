import Combine
import SwiftData
import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

@main
struct LifeformApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(MacAppDelegate.self) private var appDelegate
    #else
    @UIApplicationDelegateAdaptor(PhoneAppDelegate.self) private var appDelegate
    #endif

    let container: ModelContainer = {
        do {
            // Stored on this device. To sync iPhone and Mac later, add the iCloud
            // capability and switch this to `cloudKitDatabase: .automatic`.
            let config = ModelConfiguration(cloudKitDatabase: .none)
            return try ModelContainer(for: Entry.self, PeriodReflection.self, Season.self, WorkbookPage.self, Note.self, JointSide.self,
                                      configurations: config)
        } catch {
            fatalError("Couldn't open the log: \(error)")
        }
    }()

    init() {
        // Before any screen reads a setting, so first-run defaults are right.
        Reminders.registerDefaults()
        Keeping.ownContainer = container
        LifePlaces.shared.begin(with: container.mainContext)
        SeasonPage.connect(container.mainContext)
        Together.shared.connect(container.mainContext)
    }

    var body: some Scene {
        #if os(macOS)
        Window("Lifeform", id: "main") {
            LifeGate { SittingGate { RootView() } }
        }
        .defaultSize(width: 1040, height: 790)
        .windowResizability(.contentMinSize)

        // The menu bar icon keeps the app reachable after the window is closed,
        // and lets the unlock nudge reopen the window.
        MenuBarExtra {
            MenuBarContent()
        } label: {
            MenuBarLabel()
        }

        Settings {
            LifeGate(blankHeight: 640) { SittingGate(showsTurn: false) { SettingsView() } }
                .frame(width: 460)
        }
        #else
        WindowGroup {
            LifeGate { SittingGate { RootView() } }
        }
        #endif
    }
}

#if os(macOS)
/// The smallest the main window can be dragged, sidebar included. Matches
/// Apple's Music app, which stops at 980 by 600.
enum MacWindow {
    static let minWidth: CGFloat = 980
    static let minHeight: CGFloat = 600
    /// The title bar's share of the height, which SwiftUI doesn't count.
    static let titleBar: CGFloat = 52
}

#endif

struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Bindable private var state = AppState.shared
    @AppStorage(SettingsKey.appearance) private var appearance: Appearance = .system
    @AppStorage(SettingsKey.onboarded) private var onboarded = false
    @AppStorage(SettingsKey.introSeen) private var introSeen = false

    var body: some View {
        layout
        .tint(Theme.tealLabel)
        #if os(macOS)
        .background(NativeWindowAnimation())
        #endif
        #if os(iOS)
        .fullScreenCover(item: $state.sheet) { screen(for: $0) }
        #else
        .sheet(item: $state.sheet) { screen(for: $0) }
        #endif
        .onAppear {
            appearance.apply()
            if (!onboarded || !introSeen) && state.sheet == nil { state.sheet = .welcome }
        }
        .onChange(of: appearance) { _, choice in choice.apply() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { appearance.apply() }
            // On the way out too, so the notes carry the latest words.
            Task {
                #if DEBUG
                if phase == .active { await FullView.shared.endIfNewDay() }
                #endif
                await Reminders.shared.reschedule()
            }
        }
    }

    #if os(macOS)
    @State private var showsProfile = false

    /// The Mac moves between sections in a sidebar.
    private var layout: some View {
        NavigationSplitView {
            List(selection: selectedRow) {
                ForEach(AppSection.allCases.filter { $0 != .life }) { section in
                    Label(section.title, systemImage: section.symbol)
                        .tag(SidebarRow.section(section))
                }
                Section {
                    Label(AppSection.life.title, systemImage: AppSection.life.symbol)
                        .tag(SidebarRow.section(.life))
                    ForEach(AreaStore.shared.all, id: \.self) { area in
                        Label {
                            Text(AreaStore.shared.name(of: area))
                        } icon: {
                            AreaDot(area: area)
                        }
                        .tag(SidebarRow.area(area))
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 208, max: 280)
            .safeAreaInset(edge: .bottom) {
                profileRow
            }
        } detail: {
            Group {
                switch state.section {
                case .today: TodayView()
                case .season: SeasonView()
                case .workbook: WorkbookView()
                case .log: LogView()
                case .insights: InsightsView()
                case .life: LifeSection()
                }
            }
            .frame(minWidth: 480)
            .fullViewSign()
        }
        .frame(minWidth: MacWindow.minWidth, minHeight: MacWindow.minHeight - MacWindow.titleBar)
    }

    private enum SidebarRow: Hashable {
        case section(AppSection)
        case area(String)
    }

    private var selectedRow: Binding<SidebarRow?> {
        Binding {
            if state.section == .life, let area = state.lifeArea { return .area(area) }
            return .section(state.section)
        } set: { row in
            switch row {
            case .area(let area): state.openLife(area)
            case .section(.life): state.openLife(nil)
            case .section(let section): state.section = section
            case nil: break
            }
        }
    }

    /// The person at the foot of the sidebar, with Settings beside them.
    private var profileRow: some View {
        let profile = ProfileStore.shared
        return HStack(spacing: 8) {
            Button { showsProfile = true } label: {
                HStack(spacing: 10) {
                    Avatar(name: profile.name, photo: profile.photo?.image)
                    Text(profile.isEmpty ? "Create profile" : (profile.name.isEmpty ? "Profile" : profile.name))
                        .lineLimit(1)
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            SettingsLink { Label("Settings", systemImage: "gearshape") }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Settings")
        }
        .padding(16)
        .sheet(isPresented: $showsProfile) { ProfileSheetView() }
    }
    #else
    /// iPhone and iPad keep the tab bar. Five tabs is all an iPhone shows, so
    /// Log and Insights share one, and Settings opens from Today.
    private var layout: some View {
        TabView(selection: selectedTab) {
            Tab("Today", systemImage: "sunrise", value: AppSection.today) { TodayView() }
            Tab("Season", systemImage: "leaf", value: AppSection.season) { SeasonView() }
            Tab("Life", systemImage: AppSection.life.symbol, value: AppSection.life) { LifeSection() }
            Tab("Workbook", systemImage: "book.pages", value: AppSection.workbook) { WorkbookView() }
            Tab("Log", systemImage: "book.closed", value: AppSection.log) {
                if state.lookBack == .insights { InsightsView() } else { LogView() }
            }
        }
        .fullViewSign()
    }

    /// The shared tab comes back to whichever half was showing.
    private var selectedTab: Binding<AppSection> {
        Binding { state.section == .insights ? .log : state.section }
            set: { state.section = $0 == .log ? state.lookBack : $0 }
    }
    #endif

    @ViewBuilder
    private func screen(for sheet: AppSheet) -> some View {
        switch sheet {
        case .welcome: WelcomeView()
        case .intro: WelcomeView(mode: .intro)
        case .setup: WelcomeView(mode: .setup)
        case .tryAsNew: WelcomeView(mode: .tryAsNew)
        case .tour: TourView()
        case .monthOpening: MonthOpeningView()
        case .month: MonthView()
        case .monthEnd: MonthEndView()
        case .practice: PracticeView()
        case .close: CurrentCloseView()
        }
    }
}

// MARK: - iPhone

#if os(iOS)
final class PhoneAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        Reminders.shared.configure()
        Task { await Reminders.shared.reschedule() }
        return true
    }
}
#endif

// MARK: - Mac

#if os(macOS)
final class MacAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        Reminders.shared.configure()

        // "Opening the computer to start work": unlocking the screen, waking from
        // sleep, switching back into this user session, or logging in.
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(startOfDay), name: NSWorkspace.didWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(startOfDay), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(startOfDay),
                                                            name: Notification.Name("com.apple.screenIsUnlocked"),
                                                            object: nil)

        Task { @MainActor in
            await Reminders.shared.reschedule()
            await Reminders.shared.startOfDayDetected()
        }
    }

    @objc private func startOfDay() {
        Task { @MainActor in
            // Give the desktop a moment to appear before nudging.
            try? await Task.sleep(for: .seconds(3))
            await Reminders.shared.startOfDayDetected()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// ⌘Q: hide each open window first, so it plays the same native close
    /// animation as ⌘W, then quit once the animation has finished.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let windows = sender.windows.filter { $0.isVisible && $0.level == .normal }
        guard !windows.isEmpty else { return .terminateNow }

        for window in windows {
            window.animationBehavior = .documentWindow
            window.orderOut(nil)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

/// Gives the SwiftUI window AppKit's standard document-window animation, the
/// same soft scale-and-fade Mail uses when a window closes.
struct NativeWindowAnimation: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { WindowHook() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class WindowHook: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.animationBehavior = .documentWindow
            // A window size saved before the minimum existed grows to meet it.
            DispatchQueue.main.async { [weak self] in
                guard let window = self?.window else { return }
                var frame = window.frame
                guard frame.width < MacWindow.minWidth || frame.height < MacWindow.minHeight else { return }
                let top = frame.maxY
                frame.size.width = max(frame.width, MacWindow.minWidth)
                frame.size.height = max(frame.height, MacWindow.minHeight)
                frame.origin.y = top - frame.height
                window.setFrame(window.constrainFrameRect(frame, to: window.screen), display: true)
            }
        }
    }
}

/// Lives in the menu bar for the whole app lifetime, so it can always reopen
/// the main window when a nudge or notification asks for it.
struct MenuBarLabel: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Image(nsImage: LifeformMark.menuBarImage)
            .renderingMode(.template)
            .onReceive(NotificationCenter.default.publisher(for: .openMainWindow)) { _ in
                openWindow(id: "main")
            }
    }
}

struct MenuBarContent: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        // While someone else has a turn, only the turn can be opened.
        let isSitting = Together.shared.sitting != nil
        if !isSitting {
            Button(Reminders.shared.isSet ? "Practice again" : Rhythm.saved.practiceTitle) {
                openWindow(id: "main")
                Reminders.shared.open(.practice)
            }
            Button(Rhythm.saved.closeTitle) {
                openWindow(id: "main")
                Reminders.shared.open(.close)
            }
        }
        Button("Open Lifeform") {
            openWindow(id: "main")
            NSApp.activate()
        }
        Divider()
        if !isSitting { SettingsLink { Text("Settings…") } }
        Button("Quit") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
#endif
