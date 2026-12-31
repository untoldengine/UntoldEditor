//
//  AssetBrowserView+Gaussian.swift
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

extension AssetBrowserView {
    /// Opens the cook sheet for the `.ply`/`.spz` files among `urls`. With none there is
    /// nothing to configure, so the status line says so instead of an empty sheet.
    func requestGaussianCook(of urls: [URL]) {
        guard let request = GaussianCookRequest(sources: urls) else {
            showStatus("Select .ply/.spz files to cook", isError: true)
            return
        }
        pendingGaussianCook = request
    }

    /// Cooks each `.ply`/`.spz` with the sheet's current settings: to a single (optionally
    /// progressive) `.untoldgs` while `tilingMode == .off`, or to a grid/octree of tiles plus
    /// a streaming manifest otherwise. Every file is its own job in the Tasks panel (the
    /// context-menu cook and an import batch share this path); the bakes run one after another
    /// on the cook queue and the browser refreshes as each one lands. A failed cook leaves the
    /// source file untouched.
    func cookGaussianSources(_ plyURLs: [URL]) {
        let settings = gaussianCookSettings
        showStatus(plyURLs.count == 1
            ? "Cooking \(plyURLs[0].lastPathComponent)..."
            : "Cooking \(plyURLs.count) Gaussian files (see Tasks)...")
        if settings.tilingMode == .off {
            cookGaussianSourcesToSingleFile(plyURLs, settings: settings)
        } else {
            cookGaussianSourcesToTiles(plyURLs, settings: settings)
        }
    }

    private func cookGaussianSourcesToSingleFile(_ plyURLs: [URL], settings: GaussianCookSettings) {
        let gaussianRoot = assetBasePath?.appendingPathComponent(AssetCategory.gaussians.rawValue, isDirectory: true)
        for plyURL in plyURLs {
            let name = plyURL.lastPathComponent
            let outputDirectory = gaussianCookOutputDirectory(for: plyURL, gaussianRoot: gaussianRoot)
            cookGaussianPLYTracked(plyURL: plyURL, settings: settings, outputDirectory: outputDirectory) { result in
                switch result {
                case let .success(bake):
                    loadAssets()
                    if let outputDirectory {
                        // Either a fresh package folder for a flatly-dropped file, or the
                        // mirrored GameData location for a Resources-side source -- either
                        // way, that's where the cooked result actually landed.
                        navigateToCookedAsset(
                            folder: outputDirectory.deletingLastPathComponent(),
                            assetName: outputDirectory.lastPathComponent,
                            category: .gaussians
                        )
                    } else {
                        // Re-cooked in place: the tiers landed beside the source, so cooking
                        // from inside its own package folder (a legacy-layout project, or a
                        // source outside Resources) leaves the browser sitting right where it
                        // was. Pop back out to that folder's parent so the user lands where
                        // the package folder itself is visible, same as a runtime export
                        // surfaces its result in the model's parent folder.
                        let sourceFolder = plyURL.deletingLastPathComponent()
                        if let gaussianRoot, sourceFolder.standardizedFileURL != gaussianRoot.standardizedFileURL {
                            navigateToCookedAsset(
                                folder: sourceFolder.deletingLastPathComponent(),
                                assetName: sourceFolder.lastPathComponent,
                                category: .gaussians
                            )
                        }
                    }
                    let report = bake.cookReport
                    let names = bake.tiers.map(\.url.lastPathComponent).joined(separator: ", ")
                    showStatus("Cooked \(report.keptSplatCount) of \(report.inputSplatCount) splats → \(names)")
                    Logger.log(message: "Cooked \(name): kept \(report.keptSplatCount) of \(report.inputSplatCount) (opacity \(report.prunedByOpacity), degenerate \(report.prunedByDegenerateGeometry), crop \(report.prunedByCrop)), SH degree \(report.shDegree)")
                case let .failure(error) where error is GaussianCookCancelledError:
                    showStatus("Cook cancelled for \(name); the source file is unchanged")
                case let .failure(error):
                    let detail = gaussianCookFailureDetail(error)
                    showStatus("Cook failed for \(name): \(detail)", isError: true)
                    Logger.log(message: "❌ Cook failed for \(name): \(detail). The source file is unchanged; re-cook from its context menu.")
                }
            }
        }
    }

    /// Writes into `<stem>/` under `GameData/StreamModels` -- the manifest *and* the tiles
    /// directly in the stem folder, not nested in a `tile_exports` subfolder. Unlike mesh
    /// tiling's `export-untold-tiles` script, `bakeGaussianSplatTiles` writes its manifest into
    /// the same directory as the tiles it describes (no way to split them across two
    /// directories), and `primaryTiledSceneManifest` -- what a folder double-click uses to find
    /// a tiled scene to load -- only looks at a folder's own top level, not subfolders. Nesting
    /// a level deeper (as this once did) left the manifest undiscoverable by double-click, with
    /// no error until load time ("No tiled scene manifest found").
    private func cookGaussianSourcesToTiles(_ plyURLs: [URL], settings: GaussianCookSettings) {
        for sourceURL in plyURLs {
            let name = sourceURL.lastPathComponent
            let baseName = gaussianPackageName(for: sourceURL)
            let stemFolder = tilesExportDestinationFolder(for: sourceURL, assetBasePath: assetBasePath)
            let outputDirectory = stemFolder
            cookGaussianTilesTracked(sourceURL: sourceURL, settings: settings, outputDirectory: outputDirectory, baseName: baseName) { result in
                switch result {
                case let .success(bake):
                    loadAssets()
                    let streamModelsRoot = self.categoryRootURL(.streamModels)
                    if let streamModelsRoot, stemFolder.standardizedFileURL != streamModelsRoot.standardizedFileURL {
                        navigateToCookedAsset(
                            folder: stemFolder.deletingLastPathComponent(),
                            assetName: stemFolder.lastPathComponent,
                            category: .streamModels
                        )
                    }
                    showStatus("Cooked \(gaussianTileCookSummary(bake)) → \(bake.manifestURL.lastPathComponent)")
                    Logger.log(message: "Cooked \(name): \(gaussianTileCookSummary(bake))")
                case let .failure(error) where error is GaussianCookCancelledError:
                    showStatus("Cook cancelled for \(name); the source file is unchanged")
                case let .failure(error):
                    let detail = gaussianCookFailureDetail(error)
                    showStatus("Cook failed for \(name): \(detail)", isError: true)
                    Logger.log(message: "❌ Cook failed for \(name): \(detail). The source file is unchanged; re-cook from its context menu.")
                }
            }
        }
    }
}
