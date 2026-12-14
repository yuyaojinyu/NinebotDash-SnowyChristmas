// ============================================================================
//  Snowy Christmas  ·  `snowy_christmas`  ·  NinebotDash 热加载主题（纯代码 3D）
//  v0.1.3 视觉精修：
//    · 圣诞树改为「金绿粒子堆叠」——螺旋 780 + 散点 520 + 金粉 520 三层，三色系 + 呼吸闪灭
//    · 树体多层金色雾光、树顶亮星十字星芒、粒子随机十字闪光
//    · 树上釉面彩球（带高光）、松果、迷你礼物盒、垂挂灯串
//    · 极光带 / 分层星空 / 银河尘带
//    · 雪地冷蓝反光 + 微光雪晶 + 脚印 + 前景雪堆起伏
//    · 红围巾雪人 / 驯鹿 / 多层雾化远山 / 木屋暖光
//    · 霓虹手写感标题（双层描边环 + 手绘下划线 + 光晕）
//    · 画面暗边压角（四向渐变收束）
//  零贴图资源：全部用透视投影 + 手工画家算法分层绘制。
// ============================================================================

import Foundation

// MARK: - Deterministic helpers

private func scBits(_ i: Int, _ salt: Double) -> Double {
    let v = dSin(toDouble(i) * 12.9898 + salt * 78.233) * 43758.5453
    return dAbs(dRem(v, 1.0))
}

// 椭圆填充（四次二次贝塞尔近似），用于阴影、雪堆、装饰底座
private func scFillEllipse(
    canvas: DashCanvas,
    cx: Double,
    cy: Double,
    rx: Double,
    ry: Double,
    color: DashColor
) {
    let arx = dMax(0.4, rx)
    let ary = dMax(0.4, ry)
    let p = DashPath()
    p.moveTo(cx - arx, cy)
    p.quadTo(cx - arx, cy - ary, cx, cy - ary)
    p.quadTo(cx + arx, cy - ary, cx + arx, cy)
    p.quadTo(cx + arx, cy + ary, cx, cy + ary)
    p.quadTo(cx - arx, cy + ary, cx - arx, cy)
    p.close()
    canvas.fillPath(path: p, color: color)
}

// MARK: - Camera (透视投影)

private struct ScCam {
    var focal: Double
    var camY: Double
    var horizon: Double
    var cx: Double
}

// 世界坐标 -> 屏幕坐标（相机位于原点上方 camY，看向 +Z）
private func scProj(_ cam: ScCam, _ X: Double, _ Y: Double, _ Z: Double) -> DashPoint {
    let z = dMax(Z, 0.6)
    return DashPoint(
        x: cam.cx + X / z * cam.focal,
        y: cam.horizon - (Y - cam.camY) / z * cam.focal
    )
}

// MARK: - Frame bus (可变状态)

private class ScBus {
    var lastNow: Double = -1.0
    var t: Double = 0.0
    var nitroMix: Double = 0.0
    // 启动开盒动画累计时间
    var launchT: Double = 0.0
    // 分档运镜（按 dt 平滑）
    var shotFocal: Double = -1.0
    var shotCamY: Double = -1.0
    var shotHorizon: Double = -1.0
    var shotCx: Double = 0.0

    init() {}
}

private let gSc = ScBus()

// 场景常量
private let SC_TREE_X: Double = 2.4
private let SC_TREE_Z: Double = 20.0
private let SC_TREE_TOP: Double = 8.2
private let SC_TREE_BASE_Y: Double = 1.50
private let SC_TREE_BASE_R: Double = 3.95

// 树体半径剖面：整体锥形 + 三层扇形起伏（层次感）
private func scTreeRadiusAt(_ y: Double) -> Double {
    let span = dMax(0.4, SC_TREE_TOP - SC_TREE_BASE_Y)
    let u = dClamp((y - SC_TREE_BASE_Y) / span, 0.0, 1.0)
    let cone = SC_TREE_BASE_R * (1.0 - u) + 0.26
    let bulge = dSin(u * DASH_PI * 3.0) * 0.13 * (1.0 - u * 0.55)
    return dMax(0.16, cone * (1.0 + bulge))
}

// MARK: - 极光

private func scDrawAurora(canvas: DashCanvas, ctx: DashThemeContext, t: Double, nitro: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height

    for band in 0..<3 {
        let baseY = H * (0.075 + 0.062 * toDouble(band))
        let amp = H * (0.042 + 0.014 * toDouble(band))
        let phase = t * (0.13 + 0.045 * toDouble(band)) + toDouble(band) * 2.1
        for lay in 0..<3 {
            let off = H * 0.028 * toDouble(lay)
            let steps = 24
            let p = DashPath()
            for i in 0..<steps {
                let uu = toDouble(i) / toDouble(steps)
                let px = W * uu
                let wave = dSin(uu * 6.0 + phase + toDouble(lay) * 0.7) * amp
                let wave2 = dSin(uu * 13.0 - phase * 1.6) * amp * 0.34
                let py = baseY + off + wave + wave2
                if i == 0 {
                    p.moveTo(px, py)
                } else {
                    p.lineTo(px, py)
                }
            }
            for i in 0..<steps {
                let uu = 1.0 - toDouble(i) / toDouble(steps)
                let px = W * uu
                let wave = dSin(uu * 6.0 + phase + toDouble(lay) * 0.7) * amp
                let wave2 = dSin(uu * 13.0 - phase * 1.6) * amp * 0.34
                let py = baseY + off + wave * 1.25 + wave2 + H * 0.048
                p.lineTo(px, py)
            }
            p.close()
            let aBase = 0.082 - 0.020 * toDouble(lay) + 0.030 * nitro
            var col = rgba(120.0, 255.0, 196.0, aBase)
            if band == 1 {
                col = rgba(112.0, 206.0, 255.0, aBase * 0.92)
            } else if band == 2 {
                col = rgba(178.0, 156.0, 255.0, aBase * 0.78)
            }
            canvas.fillPath(path: p, color: col)
        }

        // 极光帘幕竖纹
        let rays = 9
        for i in 0..<rays {
            let uu = (toDouble(i) + 0.5) / toDouble(rays)
            let px = W * uu + dSin(phase + uu * 4.0) * W * 0.012
            let wave = dSin(uu * 6.0 + phase) * amp
            let topY = baseY + wave
            let p = DashPath()
            p.moveTo(px, topY)
            p.lineTo(px + W * 0.004, topY + H * 0.085)
            canvas.strokePath(
                path: p,
                color: rgba(180.0, 255.0, 226.0, 0.035 + 0.012 * toDouble(band)),
                lineWidth: mLine(ctx.metrics, 2.4),
                cap: .round, join: .round, dash: nil
            )
        }
    }
}

// MARK: - 银河 + 分层星空

private func scDrawGalaxy(canvas: DashCanvas, ctx: DashThemeContext, t: Double, nitro: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics

    let gx0 = W * 0.02
    let gy0 = H * 0.04
    let gx1 = W * 1.02
    let gy1 = H * 0.56

    for i in 0..<5 {
        let u = toDouble(i) / 4.0
        let px = gx0 + (gx1 - gx0) * u
        let py = gy0 + (gy1 - gy0) * u
        let rad = mPx(m, 118.0 + 52.0 * dSin(toDouble(i) * 1.7))
        canvas.drawRadialGlow(
            cx: px, cy: py, radius: rad,
            innerColor: rgba(146.0, 168.0, 238.0, 0.070 + 0.026 * nitro),
            outerColor: rgba(120.0, 140.0, 210.0, 0.0)
        )
    }

    // 银河尘带
    let dust = 68
    for i in 0..<dust {
        let u = scBits(i, 205.0)
        let px = gx0 + (gx1 - gx0) * u + (scBits(i, 211.0) - 0.5) * W * 0.06
        let py = gy0 + (gy1 - gy0) * u + (scBits(i, 217.0) - 0.5) * H * 0.10
        let a = 0.16 + 0.34 * scBits(i, 223.0)
        let rad = mPx(m, 0.5 + 1.0 * scBits(i, 227.0))
        canvas.fillCircle(cx: px, cy: py, radius: rad, color: rgba(206.0, 220.0, 255.0, a))
    }
}

private func scDrawStarfield(canvas: DashCanvas, ctx: DashThemeContext, t: Double, nitro: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics

    // 远层细星
    for i in 0..<132 {
        let px = scBits(i, 3.0) * W
        let py = scBits(i, 17.0) * H * 0.60
        let spin = 0.55 + 0.45 * dSin(t * (0.5 + scBits(i, 29.0) * 1.7) + toDouble(i))
        let rad = mPx(m, 0.5 + 0.55 * scBits(i, 31.0))
        canvas.fillCircle(cx: px, cy: py, radius: rad, color: rgba(226.0, 236.0, 255.0, 0.20 + 0.32 * spin))
    }

    // 中层星
    for i in 0..<46 {
        let px = scBits(i, 53.0) * W
        let py = scBits(i, 61.0) * H * 0.50
        let spin = 0.5 + 0.5 * dSin(t * (0.8 + scBits(i, 67.0) * 2.0) + toDouble(i) * 1.7)
        let rad = mPx(m, 0.9 + 0.8 * scBits(i, 71.0))
        canvas.fillCircle(cx: px, cy: py, radius: rad, color: rgba(240.0, 246.0, 255.0, 0.35 + 0.45 * spin))
    }

    // 亮星 + 十字星芒
    for i in 0..<13 {
        let px = scBits(i, 83.0) * W
        let py = scBits(i, 89.0) * H * 0.44
        let spin = 0.42 + 0.58 * dSin(t * (0.9 + scBits(i, 97.0) * 1.6) + toDouble(i) * 2.3)
        let rr = mPx(m, 1.5 + 1.2 * scBits(i, 101.0))
        canvas.drawRadialGlow(
            cx: px, cy: py, radius: mPx(m, 8.0 + 6.0 * spin),
            innerColor: rgba(220.0, 234.0, 255.0, 0.28 * spin * (0.8 + 0.4 * nitro)),
            outerColor: rgba(160.0, 190.0, 255.0, 0.0)
        )
        canvas.fillCircle(cx: px, cy: py, radius: rr, color: rgba(255.0, 255.0, 255.0, 0.55 + 0.42 * spin))
        let arm = rr * 4.2 * (0.7 + 0.5 * spin)
        let hPath = DashPath()
        hPath.moveTo(px - arm, py)
        hPath.lineTo(px + arm, py)
        canvas.strokePath(
            path: hPath, color: rgba(226.0, 240.0, 255.0, 0.22 * spin),
            lineWidth: mLine(m, 0.9), cap: .round, join: .round, dash: nil
        )
        let vPath = DashPath()
        vPath.moveTo(px, py - arm)
        vPath.lineTo(px, py + arm)
        canvas.strokePath(
            path: vPath, color: rgba(226.0, 240.0, 255.0, 0.22 * spin),
            lineWidth: mLine(m, 0.9), cap: .round, join: .round, dash: nil
        )
    }
}

// MARK: - 夜空底色

private func scDrawSky(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let skyBot = dMax(cam.horizon + H * 0.07, H * 0.2)

    canvas.fillLinearGradient(
        rect: DashRect(x: 0.0, y: 0.0, width: W, height: skyBot),
        x1: 0.0, y1: 0.0, x2: 0.0, y2: skyBot,
        colors: [
            rgba(3.0, 5.0, 14.0),
            rgba(6.0, 12.0, 32.0),
            rgba(11.0, 22.0, 52.0),
            rgba(22.0, 42.0, 80.0),
            rgba(34.0, 62.0, 104.0)
        ],
        locations: [0.0, 0.34, 0.62, 0.86, 1.0]
    )

    scDrawGalaxy(canvas: canvas, ctx: ctx, t: t, nitro: nitro)
    scDrawStarfield(canvas: canvas, ctx: ctx, t: t, nitro: nitro)
    scDrawAurora(canvas: canvas, ctx: ctx, t: t, nitro: nitro)
}

// MARK: - 多层雾化远山

private func scDrawMountains(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics
    let base = cam.horizon + H * 0.014

    // 最远层（雾化最重）
    let far = DashPath()
    far.moveTo(0.0, base)
    far.lineTo(W * 0.05, base - H * 0.132)
    far.lineTo(W * 0.13, base - H * 0.052)
    far.lineTo(W * 0.24, base - H * 0.168)
    far.lineTo(W * 0.35, base - H * 0.048)
    far.lineTo(W * 0.47, base - H * 0.140)
    far.lineTo(W * 0.58, base - H * 0.042)
    far.lineTo(W * 0.70, base - H * 0.150)
    far.lineTo(W * 0.83, base - H * 0.050)
    far.lineTo(W * 0.93, base - H * 0.120)
    far.lineTo(W, base - H * 0.044)
    far.lineTo(W, base)
    far.close()
    canvas.fillPath(path: far, color: rgba(30.0, 48.0, 86.0, 0.55))

    // 中景层
    let mid = DashPath()
    mid.moveTo(0.0, base)
    mid.lineTo(W * 0.08, base - H * 0.092)
    mid.lineTo(W * 0.18, base - H * 0.032)
    mid.lineTo(W * 0.31, base - H * 0.124)
    mid.lineTo(W * 0.44, base - H * 0.040)
    mid.lineTo(W * 0.58, base - H * 0.104)
    mid.lineTo(W * 0.72, base - H * 0.028)
    mid.lineTo(W * 0.86, base - H * 0.096)
    mid.lineTo(W, base - H * 0.032)
    mid.lineTo(W, base)
    mid.close()
    canvas.fillPath(path: mid, color: rgba(16.0, 28.0, 54.0, 0.90))
    canvas.strokePath(
        path: mid, color: rgba(158.0, 196.0, 242.0, 0.30),
        lineWidth: mLine(m, 1.4), cap: .round, join: .round, dash: nil
    )

    // 山脚雾带
    let mist = DashPath()
    mist.moveTo(0.0, base - H * 0.012)
    mist.lineTo(W, base - H * 0.012)
    mist.lineTo(W, base + H * 0.030)
    mist.lineTo(0.0, base + H * 0.030)
    mist.close()
    canvas.fillPath(path: mist, color: rgba(82.0, 118.0, 168.0, 0.16))

    // 近景丘陵
    let front = DashPath()
    front.moveTo(0.0, base + H * 0.024)
    front.lineTo(W * 0.14, base - H * 0.032)
    front.lineTo(W * 0.30, base + H * 0.014)
    front.lineTo(W * 0.52, base - H * 0.044)
    front.lineTo(W * 0.74, base + H * 0.008)
    front.lineTo(W * 0.90, base - H * 0.030)
    front.lineTo(W, base + H * 0.010)
    front.lineTo(W, base + H * 0.056)
    front.lineTo(0.0, base + H * 0.056)
    front.close()
    canvas.fillPath(path: front, color: rgba(9.0, 18.0, 36.0, 0.98))
    canvas.strokePath(
        path: front, color: rgba(146.0, 184.0, 230.0, 0.24),
        lineWidth: mLine(m, 1.2), cap: .round, join: .round, dash: nil
    )
}


// MARK: - 雪地（冷蓝 + 微光 + 起伏）

private func scDrawGround(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics
    let top = cam.horizon + H * 0.004

    canvas.fillLinearGradient(
        rect: DashRect(x: 0.0, y: top, width: W, height: dMax(1.0, H - top)),
        x1: 0.0, y1: top, x2: 0.0, y2: H,
        colors: [
            rgba(70.0, 104.0, 148.0),
            rgba(46.0, 74.0, 112.0),
            rgba(28.0, 48.0, 80.0),
            rgba(16.0, 30.0, 54.0),
            rgba(9.0, 17.0, 33.0)
        ],
        locations: [0.0, 0.22, 0.48, 0.76, 1.0]
    )

    // 冷蓝反光（远处）
    for i in 0..<3 {
        let u = toDouble(i) / 2.0
        canvas.drawRadialGlow(
            cx: W * (0.18 + 0.34 * u) + dSin(t * 0.3 + u * 3.0) * W * 0.02,
            cy: top + H * 0.05,
            radius: mPx(m, 150.0),
            innerColor: rgba(150.0, 200.0, 250.0, 0.055),
            outerColor: rgba(120.0, 170.0, 230.0, 0.0)
        )
    }

    // 雪垄：明暗双线 + 起伏波形
    for r in 0..<20 {
        let u = toDouble(r) / 20.0
        let Z = 4.2 + 110.0 * u * u
        let alpha = 0.30 * (1.0 - u * 0.88)
        if alpha < 0.02 {
            continue
        }
        let segs = 6
        let lw = mLine(m, 0.9 + 1.7 * (1.0 - u))
        let light = DashPath()
        for i in 0..<segs {
            let uu = toDouble(i) / toDouble(segs)
            let wx = -48.0 + 96.0 * uu
            let wy = dSin(wx * 0.085 + u * 7.0) * 0.42
            let q = scProj(cam, wx, wy, Z)
            if i == 0 {
                light.moveTo(q.x, q.y)
            } else {
                light.lineTo(q.x, q.y)
            }
        }
        canvas.strokePath(
            path: light, color: rgba(232.0, 244.0, 255.0, alpha),
            lineWidth: lw, cap: .round, join: .round, dash: nil
        )

        // 阴影侧
        let dy = mPx(m, 1.1 + 2.2 * (1.0 - u))
        let shadow = DashPath()
        for i in 0..<segs {
            let uu = toDouble(i) / toDouble(segs)
            let wx = -48.0 + 96.0 * uu
            let wy = dSin(wx * 0.085 + u * 7.0) * 0.42
            let q = scProj(cam, wx, wy, Z)
            if i == 0 {
                shadow.moveTo(q.x, q.y + dy)
            } else {
                shadow.lineTo(q.x, q.y + dy)
            }
        }
        canvas.strokePath(
            path: shadow, color: rgba(8.0, 18.0, 38.0, 0.30 * (1.0 - u) + 0.05),
            lineWidth: lw, cap: .round, join: .round, dash: nil
        )
    }

    // 雪地微光雪晶
    let sparkle = 110
    for i in 0..<sparkle {
        let hx = scBits(i, 301.0)
        let hy = scBits(i, 307.0)
        let px = hx * W
        let depth = hy * hy
        let py = top + H * 0.02 + (H - top - H * 0.02) * depth
        let tw = dSin(t * (1.3 + scBits(i, 311.0) * 2.6) + toDouble(i) * 1.7)
        if tw < 0.15 {
            continue
        }
        let rr = mPx(m, 0.45 + 0.85 * scBits(i, 317.0))
        let alpha = (0.16 + 0.34 * tw) * (0.35 + 0.65 * depth)
        canvas.fillCircle(cx: px, cy: py, radius: rr, color: rgba(214.0, 238.0, 255.0, alpha))
        if scBits(i, 331.0) > 0.90 {
            canvas.fillCircle(cx: px, cy: py, radius: rr * 2.6, color: rgba(196.0, 226.0, 255.0, alpha * 0.30))
        }
    }

    // 脚印
    for i in 0..<11 {
        let u = toDouble(i) / 10.0
        let px = W * (0.16 + 0.50 * u) + dSin(u * 6.0) * W * 0.035
        let py = H - (H - top) * (0.10 + 0.72 * u)
        let rr = mPx(m, 2.2 + 2.0 * u)
        scFillEllipse(
            canvas: canvas, cx: px, cy: py, rx: rr * 1.35, ry: rr * 0.75,
            color: rgba(12.0, 26.0, 48.0, 0.22)
        )
        scFillEllipse(
            canvas: canvas, cx: px, cy: py - rr * 0.35, rx: rr * 1.15, ry: rr * 0.55,
            color: rgba(200.0, 226.0, 255.0, 0.10)
        )
    }

    // 树影
    let shadowC = scProj(cam, SC_TREE_X + 0.7, 0.0, SC_TREE_Z)
    let shR = cam.focal / SC_TREE_Z * 3.7
    scFillEllipse(
        canvas: canvas, cx: shadowC.x, cy: shadowC.y,
        rx: shR, ry: shR * 0.24, color: rgba(5.0, 12.0, 28.0, 0.36)
    )

    // 树底雪堆（冷白，带暗边与高光）
    let moundC = scProj(cam, SC_TREE_X, 0.0, SC_TREE_Z + 0.3)
    let mdR = cam.focal / SC_TREE_Z * 4.6
    scFillEllipse(canvas: canvas, cx: moundC.x, cy: moundC.y + mdR * 0.02, rx: mdR * 1.02, ry: mdR * 0.30, color: rgba(120.0, 156.0, 200.0, 0.42))
    scFillEllipse(canvas: canvas, cx: moundC.x, cy: moundC.y, rx: mdR * 0.94, ry: mdR * 0.26, color: rgba(196.0, 220.0, 248.0, 0.88))
    scFillEllipse(canvas: canvas, cx: moundC.x - mdR * 0.16, cy: moundC.y - mdR * 0.06, rx: mdR * 0.56, ry: mdR * 0.14, color: rgba(240.0, 250.0, 255.0, 0.70))

    // 树底暖色反光（金色）
    canvas.drawRadialGlow(
        cx: moundC.x, cy: moundC.y,
        radius: mdR * 1.55,
        innerColor: rgba(255.0, 190.0, 104.0, 0.16 + 0.06 * dSin(t * 0.8) + 0.04 * nitro),
        outerColor: rgba(255.0, 160.0, 70.0, 0.0)
    )

    // 前景雪堆（明暗过渡 + 暗边）
    for k in 0..<3 {
        let u = toDouble(k) / 2.0
        let yBase = H * (0.86 + 0.085 * u)
        let amp = H * (0.030 - 0.006 * u)
        let p = DashPath()
        let segs = 14
        for i in 0..<segs {
            let uu = toDouble(i) / toDouble(segs - 1)
            let px = W * uu
            let py = yBase - dSin(uu * DASH_PI * (1.6 + u)) * amp - amp * 0.3
            if i == 0 {
                p.moveTo(px, py)
            } else {
                p.lineTo(px, py)
            }
        }
        p.lineTo(W, H + mPx(m, 4.0))
        p.lineTo(0.0, H + mPx(m, 4.0))
        p.close()
        canvas.fillPath(path: p, color: rgba(178.0, 204.0, 236.0, 0.24 + 0.10 * u))
        canvas.strokePath(
            path: p, color: rgba(226.0, 242.0, 255.0, 0.30 + 0.16 * u),
            lineWidth: mLine(m, 1.2), cap: .round, join: .round, dash: nil
        )
    }
}

// MARK: - 远处木屋

private func scDrawCabin(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double) {
    let m = ctx.metrics
    let anchor = scProj(cam, 15.5, 0.0, 44.0)
    let s = cam.focal / 44.0
    let bw = 5.6 * s
    let bh = 3.4 * s
    let bx = anchor.x - bw * 0.5
    let by = anchor.y - bh

    // 暖光外溢
    canvas.drawRadialGlow(
        cx: bx + bw * 0.5, cy: by + bh * 0.55,
        radius: bw * 2.1,
        innerColor: rgba(255.0, 176.0, 82.0, 0.18), outerColor: rgba(255.0, 150.0, 60.0, 0.0)
    )

    // 墙体
    canvas.fillRect(rect: DashRect(x: bx, y: by, width: bw, height: bh), color: rgba(26.0, 20.0, 18.0, 1.0))
    for i in 0..<4 {
        let ly = by + bh * (0.22 + 0.20 * toDouble(i))
        let p = DashPath()
        p.moveTo(bx, ly)
        p.lineTo(bx + bw, ly)
        canvas.strokePath(
            path: p, color: rgba(70.0, 52.0, 40.0, 0.45),
            lineWidth: mLine(m, 0.8), cap: .round, join: .round, dash: nil
        )
    }

    // 雪顶
    let roof = DashPath()
    roof.moveTo(bx - bw * 0.14, by + bh * 0.04)
    roof.lineTo(bx + bw * 0.5, by - bh * 0.56)
    roof.lineTo(bx + bw * 1.14, by + bh * 0.04)
    roof.close()
    canvas.fillPath(path: roof, color: rgba(224.0, 238.0, 255.0, 0.95))
    canvas.strokePath(
        path: roof, color: rgba(150.0, 184.0, 226.0, 0.55),
        lineWidth: mLine(m, 1.0), cap: .round, join: .round, dash: nil
    )

    // 冰柱
    for i in 0..<5 {
        let ix = bx + bw * (0.14 + 0.18 * toDouble(i))
        let ih = bh * (0.10 + 0.05 * scBits(i, 401.0))
        let p = DashPath()
        p.moveTo(ix, by + bh * 0.04)
        p.lineTo(ix + mPx(m, 0.8), by + bh * 0.04 + ih)
        p.lineTo(ix + mPx(m, 1.6), by + bh * 0.04)
        p.close()
        canvas.fillPath(path: p, color: rgba(214.0, 236.0, 255.0, 0.55))
    }

    // 窗：暖光
    let winW = bw * 0.22
    let winH = bh * 0.34
    let flicker = 0.82 + 0.18 * dSin(t * 2.3)
    let wy = by + bh * 0.34
    let wx1 = bx + bw * 0.16
    let wx2 = bx + bw * 0.60
    canvas.fillRect(rect: DashRect(x: wx1, y: wy, width: winW, height: winH), color: rgba(255.0, 206.0, 118.0, flicker))
    canvas.fillRect(rect: DashRect(x: wx2, y: wy, width: winW, height: winH), color: rgba(255.0, 194.0, 104.0, flicker * 0.92))
    let mull = DashPath()
    mull.moveTo(wx1 + winW * 0.5, wy)
    mull.lineTo(wx1 + winW * 0.5, wy + winH)
    canvas.strokePath(path: mull, color: rgba(40.0, 26.0, 20.0, 0.90), lineWidth: mLine(m, 1.2), cap: .round, join: .round, dash: nil)

    // 烟囱 + 炊烟
    let chW = bw * 0.15
    let chX = bx + bw * 0.72
    let chY = by - bh * 0.54
    canvas.fillRect(rect: DashRect(x: chX, y: chY, width: chW, height: bh * 0.30), color: rgba(44.0, 34.0, 28.0, 1.0))
    canvas.fillRect(rect: DashRect(x: chX - chW * 0.08, y: chY - bh * 0.05, width: chW * 1.16, height: bh * 0.09), color: rgba(228.0, 240.0, 255.0, 0.92))
    for i in 0..<4 {
        let u = toDouble(i) / 4.0
        let smokeY = chY - bh * (0.14 + 0.30 * u) + dSin(t * 0.7 + u * 3.0) * bh * 0.03
        let smokeX = chX + chW * 0.5 + dSin(t * 0.5 + u * 2.0) * bw * 0.06
        scFillEllipse(
            canvas: canvas, cx: smokeX, cy: smokeY,
            rx: bw * (0.06 + 0.05 * u), ry: bw * (0.045 + 0.04 * u),
            color: rgba(200.0, 214.0, 236.0, 0.16 * (1.0 - u))
        )
    }
}

// MARK: - 圣诞树：金绿粒子堆叠主体

private func scDrawTreeBody(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    let pxPerUnit = cam.focal / SC_TREE_Z
    let m = ctx.metrics

    // 1. 深色锥体底衬（保持锥形轮廓与体积）
    let silhouette = DashPath()
    let segs = 14
    let bl = scProj(cam, SC_TREE_X - SC_TREE_BASE_R * 0.96, SC_TREE_BASE_Y, SC_TREE_Z)
    silhouette.moveTo(bl.x, bl.y)
    for i in 0..<segs {
        let u = toDouble(i) / toDouble(segs)
        let y = SC_TREE_BASE_Y + (SC_TREE_TOP - SC_TREE_BASE_Y) * u
        let r = scTreeRadiusAt(y) * 0.96
        let q = scProj(cam, SC_TREE_X - r, y, SC_TREE_Z)
        silhouette.lineTo(q.x, q.y)
    }
    for i in 0..<segs {
        let u = 1.0 - toDouble(i) / toDouble(segs)
        let y = SC_TREE_BASE_Y + (SC_TREE_TOP - SC_TREE_BASE_Y) * u
        let r = scTreeRadiusAt(y) * 0.96
        let q = scProj(cam, SC_TREE_X + r, y, SC_TREE_Z)
        silhouette.lineTo(q.x, q.y)
    }
    silhouette.close()
    canvas.fillPath(path: silhouette, color: rgba(6.0, 30.0, 26.0, 0.80))

    // 2. 树干
    let trunkR = 0.44
    for i in 0..<8 {
        let a0 = toDouble(i) * (DASH_PI * 2.0 / 8.0)
        let a1 = toDouble(i + 1) * (DASH_PI * 2.0 / 8.0)
        let p0 = scProj(cam, SC_TREE_X + dCos(a0) * trunkR, 2.0, SC_TREE_Z + dSin(a0) * trunkR)
        let p1 = scProj(cam, SC_TREE_X + dCos(a1) * trunkR, 2.0, SC_TREE_Z + dSin(a1) * trunkR)
        let p2 = scProj(cam, SC_TREE_X + dCos(a1) * trunkR * 0.9, 0.0, SC_TREE_Z + dSin(a1) * trunkR * 0.9)
        let p3 = scProj(cam, SC_TREE_X + dCos(a0) * trunkR * 0.9, 0.0, SC_TREE_Z + dSin(a0) * trunkR * 0.9)
        let path = DashPath()
        path.moveTo(p0.x, p0.y)
        path.lineTo(p1.x, p1.y)
        path.lineTo(p2.x, p2.y)
        path.lineTo(p3.x, p3.y)
        path.close()
        let shade = 0.42 + 0.58 * (0.5 + 0.5 * dCos(a0 + 0.6))
        canvas.fillPath(path: path, color: mixColor(rgba(22.0, 13.0, 9.0), rgba(74.0, 48.0, 30.0), shade))
    }

    // 3. 螺旋粒子外层
    let spiralN = 780
    for i in 0..<spiralN {
        let uRaw = toDouble(i) / toDouble(spiralN - 1)
        // 面积加权：树体越靠底周长越大，按 r 分布投放粒子避免底部空洞
        let u = dClamp(uRaw * uRaw * 0.62 + uRaw * 0.38, 0.0, 1.0)
        let y = SC_TREE_BASE_Y + 0.14 + (SC_TREE_TOP - SC_TREE_BASE_Y - 0.36) * u
        let r = scTreeRadiusAt(y)
        let ang = u * (DASH_PI * 2.0 * 9.6) + t * 0.24 + toDouble(i % 3) * 0.42
        let jitter = 0.82 + scBits(i, 5.0) * 0.34
        let rr = r * jitter
        let X = SC_TREE_X + dCos(ang) * rr
        let Z = SC_TREE_Z + dSin(ang) * rr
        let p = scProj(cam, X, y + (scBits(i, 7.0) - 0.5) * 0.10, Z)

        let depth = 0.5 - 0.5 * dSin(ang)
        let sizeBase = 0.030 + scBits(i, 11.0) * 0.082
        let rad = dClamp(pxPerUnit * sizeBase * (0.70 + 0.56 * depth), 0.55, 7.2)
        let flick = 0.5 + 0.5 * dSin(t * (1.5 + scBits(i, 17.0) * 2.6) + toDouble(i) * 0.9)

        var col = rgba(255.0, 206.0, 118.0, 1.0)
        let fam = scBits(i, 23.0)
        if fam < 0.28 {
            col = rgba(255.0, 192.0, 104.0, 1.0)
        } else if fam < 0.46 {
            col = rgba(255.0, 233.0, 172.0, 1.0)
        } else if fam < 0.78 {
            col = rgba(255.0, 253.0, 242.0, 1.0)
        } else if fam < 0.93 {
            col = rgba(158.0, 248.0, 128.0, 1.0)
        } else {
            col = rgba(116.0, 240.0, 200.0, 1.0)
        }
        let baseA = (0.44 + 0.54 * depth) * (0.46 + 0.54 * flick)
        if flick > 0.66 || rad > 2.2 {
            canvas.fillCircle(cx: p.x, cy: p.y, radius: rad * 3.0, color: withAlpha(col, 0.13 * baseA))
        }
        canvas.fillCircle(cx: p.x, cy: p.y, radius: rad, color: withAlpha(col, 0.94 * baseA))
        if scBits(i, 29.0) > 0.945 && flick > 0.62 {
            scDrawSparkle(
                canvas: canvas, ctx: ctx, x: p.x, y: p.y,
                arm: dMax(rad * 2.4, mPx(m, 1.3)),
                alpha: 0.34 * baseA * flick,
                color: rgba(255.0, 242.0, 204.0, 1.0)
            )
        }
    }

    // 4. 随机散点内层（密度补足）
    let shellN = 520
    for i in 0..<shellN {
        let h1 = scBits(i, 41.0)
        let h2 = scBits(i, 47.0)
        let h3 = scBits(i, 53.0)
        let u = dClamp(h1 * h1 * 0.55 + h1 * 0.45, 0.0, 1.0)
        let y = SC_TREE_BASE_Y + 0.20 + (SC_TREE_TOP - SC_TREE_BASE_Y - 0.46) * u
        let r = scTreeRadiusAt(y) * (0.38 + 0.60 * h2)
        let ang = h2 * DASH_PI * 2.0 + t * 0.10 + h3 * 1.4
        let X = SC_TREE_X + dCos(ang) * r
        let Z = SC_TREE_Z + dSin(ang) * r
        let p = scProj(cam, X, y, Z)
        let depth = 0.5 - 0.5 * dSin(ang)
        let rad = dClamp(pxPerUnit * (0.024 + 0.052 * h3) * (0.68 + 0.62 * depth), 0.5, 5.2)
        let flick = 0.42 + 0.58 * dSin(t * (1.1 + h3 * 2.8) + toDouble(i) * 1.31)
        var col = rgba(255.0, 210.0, 130.0, 1.0)
        if h3 < 0.42 {
            col = rgba(170.0, 250.0, 134.0, 1.0)
        } else if h3 > 0.82 {
            col = rgba(255.0, 252.0, 236.0, 1.0)
        }
        let a = (0.28 + 0.46 * depth) * (0.40 + 0.60 * flick)
        canvas.fillCircle(cx: p.x, cy: p.y, radius: rad, color: withAlpha(col, a))
    }

    // 4b. 金粉微粒（极小尺寸 + 强闪烁，制造密集亮片质感）
    let dustN = 520
    for i in 0..<dustN {
        let h1 = scBits(i, 71.0)
        let h2 = scBits(i, 73.0)
        let h3 = scBits(i, 79.0)
        let ub = dClamp(h1 * h1 * 0.60 + h1 * 0.40, 0.0, 1.0)
        let y = SC_TREE_BASE_Y + 0.10 + (SC_TREE_TOP - SC_TREE_BASE_Y - 0.24) * ub
        let r = scTreeRadiusAt(y) * (0.10 + 0.96 * h2)
        let ang = h3 * DASH_PI * 2.0 - t * 0.05 + h1 * 2.2
        let p = scProj(cam, SC_TREE_X + dCos(ang) * r, y, SC_TREE_Z + dSin(ang) * r)
        let tw = dSin(t * (2.2 + h2 * 5.0) + toDouble(i) * 2.1)
        if tw < -0.35 {
            continue
        }
        let dpr = 0.5 - 0.5 * dSin(ang)
        let rad = dClamp(pxPerUnit * (0.012 + 0.020 * h3) * (0.70 + 0.60 * dpr), 0.35, 2.2)
        let a = (0.12 + 0.46 * dMax(0.0, tw)) * (0.55 + 0.45 * dpr)
        canvas.fillCircle(cx: p.x, cy: p.y, radius: rad, color: rgba(255.0, 226.0, 156.0, a))
    }

    // 5. 树芯柔光
    let coreN = 28
    for i in 0..<coreN {
        let u = toDouble(i) / toDouble(coreN - 1)
        let y = SC_TREE_BASE_Y + 0.6 + (SC_TREE_TOP - SC_TREE_BASE_Y - 1.1) * u
        let ang = scBits(i, 61.0) * DASH_PI * 2.0 + t * 0.2
        let r = scTreeRadiusAt(y) * 0.36
        let p = scProj(cam, SC_TREE_X + dCos(ang) * r, y, SC_TREE_Z + dSin(ang) * r)
        let rad = pxPerUnit * (0.16 + 0.10 * scBits(i, 67.0))
        let pulse = 0.55 + 0.45 * dSin(t * 1.2 + toDouble(i) * 0.8)
        canvas.fillCircle(cx: p.x, cy: p.y, radius: rad, color: rgba(255.0, 226.0, 160.0, 0.16 * pulse))
    }

    // 6. 分层暗带（强化层次）
    for k in 0..<3 {
        let y = SC_TREE_BASE_Y + (SC_TREE_TOP - SC_TREE_BASE_Y) * (0.33 + 0.22 * toDouble(k))
        let r = scTreeRadiusAt(y)
        let c = scProj(cam, SC_TREE_X, y, SC_TREE_Z)
        scFillEllipse(
            canvas: canvas, cx: c.x, cy: c.y,
            rx: pxPerUnit * r * 0.98, ry: pxPerUnit * r * 0.16,
            color: rgba(2.0, 16.0, 14.0, 0.16)
        )
    }
}

// MARK: - 树体金色雾光

private func scDrawTreeHaze(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    let pxPerUnit = cam.focal / SC_TREE_Z
    for k in 0..<6 {
        let u = toDouble(k) / 5.0
        let y = SC_TREE_BASE_Y + 0.5 + (SC_TREE_TOP - SC_TREE_BASE_Y - 1.0) * u
        let c = scProj(cam, SC_TREE_X, y, SC_TREE_Z)
        let rad = pxPerUnit * (2.9 - 2.0 * u)
        let pulse = 0.82 + 0.18 * dSin(t * 0.9 + u * 3.4)
        canvas.drawRadialGlow(
            cx: c.x, cy: c.y, radius: rad,
            innerColor: rgba(255.0, 188.0, 96.0, (0.085 + 0.045 * (1.0 - u)) * pulse + 0.030 * nitro),
            outerColor: rgba(255.0, 150.0, 60.0, 0.0)
        )
    }
    let center = scProj(cam, SC_TREE_X, SC_TREE_BASE_Y + 3.2, SC_TREE_Z)
    canvas.drawRadialGlow(
        cx: center.x, cy: center.y,
        radius: pxPerUnit * 5.6,
        innerColor: rgba(255.0, 196.0, 110.0, 0.075), outerColor: rgba(255.0, 160.0, 70.0, 0.0)
    )
}


// MARK: - 树顶亮星（金色光晕 + 十字星芒）

private func scDrawTreeStar(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    let m = ctx.metrics
    let pxPerUnit = cam.focal / SC_TREE_Z
    let c = scProj(cam, SC_TREE_X, SC_TREE_TOP + 0.10, SC_TREE_Z)
    let breathe = 0.84 + 0.16 * dSin(t * 1.7)
    let starR = pxPerUnit * 0.34 * (0.94 + 0.10 * breathe)

    // 多层光晕
    canvas.drawRadialGlow(
        cx: c.x, cy: c.y, radius: starR * 9.5,
        innerColor: rgba(255.0, 206.0, 128.0, 0.13 + 0.05 * breathe + 0.05 * nitro),
        outerColor: rgba(255.0, 170.0, 80.0, 0.0)
    )
    canvas.drawRadialGlow(
        cx: c.x, cy: c.y, radius: starR * 4.6,
        innerColor: rgba(255.0, 236.0, 186.0, 0.30 + 0.12 * breathe),
        outerColor: rgba(255.0, 200.0, 120.0, 0.0)
    )
    canvas.drawRadialGlow(
        cx: c.x, cy: c.y, radius: starR * 1.9,
        innerColor: rgba(255.0, 252.0, 240.0, 0.72),
        outerColor: rgba(255.0, 226.0, 168.0, 0.0)
    )

    // 长十字星芒
    let longArm = starR * (7.4 + 0.8 * breathe)
    let hg = DashPath()
    hg.moveTo(c.x - longArm, c.y)
    hg.lineTo(c.x + longArm, c.y)
    canvas.strokePath(
        path: hg, color: rgba(255.0, 226.0, 160.0, 0.34 + 0.10 * breathe),
        lineWidth: mLine(m, 1.6), cap: .round, join: .round, dash: nil
    )
    let vg = DashPath()
    vg.moveTo(c.x, c.y - longArm)
    vg.lineTo(c.x, c.y + longArm)
    canvas.strokePath(
        path: vg, color: rgba(255.0, 226.0, 160.0, 0.34 + 0.10 * breathe),
        lineWidth: mLine(m, 1.6), cap: .round, join: .round, dash: nil
    )

    // 短十字星芒（45 度）
    let shortArm = starR * 3.2
    let d1 = 0.70710678
    let dg1 = DashPath()
    dg1.moveTo(c.x - shortArm * d1, c.y - shortArm * d1)
    dg1.lineTo(c.x + shortArm * d1, c.y + shortArm * d1)
    canvas.strokePath(
        path: dg1, color: rgba(255.0, 240.0, 200.0, 0.20),
        lineWidth: mLine(m, 1.1), cap: .round, join: .round, dash: nil
    )
    let dg2 = DashPath()
    dg2.moveTo(c.x - shortArm * d1, c.y + shortArm * d1)
    dg2.lineTo(c.x + shortArm * d1, c.y - shortArm * d1)
    canvas.strokePath(
        path: dg2, color: rgba(255.0, 240.0, 200.0, 0.20),
        lineWidth: mLine(m, 1.1), cap: .round, join: .round, dash: nil
    )

    // 五角星本体（10 顶点）
    let star = DashPath()
    for i in 0..<10 {
        let ang = -DASH_PI * 0.5 + toDouble(i) * (DASH_PI / 5.0)
        let rr = starR * (0.42 + 0.58 * toDouble(1 - i % 2))
        let pX = c.x + dCos(ang) * rr
        let pY = c.y + dSin(ang) * rr
        if i == 0 {
            star.moveTo(pX, pY)
        } else {
            star.lineTo(pX, pY)
        }
    }
    star.close()
    canvas.fillPath(path: star, color: rgba(255.0, 244.0, 210.0, 0.96))
    canvas.strokePath(
        path: star, color: rgba(255.0, 208.0, 120.0, 0.80),
        lineWidth: mLine(m, 1.0), cap: .round, join: .round, dash: nil
    )

    // 环绕小闪
    for i in 0..<7 {
        let ang = toDouble(i) * (DASH_PI * 2.0 / 7.0) + t * 0.55
        let rr = starR * (2.9 + 0.5 * scBits(i, 701.0))
        let pX = c.x + dCos(ang) * rr
        let pY = c.y + dSin(ang) * rr * 0.82
        let tw = 0.4 + 0.6 * dSin(t * 2.2 + toDouble(i) * 1.9)
        canvas.fillCircle(cx: pX, cy: pY, radius: mPx(m, 0.9 + 1.0 * tw), color: rgba(255.0, 240.0, 200.0, 0.30 + 0.45 * tw))
    }
}

// MARK: - 釉面彩球

private func scDrawBauble(
    canvas: DashCanvas, ctx: DashThemeContext,
    cx: Double, cy: Double, r: Double,
    tint: DashColor, t: Double, phase: Double
) {
    // 球身：暗底
    canvas.fillCircle(cx: cx, cy: cy, radius: r, color: mixColor(tint, rgba(6.0, 8.0, 16.0), 0.62))
    // 主体
    canvas.fillCircle(cx: cx, cy: cy - r * 0.04, radius: r * 0.94, color: tint)
    // 内圈加深（体积）
    canvas.fillCircle(cx: cx + r * 0.16, cy: cy + r * 0.18, radius: r * 0.70, color: mixColor(tint, rgba(4.0, 6.0, 14.0), 0.40))
    // 釉面下缘反射光
    canvas.fillCircle(cx: cx - r * 0.22, cy: cy + r * 0.34, radius: r * 0.34, color: withAlpha(mixColor(tint, rgba(255.0, 255.0, 255.0), 0.72), 0.42))
    // 主高光
    canvas.fillCircle(cx: cx - r * 0.34, cy: cy - r * 0.36, radius: r * 0.34, color: rgba(255.0, 255.0, 255.0, 0.86))
    canvas.fillCircle(cx: cx - r * 0.40, cy: cy - r * 0.42, radius: r * 0.17, color: rgba(255.0, 255.0, 255.0, 0.98))
    // 副反光点
    let tw = 0.45 + 0.55 * dSin(t * 1.5 + phase)
    canvas.fillCircle(cx: cx + r * 0.38, cy: cy - r * 0.30, radius: r * 0.13, color: rgba(255.0, 255.0, 255.0, 0.36 + 0.30 * tw))
    // 轮廓描边
    let ring = DashPath()
    let seg = 18
    for i in 0..<seg {
        let ang = toDouble(i) * (DASH_PI * 2.0 / toDouble(seg))
        let pX = cx + dCos(ang) * r
        let pY = cy + dSin(ang) * r
        if i == 0 {
            ring.moveTo(pX, pY)
        } else {
            ring.lineTo(pX, pY)
        }
    }
    ring.close()
    canvas.strokePath(
        path: ring, color: withAlpha(mixColor(tint, rgba(255.0, 255.0, 255.0), 0.55), 0.55),
        lineWidth: mLine(ctx.metrics, 0.9), cap: .round, join: .round, dash: nil
    )
    // 金属吊帽
    canvas.fillRect(
        rect: DashRect(x: cx - r * 0.22, y: cy - r * 1.14, width: r * 0.44, height: r * 0.26),
        color: rgba(214.0, 180.0, 108.0, 0.95)
    )
    // 半球外光
    canvas.drawRadialGlow(
        cx: cx, cy: cy, radius: r * 2.6,
        innerColor: withAlpha(tint, 0.16 * (0.6 + 0.4 * tw)),
        outerColor: withAlpha(tint, 0.0)
    )
}

// MARK: - 松果

private func scDrawPineCone(canvas: DashCanvas, ctx: DashThemeContext, cx: Double, cy: Double, h: Double) {
    let m = ctx.metrics
    scFillEllipse(canvas: canvas, cx: cx, cy: cy, rx: h * 0.30, ry: h * 0.52, color: rgba(72.0, 44.0, 22.0, 1.0))
    let rows = 5
    for r in 0..<rows {
        let u = toDouble(r) / toDouble(rows)
        let ry = cy - h * 0.34 + h * 0.70 * u
        let cols = 3
        for c in 0..<cols {
            let off = (toDouble(c) - 1.0) * h * 0.16
            let rr = h * (0.115 - 0.022 * u)
            scFillEllipse(
                canvas: canvas, cx: cx + off, cy: ry,
                rx: rr * 1.25, ry: rr * 0.85,
                color: rgba(112.0, 70.0, 34.0, 0.96)
            )
            scFillEllipse(
                canvas: canvas, cx: cx + off - rr * 0.22, cy: ry - rr * 0.28,
                rx: rr * 0.72, ry: rr * 0.42,
                color: rgba(206.0, 158.0, 92.0, 0.55)
            )
        }
    }
    let top = DashPath()
    top.moveTo(cx, cy - h * 0.62)
    top.lineTo(cx + h * 0.10, cy - h * 0.40)
    top.lineTo(cx - h * 0.10, cy - h * 0.40)
    top.close()
    canvas.fillPath(path: top, color: rgba(150.0, 200.0, 140.0, 0.85))
    canvas.strokePath(
        path: top, color: rgba(200.0, 240.0, 190.0, 0.55),
        lineWidth: mLine(m, 0.9), cap: .round, join: .round, dash: nil
    )
}

// MARK: - 迷你礼物盒

private func scDrawMiniGift(canvas: DashCanvas, ctx: DashThemeContext, cx: Double, cy: Double, s: Double, t: Double, phase: Double) {
    let m = ctx.metrics
    let w = s
    let h = s * 0.82
    canvas.fillRect(rect: DashRect(x: cx - w * 0.5, y: cy - h, width: w, height: h), color: rgba(196.0, 46.0, 54.0, 1.0))
    canvas.fillRect(rect: DashRect(x: cx + w * 0.16, y: cy - h, width: w * 0.34, height: h), color: rgba(126.0, 24.0, 32.0, 1.0))
    canvas.fillRect(rect: DashRect(x: cx - w * 0.5 - w * 0.10, y: cy - h - h * 0.20, width: w * 1.20, height: h * 0.20), color: rgba(222.0, 176.0, 88.0, 1.0))
    canvas.fillRect(rect: DashRect(x: cx - w * 0.09, y: cy - h, width: w * 0.18, height: h), color: rgba(240.0, 198.0, 108, 1.0))
    let tw = 0.5 + 0.5 * dSin(t * 1.4 + phase)
    canvas.fillCircle(cx: cx, cy: cy - h * 1.24, radius: s * 0.22, color: rgba(255.0, 226.0, 140.0, 0.55 + 0.35 * tw))
    canvas.drawRadialGlow(
        cx: cx, cy: cy - h * 0.5, radius: s * 2.0,
        innerColor: rgba(255.0, 150.0, 120.0, 0.12 * tw), outerColor: rgba(255.0, 120.0, 80.0, 0.0)
    )
    canvas.strokePath(
        path: scBox(cx - w * 0.5, cy - h, w, h), color: rgba(255.0, 214.0, 168.0, 0.30),
        lineWidth: mLine(m, 0.8), cap: .round, join: .round, dash: nil
    )
}

// MARK: - 树上挂饰总装（釉面球 / 松果 / 礼物 / 灯串）

private func scDrawOrnaments(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double) {
    let pxPerUnit = cam.focal / SC_TREE_Z
    let m = ctx.metrics

    // 垂挂灯串：三重螺旋
    for strand in 0..<3 {
        let turns = 4.6
        let segs = 54
        let base = 0.30 + 0.26 * toDouble(strand)
        var prevX = 0.0
        var prevY = 0.0
        for i in 0..<segs {
            let u = toDouble(i) / toDouble(segs)
            let y = SC_TREE_BASE_Y + 0.55 + (SC_TREE_TOP - SC_TREE_BASE_Y - 1.4) * u
            let r = scTreeRadiusAt(y) * 1.02
            let ang = u * (DASH_PI * 2.0 * turns) + base + t * 0.12
            let p = scProj(cam, SC_TREE_X + dCos(ang) * r, y, SC_TREE_Z + dSin(ang) * r)
            if i > 0 {
                let link = DashPath()
                link.moveTo(prevX, prevY)
                link.lineTo(p.x, p.y)
                canvas.strokePath(
                    path: link, color: rgba(212.0, 170.0, 96.0, 0.32),
                    lineWidth: mLine(m, 1.1), cap: .round, join: .round, dash: nil
                )
            }
            prevX = p.x
            prevY = p.y
            if i % 6 == 0 {
                let tw = 0.45 + 0.55 * dSin(t * (2.0 + scBits(i, 809.0)) + toDouble(i) * 1.4 + base)
                let rr = mPx(m, 1.2 + 1.6 * tw)
                canvas.drawRadialGlow(
                    cx: p.x, cy: p.y, radius: rr * 4.6,
                    innerColor: rgba(255.0, 214.0, 128.0, 0.30 * tw), outerColor: rgba(255.0, 170.0, 80.0, 0.0)
                )
                canvas.fillCircle(cx: p.x, cy: p.y, radius: rr, color: rgba(255.0, 246.0, 214.0, 0.78 + 0.20 * tw))
            }
        }
    }

    // 釉面彩球
    let baubleN = 26
    for i in 0..<baubleN {
        let u = scBits(i, 803.0)
        let y = SC_TREE_BASE_Y + 0.75 + (SC_TREE_TOP - SC_TREE_BASE_Y - 2.0) * u
        let r = scTreeRadiusAt(y) * (0.60 + 0.46 * scBits(i, 811.0))
        let ang = scBits(i, 821.0) * DASH_PI * 2.0 + t * 0.06
        let p = scProj(cam, SC_TREE_X + dCos(ang) * r, y, SC_TREE_Z + dSin(ang) * r)
        let depth = 0.5 - 0.5 * dSin(ang)
        let rad = dClamp(pxPerUnit * (0.135 + 0.095 * scBits(i, 829.0)) * (0.72 + 0.50 * depth), 1.6, 13.0)
        let hue = scBits(i, 839.0)
        var tint = rgba(208.0, 44.0, 52.0, 0.97)
        if hue < 0.26 {
            tint = rgba(212.0, 46.0, 54.0, 0.97)
        } else if hue < 0.50 {
            tint = rgba(196.0, 168.0, 92.0, 0.97)
        } else if hue < 0.72 {
            tint = rgba(66.0, 150.0, 72.0, 0.97)
        } else if hue < 0.88 {
            tint = rgba(84.0, 152.0, 210.0, 0.97)
        } else {
            tint = rgba(226.0, 218.0, 232.0, 0.97)
        }
        // 吊线
        let hook = DashPath()
        hook.moveTo(p.x, p.y - rad * 1.15)
        hook.lineTo(p.x, p.y - rad * 2.05)
        canvas.strokePath(
            path: hook, color: rgba(212.0, 176.0, 112.0, 0.52),
            lineWidth: mLine(m, 0.9), cap: .round, join: .round, dash: nil
        )
        scDrawBauble(canvas: canvas, ctx: ctx, cx: p.x, cy: p.y, r: rad, tint: tint, t: t, phase: toDouble(i) * 1.7)
    }

    // 松果
    let coneN = 12
    for i in 0..<coneN {
        let u = scBits(i, 853.0)
        let y = SC_TREE_BASE_Y + 0.85 + (SC_TREE_TOP - SC_TREE_BASE_Y - 2.2) * u
        let r = scTreeRadiusAt(y) * (0.66 + 0.40 * scBits(i, 857.0))
        let ang = scBits(i, 859.0) * DASH_PI * 2.0 + 0.9
        let p = scProj(cam, SC_TREE_X + dCos(ang) * r, y, SC_TREE_Z + dSin(ang) * r)
        let h = dClamp(pxPerUnit * 0.30 * (0.7 + 0.5 * (0.5 - 0.5 * dSin(ang))), 3.0, 22.0)
        scDrawPineCone(canvas: canvas, ctx: ctx, cx: p.x, cy: p.y, h: h)
    }

    // 迷你礼物盒
    let giftN = 6
    for i in 0..<giftN {
        let u = scBits(i, 863.0)
        let y = SC_TREE_BASE_Y + 0.65 + (SC_TREE_TOP - SC_TREE_BASE_Y - 2.8) * u * 0.7
        let r = scTreeRadiusAt(y) * (0.80 + 0.22 * scBits(i, 867.0))
        let ang = scBits(i, 869.0) * DASH_PI * 2.0 + 2.2
        let p = scProj(cam, SC_TREE_X + dCos(ang) * r, y, SC_TREE_Z + dSin(ang) * r)
        let s = dClamp(pxPerUnit * 0.26 * (0.72 + 0.5 * (0.5 - 0.5 * dSin(ang))), 3.0, 20.0)
        scDrawMiniGift(canvas: canvas, ctx: ctx, cx: p.x, cy: p.y, s: s, t: t, phase: toDouble(i) * 2.1)
    }
}

// MARK: - 树下礼物堆

private func scDrawGifts(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double) {
    let m = ctx.metrics
    let specs = [
        rgba(196.0, 42.0, 50.0), rgba(206.0, 164.0, 82.0), rgba(58.0, 132.0, 74.0),
        rgba(72.0, 116.0, 186.0), rgba(186.0, 62.0, 108.0), rgba(206.0, 196.0, 172.0)
    ]
    let dxs = [-3.05, -1.72, 0.42, 1.98, 3.25, 0.15]
    let dzs = [21.4, 22.4, 21.0, 22.2, 21.6, 23.2]
    let sw = [1.05, 0.86, 0.74, 1.14, 0.80, 0.62]
    let sh = [0.78, 0.66, 0.58, 0.86, 0.62, 0.50]

    for i in 0..<6 {
        let X = SC_TREE_X + dxs[i]
        let Z = dzs[i]
        let w = sw[i]
        let h = sh[i]
        let s = cam.focal / Z

        // 落影
        let sh0 = scProj(cam, X, 0.0, Z)
        scFillEllipse(
            canvas: canvas, cx: sh0.x, cy: sh0.y,
            rx: s * w * 0.72, ry: s * w * 0.20, color: rgba(4.0, 10.0, 24.0, 0.42)
        )

        let pLB = scProj(cam, X - w * 0.5, 0.0, Z + w * 0.5)
        let pRB = scProj(cam, X + w * 0.5, 0.0, Z + w * 0.5)
        let pRT = scProj(cam, X + w * 0.5, h, Z + w * 0.5)
        let pLT = scProj(cam, X - w * 0.5, h, Z + w * 0.5)
        let pRF = scProj(cam, X + w * 0.5, 0.0, Z - w * 0.5)
        let pLF = scProj(cam, X - w * 0.5, 0.0, Z - w * 0.5)

        // 前面
        let frontPath = DashPath()
        frontPath.moveTo(pLB.x, pLB.y)
        frontPath.lineTo(pRB.x, pRB.y)
        frontPath.lineTo(pRT.x, pRT.y)
        frontPath.lineTo(pLT.x, pLT.y)
        frontPath.close()
        canvas.fillPath(path: frontPath, color: mixColor(specs[i], rgba(10.0, 14.0, 24.0), 0.34))

        // 右侧面
        let sidePath = DashPath()
        sidePath.moveTo(pRB.x, pRB.y)
        sidePath.lineTo(pRF.x, pRF.y)
        sidePath.lineTo(pRF.x, pRF.y - s * h)
        sidePath.lineTo(pRT.x, pRT.y)
        sidePath.close()
        canvas.fillPath(path: sidePath, color: mixColor(specs[i], rgba(10.0, 14.0, 24.0), 0.58))

        // 顶面
        let topPath = DashPath()
        topPath.moveTo(pLT.x, pLT.y)
        topPath.lineTo(pRT.x, pRT.y)
        topPath.lineTo(pRF.x, pRF.y - s * h)
        topPath.lineTo(pLF.x, pLF.y - s * h)
        topPath.close()
        canvas.fillPath(path: topPath, color: mixColor(specs[i], rgba(255.0, 244.0, 226.0), 0.60))

        // 缎带（正面竖条 + 横向）
        canvas.strokePath(
            path: scSeg(pLB.x + (pRB.x - pLB.x) * 0.5, pLB.y, pRT.x - (pRT.x - pLT.x) * 0.5, pLT.y),
            color: rgba(248.0, 214.0, 130.0, 0.92),
            lineWidth: mLine(m, 2.2), cap: .round, join: .round, dash: nil
        )
        canvas.strokePath(
            path: scSeg(pLB.x, pLB.y - (pLB.y - pLT.y) * 0.46, pRB.x, pRB.y - (pRB.y - pRT.y) * 0.46),
            color: rgba(248.0, 214.0, 130.0, 0.92),
            lineWidth: mLine(m, 2.2), cap: .round, join: .round, dash: nil
        )

        // 蝴蝶结
        let knotX = pLB.x + (pRB.x - pLB.x) * 0.5
        let knotY = pLB.y - (pLB.y - pLT.y) * 0.46
        scFillEllipse(canvas: canvas, cx: knotX - s * w * 0.16, cy: knotY - s * h * 0.16, rx: s * w * 0.18, ry: s * h * 0.16, color: rgba(252.0, 222.0, 142.0, 0.95))
        scFillEllipse(canvas: canvas, cx: knotX + s * w * 0.16, cy: knotY - s * h * 0.16, rx: s * w * 0.18, ry: s * h * 0.16, color: rgba(252.0, 222.0, 142.0, 0.95))

        // 雪顶
        scFillEllipse(
            canvas: canvas, cx: (pLT.x + pRT.x) * 0.5, cy: pLT.y - s * h * 0.08,
            rx: dAbs(pRT.x - pLT.x) * 0.50, ry: s * h * 0.14,
            color: rgba(232.0, 244.0, 255, 0.92)
        )
        // 暖光溢出
        let tw = 0.55 + 0.45 * dSin(t * 1.1 + toDouble(i))
        canvas.drawRadialGlow(
            cx: (pLB.x + pRB.x) * 0.5, cy: pLB.y - s * h * 0.4,
            radius: dAbs(pRB.x - pLB.x) * 1.5,
            innerColor: withAlpha(specs[i], 0.10 * tw), outerColor: withAlpha(specs[i], 0.0)
        )
    }
}

// MARK: - 红围巾雪人

private func scDrawSnowman(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double) {
    let m = ctx.metrics
    let X = SC_TREE_X - 5.85
    let Z = 17.4
    let s = cam.focal / Z

    let sh0 = scProj(cam, X, 0.0, Z)
    scFillEllipse(canvas: canvas, cx: sh0.x, cy: sh0.y, rx: s * 1.05, ry: s * 0.30, color: rgba(4.0, 10.0, 24.0, 0.40))

    let baseY = SC_TREE_BASE_Y * 0.92
    let bottom = scProj(cam, X, baseY * 0.34, Z)
    let mid = scProj(cam, X, baseY * 0.86, Z)
    let head = scProj(cam, X, baseY * 1.30, Z)

    let rB = s * 0.62
    let rM = s * 0.46
    let rH = s * 0.34

    // 身体渐变球
    canvas.fillCircle(cx: bottom.x, cy: bottom.y, radius: rB, color: rgba(180.0, 202.0, 232.0, 0.96))
    scFillEllipse(canvas: canvas, cx: bottom.x - rB * 0.28, cy: bottom.y - rB * 0.34, rx: rB * 0.52, ry: rB * 0.46, color: rgba(246.0, 252.0, 255, 0.94))
    canvas.fillCircle(cx: mid.x, cy: mid.y, radius: rM, color: rgba(196.0, 216.0, 244.0, 0.96))
    scFillEllipse(canvas: canvas, cx: mid.x - rM * 0.28, cy: mid.y - rM * 0.34, rx: rM * 0.50, ry: rM * 0.44, color: rgba(250.0, 253.0, 255, 0.96))
    canvas.fillCircle(cx: head.x, cy: head.y, radius: rH, color: rgba(204.0, 222.0, 246.0, 0.97))
    scFillEllipse(canvas: canvas, cx: head.x - rH * 0.26, cy: head.y - rH * 0.32, rx: rH * 0.48, ry: rH * 0.42, color: rgba(252.0, 254.0, 255, 0.97))

    // 眼睛 + 嘴
    canvas.fillCircle(cx: head.x - rH * 0.30, cy: head.y - rH * 0.10, radius: rH * 0.11, color: rgba(10.0, 14.0, 22.0, 0.92))
    canvas.fillCircle(cx: head.x + rH * 0.30, cy: head.y - rH * 0.10, radius: rH * 0.11, color: rgba(10.0, 14.0, 22.0, 0.92))
    canvas.fillCircle(cx: head.x - rH * 0.34, cy: head.y - rH * 0.14, radius: rH * 0.045, color: rgba(255.0, 255.0, 255.0, 0.85))
    canvas.fillCircle(cx: head.x + rH * 0.26, cy: head.y - rH * 0.14, radius: rH * 0.045, color: rgba(255.0, 255.0, 255.0, 0.85))

    // 胡萝卜鼻
    let nose = DashPath()
    nose.moveTo(head.x, head.y + rH * 0.04)
    nose.lineTo(head.x + rH * 0.66, head.y + rH * 0.16)
    nose.lineTo(head.x, head.y + rH * 0.26)
    nose.close()
    canvas.fillPath(path: nose, color: rgba(240.0, 138.0, 46.0, 0.98))

    // 红围巾
    let sc0 = scProj(cam, X, baseY * 1.06, Z)
    scFillEllipse(canvas: canvas, cx: sc0.x, cy: sc0.y, rx: rM * 1.06, ry: rM * 0.30, color: rgba(198.0, 38.0, 44.0, 0.96))
    scFillEllipse(canvas: canvas, cx: sc0.x, cy: sc0.y - rM * 0.10, rx: rM * 1.00, ry: rM * 0.22, color: rgba(232.0, 60.0, 64.0, 0.96))
    let flapX = sc0.x + rM * 0.55
    let flap = DashPath()
    flap.moveTo(flapX, sc0.y + rM * 0.06)
    flap.lineTo(flapX + rM * 0.30, sc0.y + rM * 0.94 + dSin(t * 1.4) * mPx(m, 2.0))
    flap.lineTo(flapX - rM * 0.12, sc0.y + rM * 0.92 + dSin(t * 1.4) * mPx(m, 2.0))
    flap.lineTo(flapX - rM * 0.18, sc0.y + rM * 0.06)
    flap.close()
    canvas.fillPath(path: flap, color: rgba(210.0, 42.0, 48.0, 0.96))
    // 流苏
    for i in 0..<4 {
        let fx = flapX - rM * 0.14 + rM * 0.11 * toDouble(i)
        let fy = sc0.y + rM * 0.90 + dSin(t * 1.4) * mPx(m, 2.0)
        canvas.strokePath(
            path: scSeg(fx, fy, fx + mPx(m, 0.8), fy + rM * 0.16),
            color: rgba(214.0, 54.0, 58.0, 0.92),
            lineWidth: mLine(m, 1.2), cap: .round, join: .round, dash: nil
        )
    }

    // 帽子
    let hatY = head.y - rH * 0.92
    canvas.fillRect(rect: DashRect(x: head.x - rH * 1.02, y: hatY, width: rH * 2.04, height: rH * 0.34), color: rgba(196.0, 34.0, 40.0, 0.98))
    let capP = DashPath()
    capP.moveTo(head.x - rH * 0.90, hatY)
    capP.lineTo(head.x - rH * 0.62, hatY - rH * 0.78)
    capP.lineTo(head.x + rH * 0.58, hatY - rH * 0.78)
    capP.lineTo(head.x + rH * 0.90, hatY)
    capP.close()
    canvas.fillPath(path: capP, color: rgba(214.0, 46.0, 52.0, 0.98))
    canvas.fillCircle(cx: head.x + rH * 0.62, cy: hatY - rH * 0.80, radius: rH * 0.22, color: rgba(250.0, 252.0, 255.0, 0.98))

    // 纽扣
    for i in 0..<3 {
        let by = mid.y - rM * 0.10 + rM * 0.40 * toDouble(i)
        canvas.fillCircle(cx: mid.x, cy: by, radius: rM * 0.10, color: rgba(12.0, 16.0, 26.0, 0.88))
    }

    // 树枝手臂
    let armL = scProj(cam, X - 0.86, baseY * 0.92, Z)
    canvas.strokePath(
        path: scSeg(mid.x, mid.y, armL.x, armL.y - mPx(m, 4.0)),
        color: rgba(78.0, 52.0, 32.0, 0.96), lineWidth: mLine(m, 1.8),
        cap: .round, join: .round, dash: nil
    )
    let armR = scProj(cam, X + 0.92, baseY * 1.00, Z)
    canvas.strokePath(
        path: scSeg(mid.x, mid.y, armR.x, armR.y - mPx(m, 5.0)),
        color: rgba(78.0, 52.0, 32.0, 0.96), lineWidth: mLine(m, 1.8),
        cap: .round, join: .round, dash: nil
    )
}

// MARK: - 驯鹿

private func scDrawReindeer(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double) {
    let m = ctx.metrics
    let X = SC_TREE_X + 6.55
    let Z = 19.6
    let s = cam.focal / Z

    let anchor = scProj(cam, X, 0.0, Z)
    scFillEllipse(canvas: canvas, cx: anchor.x, cy: anchor.y, rx: s * 0.92, ry: s * 0.24, color: rgba(4.0, 10.0, 24.0, 0.38))

    let bodyC = scProj(cam, X, 2.10, Z)
    let bodyRX = s * 0.72
    let bodyRY = s * 0.40
    scFillEllipse(canvas: canvas, cx: bodyC.x, cy: bodyC.y, rx: bodyRX, ry: bodyRY, color: rgba(96.0, 62.0, 38.0, 0.98))
    scFillEllipse(canvas: canvas, cx: bodyC.x - bodyRX * 0.22, cy: bodyC.y - bodyRY * 0.30, rx: bodyRX * 0.62, ry: bodyRY * 0.46, color: rgba(140.0, 100.0, 68.0, 0.42))

    // 头
    let headC = scProj(cam, X - 0.80, 2.66, Z)
    canvas.fillCircle(cx: headC.x, cy: headC.y, radius: s * 0.27, color: rgba(104.0, 68.0, 42.0, 0.98))
    // 口鼻
    let muz = DashPath()
    muz.moveTo(headC.x - s * 0.10, headC.y - s * 0.06)
    muz.lineTo(headC.x - s * 0.46, headC.y + s * 0.02)
    muz.lineTo(headC.x - s * 0.44, headC.y + s * 0.14)
    muz.lineTo(headC.x - s * 0.08, headC.y + s * 0.14)
    muz.close()
    canvas.fillPath(path: muz, color: rgba(58.0, 38.0, 26.0, 0.98))
    canvas.fillCircle(cx: headC.x - s * 0.42, cy: headC.y + s * 0.02, radius: s * 0.055, color: rgba(230.0, 86.0, 82.0, 0.92))
    // 眼
    canvas.fillCircle(cx: headC.x - s * 0.12, cy: headC.y - s * 0.06, radius: s * 0.045, color: rgba(248.0, 226.0, 150.0, 0.95))

    // 鹿角（多叉）
    let hornBase = scProj(cam, X - 0.62, 2.92, Z)
    for k in 0..<2 {
        let dir = 1.0 - 2.0 * toDouble(k)
        let tipX = hornBase.x + dir * s * 0.46
        let tipY = hornBase.y - s * 0.98
        canvas.strokePath(
            path: scSeg(hornBase.x, hornBase.y, tipX, tipY),
            color: rgba(158.0, 128.0, 92.0, 0.94),
            lineWidth: mLine(m, 1.6), cap: .round, join: .round, dash: nil
        )
        for j in 0..<3 {
            let u = 0.30 + 0.30 * toDouble(j)
            let bx = hornBase.x + (tipX - hornBase.x) * u
            let by = hornBase.y + (tipY - hornBase.y) * u
            let dx = dir * s * (0.26 - 0.06 * toDouble(j))
            let dy = -s * (0.30 - 0.04 * toDouble(j))
            canvas.strokePath(
                path: scSeg(bx, by, bx + dx, by + dy),
                color: rgba(158.0, 128.0, 92.0, 0.90),
                lineWidth: mLine(m, 1.3), cap: .round, join: .round, dash: nil
            )
        }
    }

    // 腿
    for i in 0..<4 {
        let lx = X - 0.52 + 0.38 * toDouble(i)
        let top = scProj(cam, lx, 1.80, Z)
        let bot = scProj(cam, lx, 0.0, Z)
        canvas.strokePath(
            path: scSeg(top.x, top.y, bot.x, bot.y),
            color: rgba(84.0, 54.0, 34.0, 0.96),
            lineWidth: mLine(m, 2.2), cap: .round, join: .round, dash: nil
        )
    }

    // 尾巴
    let tail = scProj(cam, X + 0.72, 2.24, Z)
    scFillEllipse(canvas: canvas, cx: tail.x, cy: tail.y, rx: s * 0.14, ry: s * 0.16, color: rgba(228.0, 204.0, 170.0, 0.92))

    // 背上暖光（若有雪）
    let tw = 0.5 + 0.5 * dSin(t * 1.0)
    canvas.drawRadialGlow(
        cx: bodyC.x, cy: bodyC.y - bodyRY * 0.6, radius: s * 1.5,
        innerColor: rgba(255.0, 196.0, 120.0, 0.06 * tw), outerColor: rgba(255.0, 170.0, 90.0, 0.0)
    )
}


// MARK: - 基础绘图小工具

private func scSeg(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> DashPath {
    let p = DashPath()
    p.moveTo(x0, y0)
    p.lineTo(x1, y1)
    return p
}

private func scBox(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> DashPath {
    let p = DashPath()
    p.moveTo(x, y)
    p.lineTo(x + w, y)
    p.lineTo(x + w, y + h)
    p.lineTo(x, y + h)
    p.close()
    return p
}

// MARK: - 十字星芒小闪（粒子高光用）

private func scDrawSparkle(
    canvas: DashCanvas, ctx: DashThemeContext,
    x: Double, y: Double, arm: Double, alpha: Double, color: DashColor
) {
    if alpha < 0.02 {
        return
    }
    let w = mLine(ctx.metrics, 0.9)
    let hp = DashPath()
    hp.moveTo(x - arm, y)
    hp.lineTo(x + arm, y)
    canvas.strokePath(
        path: hp, color: withAlpha(color, alpha),
        lineWidth: w, cap: .round, join: .round, dash: nil
    )
    let vp = DashPath()
    vp.moveTo(x, y - arm)
    vp.lineTo(x, y + arm)
    canvas.strokePath(
        path: vp, color: withAlpha(color, alpha),
        lineWidth: w, cap: .round, join: .round, dash: nil
    )
}

// MARK: - 画面压角（暗边收束，提升纵深与高级感）

private func scDrawVignette(canvas: DashCanvas, ctx: DashThemeContext, nitro: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let a = 0.46 - 0.14 * nitro
    canvas.fillLinearGradient(
        rect: DashRect(x: 0.0, y: 0.0, width: W, height: H * 0.24),
        x1: 0.0, y1: 0.0, x2: 0.0, y2: H * 0.24,
        colors: [rgba(1.0, 3.0, 9.0, a), rgba(1.0, 3.0, 9.0, 0.0)],
        locations: [0.0, 1.0]
    )
    canvas.fillLinearGradient(
        rect: DashRect(x: 0.0, y: H * 0.78, width: W, height: H * 0.22),
        x1: 0.0, y1: H * 0.78, x2: 0.0, y2: H,
        colors: [rgba(1.0, 3.0, 9.0, 0.0), rgba(1.0, 3.0, 9.0, a * 0.92)],
        locations: [0.0, 1.0]
    )
    canvas.fillLinearGradient(
        rect: DashRect(x: 0.0, y: 0.0, width: W * 0.14, height: H),
        x1: 0.0, y1: 0.0, x2: W * 0.14, y2: 0.0,
        colors: [rgba(1.0, 3.0, 9.0, a * 0.72), rgba(1.0, 3.0, 9.0, 0.0)],
        locations: [0.0, 1.0]
    )
    canvas.fillLinearGradient(
        rect: DashRect(x: W * 0.86, y: 0.0, width: W * 0.14, height: H),
        x1: W * 0.86, y1: 0.0, x2: W, y2: 0.0,
        colors: [rgba(1.0, 3.0, 9.0, 0.0), rgba(1.0, 3.0, 9.0, a * 0.72)],
        locations: [0.0, 1.0]
    )
}

// MARK: - 落雪（三层视差 + 风偏 + 近景光斑）

private func scDrawSnowfall(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics
    let wind = 0.55 + 0.45 * dSin(t * 0.37)
    let boost = 1.0 + 1.15 * nitro

    // 远层
    for i in 0..<96 {
        let seed = scBits(i, 901.0)
        let speed = mPx(m, 16.0 + 26.0 * seed) * boost
        let ySpan = H * (0.86 + 0.3 * seed)
        var py = dRem(scBits(i, 907.0) * ySpan + t * speed, ySpan)
        py = py - H * 0.04
        let sway = dSin(t * (0.7 + seed * 1.2) + toDouble(i)) * mPx(m, 9.0) * wind
        let px = dRem(scBits(i, 911.0) * W + sway + t * mPx(m, 5.0) * wind, W)
        let rr = mPx(m, 0.6 + 0.9 * seed)
        canvas.fillCircle(cx: px, cy: py, radius: rr, color: rgba(216.0, 234.0, 255.0, 0.34 + 0.30 * seed))
    }

    // 中层
    for i in 0..<56 {
        let seed = scBits(i, 921.0)
        let speed = mPx(m, 40.0 + 60.0 * seed) * boost
        let ySpan = H * 1.1
        var py = dRem(scBits(i, 927.0) * ySpan + t * speed, ySpan) - H * 0.05
        let sway = dSin(t * (1.0 + seed * 1.6) + toDouble(i) * 1.3) * mPx(m, 16.0) * wind
        let px = dRem(scBits(i, 931.0) * W + sway + t * mPx(m, 12.0) * wind, W)
        let rr = mPx(m, 1.3 + 1.6 * seed)
        canvas.fillCircle(cx: px, cy: py, radius: rr * 1.9, color: rgba(200.0, 224.0, 255.0, 0.16))
        canvas.fillCircle(cx: px, cy: py, radius: rr, color: rgba(240.0, 248.0, 255.0, 0.52 + 0.32 * seed))
    }

    // 近层（大光斑，带轻微模糊感）
    for i in 0..<22 {
        let seed = scBits(i, 941.0)
        let speed = mPx(m, 96.0 + 130.0 * seed) * boost
        let ySpan = H * 1.25
        let py = dRem(scBits(i, 947.0) * ySpan + t * speed, ySpan) - H * 0.08
        let sway = dSin(t * (1.2 + seed * 1.9) + toDouble(i) * 2.1) * mPx(m, 26.0) * wind
        let px = dRem(scBits(i, 951.0) * W + sway + t * mPx(m, 22.0) * wind, W)
        let rr = mPx(m, 2.6 + 2.6 * seed)
        canvas.drawRadialGlow(
            cx: px, cy: py, radius: rr * 3.2,
            innerColor: rgba(236.0, 246.0, 255, 0.30), outerColor: rgba(200.0, 226.0, 255, 0.0)
        )
        canvas.fillCircle(cx: px, cy: py, radius: rr, color: rgba(252.0, 254.0, 255, 0.88))
    }
}

// MARK: - 高空雪橇 + 圣诞老人（氮气抬头可见）

private func scDrawSleigh(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    let m = ctx.metrics
    let a = dClamp(nitro * 1.15, 0.0, 1.0)
    if a < 0.02 {
        return
    }
    let W = ctx.screen.width
    let H = ctx.screen.height
    let bob = dSin(t * 1.15) * mPx(m, 5.0)
    // 氮气抬头推近后放大雪橇，保证圣诞老人可辨识
    let s = mPx(m, 50.0) * (0.90 + 0.30 * a)
    // 顶部丝带遮挡带底边
    let bandH = dMax(mPx(m, 34.0), ctx.screen.topInset + mPx(m, 12.0))
    // 圣诞老人：画面上方偏左，避开顶部遮挡带，5 寸屏再避开右侧 642..844 / 44..260
    var manX = W * 0.215 + dSin(t * 0.37) * mPx(m, 6.0)
    let isFiveInch = ctx.screen.physicalInches > 4.4 && ctx.screen.physicalInches < 5.6
    if isFiveInch {
        manX = dMin(manX, W * 0.34)
    }
    var manY = bandH + mPx(m, 124.0) + (1.0 - a) * mPx(m, 74.0) + bob
    manY = dMax(manY, bandH + mPx(m, 66.0))
    manY = dMin(manY, H * 0.54)
    // 由圣诞老人位置反推雪橇基准点（圣诞老人坐于座舱偏左）
    let cx = manX - s * 0.30
    let cy = manY - s * 0.16

    // 拖尾光带
    for i in 0..<16 {
        let u = toDouble(i) / 16.0
        let tx = cx - s * (1.6 + 3.4 * u)
        let ty = cy - s * 0.10 - dSin(t * 1.6 + u * 5.0) * s * 0.10 + u * s * 0.18
        let rr = s * (0.34 - 0.24 * u)
        canvas.fillCircle(cx: tx, cy: ty, radius: rr, color: rgba(226.0, 240.0, 255, 0.30 * a * (1.0 - u)))
    }
    for i in 0..<7 {
        let u = toDouble(i) / 6.0
        canvas.drawRadialGlow(
            cx: cx - s * (1.2 + 3.6 * u), cy: cy + u * s * 0.20 + mPx(m, 2.0),
            radius: s * 1.4,
            innerColor: rgba(255.0, 208.0, 130.0, 0.14 * a * (1.0 - u)),
            outerColor: rgba(255.0, 180.0, 90.0, 0.0)
        )
    }

    // 雪橇底板
    let runner = DashPath()
    runner.moveTo(cx - s * 0.05, cy + s * 0.86)
    runner.quadTo(cx + s * 0.86, cy + s * 0.96, cx + s * 1.16, cy + s * 0.52)
    canvas.strokePath(
        path: runner, color: rgba(214.0, 178.0, 106, 0.95 * a),
        lineWidth: mLine(m, 3.0), cap: .round, join: .round, dash: nil
    )
    let bodyP = DashPath()
    bodyP.moveTo(cx - s * 0.02, cy + s * 0.82)
    bodyP.lineTo(cx + s * 1.02, cy + s * 0.72)
    bodyP.lineTo(cx + s * 1.16, cy + s * 0.20)
    bodyP.quadTo(cx + s * 0.60, cy + s * 0.44, cx - s * 0.02, cy + s * 0.50)
    bodyP.close()
    canvas.fillPath(path: bodyP, color: rgba(176.0, 32.0, 40.0, 0.97 * a))

    // 圣诞老人（位置由上方 manX / manY 统一决定）
    canvas.fillCircle(cx: manX, cy: manY - s * 0.30, radius: s * 0.26, color: rgba(250.0, 206.0, 176.0, 0.97 * a))
    let beard = DashPath()
    beard.moveTo(manX - s * 0.24, manY - s * 0.26)
    beard.quadTo(manX, manY + s * 0.16, manX + s * 0.24, manY - s * 0.26)
    beard.close()
    canvas.fillPath(path: beard, color: rgba(246.0, 250.0, 255.0, 0.96 * a))
    canvas.fillCircle(cx: manX, cy: manY - s * 0.34, radius: s * 0.075, color: rgba(228.0, 54.0, 58.0, 0.96 * a))
    // 帽
    let hatP = DashPath()
    hatP.moveTo(manX - s * 0.26, manY - s * 0.50)
    hatP.lineTo(manX + s * 0.26, manY - s * 0.50)
    hatP.lineTo(manX + s * 0.44, manY - s * 0.80)
    hatP.close()
    canvas.fillPath(path: hatP, color: rgba(200.0, 34.0, 42.0, 0.97 * a))
    canvas.fillCircle(cx: manX + s * 0.44, cy: manY - s * 0.82, radius: s * 0.09, color: rgba(252.0, 252.0, 255.0, 0.96 * a))
    // 绒球与口袋暖光
    canvas.drawRadialGlow(
        cx: manX, cy: manY - s * 0.2, radius: s * 1.5,
        innerColor: rgba(255.0, 190.0, 120, 0.16 * a), outerColor: rgba(255.0, 160.0, 90.0, 0.0)
    )

    // 前方驯鹿剪影
    let dx = cx + s * 2.05
    let dy = cy + s * 0.18
    let bodyD = DashPath()
    bodyD.moveTo(dx - s * 0.62, dy - s * 0.05)
    bodyD.quadTo(dx - s * 0.20, dy - s * 0.42, dx + s * 0.42, dy - s * 0.26)
    bodyD.quadTo(dx + s * 0.72, dy - s * 0.16, dx + s * 0.66, dy + s * 0.06)
    bodyD.quadTo(dx + s * 0.10, dy + s * 0.28, dx - s * 0.55, dy + s * 0.16)
    bodyD.close()
    canvas.fillPath(path: bodyD, color: rgba(126.0, 88.0, 62.0, 0.97 * a))
    for k in 0..<4 {
        let lx = dx - s * 0.46 + toDouble(k) * s * 0.34
        let swing = dSin(t * 3.2 + toDouble(k) * 1.5) * s * 0.12
        canvas.strokePath(
            path: scSeg(lx, dy + s * 0.14, lx + swing, dy + s * 0.60),
            color: rgba(96.0, 66.0, 46.0, 0.95 * a),
            lineWidth: mLine(m, 2.0), cap: .round, join: .round, dash: nil
        )
    }
    canvas.strokePath(
        path: scSeg(dx + s * 0.48, dy - s * 0.20, dx + s * 0.86, dy - s * 0.56),
        color: rgba(126.0, 88.0, 62.0, 0.97 * a),
        lineWidth: mLine(m, 6.0), cap: .round, join: .round, dash: nil
    )
    canvas.fillCircle(cx: dx + s * 0.92, cy: dy - s * 0.60, radius: s * 0.16, color: rgba(136.0, 96.0, 68.0, 0.97 * a))
    for side in 0..<2 {
        let dirX = 1.0 - 2.0 * toDouble(side)
        canvas.strokePath(
            path: scSeg(dx + s * 0.92 + dirX * s * 0.05, dy - s * 0.70, dx + s * 0.92 + dirX * s * 0.40, dy - s * 1.02),
            color: rgba(232.0, 214.0, 176.0, 0.92 * a),
            lineWidth: mLine(m, 1.8), cap: .round, join: .round, dash: nil
        )
    }
    canvas.fillCircle(cx: dx + s * 1.04, cy: dy - s * 0.55, radius: s * 0.06, color: rgba(255.0, 92.0, 92.0, 0.96 * a))
    canvas.drawRadialGlow(
        cx: dx + s * 1.04, cy: dy - s * 0.55, radius: s * 0.42,
        innerColor: rgba(255.0, 80.0, 80.0, 0.30 * a), outerColor: rgba(255.0, 60.0, 60.0, 0.0)
    )

    // 星尘尾迹
    for i in 0..<24 {
        let u = scBits(i, 961.0)
        let px = cx - s * (0.4 + 4.2 * u)
        let py = cy + s * (0.2 + 0.5 * scBits(i, 967.0)) + dSin(t * 2.0 + u * 6.0) * s * 0.12
        let tw = 0.5 + 0.5 * dSin(t * 3.0 + toDouble(i))
        canvas.fillCircle(cx: px, cy: py, radius: mPx(m, 0.8 + 1.1 * u), color: rgba(255.0, 240.0, 200.0, 0.42 * a * tw))
    }
}

// MARK: - 霓虹手写标题

private func scDrawTitle(canvas: DashCanvas, ctx: DashThemeContext, t: Double, nitro: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics
    let navMix = dClamp(ctx.fx.navMix, 0.0, 1.0)
    let alpha = (1.0 - 0.35 * navMix) * (0.94 + 0.06 * dSin(t * 1.1))
    if alpha < 0.05 {
        return
    }
    let px = W * 0.225
    let py = H * 0.350 - H * 0.052 * nitro
    let size = mSp(m, 31.0)
    let titleText = "Merry Christmas"

    // 外光晕（大范围暖金雾光）
    canvas.drawRadialGlow(
        cx: px, cy: py - size * 0.22, radius: size * 5.2,
        innerColor: rgba(255.0, 170.0, 78.0, 0.15 * alpha + 0.05 * nitro),
        outerColor: rgba(255.0, 138.0, 56.0, 0.0)
    )

    // 第一层描边环（宽扩散，模拟霓虹灯管外泄）
    let off1 = mPx(m, 2.6)
    for i in 0..<12 {
        let ang = toDouble(i) * (DASH_PI / 6.0)
        canvas.drawText(
            text: titleText,
            x: px + dCos(ang) * off1, y: py + dSin(ang) * off1,
            size: size,
            weight: .heavy,
            color: rgba(255.0, 168.0, 74.0, 0.16 * alpha),
            align: .center,
            monoDigits: false,
            glowColor: nil,
            skew: -0.04, kern: 0.0
        )
    }

    // 第二层描边环（内圈收紧）
    let off2 = mPx(m, 1.1)
    for i in 0..<8 {
        let ang = toDouble(i) * (DASH_PI / 4.0)
        canvas.drawText(
            text: titleText,
            x: px + dCos(ang) * off2, y: py + dSin(ang) * off2,
            size: size,
            weight: .heavy,
            color: rgba(255.0, 220.0, 154.0, 0.26 * alpha),
            align: .center,
            monoDigits: false,
            glowColor: nil,
            skew: -0.04, kern: 0.0
        )
    }

    // 主体（白热心 + 金色外发光，手写斜切）
    canvas.drawText(
        text: titleText,
        x: px, y: py,
        size: size,
        weight: .heavy,
        color: rgba(255.0, 245.0, 216.0, 0.97 * alpha),
        align: .center,
        monoDigits: false,
        glowColor: rgba(255.0, 168.0, 72.0, 0.78 * alpha),
        skew: -0.04, kern: 0.0
    )

    // 手绘感下划线（双层不等宽弧线 + 收尾亮点）
    let uw = size * 3.55
    let uy = py + size * 0.46
    let swash = DashPath()
    swash.moveTo(px - uw, uy + size * 0.10)
    swash.quadTo(px, uy + size * 0.46, px + uw, uy - size * 0.02)
    canvas.strokePath(
        path: swash, color: rgba(255.0, 196.0, 104.0, 0.42 * alpha),
        lineWidth: mLine(m, 1.2), cap: .round, join: .round, dash: nil
    )
    let swash2 = DashPath()
    swash2.moveTo(px - uw * 0.72, uy + size * 0.28)
    swash2.quadTo(px, uy + size * 0.56, px + uw * 0.66, uy + size * 0.12)
    canvas.strokePath(
        path: swash2, color: rgba(255.0, 236.0, 186.0, 0.22 * alpha),
        lineWidth: mLine(m, 0.8), cap: .round, join: .round, dash: nil
    )
    canvas.fillCircle(cx: px - uw, cy: uy + size * 0.10, radius: mPx(m, 1.3), color: rgba(255.0, 226.0, 160.0, 0.55 * alpha))
    canvas.fillCircle(cx: px + uw, cy: uy - size * 0.02, radius: mPx(m, 1.1), color: rgba(255.0, 226.0, 160.0, 0.45 * alpha))

    // 副标题
    canvas.drawText(
        text: "SNOWY NIGHT",
        x: px, y: py + size * 1.42,
        size: mSp(m, 10.0),
        weight: .bold,
        color: rgba(190.0, 220.0, 250.0, 0.50 * alpha),
        align: .center,
        monoDigits: false,
        glowColor: rgba(120.0, 170.0, 240.0, 0.28 * alpha),
        skew: 0.06, kern: 0.0
    )

    // 标题周围细碎闪点
    for i in 0..<12 {
        let uu = scBits(i, 971.0)
        let ang = uu * DASH_PI * 2.0 + t * 0.4
        let rr = size * (1.5 + 1.5 * scBits(i, 977.0))
        let sx = px + dCos(ang) * rr
        let sy = py - size * 0.2 + dSin(ang) * rr * 0.55
        let tw = 0.4 + 0.6 * dSin(t * 2.4 + toDouble(i) * 1.7)
        canvas.fillCircle(cx: sx, cy: sy, radius: mPx(m, 0.7 + 0.9 * tw), color: rgba(255.0, 232.0, 186.0, 0.34 * alpha * tw))
    }
}

// MARK: - HUD

private func scDrawHud(canvas: DashCanvas, ctx: DashThemeContext, speed: Double, nitro: Double, t: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics
    let navMix = dClamp(ctx.fx.navMix, 0.0, 1.0)
    let alpha = 1.0 - 0.30 * navMix
    if alpha < 0.05 {
        return
    }

    // 底部状态栏高度与位置（避开系统底部安全区）
    let dockH = mPx(m, 52.0)
    let dockY = H - dMax(dockH + mPx(m, 8.0), ctx.screen.bottomInset + dockH * 0.55)
    let safeTop = dMax(mPx(m, 12.0), ctx.screen.topInset + mPx(m, 8.0))
    let safeBot = dockY - mPx(m, 28.0)
    let ringR = dMin(dMin(W, H) * 0.185, dMax(mPx(m, 38.0), (safeBot - safeTop) * 0.34))
    let cx = W * 0.245
    let cy = safeBot - ringR

    let gold = rgba(255.0, 219.0, 150.0)
    let snowBlue = rgba(198.0, 226.0, 255.0)

    canvas.drawRadialGlow(
        cx: cx, cy: cy, radius: ringR * 1.6,
        innerColor: rgba(150.0, 178.0, 232.0, 0.16 * alpha),
        outerColor: rgba(120.0, 140.0, 200.0, 0.0)
    )

    let startDeg = 140.0
    let sweepDeg = 260.0
    let trackW = mLine(m, 6.4)
    canvas.drawArc(
        cx: cx, cy: cy, radius: ringR,
        startDeg: startDeg, endDeg: startDeg + sweepDeg,
        color: rgba(210.0, 230.0, 255.0, 0.20 * alpha),
        lineWidth: trackW, cap: .round
    )
    let maxScale = dMax(30.0, ctx.s.maxScaleKmh)
    let frac = dClamp(speed / maxScale, 0.0, 1.0)
    if frac > 0.004 {
        canvas.drawArc(
            cx: cx, cy: cy, radius: ringR,
            startDeg: startDeg, endDeg: startDeg + sweepDeg * frac,
            color: withAlpha(mixColor(snowBlue, gold, frac), 0.96 * alpha),
            lineWidth: trackW, cap: .round
        )
        canvas.drawRadialGlow(
            cx: cx, cy: cy, radius: ringR * 0.9,
            innerColor: withAlpha(gold, 0.10 * frac * alpha),
            outerColor: withAlpha(gold, 0.0)
        )
    }

    // 暖金环衬（呼应树体金光，避免 HUD 与主题脱节）
    canvas.drawArc(
        cx: cx, cy: cy, radius: ringR * 1.12,
        startDeg: startDeg - 6.0, endDeg: startDeg + sweepDeg + 6.0,
        color: rgba(255.0, 206.0, 132.0, 0.14 * alpha),
        lineWidth: mLine(m, 1.6), cap: .round
    )

    // 刻度
    for i in 0..<9 {
        let ang = startDeg + sweepDeg * (toDouble(i) / 8.0)
        let rad = ang * DASH_PI / 180.0
        let r0 = ringR * 0.86
        let r1 = ringR * 0.96
        canvas.strokePath(
            path: scSeg(cx + dCos(rad) * r0, cy + dSin(rad) * r0, cx + dCos(rad) * r1, cy + dSin(rad) * r1),
            color: rgba(206.0, 226.0, 255, 0.26 * alpha),
            lineWidth: mLine(m, 1.0), cap: .round, join: .round, dash: nil
        )
    }

    canvas.drawText(
        text: dashboardSpeedText(ctx.s),
        x: cx, y: cy - mPx(m, 2.0),
        size: mSp(m, 68.0),
        weight: .heavy,
        color: rgba(250.0, 253.0, 255.0, alpha),
        align: .center,
        monoDigits: true,
        glowColor: rgba(140.0, 186.0, 255.0, 0.45 * alpha),
        skew: 0.0, kern: 0.0
    )
    canvas.drawText(
        text: "km/h",
        x: cx, y: cy + ringR * 0.72,
        size: mSp(m, 12.5),
        weight: .heavy,
        color: rgba(198.0, 222.0, 252.0, 0.82 * alpha),
        align: .center,
        monoDigits: false,
        glowColor: nil,
        skew: 0.0, kern: 0.0
    )

    // 档位：礼物盒外框，档位文字居中（无数据不显示）
    scDrawGearGiftBox(
        canvas: canvas, ctx: ctx,
        cx: cx, centerY: cy - ringR - mPx(m, 50.0),
        alpha: alpha, t: t
    )

    // 功率条（时速表下方，无功率数据不显示）
    let barW = dMin(W * 0.36, ringR * 1.95)
    scDrawPowerBar(
        canvas: canvas, ctx: ctx, cx: cx,
        barY: cy + ringR + mPx(m, 7.0),
        barW: barW, alpha: alpha, t: t
    )

    // 底部状态栏：时间 / 里程 / 电量 / 温度 / 胎压
    scDrawStatusBar(
        canvas: canvas, ctx: ctx,
        dockY: dockY, dockH: dockH, alpha: alpha, t: t
    )

    // 氮气霜光
    if nitro > 0.03 {
        canvas.drawArc(
            cx: cx, cy: cy, radius: ringR * 1.20,
            startDeg: 0.0, endDeg: 360.0,
            color: rgba(190.0, 226.0, 255.0, 0.28 * nitro * alpha * (0.6 + 0.4 * dSin(t * 6.0))),
            lineWidth: mLine(m, 1.6), cap: .round
        )
    }

    // 霓虹标题
    scDrawTitle(canvas: canvas, ctx: ctx, t: t, nitro: nitro)
}

// MARK: - 档位运镜 / 礼物盒档位 / 功率条 / 底部状态栏 / 顶部丝带 / 启动开盒

// 档位序号：1 档平视、2 档仰视放大、3 档（含以上）俯视收远
private func scGearShotLevel(_ label: String) -> Double {
    let txt = label
    if txt == "D" || txt == "d" {
        return 3.0
    }
    if txt == "R" || txt == "r" || txt == "N" || txt == "n" || txt == "P" || txt == "p" {
        return 0.0
    }
    if txt == "1" || txt == "L1" || txt == "S" || txt == "s" {
        return 1.0
    }
    if txt == "2" {
        return 2.0
    }
    if txt == "3" {
        return 3.0
    }
    return 1.5
}

// 文本宽度粗估（用于底部状态栏横向排布，避免重叠）
private func scTextW(_ txt: String, _ size: Double) -> Double {
    return toDouble(strLen(txt)) * size * 0.72
}

// 数值文本（不用字符串插值）
private func scNumText(_ v: Double, _ digits: Int) -> String {
    if digits <= 0 {
        return String(roundInt(v))
    }
    var wholeDiv = 1
    var k = 0
    while k < digits {
        wholeDiv = wholeDiv * 10
        k = k + 1
    }
    let iv = roundInt(v * toDouble(wholeDiv))
    if wholeDiv <= 1 {
        return String(iv)
    }
    var neg = false
    var absV = iv
    if absV < 0 {
        neg = true
        absV = -absV
    }
    let head = absV / wholeDiv
    var tail = absV - head * wholeDiv
    var tailStr = String(tail)
    while strLen(tailStr) < digits {
        tailStr = "0" + tailStr
    }
    if neg {
        return "-" + String(head) + "." + tailStr
    }
    return String(head) + "." + tailStr
}

// 温度文本（带摄氏度符号，避免字符串插值）
private func scTempText(_ c: Double) -> String {
    return scNumText(c, 0) + "°C"
}

// 档位礼物盒（外框为礼盒，档位字在盒体正中）
private func scDrawGearGiftBox(
    canvas: DashCanvas,
    ctx: DashThemeContext,
    cx: Double,
    centerY: Double,
    alpha: Double,
    t: Double
) {
    let m = ctx.metrics
    let txt = ctx.effectiveGear.label
    if strLen(txt) == 0 {
        return
    }
    let breathe = 0.86 + 0.14 * dSin(t * 2.1)
    let bw = mPx(m, 68.0)
    let bh = mPx(m, 52.0)
    let lidH = mPx(m, 13.0)
    let boxTop = centerY - bh * 0.5
    let gold = rgba(255.0, 221.0, 154.0)
    let red = rgba(178.0, 28.0, 38.0)

    canvas.drawRadialGlow(
        cx: cx, cy: centerY + mPx(m, 3.0), radius: bw * 1.30,
        innerColor: rgba(255.0, 214.0, 150.0, 0.22 * alpha * breathe),
        outerColor: rgba(255.0, 190.0, 120.0, 0.0)
    )

    let body = DashPath()
    body.addRoundedRect(
        DashRect(x: cx - bw * 0.5, y: boxTop, width: bw, height: bh),
        mPx(m, 5.0)
    )
    canvas.fillPath(path: body, color: withAlpha(red, 0.94 * alpha))
    canvas.strokePath(
        path: body, color: withAlpha(gold, 0.86 * alpha),
        lineWidth: mLine(m, 1.6), cap: .round, join: .round, dash: nil
    )
    canvas.fillRect(
        rect: DashRect(x: cx - bw * 0.085, y: boxTop, width: bw * 0.17, height: bh),
        color: withAlpha(gold, 0.86 * alpha)
    )

    let lidTop = boxTop - lidH
    let lid = DashPath()
    lid.addRoundedRect(
        DashRect(x: cx - bw * 0.56, y: lidTop, width: bw * 1.12, height: lidH),
        mPx(m, 4.0)
    )
    canvas.fillPath(path: lid, color: rgba(202.0, 38.0, 48.0, 0.96 * alpha))
    canvas.strokePath(
        path: lid, color: withAlpha(gold, 0.92 * alpha),
        lineWidth: mLine(m, 1.5), cap: .round, join: .round, dash: nil
    )
    canvas.fillRect(
        rect: DashRect(x: cx - bw * 0.085, y: lidTop, width: bw * 0.17, height: lidH),
        color: withAlpha(gold, 0.92 * alpha)
    )

    let bowY = lidTop - mPx(m, 3.0)
    scFillEllipse(
        canvas: canvas, cx: cx - bw * 0.16, cy: bowY,
        rx: bw * 0.17, ry: bh * 0.10, color: withAlpha(gold, 0.90 * alpha)
    )
    scFillEllipse(
        canvas: canvas, cx: cx + bw * 0.16, cy: bowY,
        rx: bw * 0.17, ry: bh * 0.10, color: withAlpha(gold, 0.90 * alpha)
    )
    canvas.fillCircle(
        cx: cx, cy: bowY, radius: mPx(m, 3.6),
        color: rgba(255.0, 242.0, 214.0, 0.95 * alpha)
    )

    canvas.drawText(
        text: txt,
        x: cx, y: centerY + mSp(m, 26.0) * 0.34,
        size: mSp(m, 26.0),
        weight: .heavy,
        color: rgba(255.0, 250.0, 240.0, alpha),
        align: .center,
        monoDigits: true,
        glowColor: withAlpha(gold, 0.55 * alpha),
        skew: 0.0, kern: 0.0
    )
}

// 功率条：渐变条带 + 发光端头（无功率数据整条不显示）
private func scDrawPowerBar(
    canvas: DashCanvas,
    ctx: DashThemeContext,
    cx: Double,
    barY: Double,
    barW: Double,
    alpha: Double,
    t: Double
) {
    let m = ctx.metrics
    if !ctx.signals.hasPower {
        return
    }
    var watts = ctx.fx.lastValidPowerWatts
    if let liveW = ctx.s.vehiclePowerWatts {
        watts = liveW
    }
    let regen = watts < -1.0
    let mag = dAbs(watts)
    let frac = dClamp(mag / 2400.0, 0.0, 1.0)
    let barH = mPx(m, 7.0)
    let leftX = cx - barW * 0.5
    let coldC = rgba(162.0, 212.0, 255.0)
    let warmC = rgba(255.0, 222.0, 156.0)
    let bodyC = regen ? coldC : mixColor(coldC, warmC, dClamp(frac * 1.3, 0.0, 1.0))

    let track = DashPath()
    track.addRoundedRect(
        DashRect(x: leftX, y: barY, width: barW, height: barH),
        barH * 0.5
    )
    canvas.fillPath(path: track, color: rgba(18.0, 32.0, 56.0, 0.62 * alpha))
    canvas.strokePath(
        path: track, color: rgba(206.0, 228.0, 255, 0.30 * alpha),
        lineWidth: mLine(m, 1.0), cap: .round, join: .round, dash: nil
    )

    if frac > 0.012 {
        let fillW = dMax(barH, barW * frac)
        let fillP = DashPath()
        fillP.addRoundedRect(
            DashRect(x: leftX, y: barY, width: fillW, height: barH),
            barH * 0.5
        )
        canvas.fillPath(path: fillP, color: withAlpha(bodyC, 0.92 * alpha))
        let headX = leftX + fillW
        canvas.drawRadialGlow(
            cx: headX, cy: barY + barH * 0.5, radius: barH * 4.2,
            innerColor: withAlpha(bodyC, 0.42 * alpha),
            outerColor: withAlpha(bodyC, 0.0)
        )
        canvas.fillCircle(
            cx: headX, cy: barY + barH * 0.5, radius: barH * 0.62,
            color: rgba(255.0, 252.0, 240, 0.88 * alpha)
        )
        let sweepU = dRem(t * 0.42, 1.0)
        canvas.fillCircle(
            cx: leftX + fillW * sweepU, cy: barY + barH * 0.5, radius: barH * 0.44,
            color: rgba(255.0, 255.0, 255.0, 0.16 * alpha)
        )
    }

    var label = scNumText(mag, 0) + " W"
    if regen {
        label = "-" + label
    }
    canvas.drawText(
        text: label,
        x: cx + barW * 0.5, y: barY - mPx(m, 3.0),
        size: mSp(m, 11.5),
        weight: .bold,
        color: withAlpha(bodyC, 0.88 * alpha),
        align: .right,
        monoDigits: true,
        glowColor: nil,
        skew: 0.0, kern: 0.0
    )
    canvas.drawText(
        text: "POWER",
        x: cx - barW * 0.5, y: barY - mPx(m, 3.0),
        size: mSp(m, 10.0),
        weight: .bold,
        color: rgba(198.0, 222.0, 252.0, 0.60 * alpha),
        align: .left,
        monoDigits: false,
        glowColor: nil,
        skew: 0.0, kern: 0.0
    )
}

// 底部状态栏：时间 / 里程 / 电量 / 温度 / 胎压（冷白雪雾底 + 金线描边）
private func scDrawStatusBar(
    canvas: DashCanvas,
    ctx: DashThemeContext,
    dockY: Double,
    dockH: Double,
    alpha: Double,
    t: Double
) {
    let W = ctx.screen.width
    let m = ctx.metrics
    let padX = mPx(m, 10.0)
    let cardW = W - padX * 2.0
    let card = DashRect(x: padX, y: dockY, width: cardW, height: dockH)
    let radius = dockH * 0.40

    canvas.drawPill(
        rect: card,
        fill: rgba(214.0, 234.0, 255.0, 0.13 * alpha),
        stroke: rgba(255.0, 228.0, 180.0, 0.36 * alpha),
        radius: radius
    )
    canvas.drawPill(
        rect: DashRect(
            x: padX + mPx(m, 3.0), y: dockY + mPx(m, 3.0),
            width: cardW - mPx(m, 6.0), height: dockH * 0.40
        ),
        fill: rgba(240.0, 248.0, 255.0, 0.10 * alpha),
        stroke: rgba(255.0, 255.0, 255.0, 0.0),
        radius: dockH * 0.20
    )
    canvas.strokePath(
        path: scSeg(padX + cardW * 0.06, dockY + mPx(m, 1.4), padX + cardW * 0.94, dockY + mPx(m, 1.4)),
        color: rgba(255.0, 226.0, 168.0, 0.36 * alpha),
        lineWidth: mLine(m, 1.0), cap: .round, join: .round, dash: nil
    )

    let midY = dockY + dockH * 0.5
    let baseY = midY + mSp(m, 7.2)
    var cursorX = padX + mPx(m, 15.0)

    // 时间
    let clockTxt = snapshotClockText(ctx.s)
    let clockSize = mSp(m, 21.0)
    if strLen(clockTxt) > 0 {
        canvas.drawText(
            text: clockTxt,
            x: cursorX, y: baseY,
            size: clockSize,
            weight: .heavy,
            color: rgba(250.0, 253.0, 255.0, alpha),
            align: .left,
            monoDigits: true,
            glowColor: rgba(150.0, 194.0, 255.0, 0.42 * alpha),
            skew: 0.0, kern: 0.0
        )
        cursorX = cursorX + scTextW(clockTxt, clockSize) + mPx(m, 10.0)
        let sepH = dockH * 0.30
        canvas.strokePath(
            path: scSeg(cursorX, midY - sepH, cursorX, midY + sepH),
            color: rgba(255.0, 226.0, 168.0, 0.44 * alpha),
            lineWidth: mLine(m, 1.0), cap: .round, join: .round, dash: nil
        )
        cursorX = cursorX + mPx(m, 10.0)
    }

    // 里程
    let tripTxt = scNumText(dMax(0.0, ctx.s.displayedTripDistanceKm), 1) + " km"
    let tripSize = mSp(m, 15.0)
    canvas.drawText(
        text: tripTxt,
        x: cursorX, y: baseY - mSp(m, 0.6),
        size: tripSize,
        weight: .bold,
        color: rgba(210.0, 232.0, 255.0, 0.92 * alpha),
        align: .left,
        monoDigits: true,
        glowColor: nil,
        skew: 0.0, kern: 0.0
    )
    cursorX = cursorX + scTextW(tripTxt, tripSize) + mPx(m, 12.0)

    // 电量
    if ctx.battery.hasData {
        var pct = 0.0
        var hasPct = false
        if let pv = ctx.battery.percent {
            pct = dClamp(toDouble(pv) / 100.0, 0.0, 1.0)
            hasPct = true
        }
        var batCol = rgba(190.0, 226.0, 255.0)
        if hasPct && pct <= 0.22 {
            batCol = rgba(255.0, 198.0, 120.0)
        }
        let batW = mPx(m, 20.0)
        let batH = mPx(m, 12.0)
        let batTop = midY - batH * 0.5
        let shell = DashPath()
        shell.addRoundedRect(
            DashRect(x: cursorX, y: batTop, width: batW, height: batH),
            mPx(m, 2.4)
        )
        canvas.strokePath(
            path: shell, color: withAlpha(batCol, 0.80 * alpha),
            lineWidth: mLine(m, 1.2), cap: .round, join: .round, dash: nil
        )
        if pct > 0.04 {
            let inner = DashPath()
            inner.addRoundedRect(
                DashRect(
                    x: cursorX + mPx(m, 2.2), y: batTop + mPx(m, 2.2),
                    width: dMax(1.0, (batW - mPx(m, 4.4)) * pct), height: batH - mPx(m, 4.4)
                ),
                mPx(m, 1.6)
            )
            canvas.fillPath(path: inner, color: withAlpha(batCol, 0.88 * alpha))
        }
        canvas.fillRect(
            rect: DashRect(
                x: cursorX + batW + mPx(m, 1.0), y: batTop + batH * 0.30,
                width: mPx(m, 2.2), height: batH * 0.40
            ),
            color: withAlpha(batCol, 0.72 * alpha)
        )
        cursorX = cursorX + batW + mPx(m, 7.0)
        var batTxt = ctx.battery.percentText
        if strLen(batTxt) == 0 {
            if hasPct {
                batTxt = scNumText(pct * 100.0, 0) + "%"
            } else {
                batTxt = "--"
            }
        }
        let batSize = mSp(m, 13.5)
        canvas.drawText(
            text: batTxt,
            x: cursorX, y: baseY - mSp(m, 0.4),
            size: batSize,
            weight: .bold,
            color: withAlpha(batCol, 0.94 * alpha),
            align: .left,
            monoDigits: true,
            glowColor: nil,
            skew: 0.0, kern: 0.0
        )
        cursorX = cursorX + scTextW(batTxt, batSize) + mPx(m, 7.0)
        if let vTxt = ctx.battery.voltageText {
            if strLen(vTxt) > 0 {
                canvas.drawText(
                    text: vTxt,
                    x: cursorX, y: baseY - mSp(m, 0.2),
                    size: mSp(m, 11.0),
                    weight: .bold,
                    color: rgba(176.0, 204.0, 236.0, 0.66 * alpha),
                    align: .left,
                    monoDigits: false,
                    glowColor: nil,
                    skew: 0.0, kern: 0.0
                )
            }
        }
    }

    // 右侧：胎压 + 温度
    var rightX = padX + cardW - mPx(m, 15.0)
    if ctx.s.tirePressure.hasSamples {
        var frontVal = "--"
        if let fp = ctx.s.tirePressure.frontPressureBar {
            frontVal = scNumText(fp, 1)
        }
        var rearVal = "--"
        if let rp = ctx.s.tirePressure.rearPressureBar {
            rearVal = scNumText(rp, 1)
        }
        let tireSize = mSp(m, 13.0)
        let rearTxt = "后 " + rearVal
        let frontTxt = "前 " + frontVal
        canvas.drawText(
            text: rearTxt,
            x: rightX, y: baseY - mSp(m, 0.4),
            size: tireSize,
            weight: .bold,
            color: rgba(206.0, 228.0, 255.0, 0.88 * alpha),
            align: .right,
            monoDigits: true,
            glowColor: nil,
            skew: 0.0, kern: 0.0
        )
        rightX = rightX - scTextW(rearTxt, tireSize) - mPx(m, 10.0)
        canvas.drawText(
            text: frontTxt,
            x: rightX, y: baseY - mSp(m, 0.4),
            size: tireSize,
            weight: .bold,
            color: rgba(206.0, 228.0, 255.0, 0.88 * alpha),
            align: .right,
            monoDigits: true,
            glowColor: nil,
            skew: 0.0, kern: 0.0
        )
        rightX = rightX - scTextW(frontTxt, tireSize) - mPx(m, 12.0)
    }
    if ctx.s.weather.hasData {
        if let tc = ctx.s.weather.temperatureC {
            let tempTxt = scTempText(tc)
            let tempSize = mSp(m, 15.0)
            canvas.drawText(
                text: tempTxt,
                x: rightX, y: baseY - mSp(m, 0.6),
                size: tempSize,
                weight: .bold,
                color: rgba(240.0, 248.0, 255.0, 0.94 * alpha),
                align: .right,
                monoDigits: true,
                glowColor: rgba(150.0, 196.0, 255.0, 0.30 * alpha),
                skew: 0.0, kern: 0.0
            )
        }
    }
}

// 顶部避让条改为圣诞丝带（白红相间 + 微光泽），并挂呼吸发光彩球
private func scDrawRibbon(canvas: DashCanvas, ctx: DashThemeContext, t: Double) {
    let W = ctx.screen.width
    let m = ctx.metrics
    let bandH = dMax(mPx(m, 34.0), ctx.screen.topInset + mPx(m, 12.0))
    let base = DashPath()
    base.moveTo(-2.0, -2.0)
    base.lineTo(W + 2.0, -2.0)
    base.lineTo(W + 2.0, bandH)
    let steps = 16
    for i in 0..<steps {
        let u = 1.0 - toDouble(i) / toDouble(steps)
        let x = (W + 4.0) * u - 2.0
        let wob = dSin(u * DASH_PI * 3.2 + t * 0.55) * mPx(m, 3.0)
        base.lineTo(x, bandH + wob)
    }
    base.close()
    canvas.fillPath(path: base, color: rgba(244.0, 249.0, 255.0, 0.94))

    canvas.save()
    canvas.clipPath(path: base)
    let stripeW = mPx(m, 15.0)
    let step = stripeW * 2.1
    let slant = bandH * 0.55
    for i in 0..<40 {
        let x0 = -bandH + toDouble(i) * step
        if x0 <= W + bandH {
            let q = DashPath()
            q.moveTo(x0, -2.0)
            q.lineTo(x0 + stripeW, -2.0)
            q.lineTo(x0 + stripeW + slant, bandH + 6.0)
            q.lineTo(x0 + slant, bandH + 6.0)
            q.close()
            canvas.fillPath(path: q, color: rgba(203.0, 40.0, 50.0, 0.92))
        }
    }
    canvas.fillRect(
        rect: DashRect(x: 0.0, y: 0.0, width: W, height: bandH * 0.34),
        color: rgba(255.0, 255.0, 255.0, 0.16)
    )
    canvas.restore()

    canvas.strokePath(
        path: scSeg(0.0, bandH + mPx(m, 1.0), W, bandH + mPx(m, 1.0)),
        color: rgba(255.0, 222.0, 160.0, 0.58),
        lineWidth: mLine(m, 1.4), cap: .round, join: .round, dash: nil
    )

    let fracs: [Double] = [0.14, 0.33, 0.52, 0.70]
    for k in 0..<4 {
        let bx = W * fracs[k]
        let len = mPx(m, 12.0 + 7.0 * scBits(k, 313.0))
        let pulse = 0.5 + 0.5 * dSin(t * 1.5 + toDouble(k) * 1.7)
        let rr = mPx(m, 7.0 + 2.4 * scBits(k, 547.0)) * (0.93 + 0.09 * pulse)
        let ballY = bandH + len + rr
        canvas.strokePath(
            path: scSeg(bx, bandH - mPx(m, 2.0), bx, ballY - rr),
            color: rgba(255.0, 236.0, 198.0, 0.55),
            lineWidth: mLine(m, 1.0), cap: .round, join: .round, dash: nil
        )
        var ballC = rgba(255.0, 216.0, 150.0)
        if k == 1 {
            ballC = rgba(226.0, 62.0, 66.0)
        }
        if k == 2 {
            ballC = rgba(126.0, 206.0, 168.0)
        }
        if k == 3 {
            ballC = rgba(208.0, 232.0, 255.0)
        }
        canvas.drawRadialGlow(
            cx: bx, cy: ballY, radius: rr * 3.4,
            innerColor: withAlpha(ballC, 0.34 * pulse),
            outerColor: withAlpha(ballC, 0.0)
        )
        canvas.fillCircle(cx: bx, cy: ballY, radius: rr, color: withAlpha(ballC, 0.95))
        canvas.fillCircle(
            cx: bx - rr * 0.30, cy: ballY - rr * 0.34, radius: rr * 0.28,
            color: rgba(255.0, 255.0, 255.0, 0.58)
        )
    }
}

// 启动动画：礼物盒合盖 → 开盖掉落出屏 → 光粒散出 → 淡出进入画面（约 1.5 秒）
private func scDrawLaunchBox(canvas: DashCanvas, ctx: DashThemeContext, lt: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics
    if lt <= 0.0 || lt >= 1.72 {
        return
    }
    let fade = 1.0 - dClamp((lt - 1.16) / 0.46, 0.0, 1.0)
    if fade <= 0.02 {
        return
    }
    let appear = smoothstep(dClamp(lt / 0.34, 0.0, 1.0))
    let cx = W * 0.5
    let cy = H * 0.50
    let scale = 0.55 + 0.45 * appear
    let bw = mPx(m, 168.0) * scale
    let bh = mPx(m, 128.0) * scale
    let lidH = mPx(m, 26.0) * scale
    let boxTop = cy - bh * 0.5
    let gold = rgba(255.0, 222.0, 158.0)
    let red = rgba(176.0, 26.0, 36.0)

    canvas.fillRect(
        rect: DashRect(x: 0.0, y: 0.0, width: W, height: H),
        color: rgba(6.0, 12.0, 26.0, 0.55 * appear * fade)
    )
    canvas.drawRadialGlow(
        cx: cx, cy: cy - bh * 0.10, radius: bw * 1.9,
        innerColor: rgba(255.0, 214.0, 150.0, 0.20 * appear * fade),
        outerColor: rgba(255.0, 190.0, 120.0, 0.0)
    )

    let body = DashPath()
    body.addRoundedRect(
        DashRect(x: cx - bw * 0.5, y: boxTop, width: bw, height: bh),
        mPx(m, 8.0) * scale
    )
    canvas.fillPath(path: body, color: withAlpha(red, 0.96 * fade))
    canvas.strokePath(
        path: body, color: withAlpha(gold, 0.88 * fade),
        lineWidth: mLine(m, 2.0), cap: .round, join: .round, dash: nil
    )
    canvas.fillRect(
        rect: DashRect(x: cx - bw * 0.075, y: boxTop, width: bw * 0.15, height: bh),
        color: withAlpha(gold, 0.88 * fade)
    )

    // 盖子：先轻微抖动，再抬起、翻转并向下掉落出屏
    let shake = dSin(lt * 26.0) * mPx(m, 1.6) * dClamp(1.0 - lt / 0.40, 0.0, 1.0)
    let openP = smoothstep(dClamp((lt - 0.34) / 0.28, 0.0, 1.0))
    let fallP = dClamp((lt - 0.62) / 0.60, 0.0, 1.0)
    let fallY = fallP * fallP * (H * 1.30)
    let lidCx = cx + shake
    let lidY = boxTop - lidH - mPx(m, 2.0) * openP + fallY
    let tilt = openP * mPx(m, 10.0)
    let lidW = bw * 1.12
    let lidP = DashPath()
    lidP.moveTo(lidCx - lidW * 0.5, lidY + tilt)
    lidP.lineTo(lidCx + lidW * 0.5, lidY - tilt)
    lidP.lineTo(lidCx + lidW * 0.5, lidY - tilt + lidH)
    lidP.lineTo(lidCx - lidW * 0.5, lidY + tilt + lidH)
    lidP.close()
    canvas.fillPath(path: lidP, color: rgba(202.0, 38.0, 48.0, 0.96 * fade))
    canvas.strokePath(
        path: lidP, color: withAlpha(gold, 0.92 * fade),
        lineWidth: mLine(m, 1.8), cap: .round, join: .round, dash: nil
    )
    let lidBand = DashPath()
    lidBand.moveTo(lidCx - bw * 0.075, lidY + tilt * 0.85)
    lidBand.lineTo(lidCx + bw * 0.075, lidY - tilt * 0.85)
    lidBand.lineTo(lidCx + bw * 0.075, lidY - tilt * 0.85 + lidH)
    lidBand.lineTo(lidCx - bw * 0.075, lidY + tilt * 0.85 + lidH)
    lidBand.close()
    canvas.fillPath(path: lidBand, color: withAlpha(gold, 0.90 * fade))

    // 光粒散出
    let burst = dClamp((lt - 0.56) / 0.86, 0.0, 1.0)
    if burst > 0.01 {
        canvas.drawRadialGlow(
            cx: cx, cy: boxTop, radius: bw * 0.85,
            innerColor: rgba(255.0, 236.0, 196.0, (1.0 - burst) * 0.62 * fade),
            outerColor: rgba(255.0, 210.0, 150.0, 0.0)
        )
        for i in 0..<30 {
            let u = scBits(i, 771.0)
            let ang = toDouble(i) / 30.0 * DASH_PI * 2.0 + u * 0.9
            let sp = 0.35 + 0.85 * scBits(i, 883.0)
            let rr = mPx(m, 24.0) + burst * mPx(m, 150.0) * sp
            let px = cx + dCos(ang) * rr
            let py = boxTop - burst * burst * mPx(m, 40.0) + dSin(ang) * rr * 0.72
            let al = (1.0 - burst) * fade * 0.92
            if al > 0.03 {
                canvas.fillCircle(
                    cx: px, cy: py,
                    radius: mPx(m, 1.4 + 2.2 * scBits(i, 941.0)),
                    color: rgba(255.0, 226.0, 172.0, al)
                )
            }
            if i % 5 == 0 {
                canvas.drawRadialGlow(
                    cx: px, cy: py, radius: mPx(m, 16.0),
                    innerColor: rgba(255.0, 232.0, 184.0, al * 0.30),
                    outerColor: rgba(255.0, 210.0, 150.0, 0.0)
                )
            }
        }
    }
}

// MARK: - 主入口

public func drawSnowyChristmasTheme(
    canvas: DashCanvas,
    powerFX: PowerFXState,
    reactiveFX: ReactiveThemeState,
    s: TelemetrySnapshot
) {
    let ctx = beginReactiveThemeFrame(
        themeKey: "snowy_christmas",
        canvas: canvas,
        state: reactiveFX,
        powerFX: powerFX,
        s: s
    )

    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics
    let now = ctx.now

    if gSc.lastNow < 0.0 {
        gSc.lastNow = now
    }
    let dt = dClamp(now - gSc.lastNow, 0.0, 0.30)
    gSc.lastNow = now
    gSc.t = gSc.t + dt
    let t = gSc.t
    if gSc.launchT < 1.9 {
        gSc.launchT = gSc.launchT + dt
    }

    let speed = dMax(0.0, ctx.s.speedKmh)
    let nitroOn = ctx.s.nitro.isEnabled && ctx.s.nitro.isActive
    let nitroTarget = nitroOn ? 1.0 : 0.0
    gSc.nitroMix = gSc.nitroMix + (nitroTarget - gSc.nitroMix) * dClamp(dt * 3.0, 0.0, 1.0)
    let nitro = dClamp(gSc.nitroMix, 0.0, 1.0)

    // 相机：每档不同机位（1 档平视 / 2 档仰视放大 / 3 档俯视收远），按 dt 平滑过渡
    let gearLabel = ctx.effectiveGear.label
    var gearShot = 1.0
    if strLen(gearLabel) > 0 {
        gearShot = scGearShotLevel(gearLabel)
    }
    var shotCamY = 1.72
    var shotFocalK = 1.52
    var shotHorizonK = 0.62
    if gearShot >= 2.5 {
        shotCamY = 3.05
        shotFocalK = 1.34
        shotHorizonK = 0.54
    } else if gearShot >= 1.5 {
        shotCamY = 2.42
        shotFocalK = 1.86
        shotHorizonK = 0.72
    }
    if gSc.shotFocal < 0.0 {
        gSc.shotFocal = H * shotFocalK
        gSc.shotCamY = shotCamY
        gSc.shotHorizon = H * shotHorizonK
        gSc.shotCx = 0.0
    }
    let camEase = dClamp(dt * 2.4, 0.0, 1.0)
    gSc.shotFocal = gSc.shotFocal + (H * shotFocalK - gSc.shotFocal) * camEase
    gSc.shotCamY = gSc.shotCamY + (shotCamY - gSc.shotCamY) * camEase
    gSc.shotHorizon = gSc.shotHorizon + (H * shotHorizonK - gSc.shotHorizon) * camEase
    // 运镜呼吸：持续轻微横向漂移，氮气时收敛
    let driftX = dSin(t * 0.23) * mPx(m, 7.0) * (1.0 - 0.55 * nitro)
    gSc.shotCx = gSc.shotCx + (driftX - gSc.shotCx) * dClamp(dt * 1.5, 0.0, 1.0)
    // 氮气：抬头幅度更大 + 推近放大，保证雪橇上的圣诞老人可见
    let camY = gSc.shotCamY + 3.60 * nitro + 0.045 * dSin(t * 0.7)
    let focal = gSc.shotFocal * (1.0 + 0.28 * nitro)
    let horizon = gSc.shotHorizon + H * 0.34 * nitro
    let cam = ScCam(
        focal: focal,
        camY: camY,
        horizon: horizon,
        cx: W * 0.5 + gSc.shotCx
    )

    canvas.save()
    canvas.clipRect(rect: DashRect(x: 0.0, y: 0.0, width: W, height: H))

    // 1. 夜空 / 极光 / 银河 / 星
    scDrawSky(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    // 2. 多层雾化远山
    scDrawMountains(canvas: canvas, ctx: ctx, cam: cam, t: t)
    // 3. 雪地（微光 / 反光 / 脚印 / 雪堆）
    scDrawGround(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    // 4. 木屋
    scDrawCabin(canvas: canvas, ctx: ctx, cam: cam, t: t)
    // 5. 环境：雪人 / 驯鹿
    scDrawSnowman(canvas: canvas, ctx: ctx, cam: cam, t: t)
    scDrawReindeer(canvas: canvas, ctx: ctx, cam: cam, t: t)
    // 6. 树下礼物堆
    scDrawGifts(canvas: canvas, ctx: ctx, cam: cam, t: t)
    // 7. 圣诞树：粒子主体 → 雾光 → 挂饰 → 树顶星
    scDrawTreeBody(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    scDrawTreeHaze(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    scDrawOrnaments(canvas: canvas, ctx: ctx, cam: cam, t: t)
    scDrawTreeStar(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    // 8. 落雪
    scDrawSnowfall(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    // 9. 高空雪橇（氮气）
    scDrawSleigh(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    // 10. 暗边压角（提升纵深）
    scDrawVignette(canvas: canvas, ctx: ctx, nitro: nitro)
    // 11. 顶部圣诞丝带 + 呼吸彩球
    scDrawRibbon(canvas: canvas, ctx: ctx, t: t)

    canvas.restore()

    // 12. 启动开盒动画（约 1.5 秒，累计时间驱动）
    scDrawLaunchBox(canvas: canvas, ctx: ctx, lt: gSc.launchT)

    // 10. 读数层（避让 keepout）
    canvas.save()
    canvas.clipOutKeepouts()
    scDrawHud(canvas: canvas, ctx: ctx, speed: speed, nitro: nitro, t: t)
    canvas.restore()
}

// MARK: - 氮气接管层

public func drawSnowyChristmasNitro(
    canvas: DashCanvas,
    ctx: NitroEffectContext
) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics
    let activeMix = dClamp(dMax(ctx.fx.activeMix, ctx.fx.takeoverMix), 0.0, 1.0)
    let strobeMix = dClamp(ctx.fx.strobeMix, 0.0, 1.0)
    if activeMix <= 0.01 && strobeMix <= 0.01 {
        return
    }
    let t = ctx.fx.didSnap ? 0.6 : ctx.fx.effectTime
    let cx = W * 0.5
    let cy = H * 0.52

    canvas.save()
    canvas.clipRect(rect: DashRect(x: 0.0, y: 0.0, width: W, height: H))

    if ctx.fx.ignitionFlash > 0.02 {
        canvas.drawRadialGlow(
            cx: cx, cy: cy, radius: dMax(W, H) * 0.8,
            innerColor: rgba(206.0, 232.0, 255.0, ctx.fx.ignitionFlash * 0.45),
            outerColor: rgba(120.0, 170.0, 240.0, 0.0)
        )
    }

    // 氮气表现改为：柔和金色雪晶上飘 + 速度模糊光斑（已删除所有中心向外放射线）
    let strength = dClamp(strobeMix * 0.6 + activeMix, 0.0, 1.0)

    // 速度模糊光斑（水平拉长的柔光椭圆，不使用发散直线）
    for i in 0..<14 {
        let seat = hashUnit(i, 431)
        let lane = hashUnit(i, 467)
        let p = dRem(t * (1.25 + seat * 0.95) + seat, 1.0)
        let spanW = W * 1.30
        let px = -W * 0.16 + spanW * lane
        let py = cy - H * 0.30 + H * 0.74 * p
        let glowW = W * 0.055 + W * 0.085 * seat
        let glowH = mPx(m, 5.0) + mPx(m, 9.0) * seat
        let fade = dSin(p * DASH_PI) * strength
        if fade < 0.05 {
            continue
        }
        canvas.drawRadialGlow(
            cx: px, cy: py, radius: glowW * 0.62,
            innerColor: rgba(212.0, 236.0, 255.0, 0.16 * fade),
            outerColor: rgba(170.0, 208.0, 255, 0.0)
        )
        scFillEllipse(
            canvas: canvas, cx: px, cy: py,
            rx: glowW * 0.5, ry: glowH * 0.5,
            color: rgba(236.0, 246.0, 255, 0.10 * fade)
        )
    }

    // 金色雪晶向上飘（六角细雪晶，柔和不刺眼）
    for i in 0..<24 {
        let seat = hashUnit(i, 97)
        let sway = hashUnit(i, 149)
        let p = dRem(t * (0.52 + seat * 0.62) + seat * 0.6, 1.0)
        let px = cx + (sway - 0.5) * W * 0.86 + dSin(t * 0.9 + toDouble(i) * 0.7) * mPx(m, 9.0)
        let py = H * 1.04 - H * 1.12 * p
        let tw = dSin(p * DASH_PI) * strength
        if tw < 0.05 {
            continue
        }
        let rr = mPx(m, 1.6 + 2.8 * seat) * (0.7 + 0.5 * tw)
        canvas.drawRadialGlow(
            cx: px, cy: py, radius: rr * 4.6,
            innerColor: rgba(255.0, 224.0, 160.0, 0.24 * tw),
            outerColor: rgba(255.0, 208.0, 140.0, 0.0)
        )
        let arm = DashPath()
        arm.moveTo(px - rr, py)
        arm.lineTo(px + rr, py)
        arm.moveTo(px, py - rr)
        arm.lineTo(px, py + rr)
        arm.moveTo(px - rr * 0.66, py - rr * 0.66)
        arm.lineTo(px + rr * 0.66, py + rr * 0.66)
        arm.moveTo(px - rr * 0.66, py + rr * 0.66)
        arm.lineTo(px + rr * 0.66, py - rr * 0.66)
        canvas.strokePath(
            path: arm,
            color: rgba(255.0, 228.0, 168.0, 0.42 * tw),
            lineWidth: mLine(m, 0.9), cap: .round, join: .round, dash: nil
        )
        canvas.fillCircle(
            cx: px, cy: py, radius: rr * 0.42,
            color: rgba(255.0, 246.0, 214.0, 0.72 * tw)
        )
    }

    canvas.restore()
}

