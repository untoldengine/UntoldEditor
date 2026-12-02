//
//  TransformSpace+Editor.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
import Foundation
import UntoldEngine

/// The editor's UI copy for the engine's `TransformSpace`: the axes the
/// gizmo works along, world's or the entity's own.
extension TransformSpace: @retroactive Identifiable {
    public var id: String {
        self == .world ? "world" : "local"
    }

    var title: String {
        switch self {
        case .world: return "World"
        case .local: return "Local"
        }
    }

    var help: String {
        switch self {
        case .world: return "Move, rotate and scale along the world's axes"
        case .local: return "Move, rotate and scale along the entity's own axes"
        }
    }

    /// The name persisted to `UserDefaults`; the engine's type keeps no raw
    /// value of its own.
    var persistedName: String {
        self == .world ? "world" : "local"
    }

    init?(persistedName: String) {
        switch persistedName {
        case "world": self = .world
        case "local": self = .local
        default: return nil
        }
    }
}
