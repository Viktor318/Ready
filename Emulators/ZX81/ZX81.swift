/*
 ZX81.swift -- High Level Interface to ZX81 Emulator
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

import Foundation
import Emulator

import ZX81C

@objc public class ZX81: Emulator {
    public init() {
        super.init(emulatorThread: ZX81Thread())
    }
    
    // The half rows of the keyboard as the machine reads them, each from the edge to the middle, see zx81_ios_key().
    private static let matrix: [[Key]] = [
        [.Shift, .Char("z"), .Char("x"), .Char("c"), .Char("v")],
        [.Char("a"), .Char("s"), .Char("d"), .Char("f"), .Char("g")],
        [.Char("q"), .Char("w"), .Char("e"), .Char("r"), .Char("t")],
        [.Char("1"), .Char("2"), .Char("3"), .Char("4"), .Char("5")],
        [.Char("0"), .Char("9"), .Char("8"), .Char("7"), .Char("6")],
        [.Char("p"), .Char("o"), .Char("i"), .Char("u"), .Char("y")],
        [.Return, .Char("l"), .Char("k"), .Char("j"), .Char("h")],
        [.Char(" "), .Char("."), .Char("m"), .Char("n"), .Char("b")]
    ]
    
    private static let codes: [Key: Int32] = {
        var codes = [Key: Int32]()
        for (row, keys) in matrix.enumerated() {
            for (column, key) in keys.enumerated() {
                codes[key] = Int32(row * 8 + column)
            }
        }
        return codes
    }()
    
    // The keyboard and the joystick can hold the same key.
    private var pressedKeys = [Int32: Int]()
    
    private func set(key: Key, pressed: Bool) {
        guard let code = ZX81.codes[key] else { return }
        let count = pressedKeys[code] ?? 0

        if pressed {
            pressedKeys[code] = count + 1
            if count == 0 {
                zx81_ios_key(code, 1)
            }
        }
        else if count > 0 {
            pressedKeys[code] = count - 1
            if count == 1 {
                zx81_ios_key(code, 0)
            }
        }
    }
    
    override public func handle(event: Event) -> Bool {
        switch event {
        case let .joystick(port: _, buttons: buttons, oldButtons: oldButtons):
            // The machine has no joystick port. Interfaces like that of Kempston pressed the cursor keys, and 0 to fire.
            if buttons.left != oldButtons.left {
                set(key: .Char("5"), pressed: buttons.left)
            }
            if buttons.down != oldButtons.down {
                set(key: .Char("6"), pressed: buttons.down)
            }
            if buttons.up != oldButtons.up {
                set(key: .Char("7"), pressed: buttons.up)
            }
            if buttons.right != oldButtons.right {
                set(key: .Char("8"), pressed: buttons.right)
            }
            if buttons.fire != oldButtons.fire {
                set(key: .Char("0"), pressed: buttons.fire)
            }

        case .key(let key, let pressed):
            set(key: key, pressed: pressed)

        case .quit:
            return false
            
        case .reset:
            zx81_ios_reset()
            
        default:
            break
        }
        
        return true
    }
    
    override public func start() {
        super.start()
        
        guard let thread = emulatorThread as? ZX81Thread else { return }
        
        // A .tzx can be for the ZX81 or for the ZX Spectrum.
        let program = machine.mediaItems.first(where: { $0.connector == .tapeZX81 }) ?? machine.mediaItems.first(where: { $0.connector == .tapeSpectrum })
        thread.programPath = program?.url?.path
        thread.start()
    }
}
