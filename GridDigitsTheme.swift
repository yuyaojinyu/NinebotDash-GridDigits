// ============================================================================
//  网格数字 · NinebotDash 纯代码主题 v0.1.0
//
//  主题诉求：
//    · 一片带网格的地板，空白墙壁与天花板，构成一个封闭房间；
//    · 房间正中是三枚真正的 3D 数字，数字即时速（15 码显示 015，三位补零）；
//    · 摄像机以数字为中心，左转 45° -> 回中 -> 右转 45° -> 循环。
//
//  「真 3D」实现说明（刻意规避伪 3D）：
//    · 场景是实体房间盒（地板 y=0 / 天花板 y=3.20 / 四面墙 x,z=±6.00），
//      所有顶点都是世界坐标，每帧经带 yaw 旋转的透视投影 gdProj 投到屏幕；
//      机位真的在半径 3.60 m 的圆上绕数字移动，视线始终指向数字中心。
//    · 数字不是贴图、不是 2D 缩放：每位数字由 7 段长方体拼接，挤出厚度 0.22 m。
//      每段盒子 6 个面片逐面判断法线方向（朝观察者才画，即背面剔除），
//      并按世界平行光做漫反射明暗 —— 镜头转到 ±45° 时能看到数字真实的侧面、
//      体积与透视收缩，而不是把平面图形斜切。
//    · 地板网格线是世界宽度 0.023 m 的长条面片（近粗远细，随透视收窄），
//      地面与墙面都是世界空间的真实四边形面，随透视变形。
//    · 全部按画家算法分层：房间面 -> 地面 -> 网格 -> 数字。
//    · 零贴图资源，全部为代码几何。
// ============================================================================

import Foundation

// MARK: - 帧状态

private class GdBus {
    var lastNow: Double = -1.0
    var t: Double = 0.0
}

private let gGd = GdBus()

// MARK: - 房间尺度常量

// 房间：x,z ∈ [-6, 6]，高 3.20 m；相机半径 3.60 m，眼高 1.52 m
private let GD_HALF: Double = 6.0
private let GD_TOP: Double = 3.20
private let GD_TILE: Double = 2.0
// 地板网格间距：0.75 m → -6 至 6 共 17 条纵横线，与墙脚对齐
private let GD_GRID: Double = 0.75

// MARK: - 摄像机与投影

// 相机：机位在水平圆上绕世界原点（数字中心）旋转，pitch 为 0，故地平线恒定水平。
//   camX / camZ 为世界机位，sn / cs 为 yaw 的正弦余弦；
//   前向量 f = (-sn, 0, -cs)，屏幕右向量 r = (cs, 0, -sn)，上向量 u = (0, 1, 0)。
private struct GdCam {
    var focal: Double
    var horizon: Double
    var cx: Double
    var camX: Double
    var camY: Double
    var camZ: Double
    var sn: Double
    var cs: Double
}

// 世界点 -> 相机前向深度（>0 在相机前方）
private func gdDepth(_ cam: GdCam, _ X: Double, _ Y: Double, _ Z: Double) -> Double {
    let dx = X - cam.camX
    let dz = Z - cam.camZ
    return dx * (-cam.sn) + dz * (-cam.cs)
}

// 世界点 -> 屏幕坐标（透视除法）
private func gdProj(_ cam: GdCam, _ X: Double, _ Y: Double, _ Z: Double) -> DashPoint {
    let dx = X - cam.camX
    let dy = Y - cam.camY
    let dz = Z - cam.camZ
    let zc = dMax(dx * (-cam.sn) + dz * (-cam.cs), 0.30)
    let xc = dx * cam.cs + dz * (-cam.sn)
    return DashPoint(
        x: cam.cx + xc / zc * cam.focal,
        y: cam.horizon - dy / zc * cam.focal
    )
}

// MARK: - 面片绘制

// 平面四边形面片：四点均在近平面之前才绘制
private func gdQuad(
    canvas: DashCanvas,
    cam: GdCam,
    _ x0: Double, _ y0: Double, _ z0: Double,
    _ x1: Double, _ y1: Double, _ z1: Double,
    _ x2: Double, _ y2: Double, _ z2: Double,
    _ x3: Double, _ y3: Double, _ z3: Double,
    color: DashColor
) {
    let near = 0.42
    if gdDepth(cam, x0, y0, z0) < near { return }
    if gdDepth(cam, x1, y1, z1) < near { return }
    if gdDepth(cam, x2, y2, z2) < near { return }
    if gdDepth(cam, x3, y3, z3) < near { return }

    let a = gdProj(cam, x0, y0, z0)
    let b = gdProj(cam, x1, y1, z1)
    let c = gdProj(cam, x2, y2, z2)
    let d = gdProj(cam, x3, y3, z3)

    let p = DashPath()
    p.moveTo(a.x, a.y)
    p.lineTo(b.x, b.y)
    p.lineTo(c.x, c.y)
    p.lineTo(d.x, d.y)
    p.lineTo(a.x, a.y)
    canvas.fillPath(path: p, color: color)
}

// 带背面剔除与漫反射光照的实体面片（数字盒体专用）
//   nx / ny / nz 为该面的世界法线；世界平行光 L = (0.38, 0.62, 0.69)（已归一化，来自右上前方）
private func gdFace(
    canvas: DashCanvas,
    cam: GdCam,
    _ nx: Double, _ ny: Double, _ nz: Double,
    _ x0: Double, _ y0: Double, _ z0: Double,
    _ x1: Double, _ y1: Double, _ z1: Double,
    _ x2: Double, _ y2: Double, _ z2: Double,
    _ x3: Double, _ y3: Double, _ z3: Double,
    _ r: Double, _ g: Double, _ b: Double
) {
    let fcx = (x0 + x1 + x2 + x3) * 0.25
    let fcy = (y0 + y1 + y2 + y3) * 0.25
    let fcz = (z0 + z1 + z2 + z3) * 0.25

    // 背面剔除：法线与「面心 - 机位」同向则背对相机
    let vx = fcx - cam.camX
    let vy = fcy - cam.camY
    let vz = fcz - cam.camZ
    let facing = nx * vx + ny * vy + nz * vz
    if facing >= 0.0 { return }

    // 漫反射明暗
    let lit = nx * 0.38 + ny * 0.62 + nz * 0.69
    let shade = dClamp(0.32 + 0.68 * dMax(0.0, lit), 0.30, 1.0)

    gdQuad(
        canvas: canvas, cam: cam,
        x0, y0, z0, x1, y1, z1, x2, y2, z2, x3, y3, z3,
        color: rgba(r * shade * 0.95, g * shade * 0.985, b * shade, 1.0)
    )
}

// 实体长方体：中心 (cx, cy, cz)，半尺寸 (hx, hy, hz)；六面逐面绘制（凸体可见面互不遮挡）
private func gdBox(
    canvas: DashCanvas,
    cam: GdCam,
    _ cx: Double, _ cy: Double, _ cz: Double,
    _ hx: Double, _ hy: Double, _ hz: Double,
    _ r: Double, _ g: Double, _ b: Double
) {
    let X0 = cx - hx
    let X1 = cx + hx
    let Y0 = cy - hy
    let Y1 = cy + hy
    let Z0 = cz - hz
    let Z1 = cz + hz

    // 正面（朝 +Z）
    gdFace(canvas: canvas, cam: cam, 0.0, 0.0, 1.0,
           X0, Y0, Z1, X1, Y0, Z1, X1, Y1, Z1, X0, Y1, Z1, r, g, b)
    // 背面（朝 -Z）
    gdFace(canvas: canvas, cam: cam, 0.0, 0.0, -1.0,
           X1, Y0, Z0, X0, Y0, Z0, X0, Y1, Z0, X1, Y1, Z0, r, g, b)
    // 左面（朝 -X）
    gdFace(canvas: canvas, cam: cam, -1.0, 0.0, 0.0,
           X0, Y0, Z0, X0, Y0, Z1, X0, Y1, Z1, X0, Y1, Z0, r, g, b)
    // 右面（朝 +X）
    gdFace(canvas: canvas, cam: cam, 1.0, 0.0, 0.0,
           X1, Y0, Z1, X1, Y0, Z0, X1, Y1, Z0, X1, Y1, Z1, r, g, b)
    // 底面（朝 -Y）
    gdFace(canvas: canvas, cam: cam, 0.0, -1.0, 0.0,
           X0, Y0, Z0, X1, Y0, Z0, X1, Y0, Z1, X0, Y0, Z1, r, g, b)
    // 顶面（朝 +Y）
    gdFace(canvas: canvas, cam: cam, 0.0, 1.0, 0.0,
           X0, Y1, Z1, X1, Y1, Z1, X1, Y1, Z0, X0, Y1, Z0, r, g, b)
}

// 轴对齐地面长条（网格线）：沿 Z 方向，X 固定
private func gdStripZ(
    canvas: DashCanvas, cam: GdCam,
    _ x: Double, _ z0: Double, _ z1: Double, _ hw: Double, _ y: Double,
    color: DashColor
) {
    gdQuad(canvas: canvas, cam: cam,
           x - hw, y, z0, x + hw, y, z0, x + hw, y, z1, x - hw, y, z1,
           color: color)
}

// 轴对齐地面长条（网格线）：沿 X 方向，Z 固定
private func gdStripX(
    canvas: DashCanvas, cam: GdCam,
    _ z: Double, _ x0: Double, _ x1: Double, _ hw: Double, _ y: Double,
    color: DashColor
) {
    gdQuad(canvas: canvas, cam: cam,
           x0, y, z - hw, x1, y, z - hw, x1, y, z + hw, x0, y, z + hw,
           color: color)
}

// MARK: - 房间

// 墙（z 恒定）
private func gdWallZ(
    canvas: DashCanvas, cam: GdCam, _ z: Double,
    _ r: Double, _ g: Double, _ b: Double
) {
    let stepX = GD_TILE
    let stepY = GD_TOP * 0.5
    for i in 0..<6 {
        let x0 = -GD_HALF + toDouble(i) * stepX
        let x1 = x0 + stepX
        for j in 0..<2 {
            let y0 = toDouble(j) * stepY
            let y1 = y0 + stepY
            gdQuad(canvas: canvas, cam: cam,
                   x0, y0, z, x1, y0, z, x1, y1, z, x0, y1, z,
                   color: rgba(r, g, b, 1.0))
        }
    }
}

// 墙（x 恒定）
private func gdWallX(
    canvas: DashCanvas, cam: GdCam, _ x: Double,
    _ r: Double, _ g: Double, _ b: Double
) {
    let stepZ = GD_TILE
    let stepY = GD_TOP * 0.5
    for i in 0..<6 {
        let z0 = -GD_HALF + toDouble(i) * stepZ
        let z1 = z0 + stepZ
        for j in 0..<2 {
            let y0 = toDouble(j) * stepY
            let y1 = y0 + stepY
            gdQuad(canvas: canvas, cam: cam,
                   x, y0, z0, x, y0, z1, x, y1, z1, x, y1, z0,
                   color: rgba(r, g, b, 1.0))
        }
    }
}

// 天花板（y = GD_TOP 平面）
private func gdCeiling(
    canvas: DashCanvas, cam: GdCam,
    _ r: Double, _ g: Double, _ b: Double
) {
    for i in 0..<6 {
        let x0 = -GD_HALF + toDouble(i) * GD_TILE
        let x1 = x0 + GD_TILE
        for j in 0..<6 {
            let z0 = -GD_HALF + toDouble(j) * GD_TILE
            let z1 = z0 + GD_TILE
            gdQuad(canvas: canvas, cam: cam,
                   x0, GD_TOP, z0, x1, GD_TOP, z0, x1, GD_TOP, z1, x0, GD_TOP, z1,
                   color: rgba(r, g, b, 1.0))
        }
    }
}

// 地面（y = 0 平面）：按方块绘制，亮度随距相机的深度衰减，形成真实景深渐变。
// 只绘制整块都落在近平面深处的方块（四角深度 > 4.0 m），近景由屏幕空间兜底填充，
// 这样既不会出现「跨近平面多边形」被投影拉成巨大色块，也不会露出背景空洞。
private func gdGround(canvas: DashCanvas, cam: GdCam) {
    for i in 0..<6 {
        let x0 = -GD_HALF + toDouble(i) * GD_TILE
        let x1 = x0 + GD_TILE
        for j in 0..<6 {
            let z0 = -GD_HALF + toDouble(j) * GD_TILE
            let z1 = z0 + GD_TILE
            let d00 = gdDepth(cam, x0, 0.0, z0)
            let d10 = gdDepth(cam, x1, 0.0, z0)
            let d01 = gdDepth(cam, x0, 0.0, z1)
            let d11 = gdDepth(cam, x1, 0.0, z1)
            let dmin = dMin(dMin(d00, d10), dMin(d01, d11))
            if dmin < 4.0 { continue }
            let dep = (d00 + d10 + d01 + d11) * 0.25
            let k = dClamp((dep - 4.0) / 6.0, 0.0, 1.0)
            gdQuad(canvas: canvas, cam: cam,
                   x0, 0.0, z0, x1, 0.0, z0, x1, 0.0, z1, x0, 0.0, z1,
                   color: rgba(38.0 - 22.0 * k, 45.0 - 26.0 * k, 54.0 - 30.0 * k, 1.0))
        }
    }
}

// 房间整体：背景 -> 天花板 -> 四面墙 -> 远景地面兜底 -> 地面方块 -> 墙脚暗带
private func gdRoom(canvas: DashCanvas, cam: GdCam, _ W: Double, _ H: Double) {
    // 背景（房间内空气色，与墙面同色系，避免边角出现明显缝合）
    canvas.fillLinearGradient(
        rect: DashRect(x: 0.0, y: 0.0, width: W, height: H),
        x1: 0.0, y1: 0.0, x2: 0.0, y2: H,
        colors: [rgba(21.0, 24.0, 30.0, 1.0), rgba(14.0, 17.0, 22.0, 1.0)]
    )

    gdCeiling(canvas: canvas, cam: cam, 15.0, 17.0, 22.0)
    gdWallZ(canvas: canvas, cam: cam, -GD_HALF, 25.0, 29.0, 36.0)
    gdWallZ(canvas: canvas, cam: cam, GD_HALF, 21.0, 24.0, 30.0)
    gdWallX(canvas: canvas, cam: cam, -GD_HALF, 23.0, 27.0, 33.0)
    gdWallX(canvas: canvas, cam: cam, GD_HALF, 23.0, 27.0, 33.0)

    // 近景地面兜底（地平线以下约四分之一屏高之内必为地面，无墙面遮挡）
    let top = cam.horizon + H * 0.28
    if H - top > 2.0 {
        canvas.fillLinearGradient(
            rect: DashRect(x: 0.0, y: top, width: W, height: H - top),
            x1: 0.0, y1: top, x2: 0.0, y2: H,
            colors: [rgba(20.0, 24.0, 30.0, 1.0), rgba(40.0, 47.0, 56.0, 1.0)]
        )
    }

    gdGround(canvas: canvas, cam: cam)

    // 墙脚暗带（地面与墙的接触阴影，也是真实 3D 面）
    let bandY = 0.32
    gdQuad(canvas: canvas, cam: cam,
           -GD_HALF, 0.0, -GD_HALF, GD_HALF, 0.0, -GD_HALF, GD_HALF, bandY, -GD_HALF, -GD_HALF, bandY, -GD_HALF,
           color: rgba(7.0, 9.0, 12.0, 0.88))
    gdQuad(canvas: canvas, cam: cam,
           -GD_HALF, 0.0, GD_HALF, GD_HALF, 0.0, GD_HALF, GD_HALF, bandY, GD_HALF, -GD_HALF, bandY, GD_HALF,
           color: rgba(7.0, 9.0, 12.0, 0.88))
}

// 地板网格线（世界宽度 0.023 m，近粗远细）
private func gdGrid(canvas: DashCanvas, cam: GdCam) {
    let hw = 0.0115
    let y = 0.004
    let col = rgba(96.0, 152.0, 186.0, 0.42)

    for i in 0..<17 {
        let x = -GD_HALF + toDouble(i) * GD_GRID
        gdStripZ(canvas: canvas, cam: cam, x, -GD_HALF, GD_HALF, hw, y, color: col)
    }
    for i in 0..<17 {
        let z = -GD_HALF + toDouble(i) * GD_GRID
        gdStripX(canvas: canvas, cam: cam, z, -GD_HALF, GD_HALF, hw, y, color: col)
    }
}

// MARK: - 七段数字

// 段位：1=A(上横) 2=B(右上竖) 4=C(右下竖) 8=D(下横) 16=E(左下竖) 32=F(左上竖) 64=G(中横)
// 用整数除法判奇偶，规避位运算与取模
private func gdBit(_ mask: Int, _ bitValue: Int) -> Bool {
    if mask <= 0 { return false }
    let q = mask / bitValue
    let even = (q / 2) * 2
    return (q - even) == 1
}

private func gdMask(_ d: Int) -> Int {
    if d == 0 { return 63 }
    if d == 1 { return 6 }
    if d == 2 { return 91 }
    if d == 3 { return 79 }
    if d == 4 { return 102 }
    if d == 5 { return 109 }
    if d == 6 { return 125 }
    if d == 7 { return 7 }
    if d == 8 { return 127 }
    if d == 9 { return 111 }
    return 0
}

// 一位数字：7 段长方体（挤出厚度 0.22 m）
//   总宽 0.56、总高 0.92、段厚 0.13、横段长 0.30
private func gdDigit(
    canvas: DashCanvas, cam: GdCam,
    _ centerX: Double, _ centerY: Double, _ mask: Int
) {
    let hz = 0.11     // 厚度半值
    let t = 0.065     // 段厚半值
    let hl = 0.15     // 横段半长
    let vy = 0.1325   // 竖段半高
    let off = 0.215   // 竖段横向偏移
    let vOff = 0.1975 // 竖段纵向中心偏移
    let hOff = 0.395  // 横段纵向中心偏移
    let R = 202.0
    let G = 228.0
    let B = 255.0

    if gdBit(mask, 1) {
        gdBox(canvas: canvas, cam: cam, centerX, centerY + hOff, 0.0, hl, t, hz, R, G, B)
    }
    if gdBit(mask, 32) {
        gdBox(canvas: canvas, cam: cam, centerX - off, centerY + vOff, 0.0, t, vy, hz, R, G, B)
    }
    if gdBit(mask, 2) {
        gdBox(canvas: canvas, cam: cam, centerX + off, centerY + vOff, 0.0, t, vy, hz, R, G, B)
    }
    if gdBit(mask, 64) {
        gdBox(canvas: canvas, cam: cam, centerX, centerY, 0.0, hl, t, hz, R, G, B)
    }
    if gdBit(mask, 16) {
        gdBox(canvas: canvas, cam: cam, centerX - off, centerY - vOff, 0.0, t, vy, hz, R, G, B)
    }
    if gdBit(mask, 4) {
        gdBox(canvas: canvas, cam: cam, centerX + off, centerY - vOff, 0.0, t, vy, hz, R, G, B)
    }
    if gdBit(mask, 8) {
        gdBox(canvas: canvas, cam: cam, centerX, centerY - hOff, 0.0, hl, t, hz, R, G, B)
    }
}

// 三位数字：先画远端那位，再画近端（画家算法）
private func gdDigits(
    canvas: DashCanvas, cam: GdCam,
    _ hundreds: Int, _ tens: Int, _ units: Int
) {
    let step = 0.96
    let cy = 1.22
    if cam.camX >= 0.0 {
        gdDigit(canvas: canvas, cam: cam, -step, cy, gdMask(hundreds))
        gdDigit(canvas: canvas, cam: cam, 0.0, cy, gdMask(tens))
        gdDigit(canvas: canvas, cam: cam, step, cy, gdMask(units))
    } else {
        gdDigit(canvas: canvas, cam: cam, step, cy, gdMask(units))
        gdDigit(canvas: canvas, cam: cam, 0.0, cy, gdMask(tens))
        gdDigit(canvas: canvas, cam: cam, -step, cy, gdMask(hundreds))
    }
}

// MARK: - 主入口

public func drawGridDigitsTheme(
    canvas: DashCanvas,
    powerFX: PowerFXState,
    reactiveFX: ReactiveThemeState,
    s: TelemetrySnapshot
) {
    let ctx = beginReactiveThemeFrame(
        themeKey: "grid_digits",
        canvas: canvas,
        state: reactiveFX,
        powerFX: powerFX,
        s: s
    )

    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics
    let now = ctx.now

    if gGd.lastNow < 0.0 {
        gGd.lastNow = now
    }
    let dt = dClamp(now - gGd.lastNow, 0.0, 0.30)
    gGd.lastNow = now
    gGd.t = gGd.t + dt
    let t = gGd.t

    // 时速 -> 三位数字（15 -> 015）
    let speed = dMax(0.0, ctx.s.speedKmh)
    let vv = roundInt(dClamp(speed, 0.0, 999.0))
    let dH = vv / 100
    let dT = (vv - dH * 100) / 10
    let dU = vv - dH * 100 - dT * 10

    // 摄像机：以数字中心为轴，左 45° -> 回中 -> 右 45°，周期 15 秒；正弦往返，端点自然减速
    let yawAmp = 0.7853981634
    let yaw = yawAmp * dSin(t * 0.4188790205)

    let camR = 3.60
    let cam = GdCam(
        focal: W * 0.82,
        horizon: H * 0.46,
        cx: W * 0.5,
        camX: camR * dSin(yaw),
        camY: 1.52,
        camZ: camR * dCos(yaw),
        sn: dSin(yaw),
        cs: dCos(yaw)
    )

    // ---- 绘制（远 -> 近）----
    gdRoom(canvas: canvas, cam: cam, W, H)
    gdGrid(canvas: canvas, cam: cam)
    gdDigits(canvas: canvas, cam: cam, dH, dT, dU)

    // ---- 极简读数标记 ----
    canvas.save()
    canvas.clipOutKeepouts()
    canvas.drawText(
        text: "km/h",
        x: W * 0.5, y: H * 0.965,
        size: mSp(m, 11.0),
        weight: .bold,
        color: rgba(140.0, 180.0, 210.0, 0.40),
        align: .center,
        monoDigits: false,
        glowColor: nil,
        skew: 0.0, kern: 0.0
    )
    canvas.restore()
}

// MARK: - 氮气叠加（不接管整屏，仅加一层地面速度辉光）

public func drawGridDigitsNitro(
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
    let strength = dClamp(activeMix * 0.75 + strobeMix * 0.25, 0.0, 1.0)

    canvas.save()
    canvas.clipRect(rect: DashRect(x: 0.0, y: 0.0, width: W, height: H))
    canvas.fillLinearGradient(
        rect: DashRect(x: 0.0, y: H * 0.62, width: W, height: H * 0.38),
        x1: 0.0, y1: H * 0.62, x2: 0.0, y2: H,
        colors: [
            rgba(70.0, 220.0, 255.0, 0.0),
            rgba(70.0, 220.0, 255.0, 0.18 * strength)
        ]
    )
    canvas.restore()

    canvas.save()
    canvas.clipOutKeepouts()
    canvas.drawText(
        text: "NITRO",
        x: W * 0.5, y: H * 0.965,
        size: mSp(m, 11.0),
        weight: .bold,
        color: rgba(120.0, 236.0, 255, 0.30 + 0.45 * strength),
        align: .center,
        monoDigits: false,
        glowColor: nil,
        skew: 0.0, kern: 0.0
    )
    canvas.restore()
}
