/*
 TextSize.swift -- Follow the Text Size Set on the iPad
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

/*
 The storyboard and the views use fixed font sizes, which are what is shown at the default text size.
 These helpers scale them the way the system scales its own text styles.
 In the storyboard, set the user defined runtime attribute "followsTextSize".
 */

public extension UIFont {
    // Must be called on a font that hasn't been scaled yet.
    var scaledForTextSize: UIFont {
        return metrics.scaledFont(for: self)
    }

    func scaledForTextSize(maximum: CGFloat) -> UIFont {
        return metrics.scaledFont(for: self, maximumPointSize: maximum)
    }

    private var metrics: UIFontMetrics {
        // Titles grow slower than body text.
        return UIFontMetrics(forTextStyle: pointSize >= 20 ? .title1 : .body)
    }
}

public extension CGFloat {
    // Grows with the text size, but never gets smaller than the value itself.
    var scaledForTextSize: CGFloat {
        return Swift.max(self, UIFontMetrics(forTextStyle: .body).scaledValue(for: self))
    }
}

public extension UILabel {
    @IBInspectable var followsTextSize: Bool {
        get {
            return adjustsFontForContentSizeCategory
        }
        set {
            guard newValue && !adjustsFontForContentSizeCategory else { return }
            setScaledFont(font)
        }
    }

    func setScaledFont(_ font: UIFont) {
        self.font = font.scaledForTextSize
        adjustsFontForContentSizeCategory = true
    }
}

public extension UITextField {
    @IBInspectable var followsTextSize: Bool {
        get {
            return adjustsFontForContentSizeCategory
        }
        set {
            guard newValue && !adjustsFontForContentSizeCategory, let font = font else { return }
            self.font = font.scaledForTextSize
            adjustsFontForContentSizeCategory = true
        }
    }
}

public extension UIButton {
    @IBInspectable var followsTextSize: Bool {
        get {
            return titleLabel?.adjustsFontForContentSizeCategory ?? false
        }
        set {
            guard newValue, let label = titleLabel, !label.adjustsFontForContentSizeCategory else { return }
            let size = label.font.pointSize
            label.followsTextSize = true
            // If there isn't enough room, rather use the original size than cut off the title.
            if label.font.pointSize > size {
                label.adjustsFontSizeToFitWidth = true
                label.minimumScaleFactor = size / label.font.pointSize
            }
        }
    }
}

public extension UITableView {
    // Rows get their height from their contents, but the storyboard sets a fixed height for section headers.
    @IBInspectable var followsTextSize: Bool {
        get {
            return false
        }
        set {
            guard newValue && sectionHeaderHeight > 0 else { return }
            sectionHeaderHeight = sectionHeaderHeight.scaledForTextSize
        }
    }
}
