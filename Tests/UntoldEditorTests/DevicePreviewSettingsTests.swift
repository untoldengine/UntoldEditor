//
//  DevicePreviewSettingsTests.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//

@testable import UntoldEditor
import XCTest

final class DevicePreviewSettingsTests: XCTestCase {
    func test_macOSAndVisionOSAreNeverLetterboxed() {
        XCTAssertNil(DevicePreviewSettings.aspectRatio(target: .macOS, family: .iPhone, isLandscape: false))
        XCTAssertNil(DevicePreviewSettings.aspectRatio(target: .visionOS, family: .iPad, isLandscape: true))
    }

    func test_iOSPortraitIsTallerThanWide() throws {
        let ratio = try XCTUnwrap(DevicePreviewSettings.aspectRatio(target: .iOS, family: .iPhone, isLandscape: false))
        XCTAssertLessThan(ratio, 1)
    }

    func test_landscapeInvertsThePortraitRatio() throws {
        let portrait = try XCTUnwrap(DevicePreviewSettings.aspectRatio(target: .iOS, family: .iPad, isLandscape: false))
        let landscape = try XCTUnwrap(DevicePreviewSettings.aspectRatio(target: .iOS, family: .iPad, isLandscape: true))
        XCTAssertEqual(landscape, 1 / portrait, accuracy: 0.0001)
    }

    func test_iPhoneAndIPadHaveDifferentAspectRatios() throws {
        let iPhone = try XCTUnwrap(DevicePreviewSettings.aspectRatio(target: .iOS, family: .iPhone, isLandscape: false))
        let iPad = try XCTUnwrap(DevicePreviewSettings.aspectRatio(target: .iOS, family: .iPad, isLandscape: false))
        XCTAssertNotEqual(iPhone, iPad, accuracy: 0.0001)
    }
}
