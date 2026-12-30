/*
 KeyboardSize.swift -- Size of the On-Screen Keyboard in Landscape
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

enum KeyboardSize: String, CaseIterable, CustomStringConvertible {
    case small // as large as in portrait
    case medium // half way between the other two
    case large = "normal" // as wide as the window
    
    static var current: KeyboardSize {
        get { return Defaults.standard.keyboardSize.flatMap({ KeyboardSize(rawValue: $0) }) ?? .medium }
        set { Defaults.standard.keyboardSize = newValue.rawValue }
    }
    
    var description: String {
        switch self {
        case .small:
            return "Small"
        case .medium:
            return "Medium"
        case .large:
            return "Large"
        }
    }
    
    // A screen with a keyboard of this size at the bottom, for the menu of the keyboard button.
    var icon: UIImage {
        let size = CGSize(width: 28, height: 22)
        let width: CGFloat
        switch self {
        case .small:
            width = 14
        case .medium:
            width = 18
        case .large:
            width = 22
        }
        
        return UIGraphicsImageRenderer(size: size).image { _ in
            let screen = UIBezierPath(roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), cornerRadius: 3)
            screen.lineWidth = 1.5
            UIColor.black.setStroke()
            screen.stroke()
            let height = width * 0.42
            UIColor.black.setFill()
            UIBezierPath(roundedRect: CGRect(x: (size.width - width) / 2, y: size.height - 3 - height, width: width, height: height), cornerRadius: 1).fill()
        }.withRenderingMode(.alwaysTemplate)
    }
    
    // How much lower the keyboard may get if that gives the picture a larger whole zoom.
    private static let tolerance: CGFloat = 0.035
    
    // window: the size of the whole window
    // room: the height for picture and keyboard together
    // picture: what has to fit into the space for the picture, in pixels of the machine; nil if any zoom is fine
    func height(aspectRatio: CGFloat, window: CGSize, room: CGFloat, picture: CGSize?, displayScale: CGFloat) -> CGFloat {
        let fullHeight = window.width / aspectRatio
        guard window.width > window.height && window.height > 0 else { return fullHeight }
        
        let small = window.height / window.width
        let height: CGFloat
        switch self {
        case .large:
            height = fullHeight
        case .medium:
            height = fullHeight * (1 + small) / 2
        case .small:
            height = fullHeight * small
        }
        
        guard let picture = picture, picture.width > 0 && picture.height > 0 && displayScale > 0 else { return height }
        
        func zoom(_ keyboardHeight: CGFloat) -> CGFloat {
            return min(window.width * displayScale / picture.width, (room - keyboardHeight) * displayScale / picture.height).rounded(.down)
        }
        let better = zoom(height * (1 - KeyboardSize.tolerance))
        guard better >= 1 && better > zoom(height) else { return height }

        return ((room - better * picture.height / displayScale) * displayScale).rounded(.down) / displayScale
    }
}
