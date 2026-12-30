//
//  AssetBrowserView+ImageCook.swift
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

/// What the asset browser presents the image cook sheet for: the `.png`/`.jpg`/`.tga`/`.bmp`
/// sources of a row. Only `init?(sources:)` makes one, so a request always has something to
/// cook.
struct ImageCookRequest: Identifiable, Equatable {
    let id = UUID()
    /// The image files to cook; never empty.
    let sourceURLs: [URL]

    init?(sources: [URL]) {
        let imageURLs = sources.filter { imageSourceAssetExtensions.contains($0.pathExtension.lowercased()) }
        guard !imageURLs.isEmpty else { return nil }
        sourceURLs = imageURLs
    }
}

extension AssetBrowserView {
    /// Opens the cook sheet for the image files among `urls`. With none there is nothing
    /// to configure, so the status line says so instead of an empty sheet.
    func requestImageCook(of urls: [URL]) {
        guard let request = ImageCookRequest(sources: urls) else {
            showStatus("Select a .png/.jpg/.tga/.bmp file to cook", isError: true)
            return
        }
        pendingImageCook = request
    }

    /// Cooks each image to `GameData/Images` with the sheet's current settings, via
    /// `texbake.py`. Every file is its own job in the Tasks panel; the bakes run one after
    /// another on the cook queue and the browser refreshes as each one lands. A failed cook
    /// leaves the source file untouched.
    func cookImageSources(_ imageURLs: [URL]) {
        let settings = imageCookSettings
        let astcencBin = astcencBinPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let outputDirectory = categoryRootURL(.images) else { return }
        showStatus(imageURLs.count == 1
            ? "Cooking \(imageURLs[0].lastPathComponent)..."
            : "Cooking \(imageURLs.count) images (see Tasks)...")
        for imageURL in imageURLs {
            let name = imageURL.lastPathComponent
            cookImageTracked(sourceURL: imageURL, settings: settings, outputDirectory: outputDirectory, astcencBin: astcencBin) { result in
                switch result {
                case let .success(outputURL):
                    loadAssets()
                    navigateToCookedAsset(folder: outputDirectory, assetName: outputURL.lastPathComponent, category: .images)
                    showStatus("Cooked \(outputURL.lastPathComponent)")
                case let .failure(error):
                    let detail = error.localizedDescription
                    showStatus("Cook failed for \(name): \(detail)", isError: true)
                    Logger.log(message: "❌ Image cook failed for \(name): \(detail). The source file is unchanged; re-cook from its context menu.")
                }
            }
        }
    }

    func imageCookSheet(for request: ImageCookRequest) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Cook to Image Sprite")
                .font(.title2)
                .bold()

            Text("Bakes this image into an ASTC-compressed .utex that setEntityImage/setEntityButton can load at runtime. The source stays in the project and can be cooked again later. Requires astcenc and the Python Pillow package.")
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
                    Text("Quality")
                    Spacer()
                    Picker("", selection: $imageCookSettings.quality) {
                        ForEach(imageCookQualityChoices, id: \.self) { choice in
                            Text(choice.capitalized).tag(choice)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 160)
                }
                .help("texbake.py's ASTC compression quality: higher is slower to bake, smaller/cleaner on disk.")

                VStack(alignment: .leading, spacing: 4) {
                    Text("astcenc path (optional)")
                        .font(.caption)
                        .foregroundColor(.editorTextSecondary)
                    HStack {
                        TextField("/opt/homebrew/bin/astcenc", text: $astcencBinPath)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12, design: .monospaced))
                        Button("Browse…") {
                            let panel = NSOpenPanel()
                            panel.canChooseFiles = true
                            panel.canChooseDirectories = false
                            panel.allowsMultipleSelection = false
                            panel.title = "Select astcenc binary"
                            if panel.runModal() == .OK, let url = panel.url {
                                astcencBinPath = url.path
                            }
                        }
                    }
                }
            }

            HStack {
                Spacer()
                Button("Cancel") {
                    pendingImageCook = nil
                }
                Button("Cook") {
                    pendingImageCook = nil
                    cookImageSources(request.sourceURLs)
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 480)
    }
}
