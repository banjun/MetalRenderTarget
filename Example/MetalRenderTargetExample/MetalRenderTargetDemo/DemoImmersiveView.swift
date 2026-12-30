import Metal
import MetalRenderTarget
import RealityKit
import SwiftUI

struct DemoImmersiveView: View {
    @Environment(DemoModel.self) private var model

    @State private var renderer = DemoRenderer()
    @State private var sceneHolder = SceneHolder()

    private static let boardSize: SIMD2<Float> = [1.02, 0.78]

    var body: some View {
        RealityView { content in
            let helperRoot = Entity.renderingSystemHelperEntities(
                registerSystems: true,
                registerDebugSystems: true
            )
            content.add(helperRoot)

            let camera = Entity.deviceAnchorFollowingEntity()
            content.add(camera)

            do {
                let renderTarget = try Entity.renderingTarget(
                    renderer: renderer,
                    boardSize: Self.boardSize,
                    textureSize: [1024, 1024],
                    blending: .over,
                    useDepth: true,
                    vertexFunction: renderer.vertexFunction,
                    device: renderer.device,
                    fragmentFunction: renderer.fragmentFunction,
                    rasterizationRateMap: (
                        horizontal: [1, 0.85, 0.7, 0.85, 1],
                        vertical: [1, 0.85, 0.7, 0.85, 1]
                    ),
                    rgbGamma: 1,
                    edgeFalloff: 0.02,
                    camera: camera,
                )
                renderTarget.position = .zero
                renderTarget.isEnabled = model.currentStep.showsMetalContent

                // Start with frustum hidden unless current step enables it
                Self.setFrustumVisible(model.showFrustum, on: renderTarget)

                let billboardFrame = Self.makeBillboardFrame(width: Self.boardSize.x, height: Self.boardSize.y)
                renderTarget.addChild(billboardFrame)

                // World-space stage containing both Metal-rendered entities and native RealityKit entities
                let stageRoot = Entity()
                stageRoot.name = "DemoStageRoot"
                stageRoot.position = model.stagePlacement.position
                content.add(stageRoot)
                stageRoot.addChild(renderTarget)

                let motionFloor = try Self.makeMotionFloor(
                    radius: 4.0,
                    floorOffsetY: -model.stagePlacement.position.y
                )
                stageRoot.addChild(motionFloor)

                let metalRoot = Entity()
                metalRoot.name = "MetalDemoContent"
                metalRoot.isEnabled = model.currentStep.showsMetalContent
                stageRoot.addChild(metalRoot)

                let realityKitRoot = Entity()
                realityKitRoot.name = "RealityKitDemoContent"
                realityKitRoot.isEnabled = model.currentStep.showsRealityKitContent
                stageRoot.addChild(realityKitRoot)

                // --- Metal-rendered 3D entities (via RenderingSystemEncoderComponent) ---
                let crystal = Entity()
                crystal.name = "MetalCrystal"
                crystal.position = [0, 0.04, 0]
                crystal.scale = [0.88, 0.88, 0.88]
                crystal.components.set(RenderingSystemEncoderComponent(renderers: [renderer]))
                crystal.components.set(DemoVisualComponent(
                    meshKind: .crystal,
                    baseColor: [0.16, 0.62, 0.98, 1.0],
                    accentColor: [0.45, 0.98, 1.0, 1.0]
                ))
                metalRoot.addChild(crystal)

                let torus = Entity()
                torus.name = "MetalTorus"
                torus.position = [0, 0.04, 0]
                torus.scale = [0.85, 0.85, 0.85]
                torus.components.set(RenderingSystemEncoderComponent(renderers: [renderer]))
                torus.components.set(DemoVisualComponent(
                    meshKind: .torus,
                    baseColor: [0.55, 0.22, 0.95, 1.0],
                    accentColor: [0.98, 0.45, 0.88, 1.0]
                ))
                metalRoot.addChild(torus)

                let satelliteA = Entity()
                satelliteA.name = "MetalSatelliteA"
                satelliteA.scale = [0.85, 0.85, 0.85]
                satelliteA.components.set(RenderingSystemEncoderComponent(renderers: [renderer]))
                satelliteA.components.set(DemoVisualComponent(
                    meshKind: .satellite,
                    baseColor: [1.0, 0.48, 0.18, 1.0],
                    accentColor: [1.0, 0.88, 0.42, 1.0]
                ))
                metalRoot.addChild(satelliteA)

                let satelliteB = Entity()
                satelliteB.name = "MetalSatelliteB"
                satelliteB.scale = [0.85, 0.85, 0.85]
                satelliteB.components.set(RenderingSystemEncoderComponent(renderers: [renderer]))
                satelliteB.components.set(DemoVisualComponent(
                    meshKind: .satellite,
                    baseColor: [0.18, 0.92, 0.68, 1.0],
                    accentColor: [0.75, 1.0, 0.88, 1.0]
                ))
                metalRoot.addChild(satelliteB)

                let floorRing = Entity()
                floorRing.name = "MetalFloorRing"
                floorRing.position = [0, -0.23, 0]
                floorRing.scale = [0.75, 0.75, 0.75]
                floorRing.components.set(RenderingSystemEncoderComponent(renderers: [renderer]))
                floorRing.components.set(DemoVisualComponent(
                    meshKind: .floorRing,
                    baseColor: [0.20, 0.85, 1.0, 0.85],
                    accentColor: [0.85, 0.45, 1.0, 0.85]
                ))
                metalRoot.addChild(floorRing)

                // --- Native RealityKit entities coexisting in the same 3D space ---
                let rkSphere = ModelEntity(
                    mesh: .generateSphere(radius: 0.075),
                    materials: [SimpleMaterial(color: .systemOrange, roughness: 0.15, isMetallic: true)]
                )
                rkSphere.name = "RealityKitSphere"
                rkSphere.position = [-0.52, 0.04, 0.05]
                realityKitRoot.addChild(rkSphere)

                let rkBox = ModelEntity(
                    mesh: .generateBox(size: 0.13, cornerRadius: 0.02),
                    materials: [SimpleMaterial(color: .systemMint, roughness: 0.22, isMetallic: false)]
                )
                rkBox.name = "RealityKitBox"
                rkBox.position = [0.52, 0.0, -0.05]
                realityKitRoot.addChild(rkBox)

                // These Metal-only entities live at the scene origin so their transforms can
                // be copied directly from the RealityKit entities' transform-from-origin.
                let coordinateMatchedMetalRoot = Entity()
                coordinateMatchedMetalRoot.name = "CoordinateMatchedMetalCopies"
                coordinateMatchedMetalRoot.isEnabled = model.currentStep == .combinedIntroduction
                content.add(coordinateMatchedMetalRoot)

                let metalSphereCopy = Entity()
                metalSphereCopy.name = "MetalCopyOfRealityKitSphere"
                metalSphereCopy.position = rkSphere.position
                metalSphereCopy.components.set(RenderingSystemEncoderComponent(renderers: [renderer]))
                metalSphereCopy.components.set(DemoVisualComponent(
                    meshKind: .replicaSphere,
                    baseColor: [1.0, 0.16, 0.025, 1.0],
                    accentColor: [1.0, 0.88, 0.2, 1.0]
                ))
                coordinateMatchedMetalRoot.addChild(metalSphereCopy)

                let metalBoxCopy = Entity()
                metalBoxCopy.name = "MetalCopyOfRealityKitBox"
                metalBoxCopy.position = rkBox.position
                metalBoxCopy.components.set(RenderingSystemEncoderComponent(renderers: [renderer]))
                metalBoxCopy.components.set(DemoVisualComponent(
                    meshKind: .replicaBox,
                    baseColor: [0.025, 0.78, 0.48, 1.0],
                    accentColor: [0.28, 1.0, 0.72, 1.0]
                ))
                coordinateMatchedMetalRoot.addChild(metalBoxCopy)

                let rkPedestal = ModelEntity(
                    mesh: .generateCylinder(height: 0.012, radius: 0.33),
                    materials: [SimpleMaterial(color: .init(white: 0.18, alpha: 0.72), roughness: 0.35, isMetallic: true)]
                )
                rkPedestal.name = "RealityKitPedestal"
                rkPedestal.position = [0, -0.25, 0]
                realityKitRoot.addChild(rkPedestal)

                let axisGizmo = Self.makeAxisGizmo()
                axisGizmo.position = [-0.35, -0.18, 0.12]
                realityKitRoot.addChild(axisGizmo)

                let metalGuide = Self.makeGuideLabel("METAL", color: .cyan)
                metalGuide.position = [-0.22, 0.31, 0.08]
                renderTarget.addChild(metalGuide)

                let realityKitGuide = Self.makeGuideLabel("REALITYKIT", color: .orange)
                realityKitGuide.position = [0.53, 0.29, 0.08]
                realityKitRoot.addChild(realityKitGuide)

                #if os(visionOS)
                [rkSphere, rkBox].forEach { entity in
                    ManipulationComponent.configureEntity(entity)
                    entity.components[ManipulationComponent.self]?.releaseBehavior = .stay
                }
                #endif

                sceneHolder.helperRoot = helperRoot
                sceneHolder.renderTarget = renderTarget
                sceneHolder.billboardFrame = billboardFrame
                sceneHolder.stageRoot = stageRoot
                sceneHolder.motionFloor = motionFloor
                sceneHolder.metalRoot = metalRoot
                sceneHolder.realityKitRoot = realityKitRoot
                sceneHolder.crystal = crystal
                sceneHolder.torus = torus
                sceneHolder.satelliteA = satelliteA
                sceneHolder.satelliteB = satelliteB
                sceneHolder.rkSphere = rkSphere
                sceneHolder.rkBox = rkBox
                sceneHolder.coordinateMatchedMetalRoot = coordinateMatchedMetalRoot
                sceneHolder.metalSphereCopy = metalSphereCopy
                sceneHolder.metalBoxCopy = metalBoxCopy
                sceneHolder.axisGizmo = axisGizmo
                sceneHolder.metalGuide = metalGuide
                sceneHolder.realityKitGuide = realityKitGuide

                if let rtComponent = renderTarget.components[RenderingTargetComponent.self] {
                    let rateMap = rtComponent.rateMap
                    model.logicalSizeText = "\(rateMap.logical.width) × \(rateMap.logical.height)"
                    model.physicalSizeText = "\(rateMap.physical.width) × \(rateMap.physical.height)"
                    model.rateMapStatusText = rateMap.underlyingMap != nil
                        ? "有効 (VRR 対応)"
                        : "等倍フォールバック"
                }

                let startTime = Date()
                sceneHolder.updateSubscription = content.subscribe(to: SceneEvents.Update.self) { _ in
                    let t = Float(Date().timeIntervalSince(startTime))
                    sceneHolder.tick(time: t, model: model, renderer: renderer)
                }
            } catch {
                NSLog("DemoImmersiveView setup failed: %@", String(describing: error))
            }
        }
    }

    private static func setFrustumVisible(_ visible: Bool, on renderTarget: Entity) {
        if visible {
            if renderTarget.components[CameraToBillboardFrustumVisualizationComponent.self] == nil {
                renderTarget.components.set(CameraToBillboardFrustumVisualizationComponent())
            }
        } else {
            if let existing = renderTarget.components[CameraToBillboardFrustumVisualizationComponent.self] {
                existing.visualizationRoot.removeFromParent()
                renderTarget.components.remove(CameraToBillboardFrustumVisualizationComponent.self)
            }
        }
    }

    private static func makeBillboardFrame(width: Float, height: Float) -> Entity {
        let root = Entity()
        root.name = "BillboardFrame"
        let thickness: Float = 0.0045
        let material = UnlitMaterial(color: .cyan)

        let topBar = ModelEntity(mesh: .generateBox(size: [width + thickness, thickness, thickness]), materials: [material])
        topBar.position = [0, height / 2, 0]

        let bottomBar = ModelEntity(mesh: .generateBox(size: [width + thickness, thickness, thickness]), materials: [material])
        bottomBar.position = [0, -height / 2, 0]

        let leftBar = ModelEntity(mesh: .generateBox(size: [thickness, height, thickness]), materials: [material])
        leftBar.position = [-width / 2, 0, 0]

        let rightBar = ModelEntity(mesh: .generateBox(size: [thickness, height, thickness]), materials: [material])
        rightBar.position = [width / 2, 0, 0]

        [topBar, bottomBar, leftBar, rightBar].forEach { root.addChild($0) }
        return root
    }

    private static func makeMotionFloor(radius: Float, floorOffsetY: Float) throws -> Entity {
        let motionFloor = Entity()
        motionFloor.name = "BillboardMotionFloor"
        motionFloor.position.y = floorOffsetY

        let floor = ModelEntity(
            mesh: .generatePlane(width: radius * 2, depth: radius * 2),
            materials: [UnlitMaterial(color: UIColor(red: 0.055, green: 0.075, blue: 0.15, alpha: 1))]
        )
        floor.name = "MotionFloor"
        motionFloor.addChild(floor)

        let floorGrid = ModelEntity(
            mesh: try makeFloorGridMesh(radius: radius, spacing: 0.5, lineWidth: 0.012),
            materials: [UnlitMaterial(color: UIColor(red: 0.28, green: 0.92, blue: 0.72, alpha: 1))]
        )
        floorGrid.name = "MotionFloorGrid"
        floorGrid.position.y = 0.008
        motionFloor.addChild(floorGrid)

        motionFloor.components.set(OpacityComponent(opacity: 0))
        return motionFloor
    }

    private static func makeFloorGridMesh(radius: Float, spacing: Float, lineWidth: Float) throws -> MeshResource {
        var positions: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        func appendSegment(from start: SIMD3<Float>, to end: SIMD3<Float>) {
            let tangent = simd_normalize(end - start)
            let side = SIMD3<Float>(-tangent.z, 0, tangent.x) * (lineWidth / 2)
            let first = UInt32(positions.count)
            positions.append(contentsOf: [
                start - side,
                start + side,
                end - side,
                end + side
            ])
            indices.append(contentsOf: [
                first, first + 1, first + 2,
                first + 2, first + 1, first + 3
            ])
        }

        let lineCount = Int((radius * 2 / spacing).rounded(.down))
        for line in 0...lineCount {
            let coordinate = -radius + Float(line) * spacing
            appendSegment(
                from: [coordinate, 0, -radius],
                to: [coordinate, 0, radius]
            )
            appendSegment(
                from: [-radius, 0, coordinate],
                to: [radius, 0, coordinate]
            )
        }

        var descriptor = MeshDescriptor(name: "BillboardMotionFloorGrid")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.primitives = .triangles(indices)
        return try MeshResource.generate(from: [descriptor])
    }

    private static func makeAxisGizmo() -> Entity {
        let root = Entity()
        root.name = "TrackingAxisGizmo"
        let axisLength: Float = 0.12
        let radius: Float = 0.005

        let xAxis = ModelEntity(mesh: .generateCylinder(height: axisLength, radius: radius), materials: [UnlitMaterial(color: .systemRed)])
        xAxis.orientation = simd_quatf(angle: -.pi / 2, axis: [0, 0, 1])
        xAxis.position = [axisLength / 2, 0, 0]

        let yAxis = ModelEntity(mesh: .generateCylinder(height: axisLength, radius: radius), materials: [UnlitMaterial(color: .systemGreen)])
        yAxis.position = [0, axisLength / 2, 0]

        let zAxis = ModelEntity(mesh: .generateCylinder(height: axisLength, radius: radius), materials: [UnlitMaterial(color: .systemBlue)])
        zAxis.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        zAxis.position = [0, 0, axisLength / 2]

        [xAxis, yAxis, zAxis].forEach { root.addChild($0) }
        return root
    }

    private static func makeGuideLabel(_ title: String, color: UIColor) -> ModelEntity {
        let mesh = MeshResource.generateText(
            title,
            extrusionDepth: 0.001,
            font: .systemFont(ofSize: 0.035, weight: .bold)
        )
        return ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: color)])
    }
}

@MainActor
private final class SceneHolder {
    var helperRoot: Entity?
    var renderTarget: ModelEntity?
    var billboardFrame: Entity?
    var stageRoot: Entity?
    var motionFloor: Entity?
    var metalRoot: Entity?
    var realityKitRoot: Entity?
    var crystal: Entity?
    var torus: Entity?
    var satelliteA: Entity?
    var satelliteB: Entity?
    var rkSphere: ModelEntity?
    var rkBox: ModelEntity?
    var coordinateMatchedMetalRoot: Entity?
    var metalSphereCopy: Entity?
    var metalBoxCopy: Entity?
    var axisGizmo: Entity?
    var metalGuide: ModelEntity?
    var realityKitGuide: ModelEntity?
    var updateSubscription: EventSubscription?

    private var frameCounter = 0
    private var motionFloorOpacity: Float = 0
    private var metalEffectsElapsed: Float = 0
    private var bloomEffectAmount: Float = 0
    private var blurEffectAmount: Float = 0
    private var pixelateEffectAmount: Float = 0
    private var edgeEffectAmount: Float = 0
    private var billboardMotionProgress: Float = 0
    private var projectionAnimationTime: Float = 0
    private var previousStep: DemoStep?
    private var previousTickTime: Float?

    func tick(time t: Float, model: DemoModel, renderer: DemoRenderer) {
        guard let stageRoot, let renderTarget else { return }
        let step = model.currentStep
        let deltaTime = previousTickTime.map { max(0, min(t - $0, 0.1)) } ?? 0
        previousTickTime = t
        if previousStep != step {
            billboardMotionProgress = 0
            projectionAnimationTime = 0
            metalEffectsElapsed = 0
            previousStep = step
        }
        if step == .metalIntroduction {
            metalEffectsElapsed += deltaTime
        }

        #if targetEnvironment(simulator)
        let targetMotionFloorOpacity: Float = step == .billboard && model.isAutoPlayEnabled ? 1 : 0
        #else
        let targetMotionFloorOpacity: Float = 0
        #endif
        let opacityStep = deltaTime * 0.9
        if motionFloorOpacity < targetMotionFloorOpacity {
            motionFloorOpacity = min(targetMotionFloorOpacity, motionFloorOpacity + opacityStep)
        } else {
            motionFloorOpacity = max(targetMotionFloorOpacity, motionFloorOpacity - opacityStep)
        }
        motionFloor?.components[OpacityComponent.self]?.opacity = motionFloorOpacity

        metalRoot?.isEnabled = step.showsMetalContent
        realityKitRoot?.isEnabled = step.showsRealityKitContent
        renderTarget.isEnabled = step.showsMetalContent

        let stagePlacement = Transform(translation: model.stagePlacement.position)

        // In Simulator autoplay, apply the inverse of a continuously oriented head orbit to the shared scene root.
        // Explicit yaw and pitch keep the simulated camera orientation coherent as it passes directly overhead.
        #if targetEnvironment(simulator)
        let isBillboardMotionPhase = step == .billboard
        if isBillboardMotionPhase && model.isAutoPlayEnabled {
            billboardMotionProgress = min(
                1,
                billboardMotionProgress + deltaTime / Float(step.duration)
            )
            let phase = billboardMotionProgress * 2 * Float.pi
            let orbitRadius: Float = 1.35
            let orbitEnvelope = sin(phase / 2)
            let headElevation = Float.pi / 2 * orbitEnvelope
            let headTranslation: SIMD3<Float> = [
                orbitRadius * sin(phase),
                orbitRadius * orbitEnvelope,
                0
            ]
            let headYaw = simd_quatf(angle: Float.pi / 2 * sin(phase), axis: [0, 1, 0])
            let headPitch = simd_quatf(angle: -headElevation, axis: [1, 0, 0])
            let headTransform = Transform(rotation: headYaw * headPitch, translation: headTranslation)
            stageRoot.transform = Transform(matrix: stagePlacement.matrix * simd_inverse(headTransform.matrix))
        } else {
            stageRoot.transform = stagePlacement
        }
        let freezeLocalAnimations = isBillboardMotionPhase
        #else
        stageRoot.transform = stagePlacement
        let freezeLocalAnimations = false
        #endif
        let realityKitAnimationTime: Float = freezeLocalAnimations ? 0 : t

        // Animate Metal-rendered entities continuously, including after the stage orbit finishes.
        crystal?.orientation = simd_quatf(angle: t * 0.75, axis: normalize([0.2, 1.0, 0.15]))
        torus?.orientation =
            simd_quatf(angle: t * 0.55, axis: [0, 1, 0]) *
            simd_quatf(angle: 0.55 + sin(t * 0.8) * 0.25, axis: [1, 0, 0])

        // Orbiting Metal satellites keep moving while narration continues.
        let orbitRadius: Float = 0.19 + sin(t * 0.45) * 0.09
        satelliteA?.position = [cos(t * 1.4) * orbitRadius, sin(t * 2.1) * 0.07 + 0.04, sin(t * 1.4) * orbitRadius]
        satelliteA?.orientation = simd_quatf(angle: t * 2.0, axis: [0.3, 1, 0.2])

        let angleB = t * 1.4 + .pi
        satelliteB?.position = [cos(angleB) * orbitRadius, -sin(t * 2.1) * 0.07 + 0.04, sin(angleB) * orbitRadius]
        satelliteB?.orientation = simd_quatf(angle: -t * 1.8, axis: [1, 0.5, 0.2])

        // Native RealityKit objects cross the cyan billboard edge; they remain visible outside the Metal target.
        let isRealityKitOnly = step == .realityKitIntroduction
        let isComparison = step == .combinedIntroduction
        let isPanelMotionPreview = step == .motionPreview || step == .projection
        let objectOffset: Float = isRealityKitOnly ? 0.30 : 0.52
        let crossingDistance = isComparison ? max(0, sin(realityKitAnimationTime * 1.1)) * 0.22 : 0
        let fixedOutsideDistance: Float = isPanelMotionPreview ? 0.14 : 0
        let outsideDistance = max(crossingDistance, fixedOutsideDistance)
        rkSphere?.position = [-objectOffset - outsideDistance, 0.04 + (isComparison ? sin(realityKitAnimationTime * 1.7) * 0.025 : 0), 0.05]
        rkBox?.position = [objectOffset + outsideDistance, (isComparison ? cos(realityKitAnimationTime * 1.4) * 0.025 : 0), -0.05]
        rkBox?.orientation = simd_quatf(angle: realityKitAnimationTime * 0.45, axis: normalize([0.3, 1, 0.4]))
        coordinateMatchedMetalRoot?.isEnabled = isComparison

        // Copy world transforms from the RealityKit objects. The Metal copies are
        // rooted at origin, so these matrices place them at exactly the same poses.
        if let rkSphere, let metalSphereCopy {
            metalSphereCopy.transform = Transform(matrix: rkSphere.transformMatrix(relativeTo: nil))
        }
        if let rkBox, let metalBoxCopy {
            metalBoxCopy.transform = Transform(matrix: rkBox.transformMatrix(relativeTo: nil))
        }

        realityKitGuide?.position = isRealityKitOnly ? [-0.12, 0.27, 0.08] : [0.53, 0.29, 0.08]

        // Move the billboard within the shared scene root during the Off-Axis step.
        var billboardPos = SIMD3<Float>.zero
        if model.oscillateBillboard && step != .billboard {
            billboardPos.x += sin(t * 0.75) * 0.34
            billboardPos.y += sin(t * 1.1) * 0.12
            billboardPos.z += cos(t * 0.75) * 0.24
        }
        if step == .projection {
            projectionAnimationTime += deltaTime

            let scalePresets: [SIMD2<Float>] = [
                [0.62, 0.62], // compact
                [0.72, 1.42], // portrait
                [1.48, 0.66]  // landscape
            ]
            let presetDuration: Float = 3
            let cycle = projectionAnimationTime / presetDuration
            let presetIndex = Int(cycle) % scalePresets.count
            let nextPresetIndex = (presetIndex + 1) % scalePresets.count
            let transitionProgress = (cycle - floor(cycle) - 0.65) / 0.35
            let clampedProgress = min(1, max(0, transitionProgress))
            let easedProgress = clampedProgress * clampedProgress * (3 - 2 * clampedProgress)
            let scale = simd_mix(
                scalePresets[presetIndex],
                scalePresets[nextPresetIndex],
                SIMD2<Float>(repeating: easedProgress)
            )
            renderTarget.scale = [scale.x, scale.y, 1]
        } else {
            renderTarget.scale = .one
        }
        renderTarget.position = billboardPos

        billboardFrame?.isEnabled = model.showBillboardFrame && step.showsMetalContent
        axisGizmo?.isEnabled = (model.currentStep == .tracking || model.currentStep == .projection)

        // Pulse the implementation label associated with the current demo step.
        let metalIsFocus = model.currentStep == .rendering
        let guidePulse = 1 + sin(t * 3.2) * 0.07
        metalGuide?.scale = SIMD3<Float>(repeating: metalIsFocus || model.currentStep == .overview ? guidePulse : 1)
        realityKitGuide?.scale = SIMD3<Float>(repeating: !metalIsFocus || model.currentStep == .overview ? guidePulse : 1)

        // Sync Frustum component
        let hasFrustum = renderTarget.components[CameraToBillboardFrustumVisualizationComponent.self] != nil
        if model.showFrustum != hasFrustum {
            if model.showFrustum {
                renderTarget.components.set(CameraToBillboardFrustumVisualizationComponent())
            } else if let existing = renderTarget.components[CameraToBillboardFrustumVisualizationComponent.self] {
                existing.visualizationRoot.removeFromParent()
                renderTarget.components.remove(CameraToBillboardFrustumVisualizationComponent.self)
            }
        }

        // Ease between post-processing looks while each effect remains visible briefly.
        var targetBloomAmount: Float = 0
        var targetBlurAmount: Float = 0
        var targetPixelateAmount: Float = 0
        var targetEdgeAmount: Float = 0
        if step == .metalIntroduction {
            let effectDuration: Float = 1.9
            let cycle = metalEffectsElapsed / effectDuration
            let cyclePosition = cycle - floor(cycle)
            let fadeInPosition = min(1, max(0, cyclePosition / 0.15))
            let fadeOutPosition = min(1, max(0, (cyclePosition - 0.76) / 0.24))
            let fadeIn = fadeInPosition * fadeInPosition * (3 - 2 * fadeInPosition)
            let fadeOut = fadeOutPosition * fadeOutPosition * (3 - 2 * fadeOutPosition)
            let effectAmount = fadeIn * (1 - fadeOut)

            switch Int(floor(cycle)) % 4 {
            case 0: targetBloomAmount = effectAmount
            case 1: targetBlurAmount = effectAmount
            case 2: targetPixelateAmount = effectAmount
            default: targetEdgeAmount = effectAmount
            }
        } else if step == .combinedIntroduction {
            targetBloomAmount = 0.48
        }

        let effectSmoothing = 1 - exp(-deltaTime * 9)
        bloomEffectAmount += (targetBloomAmount - bloomEffectAmount) * effectSmoothing
        blurEffectAmount += (targetBlurAmount - blurEffectAmount) * effectSmoothing
        pixelateEffectAmount += (targetPixelateAmount - pixelateEffectAmount) * effectSmoothing
        edgeEffectAmount += (targetEdgeAmount - edgeEffectAmount) * effectSmoothing
        renderer.setMetalEffectState(
            bloom: bloomEffectAmount,
            blur: blurEffectAmount,
            pixelate: pixelateEffectAmount,
            edges: edgeEffectAmount,
            pixelBlockSize: 4 + pixelateEffectAmount * 14
        )

        // Update Metal shader overlay flags
        renderer.setOverlayState(
            tintAlpha: model.showBillboardTint ? 0.14 : 0.0,
            rateMapGridAlpha: model.showRateMapOverlay ? 0.9 : 0.0,
            highlightIntensity: model.currentStep == .rendering ? 0.65 : 0.0
        )

        // Throttle SwiftUI telemetry updates (~10 Hz)
        frameCounter += 1
        if frameCounter % 6 == 0 {
            if let deviceEntity = helperRoot?.children.first(where: { $0.components[DeviceAnchorComponent.self] != nil }),
               let transform = deviceEntity.components[DeviceAnchorComponent.self]?.originFromDeviceTransform {
                let p = transform.columns.3
                model.headPositionText = String(format: "(%.2f, %.2f, %.2f)", p.x, p.y, p.z)
            }
            if let proj = renderTarget.components[CameraProjectionBillBoardComponent.self] {
                model.viewpointCount = max(1, proj.cameraMatrices.count)
            }
            model.metalEntityCount = step == .combinedIntroduction ? 7 : 5
        }
    }
}
