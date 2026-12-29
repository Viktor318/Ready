/*
 ScreenImageView.swift -- Picture of the Emulated Machine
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

// Shows the picture as large as possible, either at any zoom or only at whole ones.
class ScreenImageView: UIImageView {
    // Every pixel of the machine gets the same number of pixels of the display.
    var sharpPixels = false {
        didSet {
            setNeedsLayout()
        }
    }
    
    var isSmooth = false {
        didSet {
            picture.layer.magnificationFilter = isSmooth ? .linear : .nearest
        }
    }
    
    // Called with the size in pixels of the display, or nil without sharp pixels.
    var viewSizeHandler: ((CGSize?) -> Void)?
    
    // It has exactly the size of the visible picture.
    private let picture = UIImageView()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }
    
    required init?(coder decoder: NSCoder) {
        super.init(coder: decoder)
        setup()
    }
    
    private func setup() {
        picture.contentMode = .scaleToFill
        picture.layer.magnificationFilter = .nearest
        addSubview(picture)
    }
    
    override var image: UIImage? {
        get { return picture.image }
        set {
            let oldSize = picture.image?.size
            picture.image = newValue
            if newValue?.size != oldSize {
                setNeedsLayout()
            }
        }
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        
        let displayScale = window?.screen.scale ?? traitCollection.displayScale
        reportViewSize()

        guard let size = image?.size, let zoom = ScreenImageView.zoom(for: size, in: bounds.size, displayScale: displayScale, sharpPixels: sharpPixels) else { return }
        let width = size.width * zoom
        let height = size.height * zoom
        
        // on whole pixels of the display, wherever this view is in the window
        let origin = convert(CGPoint.zero, to: nil)
        func align(_ position: CGFloat, _ offset: CGFloat) -> CGFloat {
            guard displayScale > 0 else { return position }
            return ((position + offset) * displayScale).rounded() / displayScale - offset
        }
        picture.frame = CGRect(x: align(bounds.midX - width / 2, origin.x), y: align(bounds.midY - height / 2, origin.y), width: width, height: height)
    }
    
    func reportViewSize() {
        let displayScale = window?.screen.scale ?? traitCollection.displayScale
        guard sharpPixels && displayScale > 0 else {
            viewSizeHandler?(nil)
            return
        }
        viewSizeHandler?(CGSize(width: ScreenImageView.wholePixels(bounds.width, displayScale), height: ScreenImageView.wholePixels(bounds.height, displayScale)))
    }
    
    private static func wholePixels(_ length: CGFloat, _ displayScale: CGFloat) -> CGFloat {
        return (length * displayScale + 0.01).rounded(.down)
    }
    
    // Points per pixel of the machine.
    static func zoom(for picture: CGSize, in space: CGSize, displayScale: CGFloat, sharpPixels: Bool) -> CGFloat? {
        guard picture.width > 0 && picture.height > 0 && space.width > 0 && space.height > 0 else { return nil }
        
        if sharpPixels && displayScale > 0 {
            let zoom = min(wholePixels(space.width, displayScale) / picture.width, wholePixels(space.height, displayScale) / picture.height).rounded(.down)
            // If there isn't room for even one, the picture has to be reduced.
            if zoom >= 1 {
                return zoom / displayScale
            }
        }
        return min(space.width / picture.width, space.height / picture.height)
    }
}
