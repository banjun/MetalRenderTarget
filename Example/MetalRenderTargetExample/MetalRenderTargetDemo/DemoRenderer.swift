import Foundation
import Metal
import MetalRenderTarget
import os
import RealityKit
import simd

struct DemoVisualComponent: Component {
    enum MeshKind {
        case crystal
        case torus
        case satellite
        case floorRing
        case replicaSphere
        case replicaBox
    }

    var meshKind: MeshKind
    var baseColor: SIMD4<Float>
    var accentColor: SIMD4<Float>

    init(meshKind: MeshKind, baseColor: SIMD4<Float>, accentColor: SIMD4<Float>) {
        self.meshKind = meshKind
        self.baseColor = baseColor
        self.accentColor = accentColor
    }
}

nonisolated final class DemoRenderer: @unchecked Sendable, RenderingSystemRenderer {
    struct Vertex {
        var position: SIMD4<Float>
        var normal: SIMD4<Float>
        var uvAndPad: SIMD4<Float>
    }

    struct CameraUniforms {
        var projections: (simd_float4x4, simd_float4x4)
        var viewMatrices: (simd_float4x4, simd_float4x4)
        var satelliteCenters: (SIMD4<Float>, SIMD4<Float>)
        var satelliteWorldFromModels: (simd_float4x4, simd_float4x4)
        var satelliteModelsFromWorld: (simd_float4x4, simd_float4x4)
        var time: Float
        var tintAlpha: Float
        var rateMapGridAlpha: Float
        var highlightIntensity: Float
    }

    struct InstanceUniforms {
        var worldFromModel: simd_float4x4
        var baseColor: SIMD4<Float>
        var accentColor: SIMD4<Float>
        var style: Int32
        var pad0: Int32 = 0
        var pad1: Int32 = 0
        var pad2: Int32 = 0
    }

    struct OverlayState: Sendable {
        var tintAlpha: Float = 0
        var rateMapGridAlpha: Float = 0
        var highlightIntensity: Float = 0
        var bloomAmount: Float = 0
        var blurAmount: Float = 0
        var pixelateAmount: Float = 0
        var edgeAmount: Float = 0
        var pixelBlockSize: Float = 4
    }

    struct PostProcessingUniforms {
        var amounts: SIMD4<Float>
        var pixelBlockSize: Float
        var padding0: Float = 0
        var padding1: Float = 0
        var padding2: Float = 0
    }

    let device: any MTLDevice
    let vertexFunction: any MTLFunction
    let fragmentFunction: any MTLFunction

    private let crystalBuffer: any MTLBuffer
    private let crystalVertexCount: Int
    private let torusBuffer: any MTLBuffer
    private let torusVertexCount: Int
    private let satelliteBuffer: any MTLBuffer
    private let satelliteVertexCount: Int
    private let quadBuffer: any MTLBuffer
    private let replicaSphereBuffer: any MTLBuffer
    private let replicaSphereVertexCount: Int
    private let replicaBoxBuffer: any MTLBuffer
    private let replicaBoxVertexCount: Int
    private let cameraUniformBuffer: any MTLBuffer
    private let postProcessingPipeline: any MTLComputePipelineState
    private var postProcessingTexture: (any MTLTexture)?

    private let startDate = Date()
    private let stateLock = OSAllocatedUnfairLock(initialState: OverlayState())

    init() {
        let device = MTLCreateSystemDefaultDevice()!
        let library = device.makeDefaultLibrary()!
        self.device = device
        self.vertexFunction = library.makeFunction(name: "demoVertex")!
        self.fragmentFunction = library.makeFunction(name: "demoFragment")!
        self.postProcessingPipeline = try! device.makeComputePipelineState(
            function: library.makeFunction(name: "demoPostProcess")!
        )

        let crystalVertices = Self.makeCrystalVertices(radius: 0.14)
        self.crystalVertexCount = crystalVertices.count
        self.crystalBuffer = device.makeBuffer(
            bytes: crystalVertices,
            length: MemoryLayout<Vertex>.stride * crystalVertices.count,
            options: .storageModeShared
        )!

        let torusVertices = Self.makeTorusVertices(majorRadius: 0.25, minorRadius: 0.026, majorSegments: 48, minorSegments: 16)
        self.torusVertexCount = torusVertices.count
        self.torusBuffer = device.makeBuffer(
            bytes: torusVertices,
            length: MemoryLayout<Vertex>.stride * torusVertices.count,
            options: .storageModeShared
        )!

        let satelliteVertices = Self.makeCrystalVertices(radius: 0.055)
        self.satelliteVertexCount = satelliteVertices.count
        self.satelliteBuffer = device.makeBuffer(
            bytes: satelliteVertices,
            length: MemoryLayout<Vertex>.stride * satelliteVertices.count,
            options: .storageModeShared
        )!

        let replicaSphereVertices = Self.makeSphereVertices(radius: 0.075, latitudeSegments: 18, longitudeSegments: 28)
        self.replicaSphereVertexCount = replicaSphereVertices.count
        self.replicaSphereBuffer = device.makeBuffer(
            bytes: replicaSphereVertices,
            length: MemoryLayout<Vertex>.stride * replicaSphereVertices.count,
            options: .storageModeShared
        )!

        let replicaBoxVertices = Self.makeRoundedBoxVertices(size: 0.13, cornerRadius: 0.02, segments: 5)
        self.replicaBoxVertexCount = replicaBoxVertices.count
        self.replicaBoxBuffer = device.makeBuffer(
            bytes: replicaBoxVertices,
            length: MemoryLayout<Vertex>.stride * replicaBoxVertices.count,
            options: .storageModeShared
        )!

        let quadVertices = Self.makeUnitQuadVertices()
        self.quadBuffer = device.makeBuffer(
            bytes: quadVertices,
            length: MemoryLayout<Vertex>.stride * quadVertices.count,
            options: .storageModeShared
        )!

        self.cameraUniformBuffer = device.makeBuffer(
            length: MemoryLayout<CameraUniforms>.stride,
            options: .storageModeShared
        )!
    }

    func setOverlayState(tintAlpha: Float, rateMapGridAlpha: Float, highlightIntensity: Float) {
        stateLock.withLock { state in
            state.tintAlpha = tintAlpha
            state.rateMapGridAlpha = rateMapGridAlpha
            state.highlightIntensity = highlightIntensity
        }
    }

    func setMetalEffectState(bloom: Float, blur: Float, pixelate: Float, edges: Float, pixelBlockSize: Float) {
        stateLock.withLock { state in
            state.bloomAmount = bloom
            state.blurAmount = blur
            state.pixelateAmount = pixelate
            state.edgeAmount = edges
            state.pixelBlockSize = pixelBlockSize
        }
    }

    func postProcessingRenderTexture(matching outputTexture: any MTLTexture) -> (any MTLTexture)? {
        let overlay = stateLock.withLock { $0 }
        guard overlay.bloomAmount + overlay.blurAmount + overlay.pixelateAmount + overlay.edgeAmount > 0.002 else {
            return nil
        }

        if let texture = postProcessingTexture,
           texture.width == outputTexture.width,
           texture.height == outputTexture.height,
           texture.arrayLength == outputTexture.arrayLength,
           texture.pixelFormat == outputTexture.pixelFormat {
            return texture
        }

        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: outputTexture.pixelFormat,
            width: outputTexture.width,
            height: outputTexture.height,
            mipmapped: false
        )
        descriptor.textureType = outputTexture.textureType
        descriptor.arrayLength = outputTexture.arrayLength
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .private
        postProcessingTexture = device.makeTexture(descriptor: descriptor)
        return postProcessingTexture
    }

    func encodePostProcessing(
        in commandBuffer: any MTLCommandBuffer,
        sourceTexture: any MTLTexture,
        destinationTexture: any MTLTexture
    ) {
        let overlay = stateLock.withLock { $0 }
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return }
        var uniforms = PostProcessingUniforms(
            amounts: [overlay.bloomAmount, overlay.blurAmount, overlay.pixelateAmount, overlay.edgeAmount],
            pixelBlockSize: overlay.pixelBlockSize
        )
        encoder.setComputePipelineState(postProcessingPipeline)
        encoder.setTexture(sourceTexture, index: 0)
        encoder.setTexture(destinationTexture, index: 1)
        encoder.setBytes(&uniforms, length: MemoryLayout<PostProcessingUniforms>.stride, index: 0)
        let threads = MTLSize(width: 16, height: 16, depth: 1)
        let groups = MTLSize(
            width: (destinationTexture.width + threads.width - 1) / threads.width,
            height: (destinationTexture.height + threads.height - 1) / threads.height,
            depth: destinationTexture.arrayLength
        )
        encoder.dispatchThreadgroups(groups, threadsPerThreadgroup: threads)
        encoder.endEncoding()
    }

    func encode(
        entities: [Entity],
        encoder: any MTLRenderCommandEncoder,
        in commandBuffer: any MTLCommandBuffer,
        cameraProjections: [simd_float4x4],
        viewMatrices: [simd_float4x4]
    ) {
        let overlay = stateLock.withLock { $0 }
        let elapsed = Float(Date().timeIntervalSince(startDate))
        let satelliteData = MainActor.assumeIsolated { () -> (
            centers: (SIMD4<Float>, SIMD4<Float>),
            worldFromModels: (simd_float4x4, simd_float4x4),
            modelsFromWorld: (simd_float4x4, simd_float4x4)
        ) in
            var centers: [SIMD4<Float>] = []
            var worldFromModels: [simd_float4x4] = []
            var modelsFromWorld: [simd_float4x4] = []
            for entity in entities {
                guard let visual = entity.components[DemoVisualComponent.self],
                      case .satellite = visual.meshKind else { continue }
                let worldFromModel = entity.transformMatrix(relativeTo: nil)
                let position = worldFromModel.columns.3
                centers.append(SIMD4<Float>(position.x, position.y, position.z, 1))
                worldFromModels.append(worldFromModel)
                modelsFromWorld.append(worldFromModel.inverse)
            }
            return (
                centers: (centers.first ?? .zero, centers.count > 1 ? centers[1] : .zero),
                worldFromModels: (worldFromModels.first ?? matrix_identity_float4x4, worldFromModels.count > 1 ? worldFromModels[1] : matrix_identity_float4x4),
                modelsFromWorld: (modelsFromWorld.first ?? matrix_identity_float4x4, modelsFromWorld.count > 1 ? modelsFromWorld[1] : matrix_identity_float4x4)
            )
        }

        var cameraUniforms = CameraUniforms(
            projections: (
                cameraProjections.first ?? matrix_identity_float4x4,
                cameraProjections.count > 1 ? cameraProjections[1] : (cameraProjections.first ?? matrix_identity_float4x4)
            ),
            viewMatrices: (
                viewMatrices.first ?? matrix_identity_float4x4,
                viewMatrices.count > 1 ? viewMatrices[1] : (viewMatrices.first ?? matrix_identity_float4x4)
            ),
            satelliteCenters: satelliteData.centers,
            satelliteWorldFromModels: satelliteData.worldFromModels,
            satelliteModelsFromWorld: satelliteData.modelsFromWorld,
            time: elapsed,
            tintAlpha: overlay.tintAlpha,
            rateMapGridAlpha: overlay.rateMapGridAlpha,
            highlightIntensity: overlay.highlightIntensity
        )
        cameraUniformBuffer.contents().copyMemory(from: &cameraUniforms, byteCount: MemoryLayout<CameraUniforms>.stride)

        encoder.setVertexBuffer(cameraUniformBuffer, offset: 0, index: 1)
        encoder.setFragmentBuffer(cameraUniformBuffer, offset: 0, index: 1)

        let viewCount = max(1, cameraProjections.count)

        if overlay.tintAlpha > 0.001 || overlay.rateMapGridAlpha > 0.001 {
            var overlayInstance = InstanceUniforms(
                worldFromModel: matrix_identity_float4x4,
                baseColor: .zero,
                accentColor: .zero,
                style: 99
            )
            encoder.setVertexBuffer(quadBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&overlayInstance, length: MemoryLayout<InstanceUniforms>.stride, index: 2)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: viewCount)
        }

        MainActor.assumeIsolated {
            for entity in entities {
                guard let visual = entity.components[DemoVisualComponent.self] else { continue }
                let worldFromModel = entity.transformMatrix(relativeTo: nil)

                let buffer: any MTLBuffer
                let vertexCount: Int
                let style: Int32

                switch visual.meshKind {
                case .crystal:
                    buffer = crystalBuffer
                    vertexCount = crystalVertexCount
                    style = 0
                case .torus:
                    buffer = torusBuffer
                    vertexCount = torusVertexCount
                    style = 1
                case .satellite:
                    buffer = satelliteBuffer
                    vertexCount = satelliteVertexCount
                    style = 2
                case .floorRing:
                    buffer = quadBuffer
                    vertexCount = 6
                    style = 3
                case .replicaSphere:
                    buffer = replicaSphereBuffer
                    vertexCount = replicaSphereVertexCount
                    style = 4
                case .replicaBox:
                    buffer = replicaBoxBuffer
                    vertexCount = replicaBoxVertexCount
                    style = 5
                }

                var instanceUniforms = InstanceUniforms(
                    worldFromModel: worldFromModel,
                    baseColor: visual.baseColor,
                    accentColor: visual.accentColor,
                    style: style
                )
                encoder.setVertexBuffer(buffer, offset: 0, index: 0)
                encoder.setVertexBytes(&instanceUniforms, length: MemoryLayout<InstanceUniforms>.stride, index: 2)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: vertexCount, instanceCount: viewCount)
            }
        }
    }

    // MARK: - Procedural Mesh Builders

    private static func makeUnitQuadVertices() -> [Vertex] {
        let positions: [SIMD3<Float>] = [
            [-0.45, 0, -0.45], [0.45, 0, -0.45], [-0.45, 0, 0.45],
            [-0.45, 0, 0.45], [0.45, 0, -0.45], [0.45, 0, 0.45]
        ]
        let uvs: [SIMD2<Float>] = [
            [0, 0], [1, 0], [0, 1],
            [0, 1], [1, 0], [1, 1]
        ]
        return zip(positions, uvs).map { pos, uv in
            Vertex(position: [pos.x, pos.y, pos.z, 1], normal: [0, 1, 0, 0], uvAndPad: [uv.x, uv.y, 0, 0])
        }
    }

    private static func makeCrystalVertices(radius: Float) -> [Vertex] {
        let top = SIMD3<Float>(0, radius * 1.45, 0)
        let bottom = SIMD3<Float>(0, -radius * 1.45, 0)
        let ringCount = 6
        let ring: [SIMD3<Float>] = (0..<ringCount).map { i in
            let angle = Float(i) * (2.0 * .pi / Float(ringCount))
            return SIMD3<Float>(cos(angle) * radius, 0, sin(angle) * radius)
        }

        var vertices: [Vertex] = []
        for i in 0..<ringCount {
            let next = (i + 1) % ringCount
            let a = ring[i]
            let b = ring[next]

            let nUp = normalize(cross(b - top, a - top))
            vertices.append(Vertex(position: [top.x, top.y, top.z, 1], normal: [nUp.x, nUp.y, nUp.z, 0], uvAndPad: [0.5, 1, 0, 0]))
            vertices.append(Vertex(position: [b.x, b.y, b.z, 1], normal: [nUp.x, nUp.y, nUp.z, 0], uvAndPad: [1, 0.5, 0, 0]))
            vertices.append(Vertex(position: [a.x, a.y, a.z, 1], normal: [nUp.x, nUp.y, nUp.z, 0], uvAndPad: [0, 0.5, 0, 0]))

            let nDown = normalize(cross(a - bottom, b - bottom))
            vertices.append(Vertex(position: [bottom.x, bottom.y, bottom.z, 1], normal: [nDown.x, nDown.y, nDown.z, 0], uvAndPad: [0.5, 0, 0, 0]))
            vertices.append(Vertex(position: [a.x, a.y, a.z, 1], normal: [nDown.x, nDown.y, nDown.z, 0], uvAndPad: [0, 0.5, 0, 0]))
            vertices.append(Vertex(position: [b.x, b.y, b.z, 1], normal: [nDown.x, nDown.y, nDown.z, 0], uvAndPad: [1, 0.5, 0, 0]))
        }
        return vertices
    }

    private static func makeSphereVertices(
        radius: Float,
        latitudeSegments: Int,
        longitudeSegments: Int
    ) -> [Vertex] {
        func vertex(latitude: Int, longitude: Int) -> Vertex {
            let theta = Float(latitude) / Float(latitudeSegments) * .pi
            let phi = Float(longitude) / Float(longitudeSegments) * 2 * .pi
            let normal = SIMD3<Float>(
                sin(theta) * cos(phi),
                cos(theta),
                sin(theta) * sin(phi)
            )
            return Vertex(
                position: [normal.x * radius, normal.y * radius, normal.z * radius, 1],
                normal: [normal.x, normal.y, normal.z, 0],
                uvAndPad: [
                    Float(longitude) / Float(longitudeSegments),
                    Float(latitude) / Float(latitudeSegments),
                    0,
                    0
                ]
            )
        }

        var vertices: [Vertex] = []
        vertices.reserveCapacity(latitudeSegments * longitudeSegments * 6)
        for latitude in 0..<latitudeSegments {
            for longitude in 0..<longitudeSegments {
                let a = vertex(latitude: latitude, longitude: longitude)
                let b = vertex(latitude: latitude + 1, longitude: longitude)
                let c = vertex(latitude: latitude, longitude: longitude + 1)
                let d = vertex(latitude: latitude + 1, longitude: longitude + 1)
                vertices.append(contentsOf: [a, c, b, c, d, b])
            }
        }
        return vertices
    }

    private static func makeRoundedBoxVertices(
        size: Float,
        cornerRadius: Float,
        segments: Int
    ) -> [Vertex] {
        let halfSize = size / 2
        let innerHalfSize = halfSize - cornerRadius
        let faces: [(normal: SIMD3<Float>, u: SIMD3<Float>, v: SIMD3<Float>)] = [
            ([0, 0, 1], [1, 0, 0], [0, 1, 0]),
            ([0, 0, -1], [-1, 0, 0], [0, 1, 0]),
            ([1, 0, 0], [0, 0, -1], [0, 1, 0]),
            ([-1, 0, 0], [0, 0, 1], [0, 1, 0]),
            ([0, 1, 0], [1, 0, 0], [0, 0, -1]),
            ([0, -1, 0], [1, 0, 0], [0, 0, 1])
        ]

        var vertices: [Vertex] = []
        vertices.reserveCapacity(faces.count * segments * segments * 6)

        for face in faces {
            var grid: [Vertex] = []
            grid.reserveCapacity((segments + 1) * (segments + 1))
            for y in 0...segments {
                for x in 0...segments {
                    let u = Float(x) / Float(segments) * size - halfSize
                    let v = Float(y) / Float(segments) * size - halfSize
                    let surfacePoint = face.normal * halfSize + face.u * u + face.v * v
                    let corePoint = SIMD3<Float>(
                        min(max(surfacePoint.x, -innerHalfSize), innerHalfSize),
                        min(max(surfacePoint.y, -innerHalfSize), innerHalfSize),
                        min(max(surfacePoint.z, -innerHalfSize), innerHalfSize)
                    )
                    let offset = surfacePoint - corePoint
                    let normal = simd_length_squared(offset) > 0.000001
                        ? simd_normalize(offset)
                        : face.normal
                    let position = corePoint + normal * cornerRadius
                    grid.append(Vertex(
                        position: [position.x, position.y, position.z, 1],
                        normal: [normal.x, normal.y, normal.z, 0],
                        uvAndPad: [Float(x) / Float(segments), Float(y) / Float(segments), 0, 0]
                    ))
                }
            }

            let rowSize = segments + 1
            for y in 0..<segments {
                for x in 0..<segments {
                    let a = y * rowSize + x
                    let b = a + 1
                    let c = a + rowSize
                    let d = c + 1
                    vertices.append(contentsOf: [grid[a], grid[b], grid[c], grid[b], grid[d], grid[c]])
                }
            }
        }
        return vertices
    }

    private static func makeTorusVertices(
        majorRadius: Float,
        minorRadius: Float,
        majorSegments: Int,
        minorSegments: Int
    ) -> [Vertex] {
        func vertexAt(i: Int, j: Int) -> Vertex {
            let u = Float(i) / Float(majorSegments)
            let v = Float(j) / Float(minorSegments)
            let theta = u * 2.0 * .pi
            let phi = v * 2.0 * .pi

            let cosTheta = cos(theta)
            let sinTheta = sin(theta)
            let cosPhi = cos(phi)
            let sinPhi = sin(phi)

            let r = majorRadius + minorRadius * cosPhi
            let pos = SIMD3<Float>(r * cosTheta, minorRadius * sinPhi, r * sinTheta)
            let normal = normalize(SIMD3<Float>(cosPhi * cosTheta, sinPhi, cosPhi * sinTheta))
            return Vertex(
                position: [pos.x, pos.y, pos.z, 1],
                normal: [normal.x, normal.y, normal.z, 0],
                uvAndPad: [u, v, 0, 0]
            )
        }

        var vertices: [Vertex] = []
        vertices.reserveCapacity(majorSegments * minorSegments * 6)
        for i in 0..<majorSegments {
            for j in 0..<minorSegments {
                let v00 = vertexAt(i: i, j: j)
                let v10 = vertexAt(i: i + 1, j: j)
                let v01 = vertexAt(i: i, j: j + 1)
                let v11 = vertexAt(i: i + 1, j: j + 1)
                vertices.append(contentsOf: [v00, v10, v01, v01, v10, v11])
            }
        }
        return vertices
    }
}
