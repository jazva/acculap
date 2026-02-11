# AccuLap — watchOS Stopwatch App

## Build & Test

```bash
# Build (watch simulator)
xcodebuild -scheme "AccuLap Watch App" -destination "platform=watchOS Simulator,name=Apple Watch SE (44mm) (2nd generation)" build

# Run tests
xcodebuild -scheme "AccuLap Watch App" -destination "platform=watchOS Simulator,name=Apple Watch SE (44mm) (2nd generation)" test
```

Single scheme: **AccuLap Watch App**. Targets: `AccuLap` (container), `AccuLap Watch App` (main), `AccuLap Watch AppTests`.

## Architecture

watchOS-only app (deployment target 11.4). Pure Swift, zero external dependencies. 4 source files:

| File | Role |
|---|---|
| `AccuLapApp.swift` | Entry point. Creates `StopwatchManager` as `@StateObject`, injects via `@EnvironmentObject`. Conforms to `AppShortcutsProvider` for Siri phrases. |
| `StopwatchManager.swift` | Core logic. `@MainActor` singleton (`StopwatchManager.shared`), `ObservableObject`. Drives a `Foundation.Timer` at 0.01s interval on `RunLoop.main` in `.common` mode. Published state: `isRunning`, `elapsedTime`, `laps: [TimeInterval]`. |
| `ContentView.swift` | Main UI. Monospaced `MM:SS.HH` display, start/stop/lap/reset buttons, scrollable lap list via `LazyVStack`. Contains `LapRowView` with color-coded lap times (white→gold→orange→purple→blue gradient based on lap duration in minutes). |
| `ToggleTimerIntent.swift` | `AppIntent` for Siri Shortcuts. If running → records a lap; if stopped → starts timer. Opens the app on run. Has a 500ms initialization wait fallback. |

## Key Conventions

- **Threading**: `@MainActor` on `StopwatchManager` and intent `perform()`. No explicit dispatch queues — all state updates flow through `@Published` on the main thread.
- **Singleton access**: `StopwatchManager.shared` — used both by SwiftUI views (via environment) and by `ToggleTimerIntent` (direct access).
- **Logging**: `os.Logger` with subsystem `com.jazva.AccuLap`, categories `StopwatchManager` and `Application`.
- **Tests**: `@MainActor`-annotated XCTest methods. Timing assertions use 0.05s tolerance.
- **Bundle ID**: `com.jazva.ios.AccuLap.watchkitapp`
