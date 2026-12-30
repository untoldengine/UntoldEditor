//
//  ButtonEditorView.swift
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

/// The Inspector's Button component editor: the per-state tints `updateButtons(at:isPressed:)`
/// applies while playing. A button is an interactive `ImageComponent` plus this component (see
/// `setEntityButton`) -- once one exists, the entity also shows an "Image Component" section
/// (added automatically by `ComponentOptions.swift`'s merge) for the asset/size/placement
/// fields this view does not duplicate.
struct ButtonEditorView: View {
    let entityId: EntityID
    let refreshView: () -> Void

    var body: some View {
        let buttonComponent = scene.get(component: ButtonComponent.self, for: entityId)
        let assets = availableImageAssets()

        VStack(alignment: .leading, spacing: 10) {
            if let buttonComponent {
                fields(for: buttonComponent)
            } else {
                ImageAssetPickerRow(current: "", options: assets) { newAsset in
                    guard newAsset.isEmpty == false else { return }
                    setEntityButton(entityId: entityId, imageAsset: newAsset)
                    refreshView()
                }
                if assets.isEmpty {
                    NoImageAssetsHint()
                } else {
                    Text("Pick an image above to add the button.")
                        .font(.system(size: 11))
                        .foregroundColor(.editorTextTertiary)
                }
            }
        }
    }

    @ViewBuilder
    private func fields(for buttonComponent: ButtonComponent) -> some View {
        ColorPickerRow(label: "Normal", color: buttonComponent.normalTint) { newTint in
            updateButtonTints(entityId: entityId, normalTint: newTint, hoverTint: buttonComponent.hoverTint, pressedTint: buttonComponent.pressedTint)
            refreshView()
        }
        ColorPickerRow(label: "Hover", color: buttonComponent.hoverTint) { newTint in
            updateButtonTints(entityId: entityId, normalTint: buttonComponent.normalTint, hoverTint: newTint, pressedTint: buttonComponent.pressedTint)
            refreshView()
        }
        ColorPickerRow(label: "Pressed", color: buttonComponent.pressedTint) { newTint in
            updateButtonTints(entityId: entityId, normalTint: buttonComponent.normalTint, hoverTint: buttonComponent.hoverTint, pressedTint: newTint)
            refreshView()
        }
    }
}
