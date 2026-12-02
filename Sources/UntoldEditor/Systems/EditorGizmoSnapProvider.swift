//
//  EditorGizmoSnapProvider.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
import UntoldEngine

/// Conforms to the engine's `GizmoSnapProvider` seam, wrapping
/// `EditorSnapSettings.shared` (the editor's own, pre-existing grid/angle/scale
/// snap settings, persisted in `UserDefaults`). The gizmo system is generic over
/// where snap steps come from — it has no notion of the editor's settings UI —
/// so this adapter is the bridge: it exists purely to answer the engine's
/// `snapStep(for:)` question by reading the editor's own source of truth,
/// rather than duplicating or re-deriving snap state inside the engine.
struct EditorGizmoSnapProvider: GizmoSnapProvider {
    func snapStep(for mode: TransformManipulationMode) -> Float? {
        EditorSnapSettings.shared.step(for: mode)
    }
}
