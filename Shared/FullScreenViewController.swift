/*
 FullScreenViewController.swift -- UIViewController that support full screen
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

class FullScreenViewController: UIViewController {
    
    private var savedHidesBarsOnTap: Bool?
    var isBarHidden = false
    
    // Whether a tap anywhere hides or shows the bar. If not, call setBarHidden().
    var togglesBarOnTap: Bool { return true }

    override func viewDidLoad() {
        super.viewDidLoad()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        setTabsHidden(true, animated: animated)
        if isBarHidden {
            navigationController?.setNavigationBarHidden(true, animated: animated)
        }
        savedHidesBarsOnTap = navigationController?.hidesBarsOnTap
        navigationController?.hidesBarsOnTap = togglesBarOnTap
        if togglesBarOnTap {
            navigationController?.barHideOnTapGestureRecognizer.addTarget(self, action: #selector(FullScreenViewController.tapped))
        }
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        // the transition can bring them back
        setTabsHidden(true, animated: false)
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)

        setTabsHidden(false, animated: animated)
        if isBarHidden {
            // the other screens need it
            navigationController?.setNavigationBarHidden(false, animated: animated)
        }
        if let value = savedHidesBarsOnTap {
            navigationController?.hidesBarsOnTap = value
        }
        navigationController?.barHideOnTapGestureRecognizer.removeTarget(self, action: #selector(FullScreenViewController.tapped))
    }

    // Since iPadOS 18, the tabs are at the top, where they cover the picture and leave no room for
    // the buttons in the navigation bar. There, hidesBottomBarWhenPushed doesn't hide them.
    private func setTabsHidden(_ hidden: Bool, animated: Bool) {
        if #available(iOS 18.0, *), let tabBarController = tabBarController, tabBarController.isTabBarHidden != hidden {
            tabBarController.setTabBarHidden(hidden, animated: animated)
        }
    }

    func setBarHidden(_ hidden: Bool, animated: Bool) {
        guard hidden != isBarHidden else { return }
        navigationController?.setNavigationBarHidden(hidden, animated: animated)
        tapped()
    }

    @objc func tapped() {
        isBarHidden = !isBarHidden
        if isBarHidden {
            statusBarHidden()
        }
        else {
            statusBarShown()
        }
    }
    
    override var prefersHomeIndicatorAutoHidden: Bool { return true }
    
    
    // these can be overridden by sub classes to react
    func statusBarShown() { }
    func statusBarHidden() { }
}
