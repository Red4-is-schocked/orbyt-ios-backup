import SwiftUI

// MARK: - Mini pool (drag back from the cue ball, let go to shoot)

final class PoolSim: ToySim {
    struct Ball {
        var p: CGPoint
        var v: CGPoint = .zero
        var alive = true
    }

    var balls: [Ball] = []            // balls[0] is the orange cue ball; positions are in units of the screen radius
    let br: CGFloat = 0.048
    let pocketDraw: CGFloat = 0.085
    let pocketCatch: CGFloat = 0.1
    let pockets: [CGPoint] = (0..<6).map { k in
        let a = -Double.pi / 2 + Double(k) * Double.pi / 3
        return CGPoint(x: CGFloat(cos(a)) * 0.84, y: CGFloat(sin(a)) * 0.84)
    }
    let cueStart = CGPoint(x: 0, y: 0.5)
    let orange = Color(hex: 0xFF6B2C)

    var aiming = false
    var aim: CGPoint = .zero          // finger position in units of R
    var potted = 0
    var shots = 0
    var hitCooldown = 0.0
    var racking = false
    var rackTime = 0.0
    var cueBackAt: Double? = nil

    override init(color: Color) {
        super.init(color: color)
        rack()
    }

    func rack() {
        balls = [Ball(p: cueStart)]
        let d = br * 2 + 0.003
        for row in 0..<5 {
            let n = 5 - row
            let y = -0.62 + CGFloat(row) * d * 0.866
            for k in 0..<n {
                let x = (CGFloat(k) - CGFloat(n - 1) / 2) * d
                balls.append(Ball(p: CGPoint(x: x, y: y)))
            }
        }
        potted = 0
        racking = false
    }

    var cueReady: Bool { balls[0].alive && balls[0].v.length < 0.03 }

    override func began(_ p: CGPoint) {
        guard cueReady else { return }
        aiming = true
        aim = p * (1 / max(R, 1))
        Haptics.shared.tap()
    }
    override func moved(_ p: CGPoint) {
        if aiming { aim = p * (1 / max(R, 1)) }
    }
    override func ended() {
        guard aiming else { return }
        aiming = false
        guard cueReady else { return }
        let dir = balls[0].p - aim
        let len = dir.length
        let power = min(len, 0.7)
        if power > 0.06 {
            balls[0].v = dir * (1 / len) * (power * 4.4)
            shots += 1
            Haptics.shared.thud()
            Synth.shared.tone(210, 0.09, .triangle, Float(0.12 + power * 0.2), to: 120)
        }
    }

    override func update(_ dt: Double) {
        hitCooldown -= dt
        if let t = cueBackAt, time >= t {
            cueBackAt = nil
            balls[0].p = cueStart
            balls[0].v = .zero
            balls[0].alive = true
        }
        let steps = 6
        let h = CGFloat(dt) / CGFloat(steps)
        for _ in 0..<steps { advance(h) }
        if potted >= 15 && !racking {
            racking = true
            rackTime = time + 1.4
            Haptics.shared.success()
            flash = 0.6
            sparks.burst(at: .zero, count: 40, speed: R * 0.04)
            for (i, f) in [523.0, 659.0, 784.0, 1047.0].enumerated() {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.09) {
                    Synth.shared.tone(f, 0.18, .triangle, 0.13)
                }
            }
        }
        if racking && time >= rackTime { rack(); flash = 0.4 }
    }

    private func pot(_ i: Int, at pk: CGPoint) {
        balls[i].alive = false
        balls[i].v = .zero
        sparks.burst(at: pk * R, count: 12, speed: R * 0.025)
        Haptics.shared.pop()
        Synth.shared.tone(700, 0.14, .sine, 0.18, to: 180)
        if i == 0 {
            cueBackAt = time + 0.6
        } else {
            potted += 1
        }
    }

    private func advance(_ h: CGFloat) {
        let friction = CGFloat(exp(-1.1 * Double(h)))
        for i in balls.indices {
            guard balls[i].alive else { continue }
            balls[i].p = balls[i].p + balls[i].v * h
            balls[i].v = balls[i].v * friction
            if balls[i].v.length < 0.015 { balls[i].v = .zero }

            var fell = false
            for pk in pockets where (balls[i].p - pk).length < pocketCatch {
                pot(i, at: pk)
                fell = true
                break
            }
            if fell { continue }

            let d = balls[i].p.length
            let lim: CGFloat = 0.89 - br
            if d > lim {
                let n = balls[i].p * (1 / d)
                balls[i].p = n * lim
                let vn = balls[i].v.x * n.x + balls[i].v.y * n.y
                if vn > 0 {
                    balls[i].v = balls[i].v - n * (vn * 1.85)
                    if vn > 0.3 && hitCooldown <= 0 {
                        hitCooldown = 0.05
                        Haptics.shared.tick(Double(min(1, vn / 2)))
                        Synth.shared.tone(300, 0.04, .sine, 0.12)
                    }
                }
            }
        }
        for i in 0..<balls.count {
            guard balls[i].alive else { continue }
            for j in (i + 1)..<balls.count {
                guard balls[j].alive else { continue }
                let delta = balls[j].p - balls[i].p
                let dist = delta.length
                if dist < br * 2 && dist > 0.0001 {
                    let n = delta * (1 / dist)
                    let overlap = br * 2 - dist
                    balls[i].p = balls[i].p - n * (overlap / 2)
                    balls[j].p = balls[j].p + n * (overlap / 2)
                    let rel = balls[i].v - balls[j].v
                    let vn = rel.x * n.x + rel.y * n.y
                    if vn > 0 {
                        balls[i].v = balls[i].v - n * (vn * 0.97)
                        balls[j].v = balls[j].v + n * (vn * 0.97)
                        if vn > 0.12 && hitCooldown <= 0 {
                            hitCooldown = 0.03
                            Haptics.shared.tick(Double(min(1, vn / 2.5 + 0.15)))
                            Synth.shared.tone(1700 + Double.random(in: 0...500), 0.035, .sine, Float(min(0.22, vn * 0.12 + 0.05)))
                            sparks.burst(at: (balls[i].p + balls[j].p) * (0.5 * R), count: 2, speed: R * 0.01)
                        }
                    }
                }
            }
        }
    }

    override func draw(_ ctx: inout GraphicsContext) {
        var g = ctx
        g.addFilter(glow)

        var rim = ctx
        rim.opacity = 0.35
        rim.stroke(circlePath(.zero, R * 0.89), with: .color(color), lineWidth: 1.5)
        for pk in pockets {
            var c = ctx
            c.opacity = 0.7
            c.stroke(circlePath(pk * R, pocketDraw * R), with: .color(color), lineWidth: 1.5)
        }

        // aiming guide
        if aiming {
            let cue = balls[0].p
            let dir = cue - aim
            let len = dir.length
            if len > 0.01 {
                let power = min(len, 0.7)
                var pull = Path()
                pull.move(to: aim * R)
                pull.addLine(to: cue * R)
                var faint = ctx
                faint.opacity = 0.35
                faint.stroke(pull, with: .color(.white), lineWidth: 1.5)
                var guide = Path()
                guide.move(to: cue * R)
                guide.addLine(to: (cue + dir * (1 / len) * (0.35 + power)) * R)
                var dotted = ctx
                dotted.opacity = 0.8
                dotted.stroke(guide, with: .color(orange), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [3, 7]))
                dotted.stroke(circlePath(aim * R, R * 0.03 + power * R * 0.05), with: .color(.white), lineWidth: 1.5)
            }
        }

        for (i, b) in balls.enumerated() where b.alive {
            if i == 0 {
                var o = ctx
                o.addFilter(.shadow(color: orange, radius: 10))
                o.fill(circlePath(b.p * R, br * R), with: .color(orange))
            } else {
                g.fill(circlePath(b.p * R, br * R), with: .radialGradient(
                    Gradient(colors: [.white, Color.white.opacity(0.85)]),
                    center: CGPoint(x: b.p.x * R - br * R * 0.3, y: b.p.y * R - br * R * 0.3),
                    startRadius: 0, endRadius: br * R * 1.4))
            }
        }

        label(ctx, "\(potted)/15 · \(shots) shots", size: R * 0.06, at: CGPoint(x: 0, y: R * 0.7), opacity: 0.45, color: color)
        if shots == 0 && !aiming {
            label(ctx, "drag back from the orange ball, then let go", size: R * 0.055, at: CGPoint(x: 0, y: R * 0.12), opacity: 0.5)
        }
    }
}

// MARK: - Snake (swipe to steer)

final class SnakeSim: ToySim {
    struct Cell: Hashable {
        var x: Int
        var y: Int
    }

    let n = 13
    var body: [Cell] = []
    var prev: [Cell] = []
    var dir = Cell(x: 1, y: 0)
    var queue: [Cell] = []
    var food = Cell(x: 9, y: 6)
    var acc = 0.0
    var interval = 0.16
    var score = 0
    var best = UserDefaults.standard.integer(forKey: "snakeBest")
    var dead = false
    var deathTime = 0.0
    var swipeStart: CGPoint = .zero
    let foodColor = Color(hex: 0xFF5A5A)

    override init(color: Color) {
        super.init(color: color)
        reset()
    }

    func reset() {
        body = [Cell(x: 6, y: 6), Cell(x: 5, y: 6), Cell(x: 4, y: 6)]
        prev = body
        dir = Cell(x: 1, y: 0)
        queue = []
        score = 0
        interval = 0.16
        acc = 0
        dead = false
        spawnFood()
        flash = 0.3
    }

    func valid(_ c: Cell) -> Bool {
        return c.x >= 0 && c.x < n && c.y >= 0 && c.y < n
    }

    func spawnFood() {
        var options: [Cell] = []
        for x in 0..<n {
            for y in 0..<n {
                let c = Cell(x: x, y: y)
                if valid(c) && !body.contains(c) { options.append(c) }
            }
        }
        food = options.randomElement() ?? Cell(x: 7, y: 3)
    }

    private var side: CGFloat { R * 1.36 }
    private var cell: CGFloat { side / CGFloat(n) }
    func center(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: (x - CGFloat(n - 1) / 2) * cell, y: (y - CGFloat(n - 1) / 2) * cell)
    }

    override func began(_ p: CGPoint) {
        swipeStart = p
        if dead && time - deathTime > 0.5 { reset() }
    }
    override func moved(_ p: CGPoint) {
        let dx = p.x - swipeStart.x, dy = p.y - swipeStart.y
        guard max(abs(dx), abs(dy)) > R * 0.1 else { return }
        let want: Cell
        if abs(dx) > abs(dy) { want = Cell(x: dx > 0 ? 1 : -1, y: 0) } else { want = Cell(x: 0, y: dy > 0 ? 1 : -1) }
        let last = queue.last ?? dir
        if (want.x != -last.x || want.y != -last.y) && want != last && queue.count < 3 {
            queue.append(want)
            Haptics.shared.select()
        }
        swipeStart = p
    }

    override func update(_ dt: Double) {
        guard !dead else { return }
        acc += dt
        while acc >= interval && !dead {
            acc -= interval
            step()
        }
    }

    private func step() {
        if !queue.isEmpty { dir = queue.removeFirst() }
        var head = Cell(x: body[0].x + dir.x, y: body[0].y + dir.y)
        if !valid(head) {
            // no walls: come out on the opposite side of the circle
            let line = (0..<n).map { k in dir.x != 0 ? Cell(x: k, y: head.y) : Cell(x: head.x, y: k) }.filter { valid($0) }
            head = ((dir.x > 0 || dir.y > 0) ? line.first : line.last) ?? body[0]
        }
        let hitsSelf = body.dropLast().contains(head)
        if hitsSelf {
            dead = true
            deathTime = time
            flash = 0.5
            Haptics.shared.thud()
            Synth.shared.noise(0.3, 0.3)
            Synth.shared.tone(220, 0.35, .saw, 0.12, to: 70)
            if score > best {
                best = score
                UserDefaults.standard.set(best, forKey: "snakeBest")
            }
            return
        }
        prev = body
        body.insert(head, at: 0)
        if head == food {
            score += 1
            interval = max(0.08, 0.16 - Double(score) * 0.003)
            Haptics.shared.tick(0.8)
            Synth.shared.tone(500 + Double(min(score, 20)) * 25, 0.1, .triangle, 0.15, to: 900 + Double(min(score, 20)) * 30)
            sparks.burst(at: center(CGFloat(head.x), CGFloat(head.y)), count: 14, speed: R * 0.03)
            spawnFood()
        } else {
            body.removeLast()
        }
        while prev.count < body.count { prev.append(prev.last ?? head) }
    }

    override func draw(_ ctx: inout GraphicsContext) {
        var g = ctx
        g.addFilter(glow)
        // the square play area (no walls: go off one edge and you come back on the other)
        var board = ctx
        board.opacity = 0.22
        board.stroke(Path(roundedRect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side), cornerRadius: cell * 0.6),
                     with: .color(color), style: StrokeStyle(lineWidth: 1.5, dash: [4, 6]))

        // food
        let pulse = 1 + 0.18 * CGFloat(sin(time * 6))
        var f = ctx
        f.addFilter(.shadow(color: foodColor, radius: 10))
        f.fill(circlePath(center(CGFloat(food.x), CGFloat(food.y)), cell * 0.32 * pulse), with: .color(foodColor))

        // snake, drawn tail first so the head ends up on top
        let t = CGFloat(min(1, acc / interval))
        for i in stride(from: body.count - 1, through: 0, by: -1) {
            let a = center(CGFloat(prev[i].x), CGFloat(prev[i].y))
            let b = center(CGFloat(body[i].x), CGFloat(body[i].y))
            let jumped = (b - a).length > cell * 2.5
            let p = (dead || jumped) ? b : CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            let fade = 1 - 0.55 * CGFloat(i) / CGFloat(max(1, body.count))
            var c = g
            c.opacity = dead ? 0.45 : Double(fade)
            c.fill(circlePath(p, cell * (i == 0 ? 0.48 : 0.4)), with: .color(i == 0 ? .white : color))
            if i == 0 {
                let side = CGPoint(x: -CGFloat(dir.y), y: CGFloat(dir.x))
                let fwd = CGPoint(x: CGFloat(dir.x), y: CGFloat(dir.y))
                for s in [-1.0, 1.0] {
                    let e = p + fwd * (cell * 0.12) + side * (CGFloat(s) * cell * 0.17)
                    ctx.fill(circlePath(e, cell * 0.08), with: .color(.black))
                }
            }
        }

        if dead {
            label(ctx, "Game over", size: R * 0.11, at: CGPoint(x: 0, y: -R * 0.12))
            label(ctx, "\(score) eaten · best \(best)", size: R * 0.07, at: CGPoint(x: 0, y: R * 0.03), opacity: 0.8, color: color)
            label(ctx, "tap to play again", size: R * 0.06, at: CGPoint(x: 0, y: R * 0.17), opacity: 0.55)
        } else {
            label(ctx, "\(score)", size: R * 0.075, at: CGPoint(x: 0, y: -R * 0.84), opacity: 0.6, color: color)
            if score == 0 && body.count == 3 {
                label(ctx, "swipe to steer · no walls", size: R * 0.055, at: CGPoint(x: 0, y: R * 0.8), opacity: 0.45)
            }
        }
    }
}
