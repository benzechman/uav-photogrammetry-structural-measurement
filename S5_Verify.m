%% ========================================================================
%  S5 / 5  -  VERIFY: S1-S4 OUTPUTS AGAINST SYNTHETIC GROUND TRUTH  +  DXF WIREFRAME
%  Script file : S5_Verify.m
%  Version     : 1.2   (2026-09-26, TAKEAWAYS step added on 1.1 (verified); 1.1 = review fixes on 1.0 = first
%                        build against scratchpad/s5/SPEC_S5.md; consumes S1_LoadClean v5.2 / S2_Segment v5.2 /
%                        S3_SurfacePatches v1.1 / S4_MemberModel v1.1)
%  CHANGELOG 1.2 (a final, self-contained, display-only step; no score, table, DXF or figure of 1.1 changed)
%    - TAKEAWAYS (make_takeaways + tk_* functions, config MAKE_TAKEAWAYS = true).  A plain-language handout
%      for a non-specialist (faculty advisor, classmate, city engineer): no jargon, units m / mm / %, 12 pt
%      text and 16 pt+ titles at the saved size, light theme, true member k in colour k in every figure,
%      names from the truth CSV prettified ('Bottom chord', 'Diagonal 1a'), 'Member <id>' without truth.
%      It uses ONLY numbers S5 already computes (DS.row / DS.members / DS.info / DS.s4) plus the S1-S4 files
%      S5 already reads (coordinates, S2 labels, S3 patch ids, S4 member ids; never colour) and the raw
%      cloud named by S1 meta.input_file (XYZ only).  Written to <OUTPUTS_ROOT>/TAKEAWAYS/ (or
%      <OUTPUT_DIR>/TAKEAWAYS/ when OUTPUT_DIR is set); RUN_ALL writes the overall set + one folder per
%      dataset, a single-dataset run writes that dataset's folder only:
%        <dataset>/01_what_it_found.png       front view of the structure plane + oblique 3-D inset, labelled members
%        <dataset>/02_measured_vs_actual.png  measured vs true length (difference in mm) and width x depth (truth only)
%        <dataset>/03_how_it_works.png        raw scan -> cleaned -> ground / clutter removed -> flat surfaces -> members
%        <dataset>/05_report_card.png         big-number cards + one verdict sentence
%        <dataset>/member_measurements.csv    one row per member (truth columns only when truth exists)
%        04_accuracy_vs_data_quality.png, results_by_dataset.csv, SUMMARY.md, README_FIRST.txt, Takeaways.pdf
%      The verdict words come from simple DESCRIPTIVE rules (tk_rules / tk_verdict: Reliable = all members
%      found, every length within 5 % and every size within 10 mm; Usable with care = all found and the
%      typical (median) errors within those limits; else Unreliable - data too noisy).  They are stated as
%      descriptive, not engineering tolerances, in SUMMARY.md and on every report card, and they touch no
%      S5 score.  PNG at 200 dpi, figures 'Visible' 'off', theme light; Takeaways.pdf built with base-MATLAB
%      exportgraphics 'Append'.  The step adds no step-log row and MAKE_TAKEAWAYS is kept out of params, so
%      every 1.1 output (CSV, DXF, PNG, the checkpoints' params) is unchanged.
%    - TAKEAWAYS fix (ghost limitation): the SUMMARY.md ghost share is now of ALL raw ghost points,
%      1 - (1 - s1_removed_frac_ghost)(1 - s2_ghost_removed), and the clutter share is stated separately as
%      points inside the bridge members that are not bridge surface (ghost, ground, plants, floating points).
%    - TAKEAWAYS fix (stale files): make_takeaways first deletes the files it owns (04_*.png, SUMMARY.md,
%      results_by_dataset.csv, README_FIRST.txt, Takeaways.pdf with RUN_ALL; <dataset>/0[1-5]_*.png and
%      member_measurements.csv), so the handout never mixes files of two runs.
%    - TAKEAWAYS fix (PDF page 1, no-truth rows): short table label 'Scan <last 2 name parts>', every cell
%      word-wrapped to its column width (row height grows), '-' never merged into the Noise cell, and the
%      'no known true shape' line added under 'Where it breaks down'.
%    - TAKEAWAYS fix (verdict rule text): report card, SUMMARY.md and PDF footer now say 'every size measured
%      and within 10 mm', matching the code (n_size_nan == 0).
%    - TAKEAWAYS fix (pieces wording): one wording, tk_missing_text ('not found: ...; not found whole, only in pieces:
%      ...'), in the report card, figure 02, the verdict sentence and SUMMARY.md (V5 Top chord was 'not found').
%    - TAKEAWAYS fix (members_found): results_by_dataset.csv members_found is blank without truth (was every S4
%      member) and a members_built column (all S4 members) is added for every row.
%    - TAKEAWAYS fix (04 trend): panels 2-3 plot the typical AND the worst member (hollow, dotted), the 5 % / 10 mm
%      rule as a dashed 'Reliable limit' line, value labels on the worst point, so the V4 amber band is explained.
%    - TAKEAWAYS fix (report card): Lengths / Sizes cards say 'worst member' (or 'worst of the members found' /
%      'worst of the sizes measured'), name that member and the typical error, and the big number (and 'N of 9')
%      is amber / red when outside the rule instead of always navy (was 'all within 51 mm' on V5).
%    - TAKEAWAYS fix (03 member count): panel 5 says 'N of M bridge members' (truth matches, as 01/02/05/SUMMARY)
%      with '+ k other pieces (+ n nearby)' on a grey second line (was every S4 member: '19 members (6 nearby)' on V5).
%    - TAKEAWAYS fix (PDF pages): every Takeaways.pdf page is 13.33 x 7.5 in; page 1 is the summary text alone
%      (figure 04 is page 2), each PNG scaled to fit and centred (was 18.8 x 9.5 in page 1, 12.5-14.5 in others).
%    - TAKEAWAYS fix (03 subtitle): 'From the raw drone scan (1) to measured members (5): four automatic steps'
%      (was 'in four automatic steps' over five numbered panels).
%    - TAKEAWAYS fix (PDF table headers): 'Noise / missing' (cell '12 mm / 12 %') and 'Typical length error'.
%    - TAKEAWAYS fix (pieces wording, 01/02): 01 label 'Top chord (only a piece) 1.70 m' and 02 bar 'not found whole, only
%      a 1.70 m piece', matching the report card / 02 subtitle 'not found whole, only in pieces' (was '(piece)').
%    - TAKEAWAYS fix (ghost lead): SUMMARY.md lead now '**Stray "ghost" points attached to the bridge are mostly left in.**'.
%    - TAKEAWAYS fix (01 key): dashed glyph drawn as three short segments and the dotted glyph as dots (a 0.43 in '--'
%      line drew solid); split into 'Dashed, member colour: only part of that member was found' and 'Dashed dark grey:
%      extra piece, not a real member', each shown only when present; key box 3.4 in tall so six rows fit.
%    - TAKEAWAYS fix (03 panel 4): flat surfaces drawn in muted grey / teal / sand shades (were member-palette hues),
%      caption 'One shade per flat face' + '(shades are not members)'.
%    - TAKEAWAYS fix (PNG crop): tk_save exports with 'Padding','figure', so every PNG keeps its authored size
%      (e.g. 13.33 x 7.5 in = 2666 x 1500 px) and the 0.35 in title margin (the tight crop put titles on the left edge).
%  CHANGELOG 1.1 (10 confirmed review findings, 8 distinct; each reproduced on the 1.0 file first.  No score
%                 changed: every S5 CSV is byte-identical to 1.0; only the DXF TEXT insertion values, the
%                 figures and the header differ.  Scratch work: scratchpad/s5/apply/)
%    - DXF TEXT PLACEMENT (text_frame, text_ent).  1.0 built the TEXT OCS from the full-precision plane
%      normal but wrote the extrusion (groups 210/220/230) at %.6f.  At georeferenced magnitudes (OCS Z about
%      -4.0e6 m, X about 5.7e5 m) a 5e-7 change in the extrusion moves a point by metres, so every DXF reader
%      put the labels 2.02 / 1.25 / 1.28 / 1.54 / 1.16 m (V1..V5) away from their axes.  The extrusion is now
%      quantised to the written digits first (Nw) and the OCS is built from Nw / |Nw| (arb_axis), exactly as a
%      reader rebuilds it: labels rebuilt from the file now land 6.5e-7 - 7.8e-7 m from the axis midpoints
%      (V1-V5; bound sqrt(3) x 5e-7 m from the %.6f rounding; 200 random normals / 12-60 clusters: <= 8.4e-7 m).
%    - DXF SELF-CHECK (check_dxf).  1.0 converted each TEXT back to WCS with the in-memory frame, so it
%      reported a round trip < 1 mm (6.4e-7 - 7.3e-7 m) for labels that were metres off in the file; its only
%      file-based test (|ext - N| <= 1e-6) cannot see it.  The OCS is now rebuilt from the extrusion PARSED
%      FROM THE FILE, for member TEXT (vs the member_table midpoint) and GT TEXT (vs the CSV midpoint), with
%      threshold GEO_TOL_M; the LAYER table is parsed and every entity layer must be declared, colours distinct.
%    - DXF LAYER COLOURS (layer_aci).  1.0 cycled 10 ACI values, so an 11th S2 cluster repeated a colour
%      (Pix4D data can have many clusters).  Now 252 distinct ACI values (1, 7, 8 stay reserved for S4_NODES,
%      layer 0, GT_AXES; the first ten are the 1.0 colours, so V1-V5 keep theirs); a warning only past 252.
%    - RUN_ALL = false IGNORED DATASETS (single_dataset).  1.0 scored the newest S4 dataset whatever
%      PIPELINE_DATASETS named (asked V1_CLEAN, scored V5_SEVERE).  It now scores the one named dataset;
%      naming more than one, or a DATASETS that disagrees with S4_FILE, is an error.  Same in RUN_STAGE 2.
%    - FIGURE SIZE (new_fig in inches, level_axis / level_ticks / level_key, lines_plot).  1.0 drew the
%      Section-7 and summary figures 14-20 in wide with 7-9 pt text: 2.3-3.2 pt on a 6.5 in page.  They are now
%      7.0 in wide (exported 5.7-6.8 in) with 8-10 pt text at printed size: full-width panels stacked (7.1, 7.3,
%      7.4), a 3 x 2 grid with one shared legend and one shared "V3 12 mm / 12 %" level key (7.5,
%      S5_degradation.png, whose n / NaN counts moved to the panel titles), unrotated level labels, padded y
%      limits.  PNG at FIG_DPI 150 (contract) / SUMMARY_DPI 300; PDF vector.  QA figures keep 1.0 pixels (qa_fig).
%    - FIG 7.7 TITLES (tex_esc).  1.0 passed DS.version to the TeX interpreter unescaped: "V1_CLEAN" printed
%      as V1 + subscript C + LEAN.  '_' is escaped now (as the no-truth branch and the QA title already did).
%    - FIG 7.2.  S4 sigma (used) = S3 sigma_pre on V1-V5 (isequal) and was drawn on top of it, hiding S3.
%      S4 is now drawn first, hollow and dashed, S3 on top; the legend says "= S3 sigma_pre" when equal.
%    - VERIFICATION (binding resume step 2, missing in 1.0).  The 1.0 claims below came from check_S5.m, a
%      self-check written together with this file whose DXF parser checked TEXT ids only.  The FIXED harness
%      scratchpad/s5/test_S5.m (md5 f6ed859cd7c47424ef9c6bf241628ab6) was then built from the handoff
%      contract and validated before use: the oracle (s5/oracle, harness-derived numbers) passes every check;
%      the stub (s5/stub, contract-shaped, wrong numbers) fails the cross-check only; stub_dxf (shared ACI,
%      TEXT 5 mm off, LF endings, a LINE end +2e-6 m) fails the DXF check only.  On 1.0 it FAILS the DXF TEXT
%      check (1.2-2.0 m), figure width (7.6-19.8 in), the no-truth DXF and RUN_ALL = false + DATASETS.  On 1.1
%      ALL CHECKS OK: contract; cross-check 2526 values (S2 90, S3 125 + 180, S4 345 + 1350 = the harness
%      tables, max |diff| 0; S1 120 recomputed + 101 vs test52_final.txt; 95 descriptive / point P-R-F1; 30
%      survival; 45 georeferenced endpoints = local to 2.0e-10 m); DXF parsed from the file only (lines /
%      points <= 5.0e-7 m, TEXT <= 7.8e-7 m, distinct layer colours); figures 5.7-6.8 in; RUN_STAGE 2 29 CSV /
%      DXF files byte-identical; no-truth run; single-dataset runs; no protected file touched.  check_S5.m
%      (self-check) also passes on 1.1.
%  CHANGELOG 1.0 (first build; every number below was measured on the production V1-V5 S1-S4 outputs.
%                 [1.1] notes mark the claims the 1.1 review corrected)
%    - BUILT AGAINST scratchpad/s5/SPEC_S5.md (condensed from HANDOFF_S3_S5.md "S5 contract", which wins).
%      Truth and scoring are the fixed harnesses' code copied verbatim (test_S1 raw classes + exact-duplicate
%      rule; test_S2 metrics; test_S3 scoring; test_S4 build_member_truth / score_members / prf / mmm), with
%      extra OUTPUTS only (any-overlap match, matched ids, member id per overlay segment; marked [S5]).
%    - CROSS-CHECK (scratchpad/s5/check_S5.m [1.1: a self-check co-written with this file, not the fixed
%      harness; the numbers were re-verified by test_S5.m in 1.1]) on the production outputs: S2 90 values = outputs/metrics.csv,
%      S3 125 + 180 member values = s3/sweep/final_default, S4 345 + 1350 member values = s4/sweep2/out_final,
%      max |diff| 0 (bit-identical); S1 101 values = adj_s1/test52_final.txt (counts exact) and 70 values = an
%      independent recompute on the production S1_clean.mat + raw .xyz.  Georeferenced endpoint errors against
%      the CSV coordinates equal the local ones to 2.0e-10 m (45 paired members).
%    - DXF R12: re-read by S5 and by an independent parser in check_S5; endpoints / nodes / GT round trip
%      <= 5.0e-7 m (%.6f rounding) on V1-V5; TEXT in the structure plane (extrusion = plane normal, OCS by
%      the arbitrary-axis algorithm), back-transformed to WCS within 1 mm [1.1: WRONG - that check used the
%      in-memory frame; rebuilt from the file the 1.0 labels were 1.2-2.0 m off, and check_S5 compared TEXT
%      ids only; fixed in 1.1].  The raw r g b column index 4:6 was avoided outside truth_raw so the colour
%      scan has no false hit.
%    - RUN_STAGE 2 reproduces all 29 CSV / DXF products byte for byte; a changed stage-1 parameter (TOL_MULT 3)
%      is refused by name; a no-truth run (empty GT root) writes the DXF with 157 NaN score columns; the
%      single-dataset run (PIPELINE_S4_FILE) writes files identical to the RUN_ALL ones [1.1: RUN_ALL = false
%      with DATASETS was not tested and scored the wrong dataset; fixed in 1.1].
%    - DEFINITIONS ADDED BEYOND THE HARNESSES (raw numbers, V1..V5): S2 point P / R / F1 by exact label
%      (structure = grey truss + adjacent) P .999/.987/.956/.843/.637, F1 1.00/.993/.977/.914/.777; distance-
%      matched at 2 s_grid inflates P to 1.00/1.00/.996/.993/.897 (F1 V5 .777 -> .945: why Zhao's exact label is
%      reported first).  Survival of raw truss points: in an IoU >= 0.5 matched member .999/.998/1.00/.999/.730;
%      e2e_frac_matched_own (point in the member matched to its OWN true member) is lower (.896 ... .576) because
%      truth-ambiguous joint points (truth -1) never count as "own".  L_node is node-to-node: chords end at the
%      end-post axes (0.1 m inside the CSV chord ends), so chord L_node reads about -3.3 % on every level; this is
%      the truth definition (CSV chord = outer extent), not an S4 error.
%    - Build-task reconciliation (SPEC_S5 section 9): S5_members.dxf = byte copy of S5_member_axes.dxf;
%      S5_stage_metrics.csv / S5_summary.mat per dataset; S5_member_errors.csv one row per TRUE member
%      (matched = 1 selects the IoU >= 0.5 set); S5_summary/S5_degradation.png at 300 dpi + table.
%  ========================================================================
%  PIPELINE MAP (Fall 2026 restructure: old Stages 1-6 -> S1-S4, + S5)
%    S1  S1_LoadClean        load, fixed origin, spacing, point-level cleaning
%    S2  S2_Segment          ground removal, object clustering, clutter rejection
%    S3  S3_SurfacePatches   normals | region growing + direction split | patch features
%    S4  S4_MemberModel      4.1 grouping | 4.2 axis, endpoints, bridging | 4.3 section
%    S5  S5_Verify           raw errors of S1-S4 against synthetic ground truth + DXF wireframe   <-- THIS
%  ========================================================================
%  PURPOSE
%    Score the S1-S4 outputs END TO END against the synthetic ground truth
%    (V1-V5) and report RAW errors only: no pass/fail, no targets, no
%    thresholds in any output (tolerances are set later with Dr. Clayton).
%    Write the error-vs-degradation tables and figures for report Section 7,
%    and export a georeferenced DXF R12 wireframe of the S4 member axes.  The
%    DXF needs no truth, so it is also written for real, un-truthed data
%    (Pix4D exports); such a dataset gets a "no truth" row with NaN scores.
%
%  INPUT  (all read only; S5 never re-runs S1-S4 and never writes an S1_* ..
%          S4_* file or outputs/metrics.*)
%    per dataset folder <OUTPUTS_ROOT>/<dataset>/:
%            S1_clean.mat     pts_clean, raw_idx, removal_code, spacing, origin, meta
%                             (RGB_c read ONLY inside the truth functions)
%            S2_segments.mat  label, cluster_id, noise_sigma, ground_detected, meta
%            S3_patches.mat   patch_id, member_patch, is_joint, patch_table, adjacency, params, meta
%            S4_members.mat   member_id, patch_member, member_table, member_graph, params, meta, origin
%    ground truth <GT_ROOT>/<VER>/<dataset>_ground_truth_summary.csv (9 members,
%            A/B GEOREFERENCED, true_length_m, width_m, depth_m, kind; header line
%            "Level,<name>,jitter_sigma_m,<s>,dropout_frac,<d>"; Origin_XYZ; point
%            budget by class) and <dataset>.xyz (x y z r g b; only for the S1
%            per-class removal, because removal_code is indexed by raw row).
%            <VER> = the V<k>_<LEVEL> suffix of the dataset folder name; the
%            degradation levels come from the CSV, never from the folder name.
%  DATASETS  RUN_ALL = true (default): every <OUTPUTS_ROOT>/*/ folder holding
%            S4_members.mat (or DATASETS).  RUN_ALL = false: ONE dataset: S4_FILE /
%            PIPELINE_S4_FILE, else the one dataset named in DATASETS (more than one
%            is an error), else the newest <OUTPUTS_ROOT>/*/S4_members.mat (folder
%            mode, choice printed).
%  OUTPUT  per dataset (<OUTPUTS_ROOT>/<dataset>/, or <OUTPUT_DIR>/<dataset>/), S5_* only:
%            S5_member_axes.dxf     DXF R12 wireframe (LINE per member axis, layer per S2 cluster)
%            S5_members.dxf         byte-identical copy (build-task name)
%            S5_member_errors.csv   one row per TRUE member (truth only; matched = IoU >= 0.5)
%            S5_stage_metrics.csv   every score of this dataset, tidy (stage, metric, value, unit)
%            S5_summary.mat         this dataset's scores, truth summary and DXF inputs
%                                   (the RUN_STAGE 2 checkpoint when RUN_ALL = false)
%            S5_qa_figure.png       truth axes vs detected axes (front view) + errors + survival
%          cross dataset (RUN_ALL; <OUTPUTS_ROOT>/S5_verify/, or <OUTPUT_DIR>/):
%            S5_scores.mat          RUN_STAGE 2 checkpoint (every score, truth summaries, params, meta)
%            S5_errors_by_dataset.csv   wide, one row per dataset (prefixes s1_ s2_ s3_ s4_ e2e_)
%            S5_errors_long.csv     tidy: dataset, version, level, jitter_sigma_m, dropout_frac,
%                                   stage, metric, value, unit (feeds the report tables)
%            S5_member_errors_all.csv   every dataset x true member
%            S5_table7_1..5.csv     7.1 points (S1+S2), 7.2 patches (S3), 7.3 member instances
%                                   (S4), 7.4 member geometry (S4), 7.5 end-to-end survival + runtime
%            S5_fig7_1..7.png/.pdf  Section-7 figures (7.0 in wide, 8-10 pt text; 150 dpi; pdf via exportgraphics)
%            S5_step_log.csv, S5_qa_figure.png   (house style)
%          summary (RUN_ALL; <OUTPUTS_ROOT>/S5_summary/, or <OUTPUT_DIR>/S5_summary/):
%            S5_degradation.png     error vs degradation, 7.0 x 9.0 in, 300 dpi (member F1 + count,
%                                   orientation, length, width / depth, ground / structure, survival)
%            S5_degradation_table.csv   the plotted numbers, one row per level, with n
%          takeaways ([v1.2] MAKE_TAKEAWAYS; <OUTPUTS_ROOT>/TAKEAWAYS/, or <OUTPUT_DIR>/TAKEAWAYS/): plain-language
%            figures, tables, SUMMARY.md, README_FIRST.txt and Takeaways.pdf (see CHANGELOG 1.2)
%  RUN_STAGE  1 = truth + scoring + products (default) | 2 = products (tables, figures,
%             DXF) from the checkpoint, reproducing every table bit for bit.  A stage-1
%             (truth / scoring) parameter that differs from the checkpoint is an error.
%  ========================================================================
%  WHAT S5 DOES, AND WHAT IT DELIBERATELY DOES NOT DO
%    CHAIN CHECK FIRST.  S4 meta.s1/s2/s3_file, S3 meta.s1/s2_file and S2
%    meta.s1_file must name the files in the dataset folder (canonical paths);
%    the row counts must agree; S4 origin must equal S1 origin; member_table
%    A_geo / B_geo must equal A / B + origin.  A mismatch is an error naming the
%    pair: a mixed chain is never scored.
%    TRUTH (the fixed harnesses' builders, copied verbatim; not re-derived):
%      raw classes      nearest entry of the generator colour key on raw r g b;
%                       exact duplicates = xyz rounded to mm, later copies (test_S1)
%      clean classes    nearest key entry on S1 RGB_c (test_S2 / test_S3 / test_S4)
%      member truth     build_member_truth (test_S4): tol = 4 x jitter sigma;
%                       truth >= 1 member, -1 ambiguous, -2 grey outside tol, 0
%                       non-member; cls 6 = adjacent structure; truss-plane normal
%                       from the 18 endpoints; width in plane, depth out of plane;
%                       scored in the LOCAL frame (truth converted by the S1 origin,
%                       which is not the generator origin); the georeferenced
%                       endpoint check against the CSV is reported separately.
%    COLOUR RULE.  S5 is the only production script that reads colour, and only
%      inside the truth functions (truth_raw, truth_members, build_member_truth).
%      A colour value reaches a score only as a class label.  The DXF path never
%      touches point colour (ACI layer colours are display attributes).
%    SCORES (raw, NaN-safe, units in the names, n beside every member statistic):
%      S1  per-class removal (structure lost, ground, vegetation, flyers, ghost,
%          adjacent, exact duplicates), n_clean, s_nn, rho, s_grid, runtime (test_S1)
%      S2  tolerance-zone ground recall / precision (2 s_grid zone around truss
%          points: the synthetic ground plane cuts the bottom chord), structure
%          kept, clutter removed, adjacent kept / separate, truss cluster purity /
%          recall (test_S2); point-level structure P / R / F1 by exact label (Zhao)
%          and distance-matched at 1 and 2 s_grid (sensitivity: notes 9.7 Q6);
%          noise_sigma and its signed error vs the true jitter
%      S3  patch purity, straddle, coverage, assigned, fragmentation, seg F1 (any,
%          IoU >= 0.5), clutter in patches (test_S3); sigma_pre and its error
%      S4  member counts, 1:1 matched P / R / F1 (any overlap and IoU >= 0.5), mIoU /
%          wmIoU, purity, coverage; on the IoU >= 0.5 matches: orientation error,
%          signed and |rel| L_obs and L_node errors, width / depth signed and |abs|
%          errors with NaN counts, endpoint error, axis offset (test_S4 score_members)
%      E2E truss-point survival waterfall (kept by S1 -> structure after S2 -> in a
%          patch after S3 -> in a member after S4 -> in an IoU >= 0.5 matched
%          member) and per-stage runtime from each meta.runtime_s
%    DXF (ASCII R12, $ACADVER AC1009, fprintf, CRLF, reals %.6f): one LINE per S4
%      member from A_geo to B_geo (trimmed endpoints + S1 origin, checked against
%      A / B + origin to GEO_TOL_M before writing) on layer S4_AXES_C<cluster_id>,
%      a TEXT label "M<id> L=<L_obs> m" at its midpoint (in the structure plane);
%      a POINT per member_graph node on S4_NODES; the CSV truth axes on GT_AXES
%      (truth only, DXF_TRUTH_LAYER); a distinct ACI colour per layer (252 available).
%      S5 re-reads its own DXF and checks it (sections balanced, layers declared,
%      LINE count per layer = members per cluster, endpoints = member_table A_geo /
%      B_geo to <= GEO_TOL_M, nodes, GT = CSV, TEXT insertion rebuilt from the
%      extrusion written in the file = the axis midpoint to <= GEO_TOL_M).
%
%    S5 does NOT pass or fail anything, type members or compute section
%    properties; it exports member AXES only (no solids, no IFC: future work).
%    S5 does NOT change S1-S4 or their outputs: every file it writes is S5_*.
%
%  SCALE-FREE PARAMETERS
%    Every tolerance is a multiple of spacing.s_grid (GROUND_TOL_SGRID,
%    DIST_MATCH_SGRID, DXF_TEXT_SGRID) or of the true jitter sigma (TOL_MULT).
%    Declared exceptions (numerical identities, not tolerances on data):
%    GEO_TOL_M = 1e-6 m (georeferencing, DXF round trip) and IOU_TP = 0.5.
%
%  BASE MATLAB ONLY.  readmatrix, matchpairs, svd, accumarray, unique, fprintf,
%    exportgraphics.  matlab.codetools.requiredFilesAndProducts -> 'MATLAB'.
%  ========================================================================

clc; close all;
if exist('PIPELINE_OUTPUTS_ROOT', 'var'), root_override  = PIPELINE_OUTPUTS_ROOT; else, root_override  = ''; end
if exist('PIPELINE_GT_ROOT', 'var'),      gt_override    = PIPELINE_GT_ROOT;      else, gt_override    = ''; end
if exist('PIPELINE_DATASETS', 'var'),     ds_override    = PIPELINE_DATASETS;     else, ds_override    = {}; end
if exist('PIPELINE_S4_FILE', 'var'),      s4_override    = PIPELINE_S4_FILE;      else, s4_override    = ''; end
if exist('PIPELINE_OUTPUT_DIR', 'var'),   out_override   = PIPELINE_OUTPUT_DIR;   else, out_override   = ''; end
if exist('PIPELINE_PARAMS', 'var'),       param_override = PIPELINE_PARAMS;       else, param_override = struct(); end
clearvars -except root_override gt_override ds_override s4_override out_override param_override
t_start = tic;

%% ---- CONFIGURATION -----------------------------------------------------
SCRIPT_VERSION = '1.2';
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir), script_dir = pwd; end
cfg_pre__ = who;            % everything defined below (to the next %% block) is a configuration value

% --- Input / output -------------------------------------------------------
%  RUN_ALL = true  : every dataset folder under OUTPUTS_ROOT holding S4_members.mat (or DATASETS)
%  RUN_ALL = false : ONE dataset; INPUT_MODE 'folder' = newest <OUTPUTS_ROOT>/*/S4_members.mat,
%                    INPUT_MODE 'file' = S4_FILE (PIPELINE_S4_FILE sets it and RUN_ALL = false)
%  PIPELINE_OUTPUTS_ROOT / PIPELINE_GT_ROOT / PIPELINE_DATASETS / PIPELINE_S4_FILE /
%  PIPELINE_OUTPUT_DIR override these.
RUN_ALL      = true;
INPUT_MODE   = 'folder';
S4_FILE      = '';          % RUN_ALL = false, INPUT_MODE 'file': the S4_members.mat to verify
OUTPUTS_ROOT = '';          % '' = <script_dir>/outputs
GT_ROOT      = '';          % '' = <script_dir>/../../3. Data Sets/Synthetic:Artifical
DATASETS     = {};          % {} = every dataset folder under OUTPUTS_ROOT holding S4_members.mat
OUTPUT_DIR   = '';          % '' = per-dataset files beside the S1-S4 files, cross-dataset files in
                            %      <OUTPUTS_ROOT>/S5_verify/, summary files in <OUTPUTS_ROOT>/S5_summary/;
                            % set = root for ALL S5 outputs (<it>/, <it>/<dataset>/, <it>/S5_summary/)
RUN_STAGE    = 1;           % 1 | 2  (see header)

% --- Truth and scoring (stage 1; the fixed harnesses' values) ---------------
TOL_MULT         = 4;       % member truth tolerance = 4 x jitter sigma (test_S3 / test_S4: largest outward
                            %   excursion of structure points on V1-V5 is 3.56-4.05 sigma)
IOU_TP           = 0.5;     % IoU convention for the stricter F1 and the geometry set (Noichl; notes I)
STRADDLE_FRAC    = 0.20;    % straddle: >= 20 % of the scored points on each of two members (test_S3 / test_S4)
STRADDLE_MIN_PTS = 10;      % ... with >= 10 scored points
TRUSS_MAJORITY   = 0.5;     % truss member / patch: non-member points < 50 % (test_S3 truss-patch rule)
ADJ_MAJORITY     = 0.5;     % adjacent member: adjacent-structure colour >= 50 % (test_S4)
GROUND_TOL_SGRID = 2;       % ground ambiguity zone = 2 s_grid around truss points (test_S2; Stroner 2021 C2C)
DIST_MATCH_SGRID = [1 2];   % distance-matched structure P / R at d = 1 and 2 s_grid (notes 9.7 Q6 sensitivity)
GEO_TOL_M        = 1e-6;    % numerical identity: A_geo = A + origin, CSV endpoint check, DXF round trip (m)

% --- Products (stage 2; display only) ------------------------------------------
DXF_TRUTH_LAYER  = true;    % GT_AXES layer (CSV axes) when truth exists
DXF_TEXT_SGRID   = 2;       % DXF TEXT height = 2 s_grid (display)
SAVE_FIGURE      = true;
SAVE_PDF         = true;    % Section-7 figures also as .pdf (exportgraphics, vector)
FIG_DPI          = 150;     % Section-7 figures and QA figures
SUMMARY_DPI      = 300;     % S5_summary/S5_degradation.png
MAKE_TAKEAWAYS   = true;    % [v1.2] plain-language handout in <OUTPUTS_ROOT or OUTPUT_DIR>/TAKEAWAYS/ (display only)

CFG_NAMES = setdiff(who, [cfg_pre__; {'cfg_pre__'}]);   % the configuration names above

%% ---- RESOLVE INPUT / OUTPUT --------------------------------------------
% PIPELINE_PARAMS (struct) overrides any configuration value by name (S1 v5.2 pattern).
ovr_names__ = fieldnames(param_override);
for ovr_i__ = 1:numel(ovr_names__)
    ovr_fn__ = ovr_names__{ovr_i__};
    if ~any(strcmp(ovr_fn__, CFG_NAMES))
        error('S5_Verify: unknown parameter override "%s" (not a configuration value).', ovr_fn__);
    end
    eval([ovr_fn__ ' = param_override.(ovr_fn__);']);
    fprintf('Override: %s = %s\n', ovr_fn__, mat2str_any(param_override.(ovr_fn__)));
end
if isfield(param_override, 'S4_FILE') && ~isempty(S4_FILE), INPUT_MODE = 'file';  RUN_ALL = false; end
if ~isempty(s4_override),   S4_FILE = char(s4_override);  INPUT_MODE = 'file';  RUN_ALL = false; end
if ~isempty(root_override), OUTPUTS_ROOT = char(root_override); end
if ~isempty(gt_override),   GT_ROOT = char(gt_override); end
if ~isempty(ds_override),   DATASETS = cellstr(ds_override); end
if ~isempty(out_override),  OUTPUT_DIR = char(out_override); end
if isempty(OUTPUTS_ROOT), OUTPUTS_ROOT = fullfile(script_dir, 'outputs'); end
if isempty(GT_ROOT), GT_ROOT = fullfile(script_dir, '..', '..', '3. Data Sets', 'Synthetic:Artifical'); end
OUTPUTS_ROOT = canon_dir(OUTPUTS_ROOT);  GT_ROOT = canon_dir(GT_ROOT);
if ~(isscalar(RUN_STAGE) && any(RUN_STAGE == [1 2])), error('S5_Verify: RUN_STAGE must be 1 or 2.'); end
if ~any(strcmpi(INPUT_MODE, {'folder', 'file'})), error('S5_Verify: INPUT_MODE must be ''folder'' or ''file''.'); end
if ~(islogical(RUN_ALL) || isnumeric(RUN_ALL)) || ~isscalar(RUN_ALL), error('S5_Verify: RUN_ALL must be true or false.'); end
RUN_ALL = logical(RUN_ALL);
if isempty(OUTPUT_DIR)
    CROSS_DIR = fullfile(OUTPUTS_ROOT, 'S5_verify');  SUMMARY_DIR = fullfile(OUTPUTS_ROOT, 'S5_summary');
else
    OUTPUT_DIR = canon_dir(OUTPUT_DIR);
    CROSS_DIR = OUTPUT_DIR;  SUMMARY_DIR = fullfile(OUTPUT_DIR, 'S5_summary');
end

params = struct();
for cfg_i__ = 1:numel(CFG_NAMES), params.(CFG_NAMES{cfg_i__}) = eval(CFG_NAMES{cfg_i__}); end
params = rmfield(params, 'MAKE_TAKEAWAYS');   % [v1.2] display-only switch of the separate TAKEAWAYS step: kept out
                                              % of params so the 1.1 checkpoints (S5_summary / S5_scores .mat) are unchanged
if ~(islogical(MAKE_TAKEAWAYS) || isnumeric(MAKE_TAKEAWAYS)) || ~isscalar(MAKE_TAKEAWAYS)
    error('S5_Verify: MAKE_TAKEAWAYS must be true or false.');
end
STAGE1_NAMES = {'TOL_MULT', 'IOU_TP', 'STRADDLE_FRAC', 'STRADDLE_MIN_PTS', 'TRUSS_MAJORITY', 'ADJ_MAJORITY', ...
                'GROUND_TOL_SGRID', 'DIST_MATCH_SGRID', 'GEO_TOL_M'};
params_stage1 = sub_struct(params, STAGE1_NAMES);
opt = struct('tol_mult', TOL_MULT, 'iou_tp', IOU_TP, 'straddle_frac', STRADDLE_FRAC, 'straddle_min', STRADDLE_MIN_PTS, ...
             'truss_majority', TRUSS_MAJORITY, 'adj_majority', ADJ_MAJORITY, 'n_true', 9, ...
             'ground_tol_sgrid', GROUND_TOL_SGRID, 'dist_sgrid', DIST_MATCH_SGRID(:)', 'geo_tol', GEO_TOL_M, ...
             'dxf_truth', logical(DXF_TRUTH_LAYER), 'dxf_text_sgrid', DXF_TEXT_SGRID, 'save_fig', logical(SAVE_FIGURE), ...
             'save_pdf', logical(SAVE_PDF), 'dpi', FIG_DPI, 'summary_dpi', SUMMARY_DPI);

fprintf('=== S5 VERIFY  (v%s) ===\n', SCRIPT_VERSION);
fprintf('Outputs root: %s\nTruth root  : %s\nRUN_ALL = %d | RUN_STAGE = %d\n', OUTPUTS_ROOT, GT_ROOT, RUN_ALL, RUN_STAGE);
if RUN_ALL, fprintf('Cross-dataset: %s\nSummary      : %s\n', CROSS_DIR, SUMMARY_DIR); end

%% ---- STAGE 1: CHAIN CHECK, TRUTH, SCORES --------------------------------------
step_rows = {};
if RUN_STAGE == 1
    if RUN_ALL
        dsets = find_datasets(OUTPUTS_ROOT, DATASETS);
    else
        dsets = single_dataset(INPUT_MODE, S4_FILE, OUTPUTS_ROOT, DATASETS, true);
    end
    fprintf('Datasets (%d): %s\n', numel(dsets), strjoin({dsets.name}, ', '));
    DS = [];
    for k = 1:numel(dsets)
        fprintf('\n################ %s ################\n', dsets(k).name);
        Dk = verify_dataset(dsets(k), GT_ROOT, opt);
        DS = [DS; Dk]; %#ok<AGROW>
    end
    s5meta = struct('script', 'S5_Verify', 'version', SCRIPT_VERSION, 'run_date', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')), ...
                    'outputs_root', OUTPUTS_ROOT, 'gt_root', GT_ROOT, 'datasets', {{DS.name}}, 'run_all', RUN_ALL, ...
                    'overrides', param_override);
    % checkpoints: one per dataset (S5_summary.mat) and, for RUN_ALL, the cross-dataset S5_scores.mat
    for k = 1:numel(DS)
        od = ds_out_dir(DS(k), OUTPUT_DIR);
        if ~isfolder(od), mkdir(od); end
        D = DS(k);  %#ok<NASGU>
        save(fullfile(od, 'S5_summary.mat'), 'D', 'params', 'params_stage1', 's5meta', '-v7');
    end
    if RUN_ALL
        if ~isfolder(CROSS_DIR), mkdir(CROSS_DIR); end
        save(fullfile(CROSS_DIR, 'S5_scores.mat'), 'DS', 'params', 'params_stage1', 's5meta', '-v7');
        fprintf('\nSaved checkpoint -> %s\n', fullfile(CROSS_DIR, 'S5_scores.mat'));
    end
else
    % RUN_STAGE 2: products from the checkpoint
    if RUN_ALL
        ck = fullfile(CROSS_DIR, 'S5_scores.mat');
    else
        dd = single_dataset(INPUT_MODE, S4_FILE, OUTPUTS_ROOT, DATASETS, false);
        ck = fullfile(ds_out_dir(dd, OUTPUT_DIR), 'S5_summary.mat');
    end
    if ~isfile(ck), error('S5_Verify: RUN_STAGE = 2 needs the checkpoint %s (run stage 1 first).', ck); end
    C = load(ck);
    check_params(C.params_stage1, params_stage1, STAGE1_NAMES);
    if isfield(C, 'DS'), DS = C.DS; else, DS = C.D; end
    s5meta = C.s5meta;
    fprintf('Loaded checkpoint %s (%d dataset(s), stage 1 run %s)\n', ck, numel(DS), s5meta.run_date);
    for k = 1:numel(DS), note_input_change(DS(k)); end
end
for k = 1:numel(DS), step_rows = [step_rows; DS(k).steps]; end %#ok<AGROW>

%% ---- PRODUCTS: PER DATASET (DXF, member errors, stage metrics, QA figure) ---------
dxf_info = cell(numel(DS), 1);
for k = 1:numel(DS)
    t1 = tic;
    od = ds_out_dir(DS(k), OUTPUT_DIR);
    if ~isfolder(od), mkdir(od); end
    dxf_info{k} = write_dxf(fullfile(od, 'S5_member_axes.dxf'), DS(k), opt);
    copyfile(fullfile(od, 'S5_member_axes.dxf'), fullfile(od, 'S5_members.dxf'));
    step_rows(end + 1, :) = {DS(k).name, 'DXF write + re-read check', dxf_info{k}.n_lines, ...
        sprintf('%d LINE (%s) | %d POINT | %d GT LINE | %d TEXT | max dev line %.1e m, point %.1e m, text %.1e m', ...
        dxf_info{k}.n_lines, dxf_info{k}.per_layer, dxf_info{k}.n_points, dxf_info{k}.n_gt, dxf_info{k}.n_text, ...
        dxf_info{k}.dev_line_m, dxf_info{k}.dev_point_m, dxf_info{k}.dev_text_m), toc(t1)}; %#ok<SAGROW>
    fprintf('%s: DXF %d LINE on %s, %d POINT, %d GT LINE; round trip max %.1e m  -> %s\n', DS(k).name, dxf_info{k}.n_lines, ...
            dxf_info{k}.per_layer, dxf_info{k}.n_points, dxf_info{k}.n_gt, dxf_info{k}.dev_line_m, fullfile(od, 'S5_member_axes.dxf'));
    t1 = tic;
    LT = long_table(DS(k));
    writetable(LT, fullfile(od, 'S5_stage_metrics.csv'));
    if DS(k).has_truth
        writetable(DS(k).members, fullfile(od, 'S5_member_errors.csv'));
    end
    if opt.save_fig
        save_dataset_qa(DS(k), dxf_info{k}, fullfile(od, 'S5_qa_figure.png'), opt);
    end
    step_rows(end + 1, :) = {DS(k).name, 'tables + QA figure', height(LT), sprintf('%d long rows | member rows %d', ...
        height(LT), height(DS(k).members)), toc(t1)}; %#ok<SAGROW>
end

%% ---- PRODUCTS: CROSS DATASET (tables, Section-7 figures, summary) ------------------
if RUN_ALL
    t1 = tic;
    if ~isfolder(CROSS_DIR), mkdir(CROSS_DIR); end
    if ~isfolder(SUMMARY_DIR), mkdir(SUMMARY_DIR); end
    W = wide_table(DS);
    writetable(W, fullfile(CROSS_DIR, 'S5_errors_by_dataset.csv'));
    LTall = table();
    for k = 1:numel(DS), LTall = [LTall; long_table(DS(k))]; end %#ok<AGROW>
    writetable(LTall, fullfile(CROSS_DIR, 'S5_errors_long.csv'));
    MA = table();
    for k = 1:numel(DS), if DS(k).has_truth, MA = [MA; DS(k).members]; end, end %#ok<AGROW>
    writetable(MA, fullfile(CROSS_DIR, 'S5_member_errors_all.csv'));
    T7 = section7_tables(W);
    for q = 1:numel(T7), writetable(T7{q}, fullfile(CROSS_DIR, sprintf('S5_table7_%d.csv', q))); end
    DT = degradation_table(W);
    writetable(DT, fullfile(SUMMARY_DIR, 'S5_degradation_table.csv'));
    step_rows(end + 1, :) = {'(all)', 'cross-dataset tables', height(W), sprintf('%d datasets | %d long rows | %d member rows | 5 Section-7 tables | degradation table %d rows', ...
        height(W), height(LTall), height(MA), height(DT)), toc(t1)};
    if opt.save_fig
        t1 = tic;
        save_section7_figures(DS, W, CROSS_DIR, opt);
        save_degradation_figure(W, DS, fullfile(SUMMARY_DIR, 'S5_degradation.png'), opt);
        save_cross_qa(DS, W, dxf_info, fullfile(CROSS_DIR, 'S5_qa_figure.png'), opt);
        step_rows(end + 1, :) = {'(all)', 'Section-7 + summary figures', 9, 'S5_fig7_1..7 (png + pdf), S5_degradation.png, S5_qa_figure.png', toc(t1)};
    end
    fprintf('\nSaved -> %s\nSaved -> %s\n', CROSS_DIR, SUMMARY_DIR);
end

%% ---- STEP LOG, CONSOLE SUMMARY -----------------------------------------------
step_log = cell2table(step_rows, 'VariableNames', {'dataset', 'step', 'n', 'detail', 'runtime_s'});
if RUN_ALL, log_dir = CROSS_DIR; else, log_dir = ds_out_dir(DS(1), OUTPUT_DIR); end
writetable(step_log, fullfile(log_dir, 'S5_step_log.csv'));
fprintf('\n--- S5 STEP LOG ---\n');
disp(step_log(:, [1 2 3 5]));
print_summary(DS);

%% ---- TAKEAWAYS [v1.2]: plain-language handout (display only; S5 numbers + the S1-S4 files) -------
%  Runs after every S5 product above is written and changes none of them (no step-log row).
if MAKE_TAKEAWAYS
    t1 = tic;
    if isempty(OUTPUT_DIR), TK_DIR = fullfile(OUTPUTS_ROOT, 'TAKEAWAYS'); else, TK_DIR = fullfile(OUTPUT_DIR, 'TAKEAWAYS'); end
    make_takeaways(DS, TK_DIR, RUN_ALL, SCRIPT_VERSION);
    fprintf('Takeaways (%s) written in %.1f s -> %s\n', ternary_str(RUN_ALL, 'overall set + one folder per dataset', ...
            'this dataset''s folder'), toc(t1), TK_DIR);
end
fprintf('S5 complete in %.1f s (RUN_STAGE %d). Raw errors only: no pass/fail.\n\n', toc(t_start), RUN_STAGE);


%% ========================================================================
%  LOCAL FUNCTIONS - INPUT, CHAIN CHECK, CHECKPOINTS
%  ========================================================================

function d = canon_dir(d)
% Absolute folder path with '.' / '..' resolved (cd trick when it exists).
    d = char(d);
    if isfolder(d)
        old = cd(d);  d = pwd;  cd(old);
    end
end

function p = canon_file(p)
% Comparison key of a file path: folder resolved, '/private/' stripped (macOS /tmp).
    p = char(p);
    [d, nm, e] = fileparts(p);
    if ~isempty(d) && isfolder(d)
        try, old = cd(d);  d = pwd;  cd(old); catch, end
    end
    p = strrep(fullfile(d, [nm e]), '/private/', '/');
end

function dsets = find_datasets(root, names)
% Every <root>/*/ folder holding S4_members.mat (sorted by name), or the named ones.
    if isempty(names)
        d = dir(fullfile(root, '*', 'S4_members.mat'));
        if isempty(d), error('S5_Verify: no <dataset>/S4_members.mat under\n  %s\nRun S1-S4 first.', root); end
        names = sort(arrayfun(@(x) get_last(x.folder), d, 'UniformOutput', false));
    end
    dsets = struct('name', {}, 'dir', {});
    for k = 1:numel(names)
        dd = fullfile(root, names{k});
        if ~isfile(fullfile(dd, 'S4_members.mat')), error('S5_Verify: dataset %s has no S4_members.mat under %s.', names{k}, root); end
        dsets(end + 1) = struct('name', names{k}, 'dir', canon_dir(dd)); %#ok<AGROW>
    end
end

function s = get_last(folder)
    [~, s] = fileparts(folder);
end

function ds = single_dataset(mode, s4_file, root, names, need_file)
% RUN_ALL = false: the ONE dataset to verify.  INPUT_MODE 'file' = the folder of S4_FILE;
% 'folder' = the dataset named in DATASETS (exactly one), else the newest
% <root>/*/S4_members.mat.  [v1.1] DATASETS is never ignored: v1.0 silently scored the
% newest dataset (V5 on the production outputs) when DATASETS named another one.
    names = cellstr(names);
    if strcmpi(mode, 'file')
        if need_file && ~isfile(s4_file), error('S5_Verify: S4 file not found:\n  %s', s4_file); end
        d0 = canon_dir(fileparts(s4_file));
        ds = struct('name', get_last(d0), 'dir', d0);
        if ~isempty(names) && ~(isscalar(names) && strcmp(names{1}, ds.name))
            error('S5_Verify: S4_FILE is in dataset %s but DATASETS names %s: set only one of them.', ds.name, strjoin(names, ', '));
        end
    elseif ~isempty(names)
        if numel(names) ~= 1
            error('S5_Verify: RUN_ALL = false verifies ONE dataset but DATASETS names %d (%s): set RUN_ALL = true, or name one dataset.', ...
                  numel(names), strjoin(names, ', '));
        end
        ds = find_datasets(root, names);
        fprintf('  RUN_ALL = false: the dataset named in DATASETS: %s\n', ds.name);
    else
        ds = newest_s4(root);
    end
end

function ds = newest_s4(root)
% Most recently modified <root>/*/S4_members.mat (folder mode; the choice is printed).
    d = dir(fullfile(root, '*', 'S4_members.mat'));
    if isempty(d), error('S5_Verify: no <dataset>/S4_members.mat under\n  %s\nRun S1-S4 first or set PIPELINE_S4_FILE.', root); end
    [~, order] = sort([d.datenum], 'descend');
    if numel(d) > 1
        fprintf('  %d S4 outputs found - using the newest:\n', numel(d));
        for i = 1:numel(d)
            j = order(i);
            sel = '';  if i == 1, sel = '   <-- selected'; end
            fprintf('    %s  %s%s\n', datestr(d(j).datenum, 'yyyy-mm-dd HH:MM'), d(j).folder, sel); %#ok<DATST>
        end
    end
    dd = canon_dir(d(order(1)).folder);
    ds = struct('name', get_last(dd), 'dir', dd);
end

function od = ds_out_dir(D, output_dir)
    if isempty(output_dir), od = D.dir; else, od = fullfile(output_dir, D.name); end
end

function S = sub_struct(params, names)
    S = struct();
    for i = 1:numel(names), S.(names{i}) = params.(names{i}); end
end

function check_params(saved, now, names)
    for i = 1:numel(names)
        nm = names{i};
        if ~isfield(saved, nm) || ~isequal(saved.(nm), now.(nm))
            if isfield(saved, nm), was = mat2str_any(saved.(nm)); else, was = '(missing)'; end
            error('S5_Verify: RUN_STAGE = 2 but stage-1 parameter %s = %s differs from the checkpoint (%s). Re-run from stage 1.', ...
                  nm, mat2str_any(now.(nm)), was);
        end
    end
end

function s = mat2str_any(v)
    if ischar(v) || isstring(v), s = char(v); elseif isstruct(v), s = '(struct)'; elseif iscell(v), s = strjoin(cellstr(v), ','); else, s = mat2str(v); end
end

function fp = fingerprint(files)
    fp = cell(numel(files), 1);
    for k = 1:numel(files)
        d = dir(files{k});
        if isempty(d), fp{k} = sprintf('%s|missing', files{k}); else, fp{k} = sprintf('%s|%d|%.8f', files{k}, d.bytes, d.datenum); end
    end
end

function note_input_change(D)
    now_fp = fingerprint(D.input_files);
    if ~isequal(now_fp, D.input_fp)
        fprintf('  NOTE: the S1-S4 / truth files of %s changed since stage 1; RUN_STAGE 2 rebuilds the products from the checkpoint as scored.\n', D.name);
    end
end

function chain_check(f, S1, S2, S3, S4, gtol)
% The S1 -> S4 chain of one folder must be one run: file names in each meta,
% row counts, origin, georeferencing.  Errors name the offending pair.
    pairs = {'S4', S4, 's1_file', f.s1; 'S4', S4, 's2_file', f.s2; 'S4', S4, 's3_file', f.s3; ...
             'S3', S3, 's1_file', f.s1; 'S3', S3, 's2_file', f.s2; 'S2', S2, 's1_file', f.s1};
    for i = 1:size(pairs, 1)
        S = pairs{i, 2};  fld = pairs{i, 3};
        if ~isfield(S, 'meta') || ~isfield(S.meta, fld)
            error('S5_Verify: chain check: %s meta has no %s (cannot prove the %s -> %s pair).', pairs{i, 1}, fld, upper(fld(1:2)), pairs{i, 1});
        end
        if ~strcmp(canon_file(S.meta.(fld)), canon_file(pairs{i, 4}))
            error('S5_Verify: chain check: %s meta.%s names\n  %s\nbut this folder holds\n  %s\n(mixed %s / %s chain; never scored).', ...
                  pairs{i, 1}, fld, S.meta.(fld), pairs{i, 4}, upper(fld(1:2)), pairs{i, 1});
        end
    end
    n = size(S1.pts_clean, 1);
    cnt = {'S2 label', numel(S2.label); 'S2 cluster_id', numel(S2.cluster_id); 'S3 patch_id', numel(S3.patch_id); ...
           'S4 member_id', numel(S4.member_id); 'S1 raw_idx', numel(S1.raw_idx)};
    for i = 1:size(cnt, 1)
        if cnt{i, 2} ~= n
            error('S5_Verify: chain check: %s has %d rows but S1 pts_clean has %d (S1 / %s pair).', cnt{i, 1}, cnt{i, 2}, n, cnt{i, 1}(1:2));
        end
    end
    if sum(S1.removal_code(:) == 0) ~= n
        error('S5_Verify: chain check: S1 removal_code keeps %d rows but pts_clean has %d.', sum(S1.removal_code(:) == 0), n);
    end
    if isfield(S1.meta, 'n_raw') && numel(S1.removal_code) ~= S1.meta.n_raw
        error('S5_Verify: chain check: S1 removal_code has %d rows but meta.n_raw = %d.', numel(S1.removal_code), S1.meta.n_raw);
    end
    if numel(S4.patch_member) ~= height(S3.patch_table)
        error('S5_Verify: chain check: S4 patch_member has %d entries but S3 has %d patches (S3 / S4 pair).', numel(S4.patch_member), height(S3.patch_table));
    end
    if numel(S4.origin) ~= 3 || ~isequal(double(S4.origin(:)'), double(S1.origin(:)'))
        error('S5_Verify: chain check: S4 origin %s differs from S1 origin %s (S1 / S4 pair).', mat2str(S4.origin), mat2str(S1.origin));
    end
    MT = S4.member_table;
    if height(MT) > 0
        org = double(S1.origin(:)');
        g = @(c) [double(MT.([c '_x'])), double(MT.([c '_y'])), double(MT.([c '_z']))];
        dev = max(max(abs([g('A_geo') - (g('A') + org), g('B_geo') - (g('B') + org)])));
        if dev > gtol
            error('S5_Verify: chain check: member_table A_geo / B_geo differ from A / B + S1 origin by %.3g m (> %.0e m).', dev, gtol);
        end
    end
end

%% ========================================================================
%  LOCAL FUNCTIONS - ONE DATASET: TRUTH + SCORES
%  ========================================================================

function D = verify_dataset(ds, gt_root, opt)
    t0 = tic;  steps = {};
    f = struct('s1', fullfile(ds.dir, 'S1_clean.mat'), 's2', fullfile(ds.dir, 'S2_segments.mat'), ...
               's3', fullfile(ds.dir, 'S3_patches.mat'), 's4', fullfile(ds.dir, 'S4_members.mat'));
    for c = fieldnames(f)'
        if ~isfile(f.(c{1})), error('S5_Verify: %s: input file not found:\n  %s', ds.name, f.(c{1})); end
    end
    % RGB_c is NOT loaded here (colour only inside the truth functions).
    S1 = load(f.s1, 'pts_clean', 'raw_idx', 'removal_code', 'spacing', 'origin', 'meta');
    S2 = load(f.s2, 'label', 'cluster_id', 'noise_sigma', 'ground_detected', 'meta');
    S3 = load(f.s3, 'patch_id', 'member_patch', 'is_joint', 'patch_table', 'adjacency', 'params', 'meta');
    S4 = load(f.s4, 'member_id', 'patch_member', 'member_table', 'member_graph', 'params', 'meta', 'origin');
    need = {S1, {'pts_clean', 'raw_idx', 'removal_code', 'spacing', 'origin', 'meta'}, 'S1_clean.mat'; ...
            S2, {'label', 'cluster_id', 'noise_sigma', 'meta'}, 'S2_segments.mat'; ...
            S3, {'patch_id', 'patch_table', 'params', 'meta'}, 'S3_patches.mat'; ...
            S4, {'member_id', 'patch_member', 'member_table', 'member_graph', 'meta', 'origin'}, 'S4_members.mat'};
    for i = 1:size(need, 1)
        miss = need{i, 2}(~isfield(need{i, 1}, need{i, 2}));
        if ~isempty(miss), error('S5_Verify: %s: %s has no variable(s) %s.', ds.name, need{i, 3}, strjoin(miss, ', ')); end
    end
    chain_check(f, S1, S2, S3, S4, opt.geo_tol);
    n = size(S1.pts_clean, 1);
    steps(end + 1, :) = {ds.name, 'chain check', n, 'S4 meta s1/s2/s3, S3 meta s1/s2, S2 meta s1 = this folder; counts, origin, A_geo = A + origin', toc(t0)};
    fprintf('Chain check OK: %d points, %d patches, %d members (S4 v%s, %s)\n', n, height(S3.patch_table), height(S4.member_table), ...
            S4.meta.version, S4.meta.run_date);

    % ---- truth files --------------------------------------------------------------
    ver = regexp(ds.name, 'V\d+_[A-Za-z]+$', 'match', 'once');
    gt_file = '';  raw_file = '';
    if ~isempty(ver)
        c = fullfile(gt_root, ver, [ds.name '_ground_truth_summary.csv']);  if isfile(c), gt_file = c; end
        c = fullfile(gt_root, ver, [ds.name '.xyz']);                      if isfile(c), raw_file = c; end
    end
    has_truth = ~isempty(gt_file);
    info = blank_info(ds.name, ver);
    row = blank_scores(opt);
    % descriptive columns (no truth needed)
    row.s1_n_raw = numel(S1.removal_code);  row.s1_n_clean = n;
    row.s1_s_nn_m = S1.spacing.s_nn;  row.s1_rho_pts_m2 = S1.spacing.rho;  row.s1_s_grid_m = S1.spacing.s_grid;
    row.s1_runtime_s = get_rt(S1.meta);  row.s2_noise_sigma_m = double(S2.noise_sigma);
    if isfield(S3.params, 'derived') && isfield(S3.params.derived, 'sigma_pre'), row.s3_sigma_pre_m = double(S3.params.derived.sigma_pre); end
    if isfield(S4, 'params') && isfield(S4.params, 'derived') && isfield(S4.params.derived, 'sigma'), row.s4_sigma_m = double(S4.params.derived.sigma); end
    row.e2e_runtime_s1_s = get_rt(S1.meta);  row.e2e_runtime_s2_s = get_rt(S2.meta);
    row.e2e_runtime_s3_s = get_rt(S3.meta);  row.e2e_runtime_s4_s = get_rt(S4.meta);
    row.e2e_runtime_total_s = row.e2e_runtime_s1_s + row.e2e_runtime_s2_s + row.e2e_runtime_s3_s + row.e2e_runtime_s4_s;

    members = table();  truth = struct();  seg = zeros(0, 8);  nrm = [];
    if has_truth
        t1 = tic;
        G = read_gt_info(gt_file);
        info.level = G.level;  info.jitter_sigma_m = G.jitter_sigma_m;  info.dropout_frac = G.dropout_frac;
        info.gen_origin = G.origin_xyz;  info.budget = G.budget;
        T = truth_members(f.s1, S1, gt_file, opt.tol_mult);
        truth = struct('A', T.A, 'B', T.B, 'A_geo', G.A_geo, 'B_geo', G.B_geo, 'names', {T.names}, 'kinds', {G.kinds}, ...
                       'W', T.W, 'D', T.D, 'L', T.Ltrue, 'plane_normal', T.plane_normal, 'tol', T.tol, 'sigma', T.sigma);
        steps(end + 1, :) = {ds.name, 'truth', sum(T.truth >= 1), sprintf('%s: sigma %.3f m, dropout %.3f | tol %.3f m | member %d, ambiguous %d, grey outside %d, non-member %d', ...
            G.level, G.jitter_sigma_m, G.dropout_frac, T.tol, sum(T.truth >= 1), sum(T.truth == -1), sum(T.truth == -2), sum(T.truth == 0)), toc(t1)};

        % ---- S1 per-class removal (raw rows) ----------------------------------------
        t1 = tic;  craw = [];  isdup = [];
        if ~isempty(raw_file)
            [craw, isdup, rxyz] = truth_raw(raw_file);
            if numel(craw) ~= numel(S1.removal_code)
                fprintf('  WARNING: %s has %d rows but S1 removal_code %d: not the S1 input; S1 scores NaN.\n', raw_file, numel(craw), numel(S1.removal_code));
                craw = [];
            else
                dev = max(max(abs(rxyz(S1.raw_idx, :) - double(S1.origin(:)') - S1.pts_clean)));
                row.s1_raw_xyz_maxdiff_m = dev;
                if ~(dev <= opt.geo_tol)
                    fprintf('  WARNING: raw xyz - origin differs from pts_clean by %.3g m: not the S1 input; S1 scores NaN.\n', dev);
                    craw = [];
                end
            end
        else
            fprintf('  WARNING: no raw %s.xyz beside the truth CSV; S1 per-class removal NaN.\n', ds.name);
        end
        if ~isempty(craw), row = score_s1(row, craw, isdup, S1); end
        steps(end + 1, :) = {ds.name, 'S1 per-class removal', numel(craw), sprintf('structure lost %.4f %% | flyers removed %.2f %%', ...
            row.s1_struct_lost_pct, row.s1_flyers_removed_pct), toc(t1)};

        % ---- S2 / S3 / S4 --------------------------------------------------------------
        t1 = tic;
        row = score_s2(row, S1, S2, T.cls, opt);
        row.s2_noise_sigma_err_m = row.s2_noise_sigma_m - T.sigma;
        steps(end + 1, :) = {ds.name, 'S2 scores', sum(double(S2.label) == 1), sprintf('ground R/P tol %.3f / %.3f | struct kept %.4f | struct F1 %.4f', ...
            row.s2_ground_recall_tol, row.s2_ground_precision_tol, row.s2_struct_kept, row.s2_struct_F1), toc(t1)};
        t1 = tic;
        [row, m3] = score_s3(row, S2, S3, T, opt);
        row.s3_sigma_pre_err_m = row.s3_sigma_pre_m - T.sigma;
        steps(end + 1, :) = {ds.name, 'S3 scores', row.s3_n_patches, sprintf('purity %.4f | straddle %d | coverage min %.4f | F1 %.4f / iou50 %.4f', ...
            row.s3_purity, row.s3_n_straddle, row.s3_coverage_min, row.s3_seg_F1, row.s3_seg_F1_iou50), toc(t1)};
        t1 = tic;
        [row, mrows, ov] = score_s4(row, S2, S3, S4, T, G, opt, ver);
        steps(end + 1, :) = {ds.name, 'S4 scores', row.s4_n_members, sprintf('truss %d adj %d other %d | F1 %.3f / iou50 %.3f | orient med %.2f deg (n %d) | |L_obs| med %.4f', ...
            row.s4_n_truss_members, row.s4_n_adj_members, row.s4_n_other_members, row.s4_seg_F1, row.s4_seg_F1_iou50, ...
            row.s4_orient_err_median_deg, row.s4_n_geom, row.s4_len_obs_absrel_median), toc(t1)};
        t1 = tic;
        if ~isempty(craw)
            row = score_e2e(row, craw, isdup, S1, S2, S3, S4, T, ov);
        end
        steps(end + 1, :) = {ds.name, 'end-to-end survival', row.e2e_n_truss_raw, sprintf('S1 %.4f > S2 %.4f > S3 %.4f > S4 %.4f > matched %.4f', ...
            row.e2e_frac_s1_kept, row.e2e_frac_s2_structure, row.e2e_frac_s3_patch, row.e2e_frac_s4_member, row.e2e_frac_matched_member), toc(t1)};
        members = member_rows(mrows, ov, m3, G, info, S4.member_table);
        seg = ov.seg;
    else
        fprintf('  no ground truth for %s (looked for %s): DXF only, scores NaN.\n', ds.name, fullfile(gt_root, ver));
        steps(end + 1, :) = {ds.name, 'truth', 0, 'no ground-truth CSV: scores NaN, DXF + QA figure only', 0};
    end

    % ---- DXF / QA inputs (no colour) -------------------------------------------------
    MT = S4.member_table;
    keep = {'member_id', 'cluster_id', 'n_points', 'axis_dir_x', 'axis_dir_y', 'axis_dir_z', 'A_x', 'A_y', 'A_z', 'B_x', 'B_y', 'B_z', ...
            'A_geo_x', 'A_geo_y', 'A_geo_z', 'B_geo_x', 'B_geo_y', 'B_geo_z', 'L_obs_m', 'L_node_m', 'width_m', 'depth_m', ...
            'coverage', 'confidence', 'review_flag'};
    MT = MT(:, keep);
    Gn = S4.member_graph.nodes;
    nodes = [double(Gn.node_id(:)), double(Gn.x(:)), double(Gn.y(:)), double(Gn.z(:))];
    isS = double(S2.label(:)) == 1;
    Pst = S1.pts_clean(isS, :);
    cst = double(S2.cluster_id(isS));
    nrm = structure_normal(Pst, cst);
    if isempty(seg)                                     % no truth: every member drawn as "not scored"
        seg = [MT.A_x MT.A_y MT.A_z MT.B_x MT.B_y MT.B_z, 5 * ones(height(MT), 1), double(MT.member_id)];
    end
    s4 = struct('MT', MT, 'nodes', nodes, 'origin', double(S1.origin(:)'), 'version', S4.meta.version, ...
                'run_date', S4.meta.run_date, 's_grid', S1.spacing.s_grid, 'normal', nrm, 'seg', seg, ...
                'P', Pst, 'n_structure', sum(isS), 'dataset_meta', S4.meta.dataset);
    input_files = {f.s1; f.s2; f.s3; f.s4};
    if has_truth, input_files{end + 1} = gt_file; end
    if ~isempty(raw_file), input_files{end + 1} = raw_file; end
    D = struct('name', ds.name, 'dir', ds.dir, 'version', ver, 'has_truth', has_truth, 'gt_file', gt_file, 'raw_file', raw_file, ...
               'files', f, 'info', info, 'row', row, 'members', members, 'truth', truth, 's4', s4, 'steps', {steps}, ...
               'input_files', {input_files}, 'input_fp', {fingerprint(input_files)}, 'runtime_s', toc(t0));
end

function rt = get_rt(meta)
    rt = NaN;
    if isfield(meta, 'runtime_s') && isnumeric(meta.runtime_s) && isscalar(meta.runtime_s), rt = double(meta.runtime_s); end
end

function info = blank_info(name, ver)
    b = struct();
    for c = budget_classes(), b.(c{1}) = NaN; end
    info = struct('dataset', name, 'version', ver, 'level', '', 'jitter_sigma_m', NaN, 'dropout_frac', NaN, ...
                  'gen_origin', nan(1, 3), 'budget', b);
end

function c = budget_classes()
    c = {'structure', 'ground', 'vegetation', 'flyers', 'ghost', 'adjacent', 'exact_duplicates', 'true_member_count'};
end

function G = read_gt_info(gt_file)
% Degradation level, jitter, dropout, generator origin, point budget and the 9
% members (GEOREFERENCED, sorted by member_id) from the truth CSV.  No colour.
    txt = fileread(gt_file);
    L = strtrim(splitlines(txt));
    lev = regexp(txt, 'Level,([^,\r\n]+),jitter_sigma_m,([-\d.eE]+),dropout_frac,([-\d.eE]+)', 'tokens', 'once');
    if isempty(lev), error('S5_Verify: no "Level,<name>,jitter_sigma_m,<s>,dropout_frac,<d>" line in %s', gt_file); end
    G.level = strtrim(lev{1});  G.jitter_sigma_m = str2double(lev{2});  G.dropout_frac = str2double(lev{3});
    og = regexp(txt, 'Origin_XYZ,([-\d.eE]+),([-\d.eE]+),([-\d.eE]+)', 'tokens', 'once');
    G.origin_xyz = nan(1, 3);  if ~isempty(og), G.origin_xyz = str2double(og); end
    i0 = find(startsWith(L, 'member_id'), 1);
    if isempty(i0), error('S5_Verify: no member table in %s', gt_file); end
    hdr = split(L{i0}, ',');
    col = @(name) find(strcmp(hdr, name));
    rows = {};
    for r = i0 + 1:numel(L)
        if isempty(L{r}) || startsWith(L{r}, '#'), break; end
        rows{end + 1} = split(L{r}, ','); %#ok<AGROW>
    end
    nm = numel(rows);
    num = @(r, name) str2double(rows{r}{col(name)});
    mid = zeros(nm, 1);  Ag = zeros(nm, 3);  Bg = zeros(nm, 3);  kinds = cell(nm, 1);  names = cell(nm, 1);
    for r = 1:nm
        mid(r) = num(r, 'member_id');
        Ag(r, :) = [num(r, 'Ax') num(r, 'Ay') num(r, 'Az')];
        Bg(r, :) = [num(r, 'Bx') num(r, 'By') num(r, 'Bz')];
        names{r} = rows{r}{col('name')};
        if isempty(col('kind')), kinds{r} = ''; else, kinds{r} = rows{r}{col('kind')}; end
    end
    [~, ord] = sort(mid);
    G.member_id = mid(ord);  G.A_geo = Ag(ord, :);  G.B_geo = Bg(ord, :);  G.kinds = kinds(ord);  G.names = names(ord);
    b = struct();
    for c = budget_classes(), b.(c{1}) = NaN; end
    i1 = find(strcmp(L, 'class,n_points'), 1);
    if ~isempty(i1)
        for r = i1 + 1:numel(L)
            if isempty(L{r}) || startsWith(L{r}, '#'), break; end
            kv = split(L{r}, ',');
            if numel(kv) >= 2 && isvarname(kv{1}), b.(kv{1}) = str2double(kv{2}); end
        end
    end
    G.budget = b;
end

%% ---- truth functions (the ONLY place where colour is read) --------------------------

function [c, isdup, xyz] = truth_raw(raw_file)
% Raw-row classes and exact duplicates, test_S1 verbatim: nearest colour-key
% entry on raw r g b (0-255 key); duplicates = xyz rounded to mm, later copies.
    key = [128 134 138; 190 95 35; 0 200 60; 255 0 255; 255 205 0; 0 160 255];
    raw = readmatrix(raw_file, 'FileType', 'text');
    if size(raw, 2) < 6
        c = [];  isdup = [];  xyz = [];
        fprintf('  WARNING: %s has no r g b columns: S1 per-class removal NaN.\n', raw_file);
        return
    end
    d2 = sum(raw(:,4:6).^2,2) + sum(key.^2,2)' - 2*raw(:,4:6)*key';
    [~, c] = min(d2, [], 2);
    xyzr = round(raw(:,1:3)*1000);
    [~, first] = unique(xyzr, 'rows', 'stable');
    isdup = true(size(raw,1),1); isdup(first) = false;   % later copies of exact duplicates
    xyz = raw(:, 1:3);
end

function T = truth_members(s1_file, S1, gt_file, tol_mult)
% Member truth (test_S4 build_member_truth).  RGB_c is loaded HERE only.
    C = load(s1_file, 'RGB_c');
    S1.RGB_c = C.RGB_c;
    T = build_member_truth(S1, gt_file, tol_mult);
end

function T = build_member_truth(S1, gt_file, tol_mult)
% Member truth for every S1 point (copied verbatim from test_S4 / test_S3).  Pure
% geometry from the CSV plus the class colour (scoring only).
key = [128 134 138; 190 95 35; 0 200 60; 255 0 255; 255 205 0; 0 160 255] / 255;  % truss ground veg fly ghost adj
txt = fileread(gt_file);
L = strtrim(splitlines(txt));
sig = str2double(regexp(txt, 'jitter_sigma_m,([-\d.eE]+)', 'tokens', 'once'));
if ~isfinite(sig) || sig <= 0, error('S5_Verify: no jitter_sigma_m in %s', gt_file); end
i0 = find(startsWith(L, 'member_id'), 1);
hdr = split(L{i0}, ',');
col = @(name) find(strcmp(hdr, name));
rows = {};
for r = i0 + 1:numel(L)
    if isempty(L{r}) || startsWith(L{r}, '#'), break; end
    rows{end + 1} = split(L{r}, ','); %#ok<AGROW>
end
nm = numel(rows);
if nm ~= 9, error('S5_Verify: expected 9 members in %s, found %d', gt_file, nm); end
num = @(r, name) str2double(rows{r}{col(name)});
A = zeros(nm, 3);  B = zeros(nm, 3);  W = zeros(nm, 1);  D = zeros(nm, 1);  Lt = zeros(nm, 1);  names = cell(nm, 1);  mid = zeros(nm, 1);
for r = 1:nm
    mid(r) = num(r, 'member_id');
    A(r, :) = [num(r, 'Ax') num(r, 'Ay') num(r, 'Az')] - S1.origin(:)';
    B(r, :) = [num(r, 'Bx') num(r, 'By') num(r, 'Bz')] - S1.origin(:)';
    W(r) = num(r, 'width_m');  D(r) = num(r, 'depth_m');  Lt(r) = num(r, 'true_length_m');  names{r} = rows{r}{col('name')};
end
if ~isequal(sort(mid), (1:9)'), error('S5_Verify: member ids must be 1..9'); end
if any(abs(Lt - vecnorm(B - A, 2, 2)) > 1e-3), fprintf('  WARNING: true_length_m differs from |B - A| by up to %.4f m\n', max(abs(Lt - vecnorm(B - A, 2, 2)))); end
E = [A; B];  [~, ~, V] = svd(E - mean(E, 1), 0);  nrm = V(:, 3)';       % truss-plane normal
P = S1.pts_clean;  n = size(P, 1);
dist = zeros(n, nm);  frames = zeros(3, 3, nm);
for m = 1:nm
    u = B(m, :) - A(m, :);  Lm = norm(u);  u = u / Lm;
    w = nrm - (nrm * u') * u;  w = w / norm(w);              % depth direction (out of plane)
    vv = cross(w, u);                                          % width direction (in plane)
    Q = P - A(m, :);  t = Q * u';  a = Q * vv';  b = Q * w';
    ex = [max(max(-t, t - Lm), 0), max(abs(a) - W(m) / 2, 0), max(abs(b) - D(m) / 2, 0)];
    dist(:, mid(m)) = sqrt(sum(ex.^2, 2));
    frames(:, :, mid(m)) = [u; vv; w];
end
tol = tol_mult * sig;
rgb = S1.RGB_c;
if isempty(rgb), error('S5_Verify: S1 file has no RGB_c (needed for scoring only).'); end
d2 = sum(rgb.^2, 2) + sum(key.^2, 2)' - 2 * rgb * key';
[~, cls] = min(d2, [], 2);
near = dist <= tol;  nn = sum(near, 2);
[~, first] = max(near, [], 2);
truth = zeros(n, 1);
g = cls == 1;
truth(g & nn == 1) = first(g & nn == 1);
truth(g & nn >= 2) = -1;
truth(g & nn == 0) = -2;
[~, ord] = sort(mid);
T = struct('truth', truth, 'cls', cls, 'dist', dist, 'tol', tol, 'sigma', sig, 'A', A(ord, :), 'B', B(ord, :), ...
           'W', W(ord), 'D', D(ord), 'Ltrue', Lt(ord), 'names', {names(ord)}, 'plane_normal', nrm, 'frames', frames, 'P', P);
fprintf('  truth: tol %.3f m (%g x sigma %.3f) | member %d | ambiguous %d | grey outside tol %d | non-member %d\n', ...
        tol, tol_mult, sig, sum(truth >= 1), sum(truth == -1), sum(truth == -2), sum(truth == 0));
end

%% ---- score row layout ----------------------------------------------------------------

function row = blank_scores(opt)
% Every score column, in order (NaN = not computed / no truth).
    f = {'s1_n_raw', 's1_n_clean', 's1_s_nn_m', 's1_rho_pts_m2', 's1_s_grid_m', 's1_runtime_s'};
    cl = s1_classes();
    for k = 1:numel(cl), f = [f, {['s1_n_' cl{k} '_total'], ['s1_n_' cl{k} '_kept'], ['s1_removed_frac_' cl{k}]}]; end %#ok<AGROW>
    f = [f, {'s1_n_duplicates', 's1_removed_frac_duplicates', 's1_struct_lost_pct', 's1_flyers_removed_pct', ...
             's1_ghost_removed_pct', 's1_dups_removed_pct', 's1_raw_xyz_maxdiff_m'}];
    f = [f, {'s2_ground_detected', 's2_n_ground', 's2_ground_recall', 's2_ground_precision', 's2_ground_recall_tol', ...
             's2_ground_precision_tol', 's2_n_ground_ambiguous', 's2_struct_kept', 's2_truss_leak_ground', 's2_truss_to_clutter', ...
             's2_veg_removed', 's2_flyers_removed', 's2_ghost_removed', 's2_adjacent_kept', 's2_adjacent_separate', ...
             's2_truss_cluster_purity', 's2_truss_cluster_recall', 's2_n_struct_clusters', ...
             's2_struct_precision', 's2_struct_recall', 's2_struct_F1'}];
    for d = opt.dist_sgrid
        t = dtag(d);
        f = [f, {['s2_struct_precision_' t], ['s2_struct_recall_' t], ['s2_struct_F1_' t]}]; %#ok<AGROW>
    end
    f = [f, {'s2_noise_sigma_m', 's2_noise_sigma_err_m'}];
    f = [f, {'s3_n_patches', 's3_n_truss_patches', 's3_assigned_frac', 's3_purity', 's3_n_straddle', 's3_n_mixed_patches', ...
             's3_coverage_min', 's3_coverage_mean', 's3_frag_mean', 's3_frag_max', 's3_seg_TP', 's3_seg_precision', ...
             's3_seg_recall', 's3_seg_F1', 's3_seg_TP_iou50', 's3_seg_precision_iou50', 's3_seg_recall_iou50', 's3_seg_F1_iou50', ...
             's3_clutter_in_patches', 's3_n_struct_pts', 's3_n_scored_pts', 's3_n_ambiguous_pts', 's3_s2_member_kept_min', ...
             's3_jitter_sigma_m', 's3_truth_tol_m', 's3_sigma_pre_m', 's3_sigma_pre_err_m'}];
    f = [f, strcat('s4_', s4_fields()), {'s4_sigma_m', 's4_sigma_edge_median_m', 's4_n_sigma_edge'}];
    f = [f, {'e2e_n_truss_raw', 'e2e_frac_s1_kept', 'e2e_frac_s2_structure', 'e2e_frac_s3_patch', 'e2e_frac_s4_member', ...
             'e2e_frac_matched_member', 'e2e_frac_matched_own', 'e2e_runtime_s1_s', 'e2e_runtime_s2_s', 'e2e_runtime_s3_s', ...
             'e2e_runtime_s4_s', 'e2e_runtime_total_s'}];
    row = struct();
    for k = 1:numel(f), row.(f{k}) = NaN; end
end

function t = dtag(d)
    t = strrep(sprintf('d%gsg', d), '.', 'p');
end

function c = s1_classes()
    c = {'structure', 'ground', 'vegetation', 'flyers', 'ghost', 'adjacent'};
end

function f = s4_fields()
% test_S4 metrics.csv columns S5 reports (the harness's blank_row order) minus the
% harness-run columns (wall time, S4 meta runtime -> e2e_runtime_s4_s, contract,
% snapshot, resume, deps, colour, pass_*).
    f = {'n_members','n_truss_members','n_adj_members','n_other_members','count_err', ...
         'assigned_frac','purity','n_straddle','coverage_min','coverage_mean','frag_max','seg_TP','seg_precision','seg_recall', ...
         'seg_F1','seg_TP_iou50','seg_precision_iou50','seg_recall_iou50','seg_F1_iou50','mIoU','wmIoU','n_geom', ...
         'orient_err_mean_deg','orient_err_median_deg','orient_err_max_deg','n_orient_nan', ...
         'len_obs_err_mean_m','len_obs_err_median_m','len_obs_relerr_mean','len_obs_relerr_median', ...
         'len_obs_absrel_mean','len_obs_absrel_median','len_obs_absrel_max','n_len_obs_nan', ...
         'n_len_node','len_node_relerr_median','len_node_absrel_mean','len_node_absrel_median','len_node_absrel_max', ...
         'width_err_mean_m','width_err_median_m','width_abs_mean_m','width_abs_median_m','width_abs_max_m','n_width_nan', ...
         'depth_err_mean_m','depth_err_median_m','depth_abs_mean_m','depth_abs_median_m','depth_abs_max_m','n_depth_nan', ...
         'ep_err_mean_m','ep_err_median_m','ep_err_max_m','axis_off_median_m','axis_off_max_m','axis_off_out_median_m', ...
         'adj_frac_truss_max','adj_grey_frac_max','clutter_in_members','patch_member_agree','n_patches_split', ...
         'n_nodes','n_edges','n_struct_pts','n_scored_pts','n_ambiguous_pts','jitter_sigma_m','truth_tol_m'};
end

%% ---- S1 (test_S1 definitions) -----------------------------------------------------------

function row = score_s1(row, c, isdup, S1)
    kept = S1.removal_code(:) == 0;
    cl = s1_classes();
    for k = 1:numel(cl)
        m = c == k & ~isdup;
        row.(['s1_n_' cl{k} '_total']) = sum(m);
        row.(['s1_n_' cl{k} '_kept']) = sum(kept(m));
        row.(['s1_removed_frac_' cl{k}]) = safe_mean(~kept(m));
    end
    row.s1_n_duplicates = sum(isdup);
    row.s1_removed_frac_duplicates = safe_mean(~kept(isdup));
    % the test_S1 summary table (flyers / ghost there include exact duplicates)
    row.s1_struct_lost_pct    = 100*mean(~kept(c==1 & ~isdup));
    row.s1_flyers_removed_pct = 100*mean(~kept(c==4));
    row.s1_ghost_removed_pct  = 100*mean(~kept(c==5));
    row.s1_dups_removed_pct   = 100*mean(~kept(isdup));
end

%% ---- S2 (test_S2 definitions, verbatim; + point-level P / R / F1) ------------------------

function row = score_s2(row, S1, S2, c, opt)
    n = size(S1.pts_clean,1);
    L = double(S2.label(:)); cid = double(S2.cluster_id(:));
    isG = L==0; isS = L==1; isC = L==2 | L==3;        % clutter or fragment = removed
    m = @(mask, cond) safe_mean(cond(mask));
    ground_recall    = m(c==2, isG);
    ground_precision = safe_mean(c(isG)==2);
    % Tolerance-zone ground metrics (Stroner 2021 C2C tolerance = 2 x spacing):
    % the synthetic ground plane physically intersects the bottom chord, so a
    % ground point within 2*s_grid of a truss point is ambiguous and excluded.
    tol = opt.ground_tol_sgrid * S1.spacing.s_grid;
    T = S1.pts_clean(c==1, :); G = S1.pts_clean(c==2, :); gi = find(c==2);
    amb = false(numel(gi), 1);
    for b = 1:2000:size(G,1)
        e = min(b+1999, size(G,1)); Q = G(b:e, :);
        d2 = min(sum(Q.^2,2) + sum(T.^2,2)' - 2*Q*T', [], 2);
        amb(b:e) = d2 <= tol^2;
    end
    amb_idx = gi(amb);
    n_ground_ambiguous = numel(amb_idx);
    keepG = true(n,1); keepG(amb_idx) = false;
    ground_recall_tol    = safe_mean(isG(c==2 & keepG));
    ground_precision_tol = safe_mean(c(isG & keepG)==2);
    struct_kept      = m(c==1 | c==6, isS);
    truss_leak_ground= m(c==1, isG);
    truss_to_clutter = m(c==1, isC);
    veg_removed      = m(c==3, ~isS);
    fly_removed      = m(c==4, ~isS);
    ghost_removed    = m(c==5, ~isS);
    adj_kept         = m(c==6, isS);
    % truss cluster purity / recall
    tc = cid(c==1 & isS);
    if isempty(tc), purity = NaN; trecall = NaN; truss_cluster = 0;
    else
        truss_cluster = mode(tc(tc>0));
        inC = cid == truss_cluster;
        purity  = safe_mean(c(inC)==1);
        trecall = safe_mean(cid(c==1 & isS) == truss_cluster);
    end
    ac = cid(c==6 & isS);
    if isempty(ac), adj_separate = NaN; else, adj_separate = mode(ac(ac>0)) ~= truss_cluster; end
    n_struct_clusters = numel(unique(cid(cid>0)));
    n_ground = sum(isG);
    gd = S2.ground_detected;
    row.s2_ground_detected = double(gd);  row.s2_n_ground = n_ground;
    row.s2_ground_recall = ground_recall;  row.s2_ground_precision = ground_precision;
    row.s2_ground_recall_tol = ground_recall_tol;  row.s2_ground_precision_tol = ground_precision_tol;
    row.s2_n_ground_ambiguous = n_ground_ambiguous;
    row.s2_struct_kept = struct_kept;  row.s2_truss_leak_ground = truss_leak_ground;  row.s2_truss_to_clutter = truss_to_clutter;
    row.s2_veg_removed = veg_removed;  row.s2_flyers_removed = fly_removed;  row.s2_ghost_removed = ghost_removed;
    row.s2_adjacent_kept = adj_kept;  row.s2_adjacent_separate = double(adj_separate);
    row.s2_truss_cluster_purity = purity;  row.s2_truss_cluster_recall = trecall;  row.s2_n_struct_clusters = n_struct_clusters;

    % point-level structure P / R / F1 by EXACT label (Zhao): structure = truss grey +
    % adjacent structure (S2 labels objects, not the truss), predicted = S2 label 1
    tru = c == 1 | c == 6;  pred = isS;
    [row.s2_struct_precision, row.s2_struct_recall, row.s2_struct_F1] = prf_pts(sum(tru & pred), sum(pred), sum(tru));
    % distance-matched variant (sensitivity, notes 9.7 Q6): a predicted point is a TP
    % when a true structure point lies within d; a true point is recalled when a
    % predicted point lies within d
    P = S1.pts_clean;
    for d = opt.dist_sgrid
        dd = d * S1.spacing.s_grid;
        okP = tru(pred);  okR = pred(tru);
        q = pred & ~tru;  if any(q) && any(tru), okP(~tru(pred)) = min_dist(P(q, :), P(tru, :)) <= dd; end
        q = tru & ~pred;  if any(q) && any(pred), okR(~pred(tru)) = min_dist(P(q, :), P(pred, :)) <= dd; end
        t = dtag(d);
        pP = safe_mean(okP);  rR = safe_mean(okR);
        row.(['s2_struct_precision_' t]) = pP;  row.(['s2_struct_recall_' t]) = rR;
        if isfinite(pP) && isfinite(rR), if pP + rR > 0, fF = 2 * pP * rR / (pP + rR); else, fF = 0; end, else, fF = NaN; end
        row.(['s2_struct_F1_' t]) = fF;
    end
end

function d = min_dist(Q, R)
% Distance of each row of Q to its nearest row of R (blocked; coordinates are local).
    d = zeros(size(Q, 1), 1);
    r2 = sum(R.^2, 2)';
    for b = 1:1000:size(Q, 1)
        e = min(b + 999, size(Q, 1));  X = Q(b:e, :);
        d(b:e) = sqrt(max(min(sum(X.^2, 2) + r2 - 2 * X * R', [], 2), 0));
    end
end

function [p, r, f] = prf_pts(tp, n_pred, n_true)
    p = NaN;  r = NaN;  f = NaN;
    if n_pred > 0, p = tp / n_pred; end
    if n_true > 0, r = tp / n_true; end
    if isfinite(p) && isfinite(r), if p + r > 0, f = 2 * p * r / (p + r); else, f = 0; end, end
end

%% ---- S3 (test_S3 scoring, verbatim) ----------------------------------------------------------

function [row, m3] = score_s3(row, S2, S3, T, opt)
    STRADDLE_FRAC = opt.straddle_frac;  STRADDLE_MIN_PTS = opt.straddle_min;  IOU_TP = opt.iou_tp;
    isS = double(S2.label(:)) == 1;
    pid = double(S3.patch_id(:));
    n = numel(pid);
    tr = T.truth;
    ev = isS & tr >= 1;                              % scored member points in the S3 input
    inP = pid > 0;
    [ids, ~, pix] = unique(pid(inP));                % patches -> 1..np
    np = numel(ids);
    pmap = zeros(n, 1);  pmap(inP) = pix;
    assigned_frac = safe_mean(inP(isS));
    O  = accumarray([pmap(ev & inP), tr(ev & inP)], 1, [max(np, 1), 9]);     % patch x member overlap
    Np = accumarray(pmap(inP), 1, [max(np, 1), 1]);
    Nc = accumarray(pmap(inP & tr == 0), 1, [max(np, 1), 1]);                 % non-member (clutter) points
    sO = sum(O, 2);
    purity = sum(max(O, [], 2)) / max(sum(O(:)), 1);
    if sum(O(:)) == 0, purity = NaN; end
    fr = O ./ max(sO, 1);
    straddle = sum(fr >= STRADDLE_FRAC, 2) >= 2 & sO >= STRADDLE_MIN_PTS;
    n_straddle = sum(straddle);
    n_mixed = sum(max(fr, [], 2) <= 1 - STRADDLE_FRAC & sO >= STRADDLE_MIN_PTS);
    truss_patch = Nc < 0.5 * Np & Np > 0;            % not mostly clutter / adjacent structure
    n_truss_patches = sum(truss_patch);
    memTot = accumarray(tr(ev), 1, [9 1]);
    memCov = accumarray(tr(ev & inP), 1, [9 1]) ./ max(memTot, 1);
    memCov(memTot == 0) = NaN;
    [mx, am] = max(O, [], 2);
    frag = accumarray(reshape(am(mx > 0), [], 1), 1, [9 1]);
    Ot = O(truss_patch, :);
    if isempty(Ot), TP = 0; TP50 = 0; bestIoU = zeros(9, 1);
    else
        mp = matchpairs(Ot, 0, 'max');
        TP = sum(Ot(sub2ind(size(Ot), mp(:, 1), mp(:, 2))) > 0);
        IoU = Ot ./ (sum(Ot, 2) + memTot' - Ot);
        IoU(~isfinite(IoU)) = 0;
        mp2 = matchpairs(IoU, 0, 'max');
        TP50 = sum(IoU(sub2ind(size(IoU), mp2(:, 1), mp2(:, 2))) >= IOU_TP);
        bestIoU = max(IoU, [], 1)';
    end
    [Pk, Rk, Fk] = prf(TP, n_truss_patches, 9);
    [P5, R5, F5] = prf(TP50, n_truss_patches, 9);
    clutter_in_patches = sum(Nc(truss_patch)) / max(sum(Np(truss_patch)), 1);
    memAll = accumarray(tr(tr >= 1), 1, [9 1]);
    s2_member_kept_min = min(memTot ./ max(memAll, 1));
    row.s3_n_patches = np;  row.s3_n_truss_patches = n_truss_patches;  row.s3_assigned_frac = assigned_frac;
    row.s3_purity = purity;  row.s3_n_straddle = n_straddle;  row.s3_n_mixed_patches = n_mixed;
    row.s3_coverage_min = min(memCov);  row.s3_coverage_mean = mean(memCov, 'omitnan');
    row.s3_frag_mean = mean(frag);  row.s3_frag_max = max(frag);
    row.s3_seg_TP = TP;  row.s3_seg_precision = Pk;  row.s3_seg_recall = Rk;  row.s3_seg_F1 = Fk;
    row.s3_seg_TP_iou50 = TP50;  row.s3_seg_precision_iou50 = P5;  row.s3_seg_recall_iou50 = R5;  row.s3_seg_F1_iou50 = F5;
    row.s3_clutter_in_patches = clutter_in_patches;  row.s3_n_struct_pts = sum(isS);  row.s3_n_scored_pts = sum(ev);
    row.s3_n_ambiguous_pts = sum(isS & tr == -1);  row.s3_s2_member_kept_min = s2_member_kept_min;
    row.s3_jitter_sigma_m = T.sigma;  row.s3_truth_tol_m = T.tol;
    m3 = struct('coverage', memCov, 'n_patches_majority', frag, 'best_iou', bestIoU, 'n_scored_pts', memTot);
end

%% ---- S4 (test_S4 score_members, verbatim; + per-member extras) ---------------------------------

function [row, mrows, ov] = score_s4(row, S2, S3, S4, T, G, opt, ver)
    Dm = make_D(S4);
    R = blank_row(ver);
    R.n_nodes = Dm.n_nodes;  R.n_edges = Dm.n_edges;
    S3in = struct('patch_id', S3.patch_id, 'patch_table', S3.patch_table);
    [R, mrows, ov] = score_members(R, Dm, S2, S3in, T, opt);
    f = s4_fields();
    for k = 1:numel(f), row.(['s4_' f{k}]) = R.(f{k}); end
    % S4 edge-sigma (box-profile fits) on the IoU >= 0.5 matched members
    se = nan(0, 1);
    if ~isempty(ov.matched_ids)
        [~, rr] = ismember(ov.matched_ids, double(S4.member_table.member_id));
        se = double(S4.member_table.sigma_edge_m(rr(rr > 0)));
    end
    se = se(isfinite(se));
    row.s4_n_sigma_edge = numel(se);
    if ~isempty(se), row.s4_sigma_edge_median_m = median(se); end
    % georeferenced endpoint errors against the CSV coordinates (same pairing as the local ones)
    MT = S4.member_table;
    for m = 1:numel(mrows)
        mrows(m).kind = string(G.kinds{m});
        mrows(m).ep_err_A_geo_m = NaN;  mrows(m).ep_err_B_geo_m = NaN;  mrows(m).ep_geo_local_diff_m = NaN;
        mrows(m).s4_member_coverage = NaN;  mrows(m).s4_member_confidence = NaN;
        j = mrows(m).matched_member;
        if isfinite(j)
            rr = find(double(MT.member_id) == j, 1);
            Ag = [MT.A_geo_x(rr) MT.A_geo_y(rr) MT.A_geo_z(rr)];  Bg = [MT.B_geo_x(rr) MT.B_geo_y(rr) MT.B_geo_z(rr)];
            At = G.A_geo(m, :);  Bt = G.B_geo(m, :);
            if mrows(m).ep_swapped == 1, ee = [norm(Bg - At), norm(Ag - Bt)]; else, ee = [norm(Ag - At), norm(Bg - Bt)]; end
            mrows(m).ep_err_A_geo_m = ee(1);  mrows(m).ep_err_B_geo_m = ee(2);
            mrows(m).ep_geo_local_diff_m = max(abs(ee - [mrows(m).ep_err_A_m, mrows(m).ep_err_B_m]));
            mrows(m).s4_member_coverage = double(MT.coverage(rr));  mrows(m).s4_member_confidence = double(MT.confidence(rr));
        end
    end
    dg = [mrows.ep_geo_local_diff_m];
    if any(dg > opt.geo_tol)
        fprintf('  WARNING: georeferenced vs local endpoint errors differ by up to %.3g m (> %.0e m): check the S1 origin.\n', max(dg), opt.geo_tol);
    end
end

function Dm = make_D(S4)
% The harness's contract struct D (test_S4 check_contract) for a chain that passed chain_check.
    MT = S4.member_table;
    need = [num_cols(), str_cols()];
    miss = need(~ismember(need, MT.Properties.VariableNames));
    if ~isempty(miss), error('S5_Verify: S4 member_table lacks column(s) %s.', strjoin(miss, ', ')); end
    G = S4.member_graph;
    if ~isstruct(G) || ~all(isfield(G, {'nodes', 'edges'})), error('S5_Verify: S4 member_graph must hold nodes and edges.'); end
    Dm = struct('mid', double(S4.member_id(:)), 'MT', MT, 'geom_ok', true, 'pm', double(S4.patch_member(:)), ...
                'meta', S4.meta, 'n_nodes', height(G.nodes), 'n_edges', height(G.edges), 'num_cols', {num_cols()});
end

function c = num_cols()
c = {'member_id','cluster_id','n_points','axis_point_x','axis_point_y','axis_point_z','axis_dir_x','axis_dir_y','axis_dir_z', ...
     'A_x','A_y','A_z','B_x','B_y','B_z','A_geo_x','A_geo_y','A_geo_z','B_geo_x','B_geo_y','B_geo_z', ...
     'L_obs_m','L_node_m','width_m','depth_m','coverage','confidence'};
end

function c = str_cols()
c = {'patch_ids','gaps','review_flag'};
end

function [R, mrows, ov] = score_members(R, D, S2, S3in, T, opt)
% test_S4 score_members, verbatim (extra outputs only: the any-overlap match per
% true member, the matched S4 member ids and the member id on each overlay segment).
mid = D.mid;  n = numel(mid);
isS = double(S2.label(:)) == 1;
tr = T.truth;  cls = T.cls;
ev = isS & tr >= 1;                                   % scored member points
inM = mid > 0;
[ids, ~, mix] = unique(mid(inM));
nm = numel(ids);  nmx = max(nm, 1);
mmap = zeros(n, 1);  mmap(inM) = mix;
O    = accumarray([mmap(ev & inM), tr(ev & inM)], 1, [nmx, opt.n_true]);   % member x true-member overlap
Np   = accumarray(mmap(inM), 1, [nmx, 1]);
Nc   = accumarray(mmap(inM & tr == 0), 1, [nmx, 1]);                        % non-member (non-grey) points
Nadj = accumarray(mmap(inM & cls == 6), 1, [nmx, 1]);                       % adjacent-structure colour
truss = Np > 0 & Nc < opt.truss_majority * Np;
adjm  = Np > 0 & Nadj >= opt.adj_majority * Np;
other = Np > 0 & ~truss & ~adjm;
R.n_members = nm;  R.n_truss_members = sum(truss);  R.n_adj_members = sum(adjm);  R.n_other_members = sum(other);
R.count_err = R.n_truss_members - opt.n_true;
R.assigned_frac = mean(inM(isS));
memTot = accumarray(tr(ev), 1, [opt.n_true 1]);
memCov = accumarray(tr(ev & inM), 1, [opt.n_true 1]) ./ max(memTot, 1);
memCov(memTot == 0) = NaN;
R.coverage_min = min(memCov);  R.coverage_mean = mean(memCov, 'omitnan');
sO = sum(O, 2);
if sum(O(:)) > 0, R.purity = sum(max(O, [], 2)) / sum(O(:)); end
fr = O ./ max(sO, 1);
R.n_straddle = sum(sum(fr >= opt.straddle_frac, 2) >= 2 & sO >= opt.straddle_min);
[mx, am] = max(O, [], 2);
frag = accumarray(reshape(am(mx > 0 & truss), [], 1), 1, [opt.n_true 1]);
R.frag_max = max(frag);
R.clutter_in_members = sum(Nc(truss)) / max(sum(Np(truss)), 1);
adj_frac = Nadj ./ max(Np, 1);
R.adj_frac_truss_max = max([0; adj_frac(truss)]);
R.adj_grey_frac_max = max([0; (Np(adjm) - Nc(adjm)) ./ max(Np(adjm), 1)]);
R.n_struct_pts = sum(isS);  R.n_scored_pts = sum(ev);  R.n_ambiguous_pts = sum(isS & tr == -1);
R.jitter_sigma_m = T.sigma;  R.truth_tol_m = T.tol;

% S3 patch -> member consistency (report)
pid = double(S3in.patch_id(:));
if ~isempty(D.pm) && numel(pid) == n
    k = pid > 0 & inM & pid <= numel(D.pm);
    R.patch_member_agree = mean(mid(k) == D.pm(pid(k)));
    pp = unique([pid(k), mid(k)], 'rows');
    R.n_patches_split = sum(accumarray(pp(:, 1), 1) >= 2);
end

% one-to-one matching of truss members vs the 9 true members
tidx = find(truss);  Ot = O(truss, :);
match_row = nan(opt.n_true, 1);  match_iou = zeros(opt.n_true, 1);  bestIoU = zeros(opt.n_true, 1);
any_row = nan(opt.n_true, 1);  any_ov = zeros(opt.n_true, 1);                % [S5] any-overlap match per true member
TP = 0;  TP50 = 0;
if ~isempty(Ot)
    mp = matchpairs(Ot, 0, 'max');
    TP = sum(Ot(sub2ind(size(Ot), mp(:, 1), mp(:, 2))) > 0);
    for k = 1:size(mp, 1)                                                      % [S5]
        q = Ot(mp(k, 1), mp(k, 2));
        if q > 0, any_row(mp(k, 2)) = tidx(mp(k, 1));  any_ov(mp(k, 2)) = q; end
    end
    IoU = Ot ./ (sum(Ot, 2) + memTot' - Ot);
    IoU(~isfinite(IoU)) = 0;
    mp2 = matchpairs(IoU, 0, 'max');
    for k = 1:size(mp2, 1)
        q = IoU(mp2(k, 1), mp2(k, 2));
        if q > 0, match_row(mp2(k, 2)) = tidx(mp2(k, 1));  match_iou(mp2(k, 2)) = q; end
    end
    TP50 = sum(match_iou >= opt.iou_tp);
    bestIoU = max(IoU, [], 1)';
end
[R.seg_precision, R.seg_recall, R.seg_F1] = prf(TP, R.n_truss_members, opt.n_true);
[R.seg_precision_iou50, R.seg_recall_iou50, R.seg_F1_iou50] = prf(TP50, R.n_truss_members, opt.n_true);
R.seg_TP = TP;  R.seg_TP_iou50 = TP50;
R.mIoU = mean(match_iou);
R.wmIoU = sum(match_iou .* memTot) / max(sum(memTot), 1);

% per true member geometry (paired = IoU > 0; scored = IoU >= 0.5)
MT = D.MT;
mrows = [];
e = nan(opt.n_true, 1);
G = struct('orient', e, 'Lerr', e, 'Lrel', e, 'Nerr', e, 'Nrel', e, 'Werr', e, 'Derr', e, 'Wnan', e, 'Dnan', e, ...
           'ep1', e, 'ep2', e, 'off', e, 'off_out', e, 'Lnan', e, 'Onan', e);
seg = zeros(0, 8);                                    % [A B class id] for the overlay: class 1 matched, 2 other truss, 3 adjacent, 4 other
for m = 1:opt.n_true
    r = struct('version', R.version, 'member_id', m, 'name', T.names{m}, 'n_scored_pts', memTot(m), 'coverage', memCov(m), ...
               'best_iou', bestIoU(m), 'matched_member', NaN, 'iou', match_iou(m), 'matched', double(match_iou(m) >= opt.iou_tp), ...
               'cand_n_points', NaN, 'orient_err_deg', NaN, 'L_true_m', T.Ltrue(m), 'L_obs_m', NaN, 'L_obs_err_m', NaN, ...
               'L_obs_relerr', NaN, 'L_node_m', NaN, 'L_node_err_m', NaN, 'L_node_relerr', NaN, 'W_true_m', T.W(m), ...
               'width_m', NaN, 'width_err_m', NaN, 'D_true_m', T.D(m), 'depth_m', NaN, 'depth_err_m', NaN, ...
               'ep_err_A_m', NaN, 'ep_err_B_m', NaN, 'ep_err_mean_m', NaN, 'ep_swapped', NaN, 'axis_off_m', NaN, ...
               'axis_off_inplane_m', NaN, 'axis_off_outplane_m', NaN, 'review_flag', "");
    j = match_row(m);
    if isfinite(j)
        r.matched_member = ids(j);  r.cand_n_points = Np(j);
        row = [];
        if D.geom_ok, row = find(double(MT.member_id) == ids(j), 1); end
        if ~isempty(row)
            gv = @(c) [double(MT.([c '_x'])(row)), double(MT.([c '_y'])(row)), double(MT.([c '_z'])(row))];
            p = gv('axis_point');  d = gv('axis_dir');  A = gv('A');  B = gv('B');
            ut = T.frames(1, :, m);  vt = T.frames(2, :, m);  wt = T.frames(3, :, m);
            At = T.A(m, :);  Bt = T.B(m, :);  Lt = T.Ltrue(m);
            dn = d / max(norm(d), eps);
            r.orient_err_deg = acosd(min(1, abs(dn * ut')));
            if any(~isfinite(d)), r.orient_err_deg = NaN; end
            r.L_obs_m = double(MT.L_obs_m(row));  r.L_obs_err_m = r.L_obs_m - Lt;  r.L_obs_relerr = r.L_obs_err_m / Lt;
            r.L_node_m = double(MT.L_node_m(row));  r.L_node_err_m = r.L_node_m - Lt;  r.L_node_relerr = r.L_node_err_m / Lt;
            r.width_m = double(MT.width_m(row));  r.width_err_m = r.width_m - T.W(m);
            r.depth_m = double(MT.depth_m(row));  r.depth_err_m = r.depth_m - T.D(m);
            d_dir = [norm(A - At), norm(B - Bt)];  d_swp = [norm(B - At), norm(A - Bt)];   % errors at true A, true B
            if sum(d_swp) < sum(d_dir), r.ep_swapped = 1;  ee = d_swp; else, r.ep_swapped = 0;  ee = d_dir; end
            r.ep_err_A_m = ee(1);  r.ep_err_B_m = ee(2);  r.ep_err_mean_m = mean(ee);
            c0 = (At + Bt) / 2 - p;  off = c0 - (c0 * dn') * dn;
            r.axis_off_m = norm(off);  r.axis_off_inplane_m = abs(off * vt');  r.axis_off_outplane_m = abs(off * wt');
            r.review_flag = string(MT.review_flag(row));
            if r.matched
                G.orient(m) = r.orient_err_deg;  G.Onan(m) = isnan(r.orient_err_deg);
                G.Lerr(m) = r.L_obs_err_m;  G.Lrel(m) = r.L_obs_relerr;  G.Lnan(m) = isnan(r.L_obs_m);
                G.Nerr(m) = r.L_node_err_m;  G.Nrel(m) = r.L_node_relerr;
                G.Werr(m) = r.width_err_m;  G.Wnan(m) = isnan(r.width_m);
                G.Derr(m) = r.depth_err_m;  G.Dnan(m) = isnan(r.depth_m);
                G.ep1(m) = r.ep_err_A_m;  G.ep2(m) = r.ep_err_B_m;
                G.off(m) = r.axis_off_m;  G.off_out(m) = r.axis_off_outplane_m;
            end
        elseif r.matched
            G.Onan(m) = 1;  G.Lnan(m) = 1;  G.Wnan(m) = 1;  G.Dnan(m) = 1;
        end
    end
    r.match_any_member = NaN;  r.match_any_overlap = any_ov(m);               % [S5]
    if isfinite(any_row(m)), r.match_any_member = ids(any_row(m)); end
    mrows = [mrows; r]; %#ok<AGROW>
end
gm = match_iou >= opt.iou_tp;
R.n_geom = sum(gm);
R.n_orient_nan = sum(G.Onan(gm) == 1);
[R.orient_err_mean_deg, R.orient_err_median_deg, R.orient_err_max_deg] = mmm(G.orient(gm));
[R.len_obs_err_mean_m, R.len_obs_err_median_m] = mmm(G.Lerr(gm));
[R.len_obs_relerr_mean, R.len_obs_relerr_median] = mmm(G.Lrel(gm));
[R.len_obs_absrel_mean, R.len_obs_absrel_median, R.len_obs_absrel_max] = mmm(abs(G.Lrel(gm)));
R.n_len_obs_nan = sum(G.Lnan(gm) == 1);
R.n_len_node = sum(isfinite(G.Nrel(gm)));
[~, R.len_node_relerr_median] = mmm(G.Nrel(gm));
[R.len_node_absrel_mean, R.len_node_absrel_median, R.len_node_absrel_max] = mmm(abs(G.Nrel(gm)));
[R.width_err_mean_m, R.width_err_median_m] = mmm(G.Werr(gm));
[R.width_abs_mean_m, R.width_abs_median_m, R.width_abs_max_m] = mmm(abs(G.Werr(gm)));
R.n_width_nan = sum(G.Wnan(gm) == 1);
[R.depth_err_mean_m, R.depth_err_median_m] = mmm(G.Derr(gm));
[R.depth_abs_mean_m, R.depth_abs_median_m, R.depth_abs_max_m] = mmm(abs(G.Derr(gm)));
R.n_depth_nan = sum(G.Dnan(gm) == 1);
[R.ep_err_mean_m, R.ep_err_median_m] = mmm((G.ep1(gm) + G.ep2(gm)) / 2);
[~, ~, R.ep_err_max_m] = mmm([G.ep1(gm); G.ep2(gm)]);
[~, R.axis_off_median_m, R.axis_off_max_m] = mmm(G.off(gm));
[~, R.axis_off_out_median_m] = mmm(G.off_out(gm));

% overlay segments
matched_ids = ids(match_row(isfinite(match_row) & gm));
if D.geom_ok && ~isempty(MT)
    gv = @(c) [double(MT.([c '_x'])), double(MT.([c '_y'])), double(MT.([c '_z']))];
    A = gv('A');  B = gv('B');  mtid = double(MT.member_id);
    for q = 1:height(MT)
        j = find(ids == mtid(q), 1);
        if isempty(j), continue; end
        if ismember(mtid(q), matched_ids), c = 1; elseif truss(j), c = 2; elseif adjm(j), c = 3; else, c = 4; end
        seg(end + 1, :) = [A(q, :), B(q, :), c, mtid(q)]; %#ok<AGROW>
    end
end
own = nan(opt.n_true, 1);  own(gm) = ids(match_row(gm));                      % [S5] matched S4 member of each true member
ov = struct('seg', seg, 'matched_ids', matched_ids(:), 'own_member', own);
end

function R = blank_row(version)
% Every test_S4 metrics.csv column, in order (NaN = not computed).
f = {'runtime_s','runtime_meta_s','n_members','n_truss_members','n_adj_members','n_other_members','count_err', ...
     'assigned_frac','purity','n_straddle','coverage_min','coverage_mean','frag_max','seg_TP','seg_precision','seg_recall', ...
     'seg_F1','seg_TP_iou50','seg_precision_iou50','seg_recall_iou50','seg_F1_iou50','mIoU','wmIoU','n_geom', ...
     'orient_err_mean_deg','orient_err_median_deg','orient_err_max_deg','n_orient_nan', ...
     'len_obs_err_mean_m','len_obs_err_median_m','len_obs_relerr_mean','len_obs_relerr_median', ...
     'len_obs_absrel_mean','len_obs_absrel_median','len_obs_absrel_max','n_len_obs_nan', ...
     'n_len_node','len_node_relerr_median','len_node_absrel_mean','len_node_absrel_median','len_node_absrel_max', ...
     'width_err_mean_m','width_err_median_m','width_abs_mean_m','width_abs_median_m','width_abs_max_m','n_width_nan', ...
     'depth_err_mean_m','depth_err_median_m','depth_abs_mean_m','depth_abs_median_m','depth_abs_max_m','n_depth_nan', ...
     'ep_err_mean_m','ep_err_median_m','ep_err_max_m','axis_off_median_m','axis_off_max_m','axis_off_out_median_m', ...
     'adj_frac_truss_max','adj_grey_frac_max','clutter_in_members','patch_member_agree','n_patches_split', ...
     'n_nodes','n_edges','n_struct_pts','n_scored_pts','n_ambiguous_pts','jitter_sigma_m','truth_tol_m', ...
     'prod_untouched','resume_ok'};
R = struct('version', version, 'ran', false, 'error', '', 'contract_ok', false, 'contract_msg', '');
for k = 1:numel(f), R.(f{k}) = NaN; end
end

function [mn, md, mx] = mmm(x)
x = x(isfinite(x));
if isempty(x), mn = NaN;  md = NaN;  mx = NaN;
else, mn = mean(x);  md = median(x);  mx = max(x); end
end

function [p, r, f] = prf(tp, n_pred, n_true)
p = tp / max(n_pred, 1);  r = tp / max(n_true, 1);
if p + r > 0, f = 2 * p * r / (p + r); else, f = 0; end
if n_pred == 0, p = NaN; end
end

function v = safe_mean(x)
if isempty(x), v = NaN; else, v = mean(double(x)); end
end

%% ---- end to end ----------------------------------------------------------------------------

function row = score_e2e(row, craw, isdup, S1, S2, S3, S4, T, ov)
% Survival of the raw truss points (structure grey, not an exact duplicate).
    truss_raw = find(craw == 1 & ~isdup);
    N0 = numel(truss_raw);
    row.e2e_n_truss_raw = N0;
    if N0 == 0, return; end
    n = size(S1.pts_clean, 1);
    clean_of_raw = zeros(numel(craw), 1);  clean_of_raw(S1.raw_idx(:)) = (1:n)';
    ci = clean_of_raw(truss_raw);  ci = ci(ci > 0);
    isS = double(S2.label(:)) == 1;  pid = double(S3.patch_id(:));  mid = double(S4.member_id(:));
    row.e2e_frac_s1_kept = numel(ci) / N0;
    row.e2e_frac_s2_structure = sum(isS(ci)) / N0;
    row.e2e_frac_s3_patch = sum(isS(ci) & pid(ci) > 0) / N0;
    row.e2e_frac_s4_member = sum(isS(ci) & mid(ci) > 0) / N0;
    row.e2e_frac_matched_member = sum(isS(ci) & mid(ci) > 0 & ismember(mid(ci), ov.matched_ids)) / N0;
    tr = T.truth(ci);  ok = tr >= 1;
    own = false(numel(ci), 1);
    own(ok) = mid(ci(ok)) == ov.own_member(tr(ok)) & isS(ci(ok));
    row.e2e_frac_matched_own = sum(own) / N0;
end

%% ---- per true member table -------------------------------------------------------------------

function M = member_rows(mrows, ov, m3, G, info, MT) %#ok<INUSD>
    M = struct2table(mrows, 'AsArray', true);
    n = height(M);
    M.s3_coverage = m3.coverage;  M.s3_n_patches_majority = m3.n_patches_majority;  M.s3_best_iou = m3.best_iou;
    lead = table(repmat(string(info.dataset), n, 1), repmat(string(info.level), n, 1), repmat(info.jitter_sigma_m, n, 1), ...
                 repmat(info.dropout_frac, n, 1), 'VariableNames', {'dataset', 'level', 'jitter_sigma_m', 'dropout_frac'});
    first = {'version', 'member_id', 'name', 'kind'};
    rest = setdiff(M.Properties.VariableNames, first, 'stable');
    M = [lead, M(:, [first, rest])];
end

%% ========================================================================
%  LOCAL FUNCTIONS - TABLES
%  ========================================================================

function W = wide_table(DS)
    rows = cell(numel(DS), 1);
    for k = 1:numel(DS), rows{k} = [id_table(DS(k)), struct2table(DS(k).row, 'AsArray', true)]; end
    W = vertcat(rows{:});
end

function t = id_table(D)
    I = D.info;
    t = table(string(D.name), string(D.version), string(I.level), I.jitter_sigma_m, I.dropout_frac, double(D.has_truth), ...
              'VariableNames', {'dataset', 'version', 'level', 'jitter_sigma_m', 'dropout_frac', 'has_truth'});
    for c = budget_classes(), t.(['budget_' c{1}]) = I.budget.(c{1}); end
    t.origin_x_m = D.s4.origin(1);  t.origin_y_m = D.s4.origin(2);  t.origin_z_m = D.s4.origin(3);
end

function LT = long_table(D)
    f = fieldnames(D.row);  nf = numel(f);
    stage = strings(nf, 1);  metric = strings(nf, 1);  unit = strings(nf, 1);  val = nan(nf, 1);
    for k = 1:nf
        i = find(f{k} == '_', 1);
        stage(k) = f{k}(1:i - 1);  metric(k) = f{k}(i + 1:end);  val(k) = D.row.(f{k});  unit(k) = unit_of(f{k});
    end
    I = D.info;
    LT = table(repmat(string(D.name), nf, 1), repmat(string(D.version), nf, 1), repmat(string(I.level), nf, 1), ...
               repmat(I.jitter_sigma_m, nf, 1), repmat(I.dropout_frac, nf, 1), stage, metric, val, unit, ...
               'VariableNames', {'dataset', 'version', 'level', 'jitter_sigma_m', 'dropout_frac', 'stage', 'metric', 'value', 'unit'});
end

function u = unit_of(name)
    nm = regexprep(name, '^(s1|s2|s3|s4|e2e)_', '');
    if endsWith(nm, '_pct'), u = "%";
    elseif endsWith(nm, '_deg'), u = "deg";
    elseif endsWith(nm, '_pts_m2'), u = "pts/m^2";
    elseif endsWith(nm, '_m'), u = "m";
    elseif endsWith(nm, '_s'), u = "s";
    elseif startsWith(nm, 'n_') || contains(nm, '_n_') || any(strcmp(nm, {'seg_TP', 'seg_TP_iou50', 'count_err', 'frag_max'}))
        u = "count";
    elseif strcmp(nm, 'frag_mean'), u = "patches per member";
    elseif any(strcmp(nm, {'ground_detected', 'adjacent_separate'})), u = "flag (0/1)";
    elseif contains(nm, 'relerr') || contains(nm, 'absrel'), u = "ratio (err / true)";
    else, u = "fraction";
    end
end

function T7 = section7_tables(W)
    vn = W.Properties.VariableNames;
    id = {'dataset', 'version', 'level', 'jitter_sigma_m', 'dropout_frac', 'has_truth'};
    s1 = vn(startsWith(vn, 's1_'));  s2 = vn(startsWith(vn, 's2_'));  s3 = vn(startsWith(vn, 's3_'));
    s4 = vn(startsWith(vn, 's4_'));  e2e = vn(startsWith(vn, 'e2e_'));
    inst = strcat('s4_', {'n_members','n_truss_members','n_adj_members','n_other_members','count_err','assigned_frac','purity', ...
        'n_straddle','coverage_min','coverage_mean','frag_max','seg_TP','seg_precision','seg_recall','seg_F1','seg_TP_iou50', ...
        'seg_precision_iou50','seg_recall_iou50','seg_F1_iou50','mIoU','wmIoU','adj_frac_truss_max','adj_grey_frac_max', ...
        'clutter_in_members','patch_member_agree','n_patches_split','n_nodes','n_edges','n_struct_pts','n_scored_pts', ...
        'n_ambiguous_pts'});
    geom = [{'s4_n_geom'}, setdiff(s4, [inst, {'s4_n_geom'}], 'stable')];
    budget = vn(startsWith(vn, 'budget_'));
    T7 = {W(:, [id, budget, s1, s2]), W(:, [id, s3]), W(:, [id, inst]), W(:, [id, geom]), W(:, [id, e2e])};
end

function DT = degradation_table(W)
    cols = {'dataset', 'version', 'level', 'jitter_sigma_m', 'dropout_frac', ...
        's4_n_truss_members', 's4_n_adj_members', 's4_n_other_members', 's4_seg_F1', 's4_seg_F1_iou50', 's4_mIoU', 's4_wmIoU', ...
        's4_n_geom', 's4_orient_err_mean_deg', 's4_orient_err_median_deg', 's4_orient_err_max_deg', ...
        's4_len_obs_relerr_median', 's4_len_obs_absrel_median', 's4_len_obs_absrel_max', ...
        's4_n_len_node', 's4_len_node_relerr_median', 's4_len_node_absrel_median', ...
        's4_width_err_mean_m', 's4_width_err_median_m', 's4_width_abs_max_m', 's4_n_width_nan', ...
        's4_depth_err_mean_m', 's4_depth_err_median_m', 's4_depth_abs_max_m', 's4_n_depth_nan', ...
        's4_ep_err_median_m', 's4_ep_err_max_m', ...
        's2_ground_recall_tol', 's2_ground_precision_tol', 's2_ground_recall', 's2_ground_precision', 's2_struct_kept', ...
        's2_veg_removed', 's2_flyers_removed', 's2_ghost_removed', 's2_adjacent_separate', 's2_struct_F1', ...
        's1_removed_frac_structure', 's3_purity', 's3_coverage_min', ...
        'e2e_frac_s1_kept', 'e2e_frac_s2_structure', 'e2e_frac_s3_patch', 'e2e_frac_s4_member', 'e2e_frac_matched_member'};
    DT = W(W.has_truth == 1, cols);
    DT = sortrows(DT, 'jitter_sigma_m');
end

function print_summary(DS)
    fprintf('\n===== S5 RAW ERRORS (no pass/fail) =====\n');
    fprintf('%-38s %6s %6s %5s %7s %7s %8s %8s %8s %8s %8s\n', 'dataset', 'jit mm', 'F1_50', 'truss', 'n_geom', 'ori med', ...
            '|L| med', 'ep med m', 'w med mm', 'd med mm', 'gnd R_t');
    for k = 1:numel(DS)
        r = DS(k).row;
        fprintf('%-38s %6.1f %6.3f %5g %7g %7.2f %8.4f %8.3f %8.1f %8.1f %8.3f\n', DS(k).name, 1000 * DS(k).info.jitter_sigma_m, ...
                r.s4_seg_F1_iou50, r.s4_n_truss_members, r.s4_n_geom, r.s4_orient_err_median_deg, r.s4_len_obs_absrel_median, ...
                r.s4_ep_err_median_m, 1000 * r.s4_width_err_median_m, 1000 * r.s4_depth_err_median_m, r.s2_ground_recall_tol);
    end
end

%% ========================================================================
%  LOCAL FUNCTIONS - DXF R12 (write, re-read, check)
%  ========================================================================

function info = write_dxf(fpath, D, opt)
% ASCII DXF R12: one LINE per member axis A_geo -> B_geo on S4_AXES_C<cluster>,
% TEXT labels, POINT per node on S4_NODES, truth axes on GT_AXES.  No colour input.
    MT = D.s4.MT;  org = D.s4.origin;  gtol = opt.geo_tol;
    g = @(c) [double(MT.([c '_x'])), double(MT.([c '_y'])), double(MT.([c '_z']))];
    Ag = g('A_geo');  Bg = g('B_geo');
    dev0 = max([0; max(abs([Ag - (g('A') + org), Bg - (g('B') + org)]), [], 2)]);
    if dev0 > gtol, error('S5_Verify: %s: A_geo / B_geo differ from A / B + origin by %.3g m before the DXF write.', D.name, dev0); end
    cid = double(MT.cluster_id);  mid = double(MT.member_id);  Lo = double(MT.L_obs_m);
    clus = unique(cid)';
    nodes_geo = D.s4.nodes(:, 2:4) + org;
    with_gt = D.has_truth && opt.dxf_truth;
    % layers and ACI colours (display only; [v1.1] distinct for up to 252 clusters, see layer_aci)
    lay = [{'0'}, arrayfun(@(c) sprintf('S4_AXES_C%d', c), clus, 'UniformOutput', false), {'S4_NODES'}];
    col = [7, layer_aci(numel(clus)), 1];
    if with_gt, lay{end + 1} = 'GT_AXES';  col(end + 1) = 8; end
    % text plane = structure plane (OCS by the DXF arbitrary-axis algorithm).  [v1.1] Nw = the
    % extrusion exactly as written (%.6f); N, Ax, Ay = the OCS a reader rebuilds from Nw.
    [N, Ax, Ay, Nw] = text_frame(D.s4.normal);
    th = opt.dxf_text_sgrid * D.s4.s_grid;
    % extents (georeferenced)
    E = [Ag; Bg; nodes_geo];
    if with_gt, E = [E; D.truth.A_geo; D.truth.B_geo]; end
    if isempty(E), E = org; end
    emin = min(E, [], 1);  emax = max(E, [], 1);

    L = {};
    put = @(code, val) {sprintf('%3d', code), val};
    rf = @(x) sprintf('%.6f', x);
    L = [L, put(999, sprintf('S5_Verify DXF R12 wireframe - dataset %s', D.name))];
    L = [L, put(999, sprintf('S4_MemberModel v%s run %s', D.s4.version, D.s4.run_date))];
    L = [L, put(999, sprintf('origin (S1) %.3f %.3f %.3f added to every coordinate (georeferenced)', org))];
    L = [L, put(999, 'units metres'), put(999, 'CRS = that of the input export')];
    L = [L, put(999, 'LINE = member axis between trimmed endpoints A -> B (S4 member_table A_geo / B_geo)')];
    L = [L, put(999, 'layers: S4_AXES_C<k> = members of S2 cluster k | S4_NODES = member graph nodes | GT_AXES = truth axes (synthetic only)')];
    % HEADER
    L = [L, put(0, 'SECTION'), put(2, 'HEADER'), put(9, '$ACADVER'), put(1, 'AC1009'), ...
         put(9, '$INSBASE'), put(10, rf(0)), put(20, rf(0)), put(30, rf(0)), ...
         put(9, '$EXTMIN'), put(10, rf(emin(1))), put(20, rf(emin(2))), put(30, rf(emin(3))), ...
         put(9, '$EXTMAX'), put(10, rf(emax(1))), put(20, rf(emax(2))), put(30, rf(emax(3))), put(0, 'ENDSEC')];
    % TABLES
    L = [L, put(0, 'SECTION'), put(2, 'TABLES'), put(0, 'TABLE'), put(2, 'LTYPE'), put(70, '1'), ...
         put(0, 'LTYPE'), put(2, 'CONTINUOUS'), put(70, '0'), put(3, 'Solid line'), put(72, '65'), put(73, '0'), put(40, rf(0)), ...
         put(0, 'ENDTAB'), put(0, 'TABLE'), put(2, 'LAYER'), put(70, sprintf('%d', numel(lay)))];
    for i = 1:numel(lay)
        L = [L, put(0, 'LAYER'), put(2, lay{i}), put(70, '0'), put(62, sprintf('%d', col(i))), put(6, 'CONTINUOUS')]; %#ok<AGROW>
    end
    L = [L, put(0, 'ENDTAB'), put(0, 'ENDSEC')];
    % ENTITIES
    L = [L, put(0, 'SECTION'), put(2, 'ENTITIES')];
    for j = 1:height(MT)
        ly = sprintf('S4_AXES_C%d', cid(j));
        L = [L, put(0, 'LINE'), put(8, ly), put(10, rf(Ag(j, 1))), put(20, rf(Ag(j, 2))), put(30, rf(Ag(j, 3))), ...
             put(11, rf(Bg(j, 1))), put(21, rf(Bg(j, 2))), put(31, rf(Bg(j, 3)))]; %#ok<AGROW>
    end
    for j = 1:height(MT)
        L = [L, text_ent(sprintf('S4_AXES_C%d', cid(j)), (Ag(j, :) + Bg(j, :)) / 2, sprintf('M%d L=%.3f m', mid(j), Lo(j)), th, N, Ax, Ay, Nw, put, rf)]; %#ok<AGROW>
    end
    for q = 1:size(nodes_geo, 1)
        L = [L, put(0, 'POINT'), put(8, 'S4_NODES'), put(10, rf(nodes_geo(q, 1))), put(20, rf(nodes_geo(q, 2))), put(30, rf(nodes_geo(q, 3)))]; %#ok<AGROW>
    end
    if with_gt
        for m = 1:size(D.truth.A_geo, 1)
            a = D.truth.A_geo(m, :);  b = D.truth.B_geo(m, :);
            L = [L, put(0, 'LINE'), put(8, 'GT_AXES'), put(10, rf(a(1))), put(20, rf(a(2))), put(30, rf(a(3))), ...
                 put(11, rf(b(1))), put(21, rf(b(2))), put(31, rf(b(3)))]; %#ok<AGROW>
            L = [L, text_ent('GT_AXES', (a + b) / 2, sprintf('GT%d %s', m, D.truth.names{m}), th, N, Ax, Ay, Nw, put, rf)]; %#ok<AGROW>
        end
    end
    L = [L, put(0, 'ENDSEC'), put(0, 'EOF')];
    fid = fopen(fpath, 'w');
    if fid < 0, error('S5_Verify: cannot write %s', fpath); end
    fprintf(fid, '%s\r\n', L{:});
    fclose(fid);
    info = check_dxf(fpath, D, opt, N);
end

function c = text_ent(layer, pw, str, th, N, Ax, Ay, Nw, put, rf)
% TEXT in the structure plane: insertion point in OCS coordinates (arbitrary-axis algorithm).
% [v1.1] Groups 210/220/230 carry Nw, the %.6f extrusion from which N, Ax, Ay were built, so a
% reader that rebuilds the OCS from the file lands on pw (<= 1e-6 m; the v1.0 file wrote the
% unquantised-frame OCS values, which a reader put 1.2-2.0 m away at 4e6 m coordinates).
    po = [pw * Ax', pw * Ay', pw * N'];
    c = [put(0, 'TEXT'), put(8, layer), put(10, rf(po(1))), put(20, rf(po(2))), put(30, rf(po(3))), put(40, rf(th)), ...
         put(1, str), put(210, rf(Nw(1))), put(220, rf(Nw(2))), put(230, rf(Nw(3)))];
end

function [N, Ax, Ay, Nw] = text_frame(nrm)
% DXF arbitrary-axis algorithm for extrusion N; N's sign is chosen so that text reads
% towards +X (or +Y) in a front view of the structure plane.  [v1.1] The extrusion is
% quantised to the digits written to the file (Nw = %.6f of N) and the OCS (N = Nw / |Nw|,
% Ax, Ay) is built from Nw, exactly as a DXF reader rebuilds it; at georeferenced
% magnitudes (OCS Z ~ 4e6 m) a 5e-7 difference in N moves the text by metres.
    N = nrm(:)';
    if isempty(N) || ~all(isfinite(N)) || norm(N) < 0.5, N = [0 0 1]; end
    N = N / norm(N);
    for pass = 1:2
        Nw = str2double(compose('%.6f', N));
        [Ax, Ay, Nn] = arb_axis(Nw);
        [~, k] = max(abs(Ax(1:2)));
        if Ax(k) < 0 && pass == 1, N = -N; else, break; end
    end
    N = Nn;
end

function [Ax, Ay, N] = arb_axis(ext)
% DXF arbitrary-axis algorithm: OCS X / Y axes of the extrusion direction ext (normalised here).
    N = ext(:)' / norm(ext);
    if abs(N(1)) < 1/64 && abs(N(2)) < 1/64, Ax = cross([0 1 0], N); else, Ax = cross([0 0 1], N); end
    Ax = Ax / norm(Ax);
    Ay = cross(N, Ax);  Ay = Ay / norm(Ay);
end

function col = layer_aci(n)
% [v1.1] n distinct ACI colours for the S4_AXES_C<k> layers (display only).  ACI 1, 7 and 8 are
% reserved (S4_NODES, layer 0, GT_AXES).  The first ten keep the v1.0 order, then ACI 10:10:250,
% then every other value 2..255: 252 distinct colours.  Beyond 252 clusters ACI has no free
% colour left: the list repeats and a warning says so (v1.0 repeated after 10 clusters).
    seq = unique([5 3 6 4 30 140 200 40 90 170, 10:10:250, 2:255], 'stable');
    seq = seq(~ismember(seq, [1 7 8]));
    if n > numel(seq)
        warning('S5_Verify:aci', '%d S2 clusters carry members but ACI has %d free colours: DXF layer colours repeat after %d.', ...
                n, numel(seq), numel(seq));
    end
    col = seq(mod(0:n - 1, numel(seq)) + 1);
end

function info = check_dxf(fpath, D, opt, N)
% Re-read the DXF just written and check it against the member table, the nodes and the truth.
    X = parse_dxf(fpath);
    MT = D.s4.MT;  org = D.s4.origin;
    if ~strcmp(X.acadver, 'AC1009'), error('S5_Verify: %s: $ACADVER is "%s", not AC1009.', fpath, X.acadver); end
    if ~X.balanced || ~X.eof_last || ~X.crlf, error('S5_Verify: %s: sections unbalanced / no EOF / not CRLF.', fpath); end
    ty = {X.ents.type};  ly = {X.ents.layer};
    isL = strcmp(ty, 'LINE');
    clus = unique(double(MT.cluster_id))';
    per = {};
    for c = clus
        nl = sum(isL & strcmp(ly, sprintf('S4_AXES_C%d', c)));
        nm = sum(double(MT.cluster_id) == c);
        if nl ~= nm, error('S5_Verify: %s: layer S4_AXES_C%d has %d LINE, cluster %d has %d members.', fpath, c, nl, c, nm); end
        per{end + 1} = sprintf('C%d:%d', c, nl); %#ok<AGROW>
    end
    iax = find(isL & startsWith(ly, 'S4_AXES_C'));
    Ag = [MT.A_geo_x MT.A_geo_y MT.A_geo_z];  Bg = [MT.B_geo_x MT.B_geo_y MT.B_geo_z];
    if numel(iax) ~= height(MT), error('S5_Verify: %s: %d axis LINE for %d members.', fpath, numel(iax), height(MT)); end
    dl = 0;
    for j = 1:numel(iax)
        e = X.ents(iax(j));
        dl = max([dl, max(abs(e.p10 - Ag(j, :))), max(abs(e.p11 - Bg(j, :)))]);
    end
    ipt = find(strcmp(ty, 'POINT') & strcmp(ly, 'S4_NODES'));
    ng = D.s4.nodes(:, 2:4) + org;
    if numel(ipt) ~= size(ng, 1), error('S5_Verify: %s: %d POINT for %d nodes.', fpath, numel(ipt), size(ng, 1)); end
    dp = 0;
    for q = 1:numel(ipt), dp = max(dp, max(abs(X.ents(ipt(q)).p10 - ng(q, :)))); end
    igt = find(isL & strcmp(ly, 'GT_AXES'));
    if D.has_truth && opt.dxf_truth
        if numel(igt) ~= size(D.truth.A_geo, 1), error('S5_Verify: %s: %d GT LINE for %d truth members.', fpath, numel(igt), size(D.truth.A_geo, 1)); end
        for m = 1:numel(igt)
            e = X.ents(igt(m));
            dl = max([dl, max(abs(e.p10 - D.truth.A_geo(m, :))), max(abs(e.p11 - D.truth.B_geo(m, :)))]);
        end
    elseif ~isempty(igt)
        error('S5_Verify: %s: GT_AXES written without truth.', fpath);
    end
    % TEXT: back to WCS with the OCS rebuilt from the extrusion AS PARSED FROM THE FILE
    % ([v1.1]; v1.0 used the in-memory frame and so never saw the file's metres-off labels),
    % = the axis midpoint (member TEXT) / the GT line midpoint (GT TEXT); label = id and L_obs
    itx = find(strcmp(ty, 'TEXT') & startsWith(ly, 'S4_AXES_C'));
    if numel(itx) ~= height(MT), error('S5_Verify: %s: %d member TEXT for %d members.', fpath, numel(itx), height(MT)); end
    dt = 0;
    for j = 1:numel(itx)
        e = X.ents(itx(j));
        [Ax2, Ay2, N2] = arb_axis(e.ext);
        pw = e.p10(1) * Ax2 + e.p10(2) * Ay2 + e.p10(3) * N2;
        dt = max(dt, norm(pw - (Ag(j, :) + Bg(j, :)) / 2));
        tok = regexp(e.text, '^M(\d+) L=([-\d.]+) m$', 'tokens', 'once');
        if isempty(tok) || str2double(tok{1}) ~= MT.member_id(j) || abs(str2double(tok{2}) - MT.L_obs_m(j)) > 5e-4 + 1e-12
            error('S5_Verify: %s: TEXT "%s" does not match member %d (L_obs %.4f m).', fpath, e.text, MT.member_id(j), MT.L_obs_m(j));
        end
        if norm(N2 - N) > 1e-9, error('S5_Verify: %s: TEXT extrusion in the file differs from the structure-plane normal.', fpath); end
    end
    itg = find(strcmp(ty, 'TEXT') & strcmp(ly, 'GT_AXES'));
    if numel(itg) ~= numel(igt), error('S5_Verify: %s: %d GT TEXT for %d GT LINE.', fpath, numel(itg), numel(igt)); end
    for m = 1:numel(itg)                                   % GT TEXT m = truth member m (written in order)
        e = X.ents(itg(m));
        [Ax2, Ay2, N2] = arb_axis(e.ext);
        dt = max(dt, norm(e.p10(1) * Ax2 + e.p10(2) * Ay2 + e.p10(3) * N2 - (D.truth.A_geo(m, :) + D.truth.B_geo(m, :)) / 2));
    end
    % LAYER table: every entity layer declared; distinct colours (layer_aci)
    if ~all(ismember(unique(ly), {X.layers.name})), error('S5_Verify: %s: an entity layer is missing from the LAYER table.', fpath); end
    lc = [X.layers.color];
    if numel(unique(lc)) ~= numel(lc) && numel(clus) <= 252, error('S5_Verify: %s: two layers share an ACI colour.', fpath); end
    if dl > opt.geo_tol || dp > opt.geo_tol
        error('S5_Verify: %s: DXF round trip deviates by %.3g m (lines) / %.3g m (points) > %.0e m.', fpath, dl, dp, opt.geo_tol);
    end
    % [v1.1] %.6f rounding of the three OCS values bounds the TEXT round trip by sqrt(3) x 5e-7 m < GEO_TOL_M
    if dt > opt.geo_tol, error('S5_Verify: %s: TEXT insertion round trip (OCS rebuilt from the file) %.3g m > %.0e m.', fpath, dt, opt.geo_tol); end
    info = struct('n_lines', numel(iax), 'n_points', numel(ipt), 'n_gt', numel(igt), 'n_text', sum(strcmp(ty, 'TEXT')), ...
                  'per_layer', strjoin(per, ' '), 'dev_line_m', dl, 'dev_point_m', dp, 'dev_text_m', dt, 'ok', true);
end

function X = parse_dxf(fpath)
% Minimal ASCII DXF reader: group-code / value pairs, sections, entities (LINE, POINT, TEXT).
    txt = fileread(fpath);
    X.crlf = ~isempty(txt) && ~any(regexp(txt, '(?<!\r)\n')) && endsWith(txt, sprintf('\r\n'));
    ln = strsplit(txt, sprintf('\r\n'));
    if ~isempty(ln) && isempty(ln{end}), ln(end) = []; end
    if mod(numel(ln), 2) ~= 0, error('S5_Verify: %s: odd number of lines (group code without value).', fpath); end
    code = str2double(strtrim(ln(1:2:end)));  val = strtrim(ln(2:2:end));
    if any(isnan(code)), error('S5_Verify: %s: non-numeric group code.', fpath); end
    X.acadver = '';
    k = find(code == 9 & strcmp(val, '$ACADVER'), 1);
    if ~isempty(k) && k < numel(code) && code(k + 1) == 1, X.acadver = val{k + 1}; end
    depth = 0;  ok = true;  sec = '';
    ents = struct('type', {}, 'layer', {}, 'p10', {}, 'p11', {}, 'text', {}, 'ext', {});
    lays = struct('name', {}, 'color', {});
    i = 1;
    while i <= numel(code)
        if code(i) == 0 && strcmp(sec, 'TABLES') && strcmp(val{i}, 'LAYER')          % [v1.1] LAYER table entry
            j = i + 1;  e = struct('name', '', 'color', NaN);
            while j <= numel(code) && code(j) ~= 0
                if code(j) == 2, e.name = val{j}; elseif code(j) == 62, e.color = str2double(val{j}); end
                j = j + 1;
            end
            lays(end + 1) = e; %#ok<AGROW>
            i = j;  continue
        end
        if code(i) == 0 && strcmp(val{i}, 'SECTION')
            depth = depth + 1;  ok = ok && depth == 1;
            if i < numel(code) && code(i + 1) == 2, sec = val{i + 1}; end
            i = i + 1;  continue
        end
        if code(i) == 0 && strcmp(val{i}, 'ENDSEC'), depth = depth - 1;  ok = ok && depth == 0;  sec = '';  i = i + 1;  continue; end
        if code(i) == 0 && strcmp(sec, 'ENTITIES') && any(strcmp(val{i}, {'LINE', 'POINT', 'TEXT'}))
            e = struct('type', val{i}, 'layer', '', 'p10', nan(1, 3), 'p11', nan(1, 3), 'text', '', 'ext', [0 0 1]);
            j = i + 1;
            while j <= numel(code) && code(j) ~= 0
                v = val{j};
                switch code(j)
                    case 8, e.layer = v;
                    case 10, e.p10(1) = str2double(v);
                    case 20, e.p10(2) = str2double(v);
                    case 30, e.p10(3) = str2double(v);
                    case 11, e.p11(1) = str2double(v);
                    case 21, e.p11(2) = str2double(v);
                    case 31, e.p11(3) = str2double(v);
                    case 1, e.text = v;
                    case 210, e.ext(1) = str2double(v);
                    case 220, e.ext(2) = str2double(v);
                    case 230, e.ext(3) = str2double(v);
                end
                j = j + 1;
            end
            ents(end + 1) = e; %#ok<AGROW>
            i = j;  continue
        end
        i = i + 1;
    end
    X.balanced = ok && depth == 0;
    X.eof_last = numel(code) >= 1 && code(end) == 0 && strcmp(val{end}, 'EOF');
    X.ents = ents;  X.layers = lays;
end

%% ========================================================================
%  LOCAL FUNCTIONS - FIGURES (no pass/fail, no target lines, no shading)
%  ========================================================================

function nrm = structure_normal(P, cid)
% Plane normal of the largest S2 structure cluster (smallest PCA axis), front-view frame.
    nrm = [0 1 0];
    if isempty(P), return; end
    u = unique(cid(cid > 0));
    if isempty(u), X = P; else, cnt = arrayfun(@(c) sum(cid == c), u); X = P(cid == u(find(cnt == max(cnt), 1)), :); end
    if size(X, 1) < 3, return; end
    [~, ~, V] = svd(X - mean(X, 1), 0);
    nrm = V(:, 3)';
end

function [e1, e2] = front_basis(ns)
% In-plane axes of the structure plane: e1 horizontal, e2 "up" (S3 / S4).
    ns = ns(:)' / norm(ns);
    e1 = cross([0 0 1], ns);
    if norm(e1) < 0.3, e1 = cross([0 1 0], ns); end
    e1 = e1 / norm(e1);
    [~, k] = max(abs(e1));  if e1(k) < 0, e1 = -e1; end
    e2 = cross(ns, e1);  e2 = e2 / norm(e2);
    if e2(3) < 0, e2 = -e2; end
end

function f = new_fig(w_in, h_in)
% Report figure sized in INCHES at the report text width ([v1.1]; v1.0 drew 14-20 in wide
% figures whose 7-9 pt text shrank to 2-3 pt on a 6.5 in page).  Text sizes are then the
% printed sizes: ticks 8 pt, labels 8.8 pt, legends 8 pt, panel titles 9 pt, figure titles 10 pt.
    f = figure('Visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0.5 0.5 w_in h_in]);
    theme(f, 'light');
end

function f = qa_fig(w, h)
% QA figure (screen check, not a report figure): pixel size as in v1.0.
    f = figure('Visible', 'off', 'Color', 'w', 'Position', [40 40 w h]);
    theme(f, 'light');
end

function style_ax(ax)
    grid(ax, 'on');  box(ax, 'on');
    set(ax, 'Color', 'w', 'XColor', 'k', 'YColor', 'k', 'FontSize', 8);
end

function draw_overlay(ax, D, big)
% Front view: structure points (light grey), true centre lines (black dashed), S4
% axes A-B coloured by match class (blue matched IoU >= 0.5, orange other truss,
% green adjacent, grey other / not scored), member ids.
    cols = [0.12 0.47 0.71; 1.00 0.50 0.05; 0.17 0.63 0.17; 0.45 0.45 0.45; 0.45 0.45 0.45];
    [e1, e2] = front_basis(D.s4.normal);
    P = D.s4.P;
    if isempty(P), o = [0 0 0]; else, o = mean(P, 1); end
    pr = @(X) (X - o) * [e1' e2'];
    hold(ax, 'on');
    if ~isempty(P), xy = pr(P); scatter(ax, xy(:, 1), xy(:, 2), 1, [0.85 0.85 0.85], 'filled', 'HandleVisibility', 'off'); end
    h = gobjects(0);  lg = {};
    if D.has_truth
        for m = 1:size(D.truth.A, 1)
            a = pr(D.truth.A(m, :));  b = pr(D.truth.B(m, :));
            hh = plot(ax, [a(1) b(1)], [a(2) b(2)], 'k--', 'LineWidth', 1.1);
            if m == 1, h(end + 1) = hh; lg{end + 1} = 'truth axis'; end %#ok<AGROW>
            if big, text(ax, (a(1) + b(1)) / 2, (a(2) + b(2)) / 2, ['  ' strrep(D.truth.names{m}, '_', '\_')], 'FontSize', 6, 'Color', [0.3 0.3 0.3]); end
        end
    end
    names = {'S4 matched (IoU \geq 0.5)', 'S4 other truss', 'S4 adjacent', 'S4 other', 'S4 axis (no truth)'};
    seen = false(1, 5);
    for q = 1:size(D.s4.seg, 1)
        s = D.s4.seg(q, :);  c = s(7);
        a = pr(s([1 2 3]));  b = pr(s([4 5 6]));      % segment A, B
        hh = plot(ax, [a(1) b(1)], [a(2) b(2)], '-', 'Color', cols(c, :), 'LineWidth', 1.8);
        plot(ax, [a(1) b(1)], [a(2) b(2)], 'o', 'Color', cols(c, :), 'MarkerSize', 3, 'HandleVisibility', 'off');
        if ~seen(c), h(end + 1) = hh; lg{end + 1} = names{c}; seen(c) = true; end %#ok<AGROW>
        if big, text(ax, (a(1) + b(1)) / 2, (a(2) + b(2)) / 2, sprintf('%d', s(8)), 'FontSize', 7, 'Color', cols(c, :) * 0.7, 'FontWeight', 'bold'); end
    end
    axis(ax, 'equal');  style_ax(ax);
    xlabel(ax, 'along structure (m, local)');  ylabel(ax, 'up (m, local)');
    if big && ~isempty(h), legend(ax, h, lg, 'Location', 'southoutside', 'Orientation', 'horizontal', 'FontSize', 7, 'TextColor', 'k', 'Color', 'w'); end
end

function save_dataset_qa(D, dxi, fpath, opt)
    f = qa_fig(1800, 1050);
    tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    r = D.row;
    if D.has_truth
        ttl = sprintf('S5 verify - %s  (%s: jitter %.0f mm, dropout %.0f %%)  |  raw errors, no pass/fail', D.name, D.info.level, ...
                      1000 * D.info.jitter_sigma_m, 100 * D.info.dropout_frac);
    else
        ttl = sprintf('S5 verify - %s  (NO ground truth: DXF only, scores NaN)', D.name);
    end
    title(tl, strrep(ttl, '_', '\_'), 'FontWeight', 'bold', 'FontSize', 12);
    ax = nexttile(tl, [1 2]);
    draw_overlay(ax, D, true);
    if D.has_truth
        title(ax, sprintf('Truth axes (dashed) vs S4 axes: %d members (truss %g, adjacent %g, other %g) | TP_{IoU50} %g / 9 | F1 %.3f (any) / %.3f (IoU 0.5)', ...
              height(D.s4.MT), r.s4_n_truss_members, r.s4_n_adj_members, r.s4_n_other_members, r.s4_seg_TP_iou50, r.s4_seg_F1, r.s4_seg_F1_iou50), 'FontSize', 9);
    else
        title(ax, sprintf('S4 axes (%d members); no truth to compare', height(D.s4.MT)), 'FontSize', 9);
    end
    ax = nexttile(tl);
    if D.has_truth
        M = D.members;  x = (1:height(M))';
        nmx = member_labels(M);
        yyaxis(ax, 'left');
        b = bar(ax, x, [M.ep_err_A_m, M.ep_err_B_m], 'grouped');
        b(1).FaceColor = [0.12 0.47 0.71];  b(2).FaceColor = [0.55 0.75 0.9];
        ylabel(ax, 'endpoint error (m)');
        yyaxis(ax, 'right');
        plot(ax, x, M.orient_err_deg, 'kd', 'MarkerFaceColor', [0.85 0.37 0.01], 'MarkerSize', 6);
        ylabel(ax, 'orientation error (deg)');
        set(ax, 'XTick', x, 'XTickLabel', nmx, 'XTickLabelRotation', 30);
        legend(ax, {'end A', 'end B', 'orientation'}, 'Location', 'northwest', 'FontSize', 7, 'TextColor', 'k', 'Color', 'w');
        title(ax, {sprintf('Per true member, paired S4 member (IoU > 0); * = IoU < 0.5, not in the statistics (n_{geom} = %g of 9)', r.s4_n_geom), ...
              sprintf('endpoint median %.3f m, orientation median %.2f deg (IoU \\geq 0.5 set)', r.s4_ep_err_median_m, r.s4_orient_err_median_deg)}, 'FontSize', 8);
    else
        text(ax, 0.5, 0.5, 'no ground truth', 'HorizontalAlignment', 'center', 'FontSize', 12);  axis(ax, 'off');
    end
    style_ax(ax);
    ax = nexttile(tl);
    if D.has_truth
        M = D.members;  x = (1:height(M))';
        yyaxis(ax, 'left');
        b = bar(ax, x, 1000 * [M.width_err_m, M.depth_err_m], 'grouped');
        b(1).FaceColor = [0.12 0.47 0.71];  b(2).FaceColor = [0.85 0.37 0.01];
        ylabel(ax, 'width / depth signed error (mm)');
        yyaxis(ax, 'right');
        plot(ax, x, 100 * M.L_obs_relerr, 'ks', 'MarkerFaceColor', [0.5 0.5 0.5], 'MarkerSize', 6);
        ylabel(ax, 'L_{obs} signed error (% of true length)');
        set(ax, 'XTick', x, 'XTickLabel', member_labels(M), 'XTickLabelRotation', 30);
        legend(ax, {sprintf('width (NaN %g in n_{geom})', r.s4_n_width_nan), sprintf('depth (NaN %g)', r.s4_n_depth_nan), 'L_{obs}'}, ...
               'Location', 'northwest', 'FontSize', 7, 'TextColor', 'k', 'Color', 'w');
        wf = [r.e2e_frac_s1_kept, r.e2e_frac_s2_structure, r.e2e_frac_s3_patch, r.e2e_frac_s4_member, r.e2e_frac_matched_member];
        title(ax, {'Signed width / depth / length error per true member (estimate - true)', ...
              sprintf('truss-point survival: S1 %.3f > S2 %.3f > S3 %.3f > S4 %.3f > matched %.3f | DXF %d LINE, round trip %.1e m', ...
              wf, dxi.n_lines, dxi.dev_line_m)}, 'FontSize', 8);
    else
        text(ax, 0.5, 0.5, sprintf('DXF: %d LINE (%s), %d POINT, round trip %.1e m', dxi.n_lines, dxi.per_layer, dxi.n_points, dxi.dev_line_m), ...
             'HorizontalAlignment', 'center', 'FontSize', 10);  axis(ax, 'off');
    end
    style_ax(ax);
    exportgraphics(f, fpath, 'Resolution', opt.dpi);
    close(f);
    fprintf('Saved -> %s\n', fpath);
end

function s = tex_esc(s)
% [v1.1] Escape '_' for text drawn with the TeX interpreter (dataset / version names).
    s = strrep(char(s), '_', '\_');
end

function c = member_labels(M)
    c = strrep(cellstr(M.name), '_', '\_');
    for i = 1:numel(c), if M.matched(i) ~= 1, c{i} = [c{i} ' *']; end, end
end

function [x, lab, k, short, key] = level_axis(W)
% Truth datasets sorted by jitter: x = jitter sigma (mm), label "V3, 12 mm / 12 %" stacked on
% three lines ([v1.1]: unrotated labels that fit between V1 and V2 in a full-width panel).
% short = "V3" for the half-width panels of a grid, whose figure carries key, the
% "V3 12 mm / 12 %" list, as one shared x label (level_key).
    k = find(W.has_truth == 1);
    [~, o] = sort(W.jitter_sigma_m(k));  k = k(o);
    x = 1000 * W.jitter_sigma_m(k);
    lab = cell(numel(k), 1);  short = lab;  kv = lab;
    for i = 1:numel(k)
        v = regexp(char(W.version(k(i))), '^V\d+', 'match', 'once');
        j = round(1000 * W.jitter_sigma_m(k(i)), 3);  d = round(100 * W.dropout_frac(k(i)), 3);
        lab{i} = sprintf('%s,\\newline%g mm /\\newline%g %%', v, j, d);
        short{i} = v;  kv{i} = sprintf('%s %g mm / %g %%', v, j, d);
    end
    key = strjoin(kv, ',   ');
end

function level_ticks(ax, x, lab, xl)
    if isempty(x), return; end
    if nargin < 4, xl = 'degradation level: V, jitter \sigma / dropout (placed at \sigma, mm)'; end
    [xs, iu] = unique(x);
    set(ax, 'XTick', xs, 'XTickLabel', lab(iu), 'XTickLabelRotation', 0, 'TickLabelInterpreter', 'tex');
    pad = max(1, 0.05 * (max(x) - min(x)));
    xlim(ax, [min(x) - pad, max(x) + pad]);
    xlabel(ax, xl);
end

function level_key(tl, key)
% Shared x label of a grid figure: what V1..V5 stand for (jitter sigma / dropout from the CSV).
    xlabel(tl, {'degradation level V, placed at its jitter \sigma (mm):', key}, 'FontSize', 9);
end

function lg = lines_plot(ax, x, Y, names, mk, loc)
    hold(ax, 'on');
    cols = palette10(size(Y, 2));
    if nargin < 5 || isempty(mk), mk = repmat({'o-'}, 1, size(Y, 2)); end
    if nargin < 6, loc = 'best'; end
    for j = 1:size(Y, 2)
        plot(ax, x, Y(:, j), mk{j}, 'Color', cols(j, :), 'MarkerFaceColor', cols(j, :), 'LineWidth', 1.2, 'MarkerSize', 4.5);
    end
    ylim(ax, 'padded');                                        % [v1.1] markers at 0 / 1 not cut by the frame
    if any(contains(names, '\')), itp = 'tex'; else, itp = 'none'; end
    lg = legend(ax, names, 'Location', loc, 'FontSize', 8, 'TextColor', 'k', 'Color', 'w', 'Interpreter', itp);
end

function cols = palette10(n)
% Ten distinguishable line colours (cycled beyond ten).
    base = [0.12 0.47 0.71; 0.85 0.37 0.01; 0.17 0.63 0.17; 0.84 0.15 0.16; 0.58 0.40 0.74; ...
            0.55 0.34 0.29; 0.89 0.47 0.76; 0.30 0.30 0.30; 0.74 0.74 0.13; 0.09 0.75 0.81];
    cols = base(mod(0:max(n, 1) - 1, 10) + 1, :);
end

function out(f, fpath, opt, dpi, ctype)
    if nargin < 5, ctype = 'vector'; end
    exportgraphics(f, [fpath '.png'], 'Resolution', dpi);
    if opt.save_pdf, exportgraphics(f, [fpath '.pdf'], 'ContentType', ctype); end
    close(f);
    fprintf('Saved -> %s.png\n', fpath);
end


function tags = dist_tags(W)
    vn = W.Properties.VariableNames;
    t = regexp(vn, '^s2_struct_F1_(d\w+sg)$', 'tokens', 'once');
    tags = [t{~cellfun(@isempty, t)}];
end

function lab2 = with_n(lab, n, nnan)
% Tick labels with the n behind each statistic ("V5, 35 mm / 35 %" + "n=8, NaN 3").
    lab2 = lab;
    for i = 1:numel(lab)
        if nargin > 2 && nnan(i) > 0, lab2{i} = sprintf('%s\\newlinen=%g, NaN %g', lab{i}, n(i), nnan(i));
        else, lab2{i} = sprintf('%s\\newlinen=%g', lab{i}, n(i)); end
    end
end

function save_section7_figures(DS, W, od, opt)
% Section-7 figures at the report width ([v1.1]: 7.0 in wide, full-width panels stacked in one
% column (a 2-column grid for 7.5 and 7.7), text 8-10 pt at the printed size; v1.0 drew them
% 14-19 in wide, i.e. 2-3 pt text on a 6.5 in page).  PNG at FIG_DPI, PDF via exportgraphics.
    [x, lab, k, short, key] = level_axis(W);
    if isempty(k), fprintf('  no truth datasets: Section-7 figures skipped.\n'); return; end
    V = @(c) W.(c)(k);
    FW = 7.0;                                                  % figure width (in) = report text width
    % ---- 7.1 per-class removal (S1) and structure kept (S2) ----------------------------
    f = new_fig(FW, 9.0);  tl = tiledlayout(f, 3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
    title(tl, {'Fig 7.1  Point level (raw values): S1 per-class removal;', 'S2 structure kept / clutter removed / ground; S2 point P / R / F1'}, ...
          'FontWeight', 'bold', 'FontSize', 10);
    ax = nexttile(tl);
    nm = [s1_classes(), {'duplicates'}];
    Y = cell2mat(cellfun(@(c) V(['s1_removed_frac_' c]), nm, 'UniformOutput', false));
    lines_plot(ax, x, Y, nm, [], 'eastoutside');  style_ax(ax);  level_ticks(ax, x, lab);  ylabel(ax, {'fraction of the true', 'class removed'});
    title(ax, 'S1: removed fraction per true class (structure = structure lost)', 'FontSize', 9);
    ax = nexttile(tl);
    nm = {'struct_kept', 'truss_to_clutter', 'veg_removed', 'flyers_removed', 'ghost_removed', 'adjacent_kept', 'adjacent_separate', ...
          'ground_recall_tol', 'ground_precision_tol', 'ground_recall', 'ground_precision'};
    Y = cell2mat(cellfun(@(c) V(['s2_' c]), nm, 'UniformOutput', false));
    mk = [repmat({'o-'}, 1, 9), {'x:', '+:'}];
    lines_plot(ax, x, Y, nm, mk, 'eastoutside');  style_ax(ax);  level_ticks(ax, x, lab);  ylabel(ax, 'fraction');
    title(ax, {'S2: structure kept, clutter removed, adjacent separate; ground R / P raw (dotted)', ...
               'and in the 2 s_{grid} tolerance zone (the ground plane cuts the bottom chord)'}, 'FontSize', 9);
    ax = nexttile(tl);
    tg = dist_tags(W);
    nm = {'struct_precision', 'struct_recall', 'struct_F1'};  mk = {'o-', 's-', 'd-'};
    for t = tg, nm = [nm, strcat({'struct_precision_', 'struct_recall_', 'struct_F1_'}, t{1})]; mk = [mk, {'o--', 's--', 'd--'}]; end %#ok<AGROW>
    Y = cell2mat(cellfun(@(c) V(['s2_' c]), nm, 'UniformOutput', false));
    lines_plot(ax, x, Y, nm, mk, 'eastoutside');  style_ax(ax);  level_ticks(ax, x, lab);  ylabel(ax, 'fraction');
    title(ax, {'S2 structure points: P / R / F1 by exact label (solid) and', 'distance-matched at d = k s_{grid} (dashed: matching inflates P / R)'}, 'FontSize', 9);
    out(f, fullfile(od, 'S5_fig7_1'), opt, opt.dpi);

    % ---- 7.2 noise estimates vs true jitter --------------------------------------------
    % [v1.1] S4 sigma (used) is S3 sigma_pre passed through (identical on V1-V5), so it is drawn
    % first, hollow and dashed, and S3 on top: both stay visible (v1.0 hid S3 under S4).
    f = new_fig(FW, 5.2);  ax = axes(f);  hold(ax, 'on');
    nm = {'S2 noise\_sigma', 'S3 sigma\_pre', 'S4 median sigma\_edge (matched)', 'S4 sigma (used)'};
    Y = 1000 * [V('s2_noise_sigma_m'), V('s3_sigma_pre_m'), V('s4_sigma_edge_median_m'), V('s4_sigma_m')];
    if isequaln(Y(:, 4), Y(:, 2)), nm{4} = 'S4 sigma (used) = S3 sigma\_pre'; end
    mx = max([x; Y(:)], [], 'omitnan') * 1.1;
    h0 = plot(ax, [0 mx], [0 mx], 'k:', 'LineWidth', 1);
    cols = lines(4);  mks = {'o', 's', 'd', '^'};  h = gobjects(1, 4);
    h(4) = plot(ax, x, Y(:, 4), '--^', 'Color', cols(4, :), 'MarkerFaceColor', 'none', 'MarkerSize', 10, 'LineWidth', 1.1);
    for j = 1:3, h(j) = plot(ax, x, Y(:, j), ['-' mks{j}], 'Color', cols(j, :), 'MarkerFaceColor', cols(j, :), 'MarkerSize', 5, 'LineWidth', 1.2); end
    legend(ax, [h0, h], [{'1:1 (estimate = true jitter)'}, nm], 'Location', 'northwest', 'FontSize', 8, 'TextColor', 'k', 'Color', 'w');
    style_ax(ax);  level_ticks(ax, x, lab);  xlim(ax, [0 mx]);  ylim(ax, [0 mx]);
    ylabel(ax, 'noise estimate (mm)');
    ns = V('s4_n_sigma_edge');
    title(ax, {'Fig 7.2  Noise estimates vs true jitter \sigma', sprintf('S4 sigma\\_edge medians over n = %s matched members', mat2str(ns'))}, 'FontSize', 10);
    out(f, fullfile(od, 'S5_fig7_2'), opt, opt.dpi);

    % ---- 7.3 S3 patches ---------------------------------------------------------------------
    f = new_fig(FW, 8.4);  tl = tiledlayout(f, 3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
    title(tl, 'Fig 7.3  S3 surface patches vs member truth (raw values)', 'FontWeight', 'bold', 'FontSize', 10);
    ax = nexttile(tl);
    nm = {'purity', 'coverage_min', 'coverage_mean', 'assigned_frac', 's2_member_kept_min', 'clutter_in_patches'};
    lines_plot(ax, x, cell2mat(cellfun(@(c) V(['s3_' c]), nm, 'UniformOutput', false)), nm, [], 'eastoutside');
    style_ax(ax);  level_ticks(ax, x, lab);  ylabel(ax, 'fraction');  title(ax, 'purity, coverage, assigned, clutter in truss patches', 'FontSize', 9);
    ax = nexttile(tl);
    nm = {'frag_mean', 'frag_max', 'n_straddle', 'n_mixed_patches'};
    lines_plot(ax, x, cell2mat(cellfun(@(c) V(['s3_' c]), nm, 'UniformOutput', false)), nm, [], 'eastoutside');
    style_ax(ax);  level_ticks(ax, x, lab);  ylabel(ax, 'patches');  title(ax, 'fragmentation (patches per member) and straddles', 'FontSize', 9);
    ax = nexttile(tl);
    nm = {'n_patches', 'n_truss_patches', 'seg_F1', 'seg_F1_iou50'};
    yyaxis(ax, 'left');  plot(ax, x, V('s3_n_patches'), 'o-', x, V('s3_n_truss_patches'), 's-', 'LineWidth', 1.2, 'MarkerSize', 4.5);  ylabel(ax, 'patches');
    yyaxis(ax, 'right');  plot(ax, x, V('s3_seg_F1'), 'd--', x, V('s3_seg_F1_iou50'), '^--', 'LineWidth', 1.2, 'MarkerSize', 4.5);
    ylabel(ax, {'patch-level F1', '(low by design)'});
    legend(ax, nm, 'Location', 'eastoutside', 'FontSize', 8, 'Interpreter', 'none', 'TextColor', 'k', 'Color', 'w');
    style_ax(ax);  level_ticks(ax, x, lab);  title(ax, 'patch counts and patch-level F1 (any overlap, IoU \geq 0.5; S3 over-segments)', 'FontSize', 9);
    out(f, fullfile(od, 'S5_fig7_3'), opt, opt.dpi);

    % ---- 7.4 S4 member instances ---------------------------------------------------------
    f = new_fig(FW, 6.2);  tl = tiledlayout(f, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
    title(tl, 'Fig 7.4  S4 member instances: 1:1 matched F1, IoU, member counts (raw values)', 'FontWeight', 'bold', 'FontSize', 10);
    ax = nexttile(tl);
    nm = {'seg_F1', 'seg_F1_iou50', 'mIoU', 'wmIoU', 'purity', 'coverage_min', 'assigned_frac'};
    lines_plot(ax, x, cell2mat(cellfun(@(c) V(['s4_' c]), nm, 'UniformOutput', false)), nm, [], 'eastoutside');
    style_ax(ax);  level_ticks(ax, x, lab);  ylabel(ax, 'fraction');
    title(ax, 'member F1 (any overlap / IoU \geq 0.5), mIoU / wmIoU (Noichl), purity, coverage', 'FontSize', 9);
    ax = nexttile(tl);
    nm = {'n_truss_members', 'n_adj_members', 'n_other_members', 'seg_TP_iou50'};
    lines_plot(ax, x, cell2mat(cellfun(@(c) V(['s4_' c]), nm, 'UniformOutput', false)), nm, {'o-', 's-', 'd-', '^--'}, 'eastoutside');
    style_ax(ax);  level_ticks(ax, x, lab);  ylabel(ax, 'members');
    title(ax, {'member counts (the truth has 9 truss members;', 'adjacent / other = the V4-V5 clutter structure)'}, 'FontSize', 9);
    out(f, fullfile(od, 'S5_fig7_4'), opt, opt.dpi);

    % ---- 7.5 per-member geometry errors, by TRUE kind ------------------------------------------
    f = new_fig(FW, 9.0);  tl = tiledlayout(f, 3, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    title(tl, {'Fig 7.5  Per-member geometry errors on IoU \geq 0.5 matches', '(points = members, marker = TRUE kind, line = median; n and NaN per level)'}, ...
          'FontWeight', 'bold', 'FontSize', 10);
    pan = {'orient_err_deg', 1, 'orientation error (deg)'; 'L_obs_relerr', 100, 'L_{obs} signed rel. error (%)'; ...
           'L_node_relerr', 100, 'L_{node} signed rel. error (%)'; 'ep_err_mean_m', 1, 'endpoint error, mean of 2 ends (m)'; ...
           'width_err_m', 1000, 'width signed error (mm, in plane)'; 'depth_err_m', 1000, 'depth signed error (mm, out of plane)'};
    kinds = {'chord', 'post', 'brace'};  mks = {'o', 's', '^', 'd'};  kc = [0.12 0.47 0.71; 0.85 0.37 0.01; 0.17 0.63 0.17; 0.4 0.4 0.4];
    seen = false(1, 4);  ax1 = [];
    for p = 1:size(pan, 1)
        ax = nexttile(tl);  hold(ax, 'on');  if p == 1, ax1 = ax; end
        med = nan(numel(k), 1);  nn = zeros(numel(k), 1);  nnan = zeros(numel(k), 1);
        for i = 1:numel(k)
            M = DS(k(i)).members;  M = M(M.matched == 1, :);
            v = pan{p, 2} * M.(pan{p, 1});
            nn(i) = height(M);  nnan(i) = sum(~isfinite(v));  med(i) = median(v(isfinite(v)));
            if isempty(v(isfinite(v))), med(i) = NaN; end
            kd = cellstr(M.kind);
            for q = 1:height(M)
                ki = find(strcmp(kinds, kd{q}), 1);  if isempty(ki), ki = 4; end
                if ~isfinite(v(q)), continue; end
                plot(ax, x(i) + 0.35 * (ki - 2), v(q), mks{ki}, 'Color', kc(ki, :), 'MarkerFaceColor', kc(ki, :), 'MarkerSize', 4);
                seen(ki) = true;
            end
        end
        plot(ax, x, med, 'k-', 'LineWidth', 1.4);
        style_ax(ax);  level_ticks(ax, x, with_n(short, nn, nnan), '');  ylabel(ax, pan{p, 3});
        title(ax, pan{p, 3}, 'FontSize', 9);
    end
    level_key(tl, key);
    % one legend for the six panels (proxies for the kinds present anywhere)
    kk = [kinds, {'other'}];  hp = gobjects(0);  ln = {};
    for q = find(seen), hp(end + 1) = plot(ax1, NaN, NaN, mks{q}, 'Color', kc(q, :), 'MarkerFaceColor', kc(q, :), 'MarkerSize', 5); ln{end + 1} = kk{q}; end %#ok<AGROW>
    hp(end + 1) = plot(ax1, NaN, NaN, 'k-', 'LineWidth', 1.4);  ln{end + 1} = 'median over the matched members';
    lg = legend(ax1, hp, ln, 'Orientation', 'horizontal', 'FontSize', 8, 'TextColor', 'k', 'Color', 'w');
    lg.Layout.Tile = 'north';
    out(f, fullfile(od, 'S5_fig7_5'), opt, opt.dpi);

    % ---- 7.6 end-to-end survival waterfall ------------------------------------------------------
    f = new_fig(FW, 5.4);  ax = axes(f);
    nm = {'s1_kept', 's2_structure', 's3_patch', 's4_member', 'matched_member', 'matched_own'};
    lg = lines_plot(ax, x, cell2mat(cellfun(@(c) V(['e2e_frac_' c]), nm, 'UniformOutput', false)), ...
               {'kept by S1', 'structure after S2', 'in a patch after S3', 'in a member after S4', 'in an IoU \geq 0.5 matched member', ...
                'in the member matched to its own true member'}, {'o-', 's-', 'd-', '^-', 'v-', 'x--'}, 'southoutside');
    lg.NumColumns = 2;
    style_ax(ax);  level_ticks(ax, x, with_n(lab, V('e2e_n_truss_raw')));  ylabel(ax, 'fraction of the raw truss points');
    title(ax, {'Fig 7.6  End-to-end survival of the true truss points', '(raw rows, exact duplicates excluded)', ...
               sprintf('runtime S1+S2+S3+S4 (s): %s', mat2str(round(V('e2e_runtime_total_s')', 1)))}, 'FontSize', 10);
    out(f, fullfile(od, 'S5_fig7_6'), opt, opt.dpi);

    % ---- 7.7 front-view overlays per dataset -------------------------------------------------------
    nd = numel(DS);  nr = ceil(nd / 2);
    f = new_fig(FW, 1.9 * nr + 0.7);  tl = tiledlayout(f, nr, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    title(tl, {'Fig 7.7  Fitted S4 axes vs true centre lines (black dashed): blue matched (IoU \geq 0.5),', ...
               'orange other truss, green adjacent, grey other'}, 'FontWeight', 'bold', 'FontSize', 10);
    for i = 1:nd
        ax = nexttile(tl);  draw_overlay(ax, DS(i), false);
        r = DS(i).row;
        if DS(i).has_truth
            title(ax, {sprintf('%s (%s): %d members, TP_{IoU50} %g / 9', tex_esc(DS(i).version), tex_esc(DS(i).info.level), ...
                   height(DS(i).s4.MT), r.s4_seg_TP_iou50), sprintf('orientation median %.2f deg, |L_{obs}| median %.1f %%', ...
                   r.s4_orient_err_median_deg, 100 * r.s4_len_obs_absrel_median)}, 'FontSize', 8, 'Interpreter', 'tex');   % [v1.1] '_' escaped
        else
            title(ax, sprintf('%s: %d members (no truth)', tex_esc(DS(i).name), height(DS(i).s4.MT)), 'FontSize', 8);
        end
    end
    out(f, fullfile(od, 'S5_fig7_7'), opt, opt.dpi, 'image');     % point clouds: raster pdf
end

function save_degradation_figure(W, DS, fpath, opt) %#ok<INUSD>
% Error vs degradation for report Section 7 (build task (c)), 300 dpi PNG.  [v1.1] 7.0 x 9.0 in,
% 3 x 2 panels, legends below the long-legend panels, n and NaN counts in the panel titles.
    [x, ~, k, lab, key] = level_axis(W);                    % short tick labels + shared key (grid)
    if isempty(k), fprintf('  no truth datasets: degradation figure skipped.\n'); return; end
    V = @(c) W.(c)(k);
    cnt = @(v) strjoin(compose('%g', v(:)'), '/');
    f = new_fig(7.0, 9.0);  tl = tiledlayout(f, 3, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    title(tl, {'S5  Error vs degradation, V1-V5', '(raw values; no pass/fail, no tolerances)'}, 'FontWeight', 'bold', 'FontSize', 10);
    % (1) member F1 + count
    ax = nexttile(tl);
    yyaxis(ax, 'left');  hold(ax, 'on');
    plot(ax, x, V('s4_seg_F1'), 'o-', 'LineWidth', 1.3, 'MarkerSize', 4.5, 'MarkerFaceColor', 'auto');
    plot(ax, x, V('s4_seg_F1_iou50'), 's-', 'LineWidth', 1.3, 'MarkerSize', 4.5);
    ylabel(ax, 'member F1 (1:1 matching)');  ylim(ax, [0 1.05]);
    yyaxis(ax, 'right');  hold(ax, 'on');
    plot(ax, x, V('s4_n_truss_members'), 'd--', 'LineWidth', 1.2, 'MarkerSize', 4.5);
    plot(ax, x, V('s4_n_adj_members') + V('s4_n_other_members'), '^:', 'LineWidth', 1.2, 'MarkerSize', 4.5);
    ylabel(ax, 'S4 members');
    lg = legend(ax, {'F1 (any overlap)', 'F1 (IoU \geq 0.5)', 'truss members (truth: 9)', 'adjacent + other members'}, 'Location', 'southoutside', ...
                'FontSize', 8, 'TextColor', 'k', 'Color', 'w');
    lg.NumColumns = 2;
    style_ax(ax);  level_ticks(ax, x, lab, '');  title(ax, 'Member detection', 'FontSize', 9);
    % (2) orientation
    ax = nexttile(tl);
    lines_plot(ax, x, [V('s4_orient_err_mean_deg'), V('s4_orient_err_median_deg'), V('s4_orient_err_max_deg')], {'mean', 'median', 'max'}, [], 'northwest');
    style_ax(ax);  level_ticks(ax, x, lab, '');  ylabel(ax, 'orientation error (deg)');
    title(ax, {'Axis orientation error (IoU \geq 0.5 matches)', sprintf('n = %s, NaN %s', cnt(V('s4_n_geom')), cnt(V('s4_n_orient_nan')))}, 'FontSize', 9);
    % (3) length
    ax = nexttile(tl);
    lg = lines_plot(ax, x, 100 * [V('s4_len_obs_relerr_median'), V('s4_len_obs_absrel_median'), V('s4_len_obs_absrel_max'), ...
               V('s4_len_node_relerr_median'), V('s4_len_node_absrel_median')], ...
               {'L_obs signed median', 'L_obs |rel| median', 'L_obs |rel| max', 'L_node signed median', 'L_node |rel| median'}, ...
               {'o-', 's-', 'd:', 'o--', 's--'}, 'southoutside');
    lg.NumColumns = 2;
    style_ax(ax);  level_ticks(ax, x, lab, '');  ylabel(ax, 'length error (% of true)');
    title(ax, {'Member length error (observed, node-to-node)', sprintf('n L_{obs} = %s, n L_{node} = %s', cnt(V('s4_n_geom')), cnt(V('s4_n_len_node')))}, 'FontSize', 9);
    % (4) width / depth
    ax = nexttile(tl);
    lg = lines_plot(ax, x, 1000 * [V('s4_width_err_median_m'), V('s4_width_err_mean_m'), V('s4_depth_err_median_m'), V('s4_depth_err_mean_m')], ...
               {'width median', 'width mean', 'depth median', 'depth mean'}, {'o-', 'o:', 's-', 's:'}, 'southoutside');
    lg.NumColumns = 2;
    style_ax(ax);  level_ticks(ax, x, lab, '');  ylabel(ax, 'estimate - true (mm)');
    title(ax, {'Width (in plane) / depth (out of plane)', sprintf('n = %s, NaN w %s, d %s', cnt(V('s4_n_geom')), cnt(V('s4_n_width_nan')), ...
               cnt(V('s4_n_depth_nan')))}, 'FontSize', 9);
    % (5) ground / structure points
    ax = nexttile(tl);
    nm = {'s2_ground_recall_tol', 's2_ground_precision_tol', 's2_struct_kept', 's2_veg_removed', 's2_flyers_removed', ...
          's2_ghost_removed', 's2_adjacent_separate', 's1_removed_frac_structure'};
    lg = lines_plot(ax, x, cell2mat(cellfun(@(c) V(c), nm, 'UniformOutput', false)), ...
               {'ground recall (tol. zone)', 'ground precision (tol. zone)', 'structure kept (S2)', 'vegetation removed', ...
                'flyers removed', 'ghost removed', 'adjacent separate', 'structure lost (S1)'}, [], 'southoutside');
    lg.NumColumns = 2;
    style_ax(ax);  level_ticks(ax, x, lab, '');  ylabel(ax, 'fraction');
    title(ax, 'Ground / structure / clutter (S1-S2 points)', 'FontSize', 9);
    % (6) survival
    ax = nexttile(tl);
    lg = lines_plot(ax, x, [V('e2e_frac_s1_kept'), V('e2e_frac_s2_structure'), V('e2e_frac_s3_patch'), V('e2e_frac_s4_member'), ...
               V('e2e_frac_matched_member')], {'S1 kept', 'S2 structure', 'S3 in patch', 'S4 in member', 'in matched member'}, [], 'southoutside');
    lg.NumColumns = 2;
    style_ax(ax);  level_ticks(ax, x, lab, '');  ylabel(ax, 'fraction of raw truss points');
    title(ax, 'End-to-end truss-point survival', 'FontSize', 9);
    level_key(tl, key);
    exportgraphics(f, fpath, 'Resolution', opt.summary_dpi);
    close(f);
    fprintf('Saved -> %s\n', fpath);
end

function save_cross_qa(DS, W, dxf_info, fpath, opt)
    f = qa_fig(1800, 1000);  tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    title(tl, sprintf('S5 verify QA  -  %d dataset(s), raw errors only', numel(DS)), 'FontWeight', 'bold');
    [x, lab, k] = level_axis(W);
    V = @(c) W.(c)(k);
    ax = nexttile(tl);
    if ~isempty(k)
        lines_plot(ax, x, [V('s4_seg_F1_iou50'), V('s3_purity'), V('s2_struct_kept'), V('e2e_frac_matched_member')], ...
                   {'S4 F1 (IoU 0.5)', 'S3 purity', 'S2 structure kept', 'truss points in matched members'});
        level_ticks(ax, x, lab);
    end
    style_ax(ax);  title(ax, 'One headline number per stage', 'FontSize', 9);
    ax = nexttile(tl);
    if ~isempty(k)
        yyaxis(ax, 'left');  plot(ax, x, V('s4_orient_err_median_deg'), 'o-', 'LineWidth', 1.3);  ylabel(ax, 'orientation median (deg)');
        yyaxis(ax, 'right');  plot(ax, x, 100 * V('s4_len_obs_absrel_median'), 's-', 'LineWidth', 1.3);  ylabel(ax, '|L_{obs}| rel. median (%)');
        level_ticks(ax, x, with_n(lab, V('s4_n_geom')));
    end
    style_ax(ax);  title(ax, 'S4 geometry medians (n = IoU \geq 0.5 matches)', 'FontSize', 9);
    ax = nexttile(tl, [1 2]);  axis(ax, 'off');
    s = {'dataset | truth | members | DXF LINE per layer | POINT | GT LINE | DXF round trip max (m) | S1-S4 runtime (s)'};
    for i = 1:numel(DS)
        d = dxf_info{i};
        s{end + 1} = sprintf('%s | %d | %d | %s | %d | %d | %.1e | %.1f', DS(i).name, DS(i).has_truth, height(DS(i).s4.MT), ...
                             d.per_layer, d.n_points, d.n_gt, max(d.dev_line_m, d.dev_point_m), DS(i).row.e2e_runtime_total_s); %#ok<AGROW>
    end
    text(ax, 0, 1, s, 'VerticalAlignment', 'top', 'FontName', 'FixedWidth', 'FontSize', 9, 'Interpreter', 'none');
    exportgraphics(f, fpath, 'Resolution', opt.dpi);
    close(f);
    fprintf('Saved -> %s\n', fpath);
end

%% ========================================================================
%  LOCAL FUNCTIONS - TAKEAWAYS  [v1.2]  plain-language handout (display only)
%  Every number comes from the S5 scores already in DS (row, members, info, s4) or
%  from the S1-S4 files S5 already reads (point coordinates, S2 labels, S3 patch
%  ids, S4 member ids; never colour).  No new scoring: the verdict words are a
%  display rule (tk_rules), not a tolerance.  One function per figure, light
%  theme, figures sized in inches and saved at that size (12 pt text prints as
%  12 pt) at 200 dpi; true member k keeps colour k in every figure.
%  ========================================================================

function make_takeaways(DS, tk, run_all, ver)
% TAKEAWAYS/<dataset>/ for every dataset in DS; with RUN_ALL also the overall set in TAKEAWAYS/.
    if ~isfolder(tk), mkdir(tk); end
    % Delete the files this step owns first, so no file left by an earlier run (e.g. a 02 or 04 that
    % this run does not write) ends up in the handout.  [v1.2 fix]
    old = {};
    if run_all
        old = [fullfile(tk, {'SUMMARY.md', 'results_by_dataset.csv', 'README_FIRST.txt', 'Takeaways.pdf'}), ...
               tk_glob(tk, '04_*.png')];
    end
    for k = 1:numel(DS)
        od = fullfile(tk, DS(k).name);
        old = [old, tk_glob(od, '0[1-5]_*.png'), {fullfile(od, 'member_measurements.csv')}]; %#ok<AGROW>
    end
    for k = 1:numel(old), if isfile(old{k}), delete(old{k}); end, end
    S = tk_numbers(DS(1));
    for k = 2:numel(DS), S(k) = tk_numbers(DS(k)); end
    for k = 1:numel(DS)
        D = DS(k);
        od = fullfile(tk, D.name);
        if ~isfolder(od), mkdir(od); end
        V = tk_view(D);
        tk_fig_found(D, V, S(k), fullfile(od, '01_what_it_found.png'));
        if D.has_truth, tk_fig_measured(D, S(k), fullfile(od, '02_measured_vs_actual.png')); end
        tk_fig_how(V, S(k), fullfile(od, '03_how_it_works.png'));
        tk_fig_card(S(k), fullfile(od, '05_report_card.png'));
        tk_member_csv(D, V, fullfile(od, 'member_measurements.csv'));
    end
    if run_all
        S = S(tk_order(S));
        tk_fig_trend(S, fullfile(tk, '04_accuracy_vs_data_quality.png'));
        tk_results_csv(S, fullfile(tk, 'results_by_dataset.csv'));
        pg = tk_summary_md(S, fullfile(tk, 'SUMMARY.md'), ver);
        tk_readme(S, fullfile(tk, 'README_FIRST.txt'));
        tk_pdf(S, tk, pg);
    end
end

function c = tk_glob(d, pat)
% Full paths of the files in folder d matching pat ('*' = any text, '[1-5]' = one of those digits).
    c = {};
    if ~isfolder(d), return; end
    L = dir(fullfile(d, '*.png'));
    rx = ['^' strrep(strrep(pat, '.', '\.'), '*', '.*') '$'];
    if isempty(L), return; end
    L = L(~[L.isdir] & ~cellfun(@isempty, regexp({L.name}, rx, 'once')));
    if isempty(L), return; end
    c = fullfile(d, {L.name});
    if ischar(c), c = {c}; end
end

function o = tk_order(S)
% Truth datasets by noise (V1 .. V5), then the datasets without truth by name.
    t = find([S.has_truth]);  u = find(~[S.has_truth]);
    [~, i] = sort([S(t).noise_mm]);  [~, j] = sort({S(u).name});
    o = [t(i), u(j)];
end

%% ---- numbers and words ----------------------------------------------------------------

function s = tk_numbers(D)
% The plain-language numbers of one dataset, read from the S5 scores (no new scoring).
    r = D.row;  MT = D.s4.MT;
    s = struct('name', D.name, 'has_truth', logical(D.has_truth), 'short', '', 'tick', '', 'title', '', ...
               'noise_mm', NaN, 'missing_pct', NaN, 'n_true', NaN, 'found', NaN, 'n_members', height(MT), ...
               'typ_len_pct', NaN, 'worst_len_pct', NaN, 'typ_w_mm', NaN, 'typ_d_mm', NaN, 'typ_size_mm', NaN, ...
               'worst_size_mm', NaN, 'n_size_nan', NaN, 'runtime_s', r.e2e_runtime_total_s, ...
               'worst_name', '', 'worst_signed_pct', NaN, 'worst_mm', NaN, 'worst_size_name', '', ...
               'missing_names', {{}}, 'lost_names', {{}}, 'piece_names', {{}}, 'pieces', {{}}, 'n_nearby', 0, 'n_clutter', 0, ...
               'ghost_removed_pct', NaN, 'clutter_pct', NaN, 'est_noise_mm', 1000 * r.s2_noise_sigma_m, ...
               'meas_w_mm', NaN, 'meas_d_mm', NaN, 'key', 'none', 'verdict', '', 'sentence', '');
    if s.has_truth
        v = regexp(char(D.version), '^V\d+', 'match', 'once');
        if isempty(v), v = char(D.version); end
        w = tk_level_word(D.info.level);
        s.short = v;  s.tick = [v ' ' w];  s.title = sprintf('%s (%s)', v, w);
        s.noise_mm = 1000 * D.info.jitter_sigma_m;  s.missing_pct = 100 * D.info.dropout_frac;
        M = D.members;  g = M.matched == 1;
        s.n_true = height(M);  s.found = r.s4_seg_TP_iou50;
        s.typ_len_pct = 100 * r.s4_len_obs_absrel_median;  s.worst_len_pct = 100 * r.s4_len_obs_absrel_max;
        s.typ_w_mm = 1000 * r.s4_width_abs_median_m;  s.typ_d_mm = 1000 * r.s4_depth_abs_median_m;
        s.typ_size_mm = max([s.typ_w_mm, s.typ_d_mm], [], 'omitnan');
        s.worst_size_mm = 1000 * max([r.s4_width_abs_max_m, r.s4_depth_abs_max_m], [], 'omitnan');
        s.n_size_nan = r.s4_n_width_nan + r.s4_n_depth_nan;
        nm = cellfun(@tk_member_name, cellstr(M.name), 'UniformOutput', false);
        rel = M.L_obs_relerr;  rel(~g) = NaN;
        if any(isfinite(rel))
            [~, i] = max(abs(rel));
            s.worst_name = nm{i};  s.worst_signed_pct = 100 * rel(i);  s.worst_mm = 1000 * M.L_obs_err_m(i);
        end
        se = max(abs(1000 * [M.width_err_m, M.depth_err_m]), [], 2, 'omitnan');  se(~g) = NaN;
        if any(isfinite(se)), [~, i] = max(se); s.worst_size_name = nm{i}; end
        s.missing_names = nm(~g)';
        pz = ~g & isfinite(M.matched_member);                     % matched only as a piece  [v1.2 fix]
        s.lost_names = nm(~g & ~pz)';  s.piece_names = nm(pz)';
        for i = find(~g & isfinite(M.matched_member))'
            s.pieces{end + 1} = sprintf('%s (the matching piece is %.2f m of %.2f m)', nm{i}, M.L_obs_m(i), M.L_true_m(i));
        end
        s.n_nearby = r.s4_n_adj_members;  s.n_clutter = r.s4_n_other_members;
        % share of ALL raw ghost points removed by S1 + S2 together: s2_ghost_removed is only S2's share
        % of the ghost points that survived S1, so combine: 1 - (1 - s1)(1 - s2).  [v1.2 fix]
        g1 = r.s1_removed_frac_ghost;  if ~isfinite(g1), g1 = 0; end
        s.ghost_removed_pct = 100 * (1 - (1 - g1) * (1 - r.s2_ghost_removed));
        s.clutter_pct = 100 * r.s4_clutter_in_members;   % every non-member point (ghost, ground, flyers, ...) in the bridge members
    else
        s.short = strrep(char(D.name), '_', ' ');  s.title = s.short;
        tok = strsplit(strtrim(s.short), ' ');                        % short table label: 'Scan' + last 2 name parts
        s.tick = ['Scan ' strjoin(tok(max(1, end - 1):end), ' ')];
        s.found = NaN;                        % no truth: nothing to match; members built = s.n_members  [v1.2 fix]
    end
    s.meas_w_mm = 1000 * median(double(MT.width_m), 'omitnan');
    s.meas_d_mm = 1000 * median(double(MT.depth_m), 'omitnan');
    [s.key, s.verdict, s.sentence] = tk_verdict(s);
end

function R = tk_rules()
% [v1.2] The simple DESCRIPTIVE rules behind the verdict words.  They sort the results
% into plain words for a non-specialist; they are NOT engineering tolerances (those are
% to be set with Dr. Clayton) and they change no S5 score.
    R = struct('len_pct', 5, 'size_mm', 10);
end

function [key, word, sentence] = tk_verdict(s)
% Reliable         : all true members found, every length within 5 %, every size within
%                    10 mm, every size measured.
% Usable with care : all true members found and the TYPICAL (median) errors within those
%                    limits, but some member is outside them (or a size is unmeasured).
% Unreliable       : otherwise.   No truth: 'No ground truth - measurements only'.
    R = tk_rules();
    if ~s.has_truth
        key = 'none';  word = 'No ground truth - measurements only';
        sentence = sprintf(['No ground truth - measurements only: %d members were built and measured, but there is no ' ...
                            'known true shape to check them against.'], s.n_members);
        return
    end
    all_found = s.found >= s.n_true;
    worst_ok = s.worst_len_pct <= R.len_pct && s.worst_size_mm <= R.size_mm && s.n_size_nan == 0;
    typ_ok = s.typ_len_pct <= R.len_pct && s.typ_size_mm <= R.size_mm;
    if all_found && worst_ok
        key = 'good';  word = 'Reliable';
        sentence = sprintf('Reliable: all %d members found; every length within %s %% and every size within %s mm.', ...
                           s.n_true, tk_num(s.worst_len_pct), tk_num(s.worst_size_mm));
    elseif all_found && typ_ok
        key = 'care';  word = 'Usable with care';
        iss = {};
        if s.worst_len_pct > R.len_pct, iss{end + 1} = sprintf('%s is off by %s %% in length', s.worst_name, tk_num(abs(s.worst_signed_pct))); end
        if s.worst_size_mm > R.size_mm, iss{end + 1} = sprintf('one size (%s) is off by %s mm', s.worst_size_name, tk_num(s.worst_size_mm)); end
        if s.n_size_nan > 0, iss{end + 1} = sprintf('%d sizes could not be measured', s.n_size_nan); end
        sentence = sprintf('Usable with care: all %d members found and most are accurate, but %s.', s.n_true, tk_list(iss));
    else
        key = 'bad';  word = 'Unreliable - data too noisy';
        iss = {sprintf('%s of %d members found', tk_num(s.found), s.n_true)};
        if ~isempty(tk_missing_text(s)), iss{1} = sprintf('%s (%s)', iss{1}, tk_missing_text(s)); end
        if isfinite(s.typ_len_pct), iss{end + 1} = sprintf('lengths typically off by %s %%', tk_num(s.typ_len_pct)); end
        if isfinite(s.typ_size_mm), iss{end + 1} = sprintf('sizes typically off by %s mm', tk_num(s.typ_size_mm)); end
        sentence = sprintf('Unreliable - data too noisy: %s.', tk_list(iss));
    end
end

function t = tk_missing_text(s)
% [v1.2 fix] One wording for true members not matched whole, used by the report card, figure 02,
% the verdict sentence and SUMMARY.md: 'not found: A; not found whole, only in pieces: B' ('' if none).
    c = {};
    if ~isempty(s.lost_names), c{end + 1} = ['not found: ' tk_list(s.lost_names)]; end
    if ~isempty(s.piece_names), c{end + 1} = ['not found whole, only in pieces: ' tk_list(s.piece_names)]; end
    t = strjoin(c, '; ');
end

function w = tk_level_word(level)
    switch upper(strtrim(char(level)))
        case 'CLEAN',    w = 'clean';
        case 'LIGHT',    w = 'light noise';
        case 'MODERATE', w = 'moderate noise';
        case 'HEAVY',    w = 'heavy noise';
        case 'SEVERE',   w = 'very noisy';
        otherwise,       w = lower(strrep(char(level), '_', ' '));
    end
end

function s = tk_member_name(raw)
% 'bottom_chord' -> 'Bottom chord', 'diag_1a' -> 'Diagonal 1a', 'end_post_L' -> 'End post (left)'.
    p = strsplit(char(raw), '_');
    side = struct('L', '(left)', 'R', '(right)', 'C', '(centre)');
    for i = 1:numel(p)
        if strcmpi(p{i}, 'diag'), p{i} = 'diagonal';
        elseif i > 1 && isscalar(p{i}) && isfield(side, p{i}), p{i} = side.(p{i});
        end
    end
    s = strjoin(p, ' ');
    if ~isempty(s), s(1) = upper(s(1)); end
end

function t = tk_num(x)
% Plain number: no decimals from 10 up (or for a whole number), one decimal below; 'n/a' when missing.
    if isempty(x) || ~isfinite(x), t = 'n/a';
    elseif abs(x) >= 9.95 || abs(x - round(x)) < 0.05, t = sprintf('%.0f', x);
    else, t = sprintf('%.1f', x);
    end
end

function t = tk_int(n)
% Integer with thousands separators: 26081 -> '26,081'.
    t = sprintf('%d', round(n));
    for k = numel(t) - 3:-3:1, t = [t(1:k) ',' t(k + 1:end)]; end
end

function t = tk_list(c)
% {'a'} -> 'a'; {'a','b'} -> 'a and b'; {'a','b','c'} -> 'a, b and c'.
    c = cellstr(c);
    if isempty(c), t = ''; elseif isscalar(c), t = c{1};
    else, t = [strjoin(c(1:end - 1), ', ') ' and ' c{end}]; end
end

function c = tk_wrap(str, n)
% Greedy word wrap to lines of at most n characters.
    w = strsplit(strtrim(char(str)), ' ');  c = {};  cur = '';
    for i = 1:numel(w)
        if isempty(cur), t = w{i}; else, t = [cur ' ' w{i}]; end
        if numel(t) > n && ~isempty(cur), c{end + 1} = cur; cur = w{i}; else, cur = t; end %#ok<AGROW>
    end
    if ~isempty(cur), c{end + 1} = cur; end
end

function t = tk_wxd(w, d)
% 'width x depth' in whole mm; 'n/a' for a part that could not be measured.
    f = @(v) tk_ifelse(isfinite(v), sprintf('%.0f', 1000 * v), 'n/a');
    t = [f(w) ' x ' f(d)];
end

function t = tk_sgn(v)
% Signed whole number ('+12', '-3', '0'; 'n/a' when missing): no '-0' / '+0'.
    if ~isfinite(v), t = 'n/a'; elseif round(v) == 0, t = '0'; else, t = sprintf('%+d', round(v)); end
end

function v = tk_ifelse(c, a, b)
    if c, v = a; else, v = b; end
end

function P = tk_palette()
% Nine distinct member colours: true member k always gets row k (light background).
    P = [0.12 0.47 0.71; 1.00 0.50 0.05; 0.17 0.63 0.17; 0.84 0.15 0.16; 0.58 0.40 0.74; ...
         0.55 0.34 0.29; 0.89 0.47 0.76; 0.60 0.60 0.10; 0.09 0.75 0.81];
end

%% ---- geometry shared by the figures -------------------------------------------------------

function V = tk_view(D)
% Points and member styles of one dataset for the takeaway figures: S1-S4 arrays S5 already
% reads (colour is never loaded), the front view of the structure's own plane (S5's
% structure normal and front_basis), origin at the lower-left end of the drawn members.
    f = D.files;
    S1 = load(f.s1, 'pts_clean', 'raw_idx', 'removal_code', 'origin', 'meta');
    S2 = load(f.s2, 'label', 'cluster_id');
    S3 = load(f.s3, 'patch_id');
    S4 = load(f.s4, 'member_id');
    V = struct();
    V.P = S1.pts_clean;
    V.n_raw = numel(S1.removal_code);  V.n_clean = size(S1.pts_clean, 1);
    V.is_s = double(S2.label(:)) == 1;  V.cid = double(S2.cluster_id(:));
    V.pid = double(S3.patch_id(:));  V.mid = double(S4.member_id(:));
    V.n_struct = sum(V.is_s);  V.n_patches = numel(unique(V.pid(V.pid > 0)));
    [V.raw, V.raw_ok] = tk_raw_points(S1, D);
    [V.e1, V.e2] = front_basis(D.s4.normal);
    V.nrm = cross(V.e1, V.e2);
    V.mem = tk_member_styles(D);
    fr = [V.mem.front];
    bc = double(D.s4.MT.cluster_id(fr));
    for j = find(strcmp({V.mem.cat}, 'clutter'))          % clutter inside the bridge's own cluster: drawn, unlabelled
        V.mem(j).front = ismember(double(D.s4.MT.cluster_id(j)), bc);
    end
    fr = [V.mem.front];
    V.bridge = V.is_s & ismember(V.cid, bc);
    if any(fr), E = [vertcat(V.mem(fr).A); vertcat(V.mem(fr).B)]; else, E = V.P(V.is_s, :); end
    if isempty(E), E = V.P; end
    V.o = mean(E, 1);  V.sh = [0 0];
    xy = tk_front(V, E);  V.sh = min(xy, [], 1);
    xy = xy - V.sh;
    V.box = [0 max(xy(:, 1)) 0 max(xy(:, 2))];
end

function xy = tk_front(V, X)
% Front-view coordinates (m): along the structure, up; lower-left member end = (0, 0).
    xy = (X - V.o) * [V.e1(:), V.e2(:)] - V.sh;
end

function q = tk_3d(V, X)
% Structure frame for the 3-D inset: along, across (plane normal), up.
    q = (X - V.o) * [V.e1(:), V.nrm(:), V.e2(:)] - [V.sh(1) 0 V.sh(2)];
end

function mem = tk_member_styles(D)
% One display style per S4 member.  Truth: the S5 match decides - a member matched to true
% member k (IoU >= 0.5) gets colour k and k's name; the paired piece of a true member that
% was not found whole gets k's colour, dashed; other bridge pieces dark grey dashed; nearby
% (adjacent) structure brown and clutter grey (both in the 3-D view only).  No truth:
% 'Member <id>', colours in member order.
    MT = D.s4.MT;  n = height(MT);  pal = tk_palette();
    ids = double(MT.member_id);
    cls = 5 * ones(n, 1);
    if D.has_truth && ~isempty(D.s4.seg)
        [ok, loc] = ismember(ids, D.s4.seg(:, 8));
        cls(ok) = D.s4.seg(loc(ok), 7);
    end
    mem = struct('id', {}, 'A', {}, 'B', {}, 'L', {}, 'w', {}, 'd', {}, 'cat', {}, 'col', {}, 'name', {}, ...
                 'front', {}, 'dash', {}, 't', {}, 'lab', {});
    for j = 1:n
        m = struct('id', ids(j), 'A', [MT.A_x(j) MT.A_y(j) MT.A_z(j)], 'B', [MT.B_x(j) MT.B_y(j) MT.B_z(j)], ...
                   'L', double(MT.L_obs_m(j)), 'w', double(MT.width_m(j)), 'd', double(MT.depth_m(j)), ...
                   'cat', 'member', 'col', pal(mod(j - 1, size(pal, 1)) + 1, :), 'name', sprintf('Member %d', ids(j)), ...
                   'front', true, 'dash', false, 't', NaN, 'lab', true);
        if D.has_truth
            M = D.members;
            t = find(M.matched == 1 & M.matched_member == ids(j), 1);
            tp = find(M.matched ~= 1 & M.matched_member == ids(j), 1);
            if ~isempty(t)
                m.cat = 'truth';  m.t = M.member_id(t);  m.col = pal(m.t, :);  m.name = tk_member_name(M.name(t));
            elseif ~isempty(tp) && cls(j) <= 2
                m.cat = 'piece';  m.t = M.member_id(tp);  m.col = pal(m.t, :);  m.dash = true;
                m.name = [tk_member_name(M.name(tp)) ' (only a piece)'];   % [v1.2 fix] same wording as 02 / 05
            elseif cls(j) <= 2
                m.cat = 'extra';  m.col = [0.30 0.30 0.30];  m.dash = true;  m.name = 'Extra piece';
            elseif cls(j) == 3
                m.cat = 'nearby';  m.col = [0.70 0.50 0.30];  m.front = false;  m.name = 'Nearby structure';
            else
                m.cat = 'clutter';  m.col = [0.55 0.55 0.55];  m.front = false;  m.name = 'Clutter';  m.lab = false;
            end
        end
        mem(j) = m;
    end
end

function [X, ok] = tk_raw_points(S1, D)
% The raw scan in local coordinates (XYZ only): S1 meta.input_file, else the truth .xyz.
% Accepted only when its rows reproduce S1 pts_clean through raw_idx (<= 1 mm); otherwise
% ok = false and the cleaned points stand in (the panel says so).
    X = S1.pts_clean;  ok = false;
    c = {};
    if isfield(S1.meta, 'input_file'), c{end + 1} = char(S1.meta.input_file); end
    if ~isempty(D.raw_file), c{end + 1} = char(D.raw_file); end
    for i = 1:numel(c)
        if ~isfile(c{i}), continue; end
        try
            R = tk_read_xyz(c{i});
        catch
            continue
        end
        if size(R, 1) ~= numel(S1.removal_code) || size(R, 2) < 3, continue; end
        for c0 = 1:min(2, size(R, 2) - 2)
            Y = R(:, c0 + (0:2)) - double(S1.origin(:)');
            if max(max(abs(Y(S1.raw_idx, :) - S1.pts_clean))) <= 1e-3, X = Y;  ok = true;  return; end
        end
    end
end

function R = tk_read_xyz(p)
% Numeric columns of a point file (text / Excel via readmatrix; LAS: XYZ only, as in S1).
    [~, ~, e] = fileparts(p);
    switch lower(e)
        case '.las'
            fid = fopen(p, 'r', 'ieee-le');  c = onCleanup(@() fclose(fid));
            fseek(fid, 24, 'bof');  vv = fread(fid, 2, 'uint8')';
            fseek(fid, 96, 'bof');  off0 = fread(fid, 1, 'uint32');
            fseek(fid, 105, 'bof'); rl = fread(fid, 1, 'uint16');  n = fread(fid, 1, 'uint32');
            fseek(fid, 131, 'bof'); scl = fread(fid, 3, 'double')';  off = fread(fid, 3, 'double')';
            if vv(2) >= 4 && n == 0, fseek(fid, 247, 'bof'); n = fread(fid, 1, 'uint64'); end
            fseek(fid, off0, 'bof');
            buf = fread(fid, [rl, n], 'uint8=>uint8');
            R = double(reshape(typecast(reshape(buf(1:12, :), [], 1), 'int32'), 3, [])') .* scl + off;
        case {'.xls', '.xlsx'}
            R = readmatrix(p, 'Sheet', 1, 'OutputType', 'double');
        otherwise
            R = readmatrix(p, 'FileType', 'text', 'Delimiter', {' ', '\t', ','}, 'ConsecutiveDelimitersRule', 'join', ...
                           'LeadingDelimitersRule', 'ignore', 'CommentStyle', '#', 'MissingRule', 'fill');
    end
end

%% ---- drawing helpers ------------------------------------------------------------------------

function [f, cv] = tk_fig(w, h)
% Figure w x h inches (saved at this size), light theme, with a full-figure canvas axes in
% inch units for titles, cards, keys and notes.
    f = figure('Visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0.5 0.5 w h]);
    theme(f, 'light');
    cv = axes(f, 'Units', 'inches', 'Position', [0 0 w h], 'XLim', [0 w], 'YLim', [0 h], 'Visible', 'off');
    hold(cv, 'on');
end

function tk_head(cv, h, ttl, sub)
    text(cv, 0.35, h - 0.42, ttl, 'FontSize', 22, 'FontWeight', 'bold', 'Color', [0.10 0.10 0.10], 'Interpreter', 'none');
    if ~isempty(sub), text(cv, 0.35, h - 0.88, sub, 'FontSize', 14, 'Color', [0.30 0.30 0.30], 'Interpreter', 'none'); end
end

function tk_save(f, fpath)
    % [v1.2 fix] 'Padding','figure' keeps the authored w x h inches (titles keep their 0.35 in margin, every
    % PNG of one kind is the same size); the default tight crop put titles on the left edge.
    exportgraphics(f, fpath, 'Resolution', 200, 'BackgroundColor', 'white', 'Padding', 'figure');
    close(f);
    fprintf('Saved -> %s\n', fpath);
end

function tk_frame(ax, box, band_in, mx)
% Equal-scale front-view axes whose limits fill the axes box exactly: the structure box plus
% mx metres at the sides and band_in inches above and below for labels.  Axis hidden.
    set(ax, 'Units', 'inches');  p = ax.Position;
    rx = box(2) - box(1) + 2 * mx;  ry = max(box(4) - box(3), 0.1);
    s = max(rx / p(3), ry / max(p(4) - 2 * band_in, 0.3 * p(4)));          % metres per inch
    xlim(ax, mean(box(1:2)) + [-1 1] * p(3) * s / 2);
    ylim(ax, mean(box(3:4)) + [-1 1] * p(4) * s / 2);
    set(ax, 'DataAspectRatio', [1 1 1], 'Visible', 'off', 'Clipping', 'on');
    hold(ax, 'on');
end

function tk_scalebar(cv, ax, x0, y0)
% A '1 m' (or 2 / 5 m) bar on the canvas at the scale of the front-view axes ax.
    s = diff(ax.XLim) / ax.Position(3);
    L = 1;  if 1 / s < 0.5, L = 2; end;  if 2 / s < 0.5, L = 5; end
    plot(cv, x0 + [0 L / s], [y0 y0], 'k-', 'LineWidth', 3);
    plot(cv, x0 + [0 0], y0 + [-0.06 0.06], 'k-', x0 + L / s * [1 1], y0 + [-0.06 0.06], 'k-', 'LineWidth', 1.5);
    text(cv, x0 + L / s + 0.12, y0, sprintf('%g m', L), 'FontSize', 12, 'Color', [0.2 0.2 0.2]);
end

function ls = tk_ls(m)
    if strcmp(m.cat, 'clutter'), ls = ':'; elseif m.dash, ls = '--'; else, ls = '-'; end
end

function tk_fit(h, maxw)
% Shrink a canvas text until it is at most maxw inches wide (never below 12 pt).
    while h.Extent(3) > maxw && h.FontSize > 12, h.FontSize = h.FontSize - 1; end
end

function [x, ok] = tk_spread(a, w, lr, g)
% 1-D label placement: centres near the sorted anchors a, widths w, gap g, inside lr.
    a = a(:);  w = w(:);  n = numel(a);
    ok = sum(w) + g * (n - 1) <= diff(lr);
    x = min(max(a, lr(1) + w / 2), lr(2) - w / 2);
    for it = 1:200
        x0 = x;
        for i = 2:n, x(i) = max(x(i), x(i - 1) + (w(i - 1) + w(i)) / 2 + g); end
        x(n) = min(x(n), lr(2) - w(n) / 2);
        for i = n - 1:-1:1, x(i) = min(x(i), x(i + 1) - (w(i) + w(i + 1)) / 2 - g); end
        x(1) = max(x(1), lr(1) + w(1) / 2);
        if max(abs(x - x0)) < 1e-9, break; end
    end
end

function tk_callouts(ax, V, idx)
% Label every member idx with 'Name  L m' in a box outside the structure (a row above and a
% row below), joined to a point on the member by a thin leader.  Rows switch to two-line
% labels, then to two tiers, when the labels do not fit side by side.
    fs = 12;  n = numel(idx);
    if n == 0, return; end
    xl = xlim(ax);  s = diff(xl) / ax.Position(3);                          % metres per inch
    A = zeros(n, 2);  B = zeros(n, 2);
    for i = 1:n, A(i, :) = tk_front(V, V.mem(idx(i)).A);  B(i, :) = tk_front(V, V.mem(idx(i)).B); end
    box = V.box;  H = max(box(4) - box(3), eps);
    mid = (A + B) / 2;  rel = (mid(:, 2) - box(3)) / H;
    side = zeros(n, 1);  side(rel > 0.65) = 1;  side(rel < 0.35) = -1;
    amb = find(side == 0);  [~, o] = sort(mid(amb, 1));  amb = amb(o);
    for i = amb', if sum(side == 1) <= sum(side == -1), side(i) = 1; else, side(i) = -1; end, end
    tc = [0.5 0.35 0.65 0.25 0.75]';
    anc = zeros(n, 2);
    for i = 1:n
        P = A(i, :) + tc .* (B(i, :) - A(i, :));
        if side(i) > 0, [~, q] = max(round(P(:, 2), 6)); else, [~, q] = min(round(P(:, 2), 6)); end
        anc(i, :) = P(q, :);
    end
    for sd = [1 -1]
        k = find(side == sd);
        if isempty(k), continue; end
        [~, o] = sort(anc(k, 1));  k = k(o);  nk = numel(k);
        for mode = 1:3
            ht = gobjects(nk, 1);  w = zeros(nk, 1);
            for i = 1:nk
                m = V.mem(idx(k(i)));
                if mode == 1, str = sprintf('%s  %.2f m', m.name, m.L); else, str = {m.name, sprintf('%.2f m', m.L)}; end
                ht(i) = text(ax, anc(k(i), 1), box(4), str, 'FontSize', fs, 'HorizontalAlignment', 'center', ...
                             'VerticalAlignment', 'middle', 'BackgroundColor', 'w', 'EdgeColor', m.col, 'LineWidth', 2, ...
                             'Margin', 3, 'Color', [0.1 0.1 0.1], 'Interpreter', 'none', 'Clipping', 'off');
                e = ht(i).Extent;  w(i) = e(3);
            end
            tier = ones(nk, 1);  if mode == 3, tier(2:2:end) = 2; end
            x = zeros(nk, 1);  ok = true;
            for tr = 1:2
                q = find(tier == tr);
                if isempty(q), continue; end
                [x(q), okq] = tk_spread(anc(k(q), 1), w(q), xl + [0.05 -0.05] * s, 0.12 * s);
                ok = ok && okq;
            end
            if ok || mode == 3, break; end
            delete(ht);
        end
        hh = max(arrayfun(@(t) t.Extent(4), ht));
        for i = 1:nk
            yc = box(4) + 0.40 * s + hh / 2 + (tier(i) - 1) * (hh + 0.10 * s);
            if sd < 0, yc = box(3) - (yc - box(4)); end
            ye = yc - sd * hh / 2;
            m = V.mem(idx(k(i)));
            plot(ax, [x(i) anc(k(i), 1)], [ye anc(k(i), 2)], '-', 'Color', m.col * 0.8, 'LineWidth', 1.2);
            plot(ax, anc(k(i), 1), anc(k(i), 2), 'o', 'MarkerSize', 6, 'MarkerFaceColor', 'w', 'MarkerEdgeColor', m.col * 0.8, 'LineWidth', 1.5);
            set(ht(i), 'Position', [x(i), yc, 0]);
        end
        uistack(ht, 'top');
    end
end

function tk_inset3d(f, V, pos)
% Small oblique 3-D view: every structure point (faint) and every member, nearby structure
% and clutter included, in the structure frame.
    ax = axes(f, 'Units', 'inches', 'Position', pos);  hold(ax, 'on');
    q = tk_3d(V, V.P(V.is_s, :));
    plot3(ax, q(:, 1), q(:, 2), q(:, 3), '.', 'Color', [0.82 0.82 0.82], 'MarkerSize', 3);
    for j = 1:numel(V.mem)
        m = V.mem(j);  a = tk_3d(V, m.A);  b = tk_3d(V, m.B);
        plot3(ax, [a(1) b(1)], [a(2) b(2)], [a(3) b(3)], 'LineStyle', tk_ls(m), 'Color', m.col, 'LineWidth', 3);
    end
    Q = [q; tk_3d(V, vertcat(V.mem.A)); tk_3d(V, vertcat(V.mem.B))];
    lo = min(Q, [], 1);  hi = max(Q, [], 1);  pd = 0.02 * max(hi - lo) + 1e-6;
    set(ax, 'XLim', [lo(1) - pd, hi(1) + pd], 'YLim', [lo(2) - pd, hi(2) + pd], 'ZLim', [lo(3) - pd, hi(3) + pd], ...
            'DataAspectRatio', [1 1 1], 'Visible', 'off', 'Clipping', 'on');
    view(ax, -32, 20);  camzoom(ax, 1.25);
    text(ax, 0.5, 1.02, '3-D view', 'Units', 'normalized', 'FontSize', 14, 'FontWeight', 'bold', ...
         'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'Color', [0.1 0.1 0.1]);
end

function tk_key(cv, V, s, box)
% Key for figure 01 (drawn glyph + wrapped text, one row per symbol actually used).
    cats = {V.mem.cat};  pal = tk_palette();
    fr = [V.mem.front];
    rows = {'dots', 'Grey dots: scanned points of the bridge'; ...
            'line', 'Coloured line: one member'};
    if any(strcmp(cats, 'piece'))                    % [v1.2 fix] split: a member's piece vs an extra piece
        tc = pal(V.mem(find(strcmp(cats, 'piece'), 1)).t, :);
        rows(end + 1, :) = {'dash', 'Dashed, member colour: only part of that member was found'};
    end
    if any(strcmp(cats, 'extra')), rows(end + 1, :) = {'dashx', 'Dashed dark grey: extra piece, not a real member'}; end
    if any(strcmp(cats, 'clutter')), rows(end + 1, :) = {'clutter', 'Dotted: clutter built as a member'}; end
    if s.n_nearby > 0 || any(strcmp(cats, 'nearby') & ~fr)
        rows(end + 1, :) = {'nearby', sprintf('Brown (3-D view): %d pieces of a nearby structure', s.n_nearby)};
    end
    y = box(2) + box(4);
    text(cv, box(1), y - 0.15, 'Key', 'FontSize', 14, 'FontWeight', 'bold', 'Color', [0.1 0.1 0.1]);
    y = y - 0.55;
    nc = floor((box(3) - 0.6) * 11.5);
    for r = 1:size(rows, 1)
        L = tk_wrap(rows{r, 2}, nc);
        gx = box(1) + [0.02 0.45];  gy = y;
        switch rows{r, 1}
            case 'dots', plot(cv, linspace(gx(1), gx(2), 6), gy + [0 0.05 -0.04 0.03 -0.05 0.02], '.', 'Color', [0.7 0.7 0.7], 'MarkerSize', 10);
            case 'line', for c = 1:3, plot(cv, gx(1) + (gx(2) - gx(1)) * [(c - 1) c] / 3, [gy gy], '-', 'Color', pal(c, :), 'LineWidth', 5); end
            case {'dash', 'dashx'}                       % explicit short segments: a '--' line this short draws solid
                if strcmp(rows{r, 1}, 'dash'), dc = tc; else, dc = [0.30 0.30 0.30]; end
                plot(cv, gx(1) + [0 0.1; 0.16 0.26; 0.32 0.42]', gy * ones(2, 3), '-', 'Color', dc, 'LineWidth', 4);
            case 'nearby', plot(cv, gx, [gy gy], '-', 'Color', [0.70 0.50 0.30], 'LineWidth', 4);
            case 'clutter', plot(cv, gx(1) + (0.02:0.08:0.42), gy * ones(1, 6), '.', 'Color', [0.55 0.55 0.55], 'MarkerSize', 14);
        end
        text(cv, box(1) + 0.6, gy + 0.11, L, 'FontSize', 12, 'VerticalAlignment', 'top', 'Color', [0.15 0.15 0.15], 'Interpreter', 'none');
        y = y - 0.21 * numel(L) - 0.08;
    end
end

%% ---- the figures -----------------------------------------------------------------------------

function tk_fig_found(D, V, s, fpath)
% 01_what_it_found.png: front view of the structure's own plane - faint grey points, one thick
% coloured line per member with a label 'Name  L m' - plus a small oblique 3-D inset and a key.
    W = 13.33;  H = 7.5;
    [f, cv] = tk_fig(W, H);
    if D.has_truth
        sub = sprintf('%d of %d bridge members found. Each coloured line is one member, labelled with its measured length.', s.found, s.n_true);
    else
        sub = sprintf('%d members found. Each coloured line is one member, labelled with its measured length.', s.n_members);
    end
    tk_head(cv, H, sprintf('What the scan found - %s', s.title), sub);
    ax = axes(f, 'Units', 'inches', 'Position', [0.3 0.75 9.3 5.55]);
    tk_frame(ax, V.box, 1.5, 0.9);
    xy = tk_front(V, V.P(V.bridge, :));
    scatter(ax, xy(:, 1), xy(:, 2), 3, [0.80 0.80 0.80], 'filled');
    fr = find([V.mem.front]);
    for j = fr
        a = tk_front(V, V.mem(j).A);  b = tk_front(V, V.mem(j).B);
        plot(ax, [a(1) b(1)], [a(2) b(2)], 'LineStyle', tk_ls(V.mem(j)), 'Color', V.mem(j).col, 'LineWidth', 5);
    end
    tk_callouts(ax, V, fr(arrayfun(@(m) m.lab, V.mem(fr))));
    tk_scalebar(cv, ax, 0.45, 0.4);
    text(cv, 2.5, 0.4, 'Front view: looking straight at the side of the bridge', 'FontSize', 12, 'Color', [0.35 0.35 0.35]);
    tk_inset3d(f, V, [9.95 3.75 3.05 2.45]);
    tk_key(cv, V, s, [9.8 0.3 3.4 3.4]);   % [v1.2 fix] taller: up to six key rows
    tk_save(f, fpath);
end

function tk_fig_measured(D, s, fpath)
% 02_measured_vs_actual.png: paired horizontal bars per true member (measured in the member's
% colour, actual in grey) with the difference in mm, and a small width x depth panel.
    M = D.members;  n = height(M);  pal = tk_palette();
    g = M.matched == 1;
    nm = cellfun(@tk_member_name, cellstr(M.name), 'UniformOutput', false);
    dmm = 1000 * M.L_obs_err_m;
    W = 13.33;  H = 7.5;
    [f, cv] = tk_fig(W, H);
    if any(g)
        [dm, i] = max(abs(dmm(g)));  gi = find(g);
        if dm >= 1000, dt = sprintf('%.2f m', dm / 1000); else, dt = sprintf('%s mm', tk_num(dm)); end
        sub = sprintf('Measured lengths are within %s of the true lengths (largest difference: %s).', dt, nm{gi(i)});
    else
        sub = 'No member was found.';
    end
    mt = tk_missing_text(s);
    if ~isempty(mt), sub = sprintf('%s  %s%s.', sub, upper(mt(1)), mt(2:end)); end
    tk_head(cv, H, sprintf('Measured vs actual - %s', s.title), sub);
    top = H - 1.75;  bot = 1.0;
    % ---- lengths ----
    ax = axes(f, 'Units', 'inches', 'Position', [2.3 bot 5.9 top - bot]);  hold(ax, 'on');
    Lm = M.L_obs_m;  Lm(~g) = NaN;  Lt = M.L_true_m;
    X = max([Lt; Lm], [], 'omitnan') * 1.34;
    for i = 2:2:n, patch(ax, [0 X X 0], [i - 0.5 i - 0.5 i + 0.5 i + 0.5], [0.95 0.95 0.95], 'EdgeColor', 'none'); end
    for i = 1:n
        c = pal(M.member_id(i), :);
        rectangle(ax, 'Position', [0, i + 0.04, Lt(i), 0.32], 'FaceColor', [0.82 0.82 0.82], 'EdgeColor', [0.55 0.55 0.55]);
        if g(i)
            rectangle(ax, 'Position', [0, i - 0.36, Lm(i), 0.32], 'FaceColor', c, 'EdgeColor', 'none');
            text(ax, max(Lm(i), Lt(i)) + 0.03 * X, i, [tk_sgn(dmm(i)) ' mm'], 'FontSize', 12, 'FontWeight', 'bold', ...
                 'VerticalAlignment', 'middle', 'Color', [0.1 0.1 0.1]);
        else
            if isfinite(M.matched_member(i))                     % [v1.2 fix] same wording as 01 / 05, with the piece length
                t = sprintf('not found whole, only a %.2f m piece', M.L_obs_m(i));
            else
                t = 'not found';
            end
            text(ax, 0.02 * X, i - 0.2, t, 'FontSize', 12, 'FontAngle', 'italic', 'VerticalAlignment', 'middle', 'Color', [0.70 0.10 0.10]);
        end
    end
    set(ax, 'YDir', 'reverse', 'YLim', [0.5 n + 0.5], 'XLim', [0 X], 'YTick', 1:n, 'YTickLabel', nm, 'FontSize', 12, ...
            'TickLength', [0 0], 'XGrid', 'on', 'GridColor', [0.85 0.85 0.85], 'Box', 'off', 'Color', 'none', 'TickLabelInterpreter', 'none');
    xlabel(ax, 'Length (m)', 'FontSize', 13);
    text(cv, 2.3, top + 0.42, 'Length', 'FontSize', 15, 'FontWeight', 'bold', 'Color', [0.1 0.1 0.1]);
    rectangle(cv, 'Position', [3.35 top + 0.33 0.32 0.18], 'FaceColor', pal(1, :), 'EdgeColor', 'none');
    text(cv, 3.75, top + 0.42, 'measured (in the member''s colour)', 'FontSize', 12, 'Color', [0.2 0.2 0.2]);
    rectangle(cv, 'Position', [6.55 top + 0.33 0.32 0.18], 'FaceColor', [0.82 0.82 0.82], 'EdgeColor', [0.55 0.55 0.55]);
    text(cv, 6.95, top + 0.42, 'actual', 'FontSize', 12, 'Color', [0.2 0.2 0.2]);
    % ---- width x depth ----
    ax2 = axes(f, 'Units', 'inches', 'Position', [8.75 bot 4.35 top - bot]);  hold(ax2, 'on');
    for i = 2:2:n, patch(ax2, [0 4.35 4.35 0], [i - 0.5 i - 0.5 i + 0.5 i + 0.5], [0.95 0.95 0.95], 'EdgeColor', 'none'); end
    cx = [0.75 2.1 3.45];
    for i = 1:n
        if g(i)
            me = tk_wxd(M.width_m(i), M.depth_m(i));
            dw = 1000 * M.width_err_m(i);  dd = 1000 * M.depth_err_m(i);
            df = [tk_sgn(dw) ' / ' tk_sgn(dd)];
        else
            me = '-';  df = '';
        end
        text(ax2, cx(1), i, me, 'FontSize', 12, 'HorizontalAlignment', 'center', 'Color', [0.1 0.1 0.1]);
        text(ax2, cx(2), i, tk_wxd(M.W_true_m(i), M.D_true_m(i)), 'FontSize', 12, 'HorizontalAlignment', 'center', 'Color', [0.35 0.35 0.35]);
        text(ax2, cx(3), i, df, 'FontSize', 12, 'FontWeight', 'bold', 'HorizontalAlignment', 'center', 'Color', [0.1 0.1 0.1]);
    end
    set(ax2, 'YDir', 'reverse', 'YLim', [0.5 n + 0.5], 'XLim', [0 4.35], 'Visible', 'off');
    text(cv, 8.75, top + 0.42, 'Width x depth (mm)', 'FontSize', 15, 'FontWeight', 'bold', 'Color', [0.1 0.1 0.1]);
    hd = {'measured', 'actual', 'difference'};
    for q = 1:3, text(cv, 8.75 + cx(q), top + 0.1, hd{q}, 'FontSize', 12, 'FontWeight', 'bold', 'HorizontalAlignment', 'center', 'Color', [0.3 0.3 0.3]); end
    foot = ['Difference = measured minus actual.  Width is measured in the plane of the bridge, depth across it.  ' ...
            'n/a = could not be measured from the points.'];
    text(cv, 0.35, 0.3, foot, 'FontSize', 12, 'Color', [0.35 0.35 0.35], 'Interpreter', 'none');
    tk_save(f, fpath);
end

function tk_fig_how(V, s, fpath)
% 03_how_it_works.png: the five steps left to right, same view and limits in every panel.
    W = 15;  H = 4.95;
    [f, cv] = tk_fig(W, H);
    tk_head(cv, H, sprintf('How it works - %s', s.title), ...
            'From the raw drone scan (1) to measured members (5): four automatic steps, the same front view in every panel.');
    pw = 2.62;  gap = 0.33;  x0 = 0.3;  y0 = 1.25;  ph = 1.95;
    box = V.box + [-0.8 0.8 -1.0 0.7];
    if V.raw_ok, c1 = 'Everything the scanner recorded'; else, c1 = 'Raw file not found: cleaned points shown'; end
    nmem = numel(V.mem);  cats = {V.mem.cat};  c5x = '';
    nt = sum(strcmp(cats, 'truth'));  nb = sum(strcmp(cats, 'nearby'));
    other = sum(ismember(cats, {'piece', 'extra', 'clutter'}));
    if s.has_truth                                                % [v1.2 fix] same count as 01 / 02 / 05 / SUMMARY
        c5 = sprintf('%d of %d bridge members', nt, s.n_true);
        if other > 0, c5x = sprintf('+ %d other pieces', other); end
        if nb > 0, c5x = strtrim(sprintf('%s (+ %d nearby)', c5x, nb)); end
    else
        c5 = sprintf('%d members', nmem);
    end
    C = {'Raw drone scan', c1, sprintf('%s points', tk_int(V.n_raw)); ...
         'Cleaned', 'Stray and repeated points removed', sprintf('%s points', tk_int(V.n_clean)); ...
         'Ground and clutter removed', 'Only the structure is kept', sprintf('%s points', tk_int(V.n_struct)); ...
         'Flat surfaces found', 'One shade per flat face', sprintf('%s flat surfaces', tk_int(V.n_patches)); ...
         'Members built', 'Faces joined into members', c5};
    grey = [0.45 0.45 0.45];
    % muted, low-saturation greys / teals / sands: clearly not the member colours of panel 5  [v1.2 fix]
    pcol = [0.55 0.66 0.70; 0.74 0.68 0.56; 0.60 0.70 0.62; 0.66 0.62 0.72; 0.46 0.56 0.60; 0.78 0.74 0.66; ...
            0.54 0.66 0.64; 0.68 0.63 0.58];
    for p = 1:5
        xa = x0 + (p - 1) * (pw + gap);
        ax = axes(f, 'Units', 'inches', 'Position', [xa y0 pw ph]);
        tk_frame(ax, box, 0, 0);
        rectangle(ax, 'Position', [ax.XLim(1) ax.YLim(1) diff(ax.XLim) diff(ax.YLim)], 'EdgeColor', [0.8 0.8 0.8], 'LineWidth', 1);
        switch p
            case 1, xy = tk_front(V, V.raw);  scatter(ax, xy(:, 1), xy(:, 2), 1, grey, 'filled');
            case 2, xy = tk_front(V, V.P);  scatter(ax, xy(:, 1), xy(:, 2), 1, grey, 'filled');
            case 3, xy = tk_front(V, V.P(V.is_s, :));  scatter(ax, xy(:, 1), xy(:, 2), 1, grey, 'filled');
            case 4
                k = V.is_s & V.pid <= 0;  xy = tk_front(V, V.P(k, :));  scatter(ax, xy(:, 1), xy(:, 2), 1, [0.8 0.8 0.8], 'filled');
                k = V.is_s & V.pid > 0;  xy = tk_front(V, V.P(k, :));
                scatter(ax, xy(:, 1), xy(:, 2), 1.5, pcol(mod(5 * V.pid(k), size(pcol, 1)) + 1, :), 'filled');
            case 5
                ids = [V.mem.id];  cols = vertcat(V.mem.col);
                [in, loc] = ismember(V.mid, ids);
                k = V.is_s & ~in;  xy = tk_front(V, V.P(k, :));  scatter(ax, xy(:, 1), xy(:, 2), 1, [0.85 0.85 0.85], 'filled');
                back = ~[V.mem.front];
                for pass = 1:2                                   % nearby / clutter behind, bridge in front
                    sel = V.is_s & in;  sel(sel) = back(loc(sel)) == (pass == 1);
                    xy = tk_front(V, V.P(sel, :));  scatter(ax, xy(:, 1), xy(:, 2), 1.5, cols(loc(sel), :), 'filled');
                end
                for j = find([V.mem.front])
                    a = tk_front(V, V.mem(j).A);  b = tk_front(V, V.mem(j).B);
                    plot(ax, [a(1) b(1)], [a(2) b(2)], 'LineStyle', tk_ls(V.mem(j)), 'Color', V.mem(j).col * 0.75, 'LineWidth', 2);
                end
        end
        xc = xa + pw / 2;
        text(cv, xc, y0 + ph + 0.3, sprintf('%d  %s', p, C{p, 1}), 'FontSize', 13, 'FontWeight', 'bold', ...
             'HorizontalAlignment', 'center', 'Color', [0.1 0.1 0.1]);
        text(cv, xc, y0 - 0.25, C{p, 2}, 'FontSize', 12, 'HorizontalAlignment', 'center', 'Color', [0.25 0.25 0.25]);
        text(cv, xc, y0 - 0.58, C{p, 3}, 'FontSize', 12, 'FontWeight', 'bold', 'HorizontalAlignment', 'center', 'Color', [0.1 0.1 0.1]);
        if p == 4                                        % [v1.2 fix] the shades are faces, not members
            text(cv, xc, y0 - 0.88, '(shades are not members)', 'FontSize', 12, 'HorizontalAlignment', 'center', 'Color', [0.45 0.45 0.45]);
        end
        if p == 5 && ~isempty(c5x)
            text(cv, xc, y0 - 0.88, c5x, 'FontSize', 12, 'HorizontalAlignment', 'center', 'Color', [0.45 0.45 0.45]);
        end
        if p < 5, text(cv, xa + pw + gap / 2, y0 + ph / 2, '\rightarrow', 'FontSize', 24, 'HorizontalAlignment', 'center', 'Color', [0.5 0.5 0.5]); end
    end
    tk_scalebar(cv, ax, 0.35, 0.3);
    tk_save(f, fpath);
end

function tk_fig_card(s, fpath)
% 05_report_card.png: big-number cards and one plain verdict sentence (rules in tk_verdict).
    W = 13.33;  H = 7.5;
    [f, cv] = tk_fig(W, H);
    if s.has_truth, sub = 'Synthetic test bridge with a known true shape: how close did the automatic measurements get?';
    else, sub = 'Field scan: there is no known true shape, so only the measurements are shown.'; end
    tk_head(cv, H, sprintf('Report card - %s', s.title), sub);
    col = struct('good', [0.86 0.94 0.86; 0.20 0.55 0.25], 'care', [0.99 0.93 0.78; 0.80 0.55 0.10], ...
                 'bad', [0.98 0.86 0.86; 0.75 0.20 0.20], 'none', [0.93 0.93 0.93; 0.50 0.50 0.50]);
    navy = [0.10 0.22 0.40];  R = tk_rules();
    if any(strcmp(s.key, {'care', 'bad'})), over = col.(s.key)(2, :); else, over = col.care(2, :); end
    bigc = repmat(navy, 4, 1);                                        % big-number colour per card  [v1.2 fix]
    if s.has_truth
        c1 = tk_missing_text(s);  if isempty(c1), c1 = 'every member recognised'; end
        % worst member, not 'all within': the worst covers only members found and sizes measured  [v1.2 fix]
        l2 = tk_ifelse(s.found < s.n_true, 'worst of the members found', 'worst member');
        s2 = tk_ifelse(s.n_size_nan > 0, 'worst of the sizes measured', 'worst member');
        cards = {'Members found', '', sprintf('%s of %d', tk_num(s.found), s.n_true), c1; ...
                 'Lengths', l2, sprintf('%s %%', tk_num(s.worst_len_pct)), {s.worst_name, sprintf('typical %s %%', tk_num(s.typ_len_pct))}; ...
                 'Sizes (width, depth)', s2, sprintf('%s mm', tk_num(s.worst_size_mm)), {s.worst_size_name, sprintf('typical %s mm', tk_num(s.typ_size_mm))}; ...
                 'Data quality', 'noise', sprintf('%s mm', tk_num(s.noise_mm)), sprintf('%s %% of points missing', tk_num(s.missing_pct))};
        if s.n_size_nan > 0, cards{3, 4} = [cards{3, 4}, {sprintf('%d sizes not measurable', s.n_size_nan)}]; end
        if s.worst_len_pct > R.len_pct, bigc(2, :) = over; end
        if s.worst_size_mm > R.size_mm, bigc(3, :) = over; end
        if s.found < s.n_true, bigc(1, :) = over; end
    else
        cards = {'Members found', '', sprintf('%d', s.n_members), 'no true shape to compare with'; ...
                 'Typical size (width x depth)', '', sprintf('%s x %s mm', tk_num(s.meas_w_mm), tk_num(s.meas_d_mm)), 'middle value over all members'};
    end
    nc = size(cards, 1);  gapc = 0.25;  cw = (W - 0.7 - (nc - 1) * gapc) / nc;  cy = 3.05;  ch = 3.1;
    for i = 1:nc
        x = 0.35 + (i - 1) * (cw + gapc);  xc = x + cw / 2;
        rectangle(cv, 'Position', [x cy cw ch], 'Curvature', 0.08, 'FaceColor', [0.96 0.97 0.98], 'EdgeColor', [0.78 0.80 0.84], 'LineWidth', 1.5);
        text(cv, xc, cy + ch - 0.38, cards{i, 1}, 'FontSize', 16, 'FontWeight', 'bold', 'HorizontalAlignment', 'center', 'Color', [0.25 0.25 0.3]);
        if ~isempty(cards{i, 2}), text(cv, xc, cy + ch - 0.85, cards{i, 2}, 'FontSize', 14, 'HorizontalAlignment', 'center', 'Color', [0.35 0.35 0.4]); end
        h = text(cv, xc, cy + ch / 2 - 0.2, cards{i, 3}, 'FontSize', 44, 'FontWeight', 'bold', 'HorizontalAlignment', 'center', 'Color', bigc(i, :));
        tk_fit(h, cw - 0.3);
        if iscell(cards{i, 4}), L = cards{i, 4}; else, L = tk_wrap(cards{i, 4}, floor((cw - 0.3) * 9)); end
        text(cv, xc, cy + 0.62, L, 'FontSize', 14, 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'Color', [0.25 0.25 0.3], 'Interpreter', 'none');
    end
    c = col.(s.key);
    rectangle(cv, 'Position', [0.35 1.05 W - 0.7 1.7], 'Curvature', 0.1, 'FaceColor', c(1, :), 'EdgeColor', c(2, :), 'LineWidth', 2.5);
    text(cv, 0.7, 2.35, s.verdict, 'FontSize', 24, 'FontWeight', 'bold', 'Color', c(2, :) * 0.8, 'Interpreter', 'none');
    rest = strtrim(regexprep(s.sentence, ['^' regexptranslate('escape', s.verdict) ':?'], ''));
    rest = [upper(rest(1)) rest(2:end)];
    text(cv, 0.7, 1.55, tk_wrap(rest, 105), 'FontSize', 15, 'Color', [0.15 0.15 0.15], 'Interpreter', 'none', 'VerticalAlignment', 'middle');
    foot = sprintf(['The verdict words are plain descriptions chosen by simple rules (Reliable = all members found, every length within ' ...
                    '%g %% and every size measured and within %g mm); they are not engineering tolerances, which are still to be set with Dr. Clayton.'], ...
                   R.len_pct, R.size_mm);
    text(cv, 0.35, 0.5, tk_wrap(foot, 150), 'FontSize', 12, 'Color', [0.4 0.4 0.4], 'Interpreter', 'none', 'VerticalAlignment', 'middle');
    tk_save(f, fpath);
end

function tk_fig_trend(S, fpath)
% 04_accuracy_vs_data_quality.png: three stacked line charts across the truth datasets (V1 ..
% V5): members found, length error and size error (typical + worst member, with the rule's
% limit as a dashed line); bands where the
% verdict rule says 'Usable with care' (amber) or 'Unreliable' (red).
    T = S([S.has_truth]);
    if isempty(T), fprintf('  takeaways: no dataset with ground truth - 04 skipped.\n'); return; end
    n = numel(T);  x = 1:n;
    W = 12;  H = 9.5;
    [f, cv] = tk_fig(W, H);
    tk_head(cv, H, 'Accuracy vs data quality - synthetic test bridge', ...
            'Each point is one dataset; the scan gets noisier and more incomplete from left to right.');
    % typical AND worst member on panels 2-3: the shading follows the worst member, so it must be shown  [v1.2 fix]
    Y = {[T.found]', [[T.typ_len_pct]', [T.worst_len_pct]'], [[T.typ_size_mm]', [T.worst_size_mm]']};
    yl = {sprintf('Members found (of %d)', max([T.n_true])), 'Length error (%)', 'Size error (mm)'};
    R = tk_rules();  lim = [NaN, R.len_pct, R.size_mm];  un = {'', ' %', ' mm'};
    pos = {[1.6 6.45 10.0 1.9], [1.6 4.15 10.0 1.9], [1.6 1.85 10.0 1.9]};
    band = struct('care', [1.00 0.93 0.75], 'bad', [0.99 0.84 0.84]);
    blab = struct('care', 'Usable with care', 'bad', 'Unreliable');
    cl = [0.13 0.35 0.60];
    for p = 1:3
        ax = axes(f, 'Units', 'inches', 'Position', pos{p});  hold(ax, 'on');
        yv = Y{p};  ymax = max([yv(:); lim(p)], [], 'omitnan');  if ~isfinite(ymax) || ymax <= 0, ymax = 1; end
        if p == 1, ytop = max([T.n_true]) + 2; else, ytop = ymax * 1.3; end
        i = 1;
        while i <= n                                               % merged bands from the verdict rule
            kk = T(i).key;  j = i;
            while j < n && strcmp(T(j + 1).key, kk), j = j + 1; end
            if isfield(band, kk)
                patch(ax, [i - 0.5 j + 0.5 j + 0.5 i - 0.5], [0 0 ytop ytop], band.(kk), 'EdgeColor', 'none');
                if p == 1, text(ax, (i + j) / 2, 0.08 * ytop, blab.(kk), 'FontSize', 13, 'FontWeight', 'bold', ...
                                'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'Color', [0.40 0.28 0.20]); end
            end
            i = j + 1;
        end
        hl = gobjects(0);
        if p > 1                                                   % the rule's limit, as a light dashed line
            hl(3) = plot(ax, [0.5 n + 0.5], lim(p) * [1 1], '--', 'Color', [0.45 0.45 0.45], 'LineWidth', 1.2);
        end
        hl(1) = plot(ax, x, yv(:, 1), '-o', 'Color', cl, 'MarkerFaceColor', cl, 'LineWidth', 2.5, 'MarkerSize', 8);
        if p > 1
            hl(2) = plot(ax, x, yv(:, 2), ':o', 'Color', cl, 'MarkerFaceColor', 'w', 'LineWidth', 1.5, 'MarkerSize', 8);
        end
        top = yv(:, end);  top(~isfinite(top)) = yv(~isfinite(top), 1);   % value label on the worst point
        for q = 1:n
            if ~isfinite(top(q)), continue; end
            if p == 1, t = sprintf('%d', round(top(q))); else, t = [tk_num(top(q)) un{p}]; end
            xq = q;  ha = 'center';
            if q < n && max(yv(q + 1, :)) > top(q) + 0.15 * ytop, xq = q - 0.08; ha = 'right'; end   % keep clear of a steep rise
            if q > 1 && max(yv(q - 1, :)) > top(q) + 0.15 * ytop, xq = q + 0.08; ha = 'left'; end
            yq = top(q) + 0.07 * ytop;
            if p > 1 && yq < lim(p) + 0.12 * ytop, yq = max(yq, lim(p) + 0.03 * ytop); end   % clear of the limit line
            text(ax, xq, yq, t, 'FontSize', 12, 'Color', [0.15 0.15 0.15], ...
                 'VerticalAlignment', 'bottom', 'HorizontalAlignment', ha);
        end
        if p > 1, legend(ax, hl, {'typical member', 'worst member', sprintf('Reliable limit (%s%s)', tk_num(lim(p)), un{p})}, ...
                         'Location', 'northwest', 'FontSize', 12, 'Box', 'off', 'AutoUpdate', 'off'); end
        set(ax, 'XLim', [0.5 n + 0.5], 'YLim', [0 ytop], 'XTick', x, 'XTickLabel', {}, 'FontSize', 12, 'Box', 'off', ...
                'Layer', 'top', 'YGrid', 'on', 'GridColor', [0.85 0.85 0.85]);
        if p == 1, set(ax, 'YTick', 0:3:max([T.n_true])); end
        ylabel(ax, yl{p}, 'FontSize', 13);
    end
    for q = 1:n                                                    % dataset names under the bottom chart (plain text)
        xc = pos{3}(1) + pos{3}(3) * (q - 0.5) / n;
        text(cv, xc, pos{3}(2) - 0.22, T(q).tick, 'FontSize', 12, 'FontWeight', 'bold', 'HorizontalAlignment', 'center', 'Interpreter', 'none');
        text(cv, xc, pos{3}(2) - 0.47, sprintf('%s mm noise', tk_num(T(q).noise_mm)), 'FontSize', 12, 'HorizontalAlignment', 'center');
        text(cv, xc, pos{3}(2) - 0.70, sprintf('%s %% missing', tk_num(T(q).missing_pct)), 'FontSize', 12, 'HorizontalAlignment', 'center');
    end
    foot = {'Typical = middle value over the members found; worst = the member furthest off; size = larger of width and depth error.', ...
            'Shading follows the report-card rules, which are plain descriptions, not engineering tolerances.'};
    text(cv, 0.35, 0.25, foot, 'FontSize', 12, 'Color', [0.4 0.4 0.4], 'Interpreter', 'none');
    tk_save(f, fpath);
end

%% ---- tables and text ----------------------------------------------------------------------------

function tk_member_csv(D, V, fpath)
% member_measurements.csv: one row per true member (blanks + a note when not found), then any
% other piece the pipeline built.  No truth: measured columns only.
    r3 = @(v) tk_ifelse(isfinite(v), sprintf('%.3f', v), '');
    if D.has_truth
        M = D.members;  n = height(M);
        C = cell(0, 7);
        for i = 1:n
            nm = tk_member_name(M.name(i));
            if M.matched(i) == 1
                note = '';
                if ~isfinite(M.width_m(i)) || ~isfinite(M.depth_m(i)), note = 'a size could not be measured from the points'; end
                C(end + 1, :) = {nm, r3(M.L_obs_m(i)), r3(M.L_true_m(i)), sprintf('%.0f', 1000 * M.L_obs_err_m(i)), ...
                                 tk_wxd(M.width_m(i), M.depth_m(i)), tk_wxd(M.W_true_m(i), M.D_true_m(i)), note}; %#ok<AGROW>
            else
                if isfinite(M.matched_member(i))
                    note = sprintf('not found as one piece; the matching piece (member %d) is %.2f m long', M.matched_member(i), M.L_obs_m(i));
                else
                    note = 'not found';
                end
                C(end + 1, :) = {nm, '', r3(M.L_true_m(i)), '', '', tk_wxd(M.W_true_m(i), M.D_true_m(i)), note}; %#ok<AGROW>
            end
        end
        why = struct('piece', 'piece of a member that was not found whole', 'extra', 'extra piece of the bridge, not matched to a real member', ...
                     'nearby', 'nearby structure, not part of the bridge', 'clutter', 'clutter wrongly built as a member');
        for j = 1:numel(V.mem)
            m = V.mem(j);
            if strcmp(m.cat, 'truth'), continue; end
            C(end + 1, :) = {sprintf('%s (member %d)', strrep(m.name, ' (only a piece)', ' piece'), m.id), r3(m.L), '', '', ...
                             tk_wxd(m.w, m.d), '', why.(m.cat)}; %#ok<AGROW>
        end
        T = cell2table(C, 'VariableNames', {'member', 'measured_length_m', 'true_length_m', 'difference_mm', ...
                                            'measured_width_x_depth_mm', 'true_width_x_depth_mm', 'note'});
    else
        C = cell(0, 4);
        for j = 1:numel(V.mem)
            m = V.mem(j);  note = '';
            if ~isfinite(m.w) || ~isfinite(m.d), note = 'a size could not be measured from the points'; end
            C(end + 1, :) = {m.name, r3(m.L), tk_wxd(m.w, m.d), note}; %#ok<AGROW>
        end
        T = cell2table(C, 'VariableNames', {'member', 'measured_length_m', 'measured_width_x_depth_mm', 'note'});
    end
    writetable(T, fpath);
    fprintf('Saved -> %s\n', fpath);
end

function tk_results_csv(S, fpath)
% results_by_dataset.csv: the plain-language numbers, one row per dataset (V1 .. V5 first).
% members_found = true members matched whole (blank without truth); members_built = every member S4 built.
    rd = @(v, k) arrayfun(@(x) string(tk_ifelse(isfinite(x), num2str(round(x, k)), '')), v(:));   % blank = not available
    T = table(string({S.name})', rd([S.noise_mm], 1), rd([S.missing_pct], 1), rd([S.found], 0), rd([S.n_members], 0), rd([S.typ_len_pct], 3), ...
              rd([S.typ_w_mm], 2), rd([S.typ_d_mm], 2), rd([S.runtime_s], 1), string({S.verdict})', ...
              'VariableNames', {'dataset', 'noise_mm', 'missing_pct', 'members_found', 'members_built', 'median_length_error_pct', ...
                                'median_width_error_mm', 'median_depth_error_mm', 'runtime_s', 'verdict'});
    writetable(T, fpath);
    fprintf('Saved -> %s\n', fpath);
end

function pg = tk_summary_md(S, fpath, ver)
% SUMMARY.md, generated from the numbers; returns the page-1 text of Takeaways.pdf.
    T = S([S.has_truth]);  U = S(~[S.has_truth]);  R = tk_rules();
    good = T(strcmp({T.key}, 'good'));  weak = T(~strcmp({T.key}, 'good'));
    % ---- headline
    if isempty(T)
        head = 'None of these datasets has a known true shape, so accuracy cannot be checked; the files list what was measured.';
    else
        if ~isempty(good)
            head = sprintf(['On the synthetic test bridge the method is reliable on %s (up to %s mm of noise and %s %% of the points ' ...
                            'missing): it found all %d members, every length within %s %% and every size within %s mm.'], ...
                           tk_list({good.short}), tk_num(max([good.noise_mm])), tk_num(max([good.missing_pct])), max([good.n_true]), ...
                           tk_num(max([good.worst_len_pct])), tk_num(max([good.worst_size_mm])));
        else
            head = 'On the synthetic test bridge no dataset met the "Reliable" description.';
        end
        for i = 1:numel(weak)
            w = weak(i);
            rest = strtrim(regexprep(w.sentence, ['^' regexptranslate('escape', w.verdict) ':?'], ''));
            head = sprintf('%s At %s (%s mm noise, %s %% missing) the result is "%s": %s', head, w.short, tk_num(w.noise_mm), ...
                           tk_num(w.missing_pct), strtrim(strtok(w.verdict, '-')), rest);
        end
    end
    % ---- table
    rows = cell(numel(S), 7);
    for i = 1:numel(S)
        s = S(i);
        if s.has_truth
            rows(i, :) = {s.tick, [tk_num(s.noise_mm) ' mm'], [tk_num(s.missing_pct) ' %'], sprintf('%s of %d', tk_num(s.found), s.n_true), ...
                          [tk_num(s.typ_len_pct) ' %'], sprintf('%s / %s mm', tk_num(s.typ_w_mm), tk_num(s.typ_d_mm)), strtok(s.verdict, '-')};
        else
            rows(i, :) = {s.tick, sprintf('about %s mm (estimated)', tk_num(s.est_noise_mm)), '-', sprintf('%d built', s.n_members), '-', '-', 'No ground truth'};
        end
    end
    rows(:, 7) = strtrim(rows(:, 7));
    hdr = {'Dataset', 'Noise', 'Missing points', 'Members found', 'Typical length error', 'Typical width / depth error', 'Verdict'};
    % ---- where it breaks down
    brk = {};
    for i = 1:numel(weak)
        w = weak(i);  d = {};
        if w.found < w.n_true, d{end + 1} = sprintf('%s of %d members found (%s)', tk_num(w.found), w.n_true, tk_missing_text(w)); end
        if w.worst_len_pct > R.len_pct, d{end + 1} = sprintf('the worst length (%s) is off by %s %% (%s mm)', w.worst_name, ...
                                                             tk_num(abs(w.worst_signed_pct)), tk_num(abs(w.worst_mm))); end
        if w.worst_size_mm > R.size_mm, d{end + 1} = sprintf('the worst size (%s) is off by %s mm', w.worst_size_name, tk_num(w.worst_size_mm)); end
        if w.n_size_nan > 0, d{end + 1} = sprintf('%d sizes could not be measured', w.n_size_nan); end
        if w.typ_len_pct > R.len_pct, d{end + 1} = sprintf('lengths are typically off by %s %%', tk_num(w.typ_len_pct)); end
        brk{end + 1} = sprintf('%s (%s mm noise, %s %% missing) - %s: %s.', w.short, tk_num(w.noise_mm), tk_num(w.missing_pct), ...
                               w.verdict, tk_list(d)); %#ok<AGROW>
    end
    if isempty(brk) && ~isempty(T), brk = {'Every dataset with a known true shape met the "Reliable" description.'}; end
    % ---- limitations (numbers from the scores)
    gh = T(isfinite([T.ghost_removed_pct]) & [T.ghost_removed_pct] < 90);
    if isempty(gh)
        ghost = '**Stray "ghost" points attached to the bridge.** None were left over in these datasets.';
    else
        ghost = sprintf(['**Stray "ghost" points attached to the bridge are mostly left in.** Only %s of all ghost points in ' ...
                         'the scan are removed on %s. Separately, %s of the points inside the bridge members are not bridge surface ' ...
                         '(stray ghost points, ground, plants or points floating in the air).'], ...
                        tk_list(compose('%s %%', string(arrayfun(@tk_num, [gh.ghost_removed_pct], 'UniformOutput', false)))), tk_list({gh.short}), ...
                        tk_list(compose('%s %%', string(arrayfun(@tk_num, [gh.clutter_pct], 'UniformOutput', false)))));
    end
    pc = {};
    for i = 1:numel(T), for q = 1:numel(T(i).pieces), pc{end + 1} = sprintf('%s on %s', T(i).pieces{q}, T(i).short); end, end %#ok<AGROW>
    if isempty(pc)
        frag = '**Members broken into pieces.** None in these datasets.';
    else
        frag = sprintf(['**Members broken into pieces.** When a gap in the scan is longer than the method can bridge, a member comes out ' ...
                        'in pieces: %s.'], tk_list(pc));
    end
    lim = {['**Synthetic ground cuts through the bottom chord.** In the test data the ground surface passes through the bottom chord, ' ...
            'so some bottom-chord points cannot be told apart from ground. This comes from how the test data were made; regenerating ' ...
            'them with about 0.3 m of ground clearance would remove it.'], ghost, frag, ...
           '**Round members are not handled.** The method fits flat faces and box-shaped members only; pipes and other cylinders are future work.', ...
           sprintf(['**Tolerances are still to be set with Dr. Clayton.** "Reliable", "Usable with care" and "Unreliable" are plain ' ...
                    'descriptions from simple rules: Reliable = all members found, every length within %g %% and every size measured and within %g mm; ' ...
                    'Usable with care = all members found and the typical errors within those limits; otherwise Unreliable. ' ...
                    'They are not engineering tolerances.'], R.len_pct, R.size_mm), ...
           '**Synthetic data only so far.** The method has not yet been checked against a real drone scan of a measured bridge.'};
    % ---- write
    L = {'# Takeaways: from a drone scan to bridge members', '', ...
         sprintf('*Generated by S5_Verify v%s from the S5 results; every number below is computed, none is typed by hand.*', ver), '', ...
         '## Headline', '', head, '', '## Results by dataset', '', ...
         ['| ' strjoin(hdr, ' | ') ' |'], ['|' repmat('---|', 1, numel(hdr))]};
    for i = 1:size(rows, 1), L{end + 1} = ['| ' strjoin(rows(i, :), ' | ') ' |']; end %#ok<AGROW>
    L = [L, {'', ['"Noise" is how far the scanned points scatter around the true surface; "missing points" is the share of the ' ...
                  'surface the scan did not capture. "Typical" is the middle value over the members found.'], '', '## Where it breaks down', ''}];
    for i = 1:numel(brk), L{end + 1} = ['- ' brk{i}]; end %#ok<AGROW>
    if ~isempty(U), L{end + 1} = sprintf('- %s: no known true shape, so the measurements are listed but not checked.', tk_list({U.short})); end
    L = [L, {'', '## Limitations', ''}];
    for i = 1:numel(lim), L{end + 1} = ['- ' lim{i}]; end %#ok<AGROW>
    L = [L, {'', '## Figures', ''}];
    if ~isempty(T), L{end + 1} = '- [Accuracy vs data quality (all datasets)](04_accuracy_vs_data_quality.png)'; end
    for i = 1:numel(S)
        s = S(i);
        lk = sprintf('- %s: [report card](%s/05_report_card.png), [what it found](%s/01_what_it_found.png)', s.tick, s.name, s.name);
        if s.has_truth, lk = sprintf('%s, [measured vs actual](%s/02_measured_vs_actual.png)', lk, s.name); end
        L{end + 1} = sprintf('%s, [how it works](%s/03_how_it_works.png), [member table](%s/member_measurements.csv)', lk, s.name, s.name); %#ok<AGROW>
    end
    L = [L, {'- [All of the above as one handout](Takeaways.pdf); numbers: [results_by_dataset.csv](results_by_dataset.csv)', ''}];
    fid = fopen(fpath, 'w');
    if fid < 0, error('S5_Verify: cannot write %s', fpath); end
    fprintf(fid, '%s\n', L{:});
    fclose(fid);
    fprintf('Saved -> %s\n', fpath);
    if ~isempty(U), brk{end + 1} = sprintf('%s: no known true shape, so the measurements are listed but not checked.', tk_list({U.short})); end
    pg = struct('head', head, 'hdr', {hdr}, 'rows', {rows}, 'brk', {brk}, ...
                'foot', sprintf(['Verdict words are plain descriptions from simple rules (Reliable = all members found, every length ' ...
                                 'within %g %%, every size measured and within %g mm), not engineering tolerances; those are still to be set with ' ...
                                 'Dr. Clayton.'], R.len_pct, R.size_mm));
end

function tk_readme(S, fpath)
% README_FIRST.txt: what each file is, one line each, in the order to look at them.
    T = S([S.has_truth]);
    first = S(1).name;
    iv3 = find(strcmp({T.short}, 'V3'), 1);  if ~isempty(iv3), first = T(iv3).name; end
    L = {'TAKEAWAYS - plain-language results of the drone-scan-to-bridge-members pipeline (written by S5_Verify).', '', ...
         'Look at the files in this order:', ...
         '  1. Takeaways.pdf                    - everything below in one printable handout', ...
         '  2. SUMMARY.md                       - one page: headline, results table, where it breaks down, limitations', ...
         '  3. 04_accuracy_vs_data_quality.png  - how the results change as the scan gets noisier (V1 clean to V5 very noisy)', ...
         '  4. results_by_dataset.csv           - the numbers behind the summary, one row per dataset', ...
         sprintf('  Then one folder per dataset (start with %s):', first), ...
         '  5. 05_report_card.png               - big numbers and a one-line verdict for that dataset', ...
         '  6. 01_what_it_found.png             - the members found, drawn on the scan, with their measured lengths', ...
         '  7. 02_measured_vs_actual.png        - measured vs true length and size of every member (only when the true shape is known)', ...
         '  8. 03_how_it_works.png              - the five steps from raw scan to members, in pictures', ...
         '  9. member_measurements.csv          - every member: measured and true length, size and difference', '', ...
         'The verdict words (Reliable / Usable with care / Unreliable) are plain descriptions from simple rules, not engineering tolerances.', ...
         'Technical outputs (scores, DXF wireframes, report figures) are in S5_verify/, S5_summary/ and the S1_* .. S5_* files.'};
    fid = fopen(fpath, 'w');
    if fid < 0, error('S5_Verify: cannot write %s', fpath); end
    fprintf(fid, '%s\n', L{:});
    fclose(fid);
    fprintf('Saved -> %s\n', fpath);
end

%% ---- the handout (base MATLAB: exportgraphics 'Append') ------------------------------------------

function tk_pdf(S, tk, pg)
% Takeaways.pdf: page 1 = summary text; page 2 = figure 04; then per dataset the report card, what it
% found and measured vs actual; last, figure 03 of V3 (else the middle truth dataset).  [v1.2 fix]
% Every page is 13.33 x 7.5 in (a 16:9 slide), each PNG scaled to fit and centred.
    pdf = fullfile(tk, 'Takeaways.pdf');
    if isfile(pdf), delete(pdf); end
    tk_pdf_page1(pdf, pg);
    p04 = fullfile(tk, '04_accuracy_vs_data_quality.png');
    if isfile(p04), tk_pdf_page(pdf, p04); end
    for i = 1:numel(S)
        for nm = {'05_report_card.png', '01_what_it_found.png', '02_measured_vs_actual.png'}
            p = fullfile(tk, S(i).name, nm{1});
            if isfile(p), tk_pdf_page(pdf, p); end
        end
    end
    T = S([S.has_truth]);
    k = find(strcmp({T.short}, 'V3'), 1);
    if isempty(k) && ~isempty(T), k = ceil(numel(T) / 2); end
    if ~isempty(k), p = fullfile(tk, T(k).name, '03_how_it_works.png'); elseif ~isempty(S), p = fullfile(tk, S(1).name, '03_how_it_works.png'); else, p = ''; end
    if isfile(p), tk_pdf_page(pdf, p); end
    fprintf('Saved -> %s\n', pdf);
end

function tk_pdf_page(pdf, png)
% One handout page: a saved PNG (200 dpi) scaled to fit a fixed 13.33 x 7.5 in page and centred.
    I = imread(png);  W = 13.33;  H = 7.5;
    w = size(I, 2) / 200;  h = size(I, 1) / 200;  k = min([W / w, H / h]);
    f = tk_fig(W, H);
    ax = axes(f, 'Units', 'inches', 'Position', [(W - k * w) / 2, (H - k * h) / 2, k * w, k * h]);
    image(ax, I);  axis(ax, 'image');  axis(ax, 'off');
    exportgraphics(f, pdf, 'ContentType', 'image', 'Resolution', 200, 'Padding', 'figure', 'Append', isfile(pdf));
    close(f);
end

function tk_pdf_page1(pdf, pg)
% Page 1: the summary (headline, table, where it breaks down) on its own 13.33 x 7.5 in page.
    W = 13.33;  H = 7.5;  tw = W - 0.4;
    [f, cv] = tk_fig(W, H);
    y = H - 0.5;
    text(cv, 0.4, y, 'Takeaways', 'FontSize', 24, 'FontWeight', 'bold', 'Color', [0.1 0.1 0.1]);
    y = y - 0.45;
    text(cv, 0.4, y, 'From a drone scan to bridge members: what worked, and where it stops working', 'FontSize', 13, 'Color', [0.3 0.3 0.3]);
    y = y - 0.55;
    L = tk_wrap(pg.head, 150);
    text(cv, 0.4, y, L, 'FontSize', 12, 'VerticalAlignment', 'top', 'Color', [0.1 0.1 0.1], 'Interpreter', 'none');
    y = y - 0.205 * numel(L) - 0.35;
    text(cv, 0.4, y, 'Results by dataset', 'FontSize', 15, 'FontWeight', 'bold', 'Color', [0.1 0.1 0.1]);
    y = y - 0.35;
    cx = 0.4 + [0 2.6 5.2 6.6 8.8];  cols = [1 2 4 5 7];                % [v1.2 fix] headers name both values
    hd = {'Dataset', 'Noise / missing', 'Found', 'Typical length error', 'Verdict'};
    for q = 1:numel(cols), text(cv, cx(q), y, hd{q}, 'FontSize', 12, 'FontWeight', 'bold', 'Color', [0.3 0.3 0.3]); end
    cw = [diff(cx), tw - cx(end)] - 0.1;                              % column widths (in), 12 pt = about 11 characters / in
    for i = 1:size(pg.rows, 1)
        y = y - 0.27;  nl = 1;
        for q = 1:numel(cols)
            t = pg.rows{i, cols(q)};
            if cols(q) == 2 && ~any(strcmp(pg.rows{i, 3}, {'-', ''})), t = [t ' / ' pg.rows{i, 3}]; end
            Lc = tk_wrap(t, max(4, floor(cw(q) * 11)));  nl = max(nl, numel(Lc));
            for j = 1:numel(Lc)
                text(cv, cx(q), y - 0.21 * (j - 1), Lc{j}, 'FontSize', 12, 'Color', [0.1 0.1 0.1], 'Interpreter', 'none');
            end
        end
        y = y - 0.21 * (nl - 1);
    end
    y = y - 0.55;
    text(cv, 0.4, y, 'Where it breaks down', 'FontSize', 15, 'FontWeight', 'bold', 'Color', [0.1 0.1 0.1]);
    y = y - 0.3;
    for i = 1:numel(pg.brk)
        L = tk_wrap(pg.brk{i}, 145);
        text(cv, 0.4, y, [{['- ' L{1}]}, strcat({'  '}, L(2:end))], 'FontSize', 12, 'VerticalAlignment', 'top', ...
             'Color', [0.1 0.1 0.1], 'Interpreter', 'none');
        y = y - 0.205 * numel(L) - 0.12;
    end
    L = tk_wrap(pg.foot, 155);
    text(cv, 0.4, 0.35 + 0.19 * numel(L), L, 'FontSize', 12, 'VerticalAlignment', 'top', 'Color', [0.4 0.4 0.4], 'Interpreter', 'none');
    if y < 0.35 + 0.19 * numel(L) + 0.1, warning('S5:tkPage1', 'Takeaways.pdf page 1 text may overlap the footer.'); end
    exportgraphics(f, pdf, 'ContentType', 'image', 'Resolution', 200, 'Padding', 'figure');
    close(f);
end

function s = ternary_str(c, a, b)
    if c, s = a; else, s = b; end
end
