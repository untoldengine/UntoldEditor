//
//  EditorRenderingSystem.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//

import UntoldEngine

/// Adds editor-only overlays to the engine-owned render graph.
///
/// The engine compiles and executes the graph. Keeping the editor passes in a
/// rendering extension means they participate in graph validation and continue
/// to work as the engine adds or reorders its internal passes.
final class EditorRenderExtension: RenderExtension, @unchecked Sendable {
    static let shared = EditorRenderExtension()

    let id = "untold.editor.rendering"

    private init() {}

    func registerPipelines(_ registry: RenderPipelineRegistry) {
        // Pulls in just the engine's `.gizmo` pipeline, not `GizmoRenderExtension`
        // itself: the editor draws the gizmo through its own pass below, gated on
        // edit-mode/play-mode/locked-preview state, so it must not also register
        // the engine's always-on gizmo pass (that would add a second, differently
        // gated "untold.gizmo" render-graph pass alongside this one).
        registerGizmoPipeline(registry)
    }

    func buildGraph(
        _ builder: inout RenderGraphBuilder,
        context _: RenderGraphBuildContext
    ) {
        // Play mode uses the unmodified runtime graph.
        guard !gameMode else { return }

        // So does the locked preview of a game camera, which shows what that
        // camera will show, and a paused session. But while the game is not
        // playing the engine still composites the gizmo layer over the scene,
        // so it is cleared: nothing the editor drew into it stays on screen.
        guard ViewportCameras.isLockedPreview == false, ViewportCameras.isPlaying == false else {
            builder.addPass(
                id: "untold.editor.clearGizmoLayer",
                stage: .beforeComposite
            ) { context in
                RenderPasses.clearGizmoLayerExecution(context.commandBuffer)
            }
            return
        }

        builder.addPass(
            id: "untold.editor.highlight",
            stage: .beforeComposite
        ) { context in
            RenderPasses.highlightExecution(context.commandBuffer)
        }

        builder.addPass(
            id: "untold.editor.lightVisuals",
            stage: .beforeComposite
        ) { context in
            RenderPasses.lightVisualPass(context.commandBuffer)
        }

        builder.addPass(
            id: "untold.editor.gizmo",
            stage: .beforeComposite
        ) { context in
            RenderPasses.gizmoExecution(context.commandBuffer)
        }
    }
}

@discardableResult
func registerEditorRenderExtension() -> RenderExtensionRegistrationResult {
    RenderExtensionRegistry.shared.register(EditorRenderExtension.shared)
}
