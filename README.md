<picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/01_hero_dark.svg"><img alt="Clayton Lab Research: members, measured from the air. Ben Zechman, Undergraduate Researcher. Advisor: Dr. Tricia Clayton. Wake Forest Engineering, EGR 381, Fall 2026. Five base MATLAB scripts with no toolboxes; 9 of 9 members found on synthetic trusses V1 to V4; 0.31% to 0.65% median length error on V1 to V4; 85 members built on the West side of a real water tower; entry-level UAV LiDAR costs 7.6 times the $4,145 camera kit." src="docs/readme/01_hero_light.svg" width="100%"></picture>

<p align="center">
  <a href="report/Zechman_2026_Automated_Structural_Measurement_from_UAV_Photogrammetry.pdf"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/cta_report_dark.svg"><img alt="Full report (PDF)" src="docs/readme/cta_report_light.svg" height="38"></picture></a>
  <a href="https://claude.ai/artifact/6nhCG4uDQxnhLGCudsY5TE"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/cta_website_dark.svg"><img alt="Research website" src="docs/readme/cta_website_light.svg" height="38"></picture></a>
  <a href="#how-to-run"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/cta_run_dark.svg"><img alt="How to run" src="docs/readme/cta_run_light.svg" height="38"></picture></a>
  <a href="#what-each-script-does"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/cta_scripts_dark.svg"><img alt="The five scripts" src="docs/readme/cta_scripts_light.svg" height="38"></picture></a>
</p>

A five-stage MATLAB pipeline (S1-S5) that turns a UAV photogrammetry point cloud of a steel truss into a measured member wireframe. Developed for EGR 381 Independent Study, Wake Forest University Department of Engineering, Fall 2026, by Ben Zechman. Advisor: Dr. Tricia Clayton.

**Full report (PDF, 22 pages):** [Automated Structural Measurement from UAV Photogrammetry](report/Zechman_2026_Automated_Structural_Measurement_from_UAV_Photogrammetry.pdf)  |  **Research website:** [Clayton Lab Research](https://claude.ai/artifact/6nhCG4uDQxnhLGCudsY5TE)

On this page: [Cost](#cost) | [01 Fly](#fly) | [02 Reconstruct](#reconstruct) | [03 Measure](#measure) | [04 Deliver](#deliver) | [Results](#results) | [First real scan](#field) | [How to run](#how-to-run) | [What each script does](#what-each-script-does) | [Limitations](#limitations) | [Repository layout](#repository-layout)

<a name="cost"></a>

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/02_cost_dark.svg"><img alt="Cost context. Entry-level UAV LiDAR costs about 7.6 times the likely camera kit. System cost in 2026 US dollars on a log scale, computer not included: this project low $1,859, likely $4,145, high $11,270; UAV LiDAR entry (DJI L2) $31,664, middle (ROCK R3) $44,164, survey grade (RIEGL) $167,164." src="docs/readme/02_cost_light.svg" width="100%"></picture>

The kit is a DJI Mini 4 Pro drone, a handheld Sony a7 III with a 50 mm lens, Pix4D, and base MATLAB. The likely build costs about $4,145 (2026), within a range of $1,859 to $11,270, without a computer. An entry-level UAV LiDAR system costs about $31,664, or 7.6 times the likely kit, and the middle and survey-grade tiers reach 10.7 and 40 times.

Forsyth County has 462 structures in the National Bridge Inventory, 61 of them owned by a city or municipal agency and 44 rated poor. Each bridge inspection costs about $5,800 to $13,000 in 2023 dollars. The sources for these figures are in Section 2 of the report.

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/figA_forsyth_structures_dark.png"><img src="docs/images/figA_forsyth_structures.jpg" alt="Two maps: National Bridge Inventory structures across Forsyth County, and the spring 2026 scan sites in downtown Winston-Salem" width="720"></picture></p>
<p align="center"><em>National Bridge Inventory structures in Forsyth County (a) and the spring 2026 scan sites in downtown Winston-Salem (b): the water tower, the downtown bridge face and the Salem Creek Trail archway. From Appendix A of the report.</em></p>

<a name="fly"></a>

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/03_fly_dark.svg"><img alt="Step 01, Fly: photograph every face. A cloud must meet three requirements before the scripts are relied on: noise on member faces at or below 10 mm, point spacing at or below 3.8 cm (about 700 points per square meter), and every face in at least three images. Field capture protocol (report Appendix B): passes 4.5 m from the steel, a photo every 0.65 m. Pixel art of the camera positions around the water tower." src="docs/readme/03_fly_light.svg" width="100%"></picture>

Noise here is the typical scatter of points off a member face. The limits on noise (10 mm) and point spacing (3.8 cm, about 700 points/m²) hold the drone to a standoff of about 4.7 m, so faces narrower than about 67 mm, such as a 50 mm railing bar, need the handheld camera.

The field capture protocol in Appendix B of the report flies passes 4.5 m from the steel with a photo every 0.65 m (90% forward overlap, 60% between heights). At that spacing a 6.0 m span like the synthetic truss takes about 280 drone and 140 handheld images. The scans below are the existing spring 2026 scans; a new capture under this protocol is the next step in the report.

<p align="center">
  <img src="docs/images/capture_drone_photo.jpg" alt="Aerial photo from the drone over downtown Winston-Salem: a highway, a drainage channel, a greenway and a roundabout" width="37.5%">
  <img src="docs/images/capture_camera_positions.jpg" alt="Gold spheres marking camera positions in rings around a rooftop water tower, drawn over the gray point cloud of the building" width="59.5%">
</p>
<p align="center"><em>Left: a photo from the drone over downtown Winston-Salem (DJI Mini 4 Pro). Right: the camera positions (gold) of the water tower capture, shown over the point cloud.</em></p>

<a name="reconstruct"></a>

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/04_reconstruct_dark.svg"><img alt="Step 02, Reconstruct: turn photos into points. Photogrammetry rebuilds 3D points by matching features across overlapping photos. Existing Pix4D scans from spring 2026: steel water tower 2,215,384 points, downtown bridge face 882,142 points, Salem Creek Trail archway 128,986 points, downtown stairway 208,168 points. Pixel art of the downtown bridge face scan and of a highway overpass point cloud." src="docs/readme/04_reconstruct_light.svg" width="100%"></picture>

Pix4D turns the photos into a point cloud, a set of 3D points sampled from the structure's surfaces. The real-world example is the steel lattice water tower on the roof of Plant 64 in Winston-Salem, captured in spring 2026 along with a downtown bridge face, the Salem Creek Trail archway, and a downtown stairway. The tower's West side is its cleanest, with noise of 5.2 mm and about 4,070 points/m², well inside the requirements.

<p align="center">
  <img src="docs/images/real_watertower.jpg" alt="Point cloud of a steel water tower from a drone survey" width="49%">
  <img src="docs/images/real_bridgeface.jpg" alt="Point cloud of a downtown bridge face from a drone survey" width="49%">
</p>
<p align="center"><em>Two of the spring 2026 Pix4D scans: the steel water tower (2,215,384 points) and the downtown bridge face (882,142 points).</em></p>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/fig04_scans_dark.jpg"><img src="docs/images/fig04_scans.jpg" alt="The four existing Pix4D scans: water tower, downtown bridge face, Salem Creek Trail archway and downtown stairway" width="42.5%"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/figA_scans_vs_requirements_dark.png"><img src="docs/images/figA_scans_vs_requirements.png" alt="Chart of noise against point spacing for the real scans and the V3 synthetic cloud, with the capture requirement region shaded" width="55.5%"></picture>
</p>
<p align="center"><em>Left: all four existing scans (report Fig. 4). Right: noise against point spacing for the real scans and V3 MODERATE, with the capture requirement shaded (report Appendix A).</em></p>

<p align="center"><img src="docs/images/real_highway_overpass.jpg" alt="Highway overpass point cloud" width="720"></p>
<p align="center"><em>Highway overpass point cloud.</em></p>

<a name="measure"></a>

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/05_measure_dark.svg"><img alt="Step 03, Measure: find every member. The V3 MODERATE test cloud after each script: S1 Clean keeps 23,157 of 26,081 points; S2 Segment keeps 17,732 structure points; S3 Patches finds 82 flat surface patches; S4 Members returns 9 members; S5 Verify matches 9 of 9 against the truth. S1 to S4 ran in 14.2 seconds and the full chain in 27.7 seconds. Distance thresholds are multiples of the point spacing s_grid, so the pipeline has no absolute tuning constants." src="docs/readme/05_measure_light.svg" width="100%"></picture>

S1 cleans the cloud, S2 removes ground and separates the structure from clutter, S3 splits the structure into planar surface patches, S4 merges patches into members and measures each member's axis, length, width and depth, and S5 scores the result against synthetic ground truth and exports a DXF wireframe of the member axes. The table under [What each script does](#what-each-script-does) lists every output file.

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/fig01_pipeline_dark.png"><img src="docs/images/fig01_pipeline.png" alt="Flow diagram: exported cloud, then S1 load and clean, S2 segment, S3 surface patches, S4 member model, S5 verify, then member table and DXF wireframe" width="100%"></picture></p>
<p align="center"><em>The five-script pipeline (report Fig. 1). Each script reads the files of the one before; the dashed box is the synthetic truth that S5 scores the members against.</em></p>

Four ideas in the scripts, as the report states them (Section 1.2):

1. **Scale-adaptive settings.** Every neighborhood radius and threshold is a multiple of the cloud's measured point spacing or noise, so the same settings run on synthetic trusses and real scans without retuning.
2. **Shape rules in place of color or training.** S2 keeps the structure using only local geometry, meaning how thin and how scattered each object is, so no labeled data is needed.
3. **A direction split in S3.** Members that lie in the same plane and meet at a joint are separated by the direction they run, which region growing on surface normals alone could not do.
4. **Member modeling built for gaps.** S4 bridges short holes in the scan, extends braces through joints, and groups the parallel lines of a laced leg into one composite member, while anything the scan never saw stays flagged as missing.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/fig07_direction_split_dark.png"><img src="docs/images/fig07_direction_split.png" alt="Front view of the clean test truss with each member's points in a different color and the joint points in black (light gray in dark mode)" width="61.5%"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/fig08_s4_v3_dark.png"><img src="docs/images/fig08_s4_v3.png" alt="Four panels for S4 on the V3 cloud: points and fitted axes, wireframe with nodes, measured width and depth, and the merge log" width="36.5%"></picture>
</p>
<p align="center"><em>Left: the S3 direction split on V1 CLEAN. Each color is a piece grown along one direction, and the black points (light gray in dark mode) at joints and crossings are held back so they cannot bridge two members (report Fig. 7). Right: S4 on V3 MODERATE, with fitted axes, the wireframe with nodes, measured width and depth against true size, and the merge log (report Fig. 8).</em></p>

<a name="deliver"></a>

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/06_deliver_dark.svg"><img alt="Step 04, Deliver: hand off the drawing. One exported cloud becomes a table of measured members, a DXF wireframe, and error tables: S5_member_axes.dxf, a DXF R12 wireframe; S4_member_table.csv, one row per member; S5_member_errors.csv, raw signed errors. Pixel drawing of the test truss wireframe with measured lengths: top chord 6.02 m, bottom chord 5.93 m, end posts 2.10 m and 2.09 m." src="docs/readme/06_deliver_light.svg" width="100%"></picture>

S5 writes a georeferenced DXF R12 wireframe of the member axes, with one layer per S2 cluster, nodes, and a ground truth layer, and reads the file back to check it. The report notes that the DXF has not yet been opened in a CAD program. `S4_member_table.csv` has one row per member with its axis, ends, lengths, width, depth, confidence and flags. A width or depth the points cannot support is written as missing with a flag, never estimated.

<p align="center"><img src="docs/images/deliver_wireframe.jpg" alt="Measured member wireframe of a synthetic truss with member lengths" width="640"></p>
<p align="center"><em>The measured member wireframe S4 and S5 produce for the synthetic truss, with member lengths.</em></p>

<a name="results"></a>

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/07_results_dark.svg"><img alt="Results on the synthetic trusses, one 6.0 m planar truss with nine box-section members at five levels. V1 CLEAN: 9 of 9 members matched, Reliable. V2 LIGHT: 9 of 9, Reliable. V3 MODERATE: 9 of 9, Usable with care. V4 HEAVY: 9 of 9, Usable with care. V5 SEVERE: 8 of 9, Unreliable. Median length error 0.31% to 0.65% on V1 to V4 and 19.1% on V5." src="docs/readme/07_results_light.svg" width="100%"></picture>

The test data is five synthetic clouds of one 6.0 m planar truss with nine box-section members. Each level adds noise, missing surface, and clutter, from V1 CLEAN to V5 SEVERE, and by V5 three of every four points are not truss. S1 to S5 ran on all five with every setting held at its default.

| Level | Added noise, missing surface | Members matched | Worst-member length error | Verdict in the report |
|---|---|---|---|---|
| V1 CLEAN | 2 mm, 0% | 9 of 9 | 1.3% | Reliable |
| V2 LIGHT | 6 mm, 5% | 9 of 9 | 1.7% | Reliable |
| V3 MODERATE | 12 mm, 12% | 9 of 9 | 2.3% | Usable with care |
| V4 HEAVY | 22 mm, 22% | 9 of 9 | 15.1% | Usable with care |
| V5 SEVERE | 35 mm, 35% | 8 of 9 | 63.4% | Unreliable |

The median length error on V1 to V4 is inside the 2% tolerance. The step down from Reliable comes from the worst member, so each verdict has to be read with its worst error.

The tolerances are 2% in length, 10 mm in width and depth, and 2° in orientation, with a member counted as found at an IoU of 0.5 or more. No published standard sets these limits; the report sets each one from the closest published evidence (Section 6.1). The scripts themselves report raw errors and apply no thresholds.

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/fig03_synthetic_levels_dark.png"><img src="docs/images/fig03_synthetic_levels.png" alt="The synthetic truss at five levels, from a clean cloud to one buried in stray points, vegetation and ghost blobs" width="100%"></picture></p>
<p align="center"><em>The synthetic truss at each level with its added noise, missing surface and point count (report Fig. 3).</em></p>

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/fig09_results_dark.png"><img src="docs/images/fig09_results.png" alt="Three charts across V1 to V5: members matched, median and worst length error against the 2% tolerance, and median and worst width and depth error against the 10 mm tolerance" width="460"></picture></p>
<p align="center"><em>Results on V1 to V5 with every setting at its default: members matched, length error, and width and depth error (report Fig. 9).</em></p>

<a name="field"></a>

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/08_field_dark.svg"><img alt="First real scan: the West side of a rooftop steel water tower. The same settings built 85 members with no manual cleaning, and both struts repeated within tolerance. Points read 343,662; structure points inside a member 96.1%; upper strut 7.365 m; strut length on a repeat run +0.27% and -0.80%. No member on the tower has been taped yet, so these results show repeatability and consistency, not accuracy." src="docs/readme/08_field_light.svg" width="100%"></picture>

This was the first full run on a real scan: the West side of the Plant 64 tower ran through S1 to S5 with no manual cleaning or modeling. The upper strut measured 7.365 m and the lower strut 9.718 m. The legs came out as composites, since each is two steel angles tied together by lacing.

<p align="center"><img src="docs/images/field_west_members.jpg" alt="Members S4 measured on the West side of the water tower" width="520"></p>
<p align="center"><em>The straight members S4 measured on the West side of the water tower, with the 12 longest labeled by length. Green members are confident; red are low confidence.</em></p>

No member on the tower has been taped yet, so the report gives the field results as repeatability and consistency, not accuracy. When a separate cutout of the West panel was run again through the unchanged scripts, both struts repeated within tolerance, the upper strut at +0.27% in length and the lower at -0.80%, with sizes within 7.3 mm. Long members crossed by other steel broke into pieces, and those pieces did not repeat in size.

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/fig11_repeatability_dark.png"><img src="docs/images/fig11_repeatability.png" alt="The West panel cutout with its top and bottom struts, and a chart of cutout minus full run for length, width and depth inside the tolerance band" width="100%"></picture></p>
<p align="center"><em>Strut repeatability on the West panel: the cutout with the top and bottom struts S4 measured, and cutout minus full run for length, width and depth, with the tolerance band shaded (report Fig. 11).</em></p>

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/fig10_west_panel_dark.png"><img src="docs/images/fig10_west_panel.png" alt="Front view of the middle panel of the tower's West face with the measured struts, diagonals and legs drawn in gold over the gray cloud" width="440"></picture></p>
<p align="center"><em>The middle panel of the tower's West face, run on an edited cloud of the panel. Gold lines are the members the report names with their measured lengths; thin gray lines are the other members and pieces S4 returned (report Fig. 10).</em></p>

The next step in the report is taping the struts and recapturing the West side under the Appendix B protocol.

---

# UAV Photogrammetry Structural Measurement

A five-stage MATLAB pipeline (S1-S5) that turns a UAV photogrammetry point cloud of a steel truss into a measured member wireframe. S1 cleans the cloud, S2 removes ground and separates the structure from clutter, S3 splits the structure into planar surface patches, S4 merges patches into members and measures each member's axis, length, width and depth, and S5 scores the result against synthetic ground truth and exports a DXF wireframe of the member axes. It runs on base MATLAB with no toolboxes (R2026b for the fall 2026 runs, R2025a for earlier versions). Distance thresholds are multiples of the point spacing `s_grid`, so the pipeline has no absolute tuning constants.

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
- Accuracy has been checked only against synthetic truth: truss footbridge datasets at five noise levels, V1 CLEAN to V5 SEVERE. The pipeline has also been run on a real scan, the West side of a steel water tower, but no member on the tower has been taped, so those results show repeatability and consistency and are not a validation of accuracy.
- On the real scan, long members crossed by other steel still break into pieces and laced legs split into parallel lines.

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
| `docs/images/` | Photographs and figures used on this page. Files named `fig...` are the figures of the report. |
| `docs/readme/` | The drawn graphics on this page (SVG, in light and dark versions) and the dark-mode copies of the report figures (`*_dark.png`, plus `fig04_scans_dark.jpg`). |
| `tools/readme_page.py` | Draws `docs/readme/` (needs Python 3 with numpy and Pillow). `python3 tools/readme_page.py --check` reports whether the graphics are up to date. |
| `tools/readme_src/` | Source image for the pixel art that is not already in `docs/images/`. |
