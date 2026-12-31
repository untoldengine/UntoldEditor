//
//  GaussianTileCookRequest.swift
//  UntoldEditor
//
//  "Cook to Gaussian tiles" -- the tiled sibling of GaussianCookRequest.swift's
//  single-file cook. Splits a .ply/.spz capture into many .untoldgs tiles plus a
//  streaming manifest via bakeGaussianSplatTiles, which runs in-process through the
//  engine exactly like the single-file cook (no CLI needed) and shares the same
//  UntoldGSCookControl/progress-reporting shape.
//

import Foundation
import UntoldEngine

/// Tasks panel detail once a tiled bake succeeded: how many tiles, and what the shared
/// cook kept (splats dropped by the budget, if any).
func gaussianTileCookSummary(_ result: GaussianTileBakeResult) -> String {
    let report = result.cookReport
    var summary = "\(result.tiles.count) tile\(result.tiles.count == 1 ? "" : "s"), kept \(report.keptSplatCount) of \(report.inputSplatCount) splats"
    if report.prunedByBudget > 0 {
        summary += " (\(report.prunedByBudget) over the budget dropped)"
    }
    return summary
}

/// Tasks panel detail from the bake's start until the engine's first report.
func gaussianTileCookRunningDetail(settings: GaussianCookSettings, sourceSplatCount: Int?) -> String {
    var detail = "Cooking"
    if let sourceSplatCount {
        detail += " \(GaussianSplatBudget.formatted(sourceSplatCount)) splats"
    }
    return detail + " into tiles " + gaussianCookTaskDetailSuffix(settings: settings)
}

/// Tasks panel detail while the bake waits for the serial cook queue.
func gaussianTileCookQueuedDetail(settings: GaussianCookSettings) -> String {
    "Waiting for the cook queue, tiling " + gaussianCookTaskDetailSuffix(settings: settings)
}

/// Same wording as `gaussianCookProgressDetail`, but tile bakes have no tier concept
/// (`UntoldGSCookProgress.tierCount` is always 1 here), so the phase text never names one.
func gaussianTileCookProgressDetail(_ progress: UntoldGSCookProgress, settings: GaussianCookSettings, sourceSplatCount: Int?) -> String {
    let splats = sourceSplatCount.map { " \(GaussianSplatBudget.formatted($0)) splats" } ?? ""
    let phase = switch progress.phase {
    case .read: "Reading\(splats)"
    case .cook: "Cooking\(splats)"
    case .chunk: "Chunking tiles"
    case .coarsen: "Coarsening tiles"
    case .write: "Writing tiles"
    }
    return "\(phase) " + gaussianCookTaskDetailSuffix(settings: settings)
}

/// Cooks `sourceURL` (a `.ply`/`.spz` capture) into a grid/octree of `.untoldgs` tiles plus a
/// streaming manifest, as a job in the Tasks panel -- the tiled sibling of
/// `cookGaussianPLYTracked`. Runs on `queue` (the shared serial cook queue by default) so the
/// UI never blocks; cancellation and the row's progress bar work exactly like the single-file
/// cook, through the same `UntoldGSCookControl`.
@discardableResult
func cookGaussianTilesTracked(
    sourceURL: URL,
    settings: GaussianCookSettings,
    outputDirectory: URL,
    baseName: String,
    queue: DispatchQueue = gaussianCookQueue,
    control: UntoldGSCookControl? = nil,
    completion: @escaping (Result<GaussianTileBakeResult, Error>) -> Void
) -> EditorTaskHandle {
    let task = TaskCenter.begin(
        "Cooking \(sourceURL.lastPathComponent)",
        detail: gaussianTileCookQueuedDetail(settings: settings),
        onCancel: {}
    )
    queue.async {
        if task.isCancelRequested {
            let cancelled = GaussianCookCancelledError(stage: .queued)
            task.markCancelled(gaussianCookFailureDetail(cancelled))
            DispatchQueue.main.async { completion(.failure(cancelled)) }
            return
        }
        let sourceSplatCount = sourceURL.pathExtension.lowercased() == "spz"
            ? nil
            : try? PLYReader.readGaussianSplatCount(from: sourceURL)
        task.setDetail(gaussianTileCookRunningDetail(settings: settings, sourceSplatCount: sourceSplatCount))
        task.setProgress(0)
        let reporter = GaussianCookProgressReporter(
            detail: { gaussianTileCookProgressDetail($0, settings: settings, sourceSplatCount: sourceSplatCount) },
            deliver: { fraction, detail in
                guard !task.isCancelRequested else { return }
                task.setProgress(fraction)
                task.setDetail(detail)
            }
        )
        let panelControl = UntoldGSCookControl(
            progress: { progress in
                control?.progress?(progress)
                reporter.report(progress)
            },
            isCancelled: { task.isCancelRequested || control?.isCancelled?() == true }
        )

        try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let cookOptions = settings.cookOptions
        let tileOptions = settings.tileOptions
        let result = Result { () throws -> GaussianTileBakeResult in
            if sourceURL.pathExtension.lowercased() == "spz" {
                return try bakeGaussianSplatTiles(
                    spzURL: sourceURL, outputDirectory: outputDirectory, baseName: baseName,
                    tileOptions: tileOptions, cookOptions: cookOptions, control: panelControl
                )
            }
            return try bakeGaussianSplatTiles(
                plyURL: sourceURL, outputDirectory: outputDirectory, baseName: baseName,
                tileOptions: tileOptions, cookOptions: cookOptions, control: panelControl
            )
        }.mapError { error -> Error in
            (error as? UntoldGSCookError) == .cancelled ? GaussianCookCancelledError(stage: .running) : error
        }
        switch result {
        case let .success(bake):
            task.succeed(gaussianTileCookSummary(bake))
        case let .failure(error) where error is GaussianCookCancelledError:
            task.markCancelled(gaussianCookFailureDetail(error))
        case let .failure(error):
            task.fail(gaussianCookFailureDetail(error))
        }
        DispatchQueue.main.async { completion(result) }
    }
    return task
}
