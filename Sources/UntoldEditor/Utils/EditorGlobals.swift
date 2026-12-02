//
//  Globals.swift
//  UntoldEngine
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
import Foundation
import UntoldEngine

var editorController: EditorController?

var hotReload: Bool = false

var selectionDelegate: SelectionDelegate?

// Gizmo active, gizmoActive, activeHitGizmoEntity, parentEntityIdGizmo,
// directionHandleEntityId and gizmoDesiredScreenSize now live in the engine
// (UntoldEngine's GizmoSystem); the editor reads/writes those directly.

var editorColorGradeLUTPath: String?

var spawnDistance: Float = 2.0

// light debug meshes
var spotLightDebugMesh: [Mesh] = []
var pointLightDebugMesh: [Mesh] = []
var areaLightDebugMesh: [Mesh] = []
var dirLightDebugMesh: [Mesh] = []

class DebugSettings: ObservableObject {
    static let shared = DebugSettings()

    @Published var selectedName: String = ""
    @Published var debugEnabled: Bool = true
}

/// Editor
public var enableEditor: Bool = true
