/* ZX81KeyboardPicture.swift: The keyboard of the ZX81, drawn
   From App/KeyboardView.swift and App/ZX81Key.swift of zx81-ios
   Copyright (c) 2026 Viktor (GitHub: Viktor318)

   This program is free software; you can redistribute it and/or modify
   it under the terms of the GNU General Public License as published by
   the Free Software Foundation; either version 3 of the License, or
   (at your option) any later version.

   This program is distributed in the hope that it will be useful,
   but WITHOUT ANY WARRANTY; without even the implied warranty of
   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
   GNU General Public License for more details.

   You should have received a copy of the GNU General Public License
   along with this program.  If not, see <https://www.gnu.org/licenses/>.
*/

import CoreText
import Emulator
import UIKit

private extension UIColor {
  convenience init(rgb: UInt32) {
    self.init(red: CGFloat(rgb >> 16 & 0xff) / 255,
              green: CGFloat(rgb >> 8 & 0xff) / 255,
              blue: CGFloat(rgb & 0xff) / 255, alpha: 1)
  }
}

/* The other keyboards are photos in the asset catalogue. This one is drawn when
   it is needed for the first time, with the fonts of the iPad. */
final class ZX81KeyboardPicture {
  static let name = "ZX81 Keyboard"
  static let image = ZX81KeyboardPicture().render()

  /* body: the key itself */
  private struct Place {
    let key: ZX81Key
    let body: CGRect
  }
  private var places: [Place] = []
  private let size = CGSize(width: 2732, height: 963)

  /* The sizes are for a keyboard of the height Keyboard.zx81Height */
  private let scale: CGFloat

  /* Measured on a photo of the machine */
  private let ground = UIColor(rgb: 0x1f1e24)
  private let face = UIColor(rgb: 0xe9e9ec)
  private let ink = UIColor(rgb: 0x24222a)
  private let red = UIColor(rgb: 0xe2231f)
  private let label = UIColor(rgb: 0xd3d9dd)
  private let paper = UIColor(rgb: 0xf4f4f6)

  private init() {
    scale = size.height / Keyboard.zx81Height
    guard let keyboard = Keyboard.keyboard(named: "ZX81") else { return }
    places = ZX81Key.rows.joined().compactMap { key in
      keyboard.shape(of: key.key).map { Place(key: key, body: $0) }
    }
  }

  private func render() -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    format.preferredRange = .standard
    return UIGraphicsImageRenderer(size: size, format: format).image { _ in
      draw()
    }
  }

  // MARK: Texts

  private enum Face: String {
    case light = "HelveticaNeue-Light"
    case regular = "HelveticaNeue"
    case medium = "HelveticaNeue-Medium"
  }

  private func font(_ face: Face, _ size: CGFloat) -> UIFont {
    UIFont(name: face.rawValue, size: size * scale) ??
      UIFont.systemFont(ofSize: size * scale)
  }


  /* x: the left edge, the middle or the right edge, as align says; y: the
     base line; space: more of it between the letters, before scaling; room:
     made narrower if it is wider than this */
  private func write(_ text: String, _ x: CGFloat, _ y: CGFloat,
                     _ font: UIFont, _ color: UIColor,
                     align: NSTextAlignment = .center, space: CGFloat = 0,
                     room: CGFloat? = nil) {
    guard !text.isEmpty,
          let context = UIGraphicsGetCurrentContext() else { return }
    let attributes: [NSAttributedString.Key: Any] = [
      .font: font, .foregroundColor: color, .kern: space * scale]
    /* It is after the last letter, too */
    let whole = (text as NSString).size(withAttributes: attributes).width -
      space * scale
    var part: CGFloat = 1
    if let room = room, whole > room { part = room / whole }
    let left = align == .left ? 0 : align == .right ? 1 : CGFloat(0.5)
    context.saveGState()
    context.translateBy(x: x - whole * part * left, y: y - font.ascender)
    context.scaleBy(x: part, y: 1)
    (text as NSString).draw(at: .zero, withAttributes: attributes)
    context.restoreGState()
  }

  /* The letter of the key. x: the middle, y: the base line; height: of the
     capitals; key: the color of the key. The letters of the machine are a
     little thinner than the outlines, so their edge is painted over. */
  private func drawLetters(_ text: String, _ x: CGFloat, _ y: CGFloat,
                           _ height: CGFloat, _ color: UIColor,
                           on key: UIColor) {
    let thinner = height * scale * 0.019
    let path = ZX81Letters.path(text, middle: x, base: y + thinner / 2,
                                height: height * scale + thinner)
    color.setFill()
    path.fill()
    path.lineWidth = thinner
    key.setStroke()
    path.stroke()
  }

  /* That of the system, thin and as high as the capitals beside it */
  private func piFont(as other: UIFont) -> UIFont {
    let size = other.pointSize
    let font = UIFont.systemFont(ofSize: size, weight: .light)
    /* About so in San Francisco, should it not be possible to measure it */
    var high = size * 0.53
    var character = Array("π".utf16)
    var glyph = [CGGlyph](repeating: 0, count: character.count)
    let measured = font as CTFont
    if CTFontGetGlyphsForCharacters(measured, &character, &glyph,
                                    character.count),
       let path = CTFontCreatePathForGlyph(measured, glyph[0], nil),
       path.boundingBox.maxY > 0 {
      high = path.boundingBox.maxY
    }
    return UIFont.systemFont(ofSize: size * other.capHeight / high,
                             weight: .light)
  }

  // MARK: Drawing

  private func draw() {
    ground.setFill()
    UIRectFill(CGRect(origin: .zero, size: size))

    let labels = font(.regular, 16.8)

    for place in places {
      let key = place.key, body = place.body
      face.setFill()
      UIBezierPath(roundedRect: body, cornerRadius: 7 * scale).fill()

      let left = body.minX + 8.5 * scale
      write(key.above, left, body.minY - 4.5 * scale, labels, label,
            align: .left, space: 1.1)
      write(key.below, left, body.maxY + 17.2 * scale,
            key.below == "π" ? piFont(as: labels) : labels, label,
            align: .left, space: 1.1)

      let middle = body.midX, top = body.minY
      switch key.key {
      case .Shift:
        drawLetters(key.main, middle, top + 48 * scale, 24.3, red, on: face)
        continue
      case .Return:
        let thin = font(.light, 20.5)
        write("NEW", middle, top + 42 * scale, thin, ink)
        write("LINE", middle, top + 63.5 * scale, thin, ink)
      case .Char(" "):
        write(key.main, middle, top + 57 * scale, font(.light, 20.5), ink)
      default:
        if key.main == "." {
          bar(body.minX + body.width * 0.31, top + 46 * scale, 6, 6, ink)
        } else {
          let x = body.minX + body.width * 0.262
          drawLetters(key.main, x, body.maxY - 9 * scale, 33.3, ink,
                      on: face)
          if key.main == "0" {
            line([(x - 6.5 * scale, body.maxY - 7 * scale),
                  (x + 6.5 * scale, body.maxY - 43 * scale)], ink, 2.2)
          }
        }
      }
      drawRed(key.red, in: body)
      if !key.graphic.isEmpty { drawGraphic(key.graphic, in: body) }
    }
  }

  /* x, y: its middle; the size is before scaling */
  private func bar(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat,
                   _ height: CGFloat, _ color: UIColor) {
    color.setFill()
    UIRectFill(CGRect(x: x - width * scale / 2, y: y - height * scale / 2,
                      width: width * scale, height: height * scale))
  }

  private func line(_ points: [(CGFloat, CGFloat)], _ color: UIColor,
                    _ width: CGFloat, closed: Bool = false) {
    let path = UIBezierPath()
    for (index, point) in points.enumerated() {
      let place = CGPoint(x: point.0, y: point.1)
      if index == 0 { path.move(to: place) } else { path.addLine(to: place) }
    }
    if closed { path.close() }
    path.lineWidth = width * scale
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    color.setStroke()
    path.stroke()
  }

  /* What the key gives with SHIFT */
  private func drawRed(_ text: String, in body: CGRect) {
    let top = body.minY, s = scale
    let right = body.minX + body.width * 0.875
    let x = body.minX + body.width * 0.735	// the middle of the signs
    let thin: CGFloat = 2.1

    switch text {
    case "":
      break
    case "GRAPHICS", "FUNCTION", "RUBOUT":
      write(text, body.midX, top + 17 * s, font(.medium, 17), red,
            space: 0.6, room: body.width * 0.8)
    case "⇦", "⇨", "⇧", "⇩":
      drawArrow(text, in: CGRect(x: right - 46 * s, y: top + 4.5 * s,
                                 width: 45 * s, height: 23 * s))
    case "*":
      drawStar(x, top + 14 * s)
    case "**":
      drawStar(x - 7 * s, top + 14 * s)
      drawStar(x + 7 * s, top + 14 * s)
    case "-":
      bar(x, top + 14 * s, 13, 3.2, red)
    case "+":
      line([(x - 7.5 * s, top + 14 * s), (x + 7.5 * s, top + 14 * s)], red,
           thin)
      line([(x, top + 6.5 * s), (x, top + 21.5 * s)], red, thin)
    case "=", "<", ">", "<=", ">=", "<>":
      var edge = x + (text.count > 1 ? 18 : 8) * s
      for sign in text.reversed() {
        if sign == "=" {
          for y in [10, 18] as [CGFloat] {
            line([(edge - 15 * s, top + y * s), (edge, top + y * s)], red,
                 thin)
          }
        } else {
          let point = sign == "<" ? edge - 16 * s : edge
          let open = sign == "<" ? edge : edge - 16 * s
          line([(open, top + 7 * s), (point, top + 14 * s),
                (open, top + 21 * s)], red, thin)
        }
        edge -= 20 * s
      }
    case "/":
      line([(x - 3.5 * s, top + 28 * s), (x + 3.5 * s, top + 6 * s)], red,
           thin)
    case "\"":
      drawQuote(x + 6.5 * s, top)
    case "\"\"":
      drawQuote(x - 12 * s, top)
      drawQuote(x + 9 * s, top)
    case ":":
      bar(x, top + 9.2 * s, 3.4, 3.4, red)
      bar(x, top + 24.7 * s, 3.4, 3.4, red)
    case ";":
      bar(x, top + 7.5 * s, 3.4, 3.4, red)
      write(",", x, top + 22.5 * s, font(.regular, 27), red)
    case ",":
      write(text, x, top + 15 * s, font(.regular, 27), red)
    case "£":
      write(text, x + 3.3 * s, top + 25 * s, font(.medium, 27), red)
    case "$", "(", ")", "?":
      write(text, x, top + 25.5 * s, font(.regular, 27), red)
    default:				// a word
      write(text, right + 1.3 * s, top + 17 * s, font(.medium, 17), red,
            align: .right, space: 0.6, room: body.width * 0.8)
    }
  }

  private func drawQuote(_ x: CGFloat, _ top: CGFloat) {
    red.setFill()
    for side in [-3.2, 3.2] as [CGFloat] {
      let path = UIBezierPath()
      let middle = x + side * scale, y = top + 6.5 * scale
      path.move(to: CGPoint(x: middle - 2 * scale, y: y))
      path.addLine(to: CGPoint(x: middle + 2 * scale, y: y))
      path.addLine(to: CGPoint(x: middle + scale, y: y + 9.5 * scale))
      path.addLine(to: CGPoint(x: middle - scale, y: y + 9.5 * scale))
      path.close()
      path.fill()
    }
  }

  private func drawStar(_ x: CGFloat, _ y: CGFloat) {
    for ray in 0..<5 {
      let angle = CGFloat.pi / 2 + CGFloat(ray) * CGFloat.pi * 0.4
      line([(x, y), (x + 4.5 * scale * cos(angle),
                     y - 4.5 * scale * sin(angle))], red, 1.8)
    }
  }

  private func drawArrow(_ arrow: String, in box: CGRect) {
    /* How far along the arrow, from the point, and how far across it */
    let outline: [(CGFloat, CGFloat)] = [
      (0, 0.5), (0.45, 0), (0.45, 0.27), (1, 0.27), (1, 0.73), (0.45, 0.73),
      (0.45, 1),
    ]
    let points: [(CGFloat, CGFloat)] = outline.map { along, across in
      let x: CGFloat, y: CGFloat
      switch arrow {
      case "⇦": (x, y) = (along, across)
      case "⇨": (x, y) = (1 - along, across)
      case "⇧": (x, y) = (across, along)
      default: (x, y) = (across, 1 - along)
      }
      return (box.minX + x * box.width, box.minY + y * box.height)
    }
    line(points, red, 1.7, closed: true)
  }

  private func drawGraphic(_ quarters: [Int], in body: CGRect) {
    /* On whole points, or a line can be seen between the quarters */
    let half = (13.5 * scale).rounded()
    let box = CGRect(
      x: (body.minX + body.width * 0.865).rounded() - 2 * half,
      y: (body.maxY - 10 * scale).rounded() - 2 * half,
      width: 2 * half, height: 2 * half)
    paper.setFill()
    UIRectFill(box)
    ink.setFill()
    for (index, value) in quarters.enumerated() where value > 0 {
      let quarter = CGRect(x: box.minX + CGFloat(index % 2) * half,
                           y: box.minY + CGFloat(index / 2) * half,
                           width: half, height: half)
      if value == 1 {
        UIRectFill(quarter)
        continue
      }
      let dot = half / 6
      for place in 0..<36 where (place % 6 + place / 6) % 2 == 0 {
        UIRectFill(CGRect(x: quarter.minX + CGFloat(place % 6) * dot,
                          y: quarter.minY + CGFloat(place / 6) * dot,
                          width: dot, height: dot))
      }
    }
    let frame = UIBezierPath(rect: box)
    frame.lineWidth = 1.3 * scale
    ink.setStroke()
    frame.stroke()
  }
}

/* key: that of Ready; the rest is what is written on the key and above and
   below it */
private struct ZX81Key {
  let key: Key
  let main: String
  var red = "", above = "", below = ""
  /* The quarters of the graphic character: top left, top right, bottom left,
     bottom right; 0 paper, 1 ink, 2 grey. Empty if there is none. */
  var graphic: [Int] = []

  private static func keys(_ rows: String) -> [ZX81Key] {
    rows.split(separator: "\n").map { line in
      let part = line.split(separator: "~", omittingEmptySubsequences: false)
        .map(String.init)
      let key: Key
      switch part[0] {
      case "SHIFT": key = .Shift
      case "NEW LINE": key = .Return
      case "SPACE": key = .Char(" ")
      default: key = .Char(Character(part[0].lowercased()))
      }
      return ZX81Key(key: key, main: part[0], red: part[1], above: part[2],
                     below: part[3],
                     graphic: part[4].compactMap { $0.wholeNumberValue })
    }
  }

  static let rows: [[ZX81Key]] = [
    keys("""
      1~EDIT~~~1000
      2~AND~~~0100
      3~THEN~~~0001
      4~TO~~~0010
      5~⇦~~~1010
      6~⇩~~~0011
      7~⇧~~~1100
      8~⇨~~~0101
      9~GRAPHICS~~~
      0~RUBOUT~~~
      """),
    keys("""
      Q~""~PLOT~SIN~0111
      W~OR~UNPLOT~COS~1011
      E~STEP~REM~TAN~1110
      R~<=~RUN~INT~1101
      T~<>~RAND~RND~0110
      Y~>=~RETURN~STR$~1001
      U~$~IF~CHR$~
      I~(~INPUT~CODE~
      O~)~POKE~PEEK~
      P~"~PRINT~TAB~
      """),
    keys("""
      A~STOP~NEW~ARCSIN~2222
      S~LPRINT~SAVE~ARCCOS~2200
      D~SLOW~DIM~ARCTAN~0022
      F~FAST~FOR~SGN~2211
      G~LLIST~GOTO~ABS~1122
      H~**~GOSUB~SQR~2222
      J~-~LOAD~VAL~
      K~+~LIST~LEN~
      L~=~LET~USR~
      NEW LINE~FUNCTION~~~
      """),
    keys("""
      SHIFT~~~~
      Z~:~COPY~LN~
      X~;~CLEAR~EXP~
      C~?~CONT~AT~
      V~/~CLS~~
      B~*~SCROLL~IN KEY$~
      N~<~NEXT~NOT~
      M~>~PAUSE~π~
      .~,~~~
      SPACE~£~BREAK~~
      """),
  ]
}

/* The letters on the keys. Those of the machine are of the old, condensed
   Helvetica, which the iPad doesn't have: the condensed letters of Helvetica
   Neue are narrower and less round. The outlines are those of TeX Gyre Heros
   Condensed Bold by the GUST e-foundry, under the GUST Font License. */
private enum ZX81Letters {
  /* The height of a capital in the outlines */
  private static let height: CGFloat = 718

  private struct Letter {
    let width: CGFloat
    let steps: [(kind: Substring, points: [CGPoint])]

    init(width: Int, path: String) {
      self.width = CGFloat(width)
      var steps: [(kind: Substring, points: [CGPoint])] = []
      var x: CGFloat?
      for word in path.split(whereSeparator: { $0 == " " || $0 == "\n" }) {
        guard let number = Int(word) else {
          steps.append((word, []))
          continue
        }
        if let first = x {
          steps[steps.count - 1].points.append(
            CGPoint(x: first, y: CGFloat(number)))
          x = nil
        } else {
          x = CGFloat(number)
        }
      }
      self.steps = steps
    }
  }

  private static let letters = outlines.mapValues {
    Letter(width: $0.width, path: $0.path)
  }

  /* middle: of what can be seen of the text; base: the base line; height: of
     the capitals */
  static func path(_ text: String, middle: CGFloat, base: CGFloat,
                   height: CGFloat) -> UIBezierPath {
    var steps: [(kind: Substring, points: [CGPoint])] = []
    var x: CGFloat = 0
    for letter in text.compactMap({ letters[$0] }) {
      for step in letter.steps {
        steps.append((step.kind, step.points.map {
          CGPoint(x: x + $0.x, y: $0.y)
        }))
      }
      x += letter.width
    }

    let path = UIBezierPath()
    let all = steps.flatMap { $0.points.map { $0.x } }
    guard let left = all.min(), let right = all.max() else { return path }
    let scale = height / self.height
    for step in steps {
      let points = step.points.map {
        CGPoint(x: middle + ($0.x - (left + right) / 2) * scale,
                y: base - $0.y * scale)
      }
      switch (step.kind, points.count) {
      case ("M", 1): path.move(to: points[0])
      case ("L", 1): path.addLine(to: points[0])
      case ("C", 3):
        path.addCurve(to: points[2], controlPoint1: points[0],
                      controlPoint2: points[1])
      default: path.close()
      }
    }
    return path
  }

  /* As in PostScript: M: move, L: line, C: curve, Z: close */
  private static let outlines: [Character: (width: Int, path: String)] = [
    "0": (456, """
      M 430 346 C 430 514 401 710 231 710 C 94 710 26 603 26 343 C 26 99
      92 -19 228 -19 C 362 -19 430 92 430 346 Z M 312 346 C 312 156 291
      93 228 93 C 166 93 144 156 144 336 C 144 538 164 598 229 598 C 291
      598 312 534 312 346 Z
      """),
    "1": (456, """
      M 310 0 L 310 710 L 216 710 C 210 629 161 587 73 587 L 57 587 L 57
      489 L 196 489 L 196 0 Z
      """),
    "2": (456, """
      M 419 0 L 419 123 L 166 123 C 179 150 190 161 255 218 C 335 287
      335 287 349 303 C 396 355 418 415 418 487 C 418 619 337 710 219
      710 C 103 710 28 635 28 459 L 139 459 C 139 554 164 592 221 592 C
      270 592 303 551 303 488 C 303 433 279 392 212 331 C 60 200 27 143
      21 0 Z
      """),
    "3": (456, """
      M 423 210 C 423 294 393 350 334 376 C 383 407 405 450 405 516 C
      405 633 332 710 221 710 C 105 710 39 636 32 482 L 139 482 C 140
      560 165 598 217 598 C 262 598 290 562 290 504 C 290 441 259 411
      193 411 L 175 411 L 175 311 C 270 310 305 282 305 208 C 305 139
      270 93 218 93 C 166 93 136 135 135 209 L 135 218 L 22 218 C 28 50
      101 -19 222 -19 C 341 -19 423 74 423 210 Z
      """),
    "4": (456, """
      M 431 157 L 431 265 L 366 265 L 366 710 L 236 710 L 22 277 L 22
      157 L 252 157 L 252 0 L 366 0 L 366 157 Z M 255 265 L 107 265 L
      255 574 Z
      """),
    "5": (456, """
      M 423 237 C 423 371 349 465 244 465 C 204 465 177 454 142 426 L
      163 580 L 400 580 L 400 698 L 80 698 L 40 308 L 142 302 C 160 337
      183 353 217 353 C 271 353 305 304 305 225 C 305 146 270 93 217 93
      C 170 93 144 124 137 190 L 22 190 C 32 53 107 -19 216 -19 C 341
      -19 423 83 423 237 Z
      """),
    "6": (456, """
      M 426 234 C 426 368 354 459 247 459 C 197 459 166 442 137 397 C
      146 542 173 598 234 598 C 273 598 295 576 300 530 L 414 530 C 395
      660 338 710 235 710 C 103 710 25 594 25 341 C 25 100 93 -19 231
      -19 C 347 -19 426 84 426 234 Z M 311 226 C 311 144 280 93 230 93 C
      177 93 140 148 140 225 C 140 300 174 347 227 347 C 278 347 311 299
      311 226 Z
      """),
    "7": (456, """
      M 433 591 L 433 698 L 22 698 L 22 575 L 310 575 C 186 404 114 206
      102 0 L 220 0 C 234 225 302 414 433 591 Z
      """),
    "8": (456, """
      M 430 214 C 430 295 407 339 343 382 C 390 415 410 458 410 523 C
      410 634 335 710 227 710 C 118 710 44 632 44 516 C 44 451 64 411
      115 377 C 52 337 26 287 26 203 C 26 67 104 -19 226 -19 C 348 -19
      430 75 430 214 Z M 300 510 C 300 457 272 422 229 422 C 186 422 154
      460 154 512 C 154 564 184 598 231 598 C 272 598 300 562 300 510 Z
      M 312 206 C 312 139 278 93 228 93 C 177 93 144 137 144 206 C 144
      274 176 316 228 316 C 278 316 312 271 312 206 Z
      """),
    "9": (456, """
      M 428 354 C 428 591 359 710 223 710 C 101 710 25 614 25 462 C 25
      325 96 233 202 233 C 254 233 287 251 314 296 C 308 140 271 93 216
      93 C 179 93 159 114 150 164 L 37 164 C 50 45 120 -19 215 -19 C 355
      -19 428 120 428 354 Z M 310 468 C 310 392 277 345 223 345 C 169
      345 140 390 140 474 C 140 551 171 595 225 595 C 277 595 310 546
      310 468 Z
      """),
    "A": (592, """
      M 576 0 L 368 718 L 226 718 L 16 0 L 146 0 L 187 148 L 404 148 L
      442 0 Z M 370 271 L 220 271 L 296 559 Z
      """),
    "B": (592, """
      M 549 216 C 549 296 524 351 458 387 C 509 418 530 460 530 531 C
      530 647 461 718 348 718 L 62 718 L 62 0 L 311 0 C 413 0 457 15 498
      64 C 532 105 549 157 549 216 Z M 426 225 C 426 159 393 123 331 123
      L 180 123 L 180 315 L 337 315 C 393 315 426 282 426 225 Z M 412
      519 C 412 466 380 437 324 437 L 180 437 L 180 595 L 321 595 C 384
      595 412 571 412 519 Z
      """),
    "C": (592, """
      M 561 246 L 438 246 C 416 149 375 111 308 111 C 216 111 161 203
      161 356 C 161 514 217 607 312 607 C 381 607 418 568 438 483 L 561
      483 C 544 643 443 737 309 737 C 141 737 36 591 36 357 C 36 124 139
      -19 306 -19 C 438 -19 526 62 561 246 Z
      """),
    "D": (592, """
      M 562 374 C 562 592 474 718 322 718 L 62 718 L 62 0 L 317 0 C 479
      0 562 163 562 374 Z M 437 370 C 437 214 387 123 302 123 L 182 123
      L 182 595 L 300 595 C 397 595 437 514 437 370 Z
      """),
    "E": (547, """
      M 509 0 L 509 127 L 182 127 L 182 313 L 470 313 L 470 440 L 182
      440 L 182 591 L 495 591 L 495 718 L 62 718 L 62 0 Z
      """),
    "F": (501, """
      M 481 591 L 481 718 L 62 718 L 62 0 L 185 0 L 185 302 L 444 302 L
      444 429 L 185 429 L 185 591 Z
      """),
    "G": (638, """
      M 585 0 L 585 387 L 338 387 L 338 265 L 476 265 C 448 147 396 108
      327 108 C 222 108 161 198 161 354 C 161 514 225 614 327 614 C 392
      614 447 565 459 495 L 583 495 C 562 651 462 737 324 737 C 148 737
      36 588 36 354 C 36 131 145 -19 306 -19 C 385 -19 432 8 490 90 L
      503 0 Z
      """),
    "H": (592, """
      M 534 0 L 534 718 L 411 718 L 411 446 L 181 446 L 181 718 L 58 718
      L 58 0 L 181 0 L 181 323 L 411 323 L 411 0 Z
      """),
    "I": (228, """
      M 175 0 L 175 718 L 52 718 L 52 0 Z
      """),
    "J": (456, """
      M 397 208 L 397 718 L 274 718 L 274 208 C 274 131 256 104 205 104
      C 147 104 133 135 133 271 L 18 271 C 18 159 24 111 45 70 C 73 12
      128 -18 207 -18 C 335 -18 397 56 397 208 Z
      """),
    "K": (592, """
      M 592 0 L 338 424 L 578 718 L 419 718 L 194 426 L 194 718 L 71 718
      L 71 0 L 194 0 L 194 243 L 251 315 L 434 0 Z
      """),
    "L": (501, """
      M 478 0 L 478 130 L 185 130 L 185 718 L 62 718 L 62 0 Z
      """),
    "M": (683, """
      M 627 0 L 627 718 L 450 718 L 344 148 L 236 718 L 57 718 L 57 0 L
      171 0 L 171 609 L 280 0 L 401 0 L 513 609 L 513 0 Z
      """),
    "N": (592, """
      M 536 0 L 536 718 L 422 718 L 422 214 L 186 718 L 57 718 L 57 0 L
      171 0 L 171 515 L 414 0 Z
      """),
    "O": (638, """
      M 602 359 C 602 598 486 737 323 737 C 150 737 36 600 36 358 C 36
      124 146 -19 319 -19 C 488 -19 602 120 602 359 Z M 479 362 C 479
      203 419 108 319 108 C 219 108 159 203 159 361 C 159 516 220 610
      321 610 C 416 610 479 514 479 362 Z
      """),
    "P": (547, """
      M 514 495 C 514 630 442 718 331 718 L 62 718 L 62 0 L 185 0 L 185
      260 L 326 260 C 440 260 514 353 514 495 Z M 391 492 C 391 418 361
      383 299 383 L 185 383 L 185 595 L 283 595 C 360 595 391 566 391
      492 Z
      """),
    "Q": (638, """
      M 604 29 L 540 103 C 584 179 602 251 602 358 C 602 598 488 737 319
      737 C 149 737 36 597 36 359 C 36 120 150 -19 318 -19 C 373 -19 418
      -5 470 29 L 539 -52 Z M 479 359 C 479 297 471 253 452 205 L 389
      276 L 326 195 L 385 127 C 362 114 343 108 318 108 C 219 108 159
      204 159 363 C 159 514 221 610 319 610 C 418 610 479 514 479 359 Z
      """),
    "R": (592, """
      M 555 0 L 555 19 C 532 30 529 48 529 128 C 529 279 517 310 454 344
      C 517 374 545 438 545 514 C 545 638 472 718 359 718 L 62 718 L 62
      0 L 182 0 L 182 280 L 309 280 C 382 280 405 275 405 144 C 405 76
      410 41 419 0 Z M 422 498 C 422 432 392 402 327 402 L 182 402 L 182
      595 L 336 595 C 391 595 422 560 422 498 Z
      """),
    "S": (547, """
      M 516 214 C 516 320 472 376 362 409 L 218 452 C 173 465 156 486
      156 527 C 156 581 196 614 261 614 C 334 614 370 581 379 505 L 497
      505 C 488 655 406 737 265 737 C 125 737 41 652 41 512 C 41 402 70
      350 228 305 L 291 287 C 374 263 398 243 398 196 C 398 138 354 104
      278 104 C 196 104 155 142 150 221 L 32 221 C 37 62 127 -19 277 -19
      C 425 -19 516 70 516 214 Z
      """),
    "T": (501, """
      M 490 591 L 490 718 L 11 718 L 11 591 L 189 591 L 189 0 L 312 0 L
      312 591 Z
      """),
    "U": (592, """
      M 534 251 L 534 718 L 409 718 L 409 245 C 409 156 369 108 295 108
      C 224 108 184 160 184 252 L 184 718 L 59 718 L 59 242 C 59 76 145
      -19 295 -19 C 451 -19 534 75 534 251 Z
      """),
    "V": (547, """
      M 531 718 L 403 718 L 275 170 L 148 718 L 16 718 L 214 0 L 331 0 Z
      """),
    "W": (774, """
      M 762 718 L 637 718 L 540 187 L 452 718 L 321 718 L 239 187 C 226
      286 214 353 144 718 L 13 718 L 180 0 L 294 0 L 319 142 L 386 565 L
      478 0 L 596 0 Z
      """),
    "X": (547, """
      M 535 0 L 343 373 L 523 718 L 381 718 L 273 486 L 168 718 L 22 718
      L 201 367 L 11 0 L 155 0 L 273 245 L 385 0 Z
      """),
    "Y": (547, """
      M 535 718 L 396 718 L 279 406 L 157 718 L 12 718 L 215 271 L 215 0
      L 338 0 L 338 269 Z
      """),
    "Z": (501, """
      M 481 0 L 481 127 L 170 127 L 479 600 L 479 718 L 28 718 L 28 591
      L 325 591 L 20 127 L 20 0 Z
      """),
  ]
}
