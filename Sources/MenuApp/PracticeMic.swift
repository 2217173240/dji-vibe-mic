import MetalKit
import RemoteCore
import SwiftUI

extension MicModel {
    var supportURL: URL {
        let slug = title.dropFirst("DJI ".count).lowercased().replacingOccurrences(of: " ", with: "-")
        return URL(string: ProjectLinks.compatibility.absoluteString + "#user-content-" + slug)!
    }

    @MainActor var support: String {
        switch self {
        case .mini: localized("已支持")
        case .mini2: localized("蓝牙实验支持")
        case .mini2S, .mic, .mic2, .mic3: localized("兼容性待验证")
        }
    }
}

/// The selection belongs to this Practice session. No hardware selection,
/// pairing preference or calibration profile is changed by browsing.
struct ModelSwitcher: View {
    let hub: Hub
    private var model: MicModel { hub.practiceModel }

    private func step(_ offset: Int) {
        let models = MicModel.allCases
        guard let index = models.firstIndex(of: model) else { return }
        let next = models[(index + offset + models.count) % models.count]
        hub.preview(next == hub.detectedModel ? nil : next)
    }

    private func arrow(_ offset: Int) -> some View {
        Button { step(offset) } label: {
            Image(systemName: offset < 0 ? "chevron.left" : "chevron.right")
                .font(.title3.weight(.medium))
                .frame(width: 36, height: 36)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .accessibilityLabel(offset < 0 ? localized("上一款") : localized("下一款"))
        .help(offset < 0 ? localized("上一款") : localized("下一款"))
    }

    private var unknown: Bool {
        hub.previewModel == nil && hub.detectedModel == nil &&
            (hub.link != nil || hub.radioState == .unsupported || hub.radioState == .noReports ||
                (hub.usbAttached && hub.preference != .bluetooth && !hub.paused))
    }

    private var status: String? {
        if hub.physicalPracticePress == .usb { return localized("接收器按键已响应") }
        if hub.physicalPracticePress == .bluetooth { return localized("蓝牙按键已响应") }
        if hub.previewModel != nil { return localized("预览") }
        if hub.requiresReceiverCheck { return localized("请试按配对键") }
        if unknown { return localized("型号未知 · 预览") }
        if hub.link == .usb || (hub.link == nil && hub.usbAttached && hub.radioModel == nil && !hub.paused && hub.preference != .bluetooth) {
            return localized("按接收器预览")
        }
        if hub.detectedModel == nil { return localized("预览") }
        if hub.link == nil { return hub.bluetoothStatus }
        return nil
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                arrow(-1)
                PracticeMic(model: model, count: hub.taps) { hub.tap() }.id(model)
                arrow(1)
            }
            HStack(spacing: 8) {
                Menu {
                    Picker("预览型号", selection: Binding(
                        get: { hub.previewModel }, set: { value in hub.preview(value) }
                    )) {
                        Text("跟随连接").tag(MicModel?.none)
                        Divider()
                        ForEach(MicModel.allCases, id: \.self) { item in
                            Text(verbatim: item.title).tag(Optional(item))
                        }
                    }
                    .pickerStyle(.inline)
                } label: {
                    Text(verbatim: model.title).fontWeight(.medium)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("切换预览不会改变设备连接。")
                if let status {
                    Text(status).foregroundStyle(.secondary).font(.callout)
                }
                Link(destination: unknown ? ProjectLinks.compatibility : model.supportURL) {
                    HStack(spacing: 3) {
                        Text(unknown ? localized("反馈兼容性") : model.support)
                        Image(systemName: "arrow.up.right").imageScale(.small).accessibilityHidden(true)
                    }
                }
                .buttonStyle(.link)
                .font(.callout)
                .help("查看兼容进度或反馈实测结果")
            }
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(minHeight: 24)
        }
    }
}

/// The same accepted down edge drives the model for a radio, USB or screen tap.
/// Nothing here handles shortcuts, owns an audio session or polls a device.
struct PracticeMic: View {
    let model: MicModel
    let count: Int
    let tap: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced

    @ViewState private var entered = false

    var body: some View {
        let minimizeMotion = reduced
        let startTurn = entered
        Button(action: tap) {
            Color.clear
                .frame(width: 240, height: 192)
                .keyframeAnimator(initialValue: 0.0, trigger: count) { base, progress in
                    let amount = count == 0 ? 0 : progress
                    base.overlay {
                        Color.clear.keyframeAnimator(initialValue: 0.0, trigger: startTurn) { _, orbit in
                            let angle = minimizeMotion ? 1.0 : orbit
                            TransmitterView(model: model,
                                pose: PracticePose(turn: angle, pressure: amount, reduced: minimizeMotion))
                        } keyframes: { _ in
                            if minimizeMotion {
                                MoveKeyframe(1)
                            } else {
                                LinearKeyframe(1, duration: 0.78)
                            }
                        }
                        .allowsHitTesting(false)
                    }
                } keyframes: { _ in
                    if count > 0 {
                        CubicKeyframe(1, duration: 0.05)
                        LinearKeyframe(1, duration: 0.05)
                        CubicKeyframe(0, duration: 0.10)
                    } else {
                        MoveKeyframe(0)
                    }
                }
                .contentShape(.rect(cornerRadius: 26).inset(by: 18))
        }
        .buttonStyle(.plain)
        .onAppear { entered = true }
        .accessibilityLabel("试按配对键")
        .accessibilityHint("模拟短按一次配对键。试按不会发出快捷键。")
    }
}

/// Reference positions of the Cycles lighting samples along the orbit.
/// This view redraws only while entering Practice or pressing the cap.
nonisolated struct PracticePose: Equatable {
    static let stops: [Float] = [0, 8, 12, 15, 18, 21, 24, 27, 35]
    static let textures = stops.dropLast().map { "Turn\(Int($0))" } + ["Rest", "Down"]

    let first: Int
    let blend: Float
    let camera: SIMD4<Float>
    let pulse: Float

    init(turn: Double, pressure: Double, reduced: Bool = false) {
        pulse = Float(max(0, min(1, pressure)))
        let press: Float = reduced ? 0 : pulse
        let time = Float(max(0, min(1, turn))) * 35
        func progress(_ frame: Float) -> Float {
            let u = Double(frame) / 35
            return Float(u * u * u * (10 + u * (-15 + 6 * u)))
        }
        if let next = Self.stops.firstIndex(where: { $0 > time }) {
            first = next - 1
            let lo = progress(Self.stops[first])
            let hi = progress(Self.stops[next])
            let angle = progress(time)
            camera = SIMD4(angle, lo, hi, press)
            blend = max(0, min(1, (angle - lo) / (hi - lo)))
        } else {
            first = Self.stops.count - 1
            camera = SIMD4(1, 1, 1, press)
            blend = press
        }
    }
}

extension MicModel {
    nonisolated func assets(in base: URL) -> URL {
        self == .mini ? base : base.appendingPathComponent(rawValue, isDirectory: true)
    }

    // The original Mini exposes its left side. The other studio cameras
    // orbit right, with the button cap moving in the opposite direction.
    nonisolated var lensAndTravel: SIMD2<Float> {
        self == .mini ? SIMD2(-1, 0.512) : SIMD2(1, -0.26)
    }
}

private struct TransmitterView: NSViewRepresentable {
    let model: MicModel
    let pose: PracticePose

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSView, context: Context) -> CGSize? {
        CGSize(width: 240, height: 192)
    }

    func makeNSView(context: Context) -> NSView {
        let folder = Bundle.main.resourceURL?.appendingPathComponent("Practice", isDirectory: true)
        if let folder, let renderer = try? MicView(resources: folder, model: model) { return renderer }
        let fallback = NSImageView()
        fallback.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        fallback.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        fallback.imageScaling = .scaleProportionallyUpOrDown
        fallback.image = folder.flatMap { NSImage(contentsOf: model.assets(in: $0).appendingPathComponent("Rest.png")) }
            ?? NSImage(systemSymbolName: "mic", accessibilityDescription: nil)
        return fallback
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        (nsView as? MicView)?.pose = pose
    }
}

/// The cap moves along its own axis, independently of the housing. No display link.
final class MicView: MTKView {
    private let commands: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let depth: MTLDepthStencilState
    private let vertices: MTLBuffer
    private let maps: [MTLTexture]
    private let rig: SIMD2<Float>
    var pose = PracticePose(turn: 0, pressure: 0) {
        didSet { if oldValue != pose { needsDisplay = true } }
    }

    init(resources base: URL, model: MicModel = .mini) throws {
        let resources = model.assets(in: base)
        rig = model.lensAndTravel
        let data = try Data(contentsOf: resources.appendingPathComponent("Transmitter.mesh"))
        let z = MTLDepthStencilDescriptor()
        z.depthCompareFunction = .less
        z.isDepthWriteEnabled = true
        guard !data.isEmpty, data.count <= 512 * 1024, data.count.isMultiple(of: 24),
            let gpu = MTLCreateSystemDefaultDevice(),
            let queue = gpu.makeCommandQueue(), let depth = gpu.makeDepthStencilState(descriptor: z),
            let buffer = data.withUnsafeBytes({ ptr in
                ptr.baseAddress.flatMap { gpu.makeBuffer(bytes: $0, length: ptr.count) }
            })
        else { throw CocoaError(.fileReadCorruptFile) }
        commands = queue
        self.depth = depth
        vertices = buffer
        let loader = MTKTextureLoader(device: gpu)
        maps = try PracticePose.textures.map { file in
            try loader.newTexture(
                URL: resources.appendingPathComponent(file + ".png"),
                options: [.SRGB: false, .origin: MTKTextureLoader.Origin.topLeft])
        }
        let library = try gpu.makeLibrary(source: Self.program, options: nil)
        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = library.makeFunction(name: "pose")
        desc.fragmentFunction = library.makeFunction(name: "light")
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm
        desc.depthAttachmentPixelFormat = .depth32Float
        desc.rasterSampleCount = 4
        pipeline = try gpu.makeRenderPipelineState(descriptor: desc)
        super.init(frame: .zero, device: gpu)
        isPaused = true
        enableSetNeedsDisplay = true
        depthStencilPixelFormat = .depth32Float
        sampleCount = 4
        layer?.isOpaque = false
        clearColor = MTLClearColorMake(0, 0, 0, 0)
    }

    @available(*, unavailable) required init(coder: NSCoder) { fatalError("Programmatic view") }
    override var isOpaque: Bool { false }

    override func draw(_ rect: NSRect) {
        guard let pass = currentRenderPassDescriptor, let surface = currentDrawable,
            let command = commands.makeCommandBuffer(),
            let encoder = command.makeRenderCommandEncoder(descriptor: pass)
        else { return }
        var lens = pose.camera
        var setup = rig
        var light = SIMD2(pose.blend, pose.pulse)
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depth)
        encoder.setVertexBuffer(vertices, offset: 0, index: 0)
        encoder.setVertexBytes(&lens, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
        encoder.setVertexBytes(&setup, length: MemoryLayout<SIMD2<Float>>.stride, index: 2)
        encoder.setFragmentTexture(maps[pose.first], index: 0)
        encoder.setFragmentTexture(maps[pose.first + 1], index: 1)
        encoder.setFragmentBytes(&light, length: MemoryLayout<SIMD2<Float>>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: vertices.length / 8)
        encoder.endEncoding()
        command.present(surface)
        command.commit()
    }


    // XYZ is the studio mesh in units of 24 mm. W identifies the moving cap.
    // Rotate the lens in object space. Reproject both neighbouring lighting maps
    // onto each triangle, including the newly revealed side of the transmitter.
    private static let program = """
        #include <metal_stdlib>
        using namespace metal;
        struct Point { float4 clip [[position]]; float2 first; float2 second; float cap [[flat]]; };
        float3 project(float3 pos, float u, float side) {
            float yaw = (side*32.20576f*M_PI_F/180.0f) * u;
            float pitch = (15.4f*M_PI_F/180.0f) * u;
            float3 p = pos - float3(0,0.28f,0.57f*u)/24.0f;
            float3 right = float3(cos(yaw),sin(yaw),0);
            float3 eye = float3(sin(yaw)*cos(pitch),-cos(yaw)*cos(pitch),sin(pitch));
            float3 view = float3(dot(p,right),dot(p,cross(eye,right)),dot(p,eye));
            float k = 1.0f - view.z*(18.0f/103.0f);
            float2 xy = (view.xy/k+float2(-side*0.052f,-0.012f)*u)*float2(1,1.25f);
            return float3(xy,0.5f-0.45f*view.z);
        }
        float2 uv(float3 p) { return 0.5f + p.xy*float2(0.5f,-0.5f); }
        vertex Point pose(device const short4 *mesh [[buffer(0)]], constant float4 &lens [[buffer(1)]],
                          constant float2 &rig [[buffer(2)]], uint id [[vertex_id]]) {
            short4 v = mesh[id];
            float3 p = float3(v.xyz)/32767.0f;
            float3 down = p + float3(float(v.w)*(rig.y/24.0f),0,0);
            float3 eye = project(mix(p,down,lens.w),lens.x,rig.x);
            return {float4(eye,1), uv(project(p,lens.y,rig.x)),
                    uv(project(lens.y==1.0f ? down : p,lens.z,rig.x)), float(v.w)};
        }
        fragment half4 light(Point in [[stage_in]], texture2d<half> first [[texture(0)]],
                             texture2d<half> second [[texture(1)]], constant float2 &light [[buffer(0)]]) {
            constexpr sampler s(filter::linear, address::clamp_to_edge);
            half4 a = first.sample(s,in.first), b = second.sample(s,in.second);
            half4 c = mix(a,b,half(light.x));
            c.rgb = mix(c.rgb, half3(0.12h,0.53h,1.0h), half(0.45f*in.cap*light.y));
            return half4(c.rgb*c.a,c.a);
        }
        """
}
