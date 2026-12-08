import Foundation
import Metal
import MetalKit

/// Draws textured rectangles of an image onto the screen. The shaders are
/// compiled from source when it starts, so building needs no Xcode.
final class Renderer {
    struct Quad {
        var rect: SIMD4<Float>      // x, y, width, height in full-resolution image pixels
        var uv: SIMD4<Float>        // u, v, width, height in the texture
        var center: SIMD2<Float>    // the image pixel at the centre of the screen
        var viewport: SIMD2<Float>  // the screen in pixels
        var zoom: Float             // image pixels per screen pixel
        var alpha: Float
    }

    let device: MTLDevice
    let queue: MTLCommandQueue
    let pipeline: MTLRenderPipelineState
    let blendPipeline: MTLRenderPipelineState
    let sampler: MTLSamplerState

    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct Quad { float4 rect; float4 uv; float2 center; float2 viewport; float zoom; float alpha; };
    struct VOut { float4 position [[position]]; float2 uv; float alpha; };

    vertex VOut quadVertex(uint vid [[vertex_id]], constant Quad& q [[buffer(0)]]) {
        float2 corner = float2(vid & 1, vid >> 1);
        float2 p = q.rect.xy + corner * q.rect.zw;
        float2 ndc = (p - q.center) / q.zoom / (q.viewport * 0.5);
        VOut o;
        o.position = float4(ndc.x, -ndc.y, 0, 1);
        o.uv = q.uv.xy + corner * q.uv.zw;
        o.alpha = q.alpha;
        return o;
    }

    fragment float4 quadFragment(VOut in [[stage_in]], texture2d<float> tex [[texture(0)]],
                                 sampler s [[sampler(0)]]) {
        return float4(tex.sample(s, in.uv).rgb, in.alpha);
    }
    """

    init(device: MTLDevice, pixelFormat: MTLPixelFormat) throws {
        self.device = device
        queue = device.makeCommandQueue()!
        let library = try device.makeLibrary(source: Renderer.source, options: nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "quadVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "quadFragment")
        descriptor.colorAttachments[0].pixelFormat = pixelFormat
        pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
        let blend = descriptor.colorAttachments[0]!
        blend.isBlendingEnabled = true
        blend.sourceRGBBlendFactor = .sourceAlpha
        blend.destinationRGBBlendFactor = .oneMinusSourceAlpha
        blend.sourceAlphaBlendFactor = .one
        blend.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        blendPipeline = try device.makeRenderPipelineState(descriptor: descriptor)
        let s = MTLSamplerDescriptor()
        s.minFilter = .linear
        s.magFilter = .linear
        s.mipFilter = .linear
        s.sAddressMode = .clampToEdge
        s.tAddressMode = .clampToEdge
        sampler = device.makeSamplerState(descriptor: s)!
    }

    func draw(_ texture: MTLTexture, quad: Quad, blended: Bool, in encoder: MTLRenderCommandEncoder) {
        var q = quad
        encoder.setRenderPipelineState(blended ? blendPipeline : pipeline)
        encoder.setVertexBytes(&q, length: MemoryLayout<Quad>.stride, index: 0)
        encoder.setFragmentTexture(texture, index: 0)
        encoder.setFragmentSamplerState(sampler, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
    }
}
