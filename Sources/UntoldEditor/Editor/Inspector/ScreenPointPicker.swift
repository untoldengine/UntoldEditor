//
//  ScreenPointPicker.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//

import AppKit
import simd
import SwiftUI
import UntoldEngine

extension ScreenPoint {
    var editorDisplayName: String {
        switch self {
        case .topLeft: "Top Left"
        case .topCenter: "Top Center"
        case .topRight: "Top Right"
        case .centerLeft: "Center Left"
        case .center: "Center"
        case .centerRight: "Center Right"
        case .bottomLeft: "Bottom Left"
        case .bottomCenter: "Bottom Center"
        case .bottomRight: "Bottom Right"
        }
    }
}

/// A labeled row picking one of the nine `ScreenPoint`s -- shared by Text, Image and Button's
/// `screenPoint`/`localPoint` controls.
struct ScreenPointPickerRow: View {
    let label: String
    let current: ScreenPoint
    let onSelect: (ScreenPoint) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.editorTextSecondary)
                .frame(width: 64, alignment: .leading)
            Picker("", selection: Binding(get: { current }, set: onSelect)) {
                ForEach(ScreenPoint.allCases, id: \.self) { point in
                    Text(point.editorDisplayName).tag(point)
                }
            }
            .labelsHidden()
        }
    }
}

/// A labeled row with a color swatch, shared by Text's color and Image/Button's tint controls.
struct ColorPickerRow: View {
    let label: String
    let color: simd_float4
    let onChange: (simd_float4) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.editorTextSecondary)
                .frame(width: 64, alignment: .leading)
            Spacer()
            ColorPicker("", selection: Binding(
                get: { colorFromSimd(color) },
                set: { onChange(simdFromColor($0)) }
            ))
            .labelsHidden()
        }
    }
}

/// `ColorPicker` writes a SwiftUI `Color` back; the engine's setters need `simd_float4`.
/// `UntoldEngine.simdFromColor` does the same conversion but isn't public, so this mirrors
/// it rather than duplicating `NSColor`'s device-RGB extraction behavior differently.
func simdFromColor(_ color: Color) -> simd_float4 {
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 1
    NSColor(color).usingColorSpace(.deviceRGB)?.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    return simd_float4(Float(red), Float(green), Float(blue), Float(alpha))
}
