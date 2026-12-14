// ============================================================================
//  Snowy Christmas  ·  `snowy_christmas`  ·  NinebotDash 热加载主题（纯代码 3D）
//  零贴图资源：全部用透视投影 + 手工画家算法分层绘制。
//  场景：雪夜户外，银河、雪山、木屋、雪地、锥台分层圣诞树、灯带、落雪。
//        氮气时相机上摇，露出高空驼鹿雪橇与圣诞老人。
// ============================================================================

import Foundation

// MARK: - Deterministic helpers

private func scBits(_ i: Int, _ salt: Double) -> Double {
    let v = dSin(toDouble(i) * 12.9898 + salt * 78.233) * 43758.5453
    return dAbs(dRem(v, 1.0))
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
    var lampSpin: Double = 0.0
    var shownSpeed: Double = 0.0

    init() {}
}

private let gSc = ScBus()

// 场景常量
private let SC_TREE_X: Double = 2.4
private let SC_TREE_Z: Double = 22.0
private let SC_TREE_TOP: Double = 8.6

// MARK: - 夜空：渐变 + 银河 + 极星

private func scDrawSky(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics
    let skyBot = cam.horizon + H * 0.06

    canvas.fillLinearGradient(
        rect: DashRect(x: 0.0, y: 0.0, width: W, height: dMax(skyBot, H * 0.2)),
        x1: 0.0, y1: 0.0, x2: 0.0, y2: dMax(skyBot, H * 0.2),
        colors: [
            rgba(4.0, 7.0, 20.0),
            rgba(8.0, 16.0, 40.0),
            rgba(16.0, 30.0, 62.0),
            rgba(30.0, 54.0, 92.0)
        ],
        locations: [0.0, 0.42, 0.76, 1.0]
    )

    // 银河：沿对角线铺一层柔和光带
    let gx0 = W * 0.06
    let gy0 = H * 0.02
    let gx1 = W * 0.98
    let gy1 = H * 0.52
    for i in 0..<7 {
        let u = toDouble(i) / 6.0
        let px = gx0 + (gx1 - gx0) * u
        let py = gy0 + (gy1 - gy0) * u
        let rr = mPx(m, 96.0 + 46.0 * dSin(toDouble(i) * 1.7))
        canvas.drawRadialGlow(
            cx: px,
            cy: py,
            radius: rr,
            innerColor: rgba(150.0, 168.0, 236.0, 0.085 + 0.03 * nitro),
            outerColor: rgba(120.0, 140.0, 210.0, 0.0)
        )
    }

    // 星：大小与闪烁分层
    let starCount = 108
    for i in 0..<starCount {
        let sx = scBits(i, 3.0) * W
        let sy = scBits(i, 17.0) * H * 0.62
        let spin = 0.55 + 0.45 * dSin(t * (0.6 + scBits(i, 29.0) * 1.5) + toDouble(i))
        let big = scBits(i, 41.0)
        let rr = mPx(m, 0.7 + big * 1.5)
        let a = (0.22 + 0.62 * big) * spin
        canvas.fillCircle(cx: sx, cy: sy, radius: rr, color: rgba(255.0, 255.0, 255.0, a))
        if big > 0.86 {
            canvas.drawRadialGlow(
                cx: sx, cy: sy, radius: mPx(m, 7.0),
                innerColor: rgba(214.0, 230.0, 255.0, 0.30 * spin),
                outerColor: rgba(160.0, 190.0, 255.0, 0.0)
            )
        }
    }
}

// MARK: - 远山剪影

private func scDrawMountains(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics
    let base = cam.horizon + H * 0.012

    // 后层山脉
    let back = DashPath()
    back.moveTo(0.0, base)
    back.lineTo(W * 0.08, base - H * 0.085)
    back.lineTo(W * 0.18, base - H * 0.030)
    back.lineTo(W * 0.31, base - H * 0.120)
    back.lineTo(W * 0.44, base - H * 0.040)
    back.lineTo(W * 0.58, base - H * 0.100)
    back.lineTo(W * 0.72, base - H * 0.028)
    back.lineTo(W * 0.86, base - H * 0.092)
    back.lineTo(W, base - H * 0.030)
    back.lineTo(W, base)
    back.close()
    canvas.fillPath(path: back, color: rgba(11.0, 22.0, 44.0, 0.96))

    // 雪线
    canvas.strokePath(
        path: back,
        color: rgba(150.0, 186.0, 232.0, 0.34),
        lineWidth: mLine(m, 1.6),
        cap: .round, join: .round, dash: nil
    )

    // 前层山丘
    let front = DashPath()
    front.moveTo(0.0, base + H * 0.02)
    front.lineTo(W * 0.14, base - H * 0.040)
    front.lineTo(W * 0.30, base + H * 0.012)
    front.lineTo(W * 0.52, base - H * 0.048)
    front.lineTo(W * 0.74, base + H * 0.006)
    front.lineTo(W * 0.90, base - H * 0.034)
    front.lineTo(W, base + H * 0.008)
    front.lineTo(W, base + H * 0.05)
    front.lineTo(0.0, base + H * 0.05)
    front.close()
    canvas.fillPath(path: front, color: rgba(9.0, 18.0, 36.0, 0.98))
    canvas.strokePath(
        path: front,
        color: rgba(140.0, 176.0, 224.0, 0.22),
        lineWidth: mLine(m, 1.2),
        cap: .round, join: .round, dash: nil
    )
}

// MARK: - 雪地

private func scDrawGround(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double) {
    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics
    let top = cam.horizon + H * 0.004

    canvas.fillLinearGradient(
        rect: DashRect(x: 0.0, y: top, width: W, height: dMax(1.0, H - top)),
        x1: 0.0, y1: top, x2: 0.0, y2: H,
        colors: [
            rgba(46.0, 78.0, 120.0),
            rgba(32.0, 58.0, 94.0),
            rgba(18.0, 34.0, 60.0),
            rgba(10.0, 20.0, 38.0)
        ],
        locations: [0.0, 0.34, 0.72, 1.0]
    )

    // 雪垄：逐渐远去的横线
    for r in 0..<15 {
        let u = toDouble(r) / 15.0
        let Z = 4.5 + 92.0 * u * u
        let a = scProj(cam, -40.0, 0.0, Z)
        let b = scProj(cam, 40.0, 0.0, Z)
        let alpha = 0.26 * (1.0 - u * 0.86)
        if alpha < 0.02 {
            continue
        }
        let p = DashPath()
        p.moveTo(a.x, a.y)
        p.lineTo(b.x, b.y)
        canvas.strokePath(
            path: p,
            color: rgba(228.0, 240.0, 255.0, alpha),
            lineWidth: mLine(m, 1.0 + 1.6 * (1.0 - u)),
            cap: .round, join: .round, dash: nil
        )
    }

    // 极淡的透视纵深线
    for i in 0..<7 {
        let wx = -27.0 + 9.0 * toDouble(i)
        let a = scProj(cam, wx, 0.0, 6.0)
        let b = scProj(cam, wx * 1.6, 0.0, 70.0)
        let p = DashPath()
        p.moveTo(a.x, a.y)
        p.lineTo(b.x, b.y)
        canvas.strokePath(
            path: p,
            color: rgba(200.0, 224.0, 255.0, 0.075),
            lineWidth: mLine(m, 1.0),
            cap: .round, join: .round, dash: nil
        )
    }

    // 树影（压扁椭圆）
    let shadowC = scProj(cam, SC_TREE_X + 0.8, 0.0, SC_TREE_Z)
    let shRx = cam.focal / SC_TREE_Z * 3.6
    let shRy = shRx * 0.24
    let sh = DashPath()
    for k in 0..<14 {
        let ang = toDouble(k) * (DASH_PI * 2.0 / 14.0)
        let px = shadowC.x + dCos(ang) * shRx
        let py = shadowC.y + dSin(ang) * shRy
        if k == 0 {
            sh.moveTo(px, py)
        } else {
            sh.lineTo(px, py)
        }
    }
    sh.close()
    canvas.fillPath(path: sh, color: rgba(6.0, 14.0, 30.0, 0.34))

    // 树底雪堆
    let moundC = scProj(cam, SC_TREE_X, 0.0, SC_TREE_Z - 0.4)
    let mdRx = cam.focal / SC_TREE_Z * 4.4
    let mdRy = mdRx * 0.22
    let md = DashPath()
    for k in 0..<16 {
        let ang = toDouble(k) * (DASH_PI * 2.0 / 16.0)
        let px = moundC.x + dCos(ang) * mdRx
        let py = moundC.y + dSin(ang) * mdRy - dSin(ang * 2.0) * mdRy * 0.18
        if k == 0 {
            md.moveTo(px, py)
        } else {
            md.lineTo(px, py)
        }
    }
    md.close()
    canvas.fillPath(path: md, color: rgba(214.0, 232.0, 255.0, 0.92))
    canvas.fillPath(path: md, color: rgba(120.0, 160.0, 210.0, 0.18))
}

// MARK: - 远处木屋

private func scDrawCabin(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double) {
    let m = ctx.metrics
    let anchor = scProj(cam, 16.0, 0.0, 44.0)
    let s = cam.focal / 44.0
    let bw = 5.4 * s
    let bh = 3.4 * s
    let bx = anchor.x - bw * 0.5
    let by = anchor.y - bh

    // 墙体
    canvas.fillRect(rect: DashRect(x: bx, y: by, width: bw, height: bh), color: rgba(30.0, 22.0, 18.0, 1.0))
    // 雪顶屋檐
    let roof = DashPath()
    roof.moveTo(bx - bw * 0.12, by)
    roof.lineTo(bx + bw * 0.5, by - bh * 0.52)
    roof.lineTo(bx + bw * 1.12, by)
    roof.close()
    canvas.fillPath(path: roof, color: rgba(226.0, 238.0, 255.0, 0.95))

    // 窗：暖光
    let winW = bw * 0.22
    let winH = bh * 0.34
    let flicker = 0.82 + 0.18 * dSin(t * 2.3)
    let wx1 = bx + bw * 0.18
    let wx2 = bx + bw * 0.60
    let wy = by + bh * 0.34
    canvas.fillRect(rect: DashRect(x: wx1, y: wy, width: winW, height: winH), color: rgba(255.0, 198.0, 96.0, flicker))
    canvas.fillRect(rect: DashRect(x: wx2, y: wy, width: winW, height: winH), color: rgba(255.0, 186.0, 82.0, flicker * 0.92))
    canvas.drawRadialGlow(
        cx: bx + bw * 0.5,
        cy: wy + winH * 0.5,
        radius: bw * 1.5,
        innerColor: rgba(255.0, 176.0, 82.0, 0.26 * flicker),
        outerColor: rgba(255.0, 150.0, 60.0, 0.0)
    )
    // 烟囱积雪
    let chW = bw * 0.16
    canvas.fillRect(
        rect: DashRect(x: bx + bw * 0.70, y: by - bh * 0.52, width: chW, height: bh * 0.30),
        color: rgba(48.0, 36.0, 30.0, 1.0)
    )
    canvas.fillRect(
        rect: DashRect(x: bx + bw * 0.70, y: by - bh * 0.56, width: chW, height: bh * 0.08),
        color: rgba(230.0, 242.0, 255.0, 0.92)
    )
    canvas.fillCircle(
        cx: bx + bw * 0.78, cy: by - bh * 0.54,
        radius: mPx(m, 0.9), color: rgba(255.0, 255.0, 255.0, 0.28)
    )
}

// MARK: - 圣诞树（三层锥台）

private func scDrawTree(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    let m = ctx.metrics
    let lightAng = -2.30

    // 树干
    let trunkR = 0.44
    for i in 0..<8 {
        let a0 = toDouble(i) * (DASH_PI * 2.0 / 8.0)
        let a1 = toDouble(i + 1) * (DASH_PI * 2.0 / 8.0)
        let p0 = scProj(cam, SC_TREE_X + dCos(a0) * trunkR, 2.1, SC_TREE_Z + dSin(a0) * trunkR)
        let p1 = scProj(cam, SC_TREE_X + dCos(a1) * trunkR, 2.1, SC_TREE_Z + dSin(a1) * trunkR)
        let p2 = scProj(cam, SC_TREE_X + dCos(a1) * trunkR * 0.9, 0.0, SC_TREE_Z + dSin(a1) * trunkR * 0.9)
        let p3 = scProj(cam, SC_TREE_X + dCos(a0) * trunkR * 0.9, 0.0, SC_TREE_Z + dSin(a0) * trunkR * 0.9)
        let path = DashPath()
        path.moveTo(p0.x, p0.y)
        path.lineTo(p1.x, p1.y)
        path.lineTo(p2.x, p2.y)
        path.lineTo(p3.x, p3.y)
        path.close()
        let shade = 0.42 + 0.58 * (0.5 + 0.5 * dCos(a0 + 0.6 - lightAng))
        canvas.fillPath(path: path, color: mixColor(rgba(24.0, 14.0, 10.0), rgba(78.0, 50.0, 32.0), shade))
    }

    // 三层锥冠：先画远侧，再画近侧（画家算法）
    for pass in 0..<2 {
        let nearPass = pass == 1
        for L in 0..<3 {
            var baseY = 1.85
            var baseR = 3.75
            var topY = 5.05
            var topR = 0.95
            if L == 1 {
                baseY = 3.90
                baseR = 3.00
                topY = 6.55
                topR = 0.86
            } else if L == 2 {
                baseY = 5.75
                baseR = 2.20
                topY = SC_TREE_TOP
                topR = 0.52
            }
            let rot = 0.18 * toDouble(L)
            for i in 0..<14 {
                let a0 = toDouble(i) * (DASH_PI * 2.0 / 14.0) + rot
                let a1 = toDouble(i + 1) * (DASH_PI * 2.0 / 14.0) + rot
                let mid = (a0 + a1) * 0.5
                let isNear = dSin(mid) < 0.0
                if isNear != nearPass {
                    continue
                }
                let p0 = scProj(cam, SC_TREE_X + dCos(a0) * baseR, baseY, SC_TREE_Z + dSin(a0) * baseR)
                let p1 = scProj(cam, SC_TREE_X + dCos(a1) * baseR, baseY, SC_TREE_Z + dSin(a1) * baseR)
                let p2 = scProj(cam, SC_TREE_X + dCos(a1) * topR, topY, SC_TREE_Z + dSin(a1) * topR)
                let p3 = scProj(cam, SC_TREE_X + dCos(a0) * topR, topY, SC_TREE_Z + dSin(a0) * topR)
                let path = DashPath()
                path.moveTo(p0.x, p0.y)
                path.lineTo(p1.x, p1.y)
                path.lineTo(p2.x, p2.y)
                path.lineTo(p3.x, p3.y)
                path.close()

                let shade = 0.5 + 0.5 * dCos(mid - lightAng)
                var col = mixColor(rgba(6.0, 34.0, 24.0), rgba(40.0, 124.0, 74.0), dClamp(shade, 0.0, 1.0))
                if nitro > 0.02 {
                    col = mixColor(col, rgba(28.0, 66.0, 108.0), nitro * 0.28)
                }
                canvas.fillPath(path: path, color: col)

                // 积雪压边
                if shade > 0.42 {
                    let edge = DashPath()
                    edge.moveTo(p0.x, p0.y)
                    edge.lineTo(p1.x, p1.y)
                    canvas.strokePath(
                        path: edge,
                        color: rgba(232.0, 244.0, 255, 0.30 + 0.38 * (shade - 0.42)),
                        lineWidth: mLine(m, 1.5 + 1.8 * shade),
                        cap: .round, join: .round, dash: nil
                    )
                }
            }
        }
    }

    // 灯带：螺旋上行，背面剔除
    for k in 0..<30 {
        let u = toDouble(k) / 29.0
        let Y = 2.15 + u * (SC_TREE_TOP - 2.45)
        let ang = u * (DASH_PI * 2.0 * 3.15) + t * 0.16
        let R = 3.55 - 2.95 * u
        if dSin(ang) > -0.06 {
            continue
        }
        let p = scProj(cam, SC_TREE_X + dCos(ang) * R, Y, SC_TREE_Z + dSin(ang) * R)
        let blink = 0.55 + 0.45 * dSin(t * 2.4 + toDouble(k) * 0.85)
        var bulb = rgba(255.0, 214.0, 128.0, 1.0)
        if k % 3 == 0 {
            bulb = rgba(255.0, 106.0, 96.0, 1.0)
        } else if k % 3 == 1 {
            bulb = rgba(255.0, 226.0, 150.0, 1.0)
        } else {
            bulb = rgba(150.0, 236.0, 190.0, 1.0)
        }
        let rr = dClamp(cam.focal / SC_TREE_Z * 0.14, 1.2, 3.4)
        canvas.fillCircle(cx: p.x, cy: p.y, radius: rr * 2.6, color: withAlpha(bulb, 0.20 * blink))
        canvas.fillCircle(cx: p.x, cy: p.y, radius: rr, color: withAlpha(bulb, 0.92 * blink))
    }

    // 树顶星
    let starC = scProj(cam, SC_TREE_X, SC_TREE_TOP + 0.42, SC_TREE_Z)
    let pulse = 0.78 + 0.22 * dSin(t * 1.9)
    canvas.drawRadialGlow(
        cx: starC.x,
        cy: starC.y,
        radius: cam.focal / SC_TREE_Z * 1.9,
        innerColor: rgba(255.0, 238.0, 178.0, 0.42 * pulse),
        outerColor: rgba(255.0, 200.0, 120.0, 0.0)
    )
    let starR = dClamp(cam.focal / SC_TREE_Z * 0.62, 3.0, 22.0)
    let starPath = DashPath()
    for k in 0..<8 {
        let ang = toDouble(k) * (DASH_PI * 0.25) - DASH_PI * 0.5
        let rad = (k % 2 == 0) ? starR : starR * 0.34
        let px = starC.x + dCos(ang) * rad
        let py = starC.y + dSin(ang) * rad
        if k == 0 {
            starPath.moveTo(px, py)
        } else {
            starPath.lineTo(px, py)
        }
    }
    starPath.close()
    canvas.fillPath(path: starPath, color: rgba(255.0, 236.0, 170.0, 0.96))
    canvas.fillCircle(cx: starC.x, cy: starC.y, radius: starR * 0.22, color: rgba(255.0, 255.0, 255.0, 0.95))
}

// MARK: - 落雪

private func scDrawSnowfall(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    let H = ctx.screen.height
    let drift = 1.0 + 2.6 * nitro
    for i in 0..<46 {
        let h1 = hashUnit(i, 11)
        let h2 = hashUnit(i, 29)
        let h3 = hashUnit(i, 47)
        let Z = 6.0 + h1 * 44.0
        let baseX = -22.0 + h2 * 44.0
        let fall = 0.85 + h3 * 1.35
        var Y = dRem(11.0 - t * fall * drift + h3 * 11.0, 11.0)
        if Y < 0.0 {
            Y = Y + 11.0
        }
        let X = baseX + dSin(t * 0.8 + h2 * 6.283) * (1.1 + drift * 0.6)
        let p = scProj(cam, X, Y, Z)
        if p.y < -12.0 || p.y > H + 12.0 {
            continue
        }
        let rr = dClamp(cam.focal / Z * (0.048 + 0.02 * h3), 0.6, 3.6)
        let a = 0.82 - 0.45 * (Z / 50.0)
        canvas.fillCircle(cx: p.x, cy: p.y, radius: rr, color: rgba(255.0, 255.0, 255.0, a))
    }
}

// MARK: - 高空驼鹿雪橇（氮气）

private func scDrawSleigh(canvas: DashCanvas, ctx: DashThemeContext, cam: ScCam, t: Double, nitro: Double) {
    if nitro < 0.02 {
        return
    }
    let m = ctx.metrics
    let a = dClamp((nitro - 0.02) / 0.98, 0.0, 1.0)
    let swayX = 6.0 + dSin(t * 0.42) * 4.2
    let swayY = 14.6 + dSin(t * 0.63 + 1.2) * 0.55
    let Z = 26.0
    let anchor = scProj(cam, swayX, swayY, Z)
    let s = cam.focal / Z * 1.9
    let cx = anchor.x
    let cy = anchor.y

    // 星尘拖尾
    for i in 0..<16 {
        let u = toDouble(i) / 16.0
        let tx = cx - s * (1.2 + u * 5.6)
        let ty = cy - s * 0.10 + dSin(t * 2.0 + u * 5.0) * s * 0.30
        let alpha = (1.0 - u) * 0.42 * a
        canvas.fillCircle(
            cx: tx, cy: ty,
            radius: mPx(m, 1.4 + 2.2 * (1.0 - u)),
            color: rgba(214.0, 234.0, 255.0, alpha)
        )
    }

    // 缰绳
    let rein = DashPath()
    rein.moveTo(cx + s * 0.30, cy + s * 0.22)
    rein.quadTo(cx + s * 1.10, cy + s * 0.52, cx + s * 1.95, cy + s * 0.30)
    canvas.strokePath(
        path: rein,
        color: rgba(232.0, 210.0, 168.0, 0.72 * a),
        lineWidth: mLine(m, 1.6),
        cap: .round, join: .round, dash: nil
    )

    // 雪橇船身
    let hull = DashPath()
    hull.moveTo(cx - s * 1.05, cy + s * 0.10)
    hull.quadTo(cx - s * 0.40, cy + s * 0.62, cx + s * 0.52, cy + s * 0.44)
    hull.quadTo(cx + s * 0.98, cy + s * 0.34, cx + s * 1.10, cy + s * 0.02)
    hull.quadTo(cx + s * 0.95, cy + s * 0.26, cx + s * 0.46, cy + s * 0.26)
    hull.quadTo(cx - s * 0.36, cy + s * 0.44, cx - s * 1.05, cy + s * 0.10)
    hull.close()
    canvas.fillPath(path: hull, color: rgba(196.0, 46.0, 44.0, 0.96 * a))
    // 雪橇金饰条
    let trim = DashPath()
    trim.moveTo(cx - s * 0.95, cy + s * 0.14)
    trim.quadTo(cx - s * 0.36, cy + s * 0.52, cx + s * 0.58, cy + s * 0.36)
    canvas.strokePath(
        path: trim, color: rgba(255.0, 212.0, 128.0, 0.88 * a),
        lineWidth: mLine(m, 1.8), cap: .round, join: .round, dash: nil
    )
    // 滑板
    let blade = DashPath()
    blade.moveTo(cx - s * 1.15, cy + s * 0.30)
    blade.quadTo(cx - s * 0.50, cy + s * 0.76, cx + s * 0.72, cy + s * 0.56)
    canvas.strokePath(
        path: blade, color: rgba(206.0, 224.0, 255.0, 0.90 * a),
        lineWidth: mLine(m, 2.0), cap: .round, join: .round, dash: nil
    )

    // 圣诞老人（坐姿）
    let manX = cx - s * 0.22
    let manY = cy - s * 0.10
    canvas.fillCircle(cx: manX, cy: manY, radius: s * 0.34, color: rgba(198.0, 42.0, 46.0, 0.97 * a))
    canvas.fillCircle(cx: manX, cy: manY - s * 0.30, radius: s * 0.17, color: rgba(248.0, 214.0, 186.0, 0.97 * a))
    // 胡子
    canvas.fillCircle(cx: manX + s * 0.02, cy: manY - s * 0.18, radius: s * 0.15, color: rgba(248.0, 250.0, 255.0, 0.95 * a))
    // 帽子
    let hat = DashPath()
    hat.moveTo(manX - s * 0.18, manY - s * 0.40)
    hat.lineTo(manX + s * 0.16, manY - s * 0.44)
    hat.lineTo(manX + s * 0.04, manY - s * 0.70)
    hat.close()
    canvas.fillPath(path: hat, color: rgba(196.0, 36.0, 42.0, 0.97 * a))
    canvas.fillCircle(cx: manX + s * 0.06, cy: manY - s * 0.72, radius: s * 0.075, color: rgba(250.0, 250.0, 255.0, 0.95 * a))
    // 靴与手
    canvas.fillCircle(cx: manX - s * 0.10, cy: manY + s * 0.34, radius: s * 0.10, color: rgba(52.0, 34.0, 30.0, 0.95 * a))

    // 驼鹿
    let dx = cx + s * 2.05
    let dy = cy + s * 0.16
    // 躯干
    let body = DashPath()
    body.moveTo(dx - s * 0.62, dy - s * 0.05)
    body.quadTo(dx - s * 0.20, dy - s * 0.42, dx + s * 0.42, dy - s * 0.26)
    body.quadTo(dx + s * 0.72, dy - s * 0.16, dx + s * 0.66, dy + s * 0.06)
    body.quadTo(dx + s * 0.10, dy + s * 0.28, dx - s * 0.55, dy + s * 0.16)
    body.close()
    canvas.fillPath(path: body, color: rgba(126.0, 88.0, 62.0, 0.97 * a))
    // 腿
    for k in 0..<4 {
        var lx = dx - s * 0.46 + toDouble(k) * s * 0.34
        let swing = dSin(t * 3.0 + toDouble(k) * 1.5) * s * 0.10
        if k > 1 {
            lx = lx + s * 0.10
        }
        let leg = DashPath()
        leg.moveTo(lx, dy + s * 0.14)
        leg.lineTo(lx + swing, dy + s * 0.58)
        canvas.strokePath(
            path: leg, color: rgba(96.0, 66.0, 46.0, 0.95 * a),
            lineWidth: mLine(m, 2.0), cap: .round, join: .round, dash: nil
        )
    }
    // 颈与头
    let neck = DashPath()
    neck.moveTo(dx + s * 0.48, dy - s * 0.20)
    neck.lineTo(dx + s * 0.86, dy - s * 0.56)
    canvas.strokePath(
        path: neck, color: rgba(126.0, 88.0, 62.0, 0.97 * a),
        lineWidth: mLine(m, 6.0), cap: .round, join: .round, dash: nil
    )
    canvas.fillCircle(cx: dx + s * 0.92, cy: dy - s * 0.60, radius: s * 0.16, color: rgba(136.0, 96.0, 68.0, 0.97 * a))
    // 鹿角
    for side in 0..<2 {
        let dirX = side == 0 ? -1.0 : 1.0
        let ant = DashPath()
        ant.moveTo(dx + s * 0.92 + dirX * s * 0.05, dy - s * 0.70)
        ant.lineTo(dx + s * 0.92 + dirX * s * 0.20, dy - s * 0.92)
        ant.lineTo(dx + s * 0.92 + dirX * s * 0.40, dy - s * 1.00)
        canvas.strokePath(
            path: ant, color: rgba(232.0, 214.0, 176.0, 0.92 * a),
            lineWidth: mLine(m, 1.8), cap: .round, join: .round, dash: nil
        )
        let ant2 = DashPath()
        ant2.moveTo(dx + s * 0.92 + dirX * s * 0.22, dy - s * 0.94)
        ant2.lineTo(dx + s * 0.92 + dirX * s * 0.08, dy - s * 1.12)
        canvas.strokePath(
            path: ant2, color: rgba(232.0, 214.0, 176.0, 0.82 * a),
            lineWidth: mLine(m, 1.4), cap: .round, join: .round, dash: nil
        )
    }
    // 红鼻
    canvas.fillCircle(cx: dx + s * 1.04, cy: dy - s * 0.55, radius: s * 0.055, color: rgba(255.0, 96.0, 96.0, 0.96 * a))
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

    let safeTop = dMax(mPx(m, 12.0), ctx.screen.topInset + mPx(m, 8.0))
    let safeBot = H - mPx(m, 14.0)
    let ringR = dMin(dMin(W, H) * 0.20, (safeBot - safeTop) * 0.34)
    let cx = W * 0.27
    let cy = safeBot - ringR * 0.86

    let gold = rgba(255.0, 219.0, 150.0)
    let snowBlue = rgba(198.0, 226.0, 255.0)

    // 冷光底晕
    canvas.drawRadialGlow(
        cx: cx,
        cy: cy,
        radius: ringR * 1.5,
        innerColor: rgba(120.0, 168.0, 236.0, 0.20 * alpha),
        outerColor: rgba(90.0, 130.0, 200.0, 0.0)
    )

    // 环形轨道
    let startDeg = 140.0
    let sweepDeg = 260.0
    let trackW = mLine(m, 7.0)
    canvas.drawArc(
        cx: cx, cy: cy, radius: ringR,
        startDeg: startDeg, endDeg: startDeg + sweepDeg,
        color: rgba(210.0, 230.0, 255.0, 0.22 * alpha),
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
    }

    // 速度数字
    let speedText = dashboardSpeedText(ctx.s)
    canvas.drawText(
        text: speedText,
        x: cx, y: cy - mPx(m, 2.0),
        size: mSp(m, 78.0),
        weight: .heavy,
        color: rgba(250.0, 253.0, 255.0, alpha),
        align: .center,
        monoDigits: true,
        glowColor: rgba(140.0, 186.0, 255.0, 0.45 * alpha),
        skew: 0.0, kern: 0.0
    )
    canvas.drawText(
        text: "km/h",
        x: cx, y: cy + ringR * 0.74,
        size: mSp(m, 13.5),
        weight: .heavy,
        color: rgba(198.0, 222.0, 252.0, 0.82 * alpha),
        align: .center,
        monoDigits: false,
        glowColor: nil,
        skew: 0.0, kern: 0.0
    )

    // 档位徽章
    let gearTxt = ctx.effectiveGear.label
    if strLen(gearTxt) > 0 {
        let badgeW = mPx(m, 34.0)
        let badgeH = mPx(m, 25.0)
        let badgeY = cy - ringR - mPx(m, 30.0)
        let badge = DashPath()
        badge.addRoundedRect(
            DashRect(x: cx - badgeW * 0.5, y: badgeY, width: badgeW, height: badgeH),
            badgeH * 0.42
        )
        canvas.fillPath(path: badge, color: rgba(18.0, 34.0, 62.0, 0.72 * alpha))
        canvas.strokePath(
            path: badge, color: rgba(198.0, 226.0, 255, 0.55 * alpha),
            lineWidth: mLine(m, 1.4), cap: .round, join: .round, dash: nil
        )
        canvas.drawText(
            text: gearTxt,
            x: cx, y: badgeY + badgeH * 0.72,
            size: mSp(m, 17.0),
            weight: .heavy,
            color: withAlpha(gold, 0.96 * alpha),
            align: .center,
            monoDigits: false,
            glowColor: nil,
            skew: 0.0, kern: 0.0
        )
    }

    // 电压（仅在有数据时）
    if ctx.battery.hasData {
        if let vTxt = ctx.battery.voltageText {
            if strLen(vTxt) > 0 {
                canvas.drawText(
                    text: vTxt,
                    x: cx, y: cy + ringR + mPx(m, 22.0),
                    size: mSp(m, 12.0),
                    weight: .bold,
                    color: rgba(170.0, 200.0, 236.0, 0.72 * alpha),
                    align: .center,
                    monoDigits: false,
                    glowColor: nil,
                    skew: 0.0, kern: 0.0
                )
            }
        }
    }

    // 氮气时加一圈霜光
    if nitro > 0.03 {
        canvas.drawArc(
            cx: cx, cy: cy, radius: ringR * 1.22,
            startDeg: 0.0, endDeg: 360.0,
            color: rgba(190.0, 226.0, 255, 0.30 * nitro * alpha * (0.6 + 0.4 * dSin(t * 6.0))),
            lineWidth: mLine(m, 1.6), cap: .round
        )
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

    let speed = dMax(0.0, ctx.s.speedKmh)
    let nitroOn = ctx.s.nitro.isEnabled && ctx.s.nitro.isActive
    let nitroTarget = nitroOn ? 1.0 : 0.0
    gSc.nitroMix = gSc.nitroMix + (nitroTarget - gSc.nitroMix) * dClamp(dt * 3.0, 0.0, 1.0)
    let nitro = dClamp(gSc.nitroMix, 0.0, 1.0)

    // 相机：氮气时抬头看天 => 地平线下移，景物自然下沉
    let camY = 1.78 + 2.55 * nitro + 0.05 * dSin(t * 0.7)
    let focal = H * (1.55 - 0.10 * nitro)
    let horizon = H * 0.62 + H * 0.30 * nitro
    let cam = ScCam(
        focal: focal,
        camY: camY,
        horizon: horizon,
        cx: W * 0.5 + dSin(t * 0.19) * mPx(m, 4.0)
    )

    canvas.save()
    canvas.clipRect(rect: DashRect(x: 0.0, y: 0.0, width: W, height: H))

    // 1. 夜空 / 银河 / 星
    scDrawSky(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    // 2. 远山
    scDrawMountains(canvas: canvas, ctx: ctx, cam: cam, t: t)
    // 3. 雪地
    scDrawGround(canvas: canvas, ctx: ctx, cam: cam, t: t)
    // 4. 木屋
    scDrawCabin(canvas: canvas, ctx: ctx, cam: cam, t: t)
    // 5. 圣诞树
    scDrawTree(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    // 6. 落雪
    scDrawSnowfall(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)
    // 7. 高空雪橇（氮气）
    scDrawSleigh(canvas: canvas, ctx: ctx, cam: cam, t: t, nitro: nitro)

    canvas.restore()

    // 8. 读数层（避让 keepout）
    canvas.save()
    canvas.clipOutKeepouts()
    scDrawHud(canvas: canvas, ctx: ctx, speed: speed, nitro: nitro, t: t)
    canvas.restore()
}

// MARK: - 氮气接管层（可选，预留）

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

    // 风雪冲刺线
    let strength = dClamp(strobeMix * 0.6 + activeMix, 0.0, 1.0)
    for i in 0..<26 {
        let seat = hashUnit(i, 71)
        let ang = toDouble(i) / toDouble(count) * DASH_PI * 2.0 + 0.2
        let p = dRem(t * (1.7 + seat * 1.4) + seat, 1.0)
        let r0 = dMax(W, H) * (0.16 + 0.62 * p)
        let r1 = r0 + dMax(W, H) * (0.10 + 0.24 * p)
        let x0 = cx + dCos(ang) * r0
        let y0 = cy + dSin(ang) * r0 * 0.78
        let x1 = cx + dCos(ang) * r1
        let y1 = cy + dSin(ang) * r1 * 0.78
        let fade = dSin(p * DASH_PI) * strength
        if fade < 0.04 {
            continue
        }
        let line = DashPath()
        line.moveTo(x0, y0)
        line.lineTo(x1, y1)
        canvas.strokePath(
            path: line,
            color: rgba(232.0, 244.0, 255, 0.86 * fade),
            lineWidth: mLine(m, 1.2 + 2.6 * p),
            cap: .round, join: .round, dash: nil
        )
    }

    canvas.restore()
}
