//
//  GizmoGroupTests.swift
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
@testable import UntoldEditor
@testable import UntoldEngine
import XCTest

/// Undo of a gizmo drag on several entities: a move, a turn or a scale of
/// the group is one undo step. The pure gizmo math (what the drag computes
/// for each entity) is covered by the engine's own ported test suite; these
/// tests cover only the editor-only undo orchestration around a drag, which
/// still lives entirely in `EditorInputSystemAppKit`/`EditorUndoManager`.
final class GizmoGroupTests: XCTestCase {
    private var originalScene: Scene!
    private var originalActiveEntity: EntityID!
    private var originalTool: TransformTool!
    private var originalBoxBuffer: MTLBuffer?
    private var originalSpace: TransformSpace!
    private var originalController: EditorController?
    private var selectionManager: SelectionManager!

    override func setUp() {
        super.setUp()
        guard let device = MTLCreateSystemDefaultDevice() else {
            XCTFail("Metal device is not available.")
            return
        }
        renderInfo.device = device
        vertexDescriptor.model = MDLVertexDescriptor()
        // One entity selected alone writes its box where the renderer keeps it.
        originalBoxBuffer = bufferResources.boundingBoxBuffer
        bufferResources.boundingBoxBuffer = device.makeBuffer(
            length: MemoryLayout<simd_float4>.stride * boundingBoxVertexCount,
            options: .storageModeShared
        )

        originalScene = scene
        originalActiveEntity = activeEntity
        originalTool = EditorViewportSettings.shared.tool
        originalSpace = EditorViewportSettings.shared.transformSpace
        originalController = editorController

        scene = Scene()
        activeEntity = .invalid
        gizmoTargets = []
        EditorViewportSettings.shared.tool = .move
        EditorViewportSettings.shared.transformSpace = .world
        selectionManager = SelectionManager()
        editorController = EditorController(selectionManager: selectionManager)
        EditorUndoManager.shared.clear()
    }

    override func tearDown() {
        endGizmoDrag()
        selectionManager.clearSelection()
        selectionManager = nil
        gizmoTargets = []
        SelectionHighlights.shared.boxes = []
        activeHitGizmoEntity = .invalid
        EditorUndoManager.shared.clear()
        editorController = originalController
        EditorViewportSettings.shared.tool = originalTool
        EditorViewportSettings.shared.transformSpace = originalSpace
        activeEntity = originalActiveEntity
        bufferResources.boundingBoxBuffer = originalBoxBuffer
        scene = originalScene
        originalScene = nil
        super.tearDown()
    }

    // MARK: - Helpers

    private func makeBox(_ name: String, at position: simd_float3 = .zero, halfExtent: Float = 0.5) -> EntityID {
        let entity = createEntity()
        setEntityName(entityId: entity, name: name)
        registerTransformComponent(entityId: entity)
        registerSceneGraphComponent(entityId: entity)
        registerComponent(entityId: entity, componentType: RenderComponent.self)
        scene.get(component: LocalTransformComponent.self, for: entity)?.boundingBox = (
            min: simd_float3(repeating: -halfExtent),
            max: simd_float3(repeating: halfExtent)
        )
        translateTo(entityId: entity, position: position)
        return entity
    }

    private func assertNearlyEqual(_ lhs: simd_float3, _ rhs: simd_float3, accuracy: Float = 0.001, message: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(lhs.x, rhs.x, accuracy: accuracy, message, file: file, line: line)
        XCTAssertEqual(lhs.y, rhs.y, accuracy: accuracy, message, file: file, line: line)
        XCTAssertEqual(lhs.z, rhs.z, accuracy: accuracy, message, file: file, line: line)
    }

    /// What an entity's own X axis points along in the world.
    private func worldXAxis(of entityId: EntityID) -> simd_float3 {
        simd_act(entityWorldRotation(entityId: entityId), simd_float3(1, 0, 0))
    }

    // MARK: - Undo

    func test_aDragOfSeveral_isOneStepToUndo() {
        let first = makeBox("First", at: simd_float3(-2, 0, 0))
        let second = makeBox("Second", at: simd_float3(2, 1, 0))
        selectionManager.selectEntities([first, second])
        let undo = EditorUndoManager.shared

        undo.beginTransformEdit(entityIds: gizmoTransformTargets())
        applyGizmoTranslation(byWorld: simd_float3(0, 0, 3))
        undo.commitTransformEdit(entityIds: gizmoTransformTargets())

        XCTAssertEqual(undo.undoHistory, ["Transform 2 Entities"])
        assertNearlyEqual(getPosition(entityId: second), simd_float3(2, 1, 3))

        undo.undo()
        assertNearlyEqual(getPosition(entityId: first), simd_float3(-2, 0, 0))
        assertNearlyEqual(getPosition(entityId: second), simd_float3(2, 1, 0))

        undo.redo()
        assertNearlyEqual(getPosition(entityId: first), simd_float3(-2, 0, 3))
        assertNearlyEqual(getPosition(entityId: second), simd_float3(2, 1, 3))
    }

    func test_aDragThatMovedOneOfThem_isNamedAsOne() {
        let first = makeBox("First"), second = makeBox("Second", at: simd_float3(2, 0, 0))
        let undo = EditorUndoManager.shared

        undo.beginTransformEdit(entityIds: [first, second])
        translateTo(entityId: second, position: simd_float3(2, 5, 0))
        undo.commitTransformEdit(entityIds: [first, second])

        XCTAssertEqual(undo.undoHistory, ["Transform Entity"])
    }

    func test_aDragThatMovedNothing_leavesNothingToUndo() {
        let first = makeBox("First"), second = makeBox("Second")
        let undo = EditorUndoManager.shared

        undo.beginTransformEdit(entityIds: [first, second])
        undo.commitTransformEdit(entityIds: [first, second])

        XCTAssertFalse(undo.canUndo)
    }

    func test_undoingATurnOfSeveral_putsPlaceAndTurnBack() {
        let first = makeBox("First", at: simd_float3(-2, 0, 0))
        let second = makeBox("Second", at: simd_float3(2, 0, 0))
        EditorViewportSettings.shared.tool = .rotate
        selectionManager.selectEntities([first, second])
        let undo = EditorUndoManager.shared

        undo.beginTransformEdit(entityIds: gizmoTransformTargets())
        applyGizmoRotation(axis: simd_float3(0, 1, 0), degrees: 90)
        undo.commitTransformEdit(entityIds: gizmoTransformTargets())
        undo.undo()

        assertNearlyEqual(getPosition(entityId: first), simd_float3(-2, 0, 0))
        assertNearlyEqual(getPosition(entityId: second), simd_float3(2, 0, 0))
        assertNearlyEqual(worldXAxis(of: first), simd_float3(1, 0, 0))
    }
}
