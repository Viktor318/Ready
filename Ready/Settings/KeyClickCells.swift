/*
 KeyClickCells.swift -- Slider and Choice in a Settings List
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
import C64UIComponents

class SliderTableViewCell: UITableViewCell {
    static let identifier = "Slider"
    
    private let titleLabel = UILabel()
    private let slider = UISlider()
    private let valueLabel = UILabel()
    
    private let step = 5
    private(set) var value = 0
    
    // Called while dragging, whenever the value changes.
    var changeHandler: ((_ value: Int) -> ())?
    // Called when the slider is let go.
    var finishedHandler: (() -> ())?
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        
        selectionStyle = .none
        titleLabel.setScaledFont(UIFont.systemFont(ofSize: 17))
        titleLabel.numberOfLines = 0
        let valueFont = UIFont.monospacedDigitSystemFont(ofSize: 15, weight: .regular).scaledForTextSize
        valueLabel.font = valueFont
        valueLabel.textColor = UIColor.secondaryLabel
        valueLabel.textAlignment = .right
        slider.tintColor = nil
        slider.addTarget(self, action: #selector(sliderMoved), for: .valueChanged)
        slider.addTarget(self, action: #selector(sliderReleased), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        
        let stackView = UIStackView(arrangedSubviews: [titleLabel, slider, valueLabel])
        stackView.alignment = .center
        stackView.spacing = 12
        stackView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stackView)
        titleLabel.setContentHuggingPriority(.required, for: .horizontal)
        // Higher than the slider, which always keeps its minimum width, though.
        titleLabel.setContentCompressionResistancePriority(.defaultHigh + 1, for: .horizontal)
        let minimumHeight = contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 43.5)
        minimumHeight.priority = .required - 1
        let valueWidth = ("100%" as NSString).size(withAttributes: [.font: valueFont]).width
        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            stackView.topAnchor.constraint(equalTo: contentView.topAnchor),
            stackView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            minimumHeight,
            titleLabel.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 8),
            slider.widthAnchor.constraint(greaterThanOrEqualToConstant: 120),
            valueLabel.widthAnchor.constraint(equalToConstant: max(48, valueWidth.rounded(.up) + 4))
        ])
    }
    
    required init?(coder: NSCoder) {
        fatalError("not used from a storyboard")
    }
    
    func configure(title: String, value: Int, range: ClosedRange<Int>, image: UIImage? = nil) {
        titleLabel.text = title
        slider.accessibilityLabel = title
        slider.minimumValue = Float(range.lowerBound)
        slider.maximumValue = Float(range.upperBound)
        slider.minimumValueImage = image
        slider.value = Float(value)
        show(value)
    }
    
    private func show(_ newValue: Int) {
        value = newValue
        valueLabel.text = "\(newValue)%"
    }
    
    @objc private func sliderMoved() {
        let newValue = Int((slider.value / Float(step)).rounded()) * step
        guard newValue != value else { return }
        show(newValue)
        changeHandler?(newValue)
    }
    
    @objc private func sliderReleased() {
        slider.value = Float(value)
        finishedHandler?()
    }
}

class ChoiceTableViewCell: UITableViewCell {
    static let identifier = "Choice"
    
    private let titleLabel = UILabel()
    private let control = UISegmentedControl()
    
    var changeHandler: ((_ index: Int) -> ())?
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        
        selectionStyle = .none
        titleLabel.setScaledFont(UIFont.systemFont(ofSize: 17))
        titleLabel.numberOfLines = 0
        // Keep the system's look at the default text size.
        let choiceFont = UIFont.systemFont(ofSize: 13).scaledForTextSize(maximum: 20)
        if choiceFont.pointSize != 13 {
            control.setTitleTextAttributes([.font: choiceFont], for: .normal)
            control.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 13, weight: .medium).scaledForTextSize(maximum: 20)], for: .selected)
        }
        control.addTarget(self, action: #selector(controlChanged), for: .valueChanged)
        
        for view in [titleLabel, control] {
            view.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(view)
            view.centerYAnchor.constraint(equalTo: contentView.centerYAnchor).isActive = true
        }
        // Wrap the title instead of cutting off the choices.
        control.setContentCompressionResistancePriority(.defaultHigh + 1, for: .horizontal)
        let minimumHeight = contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 43.5)
        minimumHeight.priority = .required - 1
        NSLayoutConstraint.activate([
            minimumHeight,
            titleLabel.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 8),
            control.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 4),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            control.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            control.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 12)
        ])
    }
    
    required init?(coder: NSCoder) {
        fatalError("not used from a storyboard")
    }
    
    func configure(title: String, choices: [String], selected: Int) {
        titleLabel.text = title
        control.accessibilityLabel = title
        control.removeAllSegments()
        for (index, choice) in choices.enumerated() {
            control.insertSegment(withTitle: choice, at: index, animated: false)
        }
        control.selectedSegmentIndex = selected
    }
    
    @objc private func controlChanged() {
        changeHandler?(control.selectedSegmentIndex)
    }
}
