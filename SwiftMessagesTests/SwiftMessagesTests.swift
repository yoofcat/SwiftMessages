//
//  SwiftMessagesTests.swift
//  SwiftMessagesTests
//
//  Created by Timothy Moose on 8/9/16.
//  Copyright © 2016 SwiftKick Mobile LLC. All rights reserved.
//

import UIKit
import XCTest
@testable import SwiftMessages

class SwiftMessagesTests: XCTestCase {
    @MainActor
    func testBuiltInLayoutsUseOneGlassSurfaceWhenAvailable() throws {
        let layouts: [MessageView.Layout] = [.messageView, .cardView, .tabView, .statusLine, .centeredView]
        for layout in layouts {
            let message: MessageView = .viewFromNib(layout: layout)
            message.configureTheme(.success)
            if MessageSurfaceView.supportsLiquidGlass {
                let surface = try XCTUnwrap(message.messageSurface, "\(layout)")
                XCTAssertTrue(surface.superview === message.backgroundView)
                XCTAssertEqual(message.backgroundView.subviews.compactMap { $0 as? MessageSurfaceView }, [surface])
                XCTAssertFalse(surface.isUserInteractionEnabled)
                XCTAssertEqual(message.bodyLabel?.textColor, .label)
                XCTAssertEqual(surface.glassTint, UIColor.systemGreen.withAlphaComponent(0.14))
                if let button = message.button {
                    let actions = button.actions(forTarget: message, forControlEvent: .touchUpInside) ?? []
                    XCTAssertTrue(actions.contains(NSStringFromSelector(#selector(MessageView.buttonTapped(_:)))))
                    var tapped = false
                    message.buttonTapHandler = { _ in tapped = true }
                    message.buttonTapped(button)
                    XCTAssertTrue(tapped)
                }
            } else {
                XCTAssertNil(message.messageSurface)
                XCTAssertNotNil(message.backgroundView.backgroundColor)
            }
        }
    }

    @MainActor
    func testClassicAndCustomColorsCanReplaceTheGlassSurface() {
        let message: MessageView = .viewFromNib(layout: .cardView)
        let background = message.backgroundView as? CornerRoundingView
        message.configureTheme(.warning)
        message.backgroundStyle = .classic
        XCTAssertNil(message.messageSurface)
        XCTAssertEqual(message.titleLabel?.textColor, .white)
        XCTAssertNotNil(background?.layer.mask)

        message.backgroundStyle = .automatic
        XCTAssertEqual(message.messageSurface != nil, MessageSurfaceView.supportsLiquidGlass)
        message.configureTheme(backgroundColor: .purple, foregroundColor: .yellow, iconText: "!")
        XCTAssertNil(message.messageSurface)
        XCTAssertEqual(background?.backgroundColor, .purple)
        XCTAssertEqual(message.titleLabel?.textColor, .yellow)
        XCTAssertNotNil(background?.layer.mask)

        message.configureTheme(.error)
        XCTAssertEqual(message.messageSurface != nil, MessageSurfaceView.supportsLiquidGlass)
        if MessageSurfaceView.supportsLiquidGlass { XCTAssertNil(background?.layer.mask) }
    }

    @MainActor
    func testTabCornersFollowThePresentationEdge() throws {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            let message: MessageView = .viewFromNib(layout: .tabView)
            let surface = try XCTUnwrap(message.messageSurface)
            let background = try XCTUnwrap(message.backgroundView as? CornerRoundingView)
            let radius = UICornerRadius.fixed(Double(background.cornerRadius))
            let container = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 600))
            for style in [TopBottomAnimationStyle.top, .bottom] {
                let animation = TopBottomAnimation(style: style)
                animation.install(context: AnimationContext(messageView: message, containerView: container, safeZoneConflicts: [], interactiveHide: true))
                let top = style == .top ? UICornerRadius.fixed(0) : radius
                let bottom = style == .bottom ? UICornerRadius.fixed(0) : radius
                let expected = UICornerConfiguration.corners(topLeftRadius: top, topRightRadius: top, bottomLeftRadius: bottom, bottomRightRadius: bottom)
                XCTAssertEqual(surface.cornerConfiguration, expected)
                XCTAssertTrue(background.gestureRecognizers?.contains(animation.panGestureRecognizer) == true)
                message.removeFromSuperview()
            }
        }
        #endif
    }

    @MainActor
    func testMessageSurfaceUsesAnOpaqueBackgroundWhenTransparencyIsReduced() {
        let surface = MessageSurfaceView(cornerRadius: 20, fallbackEffect: UIBlurEffect(style: .systemThickMaterial))
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            surface.updateMaterial(reduceTransparency: true)
            XCTAssertNil(surface.effect)
            XCTAssertEqual(surface.backgroundColor, .secondarySystemBackground)
            surface.updateMaterial(reduceTransparency: false)
            XCTAssertTrue(surface.effect is UIGlassEffect)
            XCTAssertEqual(surface.backgroundColor, .clear)
            return
        }
        #endif
        XCTAssertTrue(surface.effect is UIBlurEffect)
    }

    @MainActor
    func testGlassToastRequiresOptInAndActualGlass() {
        let message = UIView()
        let surface = MessageSurfaceView(fallbackEffect: UIBlurEffect(style: .light))
        let animation = TopBottomAnimation(style: .top)
        func context(interactive: Bool = false) -> AnimationContext {
            AnimationContext(messageView: message, containerView: UIView(),
                             safeZoneConflicts: [], interactiveHide: interactive)
        }
        surface.updateMaterial(reduceTransparency: false)
        animation.toastSurface = surface
        XCTAssertNil(animation.glassSurface(in: context()))
        message.addSubview(surface)
        XCTAssertNil(animation.glassSurface(in: context(interactive: true)))
        animation.toastSurface = nil
        XCTAssertNil(animation.glassSurface(in: context()))
        animation.toastSurface = surface
        surface.updateMaterial(reduceTransparency: true)
        XCTAssertNil(animation.glassSurface(in: context()))
        surface.effect = UIBlurEffect(style: .light)
        XCTAssertNil(animation.glassSurface(in: context()))
    }

    @MainActor
    func testGlassToastStartsOutsideEitherEdgeAndRestoresSurface() {
        for style in [TopBottomAnimationStyle.top, .bottom] {
            for height: CGFloat in [44, 160] {
                let container = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 600))
                let message = UIView()
                message.heightAnchor.constraint(equalToConstant: height).isActive = true
                let surface = MessageSurfaceView()
                surface.frame = CGRect(x: 80, y: 0, width: 160, height: height)
                surface.updateMaterial(reduceTransparency: false)
                let label = UILabel()
                label.alpha = 0.75
                surface.contentView.addSubview(label)
                message.addSubview(surface)
                let animation = TopBottomAnimation(style: style)
                animation.toastSurface = surface
                let context = AnimationContext(messageView: message, containerView: container,
                                               safeZoneConflicts: [], interactiveHide: false)
                animation.install(context: context)
                if MessageSurfaceView.supportsLiquidGlass && !UIAccessibility.isReduceMotionEnabled {
                    XCTAssertEqual(message.transform.ty, (style == .top ? -1 : 1) * max(100, height * 1.08), accuracy: 0.001)
                    XCTAssertEqual(surface.transform, CGAffineTransform(scaleX: 0.25, y: 1.16))
                } else {
                    XCTAssertEqual(abs(message.transform.ty), height)
                    XCTAssertTrue(surface.transform.isIdentity)
                }
                let shown = expectation(description: "Entry finished")
                animation.showAnimation { _ in shown.fulfill() }
                wait(for: [shown], timeout: 3)
                XCTAssertTrue(message.transform.isIdentity)
                XCTAssertTrue(surface.transform.isIdentity)

                let usesGlass = animation.glassSurface(in: context) != nil
                let hidden = expectation(description: "Exit finished")
                animation.hide(context: context) { _ in hidden.fulfill() }
                if usesGlass {
                    XCTAssertNil(surface.effect)
                    XCTAssertEqual(label.alpha, 0)
                    XCTAssertTrue(message.transform.isIdentity)
                    XCTAssertTrue(surface.transform.isIdentity)
                    XCTAssertEqual(surface.alpha, 1)
                    XCTAssertEqual(message.alpha, 1)
                }
                wait(for: [hidden], timeout: 3)
                XCTAssertEqual(label.alpha, 0.75)
                if usesGlass && !UIAccessibility.isReduceTransparencyEnabled {
                    XCTAssertNotNil(animation.glassSurface(in: context))
                }
                XCTAssertTrue(surface.transform.isIdentity)
                XCTAssertEqual(surface.alpha, 1)
                XCTAssertEqual(message.alpha, 1)
            }
        }
    }

    @MainActor
    func testOpaqueToastStillSlidesOffscreen() {
        let message = UIView(frame: CGRect(x: 0, y: 0, width: 300, height: 44))
        let surface = MessageSurfaceView()
        surface.updateMaterial(reduceTransparency: true)
        let label = UILabel()
        surface.contentView.addSubview(label)
        message.addSubview(surface)
        let animation = TopBottomAnimation(style: .top)
        animation.toastSurface = surface
        let context = AnimationContext(messageView: message, containerView: UIView(),
                                       safeZoneConflicts: [], interactiveHide: false)
        let hidden = expectation(description: "Slide finished")
        animation.hide(context: context) { _ in hidden.fulfill() }
        XCTAssertEqual(message.transform.ty, -44)
        XCTAssertEqual(label.alpha, 1)
        wait(for: [hidden], timeout: 3)
        XCTAssertNil(surface.effect)
    }
}
