# The Conduct of Magic: working rules

Godot 4.7 (GDScript) game. Every design and project document lives in Linear, in the [The Conduct of Magic](https://linear.app/gavin-chandra/project/the-conduct-of-magic-9cc064a66c11) project (Gavin Chandra team), not in this repo. The game design is its [Game Design Document](https://linear.app/gavin-chandra/document/game-design-document-aabbcebb86ad). Read and write these documents with the Linear connector.

Gavin is the designer. Only decisions he has confirmed go into documents, including this file and the design doc. Offer options and recommendations in conversation; write them down only after he confirms.

## Pipeline

1. **Design doc.** Gameplay decisions come from the design doc. If a task needs a design decision the doc doesn't settle, ask Gavin rather than inventing one.
2. **Planning sheet (macro work only).** Before writing any code for macro work, draft a planning sheet (format below) and get Gavin's approval.
3. **Branch and draft PR.** One branch per piece of work, with a readable name that says what it is (`map-editor`, `disenchanting-rules`). Open the PR as a draft.
4. **Checks.** The PR must pass the automatic checks (see "Checks").
5. **Review and merge.** Gavin reviews and merges. Claude never merges.

**Macro work** is anything that adds or reshapes a system:
- a new autoload, or a change to what an existing one owns;
- a new or changed Resource schema, or anything that changes save data;
- scene structure (what owns what, how scenes load each other);
- new signals between systems;
- a change across more than about 3 files.

Bug fixes, renames and one-function changes are not macro work. They skip the sheet and go straight to a PR.

## Planning sheets

- Copy the [Planning sheet template](https://linear.app/gavin-chandra/document/planning-sheet-template-eedf3f7041b3). Keep it to about one page.
- Draft it in Linear as a sub-document of [Planning sheets](https://linear.app/gavin-chandra/document/planning-sheets-28561ed9aed6), titled `NNNN: Short title` (next free number) and marked as a draft, so Gavin can comment inline.
- Once approved, mark it approved in Linear and link it from the PR, so later work can read it.
- Code follows the approved sheet. If the plan has to change mid-way, stop and update the sheet with Gavin before continuing.

## Branches and test reports

Gavin tests features when he gets back to the project, so every batch of work leaves him a clear list of what to test and where.

- Each feature is built on its own branch.
- Also build **one combined branch** that merges every feature branch in the batch, so everything can be tested from one checkout. If that isn't possible (the features conflict, or one has to be tested alone), use the fewest branches you can and say in the report why they're separate.
- Write a **test report** for the batch from the [Test report template](https://linear.app/gavin-chandra/document/test-report-template-9ec2ffacdc30). For each branch to test, it lists what to test, how, and the acceptance criteria. This applies even when the batch is a single feature.
- Save the report in Linear as a sub-document of [Test reports](https://linear.app/gavin-chandra/document/test-reports-c115e160a353), titled `YYYY-MM-DD: Short title`.
- Open the PR from the combined branch, or one PR per branch that couldn't be combined. The PR description repeats the test report and links to it in Linear. When either one changes, update the other.
- Once a batch is merged, delete its remote branches: the combined branch and every feature branch in it. Also delete any other branch whose PR has been merged. Keep any branch that still has an open PR, or commits that aren't in a merged PR. If you can't delete them yourself, list them for Gavin, and remind him that turning on "Automatically delete head branches" (Settings → General) would do it for him.

## Coding style

Follow the [official GDScript style guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html): tabs, `snake_case` for files, functions and variables, `PascalCase` for `class_name`, `CONSTANT_CASE` for constants, and its ordering of class members. `gdformat` and `gdlint` (gdtoolkit) enforce it.

Principles for this codebase:
- **Static typing everywhere**: typed variables, parameters, return types and arrays.
- **Definition/instance split**: shared, immutable data in a `*Definition` Resource; per-object mutable state in an instance (as with `ItemDefinition` and `ItemInstance`).
- **Rules and conditions as Resources**, so they stay data-driven and editable in the inspector.
- **Components over deep inheritance**: small nodes that do one job (like `LineDetector`, `MaterialHolder`).
- **The cursor owns input** ("cursor is the brain"): player input is decided in the cursor, not in the things being hovered.
- **Signals go up, direct calls go down**: a node calls its children, children signal their parents.
- **No bare strings or magic numbers** for groups or collision layers: use named constants, and name layers in Project Settings.
- **No runtime state in `@export`**: exports are for designer-set data only.
- **No commented-out code**: delete it, git keeps history.
- **A `##` doc comment on every `class_name`** saying what the class is for.

## Merge policy

- `main` is protected. Every change goes through a PR.
- Only Gavin merges.
- A PR is mergeable when its checks are green and Gavin has approved it. A macro PR also links its approved planning sheet.
- One planning sheet maps to one PR, or to a short series of PRs listed in the sheet.
- Code PRs are squash-merged, so each change is one commit on `main`.

## Checks

Run these locally before pushing. CI runs the same on every PR.

- **Lint and format**: `pip install gdtoolkit==4.5.0`, then `gdformat --check <files>` and `gdlint <files>` on the `.gd` files you changed. CI only checks changed files, so a file you touch is brought up to style as part of that change.
- **Script check**: Godot 4.7.2 headless. `godot --headless --path . --import`, then `godot --headless --path . res://tools/ci/check_scripts.tscn`. It loads every project script (skipping `addons/` and `demo/`) and fails if any doesn't compile.
- **GUT tests**: `godot --headless --path . -s addons/gut/gut_cmdln.gd`. It runs every `test_*.gd` under `tests/gut/` (see `.gutconfig.json`) and exits with an error if any test fails. New tests go there as `GutTest` scripts; the GUT panel in the editor runs them too.
- **Rule tests**: `godot --headless --path . res://tests/test_inscription_board.tscn`. It exits with an error if any check fails. Add checks there when you change the inscribing rules.
