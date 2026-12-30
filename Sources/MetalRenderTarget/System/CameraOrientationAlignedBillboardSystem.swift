import RealityKit
import ARKit

public struct CameraOrientationAlignedBillboardComponent: Component {
    // set either of camera / deviceAnchor
    public var camera: Entity?
    @MainActor public var originFromCamera: simd_float4x4? {
        camera?.transformMatrix(relativeTo: nil)
    }

    public var originFromDeviceTransformPredicted: simd_float4x4?

    public init(camera: Entity? = nil) {
        self.camera = camera
    }
}
/// Provides camera orientation aligned billboard, which is stable around any view angle, but not always exactly facing to the camera.
/// Standard RealityKit.BillboardComponents provides view-facing billboard, which uses relative positions from camera to entity and might be unstable from top view angle, due to Hairy Ball Theorem.
public struct CameraOrientationAlignedBillboardSystem: System {
    static let billboardQuery = EntityQuery(where: .has(CameraOrientationAlignedBillboardComponent.self))
    static let deviceAnchorQuery = EntityQuery(where: .has(DeviceAnchorComponent.self))
    public static var dependencies: [SystemDependency] {[.after(DeviceAnchorFollowingSystem.self), .after(DeviceViewpointFollowingCameraSystem.self)]}
    public init(scene: Scene) {}
    public func update(context: SceneUpdateContext) {
        let signpostName: StaticString = "CameraOrientationAlignedBillboardSystem.update"
        let signpost = signposter.beginInterval(signpostName)
        defer { signposter.endInterval(signpostName, signpost) }

        // CameraOrientationAlignedBillboardComponent.camera possibly has predicted device anchor transform.
        // here we use latest (not predicted) anchor value if possible
        let dac = (context.entities(matching: Self.deviceAnchorQuery, updatingSystemWhen: .rendering)
            .lazy
            .map {$0.components[DeviceAnchorComponent.self]!}
            .first {$0.originFromDeviceTransform != nil})
        let originFromDeviceTransform = dac?.originFromDeviceTransform
        let originFromDeviceTransformPredicted = dac?.originFromDeviceTransformPredicted

        context.entities(matching: Self.billboardQuery, updatingSystemWhen: .rendering).forEach { e in
            guard e.isEnabledInHierarchy else { return }
            let c = e.components[CameraOrientationAlignedBillboardComponent.self]!
            guard let originFromCamera = originFromDeviceTransform ?? c.originFromCamera else { return }
            e.setOrientation(simd_quatf(originFromCamera), relativeTo: nil)
            e.components[CameraOrientationAlignedBillboardComponent.self]!.originFromDeviceTransformPredicted = originFromDeviceTransformPredicted
        }
    }
}
