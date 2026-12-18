import SwiftUI

@main
struct MetalRenderTargetDemoApp: App {
    @State private var model = DemoModel()

    var body: some Scene {
        #if os(visionOS)
        WindowGroup {
            DemoSlideWindowView()
                .environment(model)
        }
        .defaultSize(width: 800, height: 600)
        .windowResizability(.contentMinSize)

        ImmersiveSpace(id: model.immersiveSpaceID) {
            DemoImmersiveView()
                .environment(model)
                .onAppear {
                    model.immersiveSpaceState = .open
                }
                .onDisappear {
                    model.immersiveSpaceState = .closed
                }
        }
        .immersionStyle(selection: .constant(.mixed), in: .mixed)
        .immersiveEnvironmentBehavior(.coexist)
        #else
        WindowGroup {
            DemoSlideWindowView()
                .environment(model)
        }
        #endif
    }
}
