import SwiftUI

/// Where a screen is showing. On the Mac, sheets and the Settings window need
/// bars of their own: a sheet's system bars draw hard lines, and a Settings
/// window centers its toolbar buttons.
enum ScreenHost {
    case window, sheet, settings
}

private struct ScreenHostKey: EnvironmentKey {
    static let defaultValue = ScreenHost.window
}

extension EnvironmentValues {
    var screenHost: ScreenHost {
        get { self[ScreenHostKey.self] }
        set { self[ScreenHostKey.self] = newValue }
    }
}

/// The title and buttons of a screen that can appear in a window, a sheet or
/// Settings, with content fading softly under them at the top and bottom.
struct ScreenBars<Action: View>: ViewModifier {
    let title: String
    /// The button that leaves without the action: "Cancel", or "Done" when
    /// there's nothing to lose.
    let leave: String
    let hasAction: Bool
    let action: Action

    @Environment(\.screenHost) private var host
    @Environment(\.dismiss) private var dismiss

    init(_ title: String, leave: String = "Cancel", @ViewBuilder action: () -> Action) {
        self.title = title
        self.leave = leave
        self.hasAction = true
        self.action = action()
    }

    func body(content: Content) -> some View {
        #if os(macOS)
        switch host {
        case .window: system(content)
        case .sheet: sheet(content)
        case .settings: settings(content)
        }
        #else
        system(content)
        #endif
    }

    private func system(_ content: Content) -> some View {
        content
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .background(Paper())
            .navigationTitle(title)
            .toolbar {
                if hasAction {
                    ToolbarItem(placement: .confirmationAction) { action.tint(Theme.teal) }
                }
            }
    }

    #if os(macOS)
    /// The title in line with the content above, the buttons below.
    private func sheet(_ content: Content) -> some View {
        content
            .safeAreaBar(edge: .top) {
                Text(title)
                    .font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .padding(.bottom, 12)
            }
            .safeAreaBar(edge: .bottom) {
                HStack(spacing: 10) {
                    Spacer()
                    Button(leave) { dismiss() }
                        .buttonStyle(OutlineButtonStyle(isSmall: true))
                        .keyboardShortcut(.cancelAction)
                    if hasAction { action.buttonStyle(InkButtonStyle(isSmall: true)) }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .background(Paper())
            .navigationBarBackButtonHidden(true)
    }

    /// Back on the left, in line with the content, and the action on the right.
    private func settings(_ content: Content) -> some View {
        content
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
                    if hasAction { action.buttonStyle(InkButtonStyle(isSmall: true)) }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 8)
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .background(Paper())
            .navigationTitle(title)
            .navigationBarBackButtonHidden(true)
    }
    #endif
}

extension ScreenBars where Action == EmptyView {
    init(_ title: String, leave: String = "Done") {
        self.title = title
        self.leave = leave
        self.hasAction = false
        self.action = EmptyView()
    }
}

/// Save, wherever a screen puts it.
struct SaveButton: View {
    var title = "Save"
    let canSave: Bool
    let action: () -> Void

    var body: some View {
        Button(title, action: action)
            .keyboardShortcut(.defaultAction)
            .disabled(!canSave)
    }
}

#if os(iOS)
/// Moves between Log and Insights, which share a tab on iPhone.
struct LookBackSwitch: ToolbarContent {
    var body: some ToolbarContent {
        ToolbarItem(placement: .principal) { LookBackPicker() }
    }
}

private struct LookBackPicker: View {
    @Bindable private var state = AppState.shared

    var body: some View {
        Picker("Show", selection: $state.section) {
            Text("Entries").tag(AppSection.log)
            Text("Insights").tag(AppSection.insights)
        }
        .pickerStyle(.segmented)
        .fixedSize()
    }
}
#endif
