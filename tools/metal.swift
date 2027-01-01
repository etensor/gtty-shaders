// Draws each compiled shader once on the GPU, just after the cursor has jumped along row 5
// of an empty terminal, and counts the pixels it lit above and below that row.
import Foundation
import Metal

let width = 800, height = 400, cell = (w: 10, h: 20), row = 5
// Things that must stay under the cursor whichever way y points.
let onlyBelow: Set = ["cursor_rain", "resonance"]
// Things that only show once the cursor has been still for a while.
let atRest: Set = ["cursor_idle", "cursor_aurora"]

let device = MTLCreateSystemDefaultDevice()!
let queue = device.makeCommandQueue()!
print("GPU: \(device.name)")

// The same triangle as Ghostty's full_screen_vertex.
let vertex = try device.makeLibrary(source: """
    #include <metal_stdlib>
    vertex float4 screen(uint id [[vertex_id]]) {
        return float4(id == 2 ? 3.0 : -1.0, id == 0 ? -3.0 : 1.0, 1.0, 1.0);
    }
    """, options: nil).makeFunction(name: "screen")!

func texture(_ usage: MTLTextureUsage) -> MTLTexture {
    let d = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: .rgba8Unorm_srgb, width: width, height: height, mipmapped: false)
    d.usage = usage
    d.storageMode = .shared
    return device.makeTexture(descriptor: d)!
}

let paper: [UInt8] = [13, 16, 23, 255]
let everything = MTLRegionMake2D(0, 0, width, height)
let source = texture(.shaderRead), target = texture(.renderTarget)
source.replace(region: everything, mipmapLevel: 0,
               withBytes: Array(repeating: paper, count: width * height).flatMap { $0 }, bytesPerRow: width * 4)

// Offsets are the std140 layout of the block in prelude.inc.
var globals = [UInt8](repeating: 0, count: 4496)
func put<T>(_ offset: Int, _ values: T...) {
    values.withUnsafeBytes { globals.replaceSubrange(offset..<offset + $0.count, with: $0) }
}
let bottom = Float((row + 1) * cell.h)  // y points down here, so the cursor reports its bottom edge
put(0, Float(width), Float(height), 1)
put(208, Float(600), bottom, Float(cell.w), Float(cell.h))
put(224, Float(100), bottom, Float(cell.w), Float(cell.h))
put(240, Float(0.95), 0.7, 0.2, 1)
put(280, Int32(1))
put(284, Float(40))
put(292, Int32(1))
for i in 0..<256 { put(304 + 16 * i, Float(0.4), 0.8, 0.5) }
put(4400, Float(13) / 255, Float(16) / 255, Float(23) / 255)
put(4432, Float(0.95), 0.7, 0.2)

var failed = false
for path in CommandLine.arguments.dropFirst() {
    let name = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
    put(12, Float(atRest.contains(name) ? 43 : 40.3))  // the cursor moved at 40
    let code = try String(contentsOfFile: path, encoding: .utf8)
    let pipeline = MTLRenderPipelineDescriptor()
    pipeline.vertexFunction = vertex
    pipeline.fragmentFunction = try device.makeLibrary(source: code, options: nil).makeFunction(name: "main0")
    pipeline.colorAttachments[0].pixelFormat = target.pixelFormat
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = target
    pass.colorAttachments[0].loadAction = .clear
    pass.colorAttachments[0].storeAction = .store

    let commands = queue.makeCommandBuffer()!
    let encoder = commands.makeRenderCommandEncoder(descriptor: pass)!
    encoder.setRenderPipelineState(try device.makeRenderPipelineState(descriptor: pipeline))
    encoder.setFragmentBuffer(device.makeBuffer(bytes: globals, length: globals.count), offset: 0, index: 1)
    encoder.setFragmentTexture(source, index: 0)
    let sampler = MTLSamplerDescriptor()
    sampler.minFilter = .linear
    sampler.magFilter = .linear
    encoder.setFragmentSamplerState(device.makeSamplerState(descriptor: sampler), index: 0)
    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    encoder.endEncoding()
    commands.commit()
    commands.waitUntilCompleted()

    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    target.getBytes(&pixels, bytesPerRow: width * 4, from: everything, mipmapLevel: 0)
    var above = 0, below = 0
    for y in 0..<height {
        for x in 0..<width where (0..<3).contains(where: { abs(Int(pixels[(y * width + x) * 4 + $0]) - Int(paper[$0])) > 6 }) {
            if y < row * cell.h { above += 1 } else { below += 1 }
        }
    }
    let ok = commands.error == nil && above + below > 0 && !(onlyBelow.contains(name) && above > 0)
    failed = failed || !ok
    print("\(ok ? "ok  " : "FAIL")  \(name): \(above) lit above the cursor, \(below) below")
}
exit(failed ? 1 : 0)
