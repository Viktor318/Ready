/*
 EmulatorViewController.swift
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
import AVFoundation
import GameController
import MobileCoreServices

import C64UIComponents
import Emulator
import Atari800
import FuseZX
import ViceC64
import ViceC128
import VicePlus4
import ViceVIC20
import X16
import ZX81

struct DisplayScreensItem: CustomStringConvertible {
    var value: MachineConfigOld.DisplayedScreens
    var label: String
    
    var description: String {
        return label
    }
}

class EmulatorViewController: FullScreenViewController, KeyboardViewDelegate, SeguePreparer, UIGestureRecognizerDelegate {
    enum SegueType: String {
        case borderMode
        case displayScreens
        case diskDrive8Control
        case diskDrive9Control
        case diskDrive10Control
        case diskDrive11Control
        case inputMapping
        case machineParts
        case singularAdapterMode
        
        var unit: Int? {
            switch self {
            case .diskDrive8Control:
                return 8
            case .diskDrive9Control:
                return 9
            case .diskDrive10Control:
                return 10
            case .diskDrive11Control:
                return 11
            default:
                return nil
            }
        }
    }
    
    @IBOutlet weak var stackView: UIStackView!
    @IBOutlet weak var imageView: ScreenImageView!
    @IBOutlet weak var imageView2: ScreenImageView!
    @IBOutlet weak var keyboardView: KeyboardView!
    @IBOutlet weak var joystickButtonItem: UIBarButtonItem!
    @IBOutlet weak var keyboardButton: UIBarButtonItem!
    @IBOutlet weak var freezeButton: UIBarButtonItem!
    @IBOutlet weak var displayScreensButton: UIBarButtonItem!
    @IBOutlet weak var tapeStatus: TapeStatusView!
    @IBOutlet var drive8Status: DriveStatusView!
    @IBOutlet var drive9Status: DriveStatusView!
    @IBOutlet var drive10Status: DriveStatusView!
    @IBOutlet var drive11Status: DriveStatusView!
    @IBOutlet var singularStatus: SingularAdapterStatusView!
    @IBOutlet weak var statusBarView: UIView!
    @IBOutlet weak var safeInsetView: UIView!
    @IBOutlet weak var screenshotFlashView: UIView!
    @IBOutlet weak var safeInsetHeight: NSLayoutConstraint!
    @IBOutlet weak var mouseJoystickButton: UIBarButtonItem!
    @IBOutlet weak var controllerView: VirtualControlsView!
    @IBOutlet weak var saveTopConstraint: NSLayoutConstraint!
    @IBOutlet weak var fullscreenTopConstraint: NSLayoutConstraint!
    @IBOutlet weak var controllerViewTopConstraint: NSLayoutConstraint!
    
    private var driveStatus = [DriveStatusView]()
    
    var gameViewItem: GameViewItem?
    var toolsMode = false
    var selectedMedia: MediaItem?
    var emulator: Emulator?
    var running = false
    var machine = MachineOld()
    
    private var controllers = [GCController : MfiInputDevice]()
    
    private var keyPressTranslator: KeyPressTranslator?
    private var computer: Computer?
    
    // The settings can change while the machine runs.
    private var keyClickEnabled: Bool {
        guard let computer = computer else { return false }
        return KeyClick.isEnabled(for: computer)
    }
        
    override func viewSafeAreaInsetsDidChange() {
        updateSafeInsetHeight()
        updateKeyboardSize()
    }
    
    // Nothing of the machine is where the home indicator is. Without one there is no need for more space, either.
    private func updateSafeInsetHeight() {
        let inset = view.safeAreaInsets.bottom
        let space = keyboardView.isHidden || inset <= 0 ? 0 : keyboardView.keyboard?.spaceBelow ?? 0
        if safeInsetHeight.constant != inset + space {
            safeInsetHeight.constant = inset + space
        }
    }
    
    override func viewDidLoad() {
        driveStatus = [ drive8Status, drive9Status, drive10Status, drive11Status ]
        controllerView.topOffset = controllerViewTopConstraint.constant
        addJoystickButton()
        addFullScreenButtons()
        addSettingsButton()
        controllerView.modeChangeHandler = { [weak self] _ in
            self?.updateJoystick()
        }
        updateJoystick()
        
        for (index, view) in [imageView, imageView2].enumerated() {
            view?.viewSizeHandler = { [weak self] size in
                self?.emulator?.set(viewSize: size, forScreen: index)
            }
        }
    }
    
    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        updateKeyboardSize()
        updateKeyboardSizeMenu()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        navigationItem.title = gameViewItem?.title
        
        keyboardView.delegate = self

        guard !running else { return }
        
        if let gameViewItem = gameViewItem {
            machine = gameViewItem.machine
            machine.directoryURL = gameViewItem.directoryURL
            
            if let mediaItem = selectedMedia {
                if gameViewItem.type == .inbox {
                    // These files don't belong together: starting one must not run another.
                    // Other disks can stay, they are only offered for swapping.
                    machine.mediaItems.removeAll(where: { !(mediaItem is DiskImage && $0 is DiskImage) })
                }
                if let index = machine.mediaItems.firstIndex(where: { $0.url == mediaItem.url }) {
                    machine.mediaItems.remove(at: index)
                }
                machine.mediaItems.insert(mediaItem, at: 0)
            }
        }
        else {
            machine = MachineOld()
        }
        
        if toolsMode {
            if let cartridge = Tools.standard.selectedCartridge {
                machine.mediaItems.insert(cartridge, at: 0)
            }
            machine.autostart = false
        }

        switch machine.specification.computer.model.type {
        case .atari8Bit:
            emulator = Atari800()
        case .c64:
            emulator = ViceC64.Vice()
        case .c128:
            emulator = ViceC128.Vice()
        case .plus4:
            emulator = VicePlus4.Vice()
        case .spectrum:
            emulator = FuseZX.Fuse()
        case .vic:
            emulator = ViceVIC20.Vice()
        case .x16:
            emulator = X16()
        case .zx81:
            emulator = ZX81()
        }
        machine.vice = emulator
        
        _keyboardCommands.removeAll()
        preapareKeyPressTranslator()
        
        let computer = machine.specification.computer
        statusBarView.backgroundColor = computer.caseColor
        keyboardView.backgroundColor = computer.caseColor
        keyboardView.keyboard = computer.keyboard
        self.computer = computer
        if keyClickEnabled {
            KeyClick.shared.prepare()
        }
        safeInsetView.backgroundColor = computer.caseColor
        
        if view.frame.width > view.frame.height || computer.keyboard == nil {
            keyboardView.isHidden = true
        }

        if gameViewItem?.type != .tools && toolsMode {
            machine.mediaItems.append(contentsOf: Tools.standard.mediaItems)
        }
        
        machine.mountDisks()
        
        for index in (0 ..< driveStatus.count) {
            if machine.diskDrives.count > index && machine.diskDrives[index].hasStatus {
                driveStatus[index].configureFrom(drive: machine.diskDrives[index])
                driveStatus[index].isHidden = false
            }
            else {
                driveStatus[index].isHidden = true
            }
        }
        
        if machine.userPortModule?.moduleType == .singularAdapter {
            singularStatus.isHidden = false
            singularStatus.mode = machine.specification.singularAdapterMode
        }
        else {
            singularStatus.isHidden = true
        }
        
        if let tapeFile = machine.mediaItems.first(where: { $0.connector == .tapeCommodore })?.url, machine.cassetteDrive.hasStatus {
            tapeStatus.ledView?.isRound = true
            tapeStatus.ledView?.darkColor = UIColor(named: "LED 1530 Off")!
            tapeStatus.ledView?.lightColor = UIColor(named: "LED 1530 On")!
            tapeStatus.controlView?.image = UIImage(named: "Tape Stop")
            tapeStatus.showCounter = tapeFile.pathExtension.lowercased() != "t64"
            tapeStatus.backgroundColor = machine.cassetteDrive.caseColor
        }
        else {
            tapeStatus.isHidden = true
        }
    
        updateBottomViews()
        
        let biosURL = Defaults.biosURL

        // JiffyDOS can't use the datasette.
        if !toolsMode && !machine.mediaItems.contains(where: { $0.connector == .tapeCommodore }) && Defaults.standard.enableJiffyDOS {
            if let romC64 = Defaults.standard.biosJiffyDosC64 {
                if machine.specification.computer.model.type == .c64 {
                    machine.resources[.KernalName] = .String(biosURL.appendingPathComponent(romC64).path)
                }
                if let rom1541 = Defaults.standard.biosJiffyDos1541 {
                    machine.resources[.DosName1541] = .String(biosURL.appendingPathComponent(rom1541).path)
                }
                if let rom1541II = Defaults.standard.biosJiffyDos1541II {
                    machine.resources[.DosName1541II] = .String(biosURL.appendingPathComponent(rom1541II).path)
                }
                if let rom1581 = Defaults.standard.biosJiffyDos1581 {
                    machine.resources[.DosName1581] = .String(biosURL.appendingPathComponent(rom1581).path)
                }
            }
        }
        
        if let rom2000 = Defaults.standard.biosCmdFd2000 {
            machine.resources[.DosName2000] = .String(biosURL.appendingPathComponent(rom2000).path)
        }
        if let rom4000 = Defaults.standard.biosCmdFd4000 {
            machine.resources[.DosName4000] = .String(biosURL.appendingPathComponent(rom4000).path)
        }
        
        machine.resources[.DriveSoundEmulation] = .Bool(Defaults.standard.emulateDriveSounds)

        emulator?.machine = machine
        emulator?.imageViews.append(imageView)
        if emulator?.screens.count ?? 1 > 1 {
            emulator?.imageViews.append(imageView2)
        }
        else {
            imageView2.isHidden = true
        }
        emulator?.delegate = self
       
        updateDisplaySettings()
        NotificationCenter.default.addObserver(self, selector: #selector(updateDisplaySettings), name: UserDefaults.didChangeNotification, object: nil)
    
        if !machine.hasFreeze {
            navigationItem.rightBarButtonItems?.removeAll(where: { $0 == freezeButton })
        }
        if computer.keyboard == nil {
            navigationItem.rightBarButtonItems?.removeAll(where: { $0 == keyboardButton })
            fullScreenKeyboardButton.isHidden = true
        }
        if machine.vice?.screens.count == 1 {
            navigationItem.rightBarButtonItems?.removeAll(where: { $0 == displayScreensButton })
        }
        
        if let game = gameViewItem as? Game {
            game.lastOpened = Date()
        }
        
        do {
            try (UIApplication.shared.delegate as? AppDelegate)?.persistentContainer.viewContext.save()
        }
        catch {
            
        }
        
        NotificationCenter.default.addObserver(self, selector: #selector(controllerWasConnected(_:)), name: .GCControllerDidConnect, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(controllerWasDisconnected(_:)), name: .GCControllerDidDisconnect, object: nil)

        machine.connect(inputDevice: TouchInputDevice(view: controllerView))
        
        for controller in GCController.controllers() {
            connect(controller: controller)
        }
        
        running = true
        emulator?.start()
    }
    
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        
        // viewWillAppear() adds and connects them again
        NotificationCenter.default.removeObserver(self, name: UserDefaults.didChangeNotification, object: nil)
        NotificationCenter.default.removeObserver(self, name: .GCControllerDidConnect, object: nil)
        NotificationCenter.default.removeObserver(self, name: .GCControllerDidDisconnect, object: nil)
        for controller in Array(controllers.keys) {
            disconnect(controller: controller)
        }
        
        emulator?.quit()
        print("releasing emulator")
        emulator = nil
        running = false
    }
    
    var _keyboardCommands = [UIKeyCommand]()
    
    override var keyCommands: [UIKeyCommand]? {
        if (_keyboardCommands.count == 0) {
            _keyboardCommands = [
                UIKeyCommand(title: NSLocalizedString("Reset", comment: ""), action: #selector(resetMachine(_:)), input: "r", modifierFlags: .command, discoverabilityTitle: NSLocalizedString("Reset", comment: ""))
            ]
            
            if machine.hasFreeze {
                _keyboardCommands.append(UIKeyCommand(title: NSLocalizedString("Freeze", comment: ""), action: #selector(freezeMachine(_:)), input: "z", modifierFlags: .command, discoverabilityTitle: NSLocalizedString("Freeze", comment: "")))
            }
        }
        return _keyboardCommands
    }
        

    @IBAction func toggleKeyboard(_ sender: Any) {
        UIView.animate(withDuration: 0.3) {
            self.keyboardView.isHidden = !self.keyboardView.isHidden
            self.updateBottomViews()
            self.stackView.layoutIfNeeded()
        }
    }
    
    // In portrait there is only one size, so there is no menu.
    private func updateKeyboardSizeMenu() {
        let hasMenu = view.bounds.width > view.bounds.height && keyboardView.keyboard != nil
        guard hasMenu != (fullScreenKeyboardButton.menu != nil) else { return }
        
        let menu = hasMenu ? keyboardSizeMenu() : nil
        // A tap still shows or hides the keyboard, the menu opens when the button is held.
        keyboardButton?.menu = menu
        fullScreenKeyboardButton.menu = menu
    }
    
    private func keyboardSizeMenu() -> UIMenu {
        // made anew each time it opens, for the check mark
        let sizes = UIDeferredMenuElement.uncached { [weak self] completion in
            completion(KeyboardSize.allCases.map({ size in
                UIAction(title: NSLocalizedString(size.description, comment: ""), image: size.icon, state: size == KeyboardSize.current ? .on : .off) { _ in
                    self?.showKeyboard(size: size)
                }
            }))
        }
        return UIMenu(title: NSLocalizedString("Keyboard Size", comment: ""), children: [sizes])
    }
    
    private func showKeyboard(size: KeyboardSize) {
        UIView.animate(withDuration: 0.3) {
            KeyboardSize.current = size
            if self.keyboardView.isHidden {
                self.keyboardView.isHidden = false
            }
            self.updateBottomViews()
            self.stackView.layoutIfNeeded()
        }
    }
    
    // MARK: - Joystick
    
    private let joystickButton = UIButton(type: .system)
    private let fullScreenJoystickButton = UIButton(type: .system)
    
    // A bar button item can't tell a tap from a long press, a button in it can.
    private func addJoystickButton() {
        for button in [joystickButton, fullScreenJoystickButton] {
            var configuration = UIButton.Configuration.plain()
            configuration.image = UIImage(named: "Joystick")?.withRenderingMode(.alwaysTemplate)
            configuration.contentInsets = .zero
            configuration.background.cornerRadius = button === joystickButton ? 8 : 22
            button.configuration = configuration
            button.translatesAutoresizingMaskIntoConstraints = false
            button.accessibilityLabel = NSLocalizedString("Joystick", comment: "")
            button.addTarget(self, action: #selector(toggleJoystick(_:)), for: .touchUpInside)
            button.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(joystickButtonHeld(_:))))
            NSLayoutConstraint.activate([
                button.widthAnchor.constraint(equalToConstant: 44),
                button.heightAnchor.constraint(equalToConstant: button === joystickButton ? 36 : 44)
            ])
        }
        joystickButtonItem.customView = joystickButton
    }
    
    @objc func toggleJoystick(_ sender: UIButton) {
        // The touch screen isn't connected as a joystick, but maybe as a mouse, or a game controller took the only port.
        guard controllerView.currentMode == .joystick else {
            performSegue(withIdentifier: SegueType.inputMapping.rawValue, sender: sender)
            return
        }
        Defaults.standard.showJoystick = !Defaults.standard.showJoystick
        updateJoystick()
    }
    
    @objc func joystickButtonHeld(_ sender: UILongPressGestureRecognizer) {
        guard sender.state == .began, presentedViewController == nil else { return }
        performSegue(withIdentifier: SegueType.inputMapping.rawValue, sender: sender.view)
    }
    
    private func updateJoystick() {
        let showsJoystick = Defaults.standard.showJoystick
        if controllerView.showsJoystick != showsJoystick {
            controllerView.showsJoystick = showsJoystick
        }
        controllerView.joystickView.size = CGFloat(Defaults.standard.joystickSize) / 100
        controllerView.joystickView.strength = CGFloat(Defaults.standard.joystickStrength) / 100
        
        let isOn = showsJoystick && controllerView.currentMode == .joystick
        joystickButton.configuration?.baseForegroundColor = isOn ? .systemBackground : nil
        joystickButton.configuration?.background.backgroundColor = isOn ? .tintColor : .clear
        fullScreenJoystickButton.configuration?.baseForegroundColor = isOn ? UIColor(white: 0.16, alpha: 1) : .white
        fullScreenJoystickButton.configuration?.background.backgroundColor = isOn ? .white : .clear
        for button in [joystickButton, fullScreenJoystickButton] {
            button.accessibilityTraits = isOn ? [.button, .selected] : .button
        }
    }
    
    @IBAction func takeScreenshot(_ sender: Any) {
        guard let gameViewItem = gameViewItem else { return }
        for view in [imageView, imageView2] {
            guard view?.isHidden ?? true == false else { continue }
            guard let ciImage = view?.image?.ciImage else { continue }
            let tempURL = gameViewItem.directoryURL.appendingPathComponent(UUID().uuidString + ".png")
            let context = CIContext(options: nil)
            guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else { continue }
            guard let destination = CGImageDestinationCreateWithURL(tempURL as CFURL, kUTTypePNG, 1, nil) else { continue }
            CGImageDestinationAddImage(destination, cgImage, nil)
            CGImageDestinationFinalize(destination)
            gameViewItem.addScreenshot(url: tempURL)
        }
        UIView.animate(withDuration: 0.1, animations: {
            self.screenshotFlashView.alpha = 1.0
        }, completion: { finished in
            if finished {
                UIView.animate(withDuration: 0.3) {
                    self.screenshotFlashView.alpha = 0.0
                }
            }
        })
    }

    @IBAction func freezeMachine(_ sender: Any) {
        emulator?.freeze()
    }

    @IBAction func resetMachine(_ sender: Any) {
        emulator?.reset()
    }
        
    // MARK: - Navigation

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard let segueType = segueType(from: segue) else { return }
        
        switch segueType {
        case .borderMode:
            guard let destination = segue.destination as? SingleSelectionTableViewController else { return }
            // TODO: add row to revert to default
            destination.items = MachineConfigOld.BorderMode.allCases
            destination.dismissOnSelection = true
            destination.selectedRow = MachineConfigOld.BorderMode.allCases.firstIndex(where: { $0 == machine.specification.borderMode })
            destination.selected = { value in
                guard let mode = value as? MachineConfigOld.BorderMode else { return }
                self.machine.change(borderMode: mode)
            }
            
        case .displayScreens:
            guard let destination = segue.destination as? SingleSelectionTableViewController else { return }
            guard let screens = emulator?.screens else { return }
            var items = [
                DisplayScreensItem(value: .auto, label: "Automatic"),
                DisplayScreensItem(value: .all, label: "All")
            ]
            for (index, name) in screens.enumerated() {
                items.append(DisplayScreensItem(value: .screen(index), label: name))
            }
            let currentValue = machine.specification.displayedScreens
            destination.items = items
            destination.selectedRow = items.firstIndex(where: { $0.value == currentValue })
            destination.dismissOnSelection = true
            destination.selected = { item in
                guard let item = item as? DisplayScreensItem else { return }
                self.machine.change(displayedScreens: item.value)
            }

        case .diskDrive8Control, .diskDrive9Control, .diskDrive10Control, .diskDrive11Control:
            guard let destination = segue.destination as? SelectDiskViewController, let emulator = emulator,
                let unit = segueType.unit else { return }

            let drive = emulator.machine.diskDrives[unit - 8]
            destination.drive = drive
            destination.unit = unit
            destination.diskImages = emulator.machine.mediaItems.filter({ drive.supports(image: $0) })
            destination.currentDiskImage = drive.image as? MediaItem
            //destination.status = String(cString: drive_get_status(Int32(unit)))

            destination.changeCallback = { diskImage in
                self.driveStatus[unit - 8].configureFrom(image: diskImage)
                self.emulator?.attach(drive: unit, image: diskImage)
            }
            
        case .inputMapping:
            guard let navigationController = segue.destination as? UINavigationController,
                let destination = navigationController.topViewController as? InputMappingTableViewController else { return }
            destination.inputMapping = machine.inputMapping
            if let button = sender as? UIView, let popover = navigationController.popoverPresentationController {
                popover.barButtonItem = nil
                popover.sourceView = button
                popover.sourceRect = button.bounds
            }

        case .machineParts:
            guard let navigationController = segue.destination as? UINavigationController, let destination = navigationController.topViewController as? MachinePartsViewController else { return }
            destination.machineSpecification = machine.specification
            destination.machine = machine
            destination.isMachineRunning = true
            destination.changeHandler = { machineSpecification in
                self.machine.update(specification: machineSpecification)
            }
            
        case .singularAdapterMode:
            guard let destination = segue.destination as? SingularAdapterStatusViewController else { return }
            destination.selectedValue = machine.specification.singularAdapterMode
            destination.singularAdapter = machine.userPortModule
            destination.changeCallback = { mode in
                var newSpecification = self.machine.specification
                newSpecification.singularAdapterMode = mode
                self.machine.update(specification: newSpecification)
                self.singularStatus.mode = mode
            }
        }
    }
    
    // MARK: - KeyboardViewDelegate
    
    func pressed(key: Key) {
        if keyClickEnabled {
            KeyClick.shared.press(key)
        }
        emulator?.press(key: key)
    }
    
    func released(key: Key) {
        if keyClickEnabled {
            KeyClick.shared.release(key)
        }
        emulator?.release(key: key)
    }
    
    // MARK: - Settings
    
    private func addSettingsButton() {
        let button = UIBarButtonItem(image: UIImage(systemName: "gearshape"), style: .plain, target: self, action: #selector(showSettings(_:)))
        button.title = NSLocalizedString("Settings", comment: "")
        button.accessibilityLabel = button.title
        
        // to the left of the button for the machine
        var buttons = navigationItem.rightBarButtonItems ?? []
        let index = buttons.firstIndex(where: { $0 == mouseJoystickButton }).map({ $0 + 1 }) ?? buttons.endIndex
        buttons.insert(button, at: index)
        navigationItem.rightBarButtonItems = buttons
    }
    
    // A form sheet doesn't cover this screen completely, so the machine keeps running.
    @objc func showSettings(_ sender: Any) {
        guard let settings = storyboard?.instantiateViewController(withIdentifier: "Settings Navigation") else { return }
        settings.modalPresentationStyle = .formSheet
        present(settings, animated: true)
    }
    
    // MARK: - Full Screen and Status Bar Handling
    
    // With the picture as joystick or light pen, a tap must not hide the bar.
    override var togglesBarOnTap: Bool { return false }
    
    private var fullScreenButtons: UIStackView?
    private lazy var fullScreenKeyboardButton = fullScreenButton(imageName: "keyboard", label: NSLocalizedString("Keyboard", comment: ""), action: #selector(toggleKeyboard(_:)))
    
    private func addFullScreenButtons() {
        let button = UIBarButtonItem(image: UIImage(systemName: "arrow.up.left.and.arrow.down.right"), style: .plain, target: self, action: #selector(enterFullScreen(_:)))
        button.title = NSLocalizedString("Full Screen", comment: "")
        button.accessibilityLabel = button.title
        navigationItem.rightBarButtonItems?.insert(button, at: 0)

        let buttons = UIStackView(arrangedSubviews: [
            fullScreenJoystickButton,
            fullScreenKeyboardButton,
            fullScreenButton(imageName: "arrow.down.right.and.arrow.up.left", label: NSLocalizedString("Leave Full Screen", comment: ""), action: #selector(leaveFullScreen(_:)))
        ])
        buttons.spacing = 6
        buttons.isLayoutMarginsRelativeArrangement = true
        buttons.insetsLayoutMarginsFromSafeArea = false
        buttons.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
        buttons.backgroundColor = UIColor(white: 0.24, alpha: 0.65)
        buttons.layer.cornerRadius = 22
        buttons.isHidden = true
        buttons.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(buttons)
        NSLayoutConstraint.activate([
            buttons.topAnchor.constraint(equalTo: view.topAnchor, constant: 8),
            buttons.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -10)
        ])
        fullScreenButtons = buttons
    }
    
    private func fullScreenButton(imageName: String, label: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: imageName, withConfiguration: UIImage.SymbolConfiguration(pointSize: 20)), for: .normal)
        button.tintColor = .white
        button.accessibilityLabel = label
        button.addTarget(self, action: action, for: .touchUpInside)
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 44),
            button.heightAnchor.constraint(equalToConstant: 44)
        ])
        return button
    }
    
    @objc func enterFullScreen(_ sender: Any) {
        setBarHidden(true, animated: true)
    }
    
    @objc func leaveFullScreen(_ sender: Any) {
        setBarHidden(false, animated: true)
    }
    
    override func statusBarShown() {
        fullscreenTopConstraint.isActive = false
        saveTopConstraint.isActive = true
        fullScreenChanged()
    }
    
    override func statusBarHidden() {
        saveTopConstraint.isActive = false
        fullscreenTopConstraint.isActive = true
        fullScreenChanged()
    }
    
    private func fullScreenChanged() {
        fullScreenButtons?.isHidden = !isBarHidden
        UIView.animate(withDuration: TimeInterval(UINavigationController.hideShowBarDuration)) {
            self.updateBottomViews()
            self.setNeedsStatusBarAppearanceUpdate()
            self.view.layoutIfNeeded()
        }
    }
    
    var haveStatusBar: Bool {
        return !tapeStatus.isHidden || driveStatus.contains(where: { !$0.isHidden })
    }
    
    // The views below the picture depend on each other, so this sets all but the keyboard.
    private func updateBottomViews() {
        let hideStatusBar = !haveStatusBar || isBarHidden
        let hideSafeInset = keyboardView.isHidden && hideStatusBar
        
        // Setting it to the same value again inside an animation confuses UIStackView.
        if statusBarView.isHidden != hideStatusBar {
            statusBarView.isHidden = hideStatusBar
        }
        if safeInsetView.isHidden != hideSafeInset {
            safeInsetView.isHidden = hideSafeInset
        }
        updateSafeInsetHeight()
        updateKeyboardSize()
        setNeedsUpdateOfHomeIndicatorAutoHidden()
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
    }
    
    // The settings can change while the machine runs.
    @objc private func updateDisplaySettings() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async {
                self.updateDisplaySettings()
            }
            return
        }
        
        updateJoystick()
        
        let sharpPixels = Defaults.standard.sharpPixels
        for view in [imageView, imageView2] {
            view?.sharpPixels = sharpPixels
            view?.isSmooth = !sharpPixels && Defaults.standard.videoFilter != "None"
            view?.reportViewSize()
        }
        updateKeyboardSize()
    }
    
    private func updateKeyboardSize() {
        guard let aspectRatio = keyboardView.aspectRatio, view.bounds.width > 0 else { return }
        
        var room = view.bounds.height
        if !isBarHidden {
            room -= view.safeAreaInsets.top
        }
        if !statusBarView.isHidden {
            room -= statusBarView.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).height
        }
        if !safeInsetView.isHidden {
            room -= safeInsetHeight.constant
        }
        
        // Two screens share the width evenly.
        var picture: CGSize?
        if Defaults.standard.sharpPixels, let fitSizes = emulator?.fitSizes {
            let sizes = [imageView, imageView2].enumerated().compactMap({ index, view in view?.isHidden ?? true ? nil : fitSizes[index] })
            if let width = sizes.map({ $0.width }).max(), let height = sizes.map({ $0.height }).max() {
                picture = CGSize(width: width * CGFloat(sizes.count), height: height)
            }
        }
        
        keyboardView.fixedHeight = KeyboardSize.current.height(aspectRatio: aspectRatio, window: view.bounds.size, room: room, picture: picture, displayScale: traitCollection.displayScale)
    }
    
    override var prefersStatusBarHidden: Bool { return isBarHidden }
    
    // The first swipe over the lowest row of keys must not open the Dock.
    // This has no effect while the home indicator hides itself.
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge {
        return isViewLoaded && !keyboardView.isHidden && keyboardView.keyboard?.hasKeysAlongBottom ?? false ? .bottom : []
    }
    
    override var prefersHomeIndicatorAutoHidden: Bool {
        return preferredScreenEdgesDeferringSystemGestures.isEmpty
    }
    
    func connect(controller: GCController) {
        guard controllers[controller] == nil else { return }
        let inputDevice = MfiInputDevice(controller: controller)
        controllers[controller] = inputDevice
        machine.connect(inputDevice: inputDevice)
    }
    
    func disconnect(controller: GCController) {
        guard let inputDevice = controllers[controller] else { return }
        inputDevice.disconnect()
        controllers[controller] = nil
    }
}

extension EmulatorViewController: EmulatorDelegate {
    func pictureSizeChanged() {
        updateKeyboardSize()
    }
    
    func updateDriveStatus(unit: Int, track: Double, led1Intensity: Double, led2Intensity: Double) {
        guard haveStatusBar else { return }
        
        let statusView = driveStatus[unit - 8]
        
        statusView.trackView.currentTrack = track
        statusView.ledViews[0].intensity = led1Intensity
        statusView.ledViews[1].intensity = led2Intensity
    }
    
    func updateTapeStatus(controlStatus: DatasetteControlStatus, isMotorOn: Bool, counter: Double) {
        guard haveStatusBar else { return }

        tapeStatus.counterView?.counter = counter
        tapeStatus.ledView?.intensity = controlStatus == .record ? 1 : 0

        let imageName: String
        switch controlStatus {
        case .forward:
            imageName = "Tape Forward"

        case .rewind:
            imageName = "Tape Rewind"
            
        case .record, .start:
            imageName = "Tape Play"
            
        default:
            imageName = "Tape Stop"
        }
        tapeStatus.controlView?.image = UIImage(named: imageName)
        tapeStatus.isMotorOn = isMotorOn
    }
}


extension EmulatorViewController {
    @objc
    func controllerWasConnected(_ notification: Notification) {
        guard let controller = notification.object as? GCController else { return }
        
        connect(controller: controller)
    }
    
    @objc
    func controllerWasDisconnected(_ notification: Notification) {
        guard let controller = notification.object as? GCController else { return }
        
        disconnect(controller: controller)
    }
}

extension EmulatorViewController: KeyPressTranslatorDelegate {
    func preapareKeyPressTranslator() {
        if var keyboardSymbols = machine.specification.computer.keyboard?.keyboardSymbols {
            // TODO: only for Commodore machines, better moved into Keyboard?
            if Defaults.standard.capsLockAsCommodore {
                keyboardSymbols.modifierMap[.keyboardCapsLock] = .Commodore
            }
            keyPressTranslator = KeyPressTranslator(keyboardSymbols: keyboardSymbols)
            keyPressTranslator?.delegate = self
        }
        else {
            keyPressTranslator = nil
        }
    }
    
    func press(key: Key, delayed: Int) {
        emulator?.press(key: key, delayed: delayed)
    }
    
    func release(key: Key, delayed: Int) {
        emulator?.release(key: key, delayed: delayed)
    }
    
    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        super.pressesBegan(keyPressTranslator?.pressesBegan(presses, with: event) ?? presses, with: event)
    }
    
    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        super.pressesEnded(keyPressTranslator?.pressesEnded(presses, with: event) ?? presses, with: event)
    }
    
    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        super.pressesCancelled(keyPressTranslator?.pressesEnded(presses, with: event) ?? presses, with: event)
    }
}
