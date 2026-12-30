//
//  TextEditorView.swift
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

/// Bare names (no extension) of the cooked font atlases in `GameData/Fonts`, the same ones
/// `setEntityText`'s `fontAsset` resolves by. Sorted for a stable picker order.
private func availableFontAssets() -> [String] {
    guard let fontsFolder = EditorAssetBasePath.shared.basePath?.appendingPathComponent(AssetCategory.fonts.rawValue, isDirectory: true),
          let contents = try? FileManager.default.contentsOfDirectory(at: fontsFolder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
    else { return [] }
    return contents
        .filter { $0.pathExtension.lowercased() == "utex" }
        .map { $0.deletingPathExtension().lastPathComponent }
        .sorted()
}

/// The Inspector's Text component editor: a label added to any entity, no mesh required.
/// Adding the component (see `ComponentOptions.swift`) only shows this view -- the engine's
/// `TextComponent` isn't created until a font is picked, mirroring how an Animation
/// component isn't registered until its first clip is assigned.
struct TextEditorView: View {
    let entityId: EntityID
    let refreshView: () -> Void

    var body: some View {
        let textComponent = scene.get(component: TextComponent.self, for: entityId)
        let fontAsset = textComponent?.fontAsset ?? ""
        let fonts = availableFontAssets()

        VStack(alignment: .leading, spacing: 10) {
            fontPicker(current: fontAsset, options: fonts, textComponent: textComponent)

            if let textComponent {
                textFields(for: textComponent)
            } else if fonts.isEmpty {
                Text("No cooked fonts found. Cook a .ttf/.otf/.ttc from the Asset Browser first (right-click it in Resources).")
                    .font(.system(size: 11))
                    .foregroundColor(.editorTextTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Pick a font above to add text.")
                    .font(.system(size: 11))
                    .foregroundColor(.editorTextTertiary)
            }
        }
    }

    private func fontPicker(current: String, options: [String], textComponent: TextComponent?) -> some View {
        HStack(spacing: 8) {
            Text("Font")
                .font(.system(size: 11))
                .foregroundColor(.editorTextSecondary)
                .frame(width: 64, alignment: .leading)
            Picker("", selection: Binding(
                get: { current },
                set: { newFont in
                    guard newFont.isEmpty == false else { return }
                    setEntityText(
                        entityId: entityId,
                        text: textComponent?.text ?? "",
                        fontAsset: newFont,
                        color: textComponent?.color ?? .init(1, 1, 1, 1),
                        size: textComponent?.size ?? 24
                    )
                    refreshView()
                }
            )) {
                if current.isEmpty {
                    Text("None").tag("")
                }
                ForEach(options, id: \.self) { font in
                    Text(font).tag(font)
                }
            }
            .labelsHidden()
        }
    }

    @ViewBuilder
    private func textFields(for textComponent: TextComponent) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Text")
                .font(.system(size: 11))
                .foregroundColor(.editorTextSecondary)
            TextField("Text", text: Binding(
                get: { textComponent.text },
                set: { newValue in
                    updateEntityText(entityId: entityId, text: newValue)
                    refreshView()
                }
            ), axis: .vertical)
            .lineLimit(1 ... 4)
            .textFieldStyle(RoundedBorderTextFieldStyle())
        }

        TextInputNumberView(label: "Size", value: Binding(
            get: { textComponent.size },
            set: { newSize in
                updateTextSize(entityId: entityId, size: newSize)
                refreshView()
            }
        ))

        colorRow(for: textComponent)

        // Applies in both placement modes -- which point of the label's own bounding box
        // (advance width x ascent+descent) lands on screenPoint (screen-space) or the
        // entity's position (world-space billboard).
        screenPointPicker(label: "Local Point", current: textComponent.localPoint) { newLocalPoint in
            setTextLocalPoint(entityId: entityId, newLocalPoint)
            refreshView()
        }

        Toggle("Screen-space (HUD)", isOn: Binding(
            get: { textComponent.placementMode == .screenSpace },
            set: { isScreenSpace in
                if isScreenSpace {
                    setEntityTextScreenPosition(
                        entityId: entityId,
                        screenPoint: textComponent.screenPoint,
                        offset: textComponent.screenOffset,
                        localPoint: textComponent.localPoint
                    )
                } else {
                    textComponent.placementMode = .worldSpace
                }
                refreshView()
            }
        ))
        .toggleStyle(.checkbox)
        .help("A HUD label pinned to a point on screen, unaffected by the camera -- instead of a billboard that lives at the entity's world-space transform.")

        if textComponent.placementMode == .screenSpace {
            screenPointPicker(label: "Screen Point", current: textComponent.screenPoint) { newScreenPoint in
                setEntityTextScreenPosition(
                    entityId: entityId,
                    screenPoint: newScreenPoint,
                    offset: textComponent.screenOffset,
                    localPoint: textComponent.localPoint
                )
                refreshView()
            }

            HStack(spacing: 10) {
                TextInputNumberView(label: "Offset X", value: Binding(
                    get: { textComponent.screenOffset.x },
                    set: { newX in
                        setEntityTextScreenPosition(
                            entityId: entityId,
                            screenPoint: textComponent.screenPoint,
                            offset: simd_float2(newX, textComponent.screenOffset.y),
                            localPoint: textComponent.localPoint
                        )
                        refreshView()
                    }
                ))
                TextInputNumberView(label: "Offset Y", value: Binding(
                    get: { textComponent.screenOffset.y },
                    set: { newY in
                        setEntityTextScreenPosition(
                            entityId: entityId,
                            screenPoint: textComponent.screenPoint,
                            offset: simd_float2(textComponent.screenOffset.x, newY),
                            localPoint: textComponent.localPoint
                        )
                        refreshView()
                    }
                ))
            }
        }
    }

    private func screenPointPicker(label: String, current: ScreenPoint, onSelect: @escaping (ScreenPoint) -> Void) -> some View {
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

    private func colorRow(for textComponent: TextComponent) -> some View {
        HStack(spacing: 8) {
            Text("Color")
                .font(.system(size: 11))
                .foregroundColor(.editorTextSecondary)
                .frame(width: 64, alignment: .leading)
            Spacer()
            ColorPicker("", selection: Binding(
                get: { colorFromSimd(textComponent.color) },
                set: { newColor in
                    updateTextColor(entityId: entityId, color: simdFromColor(newColor))
                    refreshView()
                }
            ))
            .labelsHidden()
        }
    }
}

private extension ScreenPoint {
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

/// `ColorPicker` writes a SwiftUI `Color` back; `updateTextColor` needs `simd_float4`.
/// `UntoldEngine.simdFromColor` does the same conversion but isn't public, so this mirrors
/// it rather than duplicating `NSColor`'s device-RGB extraction behavior differently.
private func simdFromColor(_ color: Color) -> simd_float4 {
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 1
    NSColor(color).usingColorSpace(.deviceRGB)?.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    return simd_float4(Float(red), Float(green), Float(blue), Float(alpha))
}
