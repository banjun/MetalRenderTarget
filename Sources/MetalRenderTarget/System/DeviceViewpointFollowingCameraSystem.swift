import RealityKit
import Foundation
import os

public struct DeviceViewpointFollowingCameraSystem: System {
    static let query = EntityQuery(where: .has(DeviceViewpointComponent.self) && .has(RenderCameraComponent.self))
    public static var dependencies: [SystemDependency] {[.after(StereoPropertiesSystem.self)]}
    private let logger = Logger(subsystem: UUID().uuidString, category: "DeviceViewpointFollowingCameraSystem")
    public init(scene: Scene) {}
    public func update(context: SceneUpdateContext) {
#if os(visionOS)
        let signpostName: StaticString = "DeviceViewpointFollowingCameraSystem.update"
        let signpost = signposter.beginInterval(signpostName)
        defer { signposter.endInterval(signpostName, signpost) }

        context.entities(matching: Self.query, updatingSystemWhen: .rendering).forEach { e in
            guard let viewpoints = e.components[DeviceViewpointComponent.self]!.deviceViewpointTransforms else { return }
            e.components[RenderCameraComponent.self]!.cameraFromViews = viewpoints
            //logger.info("feed viewpoints = \(viewpoints)")
        }
#endif
    }
}
