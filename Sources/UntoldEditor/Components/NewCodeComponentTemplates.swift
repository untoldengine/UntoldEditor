//
//  NewCodeComponentTemplates.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//

import Foundation

/// The new Code Component file's contents. `name` is already validated as a plain Swift
/// identifier. Only `ComponentPlugin` for now: it is the shape every Code Components doc and
/// the "Create code components folder" starter (`Spinner.swift`) already teaches.
enum NewCodeComponentTemplate {
    static func source(name: String) -> String {
        """
        import UntoldComponentKit
        import UntoldEngine

        /// A component plugin: the editor lists it under Add Component for any entity.
        final class \(name): ComponentPlugin {
            // The instance was bound to its entity, in edit mode or in play.
            override func onAttach() {
            }

            // Play began, or the instance was attached while playing.
            override func onStart() {
            }

            // Once per rendered frame while playing.
            override func onUpdate(deltaTime: Float) {
            }

            // Once per simulation step while playing: every 1/60s by default.
            override func onFixedUpdate(deltaTime: Float) {
            }

            // Play ended, or the instance is being detached while playing.
            override func onStop() {
            }

            // The instance is leaving its entity: removed, entity destroyed, or a reload.
            override func onDetach() {
            }

            // The editor wrote this property while not playing. Rebuild what depends on it.
            override func onEditorChanged(property: String) {
            }
        }

        """
    }
}

enum NewCodeComponentNameError: LocalizedError {
    case empty
    case notAnIdentifier
    case alreadyExists(URL)

    var errorDescription: String? {
        switch self {
        case .empty:
            return "Enter a name for the new component."
        case .notAnIdentifier:
            return "The name must start with a letter and contain only letters, digits and underscores."
        case let .alreadyExists(url):
            return "\(url.lastPathComponent) already exists."
        }
    }
}

enum NewCodeComponentValidation {
    /// A plain Swift type name: starts with a letter, holds only letters, digits and
    /// underscores. Rejects rather than mangles, unlike `ComponentSourceLocator.moduleIdentifier`,
    /// so the user sees the problem instead of getting a name they didn't type.
    static func validate(_ name: String, destination: URL) -> Result<String, NewCodeComponentNameError> {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard trimmed.isEmpty == false else { return .failure(.empty) }
        guard let first = trimmed.first, first.isLetter || first == "_" else { return .failure(.notAnIdentifier) }
        guard trimmed.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }) else { return .failure(.notAnIdentifier) }
        let fileURL = destination.appendingPathComponent("\(trimmed).swift")
        guard FileManager.default.fileExists(atPath: fileURL.path) == false else { return .failure(.alreadyExists(fileURL)) }
        return .success(trimmed)
    }
}
