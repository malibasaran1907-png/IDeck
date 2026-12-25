import SwiftUI
import simd
#if canImport(MetalKit)
import MetalKit
#endif

/// Hardware-accelerated Metal ambient gaming backdrop with automatic SwiftUI fallback
/// for low-power mode, thermal throttling, or environments without Metal support.
public struct AmbientMetalBackgroundView: View {
    let palette: iDeckThemePalette
    let useMetal: Bool

    public init(palette: iDeckThemePalette, useMetal: Bool) {
        self.palette = palette
        self.useMetal = useMetal
    }

    public var body: some View {
        ZStack {
            fallbackGradient

            #if canImport(MetalKit)
            if useMetal && MTLCreateSystemDefaultDevice() != nil {
                MetalShaderRepresentable(palette: palette)
                    .allowsHitTesting(false)
            }
            #endif
        }
        .ignoresSafeArea()
    }

    private var fallbackGradient: some View {
        LinearGradient(
            colors: [
                palette.background,
                palette.surface.opacity(0.85),
                palette.background
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

#if canImport(MetalKit) && canImport(UIKit)
private struct AmbientUniforms {
    var timeAndResolution: SIMD4<Float>
    var primaryColor: SIMD4<Float>
    var accentColor: SIMD4<Float>
    var baseColor: SIMD4<Float>
}

private struct MetalShaderRepresentable: UIViewRepresentable {
    let palette: iDeckThemePalette

    func makeCoordinator() -> Renderer {
        Renderer(palette: palette)
    }

    func makeUIView(context: Context) -> MTKView {
        let mtkView = MTKView()
        mtkView.device = MTLCreateSystemDefaultDevice()
        mtkView.clearColor = MTLClearColor(red: 0.04, green: 0.06, blue: 0.10, alpha: 1.0)
        mtkView.colorPixelFormat = .bgra8Unorm
        mtkView.preferredFramesPerSecond = 30
        mtkView.isPaused = false
        mtkView.enableSetNeedsDisplay = false
        mtkView.framebufferOnly = true
        mtkView.delegate = context.coordinator
        context.coordinator.configure(device: mtkView.device, pixelFormat: mtkView.colorPixelFormat)
        return mtkView
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        context.coordinator.palette = palette
    }

    final class Renderer: NSObject, MTKViewDelegate {
        var palette: iDeckThemePalette
        private var commandQueue: MTLCommandQueue?
        private var pipelineState: MTLRenderPipelineState?
        private var startTime: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()

        init(palette: iDeckThemePalette) {
            self.palette = palette
            super.init()
        }

        func configure(device: MTLDevice?, pixelFormat: MTLPixelFormat) {
            guard let device else { return }
            commandQueue = device.makeCommandQueue()

            guard let library = device.makeDefaultLibrary(),
                  let vertexFunc = library.makeFunction(name: "ambientGamingVertex"),
                  let fragmentFunc = library.makeFunction(name: "ambientGamingFragment") else {
                return
            }

            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = vertexFunc
            descriptor.fragmentFunction = fragmentFunc
            descriptor.colorAttachments[0].pixelFormat = pixelFormat

            pipelineState = try? device.makeRenderPipelineState(descriptor: descriptor)
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let pipelineState,
                  let commandQueue,
                  let renderPassDescriptor = view.currentRenderPassDescriptor,
                  let drawable = view.currentDrawable,
                  let commandBuffer = commandQueue.makeCommandBuffer(),
                  let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) else {
                return
            }

            let elapsed = Float(CFAbsoluteTimeGetCurrent() - startTime)
            var uniforms = AmbientUniforms(
                timeAndResolution: SIMD4<Float>(elapsed, Float(view.drawableSize.width), Float(view.drawableSize.height), 0),
                primaryColor: SIMD4<Float>(palette.metalPrimary, 1.0),
                accentColor: SIMD4<Float>(palette.metalAccent, 1.0),
                baseColor: SIMD4<Float>(palette.metalBase, 1.0)
            )

            encoder.setRenderPipelineState(pipelineState)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<AmbientUniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()

            commandBuffer.present(drawable)
            commandBuffer.commit()
        }
    }
}
#endif
