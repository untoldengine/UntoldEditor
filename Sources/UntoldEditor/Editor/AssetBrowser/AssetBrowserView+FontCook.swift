//
//  AssetBrowserView+FontCook.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//

import SwiftUI
import UniformTypeIdentifiers
import UntoldComponentKit
import UntoldEngine

/// What the asset browser presents the font cook sheet for: the `.ttf`/`.otf`/`.ttc`
/// sources of a row. Only `init?(sources:)` makes one, so a request always has
/// something to cook.
struct FontCookRequest: Identifiable, Equatable {
    let id = UUID()
    /// The font files to cook; never empty.
    let sourceURLs: [URL]

    init?(sources: [URL]) {
        let fontURLs = sources.filter { fontSourceAssetExtensions.contains($0.pathExtension.lowercased()) }
        guard !fontURLs.isEmpty else { return nil }
        sourceURLs = fontURLs
    }
}

extension AssetBrowserView {
    /// Opens the cook sheet for the font files among `urls`. With none there is nothing
    /// to configure, so the status line says so instead of an empty sheet.
    func requestFontCook(of urls: [URL]) {
        guard let request = FontCookRequest(sources: urls) else {
            showStatus("Select a .ttf/.otf/.ttc file to cook", isError: true)
            return
        }
        pendingFontCook = request
    }

    /// Cooks each font to `GameData/Fonts` with the sheet's current settings. Every file
    /// is its own job in the Tasks panel; the bakes run one after another on the cook
    /// queue and the browser refreshes as each one lands. A failed cook leaves the
    /// source file untouched.
    func cookFontSources(_ fontURLs: [URL]) {
        let settings = fontCookSettings
        guard let outputDirectory = categoryRootURL(.fonts) else { return }
        try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        showStatus(fontURLs.count == 1
            ? "Cooking \(fontURLs[0].lastPathComponent)..."
            : "Cooking \(fontURLs.count) fonts (see Tasks)...")
        for fontURL in fontURLs {
            let name = fontURL.lastPathComponent
            cookFontTracked(fontURL: fontURL, settings: settings, outputDirectory: outputDirectory) { result in
                switch result {
                case let .success(bake):
                    loadAssets()
                    navigateToCookedAsset(
                        folder: outputDirectory,
                        assetName: bake.atlasURL.lastPathComponent,
                        category: .fonts
                    )
                    let missing = bake.missingCodepoints.isEmpty ? "" : ", \(bake.missingCodepoints.count) codepoint(s) missing from the font"
                    showStatus("Cooked \(bake.fontFamily) \(bake.fontStyle): \(bake.glyphCount) glyphs\(missing)")
                case let .failure(error):
                    let detail = fontCookFailureDetail(error)
                    showStatus("Cook failed for \(name): \(detail)", isError: true)
                    Logger.log(message: "❌ Font cook failed for \(name): \(detail). The source file is unchanged; re-cook from its context menu.")
                }
            }
        }
    }

    func fontCookSheet(for request: FontCookRequest) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Cook to Font Atlas")
                .font(.title2)
                .bold()

            Text("Bakes this font into an SDF glyph atlas (.utex + .fontmetrics.json) that `setEntityText` can load at runtime. The source font stays in the project and can be cooked again later.")
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 6) {
                Text(request.sourceURLs.count == 1 ? "Source" : "Sources")
                    .font(.caption)
                    .foregroundColor(.editorTextSecondary)
                ForEach(request.sourceURLs, id: \.self) { url in
                    Text(url.path)
                        .font(.system(size: 12, design: .monospaced))
                        .lineLimit(2)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Point size")
                    Spacer()
                    TextField("48", value: $fontCookSettings.pointSize, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                }
                .help("Rasterization size before the SDF is computed. Affects glyph detail, not the runtime display size — change size at runtime with setEntityText/updateTextSize.")

                VStack(alignment: .leading, spacing: 4) {
                    Text("Charset")
                    TextField("Characters to bake", text: $fontCookSettings.charset)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12, design: .monospaced))
                }
                .help("Every character to bake into the atlas, in the order they are written. Defaults to printable ASCII.")
            }

            HStack {
                Spacer()
                Button("Cancel") {
                    pendingFontCook = nil
                }
                Button("Cook") {
                    pendingFontCook = nil
                    cookFontSources(request.sourceURLs)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(fontCookSettings.charset.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 480)
    }
}
