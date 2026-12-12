// Renderiza el vídeo explicativo de Obsidian portable + Cerebro: imagen (CoreGraphics), música y efectos sintetizados, y MP4 (H.264 + AAC).
// Uso: cerebrovideo <dir_trabajo> <salida.mp4> <poster.jpg> [preview t1,t2,...]
// Lo llama video/generar.sh. La imagen, la música y los efectos se generan aquí, sin recursos externos.
import AVFoundation
import AppKit
import CoreText
import Foundation

let W = 1920
let H = 1080
let FPS = 30
let SC: CGFloat = 1.5  // 1280x720 lógico -> 1920x1080
let args = CommandLine.arguments
let workDir = URL(fileURLWithPath: args[1])
let finalURL = URL(fileURLWithPath: args[2])
let posterURL = URL(fileURLWithPath: args[3])

// MARK: - Utilidades

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
  CGColor(
    srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
    blue: CGFloat(hex & 0xff) / 255, alpha: a)
}
let ACC: UInt32 = 0x5EE6D0
let AMBER: UInt32 = 0xFFBF5A
let INK: UInt32 = 0xF2F5FA
let MUTE: UInt32 = 0x8B95A7
let RED: UInt32 = 0xFF5F57

func clamp(_ x: CGFloat, _ a: CGFloat = 0, _ b: CGFloat = 1) -> CGFloat { min(max(x, a), b) }
func prog(_ t: CGFloat, _ a: CGFloat, _ d: CGFloat) -> CGFloat { clamp((t - a) / d) }
func eo(_ x: CGFloat) -> CGFloat { 1 - pow(1 - x, 4) }
func eio(_ x: CGFloat) -> CGFloat { x < 0.5 ? 8 * x * x * x * x : 1 - pow(-2 * x + 2, 4) / 2 }
func back(_ x: CGFloat) -> CGFloat {
  let c1: CGFloat = 1.70158
  let c3: CGFloat = c1 + 1
  return 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
}
func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
func lerpP(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
  CGPoint(x: lerp(a.x, b.x, t), y: lerp(a.y, b.y, t))
}

var SA: CGFloat = 1  // alfa de la escena actual
func alpha(_ c: CGContext, _ a: CGFloat) { c.setAlpha(clamp(SA * a)) }

func ctFont(_ size: CGFloat, _ w: NSFont.Weight) -> CTFont { NSFont.systemFont(ofSize: size, weight: w) as CTFont }
func makeLine(_ s: String, _ size: CGFloat, _ w: NSFont.Weight, _ color: CGColor, _ tracking: CGFloat) -> CTLine {
  let attrs: [NSAttributedString.Key: Any] = [
    NSAttributedString.Key(kCTFontAttributeName as String): ctFont(size, w),
    NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
    NSAttributedString.Key(kCTKernAttributeName as String): tracking,
  ]
  return CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: attrs))
}
func textWidth(_ s: String, _ size: CGFloat, _ w: NSFont.Weight = .regular, tracking: CGFloat = 0) -> CGFloat {
  CGFloat(CTLineGetTypographicBounds(makeLine(s, size, w, rgb(0), tracking), nil, nil, nil))
}
@discardableResult
func text(
  _ c: CGContext, _ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ w: NSFont.Weight = .regular,
  _ color: CGColor, align: Int = -1, tracking: CGFloat = 0
) -> CGFloat {
  let l = makeLine(s, size, w, color, tracking)
  let width = CGFloat(CTLineGetTypographicBounds(l, nil, nil, nil))
  var ox = x
  if align == 0 { ox -= width / 2 } else if align == 1 { ox -= width }
  c.saveGState()
  c.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
  c.textPosition = CGPoint(x: ox, y: y)
  CTLineDraw(l, c)
  c.restoreGState()
  return width
}

func rr(_ r: CGRect, _ rad: CGFloat) -> CGPath {
  let k = min(rad, min(r.width, r.height) / 2)
  return CGPath(roundedRect: r, cornerWidth: k, cornerHeight: k, transform: nil)
}
func fill(_ c: CGContext, _ p: CGPath, _ col: CGColor) {
  c.addPath(p)
  c.setFillColor(col)
  c.fillPath()
}
func stroke(_ c: CGContext, _ p: CGPath, _ col: CGColor, _ w: CGFloat) {
  c.addPath(p)
  c.setStrokeColor(col)
  c.setLineWidth(w)
  c.strokePath()
}
func circle(_ p: CGPoint, _ r: CGFloat) -> CGPath {
  CGPath(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r), transform: nil)
}
func shadow(_ c: CGContext, _ dy: CGFloat, _ blur: CGFloat, _ a: CGFloat) {
  c.setShadow(offset: CGSize(width: 0, height: -dy * SC), blur: blur * SC, color: rgb(0, a))
}

// MARK: - Elementos

func background(_ c: CGContext, _ t: CGFloat) {
  c.setFillColor(rgb(0x06080D))
  c.fill(CGRect(x: 0, y: 0, width: 1280, height: 720))
  let space = CGColorSpace(name: CGColorSpace.sRGB)!
  let g1 = CGGradient(colorsSpace: space, colors: [rgb(0x12303A, 0.85), rgb(0x0A121A, 0.35), rgb(0x06080D, 0)] as CFArray, locations: [0, 0.45, 1])!
  let drift = 40 * sin(t * 0.25)
  c.drawRadialGradient(g1, startCenter: CGPoint(x: 640 + drift, y: -80), startRadius: 0, endCenter: CGPoint(x: 640 + drift, y: -80), endRadius: 760, options: [])
  let g2 = CGGradient(colorsSpace: space, colors: [rgb(ACC, 0.07), rgb(ACC, 0)] as CFArray, locations: [0, 1])!
  c.drawRadialGradient(g2, startCenter: CGPoint(x: 1180, y: 760), startRadius: 0, endCenter: CGPoint(x: 1180, y: 760), endRadius: 520, options: [])
  // rejilla de puntos
  c.setFillColor(rgb(0xFFFFFF, 0.035))
  var y: CGFloat = 20
  while y < 720 {
    var x: CGFloat = 20
    while x < 1280 {
      c.fill(CGRect(x: x - 0.75, y: y - 0.75, width: 1.5, height: 1.5))
      x += 32
    }
    y += 32
  }
  // viñeta
  let g3 = CGGradient(colorsSpace: space, colors: [rgb(0, 0), rgb(0, 0.55)] as CFArray, locations: [0.55, 1])!
  c.drawRadialGradient(g3, startCenter: CGPoint(x: 640, y: 360), startRadius: 0, endCenter: CGPoint(x: 640, y: 360), endRadius: 820, options: [])
}

func rings(_ c: CGContext, _ center: CGPoint, _ t: CGFloat, _ a: CGFloat) {
  c.saveGState()
  for i in 0..<7 {
    let r = 110 + CGFloat(i) * 72 + 10 * sin(t * 0.8 + CGFloat(i))
    alpha(c, a * (0.11 - CGFloat(i) * 0.012))
    stroke(c, circle(center, r), rgb(ACC), 1.2)
  }
  // onda que se expande
  let w = (t * 0.35).truncatingRemainder(dividingBy: 1)
  alpha(c, a * 0.18 * (1 - w))
  stroke(c, circle(center, 90 + w * 520), rgb(ACC), 1.5)
  c.restoreGState()
}

struct Win {
  var rect: CGRect
  var title: String
  var dirty = false
  var red: CGPoint { CGPoint(x: rect.minX + 20, y: rect.minY + 16) }
}

func window(
  _ c: CGContext, _ w: Win, a: CGFloat, scale: CGFloat = 1, dy: CGFloat = 0, hover: CGFloat = 0,
  glow: CGFloat = 0, glowColor: UInt32 = ACC, lines: [CGFloat] = [0.62, 0.86, 0.74, 0.9, 0.48, 0.8, 0.66]
) {
  guard a > 0.001 else { return }
  let r = w.rect
  c.saveGState()
  alpha(c, a)
  c.translateBy(x: r.midX, y: r.midY + dy)
  c.scaleBy(x: scale, y: scale)
  c.translateBy(x: -r.midX, y: -r.midY)
  c.saveGState()
  shadow(c, 24, 60, 0.55)
  fill(c, rr(r, 12), rgb(0x161A22))
  c.restoreGState()
  // barra de título
  c.saveGState()
  c.addPath(rr(r, 12))
  c.clip()
  c.setFillColor(rgb(0x1F242E))
  c.fill(CGRect(x: r.minX, y: r.minY, width: r.width, height: 32))
  c.setFillColor(rgb(0x2B313C))
  c.fill(CGRect(x: r.minX, y: r.minY + 32, width: r.width, height: 1))
  c.restoreGState()
  stroke(c, rr(r.insetBy(dx: 0.5, dy: 0.5), 12), rgb(0xFFFFFF, 0.08), 1)
  let cols: [UInt32] = [RED, 0xFEBC2E, 0x28C840]
  for (i, col) in cols.enumerated() {
    fill(c, circle(CGPoint(x: r.minX + 20 + CGFloat(i) * 20, y: r.minY + 16), 6.5), rgb(col))
  }
  let rp = w.red
  if hover > 0 {
    c.saveGState()
    alpha(c, a * hover)
    c.setStrokeColor(rgb(0x4D0A08))
    c.setLineWidth(1.6)
    c.setLineCap(.round)
    c.move(to: CGPoint(x: rp.x - 2.8, y: rp.y - 2.8))
    c.addLine(to: CGPoint(x: rp.x + 2.8, y: rp.y + 2.8))
    c.move(to: CGPoint(x: rp.x + 2.8, y: rp.y - 2.8))
    c.addLine(to: CGPoint(x: rp.x - 2.8, y: rp.y + 2.8))
    c.strokePath()
    c.restoreGState()
  } else if w.dirty {
    fill(c, circle(rp, 2.4), rgb(0x4D0A08))
  }
  text(c, w.title, r.midX, r.minY + 21, 13, .medium, rgb(0xAEB6C2), align: 0)
  // líneas de texto simuladas
  for (i, f) in lines.enumerated() {
    let y = r.minY + 58 + CGFloat(i) * 24
    if y > r.maxY - 24 { break }
    fill(c, rr(CGRect(x: r.minX + 28, y: y, width: (r.width - 56) * f, height: 9), 4.5), rgb(0x2A303B))
  }
  if glow > 0 {
    alpha(c, a * glow)
    stroke(c, rr(r.insetBy(dx: -4, dy: -4), 15), rgb(glowColor, 0.9), 2)
    alpha(c, a * glow * 0.35)
    stroke(c, rr(r.insetBy(dx: -9, dy: -9), 19), rgb(glowColor, 0.6), 2)
  }
  c.restoreGState()
}

func cursor(_ c: CGContext, _ p: CGPoint, press: CGFloat = 0, a: CGFloat = 1) {
  guard a > 0.001 else { return }
  c.saveGState()
  alpha(c, a)
  c.translateBy(x: p.x, y: p.y)
  let k = 1.35 * (1 - 0.14 * press)
  c.scaleBy(x: k, y: k)
  let pts: [CGPoint] = [
    CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 17), CGPoint(x: 4.2, y: 13), CGPoint(x: 7, y: 19.6),
    CGPoint(x: 9.6, y: 18.5), CGPoint(x: 6.8, y: 12.2), CGPoint(x: 12.2, y: 12.2),
  ]
  let path = CGMutablePath()
  path.addLines(between: pts)
  path.closeSubpath()
  c.setShadow(offset: CGSize(width: 0, height: -2 * SC), blur: 5 * SC, color: rgb(0, 0.5))
  fill(c, path, rgb(0xFFFFFF))
  c.setShadow(offset: .zero, blur: 0, color: nil)
  c.setLineJoin(.round)
  stroke(c, path, rgb(0x000000), 1.1)
  c.restoreGState()
}

struct Move {
  var to: CGPoint
  var t0: CGFloat
  var t1: CGFloat
  var bend: CGFloat
}
func cursorPos(_ start: CGPoint, _ moves: [Move], _ t: CGFloat) -> CGPoint {
  var p = start
  for m in moves {
    if t <= m.t0 { return p }
    let u = eio(prog(t, m.t0, m.t1 - m.t0))
    let mid = lerpP(p, m.to, 0.5)
    let dx = m.to.x - p.x
    let dy = m.to.y - p.y
    let ctrl = CGPoint(x: mid.x - dy * m.bend, y: mid.y + dx * m.bend)
    let a = lerpP(p, ctrl, u)
    let b = lerpP(ctrl, m.to, u)
    let q = lerpP(a, b, u)
    if t < m.t1 { return q }
    p = m.to
  }
  return p
}
func trail(_ c: CGContext, _ start: CGPoint, _ moves: [Move], _ t: CGFloat) {
  let n = 26
  var prev = cursorPos(start, moves, t - 0.42)
  c.saveGState()
  c.setLineCap(.round)
  for i in 1...n {
    let tt = t - 0.42 + 0.42 * CGFloat(i) / CGFloat(n)
    let p = cursorPos(start, moves, tt)
    if hypot(p.x - prev.x, p.y - prev.y) > 0.3 {
      alpha(c, 0.85 * CGFloat(i) / CGFloat(n))
      c.setStrokeColor(rgb(ACC))
      c.setLineWidth(1 + 2.6 * CGFloat(i) / CGFloat(n))
      c.move(to: prev)
      c.addLine(to: p)
      c.strokePath()
    }
    prev = p
  }
  c.restoreGState()
}

func ping(_ c: CGContext, _ p: CGPoint, _ u: CGFloat, _ col: UInt32 = ACC) {
  guard u > 0 && u < 1 else { return }
  c.saveGState()
  for k in 0..<2 {
    let v = clamp(u * 1.25 - CGFloat(k) * 0.25)
    if v <= 0 || v >= 1 { continue }
    alpha(c, (1 - v) * 0.9)
    stroke(c, circle(p, 8 + eo(v) * 46), rgb(col), 2.2 - CGFloat(k) * 0.6)
  }
  c.restoreGState()
}

enum Icon { case none, dot, check, pause, warn }
func iconDraw(_ c: CGContext, _ icon: Icon, _ p: CGPoint, _ r: CGFloat, _ col: UInt32, _ t: CGFloat) {
  switch icon {
  case .none: break
  case .dot:
    let pulse = 0.5 + 0.5 * sin(t * 6)
    fill(c, circle(p, r * (0.9 + 0.5 * pulse)), rgb(col, 0.25))
    fill(c, circle(p, r * 0.55), rgb(col))
  case .check:
    fill(c, circle(p, r), rgb(col))
    c.setStrokeColor(rgb(0x05201C))
    c.setLineWidth(r * 0.24)
    c.setLineCap(.round)
    c.setLineJoin(.round)
    c.move(to: CGPoint(x: p.x - r * 0.42, y: p.y + r * 0.02))
    c.addLine(to: CGPoint(x: p.x - r * 0.1, y: p.y + r * 0.34))
    c.addLine(to: CGPoint(x: p.x + r * 0.45, y: p.y - r * 0.3))
    c.strokePath()
  case .pause:
    fill(c, circle(p, r), rgb(col))
    c.setFillColor(rgb(0x05201C))
    c.fill(CGRect(x: p.x - r * 0.36, y: p.y - r * 0.4, width: r * 0.24, height: r * 0.8))
    c.fill(CGRect(x: p.x + r * 0.12, y: p.y - r * 0.4, width: r * 0.24, height: r * 0.8))
  case .warn:
    fill(c, circle(p, r), rgb(col))
    text(c, "!", p.x, p.y + r * 0.42, r * 1.2, .heavy, rgb(0x2A1A00), align: 0)
  }
}

// Píldora de paso numerado (abajo, como guía de la escena)
func stepPill(_ c: CGContext, _ num: Int, _ s: String, _ t: CGFloat, _ appear: CGFloat) {
  guard appear > 0.001 else { return }
  let size: CGFloat = 18
  let tw = textWidth(s, size, .semibold)
  let h: CGFloat = 46
  let w = tw + 24 + 30 + 22
  let y: CGFloat = 640 + (1 - eo(appear)) * 16
  let r = CGRect(x: 640 - w / 2, y: y - h / 2, width: w, height: h)
  c.saveGState()
  alpha(c, eo(appear))
  shadow(c, 10, 30, 0.5)
  fill(c, rr(r, h / 2), rgb(0x0E131B, 0.92))
  c.setShadow(offset: .zero, blur: 0, color: nil)
  stroke(c, rr(r.insetBy(dx: 0.5, dy: 0.5), h / 2), rgb(0xFFFFFF, 0.12), 1)
  let cp = CGPoint(x: r.minX + 12 + 15, y: r.midY)
  fill(c, circle(cp, 14), rgb(ACC))
  text(c, "\(num)", cp.x, cp.y + 5.5, 15, .bold, rgb(0x05201C), align: 0)
  text(c, s, cp.x + 15 + 12, r.midY + 6.3, size, .semibold, rgb(INK))
  c.restoreGState()
}

// Etiqueta pequeña con icono
func chip(_ c: CGContext, _ s: String, _ x: CGFloat, _ y: CGFloat, _ icon: Icon, _ col: UInt32, _ appear: CGFloat, _ t: CGFloat, size: CGFloat = 15) {
  guard appear > 0.001 else { return }
  let tw = textWidth(s, size, .medium)
  let h: CGFloat = size * 2.25
  let iconW: CGFloat = icon == .none ? 0 : size * 1.5
  let w = tw + iconW + 30
  let k = back(clamp(appear))
  c.saveGState()
  alpha(c, clamp(appear * 1.4))
  c.translateBy(x: x, y: y)
  c.scaleBy(x: 0.85 + 0.15 * k, y: 0.85 + 0.15 * k)
  let r = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
  shadow(c, 8, 24, 0.45)
  fill(c, rr(r, h / 2), rgb(0x111720, 0.95))
  c.setShadow(offset: .zero, blur: 0, color: nil)
  stroke(c, rr(r.insetBy(dx: 0.5, dy: 0.5), h / 2), rgb(col, 0.45), 1)
  if icon != .none { iconDraw(c, icon, CGPoint(x: r.minX + 15 + size * 0.5, y: 0), size * 0.55, col, t) }
  text(c, s, r.minX + 15 + iconW, size * 0.36, size, .medium, rgb(INK))
  c.restoreGState()
}

func toggle(_ c: CGContext, _ center: CGPoint, _ on: CGFloat) {
  let r = CGRect(x: center.x - 21, y: center.y - 12.5, width: 42, height: 25)
  fill(c, rr(r, 12.5), rgb(0x3A404C))
  if on > 0 {
    c.saveGState()
    alpha(c, on)
    fill(c, rr(r, 12.5), rgb(ACC))
    c.restoreGState()
  }
  let kx = lerp(r.minX + 12.5, r.maxX - 12.5, eio(on))
  c.saveGState()
  c.setShadow(offset: CGSize(width: 0, height: -1 * SC), blur: 3 * SC, color: rgb(0, 0.4))
  fill(c, circle(CGPoint(x: kx, y: center.y), 10.5), rgb(0xFFFFFF))
  c.restoreGState()
}

// MARK: - Cerebro: texto monoespaciado, logo y universo de partículas

func mono(_ c: CGContext, _ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: CGColor, w: NSFont.Weight = .regular) {
  let attrs: [NSAttributedString.Key: Any] = [
    NSAttributedString.Key(kCTFontAttributeName as String): NSFont.monospacedSystemFont(ofSize: size, weight: w) as CTFont,
    NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
  ]
  let l = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: attrs))
  c.saveGState()
  c.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
  c.textPosition = CGPoint(x: x, y: y)
  CTLineDraw(l, c)
  c.restoreGState()
}
func typed(_ s: String, _ u: CGFloat) -> String { String(s.prefix(Int((CGFloat(s.count) * clamp(u)).rounded(.down)))) }

// Colores de carpeta, como en el universo de Cerebro
let PAL: [UInt32] = [0xFF6B6B, 0xFFA94D, 0xFFD43B, 0x69DB7C, 0x38D9A9, 0x4DABF7, 0x9775FA, 0xF783AC]
let vaultFolders = ["Proyectos", "Estudios", "Informes", "Ideas", "Diario", "Recursos"]
let vaultCounts = [12, 9, 6, 5, 4, 3]
let pcFolders = ["Documentos", "Descargas", "Proyectos", "Imágenes", "Música", "Escritorio", "Vídeos", "Otras"]
let pcCounts = ["6.120", "4.388", "3.902", "2.871", "1.954", "1.240", "707", "377"]

func rnd(_ i: Int, _ k: Int) -> Double {
  var z = UInt64(truncatingIfNeeded: i &* 7919 &+ k &* 104_729 &+ 12345) &+ 0x9E37_79B9_7F4A_7C15
  z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
  z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
  z = z ^ (z >> 31)
  return Double(z >> 11) / Double(1 << 53)
}
func gauss(_ i: Int, _ k: Int) -> Double { (rnd(i, k) + rnd(i, k + 1) + rnd(i, k + 2) - 1.5) * 1.15 }

struct V3 { var x: Double; var y: Double; var z: Double }
let NP = 2400  // partículas en modo Ordenador
let NV = 1200  // partículas en modo Vault
let SHAPES = ["Galaxia", "Anillo", "Espiral barrada", "Esfera", "Elíptica"]

// Posición de la partícula i (de un cúmulo c entre C) en la forma s. Radio ~1.
func shapePos(_ s: Int, _ i: Int, _ cl: Int, _ C: Int) -> V3 {
  let u = rnd(i, 1)
  switch s {
  case 0:  // galaxia de dos brazos; cada carpeta ocupa un tramo
    if rnd(i, 9) < 0.14 { return V3(x: gauss(i, 20) * 0.12, y: gauss(i, 23) * 0.06, z: gauss(i, 26) * 0.12) }
    let arm = cl % 2
    let per = max(1, (C + 1) / 2)
    let t = (Double(cl / 2) + u) / Double(per)
    let r = 0.16 + 0.84 * t
    let th = Double(arm) * Double.pi + 3.4 * t
    return V3(x: r * cos(th) + gauss(i, 30) * 0.05, y: gauss(i, 33) * 0.035 * (1.3 - r), z: r * sin(th) + gauss(i, 36) * 0.05)
  case 1:  // núcleo y anillo con un hueco
    if rnd(i, 9) < 0.3 { return V3(x: gauss(i, 20) * 0.2, y: gauss(i, 23) * 0.2, z: gauss(i, 26) * 0.2) }
    let th = (Double(cl) + u) / Double(C) * 2 * Double.pi
    let r = 0.8 + 0.12 * rnd(i, 4)
    return V3(x: r * cos(th), y: gauss(i, 33) * 0.025, z: r * sin(th))
  case 2:  // espiral barrada
    if rnd(i, 9) < 0.3 { return V3(x: (u - 0.5) * 0.9, y: gauss(i, 23) * 0.04, z: gauss(i, 26) * 0.05) }
    let arm = cl % 2
    let per = max(1, (C + 1) / 2)
    let t = (Double(cl / 2) + u) / Double(per)
    let r = 0.45 + 0.52 * t
    let th = Double(arm) * Double.pi + 2.5 * t
    return V3(x: r * cos(th) + gauss(i, 30) * 0.04, y: gauss(i, 33) * 0.03, z: r * sin(th) + gauss(i, 36) * 0.04)
  case 3:  // esfera con un cúmulo por carpeta
    let k = Double(cl) + 0.5
    let phi = acos(1 - 2 * k / Double(C))
    let th = Double.pi * (1 + sqrt(5.0)) * k
    var d = V3(x: sin(phi) * cos(th) + gauss(i, 20) * 0.38, y: cos(phi) + gauss(i, 23) * 0.38, z: sin(phi) * sin(th) + gauss(i, 26) * 0.38)
    let n = sqrt(d.x * d.x + d.y * d.y + d.z * d.z)
    let r = (0.82 + 0.16 * rnd(i, 4)) / n
    d = V3(x: d.x * r, y: d.y * r, z: d.z * r)
    return d
  default:  // elíptica
    let a = Double(cl) / Double(C) * 2 * Double.pi
    return V3(x: gauss(i, 20) * 0.42 + cos(a) * 0.12, y: gauss(i, 23) * 0.26, z: gauss(i, 26) * 0.34 + sin(a) * 0.12)
  }
}

let vaultCl: [Int] = (0..<NP).map { i in i % 6 }
let pcCl: [Int] = (0..<NP).map { i in (i * 5 + i / 7) % 8 }
let vaultShapes: [[V3]] = (0..<SHAPES.count).map { s in (0..<NP).map { i in shapePos(s, i, vaultCl[i], 6) } }
let pcShapes: [[V3]] = (0..<SHAPES.count).map { s in (0..<NP).map { i in shapePos(s, i, pcCl[i], 8) } }
// Enlaces entre notas cercanas de la misma carpeta
let links: [(Int, Int)] = (0..<150).map { k in
  let a = Int(rnd(k, 70) * Double(NV))
  let pa = vaultShapes[0][a]
  let target = 0.012 + rnd(k, 71) * 0.03
  var best = a
  var bd = 1e9
  for j in 0..<NV where j != a && vaultCl[j] == vaultCl[a] {
    let q = vaultShapes[0][j]
    let d = (q.x - pa.x) * (q.x - pa.x) + (q.y - pa.y) * (q.y - pa.y) + (q.z - pa.z) * (q.z - pa.z)
    if abs(d - target) < bd { bd = abs(d - target); best = j }
  }
  return (a, best)
}

struct Universe {
  var center: CGPoint
  var scale: CGFloat
  var yaw: Double
  var pitch: Double = 1.08
  var shapeA = 0
  var shapeB = 0
  var morph: CGFloat = 0
  var pc: CGFloat = 0  // 0 = Vault, 1 = Ordenador
  var linkAlpha: CGFloat = 1
  var alpha: CGFloat = 1
}

func mixV(_ a: V3, _ b: V3, _ u: Double) -> V3 { V3(x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u, z: a.z + (b.z - a.z) * u) }
func uPos(_ u: Universe, _ i: Int) -> V3 {
  let m = Double(eio(u.morph))
  let v = mixV(vaultShapes[u.shapeA][i], vaultShapes[u.shapeB][i], m)
  if u.pc <= 0 { return v }
  let p = mixV(pcShapes[u.shapeA][i], pcShapes[u.shapeB][i], m)
  if i >= NV { return mixV(V3(x: p.x * 0.2, y: p.y * 0.2, z: p.z * 0.2), p, Double(eio(u.pc))) }
  return mixV(v, p, Double(eio(u.pc)))
}
func project(_ u: Universe, _ p: V3) -> (CGPoint, Double) {
  let ca = cos(u.yaw), sa = sin(u.yaw)
  let x1 = p.x * ca + p.z * sa
  let z1 = -p.x * sa + p.z * ca
  let cp = cos(u.pitch), sp = sin(u.pitch)
  let y1 = p.y * cp - z1 * sp
  let z2 = p.y * sp + z1 * cp
  let f = 3.0 / (3.0 + z2)
  return (CGPoint(x: u.center.x + CGFloat(x1 * f) * u.scale, y: u.center.y + CGFloat(y1 * f) * u.scale), z2)
}
func screenPos(_ u: Universe, _ i: Int) -> CGPoint { project(u, uPos(u, i)).0 }

func blend(_ a: UInt32, _ b: UInt32, _ t: CGFloat) -> (CGFloat, CGFloat, CGFloat) {
  func ch(_ v: UInt32, _ s: UInt32) -> CGFloat { CGFloat((v >> s) & 0xff) / 255 }
  return (lerp(ch(a, 16), ch(b, 16), t), lerp(ch(a, 8), ch(b, 8), t), lerp(ch(a, 0), ch(b, 0), t))
}

func drawUniverse(_ c: CGContext, _ u: Universe) {
  guard u.alpha > 0.001 else { return }
  c.saveGState()
  let n = u.pc > 0 ? NP : NV
  let pcE = eio(u.pc)
  // brillo del núcleo
  let space = CGColorSpace(name: CGColorSpace.sRGB)!
  let g = CGGradient(colorsSpace: space, colors: [rgb(0xBFEFFF, 0.22 * u.alpha * SA), rgb(0x4DABF7, 0)] as CFArray, locations: [0, 1])!
  c.drawRadialGradient(g, startCenter: u.center, startRadius: 0, endCenter: u.center, endRadius: u.scale * 0.45, options: [])
  if u.linkAlpha > 0 && pcE < 1 {
    alpha(c, u.alpha * u.linkAlpha * 0.3 * (1 - pcE))
    c.setStrokeColor(rgb(0xFFFFFF))
    c.setLineWidth(0.6)
    for (a, b) in links {
      c.move(to: screenPos(u, a))
      c.addLine(to: screenPos(u, b))
    }
    c.strokePath()
  }
  for i in 0..<n {
    let (p, z) = project(u, uPos(u, i))
    let depth = CGFloat(clamp(CGFloat((1.2 - z) / 2.4)))
    var a = u.alpha * (0.35 + 0.65 * depth)
    if i >= NV { a *= pcE }
    if a < 0.01 { continue }
    let col = blend(PAL[vaultCl[i]], PAL[pcCl[i]], pcE)
    let s: CGFloat = 1.2 + 1.8 * depth
    c.setAlpha(clamp(SA * a))
    c.setFillColor(CGColor(srgbRed: col.0, green: col.1, blue: col.2, alpha: 1))
    if i % 9 == 0 {
      c.setAlpha(clamp(SA * a * 0.18))
      c.fillEllipse(in: CGRect(x: p.x - s * 2.6, y: p.y - s * 2.6, width: s * 5.2, height: s * 5.2))
      c.setAlpha(clamp(SA * a))
    }
    c.fill(CGRect(x: p.x - s / 2, y: p.y - s / 2, width: s, height: s))
  }
  c.restoreGState()
}

// Logo: una pequeña galaxia de colores en un cuadrado oscuro
func orbLogo(_ c: CGContext, _ center: CGPoint, _ size: CGFloat, _ a: CGFloat, _ t: CGFloat) {
  guard a > 0.001 else { return }
  c.saveGState()
  alpha(c, a)
  let r = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
  shadow(c, 14, 40, 0.6)
  fill(c, rr(r, size * 0.24), rgb(0x0B0D12))
  c.setShadow(offset: .zero, blur: 0, color: nil)
  stroke(c, rr(r.insetBy(dx: 0.75, dy: 0.75), size * 0.24), rgb(0xFFFFFF, 0.16), 1.5)
  c.addPath(rr(r, size * 0.24))
  c.clip()
  for i in 0..<160 {
    let p = vaultShapes[0][i * 7]
    let th = Double(t) * 0.5
    let x = p.x * cos(th) + p.z * sin(th)
    let z = -p.x * sin(th) + p.z * cos(th)
    let q = CGPoint(x: center.x + CGFloat(x) * size * 0.38, y: center.y + CGFloat(z * 0.55 + p.y) * size * 0.38)
    c.setFillColor(rgb(PAL[vaultCl[i * 7]]))
    let s: CGFloat = size * 0.03
    c.fill(CGRect(x: q.x - s / 2, y: q.y - s / 2, width: s, height: s))
  }
  fill(c, circle(center, size * 0.06), rgb(0xE8FBFF))
  c.restoreGState()
}

// Marco de la app: barra lateral con la sección elegida en una píldora blanca
let appRect = CGRect(x: 110, y: 46, width: 1060, height: 556)
func appFrame(_ c: CGContext, _ a: CGFloat, _ dy: CGFloat, selected: String, legend: CGFloat, t: CGFloat) {
  guard a > 0.001 else { return }
  let r = appRect.offsetBy(dx: 0, dy: dy)
  c.saveGState()
  alpha(c, a)
  shadow(c, 24, 60, 0.6)
  fill(c, rr(r, 16), rgb(0x050506))
  c.setShadow(offset: .zero, blur: 0, color: nil)
  stroke(c, rr(r.insetBy(dx: 0.5, dy: 0.5), 16), rgb(0xFFFFFF, 0.1), 1)
  let side = CGRect(x: r.minX + 12, y: r.minY + 12, width: 186, height: r.height - 24)
  fill(c, rr(side, 12), rgb(0x0E0F12))
  stroke(c, rr(side.insetBy(dx: 0.5, dy: 0.5), 12), rgb(0xFFFFFF, 0.07), 1)
  text(c, "Cerebro", side.minX + 16, side.minY + 30, 16, .bold, rgb(INK))
  text(c, "Tu universo", side.minX + 16, side.minY + 47, 11, .regular, rgb(MUTE))
  let items = ["Inicio", "Notas", "Universo", "A medida", "Conexiones", "IA", "Diario", "Hoy", "Buscar"]
  for (k, it) in items.enumerated() {
    let y = side.minY + 76 + CGFloat(k) * 25
    if it == selected {
      fill(c, rr(CGRect(x: side.minX + 8, y: y - 16, width: side.width - 16, height: 23), 11.5), rgb(0xF4F4F5))
      text(c, it, side.minX + 22, y, 12.5, .semibold, rgb(0x0A0A0A))
    } else {
      text(c, it, side.minX + 22, y, 12.5, .regular, rgb(0xC9CDD4))
    }
  }
  // carpetas: Vault o Ordenador
  let y0 = side.minY + 322
  text(c, "Carpetas", side.minX + 16, y0, 10.5, .medium, rgb(MUTE))
  if legend < 1 {
    alpha(c, a * (1 - legend))
    for (k, f) in vaultFolders.enumerated() {
      let y = y0 + 22 + CGFloat(k) * 20
      fill(c, circle(CGPoint(x: side.minX + 21, y: y - 4), 3.5), rgb(PAL[k]))
      text(c, f, side.minX + 32, y, 11.5, .regular, rgb(0xC9CDD4))
      text(c, "\(vaultCounts[k])", side.maxX - 14, y, 10.5, .regular, rgb(MUTE), align: 1)
    }
  }
  if legend > 0 {
    alpha(c, a * legend)
    for (k, f) in pcFolders.enumerated() {
      let y = y0 + 22 + CGFloat(k) * 20
      fill(c, circle(CGPoint(x: side.minX + 21, y: y - 4), 3.5), rgb(PAL[k]))
      text(c, f, side.minX + 32, y, 11.5, .regular, rgb(0xC9CDD4))
      text(c, pcCounts[k], side.maxX - 14, y, 10.5, .regular, rgb(MUTE), align: 1)
    }
  }
  c.restoreGState()
}
var mainArea: CGRect { CGRect(x: appRect.minX + 210, y: appRect.minY + 8, width: appRect.width - 218, height: appRect.height - 16) }

func segToggle(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ on: CGFloat) {
  let w1 = textWidth("Vault", 12, .medium) + 22
  let w2 = textWidth("Ordenador", 12, .medium) + 22
  let r = CGRect(x: x, y: y, width: w1 + w2 + 6, height: 28)
  fill(c, rr(r, 14), rgb(0x16181C))
  stroke(c, rr(r.insetBy(dx: 0.5, dy: 0.5), 14), rgb(0xFFFFFF, 0.1), 1)
  let k = eio(on)
  let sel = CGRect(x: lerp(x + 3, x + 3 + w1, k), y: y + 3, width: lerp(w1, w2, k), height: 22)
  fill(c, rr(sel, 11), rgb(0xF4F4F5))
  text(c, "Vault", x + 3 + w1 / 2, y + 18, 12, .medium, k < 0.5 ? rgb(0x0A0A0A) : rgb(0xC9CDD4), align: 0)
  text(c, "Ordenador", x + 3 + w1 + w2 / 2, y + 18, 12, .medium, k >= 0.5 ? rgb(0x0A0A0A) : rgb(0xC9CDD4), align: 0)
}
var ordenadorButton: CGPoint {
  let w1 = textWidth("Vault", 12, .medium) + 22
  let w2 = textWidth("Ordenador", 12, .medium) + 22
  return CGPoint(x: mainArea.minX + 16 + 3 + w1 + w2 / 2, y: mainArea.minY + 16 + 14)
}

func card(_ c: CGContext, _ r: CGRect, _ a: CGFloat, _ dy: CGFloat) {
  c.saveGState()
  alpha(c, a)
  let q = r.offsetBy(dx: 0, dy: dy)
  shadow(c, 20, 50, 0.55)
  fill(c, rr(q, 16), rgb(0x0F1115))
  c.setShadow(offset: .zero, blur: 0, color: nil)
  stroke(c, rr(q.insetBy(dx: 0.5, dy: 0.5), 16), rgb(0xFFFFFF, 0.09), 1)
  c.restoreGState()
}

func usbStick(_ c: CGContext, _ center: CGPoint, _ a: CGFloat) {
  c.saveGState()
  alpha(c, a)
  let body = CGRect(x: center.x - 60, y: center.y - 105, width: 120, height: 190)
  shadow(c, 18, 40, 0.6)
  fill(c, rr(body, 22), rgb(0x1B1F27))
  c.setShadow(offset: .zero, blur: 0, color: nil)
  stroke(c, rr(body.insetBy(dx: 0.75, dy: 0.75), 22), rgb(ACC, 0.5), 1.5)
  let plug = CGRect(x: center.x - 34, y: body.minY - 46, width: 68, height: 50)
  fill(c, rr(plug, 6), rgb(0xA9B1BD))
  c.setFillColor(rgb(0x5D6672))
  c.fill(CGRect(x: plug.minX + 14, y: plug.minY + 12, width: 12, height: 10))
  c.fill(CGRect(x: plug.maxX - 26, y: plug.minY + 12, width: 12, height: 10))
  text(c, "USB", center.x, center.y + 2, 26, .bold, rgb(INK), align: 0, tracking: 1)
  text(c, "exFAT", center.x, center.y + 30, 14, .medium, rgb(ACC), align: 0)
  text(c, "Notas + Obsidian", center.x, center.y + 52, 11, .regular, rgb(MUTE), align: 0)
  c.restoreGState()
}

func osCard(_ c: CGContext, _ r: CGRect, _ name: String, _ status: String, _ ok: Bool, _ a: CGFloat, _ t: CGFloat) {
  guard a > 0.001 else { return }
  card(c, r, eo(a), (1 - eo(a)) * 16)
  c.saveGState()
  alpha(c, eo(a))
  c.translateBy(x: 0, y: (1 - eo(a)) * 16)
  // portátil esquemático
  let scr = CGRect(x: r.minX + 22, y: r.minY + 20, width: 84, height: 54)
  stroke(c, rr(scr, 6), rgb(0xC9CDD4, 0.8), 2)
  fill(c, rr(scr.insetBy(dx: 6, dy: 6), 3), rgb(ok ? ACC : 0x4DABF7, 0.22))
  fill(c, rr(CGRect(x: scr.minX - 10, y: scr.maxY + 2, width: scr.width + 20, height: 6), 3), rgb(0xC9CDD4, 0.8))
  text(c, name, r.minX + 126, r.minY + 44, 22, .bold, rgb(INK), tracking: -0.4)
  iconDraw(c, ok ? .check : .dot, CGPoint(x: r.minX + 134, y: r.minY + 67), 7, ok ? ACC : AMBER, t)
  text(c, status, r.minX + 147, r.minY + 72, 13.5, .medium, ok ? rgb(ACC) : rgb(AMBER))
  c.restoreGState()
}

// MARK: - Escenas de Cerebro

enum Sfx { case click, whoosh, softWhoosh, pop, chime, key, keyUp, riser }

struct Scene {
  var dur: CGFloat
  var sfx: [(CGFloat, Sfx)]
  var content: (CGContext, CGFloat) -> Void
  var overlay: (CGContext, CGFloat) -> Void
}
func press(_ t: CGFloat, _ at: CGFloat) -> CGFloat {
  if t < at || t > at + 0.22 { return 0 }
  return sin(.pi * (t - at) / 0.22)
}
func appear(_ t: CGFloat, _ d: CGFloat) -> (CGFloat, CGFloat) {
  let u = eo(prog(t, d, 0.55))
  return (u, (1 - u) * 24)
}

var scenes: [Scene] = []

// 1. Intro
scenes.append(
  Scene(
    dur: 4.8, sfx: [(0.0, .riser), (0.3, .pop), (0.75, .softWhoosh), (1.15, .softWhoosh)],
    content: { c, t in
      drawUniverse(c, Universe(center: CGPoint(x: 640, y: 380), scale: 560, yaw: Double(t) * 0.18, pitch: 1.18, alpha: 0.32 * eo(prog(t, 0, 1.5))))
      let la = back(prog(t, 0.25, 0.7))
      let hw = textWidth("Obsidian portable + Cerebro", 30, .bold, tracking: -0.6)
      let lx = 640 - (hw + 66) / 2
      orbLogo(c, CGPoint(x: lx + 24, y: 190), 54 * (0.6 + 0.4 * la), clamp(prog(t, 0.25, 0.3)), t)
      c.saveGState()
      alpha(c, eo(prog(t, 0.4, 0.5)))
      text(c, "Obsidian portable + Cerebro", lx + 66, 201, 30, .bold, rgb(INK), tracking: -0.6)
      c.restoreGState()
      let a1 = eo(prog(t, 0.75, 0.7))
      c.saveGState()
      alpha(c, a1)
      text(c, "Tus notas.", 640, 352 + (1 - a1) * 30, 104, .bold, rgb(INK), align: 0, tracking: -4.5)
      c.restoreGState()
      let a2 = eo(prog(t, 1.15, 0.7))
      c.saveGState()
      alpha(c, a2)
      text(c, "En un universo.", 640, 460 + (1 - a2) * 30, 104, .bold, rgb(ACC), align: 0, tracking: -4.5)
      c.restoreGState()
      c.saveGState()
      alpha(c, eo(prog(t, 1.7, 0.6)))
      text(c, "Un sistema de notas local que se abre desde un USB, sin instalar nada.", 640, 532, 21, .regular, rgb(0xB4BDC9), align: 0)
      c.restoreGState()
    }, overlay: { _, _ in }))

// 2. USB en tres sistemas
scenes.append(
  Scene(
    dur: 6.0, sfx: [(0.4, .pop), (0.6, .softWhoosh), (1.3, .pop), (1.7, .pop), (2.1, .pop), (3.6, .chime)],
    content: { c, t in
      let (ua, ud) = appear(t, 0.1)
      c.saveGState()
      c.translateBy(x: 0, y: ud)
      usbStick(c, CGPoint(x: 330, y: 340), ua)
      c.restoreGState()
      let cards: [(String, String, Bool)] = [("Linux", "Probado", true), ("Windows", "Preparado", false), ("macOS", "Preparado", false)]
      for (k, cd) in cards.enumerated() {
        let r = CGRect(x: 640, y: 150 + CGFloat(k) * 128, width: 330, height: 100)
        let a = prog(t, 1.3 + CGFloat(k) * 0.4, 0.5)
        // flujo de datos del USB a cada equipo
        if a > 0 {
          let from = CGPoint(x: 395, y: 340)
          let to = CGPoint(x: r.minX - 8, y: r.midY)
          c.saveGState()
          alpha(c, a * 0.5)
          c.setStrokeColor(rgb(ACC))
          c.setLineWidth(1.5)
          c.setLineDash(phase: -t * 40, lengths: [6, 7])
          c.move(to: from)
          c.addCurve(to: to, control1: CGPoint(x: from.x + 120, y: from.y), control2: CGPoint(x: to.x - 120, y: to.y))
          c.strokePath()
          c.restoreGState()
        }
        osCard(c, r, cd.0, cd.1, cd.2, a, t)
      }
      chip(c, "La configuración viaja en el USB. No deja rastro en el equipo.", 640, 580, .check, ACC, prog(t, 3.6, 0.45), t)
    },
    overlay: { c, t in stepPill(c, 1, "Ábrelo desde un USB en Linux, Windows y macOS", t, prog(t, 0.4, 0.5)) }))

// 3. Universo de notas
let u3 = { (t: CGFloat) -> Universe in Universe(center: CGPoint(x: mainArea.midX, y: mainArea.midY + 10), scale: 235, yaw: 0.6 + Double(t) * 0.16) }
let hoverIdx = 66
let hoverAt: CGFloat = 2.7
let m3: [Move] = [Move(to: screenPos(u3(hoverAt), hoverIdx), t0: 1.0, t1: hoverAt, bend: 0.2)]
let s3start = CGPoint(x: 1080, y: 560)
scenes.append(
  Scene(
    dur: 6.5, sfx: [(0.4, .pop), (0.2, .softWhoosh), (hoverAt, .pop), (4.0, .pop)],
    content: { c, t in
      let (a, d) = appear(t, 0)
      appFrame(c, a, d, selected: "Universo", legend: 0, t: t)
      c.saveGState()
      c.addPath(rr(mainArea.offsetBy(dx: 0, dy: d), 10))
      c.clip()
      c.translateBy(x: 0, y: d)
      drawUniverse(c, Universe(center: u3(t).center, scale: 235 * (0.85 + 0.15 * eo(prog(t, 0, 1.2))), yaw: u3(t).yaw, alpha: a))
      alpha(c, a)
      segToggle(c, mainArea.minX + 16, mainArea.minY + 16, 0)
      text(c, "39 notas · 183 enlaces", mainArea.maxX - 16, mainArea.maxY - 14, 11.5, .regular, rgb(MUTE), align: 1)
      c.restoreGState()
      let hp = screenPos(u3(t), hoverIdx)
      let hv = prog(t, hoverAt, 0.25)
      if hv > 0 {
        ping(c, hp, prog(t, hoverAt, 0.8), 0xFFFFFF)
        chip(c, "Plan de estudio.md · Estudios", hp.x + 120, hp.y - 26, .dot, PAL[1], hv, t, size: 13)
      }
      chip(c, "12.000 partículas · 3,8 ms por fotograma", mainArea.midX, mainArea.maxY - 48, .check, ACC, prog(t, 4.0, 0.45), t, size: 14)
      cursor(c, cursorPos(s3start, m3, t), a: eo(prog(t, 0.8, 0.3)))
      trail(c, s3start, m3, t)
    },
    overlay: { c, t in stepPill(c, 2, "Tus notas, como un universo 3D", t, prog(t, 0.4, 0.5)) }))

// 4. Formas
let shapeSeq = [0, 1, 2, 3, 4]
let shapeTimes: [CGFloat] = [1.1, 2.3, 3.5, 4.7]
scenes.append(
  Scene(
    dur: 6.6, sfx: [(0.4, .pop), (1.1, .softWhoosh), (2.3, .softWhoosh), (3.5, .softWhoosh), (4.7, .softWhoosh), (1.5, .pop), (2.7, .pop), (3.9, .pop), (5.1, .pop)],
    content: { c, t in
      var a = 0
      var b = 0
      var m: CGFloat = 0
      for (k, st) in shapeTimes.enumerated() where t >= st {
        a = shapeSeq[k]
        b = shapeSeq[k + 1]
        m = prog(t, st, 0.8)
      }
      if t < shapeTimes[0] { a = 0; b = 0 }
      drawUniverse(c, Universe(center: CGPoint(x: 640, y: 365), scale: 235, yaw: Double(t) * 0.35, pitch: 1.12, shapeA: a, shapeB: b, morph: m, linkAlpha: 0, alpha: eo(prog(t, 0, 0.6))))
      let cur = m > 0.5 ? b : a
      // nombre de la forma y contador
      let name = SHAPES[cur]
      c.saveGState()
      alpha(c, eo(prog(t, 0.3, 0.4)))
      text(c, name, 640, 96, 40, .bold, rgb(INK), align: 0, tracking: -1)
      let realNum = [2, 11, 9, 5, 10][cur]  // orden de SHAPES en cerebro/main.js
      text(c, "Forma \(realNum) de 13", 640, 124, 15, .medium, rgb(ACC), align: 0)
      for k in 0..<13 {
        let x = 640 - 6 * 18 + CGFloat(k) * 18
        let on = k == realNum - 1
        fill(c, circle(CGPoint(x: x, y: 150), on ? 4.5 : 3), on ? rgb(ACC) : rgb(0xFFFFFF, 0.25))
      }
      c.restoreGState()
    },
    overlay: { c, t in stepPill(c, 3, "13 formas de galaxia y figuras", t, prog(t, 0.4, 0.5)) }))

// 5. Modo Ordenador
let m5: [Move] = [Move(to: CGPoint(x: ordenadorButton.x + 4, y: ordenadorButton.y + 4), t0: 0.6, t1: 1.5, bend: 0.2), Move(to: CGPoint(x: 1060, y: 500), t0: 2.6, t1: 4.0, bend: -0.15)]
let s5start = CGPoint(x: 1000, y: 520)
scenes.append(
  Scene(
    dur: 6.6, sfx: [(0.4, .pop), (1.6, .click), (1.7, .whoosh), (3.1, .chime), (3.8, .pop)],
    content: { c, t in
      let (a, d) = appear(t, 0)
      let pc = prog(t, 1.7, 0.9)
      appFrame(c, a, d, selected: "Universo", legend: prog(t, 1.8, 0.5), t: t)
      c.saveGState()
      c.addPath(rr(mainArea.offsetBy(dx: 0, dy: d), 10))
      c.clip()
      c.translateBy(x: 0, y: d)
      drawUniverse(c, Universe(center: CGPoint(x: mainArea.midX, y: mainArea.midY + 10), scale: 235 + 25 * eo(pc), yaw: 1.4 + Double(t) * 0.16, pc: pc, alpha: a))
      alpha(c, a)
      segToggle(c, mainArea.minX + 16, mainArea.minY + 16, prog(t, 1.6, 0.25))
      if pc < 0.5 {
        text(c, "39 notas · 183 enlaces", mainArea.maxX - 16, mainArea.maxY - 14, 11.5, .regular, rgb(MUTE), align: 1)
      } else {
        let k = eo(prog(t, 1.9, 1.2))
        let files = Int(21559 * k)
        let dirs = Int(4708 * k)
        let fmt = NumberFormatter()
        fmt.numberStyle = .decimal
        fmt.locale = Locale(identifier: "es_ES")
        let fs = fmt.string(from: NSNumber(value: files)) ?? "\(files)"
        let ds = fmt.string(from: NSNumber(value: dirs)) ?? "\(dirs)"
        text(c, "\(fs) archivos · \(ds) carpetas · \(k >= 1 ? "71 ms" : "explorando…")", mainArea.maxX - 16, mainArea.maxY - 14, 11.5, .medium, rgb(0xC9CDD4), align: 1)
      }
      c.restoreGState()
      ping(c, ordenadorButton, prog(t, 1.6, 0.8))
      chip(c, "Solo nombres y carpetas: no lee el contenido de ningún archivo", mainArea.midX, mainArea.maxY - 50, .check, ACC, prog(t, 3.8, 0.45), t, size: 14)
      cursor(c, cursorPos(s5start, m5, t), press: press(t, 1.6), a: eo(prog(t, 0.4, 0.3)))
      trail(c, s5start, m5, t)
    },
    overlay: { c, t in stepPill(c, 4, "O todos los archivos de tu ordenador", t, prog(t, 0.4, 0.5)) }))

// 6. Diario y asistente
scenes.append(
  Scene(
    dur: 6.6, sfx: [(0.4, .pop), (0.2, .softWhoosh), (1.6, .click), (2.2, .click), (2.8, .click), (3.4, .key), (4.4, .pop)],
    content: { c, t in
      let (a1, d1) = appear(t, 0)
      let (a2, d2) = appear(t, 0.18)
      let L = CGRect(x: 110, y: 90, width: 560, height: 470)
      let R = CGRect(x: 700, y: 90, width: 470, height: 470)
      card(c, L, a1, d1)
      card(c, R, a2, d2)
      c.saveGState()
      alpha(c, a1)
      c.translateBy(x: 0, y: d1)
      text(c, "Hoy · jueves", L.minX + 30, L.minY + 40, 13, .medium, rgb(MUTE))
      text(c, "Diario", L.minX + 30, L.minY + 84, 40, .bold, rgb(INK), tracking: -1.2)
      text(c, "¿Cómo describirías tu día?", L.minX + 30, L.minY + 130, 15, .semibold, rgb(INK))
      let mood = eio(prog(t, 0.8, 1.2))
      let col = blend(0xFF6B6B, 0x69DB7C, mood)
      let mc = CGColor(srgbRed: col.0, green: col.1, blue: col.2, alpha: 1)
      let orb = CGPoint(x: L.minX + 80, y: L.minY + 205)
      stroke(c, circle(orb, 40), rgb(0xFFFFFF, 0.12), 1.5)
      fill(c, circle(orb, 22 + 3 * sin(t * 3)), mc)
      let bar = CGRect(x: L.minX + 150, y: L.minY + 195, width: 370, height: 20)
      fill(c, rr(bar, 10), rgb(0x2A2D33))
      let kx = bar.minX + 10 + (bar.width - 20) * (0.12 + 0.76 * mood)
      fill(c, circle(CGPoint(x: kx, y: bar.midY), 10), mc)
      text(c, "Un día pesado", bar.minX, bar.maxY + 20, 11.5, .regular, rgb(MUTE))
      text(c, "Un día brillante", bar.maxX, bar.maxY + 20, 11.5, .regular, rgb(MUTE), align: 1)
      text(c, "¿Qué describe mejor este sentimiento?", L.minX + 30, L.minY + 290, 15, .semibold, rgb(INK))
      let emos = ["Agradecido", "En calma", "Centrado", "Motivado", "Feliz", "Cansado"]
      let picks: [Int: CGFloat] = [1: 1.6, 3: 2.2, 4: 2.8]
      var x = L.minX + 30
      var y = L.minY + 312
      for (k, e) in emos.enumerated() {
        let w = textWidth(e, 13, .medium) + 26
        if x + w > L.maxX - 30 { x = L.minX + 30; y += 40 }
        let on = picks[k].map { prog(t, $0, 0.15) } ?? 0
        let r = CGRect(x: x, y: y, width: w, height: 30)
        fill(c, rr(r, 15), rgb(0x22252B))
        if on > 0 {
          alpha(c, a1 * on)
          fill(c, rr(r, 15), rgb(0xF4F4F5))
          alpha(c, a1)
        }
        text(c, e, r.midX, r.midY + 4.5, 13, .medium, on > 0.5 ? rgb(0x0A0A0A) : rgb(0xC9CDD4), align: 0)
        x += w + 10
      }
      text(c, "Se guarda en Diario/2026-12-11.md", L.minX + 30, L.maxY - 28, 12, .regular, rgb(MUTE))
      c.restoreGState()
      // asistente
      c.saveGState()
      alpha(c, a2)
      c.translateBy(x: 0, y: d2)
      text(c, "IA", R.minX + 30, R.minY + 40, 13, .medium, rgb(MUTE))
      text(c, "Asistente local", R.minX + 30, R.minY + 84, 34, .bold, rgb(INK), tracking: -1)
      let q = "¿Qué tengo hoy?"
      let qs = typed(q, prog(t, 3.0, 0.9))
      if !qs.isEmpty {
        let w = textWidth(q, 15, .medium) + 32
        let r = CGRect(x: R.maxX - 30 - w, y: R.minY + 140, width: w, height: 40)
        fill(c, rr(r, 20), rgb(0xF4F4F5))
        text(c, qs, r.minX + 16, r.midY + 5, 15, .medium, rgb(0x0A0A0A))
      }
      let ans = prog(t, 4.4, 0.5)
      if ans > 0 {
        alpha(c, a2 * eo(ans))
        let r = CGRect(x: R.minX + 30, y: R.minY + 200 + (1 - eo(ans)) * 10, width: 380, height: 92)
        fill(c, rr(r, 18), rgb(0x1C1F25))
        stroke(c, rr(r.insetBy(dx: 0.5, dy: 0.5), 18), rgb(0xFFFFFF, 0.08), 1)
        text(c, "Hoy tienes 3 tareas:", r.minX + 18, r.minY + 30, 15, .semibold, rgb(INK))
        text(c, "· Revisar los apuntes", r.minX + 18, r.minY + 54, 13.5, .regular, rgb(0xC9CDD4))
        text(c, "· Copiar el vault al USB   · Escribir el informe", r.minX + 18, r.minY + 76, 13.5, .regular, rgb(0xC9CDD4))
        alpha(c, a2)
      }
      c.restoreGState()
      chip(c, "Modelo local, sin API: busca y crea notas", R.midX, R.maxY - 46, .check, ACC, prog(t, 5.0, 0.45), t, size: 13.5)
    },
    overlay: { c, t in stepPill(c, 5, "Diario y asistente local, sin API", t, prog(t, 0.4, 0.5)) }))

// 7. Agentes de IA
scenes.append(
  Scene(
    dur: 6.6, sfx: [(0.4, .pop), (0.2, .softWhoosh), (0.9, .key), (2.6, .pop), (3.2, .pop), (3.9, .chime)],
    content: { c, t in
      let (a1, d1) = appear(t, 0)
      let (a2, d2) = appear(t, 0.18)
      let L = CGRect(x: 110, y: 110, width: 560, height: 420)
      let R = CGRect(x: 700, y: 110, width: 470, height: 420)
      card(c, L, a1, d1)
      card(c, R, a2, d2)
      c.saveGState()
      alpha(c, a1)
      c.translateBy(x: 0, y: d1)
      for (k, col) in [RED, 0xFEBC2E, 0x28C840].enumerated() { fill(c, circle(CGPoint(x: L.minX + 24 + CGFloat(k) * 18, y: L.minY + 22), 5.5), rgb(col)) }
      text(c, "Terminal · Claude Code", L.midX, L.minY + 27, 12.5, .medium, rgb(MUTE), align: 0)
      let cmd = "documenta cómo preparé el USB"
      mono(c, "> " + typed(cmd, prog(t, 0.9, 1.3)), L.minX + 26, L.minY + 80, 15, rgb(INK), w: .medium)
      if prog(t, 2.0, 0.3) > 0 { mono(c, "Leyendo las reglas de CLAUDE.md…", L.minX + 26, L.minY + 116, 13.5, rgb(MUTE)) }
      if t > 2.6 { mono(c, "✓ Nota creada: Proyectos/USB portable.md", L.minX + 26, L.minY + 150, 13.5, rgb(ACC)) }
      if t > 3.2 { mono(c, "✓ Enlace añadido en Inicio.md", L.minX + 26, L.minY + 178, 13.5, rgb(ACC)) }
      if t > 3.6 { mono(c, "✓ Sin datos privados ni secretos", L.minX + 26, L.minY + 206, 13.5, rgb(ACC)) }
      let rules = ["Una carpeta por tema", "Si la nota existe, se actualiza", "Todo se enlaza desde Inicio.md"]
      for (k, r) in rules.enumerated() {
        let ap = prog(t, 4.2 + CGFloat(k) * 0.2, 0.4)
        if ap > 0 {
          alpha(c, a1 * ap)
          iconDraw(c, .check, CGPoint(x: L.minX + 36, y: L.minY + 280 + CGFloat(k) * 34), 8, ACC, t)
          text(c, r, L.minX + 54, L.minY + 285 + CGFloat(k) * 34, 15, .medium, rgb(INK))
          alpha(c, a1)
        }
      }
      c.restoreGState()
      c.saveGState()
      alpha(c, a2)
      c.translateBy(x: 0, y: d2)
      text(c, "Inicio.md", R.minX + 30, R.minY + 50, 26, .bold, rgb(INK), tracking: -0.6)
      text(c, "Índice del vault", R.minX + 30, R.minY + 74, 13, .regular, rgb(MUTE))
      var y = R.minY + 116
      let sections: [(String, [String])] = [("Proyectos", ["[[Homelab]]", "[[USB portable]]"]), ("Estudios", ["[[Plan de estudio]]"]), ("Informes", ["[[Sistema de notas portable]]"])]
      for (name, items) in sections {
        text(c, name, R.minX + 30, y, 16, .semibold, rgb(INK))
        y += 28
        for it in items {
          let isNew = it == "[[USB portable]]"
          let ap: CGFloat = isNew ? prog(t, 3.2, 0.45) : 1
          if ap > 0 {
            alpha(c, a2 * ap)
            if isNew {
              let gl = eo(ap) * (1 - prog(t, 5.0, 1.0) * 0.6)
              alpha(c, a2 * gl * 0.9)
              fill(c, rr(CGRect(x: R.minX + 22, y: y - 18, width: 230, height: 26), 8), rgb(ACC, 0.22))
              alpha(c, a2 * ap)
            }
            text(c, "–  ", R.minX + 36, y, 14.5, .regular, rgb(MUTE))
            text(c, it, R.minX + 56 + (isNew ? (1 - eo(ap)) * 16 : 0), y, 14.5, .medium, isNew ? rgb(ACC) : rgb(0x8EC5FF))
            alpha(c, a2)
            y += 26
          }
        }
        y += 10
      }
      c.restoreGState()
    },
    overlay: { c, t in stepPill(c, 6, "Los agentes de IA escriben y ordenan tus notas", t, prog(t, 0.4, 0.5)) }))

// 8. Privacidad
scenes.append(
  Scene(
    dur: 5.8, sfx: [(0.4, .pop), (0.2, .softWhoosh), (0.8, .key), (3.0, .chime), (3.5, .pop)],
    content: { c, t in
      let (a, d) = appear(t, 0)
      let R = CGRect(x: 260, y: 110, width: 760, height: 330)
      card(c, R, a, d)
      c.saveGState()
      alpha(c, a)
      c.translateBy(x: 0, y: d)
      for (k, col) in [RED, 0xFEBC2E, 0x28C840].enumerated() { fill(c, circle(CGPoint(x: R.minX + 24 + CGFloat(k) * 18, y: R.minY + 22), 5.5), rgb(col)) }
      text(c, "Terminal", R.midX, R.minY + 27, 12.5, .medium, rgb(MUTE), align: 0)
      mono(c, "$ " + typed("./buscar-datos-privados.sh ~/Notas", prog(t, 0.8, 1.0)), R.minX + 28, R.minY + 80, 16, rgb(INK), w: .medium)
      let scan = prog(t, 1.9, 1.0)
      if scan > 0 {
        let checks = ["correos", "IP", "dominios", "usuario y nombre", "tokens y claves"]
        var x = R.minX + 28
        for (k, ch) in checks.enumerated() {
          let on = prog(t, 1.9 + CGFloat(k) * 0.2, 0.2)
          let w = textWidth(ch, 13, .medium) + 34
          if on > 0 {
            alpha(c, a * on)
            let r = CGRect(x: x, y: R.minY + 110, width: w, height: 28)
            fill(c, rr(r, 14), rgb(0x1C1F25))
            iconDraw(c, .check, CGPoint(x: r.minX + 14, y: r.midY), 6, ACC, t)
            text(c, ch, r.minX + 26, r.midY + 4.5, 13, .medium, rgb(0xC9CDD4))
            alpha(c, a)
          }
          x += w + 8
        }
        fill(c, rr(CGRect(x: R.minX + 28, y: R.minY + 160, width: R.width - 56, height: 6), 3), rgb(0x22252B))
        fill(c, rr(CGRect(x: R.minX + 28, y: R.minY + 160, width: (R.width - 56) * scan, height: 6), 3), rgb(ACC))
      }
      let res = prog(t, 3.0, 0.5)
      if res > 0 {
        let s = back(res)
        alpha(c, a * clamp(res * 1.6))
        iconDraw(c, .check, CGPoint(x: R.minX + 62, y: R.minY + 240), 26 * (0.7 + 0.3 * s), ACC, t)
        text(c, "0 coincidencias", R.minX + 104, R.minY + 236, 34, .bold, rgb(INK), tracking: -1)
        text(c, "Listo para enseñar o copiar el vault", R.minX + 104, R.minY + 264, 15, .regular, rgb(0xA4AEBB))
      }
      c.restoreGState()
      let marks = ["correo@ejemplo.com", "192.168.0.X", "midominio.example"]
      var total: CGFloat = 0
      var ws: [CGFloat] = []
      for m in marks {
        let w = textWidth(m, 14, .medium) + 30
        ws.append(w)
        total += w + 12
      }
      var x = 640 - (total - 12) / 2
      for (k, m) in marks.enumerated() {
        chip(c, m, x + ws[k] / 2, 492, .none, ACC, prog(t, 3.5 + CGFloat(k) * 0.15, 0.4), t, size: 14)
        x += ws[k] + 12
      }
      c.saveGState()
      alpha(c, prog(t, 3.6, 0.5))
      text(c, "Los datos reales se cambian por marcadores fijos", 640, 540, 14, .regular, rgb(MUTE), align: 0)
      c.restoreGState()
    },
    overlay: { c, t in stepPill(c, 7, "Sin datos privados en el vault", t, prog(t, 0.4, 0.5)) }))

// 9. Cierre
scenes.append(
  Scene(
    dur: 6.4, sfx: [(0.1, .softWhoosh), (0.45, .pop), (1.2, .chime)],
    content: { c, t in
      drawUniverse(c, Universe(center: CGPoint(x: 640, y: 360), scale: 600, yaw: 2.0 + Double(t) * 0.15, pitch: 1.2, linkAlpha: 0, alpha: 0.28 * eo(prog(t, 0, 1.0))))
      let la = back(prog(t, 0.3, 0.7))
      orbLogo(c, CGPoint(x: 640, y: 210), 96 * (0.6 + 0.4 * la), clamp(prog(t, 0.3, 0.3)), t)
      let a1 = eo(prog(t, 0.55, 0.6))
      c.saveGState()
      alpha(c, a1)
      text(c, "Obsidian portable + Cerebro", 640, 345 + (1 - a1) * 24, 60, .bold, rgb(INK), align: 0, tracking: -2.4)
      c.restoreGState()
      let a2 = eo(prog(t, 0.85, 0.6))
      c.saveGState()
      alpha(c, a2)
      let w1 = textWidth("Tus notas. ", 32, .semibold, tracking: -0.8)
      let w2 = textWidth("En un universo.", 32, .semibold, tracking: -0.8)
      let x0 = 640 - (w1 + w2) / 2
      text(c, "Tus notas. ", x0, 405, 32, .semibold, rgb(0xC9CFD8), tracking: -0.8)
      text(c, "En un universo.", x0 + w1, 405, 32, .semibold, rgb(ACC), tracking: -0.8)
      c.restoreGState()
      let info = ["Linux · Windows · macOS", "Cerebro 4.2", "Sin dependencias", "Código abierto · MIT"]
      var widths: [CGFloat] = []
      var total: CGFloat = 0
      for s in info {
        let w = textWidth(s, 14, .medium) + 30
        widths.append(w)
        total += w + 12
      }
      total -= 12
      var x = 640 - total / 2
      for (i, s) in info.enumerated() {
        chip(c, s, x + widths[i] / 2, 474, .none, ACC, prog(t, 1.2 + CGFloat(i) * 0.12, 0.4), t, size: 14)
        x += widths[i] + 12
      }
    }, overlay: { _, _ in }))


var starts: [CGFloat] = []
var acc: CGFloat = 0
for s in scenes {
  starts.append(acc)
  acc += s.dur
}
let totalDur = acc
let frameCount = Int((totalDur * CGFloat(FPS)).rounded())

// MARK: - Fotograma

func renderFrame(_ c: CGContext, _ T: CGFloat) {
  c.saveGState()
  c.translateBy(x: 0, y: CGFloat(H))
  c.scaleBy(x: 1, y: -1)
  c.scaleBy(x: SC, y: SC)
  SA = 1
  c.setAlpha(1)
  background(c, T)
  var idx = scenes.count - 1
  for i in 0..<scenes.count where T < starts[i] + scenes[i].dur {
    idx = i
    break
  }
  let s = scenes[idx]
  let t = T - starts[idx]
  let fadeOut: CGFloat = idx == scenes.count - 1 ? 1.0 : 0.25
  SA = eo(prog(t, 0, 0.3)) * (1 - prog(t, s.dur - fadeOut, fadeOut))
  c.setAlpha(SA)
  s.content(c, t)
  c.setAlpha(SA)
  s.overlay(c, t)
  c.restoreGState()
}

func makeContext(_ data: UnsafeMutableRawPointer?, _ bpr: Int) -> CGContext {
  CGContext(
    data: data, width: W, height: H, bitsPerComponent: 8, bytesPerRow: bpr,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
}

func saveJPEG(_ T: CGFloat, _ url: URL, quality: CGFloat = 0.85) {
  let c = makeContext(nil, 0)
  c.interpolationQuality = .high
  renderFrame(c, T)
  let img = c.makeImage()!
  let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil)!
  CGImageDestinationAddImage(dest, img, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
  CGImageDestinationFinalize(dest)
}

if args.count > 5 && args[4] == "preview" {
  for (i, s) in args[5].split(separator: ",").enumerated() {
    let T = CGFloat(Double(s)!)
    saveJPEG(T, workDir.appendingPathComponent(String(format: "preview_%02d_%@.jpg", i, String(s))))
  }
  print("total \(totalDur)s, escenas en \(starts)")
  exit(0)
}

// MARK: - Audio

let SR = 48000
let nSamples = frameCount * SR / FPS
var L = [Float](repeating: 0, count: nSamples)
var R = [Float](repeating: 0, count: nSamples)

func midi(_ n: Double) -> Double { 440 * pow(2, (n - 69) / 12) }
var rng: UInt64 = 0x9E3779B97F4A7C15
func noise() -> Float {
  rng ^= rng << 13
  rng ^= rng >> 7
  rng ^= rng << 17
  return Float(Double(rng % 2_000_001) / 1_000_000 - 1)
}

func add(_ buf: [Float], at t: Double, gain: Float, pan: Float = 0, into l: inout [Float], _ r: inout [Float]) {
  let start = Int(t * Double(SR))
  let gl = gain * sqrt(0.5 * (1 - pan))
  let gr = gain * sqrt(0.5 * (1 + pan))
  for i in 0..<buf.count {
    let j = start + i
    if j < 0 || j >= l.count { continue }
    l[j] += buf[i] * gl
    r[j] += buf[i] * gr
  }
}

// Música: pad + arpegio + bajo + pulso suave, Do mayor, 96 BPM
var ML = [Float](repeating: 0, count: nSamples)
var MR = [Float](repeating: 0, count: nSamples)
do {
  let beat = 60.0 / 96.0
  let bar = beat * 4
  let chords: [[Double]] = [[53, 57, 60, 64], [55, 59, 62, 64], [52, 55, 59, 62], [57, 60, 64, 67]]
  let roots: [Double] = [41, 43, 40, 45]
  let total = Double(nSamples) / Double(SR)
  let bars = Int(ceil(total / bar))
  let introEnd = Double(starts[1])
  let outroStart = Double(starts[scenes.count - 1])
  for b in 0..<bars {
    let t0 = Double(b) * bar
    let ch = chords[b % 4]
    // pad
    let padLen = bar + 1.2
    let n = Int(padLen * Double(SR))
    for (vi, note) in ch.enumerated() {
      for (side, det) in [(-1.0, -0.0035), (1.0, 0.0035)] {
        let f = midi(note) * (1 + det)
        var buf = [Float](repeating: 0, count: n)
        var lp: Float = 0
        for i in 0..<n {
          let tt = Double(i) / Double(SR)
          let env = min(1, tt / 0.7) * (tt > bar ? max(0, 1 - (tt - bar) / 1.2) : 1)
          let ph = 2 * Double.pi * f * tt
          let s = sin(ph) + 0.3 * sin(2 * ph + 0.3) + 0.12 * sin(3 * ph)
          lp += 0.12 * (Float(s * env) - lp)
          buf[i] = lp
        }
        add(buf, at: t0, gain: 0.055, pan: Float(side) * (0.25 + 0.1 * Float(vi)), into: &ML, &MR)
      }
    }
    if t0 + 0.01 < introEnd - 1.0 { continue }
    // bajo
    do {
      let n2 = Int(bar * Double(SR))
      var buf = [Float](repeating: 0, count: n2)
      let f = midi(roots[b % 4])
      for i in 0..<n2 {
        let tt = Double(i) / Double(SR)
        let env = min(1, tt / 0.01) * exp(-tt / 1.1)
        buf[i] = Float(env * (sin(2 * .pi * f * tt) + 0.25 * sin(4 * .pi * f * tt)))
      }
      add(buf, at: t0, gain: 0.16, into: &ML, &MR)
    }
    // arpegio en corcheas (se detiene antes del final)
    let pattern = [0, 1, 2, 3, 2, 1, 2, 3]
    for k in 0..<8 {
      let ts = t0 + Double(k) * beat / 2
      if ts > total - 2.2 { break }
      let f = midi(ch[pattern[k]] + 12)
      let n3 = Int(0.6 * Double(SR))
      var buf = [Float](repeating: 0, count: n3)
      for i in 0..<n3 {
        let tt = Double(i) / Double(SR)
        let env = min(1, tt / 0.004) * exp(-tt / 0.16)
        let ph = 2 * Double.pi * f * tt
        buf[i] = Float(env * (sin(ph) + 0.35 * sin(2 * ph) + 0.1 * sin(3 * ph)))
      }
      add(buf, at: ts, gain: ts > outroStart ? 0.045 : 0.06, pan: k % 2 == 0 ? -0.35 : 0.35, into: &ML, &MR)
    }
    // pulso: bombo suave en 1 y 3, tic en contratiempos
    if t0 < outroStart + bar {
      for k in [0, 2] {
        let ts = t0 + Double(k) * beat
        let n4 = Int(0.25 * Double(SR))
        var buf = [Float](repeating: 0, count: n4)
        var ph = 0.0
        for i in 0..<n4 {
          let tt = Double(i) / Double(SR)
          let f = 48 + 90 * exp(-tt / 0.035)
          ph += 2 * .pi * f / Double(SR)
          buf[i] = Float(sin(ph) * exp(-tt / 0.09))
        }
        add(buf, at: ts, gain: 0.2, into: &ML, &MR)
      }
      for k in 0..<4 {
        let ts = t0 + Double(k) * beat + beat / 2
        let n5 = Int(0.05 * Double(SR))
        var buf = [Float](repeating: 0, count: n5)
        var prev: Float = 0
        for i in 0..<n5 {
          let x = noise()
          let tt = Double(i) / Double(SR)
          buf[i] = (x - prev) * Float(exp(-tt / 0.012))
          prev = x
        }
        add(buf, at: ts, gain: 0.025, pan: 0.2, into: &ML, &MR)
      }
    }
  }
  // fundido final de la música
  let fadeLen = Int(2.5 * Double(SR))
  for i in 0..<fadeLen {
    let j = nSamples - fadeLen + i
    let g = Float(1 - Double(i) / Double(fadeLen))
    ML[j] *= g * g
    MR[j] *= g * g
  }
  // entrada suave
  let fin = Int(1.5 * Double(SR))
  for i in 0..<fin {
    let g = Float(Double(i) / Double(fin))
    ML[i] *= g
    MR[i] *= g
  }
}

// Sin narración: el vídeo se explica con los textos en pantalla, la música y los efectos.
let VO = [Float](repeating: 0, count: nSamples)
let voWindows: [(Double, Double)] = []

// Efectos
func sfxBuffer(_ kind: Sfx) -> [Float] {
  func make(_ dur: Double, _ f: (Double, Int) -> Float) -> [Float] {
    let n = Int(dur * Double(SR))
    return (0..<n).map { f(Double($0) / Double(SR), $0) }
  }
  switch kind {
  case .click:
    var prev: Float = 0
    let a = make(0.05) { t, _ in
      let x = noise()
      let hp = x - prev
      prev = x
      return Float(exp(-t / 0.004)) * hp * 0.7 + Float(sin(2 * .pi * 2300 * t) * exp(-t / 0.01)) * 0.5
    }
    var out = a
    let gap = Int(0.075 * Double(SR))
    out += [Float](repeating: 0, count: gap)
    for i in 0..<a.count { out[gap + i - 0] += a[i] * 0.6 }
    return out
  case .whoosh, .softWhoosh:
    let dur = kind == .whoosh ? 0.55 : 0.4
    var low: Float = 0
    var band: Float = 0
    return make(dur) { t, _ in
      let u = t / dur
      let fc = 300 + 2600 * sin(.pi * u)
      let fq = Float(2 * sin(.pi * fc / Double(SR)))
      let x = noise()
      low += fq * band
      let high = x - low - 0.6 * band
      band += fq * high
      let env = Float(pow(sin(.pi * u), 1.6))
      return band * env * 0.9
    }
  case .pop:
    var ph = 0.0
    return make(0.12) { t, _ in
      let f = 520 + 560 * exp(-t / 0.02)
      ph += 2 * .pi * f / Double(SR)
      return Float(sin(ph) * exp(-t / 0.035) * min(1, t / 0.002))
    }
  case .chime:
    return make(1.4) { t, _ in
      let e = min(1, t / 0.003)
      let a = sin(2 * .pi * 1318.5 * t) * exp(-t / 0.5)
      let b = sin(2 * .pi * 1975.5 * t) * exp(-t / 0.35) * (t > 0.09 ? 1 : 0)
      let c = sin(2 * .pi * 2637 * t) * exp(-t / 0.2) * 0.3
      return Float(e * (0.5 * a + 0.4 * b + c * 0.5))
    }
  case .key, .keyUp:
    var lp: Float = 0
    let g: Float = kind == .key ? 1 : 0.55
    return make(0.09) { t, _ in
      lp += 0.25 * (noise() - lp)
      return g * (lp * Float(exp(-t / 0.012)) * 1.4 + Float(sin(2 * .pi * 190 * t) * exp(-t / 0.025)) * 0.6)
    }
  case .riser:
    var low: Float = 0
    var band: Float = 0
    return make(1.3) { t, _ in
      let u = t / 1.3
      let fc = 200 + 3800 * u * u
      let fq = Float(2 * sin(.pi * fc / Double(SR)))
      low += fq * band
      let high = noise() - low - 0.5 * band
      band += fq * high
      return band * Float(u * u * (1 - pow(u, 8))) * 0.6
    }
  }
}
var FL = [Float](repeating: 0, count: nSamples)
var FR = [Float](repeating: 0, count: nSamples)
let sfxGain: [Sfx: Float] = [.click: 0.5, .whoosh: 0.32, .softWhoosh: 0.18, .pop: 0.22, .chime: 0.2, .key: 0.4, .keyUp: 0.35, .riser: 0.3]
var cache: [Sfx: [Float]] = [:]
for (i, s) in scenes.enumerated() {
  for (t, kind) in s.sfx {
    if cache[kind] == nil { cache[kind] = sfxBuffer(kind) }
    add(cache[kind]!, at: Double(starts[i] + t), gain: sfxGain[kind]!, pan: kind == .click ? 0.15 : 0, into: &FL, &FR)
  }
}

// Mezcla con ducking de la música bajo la voz
var duck = [Float](repeating: 0, count: nSamples)
for (a, b) in voWindows {
  let i0 = max(0, Int((a - 0.15) * Double(SR)))
  let i1 = min(nSamples, Int((b + 0.2) * Double(SR)))
  for i in i0..<i1 { duck[i] = 1 }
}
var dg: Float = 0
let coef: Float = 1 - exp(-1 / (0.12 * Float(SR)))
var peak: Float = 0
var mixL = [Float](repeating: 0, count: nSamples)
var mixR = [Float](repeating: 0, count: nSamples)
for i in 0..<nSamples {
  dg += coef * (duck[i] - dg)
  let mg: Float = 0.9 * (1 - 0.5 * dg)
  let l = ML[i] * mg + VO[i] + FL[i]
  let r = MR[i] * mg + VO[i] + FR[i]
  mixL[i] = tanh(1.1 * l) / tanh(1.1)
  mixR[i] = tanh(1.1 * r) / tanh(1.1)
  peak = max(peak, abs(mixL[i]), abs(mixR[i]))
}
let norm: Float = 0.89 / max(peak, 0.01)
let audioURL = workDir.appendingPathComponent("mix.m4a")
try? FileManager.default.removeItem(at: audioURL)
func writeAudio(_ url: URL, _ settings: [String: Any]) {
  let f = try! AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
  let chunk = 48000
  var pos = 0
  let fmt = f.processingFormat
  while pos < nSamples {
    let n = min(chunk, nSamples - pos)
    let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: AVAudioFrameCount(n))!
    buf.frameLength = AVAudioFrameCount(n)
    for k in 0..<n {
      buf.floatChannelData![0][k] = mixL[pos + k] * norm
      buf.floatChannelData![1][k] = mixR[pos + k] * norm
    }
    try! f.write(from: buf)
    pos += n
  }
}
writeAudio(audioURL, [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: SR, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192_000])
print("audio listo: \(Double(nSamples) / Double(SR)) s, pico previo \(peak)")

// MARK: - Vídeo

let videoURL = workDir.appendingPathComponent("video_only.mp4")
try? FileManager.default.removeItem(at: videoURL)
let writer = try! AVAssetWriter(outputURL: videoURL, fileType: .mp4)
let vsettings: [String: Any] = [
  AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
  AVVideoCompressionPropertiesKey: [
    AVVideoAverageBitRateKey: 3_200_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
    AVVideoMaxKeyFrameIntervalKey: 60, AVVideoExpectedSourceFrameRateKey: FPS,
  ],
  AVVideoColorPropertiesKey: [
    AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
    AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
    AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
  ],
]
let input = AVAssetWriterInput(mediaType: .video, outputSettings: vsettings)
input.expectsMediaDataInRealTime = false
let adaptor = AVAssetWriterInputPixelBufferAdaptor(
  assetWriterInput: input,
  sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H,
  ])
writer.add(input)
writer.startWriting()
writer.startSession(atSourceTime: .zero)
for i in 0..<frameCount {
  while !input.isReadyForMoreMediaData { usleep(2000) }
  var pb: CVPixelBuffer?
  CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
  let buf = pb!
  CVPixelBufferLockBaseAddress(buf, [])
  let c = makeContext(CVPixelBufferGetBaseAddress(buf), CVPixelBufferGetBytesPerRow(buf))
  renderFrame(c, CGFloat(i) / CGFloat(FPS))
  CVPixelBufferUnlockBaseAddress(buf, [])
  if !adaptor.append(buf, withPresentationTime: CMTime(value: Int64(i), timescale: CMTimeScale(FPS))) {
    fatalError("fallo al añadir fotograma \(i): \(String(describing: writer.error))")
  }
  if i % 300 == 0 { print("fotograma \(i)/\(frameCount)") }
}
input.markAsFinished()
let sem = DispatchSemaphore(value: 0)
writer.finishWriting { sem.signal() }
sem.wait()
precondition(writer.status == .completed, "escritura de vídeo: \(String(describing: writer.error))")

// MARK: - Mezcla final (passthrough)

let comp = AVMutableComposition()
let va = AVURLAsset(url: videoURL)
let aa = AVURLAsset(url: audioURL)
let vt = va.tracks(withMediaType: .video)[0]
let at = aa.tracks(withMediaType: .audio)[0]
let vdur = va.duration
let cv = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
try! cv.insertTimeRange(CMTimeRange(start: .zero, duration: vdur), of: vt, at: .zero)
let ca = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)!
try! ca.insertTimeRange(CMTimeRange(start: .zero, duration: CMTimeMinimum(vdur, aa.duration)), of: at, at: .zero)
try? FileManager.default.removeItem(at: finalURL)
let ex = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetPassthrough)!
ex.outputURL = finalURL
ex.outputFileType = .mp4
ex.shouldOptimizeForNetworkUse = true
let sem2 = DispatchSemaphore(value: 0)
ex.exportAsynchronously { sem2.signal() }
sem2.wait()
precondition(ex.status == .completed, "exportación: \(String(describing: ex.error))")
saveJPEG(CGFloat(starts[0]) + 3.0, posterURL, quality: 0.8)
print("listo: \(finalURL.path) (\(totalDur) s)")
