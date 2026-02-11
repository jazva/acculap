import SwiftUI

struct ContentView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            StopwatchView()
                .tabItem {
                    Label("Stopwatch", systemImage: "stopwatch")
                }
                .tag(0)

            PomodoroTab()
                .tabItem {
                    Label {
                        Text("Pomodoro")
                    } icon: {
                        Image(systemName: "circle.fill")
                    }
                }
                .tag(1)
        }
        .tint(Color(red: 1.0, green: 0.27, blue: 0.23))
        .preferredColorScheme(.dark)
    }
}
