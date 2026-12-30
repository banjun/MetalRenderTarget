import RealityKit
import ARKit
import QuartzCore

public struct DeviceAnchorComponent: Component {
    public var originFromDeviceTransform: simd_float4x4?
    public var originFromDeviceTransformPredicted: simd_float4x4?
    public var timestamp: TimeInterval?
    @MainActor public static func entity() -> Entity {
        let e = Entity(components: DeviceAnchorComponent())
        e.name = "DeviceAnchorComponent"
        return e
    }

    public init(originFromDeviceTransform: simd_float4x4? = nil) {
        self.originFromDeviceTransform = originFromDeviceTransform
    }
}

public struct WorldTrackingProviderComponent: Component {
    public var arkitSession: ARKitSession?
    public var worldTrackingProvider: WorldTrackingProvider?
    public var predictionTimeInterval: TimeInterval? = 2.0 / 90 // heuristic, more interval tend to cause stable translation, but unstable roll.
    @MainActor public static func entity() -> Entity {
        let e = Entity(components: WorldTrackingProviderComponent())
        e.name = "WorldTrackingProviderComponent"
        return e
    }

    public init(arkitSession: ARKitSession? = nil, worldTrackingProvider: WorldTrackingProvider? = nil) {
        self.arkitSession = arkitSession
        self.worldTrackingProvider = worldTrackingProvider
    }
}

public class WorldTrackingSystem: System {
    static let worldTrackingProviderQuery = EntityQuery(where: .has(WorldTrackingProviderComponent.self))
    static let deviceAnchorQuery = EntityQuery(where: .has(DeviceAnchorComponent.self))
    private var lastTimestamp: TimeInterval = Date.distantPast.timeIntervalSinceReferenceDate

    public required init(scene: Scene) {}
    public func update(context: SceneUpdateContext) {
        let signpostName: StaticString = "WorldTrackingSystem.update"
        let signpost = signposter.beginInterval(signpostName)
        defer { signposter.endInterval(signpostName, signpost) }

#if os(visionOS)
        let worldTrackingProviders = context.entities(matching: Self.worldTrackingProviderQuery, updatingSystemWhen: .rendering)
        guard worldTrackingProviders.count(where: {_ in true}) > 0 else { return }
        guard let c = (worldTrackingProviders.map {$0.components[WorldTrackingProviderComponent.self]!}.first {$0.worldTrackingProvider != nil}) else {
            NSLog("%@", "starting ARKitSession for WorldTrackingProvider")
            let arkitSession = ARKitSession()
            let worldTrackingProvider = WorldTrackingProvider()
            worldTrackingProviders.forEach {
                $0.components.set(WorldTrackingProviderComponent(arkitSession: arkitSession, worldTrackingProvider: worldTrackingProvider))
            }
            Task {
                do {
                    try await arkitSession.run([worldTrackingProvider])
                } catch {
                    NSLog("%@", "⚠️ \(String(describing: error))")
                    worldTrackingProviders.forEach {$0.components.set(WorldTrackingProviderComponent())}
                }
            }
            return
        }
        let worldTrackingProvider = c.worldTrackingProvider!

        let now = CACurrentMediaTime()
        let deviceAnchor = worldTrackingProvider.queryDeviceAnchor(atTimestamp: now)
        let originFromDeviceTransform = deviceAnchor?.originFromAnchorTransform
        let timestamp = deviceAnchor?.timestamp
        if let timestamp {
            let duration = timestamp - lastTimestamp
            if duration > 0.015 {
                NSLog("%@", "WorldTrackingSystem delta = \(context.deltaTime), duration = \(duration)")
            }
            lastTimestamp = timestamp
        }
        let originFromDeviceTransformPredicted = {
            if let predictionTimeInterval = c.predictionTimeInterval {
                let predictionTime = now + predictionTimeInterval
                let deviceAnchorPredicted = worldTrackingProvider.queryDeviceAnchor(atTimestamp: predictionTime)
                return deviceAnchorPredicted?.originFromAnchorTransform
            } else { return nil }
        }()
#else
        // in macOS, to make this work, PerspectiveCamera entity should be added in RealityView content
        let originFromDeviceTransform: simd_float4x4? = context.entities(matching: .init(where: .has(PerspectiveCameraComponent.self)), updatingSystemWhen: .rendering).first {_ in true}?.transformMatrix(relativeTo: nil)
#endif
        context.entities(matching: Self.deviceAnchorQuery, updatingSystemWhen: .rendering).forEach { e in
            var c = e.components[DeviceAnchorComponent.self]!
            defer {e.components.set(c)}
            if let prev = c.originFromDeviceTransformPredicted, let actual = originFromDeviceTransform {
                let a = simd_quatf(actual).act([0, 0, 1])
                let b = simd_quatf(prev).act([0, 0, 1])
                let angle = atan2(
                    Double(simd_length(simd_cross(a, b))),
                    Double(simd_dot(a, b))
                ) * 180 / .pi
                signposter.emitEvent("diff", "angle = \(angle), trans = \(actual.columns.3 - prev.columns.3)")
            }
            c.originFromDeviceTransform = originFromDeviceTransform
#if os(visionOS)
            c.originFromDeviceTransformPredicted = originFromDeviceTransformPredicted
            c.timestamp = timestamp
#endif
        }
    }
}
