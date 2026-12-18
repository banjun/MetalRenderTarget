import SwiftUI

struct ContentView: View {
    var body: some View {
        DemoSlideWindowView()
    }
}

#Preview {
    ContentView()
        .environment(DemoModel())
}
