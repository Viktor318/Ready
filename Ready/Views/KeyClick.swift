/*
 KeyClick.swift -- Sound of the On-Screen Keyboard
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

import AVFoundation
import Emulator

// The sounds are in Data/keyclick. They are synthesized, not recorded.
class KeyClick {
    static let shared = KeyClick()
    
    enum Sound: String, CaseIterable {
        case strong
        case soft
        
        var label: String {
            switch self {
            case .strong:
                return NSLocalizedString("Strong", comment: "Key click sound")
            case .soft:
                return NSLocalizedString("Soft", comment: "Key click sound")
            }
        }
    }

    private enum Movement: String, CaseIterable {
        case press
        case release
        case spacePress = "space-press"
        case spaceRelease = "space-release"
        case functionPress = "function-press"
        case functionRelease = "function-release"
    }

    private var loadedSound: Sound?
    private var players = [Movement: [AVAudioPlayer]]()
    private var lastIndex = [Movement: Int]()
    
    // The ROMs of these machines already click through the emulated sound.
    static func isEnabled(for type: Computer.ComputerType) -> Bool {
        guard Defaults.standard.keyClick else { return false }
        switch type {
        case .atari8Bit, .spectrum:
            return Defaults.standard.keyClickOnClickingMachines
        case .zx81:
            // a membrane keyboard, which makes no sound
            return false
        default:
            return true
        }
    }
    
    static var sound: Sound {
        get { return Sound(rawValue: Defaults.standard.keyClickSound) ?? .strong }
        set { Defaults.standard.keyClickSound = newValue.rawValue }
    }
    
    // Avoids a delay at the first key.
    func prepare() {
        load(KeyClick.sound)
    }

    func press(_ key: Key? = nil) {
        switch key {
        case .Char(" ")?:
            play(.spacePress)
        case let key? where KeyClick.isFunctionKey(key):
            play(.functionPress)
        default:
            play(.press)
        }
    }
    
    func release(_ key: Key? = nil) {
        guard Defaults.standard.keyClickRelease else { return }
        switch key {
        case .Char(" ")?:
            play(.spaceRelease)
        case let key? where KeyClick.isFunctionKey(key):
            play(.functionRelease)
        default:
            play(.release)
        }
    }
    
    // These sound a little softer. HELP is one of the four function keys of the C16 and the Plus/4.
    private static func isFunctionKey(_ key: Key) -> Bool {
        switch key {
        case .F1, .F2, .F3, .F4, .F5, .F6, .F7, .F8, .F9, .F10, .F11, .F12, .Help:
            return true
        default:
            return false
        }
    }
    
    // One whole key stroke, for the settings.
    func sample() {
        press()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
            self.release()
        }
    }
    
    private func load(_ sound: Sound) {
        guard sound != loadedSound else { return }
        loadedSound = sound
        players.removeAll()
        lastIndex.removeAll()
        
        let directory = Bundle.main.resourceURL?.appendingPathComponent("keyclick")
        for movement in Movement.allCases {
            var variants = [AVAudioPlayer]()
            while let url = directory?.appendingPathComponent("\(sound.rawValue)-\(movement.rawValue)-\(variants.count + 1).wav"),
                let player = try? AVAudioPlayer(contentsOf: url) {
                player.prepareToPlay()
                variants.append(player)
            }
            players[movement] = variants
        }
    }
    
    private func play(_ movement: Movement) {
        load(KeyClick.sound)
        guard let variants = players[movement], !variants.isEmpty else { return }

        // Never the same one twice in a row, that would sound mechanical.
        var index = Int.random(in: 0 ..< variants.count)
        if index == lastIndex[movement] {
            index = (index + 1) % variants.count
        }
        lastIndex[movement] = index
        
        let player = variants[index]
        // Loudness is not perceived linearly.
        player.volume = Float(pow(Double(Defaults.standard.keyClickVolume) / 100, 1.5))
        player.currentTime = 0
        player.play()
    }
}
