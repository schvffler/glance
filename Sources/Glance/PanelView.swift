import ServiceManagement
import SwiftUI

/// The window that opens from the menu bar icon.
struct PanelView: View {
    @Bindable var settings: Settings
    let engine: TimerEngine

    @Bindable var login: LoginItem

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                header
                CountdownText(seconds: engine.displaySeconds, size: 52)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundStyle(engine.isPaused ? .secondary : .primary)
            }
            ProgressBar(progress: engine.progress, tint: engine.phase == .rest ? .mint : .accentColor)
            controls
            Divider()
            preferences
            Divider()
            situations
        }
        .padding(16)
        .frame(width: 340)
    }

    // MARK: Parts

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(statusTitle)
                .font(.title3.weight(.semibold))
                .contentTransition(.interpolate)
            if let reason = engine.heldReason, !engine.isPaused {
                Text("Starts when nothing applies anymore: \(reason)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .transition(.blurReplace)
            }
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


    // MARK: Situations

    private var situations: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("While…")
                .font(.headline)
            ForEach(Situation.allCases) { situation in
                row(situation.title) {
                    stylePicker(situation.title, Binding(
                        get: { settings.style(for: situation) },
                        set: { settings.setStyle($0, for: situation) }
                    ))
                }
            }
            Text("Unless one of these apps is open")
                .font(.headline)
                .padding(.top, 4)
            appList
            Text("If several apply, the quietest choice wins. “Nothing” keeps the break waiting until it's over.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .controlSize(.small)
    }

    private func stylePicker(_ title: String, _ selection: Binding<BreakStyle>) -> some View {
        Picker(title, selection: selection) {
            ForEach(BreakStyle.allCases) { Text($0.title).tag($0) }
        }
        .labelsHidden()
        .fixedSize()
    }

    private var appList: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(settings.ruleApps, id: \.self) { bundleID in
                HStack(spacing: 8) {
                    Image(nsImage: AppInfo.icon(bundleID))
                        .resizable()
                        .frame(width: 16, height: 16)
                    Text(AppInfo.name(bundleID))
                        .lineLimit(1)
                    Spacer()
                    stylePicker(AppInfo.name(bundleID), Binding(
                        get: { settings.style(forApp: bundleID) },
                        set: { settings.setStyle($0, forApp: bundleID) }
                    ))
                    Button {
                        settings.removeApp(bundleID)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Remove")
                }
            }
            Menu("Add app…") {
                let running = AppInfo.runningApps(excluding: settings.ruleApps)
                if !running.isEmpty {
                    Section("Open now") {
                        ForEach(running, id: \.self) { id in
                            Button(AppInfo.name(id)) { settings.addApp(id) }
                        }
                    }
                }
                Button("Choose from Applications…") {
                    if let id = AppInfo.chooseApp() { settings.addApp(id) }
                }
            }
            .fixedSize()
        }
        .padding(.leading, 2)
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
        if engine.heldReason != nil { return "Break is waiting" }
        return engine.phase == .focus ? "Next break in" : "Look into the distance"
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
