import Foundation
import SpriteKit
#if canImport(UIKit)
import UIKit
#endif

/// Original ahead-of-time compiled 2D SpriteKit platformer demonstrating iDeck's
/// native AOT runtime, hardware controller input, touch controls, pause lifecycle,
/// collectibles, score counter, and clean post-session resource teardown.
public final class iDeckDemoScene: SKScene {
    private enum PhysicsCategory {
        static let player: UInt32 = 1 << 0
        static let platform: UInt32 = 1 << 1
        static let collectible: UInt32 = 1 << 2
    }

    private weak var demoState: iDeckDemoState?
    private weak var controllerService: ControllerService?
    private let particleMultiplier: Double

    private var playerNode: SKNode?
    private var playerBody: SKPhysicsBody?
    private var movingPlatform: SKShapeNode?
    private var collectiblesContainer = SKNode()

    private var lastUpdateTime: TimeInterval = 0
    private var coyoteTimer: TimeInterval = 0
    private var jumpBufferTimer: TimeInterval = 0
    private var dashCooldown: TimeInterval = 0
    private var doubleJumpAvailable: Bool = true
    private var previousControllerJump: Bool = false
    private var previousControllerDash: Bool = false
    private var movingPlatformOriginX: CGFloat = 0
    private var elapsedWaveTime: TimeInterval = 0
    private var isGrounded: Bool = false

    private let arenaSize = CGSize(width: 960, height: 540)

    public init(
        demoState: iDeckDemoState,
        controllerService: ControllerService,
        particleMultiplier: Double = 1.0
    ) {
        self.demoState = demoState
        self.controllerService = controllerService
        self.particleMultiplier = particleMultiplier
        super.init(size: arenaSize)
        self.scaleMode = .aspectFill
    }

    @available(*, unavailable)
    public required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported for iDeckDemoScene")
    }

    public override func didMove(to view: SKView) {
        backgroundColor = SKColor(red: 0.05, green: 0.07, blue: 0.12, alpha: 1.0)
        physicsWorld.gravity = CGVector(dx: 0, dy: -22.0)

        buildArena()
        buildPlayer()
        addChild(collectiblesContainer)
        spawnCollectibleWave()
    }

    public func restartGame() {
        collectiblesContainer.removeAllChildren()
        playerNode?.position = CGPoint(x: 140, y: 120)
        playerBody?.velocity = .zero
        coyoteTimer = 0
        jumpBufferTimer = 0
        dashCooldown = 0
        doubleJumpAvailable = true
        lastUpdateTime = 0
        isPaused = false
        spawnCollectibleWave()
    }

    /// Explicitly release scene nodes and physics state when the session ends.
    public func teardownResources() {
        isPaused = true
        removeAllActions()
        collectiblesContainer.removeAllActions()
        collectiblesContainer.removeAllChildren()
        removeAllChildren()
        playerNode = nil
        playerBody = nil
        movingPlatform = nil
    }

    // MARK: - Arena & Entity Construction

    private func buildArena() {
        // Subtle cyber grid background lines.
        let gridNode = SKNode()
        let gridColor = SKColor(red: 0.11, green: 0.18, blue: 0.28, alpha: 0.35)
        for x in stride(from: CGFloat(0), through: arenaSize.width, by: 64) {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: arenaSize.height))
            let line = SKShapeNode(path: path)
            line.strokeColor = gridColor
            line.lineWidth = 1
            gridNode.addChild(line)
        }
        for y in stride(from: CGFloat(0), through: arenaSize.height, by: 64) {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: arenaSize.width, y: y))
            let line = SKShapeNode(path: path)
            line.strokeColor = gridColor
            line.lineWidth = 1
            gridNode.addChild(line)
        }
        gridNode.zPosition = -10
        addChild(gridNode)

        // Arena boundary walls so the player stays cleanly inside the playfield.
        let borderBody = SKPhysicsBody(edgeLoopFrom: CGRect(origin: .zero, size: arenaSize))
        borderBody.categoryBitMask = PhysicsCategory.platform
        borderBody.friction = 0
        physicsBody = borderBody

        // Ground floor
        addPlatform(rect: CGRect(x: 0, y: 0, width: arenaSize.width, height: 48), accent: SKColor(red: 0.12, green: 0.65, blue: 0.96, alpha: 1))

        // Mid-tier static neon platforms
        addPlatform(rect: CGRect(x: 90, y: 150, width: 190, height: 18), accent: SKColor(red: 0.0, green: 0.83, blue: 1.0, alpha: 1))
        addPlatform(rect: CGRect(x: 680, y: 150, width: 190, height: 18), accent: SKColor(red: 0.0, green: 0.83, blue: 1.0, alpha: 1))
        addPlatform(rect: CGRect(x: 375, y: 245, width: 210, height: 18), accent: SKColor(red: 0.56, green: 0.38, blue: 1.0, alpha: 1))
        addPlatform(rect: CGRect(x: 120, y: 355, width: 175, height: 18), accent: SKColor(red: 0.16, green: 0.88, blue: 0.68, alpha: 1))
        addPlatform(rect: CGRect(x: 665, y: 355, width: 175, height: 18), accent: SKColor(red: 0.16, green: 0.88, blue: 0.68, alpha: 1))

        // Gently moving high-altitude platform
        let movingRect = CGRect(x: -75, y: -9, width: 150, height: 18)
        let moving = SKShapeNode(rect: movingRect, cornerRadius: 6)
        moving.fillColor = SKColor(red: 0.14, green: 0.20, blue: 0.34, alpha: 1)
        moving.strokeColor = SKColor(red: 0.98, green: 0.72, blue: 0.18, alpha: 1)
        moving.lineWidth = 2.5
        moving.position = CGPoint(x: arenaSize.width / 2, y: 425)
        let body = SKPhysicsBody(rectangleOf: movingRect.size)
        body.isDynamic = false
        body.categoryBitMask = PhysicsCategory.platform
        body.friction = 0.2
        moving.physicsBody = body
        addChild(moving)
        movingPlatform = moving
        movingPlatformOriginX = moving.position.x
    }

    private func addPlatform(rect: CGRect, accent: SKColor) {
        let shape = SKShapeNode(rectOf: rect.size, cornerRadius: 6)
        shape.position = CGPoint(x: rect.midX, y: rect.midY)
        shape.fillColor = SKColor(red: 0.10, green: 0.15, blue: 0.25, alpha: 1.0)
        shape.strokeColor = accent
        shape.lineWidth = 2.0

        let body = SKPhysicsBody(rectangleOf: rect.size)
        body.isDynamic = false
        body.categoryBitMask = PhysicsCategory.platform
        body.friction = 0.15
        body.restitution = 0.0
        shape.physicsBody = body
        addChild(shape)
    }

    private func buildPlayer() {
        let container = SKNode()
        container.position = CGPoint(x: 140, y: 120)

        let bodyShape = SKShapeNode(rectOf: CGSize(width: 30, height: 38), cornerRadius: 8)
        bodyShape.fillColor = SKColor(red: 0.06, green: 0.80, blue: 0.98, alpha: 1.0)
        bodyShape.strokeColor = .white
        bodyShape.lineWidth = 2.0
        container.addChild(bodyShape)

        let visor = SKShapeNode(rectOf: CGSize(width: 18, height: 8), cornerRadius: 3)
        visor.position = CGPoint(x: 4, y: 7)
        visor.fillColor = SKColor(red: 0.05, green: 0.10, blue: 0.20, alpha: 1.0)
        visor.strokeColor = SKColor(red: 0.55, green: 0.95, blue: 1.0, alpha: 1.0)
        visor.lineWidth = 1.2
        container.addChild(visor)

        let physics = SKPhysicsBody(rectangleOf: CGSize(width: 28, height: 36))
        physics.allowsRotation = false
        physics.restitution = 0.0
        physics.friction = 0.05
        physics.linearDamping = 0.8
        physics.categoryBitMask = PhysicsCategory.player
        physics.collisionBitMask = PhysicsCategory.platform
        physics.contactTestBitMask = PhysicsCategory.platform
        container.physicsBody = physics

        addChild(container)
        playerNode = container
        playerBody = physics
    }

    private func spawnCollectibleWave() {
        collectiblesContainer.removeAllChildren()

        let spawnPoints: [CGPoint] = [
            CGPoint(x: 185, y: 200),
            CGPoint(x: 775, y: 200),
            CGPoint(x: 480, y: 295),
            CGPoint(x: 205, y: 405),
            CGPoint(x: 750, y: 405),
            CGPoint(x: 480, y: 472),
            CGPoint(x: 340, y: 95),
            CGPoint(x: 620, y: 95)
        ]

        for (index, point) in spawnPoints.enumerated() {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: 12))
            path.addLine(to: CGPoint(x: 10, y: 0))
            path.addLine(to: CGPoint(x: 0, y: -12))
            path.addLine(to: CGPoint(x: -10, y: 0))
            path.closeSubpath()

            let shard = SKShapeNode(path: path)
            shard.name = "shard_\(index)"
            shard.position = point
            shard.fillColor = SKColor(red: 1.0, green: 0.80, blue: 0.20, alpha: 1.0)
            shard.strokeColor = .white
            shard.lineWidth = 1.6

            let bobUp = SKAction.moveBy(x: 0, y: 7, duration: 0.75)
            bobUp.timingMode = .easeInEaseOut
            let bob = SKAction.repeatForever(SKAction.sequence([bobUp, bobUp.reversed()]))
            shard.run(bob)

            collectiblesContainer.addChild(shard)
        }
    }

    // MARK: - Frame Loop

    public override func update(_ currentTime: TimeInterval) {
        guard let demoState else { return }

        if demoState.isPaused {
            if !isPaused { isPaused = true }
            lastUpdateTime = currentTime
            return
        } else if isPaused {
            isPaused = false
        }

        let dt: TimeInterval
        if lastUpdateTime == 0 {
            dt = 1.0 / 60.0
        } else {
            dt = min(0.05, max(0.001, currentTime - lastUpdateTime))
        }
        lastUpdateTime = currentTime
        elapsedWaveTime += dt

        // Animate moving platform
        if let movingPlatform {
            movingPlatform.position.x = movingPlatformOriginX + sin(CGFloat(elapsedWaveTime) * 1.45) * 115.0
        }

        updatePlayerMovement(dt: dt, demoState: demoState)
        checkCollectiblePickups(demoState: demoState)
    }

    private func updatePlayerMovement(dt: TimeInterval, demoState: iDeckDemoState) {
        guard let playerNode, let body = playerBody else { return }

        let controllerInput = controllerService?.liveInput ?? LiveGamepadInputState()
        let touch = demoState.touchBuffer

        // Merge controller & touch horizontal movement.
        var moveX: CGFloat = CGFloat(controllerInput.moveX)
        if touch.moveLeft && !touch.moveRight {
            moveX = -1.0
        } else if touch.moveRight && !touch.moveLeft {
            moveX = 1.0
        }

        let maxSpeed: CGFloat = 330.0
        let targetVelocityX = moveX * maxSpeed
        let smoothing: CGFloat = isGrounded ? 0.28 : 0.16
        var velocity = body.velocity
        velocity.dx = velocity.dx + (targetVelocityX - velocity.dx) * smoothing

        // Flip player orientation subtly based on travel direction.
        if abs(moveX) > 0.15 {
            playerNode.xScale = moveX > 0 ? 1.0 : -1.0
        }

        // Ground detection via velocity & contact check.
        let standingOnSurface = abs(velocity.dy) < 4.5 && (
            playerNode.position.y <= 68 ||
            body.allContactedBodies().contains { $0.categoryBitMask == PhysicsCategory.platform }
        )
        isGrounded = standingOnSurface
        if isGrounded {
            coyoteTimer = 0.12
            doubleJumpAvailable = true
        } else {
            coyoteTimer = max(0, coyoteTimer - dt)
        }

        // Edge-triggered jump from controller A/Cross or touch Jump button.
        let controllerJumpNow = controllerInput.buttonA
        let controllerJumpEdge = controllerJumpNow && !previousControllerJump
        previousControllerJump = controllerJumpNow

        if controllerJumpEdge || touch.jumpQueued {
            jumpBufferTimer = 0.14
            touch.jumpQueued = false
        } else {
            jumpBufferTimer = max(0, jumpBufferTimer - dt)
        }

        if jumpBufferTimer > 0 {
            if coyoteTimer > 0 {
                velocity.dy = 650.0
                coyoteTimer = 0
                jumpBufferTimer = 0
                spawnJumpBurst(at: playerNode.position)
            } else if doubleJumpAvailable {
                velocity.dy = 590.0
                doubleJumpAvailable = false
                jumpBufferTimer = 0
                spawnJumpBurst(at: playerNode.position)
            }
        }

        // Variable jump height when player releases jump early.
        let jumpStillHeld = controllerJumpNow || touch.jumpHeld
        if !jumpStillHeld && velocity.dy > 260 {
            velocity.dy *= 0.86
        }

        // Dash boost via B / Circle or Touch Dash.
        dashCooldown = max(0, dashCooldown - dt)
        let controllerDashNow = controllerInput.buttonB
        let controllerDashEdge = controllerDashNow && !previousControllerDash
        previousControllerDash = controllerDashNow

        if (controllerDashEdge || touch.dashQueued) && dashCooldown <= 0 {
            touch.dashQueued = false
            dashCooldown = 0.55
            let direction: CGFloat = playerNode.xScale >= 0 ? 1.0 : -1.0
            velocity.dx = direction * 610.0
            spawnJumpBurst(at: playerNode.position)
        } else {
            touch.dashQueued = false
        }

        body.velocity = velocity
    }

    private func checkCollectiblePickups(demoState: iDeckDemoState) {
        guard let playerNode else { return }
        let pickupRadius: CGFloat = 30.0
        var collectedNodes: [SKNode] = []

        for shard in collectiblesContainer.children {
            let dx = shard.position.x - playerNode.position.x
            let dy = shard.position.y - playerNode.position.y
            if (dx * dx + dy * dy) <= (pickupRadius * pickupRadius) {
                collectedNodes.append(shard)
            }
        }

        guard !collectedNodes.isEmpty else { return }

        for shard in collectedNodes {
            spawnCollectibleBurst(at: shard.position)
            shard.removeFromParent()
            demoState.addScore(100)
        }

        #if canImport(UIKit)
        let feedback = UIImpactFeedbackGenerator(style: .light)
        feedback.impactOccurred()
        #endif

        if collectiblesContainer.children.isEmpty {
            demoState.advanceWave()
            spawnCollectibleWave()
        }
    }

    private func spawnJumpBurst(at position: CGPoint) {
        let count = max(3, Int(6.0 * particleMultiplier))
        for _ in 0..<count {
            let dot = SKShapeNode(circleOfRadius: 2.8)
            dot.position = CGPoint(x: position.x, y: position.y - 16)
            dot.fillColor = SKColor(red: 0.25, green: 0.90, blue: 1.0, alpha: 0.9)
            dot.strokeColor = .clear
            addChild(dot)
            let dx = CGFloat.random(in: -35...35)
            let dy = CGFloat.random(in: -18...12)
            dot.run(SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: dx, y: dy, duration: 0.25),
                    SKAction.fadeOut(withDuration: 0.25),
                    SKAction.scale(to: 0.2, duration: 0.25)
                ]),
                SKAction.removeFromParent()
            ]))
        }
    }

    private func spawnCollectibleBurst(at position: CGPoint) {
        let count = max(4, Int(10.0 * particleMultiplier))
        for _ in 0..<count {
            let spark = SKShapeNode(circleOfRadius: 3.2)
            spark.position = position
            spark.fillColor = SKColor(red: 1.0, green: 0.85, blue: 0.30, alpha: 1.0)
            spark.strokeColor = .clear
            addChild(spark)
            let angle = CGFloat.random(in: 0...(2 * .pi))
            let distance = CGFloat.random(in: 22...58)
            spark.run(SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: cos(angle) * distance, y: sin(angle) * distance, duration: 0.34),
                    SKAction.fadeOut(withDuration: 0.34),
                    SKAction.scale(to: 0.1, duration: 0.34)
                ]),
                SKAction.removeFromParent()
            ]))
        }
    }
}
