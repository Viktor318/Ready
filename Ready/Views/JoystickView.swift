/*
 JoystickView.swift -- On-Screen Joystick
 Copyright (C) 2019 Dieter Baron
 Copyright (C) 2026 Viktor (GitHub: Viktor318)
 
 This file is part of Ready, a home computer emulator for iPad.
 The authors can be contacted at <ready@tpau.group>.
 
 Redistribution and use in source and binary forms, with or without
 modification, are permitted provided that the following conditions
 are met:
 
 1. Redistributions of source code must retain the above copyright
 notice, this list of conditions and the following disclaimer.
 
 2. The names of the authors may not be used to endorse or promote
 products derived from this software without specific prior
 written permission.
 
 THIS SOFTWARE IS PROVIDED BY THE AUTHORS ``AS IS'' AND ANY EXPRESS
 OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
 WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
 ARE DISCLAIMED.  IN NO EVENT SHALL THE AUTHORS BE LIABLE FOR ANY
 DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
 DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE
 GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
 INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER
 IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR
 OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN
 IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
 */

import UIKit
import Emulator

public protocol JoystickViewDelegate {
    func joystickView(_ sender: JoystickView, changed buttons: JoystickButtons)
}

// The directions are on the left, the fire button is on the right. The stick has a fixed place, and where a finger is
// from its middle decides the direction, so tapping is enough, and the finger can also slide to another direction.
public class JoystickView: UIView {
    public var delegate: JoystickViewDelegate?
    
    public override var isHidden: Bool {
        didSet {
            if isHidden {
                releaseAll()
            }
        }
    }
    
    // 1: the normal size. It gets smaller where there is no room for it.
    public var size: CGFloat = 1 {
        didSet {
            if size != oldValue {
                setNeedsLayout()
                setNeedsDisplay()
            }
        }
    }
    
    // From 0 to 1: how well it can be seen while it isn't touched
    public var strength: CGFloat = 0.5 {
        didSet {
            if strength != oldValue {
                knob.alpha = knobAlpha
                setNeedsDisplay()
            }
        }
    }
    
    // Relative to the radius of the stick
    private let knobRadius: CGFloat = 0.38
    private let knobTravel: CGFloat = 0.4
    private let deadZone: CGFloat = 0.2
    private let fireRadius: CGFloat = 0.7
    // Touches beside them count too, there is nothing else to touch.
    private let stickReach: CGFloat = 1.3
    private let fireReach: CGFloat = 1
    
    private let red = UIColor(red: 0.89, green: 0.29, blue: 0.29, alpha: 1)
    private var line: UIColor {
        return UIColor(white: 1, alpha: 0.15 + 0.6 * strength)
    }
    private var knobAlpha: CGFloat {
        return stickTouch == nil ? 0.2 + 0.8 * strength : 0.95
    }
    
    private let knob = UIView()
    private var buttons = JoystickButtons()
    private var stickTouch: UITouch?
    private var fireTouches = Set<UITouch>()
    
    public required init?(coder decoder: NSCoder) {
        super.init(coder: decoder)
        setup()
    }
    
    public override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }
    
    private func setup() {
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = true
        isMultipleTouchEnabled = true
        contentMode = .redraw
        
        knob.isUserInteractionEnabled = false
        knob.backgroundColor = red
        knob.layer.borderColor = UIColor(white: 1, alpha: 0.7).cgColor
        knob.layer.borderWidth = 2
        knob.alpha = knobAlpha
        addSubview(knob)
    }
    
    // MARK: - Layout
    
    private var radius: CGFloat {
        return max(0, min(110 * size, (bounds.height - safeAreaInsets.bottom) / 2 - 8, bounds.width / 5))
    }
    
    // The two are at the same height, above the home indicator.
    private var stick: CGPoint {
        return CGPoint(x: bounds.minX + safeAreaInsets.left + 24 + radius, y: bounds.maxY - safeAreaInsets.bottom - 8 - radius)
    }
    
    private var fire: CGPoint {
        return CGPoint(x: bounds.maxX - safeAreaInsets.right - 24 - radius * fireRadius, y: stick.y)
    }
    
    public override func layoutSubviews() {
        super.layoutSubviews()
        let diameter = 2 * radius * knobRadius
        knob.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
        knob.layer.cornerRadius = diameter / 2
        knob.center = knobPosition
    }
    
    public override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        setNeedsLayout()
        setNeedsDisplay()
    }
    
    // It follows the finger, but only so far that the arrows can be seen.
    private var knobPosition: CGPoint {
        guard let touch = stickTouch else { return stick }
        let location = touch.location(in: self)
        let x = location.x - stick.x, y = location.y - stick.y
        let distance = hypot(x, y), travel = radius * knobTravel
        let part = distance > travel ? travel / distance : 1
        return CGPoint(x: stick.x + x * part, y: stick.y + y * part)
    }
    
    public override func draw(_ rect: CGRect) {
        guard radius > 0 else { return }
        
        let circle = UIBezierPath(arcCenter: stick, radius: radius, startAngle: 0, endAngle: 2 * .pi, clockwise: true)
        UIColor(white: 0.5, alpha: 0.05 + 0.4 * strength).setFill()
        circle.fill()
        circle.lineWidth = 2
        line.setStroke()
        circle.stroke()
        
        let arrows: [(isPressed: Bool, angle: CGFloat)] = [(buttons.right, 0), (buttons.down, .pi / 2), (buttons.left, .pi), (buttons.up, -.pi / 2)]
        for arrow in arrows {
            func point(_ distance: CGFloat, _ turn: CGFloat) -> CGPoint {
                return CGPoint(x: stick.x + cos(arrow.angle + turn) * distance * radius, y: stick.y + sin(arrow.angle + turn) * distance * radius)
            }
            let path = UIBezierPath()
            path.move(to: point(0.92, 0))
            path.addLine(to: point(0.72, 0.3))
            path.addLine(to: point(0.72, -0.3))
            path.close()
            (arrow.isPressed ? UIColor.white : line).setFill()
            path.fill()
        }
        
        let button = UIBezierPath(arcCenter: fire, radius: radius * fireRadius, startAngle: 0, endAngle: 2 * .pi, clockwise: true)
        red.withAlphaComponent(buttons.fire ? 0.95 : 0.1 + 0.7 * strength).setFill()
        button.fill()
        button.lineWidth = 2
        line.setStroke()
        button.stroke()
    }
    
    // MARK: - Touches
    
    private func isOnStick(_ point: CGPoint) -> Bool {
        return hypot(point.x - stick.x, point.y - stick.y) < radius * stickReach
    }
    
    private func isOnFire(_ point: CGPoint) -> Bool {
        return hypot(point.x - fire.x, point.y - fire.y) < radius * fireReach
    }
    
    public override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        return isOnStick(point) || isOnFire(point)
    }
    
    public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if isOnStick(touch.location(in: self)) {
                stickTouch = touch
            }
            else {
                fireTouches.insert(touch)
            }
        }
        update()
    }
    
    public override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        update()
    }
    
    public override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let touch = stickTouch, touches.contains(touch) {
            stickTouch = nil
        }
        fireTouches.subtract(touches)
        update()
    }
    
    public override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        touchesEnded(touches, with: event)
    }
    
    public override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            releaseAll()
        }
    }
    
    private func releaseAll() {
        stickTouch = nil
        fireTouches.removeAll()
        update()
    }
    
    private func update() {
        var newButtons = JoystickButtons()
        if let touch = stickTouch {
            let location = touch.location(in: self)
            let x = location.x - stick.x, y = location.y - stick.y
            if hypot(x, y) > radius * deadZone {
                // Eight directions of the same size: tan 22.5°
                let slope: CGFloat = 0.414
                newButtons.left = x < 0 && -x > abs(y) * slope
                newButtons.right = x > 0 && x > abs(y) * slope
                newButtons.up = y < 0 && -y > abs(x) * slope
                newButtons.down = y > 0 && y > abs(x) * slope
            }
        }
        newButtons.fire = !fireTouches.isEmpty
        
        moveKnob()
        
        if newButtons != buttons {
            buttons = newButtons
            setNeedsDisplay()
            delegate?.joystickView(self, changed: buttons)
        }
    }
    
    private func moveKnob() {
        let position = knobPosition
        if stickTouch != nil {
            knob.layer.removeAllAnimations()
            knob.center = position
            knob.alpha = knobAlpha
        }
        else if knob.center != position {
            UIView.animate(withDuration: 0.12, delay: 0, options: [.curveEaseOut, .beginFromCurrentState, .allowUserInteraction]) {
                self.knob.center = position
                self.knob.alpha = self.knobAlpha
            }
        }
        else {
            knob.alpha = knobAlpha
        }
    }
}
