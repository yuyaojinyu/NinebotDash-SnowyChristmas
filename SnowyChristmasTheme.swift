//  v0.1.10 华丽化收尾（真 3D 实体树加密 + 金缎带 + 版面修正）：
//    · 树体 loft 由 8 层 × 14 面向加密到 11 层 × 20 面，层顶内收 0.70、层底外扩 1.16，
//      每层层底再外挑一圈松针三角（11 × 20 个），轮廓更蓬松华丽，仍全程走 scProj 透视投影。
//    · 新增缠绕树体的双螺旋金色缎带（scDrawGoldRibbon）：暗金底线 + 亮金细线 + 52 颗高光珠，
//      贴实体树面外侧并按深度前后遮挡，对应参考图二的缎带装饰。
//    · 灯串 96 → 140、内层散点 56 → 92、金粉 44 → 72；釉面彩球 18 → 26、松果 12 → 16、迷你礼物 6 → 8。
//    · 树体配色压暗（远半周与背光面更沉）避免过曝，朝上面片积雪阈值 0.58 → 0.56。
//    · 底部状态栏统一视觉中线：时间 / 里程 / 电量 / 电压各自 baseline = midY + size × 0.36，同高对齐。
//    · 顶部丝带横幅高度 21 → 14、斜纹 10 → 7；红白相间只铺右半幅（splitX = W × 0.46），左半幅纯白留白。
//  v0.1.8 真 3D 重做（多边形实体树 + 氮气抬头见圣诞老人）：
//    · 圣诞树改为真 3D 实体锥体 loft：11 层树裙 × 20 块周向四边形面片，
//      顶点全部经 scProj 透视投影，逐面按世界空间平行光算周向 + 朝上法线光照，
//      远半周先画、近半周后画（画家算法），朝上面片混入积雪白 —— 树体全程不透明，不再透出背景。
//    · 树干改为 10 段周向不透明圆柱面片，同样逐面光照；树底加接触阴影压脚。
//    · 螺旋灯串 / 釉面彩球 / 松果 / 内层散点 / 金粉全部改为贴合实体树面外侧（scTreeRadiusAt 统一走实体剖面），
//      随透视自动缩放，不再穿模或浮在半空。
//    · 树体金色雾光大幅减弱（单层 alpha 约 0.13 → 0.05、半径收窄），去掉"发虚 / 像透明"的观感。
//    · 圣诞老人与雪橇不再 9 秒循环：仅当氮气把摄像机明显抬头（地平线下压 44% 屏高、机位上抬 4.85）
//      且氮气量 > 0.26 后，才自画面上方落入抬头视野中央；非氮气完全不绘制。轻给油门不会看到。
//    · 英文标题落款移到右下角，字号 24 → 21，纵向避让底部状态栏，不再压档位与圣诞老人。
//    · 档位礼物盒 68×52 → 46×33、字号 26 → 18，盒内深色描边 + 亮字，缩小后档位字更清楚。
//    · 顶部圣诞丝带横幅高度 34 → 21、斜条纹 15 → 10、装饰球与吊绳同步收小，整体更窄。
//  零贴图资源：全部用世界坐标 + 透视投影 + 画家算法分层绘制，无任何贴图素材。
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
    // 相机世界横向机位（绕圣诞树环绕运镜用，正数表示机位右移）
    var camX: Double
}

// 世界坐标 -> 屏幕坐标（相机位于原点上方 camY，看向 +Z）
private func scProj(_ cam: ScCam, _ X: Double, _ Y: Double, _ Z: Double) -> DashPoint {
    let z = dMax(Z, 0.6)
    return DashPoint(
        x: cam.cx + (X - cam.camX) / z * cam.focal,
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
    // 环绕运镜：相机世界横向机位（按 dt 平滑，保证过渡圆滑）
    var shotCamX: Double = 0.0

    init() {}
}

private let gSc = ScBus()

// 场景常量
private let SC_TREE_X: Double = 2.4
private let SC_TREE_Z: Double = 20.0
private let SC_TREE_TOP: Double = 8.2
private let SC_TREE_BASE_Y: Double = 1.50
private let SC_TREE_BASE_R: Double = 3.95

// 树体半径剖面：统一走实体树裙剖面，保证挂饰与 3D 树面贴合
private func scTreeRadiusAt(_ y: Double) -> Double {
    return scTreeSolidR(y)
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
            let steps = 12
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

    for i in 0..<3 {
        let u = toDouble(i) / 2.0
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
    let dust = 28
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
    for i in 0..<60 {
        let px = scBits(i, 3.0) * W
        let py = scBits(i, 17.0) * H * 0.60
        let spin = 0.55 + 0.45 * dSin(t * (0.5 + scBits(i, 29.0) * 1.7) + toDouble(i))
        let rad = mPx(m, 0.5 + 0.55 * scBits(i, 31.0))
        canvas.fillCircle(cx: px, cy: py, radius: rad, color: rgba(226.0, 236.0, 255.0, 0.20 + 0.32 * spin))
    }

    // 中层星
    for i in 0..<24 {
        let px = scBits(i, 53.0) * W
        let py = scBits(i, 61.0) * H * 0.50
        let spin = 0.5 + 0.5 * dSin(t * (0.8 + scBits(i, 67.0) * 2.0) + toDouble(i) * 1.7)
        let rad = mPx(m, 0.9 + 0.8 * scBits(i, 71.0))
        canvas.fillCircle(cx: px, cy: py, radius: rad, color: rgba(240.0, 246.0, 255.0, 0.35 + 0.45 * spin))
    }

    // 亮星 + 十字星芒
    for i in 0..<7 {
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
    for i in 0..<2 {
        let u = toDouble(i) / 1.0
        canvas.drawRadialGlow(
            cx: W * (0.18 + 0.34 * u) + dSin(t * 0.3 + u * 3.0) * W * 0.02,
            cy: top + H * 0.05,
            radius: mPx(m, 150.0),
            innerColor: rgba(150.0, 200.0, 250.0, 0.055),
            outerColor: rgba(120.0, 170.0, 230.0, 0.0)
        )
    }

    // 雪垄：明暗双线 + 起伏波形
    for r in 0..<14 {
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
    let sparkle = 30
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
        let alpha = (0.22 + 0.42 * tw) * (0.35 + 0.65 * depth)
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
        rx: shR, ry: shR * 0.30, color: rgba(5.0, 12.0, 28.0, 0.36)
    )
    // 树影外一圈冷蓝反光（雪面把天光反射回树底，强化接触感）
    scFillEllipse(
        canvas: canvas, cx: shadowC.x - shR * 0.10, cy: shadowC.y + shR * 0.18,
        rx: shR * 1.16, ry: shR * 0.42, color: rgba(120.0, 170.0, 230.0, 0.10)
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

    // 雪地纹理：7 条从消失点向外放射的雪垄线（强化地面纵深）
    let vpX = cam.cx
    let vpY = cam.horizon + H * 0.02
    for i in 0..<7 {
        let u = toDouble(i) / 6.0
        let endX = W * (-0.10 + 1.20 * u) + (scBits(i, 601.0) - 0.5) * W * 0.06
        let endY = H * (0.98 + 0.06 * scBits(i, 607.0))
        let midX = vpX + (endX - vpX) * 0.46
        let midY = vpY + (endY - vpY) * 0.46
        let pth = DashPath()
        pth.moveTo(vpX + (endX - vpX) * 0.16, vpY + (endY - vpY) * 0.16)
        pth.quadTo(midX, midY + (endY - vpY) * 0.04, endX, endY)
        canvas.strokePath(
            path: pth, color: rgba(196.0, 222.0, 255.0, 0.05 + 0.04 * scBits(i, 613.0)),
            lineWidth: mLine(m, 2.2), cap: .round, join: .round, dash: nil
        )
    }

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

    // 近景冷雾：画面下部横向渐变，拉开前后景层次
    canvas.fillLinearGradient(
        rect: DashRect(x: 0.0, y: H * 0.62, width: W, height: H * 0.38),
        x1: 0.0, y1: H * 0.62, x2: 0.0, y2: H,
        colors: [rgba(176.0, 208.0, 248.0, 0.0), rgba(176.0, 208.0, 248.0, 0.05)],
        locations: [0.0, 1.0]
    )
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
        radius: bw * 2.55,
        innerColor: rgba(255.0, 182.0, 92.0, 0.26), outerColor: rgba(255.0, 150.0, 60.0, 0.0)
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

// MARK: - 圣诞树：真 3D 锥体 loft（多边形面片 + 表面法线光照 + 画家算法）

// 实体树裙半径：平滑锥形剖面，供 3D 面片连续采样
private func scTreeSolidR(_ y: Double) -> Double {
    let span = dMax(0.4, SC_TREE_TOP - SC_TREE_BASE_Y)
    let u = dClamp((y - SC_TREE_BASE_Y) / span, 0.0, 1.0)
    return dMax(0.10, SC_TREE_BASE_R * (1.0 - u) + 0.20)
}

private func scDrawTreeBody(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    let pxPerUnit = cam.focal / SC_TREE_Z
    let m = ctx.metrics
    let span = dMax(0.4, SC_TREE_TOP - SC_TREE_BASE_Y)
    // 世界空间平行光方向（左上、略偏后）
    let lx = -0.54
    let lz = -0.63

    // 1. 树干：真 3D 圆柱（10 段周向条带，逐面法线光照）
    let trunkR = 0.46
    for i in 0..<10 {
        let a0 = toDouble(i) * (DASH_PI * 2.0 / 10.0)
        let a1 = toDouble(i + 1) * (DASH_PI * 2.0 / 10.0)
        let t0 = scProj(cam, SC_TREE_X + dCos(a0) * trunkR, 2.10, SC_TREE_Z + dSin(a0) * trunkR)
        let t1 = scProj(cam, SC_TREE_X + dCos(a1) * trunkR, 2.10, SC_TREE_Z + dSin(a1) * trunkR)
        let t2 = scProj(cam, SC_TREE_X + dCos(a1) * trunkR * 0.94, 0.0, SC_TREE_Z + dSin(a1) * trunkR * 0.94)
        let t3 = scProj(cam, SC_TREE_X + dCos(a0) * trunkR * 0.94, 0.0, SC_TREE_Z + dSin(a0) * trunkR * 0.94)
        let tp = DashPath()
        tp.moveTo(t0.x, t0.y)
        tp.lineTo(t1.x, t1.y)
        tp.lineTo(t2.x, t2.y)
        tp.lineTo(t3.x, t3.y)
        tp.close()
        let amid = (a0 + a1) * 0.5
        let lamT = dClamp(0.5 + 0.56 * (dCos(amid) * lx + dSin(amid) * lz), 0.06, 1.0)
        canvas.fillPath(
            path: tp,
            color: mixColor(rgba(14.0, 9.0, 7.0), rgba(104.0, 70.0, 44.0), lamT)
        )
    }

    // 2. 树体 loft：11 层锥形树裙 × 20 个周向面片，真实投影 + 法线光照 + 远半周先行（画家算法）
    let layers = 11
    let segs = 20
    for pass in 0..<2 {
        for li in 0..<layers {
            let u0 = toDouble(li) / toDouble(layers)
            let u1 = toDouble(li + 1) / toDouble(layers)
            // 层顶内收、层底外扩，形成层叠的实体树裙
            let yTop = SC_TREE_BASE_Y + span * dMin(1.0, u0 + 0.012)
            let yBot = SC_TREE_BASE_Y + span * dMin(1.0, u1 + 0.085)
            let rTop = scTreeSolidR(yTop) * 0.70
            let rBot = scTreeSolidR(yBot) * 1.16
            let dy = dMax(0.05, yBot - yTop)
            let slope = (rTop - rBot) / dy
            // 锥面法线的竖直分量（越小越平、越易挂雪）
            let nyr = dClamp(-slope * 1.70, 0.0, 1.15)
            for j in 0..<segs {
                let a0 = toDouble(j) * (DASH_PI * 2.0 / toDouble(segs))
                let a1 = toDouble(j + 1) * (DASH_PI * 2.0 / toDouble(segs))
                let amid = (a0 + a1) * 0.5
                let sFar = dSin(amid)
                if pass == 0 {
                    if sFar < 0.0 {
                        continue
                    }
                } else {
                    if sFar >= 0.0 {
                        continue
                    }
                }
                let c0 = dCos(a0)
                let s0 = dSin(a0)
                let c1 = dCos(a1)
                let s1 = dSin(a1)
                let q0 = scProj(cam, SC_TREE_X + c0 * rTop, yTop, SC_TREE_Z + s0 * rTop)
                let q1 = scProj(cam, SC_TREE_X + c1 * rTop, yTop, SC_TREE_Z + s1 * rTop)
                let q2 = scProj(cam, SC_TREE_X + c1 * rBot, yBot, SC_TREE_Z + s1 * rBot)
                let q3 = scProj(cam, SC_TREE_X + c0 * rBot, yBot, SC_TREE_Z + s0 * rBot)
                let qp = DashPath()
                qp.moveTo(q0.x, q0.y)
                qp.lineTo(q1.x, q1.y)
                qp.lineTo(q2.x, q2.y)
                qp.lineTo(q3.x, q3.y)
                qp.close()
                // 光照：周向主光 + 朝上面片的天光，远半周整体压暗
                let nxz = dCos(amid) * lx + dSin(amid) * lz
                var lam = 0.5 + 0.72 * nxz + 0.24 * (nyr - 0.55)
                if sFar > 0.0 {
                    lam = lam - 0.16
                }
                lam = dClamp(lam, 0.0, 1.0)
                var col = rgba(0.0, 0.0, 0.0)
                if lam < 0.5 {
                    col = mixColor(rgba(3.0, 14.0, 14.0), rgba(14.0, 48.0, 38.0), lam * 2.0)
                } else {
                    col = mixColor(rgba(14.0, 48.0, 38.0), rgba(78.0, 126.0, 92.0), (lam - 0.5) * 2.0)
                }
                // 朝上面的积雪
                if nyr > 0.56 && lam > 0.30 {
                    let snow = dClamp((nyr - 0.56) * 1.90, 0.0, 1.0) * 0.62
                    col = mixColor(col, rgba(228.0, 240.0, 255.0), snow)
                }
                canvas.fillPath(path: qp, color: col)
            }

            // 层底松针尖：沿实体外沿外挑的小三角，制造毛绒层次（不遮挡树体轮廓的真实感）
            let yTip = yBot
            let rTipBase = rBot * 0.995
            for j in 0..<segs {
                let a0 = toDouble(j) * (DASH_PI * 2.0 / toDouble(segs))
                let a1 = toDouble(j + 1) * (DASH_PI * 2.0 / toDouble(segs))
                let amid = (a0 + a1) * 0.5
                let sFar = dSin(amid)
                if pass == 0 {
                    if sFar < 0.0 {
                        continue
                    }
                } else {
                    if sFar >= 0.0 {
                        continue
                    }
                }
                let hA = scBits(li * 41 + j, 63.0)
                let hB = scBits(li * 41 + j, 97.0)
                let aM = amid
                let rOut = rBot * (1.10 + hA * 0.13)
                let yOut = yTip - (0.30 + hB * 0.30)
                let e0 = scProj(cam, SC_TREE_X + dCos(a0) * rTipBase, yTip + 0.02, SC_TREE_Z + dSin(a0) * rTipBase)
                let e1 = scProj(cam, SC_TREE_X + dCos(a1) * rTipBase, yTip + 0.02, SC_TREE_Z + dSin(a1) * rTipBase)
                let e2 = scProj(cam, SC_TREE_X + dCos(aM) * rOut, yOut, SC_TREE_Z + dSin(aM) * rOut)
                let ep = DashPath()
                ep.moveTo(e0.x, e0.y)
                ep.lineTo(e1.x, e1.y)
                ep.lineTo(e2.x, e2.y)
                ep.close()
                let nxt = dCos(amid) * lx + dSin(amid) * lz
                var lamT = 0.46 + 0.62 * nxt
                if sFar > 0.0 {
                    lamT = lamT - 0.20
                }
                lamT = dClamp(lamT, 0.0, 1.0)
                var colT = mixColor(rgba(4.0, 18.0, 16.0), rgba(96.0, 148.0, 108.0), lamT)
                if hB > 0.80 && lamT > 0.34 {
                    colT = mixColor(colT, rgba(226.0, 238.0, 255.0), 0.42)
                }
                canvas.fillPath(path: ep, color: colT)
            }
        }
    }

    // 3. 螺旋灯串：贴在实体树表面外侧
    let spiralN = 140
    for i in 0..<spiralN {
        let uRaw = toDouble(i) / toDouble(spiralN - 1)
        let u = dClamp(uRaw * uRaw * 0.62 + uRaw * 0.38, 0.0, 1.0)
        let y = SC_TREE_BASE_Y + 0.16 + (SC_TREE_TOP - SC_TREE_BASE_Y - 0.40) * u
        let r = scTreeSolidR(y)
        let ang = u * (DASH_PI * 2.0 * 9.6) + t * 0.24 + toDouble(i % 3) * 0.42
        let jitter = 1.02 + scBits(i, 5.0) * 0.12
        let rr = r * jitter
        let X = SC_TREE_X + dCos(ang) * rr
        let Z = SC_TREE_Z + dSin(ang) * rr
        let p = scProj(cam, X, y + (scBits(i, 7.0) - 0.5) * 0.08, Z)
        let depth = 0.5 - 0.5 * dSin(ang)
        let sizeBase = 0.030 + scBits(i, 11.0) * 0.070
        let rad = dClamp(pxPerUnit * sizeBase * (0.70 + 0.56 * depth), 0.55, 6.4)
        let flick = 0.5 + 0.5 * dSin(t * (1.5 + scBits(i, 17.0) * 2.6) + toDouble(i) * 0.9)
        var col = rgba(255.0, 206.0, 118.0, 1.0)
        let fam = scBits(i, 23.0)
        if fam < 0.28 {
            col = rgba(255.0, 190.0, 100.0, 1.0)
        } else if fam < 0.46 {
            col = rgba(255.0, 235.0, 176.0, 1.0)
        } else if fam < 0.78 {
            col = rgba(255.0, 253.0, 242.0, 1.0)
        } else if fam < 0.93 {
            col = rgba(168.0, 250.0, 136.0, 1.0)
        } else {
            col = rgba(126.0, 240.0, 204.0, 1.0)
        }
        let lam = 0.70 + 0.30 * (0.5 + 0.5 * dCos(ang - 2.2))
        let baseA = (0.52 + 0.48 * depth) * (0.50 + 0.50 * flick) * lam
        if flick > 0.72 || rad > 2.2 {
            canvas.fillCircle(cx: p.x, cy: p.y, radius: rad * 2.6, color: withAlpha(col, 0.12 * baseA))
        }
        canvas.fillCircle(cx: p.x, cy: p.y, radius: rad, color: withAlpha(col, 0.95 * baseA))
        if scBits(i, 29.0) > 0.955 && flick > 0.68 {
            scDrawSparkle(
                canvas: canvas, ctx: ctx, x: p.x, y: p.y,
                arm: dMax(rad * 2.2, mPx(m, 1.2)),
                alpha: 0.30 * baseA * flick,
                color: rgba(255.0, 242.0, 204.0, 1.0)
            )
        }
    }

    // 4. 内层散点（少量补密度，贴表面外侧避免穿模）
    let shellN = 92
    for i in 0..<shellN {
        let h1 = scBits(i, 41.0)
        let h2 = scBits(i, 47.0)
        let h3 = scBits(i, 53.0)
        let u = dClamp(h1 * h1 * 0.55 + h1 * 0.45, 0.0, 1.0)
        let y = SC_TREE_BASE_Y + 0.22 + (SC_TREE_TOP - SC_TREE_BASE_Y - 0.50) * u
        let r = scTreeSolidR(y) * (1.00 + 0.06 * h2)
        let ang = h2 * DASH_PI * 2.0 + t * 0.10 + h3 * 1.4
        let X = SC_TREE_X + dCos(ang) * r
        let Z = SC_TREE_Z + dSin(ang) * r
        let p = scProj(cam, X, y, Z)
        let depth = 0.5 - 0.5 * dSin(ang)
        let rad = dClamp(pxPerUnit * (0.020 + 0.040 * h3) * (0.68 + 0.62 * depth), 0.5, 4.2)
        let flick = 0.42 + 0.58 * dSin(t * (1.1 + h3 * 2.8) + toDouble(i) * 1.31)
        var col = rgba(255.0, 210.0, 130.0, 1.0)
        if h3 < 0.42 {
            col = rgba(178.0, 250.0, 140.0, 1.0)
        } else if h3 > 0.82 {
            col = rgba(255.0, 252.0, 236.0, 1.0)
        }
        let lamS = 0.70 + 0.30 * (0.5 + 0.5 * dCos(ang - 2.2))
        let a = dMin(1.0, (0.34 + 0.44 * depth) * (0.40 + 0.60 * flick) * lamS)
        canvas.fillCircle(cx: p.x, cy: p.y, radius: rad, color: withAlpha(col, a))
    }

    // 5. 金粉微粒（极小尺寸 + 强闪烁）
    let dustN = 72
    for i in 0..<dustN {
        let h1 = scBits(i, 71.0)
        let h2 = scBits(i, 73.0)
        let h3 = scBits(i, 79.0)
        let ub = dClamp(h1 * h1 * 0.60 + h1 * 0.40, 0.0, 1.0)
        let y = SC_TREE_BASE_Y + 0.10 + (SC_TREE_TOP - SC_TREE_BASE_Y - 0.24) * ub
        let r = scTreeSolidR(y) * (1.00 + 0.10 * h2)
        let ang = h3 * DASH_PI * 2.0 - t * 0.05 + h1 * 2.2
        let p = scProj(cam, SC_TREE_X + dCos(ang) * r, y, SC_TREE_Z + dSin(ang) * r)
        let tw = dSin(t * (2.2 + h2 * 5.0) + toDouble(i) * 2.1)
        if tw < -0.10 {
            continue
        }
        let dpr = 0.5 - 0.5 * dSin(ang)
        let rad = dClamp(pxPerUnit * (0.012 + 0.020 * h3) * (0.70 + 0.60 * dpr), 0.35, 2.0)
        let lamD = 0.70 + 0.30 * (0.5 + 0.5 * dCos(ang - 2.2))
        let a = dMin(1.0, (0.14 + 0.50 * dMax(0.0, tw)) * (0.55 + 0.45 * dpr) * lamD)
        canvas.fillCircle(cx: p.x, cy: p.y, radius: rad, color: rgba(255.0, 226.0, 156.0, a))
    }

    // 6. 树芯暖光（只做加法，不破坏树体实体感）
    let coreN = 6
    for i in 0..<coreN {
        let u = toDouble(i) / toDouble(coreN - 1)
        let y = SC_TREE_BASE_Y + 0.8 + (SC_TREE_TOP - SC_TREE_BASE_Y - 1.4) * u
        let ang = scBits(i, 61.0) * DASH_PI * 2.0 + t * 0.2
        let r = scTreeSolidR(y) * 0.46
        let p = scProj(cam, SC_TREE_X + dCos(ang) * r, y, SC_TREE_Z + dSin(ang) * r)
        let rad = pxPerUnit * (0.14 + 0.09 * scBits(i, 67.0))
        let pulse = 0.55 + 0.45 * dSin(t * 1.2 + toDouble(i) * 0.8)
        canvas.fillCircle(cx: p.x, cy: p.y, radius: rad, color: rgba(255.0, 208.0, 132.0, 0.14 * pulse))
    }

    // 7. 树底接触阴影（压住树脚，避免浮在雪面上）
    let baseC = scProj(cam, SC_TREE_X, SC_TREE_BASE_Y, SC_TREE_Z)
    scFillEllipse(
        canvas: canvas, cx: baseC.x, cy: baseC.y + mPx(m, 1.2),
        rx: pxPerUnit * SC_TREE_BASE_R * 1.05, ry: pxPerUnit * SC_TREE_BASE_R * 0.20,
        color: rgba(4.0, 16.0, 26.0, 0.34)
    )
}

// MARK: - 树体金色雾光

private func scDrawTreeHaze(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    let pxPerUnit = cam.focal / SC_TREE_Z
    for k in 0..<4 {
        let u = toDouble(k) / 3.0
        let y = SC_TREE_BASE_Y + 0.5 + (SC_TREE_TOP - SC_TREE_BASE_Y - 1.0) * u
        let c = scProj(cam, SC_TREE_X, y, SC_TREE_Z)
        let rad = pxPerUnit * (2.3 - 1.6 * u)
        let pulse = 0.82 + 0.18 * dSin(t * 0.9 + u * 3.4)
        canvas.drawRadialGlow(
            cx: c.x, cy: c.y, radius: rad,
            innerColor: rgba(255.0, 188.0, 96.0, (0.038 + 0.020 * (1.0 - u)) * pulse + 0.016 * nitro),
            outerColor: rgba(255.0, 150.0, 60.0, 0.0)
        )
    }
    let center = scProj(cam, SC_TREE_X, SC_TREE_BASE_Y + 3.2, SC_TREE_Z)
    canvas.drawRadialGlow(
        cx: center.x, cy: center.y,
        radius: pxPerUnit * 4.4,
        innerColor: rgba(255.0, 196.0, 110.0, 0.034), outerColor: rgba(255.0, 160.0, 70.0, 0.0)
    )
}


// MARK: - 缠绕树体的金色缎带（参考图二的螺旋金带）

private func scDrawGoldRibbon(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double) {
    let m = ctx.metrics
    let pxPerUnit = cam.focal / SC_TREE_Z
    let bands = 2
    let segN = 60
    for b in 0..<bands {
        let phase = toDouble(b) * DASH_PI
        let path = DashPath()
        for i in 0..<segN {
            let u = toDouble(i) / toDouble(segN - 1)
            let y = SC_TREE_BASE_Y + 0.24 + (SC_TREE_TOP - SC_TREE_BASE_Y - 0.62) * u
            let r = scTreeSolidR(y) * 1.035
            let ang = phase + u * (DASH_PI * 2.0 * 4.6) + t * 0.16
            let p = scProj(cam, SC_TREE_X + dCos(ang) * r, y, SC_TREE_Z + dSin(ang) * r)
            if i == 0 {
                path.moveTo(p.x, p.y)
            } else {
                path.lineTo(p.x, p.y)
            }
        }
        // 底层暗金 + 上层亮金细线，形成缎带厚度
        canvas.strokePath(
            path: path, color: rgba(150.0, 98.0, 30.0, 0.32),
            lineWidth: dMax(1.0, mLine(m, 3.0)), cap: .round, join: .round, dash: nil
        )
        canvas.strokePath(
            path: path, color: rgba(246.0, 198.0, 96.0, 0.58),
            lineWidth: dMax(0.8, mLine(m, 1.3)), cap: .round, join: .round, dash: nil
        )
        // 缎带上的高光颗粒
        let beadN = 26
        for k in 0..<beadN {
            let hA = scBits(b * 97 + k, 137.0)
            let u = 0.04 + 0.92 * (toDouble(k) + hA * 0.8) / toDouble(beadN)
            let y = SC_TREE_BASE_Y + 0.24 + (SC_TREE_TOP - SC_TREE_BASE_Y - 0.62) * u
            let r = scTreeSolidR(y) * 1.045
            let ang = phase + u * (DASH_PI * 2.0 * 4.6) + t * 0.16
            let p = scProj(cam, SC_TREE_X + dCos(ang) * r, y, SC_TREE_Z + dSin(ang) * r)
            let depth = 0.5 - 0.5 * dSin(ang)
            let flick = 0.55 + 0.45 * dSin(t * (2.0 + hA * 3.4) + toDouble(k) * 1.7)
            let rad = dClamp(pxPerUnit * (0.026 + 0.030 * hA) * (0.66 + 0.60 * depth), 0.5, 5.0)
            let a = dMin(1.0, (0.28 + 0.55 * depth) * flick)
            canvas.fillCircle(cx: p.x, cy: p.y, radius: rad, color: rgba(255.0, 228.0, 152.0, a))
        }
    }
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
    canvas.fillCircle(cx: c.x, cy: c.y, radius: starR * 1.9, color: rgba(255.0, 246.0, 214.0, 0.16))
    canvas.fillCircle(cx: c.x, cy: c.y, radius: starR * 1.1, color: rgba(255.0, 252.0, 240.0, 0.42))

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
    // 半球外光：用双层低透明度圆替代 radial glow（每球省一次全屏模糊采样）
    let halo = 0.6 + 0.4 * tw
    canvas.fillCircle(cx: cx, cy: cy, radius: r * 1.95, color: withAlpha(tint, 0.055 * halo))
    canvas.fillCircle(cx: cx, cy: cy, radius: r * 1.32, color: withAlpha(tint, 0.070 * halo))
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
    canvas.fillRect(rect: DashRect(x: cx - w * 0.09, y: cy - h, width: w * 0.18, height: h), color: rgba(240.0, 198.0, 108.0, 1.0))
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
    for strand in 0..<2 {
        let turns = 4.6
        let segs = 36
        let base = 0.30 + 0.26 * toDouble(strand)
        var prevX = 0.0
        var prevY = 0.0
        for i in 0..<segs {
            let u = toDouble(i) / toDouble(segs)
            let y = SC_TREE_BASE_Y + 0.55 + (SC_TREE_TOP - SC_TREE_BASE_Y - 1.4) * u
            let r = scTreeRadiusAt(y) * 1.03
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
        let r = scTreeRadiusAt(y) * (0.96 + 0.16 * scBits(i, 811.0))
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
    let coneN = 16
    for i in 0..<coneN {
        let u = scBits(i, 853.0)
        let y = SC_TREE_BASE_Y + 0.85 + (SC_TREE_TOP - SC_TREE_BASE_Y - 2.2) * u
        let r = scTreeRadiusAt(y) * (0.95 + 0.14 * scBits(i, 857.0))
        let ang = scBits(i, 859.0) * DASH_PI * 2.0 + 0.9
        let p = scProj(cam, SC_TREE_X + dCos(ang) * r, y, SC_TREE_Z + dSin(ang) * r)
        let h = dClamp(pxPerUnit * 0.30 * (0.7 + 0.5 * (0.5 - 0.5 * dSin(ang))), 3.0, 22.0)
        scDrawPineCone(canvas: canvas, ctx: ctx, cx: p.x, cy: p.y, h: h)
    }

    // 迷你礼物盒
    let giftN = 8
    for i in 0..<giftN {
        let u = scBits(i, 863.0)
        let y = SC_TREE_BASE_Y + 0.65 + (SC_TREE_TOP - SC_TREE_BASE_Y - 2.8) * u * 0.7
        let r = scTreeRadiusAt(y) * (0.98 + 0.12 * scBits(i, 867.0))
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
        let gcx = (pLB.x + pRB.x) * 0.5
        let gcy = pLB.y - s * h * 0.4
        let grx = dAbs(pRB.x - pLB.x) * 1.5
        canvas.fillCircle(cx: gcx, cy: gcy, radius: grx, color: withAlpha(specs[i], 0.05 * tw))
        canvas.fillCircle(cx: gcx, cy: gcy, radius: grx * 0.52, color: withAlpha(specs[i], 0.07 * tw))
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

// MARK: - 远处分层雪松林（补足远景纵深，纯三角叠层，轻量）

private func scDrawDistantPines(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double) {
    let W = ctx.screen.width
    for i in 0..<14 {
        let layer = i % 3
        let lf = toDouble(layer) / 2.0
        let h1 = scBits(i, 1301.0)
        let h2 = scBits(i, 1307.0)
        let h3 = scBits(i, 1311.0)
        let Z = 46.0 + 24.0 * lf + 22.0 * h1
        let sFrac = 0.03 + 0.94 * ((toDouble(i) + 0.5 + (h2 - 0.5) * 0.6) / 14.0)
        // 世界坐标固定：屏幕基准位置反推，随环绕机位产生远景视差
        let X = (sFrac * W - W * 0.5) * Z / cam.focal
        let baseP = scProj(cam, X, 0.0, Z)
        let ppu = cam.focal / Z
        let ht = ppu * (4.4 + 2.2 * h3)
        let hw = ht * 0.30
        let colBase = mixColor(rgba(24.0, 46.0, 74.0), rgba(120.0, 150.0, 190.0), 0.22 + 0.74 * lf)
        let alpha = 0.58 + 0.32 * lf
        let sway = dSin(t * 0.24 + toDouble(i) * 1.3) * hw * 0.05
        for k in 0..<3 {
            let shrink = 1.0 - toDouble(k) * 0.30
            let yTop = baseP.y - ht * (0.40 + 0.29 * toDouble(k))
            let yBot = baseP.y - ht * (0.04 + 0.30 * toDouble(k))
            let hwK = hw * shrink
            let cxK = baseP.x + sway * (1.0 + toDouble(k) * 0.4)
            let tri = DashPath()
            tri.moveTo(cxK, yTop)
            tri.lineTo(cxK + hwK, yBot)
            tri.lineTo(cxK - hwK, yBot)
            tri.close()
            canvas.fillPath(
                path: tri,
                color: withAlpha(colBase, alpha * (0.70 + 0.12 * toDouble(k)))
            )
            if k == 2 {
                let capW = hwK * 1.15
                let capB = yTop + (yBot - yTop) * 0.46
                let cap = DashPath()
                cap.moveTo(cxK, yTop)
                cap.lineTo(cxK + capW * 0.5, capB)
                cap.lineTo(cxK - capW * 0.5, capB)
                cap.close()
                canvas.fillPath(path: cap, color: rgba(208.0, 226.0, 250.0, (0.34 + 0.22 * lf) * alpha))
            }
        }
    }
}

// MARK: - 树底雪地镜面倒影

private func scDrawTreeReflection(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double) {
    let base = scProj(cam, SC_TREE_X, 0.0, SC_TREE_Z)
    let ppu = cam.focal / SC_TREE_Z
    for i in 0..<6 {
        let u = toDouble(i) / 5.0
        let breath = 0.88 + 0.12 * dSin(t * 0.85 + u * 2.4)
        let a = (0.22 - 0.18 * u) * breath
        scFillEllipse(
            canvas: canvas,
            cx: base.x + (scBits(i, 1401.0) - 0.5) * ppu * 0.34,
            cy: base.y + ppu * (0.16 + 0.60 * u),
            rx: ppu * (2.50 + 1.05 * u),
            ry: ppu * (0.14 + 0.30 * u),
            color: rgba(255.0, 186.0, 110.0, a)
        )
    }
    canvas.drawRadialGlow(
        cx: base.x, cy: base.y - ppu * 1.6, radius: ppu * 3.3,
        innerColor: rgba(255.0, 178.0, 96.0, 0.06),
        outerColor: rgba(255.0, 150.0, 70.0, 0.0)
    )
}

// MARK: - 树前散落小礼物盒

private func scDrawSnowGifts(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double) {
    for i in 0..<4 {
        let h1 = scBits(i, 1501.0)
        let h2 = scBits(i, 1507.0)
        let X = (h1 - 0.45) * 8.6 + 2.0
        let Z = 17.0 + 5.0 * h2
        let p = scProj(cam, X, 0.0, Z)
        let ppu = cam.focal / Z
        let sz = ppu * (0.32 + 0.20 * h1)
        let tw = 0.5 + 0.5 * dSin(t * 0.9 + toDouble(i) * 1.7)
        var bodyCol = rgba(196.0, 46.0, 54.0)
        if i == 1 {
            bodyCol = rgba(222.0, 172.0, 86.0)
        } else if i == 2 {
            bodyCol = rgba(38.0, 122.0, 86.0)
        }
        scFillEllipse(
            canvas: canvas, cx: p.x, cy: p.y + sz * 0.05,
            rx: sz * 0.86, ry: sz * 0.30, color: rgba(6.0, 16.0, 34.0, 0.34)
        )
        canvas.fillCircle(cx: p.x, cy: p.y - sz * 0.50, radius: sz * 1.20, color: withAlpha(bodyCol, 0.05 + 0.05 * tw))
        canvas.fillCircle(cx: p.x, cy: p.y - sz * 0.50, radius: sz * 0.80, color: withAlpha(bodyCol, 0.06 + 0.05 * tw))
        canvas.fillRect(
            rect: DashRect(x: p.x - sz * 0.46, y: p.y - sz * 0.92, width: sz * 0.92, height: sz * 0.86),
            color: withAlpha(bodyCol, 0.97)
        )
        canvas.fillRect(
            rect: DashRect(x: p.x + sz * 0.12, y: p.y - sz * 0.92, width: sz * 0.34, height: sz * 0.86),
            color: rgba(10.0, 12.0, 20.0, 0.26)
        )
        canvas.fillRect(
            rect: DashRect(x: p.x - sz * 0.09, y: p.y - sz * 0.92, width: sz * 0.18, height: sz * 0.86),
            color: rgba(240.0, 198.0, 108.0, 0.94)
        )
        canvas.fillRect(
            rect: DashRect(x: p.x - sz * 0.56, y: p.y - sz * 1.12, width: sz * 1.12, height: sz * 0.22),
            color: withAlpha(mixColor(bodyCol, rgba(255.0, 255.0, 255.0), 0.30), 0.97)
        )
        canvas.fillCircle(cx: p.x, cy: p.y - sz * 1.22, radius: sz * 0.14, color: rgba(255.0, 226.0, 150.0, 0.62 + 0.30 * tw))
    }
}


// MARK: - 基础绘图小工具

private func scSeg(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> DashPath {
    let p = DashPath()
    p.moveTo(x0, y0)
    p.lineTo(x1, y1)
    return p
}

// 圆角卡片 / 胶囊底（基准写法：DashPath.addRoundedRect + fillPath + strokePath）
private func scFillRoundedCard(
    canvas: DashCanvas,
    rect: DashRect,
    radius: Double,
    fill: DashColor,
    stroke: DashColor? = nil,
    lineWidth: Double = 0.0
) {
    let p = DashPath()
    p.addRoundedRect(rect, radius)
    canvas.fillPath(path: p, color: fill)
    if let sc = stroke, lineWidth > 0.1 {
        canvas.strokePath(path: p, color: sc, lineWidth: lineWidth, cap: .round, join: .round, dash: nil)
    }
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
    for i in 0..<44 {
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
    for i in 0..<26 {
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
    for i in 0..<10 {
        let seed = scBits(i, 941.0)
        let speed = mPx(m, 96.0 + 130.0 * seed) * boost
        let ySpan = H * 1.25
        let py = dRem(scBits(i, 947.0) * ySpan + t * speed, ySpan) - H * 0.08
        let sway = dSin(t * (1.2 + seed * 1.9) + toDouble(i) * 2.1) * mPx(m, 26.0) * wind
        let px = dRem(scBits(i, 951.0) * W + sway + t * mPx(m, 22.0) * wind, W)
        let rr = mPx(m, 2.6 + 2.6 * seed)
        canvas.fillCircle(cx: px, cy: py, radius: rr * 2.4, color: rgba(216.0, 234.0, 255, 0.12))
        canvas.fillCircle(cx: px, cy: py, radius: rr * 1.5, color: rgba(236.0, 246.0, 255, 0.26))
        canvas.fillCircle(cx: px, cy: py, radius: rr, color: rgba(252.0, 254.0, 255, 0.88))
    }
}

// MARK: - 高空雪橇 + 圣诞老人（氮气抬头可见）

private func scDrawSleigh(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    let m = ctx.metrics
    let W = ctx.screen.width
    let H = ctx.screen.height
    let nitroA = dClamp(nitro, 0.0, 1.0)
    let bandH = dMax(mPx(m, 21.0), ctx.screen.topInset + mPx(m, 6.5))

    // 机体基准尺寸（氮气时略放大）
    let s = mPx(m, 46.0) * (0.94 + 0.18 * nitroA)

    // 只在氮气把摄像机抬到足够高时才出现：轻给油门不露、抬头到位才看到雪橇与圣诞老人
    if nitroA <= 0.26 {
        return
    }
    let vis = dClamp((nitroA - 0.26) / 0.52, 0.0, 1.0)
    if vis <= 0.0 {
        return
    }
    var manX = W * 0.52 + dSin(t * 0.37) * mPx(m, 5.0)
    if m.isCompactScreen {
        manX = dClamp(manX, W * 0.36, W * 0.64)
    }
    // smoothstep：抬头越高，机身自画面上方落得越深、越靠画面中央
    let ease = vis * vis * (3.0 - 2.0 * vis)
    let hoverY = dClamp(H * (0.22 + 0.12 * vis), bandH + mPx(m, 64.0), H * 0.42)
    let topY = -s * 1.90
    var manY = topY + (hoverY - topY) * ease
    manY = manY + dSin(t * 1.15) * mPx(m, 5.0) * vis
    let a = vis

    let cx = manX - s * 0.28
    let cy = manY - s * 0.14

    // 拖尾光带：4 层（原 7 层），沿运动反方向逐渐变淡
    for i in 0..<4 {
        let uu = toDouble(i) / 3.0
        canvas.drawRadialGlow(
            cx: cx - s * (0.95 + 2.30 * uu),
            cy: cy + s * (0.10 + 0.16 * uu),
            radius: s * (2.05 - 0.45 * uu),
            innerColor: rgba(255.0, 206.0, 132.0, (0.17 - 0.11 * uu) * a),
            outerColor: rgba(255.0, 170.0, 90.0, 0.0)
        )
    }

    // 星尘（沿拖尾下落）
    for i in 0..<10 {
        let uu = scBits(i, 961.0)
        let px = cx - s * (0.5 + 4.4 * uu)
        let py = cy + s * (0.24 + 0.48 * scBits(i, 967.0)) + dSin(t * 2.0 + uu * 6.0) * s * 0.12
        let tw = 0.5 + 0.5 * dSin(t * 3.0 + toDouble(i))
        canvas.fillCircle(cx: px, cy: py, radius: mPx(m, 0.8 + 1.1 * uu), color: rgba(255.0, 240.0, 200.0, 0.42 * a * tw))
    }

    // 金色双滑轨（弓形金属，带前端上翘）
    let runner = DashPath()
    runner.moveTo(cx - s * 0.16, cy + s * 0.84)
    runner.quadTo(cx + s * 0.82, cy + s * 1.00, cx + s * 1.26, cy + s * 0.52)
    runner.moveTo(cx - s * 0.10, cy + s * 0.60)
    runner.quadTo(cx + s * 0.68, cy + s * 0.76, cx + s * 1.06, cy + s * 0.40)
    canvas.strokePath(
        path: runner, color: rgba(252.0, 214.0, 140.0, 0.90 * a),
        lineWidth: mLine(m, 2.0), cap: .round, join: .round, dash: nil
    )

    // 红色车身（金描边）
    let bodyP = DashPath()
    bodyP.moveTo(cx - s * 0.74, cy + s * 0.10)
    bodyP.quadTo(cx - s * 0.60, cy + s * 0.66, cx + s * 0.46, cy + s * 0.70)
    bodyP.quadTo(cx + s * 1.18, cy + s * 0.66, cx + s * 1.24, cy + s * 0.34)
    bodyP.quadTo(cx + s * 0.80, cy + s * 0.24, cx + s * 0.30, cy + s * 0.20)
    bodyP.quadTo(cx - s * 0.26, cy + s * 0.16, cx - s * 0.74, cy + s * 0.10)
    bodyP.close()
    canvas.fillPath(path: bodyP, color: rgba(176.0, 32.0, 40.0, 0.97 * a))
    canvas.strokePath(
        path: bodyP, color: rgba(255.0, 218.0, 148.0, 0.86 * a),
        lineWidth: mLine(m, 1.5), cap: .round, join: .round, dash: nil
    )

    // 车身金色雕花曲线（两道）
    let scroll = DashPath()
    scroll.moveTo(cx - s * 0.52, cy + s * 0.40)
    scroll.quadTo(cx - s * 0.10, cy + s * 0.58, cx + s * 0.34, cy + s * 0.44)
    scroll.moveTo(cx + s * 0.10, cy + s * 0.60)
    scroll.quadTo(cx + s * 0.52, cy + s * 0.72, cx + s * 0.96, cy + s * 0.50)
    canvas.strokePath(
        path: scroll, color: rgba(255.0, 226.0, 168.0, 0.42 * a),
        lineWidth: mLine(m, 0.9), cap: .round, join: .round, dash: nil
    )

    // 座椅靠背
    let backP = DashPath()
    backP.moveTo(cx - s * 0.66, cy + s * 0.14)
    backP.quadTo(cx - s * 0.86, cy - s * 0.44, cx - s * 0.40, cy - s * 0.62)
    backP.lineTo(cx - s * 0.24, cy - s * 0.52)
    backP.quadTo(cx - s * 0.50, cy - s * 0.30, cx - s * 0.44, cy + s * 0.12)
    backP.close()
    canvas.fillPath(path: backP, color: rgba(140.0, 22.0, 32.0, 0.94 * a))

    // 圣诞老人：红衣身体 + 黑腰带 + 白胡子 + 红帽子
    let sx0 = cx - s * 0.16
    let sy0 = cy - s * 0.16
    let torso = DashPath()
    torso.moveTo(sx0 - s * 0.30, sy0 + s * 0.30)
    torso.quadTo(sx0 - s * 0.34, sy0 - s * 0.26, sx0 + s * 0.02, sy0 - s * 0.34)
    torso.quadTo(sx0 + s * 0.32, sy0 - s * 0.24, sx0 + s * 0.28, sy0 + s * 0.30)
    torso.close()
    canvas.fillPath(path: torso, color: rgba(198.0, 34.0, 44.0, 0.97 * a))
    // 黑腰带
    canvas.fillRect(
        rect: DashRect(x: sx0 - s * 0.30, y: sy0 + s * 0.02, width: s * 0.58, height: s * 0.14),
        color: rgba(26.0, 20.0, 22.0, 0.92 * a)
    )
    canvas.fillRect(
        rect: DashRect(x: sx0 - s * 0.06, y: sy0 + s * 0.01, width: s * 0.12, height: s * 0.16),
        color: rgba(252.0, 212.0, 130.0, 0.92 * a)
    )
    // 白胡子
    let beardP = DashPath()
    beardP.moveTo(sx0 - s * 0.18, sy0 - s * 0.30)
    beardP.quadTo(sx0 - s * 0.22, sy0 + s * 0.06, sx0 + s * 0.02, sy0 + s * 0.04)
    beardP.quadTo(sx0 + s * 0.22, sy0 + s * 0.02, sx0 + s * 0.16, sy0 - s * 0.30)
    beardP.close()
    canvas.fillPath(path: beardP, color: rgba(246.0, 244.0, 240.0, 0.95 * a))
    // 脸
    canvas.fillCircle(cx: sx0, cy: sy0 - s * 0.30, radius: s * 0.13, color: rgba(248.0, 208.0, 176.0, 0.96 * a))
    // 红帽子（帽尖后倾，带白绒球）
    let hatP = DashPath()
    hatP.moveTo(sx0 - s * 0.20, sy0 - s * 0.34)
    hatP.quadTo(sx0 - s * 0.10, sy0 - s * 0.62, sx0 + s * 0.10, sy0 - s * 0.56)
    hatP.quadTo(sx0 + s * 0.34, sy0 - s * 0.50, sx0 + s * 0.30, sy0 - s * 0.34)
    hatP.close()
    canvas.fillPath(path: hatP, color: rgba(206.0, 40.0, 48.0, 0.97 * a))
    canvas.fillCircle(cx: sx0 + s * 0.34, cy: sy0 - s * 0.50, radius: s * 0.07, color: rgba(248.0, 246.0, 242, 0.95 * a))
    // 帽檐白边
    canvas.fillRect(
        rect: DashRect(x: sx0 - s * 0.21, y: sy0 - s * 0.40, width: s * 0.42, height: s * 0.08),
        color: rgba(248.0, 246.0, 242, 0.92 * a)
    )
    // 缰绳（从手部延伸到驯鹿）
    let rein = DashPath()
    rein.moveTo(sx0 + s * 0.22, sy0 + s * 0.16)
    rein.quadTo(sx0 + s * 1.20, sy0 - s * 0.06, cx + s * 1.86, cy + s * 0.02)
    canvas.strokePath(
        path: rein, color: rgba(252.0, 222.0, 164.0, 0.55 * a),
        lineWidth: mLine(m, 0.9), cap: .round, join: .round, dash: nil
    )
    // 礼物袋暖光（袋口 1 次 glow）
    canvas.drawRadialGlow(
        cx: cx - s * 0.62, cy: cy + s * 0.06, radius: s * 0.62,
        innerColor: rgba(255.0, 196.0, 120.0, 0.24 * a), outerColor: rgba(255.0, 170.0, 90.0, 0.0)
    )

    // 前方驯鹿：浅棕立体造型（背脊高光 / 腹底暗部 / 白胸腹 / 红围巾 / 白鹿角）
    let dx = cx + s * 2.02
    let dy = cy + s * 0.16
    let deerBody = DashPath()
    deerBody.moveTo(dx - s * 0.62, dy - s * 0.04)
    deerBody.quadTo(dx - s * 0.20, dy - s * 0.46, dx + s * 0.38, dy - s * 0.30)
    deerBody.quadTo(dx + s * 0.72, dy - s * 0.20, dx + s * 0.66, dy + s * 0.04)
    deerBody.quadTo(dx + s * 0.10, dy + s * 0.30, dx - s * 0.56, dy + s * 0.20)
    deerBody.close()
    canvas.fillPath(path: deerBody, color: rgba(150.0, 110.0, 78.0, 0.97 * a))
    // 背脊高光
    scFillEllipse(
        canvas: canvas, cx: dx - s * 0.08, cy: dy - s * 0.26,
        rx: s * 0.40, ry: s * 0.11, color: rgba(198.0, 164.0, 124, 0.85 * a)
    )
    // 腹底暗部
    scFillEllipse(
        canvas: canvas, cx: dx + s * 0.02, cy: dy + s * 0.16,
        rx: s * 0.46, ry: s * 0.13, color: rgba(88.0, 58.0, 40.0, 0.80 * a)
    )
    // 白色胸腹
    scFillEllipse(
        canvas: canvas, cx: dx + s * 0.36, cy: dy + s * 0.04,
        rx: s * 0.21, ry: s * 0.19, color: rgba(244.0, 240.0, 232.0, 0.90 * a)
    )
    // 四条细腿（前后交替摆动）
    for k in 0..<4 {
        let lx = dx - s * 0.44 + toDouble(k) * s * 0.34
        let swing = dSin(t * 3.2 + toDouble(k) * 1.5) * s * 0.13
        canvas.strokePath(
            path: scSeg(lx, dy + s * 0.14, lx + swing, dy + s * 0.62),
            color: rgba(104.0, 72.0, 48.0, 0.95 * a),
            lineWidth: mLine(m, 1.6), cap: .round, join: .round, dash: nil
        )
        canvas.fillCircle(
            cx: lx + swing, cy: dy + s * 0.64,
            radius: mLine(m, 1.4), color: rgba(60.0, 42.0, 30.0, 0.90 * a)
        )
    }
    // 颈
    canvas.strokePath(
        path: scSeg(dx + s * 0.46, dy - s * 0.20, dx + s * 0.84, dy - s * 0.56),
        color: rgba(150.0, 110.0, 78.0, 0.97 * a),
        lineWidth: mLine(m, 5.0), cap: .round, join: .round, dash: nil
    )
    // 头
    scFillEllipse(
        canvas: canvas, cx: dx + s * 0.92, cy: dy - s * 0.60,
        rx: s * 0.19, ry: s * 0.13, color: rgba(162.0, 122.0, 88.0, 0.97 * a)
    )
    // 耳朵
    let earP = DashPath()
    earP.moveTo(dx + s * 0.84, dy - s * 0.72)
    earP.lineTo(dx + s * 0.74, dy - s * 0.92)
    earP.lineTo(dx + s * 0.96, dy - s * 0.74)
    earP.close()
    canvas.fillPath(path: earP, color: rgba(150.0, 110.0, 78.0, 0.95 * a))
    // 白色分叉鹿角
    for side in 0..<2 {
        let dirX = 1.0 - 2.0 * toDouble(side)
        let ax = dx + s * 0.90 + dirX * s * 0.04
        let ay = dy - s * 0.72
        canvas.strokePath(
            path: scSeg(ax, ay, ax + dirX * s * 0.32, ay - s * 0.30),
            color: rgba(234.0, 220.0, 188.0, 0.94 * a),
            lineWidth: mLine(m, 1.6), cap: .round, join: .round, dash: nil
        )
        canvas.strokePath(
            path: scSeg(ax + dirX * s * 0.14, ay - s * 0.13, ax + dirX * s * 0.08, ay - s * 0.36),
            color: rgba(234.0, 220.0, 188.0, 0.90 * a),
            lineWidth: mLine(m, 1.2), cap: .round, join: .round, dash: nil
        )
        canvas.strokePath(
            path: scSeg(ax + dirX * s * 0.28, ay - s * 0.26, ax + dirX * s * 0.46, ay - s * 0.30),
            color: rgba(234.0, 220.0, 188.0, 0.90 * a),
            lineWidth: mLine(m, 1.2), cap: .round, join: .round, dash: nil
        )
    }
    // 红围巾
    let scarfP = DashPath()
    scarfP.moveTo(dx + s * 0.52, dy - s * 0.32)
    scarfP.quadTo(dx + s * 0.72, dy - s * 0.26, dx + s * 0.78, dy - s * 0.42)
    scarfP.quadTo(dx + s * 0.64, dy - s * 0.48, dx + s * 0.52, dy - s * 0.42)
    scarfP.close()
    canvas.fillPath(path: scarfP, color: rgba(206.0, 40.0, 46.0, 0.96 * a))
    canvas.strokePath(
        path: scSeg(dx + s * 0.62, dy - s * 0.32, dx + s * 0.56 - dSin(t * 2.4) * s * 0.10, dy - s * 0.08),
        color: rgba(206.0, 40.0, 46.0, 0.92 * a),
        lineWidth: mLine(m, 1.8), cap: .round, join: .round, dash: nil
    )
    // 眼 + 红鼻（含 1 次 glow）
    canvas.fillCircle(cx: dx + s * 0.98, cy: dy - s * 0.64, radius: mLine(m, 1.2), color: rgba(24.0, 16.0, 12.0, 0.92 * a))
    canvas.fillCircle(cx: dx + s * 1.06, cy: dy - s * 0.54, radius: s * 0.06, color: rgba(255.0, 92.0, 92.0, 0.96 * a))
    canvas.drawRadialGlow(
        cx: dx + s * 1.06, cy: dy - s * 0.54, radius: s * 0.40,
        innerColor: rgba(255.0, 84.0, 84.0, 0.30 * a), outerColor: rgba(255.0, 60.0, 60.0, 0.0)
    )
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

    let titleText = "Merry Christmas"
    let subText = "SNOWY NIGHT"
    let size = mSp(m, 21.0)
    let subSize = mSp(m, 7.5)

    // 顶部导航带高度（与 scDrawSleigh 一致）
    let bandH = dMax(mPx(m, 21.0), ctx.screen.topInset + mPx(m, 7.0))

    // 底部状态栏纵向位置（与 scDrawHud 一致）
    let dockH = mPx(m, 52.0)
    let dockY = H - dMax(dockH + mPx(m, 8.0), ctx.screen.bottomInset + dockH * 0.55)

    // 右下角落款：整块右对齐收在右下角，副标题底边始终压在状态栏之上
    let blockH = size * 1.02 + subSize * 1.9
    let px = W - mPx(m, 24.0) - size * 3.30
    var py = dockY - mPx(m, 22.0) - blockH * 0.5
    let minY = bandH + size * 0.95 + mPx(m, 6.0)
    if py < minY {
        py = minY
    }
    py = py - mPx(m, 5.0) * dClamp(nitro, 0.0, 1.0)

    // 外光晕（全帧仅此 1 次）
    canvas.drawRadialGlow(
        cx: px + size * 1.9, cy: py - size * 0.26,
        radius: size * 3.9,
        innerColor: rgba(255.0, 186.0, 92.0, 0.13 * alpha + 0.04 * dClamp(nitro, 0.0, 1.0)),
        outerColor: rgba(255.0, 152.0, 66.0, 0.0)
    )

    // 外描边环：4 层（原 12 层）
    let off1 = mPx(m, 2.1)
    for i in 0..<4 {
        let ang = toDouble(i) * (DASH_PI * 0.5) + DASH_PI * 0.25
        canvas.drawText(
            text: titleText,
            x: px + dCos(ang) * off1, y: py + dSin(ang) * off1,
            size: size,
            weight: .heavy,
            color: rgba(255.0, 168.0, 74.0, 0.20 * alpha),
            align: .center,
            monoDigits: false,
            glowColor: nil,
            skew: -0.04, kern: 0.0
        )
    }

    // 内描边环：2 层（原 8 层）
    let off2 = mPx(m, 0.9)
    for i in 0..<2 {
        let ang = toDouble(i) * DASH_PI + DASH_PI * 0.5
        canvas.drawText(
            text: titleText,
            x: px + dCos(ang) * off2, y: py + dSin(ang) * off2,
            size: size,
            weight: .heavy,
            color: rgba(255.0, 220.0, 154.0, 0.30 * alpha),
            align: .center,
            monoDigits: false,
            glowColor: nil,
            skew: -0.04, kern: 0.0
        )
    }

    // 主体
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

    // 手绘感下划线（双层弧线 + 收尾亮点）
    let uw = size * 3.30
    let uy = py + size * 0.44
    let swash = DashPath()
    swash.moveTo(px - uw, uy + size * 0.10)
    swash.quadTo(px, uy + size * 0.42, px + uw, uy - size * 0.02)
    canvas.strokePath(
        path: swash, color: rgba(255.0, 196.0, 104.0, 0.44 * alpha),
        lineWidth: mLine(m, 1.2), cap: .round, join: .round, dash: nil
    )
    let swash2 = DashPath()
    swash2.moveTo(px - uw * 0.72, uy + size * 0.26)
    swash2.quadTo(px, uy + size * 0.52, px + uw * 0.66, uy + size * 0.12)
    canvas.strokePath(
        path: swash2, color: rgba(255.0, 236.0, 186.0, 0.24 * alpha),
        lineWidth: mLine(m, 0.8), cap: .round, join: .round, dash: nil
    )
    canvas.fillCircle(cx: px - uw, cy: uy + size * 0.10, radius: mPx(m, 1.3), color: rgba(255.0, 226.0, 160.0, 0.55 * alpha))
    canvas.fillCircle(cx: px + uw, cy: uy - size * 0.02, radius: mPx(m, 1.1), color: rgba(255.0, 226.0, 160.0, 0.45 * alpha))

    // 副标题
    canvas.drawText(
        text: subText,
        x: px, y: py + size * 1.05,
        size: subSize,
        weight: .bold,
        color: rgba(190.0, 220.0, 250.0, 0.56 * alpha),
        align: .center,
        monoDigits: false,
        glowColor: rgba(120.0, 170.0, 240.0, 0.30 * alpha),
        skew: 0.06, kern: 0.0
    )

    // 标题周围细碎闪点：6 个（原 12 个）
    for i in 0..<6 {
        let uu = scBits(i, 971.0)
        let ang = uu * DASH_PI * 2.0 + t * 0.4
        let rr = size * (1.4 + 1.5 * scBits(i, 977.0))
        let sx = px + dCos(ang) * rr
        let sy = py - size * 0.2 + dSin(ang) * rr * 0.55
        let tw = 0.4 + 0.6 * dSin(t * 2.4 + toDouble(i) * 1.7)
        canvas.fillCircle(cx: sx, cy: sy, radius: mPx(m, 0.9 + 1.1 * tw), color: rgba(255.0, 244.0, 208.0, 0.46 * alpha * tw))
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
        cx: cx, centerY: cy - ringR - mPx(m, 32.0),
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

// 数值文本（走字符串插值，实车运行基准已确认插值可用）
private func scNumText(_ v: Double, _ digits: Int) -> String {
    // 0.1.6：移除运行期补零循环，改为无循环整数分支，避免指令数超配额
    if digits <= 0 {
        return "\(roundInt(v))"
    }
    if digits == 1 {
        let iv1 = roundInt(v * 10.0)
        var av1 = iv1
        if av1 < 0 {
            av1 = -av1
        }
        let h1 = av1 / 10
        let t1 = av1 - h1 * 10
        if iv1 < 0 {
            return "-\(h1).\(t1)"
        }
        return "\(h1).\(t1)"
    }
    let iv2 = roundInt(v * 100.0)
    var av2 = iv2
    if av2 < 0 {
        av2 = -av2
    }
    let h2 = av2 / 100
    let t2 = av2 - h2 * 100
    var s2 = "\(t2)"
    if t2 < 10 {
        s2 = "0\(t2)"
    }
    if iv2 < 0 {
        return "-\(h2).\(s2)"
    }
    return "\(h2).\(s2)"
}

// 温度文本（带摄氏度符号）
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
    let bw = mPx(m, 46.0)
    let bh = mPx(m, 33.0)
    let lidH = mPx(m, 8.6)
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
        mPx(m, 3.4)
    )
    canvas.fillPath(path: body, color: withAlpha(red, 0.94 * alpha))
    canvas.strokePath(
        path: body, color: withAlpha(gold, 0.86 * alpha),
        lineWidth: mLine(m, 1.2), cap: .round, join: .round, dash: nil
    )
    canvas.fillRect(
        rect: DashRect(x: cx - bw * 0.085, y: boxTop, width: bw * 0.17, height: bh),
        color: withAlpha(gold, 0.86 * alpha)
    )

    let lidTop = boxTop - lidH
    let lid = DashPath()
    lid.addRoundedRect(
        DashRect(x: cx - bw * 0.56, y: lidTop, width: bw * 1.12, height: lidH),
        mPx(m, 2.8)
    )
    canvas.fillPath(path: lid, color: rgba(202.0, 38.0, 48.0, 0.96 * alpha))
    canvas.strokePath(
        path: lid, color: withAlpha(gold, 0.92 * alpha),
        lineWidth: mLine(m, 1.1), cap: .round, join: .round, dash: nil
    )
    canvas.fillRect(
        rect: DashRect(x: cx - bw * 0.085, y: lidTop, width: bw * 0.17, height: lidH),
        color: withAlpha(gold, 0.92 * alpha)
    )

    let bowY = lidTop - mPx(m, 2.2)
    scFillEllipse(
        canvas: canvas, cx: cx - bw * 0.16, cy: bowY,
        rx: bw * 0.20, ry: bh * 0.13, color: withAlpha(gold, 0.90 * alpha)
    )
    scFillEllipse(
        canvas: canvas, cx: cx + bw * 0.16, cy: bowY,
        rx: bw * 0.20, ry: bh * 0.13, color: withAlpha(gold, 0.90 * alpha)
    )
    canvas.fillCircle(
        cx: cx, cy: bowY, radius: mPx(m, 2.4),
        color: rgba(255.0, 242.0, 214.0, 0.95 * alpha)
    )

    // 档位字：盒内正中、深色描边 + 亮字，缩小盒体后仍清晰
    canvas.drawText(
        text: txt,
        x: cx, y: centerY + mSp(m, 18.0) * 0.34,
        size: mSp(m, 18.0),
        weight: .heavy,
        color: rgba(255.0, 252.0, 244.0, alpha),
        align: .center,
        monoDigits: true,
        glowColor: withAlpha(rgba(120.0, 12.0, 20.0), 0.85 * alpha),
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

// 主题调色板（供运行时标准组件使用，字段顺序与现役基准一致）
private func scMakeThemePalette() -> DashThemePalette {
    return DashThemePalette(
        isDark: true,
        bgPrimary: rgba(18.0, 30.0, 54.0),
        surfaceFill: rgba(232.0, 244.0, 255.0, 0.88),
        surfaceStroke: rgba(255.0, 228.0, 180.0, 0.50),
        trackFill: rgba(28.0, 44.0, 72.0, 0.16),
        textPrimary: rgba(240.0, 248.0, 255.0),
        textSecondary: rgba(198.0, 222.0, 252.0),
        textMuted: rgba(176.0, 204.0, 236.0, 0.66),
        accentPrimary: rgba(255.0, 214.0, 148.0),
        accentSecondary: rgba(150.0, 200.0, 255.0),
        accentWarn: rgba(238.0, 136.0, 34.0),
        accentDanger: rgba(232.0, 44.0, 92.0),
        accentRegen: rgba(46.0, 188.0, 152.0)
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

    scFillRoundedCard(
        canvas: canvas,
        rect: card,
        radius: radius,
        fill: rgba(214.0, 234.0, 255.0, 0.13 * alpha),
        stroke: rgba(255.0, 228.0, 180.0, 0.36 * alpha),
        lineWidth: mLine(m, 1.0)
    )
    scFillRoundedCard(
        canvas: canvas,
        rect: DashRect(
            x: padX + mPx(m, 3.0), y: dockY + mPx(m, 3.0),
            width: cardW - mPx(m, 6.0), height: dockH * 0.40
        ),
        radius: dockH * 0.20,
        fill: rgba(240.0, 248.0, 255.0, 0.10 * alpha),
        stroke: nil,
        lineWidth: 0.0
    )
    canvas.strokePath(
        path: scSeg(padX + cardW * 0.06, dockY + mPx(m, 1.4), padX + cardW * 0.94, dockY + mPx(m, 1.4)),
        color: rgba(255.0, 226.0, 168.0, 0.36 * alpha),
        lineWidth: mLine(m, 1.0), cap: .round, join: .round, dash: nil
    )

    let midY = dockY + dockH * 0.5
    // 统一视觉中线：各字号 baseline = midY + size * 0.36，使时间与里程、电量、电压同高
    let clockSize = mSp(m, 20.0)
    let tripSize = mSp(m, 15.0)
    let batSize = mSp(m, 13.5)
    let voltSize = mSp(m, 11.0)
    let baseY = midY + clockSize * 0.36
    var cursorX = padX + mPx(m, 15.0)

    // 时间
    let clockTxt = snapshotClockText(ctx.s)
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
    canvas.drawText(
        text: tripTxt,
        x: cursorX, y: midY + tripSize * 0.36,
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
        let batSizePlaced = batSize
        canvas.drawText(
            text: batTxt,
            x: cursorX, y: midY + batSizePlaced * 0.36,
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
                    x: cursorX, y: midY + voltSize * 0.36,
                    size: voltSize,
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

    // 右侧：胎压（走运行时标准胎压组件，与现役基准同款接口）
    if hasPriorityTirePressure(ctx) {
        let tpSize = mSp(m, 15.0)
        let tpW = tpSize * (m.isCompactScreen ? 13.6 : 14.5)
        let tpH = mPx(m, 26.0)
        let tpRect = DashRect(
            x: padX + cardW - mPx(m, 15.0) - tpW,
            y: dockY + dockH * 0.5 - tpH * 0.5,
            width: tpW,
            height: tpH
        )
        drawTirePressureWidget(
            canvas: canvas,
            rect: tpRect,
            ctx: ctx,
            pal: scMakeThemePalette(),
            showFrame: false
        )
    }
}

// 顶部避让条改为圣诞丝带（白红相间 + 微光泽），并挂呼吸发光彩球
private func scDrawRibbon(canvas: DashCanvas, ctx: DashThemeContext, t: Double) {
    let W = ctx.screen.width
    let m = ctx.metrics
    let bandH = dMax(mPx(m, 14.0), ctx.screen.topInset + mPx(m, 5.0))
    let splitX = W * 0.46
    let base = DashPath()
    base.moveTo(-2.0, -2.0)
    base.lineTo(W + 2.0, -2.0)
    base.lineTo(W + 2.0, bandH)
    let steps = 16
    for i in 0..<steps {
        let u = 1.0 - toDouble(i) / toDouble(steps)
        let x = (W + 4.0) * u - 2.0
        let wob = dSin(u * DASH_PI * 3.2 + t * 0.55) * mPx(m, 1.4)
        base.lineTo(x, bandH + wob)
    }
    base.close()
    canvas.fillPath(path: base, color: rgba(244.0, 249.0, 255.0, 0.94))

    canvas.save()
    canvas.clipPath(path: base)
    // 红白相间只铺在右半幅，左半幅留纯白
    let stripeW = mPx(m, 7.0)
    let step = stripeW * 2.1
    let slant = bandH * 0.62
    for i in 0..<24 {
        let x0 = splitX + toDouble(i) * step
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
        rect: DashRect(x: 0.0, y: 0.0, width: splitX, height: bandH * 0.30),
        color: rgba(255.0, 255.0, 255.0, 0.12)
    )
    canvas.fillRect(
        rect: DashRect(x: splitX, y: 0.0, width: W - splitX, height: bandH * 0.34),
        color: rgba(255.0, 255.0, 255.0, 0.16)
    )
    canvas.restore()

    canvas.strokePath(
        path: scSeg(0.0, bandH + mPx(m, 1.0), splitX, bandH + mPx(m, 1.0)),
        color: rgba(255.0, 255.0, 255.0, 0.42),
        lineWidth: mLine(m, 1.0), cap: .round, join: .round, dash: nil
    )
    canvas.strokePath(
        path: scSeg(splitX, bandH + mPx(m, 1.0), W, bandH + mPx(m, 1.0)),
        color: rgba(255.0, 222.0, 160.0, 0.58),
        lineWidth: mLine(m, 1.2), cap: .round, join: .round, dash: nil
    )
    canvas.strokePath(
        path: scSeg(splitX, 0.0, splitX, bandH),
        color: rgba(255.0, 228.0, 176.0, 0.34),
        lineWidth: mLine(m, 1.0), cap: .round, join: .round, dash: nil
    )

    let fracs: [Double] = [0.55, 0.66, 0.775, 0.885]
    for k in 0..<4 {
        let bx = W * fracs[k]
        let len = mPx(m, 5.0 + 3.0 * scBits(k, 313.0))
        let pulse = 0.5 + 0.5 * dSin(t * 1.5 + toDouble(k) * 1.7)
        let rr = mPx(m, 3.4 + 1.2 * scBits(k, 547.0)) * (0.93 + 0.09 * pulse)
        let ballY = bandH + len + rr
        canvas.strokePath(
            path: scSeg(bx, bandH - mPx(m, 2.0), bx, ballY - rr),
            color: rgba(255.0, 236.0, 198, 0.55),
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
        canvas.fillCircle(cx: bx, cy: ballY, radius: rr * 3.0, color: withAlpha(ballC, 0.10 * pulse))
        canvas.fillCircle(cx: bx, cy: ballY, radius: rr * 1.8, color: withAlpha(ballC, 0.16 * pulse))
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
                canvas.fillCircle(cx: px, cy: py, radius: mPx(m, 11.0), color: rgba(255.0, 232.0, 184.0, al * 0.10))
                canvas.fillCircle(cx: px, cy: py, radius: mPx(m, 6.0), color: rgba(255.0, 236.0, 196.0, al * 0.20))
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
        gSc.shotCamX = 0.0
    }
    let camEase = dClamp(dt * 2.4, 0.0, 1.0)
    gSc.shotFocal = gSc.shotFocal + (H * shotFocalK - gSc.shotFocal) * camEase
    gSc.shotCamY = gSc.shotCamY + (shotCamY - gSc.shotCamY) * camEase
    gSc.shotHorizon = gSc.shotHorizon + (H * shotHorizonK - gSc.shotHorizon) * camEase
    // 环绕运镜：以圣诞树为中心，机位在树前做极小圆弧摆动（左微移→回中→右微移），
    // 周期约 22 秒；氮气抬头看雪橇时几乎收敛，不影响既有氮气逻辑。
    let orbitT = t * 0.285
    let orbitK = 1.0 - 0.88 * nitro
    let camXTarget = 0.65 * dSin(orbitT) * orbitK
    gSc.shotCamX = gSc.shotCamX + (camXTarget - gSc.shotCamX) * dClamp(dt * 1.2, 0.0, 1.0)
    let camX = gSc.shotCamX
    // 运镜呼吸：极轻微横向漂移，氮气时收敛
    let driftX = dSin(t * 0.23) * mPx(m, 3.0) * (1.0 - 0.55 * nitro)
    gSc.shotCx = gSc.shotCx + (driftX - gSc.shotCx) * dClamp(dt * 1.5, 0.0, 1.0)
    // 氮气：摄像机明显抬头（地平线下压、机位上抬），抬头到位才看到天上雪橇
    let camY = gSc.shotCamY + 4.85 * nitro + 0.045 * dSin(t * 0.7) + 0.06 * dCos(orbitT) * orbitK
    let focal = gSc.shotFocal * (1.0 + 0.22 * nitro)
    let horizon = gSc.shotHorizon + H * 0.44 * nitro
    // 视线锁定树心：机位横移量在屏幕上大部分反向补偿，圣诞树随环绕轨迹轻微左右浮动，
    // 远山与近景雪地则因机位变化产生反向流动，形成绕树环绕的观感。
    let orbitCx = 0.62 * camX / SC_TREE_Z * focal
    let cam = ScCam(
        focal: focal,
        camY: camY,
        horizon: horizon,
        cx: W * 0.5 + gSc.shotCx + orbitCx,
        camX: camX
    )

    canvas.save()
    canvas.clipRect(rect: DashRect(x: 0.0, y: 0.0, width: W, height: H))

    // 1. 夜空 / 极光 / 银河 / 星
    scDrawSky(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    // 2. 多层雾化远山
    scDrawMountains(canvas: canvas, ctx: ctx, cam: cam, t: t)
    // 2.5 远处分层雪松林（补足远景纵深）
    scDrawDistantPines(canvas: canvas, ctx: ctx, cam: cam, t: t)
    // 3. 雪地（微光 / 反光 / 脚印 / 雪堆）
    scDrawGround(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    // 3.5 树底雪地镜面倒影
    scDrawTreeReflection(canvas: canvas, ctx: ctx, cam: cam, t: t)
    // 4. 木屋
    scDrawCabin(canvas: canvas, ctx: ctx, cam: cam, t: t)
    // 5. 环境：雪人（站地驯鹿已移除，驯鹿只保留空中雪橇牵引）
    scDrawSnowman(canvas: canvas, ctx: ctx, cam: cam, t: t)
    // 6. 圣诞树：真 3D 实体树体 → 雾光 → 挂饰 → 树顶星
    scDrawTreeBody(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    scDrawTreeHaze(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    scDrawGoldRibbon(canvas: canvas, ctx: ctx, cam: cam, t: t)
    scDrawOrnaments(canvas: canvas, ctx: ctx, cam: cam, t: t)
    scDrawTreeStar(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    // 6.5 树前礼物堆（比树更近，绘在树之后，避免被实体树体吞掉）
    scDrawGifts(canvas: canvas, ctx: ctx, cam: cam, t: t)
    scDrawSnowGifts(canvas: canvas, ctx: ctx, cam: cam, t: t)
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

