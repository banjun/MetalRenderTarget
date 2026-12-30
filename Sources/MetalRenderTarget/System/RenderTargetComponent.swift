import RealityKit
import Metal
import Spatial

/// A render target texture, projected by a camera, rendered by a renderer.
/// The containing entity can be fake but should be added to a scene.
public struct RenderTargetComponent: Component, Sendable {
    /// actual texture resource
    public var texture: LowLevelTexture
    /// only 1 camera can target the texture. the camera should have RenderCameraComponent. the camera can be shared by multiple targets
    public var camera: Entity?
    /// currently AnyRenderer doesn't have any constraint about var/func. just a tag.
    public typealias AnyRenderer = any (AnyObject & Sendable)
    /// tag to identify a renderer, for the cases that there're multiple renderer instances, and they can find RenderTargetComponent and then filter by this tag
    @MainActor public var renderer: WeakBox<AnyRenderer> = .init()
    @MainActor @Observable public final class WeakBox<V: AnyObject & Sendable> {
        public weak var value: V?
        public init(value: V? = nil) {
            self.value = value
        }
    }

    @MainActor public init(texture: LowLevelTexture, camera: Entity?, renderer: AnyRenderer?) {
        self.texture = texture
        self.camera = camera
        self.renderer = .init(value: renderer)
    }

    @MainActor public init(textureSize: SIMD2<Int>, pixelFormat: MTLPixelFormat = .rgba16Float, mipmapLevelCount: Int = 1, textureUsage: MTLTextureUsage = [.renderTarget, .shaderRead], camera: Entity?, renderer: AnyRenderer?) throws {
        let rcc = camera?.components[RenderCameraComponent.self]
        self.init(
            texture: try LowLevelTexture(descriptor: {
                var d = LowLevelTexture.Descriptor()
                d.arrayLength = rcc?.cameraFromViews.count ?? 2 // 1 for minimum, or might be always 2, which means capable for stereo unconditionally. currently supports re-init with createTextureIfNeeded()
                d.textureType = .type2DArray
                d.pixelFormat = pixelFormat
                d.width = textureSize.x
                d.height = textureSize.y
                d.mipmapLevelCount = mipmapLevelCount
                d.textureUsage = textureUsage
                return d
            }()),
            camera: camera,
            renderer: renderer)
    }

    // pass nil to preserve settings before
    @MainActor private func textureDescriptor(viewCount: Int? = nil, textureSize: SIMD2<Int>? = nil, pixelFormat: MTLPixelFormat? = nil, mipmapLevelCount: Int? = nil, textureUsage: MTLTextureUsage? = nil) -> LowLevelTexture.Descriptor {
        var d = LowLevelTexture.Descriptor()
        d.arrayLength = viewCount ?? texture.descriptor.arrayLength
        d.textureType = .type2DArray
        d.pixelFormat = pixelFormat ?? texture.descriptor.pixelFormat
        d.width = textureSize?.x ?? texture.descriptor.width
        d.height = textureSize?.y ?? texture.descriptor.height
        d.mipmapLevelCount = mipmapLevelCount ?? texture.descriptor.mipmapLevelCount
        d.textureUsage = textureUsage ?? texture.descriptor.textureUsage
        return d
    }

    @MainActor public mutating func createTextureIfNeeded() throws {
        guard let rcc = camera?.components[RenderCameraComponent.self] else { return }
        if rcc.cameraFromViews.count != texture.descriptor.arrayLength {
            texture = try LowLevelTexture(descriptor: textureDescriptor(viewCount: rcc.cameraFromViews.count))
        }
    }
}
public extension RenderTargetComponent {
    @MainActor var billboard: Entity? { if case let .billboard(e) = camera?.components[RenderCameraComponent.self]?.projectionType { e } else { nil } }

    @MainActor func projections(originFromCamera: float4x4) -> [float4x4] {
        (camera?.components[RenderCameraComponent.self]?.cameraFromViews ?? []).compactMap {projection(originFromCamera: originFromCamera, cameraFromView: $0)}
    }
    @MainActor func projection(originFromCamera: float4x4, cameraFromView: float4x4) -> float4x4? {
        guard let rcc = camera?.components[RenderCameraComponent.self] else { return nil }
        if let billboard {
            return projection(originFromCamera: originFromCamera, cameraFromView: cameraFromView, rcc: rcc, billboard: billboard)
        } else if case let .perspective(p) = rcc.projectionType,
                  let pcc = camera?.components[PerspectiveCameraComponent.self] {
            return projection(cameraFromView: cameraFromView, pcc: pcc, viewportAspect: p.viewportAspect)
        } else {
            return nil
        }
    }
    @MainActor func projection(originFromCamera: float4x4, cameraFromView: float4x4, rcc: RenderCameraComponent, billboard: Entity) -> float4x4? {
        guard let bc = billboard.components[CameraProjectionBillBoardComponent.self] else { return nil }
        // camera has target billboard. project to the billboard
        let originFromBillboard = {
            if let originFromDeviceTransformPredicted = billboard.components[CameraOrientationAlignedBillboardComponent.self]?.originFromDeviceTransformPredicted {
                // with predicted device anchor, actual billboard transform is the latest, and predicted value is a future value than the latest.
                // calculate predicted billboard transform to convert corner positions
                let r = simd_quatf(originFromDeviceTransformPredicted)
                let originFromParent = billboard.parent?.convert(transform: .identity, to: nil) ?? .identity
                var parentFromBillboard = billboard.transform
                parentFromBillboard.rotation = originFromParent.rotation.inverse * r
                return originFromParent.matrix * parentFromBillboard.matrix
            } else {
                return billboard.transformMatrix(relativeTo: nil)
            }
        }()

        let lt = (originFromBillboard * SIMD4(bc.lt, 1)).xyz
        let lb = (originFromBillboard * SIMD4(bc.lb, 1)).xyz
        let rb = (originFromBillboard * SIMD4(bc.rb, 1)).xyz
        let zNear = bc.zNear
        let zFar = bc.zFar
        let originFromView = originFromCamera * cameraFromView
        let viewpoint = originFromView.columns.3.xyz
        let cameraToLB = lb - viewpoint
        let cameraToRB = rb - viewpoint
        let cameraToLT = lt - viewpoint
        let rightDir = normalize(rb - lb)
        let upDir = normalize(lt - lb)
        var normal = normalize(cross(rightDir, upDir))

        var distance = -dot(cameraToLB, normal)
        if distance < 0 {
            normal = -normal
            distance = -dot(cameraToLB, normal)
        }
        distance = max(1e-6, distance)

        let left = zNear * dot(rightDir, cameraToLB) / distance
        let right = zNear * dot(rightDir, cameraToRB) / distance
        let bottom = zNear * dot(upDir, cameraToLB) / distance
        let top = zNear * dot(upDir, cameraToLT) / distance
        let scale = SIMD3<Float>(
            2 * zNear / (right - left),
            2 * zNear / (top - bottom),
            zFar == .infinity ? 0 : zFar / (zNear - zFar),
        )
        let offset = SIMD2<Float>((right + left) / (right - left), (top + bottom) / (top - bottom))

        return simd_float4x4(
            SIMD4<Float>(scale.x, 0, 0, 0),
            SIMD4<Float>(0, scale.y, 0, 0),
            SIMD4<Float>(offset.x, offset.y, scale.z, -1),
            SIMD4<Float>(0, 0, (scale.z != 0 ? scale.z : 1) * zNear , 0),
        )
    }
    @MainActor func projection(cameraFromView: float4x4, pcc: PerspectiveCameraComponent, viewportAspect: Float) -> float4x4 {
        let fov = pcc.fieldOfViewInDegrees
        let fovY: Float = switch pcc.fieldOfViewOrientation {
        case .vertical: fov
        case .horizontal: 2 * atan(tan(fov * .pi / 180 / 2) / viewportAspect)
        @unknown default: fov
        }
        return ProjectiveTransform3DFloat(
            fovY: Angle2DFloat(degrees: fovY),
            aspectRatio: viewportAspect,
            nearZ: pcc.near,
            farZ: pcc.far,
            reverseZ: true
        ).matrix
    }
}
