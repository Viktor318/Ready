/*
 KeyboardView.swift -- C64 Keyboard
 Copyright (C) 2019 Dieter Baron
 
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

protocol KeyboardViewDelegate {
    func pressed(key: Key)
    func released(key: Key)
}

class KeyboardView: UIView {
    var keyboardImage: UIImage?
    var pressedImage: UIImage?
    var toggleKeys = Set<Key>()
    var toggleImages = [Key: UIImage]()
    
    // How far a key sinks, as a part of its shorter side, and how much darker it gets.
    private let sinkDepth: CGFloat = 0.08
    private let sinkShade: CGFloat = 0.10

    var delegate: KeyboardViewDelegate?

    var keyboard: Keyboard? {
        didSet {
            keyboardImage = nil
            pressedImage = nil
            toggleKeys.removeAll()
            pressedKeys.removeAll()
            keyTouches.removeAll()
            touchRegions.removeAll()
            lockedRegions.removeAll()
            toggleImages.removeAll()
            
            if let keyboard = keyboard {
                keyboardImage = keyboard.imageName == ZX81KeyboardPicture.name ? ZX81KeyboardPicture.image : UIImage(named: keyboard.imageName)
                toggleKeys = keyboard.toggleKeys
                
                if keyboard.hasPressedImage {
                    pressedImage = UIImage(named: keyboard.imageName + " Pressed")
                }
                else if keyboard.toggleImagesAreLamps {
                    for (key, imageName) in keyboard.toggleImages {
                        toggleImages[key] = UIImage(named: imageName)
                    }
                }
            }
            fixedHeight = nil
            updateHeightConstraint()
        }
    }
    
    // Width of the picture divided by its height.
    var aspectRatio: CGFloat? {
        guard let image = keyboardImage, image.size.height > 0 else { return nil }
        return image.size.width / image.size.height
    }
    
    // Lower than at full width, the picture is centered. nil: full width
    var fixedHeight: CGFloat? {
        didSet {
            if fixedHeight != oldValue {
                updateHeightConstraint()
            }
        }
    }
    
    private func updateHeightConstraint() {
        heightConstraint?.isActive = false
        heightConstraint = nil
        guard let aspectRatio = aspectRatio else { return }

        if let height = fixedHeight {
            heightConstraint = heightAnchor.constraint(equalToConstant: height)
        }
        else {
            heightConstraint = widthAnchor.constraint(equalTo: heightAnchor, multiplier: aspectRatio)
        }
        // Not required: the stack view reduces hidden views to no height.
        heightConstraint?.priority = UILayoutPriority(999)
        heightConstraint?.isActive = true
    }
    
    // Where the picture is drawn.
    private func pictureFrame(for image: UIImage) -> CGRect {
        let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        return CGRect(origin: CGPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2), size: size)
    }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        contentMode = .redraw
    }
    
    required init?(coder decoder: NSCoder) {
        super.init(coder: decoder)
        contentMode = .redraw
    }
    
    private var heightConstraint: NSLayoutConstraint?
    
    private var keyTouches = [UITouch : Key]()
    var pressedKeys = Set<Key>()
    
    private var touchRegions = [UITouch: Keyboard.Region]()
    private var lockedRegions = [Key: Keyboard.Region]()
    
    override func draw(_ rect: CGRect) {
        //super.draw(rect)
        
        if let image = keyboardImage, let context = UIGraphicsGetCurrentContext() {
            let rect = pictureFrame(for: image)
            let scale = rect.width / image.size.width
            
            image.draw(in: rect)
            
            var regions = Array(touchRegions.values)
            if !(keyboard?.toggleImagesAreLamps ?? false) {
                regions.append(contentsOf: lockedRegions.values)
            }
            for region in regions {
                draw(pressed: region, image: image, in: rect, scale: scale, context: context)
            }
            
            // last, so that a lamp on a key stays lit while the key is held
            for key in pressedKeys {
                if let toggleImage = toggleImages[key] {
                    toggleImage.draw(in: rect)
                }
            }
        }
    }
    
    private func draw(pressed region: Keyboard.Region, image: UIImage, in rect: CGRect, scale: CGFloat, context: CGContext) {
        var transform = CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale)
        guard let style = keyboard?.pressStyle, let path = region.path.copy(using: &transform) else { return }

        let depth: CGFloat
        let groundShade: CGFloat
        
        switch style {
        case .picture:
            context.saveGState()
            context.addPath(path)
            context.clip()
            pressedImage?.draw(in: rect)
            context.restoreGState()
            return
            
        case .sink:
            depth = sinkDepth
            groundShade = 1
            
        case .foil:
            depth = sinkDepth * 0.35
            groundShade = 0.5
        }
        
        // what is left around the key
        draw(image: image, in: rect, clippedTo: path, shade: groundShade, context: context)
        
        // the key itself, smaller, around the same center
        let bounds = path.boundingBox
        let border = min(bounds.width, bounds.height) * depth
        context.saveGState()
        context.translateBy(x: bounds.midX, y: bounds.midY)
        context.scaleBy(x: (bounds.width - border) / bounds.width, y: (bounds.height - border) / bounds.height)
        context.translateBy(x: -bounds.midX, y: -bounds.midY)
        draw(image: image, in: rect, clippedTo: path, shade: sinkShade, context: context)
        context.restoreGState()
    }
    
    // Darkens only the picture, not what shows through it.
    private func draw(image: UIImage, in rect: CGRect, clippedTo path: CGPath, shade: CGFloat, context: CGContext) {
        context.saveGState()
        context.addPath(path)
        context.clip()
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        image.draw(in: rect)
        context.setBlendMode(.sourceAtop)
        context.setFillColor(UIColor.black.withAlphaComponent(shade).cgColor)
        context.fill(path.boundingBox)
        context.endTransparencyLayer()
        context.restoreGState()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        var unhandledTouches = Set<UITouch>()
        let picture = keyboardImage.map({ pictureFrame(for: $0) }) ?? .zero
        
        for touch in touches {
            var location = touch.location(in: self)
            let isInside = picture.contains(location)
            let scale = isInside ? (keyboardImage?.size.width ?? 0) / picture.width : 0
            location.x = (location.x - picture.minX) * scale
            location.y = (location.y - picture.minY) * scale
            
            if isInside, let key = keyboard?.hit(location) {
                keyTouches[touch] = key
                let region = keyboard?.region(at: location)
                touchRegions[touch] = region
                if toggleKeys.contains(key) {
                    if pressedKeys.contains(key) {
                        pressedKeys.remove(key)
                        lockedRegions.removeValue(forKey: key)
                        delegate?.released(key: key)
                    }
                    else {
                        pressedKeys.insert(key)
                        lockedRegions[key] = region
                        delegate?.pressed(key: key)
                    }
                }
                else {
                    pressedKeys.insert(key)
                    delegate?.pressed(key: key)
                }
                setNeedsDisplay()
            }
            else {
                unhandledTouches.insert(touch)
            }
        }
        
        if !unhandledTouches.isEmpty {
            super.touchesBegan(unhandledTouches, with: event)
        }
    }
    
    private func touchesReleased(_ touches: Set<UITouch>) -> Set<UITouch> {
        var unhandledTouches = Set<UITouch>()

        for touch in touches {
            if let key = keyTouches[touch] {
                keyTouches.removeValue(forKey: touch)
                touchRegions.removeValue(forKey: touch)
                if !toggleKeys.contains(key) {
                    pressedKeys.remove(key)
                    delegate?.released(key: key)
                }
                setNeedsDisplay()
            }
            else {
                unhandledTouches.insert(touch)
            }
        }
        
        return unhandledTouches
    }
    
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        let unhandledTouches = touchesReleased(touches)
        
        if !unhandledTouches.isEmpty {
            super.touchesEnded(unhandledTouches, with: event)
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        let unhandledTouches = touchesReleased(touches)
        
        if !unhandledTouches.isEmpty {
            super.touchesCancelled(unhandledTouches, with: event)
        }
    }
    
    override func touchesEstimatedPropertiesUpdated(_ touches: Set<UITouch>) {
        var unhandledTouches = Set<UITouch>()

        for touch in touches {
            if let _ = keyTouches[touch] {
            }
            else {
                unhandledTouches.insert(touch)
            }
        }

        if !unhandledTouches.isEmpty {
            super.touchesEstimatedPropertiesUpdated(unhandledTouches)
        }
    }
}
