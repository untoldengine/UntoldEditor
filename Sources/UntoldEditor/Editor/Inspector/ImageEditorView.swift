//
//  ImageEditorView.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//

import simd
import SwiftUI
import UntoldEngine

/// Bare names (no extension) of the cooked `.utex` sprites in `GameData/Images` (not
/// `Textures`, which is model material textures), the same ones `setEntityImage`'s
/// `imageAsset` resolves by. Sorted for a stable picker order.
func availableImageAssets() -> [String] {
    guard let imagesFolder = EditorAssetBasePath.shared.basePath?.appendingPathComponent("Images", isDirectory: true),
          let contents = try? FileManager.default.contentsOfDirectory(at: imagesFolder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
    else { return [] }
    return contents
        .filter { $0.pathExtension.lowercased() == "utex" }
        .map { $0.deletingPathExtension().lastPathComponent }
        .sorted()
}

/// A labeled picker for one of `availableImageAssets()`, shared by Image and Button (a button
/// is an Image underneath, see `setEntityButton`).
struct ImageAssetPickerRow: View {
    let current: String
    let options: [String]
    let onSelect: (String) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text("Image")
                .font(.system(size: 11))
                .foregroundColor(.editorTextSecondary)
                .frame(width: 64, alignment: .leading)
            Picker("", selection: Binding(get: { current }, set: onSelect)) {
                if current.isEmpty {
                    Text("None").tag("")
                }
                ForEach(options, id: \.self) { asset in
                    Text(asset).tag(asset)
                }
            }
            .labelsHidden()
        }
    }
}

/// No cooked sprites found: tells the user how to make one. `untoldengine texbake` has no
/// editor-side cooker yet (unlike fonts, see #215/#216), so this always points at the CLI.
struct NoImageAssetsHint: View {
    var body: some View {
        Text("No cooked images found in GameData/Images. Use `untoldengine texbake` to create one.")
            .font(.system(size: 11))
            .foregroundColor(.editorTextTertiary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The Inspector's Image component editor: a screen-space sprite added to any entity, no mesh
/// required. Adding the component (see `ComponentOptions.swift`) only shows this view -- the
/// engine's `ImageComponent` isn't created until an image is picked, mirroring Text.
struct ImageEditorView: View {
    let entityId: EntityID
    let refreshView: () -> Void

    var body: some View {
        let imageComponent = scene.get(component: ImageComponent.self, for: entityId)
        let assets = availableImageAssets()

        VStack(alignment: .leading, spacing: 10) {
            ImageAssetPickerRow(current: imageComponent?.imageAsset ?? "", options: assets) { newAsset in
                guard newAsset.isEmpty == false else { return }
                setEntityImage(
                    entityId: entityId,
                    imageAsset: newAsset,
                    size: imageComponent?.size ?? .init(64, 64),
                    tint: imageComponent?.tint ?? .init(1, 1, 1, 1),
                    interactive: imageComponent?.interactive ?? false
                )
                refreshView()
            }

            if let imageComponent {
                fields(for: imageComponent)
            } else if assets.isEmpty {
                NoImageAssetsHint()
            } else {
                Text("Pick an image above to add it.")
                    .font(.system(size: 11))
                    .foregroundColor(.editorTextTertiary)
            }
        }
    }

    @ViewBuilder
    private func fields(for imageComponent: ImageComponent) -> some View {
        HStack(spacing: 10) {
            TextInputNumberView(label: "Width", value: Binding(
                get: { imageComponent.size.x },
                set: { newWidth in
                    updateImageSize(entityId: entityId, size: simd_float2(newWidth, imageComponent.size.y))
                    refreshView()
                }
            ))
            TextInputNumberView(label: "Height", value: Binding(
                get: { imageComponent.size.y },
                set: { newHeight in
                    updateImageSize(entityId: entityId, size: simd_float2(imageComponent.size.x, newHeight))
                    refreshView()
                }
            ))
        }

        ColorPickerRow(label: "Tint", color: imageComponent.tint) { newTint in
            updateImageTint(entityId: entityId, tint: newTint)
            refreshView()
        }

        Toggle("Interactive", isOn: Binding(
            get: { imageComponent.interactive },
            set: { newValue in
                setImageInteractive(entityId: entityId, newValue)
                refreshView()
            }
        ))
        .toggleStyle(.checkbox)
        .help("Whether hitTestImage(at:) considers this image a click/tap target. A button turns this on automatically.")

        ScreenPointPickerRow(label: "Local Point", current: imageComponent.localPoint) { newLocalPoint in
            setImageLocalPoint(entityId: entityId, newLocalPoint)
            refreshView()
        }

        ScreenPointPickerRow(label: "Screen Point", current: imageComponent.screenPoint) { newScreenPoint in
            setImageScreenPoint(
                entityId: entityId,
                screenPoint: newScreenPoint,
                offset: imageComponent.screenOffset,
                localPoint: imageComponent.localPoint
            )
            refreshView()
        }

        HStack(spacing: 10) {
            TextInputNumberView(label: "Offset X", value: Binding(
                get: { imageComponent.screenOffset.x },
                set: { newX in
                    setImageScreenPoint(
                        entityId: entityId,
                        screenPoint: imageComponent.screenPoint,
                        offset: simd_float2(newX, imageComponent.screenOffset.y),
                        localPoint: imageComponent.localPoint
                    )
                    refreshView()
                }
            ))
            TextInputNumberView(label: "Offset Y", value: Binding(
                get: { imageComponent.screenOffset.y },
                set: { newY in
                    setImageScreenPoint(
                        entityId: entityId,
                        screenPoint: imageComponent.screenPoint,
                        offset: simd_float2(imageComponent.screenOffset.x, newY),
                        localPoint: imageComponent.localPoint
                    )
                    refreshView()
                }
            ))
        }
    }
}
