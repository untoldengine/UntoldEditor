//
//  GizmoToolBridge.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
import UntoldEngine

/// The gizmo for a tool of the viewport header: the tool's, or none for
/// Select. A handle of an entity written in code (a spline's control point)
/// is only ever moved, so a selection that sits on one gets the move gizmo
/// whatever the tool, as every selection did before the tools.
///
/// `createGizmo(forTool:)` was not ported to the engine (it is editor-only
/// dispatch over `TransformTool`); it lives here as a thin wrapper over the
/// engine's `createGizmo(mode:)`. It also restores the bookkeeping the
/// engine's `createGizmo(mode:)` deliberately dropped: asking for a mode
/// other than Move drops the representation-handle selection, since only
/// the move gizmo can sit on a handle.
func createGizmo(forTool tool: TransformTool) {
    if EditorRepresentationHandles.active != nil {
        createGizmo(mode: .translate)
    } else if let mode = tool.gizmoMode {
        if mode != .translate {
            EditorRepresentationHandles.select(nil)
        }
        createGizmo(mode: mode)
    } else {
        removeGizmo()
        gizmoActive = false
    }
}
