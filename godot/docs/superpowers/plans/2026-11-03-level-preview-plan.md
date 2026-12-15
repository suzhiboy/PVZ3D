# 关卡开始前 3D 预览页 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan.

## Goal

在关卡战斗前展示该关卡会出现的僵尸 3D 模型。预览页支持返回、查看僵尸和进入现有植物选卡；选卡返回预览页，确认后进入原有 `_start_level()` 流程。

## Files

- `godot/scripts/ui/level_preview.gd`：新增预览页、3D 展示台、僵尸去重列表、按钮和模型生命周期。
- `godot/scripts/main.gd`：创建预览页、绑定信号、调整关卡/选卡/返回流程。
- `godot/scripts/ui/seed_chooser.gd`：只在需要时提供取消后的返回上下文，不改选卡规则。
- `godot/scripts/art.gd`：只复用现有模型函数；若需要展示比例辅助函数，保持无战斗副作用。
- `godot/scripts/main.gd` 测试入口：新增预览数据去重和无尽模式空波次覆盖。

## Task 1: Add red coverage for preview data and flow

1. Add a test path for a level with repeated zombie kinds across waves.
2. Assert the preview data contains each zombie once, preserving first appearance order.
3. Assert endless preview data is non-empty and does not crash with `waves=[]`.
4. Assert choosing a level opens preview mode before `SeedChooser`.

Check: test fails before the preview screen and data helper exist.

## Task 2: Implement preview data and 3D model lifecycle

1. Create `LevelPreview` as a `CanvasLayer` with a modal root and existing theme.
2. Add a helper that scans `waves[*].spawns[*].kind`, filters invalid/hidden kinds, deduplicates, and preserves order.
3. For endless mode, use `Data.zombie_kinds()` and show an “无尽模式可能出现” hint.
4. Build a `SubViewport`/`SubViewportContainer` stage with orthographic camera, light, floor, and one `Art.zombie_model()` instance at a time.
5. Clear the previous model and its animation/process state before showing another entry.
6. Use a safe procedural fallback through `Art.zombie_model()` when no external asset exists.

Check: data helper returns expected lists; model switch does not leave old stage children.

## Task 3: Wire the modal flow

1. Instantiate and bind `LevelPreview` in `main.gd`.
2. Change `_choose_level()` to open preview mode.
3. Preview “植物选择” opens existing `SeedChooser` for the same level.
4. Preview cancel returns to tomb menu.
5. Seed chooser cancel returns to preview, preserving selected picks.
6. Seed confirmation starts the existing `_start_level()` path unchanged.
7. Escape handling follows the modal stack: chooser → preview → menu.

Check: flow test covers menu → preview → chooser → preview/menu and final confirmation.

## Task 4: Add visible 3D list and UX details

1. Show zombie names, model cards, and current selection state.
2. Add buttons for “植物选择” and “僵尸查看”; keep the selected zombie model readable.
3. Display level name, goal, chapter, difficulty, and a compact “预计出现 N 种僵尸” count.
4. Keep the modal within the existing 1600×900 viewport and allow mouse/keyboard escape.

Check: all level metadata is shown without changing battle HUD or seed rules.

## Task 5: Verify

1. Run `git diff --check -- . ':(exclude).tmp'`.
2. Run existing `choice`, `flow`, `campaign`, `plants`, `zombies`, `coins`, `store`, `water`, `audio`, `art`, and `rules` tests when Godot is available.
3. Run static checks for all 12 levels and preview zombie references.
4. Report the Godot runtime limitation if the executable is unavailable.
