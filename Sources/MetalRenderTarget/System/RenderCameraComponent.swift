import RealityKit

public struct RenderCameraComponent: Component {
    public var cameraFromViews: [float4x4] // mono: [identity], stereo: [left, right]
    public var projectionType: ProjectionType
    public enum ProjectionType: Hashable {
        case billboard(Entity) // the entity should have CameraProjectionTargetBillboardComponent
        case perspective(Perspective) // RenderCameraComponent entity should have PerspectiveCameraComponent (fov, fov orientation, near, far)
        public struct Perspective: Hashable {
            public var viewportAspect: Float

            public init(viewportAspect: Float) {
                self.viewportAspect = viewportAspect
            }
        }
    }

    public init(cameraFromViews: [float4x4], projectionType: ProjectionType) {
        self.cameraFromViews = cameraFromViews
        self.projectionType = projectionType
    }
}
