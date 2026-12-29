//
//  BuildTargetMenu.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
import SwiftUI

/// The build target pill of the toolbar: the platform's icon, its name and a
/// chevron, styled like the History button; a click opens the list of targets.
struct BuildTargetMenu: View {
    @Binding var target: EditorBuildTarget
    @ObservedObject private var devicePreview = DevicePreviewSettings.shared
    @State private var showTargets = false

    var body: some View {
        HStack(spacing: 4) {
            EditorPillGroup {
                EditorPillMenuButton(
                    title: target.title,
                    systemImage: target.systemImage,
                    help: "The platform the editor previews and the status bar shows. While iOS is picked, the viewport letterboxes to an iPhone's or iPad's aspect ratio, so screen-space content (e.g. a Text component's HUD anchor) can be checked against it. Building for it is not part of the editor yet."
                ) {
                    showTargets.toggle()
                }
                .popover(isPresented: $showTargets, arrowEdge: .bottom) {
                    BuildTargetPopover(target: $target) {
                        showTargets = false
                    }
                }
            }

            if target == .iOS {
                Button {
                    devicePreview.family = devicePreview.family == .iPhone ? .iPad : .iPhone
                } label: {
                    Image(systemName: devicePreview.family.systemImage)
                        .font(.system(size: 11))
                        .foregroundColor(.editorTextSecondary)
                        .frame(width: 24, height: 24)
                        .background(Color.editorControlFill)
                        .cornerRadius(EditorType.Radius.field)
                }
                .buttonStyle(.plain)
                .focusable(false)
                .help(devicePreview.family == .iPhone ? "Preview as iPad" : "Preview as iPhone")

                Button {
                    devicePreview.isLandscape.toggle()
                } label: {
                    Image(systemName: "rotate.right")
                        .font(.system(size: 11))
                        .foregroundColor(.editorTextSecondary)
                        .frame(width: 24, height: 24)
                        .background(Color.editorControlFill)
                        .cornerRadius(EditorType.Radius.field)
                }
                .buttonStyle(.plain)
                .focusable(false)
                .help(devicePreview.isLandscape ? "Switch the preview to portrait" : "Switch the preview to landscape")
            }
        }
    }
}
