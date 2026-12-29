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
  private let size = CGSize(width: 2732, height: 860)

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
    case letters = "HelveticaNeue-CondensedBold"
    case light = "HelveticaNeue-Light"
    case regular = "HelveticaNeue"
    case medium = "HelveticaNeue-Medium"
  }

  private func font(_ face: Face, _ size: CGFloat) -> UIFont {
    UIFont(name: face.rawValue, size: size * scale) ??
      UIFont.systemFont(ofSize: size * scale)
  }

  private func width(of text: String, _ font: UIFont) -> CGFloat {
    (text as NSString).size(withAttributes: [.font: font]).width
  }

  /* x: the left edge, the middle or the right edge, as align says; y: the
     base line; narrow: how much narrower than the font; room: narrower still
     if it is wider than this */
  private func write(_ text: String, _ x: CGFloat, _ y: CGFloat,
                     _ font: UIFont, _ color: UIColor,
                     align: NSTextAlignment = .center, narrow: CGFloat = 1,
                     room: CGFloat? = nil) {
    guard !text.isEmpty,
          let context = UIGraphicsGetCurrentContext() else { return }
    let whole = width(of: text, font)
    var part = narrow
    if let room = room, whole * part > room { part = room / whole }
    let left = align == .left ? 0 : align == .right ? 1 : CGFloat(0.5)
    context.saveGState()
    context.translateBy(x: x - whole * part * left, y: y - font.ascender)
    context.scaleBy(x: part, y: 1)
    (text as NSString).draw(at: .zero, withAttributes: [
      .font: font, .foregroundColor: color])
    context.restoreGState()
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

    let labels = font(.regular, 15.6)
    /* As narrow as on the machine: the widest letter decides it for all */
    let letters = font(.letters, 44)
    let widest = width(of: "W", letters)
    let narrow = places.first.map {
      min(1, $0.body.width * 0.39 / widest)
    } ?? 1

    for place in places {
      let key = place.key, body = place.body
      face.setFill()
      UIBezierPath(roundedRect: body, cornerRadius: 7 * scale).fill()

      let left = body.minX + 6 * scale
      write(key.above, left, body.minY - 4.5 * scale, labels, label,
            align: .left)
      write(key.below, left, body.maxY + 14.6 * scale,
            key.below == "π" ? piFont(as: labels) : labels, label,
            align: .left)

      let middle = body.midX, top = body.minY
      switch key.key {
      case .Shift:
        write(key.main, middle, top + 46 * scale, font(.medium, 30), red,
              room: body.width * 0.8)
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
          let x = body.minX + body.width * 0.265
          write(key.main, x, body.maxY - 9 * scale, letters, ink,
                narrow: narrow)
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
      write(text, body.midX, top + 19 * s, font(.medium, 17), red,
            room: body.width * 0.79)
    case "⇦", "⇨", "⇧", "⇩":
      drawArrow(text, in: CGRect(x: right - 39 * s, y: top + 5.5 * s,
                                 width: 39 * s, height: 20.5 * s))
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
      drawQuote(x + 5 * s, top)
    case "\"\"":
      drawQuote(x - 10 * s, top)
      drawQuote(x + 8 * s, top)
    case ":":
      bar(x, top + 9.2 * s, 3.4, 3.4, red)
      bar(x, top + 24.7 * s, 3.4, 3.4, red)
    case ";":
      bar(x, top + 9.2 * s, 3.4, 3.4, red)
      write(",", x, top + 26.4 * s, font(.regular, 27), red)
    case ",":
      write(text, x, top + 15 * s, font(.regular, 27), red)
    case "$", "(", ")", "?", "£":
      write(text, x, top + 26 * s, font(text == "£" ? .medium : .regular, 27),
            red)
    default:				// a word
      write(text, right, top + 19 * s, font(.medium, 17), red, align: .right,
            room: body.width * 0.8)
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
      line([(x, y), (x + 5.6 * scale * cos(angle),
                     y - 5.6 * scale * sin(angle))], red, 1.9)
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
    let half = (12 * scale).rounded()
    let box = CGRect(
      x: (body.minX + body.width * 0.875).rounded() - 2 * half,
      y: (body.maxY - 9 * scale).rounded() - 2 * half,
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
