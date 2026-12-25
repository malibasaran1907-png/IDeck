import Foundation

/// Persisted result from a strictly non-JIT pure-interpreter benchmark run on the current device.
public struct InterpreterBenchmarkResult: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let deviceFormFactor: AppleDeviceFormFactor
    public let capabilityTier: DeviceCapabilityTier
    public let executionMode: RuntimeExecutionMode
    public let instructionsExecuted: Int
    public let cpuDurationSeconds: Double
    public let millionOpsPerSecond: Double
    public let softwareRasterFPS: Double
    public let thermalStateBefore: String
    public let thermalStateAfter: String
    public let checksum: UInt32

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        deviceFormFactor: AppleDeviceFormFactor,
        capabilityTier: DeviceCapabilityTier,
        executionMode: RuntimeExecutionMode = .interpreterOnly,
        instructionsExecuted: Int,
        cpuDurationSeconds: Double,
        millionOpsPerSecond: Double,
        softwareRasterFPS: Double,
        thermalStateBefore: String,
        thermalStateAfter: String,
        checksum: UInt32
    ) {
        self.id = id
        self.timestamp = timestamp
        self.deviceFormFactor = deviceFormFactor
        self.capabilityTier = capabilityTier
        self.executionMode = executionMode
        self.instructionsExecuted = instructionsExecuted
        self.cpuDurationSeconds = cpuDurationSeconds
        self.millionOpsPerSecond = millionOpsPerSecond
        self.softwareRasterFPS = softwareRasterFPS
        self.thermalStateBefore = thermalStateBefore
        self.thermalStateAfter = thermalStateAfter
        self.checksum = checksum
    }
}

/// Pure AOT-compiled Swift switch-dispatch bytecode & software-raster benchmark.
///
/// Used to benchmark pure-interpreter headroom separately on baseline devices
/// (e.g., iPhone 13 / A15 Bionic) and higher-performance devices (e.g., iPad Air M5)
/// while strictly upholding `NoJITPolicy` (zero JIT, zero dynamic codegen).
@MainActor
public final class InterpreterBenchmarkService: ObservableObject {
    @Published public private(set) var isRunning: Bool = false
    @Published public private(set) var recentResults: [InterpreterBenchmarkResult] = []
    @Published public private(set) var lastError: String?

    private let storageManager: SandboxStorageManager
    private let performanceService: PerformanceService
    private let policy: NoJITPolicy
    private let historyURL: URL

    public init(
        storageManager: SandboxStorageManager,
        performanceService: PerformanceService,
        policy: NoJITPolicy = .shared
    ) {
        self.storageManager = storageManager
        self.performanceService = performanceService
        self.policy = policy
        self.historyURL = storageManager.metadataDirectory.appendingPathComponent("interpreter_benchmarks.json")
        loadHistory()
    }

    /// Runs a deterministic pure-interpreter benchmark off the main actor.
    @discardableResult
    public func runBenchmark(
        instructionCount: Int = 2_000_000,
        rasterFrames: Int = 30
    ) async -> InterpreterBenchmarkResult? {
        guard !isRunning else { return nil }
        isRunning = true
        lastError = nil
        defer { isRunning = false }

        let descriptor = RuntimeAuditDescriptor(
            identifier: "com.ideck.benchmark.interpreter",
            name: "Pure Interpreter Microbenchmark",
            executionMode: .interpreterOnly,
            requiresJIT: false,
            usesDynamicExecutableMemory: false,
            usesPrivateAPIs: false,
            requiresJailbreak: false,
            downloadsExecutableCode: false,
            allowsSilentJITFallback: false
        )

        do {
            try policy.enforceCompliance(for: descriptor)
        } catch {
            lastError = error.localizedDescription
            return nil
        }

        performanceService.refreshTelemetry()
        let beforeSnapshot = performanceService.telemetry

        let workResult = await Task.detached(priority: .userInitiated) {
            Self.executePureInterpreterWorkload(
                instructionCount: max(10_000, instructionCount),
                rasterFrames: max(1, rasterFrames)
            )
        }.value

        performanceService.refreshTelemetry()
        let afterSnapshot = performanceService.telemetry

        let result = InterpreterBenchmarkResult(
            deviceFormFactor: afterSnapshot.formFactor,
            capabilityTier: afterSnapshot.capabilityTier,
            executionMode: .interpreterOnly,
            instructionsExecuted: workResult.instructionsExecuted,
            cpuDurationSeconds: workResult.cpuDurationSeconds,
            millionOpsPerSecond: workResult.millionOpsPerSecond,
            softwareRasterFPS: workResult.softwareRasterFPS,
            thermalStateBefore: beforeSnapshot.thermalStateDescription,
            thermalStateAfter: afterSnapshot.thermalStateDescription,
            checksum: workResult.checksum
        )

        recentResults.insert(result, at: 0)
        if recentResults.count > 12 {
            recentResults = Array(recentResults.prefix(12))
        }
        saveHistory()
        return result
    }

    public func clearHistory() {
        recentResults = []
        try? FileManager.default.removeItem(at: historyURL)
    }

    private struct WorkloadMetrics: Sendable {
        let instructionsExecuted: Int
        let cpuDurationSeconds: Double
        let millionOpsPerSecond: Double
        let softwareRasterFPS: Double
        let checksum: UInt32
    }

    /// Deterministic switch-based bytecode VM + 320x240 software rasterizer (strictly pure interpreter, no JIT).
    private nonisolated static func executePureInterpreterWorkload(
        instructionCount: Int,
        rasterFrames: Int
    ) -> WorkloadMetrics {
        // 8-opcode virtual instruction stream representing ALU, XOR, rotate, memory load/store, and branch.
        let program: [UInt8] = [0, 1, 2, 3, 4, 5, 6, 7, 1, 3, 5, 2, 4, 0, 6, 7]
        let programMask = program.count - 1

        var regs = [UInt32](repeating: 0x1357_9BDF, count: 8)
        var ram = [UInt32](repeating: 0x0000_0001, count: 1024)
        let ramMask = ram.count - 1
        var pc = 0

        let cpuStart = CFAbsoluteTimeGetCurrent()
        for step in 0..<instructionCount {
            let op = program[pc & programMask]
            let rA = step & 7
            let rB = (step >> 3) & 7
            switch op {
            case 0:
                regs[rA] = regs[rA] &+ regs[rB] &+ 0x9E37_79B9
            case 1:
                regs[rA] ^= (regs[rB] >> 3) | (regs[rB] << 29)
            case 2:
                let addr = Int(regs[rA]) & ramMask
                ram[addr] = regs[rB]
            case 3:
                let addr = Int(regs[rB]) & ramMask
                regs[rA] = regs[rA] &+ ram[addr]
            case 4:
                regs[rA] = regs[rA] &* 1_664_525 &+ 1_013_904_223
            case 5:
                if (regs[rA] & 1) == 0 {
                    pc &+= 1
                }
            case 6:
                regs[rA] = regs[rA] &- (regs[rB] & 0xFFFF)
            default:
                regs[rA] = (regs[rA] << 5) ^ regs[rB]
            }
            pc &+= 1
        }
        let cpuElapsed = max(0.0001, CFAbsoluteTimeGetCurrent() - cpuStart)
        let mops = (Double(instructionCount) / cpuElapsed) / 1_000_000.0

        // Software 320x240 RGBA pixel-buffer fill simulating PPU/VGA scanline blitting.
        let width = 320
        let height = 240
        var framebuffer = [UInt32](repeating: 0, count: width * height)
        let rasterStart = CFAbsoluteTimeGetCurrent()
        var acc: UInt32 = regs[0]
        for frame in 0..<rasterFrames {
            let f = UInt32(frame)
            for idx in 0..<framebuffer.count {
                let pixel = (UInt32(idx) &+ f &* 31) ^ acc
                framebuffer[idx] = pixel
            }
            acc ^= framebuffer[frame % framebuffer.count]
        }
        let rasterElapsed = max(0.0001, CFAbsoluteTimeGetCurrent() - rasterStart)
        let fps = Double(rasterFrames) / rasterElapsed

        let checksum = regs.reduce(acc, ^)
        return WorkloadMetrics(
            instructionsExecuted: instructionCount,
            cpuDurationSeconds: cpuElapsed,
            millionOpsPerSecond: mops,
            softwareRasterFPS: fps,
            checksum: checksum
        )
    }

    private func loadHistory() {
        guard FileManager.default.fileExists(atPath: historyURL.path),
              let data = try? Data(contentsOf: historyURL),
              let decoded = try? JSONDecoder().decode([InterpreterBenchmarkResult].self, from: data) else {
            return
        }
        recentResults = decoded
    }

    private func saveHistory() {
        if let data = try? JSONEncoder().encode(recentResults) {
            try? data.write(to: historyURL, options: [.atomic])
        }
    }
}
