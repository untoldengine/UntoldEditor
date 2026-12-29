//
//  FontCook.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//

import Foundation
import UntoldEngineFontCook

/// Editable state behind the font cook sheet. Mirrors `untoldengine font-bake`'s options;
/// `spread`/`supersample` keep that command's defaults, since they affect SDF quality in a
/// way that is hard to judge without a rendered preview and rarely needs a per-font choice.
struct FontCookSettings: Equatable {
    /// Matches `UntoldFontCookOptions`' own default.
    var pointSize: Float = 48
    var charset: String = UntoldFontCookOptions.defaultCharset
}

let fontCookQueue = DispatchQueue(label: "com.untoldengine.editor.font-cook", qos: .userInitiated)

/// Cooks `fontURL` (a `.ttf`/`.otf`/`.ttc` source) into `GameData/Fonts` as a job in the
/// Tasks panel. Runs on `queue` so the UI never blocks; `completion` runs on the main queue.
@discardableResult
func cookFontTracked(
    fontURL: URL,
    settings: FontCookSettings,
    outputDirectory: URL,
    queue: DispatchQueue = fontCookQueue,
    completion: @escaping (Result<UntoldFontCookResult, Error>) -> Void
) -> EditorTaskHandle {
    let task = TaskCenter.begin(
        "Cooking \(fontURL.lastPathComponent)",
        detail: "→ \(outputDirectory.lastPathComponent)/\(fontURL.deletingPathExtension().lastPathComponent).utex"
    )
    queue.async {
        let options = UntoldFontCookOptions(
            fontPath: fontURL,
            outputDirectory: outputDirectory,
            pointSize: settings.pointSize,
            charset: settings.charset
        )
        let result = Result { try UntoldFontCooker.cook(options: options) }
        switch result {
        case let .success(bake):
            task.succeed("Wrote \(bake.atlasURL.lastPathComponent)")
        case let .failure(error):
            task.fail(fontCookFailureDetail(error))
        }
        DispatchQueue.main.async { completion(result) }
    }
    return task
}

func fontCookFailureDetail(_ error: Error) -> String {
    (error as? LocalizedError)?.errorDescription ?? "\(error)"
}
