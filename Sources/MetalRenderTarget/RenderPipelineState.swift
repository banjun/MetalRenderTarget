import Metal

public extension MTLDevice {
    nonisolated func makeRenderPipelineState(vertexFunction: any MTLFunction, fragmentFunction: any MTLFunction, pixelFormat: MTLPixelFormat, blending: RenderingTargetComponent.Blending, depthPixelFormat: MTLPixelFormat? = nil) throws -> any MTLRenderPipelineState {
        let d = MTLRenderPipelineDescriptor()
        d.inputPrimitiveTopology = .triangle
        d.vertexFunction = vertexFunction
        d.fragmentFunction = fragmentFunction
        d.colorAttachments[0].pixelFormat = pixelFormat
        if supportsVertexAmplificationCount(2) {
            d.maxVertexAmplificationCount = 2
        }
        switch blending {
        case .over:
            d.colorAttachments[0].isBlendingEnabled = true
            d.colorAttachments[0].rgbBlendOperation = .add
            d.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
            d.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
            d.colorAttachments[0].alphaBlendOperation = .add
            d.colorAttachments[0].sourceAlphaBlendFactor = .one
            d.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        case .preMultiplied:
            d.colorAttachments[0].isBlendingEnabled = true
            d.colorAttachments[0].rgbBlendOperation = .add
            d.colorAttachments[0].sourceRGBBlendFactor = .one
            d.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
            d.colorAttachments[0].alphaBlendOperation = .add
            d.colorAttachments[0].sourceAlphaBlendFactor = .one
            d.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
#if !targetEnvironment(simulator)
        case .preMultipliedFrontToBack:
            // Simulator: Error Domain=CompilerError Code=2 "reading from a rendertarget is not supported
            // related to the [[color(0)]] arg at the fragment shader
            d.colorAttachments[0].isBlendingEnabled = true
            d.colorAttachments[0].rgbBlendOperation = .add
            d.colorAttachments[0].sourceRGBBlendFactor = .oneMinusDestinationAlpha
            d.colorAttachments[0].destinationRGBBlendFactor = .one
            d.colorAttachments[0].alphaBlendOperation = .add
            d.colorAttachments[0].sourceAlphaBlendFactor = .oneMinusDestinationAlpha
            d.colorAttachments[0].destinationAlphaBlendFactor = .one
#endif
        }
        // -
        d.depthAttachmentPixelFormat = depthPixelFormat ?? .invalid
        // d.maxVertexAmplificationCount = device.supportsVertexAmplificationCount(2) ? 2 : 1
        return try makeRenderPipelineState(descriptor: d)
    }
}
