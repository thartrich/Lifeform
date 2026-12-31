import EventKit
import SwiftUI
#if os(iOS)
import EventKitUI
#endif

/// Puts a plan in the person's calendar. On iPhone and iPad they add it
/// themselves on Apple's own sheet. The Mac has no such sheet, so it asks to
/// add events, and never to see the ones already there.
@MainActor
enum CalendarHelper {
    static func event(for plan: OutingPlan, in store: EKEventStore) -> EKEvent {
        let event = EKEvent(eventStore: store)
        event.title = plan.place
        event.startDate = plan.when
        event.endDate = plan.end
        event.location = plan.address.isEmpty ? nil : plan.address
        event.notes = plan.note.isEmpty ? nil : plan.note
        return event
    }

    #if os(macOS)
    /// False until the app's Info has the sentence Apple shows when it asks.
    static var isReady: Bool { Bundle.main.object(forInfoDictionaryKey: "NSCalendarsWriteOnlyAccessUsageDescription") != nil }

    /// nil when it's in the calendar, or what went wrong.
    static func add(_ plan: OutingPlan) async -> String? {
        let store = EKEventStore()
        guard (try? await store.requestWriteOnlyAccessToEvents()) == true else {
            return "Lifeform isn't allowed to add to your calendar. You can change that in System Settings, under Privacy & Security, or keep the plan here."
        }
        let event = event(for: plan, in: store)
        event.calendar = store.defaultCalendarForNewEvents
        do {
            try store.save(event, span: .thisEvent)
            return nil
        } catch {
            return "Your calendar didn't take it. You can still keep the plan here."
        }
    }
    #else
    static let isReady = true
    #endif
}

#if os(iOS)
/// Apple's sheet for a new event. It needs no permission, because the person
/// taps Add.
struct CalendarSheet: UIViewControllerRepresentable {
    let plan: OutingPlan
    let done: (_ added: Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let store = EKEventStore()
        let controller = EKEventEditViewController()
        controller.eventStore = store
        controller.event = CalendarHelper.event(for: plan, in: store)
        controller.editViewDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

    final class Coordinator: NSObject, EKEventEditViewDelegate {
        let done: (Bool) -> Void
        init(done: @escaping (Bool) -> Void) { self.done = done }

        func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
            done(action == .saved)
        }
    }
}
#endif
