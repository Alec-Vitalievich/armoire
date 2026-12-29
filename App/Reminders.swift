import SwiftUI
import UserNotifications

/// Tells the person before something passes its date. The choices stay on this device and aren’t part of a backup.
@MainActor @Observable final class Reminders {
    static let shared = Reminders()
    static let on = "remind", days = "remindDays", minutes = "remindMinutes"
    /// How many days ahead can be chosen. Use soon starts at 30.
    static let choices = [3, 7, 14, 30]

    /// Notifications are turned off for Armoire in the phone’s settings.
    private(set) var blocked = false
    /// When the next one comes, from what the phone has really kept.
    private(set) var next: Date?
    @ObservationIgnored private let tapped = Tapped()

    /// Has to happen before the app has finished opening, or a tap that opened it is missed.
    func listen(_ work: @escaping @MainActor () -> Void) {
        tapped.work = work
        UNUserNotificationCenter.current().delegate = tapped
    }
    /// Asks for permission the first time. Says whether reminders can be shown.
    func allow() async -> Bool {
        let allowed = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        blocked = !allowed
        return allowed
    }
    /// Replaces every reminder with these.
    func set(_ plan: [Reminder]) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        if !plan.isEmpty {
            let status = await center.notificationSettings().authorizationStatus
            guard !Task.isCancelled else { return }
            blocked = status == .denied
            for reminder in plan {
                let content = UNMutableNotificationContent()
                content.title = reminder.title
                content.body = reminder.body
                content.sound = .default
                var trigger: UNNotificationTrigger = UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date), repeats: false)
                #if DEBUG
                if CommandLine.arguments.contains("-RemindSoon") { trigger = UNTimeIntervalNotificationTrigger(timeInterval: 12, repeats: false) }
                #endif
                try? await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
                // Newer reminders are on their way, and they start by clearing these.
                guard !Task.isCancelled else { return }
            }
        }
        next = await center.pendingNotificationRequests().compactMap { ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() }.min()
    }

    private final class Tapped: NSObject, UNUserNotificationCenterDelegate {
        var work: (@MainActor () -> Void)?
        func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
            done([.banner, .list, .sound])
        }
        func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
            DispatchQueue.main.async {
                self.work?()
                done()
            }
        }
    }
}

/// Keeps the reminders in step with the items and the settings.
struct KeepReminders: ViewModifier {
    @Environment(Cupboard.self) private var cupboard
    @AppStorage(Reminders.on) private var on = false
    @AppStorage(Reminders.days) private var days = 7
    @AppStorage(Reminders.minutes) private var minutes = 600
    private struct Check: Equatable {
        var plan: [Reminder]
        var at: Date
    }
    func body(content: Content) -> some View {
        let plan = on ? cupboard.stock.reminders(daysBefore: days, minutes: minutes, now: cupboard.today) : []
        // Opening the app checks again, because notifications may have been turned on or off in the meantime.
        content.task(id: Check(plan: plan, at: cupboard.today)) {
            // Several quick changes become one.
            try? await Task.sleep(for: .seconds(0.4))
            guard !Task.isCancelled else { return }
            await Reminders.shared.set(plan)
        }
    }
}

struct ReminderRows: View {
    @AppStorage(Reminders.on) private var on = false
    @AppStorage(Reminders.days) private var days = 7
    @AppStorage(Reminders.minutes) private var minutes = 600
    var body: some View {
        ReminderSwitch(title: "Remind me before things expire")
        if on {
            Picker("How early", selection: $days) {
                ForEach(Reminders.choices, id: \.self) { Text($0 == 7 ? "1 week" : $0 == 14 ? "2 weeks" : counted($0, "day")).tag($0) }
            }.accessibilityIdentifier("remindDays").recoloured()
            DatePicker("At", selection: Binding(get: {
                Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
            }, set: {
                let time = Calendar.current.dateComponents([.hour, .minute], from: $0)
                minutes = (time.hour ?? 10) * 60 + (time.minute ?? 0)
            }), displayedComponents: .hourAndMinute)
            if Reminders.shared.blocked {
                Text("Notifications are turned off for Armoire on this phone.").font(.footnote).foregroundStyle(Color.muted)
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { Link("Turn them on in the Settings app", destination: url).foregroundStyle(Color.berry) }
            } else if let next = Reminders.shared.next {
                Text("The next one is on " + next.formatted(date: .long, time: .shortened) + ".").font(.footnote).foregroundStyle(Color.muted).accessibilityIdentifier("nextReminder")
            } else {
                Text("Nothing with a date is due yet.").font(.footnote).foregroundStyle(Color.muted)
            }
        }
    }
}

/// Turns reminders on, after asking the phone for permission.
struct ReminderSwitch: View {
    let title: String
    @AppStorage(Reminders.on) private var on = false
    @State private var refused = false
    @State private var asking = false
    var body: some View {
        Toggle(title, isOn: Binding(get: { on || asking }, set: { wanted in
            guard wanted else { return on = false }
            asking = true
            Task {
                on = await Reminders.shared.allow()
                refused = !on
                asking = false
            }
        })).accessibilityIdentifier("remindSwitch")
            .alert("Notifications are off", isPresented: $refused) {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { Button("Open Settings") { UIApplication.shared.open(url) } }
                Button("Not now", role: .cancel) {}
            } message: { Text("Armoire needs notifications to remind you. You can allow them in the Settings app.") }
    }
}
