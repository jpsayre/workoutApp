import SwiftUI
import SwiftData
import AudioToolbox
import UserNotifications

/// Countdown for a duration set: counts from the set's seconds down to zero,
/// chimes at zero (optional), and can log an early stop back to the set.
struct DurationTimerView: View {
    @Bindable var set: SetEntry
    let exerciseName: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.accent) private var accent
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("timerChimeEnabled") private var chimeEnabled = true

    /// Non-nil while counting down; wall-clock based so backgrounding is safe.
    @State private var endDate: Date?
    /// Non-nil while paused mid-countdown.
    @State private var pausedRemaining: TimeInterval?
    @State private var completed = false
    /// Advanced by the tick publisher — state, so the countdown re-renders.
    @State private var now = Date()

    private let tick = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    private var goal: TimeInterval { TimeInterval(max(set.seconds, 5)) }

    private var remaining: TimeInterval {
        if completed { return 0 }
        if let endDate { return max(0, endDate.timeIntervalSince(now)) }
        return pausedRemaining ?? goal
    }

    private var isRunning: Bool { endDate != nil }
    private var elapsed: TimeInterval { goal - remaining }
    private var progress: Double { goal > 0 ? min(1, elapsed / goal) : 0 }

    private var display: String {
        let secs = Int(remaining.rounded(.up))
        return String(format: "%d:%02d", secs / 60, secs % 60)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                VStack(spacing: 4) {
                    Text(exerciseName)
                        .font(.headline)
                    Text("Goal \(Fmt.seconds(Int(goal)))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                ring

                controls

                Toggle(isOn: $chimeEnabled) {
                    Label("Chime at zero", systemImage: chimeEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.subheadline)
                }
                .accessibilityIdentifier("chimeToggle")
                .frame(maxWidth: 240)
            }
            .padding(.vertical, 8)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .onReceive(tick) { date in
            guard isRunning else { return }
            now = date
            if remaining <= 0 {
                complete()
            }
        }
        .onChange(of: chimeEnabled) {
            guard isRunning else { return }
            if chimeEnabled {
                TimerNotifier.schedule(after: remaining, body: "\(exerciseName) — goal reached")
            } else {
                TimerNotifier.cancel()
            }
        }
        .onChange(of: scenePhase) {
            // Returning to a timer that hit zero in the background: the
            // notification already announced it, so just settle the UI.
            if scenePhase == .active, isRunning, remaining <= 0 {
                complete(silently: true)
            }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            TimerNotifier.cancel()
        }
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(Color(.tertiarySystemFill), lineWidth: 12)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    completed ? Color.green : accent,
                    style: StrokeStyle(lineWidth: 12, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.1), value: progress)
            VStack(spacing: 4) {
                Text(display)
                    .font(.system(size: 48, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text(completed ? "Done!" : isRunning ? "Hold…" : "Ready")
                    .font(.subheadline)
                    .foregroundStyle(completed ? .green : .secondary)
            }
        }
        .frame(width: 200, height: 200)
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Button {
                if completed {
                    dismiss()
                } else if isRunning {
                    pause()
                } else {
                    start()
                }
            } label: {
                Text(completed ? "Done" : isRunning ? "Pause" : pausedRemaining == nil ? "Start" : "Resume")
                    .font(.headline)
                    .frame(maxWidth: 240)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(completed ? .green : accent)

            HStack(spacing: 16) {
                if elapsed > 0 || completed {
                    Button("Reset") { reset() }
                }
                if pausedRemaining != nil, elapsed >= 1, !completed {
                    Button("Log \(Fmt.seconds(Int(elapsed.rounded()))) & close") {
                        set.seconds = max(1, Int(elapsed.rounded()))
                        try? context.save()
                        dismiss()
                    }
                    .accessibilityIdentifier("saveElapsed")
                }
            }
            .font(.subheadline)
        }
    }

    private func start() {
        completed = false
        let duration = pausedRemaining ?? goal
        now = Date()
        endDate = now.addingTimeInterval(duration)
        pausedRemaining = nil
        if chimeEnabled {
            TimerNotifier.schedule(after: duration, body: "\(exerciseName) — goal reached")
        }
    }

    private func pause() {
        pausedRemaining = remaining
        endDate = nil
        TimerNotifier.cancel()
    }

    private func reset() {
        endDate = nil
        pausedRemaining = nil
        completed = false
        TimerNotifier.cancel()
    }

    private func complete(silently: Bool = false) {
        completed = true
        endDate = nil
        pausedRemaining = nil
        TimerNotifier.cancel()
        if !silently {
            if chimeEnabled {
                AudioServicesPlaySystemSound(1005)
            }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }
}

/// Local notification backup so the chime lands even if the phone is locked
/// or the app is in the background when the countdown hits zero.
enum TimerNotifier {
    private static let id = "durationTimerDone"

    static func schedule(after seconds: TimeInterval, body: String) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "Time!"
            content.body = body
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: max(1, seconds), repeats: false
            )
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    static func cancel() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [id])
    }
}
