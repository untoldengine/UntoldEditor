//
//  DevicePreviewSettings.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//

import CoreGraphics
import Combine

/// Which iOS device family the viewport's letterbox preview represents. One
/// representative size per family, not a device catalog -- the point is to catch
/// screen-space placement that only looks right at the Mac window's own aspect
/// ratio, not to match any specific iPhone or iPad pixel-for-pixel.
enum DevicePreviewFamily: String, CaseIterable {
    case iPhone
    case iPad

    /// Portrait size, in points. iPhone 15 / iPad Pro 11".
    var portraitSize: CGSize {
        switch self {
        case .iPhone: CGSize(width: 393, height: 852)
        case .iPad: CGSize(width: 834, height: 1194)
        }
    }

    var title: String {
        rawValue
    }

    var systemImage: String {
        switch self {
        case .iPhone: "iphone"
        case .iPad: "ipad"
        }
    }
}

/// Letterboxes the viewport to a phone/tablet aspect ratio while
/// `EditorBuildTargetSettings.target` is `.iOS`. Off (no letterboxing) for `.macOS`
/// and `.visionOS`; session-only, like the viewport's projection choice.
final class DevicePreviewSettings: ObservableObject {
    static let shared = DevicePreviewSettings()

    @Published var family: DevicePreviewFamily = .iPhone
    @Published var isLandscape = false

    private init() {}

    func aspectRatio(for target: EditorBuildTarget) -> CGFloat? {
        Self.aspectRatio(target: target, family: family, isLandscape: isLandscape)
    }

    /// Pure form of `aspectRatio(for:)`, so the letterboxing math is testable without
    /// touching `.shared`'s published state.
    static func aspectRatio(target: EditorBuildTarget, family: DevicePreviewFamily, isLandscape: Bool) -> CGFloat? {
        guard target == .iOS else { return nil }
        let portrait = family.portraitSize
        let size = isLandscape ? CGSize(width: portrait.height, height: portrait.width) : portrait
        return size.width / size.height
    }
}
