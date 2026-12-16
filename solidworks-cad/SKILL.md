---
name: solidworks-cad
description: Build, assemble, draw and review SolidWorks models on SolidWorks 2018–2027 via the solidworks MCP server. Covers part design (sketches, bosses, holes, patterns, fillets, shell, material, configurations, sheet metal, curves, surfaces), assembly mates and Toolbox fasteners, weldment frames, drawing release packages (views, dimensions, BOM/hole/cut-list tables, PDF/DXF/STEP exports), DFM/manufacturing review, quality validation and environment administration. Use when the user asks to create, modify, analyze, export or validate a SolidWorks part, assembly, weldment or drawing; any CAD plan, YAML project, batch read, or SolidWorks API automation task.
---

# SolidWorks CAD (unified)

One skill for the whole SolidWorks workflow: parts, assemblies, weldments, drawings,
reviews, validation and administration, all driven by the `solidworks` MCP server.
Op field details live in `references/<group>-ops.md`; load the one you need with
`get_skill("solidworks-cad", file="references/<file>")` or `describe_cad_ops(ops=[...])`.

## Routing (strict, in this order)

1. **`execute_cad_plan`** for every creation or modification: one plan for one
   document, one *project* for several parts, assemblies and drawings.
2. **`run_batch`** for reads, analysis or chained typed calls a plan cannot express
   (mate face indices, comparisons, add-ins, catalogs). One round trip for the whole chain.
3. **A single typed tool** only for one isolated query or tweak.
4. **`execute_python`, last resort.** Only for a SolidWorks API gap that 1–3 cannot
   reach. Name the gap to the user first; never use it for modeling the DSL covers.

## Workflow

1. Get missing requirements from the user (dimensions, units, material, output folder,
   revision); never invent them. Put the values in `parameters`.
2. Unsure of an op's fields? Call `describe_cad_ops(ops=[...])` once for every op you
   need, or read the matching `references/<group>-ops.md`.
3. Write the whole job as one plan or project. If the user has a workspace, save it as
   a `.yaml` file and pass the path, so it can be reviewed, versioned and reused.
4. Call `execute_cad_plan(plan)` directly. Use `inspect_cad_plan` only to preflight
   something uncertain; `dry_run=true` compiles without SolidWorks.
5. On `status: partial`, fix the failing step (only steps not yet completed), then
   `execute_cad_plan(plan, resume_from=<execution_id or prj-... id>)`. Never rerun from
   scratch: completed steps are already in the model.

## A plan (one document)

```yaml
version: 1
document: {type: part, mode: new}        # part | assembly | drawing; mode new | active
units: mm                                # every unsuffixed number; angles are degrees
parameters: {width: 80, depth: 60, t: 8}
features:
  - id: Base_Sketch
    op: sketch
    plane: front
    entities: [{type: rectangle, x1: 0, y1: 0, x2: $width, y2: $depth}]
  - {id: Base_Plate, op: extrude, profile: Base_Sketch, depth: $t}
  - {id: Mount_Hole, op: hole, on: {of: Base_Plate, select: front}, at: [10, 10, $t], diameter: 6.6, through_all: true}
  - {id: Mount_Hole_Pattern, op: pattern, type: linear, features: [Mount_Hole], count: 3, spacing: 30}
  - {id: Edge_Fillets, op: fillet, radius: 3, edges: {of: Base_Plate, type: straight, direction: z, count: all}}
verification: {rebuild: true, expect: {bodies: 1}}
```

Expressions: `$width / 2 + 1`, unit suffixes `"5in"`. `after: [ids]` forces order.

## Op index

| Job | Ops | Reference | Look names up first |
|---|---|---|---|
| Solid features | sketch, extrude, cut, revolve, sweep, loft, rib, hole, fillet, chamfer, shell, pattern, dimension, edit, configuration, material, appearance, body_as_part | part-ops.md | |
| Standard holes | hole_wizard, advanced_hole | hole-ops.md | `browse_hole_wizard` |
| Reference geometry, 3D paths | plane, axis, point, coordinate_system, sketch3d | reference-ops.md | |
| Curves (helix, split line, composite path ...) | curve | curve-ops.md | |
| Surfaces | surface, surface_edit, thicken | surface-ops.md | |
| Sheet metal | base_flange, edge_flange, hem, sheet_metal | sheet-metal-ops.md | |
| Welded frames | structural_member, weldment_trim, end_cap, gusset, weld_bead | weldment-ops.md | `browse_weldment_profiles` |
| Assemblies | component, fastener, mate, explode | assembly-ops.md | `browse_toolbox` |
| Drawings | sheet, view, annotate, table | drawing-ops.md | `list_drawing_resources` |
| Properties, output, automation | properties, save, export, render, scene, decal, macro, addin | output-ops.md | |

Rules:
- **Never model a standard part.** Bolts, screws, nuts, washers and pins are `fastener`
  ops from the Toolbox; standard holes are `hole_wizard`; frame members are weldment
  profiles.
- **Never guess a catalog string.** `standard`, `size`, `profile_type`, `format` and
  `template` values come from the `browse_*` / `list_*` tools above, all levels in one
  `run_batch`.
- Add-ins (Toolbox, Weldments) load on demand; `addin` loads one explicitly.

## A project (several documents, one call)

```yaml
version: 1
project: {name: Gearbox, code: GBX, revision: A}
units: mm
parameters: {wall: 4}                        # inherited; a document's own parameters win
output_dir: C:/Work/Gearbox                  # omit: next to the plan file
documents:
  - {id: housing, name: Housing, plan_file: housing.yaml, exports: [STEP]}
  - id: shaft
    name: "Shaft {length}"
    for_each: {as: length, values: [100, 150]}   # a family: shaft_100, shaft_150
    plan: {features: [...uses $length...]}
  - id: gearbox
    type: assembly
    name: Gearbox
    keep_open: true
    plan: {features: [{id: Housing_1, op: component, file: "@housing", fixed: true}]}
  - id: gearbox_drawing
    drawing_of: gearbox                        # same number and name as its model
    exports: [PDF]
    plan: {features: [{id: Front_View, op: view, view: front, position: [120, 150]}]}
```

- `"@<doc id>"` becomes that document's saved path and orders the documents.
- Every document is validated before anything runs; all problems come back together.
- Each document is saved, gets `PartNo`/`Description`/`Revision` properties, is exported,
  then **closed** (unless `keep_open` or last) to keep memory free.
- Document entry keys: `id`, `name`, `type`, `kind` (part/sheet_metal/weldment/purchased),
  `plan` or `plan_file`, `parameters`, `save` (explicit path), `number`, `drawing_of`,
  `sheet`, `properties`, `exports`, `keep_open`, `after`, `for_each`.

### Generators

```yaml
- repeat: {count: 4, as: i, start: 1}           # or for_each: {as: d, values: [6, 8]}
  features:
    - {id: "Rib_{i}_Sketch", op: sketch, plane: right, entities: [...uses $i...]}
    - {id: "Rib_{i}", op: rib, profile: "Rib_{i}_Sketch", thickness: 3}
```

Prefer a `pattern` op for geometric repeats; use generators when each copy differs.

## Naming and folders (default, industry practice)

- Feature ids are descriptive PascalCase_With_Underscores (`Base_Plate`,
  `Mount_Hole_Pattern`, `Front_View`); they become feature-tree names. Generic ids such
  as `s1` or `f2` are accepted but flagged.
- **Adapt first.** If `output_dir` already holds SolidWorks files, the project follows
  their folders, file-name pattern and next free number (`layout.source: detected`).
- Otherwise a standard tree: `<CODE>_<Name>/01_Parts, 02_Assemblies, 03_Drawings,
  04_Sheet_Metal, 05_Exports/<FMT>, 06_Renders, 07_Plans`. Files are named
  `<CODE>-<TYPE><NNNN>_<Description>` (P part, A assembly, SM sheet metal, W weldment,
  PB purchased), each type with its own counter. A drawing shares its model's name. The
  revision is a property; exports add `_Rev<X>`.
- Only pass `save:` paths or `layout: flat` when the user asks for them.

## Selectors, mates and other details

- Faces and edges are chosen by meaning: `{of: Base_Plate, select: front}`,
  `{of: Base_Plate, type: circular, radius: 3, count: all}`. Full table:
  `references/selectors.md`.
- Mates take face indices: one `run_batch` of `analyze_assembly(analysis_type="faces")`
  per component, then the mates as a second plan.
- A selector or verification failure returns `error.hint`; follow it, don't guess.

## Part design

### Build order that rebuilds reliably

1. Base sketch on a standard plane (`front`, `top`, `right`), fully defined with
   `constraints` and `dimensions` when the design intent matters.
2. Base feature: `extrude`, `revolve`, `sweep` or `loft`.
3. Secondary features on faces chosen by selectors: `{of: Base_Plate, select: front}`.
   Never use guessed indices.
4. Holes: `hole_wizard` for anything that takes a fastener or a tap (clearance,
   counterbore, countersink, tapped, slots; every position in one op's `at`), with
   standard, fastener type and size from `browse_hole_wizard`. Plain `hole` only for a
   non-standard bore. `pattern` (linear, circular or mirror) for repeated features.
5. Fillets and chamfers last, so edge selections stay stable.
6. `shell`, `material`, `appearance`, `properties`.

### Editing an existing part

- Read first, in one `run_batch`: `analyze_model(analysis_type="features")` (tree and
  driving dimensions) plus `analyze_model(analysis_type="summary")`.
- Then one plan with `document: {mode: active}` and the changes as ops: `dimension`
  (e.g. `name: "D1@Base_Sketch"`) to change a size; `edit` to suppress, unsuppress or
  delete a feature; `configuration` to switch configurations; new features that
  reference existing ones by their tree names in selectors.

### Sheet metal

Start with `base_flange` (thickness, bend radius, K-factor), then `edge_flange`, `hem`
and `sheet_metal` (miter flange, tab and slot, sketched bend, fold, flat pattern). See
`references/sheet-metal-ops.md`. In a project, set `kind: sheet_metal` so the file goes to
`04_Sheet_Metal/` with the `SM` code.

### Curves

One op, `curve`, with a `type` (fields: `references/curve-ops.md`):
- **Springs and threads:** `type: helix` from a circle `sketch` plus two of `pitch`,
  `height`, `revolutions`, then a `sweep` of a small circle along it (`path: <curve id>`).
- **Splitting a face** (paint boundary or draft): `split_line` (`kind: projection` with
  a `sketch` and `faces`).
- **A sweep path from several sketch segments or edges:** `composite` with
  `segments: [{of: Path_Sketch}]`.

### Surfaces

For shapes a solid feature cannot make (a skin, a blend, a trimmed patch), model
surfaces, then turn them into a solid. Fields: `references/surface-ops.md`.
- `surface` with a `type`: `extrude`, `revolve`, `sweep`, `loft`, `boundary`, `fill`,
  `planar`, `offset`, `ruled`, `radiate`, `mid`, `flatten`. A sweep `path` or a boundary
  profile may be a `curve` id. `freeform`, `parting` and `from_mesh` work only where
  SolidWorks exposes an API and may fail with `UNSUPPORTED_CAPABILITY`.
- `surface_edit` with a `type`: `knit` (sew sheet `bodies`), `extend`, `delete_face`,
  `replace_face`, `delete_hole`, `cut` (cut a solid with a surface), `trim`, `untrim`.
- `thicken` makes the sheet body a solid (`side`, or `cut: true`), or use `fill_volume`
  on a closed knit body. Pick sheet bodies with `bodies: {type: sheet, count: all}`.
- A surface fillet is the existing `fillet` op with face selections.

## Assembly integration

### Principle: mates define the assembly, not coordinates

- **Ground exactly one component** (`fixed: true`), the base the others build on: frame,
  housing, base plate. Never fix a second one to "hold it in place".
- **Every other component floats** (`fixed: false`). Its `position` is only a drop point
  near its seat, so it does not land inside another part; mates then locate it.
- **Fully define each rigid part with mates**, usually three: a `concentric` (shaft or
  pin in bore), a `coincident` (seating face on face, `alignment: anti_aligned` for
  opposed faces) and one rotation lock (`coincident` or `parallel` of two flat faces, or
  `angle`). List the seating `coincident` before the `concentric`: mates solve in order,
  and a concentric solved first can fix the axis the wrong way round (error 51 on the
  seat). Leave a degree of freedom free only where the user wants motion (a hinge, a
  slide).
- Spacing comes from `distance` / `angle` mates, never from moving a component.
- Mechanisms use mechanical mates (`gear`, `rack_pinion`, `screw`, `cam`, `slot`,
  `hinge`) and limit mates through `options`.

### Workflow: two plans, one batch

1. **Place** (plan 1, or the assembly document of a project): the grounded base, the
   floating components and any `fastener` ops, each with a drop `position`.
2. **Read the mate faces** in one `run_batch`, one `analyze_assembly` per component
   (instance names come from the plan result's `features` map, plan id -> name). Pick
   faces by their reported type, normal, radius and position: the bore is the cylinder
   whose radius matches the pin, the seat is the plane whose normal faces it.
3. **Mate** (plan 2, `document: {mode: active}`), every interface in one plan. Inside
   the plan that placed them, use `of: <component id>` instead of `component`.

### Fasteners: Toolbox, mated like any part

Never model a bolt, nut, washer or pin. `browse_toolbox` (standard -> category -> part ->
size, all levels in one `run_batch`) returns a ready `fastener` op. Drop it floating near
its hole, then mate it: `concentric` shank to hole, `coincident` underside of the head
(or washer, nut) to the clamped face. A washer and a nut stack the same way on the same
hole axis. A size the Toolbox master lacks is made in a copy next to the assembly
(`target_dir`), never in the shared library.

### Validate (one run_batch)

- `analyze_assembly(analysis_type="mate_diagnostics")`: every mate `ok`, no
  `MateOverdefined`, zero rebuild errors. An over-defined mate is a redundant
  constraint: delete or suppress it (`edit` op), do not add more.
- `analyze_assembly(analysis_type="components")`: exactly one component `fixed`; every
  other one located by mates.

A solved mate proves the constraint was accepted, not fit, clearance or strength. The
server has no interference check: report interference and clearance as "not checked"
unless the user supplies criteria for quality validation to measure.

`explode` (steps of `{components, direction, distance}`) is only for a presentation or
service sequence; it never replaces mates. `body_as_part` saves a multibody part's body
as its own part.

## Weldment frames

### Confirm before building

Ask for what is missing; never invent it: overall size and load/use; profile standard,
type and size (or an existing `.sldlfp` file) and material; corner style (mitre or
butt), end treatment (open, capped) and which joints get gussets; weld size and whether
welds are continuous or intermittent; drawing sheet size, scale, views and whether a cut
list is needed.

### Workflow

1. **Profiles.** Call `browse_weldment_profiles()` for the standards, then
   `browse_weldment_profiles(standard=...)` for the profile types, then with
   `profile_type` for the sizes. Do all of it in one `run_batch`. Use the names exactly
   as listed. Never guess a size: a missing profile fails the step.
2. **Layout.** One `sketch3d` per group of members that share a corner treatment (a
   closed `polyline` for a mitred rectangle, `line` entities for legs), or a `sketch` on
   a plane. Dimensions come from `parameters`.
3. **Members.** `structural_member` with `standard`, `profile_type`, `size` and `groups`.
   The Weldment feature is added for you.
4. **Trim.** `weldment_trim` where members overlap (`end_trim` against a boundary, or
   `end_miter` / `end_butt1` / `end_butt2` between two members).
5. **Ends and corners.** `end_cap` on the end faces, `gusset` between two faces.
6. **Welds.** `weld_bead` between two face sets, or along edges.
7. **Drawing.** `sheet`, `view` ops, then a `table` of `type: weldment_cut_list`.

### Groups, corners and trims

- A `structural_member` takes one or more `groups`. Each group's `segments` selector
  names the sketch (`of: <sketch id>`); with no `count` it takes every segment of that
  sketch. Narrow it with `direction: y`, `near: [x, y, z]` or `index`. Segments of one
  group that meet at a vertex get its `corner_treatment`: `end_miter`, `end_butt1`,
  `end_butt2` or `none`.
- A group may override `rotation` (degrees about the path), `mirror` (`horizontal` or
  `vertical`), `gap` (needs a corner treatment) and `merge_miter` (mitre only). The
  member-level `rotation` and `mirror` apply to groups that do not set their own.
- Members in different groups, or in different `structural_member` features, do not join
  automatically: use `weldment_trim`. Every trim type needs a `boundary`:
  `{bodies: <selector>}` or `{faces: <selector>}`. Pick members with
  `bodies: {of: <structural_member id>, count: all}`.
- `profile_file: "C:/profiles/tube.sldlfp"` replaces standard, profile_type and size.
  `transfer_material: true` gives the members the profile's material.

### End caps, gussets and welds

- `end_cap`: `faces` (the end faces; `count: all`), `thickness`, `direction`
  (`outward` or `inward`), `offset` (inset from the outer edges) or `inset_ratio`, and
  `corner: chamfer|fillet` with `corner_size`.
- `gusset`: two planar faces, written as a list of two selectors (one face each) or one
  selector with `count: 2`. `profile: triangular` takes `d1`, `d2`; `polygonal` adds
  `d3` or `angle`. `thickness`, `side` (`left`, `both`, `right`), `location`
  (`mid_point`, `start`, `end`), `offset` and `chamfer` are optional. Gussets are
  best-effort: a `WELDMENT_FAILED` error is possible; keep gussets last or leave them out.
- `weld_bead`: `faces` with `second_faces`, or `edges`; `size`; `sides: selected|both`;
  `intermittent: {length, pitch}` for a stitch weld (pitch is centre to centre). Some
  SolidWorks versions do not apply `sides: both` and `intermittent` (the result carries a
  `warnings` entry); the bead is a continuous one on the selected side.
- Selectors pick faces by meaning: `select: top`, `normal: x`, `near: [x, y, z]`. Name
  the feature the face belongs to in `of`.

## Drawing release

### Confirm before building

Ask the user for anything that is missing. Never invent controlled drawing data: source
model and configuration; views (projection: first or third angle), sheet size and scale;
title-block data (part number, description, material, finish, drawn by); revision,
tolerances, general notes; export formats and destination.

### The package in one call

```yaml
version: 1
project: {name: Bracket, code: BRK, revision: B}
units: mm
documents:
  - id: bracket
    name: Mounting Bracket
    plan_file: bracket.yaml                   # or an inline plan
    properties: {Material: "AISI 304", Finish: "Bead blast"}
    exports: [STEP]
  - id: bracket_drawing
    drawing_of: bracket                       # BRK-P0001_Mounting_Bracket.SLDDRW
    exports: [PDF, DXF]
    sheet: {size: A3, scale: [1, 2]}          # ISO first-angle; the op is added before the views
    plan:
      features:
        - {id: Front_View, op: view, view: front, position: [100, 150], scale: 1}
        - {id: Top_View, op: view, view: top, position: [100, 60], scale: 1}
        - {id: Right_View, op: view, view: right, position: [220, 150], scale: 1}
        - {id: Model_Dimensions, op: annotate, action: model_dimensions}
        - {id: Center_Marks, op: annotate, action: center_marks}
        - {id: Finish_Note, op: annotate, action: note, text: "BREAK SHARP EDGES 0.5 MAX", point: [30, 20]}
        - {id: Parts_List, op: table, type: bom, view: Front_View, bom_kind: parts_only, anchor: top_right}
```

- Views without `model` use the `drawing_of` model. To draw an existing file, set
  `model: "C:/.../part.SLDPRT"` instead.
- The drawing shares its model's number and name; saved to `03_Drawings/`.
- `PartNo`, `Description` and `Revision` are written as custom properties, so the title
  block fills itself.
- Exports go to `05_Exports/<FMT>/` with `_Rev<X>`, e.g.
  `BRK-P0001_Mounting_Bracket_RevB.PDF`.
- Section views: `view: section` with `section_line` (and `section_edge_point`, `label`).
  Standard and pictorial views: `front`, `top`, `right`, `left`, `back`, `bottom`,
  `isometric`, `dimetric`, `trimetric`. Flat patterns: `view: flat_pattern` with
  `hide_bend_lines`. Field details: `references/drawing-ops.md`.

### Sheet and tables

- `sheet` sets up the active sheet: `size` (default `A3`, ISO first-angle projection;
  `A4`, `A2`, `A1`, `A0`, `ANSI_A`..`ANSI_E`, or `custom` with `width` and `height`),
  `format` (a `.slddrt` path, a format name such as `a3 - iso`, or `none`),
  `show_format`, `scale` as `[num, den]`, `projection: third` for ANSI, and `new: true`
  for an extra sheet. Put it first. In a project, give the document entry `sheet: {...}`
  and the op is added for you.
- `table` takes a `type`: `general` (`rows` and `columns`, or `data`), `bom` (`view`,
  `bom_kind`: `top_level`, `parts_only`, `indented`; `configuration`), `hole` (`view`,
  `datum`, `faces`), `revision`, `weldment_cut_list`, `weld`, `bend`, `punch` (each
  with a `view`) and `general_tolerance` (`tolerance_class`: `f`, `m`, `c` or `v`,
  ISO 2768). All take `at` (position on the sheet), `anchor` and `template`. `view` is a
  `view` op's id, so the table runs after it.
- Call `list_drawing_resources` (alone or in `run_batch`) before writing a `format` or a
  `template` name: it lists the sheet formats, drawing templates, table templates and
  paper sizes. Never guess a template name.

### Review before release

In one `run_batch`: `analyze_drawing(include_geometry=false)` for views, dimension
counts and dangling items; `analyze_model(analysis_type="summary")` on the model for mass
and material. Report the file paths and a checklist: views, annotations, properties and
exports completed, and the release data **not** supplied or not verified (tolerances,
GD&T, standard compliance). Tool success is not a standards review.

## Manufacturing review (DFM)

### Inputs to establish

Before judging anything, establish: the process (machining, sheet metal, casting,
molding, additive, welding); the material and stock, the machine and tool limits; critical
dimensions and finish; production volume. State which are missing. You are a reviewer,
not a manufacturability certifier.

### Evidence in one call

```json
[{"id": "summary", "tool": "analyze_model", "args": {"analysis_type": "summary"}},
 {"id": "features", "tool": "analyze_model", "args": {"analysis_type": "features"}},
 {"id": "holes", "tool": "analyze_model", "args": {"analysis_type": "faces", "select": {"type": "cylindrical", "count": "all"}}},
 {"id": "bodies", "tool": "analyze_model", "args": {"analysis_type": "bodies"}},
 {"id": "configs", "tool": "analyze_model", "args": {"analysis_type": "configurations"}}]
```

- Sheet metal: also read the feature tree for bend radius and K-factor, and use
  `analyze_drawing` on a flat-pattern view when one exists.
- Assemblies: `analyze_assembly(analysis_type="components_flat")` for the bill of
  materials and `mate_diagnostics`.
- Drawings: `analyze_drawing` for dimension coverage of critical features.

### Findings

For each finding give: the evidence (feature or face, measured value); the likely process
impact; the severity; a question or a proposed change. Keep measured facts separate from
assumptions. Do not infer any of these from geometry alone: material properties; tool
access or bend feasibility; weldability, tolerances or regulatory compliance.

Return a proposed change as a CAD plan for approval (e.g. `dimension` ops on named
dimensions, or an `edit` op to suppress a feature). Run it only when the user approves,
on a copy or a new revision.

## Quality validation

### Start from the criteria

Identify these before measuring anything: the reference revision or document; the units
and tolerances; the outputs expected. **Never create acceptance thresholds on the user's
behalf.** If a criterion is missing, ask for it, or report the item as "not checked".

### Verification inside the build

```yaml
verification:
  rebuild: true                                   # force-rebuild, count errors
  expect:
    bodies: 1
    volume: {value: 24000, tolerance: 0.01}       # plan units^3, relative tolerance
    max_errors: 0
```

Every planned feature is also checked as present. A failure returns `VERIFICATION_FAILED`
with the measured values. Report them; don't rerun hoping for a pass.

### Evidence in one round trip

```json
[{"id": "rev_a", "tool": "analyze_model", "args": {"analysis_type": "mass_properties"}},
 {"id": "diff", "tool": "compare_documents",
  "args": {"document_a": "C:/Released/BRK-P0001_Bracket.SLDPRT", "document_b": "BRK-P0001_Bracket.SLDPRT",
           "volume_tolerance_percent": 0.5, "area_tolerance_percent": 0.5}},
 {"id": "tree", "tool": "analyze_model", "args": {"analysis_type": "features"}},
 {"id": "rebuild", "tool": "rebuild_document", "args": {"force": true}}]
```

- `compare_documents` takes file paths or titles of open documents. It closes any
  document it had to open, so validation never piles up memory.
- For assemblies, add `analyze_assembly(analysis_type="mate_diagnostics")`. For drawings,
  add `analyze_drawing`. Use `include_data: false` for a pass/fail-only summary.

### Report

For each criterion give: the exact check, the measured value, the tolerance and
**pass / fail / not checked**; the tool call that produced it. "not checked" is different
from "passed"; matching topology or volume does not prove dimensional, material, safety,
regulatory or drawing-standard compliance. Name what the server cannot establish.

## Administration

### Health and installation

- `get_solidworks_info`: version, revision, the capabilities this build supports, and
  loaded add-ins.
- From a shell, `solidworks-mcp doctor` (or `--offline`) checks the OS, the SolidWorks
  install, pywin32, the environment, the registered MCP clients and memory.
- `solidworks-mcp install` / `uninstall` registers or removes the server for each
  client (global, project or local scope). Re-running the installer updates it in place.

### Memory and open documents

- The server watches free RAM and commit before every call. When memory is low, it
  closes **idle, saved** documents least recently used first. It never closes: the active
  document; pinned documents; documents referenced by an open assembly or drawing;
  documents another agent used recently.
- `manage_memory(action="status")`: the memory figures, thresholds and every open document
  with why it is kept.
- Unsaved documents are never closed silently. They come back in
  `state.memory.needs_confirmation`. **Ask the user**, then call
  `manage_memory(action="release", save=[approved titles])`. Use `dry_run: true` to
  preview.
- `manage_memory(action="pin", documents=[...])` / `unpin` protects a document that a
  workflow still needs.
- Settings (environment): `SOLIDWORKS_MEMORY_MIN_FREE_MB`, `..._CRITICAL_FREE_MB`,
  `..._SAVE_POLICY` (`ask`, `auto` or `never`), `..._MAX_OPEN_DOCUMENTS`. Below the
  critical level, heavy operations are refused with `MEMORY_LOW`.

### Shared sessions

Several agents or sub-agents may drive one SolidWorks: plans run one at a time per server;
each server process records which documents it is using, so another agent's memory guard
leaves them open. Coordinate through file paths and document names, never through the
active window.

### Add-ins, macros and settings

- `add_addin` / `remove_addin`, by name or GUID, with `load_at_startup` when asked. In a
  plan, the `addin` op loads one at the start of a part, assembly or drawing plan.
- The Toolbox and Weldments add-ins load on demand when a `fastener` or weldment op needs
  them, so an explicit `addin` step is rarely required. `load_at_startup` changes the
  registry, so it needs the user.
- `run_macro(file_path, module, procedure)`, or the `macro` plan op, only for a reviewed
  macro the user names. Confirm the file, module and procedure. A macro can touch more
  than the active document.
- `set_units` changes the document units. Do not change global preferences or overwrite
  files without explicit authorization.

## run_batch (reads and leftovers)

```json
[{"id": "mass", "tool": "analyze_model", "args": {"analysis_type": "mass_properties"}},
 {"tool": "export_document", "args": {"formats": ["STEP"], "output_path": "C:/Out/GBX-P0001_Housing_RevA.STEP"}},
 {"tool": "compare_documents", "args": {"document_a": "C:/RevA/Housing.SLDPRT", "document_b": "Housing.SLDPRT"}}]
```

An argument written as `{"$ref": "mass.data.<key>"}` takes the value from an earlier
call's result. `stop_on_error` defaults to true.

## General rules

- Never overwrite source component files, a released file or revision without approval.
- Never overwrite a released file or revision without approval. A new revision is a
  `project.revision` change: properties update, and exports get a new `_Rev` suffix.
- Keep the editable drawing and model next to the exports.
- Feature names are descriptive PascalCase ids; never `s1`, `f2`.
- `status: done` comes with `verify`; report it with the saved path. `status: partial`:
  fix the failed step, then resume with `resume_from=<execution_id>`.
- Stay read-only while reviewing; never repair the candidate. Hand findings to the design
  owner, or propose a fix as a plan for approval.

## Last resort

`execute_python` only for an API call no op or tool reaches; state the gap first, keep the
script to it, use the `compat` helpers, and report exactly what it changed. It runs
arbitrary code with no validation, checkpoint, rollback or resume.
