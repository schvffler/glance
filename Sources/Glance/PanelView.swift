import ServiceManagement
import SwiftUI

/// The window that opens from the menu bar icon.
struct PanelView: View {
    @Bindable var settings: Settings
    let engine: TimerEngine

    @Bindable var login: LoginItem

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            CountdownText(seconds: engine.displaySeconds, size: 52)
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(engine.isPaused ? .secondary : .primary)
            ProgressBar(progress: engine.progress, tint: engine.phase == .rest ? .mint : .accentColor)
            controls
            Divider()
            preferences
            Divider()
            footer
        }
        .padding(16)
        .frame(width: 300)
    }

    // MARK: Parts

    private var header: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(statusColor)
                .frame(width: 7, height: 7)
            Text(statusTitle)
                .font(.callout.weight(.medium))
                .foregroundStyle(.secondary)
                .contentTransition(.interpolate)
            Spacer()
        }
        .animation(.smooth, value: statusTitle)
    }

    private var controls: some View {
        HStack(spacing: 8) {
            Button {
                engine.togglePause()
            } label: {
                Image(systemName: engine.isPaused ? "play.fill" : "pause.fill")
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 20)
            }
            .help(engine.isPaused ? "Resume" : "Pause")

            Button {
                engine.skip()
            } label: {
                Text(engine.phase == .focus ? "Take a break now" : "Skip break")
                    .frame(maxWidth: .infinity)
            }

            Button {
                engine.reset()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .frame(width: 20)
            }
            .help("Start over")
        }
        .buttonStyle(.glass)
        .controlSize(.large)
    }

    private var preferences: some View {
        VStack(spacing: 10) {
            row("Remind me every") {
                Stepper("\(settings.focusMinutes) min", value: $settings.focusMinutes, in: 1...180)
            }
            row("Break length") {
                Stepper("\(settings.restSeconds) s", value: $settings.restSeconds, in: 5...600, step: 5)
            }
            row("Sound when break starts") { soundPicker($settings.soundPath) }
            volumeSlider($settings.startVolume, path: settings.soundPath)
            row("Sound when break ends") { soundPicker($settings.endSoundPath) }
            volumeSlider($settings.endVolume, path: settings.endSoundPath)
            switchRow("Start over after the screen was locked", isOn: $settings.resetAfterAway)
            switchRow("Open at login", isOn: $login.enabled)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .onChange(of: settings.focusMinutes) { engine.durationsChanged() }
        .onChange(of: settings.restSeconds) { engine.durationsChanged() }
        .onChange(of: settings.soundPath) { _, path in SoundLibrary.play(path, volume: settings.startVolume) }  // preview
        .onChange(of: settings.endSoundPath) { _, path in SoundLibrary.play(path, volume: settings.endVolume) }
    }

    private var footer: some View {
        HStack {
            Text("20 min · 20 s · 20 ft is the 20-20-20 rule")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.borderless)
                .font(.caption)
        }
    }

    private func soundPicker(_ selection: Binding<String>) -> some View {
        Picker("Sound", selection: selection) {
            Text("None").tag("")
            ForEach(SoundLibrary.groups) { group in
                Section(group.title) {
                    ForEach(group.sounds) { Text($0.name).tag($0.path) }
                }
            }
        }
        .labelsHidden()
        .fixedSize()
    }

    /// Quiet to loud; plays the sound once you let go, so you hear the new level.
    private func volumeSlider(_ volume: Binding<Double>, path: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "speaker.fill")
            Slider(value: volume, in: 0...1) { editing in
                if !editing { SoundLibrary.play(path, volume: volume.wrappedValue) }
            }
            .controlSize(.mini)
            Image(systemName: "speaker.wave.3.fill")
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .disabled(path.isEmpty)
        .opacity(path.isEmpty ? 0.4 : 1)
    }

    /// Label on the left, switch on the right edge, lined up with the rows above.
    private func switchRow(_ title: String, isOn: Binding<Bool>) -> some View {
        row(title) {
            Toggle(title, isOn: isOn)
                .labelsHidden()
        }
    }

    private func row<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(title)
            Spacer()
            content()
                .monospacedDigit()
        }
    }

    // MARK: Status

    private var statusTitle: String {
        if engine.isPaused { return "Paused" }
        return engine.phase == .focus ? "Next break in" : "Look into the distance"
    }

    private var statusColor: Color {
        if engine.isPaused { return .secondary }
        return engine.phase == .focus ? .green : .mint
    }

}

struct ProgressBar: View {
    let progress: Double
    var tint: Color = .accentColor
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule()
                    .fill(tint)
                    .frame(width: max(height, geo.size.width * progress))
            }
        }
        .frame(height: height)
        .animation(.smooth(duration: 0.4), value: progress)
    }
}

/// Whether macOS opens Glance at login.
@MainActor @Observable
final class LoginItem {
    var enabled: Bool = SMAppService.mainApp.status == .enabled {
        didSet {
            guard enabled != oldValue else { return }
            do {
                if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                NSLog("Glance: could not change open at login: \(error)")
                enabled = SMAppService.mainApp.status == .enabled
            }
        }
    }
}
