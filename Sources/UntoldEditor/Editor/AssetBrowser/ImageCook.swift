//
//  ImageCook.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//

import Foundation

/// `texbake.py --quality` choices, in the order the CLI documents them.
let imageCookQualityChoices = ["fastest", "fast", "medium", "thorough", "exhaustive"]

/// Editable state behind the image cook sheet. `slot` (texbake's material-texture-slot
/// override) is deliberately not exposed: it's for a model's base_color/normal/etc., not a
/// plain sprite.
struct ImageCookSettings: Equatable {
    var quality = "thorough"
}

enum ImageCookError: Error, LocalizedError {
    case scriptNotFound
    case failed(status: Int32, stderr: String)

    var errorDescription: String? {
        switch self {
        case .scriptNotFound:
            return "texbake.py not found next to the engine package."
        case let .failed(status, stderr):
            return stderr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "texbake.py exited with status \(status)"
                : stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
}

let imageCookQueue = DispatchQueue(label: "com.untoldengine.editor.image-cook", qos: .userInitiated)

/// Cooks `sourceURL` (a `.png`/`.jpg`/`.tga`/`.bmp` source) into `GameData/Images` as a job in
/// the Tasks panel, via `texbake.py` (the same script the model cook's ASTC-compression step
/// already shells out to). Runs on `queue` so the UI never blocks; `completion` runs on the
/// main queue.
@discardableResult
func cookImageTracked(
    sourceURL: URL,
    settings: ImageCookSettings,
    outputDirectory: URL,
    astcencBin: String,
    queue: DispatchQueue = imageCookQueue,
    completion: @escaping (Result<URL, Error>) -> Void
) -> EditorTaskHandle {
    let outputURL = outputDirectory.appendingPathComponent(sourceURL.deletingPathExtension().lastPathComponent).appendingPathExtension("utex")
    let task = TaskCenter.begin(
        "Cooking \(sourceURL.lastPathComponent)",
        detail: "texbake.py → \(outputURL.lastPathComponent)"
    )
    queue.async {
        guard let script = findTexbakeScript() else {
            task.fail(ImageCookError.scriptNotFound.localizedDescription)
            DispatchQueue.main.async { completion(.failure(ImageCookError.scriptNotFound)) }
            return
        }
        try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let result = runTexbakeStep(
            script: script,
            arguments: ["--input", sourceURL.path, "--output", outputDirectory.path, "--quality", settings.quality],
            astcencBin: astcencBin
        )
        if result.status == 0 {
            task.succeed("Wrote \(outputURL.lastPathComponent)")
            DispatchQueue.main.async { completion(.success(outputURL)) }
        } else {
            let error = ImageCookError.failed(status: result.status, stderr: result.stderr.isEmpty ? result.stdout : result.stderr)
            task.fail(error.localizedDescription)
            DispatchQueue.main.async { completion(.failure(error)) }
        }
    }
    return task
}
