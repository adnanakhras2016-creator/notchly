import SwiftUI
import AppKit
import Observation
import NotchCore

/// Everything one notch needs to draw itself. One instance per screen.
@MainActor @Observable
final class NotchState {
    private(set) var hardware: CGSize
    private(set) var screenWidth: CGFloat

    private(set) var isOpen = false
    private(set) var tab: NotchTab = .home

    /// Current target shape (animated by SwiftUI).
    private(set) var spec: NotchShapeSpec
    /// Last open shape; content keeps laying out at this size while closing.
    private(set) var openSpec: NotchShapeSpec
    private(set) var contentVisible = false
    private(set) var groupOpacity: Double = 1
    /// 0 closed, 1 open: glass, rim and shadow. Fades on its own timing so it never changes the shape's motion.
    private(set) var chrome: Double = 0

    /// True while a menu or text field is active; the panel must not close.
    var isBusy = false
    /// Asks the panel to take or give up the keyboard (set by the controller).
    @ObservationIgnored var onKeyboardRequest: ((Bool) -> Void)?

    init(hardware: CGSize, screenWidth: CGFloat) {
        self.hardware = hardware
        self.screenWidth = screenWidth
        self.spec = NotchSizing.closedIdle(hardware: hardware)
        self.openSpec = NotchSizing.open(home: true, screenWidth: screenWidth)
    }

    /// Closed shape: idle, or widened while an alert is showing.
    var closedSpec: NotchShapeSpec {
        if let alert = AlertCenter.shared.current {
            return NotchSizing.closedLive(hardware: hardware, side: alert.liveSide)
        }
        return NotchSizing.closedIdle(hardware: hardware)
    }

    /// Called when the current alert changes: the closed shape follows it.
    func alertChanged() {
        guard !isOpen else { return }
        transition(Tokens.spring) { self.spec = self.closedSpec }
    }
    /// The shape the panel will have once open on the current tab.
    var openTargetSpec: NotchShapeSpec { NotchSizing.open(home: tab == .home, screenWidth: screenWidth) }

    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    func updateGeometry(hardware: CGSize, screenWidth: CGFloat) {
        guard hardware != self.hardware || screenWidth != self.screenWidth else { return }
        self.hardware = hardware
        self.screenWidth = screenWidth
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            openSpec = NotchSizing.open(home: tab == .home, screenWidth: screenWidth)
            spec = isOpen ? openSpec : closedSpec
        }
    }

    func open() {
        guard !isOpen else { return }
        tab = Preferences.defaultTab
        let target = NotchSizing.open(home: tab == .home, screenWidth: screenWidth)
        transition(NotchAnimationStyle.current.open) {
            self.isOpen = true
            self.openSpec = target
            self.spec = target
            self.contentVisible = true
        }
        setChrome(1)
    }

    func close() {
        guard isOpen else { return }
        transition(NotchAnimationStyle.current.close) {
            self.isOpen = false
            self.contentVisible = false
            self.spec = self.closedSpec
        }
        setChrome(0)
    }

    private func setChrome(_ value: Double) {
        if reduceMotion { chrome = value; return }
        withAnimation(value > 0 ? .easeOut(duration: 0.1) : .easeIn(duration: 0.16).delay(0.14)) { chrome = value }
    }

    func select(_ newTab: NotchTab) {
        guard newTab != tab else { return }
        let target = NotchSizing.open(home: newTab == .home, screenWidth: screenWidth)
        transition(Tokens.spring) {
            self.tab = newTab
            self.openSpec = target
            if self.isOpen { self.spec = target }
        }
    }

    /// Spring for size and radius together. With Reduce Motion: no scaling,
    /// a 0.15 s cross-fade instead.
    private func transition(_ animation: Animation, _ changes: @escaping () -> Void) {
        if reduceMotion {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                groupOpacity = 0
                changes()
            }
            withAnimation(Tokens.reducedMotion) { groupOpacity = 1 }
        } else {
            withAnimation(animation, changes)
        }
    }
}
