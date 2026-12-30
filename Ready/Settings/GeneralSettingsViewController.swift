/*
 GeneralSettingsViewController.swift
 Copyright (C) 2019-2020 Dieter Baron
 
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

class GeneralSettingsViewController: UIViewController {
    enum ReuseIdentifier: String {
        case Choice
        case Enum
        case Slider
        case Switch
     }
    
    struct Row {
        var name: String
        var reuseIdentifier: ReuseIdentifier
        var defaultsKey: Defaults.Key?
    }
    
    struct Section {
        var title: String?
        var footer: String?
        var rows: [Row]
    }
    
    private let keyClickSection = 3

    var sections: [Section] {
        return [pictureSection, joystickSection, generalSection, Section(title: "Key Click", footer: "Only for the on-screen keyboard. The later ZX Spectrums and the Atari click by themselves, so they have no extra sound unless you turn it on. The ZX81 and the ZX Spectrum with rubber keys are always silent.", rows: Defaults.standard.keyClick ? keyClickRows : [keyClickRows[0]])]
    }
    
    private let keyClickRows = [
        Row(name: "Sound When a Key Is Pressed", reuseIdentifier: .Switch, defaultsKey: .KeyClick),
        Row(name: "Sound", reuseIdentifier: .Choice, defaultsKey: .KeyClickSound),
        Row(name: "Volume", reuseIdentifier: .Slider, defaultsKey: .KeyClickVolume),
        Row(name: "Sound When a Key Is Released", reuseIdentifier: .Switch, defaultsKey: .KeyClickRelease),
        Row(name: "Also on ZX Spectrum+, 128k, +2 and Atari", reuseIdentifier: .Switch, defaultsKey: .KeyClickOnClickingMachines)
    ]
    
    private let pictureSection =
        Section(title: nil, footer: "With sharp pixels every pixel has the same size, so the letters are even; the picture may be a little smaller than the space for it.", rows: [
            Row(name: "Border Mode", reuseIdentifier: .Enum, defaultsKey: nil),
            Row(name: "Sharp Pixels", reuseIdentifier: .Switch, defaultsKey: .SharpPixels),
            Row(name: "Video Scaling", reuseIdentifier: .Enum, defaultsKey: .VideoFilter),
            Row(name: "Keyboard Size in Landscape", reuseIdentifier: .Enum, defaultsKey: .KeyboardSize)
        ])
    
    private let joystickSection =
        Section(title: "On-Screen Joystick", footer: nil, rows: [
            Row(name: "Size", reuseIdentifier: .Slider, defaultsKey: .JoystickSize),
            Row(name: "Strength", reuseIdentifier: .Slider, defaultsKey: .JoystickStrength)
        ])
    
    private let generalSection =
        Section(title: nil, footer: nil, rows: [
            Row(name: "Emulate Drive Sounds", reuseIdentifier: .Switch, defaultsKey: .EmulateDriveSounds),
            Row(name: "Enable JiffyDOS", reuseIdentifier: .Switch, defaultsKey: .EnableJiffyDos),
            Row(name: "Accellerate Tape Loading on ZX Spectrum", reuseIdentifier: .Switch, defaultsKey: .SpectrumAccellerateTape),
            Row(name: "Use Caps Lock as Commodore Key", reuseIdentifier: .Switch, defaultsKey: .CapsLockAsCommodore)
        ])
    
    struct BorderMode: Equatable, CustomStringConvertible {
        var name: String { return value.label }
        var value: MachineConfigOld.BorderMode
        
        var description: String {
            return name
        }
    }
    
    let borderModes = MachineConfigOld.BorderMode.allCases.map({ BorderMode(value: $0) })
    
    let videoFilters = [
        "None",
        "Linear"
    ]
    
    var machineSpecification: MachineSpecification = Defaults.standard.machineSpecification

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        // Get the new view controller using segue.destination.
        // Pass the selected object to the new view controller.
    }
    
    @IBAction func done(_ sender: Any) {
        dismiss(animated: true)
    }
}

extension GeneralSettingsViewController: UITableViewDelegate, UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return sections[section].rows.count
    }
    
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        // nil results in no visual separation of the groups
        return sections[section].title.map({ NSLocalizedString($0, comment: "") })
    }
    
    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        return sections[section].footer.map({ NSLocalizedString($0, comment: "") })
    }
    
    // The storyboard sets fixed heights, too small for the text.
    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return sections[section].title == nil ? 18 : UITableView.automaticDimension
    }
    
    func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        return sections[section].footer == nil ? 18 : UITableView.automaticDimension
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let row = rowFor(indexPath: indexPath)
        let name = NSLocalizedString(row.name, comment: "")
        
        switch row.reuseIdentifier {
        case .Choice:
            let cell = tableView.dequeueReusableCell(withIdentifier: ChoiceTableViewCell.identifier) as? ChoiceTableViewCell ?? ChoiceTableViewCell(style: .default, reuseIdentifier: ChoiceTableViewCell.identifier)
            let sounds = KeyClick.Sound.allCases
            cell.configure(title: name, choices: sounds.map({ $0.label }), selected: sounds.firstIndex(of: KeyClick.sound) ?? 0)
            cell.changeHandler = { index in
                KeyClick.sound = sounds[index]
                KeyClick.shared.sample()
            }
            return cell
            
        case .Slider:
            let cell = tableView.dequeueReusableCell(withIdentifier: SliderTableViewCell.identifier) as? SliderTableViewCell ?? SliderTableViewCell(style: .default, reuseIdentifier: SliderTableViewCell.identifier)
            // The cells are reused, so each case sets both handlers.
            switch row.defaultsKey {
            case .JoystickSize?:
                cell.configure(title: name, value: Defaults.standard.joystickSize, range: 50 ... 150)
                cell.changeHandler = { value in
                    Defaults.standard.joystickSize = value
                }
                cell.finishedHandler = nil
                
            case .JoystickStrength?:
                cell.configure(title: name, value: Defaults.standard.joystickStrength, range: 10 ... 100)
                cell.changeHandler = { value in
                    Defaults.standard.joystickStrength = value
                }
                cell.finishedHandler = nil
                
            default:
                cell.configure(title: name, value: Defaults.standard.keyClickVolume, range: 5 ... 100, image: UIImage(systemName: "speaker.fill"))
                cell.changeHandler = { value in
                    Defaults.standard.keyClickVolume = value
                }
                cell.finishedHandler = {
                    KeyClick.shared.sample()
                }
            }
            return cell
            
        default:
            break
        }

        let cell = tableView.dequeueReusableCell(withIdentifier: row.reuseIdentifier.rawValue, for: indexPath)
        
        switch row.reuseIdentifier {
        case .Choice, .Slider:
            break
            
        case .Enum:
            cell.textLabel?.text = name
            cell.detailTextLabel?.text = currentChoiceFor(row: row).map({ NSLocalizedString($0, comment: "") })

        case .Switch:
            guard let cell = cell as? SwitchTableViewCell else { break }
            cell.titleLabel?.text = name
            guard let key = row.defaultsKey else { break }
            cell.switcher?.isOn = Defaults.standard.boolValue(for: key)
            cell.changeHandler = { [weak self] value in
                Defaults.standard.set(value: value, for: key)
                if key == .KeyClick, let self = self {
                    let rows = (1 ..< self.keyClickRows.count).map({ IndexPath(row: $0, section: self.keyClickSection) })
                    if value {
                        tableView.insertRows(at: rows, with: .fade)
                    }
                    else {
                        tableView.deleteRows(at: rows, with: .fade)
                    }
                }
                if value && (key == .KeyClick || key == .KeyClickRelease) {
                    KeyClick.shared.sample()
                }
            }
        }
        return cell
    }

    func tableView(_ tableView: UITableView, willSelectRowAt indexPath: IndexPath) -> IndexPath? {
        let row = rowFor(indexPath: indexPath)
        
        switch row.reuseIdentifier {
        case .Enum:
            return indexPath
            
        case .Choice, .Slider, .Switch:
            return nil
        }
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let row = rowFor(indexPath: indexPath)

        switch row.reuseIdentifier {
        case .Enum:
            switch row.defaultsKey {
            case nil:
                presentEnumChooser(title: NSLocalizedString("Border Mode", comment: ""), choices: borderModes, selectedRow: currentChoiceIndexFor(row: row)) { _, choice in
                    guard let choice = choice as? BorderMode else { return }
                    self.machineSpecification.borderMode = choice.value
                    do {
                        try self.machineSpecification.save()
                    }
                    catch { }
                    tableView.reloadRows(at: [indexPath], with: .automatic)
                }
                
            case .VideoFilter?:
                presentEnumChooser(title: NSLocalizedString("Video Scaling", comment: ""), choices: videoFilters, selectedRow: currentChoiceIndexFor(row: row)) { _, choice in
                    guard let choice = choice as? String else { return }
                    Defaults.standard.videoFilter = choice
                    tableView.reloadRows(at: [indexPath], with: .automatic)
                }
                
            case .KeyboardSize?:
                presentEnumChooser(title: NSLocalizedString(row.name, comment: ""), choices: KeyboardSize.allCases, selectedRow: currentChoiceIndexFor(row: row)) { _, choice in
                    guard let choice = choice as? KeyboardSize else { return }
                    KeyboardSize.current = choice
                    tableView.reloadRows(at: [indexPath], with: .automatic)
                }
                
            default:
                break
            }
            tableView.deselectRow(at: indexPath, animated: true)

        case .Choice, .Slider, .Switch:
            break
        }
    }
    
    private func rowFor(indexPath: IndexPath) -> Row {
        return sections[indexPath.section].rows[indexPath.row]
    }
    
    private func currentChoiceIndexFor(row: Row) -> Int {
        switch row.defaultsKey {
        case nil:
            let currentValue = machineSpecification.borderMode
            return borderModes.firstIndex(where: { $0.value == currentValue }) ?? 0
            
        case .VideoFilter?:
            let currentValue = Defaults.standard.videoFilter
            return videoFilters.firstIndex(where: { $0 == currentValue }) ?? 0
            
        case .KeyboardSize?:
            return KeyboardSize.allCases.firstIndex(of: KeyboardSize.current) ?? 0

        default:
            return 0
        }
    }
    
    private func currentChoiceFor(row: Row) -> String? {
        switch row.defaultsKey {
        case nil:
            return borderModes[currentChoiceIndexFor(row: row)].name
        case .VideoFilter?:
            return videoFilters[currentChoiceIndexFor(row: row)]
            
        case .KeyboardSize?:
            return KeyboardSize.current.description

        default:
            return nil
        }
    }
    
    private func presentEnumChooser(title: String, choices: [Any], selectedRow: Int, changeHandler: @escaping ((Int, Any) -> ())) {
        guard let controller = UIStoryboard(name: "Main", bundle: nil).instantiateViewController(withIdentifier: "EnumChooser") as? EnumChooserViewController else { return }
        
        controller.title = title
        controller.choices = choices
        controller.selectedRow = selectedRow
        controller.changeHandler = changeHandler
        
        navigationController?.pushViewController(controller, animated: true)
    }
}
