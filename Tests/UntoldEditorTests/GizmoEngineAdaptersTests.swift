//
//  GizmoEngineAdaptersTests.swift
//  UntoldEditor
//
// Copyright (C) Untold Engine Studios
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//

import ModelIO
import simd
@testable import UntoldComponentKit
@testable import UntoldEditor
@testable import UntoldEngine
import XCTest

// MARK: - EditorGizmoSnapProvider

/// `EditorGizmoSnapProvider` has no state of its own — it only forwards to
/// `EditorSnapSettings.shared`. These tests exercise that forwarding through the
/// real singleton (saving/restoring its properties) rather than re-testing
/// `EditorSnapSettings`'s own step logic, which `SnapSettingsTests` already covers.
final class EditorGizmoSnapProviderTests: XCTestCase {
    private var savedIsEnabled: Bool!
    private var savedSnapsMove: Bool!
    private var savedSnapsRotate: Bool!
    private var savedSnapsScale: Bool!
    private var savedGridStep: Float!
    private var savedRotationStep: Float!
    private var savedScaleStep: Float!

    override func setUp() {
        super.setUp()
        let settings = EditorSnapSettings.shared
        savedIsEnabled = settings.isEnabled
        savedSnapsMove = settings.snapsMove
        savedSnapsRotate = settings.snapsRotate
        savedSnapsScale = settings.snapsScale
        savedGridStep = settings.gridStep
        savedRotationStep = settings.rotationStep
        savedScaleStep = settings.scaleStep
    }

    override func tearDown() {
        let settings = EditorSnapSettings.shared
        settings.isEnabled = savedIsEnabled
        settings.snapsMove = savedSnapsMove
        settings.snapsRotate = savedSnapsRotate
        settings.snapsScale = savedSnapsScale
        settings.gridStep = savedGridStep
        settings.rotationStep = savedRotationStep
        settings.scaleStep = savedScaleStep
        super.tearDown()
    }

    func test_snapStep_delegatesToTheSharedSettings_whenOff() {
        EditorSnapSettings.shared.isEnabled = false
        let provider = EditorGizmoSnapProvider()

        XCTAssertNil(provider.snapStep(for: .translate))
        XCTAssertEqual(provider.snapStep(for: .translate), EditorSnapSettings.shared.step(for: .translate))
    }

    func test_snapStep_delegatesToTheSharedSettings_perMode() {
        let settings = EditorSnapSettings.shared
        settings.isEnabled = true
        settings.snapsMove = true
        settings.snapsRotate = true
        settings.snapsScale = false
        settings.gridStep = 0.75
        settings.rotationStep = 45

        let provider = EditorGizmoSnapProvider()

        XCTAssertEqual(provider.snapStep(for: .translate), 0.75)
        XCTAssertEqual(provider.snapStep(for: .rotate), 45)
        XCTAssertNil(provider.snapStep(for: .scale), "snapsScale is off")

        // Changing the shared settings after construction still changes what the
        // provider reports -- it must read through live, not snapshot at init.
        settings.gridStep = 0.1
        XCTAssertEqual(provider.snapStep(for: .translate), 0.1)
    }
}

// MARK: - EditorRepresentationHandlesGizmoProvider

/// A kind of entity with a draggable control point, mirroring
/// `ProbePathEntity` in `EntityPluginEditorTests.swift` but kept local so this
/// file doesn't depend on that one's test-only type being internal forever.
private final class HandleProbeEntity: EntityPlugin {
    @UntoldAttribute("Tip") var tip: SIMD3<Float> = [1, 0, 0]

    override var editorRepresentation: EditorRepresentation {
        EditorRepresentation([.handles(properties: ["tip"], tint: SIMD3<Float>(1, 1, 1))])
    }
}

final class EditorRepresentationHandlesGizmoProviderTests: XCTestCase {
    override func setUp() {
        super.setUp()
        scene = Scene()
        ComponentPluginRegistry.shared.removeAll()
        EntityPluginRegistry.shared.removeAll()
        ScenePluginSystem.install()
    }

    override func tearDown() {
        EditorRepresentationHandles.select(nil)
        activeEntity = .invalid
        ComponentPluginRegistry.shared.removeAll()
        EntityPluginRegistry.shared.removeAll()
        scene = Scene()
        super.tearDown()
    }

    func test_activeOverrideWorldPosition_nilWithNoHandleSelected() {
        let provider = EditorRepresentationHandlesGizmoProvider()
        XCTAssertNil(provider.activeOverrideWorldPosition())
    }

    func test_activeOverrideWorldPosition_delegatesToTheSelectedHandle() throws {
        let probe = try XCTUnwrap(EntityPluginRegistry.shared.instantiate(HandleProbeEntity.self))
        registerComponent(entityId: probe.entity, componentType: WorldTransformComponent.self)
        scene.get(component: WorldTransformComponent.self, for: probe.entity)?.space = matrix4x4Translation(5, 0, 0)
        let handle = EditorRepresentationHandles.Handle(entityId: probe.entity, property: "tip")
        activeEntity = probe.entity
        EditorRepresentationHandles.select(handle)

        let provider = EditorRepresentationHandlesGizmoProvider()

        XCTAssertEqual(provider.activeOverrideWorldPosition(), EditorRepresentationHandles.worldPosition(of: handle))
        XCTAssertEqual(provider.activeOverrideWorldPosition(), SIMD3<Float>(6, 0, 0))
    }

    func test_moveOverride_returnsFalseWithNoHandleSelected() {
        let provider = EditorRepresentationHandlesGizmoProvider()
        XCTAssertFalse(provider.moveOverride(toWorld: SIMD3<Float>(1, 2, 3)))
    }

    func test_moveOverride_writesThroughToTheEntitysProperty() throws {
        let probe = try XCTUnwrap(EntityPluginRegistry.shared.instantiate(HandleProbeEntity.self))
        registerComponent(entityId: probe.entity, componentType: WorldTransformComponent.self)
        scene.get(component: WorldTransformComponent.self, for: probe.entity)?.space = matrix4x4Translation(5, 0, 0)
        let handle = EditorRepresentationHandles.Handle(entityId: probe.entity, property: "tip")
        activeEntity = probe.entity
        EditorRepresentationHandles.select(handle)

        let provider = EditorRepresentationHandlesGizmoProvider()

        XCTAssertTrue(provider.moveOverride(toWorld: SIMD3<Float>(8, 2, 0)))
        XCTAssertEqual(probe.tip.x, 3, accuracy: 1e-4)
        XCTAssertEqual(probe.tip.y, 2, accuracy: 1e-4)
        XCTAssertEqual(probe.tip.z, 0, accuracy: 1e-4)
    }
}

// MARK: - GizmoToolBridge.createGizmo(forTool:)

/// `test_aSelectedHandleGetsTheMoveGizmo_whateverTheTool` in
/// `EntityPluginEditorTests.swift` already covers the branch where a
/// representation handle is selected. These tests cover the other two branches:
/// no handle selected and `.select` (removes the gizmo), and no handle selected
/// with a transform tool (creates the tool's own gizmo mode).
final class GizmoToolBridgeTests: XCTestCase {
    override func setUp() {
        super.setUp()
        scene = Scene()
        activeEntity = .invalid
        guard let device = MTLCreateSystemDefaultDevice() else {
            return
        }
        renderInfo.device = device
        vertexDescriptor.model = MDLVertexDescriptor()
    }

    override func tearDown() {
        removeGizmo()
        EditorRepresentationHandles.select(nil)
        activeEntity = .invalid
        scene = Scene()
        super.tearDown()
    }

    private func gizmoHandleModes() -> [TransformManipulationMode] {
        getEntityChildren(parentId: parentEntityIdGizmo)
            .compactMap { scene.get(component: GizmoHandleComponent.self, for: $0)?.mode }
    }

    func test_select_withNoHandleSelected_removesTheGizmo() throws {
        guard renderInfo.device != nil else {
            throw XCTSkip("Metal device is not available.")
        }
        activeEntity = createEntity()
        createGizmo(mode: .translate)
        XCTAssertTrue(gizmoActive, "sanity check: a gizmo is up before the Select tool runs")

        createGizmo(forTool: .select)

        XCTAssertFalse(gizmoActive)
        XCTAssertEqual(parentEntityIdGizmo, .invalid)
    }

    func test_moveRotateScale_withNoHandleSelected_createTheToolsGizmoMode() throws {
        guard renderInfo.device != nil else {
            throw XCTSkip("Metal device is not available.")
        }
        activeEntity = createEntity()
        XCTAssertNil(EditorRepresentationHandles.active, "sanity check: nothing is overriding the anchor")

        let cases: [(TransformTool, TransformManipulationMode)] = [(.move, .translate), (.rotate, .rotate), (.scale, .scale)]
        for (tool, expectedMode) in cases {
            createGizmo(forTool: tool)

            XCTAssertTrue(gizmoActive, "\(tool)")
            XCTAssertTrue(gizmoHandleModes().contains(expectedMode), "\(tool) should show its own gizmo mode")
        }
    }
}
