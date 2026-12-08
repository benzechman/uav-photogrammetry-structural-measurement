# UAV Photogrammetry Structural Measurement

A five-stage MATLAB pipeline (S1-S5) that turns a UAV photogrammetry point cloud of a steel truss into a measured member wireframe. S1 cleans the cloud, S2 removes ground and separates the structure from clutter, S3 splits the structure into planar surface patches, S4 merges patches into members and measures each member's axis, length, width and depth, and S5 scores the result against synthetic ground truth and exports a DXF wireframe of the member axes. It runs on base MATLAB with no toolboxes (R2026b for the fall 2026 runs, R2025a for earlier versions). Distance thresholds are multiples of the point spacing `s_grid`, so the pipeline has no absolute tuning constants.

<p align="center">
  <img src="docs/images/real_watertower.jpg" alt="Point cloud of a steel water tower from a drone survey" height="260">
  <img src="docs/images/deliver_wireframe.jpg" alt="Measured member wireframe of a synthetic truss with member lengths" height="260">
</p>
<p align="center"><em>Left: a drone point cloud of a steel water tower. Right: the measured member wireframe S4 and S5 produce, with member lengths.</em></p>

Developed for EGR 381 Independent Study, Wake Forest University Department of Engineering, Fall 2026, by Ben Zechman.

**Full report (PDF, 22 pages):** [Automated Structural Measurement from UAV Photogrammetry](report/Zechman_2026_Automated_Structural_Measurement_from_UAV_Photogrammetry.pdf)

## How to run

Point clouds and pipeline outputs are not included in this repository.

1. Create a folder named `Pix4D Exports/` next to the scripts and put a Pix4D export (`.las`, `.xyz`, `.txt` or `.csv`) in it. If the folder holds more than one cloud, S1 uses the newest and prints which one it chose.
2. Open each script in MATLAB and press **Run**, in this order: `S1_LoadClean`, `S2_Segment`, `S3_SurfacePatches`, `S4_MemberModel`, `S5_Verify`. Leave every setting at its default. Each of S2-S4 picks up the newest output of the stage before it.
3. Results are written to `outputs/<cloud name>/`. By default S5 scores every dataset folder under `outputs/`. A real scan has no ground truth, so it gets its DXF and a row of NaN scores.
4. For scripted or batch runs, set the `PIPELINE_*` variables before running a script. Each script's header describes them: `PIPELINE_INPUT_FILE`, `PIPELINE_OUTPUT_ROOT`, `PIPELINE_S1_FILE` to `PIPELINE_S4_FILE`, `PIPELINE_OUTPUT_DIR`, `PIPELINE_OUTPUTS_ROOT`, `PIPELINE_DATASETS` and `PIPELINE_PARAMS`.

## What each script does

Every script also writes a step log CSV and a QA figure.

| Script | What it does | Main outputs (in `outputs/<dataset>/`) |
|---|---|---|
| `S1_LoadClean` | Loads the cloud, sets a local origin, and estimates point spacing and density. Removes invalid and gross points, exact duplicates, statistical (SOR) and radius (ROR) outliers, and small fragments. | `S1_clean.mat`, `S1_removal_log.csv` |
| `S2_Segment` | Removes ground with a cloth simulation filter (CSF), then clusters objects by connected components. Rejects clutter (vegetation, remaining flyers, fragments) and estimates the noise sigma. | `S2_segments.mat`, `S2_label_log.csv`, `S2_cluster_table.csv` |
| `S3_SurfacePatches` | Computes PCA normals, grows regions at a 15 degree normal tolerance, and splits regions by direction into planar faces. Computes patch features and adjacency. It over-segments on purpose so S4 only has to merge. | `S3_patches.mat`, `S3_patch_table.csv` |
| `S4_MemberModel` | Merges patches into members, fits each member's axis, trims the endpoints and bridges them into nodes, and measures observed length, width and depth. Joins pieces of one line broken at a joint and groups connected parallel lines of a built-up member (such as a laced tower leg) into a composite member. It assigns no member type and computes no section properties. | `S4_members.mat`, `S4_member_table.csv`, `S4_composite_table.csv` |
| `S5_Verify` | Scores S1-S4 end to end against synthetic ground truth and reports raw signed and absolute errors, with no acceptance thresholds applied. Writes a georeferenced DXF R12 wireframe of the member axes, with one layer per S2 cluster, nodes, and a ground truth layer. Also writes a plain-language summary handout (set `MAKE_TAKEAWAYS = false` to skip it). | `S5_member_axes.dxf`, `S5_member_errors.csv`, `S5_stage_metrics.csv`; cross-dataset tables and figures in `outputs/S5_verify/` and `outputs/S5_summary/` |

## Limitations

- S3 and S4 fit planar faces and box sections only. Round members such as pipes are not modelled.
- S5 exports member axes only (no solids, no IFC).
- The scripts report raw errors and leave acceptance tolerances to the user.
- The pipeline has been tested on synthetic truss footbridge datasets at five noise levels and has not yet been validated on a real scan.

## Repository layout

The five scripts come in two versions with identical executable code.

| Version | Where | What it is |
|---|---|---|
| Commented | `S1_LoadClean.m` ... `S5_Verify.m` in the repository root | The commented originals. Each header gives the purpose, inputs, outputs and changelog, and the comments explain the settings, the `PIPELINE_*` variables and the reasoning behind each parameter. Run these. |
| Code only | [`code-only/`](code-only/) | The same five scripts with comments removed, for reading the code on its own. |

| Path | Contents |
|---|---|
| `tools/strip_comments.py` | Generates `code-only/` from the commented scripts. `python3 tools/strip_comments.py --check` confirms the two versions hold the same code. |
| `report/` | The full project report (PDF). |
| `docs/images/` | Images used on this page. |

## Example output

<p align="center"><img src="docs/images/field_west_members.jpg" alt="Members S4 measured on the West side of the water tower" width="520"></p>
<p align="center"><em>The straight members S4 measured on the West side of the water tower, with the 12 longest labeled by length. Green members are confident; red are low confidence.</em></p>
