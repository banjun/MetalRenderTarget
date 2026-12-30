import RealityKit

/// requires a DeviceAnchorComponent in the scene
public struct DeviceAnchorFollowingComponent: Component {
    public init() {}
}

/// take one of DeviceAnchorComponent value -> set DeviceAnchorFollowingComponent transform
public struct DeviceAnchorFollowingSystem: System {
    static let query = EntityQuery(where: .has(DeviceAnchorFollowingComponent.self))
    static let deviceAnchorQuery = EntityQuery(where: .has(DeviceAnchorComponent.self))
    public static var dependencies: [SystemDependency] {[.after(WorldTrackingSystem.self)]}

    public init(scene: RealityKit.Scene) {}
    public func update(context: SceneUpdateContext) {
        let signpostName: StaticString = "DeviceAnchorFollowingSystem.update"
        let signpost = signposter.beginInterval(signpostName)
        defer { signposter.endInterval(signpostName, signpost) }

        guard let originFromDeviceTransform = (context.entities(matching: Self.deviceAnchorQuery, updatingSystemWhen: .rendering)
            .lazy
            .map {$0.components[DeviceAnchorComponent.self]!}
            .compactMap {$0.originFromDeviceTransformPredicted ?? $0.originFromDeviceTransform}.first {_ in true}) else { return }
        let t = Transform(matrix: originFromDeviceTransform)
        context.entities(matching: Self.query, updatingSystemWhen: .rendering).forEach { e in
            e.transform = t
        }
    }
}
