//
//  EditorRepresentationHandlesGizmoProvider.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
import simd
import UntoldEngine

/// Wraps `EditorRepresentationHandles` so a drag of the move gizmo, when a
/// handle of an entity written in code is selected, writes that handle's
/// property through the engine's `GizmoHandleOverrideProvider` seam instead
/// of the entity's transform.
struct EditorRepresentationHandlesGizmoProvider: GizmoHandleOverrideProvider {
    func activeOverrideWorldPosition() -> simd_float3? {
        guard let handle = EditorRepresentationHandles.active else { return nil }
        return EditorRepresentationHandles.worldPosition(of: handle)
    }

    @discardableResult
    func moveOverride(toWorld position: simd_float3) -> Bool {
        guard let handle = EditorRepresentationHandles.active else { return false }
        return EditorRepresentationHandles.move(handle, toWorld: position)
    }
}
