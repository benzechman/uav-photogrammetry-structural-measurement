%% ========================================================================
%  S3 / 4  -  SURFACE PATCHES: NORMALS, REGION GROWING, PATCH FEATURES
%  Script file : S3_SurfacePatches.m
%  Version     : 1.1   (2026-09-26, audit fixes to 1.0; consumes S1_LoadClean v5.2 /
%                        S2_Segment v5.2 outputs)
%  CHANGELOG 1.0 -> 1.1  (audit of 14 findings, 12 distinct; each reproduced
%  before fixing; harness test_S3.m V1-V5 unchanged: patch_id bit-identical
%  on V1-V5, purity/straddle/coverage/assigned/F1 identical, resume_ok 1)
%    - 3.2c(iv) off-plane pool points.  assign_pool_to_faces has no plane gate
%      and refine_faces rescues only groups that form planes >= 45 pts, so
%      2269/1491/986/552/690 pool points (V1-V5; V1 = 33 % of the pool) sat
%      > 3 sigma_pre off their host face's core plane with no trace.  Now
%      always marked (assign_step 6; patch_table n_off_plane, off_plane_frac;
%      review flag NON_PLANAR at >= NON_PLANAR_FRAC and >= MIN_REGION_PTS:
%      26/18/8/3/9 patches).  MOVING them into one residual face per sub-patch
%      (the proposed fix) is RESIDUAL_FACE_ENABLED, default false: it gave
%      straddle V1/V2/V3 2/0/0 (V4 1) and mixed 7/3/0 because the residual
%      points are the joint-zone member errors (residual-face member purity
%      .55-.80 on V1), a minority in the host face, a majority once isolated.
%    - union_rms_change_m compared the PCA RMS of the union with the ROBUST
%      rms_m (>= the PCA RMS; up to 6.7 mm on V1).  Both sides now use sqrt(l3)
%      of the same moments (new column pca_rms_m, local moment_l3): the
%      attribute rises by a median 2.2/1.4/0.2/0.05/0.04 mm on V1-V5.  It can
%      still be < 0 legitimately (union MS is a weighted mean, not >= the max).
%    - Normal conditioning (3.3).  normal_cond = sqrt(l2/l3) of the final
%      refit; ILL_COND_NORMAL < 3 (0/2/27/72/127 patches), conf_normal =
%      clip((cond-1)/2) as a 5th confidence component (geometric mean of 5),
%      face_class "undefined" and adjacency normal_angle_deg NaN below 2
%      (0/0/5/32/74 patches; 0/0/16/83/234 of 331/342/286/288/365 pairs).
%      Median confidence .740/.836/.881/.887/.880 -> .786/.867/.879/.835/.771.
%      NOTE: a strip of width w under noise sigma has cond ~ w/(sqrt(12) sigma),
%      so at V4-V5 noise most member faces are ill-conditioned by this rule.
%    - DEGENERATE_PLANE (l2 <= 1e-6 l1 or len_v < s_grid): conf_planarity and
%      confidence 0, face_class "undefined".  V3: one 27-pt 0.96 x 0.034 m strip
%      (confidence .968 -> 0); synthetic collinear line: 1.000 "front" -> 0.
%    - Checkpoints.  EDGE_BAND_C joins STAGE1_NAMES (RUN_STAGE = 2 with
%      EDGE_BAND_C = 0.2 was accepted silently; now the named stage-1 error).
%      identity.struct_cid (S2 cluster id of every S3 point) fingerprints the
%      pair: an S2 with one structure point moved (same counts) gave "Index in
%      position 1 is invalid" at RUN_STAGE = 2; now the named "different S1/S2
%      pair" error.  (The RUN_STAGE = 3 stage-1 read was already checked: the
%      3.1 branch runs load_checkpoint for every RUN_STAGE >= 2; a foreign
%      S3_stage1.mat gave the named n_points error in 1.0 too.  Unchanged.)
%    - member_patch now follows leftover absorption (host patch's piece) and
%      each leftover face gets a piece of its own: 362/138/61/307/966 patch
%      points had member_patch 0.  Invariant: patch_id > 0 <=> member_patch
%      > 0, one piece per patch (checked V1-V5).
%    - Disk moments (3.2c).  disk_sums chunks own rows (rows x candidates <=
%      5e6; bounded memory, bit-identical on V1-V5 where the largest block is
%      5.8e5); SPLIT_DISK_METHOD 'auto' switches to a density-independent
%      grid accumulation (cell r_d/12) above 5000 mean candidates per point
%      (V1-V5: 741-952, so exact).  Exact path vs brute force: 30 random
%      clouds (+ far origin) and a crowded-cell chunk test, max error 6e-14.
%      Forced 'grid': see SPLIT_DISK_GRID_DIV.  6x-density V1 replica: auto
%      stays exact (3289); switch forced at 1000 -> 12 of 474 regions grid.
%    - Noise floors.  sigma_loc, sigma_pre and sigma_s3 >= SIGMA_FLOOR_SGRID
%      = 0.03 s_grid (S1 SOR_SIGMA_FLOOR pattern).  Never binds on V1-V5
%      (sigma_pre >= .07 s); a noise-free gridded test member had sigma_loc =
%      sigma_pre = 0 (every band 0) and sigma_s3 = eps in 1.0.  Patches below
%      MIN_REGION_PTS go back to the leftover pool before leftover absorption
%      and again before renumbering (0 on V1-V5).
%    - grow_regions logged dissolved POINTS once per dissolved attempt;
%      dissolved points are re-seeded, so V1 logged 2229 for 680 distinct
%      points ('region' reference: 23453 for 4078).  The log now gives the
%      attempts and the distinct points left in no region.
%    - QA figure: no cluster with >= 3 structure points (or no structure at
%      all) crashed in cross() after S3_patches.mat was written (synthetic
%      tiny-cluster and no-structure inputs); now a fixed X-Z view.  Grey
%      adjacency edges where a normal is undefined.
%    - QN_CONST comment: self-test values are 1.037 (n = 51) and 1.032
%      (n = 2001, one draw), not ~1.07 / ~1.00.
%    - THETA_DEG re-swept 20/15/10/5 on the 1.1 code (SWEEP 2026-09-25 block
%      at THETA_DEG): tuned on V1-V3, tested on V4-V5, 15 kept (the only value
%      with no straddle on any set); the block records why Khaloo's 10 / 4 deg
%      do not transfer to k = 50 PCA normals on 0.12-0.30 m faces.  Comment
%      only: the default and every output are unchanged.
%  CHANGELOG 1.0 (first build against SPEC_S3.md; every finding below was measured on the real
%  V1-V5 S1/S2 v5.2 outputs with the fixed harness test_S3.m or its truth)
%    - KHALOO GROWTH WRAPS THE TRUSS.  With plain PCA normals at k = 50 the
%      neighbourhood (3.9 s_grid = 0.13-0.18 m) is wider than every member
%      face, so normals rotate SMOOTHLY across edges and point-referenced
%      growth (THETA 15) chains front -> edge -> side -> next member: V1 grows
%      ONE region of 19321 / 19558 points (Khaloo's DetMM normals keep edges
%      sharp; PCA does not).  'region' reference instead fragments faces into
%      391 regions (4310 growth attempts dissolved, 4078 points in no region)
%      and gives 22/9/10 straddles on V1-V3.
%      So the grown regions are treated as CONTAINERS and 3.2c does the work:
%      (i) the SPEC in-plane direction split on the region's PCA plane (for the
%      wrapped truss region that is the truss plane) separates members;
%      (ii) a planarity guard cuts every member sub-patch into planar faces.
%    - Faces by PLANES, not normals.  A normal-mode split (k = 50, then the
%      k = 15 subset) left 40 % of the points off their face plane: most of a
%      0.12-0.20 m face lies within one neighbourhood radius of an edge (only
%      1083 of 2261 V1 chord-front points have a k = 15 normal within 15 deg of
%      the face normal).  Sequential plane extraction inside ONE member piece
%      (Noichl 9.8 RANSAC idea, deterministic hypotheses) finds front / back /
%      top / bottom / side faces from the points themselves.
%    - JOINT points (35 % of V1-V3 structure at r_d = 0.30 m) decide purity.
%      The SPEC centre-line rule alone (nearest sub-patch centre line within
%      half-width + 2 sigma) cannot see depth: a chord front (|y| = 0.15 m) and
%      the brace front (0.08 m) that crosses it project onto the same strip,
%      and a chord end cap lies 2 cm off an end-post face (V1: 10-16 straddles).
%      It now selects CANDIDATES only; a point inside one candidate strip joins
%      it, a contested point is claimed by face growth on the face PLANES
%      (3 sigma_pre), the rest by constrained label propagation (joint_attach).
%    - Absorption: the SPEC 3.2b rule (nearest assigned point, local plane <=
%      max(CD_th, 3 sigma)) runs into the grown regions before 3.2c; run after
%      the split it was the main error source (27 % of its points wrong on V1)
%      because CD_th at k = 50 is ~5 cm.  A strict patch-plane pass handles the
%      few leftovers after the split.
%    - Dev fixes found by MATLAB repro: merge_small's early 'return' skipped the
%      final small-piece drop (a 3-core-point sub-patch straddled on V3);
%      three vector-orientation traps (x(rowvec) on a 1-row neighbour list
%      returns a COLUMN) fixed with explicit reshape; pair enumeration,
%      nearest_in_set, knn_exact_idx and disk_sums brute-force verified (81/81
%      random clouds identical; far-origin k-NN identical indices).
%  ========================================================================
%  PIPELINE MAP (Fall 2026 restructure: old Stages 1-6 -> S1-S4, + S5)
%    S1  S1_LoadClean        load, fixed origin, spacing, point-level cleaning
%    S2  S2_Segment          ground removal, object clustering, clutter rejection
%    S3  S3_SurfacePatches   3.1 normals | 3.2 region growing | 3.3 patch features   <-- THIS
%    S4  S4_MemberModel      patches -> members (axis, endpoints, length, section, type)
%    S5  S5_Verify           score S1-S4 against synthetic ground truth (V1-V5)
%  ========================================================================
%  PURPOSE
%    Cut every S2 structure cluster into PLANAR surface patches that each lie
%    on ONE member (over-segmentation is deliberate: Noichl 9.8, "wrongly
%    joined clusters cannot be separated downstream"; S4 merges), and describe
%    every patch (plane, frame, extent, confidence) and every patch-to-patch
%    contact: the node / edge attributes S4 needs.
%
%  INPUT   : S1_clean.mat     pts_clean (n x 3 local), spacing (s_grid, rho), origin, meta
%            S2_segments.mat  label (1 = structure), cluster_id, noise_sigma, meta
%            default: newest <script_dir>/outputs/*/S2_segments.mat whose folder
%            also holds S1_clean.mat; PIPELINE_S1_FILE / PIPELINE_S2_FILE override
%            (if only one is given the other is the same-named file in its folder)
%  OUTPUT  : <out_dir>/S3_patches.mat       patch_id (n x 1, 0 = unassigned / not structure),
%                                           patch_table, adjacency, params, spacing, meta,
%                                           is_joint, offset_flag, offset_m, member_patch
%                                           (3.2c member-level piece of each point; > 0
%                                           exactly where patch_id > 0, one per patch),
%                                           assign_step (1 on a face plane, 2 pool, 3 joint,
%                                           4 leftover absorbed, 5 leftover face, 6 pool
%                                           point off every plane of its sub-patch),
%                                           region_pre, step_log
%            <out_dir>/S3_stage1.mat        checkpoint after 3.1 (normals, features, k-NN)
%            <out_dir>/S3_stage2.mat        checkpoint after 3.2 (patch_id, regions, joints)
%            <out_dir>/S3_patch_table.csv   one row per patch
%            <out_dir>/S3_step_log.csv      one row per step (house per-step log)
%            <out_dir>/S3_qa_figure.png     2 x 2 QA figure
%            out_dir = folder of the S2 file unless PIPELINE_OUTPUT_DIR is set
%  RUN_STAGE  1 = 3.1 -> 3.2 -> 3.3 (default) | 2 = 3.2 -> 3.3 from S3_stage1.mat |
%             3 = 3.3 from S3_stage2.mat.  A resumed run reproduces the full run
%             bit-for-bit; a stage-<=k parameter that differs from the checkpoint
%             is an error naming it (NORMAL_K with RUN_STAGE = 2 fails; THETA_DEG
%             with RUN_STAGE = 2 is free, which makes the theta sweep cheap).
%  ========================================================================
%  WHAT S3 DOES, AND WHAT IT DELIBERATELY DOES NOT DO
%    3.1  Per point, within its own S2 cluster: exact k = 50 nearest neighbours
%         (Khaloo & Lattanzi 2017; S1 knn_exact widening), 1/m covariance of the
%         point + its k neighbours, normal = eigenvector of lambda3 (batched
%         pageeig, cross-checked against eig every run), Pauly curvature and the
%         Weinmann (2015) eigen-features.  Weinmann's eigenentropy-optimal k is
%         computed on a 2000-point subsample and REPORTED only.
%    3.2  Khaloo region growing per cluster: seeds in ascending curvature (ties
%         by index); a neighbour joins when CD <= median + 2 Qn and ED <= median
%         (both from the current point's own k-NN, precomputed) and the normal
%         angle <= THETA_DEG; regions < MIN_REGION_PTS dissolve.
%    3.2b Residual absorption (SPEC rule) into the grown regions.
%    3.2c (i)   in-plane direction split of each region (SPEC 3.2c steps 1-5):
%               region PCA plane, per-point direction phi and linearity L in a
%               disk r_d, direction-constrained growth, JOINT points held back,
%               sub-patches < SPLIT_MIN_PTS merged or turned into JOINT points;
%         (ii)  planarity guard: sequential plane extraction inside each member
%               sub-patch -> planar faces (components at the link distance);
%         (iii) JOINT attachment: SPEC centre-line strips give candidates; one
%               candidate -> that member; contested -> face growth on the face
%               planes, then constrained label propagation;
%         (iv)  points of a sub-patch off every face take the face of that
%               sub-patch whose plane is nearest; off-plane groups >= 45 points
%               become faces of their own; what is still off-plane is marked
%               (assign_step 6, NON_PLANAR; optionally a residual face);
%               patches < MIN_REGION_PTS -> pool; leftovers: strict patch-plane
%               pass, then small faces of their own.  Ids 1..P by cluster, then size.
%    3.3  Per patch: plane (PCA + robust refit), RMS, inlier ratio, area (cells
%         and hull), UVW frame, extents, orientation, normal conditioning,
%         confidence (5 components: SPEC's 4 + conf_normal), review flags;
%         patch adjacency (normal angle, centroid gap, union-refit RMS change,
%         contacts, direction angle, plane offset); Zhao offset flag per point.
%
%    S3 does NOT fit cylinders.  PLANAR ONLY (locked decision 6): round members /
%    pipes are future work (a cylinder fitter would take the 3.2c member pieces
%    and add radius + axis columns to patch_table).
%    S3 does NOT merge patches into members, fit axes, or type members: S4.
%    (member_patch, the 3.2c member-level piece, is saved as a hint: with the
%    planarity guard OFF those pieces score straddle 0, coverage 1.000 and
%    seg_F1 0.39-0.67 on V1-V5, but they are multi-face, not planar.)
%    S3 does NOT cross S2 clusters: a patch never spans two cluster_ids, and only
%    label == 1 points with a cluster_id are touched (patch_id = 0 elsewhere).
%    S3 does NOT use colour.  RGB_c is never loaded (class-coded answer key).
%    S3 does NOT delete points.  offset_flag and review_flag are advisory; S4
%    decides.  Attached ghost blobs / reclaimed ground on V4-V5 stay in patches
%    (clutter_in_patches 0.18 / 0.28 = the S2 burden, not removed here).
%
%  NOISE ESTIMATES (logged next to each other; measured V1-V5, true jitter
%  0.002 / 0.006 / 0.012 / 0.022 / 0.035 m)
%    sigma_S2  S2.noise_sigma (k = 20 plane): .0099/.0132/.0188/.0241/.0239 -
%              biased high on V1-V2, low on V5.  NOT used by S3 decisions.
%    sigma_loc 1.4826 MAD of the residual to the 10-NN plane: .0045/.0086/.0129/
%              .0159/.0174.  Used ONLY for the 3.2c joint-strip tolerance and
%              the face-extraction band (nothing planar exists yet).
%    sigma_pre SPEC sigma_s3 estimator over the extracted face planes (before
%              pool points join): ~.002/.008/.016/.028/.032.  Used by the joint
%              plane test, face clean-up, refinement and leftover absorption.
%    sigma_s3  SPEC 3.3 estimator over the final patches (>= 100 pts): used by
%              every 3.3 inlier / planarity / flag test (the header's answer to
%              "which one is used": sigma_s3).
%    All three are floored at SIGMA_FLOOR_SGRID = 0.03 s_grid (v1.1; never
%    binds on V1-V5).
%
%  SCALE-FREE PARAMETERS
%    Every distance is a multiple of spacing.s_grid (S1) or of a noise sigma and
%    is logged in metres AND in s_grid; counts (k, n_min) transfer unchanged.
%    One deliberate physical (metre) exception, a member-width scale like S2's
%    MEMBER_HALF_DEPTH_M:
%      SPLIT_R_MIN_M  the 3.2c direction radius must exceed ~1.5 x the widest
%                     member face strip (0.20 m chord front), else the disk, not
%                     the strip, sets the neighbourhood shape (SPEC 3.2c).
%    SPEC-fixed physical values: OFFSET_MIN_M (Zhao T_z 0.05 m); angles.  Paper
%    radii convert by r_mine = r_paper * sqrt(rho_paper / rho_mine).
%
%  KNOWN RISK AND k RECOMMENDATION (report only; NORMAL_K stays 50, locked)
%    The k = 50 radius (3.0-3.9 s_grid = 0.126-0.135 m measured) is wider than
%    brace fronts (0.12 m), post fronts (0.16 m) and brace sides (0.16 m).
%    Edge band (curvature > 0.11): 35 / 41 / 55 / 70 / 84 % of structure on
%    V1-V5.  Weinmann k_opt median 12 / 13 / 14 / 17 / 15 (p90 24/28/35/100/100),
%    75-98 % of points prefer k < 50; normals k = 50 vs k_opt differ by a median
%    13.5 / 14.2 / 15.7 / 20.9 / 29.7 deg.  So the eigenentropy criterion wants
%    k ~ 12-17.  BUT this pipeline is best at k = 50 (harness, V1/V2/V3
%    straddles: k = 50 0/0/0, k = 30 8/5/1, k = 20 11/14/2): the wide
%    neighbourhood is what makes growth wrap whole members, which 3.2c then
%    splits by direction.  Recommendation: keep NORMAL_K = 50 for 3.1/3.2; the
%    sharp k = 15 subset (FACE_K) already serves the face extraction; revisit
%    only with robust (DetMM-style) normals.
%
%  BASE MATLAB ONLY.  Neighbour search = uniform spatial hash grid copied from
%    S1 v5.2 (sqdist local-origin trick; the fixed connected_components cross-
%    cell rule in every pair enumeration).  Batched 3x3 eigen-decomposition =
%    pageeig (base MATLAB).  Components = graph/conncomp.  Percentiles = nearest
%    rank.  Randomness only via RandStream('mt19937ar', 'Seed', k).
%    matlab.codetools.requiredFilesAndProducts -> 'MATLAB'.
%  ========================================================================

clc; close all;
if exist('PIPELINE_S1_FILE', 'var'),    s1_override    = PIPELINE_S1_FILE;    else, s1_override    = ''; end
if exist('PIPELINE_S2_FILE', 'var'),    s2_override    = PIPELINE_S2_FILE;    else, s2_override    = ''; end
if exist('PIPELINE_OUTPUT_DIR', 'var'), out_override   = PIPELINE_OUTPUT_DIR; else, out_override   = ''; end
if exist('PIPELINE_PARAMS', 'var'),     param_override = PIPELINE_PARAMS;     else, param_override = struct(); end
clearvars -except s1_override s2_override out_override param_override
t_start = tic;

%% ---- CONFIGURATION -----------------------------------------------------
SCRIPT_VERSION = '1.1';
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir), script_dir = pwd; end
cfg_pre__ = who;            % everything defined below (to the next %% block) is a configuration value

% --- Input / output -------------------------------------------------------
%  INPUT_MODE = 'folder' : newest <script_dir>/outputs/*/S2_segments.mat whose
%                          folder also holds S1_clean.mat (choice printed)
%  INPUT_MODE = 'file'   : use S2_FILE (and S1_FILE, or S1_clean.mat beside S2_FILE)
%  PIPELINE_S1_FILE / PIPELINE_S2_FILE / PIPELINE_OUTPUT_DIR override all of these.
INPUT_MODE = 'folder';
S2_FILE    = fullfile(script_dir, 'outputs', 'greenway_truss_footbridge_V3_MODERATE', 'S2_segments.mat');
S1_FILE    = '';            % '' = S1_clean.mat in the folder of S2_FILE
OUTPUT_DIR = '';            % '' = folder of the S2 file
RUN_STAGE  = 1;             % 1 | 2 | 3  (see header)

% --- 3.1 normals, curvature, eigen-features -------------------------------
NORMAL_K = 50;              % Khaloo & Lattanzi 2017 (k = 50 throughout; locked decision 2).  A neighbour COUNT:
                            %   transfers between densities unchanged (radius ~ sqrt(k/pi) s_grid = 3.99 s; measured
                            %   median 3.9/3.8/3.5/3.4/3.0 s_grid on V1-V5).  Neighbourhood = the point + its k nearest
                            %   (m = k + 1), 1/m covariance.  SWEEP (harness, V1/V2/V3 straddle | V1 purity):
                            %   50 -> 0/0/0 | 0.982;  30 -> 8/5/1 | 0.982;  20 -> 11/14/2 | 0.984.  Kept (see header).
KOPT_REPORT    = true;      % Weinmann et al. 2015 eigenentropy-optimal k: REPORT ONLY (locked decision 2)
KOPT_SUBSAMPLE = 2000;      % query points (the report is a distribution; runtime), seed KOPT_SEED
KOPT_RANGE     = 10:100;    % Weinmann 2015: k = 10..100, step 1 (counts: scale-free)
KOPT_SEED      = 31;        % RandStream('mt19937ar') seed of the k_opt subsample
EDGE_BAND_C    = 0.11;      % diagnostic only: curvature > 1/3 of the isotropic 1/3 = "edge band" (SPEC 3.1)

% --- 3.2 Khaloo region growing --------------------------------------------
THETA_DEG = 15;             % the single user parameter of Khaloo growth (Khaloo & Lattanzi 2017: 10 deg on real
                            %   infrastructure scans, 4 deg on clean planar data; notes B: start at 10, sweep 20/15/10/5).
                            %   Also the parallel-plane guard angle of the face extraction (3.2c ii).
%  SWEEP 2026-09-25 (session date; runs 2026-09-26 on this v1.1 code with the fixed harness test_S3.m,
%  params = struct('THETA_DEG', X), one MATLAB process per X).  Values V1/V2/V3/V4/V5.  Rule (notes B,
%  SPEC 6): purity and straddle first, then assigned and coverage, then F1 - never visual neatness.
%    THETA  purity                    straddle     cov_min                    cov_mean                   assigned
%    20     .982/.990/.995/.997/.997  0/1/1/0/1    .988/.992/.998/.998/.979   .997/.998/1.00/1.00/.997   .998/.999/1.00/.999/.994
%    15     .982/.989/.994/.998/.999  0/0/0/0/0    .989/.992/.996/.998/.977   .997/.998/.999/1.00/.997   .998/.999/.999/.999/.994
%    10     .981/.981/.984/.987/.984  9/7/7/6/3    .985/.993/.999/.969/.998   .997/.998/1.00/.996/1.00   .998/.998/1.00/.999/.995
%     5     .982/.960/.956/.959/.974  6/21/11/9/4  .973/.962/.985/.943/.924   .992/.984/.995/.986/.972   .990/.986/.994/.993/.985
%    THETA  seg_F1 (F1_iou50 > 0)                n_patches            runtime_s (harness wall; V1 pays the JIT)
%    20     .217/.217/.212/.234/.231 (V4 .052)   74/74/77/87/116      10.0/5.6/5.3/5.4/5.3
%    15     .205/.186/.200/.209/.205 (V3 .044,   79/88/82/107/148     10.1/5.7/5.4/5.6/5.6
%                                     V4 .047)
%    10     .107/.110/.118/.115/.131 (none)      159/154/143/190/208  10.9/6.2/5.9/6.1/6.0
%     5     .067/.093/.116/.133/.205 (none)      259/185/147/173/165  12.5/6.5/6.3/6.4/5.8
%    contract_ok, resume_ok (V1) and deps = 'MATLAB' at every X.
%  Tune V1-V3: 15 is the only value that passes the straddle gate (20: 0/1/1, 10: 9/7/7, 5: 6/21/11).
%  Purity 15 vs 20 differs by <= .0007; assigned >= .998 and cov_min >= .988 at both.  20's higher seg_F1
%  (+.012/.031/.012) comes from fewer patches, the last criterion, and S3 F1 is low by design (faces x pieces
%  per member, frag_mean 8-11; S4 merges).  Test V4-V5: 15 holds (straddle 0/0, purity .998/.999, cov_min
%  .998/.977); 20 straddles on V5, 10 and 5 on both.  15 KEPT: no straddle on any set.
%    Mechanisms (scratchpad/s3/sweep/diag_theta.log): 20 grows ONE container (V1: 1 region = 98.7 % of the
%    truss; V1-V3 1-3 regions) and its 3 straddles are joint-pool patches (is_joint .91-1.00) at end-post / top
%    chord and diagonal / top chord joints inside a 14.9-18.7 k point container.  15 breaks it into 9/13/6
%    containers (94-97 % grown).  10 fragments growth (99-102 regions, 79-84 % grown): 21 of its 23 V1-V3
%    straddles sit in growth regions of <= 203 points on a joint, about half an entire region of 28-127
%    points, too small for the 3.2c direction split (SPLIT_MIN_PTS).  5 kills growth (22-30 % of V1-V3 grown,
%    V5 12 %) and leftover faces carry the load (straddling leftover faces of 86-349 points on V2 and V5).
%  WHY NOT KHALOO'S 10 / 4 DEG: the angle only transfers with the normal quality it was tuned on.  Khaloo's
%  DetMM normals have a median bias of 2.2-5.6 deg (their PCA: 10.8-12.9) and their segments (corridor walls,
%  an industrial plant, a table) are large next to a k = 50 neighbourhood, so 10 / 4 deg sits above the in-face
%  scatter and below the creases.  Here the k = 50 PCA normals (locked) average a 0.126-0.135 m radius over
%  0.12-0.30 m faces: the median scored member point is 0.046-0.053 m from an edge and only 4-5 % have an
%  edge-free neighbourhood.  Normal error vs the true face normal (harness truth boxes) is median
%  20.7/20.6/20.7/22.3/29.7 deg, within 10 deg for 25/25/24/22/14 % of the points.  Of the growth links that
%  pass CD_th and ED_th between two points of the SAME face, 64/62/59/54/40 % pass 20 deg, 51/49/46/41/29 %
%  pass 15, 35/33/31/26/17 % pass 10 and 16/15/13/10/6 % pass 5 (link angle median 14.7-25.0 deg).  At <= 10
%  deg growth therefore stops inside faces, even on V1 (2 mm jitter): the cause is edge blending at this
%  face-width / neighbourhood ratio, not noise.  So THETA sets the size of the member containers that 3.2c
%  splits, not face boundaries (3.2c ii extracts faces from planes).  Revisit towards Khaloo's values only
%  with robust, edge-preserving normals (DetMM; header k note).
THETA_REF = 'point';        % 'point' = angle to the CURRENT point's normal (Khaloo paper text; default) |
                            % 'region' = angle to the growing region's running mean normal (notes' summary).
                            %   SWEEP: 'region' straddle 22/9/10/4/6, purity .979/.985/.986/.992/.982 -> 'point' kept.
THETA_REGION_UPDATE = 50;   % 'region' mode: mean normal re-estimated every 50 additions (SPEC 3.2)
QN_CONST = 2.2219;          % Rousseeuw & Croux Qn consistency constant (Khaloo): Qn = 2.2219 x the h(h-1)/2-th
                            %   smallest |x_a - x_b| over a < b (h = floor(k/2)+1: 325 of 1225 at k = 50, i.e. the
                            %   first quartile; sort indexing, no quantile).  NO finite-sample factor (Khaloo uses the
                            %   asymptotic constant).  Self-test every run (measured, deterministic): constant -> 0;
                            %   N(0,1), n = 51 -> 1.037 (mean of 400 draws; the RC finite-sample factor 51/52.4 would
                            %   give ~1.01); n = 2001 -> 1.032 (single draw, seed 5; test tolerance +-0.1).
MIN_REGION_PTS = 15;        % Noichl 9.8 n_min = 15 (~0.016 m^2 at rho = 942).  A COUNT: scale-free.  Grown regions,
                            %   faces and leftover faces below it dissolve (logged).

% --- 3.2b residual absorption ---------------------------------------------
ABSORB_ENABLED    = true;   % SPEC 3.2b.  SWEEP: OFF -> assigned .949/.948/.941 but coverage_min .881/.908/.886/
                            %   .647/.698 (V1, V3, V4, V5 fail 0.90): the dissolved growth points are edge / joint points.
ABSORB_R_SGRID    = 3.0;    % reach = 3 s_grid ~ ED_th (median 50-NN distance ~ 0.7 x 3.99 s = 2.8 s; SPEC 3.2b)
ABSORB_KSIGMA     = 3.0;    % region pass: |d to the region's LOCAL plane| <= max(CD_th(point), 3 sigma_loc) (SPEC);
                            %   leftover pass: |d to the patch plane| <= 3 sigma_pre (3-sigma band, as S2's h_cc)
ABSORB_MAX_PASSES = 5;      % bounded passes; each moves only points adjacent to the current regions / patches

% --- 3.2c(i) in-plane direction split (Noichl-style over-segmentation) ------
SPLIT_ENABLED    = true;
SPLIT_METHOD     = 'grow';  % 'grow' (SPEC 3.2c steps 1-5) | 'histogram' (direction modes + components, SPEC 3.2c.6).
                            %   SWEEP: 'histogram' straddle 0/0/0/0/0, purity .983/.990/.994/.998/.999, cov_min
                            %   .989/.988/.998/.998/.971, F1 .205/.196/.196/.205/.209 - equivalent; 'grow' kept (SPEC).
SPLIT_MIN_PTS    = 30;      % = 2 x MIN_REGION_PTS: smaller regions are not split, and a direction sub-patch needs
                            %   >= 30 non-joint points (smaller ones merge into a same-direction neighbour or their
                            %   points become JOINT points: an 18-point sub-patch inside a V3 X-crossing straddled)
SPLIT_R_SGRID    = 6;       % direction radius r_d = max(6 s_grid, SPLIT_R_MIN_M) (SPEC 3.2c.2; corrects the notes'
SPLIT_R_MIN_M    = 0.30;    %   3 s).  PHYSICAL exception (header): a strip of width w in a disk of radius r has
                            %   L ~ 1 - (w^2/12)/(r^2/4.5); w = 0.20 m, r = 0.30 m -> L ~ 0.83.  6 s = 0.20-0.27 m on
                            %   V1-V5, so 0.30 m governs everywhere.  SWEEP (straddle V1/V2/V3 | cov_min V1-V5):
                            %   0.25 -> 0/0/4 | .991/.998/.999/.972/.981;  0.30 -> 0/0/0 | .989/.992/.996/.998/.977;
                            %   0.40 -> 0/0/2 | .967/.979/.988/.995/.992.  0.30 kept.
SPLIT_LINK_SGRID = 2.5;     % growth / component link = 2.5 s_grid (S1 FRAG / S2 CLUSTER_C linking distance)
SPLIT_ANGLE_DEG  = 15;      % Noichl delta-angle max 15 deg (axial difference to the sub-patch running mean direction)
SPLIT_L_MIN      = 0.5;     % notes 3.2c: in-plane linearity 1 - l2/l1 >= 0.5 to seed / bridge
SPLIT_SPREAD_DEG = 25;      % notes 3.2c: circular axial direction spread in the r_d disk > 25 deg -> JOINT
SIGMA_LOCAL_K    = 10;      % sigma_loc = 1.4826 MAD of each point's residual to its 10-NN plane (/sqrt(1+1/k)).
                            %   Measured V1-V5: .0045/.0086/.0129/.0159/.0174 m vs true .002/.006/.012/.022/.035
                            %   (k = 6: .0033/.0078/.0119/.0148/.0160; k = 20: .0101/.0126/.0165/.0199/.0220).
                            %   Used only before planar faces exist (joint-strip tolerance, face-extraction band).
SIGMA_FLOOR_SGRID = 0.03;   % v1.1: sigma_loc, sigma_pre and sigma_s3 >= 0.03 s_grid (S1 v5.2 SOR_SIGMA_FLOOR pattern):
                            %   on gridded / voxel-subsampled / noise-free exports the MAD collapses to ~0 and every S3
                            %   band (face band, clean-up, joint plane test, leftover band) would collapse with it.
                            %   V1-V5: sigma_loc .14-.38 s, sigma_pre .07-.73 s, sigma_s3 .20-.86 s -> never binds.
SPLIT_DISK_METHOD  = 'auto'; % v1.1: 3.2c disk moments (phi, L, spread within r_d).  'exact' = every pair within r_d (hash
                            %   grid of cell r_d, own rows chunked so rows x candidates <= 2e7: bounded memory, but time
                            %   ~ n x rho r_d^2 because r_d is floored in metres) | 'grid' = moments accumulated on a 2D
                            %   grid of cell r_d / SPLIT_DISK_GRID_DIV and summed over the cells whose centres lie within
                            %   r_d (O(n + cells x pi div^2), density-independent, error < 1 cell) | 'auto' = 'exact' unless
                            %   the mean 27-cell block holds > SPLIT_DISK_EXACT_MAX points (dense Pix4D exports).
SPLIT_DISK_EXACT_MAX = 5000; % 'auto' switch: mean candidates per point of the exact search; V1-V5 measure 556-946
                            %   (0.05-0.11 s per call), so 'auto' = 'exact' on V1-V5 (bit-identical to v1.0).
SPLIT_DISK_GRID_DIV  = 12;  % 'grid' cell = r_d / 12 (0.025 m at r_d = 0.30 m; ~453 disk cells).  SWEEP (forced 'grid',
                            %   harness V1/V2/V3 straddle | cov_min V1-V5 | seg_F1 V1-V5):
                            %    8 -> 0/0/1 | .994/.997/.996/.995/.984 | .200/.191/.198/.214/.198
                            %   12 -> 0/0/0 | .995/.994/.996/1.00/.999 | .202/.189/.194/.207/.191
                            %   16 -> 0/0/1 | .996/.995/.996/.993/.999 | .200/.186/.194/.207/.200
                            %   (exact: 0/0/0 | .989/.992/.996/.998/.977 | .205/.186/.200/.209/.205).  Not monotone in
                            %   the cell: one marginal V3 joint flips; 12 is the only tested value with no straddle.
                            %   Only used by 'auto' above 5000 candidates per point (never on V1-V5).

% --- 3.2c(ii) planarity guard: planar faces inside each member sub-patch (v1.0) ---
%  The grown regions are containers (k = 50 growth wraps members, header), so
%  a 3.2c sub-patch is one member piece with ALL its faces.  Each is cut into
%  planar faces by sequential plane extraction: hypotheses = planes through
%  the flattest points with their FACE_K normals, score = inliers within
%  FACE_KSIGMA x sigma_loc, best refit by PCA, inliers removed, repeat; a plane
%  parallel (THETA) and within two bands of an earlier one is rejected; faces
%  = components at the link distance.  Faces stay inside one sub-patch, so
%  member purity cannot change.  SWEEP: FACE_SPLIT_ENABLED = false -> member-level
%  pieces: straddle 0, coverage 1.000, F1 .600/.514/.667/.529/.391 (iou50
%  .333/.343/.593/.471/.261) but not planar (V1 sigma_s3 0.019 vs 0.0065 with
%  the guard) -> kept ON (SPEC: planar patches, faces x pieces; S4 merges).
FACE_SPLIT_ENABLED = true;
FACE_K = 15;                % normals for the plane hypotheses = PCA of the point + its 15 nearest (the first 15 of the
                            %   stored k = 50 list; notes S3/S4 B: "a separate k = 15 (Nakamizo N_k) normal set for
                            %   edges"; Weinmann k_opt median 12-17 on V1-V5).  A COUNT: scale-free.
FACE_KSIGMA    = 3;         % plane band = 3 sigma_loc (Zhao / Noichl: the threshold comes from the noise band of the
                            %   surface wanted; notes B: max(2.5 sigma, 10 mm))
FACE_MIN_FRAC  = 0.01;      % a plane needs >= max(MIN_REGION_PTS, 1 % of the piece)
FACE_MAX_VOTES = 4000;      % scoring subsample per piece (runtime bound for field clouds; seed fixed)
FACE_MAX_CAND  = 1000;      % plane hypotheses per piece (flattest half, seed fixed)
REFINE_MIN_PTS = 45;        % an off-plane group becomes a PLANAR face of its own only with >= 3 x MIN_REGION_PTS
                            %   points (~0.05 m^2 at rho 942); what no plane explains goes to the residual face below.
                            %   SWEEP 2026-09-25 (dev scorer, v1.0, V1/V2 straddle | V1 sigma_s3 | V1 median rms):
                            %   15 -> 4/1 | 0.0030 | 0.0039;  30 -> 3/1 | 0.0055 | 0.0069;  45 -> 0/0 | 0.0065 |
                            %   0.0125;  60 -> 0/0 | 0.0079 | 0.0129.  Small joint-zone planes carry the member-
                            %   level ambiguity of their points, so 45 is the smallest size with no straddle.
RESIDUAL_FACE_ENABLED = false; % v1.1: pool points (3.2c iv) still > JOINT_PLANE_KSIGMA sigma_pre off their host face's
                            %   core plane after the refinement are ALWAYS marked (assign_step 6; per patch n_off_plane /
                            %   off_plane_frac; review flag NON_PLANAR).  true = also MOVE them into ONE non-planar residual
                            %   face per sub-patch (>= MIN_REGION_PTS; fewer stay in the host face).  Measured off-plane
                            %   pool points V1-V5: 2269/1491/986/552/690 (v1.0 left them silently in the host face).
                            %   SWEEP (harness): true -> 15/13/11/10/12 residual faces, V1 sigma_s3 .0065 -> .0021 (true
                            %   .002), but straddle V1/V2/V3 2/0/0 (V4 1), mixed 7/3/0: the residual points are the
                            %   member-level errors of joint zones (residual-face member purity .55-.80 on V1), a
                            %   minority inside the host face, a majority once isolated.  false kept (straddle gate).
NON_PLANAR_FRAC = 0.10;     % v1.1: review flag NON_PLANAR when >= 10 % of a patch's points (and >= MIN_REGION_PTS) are
                            %   such off-plane points (a Gaussian band puts 0.27 % beyond 3 sigma), or when the patch is
                            %   a residual face (RESIDUAL_FACE_ENABLED).

% --- 3.2c(iii) JOINT attachment -------------------------------------------
SPLIT_JOINT_KSIGMA = 2;     % SPEC 3.2c.4 candidate strip: centre-line distance <= half-width (p95 |across|) +
                            %   2 sigma_loc (notes C.4: 0.5 w + 2 sigma)
JOINT_AXIAL_RD     = 2;     % ... and within 2 r_d of the sub-patch's p2-p98 axial extent: its non-joint part stops
                            %   ~ r_d + the crossing member's width short of its real end (chord end past an end post:
                            %   0.30 + 0.16 + 0.02 m); 1 r_d orphaned chord ends (V1/V2 straddles 4/3 -> 1/1)
JOINT_PLANE_KSIGMA = 3;     % contested points: face growth accepts |d to the face plane| <= 3 sigma_pre; also the
                            %   face clean-up and refinement band (3-sigma band, as S2's h_cc)

% --- 3.3 patch features ---------------------------------------------------
INLIER_KSIGMA   = 2.5;      % robust refit inliers |r| <= 2.5 sigma_s3 (notes B: Zhao 2.5 sigma; SPEC 3.3)
REFIT_MAX_ITER  = 3;        % SPEC 3.3: refit on the inliers, up to 3 times
SIGMA_MIN_PTS   = 100;      % sigma_s3 / sigma_pre use patches / faces with >= 100 points (SPEC 3.3)
AREA_CELL_SGRID = 2;        % occupied-cell area, cell 2 s_grid (SPEC 3.3; ~4 points per cell)
FRONT_TOL_DEG   = 30;       % face_class: 'front' within 30 deg of the structure normal, 'top' within 30 deg of Z
MIN_PATCH_CONF  = 0.5;      % review flag LOW_CONF below this (SPEC 3.3)
NORMAL_COND_FLAG = 3;       % v1.1: normal_cond = sqrt(l2 / l3) of the final refit (in-plane minor spread / noise).
                            %   < 3 -> review flag ILL_COND_NORMAL; conf_normal = clip((normal_cond - 1) / 2, 0, 1) is
                            %   a 5th confidence component.  A face strip of width w under noise sigma has
                            %   normal_cond ~ w / (sqrt(12) sigma): < 3 when w < 10.4 sigma (V5: w < 0.36 m, i.e. every
                            %   member face).  Counts per dataset: CHANGELOG 1.1.
NORMAL_COND_MIN  = 2;       % v1.1: normal_cond < 2 (or DEGENERATE_PLANE) -> normal treated as undefined:
                            %   face_class = "undefined" and adjacency normal_angle_deg = NaN for its pairs.

% --- 3.3 adjacency and offset flag ----------------------------------------
ADJ_R_SGRID     = 2;        % patches touch when any point pair is <= 2 s_grid apart (notes B; SPEC 3.3)
OFFSET_ENABLED  = true;     % Zhao 9.7 offset feature as an outlier FLAG (S4 decides)
OFFSET_R_SGRID  = 3;        % cylinder radius R = 3 s_grid around the point, same patch (Zhao scaled, notes B)
OFFSET_KSIGMA   = 2.5;      % |offset| > max(2.5 sigma_s3, OFFSET_MIN_M) -> offset_flag
OFFSET_MIN_M    = 0.05;     % Zhao T_z = 0.05 m (physical, SPEC 3.3)

% --- Output ---------------------------------------------------------------
SAVE_FIGURE = true;

CFG_NAMES = setdiff(who, [cfg_pre__; {'cfg_pre__'}]);   % the configuration names above

%% ---- RESOLVE INPUT / OUTPUT --------------------------------------------
% PIPELINE_PARAMS (struct) overrides any configuration value by name, e.g.
%   PIPELINE_PARAMS = struct('THETA_DEG', 10);     used by the S3 / S5 sweeps
% Only names in CFG_NAMES are accepted (S1 v5.2 pattern).
ovr_names__ = fieldnames(param_override);
for ovr_i__ = 1:numel(ovr_names__)
    ovr_fn__ = ovr_names__{ovr_i__};
    if ~any(strcmp(ovr_fn__, CFG_NAMES))
        error('S3_SurfacePatches: unknown parameter override "%s" (not a configuration value).', ovr_fn__);
    end
    eval([ovr_fn__ ' = param_override.(ovr_fn__);']);
    fprintf('Override: %s = %s\n', ovr_fn__, mat2str(param_override.(ovr_fn__)));
end
if any(isfield(param_override, {'S1_FILE', 'S2_FILE'})), INPUT_MODE = 'file'; end
if ~isempty(s1_override) || ~isempty(s2_override)
    S1_FILE = char(s1_override);  S2_FILE = char(s2_override);
    if isempty(S2_FILE), S2_FILE = fullfile(fileparts(S1_FILE), 'S2_segments.mat'); end
    if isempty(S1_FILE), S1_FILE = fullfile(fileparts(S2_FILE), 'S1_clean.mat'); end
elseif strcmpi(INPUT_MODE, 'folder')
    [S1_FILE, S2_FILE] = newest_s2_pair(fullfile(script_dir, 'outputs'));
elseif strcmpi(INPUT_MODE, 'file')
    if isempty(S1_FILE), S1_FILE = fullfile(fileparts(S2_FILE), 'S1_clean.mat'); end
else
    error('S3_SurfacePatches: INPUT_MODE must be ''folder'' or ''file''.');
end
if ~isfile(S2_FILE), error('S3_SurfacePatches: S2 file not found:\n  %s', S2_FILE); end
if ~isfile(S1_FILE), error('S3_SurfacePatches: S1 file not found:\n  %s', S1_FILE); end
if ~isempty(out_override), OUTPUT_DIR = char(out_override); end
if isempty(OUTPUT_DIR), OUTPUT_DIR = fileparts(S2_FILE); end
if ~isfolder(OUTPUT_DIR), mkdir(OUTPUT_DIR); end
if ~(isscalar(RUN_STAGE) && any(RUN_STAGE == [1 2 3])), error('S3_SurfacePatches: RUN_STAGE must be 1, 2 or 3.'); end
if ~any(strcmpi(THETA_REF, {'point', 'region'})), error('S3_SurfacePatches: THETA_REF must be ''point'' or ''region''.'); end
if ~any(strcmpi(SPLIT_METHOD, {'grow', 'histogram'})), error('S3_SurfacePatches: SPLIT_METHOD must be ''grow'' or ''histogram''.'); end
if ~any(strcmpi(SPLIT_DISK_METHOD, {'auto', 'exact', 'grid'})), error('S3_SurfacePatches: SPLIT_DISK_METHOD must be ''auto'', ''exact'' or ''grid''.'); end
if ~(NORMAL_K >= 3 && NORMAL_K == round(NORMAL_K)), error('S3_SurfacePatches: NORMAL_K must be an integer >= 3.'); end

% Every configuration value as actually used (after overrides and input resolution).
params = struct();
for cfg_i__ = 1:numel(CFG_NAMES), params.(CFG_NAMES{cfg_i__}) = eval(CFG_NAMES{cfg_i__}); end
STAGE1_NAMES = {'NORMAL_K', 'KOPT_REPORT', 'KOPT_SUBSAMPLE', 'KOPT_RANGE', 'KOPT_SEED', 'EDGE_BAND_C'};   % v1.1: + EDGE_BAND_C
STAGE2_NAMES = {'THETA_DEG', 'THETA_REF', 'THETA_REGION_UPDATE', 'QN_CONST', 'MIN_REGION_PTS', 'SIGMA_MIN_PTS', ...
    'ABSORB_ENABLED', 'ABSORB_R_SGRID', 'ABSORB_KSIGMA', 'ABSORB_MAX_PASSES', 'SPLIT_ENABLED', 'SPLIT_METHOD', ...
    'SPLIT_MIN_PTS', 'SPLIT_R_SGRID', 'SPLIT_R_MIN_M', 'SPLIT_LINK_SGRID', 'SPLIT_ANGLE_DEG', 'SPLIT_L_MIN', ...
    'SPLIT_SPREAD_DEG', 'SPLIT_JOINT_KSIGMA', 'SIGMA_LOCAL_K', 'JOINT_AXIAL_RD', 'JOINT_PLANE_KSIGMA', 'FACE_SPLIT_ENABLED', 'FACE_K', 'FACE_KSIGMA', 'REFINE_MIN_PTS', 'FACE_MIN_FRAC', 'FACE_MAX_VOTES', 'FACE_MAX_CAND', ...
    'SIGMA_FLOOR_SGRID', 'SPLIT_DISK_METHOD', 'SPLIT_DISK_EXACT_MAX', 'SPLIT_DISK_GRID_DIV', 'RESIDUAL_FACE_ENABLED'};
params_stage1 = sub_struct(params, STAGE1_NAMES);
params_stage2 = sub_struct(params, STAGE2_NAMES);

fprintf('=== S3 SURFACE PATCHES  (v%s) ===\n', SCRIPT_VERSION);
fprintf('S1    : %s\nS2    : %s\nOutput: %s\nRUN_STAGE = %d\n', S1_FILE, S2_FILE, OUTPUT_DIR, RUN_STAGE);

%% ---- LOAD S1 / S2 ----------------------------------------------------------
% RGB_c is deliberately NOT loaded (class-coded colours = answer key).
S1 = load(S1_FILE, 'pts_clean', 'spacing', 'origin', 'meta');
S2 = load(S2_FILE, 'label', 'cluster_id', 'noise_sigma', 'spacing', 'meta');
for req = {'pts_clean', 'spacing'}
    if ~isfield(S1, req{1}), error('S3_SurfacePatches: S1 file has no variable "%s".', req{1}); end
end
for req = {'label', 'cluster_id', 'noise_sigma'}
    if ~isfield(S2, req{1}), error('S3_SurfacePatches: S2 file has no variable "%s".', req{1}); end
end
P = double(S1.pts_clean);
n = size(P, 1);
if size(P, 2) ~= 3, error('S3_SurfacePatches: pts_clean must be n x 3.'); end
if numel(S2.label) ~= n
    error('S3_SurfacePatches: S2 label has %d entries but S1 pts_clean has %d rows (mismatched S1/S2 pair).', numel(S2.label), n);
end
if isfield(S2, 'meta') && isfield(S2.meta, 's1_file') && ~strcmp(canon_path(S2.meta.s1_file), canon_path(S1_FILE))
    fprintf('  WARNING: S2 was run on %s,\n           this run pairs it with %s.\n', S2.meta.s1_file, S1_FILE);
end
spacing = S1.spacing;
s_grid = spacing.s_grid;  rho = spacing.rho;
sigma_s2 = S2.noise_sigma;
lab = double(S2.label(:));  cid = double(S2.cluster_id(:));
isS = lab == 1 & cid > 0;                          % points S3 works on
n_structure = sum(lab == 1);
if sum(lab == 1 & cid <= 0) > 0
    fprintf('  WARNING: %d structure points carry no cluster_id; they stay unassigned.\n', sum(lab == 1 & cid <= 0));
end
clusters = reshape(unique(cid(isS)), 1, []);
if isfield(S1, 'meta') && isfield(S1.meta, 'dataset'), dataset_name = S1.meta.dataset;
else, [~, dataset_name] = fileparts(fileparts(S2_FILE)); end
fprintf('Points: %d | structure %d in %d clusters | s_grid = %.4f m | rho = %.0f pts/m^2 | sigma_S2 = %.4f m (%.2f s_grid) | %s\n', ...
        n, n_structure, numel(clusters), s_grid, rho, sigma_s2, sigma_s2 / s_grid, dataset_name);
stage_rt = nan(1, 3);
% v1.1: struct_cid (S2 cluster id of every point S3 works on, 0 elsewhere) fingerprints the S1/S2 pair, so an S2
% re-run that moves structure points between clusters (same counts) is refused by name instead of mis-indexing.
identity = struct('s1_file', S1_FILE, 's2_file', S2_FILE, 'n_points', n, 'n_structure', n_structure, ...
                  'struct_cid', int32(cid .* isS));

%% ---- 3.1 NORMALS, CURVATURE, EIGEN-FEATURES --------------------------------
if RUN_STAGE <= 1
    t1 = tic;
    fprintf('\n[ 3.1 NORMALS ]  k = %d (+ the point itself, 1/m covariance), per S2 cluster\n', NORMAL_K);
    log1 = {};
    normals = nan(n, 3);  curvature = nan(n, 1);  eigval = nan(n, 3);
    fnames = {'linearity', 'planarity', 'scattering', 'omnivariance', 'anisotropy', 'eigenentropy', ...
              'surface_variation', 'verticality', 'kdist'};
    feat = struct();  for f = fnames, feat.(f{1}) = nan(n, 1); end
    knn_k = NORMAL_K;
    knn_k_eff = zeros(n, 1);
    struct_idx = find(isS);
    knn_idx = zeros(numel(struct_idx), NORMAL_K, 'int32');    % global row of each neighbour, 0 = none
    row_of = zeros(n, 1);  row_of(struct_idx) = 1:numel(struct_idx);
    eig_check = struct('n', 0, 'max_normal_deg', 0, 'max_rel_lambda', 0);
    for c = clusters
        gi = find(isS & cid == c);  m = numel(gi);
        if m < 3
            fprintf('  cluster %d: %d points (< 3) - no normals, left unassigned\n', c, m);
            log1(end + 1, :) = {sprintf('3.1 normals cluster %d', c), m, 0, 0, 'fewer than 3 points: skipped'}; %#ok<SAGROW>
            continue
        end
        kc = min(NORMAL_K, m - 1);
        if kc < NORMAL_K, fprintf('  cluster %d: %d points < k+1 -> k = %d (all points)\n', c, m, kc); end
        Pc = P(gi, :);
        h = max(choose_cell(Pc, 6), 1.5 * sqrt(kc / pi) * s_grid);
        [Dk, Ik] = knn_exact_idx(Pc, (1:m)', kc, h);
        [lam, nrm] = neighbourhood_eig(Pc, [(1:m)', Ik]);
        chk = eig_crosscheck(Pc, [(1:m)', Ik], lam, nrm, 200, c);
        eig_check.n = eig_check.n + chk.n;
        eig_check.max_normal_deg = max(eig_check.max_normal_deg, chk.max_normal_deg);
        eig_check.max_rel_lambda = max(eig_check.max_rel_lambda, chk.max_rel_lambda);
        F = eigen_features(lam, nrm);
        normals(gi, :) = nrm;  eigval(gi, :) = lam;  curvature(gi) = F.surface_variation;
        for f = fnames(1:end - 1), feat.(f{1})(gi) = F.(f{1}); end
        feat.kdist(gi) = Dk(:, kc);
        knn_k_eff(gi) = kc;
        knn_idx(row_of(gi), 1:kc) = int32(gi(Ik));
        r_k = median(Dk(:, kc));
        fprintf('  cluster %d: %d pts | k = %d | median k-th NN distance %.3f m (%.2f s_grid; disk estimate sqrt(k/pi) s = %.2f s) | median curvature %.4f\n', ...
                c, m, kc, r_k, r_k / s_grid, sqrt(kc / pi), median(F.surface_variation, 'omitnan'));
        log1(end + 1, :) = {sprintf('3.1 normals cluster %d', c), m, sum(all(isfinite(nrm), 2)), 0, ...
            sprintf('k = %d (m = k+1, 1/m covariance, pageeig); median r_k = %.3f m = %.2f s_grid; median curvature %.4f', ...
                    kc, r_k, r_k / s_grid, median(F.surface_variation, 'omitnan'))}; %#ok<SAGROW>
    end
    edge_band_frac = mean(curvature(isS) > EDGE_BAND_C);
    r_k_median = median(feat.kdist(isS), 'omitnan');
    fprintf('  pageeig vs eig cross-check on %d points: max normal angle %.2e deg, max relative eigenvalue diff %.2e\n', ...
            eig_check.n, eig_check.max_normal_deg, eig_check.max_rel_lambda);
    fprintf('  edge band: %.1f %% of structure points have curvature > %.2f (1/3 of isotropic)\n', 100 * edge_band_frac, EDGE_BAND_C);
    if KOPT_REPORT
        kopt = kopt_report(P, isS, cid, clusters, KOPT_RANGE, KOPT_SUBSAMPLE, KOPT_SEED, NORMAL_K, s_grid);
    else
        kopt = struct('enabled', false);
    end
    kopt.edge_band_frac = edge_band_frac;  kopt.edge_band_c = EDGE_BAND_C;
    log1(end + 1, :) = {'3.1 kopt report', kopt_n(kopt), kopt_n(kopt), 0, kopt_detail(kopt, NORMAL_K)};
    stage_rt(1) = toc(t1);
    stage1_runtime_s = stage_rt(1);
    save(fullfile(OUTPUT_DIR, 'S3_stage1.mat'), 'normals', 'curvature', 'eigval', 'feat', 'knn_k', 'knn_k_eff', ...
         'knn_idx', 'struct_idx', 'kopt', 'eig_check', 'edge_band_frac', 'r_k_median', 'log1', 'identity', 'params_stage1', ...
         'stage1_runtime_s', '-v7');
    fprintf('  Saved checkpoint -> %s  (%.1f s)\n', fullfile(OUTPUT_DIR, 'S3_stage1.mat'), stage_rt(1));
else
    C1 = load_checkpoint(fullfile(OUTPUT_DIR, 'S3_stage1.mat'), identity, params_stage1, STAGE1_NAMES, 1, RUN_STAGE);
    normals = C1.normals;  curvature = C1.curvature;
    knn_k = C1.knn_k;  knn_k_eff = C1.knn_k_eff;  knn_idx = C1.knn_idx;  struct_idx = C1.struct_idx;
    kopt = C1.kopt;  eig_check = C1.eig_check;  edge_band_frac = C1.edge_band_frac;  log1 = C1.log1;
    r_k_median = C1.r_k_median;
    fprintf('\n[ 3.1 NORMALS ]  loaded from checkpoint (stage-1 parameters match)\n');
end

%% ---- 3.2 / 3.2b / 3.2c REGION GROWING AND DIRECTION SPLIT ------------------
if RUN_STAGE <= 2
    t2 = tic;
    log2 = {};
    row_of = zeros(n, 1);  row_of(struct_idx) = 1:numel(struct_idx);
    qn_test = qn_selftest(QN_CONST);
    fprintf('\n[ 3.2 REGION GROWING ]  THETA = %g deg (%s reference), CD_th = median + 2 Qn, ED_th = median, min region %d pts\n', ...
            THETA_DEG, THETA_REF, MIN_REGION_PTS);
    fprintf('  Qn self-test: constant -> %.3g | N(0,1), n = 51: mean %.3f (asymptotic constant, no finite-sample factor) | n = 2001: %.3f\n', ...
            qn_test.constant, qn_test.gauss_51, qn_test.gauss_2001);
    region_pre = zeros(n, 1);                      % pre-split region id (global), 0 = unassigned
    cd_th = nan(n, 1);  ed_th = nan(n, 1);
    r_off = 0;
    for c = clusters
        gi = find(isS & cid == c);  m = numel(gi);
        kc = knn_k_eff(gi(1));
        if m < 3 || kc < 2, continue; end
        NBl = local_nbrs(knn_idx(row_of(gi), 1:kc), gi, n);
        [reg, cdt, edt, ginfo] = grow_regions(P(gi, :), NBl, normals(gi, :), curvature(gi), THETA_DEG, THETA_REF, ...
                                              THETA_REGION_UPDATE, MIN_REGION_PTS, QN_CONST);
        cd_th(gi) = cdt;  ed_th(gi) = edt;
        region_pre(gi(reg > 0)) = reg(reg > 0) + r_off;
        r_off = r_off + max([reg; 0]);
        fprintf('  cluster %d: %d pts -> %d regions (%d pts), %d growth attempts < %d pts dissolved, leaving %d distinct pts in no region | median CD_th %.4f m (%.2f s_grid) | median ED_th %.4f m (%.2f s_grid)\n', ...
                c, m, ginfo.n_regions, sum(reg > 0), ginfo.n_dissolved, MIN_REGION_PTS, ginfo.n_dissolved_pts, median(cdt, 'omitnan'), ...
                median(cdt, 'omitnan') / s_grid, median(edt, 'omitnan'), median(edt, 'omitnan') / s_grid);
        log2(end + 1, :) = {sprintf('3.2 growth cluster %d', c), m, sum(reg > 0), ginfo.n_regions, ...
            sprintf('THETA %g deg (%s); median CD_th %.4f m = %.2f s_grid, ED_th %.4f m = %.2f s_grid; %d growth attempts < %d pts dissolved; %d distinct pts left in no region', ...
                    THETA_DEG, THETA_REF, median(cdt, 'omitnan'), median(cdt, 'omitnan') / s_grid, median(edt, 'omitnan'), ...
                    median(edt, 'omitnan') / s_grid, ginfo.n_dissolved, MIN_REGION_PTS, ginfo.n_dissolved_pts)}; %#ok<SAGROW>
    end
    n_regions_grown = r_off;

    % ---- local noise estimate for the 3.2c joint tolerance (faces do not exist yet) ----
    sigma_floor = SIGMA_FLOOR_SGRID * s_grid;          % v1.1 floor (S1 SOR_SIGMA_FLOOR pattern)
    sigma_loc_raw = local_sigma(P, isS, knn_idx, row_of, knn_k_eff, SIGMA_LOCAL_K);
    sigma_loc = max(sigma_loc_raw, sigma_floor);       % (max ignores NaN: no structure -> the floor)
    fprintf('  sigma_loc (1.4826 MAD of each point''s residual to its %d-NN plane) = %.4f m (%.2f s_grid; floor %.2f s_grid%s); sigma_S2 = %.4f m\n', ...
            SIGMA_LOCAL_K, sigma_loc, sigma_loc / s_grid, SIGMA_FLOOR_SGRID, ternary_str(~(sigma_loc_raw >= sigma_floor), ' BINDS', ''), sigma_s2);

    % ---- 3.2b residual absorption into the grown regions (SPEC 3.2b) ----
    fprintf('\n[ 3.2b RESIDUAL ABSORPTION ]\n');
    r_abs = ABSORB_R_SGRID * s_grid;
    n_before = sum(region_pre > 0);
    moved_per_pass = zeros(1, 0);
    if ABSORB_ENABLED
        [region_pre, moved_per_pass] = absorb_points(P, isS, cid, region_pre, knn_idx, row_of, knn_k_eff, normals, ...
                                                     cd_th, ABSORB_KSIGMA * sigma_loc, r_abs, ABSORB_MAX_PASSES);
    end
    fprintf('  reach %.3f m (%.1f s_grid), plane test max(CD_th, %.1f sigma_loc = %.4f m): moved per pass %s (enabled = %d); assigned %d -> %d of %d\n', ...
            r_abs, ABSORB_R_SGRID, ABSORB_KSIGMA, ABSORB_KSIGMA * sigma_loc, mat2str(moved_per_pass), ABSORB_ENABLED, ...
            n_before, sum(region_pre > 0), sum(isS));
    log2(end + 1, :) = {'3.2b absorb', sum(isS) - n_before, sum(region_pre > 0) - n_before, numel(unique(region_pre(region_pre > 0))), ...
        sprintf('into grown regions: reach %.3f m = %.1f s_grid; |d to local region plane| <= max(CD_th, %.1f x sigma_loc = %.4f m = %.2f s_grid); moved per pass %s; enabled = %d', ...
                r_abs, ABSORB_R_SGRID, ABSORB_KSIGMA, ABSORB_KSIGMA * sigma_loc, ABSORB_KSIGMA * sigma_loc / s_grid, mat2str(moved_per_pass), ABSORB_ENABLED)};

    % ---- 3.2c(i) in-plane direction split (member level) ----
    r_d = max(SPLIT_R_SGRID * s_grid, SPLIT_R_MIN_M);
    r_link = SPLIT_LINK_SGRID * s_grid;
    fprintf('\n[ 3.2c DIRECTION SPLIT ]  %s: r_d = %.3f m (%.1f s_grid), link %.3f m (%.1f s_grid), angle %g deg, L >= %.2f, spread <= %g deg\n', ...
            SPLIT_METHOD, r_d, r_d / s_grid, r_link, SPLIT_LINK_SGRID, SPLIT_ANGLE_DEG, SPLIT_L_MIN, SPLIT_SPREAD_DEG);
    split_cfg = struct('method', lower(SPLIT_METHOD), 'min_pts', SPLIT_MIN_PTS, 'r_d', r_d, 'r_link', r_link, ...
                       'angle', SPLIT_ANGLE_DEG, 'L_min', SPLIT_L_MIN, 'spread', SPLIT_SPREAD_DEG, ...
                       'min_region', MIN_REGION_PTS, 'min_sub', SPLIT_MIN_PTS, 'joint_tol', SPLIT_JOINT_KSIGMA * sigma_loc, 'axial_ext', JOINT_AXIAL_RD * r_d, ...
                       'disk_method', lower(SPLIT_DISK_METHOD), 'disk_exact_max', SPLIT_DISK_EXACT_MAX, 'disk_grid_div', SPLIT_DISK_GRID_DIV);
    [member_patch, is_joint, sinfo, split_diag] = split_all(P, region_pre, split_cfg, SPLIT_ENABLED);
    fprintf('  %d regions split into %d sub-patches | %d JOINT points held back | small sub-patches merged %d, dropped to JOINT %d (%d pts)\n', ...
            sinfo.n_regions, sinfo.n_sub, sum(is_joint), sinfo.n_small_merged, sinfo.n_small_dropped, sinfo.n_small_dropped_pts);
    fprintf('  disk moments (%s): %d regions exact, %d regions grid (cell r_d/%g); mean candidates per point (exact search) max %.0f\n', ...
            SPLIT_DISK_METHOD, sinfo.n_disk_exact, sinfo.n_disk_grid, SPLIT_DISK_GRID_DIV, sinfo.disk_cand_max);
    log2(end + 1, :) = {'3.2c direction split', sum(region_pre > 0), sum(member_patch > 0), sinfo.n_sub, ...
        sprintf('%s; r_d %.3f m = %.1f s_grid (max(%g s, %.2f m)); link %.3f m = %.1f s_grid; angle %g deg; L >= %.2f; spread <= %g deg; sub-patches >= %d pts; %d JOINT pts held back (attached after the face split); disk moments %s (%d regions exact, %d grid); enabled = %d', ...
                SPLIT_METHOD, r_d, r_d / s_grid, SPLIT_R_SGRID, SPLIT_R_MIN_M, r_link, SPLIT_LINK_SGRID, SPLIT_ANGLE_DEG, SPLIT_L_MIN, ...
                SPLIT_SPREAD_DEG, SPLIT_MIN_PTS, sum(is_joint), SPLIT_DISK_METHOD, sinfo.n_disk_exact, sinfo.n_disk_grid, SPLIT_ENABLED)};

    % ---- sharper normals for the planarity guard: k = FACE_K subset of the stored k-NN ----
    [normals_f, curv_f] = subset_normals(P, isS, knn_idx, row_of, knn_k_eff, FACE_K);
    % ---- 3.2c(ii) planarity guard: each sub-patch -> planar faces ----
    face_cfg = struct('angle', THETA_DEG, 'thr', FACE_KSIGMA * sigma_loc, 'min_region', MIN_REGION_PTS, ...
                      'min_frac', FACE_MIN_FRAC, 'r_link', r_link, 'max_votes', FACE_MAX_VOTES, 'max_cand', FACE_MAX_CAND, ...
                      'min_pts', SPLIT_MIN_PTS);
    fprintf('\n[ 3.2c PLANARITY GUARD: FACE SPLIT ]  sequential planes, band %.4f m (%g sigma_loc, %.2f s_grid), components at %.3f m (%.1f s_grid)\n', ...
            face_cfg.thr, FACE_KSIGMA, face_cfg.thr / s_grid, r_link, SPLIT_LINK_SGRID);
    [face_raw, finfo] = face_split_all(P, member_patch, normals_f, curv_f, face_cfg, FACE_SPLIT_ENABLED);
    n_between = sum(member_patch > 0 & face_raw == 0);
    assign_step = zeros(n, 1, 'uint8');             % how each point got its patch (diagnostic, saved for S4)
    assign_step(face_raw > 0) = 1;                  %   1 = grown + direction split + on an extracted face plane
    fprintf('  %d sub-patches -> %d planar faces (%d planes) | %d points on no plane / in small pieces -> a face of their own sub-patch (after the joints)\n', ...
            sinfo.n_sub, numel(unique(face_raw(face_raw > 0))), finfo.n_modes, n_between);
    log2(end + 1, :) = {'3.2c face split', sum(member_patch > 0), sum(face_raw > 0), numel(unique(face_raw(face_raw > 0))), ...
        sprintf('planarity guard (v1.0): sequential planes in each sub-patch (band %g sigma_loc = %.4f m = %.2f s_grid, hypotheses = flattest points with k = %d normals, >= max(%d, %.0f %% of the piece)), components at %.3f m = %.1f s_grid; %d planes; %d off-plane points -> a face of the same sub-patch; enabled = %d', ...
                FACE_KSIGMA, face_cfg.thr, face_cfg.thr / s_grid, FACE_K, MIN_REGION_PTS, 100 * FACE_MIN_FRAC, r_link, SPLIT_LINK_SGRID, finfo.n_modes, n_between, FACE_SPLIT_ENABLED)};
    sigma_pre_raw = region_sigma(P, face_raw, SIGMA_MIN_PTS, sigma_loc);
    sigma_pre = max(sigma_pre_raw, sigma_floor);       % v1.1 floor
    fprintf('  sigma_pre (median over faces >= %d pts of 1.4826 MAD of plane residuals) = %.4f m (%.2f s_grid; floor %.2f s_grid%s)\n', ...
            SIGMA_MIN_PTS, sigma_pre, sigma_pre / s_grid, SIGMA_FLOOR_SGRID, ternary_str(~(sigma_pre_raw >= sigma_floor), ' BINDS', ''));
    % ---- face clean-up: points > 3 sigma_pre off their face plane go back to the pool ----
    [face_raw, n_off_face] = clean_faces(P, face_raw, curv_f, JOINT_PLANE_KSIGMA * sigma_pre);
    assign_step(assign_step == 1 & face_raw == 0) = 0;
    fprintf('  face clean-up: %d points > %.4f m (%g sigma_pre) off their face plane (fit on the flatter half) returned to the pool\n', ...
            n_off_face, JOINT_PLANE_KSIGMA * sigma_pre, JOINT_PLANE_KSIGMA);
    % ---- 3.2c(iii) JOINT points -> candidate sub-patch strips, nearest face plane ----
    joint_plane_thr = JOINT_PLANE_KSIGMA * sigma_pre;
    [member_patch, face_raw, sinfo.n_joint_assigned] = attach_joints(P, region_pre, member_patch, face_raw, is_joint, split_cfg, joint_plane_thr);
    assign_step(face_raw > 0 & assign_step == 0) = 3;   %   3 = JOINT point attached
    fprintf('  JOINT points: %d of %d attached (face growth: adjacent at %.3f m, within %.4f m of the face plane, inside the sub-patch strip +%.4f m)\n', ...
            sinfo.n_joint_assigned, sum(is_joint), r_link, joint_plane_thr, split_cfg.joint_tol);
    log2(end + 1, :) = {'3.2c joint attach', sum(is_joint), sinfo.n_joint_assigned, numel(unique(face_raw(face_raw > 0))), ...
        sprintf('candidates = sub-patch strips (p95 half-width + %g sigma_loc = %.4f m, axial p2-p98 +- %g r_d = %.3f m); one strip -> that sub-patch; contested -> face growth (adjacent at %.3f m, |d to face plane| <= %g sigma_pre = %.4f m, nearest plane wins), then constrained label propagation', ...
                SPLIT_JOINT_KSIGMA, split_cfg.joint_tol, JOINT_AXIAL_RD, split_cfg.axial_ext, r_link, JOINT_PLANE_KSIGMA, joint_plane_thr)};
    [face_raw, n_pool_assigned] = assign_pool_to_faces(P, member_patch, face_raw, r_link, knn_idx, row_of);
    assign_step(face_raw > 0 & assign_step == 0) = 2;   %   2 = between normal modes -> nearest face of its sub-patch
    fprintf('  off-plane / joint points assigned to a face of their own sub-patch: %d\n', n_pool_assigned);
    % ---- pool points still > 3 sigma_pre off that face: their own planes (hidden parts of crossing members
    % inside a chord, end caps) -> faces of the same sub-patch (purity cannot fall)
    [face_raw, n_refined, n_new_faces, off_left] = refine_faces(P, member_patch, face_raw, assign_step, normals_f, curv_f, ...
                                                      JOINT_PLANE_KSIGMA * sigma_pre, setfield(face_cfg, 'min_region', REFINE_MIN_PTS)); %#ok<SFLD>
    fprintf('  plane refinement: %d off-plane points -> %d new faces\n', n_refined, n_new_faces);
    log2(end + 1, :) = {'3.2c plane refine', sum(face_raw > 0), n_refined, numel(unique(face_raw(face_raw > 0))), ...
        sprintf('points placed by the pool step > %g sigma_pre = %.4f m off their face plane -> sequential planes within the same sub-patch (band %.4f m): %d new faces', ...
                JOINT_PLANE_KSIGMA, JOINT_PLANE_KSIGMA * sigma_pre, face_cfg.thr, n_new_faces)};
    % ---- v1.1: what no plane explains is marked (assign_step 6 -> NON_PLANAR in 3.3); optionally moved into one
    %      residual face per sub-patch (same sub-patch: member purity cannot fall; off by default, see the parameter) ----
    [face_raw, assign_step, n_res_faces, n_res_pts, res_ids] = residual_faces(member_patch, face_raw, assign_step, off_left, ...
                                                                              MIN_REGION_PTS, RESIDUAL_FACE_ENABLED);
    fprintf('  off-plane pool points: %d still > %.4f m (%g sigma_pre) off their host face''s core plane (assign_step 6); %s\n', ...
            numel(off_left), JOINT_PLANE_KSIGMA * sigma_pre, JOINT_PLANE_KSIGMA, ternary_str(RESIDUAL_FACE_ENABLED, ...
            sprintf('%d of them -> %d non-planar residual faces (>= %d pts per sub-patch)', n_res_pts, n_res_faces, MIN_REGION_PTS), ...
            'kept in the host face (RESIDUAL_FACE_ENABLED = false), flagged per patch'));
    log2(end + 1, :) = {'3.2c off-plane pool pts', numel(off_left), n_res_pts, numel(unique(face_raw(face_raw > 0))), ...
        sprintf('pool points > %g sigma_pre = %.4f m off the host face core plane after refinement: %d (assign_step 6; NON_PLANAR when >= %.0f %% of a patch); residual faces (one per sub-patch, >= %d pts): %d faces, %d pts; enabled = %d', ...
                JOINT_PLANE_KSIGMA, JOINT_PLANE_KSIGMA * sigma_pre, numel(off_left), 100 * NON_PLANAR_FRAC, MIN_REGION_PTS, n_res_faces, n_res_pts, RESIDUAL_FACE_ENABLED)};
    patch_raw = face_raw;
    % ---- v1.1: faces shrunk below MIN_REGION_PTS (clean-up, refinement, residual split) -> leftover pool ----
    [patch_raw, n_small1, n_small1_pts] = drop_small_patches(patch_raw, MIN_REGION_PTS);
    assign_step(patch_raw == 0) = 0;  member_patch(patch_raw == 0) = 0;

    % ---- leftovers (unattached JOINT points, dropped small pieces): strict patch-plane absorption ----
    n_before_left = sum(patch_raw > 0);
    moved_left = zeros(1, 0);
    if ABSORB_ENABLED
        % host member piece of every patch (unique: faces never span sub-patches), so absorbed points inherit it
        piece_of = zeros(max([patch_raw; 0]), 1);
        k_ = patch_raw > 0 & member_patch > 0;  piece_of(patch_raw(k_)) = member_patch(k_);
        no_target = false(max([patch_raw; 0]), 1);  no_target(res_ids) = true;   % residual faces: no plane to test against
        [patch_raw, moved_left] = absorb_leftovers(P, isS, patch_raw, knn_idx, row_of, ABSORB_KSIGMA * sigma_pre, r_abs, ABSORB_MAX_PASSES, no_target);
        k_ = patch_raw > 0 & assign_step == 0;
        member_patch(k_) = piece_of(patch_raw(k_));    % v1.1: member_patch follows leftover absorption
    end
    assign_step(patch_raw > 0 & assign_step == 0) = 4;  %   4 = leftover absorption
    % what is still unassigned may be a small face of its own (e.g. a chord end cap 2 cm off the post face)
    n_left_faces = 0;
    if ABSORB_ENABLED
        for c = clusters
            U = find(isS & cid == c & patch_raw == 0);
            if numel(U) < MIN_REGION_PTS, continue; end
            lab = face_split(P(U, :), normals_f(U, :), curv_f(U), setfield(face_cfg, 'min_frac', 0), 900 + c); %#ok<SFLD>
            ok = lab > 0;
            patch_raw(U(ok)) = lab(ok) + max([patch_raw; 0]);
            member_patch(U(ok)) = lab(ok) + max([member_patch; 0]);   % v1.1: each leftover face = a member piece of its own
            n_left_faces = n_left_faces + max([lab; 0]);
        end
    end
    assign_step(patch_raw > 0 & assign_step == 0) = 5;  %   5 = leftover points forming their own small face
    fprintf('  leftover faces: %d new patches (%d pts) from still-unassigned points (normal modes + components, >= %d pts)\n', ...
            n_left_faces, sum(assign_step == 5), MIN_REGION_PTS);
    fprintf('  leftovers: %d faces < %d pts returned to the pool (%d pts); nearest patch point within %.3f m and |d to that patch''s plane| <= %.1f sigma_pre = %.4f m (residual faces excluded): moved per pass %s; %d remain unassigned\n', ...
            n_small1, MIN_REGION_PTS, n_small1_pts, r_abs, ABSORB_KSIGMA, ABSORB_KSIGMA * sigma_pre, mat2str(moved_left), sum(isS & patch_raw == 0));
    log2(end + 1, :) = {'3.2b leftover absorb', sum(isS) - n_before_left, sum(patch_raw > 0) - n_before_left, numel(unique(patch_raw(patch_raw > 0))), ...
        sprintf('%d faces < %d pts -> pool (%d pts); nearest patch point within %.3f m = %.1f s_grid, |d to the patch PCA plane| <= %.1f x sigma_pre = %.4f m = %.2f s_grid (not into residual faces); moved per pass %s; %d leftover faces; enabled = %d', ...
                n_small1, MIN_REGION_PTS, n_small1_pts, r_abs, ABSORB_R_SGRID, ABSORB_KSIGMA, ABSORB_KSIGMA * sigma_pre, ABSORB_KSIGMA * sigma_pre / s_grid, mat2str(moved_left), n_left_faces, ABSORB_ENABLED)};

    % ---- final ids: 1..P by cluster, then size descending (v1.1: nothing below MIN_REGION_PTS survives) ----
    [patch_raw, n_small2, n_small2_pts] = drop_small_patches(patch_raw, MIN_REGION_PTS);
    assign_step(patch_raw == 0) = 0;  member_patch(patch_raw == 0) = 0;
    if n_small2 > 0
        fprintf('  final size check: %d patches < %d pts dropped (%d pts left unassigned)\n', n_small2, MIN_REGION_PTS, n_small2_pts);
    end
    patch_id = renumber_patches(patch_raw, cid);
    n_regions_pre_split = numel(unique(region_pre(region_pre > 0)));
    stage_rt(2) = toc(t2);
    stage2_runtime_s = stage_rt(2);
    derived2 = struct('n_modes', finfo.n_modes, 'sigma_loc', sigma_loc, 'sigma_pre', sigma_pre, 'r_abs', r_abs, 'r_d', r_d, 'r_link', r_link, ...
                      'cd_th_median', median(cd_th(isS), 'omitnan'), 'ed_th_median', median(ed_th(isS), 'omitnan'), ...
                      'n_regions_grown', n_regions_grown, 'qn_test', qn_test, 'sigma_floor', sigma_floor, ...
                      'sigma_loc_raw', sigma_loc_raw, 'sigma_pre_raw', sigma_pre_raw, 'n_residual_faces', n_res_faces, ...
                      'n_residual_pts', n_res_pts, 'n_off_plane_left', numel(off_left), 'n_small_dropped', n_small1 + n_small2, ...
                      'n_small_dropped_pts', n_small1_pts + n_small2_pts);
    save(fullfile(OUTPUT_DIR, 'S3_stage2.mat'), 'patch_id', 'region_pre', 'member_patch', 'assign_step', 'is_joint', 'split_diag', 'log2', 'sinfo', 'derived2', ...
         'n_regions_pre_split', 'identity', 'params_stage1', 'params_stage2', 'stage2_runtime_s', '-v7');
    fprintf('  %d patches | assigned %d of %d structure points (%.3f)\n  Saved checkpoint -> %s  (%.1f s)\n', ...
            max([patch_id; 0]), sum(patch_id > 0), sum(isS), sum(patch_id > 0) / max(sum(isS), 1), ...
            fullfile(OUTPUT_DIR, 'S3_stage2.mat'), stage_rt(2));
else
    C2 = load_checkpoint(fullfile(OUTPUT_DIR, 'S3_stage2.mat'), identity, params_stage1, STAGE1_NAMES, 2, RUN_STAGE);
    check_params(C2.params_stage2, params_stage2, STAGE2_NAMES, 2, RUN_STAGE);
    if RUN_STAGE == 3 && isfile(fullfile(OUTPUT_DIR, 'S3_stage1.mat')) && ~exist('C1', 'var')
        C1 = load(fullfile(OUTPUT_DIR, 'S3_stage1.mat'), 'kopt', 'edge_band_frac', 'log1', 'curvature', 'r_k_median', 'eig_check');
        kopt = C1.kopt;  edge_band_frac = C1.edge_band_frac;  log1 = C1.log1;  curvature = C1.curvature;
        r_k_median = C1.r_k_median;  eig_check = C1.eig_check;
    elseif ~exist('C1', 'var')
        kopt = struct('enabled', false);  edge_band_frac = NaN;  log1 = {};  curvature = nan(n, 1);
        r_k_median = NaN;  eig_check = struct('n', 0, 'max_normal_deg', NaN, 'max_rel_lambda', NaN);
    end
    patch_id = C2.patch_id;  region_pre = C2.region_pre;  member_patch = C2.member_patch;  assign_step = C2.assign_step;  is_joint = C2.is_joint;  log2 = C2.log2;
    sinfo = C2.sinfo;  derived2 = C2.derived2;  n_regions_pre_split = C2.n_regions_pre_split;
    fprintf('\n[ 3.2 REGIONS ]  loaded from checkpoint (stage-1/2 parameters match): %d patches\n', max([patch_id; 0]));
end

%% ---- 3.3 PATCH FEATURES AND ADJACENCY --------------------------------------
t3 = tic;
fprintf('\n[ 3.3 PATCH FEATURES ]\n');
np = max([patch_id; 0]);
cl = cluster_frames(P, isS, cid, clusters);
[patch_table, pf] = patch_features(P, patch_id, np, cid, cl, region_pre, is_joint, assign_step, s_grid, rho, sigma_s2, ...
    struct('inlier_k', INLIER_KSIGMA, 'max_iter', REFIT_MAX_ITER, 'sigma_min_pts', SIGMA_MIN_PTS, ...
           'area_cell', AREA_CELL_SGRID * s_grid, 'front_tol', FRONT_TOL_DEG, 'min_region', MIN_REGION_PTS, ...
           'min_conf', MIN_PATCH_CONF, 'cond_flag', NORMAL_COND_FLAG, 'cond_min', NORMAL_COND_MIN, ...
           'sigma_floor', SIGMA_FLOOR_SGRID * s_grid, 'nonplanar_frac', NON_PLANAR_FRAC));
sigma_s3 = pf.sigma_s3;
fprintf('  sigma_s3 = %.4f m (%.2f s_grid; %s) | sigma_pre = %.4f m | sigma_S2 = %.4f m  -> 3.3 inlier tests use sigma_s3\n', ...
        sigma_s3, sigma_s3 / s_grid, pf.sigma_source, derived2.sigma_pre, sigma_s2);
fprintf('  %d patches: median %d pts, median rms %.4f m, median inlier ratio %.3f, median confidence %.3f, %d flagged for review\n', ...
        np, round(median(patch_table.n_points)), median(patch_table.rms_m), median(patch_table.inlier_ratio), ...
        median(patch_table.confidence), sum(patch_table.review_flag ~= ""));
fprintf('  normals: median normal_cond %.2f | ILL_COND_NORMAL (< %g) %d | undefined (< %g or degenerate: face_class "undefined") %d | DEGENERATE_PLANE %d | NON_PLANAR %d\n', ...
        median(patch_table.normal_cond, 'omitnan'), NORMAL_COND_FLAG, sum(contains(patch_table.review_flag, "ILL_COND_NORMAL")), ...
        NORMAL_COND_MIN, sum(patch_table.face_class == "undefined"), sum(contains(patch_table.review_flag, "DEGENERATE_PLANE")), ...
        sum(contains(patch_table.review_flag, "NON_PLANAR")));
log3 = {'3.3 features', sum(isS), sum(patch_id > 0), np, ...
    sprintf('sigma_s3 %.4f m = %.2f s_grid (%s), sigma_S2 %.4f m; inliers |r| <= %.1f sigma_s3 = %.4f m, <= %d refits; area cell %.3f m = %g s_grid; %d flagged (%d NON_PLANAR, %d ILL_COND_NORMAL, %d DEGENERATE_PLANE); %d face_class undefined', ...
            sigma_s3, sigma_s3 / s_grid, pf.sigma_source, sigma_s2, INLIER_KSIGMA, INLIER_KSIGMA * sigma_s3, REFIT_MAX_ITER, ...
            AREA_CELL_SGRID * s_grid, AREA_CELL_SGRID, sum(patch_table.review_flag ~= ""), sum(contains(patch_table.review_flag, "NON_PLANAR")), ...
            sum(contains(patch_table.review_flag, "ILL_COND_NORMAL")), sum(contains(patch_table.review_flag, "DEGENERATE_PLANE")), ...
            sum(patch_table.face_class == "undefined"))};

r_adj = ADJ_R_SGRID * s_grid;
adjacency = patch_adjacency(P, patch_id, cid, r_adj, patch_table, pf);
fprintf('  adjacency: %d patch pairs touch within %.3f m (%.1f s_grid); median normal angle %.1f deg (%d pairs NaN: a normal undefined)\n', ...
        height(adjacency), r_adj, ADJ_R_SGRID, median(adjacency.normal_angle_deg, 'omitnan'), sum(isnan(adjacency.normal_angle_deg)));
log3(end + 1, :) = {'3.3 adjacency', np, height(adjacency), np, ...
    sprintf('point pair <= %.3f m = %.1f s_grid (same S2 cluster, cross-cell rule); %d edges; normal_angle NaN for %d (face_class undefined); union_rms_change = PCA RMS(union) - max(PCA RMS a, b)', ...
            r_adj, ADJ_R_SGRID, height(adjacency), sum(isnan(adjacency.normal_angle_deg)))};

offset_flag = false(n, 1);  offset_m = nan(n, 1);
offset_thr = max(OFFSET_KSIGMA * sigma_s3, OFFSET_MIN_M);
if OFFSET_ENABLED
    [offset_flag, offset_m] = offset_flags(P, patch_id, np, pf, OFFSET_R_SGRID * s_grid, offset_thr);
end
fprintf('  offset flag: |offset along patch normal from the median within R = %.3f m (%.1f s_grid)| > %.4f m: %d points (enabled = %d)\n', ...
        OFFSET_R_SGRID * s_grid, OFFSET_R_SGRID, offset_thr, sum(offset_flag), OFFSET_ENABLED);
log3(end + 1, :) = {'3.3 offset flag', sum(patch_id > 0), sum(offset_flag), np, ...
    sprintf('R = %.3f m = %.1f s_grid within the patch; |offset| > max(%.1f sigma_s3, %.2f m) = %.4f m; flag only; enabled = %d', ...
            OFFSET_R_SGRID * s_grid, OFFSET_R_SGRID, OFFSET_KSIGMA, OFFSET_MIN_M, offset_thr, OFFSET_ENABLED)};
stage_rt(3) = toc(t3);

%% ---- STEP LOG, SAVE ------------------------------------------------------
step_log = cell2table([log1; log2; log3], 'VariableNames', {'step', 'n_in', 'n_assigned', 'n_regions_or_patches', 'detail'});
fprintf('\n--- S3 STEP LOG ---\n');
disp(step_log(:, 1:4));
n_unassigned = sum(isS & patch_id == 0);
fprintf('  Final: %d patches | %d of %d structure points assigned (%.3f) | %d unassigned | %d joint points\n', ...
        np, sum(patch_id > 0), n_structure, sum(patch_id > 0) / max(n_structure, 1), n_unassigned, sum(is_joint));

params.derived = struct('s_grid', s_grid, 'rho', rho, 'sigma_s2', sigma_s2, 'sigma_pre', derived2.sigma_pre, ...
    'sigma_s3', sigma_s3, 'sigma_used_3_3', 'sigma_s3', 'r_k50_median', r_k_median, ...
    'r_k_disk_estimate', sqrt(NORMAL_K / pi) * s_grid, 'r_abs', derived2.r_abs, 'r_d', derived2.r_d, 'r_link', derived2.r_link, ...
    'cd_th_median', derived2.cd_th_median, 'ed_th_median', derived2.ed_th_median, 'r_adj', r_adj, ...
    'offset_R', OFFSET_R_SGRID * s_grid, 'offset_thr', offset_thr, 'area_cell', AREA_CELL_SGRID * s_grid, ...
    'inlier_thr', INLIER_KSIGMA * sigma_s3, 'edge_band_frac', edge_band_frac, 'qn_test', derived2.qn_test);
meta = struct('script', 'S3_SurfacePatches', 'version', SCRIPT_VERSION, 's1_file', S1_FILE, 's2_file', S2_FILE, ...
    'dataset', dataset_name, 'run_date', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')), 'run_stage', RUN_STAGE, ...
    'runtime_s', toc(t_start), 'stage_runtime_s', stage_rt, 'n_points', n, 'n_structure', n_structure, ...
    'n_regions_pre_split', n_regions_pre_split, 'n_patches', np, 'n_unassigned', n_unassigned, 'kopt', kopt, ...
    'overrides', param_override, 'eig_check', eig_check, 'split_info', sinfo);
save(fullfile(OUTPUT_DIR, 'S3_patches.mat'), 'patch_id', 'patch_table', 'adjacency', 'params', 'spacing', 'meta', ...
     'is_joint', 'offset_flag', 'offset_m', 'region_pre', 'member_patch', 'assign_step', 'step_log', '-v7');
writetable(patch_table, fullfile(OUTPUT_DIR, 'S3_patch_table.csv'));
writetable(step_log, fullfile(OUTPUT_DIR, 'S3_step_log.csv'));
fprintf('\nSaved -> %s\n', fullfile(OUTPUT_DIR, 'S3_patches.mat'));

if SAVE_FIGURE
    save_qa_figure(P, isS, cid, patch_id, member_patch, region_pre, is_joint, curvature, kopt, edge_band_frac, patch_table, ...
                   adjacency, cl, dataset_name, NORMAL_K, fullfile(OUTPUT_DIR, 'S3_qa_figure.png'));
end
fprintf('S3 complete in %.1f s (stages %s s). Run S4_MemberModel next.\n\n', toc(t_start), mat2str(round(stage_rt, 1)));


%% ========================================================================
%  LOCAL FUNCTIONS - INPUT, CHECKPOINTS, LOGGING
%  ========================================================================

function [s1, s2] = newest_s2_pair(outputs_root)
% Most recently modified <outputs_root>/*/S2_segments.mat whose folder also holds S1_clean.mat.
    d = dir(fullfile(outputs_root, '*', 'S2_segments.mat'));
    d = d(arrayfun(@(x) isfile(fullfile(x.folder, 'S1_clean.mat')), d));
    if isempty(d)
        error('S3_SurfacePatches: no S2_segments.mat with an S1_clean.mat beside it under:\n  %s\nRun S1/S2 first or set PIPELINE_S2_FILE.', outputs_root);
    end
    [~, order] = sort([d.datenum], 'descend');
    s2 = fullfile(d(order(1)).folder, d(order(1)).name);
    s1 = fullfile(d(order(1)).folder, 'S1_clean.mat');
    if numel(d) > 1
        fprintf('  %d S2 outputs found - using the newest:\n', numel(d));
        for i = 1:numel(d)
            j = order(i);
            fprintf('    %s  %s%s\n', datestr(d(j).datenum, 'yyyy-mm-dd HH:MM'), d(j).folder, ternary_str(i == 1, '   <-- selected', '')); %#ok<DATST>
        end
    end
end

function p = canon_path(p)
% Absolute, symlink-free-ish comparison key ('/private/tmp' == '/tmp' on macOS).
    p = strrep(char(p), '/private/', '/');
end

function S = sub_struct(params, names)
    S = struct();
    for i = 1:numel(names), S.(names{i}) = params.(names{i}); end
end

function C = load_checkpoint(fpath, identity, params_stage1, names1, stage, run_stage)
% Load a stage checkpoint and refuse to mix runs: identity counts and every
% stage-1 parameter must match (SPEC 3, resume checks).
    if ~isfile(fpath)
        error('S3_SurfacePatches: RUN_STAGE = %d needs %s (run stage %d first).', run_stage, fpath, stage);
    end
    C = load(fpath);
    for f = {'n_points', 'n_structure'}
        if C.identity.(f{1}) ~= identity.(f{1})
            error('S3_SurfacePatches: checkpoint %s has %s = %d but the inputs have %d (different S1/S2 pair).', ...
                  fpath, f{1}, C.identity.(f{1}), identity.(f{1}));
        end
    end
    % v1.1: same counts are not enough (an S2 re-run can move structure points between clusters or swap
    % labels): the per-point S3 cluster fingerprint must match too
    if ~isfield(C.identity, 'struct_cid') || ~isequal(C.identity.struct_cid, identity.struct_cid)
        if isfield(C.identity, 'struct_cid') && numel(C.identity.struct_cid) == numel(identity.struct_cid)
            nd = sum(C.identity.struct_cid(:) ~= identity.struct_cid(:));
        else
            nd = NaN;
        end
        error('S3_SurfacePatches: checkpoint %s was built on other structure points / S2 cluster ids (%g points differ; different S1/S2 pair). Re-run from stage 1.', ...
              fpath, nd);
    end
    if ~strcmp(canon_path(C.identity.s2_file), canon_path(identity.s2_file))
        fprintf('  note: checkpoint was written from %s (counts match; continuing)\n', C.identity.s2_file);
    end
    check_params(C.params_stage1, params_stage1, names1, 1, run_stage);
end

function check_params(saved, now, names, stage, run_stage)
    for i = 1:numel(names)
        nm = names{i};
        if ~isfield(saved, nm) || ~isequal(saved.(nm), now.(nm))
            if isfield(saved, nm), was = mat2str_any(saved.(nm)); else, was = '(missing)'; end
            error('S3_SurfacePatches: RUN_STAGE = %d but stage-%d parameter %s = %s differs from the checkpoint (%s). Re-run from stage %d.', ...
                  run_stage, stage, nm, mat2str_any(now.(nm)), was, stage);
        end
    end
end

function s = mat2str_any(v)
    if ischar(v) || isstring(v), s = char(v); else, s = mat2str(v); end
end

function s = ternary_str(tf, a, b)
    if tf, s = a; else, s = b; end
end



%% ========================================================================
%  LOCAL FUNCTIONS - 3.1 NORMALS AND FEATURES
%  ========================================================================

function [lam, nrm] = neighbourhood_eig(Pc, N)
% Eigen-decomposition of the 1/m covariance of each neighbourhood N(i,:)
% (row i = the point and its neighbours, local indices), batched with pageeig.
% lam = [l1 l2 l3] descending (clamped >= 0); nrm = eigenvector of l3.
    m = size(N, 1);  lam = nan(m, 3);  nrm = nan(m, 3);
    bs = 20000;
    for s = 1:bs:m
        r = (s:min(m, s + bs - 1))';
        Nr = N(r, :);  kk = size(Nr, 2);
        X = reshape(Pc(Nr, 1), [], kk);  Y = reshape(Pc(Nr, 2), [], kk);  Z = reshape(Pc(Nr, 3), [], kk);
        X = X - X(:, 1);  Y = Y - Y(:, 1);  Z = Z - Z(:, 1);         % local origin: the query point
        ex = X - mean(X, 2);  ey = Y - mean(Y, 2);  ez = Z - mean(Z, 2);
        C = zeros(3, 3, numel(r));
        C(1, 1, :) = mean(ex .* ex, 2);  C(2, 2, :) = mean(ey .* ey, 2);  C(3, 3, :) = mean(ez .* ez, 2);
        C(1, 2, :) = mean(ex .* ey, 2);  C(1, 3, :) = mean(ex .* ez, 2);  C(2, 3, :) = mean(ey .* ez, 2);
        C(2, 1, :) = C(1, 2, :);  C(3, 1, :) = C(1, 3, :);  C(3, 2, :) = C(2, 3, :);
        [V, D] = pageeig(C);                                          % symmetric pages: ascending, orthonormal
        d = [squeeze(D(3, 3, :)), squeeze(D(2, 2, :)), squeeze(D(1, 1, :))];
        if numel(r) == 1, d = reshape(d, 1, 3); end
        lam(r, :) = max(d, 0);
        nrm(r, :) = reshape(V(:, 1, :), 3, [])';
    end
end

function [nrm, curv] = subset_normals(P, isS, knn_idx, row_of, k_eff, k)
% Normal + surface variation from the point and its first k stored neighbours
% (a subset of the exact k = NORMAL_K list, so also exact k-NN), batched pageeig.
    n = size(P, 1);  nrm = nan(n, 3);  curv = nan(n, 1);
    ii = find(isS & k_eff >= 2);
    if isempty(ii), return; end
    kk = min(k, size(knn_idx, 2));
    kr = min(kk, k_eff(ii));                                   % small clusters: fewer neighbours
    for g = reshape(unique(kr), 1, [])
        rows = find(kr == g);
        Ng = [ii(rows), double(knn_idx(row_of(ii(rows)), 1:g))];
        [lam, nv] = neighbourhood_eig(P, Ng);
        nrm(ii(rows), :) = nv;
        S = sum(lam, 2);  c = lam(:, 3) ./ S;  c(~(S > eps)) = NaN;
        curv(ii(rows)) = c;
    end
end

function chk = eig_crosscheck(Pc, N, lam, nrm, n_chk, seed)
% Compare pageeig against eig on a deterministic sample (SPEC 3.1 "cross-check").
    m = size(N, 1);
    q = subsample_idx(m, n_chk, 100 + seed);
    ang = zeros(numel(q), 1);  rel = zeros(numel(q), 1);
    for t = 1:numel(q)
        X = Pc(N(q(t), :), :);  X = X - X(1, :);
        Xc = X - mean(X, 1);  Cv = (Xc' * Xc) / size(X, 1);  Cv = (Cv + Cv') / 2;
        [V, D] = eig(Cv);  [ev, o] = sort(diag(D), 'descend');  V = V(:, o);
        ang(t) = acosd(min(1, abs(V(:, 3)' * nrm(q(t), :)')));
        rel(t) = max(abs(max(ev, 0)' - lam(q(t), :))) / max(sum(ev), eps);
    end
    ang(~isfinite(ang)) = 0;
    chk = struct('n', numel(q), 'max_normal_deg', max([ang; 0]), 'max_rel_lambda', max([rel; 0]));
end

function F = eigen_features(lam, nrm)
% Weinmann et al. (2015) eigen-features from descending eigenvalues; surface
% variation = Pauly curvature (Khaloo sigma(p)).  NaN where l1 ~ 0 (duplicates).
    l1 = lam(:, 1);  l2 = lam(:, 2);  l3 = lam(:, 3);  S = l1 + l2 + l3;
    ok = l1 > eps & S > eps;
    e = lam ./ S;
    F.linearity = (l1 - l2) ./ l1;
    F.planarity = (l2 - l3) ./ l1;
    F.scattering = l3 ./ l1;
    F.omnivariance = nthroot(prod(e, 2), 3);
    F.anisotropy = (l1 - l3) ./ l1;
    el = e .* log(e);  el(e <= 0) = 0;
    F.eigenentropy = -sum(el, 2);
    F.surface_variation = l3 ./ S;
    F.verticality = 1 - abs(nrm(:, 3));
    for f = fieldnames(F)', F.(f{1})(~ok) = NaN; end
end

function R = kopt_report(P, isS, cid, clusters, krange, n_sub, seed, K, s_grid)
% Weinmann (2015) eigenentropy-optimal neighbourhood size on a subsample.
% Covariances for every k come from cumulative sums over the distance-sorted
% neighbours (the point itself always included, as in 3.1).  REPORT ONLY.
    sidx = find(isS);
    q_all = sidx(subsample_idx(numel(sidx), n_sub, seed));
    kopt = [];  ang = [];  c50 = [];  cko = [];  r50 = [];  rko = [];
    for c = clusters
        gi = find(isS & cid == c);  m = numel(gi);
        kmax = min(max(krange), m - 1);
        ks = krange(krange <= kmax);
        if isempty(ks) || ~any(ks == K), continue; end
        loc = zeros(size(P, 1), 1);  loc(gi) = 1:m;
        qc = loc(q_all(cid(q_all) == c));
        if isempty(qc), continue; end
        Pc = P(gi, :);
        h = max(choose_cell(Pc, 6), 1.5 * sqrt(kmax / pi) * s_grid);
        [Dk, Ik] = knn_exact_idx(Pc, qc, kmax, h);
        N = [qc, Ik];  nq = numel(qc);
        X = reshape(Pc(N, 1), nq, []) - Pc(qc, 1);  Y = reshape(Pc(N, 2), nq, []) - Pc(qc, 2);  Z = reshape(Pc(N, 3), nq, []) - Pc(qc, 3);
        cols = ks + 1;  cnt = cols;                                % m = k + 1 points
        Sx = cumsum(X, 2);  Sy = cumsum(Y, 2);  Sz = cumsum(Z, 2);
        Sxx = cumsum(X .* X, 2);  Syy = cumsum(Y .* Y, 2);  Szz = cumsum(Z .* Z, 2);
        Sxy = cumsum(X .* Y, 2);  Sxz = cumsum(X .* Z, 2);  Syz = cumsum(Y .* Z, 2);
        mx = Sx(:, cols) ./ cnt;  my = Sy(:, cols) ./ cnt;  mz = Sz(:, cols) ./ cnt;
        nk = numel(ks);
        Cp = zeros(3, 3, nq * nk);
        Cp(1, 1, :) = reshape(Sxx(:, cols) ./ cnt - mx .* mx, 1, 1, []);
        Cp(2, 2, :) = reshape(Syy(:, cols) ./ cnt - my .* my, 1, 1, []);
        Cp(3, 3, :) = reshape(Szz(:, cols) ./ cnt - mz .* mz, 1, 1, []);
        Cp(1, 2, :) = reshape(Sxy(:, cols) ./ cnt - mx .* my, 1, 1, []);  Cp(2, 1, :) = Cp(1, 2, :);
        Cp(1, 3, :) = reshape(Sxz(:, cols) ./ cnt - mx .* mz, 1, 1, []);  Cp(3, 1, :) = Cp(1, 3, :);
        Cp(2, 3, :) = reshape(Syz(:, cols) ./ cnt - my .* mz, 1, 1, []);  Cp(3, 2, :) = Cp(2, 3, :);
        [V, D] = pageeig(Cp);
        ev = max([reshape(D(1, 1, :), [], 1), reshape(D(2, 2, :), [], 1), reshape(D(3, 3, :), [], 1)], 0);   % ascending
        e = ev ./ max(sum(ev, 2), eps);  el = e .* log(e);  el(e <= 0) = 0;
        H = reshape(-sum(el, 2), nq, nk);                          % eigenentropy (q x k)
        curv = reshape(ev(:, 1) ./ max(sum(ev, 2), eps), nq, nk);
        Nv = reshape(V(:, 1, :), 3, [])';                          % smallest-eigenvalue vector per page
        [~, j] = min(H, [], 2);
        jK = find(ks == K);
        pk = sub2ind([nq nk], (1:nq)', j);  pK = sub2ind([nq nk], (1:nq)', repmat(jK, nq, 1));
        kopt = [kopt; ks(j)'];                                                     %#ok<AGROW>
        ang = [ang; acosd(min(1, abs(sum(Nv(pk, :) .* Nv(pK, :), 2))))];            %#ok<AGROW>
        c50 = [c50; curv(pK)];  cko = [cko; curv(pk)];                             %#ok<AGROW>
        r50 = [r50; Dk(:, K)];  rko = [rko; Dk(sub2ind(size(Dk), (1:nq)', ks(j)'))]; %#ok<AGROW>
    end
    R = struct('enabled', true, 'n', numel(kopt), 'range', [min(krange) max(krange)], 'K', K, ...
        'kopt_median', median(kopt), 'kopt_p10', prc(kopt, 10), 'kopt_p90', prc(kopt, 90), ...
        'frac_at_min', mean(kopt == min(krange)), 'frac_at_max', mean(kopt == max(krange)), 'frac_below_K', mean(kopt < K), ...
        'normal_angle_median_deg', median(ang), 'normal_angle_p90_deg', prc(ang, 90), ...
        'curv_K_median', median(c50), 'curv_kopt_median', median(cko), ...
        'r_K_median_sgrid', median(r50) / s_grid, 'r_kopt_median_sgrid', median(rko) / s_grid, 'kopt_values', kopt);
    fprintf('  k_opt (Weinmann, %d pts, k = %d..%d): median %g (p10 %g, p90 %g), %.1f %% at k_min, %.1f %% at k_max, %.1f %% below k = %d\n', ...
            R.n, R.range, R.kopt_median, R.kopt_p10, R.kopt_p90, 100 * R.frac_at_min, 100 * R.frac_at_max, 100 * R.frac_below_K, K);
    fprintf('         normal angle k = %d vs k_opt: median %.1f deg, p90 %.1f deg | curvature median %.4f (k = %d) vs %.4f (k_opt) | radius %.2f vs %.2f s_grid\n', ...
            K, R.normal_angle_median_deg, R.normal_angle_p90_deg, R.curv_K_median, K, R.curv_kopt_median, R.r_K_median_sgrid, R.r_kopt_median_sgrid);
end

function v = kopt_n(k)
    if isfield(k, 'n'), v = k.n; else, v = 0; end
end

function s = kopt_detail(k, K)
    if ~isfield(k, 'enabled') || ~k.enabled || ~isfield(k, 'n')
        s = 'k_opt report disabled';  return
    end
    s = sprintf(['Weinmann k_opt (report only) on %d pts: median %g, p10 %g, p90 %g, at k_min %.1f %%, at k_max %.1f %%, below k=%d %.1f %%; ' ...
                 'normal angle k=%d vs k_opt median %.1f / p90 %.1f deg; curvature median %.4f vs %.4f; radius %.2f vs %.2f s_grid; edge band (c > %.2f) %.1f %%'], ...
        k.n, k.kopt_median, k.kopt_p10, k.kopt_p90, 100 * k.frac_at_min, 100 * k.frac_at_max, K, 100 * k.frac_below_K, K, ...
        k.normal_angle_median_deg, k.normal_angle_p90_deg, k.curv_K_median, k.curv_kopt_median, k.r_K_median_sgrid, ...
        k.r_kopt_median_sgrid, k.edge_band_c, 100 * k.edge_band_frac);
end


%% ========================================================================
%  LOCAL FUNCTIONS - 3.2 REGION GROWING, ABSORPTION
%  ========================================================================

function NBl = local_nbrs(NBg, gi, n)
% Global neighbour rows -> local (cluster) indices.
    loc = zeros(n, 1);  loc(gi) = 1:numel(gi);
    NBl = loc(double(NBg));
    NBl = reshape(NBl, size(NBg));
end

function q = qn_scale(X, qn_const)
% Rousseeuw-Croux Qn of every row of X: qn_const x the h(h-1)/2-th smallest
% |x_a - x_b| over all pairs a < b, h = floor(k/2) + 1 (~ the first quartile;
% Khaloo & Lattanzi 2017).  No finite-sample factor.  sort only (no quantile).
    [m, k] = size(X);  q = zeros(m, 1);
    if k < 2, return; end
    [a, b] = find(triu(true(k), 1));
    hh = floor(k / 2) + 1;  kq = min(numel(a), hh * (hh - 1) / 2);
    bs = max(1, floor(2e6 / numel(a)));
    for s = 1:bs:m
        r = s:min(m, s + bs - 1);
        d = sort(abs(X(r, a) - X(r, b)), 2);
        q(r) = qn_const * d(:, kq);
    end
end

function T = qn_selftest(qn_const)
% Unit test of qn_scale: constant input -> 0; N(0,1) -> ~1 (n = 2001) and the
% small-sample value at the growth neighbourhood size (n = 51, no correction).
    rs = RandStream('mt19937ar', 'Seed', 5);
    T.constant = qn_scale(3 * ones(1, 51), qn_const);
    T.gauss_51 = mean(qn_scale(randn(rs, 400, 51), qn_const));
    T.gauss_2001 = qn_scale(randn(rs, 1, 2001), qn_const);
    if T.constant ~= 0 || abs(T.gauss_2001 - 1) > 0.1
        error('S3_SurfacePatches: qn_scale self-test failed (constant %g, gaussian %g).', T.constant, T.gauss_2001);
    end
end

function [reg, cd_th, ed_th, info] = grow_regions(Pc, NB, Nrm, curv, theta, ref, upd, min_pts, qn_const)
% Khaloo & Lattanzi (2017) region growing on one cluster.  NB = k-NN (local
% indices, self excluded).  CD_th / ED_th depend only on p_i and N(p_i), so
% they are precomputed; the sequential loop is index arithmetic on a
% preallocated queue.
    m = size(Pc, 1);  k = size(NB, 2);
    valid = all(isfinite(Nrm), 2) & isfinite(curv);
    dx = reshape(Pc(NB, 1), m, k) - Pc(:, 1);
    dy = reshape(Pc(NB, 2), m, k) - Pc(:, 2);
    dz = reshape(Pc(NB, 3), m, k) - Pc(:, 3);
    ED = sqrt(dx.^2 + dy.^2 + dz.^2);
    CD = abs(dx .* Nrm(:, 1) + dy .* Nrm(:, 2) + dz .* Nrm(:, 3));
    cd_th = median(CD, 2) + 2 * qn_scale(CD, qn_const);
    ed_th = median(ED, 2);
    geo = CD <= cd_th & ED <= ed_th;                             % NaN normals -> false
    cosT = abs(reshape(Nrm(NB, 1), m, k) .* Nrm(:, 1) + reshape(Nrm(NB, 2), m, k) .* Nrm(:, 2) + ...
               reshape(Nrm(NB, 3), m, k) .* Nrm(:, 3));
    cmin = cosd(theta);
    accT = (geo & cosT >= cmin)';                                % k x m (column access in the loop)
    geoT = geo';  NBt = NB';
    key = curv;  key(~valid) = Inf;
    [~, order] = sortrows([key, (1:m)']);                       % ascending curvature, ties by index
    reg = zeros(m, 1);  queue = zeros(m, 1);
    r = 0;  n_dis = 0;
    region_ref = strcmpi(ref, 'region');
    for s = order'
        if reg(s) ~= 0 || ~valid(s), continue; end
        r = r + 1;  reg(s) = r;  queue(1) = s;  head = 1;  tail = 1;
        if region_ref, sumN = Nrm(s, :);  nref = sumN;  since = 0; end
        while head <= tail
            i = queue(head);  head = head + 1;
            nb = NBt(:, i);
            if region_ref
                ok = geoT(:, i) & reg(nb) == 0 & valid(nb);
                cand = nb(ok);
                cand = cand(abs(Nrm(cand, :) * nref') >= cmin);
            else
                cand = nb(accT(:, i) & reg(nb) == 0);
            end
            if isempty(cand), continue; end
            reg(cand) = r;
            queue(tail + 1:tail + numel(cand)) = cand;  tail = tail + numel(cand);
            if region_ref
                sg = sign(Nrm(cand, :) * nref');  sg(sg == 0) = 1;
                sumN = sumN + sum(Nrm(cand, :) .* sg, 1);  since = since + numel(cand);
                if since >= upd, nref = sumN / norm(sumN);  since = 0; end
            end
        end
        if tail < min_pts                                        % dissolve back to unassigned
            reg(queue(1:tail)) = 0;  r = r - 1;  n_dis = n_dis + 1;
        end
    end
    % v1.1: DISTINCT points left in no region (dissolved points are re-seeded and may dissolve again, so
    % summing tail per dissolved attempt counted points several times: V1 2229 vs 680 distinct).
    % n_dissolved = number of dissolved growth attempts.
    n_dis_pts = sum(valid & reg == 0);
    info = struct('n_regions', r, 'n_dissolved', n_dis, 'n_dissolved_pts', n_dis_pts);
end

function sigma = region_sigma(P, reg, min_pts, fallback)
% Median over regions with >= min_pts points of 1.4826 x MAD of the residuals
% to the region's PCA plane (the sigma_s3 estimator, applied before the split).
    ids = unique(reg(reg > 0));  v = [];
    for r = ids'
        ii = find(reg == r);
        if numel(ii) < min_pts, continue; end
        [~, V, mu] = sorted_eig(P(ii, :));
        res = (P(ii, :) - mu) * V(:, 3);
        v(end + 1) = 1.4826 * median(abs(res - median(res))); %#ok<AGROW>
    end
    if isempty(v), sigma = fallback; else, sigma = median(v); end
end

function [reg, moved] = absorb_points(P, isS, cid, reg, knn_idx, row_of, k_eff, Nrm, cd_th, sig_thr, r_abs, max_pass)
% SPEC 3.2b: an unassigned structure point joins the region of its nearest
% assigned neighbour (same cluster, within r_abs) if its distance to that
% region's LOCAL plane (PCA of the region's points among its k-NN; the
% neighbour's tangent plane when fewer than 3) is <= max(CD_th, sig_thr).
% Passes use the previous pass's assignment (order-independent, deterministic).
    moved = zeros(1, 0);
    for pass = 1:max_pass
        new = zeros(0, 2);
        for c = reshape(unique(cid(isS)), 1, [])
            U = find(isS & cid == c & reg == 0);  A = find(isS & cid == c & reg > 0);
            if isempty(U) || isempty(A), continue; end
            [j, ~] = nearest_in_set(P, U, A, r_abs);
            ok = j > 0;  U = U(ok);  j = j(ok);
            if isempty(U), continue; end
            tr = reg(j);
            kk = size(knn_idx, 2);
            NB = double(knn_idx(row_of(U), :));
            NB(:, (1:kk) > max(k_eff(U))) = 0;
            M = NB > 0;  NBs = NB;  NBs(~M) = 1;
            M = M & reshape(reg(NBs), size(NBs)) == tr;          % region members among the k-NN (reshape: a
                                                                  %   1-row NBs would index reg into a column)
            d = local_plane_dist(P, U, NBs, M, j, Nrm);
            thr = max(cd_th(U), sig_thr);  thr(~isfinite(thr)) = sig_thr;
            acc = d <= thr;
            new = [new; U(acc), tr(acc)]; %#ok<AGROW>
        end
        if isempty(new), break; end
        reg(new(:, 1)) = new(:, 2);
        moved(end + 1) = size(new, 1); %#ok<AGROW>
    end
end

function [reg, moved] = absorb_leftovers(P, isS, reg, knn_idx, row_of, thr, r_abs, max_pass, no_target)
% Post-split pass for the points no earlier step placed.  Candidates = the
% patches of the point's k-NN within r_abs (same S2 cluster by construction
% of the k-NN); the point joins the candidate whose PCA plane is nearest, if
% that distance <= thr (patches are planar faces here, so the loose k = 50
% CD_th of the region pass is not used).  v1.1: patches with no_target(id)
% (the non-planar residual faces: no plane to test against) are not candidates.
    moved = zeros(1, 0);
    if nargin < 9, no_target = false(0, 1); end
    for pass = 1:max_pass
        ids = reg(reg > 0);
        U = find(isS & reg == 0);
        if isempty(ids) || isempty(U), return; end
        np = max(ids);
        [mu, nv] = group_planes(P(reg > 0, :), ids, np);
        NB = double(knn_idx(row_of(U), :));  M = NB > 0;  NB(~M) = 1;
        t = reshape(reg(NB), size(NB));
        dn = sqrt(reshape(sum((P(NB(:), :) - repmat(P(U, :), size(NB, 2), 1)).^2, 2), size(NB)));
        t(~M | dn > r_abs) = 0;
        if any(no_target)
            bad = [no_target(:); false(max(np - numel(no_target), 0), 1)];
            tt = t;  tt(tt == 0) = 1;
            t(t > 0 & reshape(bad(tt), size(t))) = 0;
        end
        % candidates passing the plane test; choose the one holding most of the point's k-NN
        % (within r_abs), ties -> nearest plane.  (Coplanar crossing braces tie on the plane.)
        best = inf(numel(U), 1);  bt = zeros(numel(U), 1);  bc = zeros(numel(U), 1);
        for q = 1:size(t, 2)
            tq = t(:, q);  ok = tq > 0;
            if ~any(ok), continue; end
            d = inf(numel(U), 1);
            d(ok) = abs(sum((P(U(ok), :) - mu(tq(ok), :)) .* nv(tq(ok), :), 2));
            c = sum(t == tq, 2);  c(~ok | d > thr) = 0;
            better = c > bc | (c == bc & c > 0 & d < best);
            best(better) = d(better);  bt(better) = tq(better);  bc(better) = c(better);
        end
        acc = best <= thr;
        if ~any(acc), break; end
        reg(U(acc)) = bt(acc);
        moved(end + 1) = sum(acc); %#ok<AGROW>
    end
end

function [mu, nv] = group_planes(X, g, ng)
% PCA plane (centroid, normal) of every group g = 1..ng of the rows of X, from
% accumulated moments (about the global mean for conditioning).
    o = mean(X, 1);  X = X - o;
    cnt = accumarray(g, 1, [ng 1]);  cs = max(cnt, 1);
    S = [accumarray(g, X(:, 1), [ng 1]), accumarray(g, X(:, 2), [ng 1]), accumarray(g, X(:, 3), [ng 1])];
    m = S ./ cs;
    pr = [1 1; 2 2; 3 3; 1 2; 1 3; 2 3];  C = zeros(3, 3, ng);
    for q = 1:6
        v = accumarray(g, X(:, pr(q, 1)) .* X(:, pr(q, 2)), [ng 1]) ./ cs - m(:, pr(q, 1)) .* m(:, pr(q, 2));
        C(pr(q, 1), pr(q, 2), :) = v;  C(pr(q, 2), pr(q, 1), :) = v;
    end
    [V, ~] = pageeig(C);
    nv = reshape(V(:, 1, :), 3, [])';
    mu = m + o;
    nv(cnt < 3, :) = NaN;
end

function d = local_plane_dist(P, U, NB, M, j, Nrm)
% |distance| of P(U) to the PCA plane of its masked neighbours (M), batched;
% where fewer than 3 are masked, to the tangent plane of point j.
    nu = numel(U);  kk = size(NB, 2);
    X = reshape(P(NB, 1), nu, kk) - P(U, 1);  Y = reshape(P(NB, 2), nu, kk) - P(U, 2);  Z = reshape(P(NB, 3), nu, kk) - P(U, 3);
    w = double(M);  cnt = sum(w, 2);  cs = max(cnt, 1);
    mx = sum(X .* w, 2) ./ cs;  my = sum(Y .* w, 2) ./ cs;  mz = sum(Z .* w, 2) ./ cs;
    ex = (X - mx) .* w;  ey = (Y - my) .* w;  ez = (Z - mz) .* w;
    C = zeros(3, 3, nu);
    C(1, 1, :) = sum(ex .* ex, 2) ./ cs;  C(2, 2, :) = sum(ey .* ey, 2) ./ cs;  C(3, 3, :) = sum(ez .* ez, 2) ./ cs;
    C(1, 2, :) = sum(ex .* ey, 2) ./ cs;  C(1, 3, :) = sum(ex .* ez, 2) ./ cs;  C(2, 3, :) = sum(ey .* ez, 2) ./ cs;
    C(2, 1, :) = C(1, 2, :);  C(3, 1, :) = C(1, 3, :);  C(3, 2, :) = C(2, 3, :);
    [V, ~] = pageeig(C);
    nv = reshape(V(:, 1, :), 3, [])';
    d = abs(-mx .* nv(:, 1) - my .* nv(:, 2) - mz .* nv(:, 3));  % the point is the local origin
    few = cnt < 3;
    if any(few)
        nj = Nrm(j(few), :);
        dj = abs(sum((P(U(few), :) - P(j(few), :)) .* nj, 2));
        dj(~isfinite(dj)) = Inf;
        d(few) = dj;
    end
end


%% ========================================================================
%  LOCAL FUNCTIONS - 3.2c IN-PLANE DIRECTION SPLIT
%  ========================================================================

function sigma = local_sigma(P, isS, knn_idx, row_of, k_eff, k)
% 1.4826 x MAD of each structure point's residual to the PCA plane of its k
% nearest neighbours (self excluded), divided by sqrt(1 + 1/k).  Batched.
    ii = find(isS & k_eff >= max(k, 3));
    if isempty(ii), sigma = NaN; return; end
    k = min(k, min(k_eff(ii)));
    N = double(knn_idx(row_of(ii), 1:k));  m = numel(ii);
    X = reshape(P(N, 1), m, k) - P(ii, 1);  Y = reshape(P(N, 2), m, k) - P(ii, 2);  Z = reshape(P(N, 3), m, k) - P(ii, 3);
    mx = mean(X, 2);  my = mean(Y, 2);  mz = mean(Z, 2);  ex = X - mx;  ey = Y - my;  ez = Z - mz;
    C = zeros(3, 3, m);
    C(1, 1, :) = mean(ex .* ex, 2);  C(2, 2, :) = mean(ey .* ey, 2);  C(3, 3, :) = mean(ez .* ez, 2);
    C(1, 2, :) = mean(ex .* ey, 2);  C(1, 3, :) = mean(ex .* ez, 2);  C(2, 3, :) = mean(ey .* ez, 2);
    C(2, 1, :) = C(1, 2, :);  C(3, 1, :) = C(1, 3, :);  C(3, 2, :) = C(2, 3, :);
    [V, ~] = pageeig(C);  nv = reshape(V(:, 1, :), 3, [])';
    r = -(mx .* nv(:, 1) + my .* nv(:, 2) + mz .* nv(:, 3));
    sigma = 1.4826 * median(abs(r - median(r))) / sqrt(1 + 1 / k);
end

function [face, n_off] = clean_faces(P, face, curv, thr)
% A k = 50 normal near a narrow face's edge is blended toward the adjacent
% face, so a mode can hold points of BOTH faces.  Each face refits its plane
% on its flatter half (curvature <= face median), then on the inliers of that
% fit; members farther than thr go back to the pool (same sub-patch; purity
% cannot change) and are re-placed by plane in assign_pool_to_faces.
    n_off = 0;
    [ss, o] = sort(face);  o = o(ss > 0);  ss = ss(ss > 0);
    brk = [0; find(diff(ss)); numel(ss)];
    for b = 1:numel(brk) - 1
        ii = o(brk(b) + 1:brk(b + 1));
        c = curv(ii);  core = c <= median(c(isfinite(c)));
        if sum(core) < 3, core = true(numel(ii), 1); end
        if numel(ii) < 3, continue; end
        [~, V, mu] = sorted_eig(P(ii(core), :));
        r = abs((P(ii, :) - mu) * V(:, 3));
        inl = core & r <= thr;
        if sum(inl) >= 3
            [~, V, mu] = sorted_eig(P(ii(inl), :));
            r = abs((P(ii, :) - mu) * V(:, 3));
        end
        off = r > thr;
        face(ii(off)) = 0;  n_off = n_off + sum(off);
    end
end

function [face, n_assigned] = assign_pool_to_faces(P, sub, face, r0, knn_idx, row_of)
% Points of a sub-patch not yet on a face (between normal modes, one-strip
% and phase-2 JOINT points) join a face of THE SAME sub-patch, so member
% purity cannot change: among the faces present in the point's k-NN, the one
% whose plane (PCA of its current points) is nearest; with none in the k-NN,
% the face of the nearest face point.  A sub-patch without faces becomes one.
    n_assigned = 0;
    next = max([face; 0]);
    fids = unique(face(face > 0));
    if ~isempty(fids)
        [fmu, fnv] = group_planes(P(face > 0, :), face(face > 0), max(fids));
    end
    [ss, o] = sort(sub);  o = o(ss > 0);  ss = ss(ss > 0);
    brk = [0; find(diff(ss)); numel(ss)];
    for b = 1:numel(brk) - 1
        ii = sort(o(brk(b) + 1:brk(b + 1)));
        pool = ii(face(ii) == 0);
        if isempty(pool), continue; end
        tgt = ii(face(ii) > 0);
        if isempty(tgt)
            next = next + 1;  face(ii) = next;  n_assigned = n_assigned + numel(pool);  continue
        end
        j = nearest_widening(P, pool, tgt, r0);
        pick = face(j);
        NB = double(knn_idx(row_of(pool), :));  M = NB > 0;  NB(~M) = 1;
        fN = reshape(face(NB), size(NB));  sN = reshape(sub(NB), size(NB));
        fN(~M | sN ~= ss(brk(b) + 1)) = 0;
        best = inf(numel(pool), 1);
        for q = 1:size(fN, 2)
            f = fN(:, q);  ok = f > 0;
            if ~any(ok), continue; end
            d = inf(numel(pool), 1);
            d(ok) = abs(sum((P(pool(ok), :) - fmu(f(ok), :)) .* fnv(f(ok), :), 2));
            bt = d < best;  best(bt) = d(bt);  pick(bt) = f(bt);
        end
        face(pool) = pick;  n_assigned = n_assigned + numel(pool);
    end
end

function [face, n_moved, n_new, left] = refine_faces(P, sub, face, step, Nrm, curv, thr, fcfg)
% Per sub-patch: points placed by the pool step (step 2) that lie > thr from
% the plane of their face's core (step-1 points) are cut into planes of their
% own (face_split); pieces that make no face stay where they were.  Splits
% within one sub-patch only, so member purity cannot fall.
% v1.1: left = the off-plane points that got no new face (sorted row indices;
% residual_faces decides where they go).
    n_moved = 0;  n_new = 0;  left = zeros(0, 1);
    next = max([face; 0]);
    q = find(face > 0 & step == 2);
    if isempty(q), return; end
    fids = unique(face(face > 0 & step == 1));
    if isempty(fids)
        off = q;                                                   % no face has a core: nothing is on a plane
    else
        [cmu, cnv] = group_planes(P(face > 0 & step == 1, :), face(face > 0 & step == 1), max(face));
        d = abs(sum((P(q, :) - cmu(face(q), :)) .* cnv(face(q), :), 2));
        off = q(~(d <= thr));                                      % NaN plane (no core) counts as off
    end
    left = sort(off);
    if numel(off) < fcfg.min_region || isempty(fids), return; end
    got = false(size(face));
    [ss, o] = sort(sub(off));  off = off(o);
    brk = [0; find(diff(ss)); numel(ss)];
    for b = 1:numel(brk) - 1
        io = sort(off(brk(b) + 1:brk(b + 1)));
        if numel(io) < fcfg.min_region, continue; end
        lab = face_split(P(io, :), Nrm(io, :), curv(io), fcfg, 5000 + ss(brk(b) + 1));
        ok = lab > 0;
        face(io(ok)) = lab(ok) + next;  got(io(ok)) = true;
        next = next + max([lab; 0]);
        n_new = n_new + numel(unique(lab(ok)));  n_moved = n_moved + sum(ok);
    end
    left = left(~got(left));
end

function [face, step, n_res, n_res_pts, res_ids] = residual_faces(sub, face, step, left, min_pts, make_faces)
% v1.1 (3.2c iv): the pool step places every leftover point of a sub-patch on
% SOME face with no plane-distance gate, and refine_faces rescues only groups
% that form planes >= REFINE_MIN_PTS.  What is still off its host face's core
% plane ('left') is marked step = 6 (-> n_off_plane, NON_PLANAR in 3.3).  With
% make_faces, it is also collected per sub-patch into ONE residual face when it
% holds >= min_pts points (smaller groups stay in their host face).  Same
% sub-patch: member purity cannot fall; res_ids = the residual face ids.
    n_res = 0;  n_res_pts = 0;  res_ids = zeros(0, 1);
    if isempty(left), return; end
    step(left) = 6;
    if ~make_faces, return; end
    next = max([face; 0]);
    [ss, o] = sort(sub(left));  lf = left(o);                      % stable: rows ascending within a sub-patch
    brk = [0; find(diff(ss)); numel(ss)];
    for b = 1:numel(brk) - 1
        io = lf(brk(b) + 1:brk(b + 1));
        if ss(brk(b) + 1) <= 0 || numel(io) < min_pts, continue; end
        next = next + 1;  face(io) = next;  res_ids(end + 1, 1) = next; %#ok<AGROW>
        n_res = n_res + 1;  n_res_pts = n_res_pts + numel(io);
    end
end

function [raw, n_drop, n_pts] = drop_small_patches(raw, min_pts)
% v1.1: patches with fewer than min_pts points go back to the pool (raw = 0).
% The header promises nothing below MIN_REGION_PTS; clean_faces, the refinement
% and the residual split can shrink a face after it was made.
    n_drop = 0;  n_pts = 0;
    k = raw > 0;
    if ~any(k), return; end
    cnt = accumarray(raw(k), 1);
    small = cnt > 0 & cnt < min_pts;
    if ~any(small), return; end
    kill = k;  kill(k) = small(raw(k));
    raw(kill) = 0;  n_drop = sum(small);  n_pts = sum(kill);
end

function [face, info] = face_split_all(P, region, Nrm, curv, cfg, enabled)
% Planarity guard over every grown region; returns face ids (unique over the
% cloud, 0 = between modes / in a small piece).
    n = size(P, 1);  face = zeros(n, 1);  info = struct('n_faces', 0, 'n_modes', 0);
    [~, ord] = sort(region);  ord = ord(region(ord) > 0);
    rs = region(ord);  brk = [0; find(diff(rs)); numel(rs)];
    next = 0;
    for b = 1:numel(brk) - 1
        ii = sort(ord(brk(b) + 1:brk(b + 1)));
        if ~enabled || numel(ii) < cfg.min_pts
            next = next + 1;  face(ii) = next;  continue
        end
        [lab, nm] = face_split(P(ii, :), Nrm(ii, :), curv(ii), cfg, region(ii(1)));
        ok = lab > 0;
        face(ii(ok)) = lab(ok) + next;
        next = next + max([lab; 0]);
        info.n_modes = info.n_modes + nm;
    end
    info.n_faces = numel(unique(face(face > 0)));
end

function [lab, n_planes] = face_split(X, Nrm, curv, cfg, seed)
% Planar faces of one member piece by sequential plane extraction (Noichl
% 9.8 RANSAC idea, deterministic): hypotheses = the planes through the
% flattest points with their FACE_K normals; score = inliers within cfg.thr
% (on a fixed subsample); the best is refit by PCA on its inliers, which are
% removed; repeat.  A hypothesis parallel (within cfg.angle) to an extracted
% plane and within 2 x thr of it is rejected (no noise slivers).  Faces =
% connected components (r_link, cross-cell rule) per plane, >= min_region.
    nr = size(X, 1);  lab = zeros(nr, 1);  n_planes = 0;
    ok = all(isfinite(Nrm), 2) & isfinite(curv);
    if nr < cfg.min_region || sum(ok) < 3, return; end
    v = find(ok & curv <= median(curv(ok)));
    h = v(subsample_idx(numel(v), cfg.max_cand, 2000 + seed));
    Hn = Nrm(h, :);  Hd = sum(Hn .* X(h, :), 2);               % plane: n . x = d
    sc = subsample_idx(nr, cfg.max_votes, 1000 + seed);           % scoring subsample
    alive = true(nr, 1);  valid = true(numel(h), 1);
    planes = zeros(0, 4);  plab = zeros(nr, 1);
    need = max(cfg.min_region, cfg.min_frac * nr);
    cosA = cosd(cfg.angle);
    for it = 1:12
        if sum(alive) < need, break; end
        sa = sc(alive(sc));
        if isempty(sa), break; end
        cnt = sum(abs(X(sa, :) * Hn' - Hd') <= cfg.thr, 1)' * (sum(alive) / numel(sa));
        cnt(~valid) = 0;
        [cm, k] = max(cnt);
        if cm < need, break; end
        inl = alive & abs(X * Hn(k, :)' - Hd(k)) <= cfg.thr;
        if sum(inl) >= 3
            [~, V, mu] = sorted_eig(X(inl, :));  nv = V(:, 3)';  d0 = nv * mu';
            inl2 = alive & abs(X * nv' - d0) <= cfg.thr;
            if sum(inl2) >= sum(inl) / 2, inl = inl2;  else, nv = Hn(k, :);  d0 = Hd(k); end
        else
            nv = Hn(k, :);  d0 = Hd(k);
        end
        valid(k) = false;
        if sum(inl) < need, continue; end
        planes(end + 1, :) = [nv d0]; %#ok<AGROW>
        plab(inl) = size(planes, 1);  alive(inl) = false;
        par = abs(Hn * nv') >= cosA & abs(Hd .* sign(Hn * nv') - d0) <= 2 * cfg.thr;
        valid(par) = false;                                     % no second plane in this plane's band
        if ~any(valid), break; end
    end
    n_planes = size(planes, 1);
    t = 0;
    for m = 1:n_planes
        idx = find(plab == m);
        if numel(idx) < cfg.min_region, continue; end
        [a, b] = pairs_within(X(idx, :), cfg.r_link);
        comp = conncomp(graph(a, b, [], numel(idx)))';
        cs = accumarray(comp, 1);
        big = find(cs >= cfg.min_region);
        map = zeros(numel(cs), 1);  map(big) = t + (1:numel(big));
        lab(idx) = map(comp);
        t = t + numel(big);
    end
end

function [patch, is_joint, info, dg] = split_all(P, region, cfg, enabled)
% Run the direction split on every region; returns raw patch ids (unique over
% the cloud, 0 = unassigned) and the JOINT mask.
    n = size(P, 1);  patch = zeros(n, 1);  is_joint = false(n, 1);
    dg = struct('L', nan(n, 1), 'phi', nan(n, 1), 'spread', nan(n, 1), 'cnt', nan(n, 1));
    info = struct('n_regions', 0, 'n_sub', 0, 'n_joint_assigned', 0, 'n_small_merged', 0, 'n_small_dropped', 0, ...
                  'n_small_dropped_pts', 0, 'n_regions_split', 0, 'n_all_joint_regions', 0, ...
                  'n_disk_exact', 0, 'n_disk_grid', 0, 'disk_cand_max', 0);
    ids = unique(region(region > 0));
    info.n_regions = numel(ids);
    [~, ord] = sort(region);  ord = ord(region(ord) > 0);
    rs = region(ord);  brk = [0; find(diff(rs)); numel(rs)];
    next = 0;
    for b = 1:numel(brk) - 1
        ii = ord(brk(b) + 1:brk(b + 1));  ii = sort(ii);
        if ~enabled || numel(ii) < cfg.min_pts
            next = next + 1;  patch(ii) = next;  continue
        end
        [sub, jt, si, d1] = split_region(P(ii, :), cfg);
        is_joint(ii) = jt;
        dg.L(ii) = d1.L;  dg.phi(ii) = d1.phi;  dg.spread(ii) = d1.spread;  dg.cnt(ii) = d1.cnt;
        ok = sub > 0;
        patch(ii(ok)) = sub(ok) + next;
        next = next + max([sub; 0]);
        info.n_joint_assigned = info.n_joint_assigned + si.n_joint_assigned;
        info.n_small_merged = info.n_small_merged + si.n_small_merged;
        info.n_small_dropped = info.n_small_dropped + si.n_small_dropped;
        info.n_small_dropped_pts = info.n_small_dropped_pts + si.n_small_dropped_pts;
        info.n_regions_split = info.n_regions_split + (max([sub; 0]) > 1);
        info.n_all_joint_regions = info.n_all_joint_regions + si.all_joint;
        info.n_disk_exact = info.n_disk_exact + strcmp(si.disk_how, 'exact');
        info.n_disk_grid = info.n_disk_grid + strcmp(si.disk_how, 'grid');
        info.disk_cand_max = max(info.disk_cand_max, si.disk_cand);
    end
    info.n_sub = numel(unique(patch(patch > 0)));
end

function [sub, joint, info, dg] = split_region(X3, cfg)
% SPEC 3.2c on one region: plane + 2D frame, per-point in-plane direction phi
% and linearity L within r_d (2D hash grid, cross-cell rule), JOINT mask,
% direction-constrained growth (or histogram modes), small sub-patch merge,
% joint attachment to the nearest sub-patch centre line.
    nr = size(X3, 1);
    info = struct('n_joint_assigned', 0, 'n_small_merged', 0, 'n_small_dropped', 0, 'n_small_dropped_pts', 0, 'all_joint', 0, ...
                  'disk_how', '', 'disk_cand', 0);
    [~, V, mu] = sorted_eig(X3);
    UV = (X3 - mu) * V(:, 1:2);
    % neighbourhood moments within r_d (self included): exact pairs cell block by cell block (bounded memory),
    % or the density-independent grid accumulation on dense clouds (v1.1, SPLIT_DISK_METHOD)
    [Mo, info.disk_how, info.disk_cand] = disk_sums(UV, cfg.r_d, [ones(nr, 1), UV, UV.^2, UV(:, 1) .* UV(:, 2)], cfg);
    dcfg = cfg;  dcfg.disk_method = info.disk_how;                % the second pass uses the same method
    cnt = Mo(:, 1);
    mu_u = Mo(:, 2) ./ cnt;  mu_v = Mo(:, 3) ./ cnt;
    cuu = Mo(:, 4) ./ cnt - mu_u.^2;  cvv = Mo(:, 5) ./ cnt - mu_v.^2;  cuv = Mo(:, 6) ./ cnt - mu_u .* mu_v;
    tr = (cuu + cvv) / 2;  dd = sqrt(((cuu - cvv) / 2).^2 + cuv.^2);
    l1 = tr + dd;  l2 = max(tr - dd, 0);
    L = 1 - l2 ./ max(l1, eps);  L(l1 <= eps) = 0;
    phi = mod(0.5 * atan2d(2 * cuv, cuu - cvv), 180);            % dominant direction, axial [0,180)
    c2 = cosd(2 * phi);  s2 = sind(2 * phi);
    Ms = disk_sums(UV, cfg.r_d, [c2, s2], dcfg);
    Rb = min(sqrt(Ms(:, 1).^2 + Ms(:, 2).^2) ./ cnt, 1);
    spread = 0.5 * sqrt(-2 * log(max(Rb, 1e-12))) * 180 / pi;    % circular axial std (deg)
    joint = L < cfg.L_min | spread > cfg.spread | cnt < 3;
    dg = struct('L', L, 'phi', phi, 'spread', spread, 'cnt', cnt);
    % link graph (CSR) at r_link (fixed cross-cell pair rule)
    [A, B] = pairs_within(UV, cfg.r_link);
    [adj_ptr, adj_idx] = csr([A; B], [B; A], nr);
    sub = zeros(nr, 1);
    if all(joint)
        info.all_joint = 1;  sub(:) = 1;  joint(:) = false;      % nothing directional to split on: keep whole
        return
    end
    if strcmp(cfg.method, 'histogram')
        sub = histogram_split(phi, joint, adj_ptr, adj_idx, cfg);
    else
        % direction-constrained growth, seeds in descending L (ties by index)
        [~, order] = sortrows([-L, (1:nr)']);
        queue = zeros(nr, 1);  t = 0;
        for s = order'
            if sub(s) ~= 0 || joint(s), continue; end
            t = t + 1;  sub(s) = t;  queue(1) = s;  head = 1;  tail = 1;
            Cs = c2(s);  Ss = s2(s);
            while head <= tail
                i = queue(head);  head = head + 1;
                nb = adj_idx(adj_ptr(i):adj_ptr(i + 1) - 1);
                nb = nb(sub(nb) == 0 & ~joint(nb));
                if isempty(nb), continue; end
                phr = mod(0.5 * atan2d(Ss, Cs), 180);
                nb = nb(axial_diff(phi(nb), phr) <= cfg.angle);
                if isempty(nb), continue; end
                sub(nb) = t;
                queue(tail + 1:tail + numel(nb)) = nb;  tail = tail + numel(nb);
                Cs = Cs + sum(c2(nb));  Ss = Ss + sum(s2(nb));
            end
        end
    end
    % small sub-patches: merge into the adjacent one with the closest direction, else drop
    [sub, info] = merge_small(sub, phi, c2, s2, adj_ptr, adj_idx, cfg, info);
    % points of dropped small sub-patches are treated as JOINT points (attached through the strips)
    joint = joint | sub == 0;
    sub = compact_ids(sub);          % JOINT points stay 0 here; attach_joints runs after the face split
end

function sub = histogram_split(phi, joint, adj_ptr, adj_idx, cfg)
% SPEC 3.2c.6 alternative: modes of the axial direction histogram (5 deg bins,
% circular, smoothed), non-joint points to the nearest mode within the angle,
% then connected components per mode over the link graph.
    edges = 0:5:180;  h = histcounts(phi(~joint), edges);
    hs = h + 0.5 * circshift(h, 1) + 0.5 * circshift(h, -1);
    pk = find(islocalmax([hs(end) hs hs(1)]));  pk = pk - 1;  pk = pk(pk >= 1 & pk <= numel(hs));
    pk = pk(hs(pk) >= max(1, 0.02 * sum(h)));
    if isempty(pk), [~, pk] = max(hs); end
    modes = edges(pk) + 2.5;
    dm = axial_diff(phi, modes);                                 % n x modes
    [dmin, mi] = min(dm, [], 2);
    lab = mi;  lab(joint | dmin > cfg.angle) = 0;
    nr = numel(phi);  sub = zeros(nr, 1);
    src = repelem((1:nr)', diff(adj_ptr));
    keep = lab(src) > 0 & lab(src) == lab(adj_idx);
    g = graph(src(keep), adj_idx(keep), [], nr);
    comp = conncomp(g)';
    [~, ~, cc] = unique(comp(lab > 0));
    sub(lab > 0) = cc;
end

function [sub, info] = merge_small(sub, phi, c2, s2, adj_ptr, adj_idx, cfg, info) %#ok<INUSL>
% Sub-patches with fewer than min_sub points merge into the adjacent (link
% graph) sub-patch with the closest mean direction if within the split angle;
% otherwise they are dropped (their points become JOINT points upstream).
% Smallest first, up to 3 rounds; member lists, no whole-array scans.
    nr = numel(sub);
    for it = 1:3
        ids = unique(sub(sub > 0));
        if isempty(ids), return; end
        nt = max(ids);
        mem = accumarray(sub(sub > 0), find(sub > 0), [nt 1], @(x) {sort(x)}, {zeros(0, 1)});
        sz = cellfun(@numel, mem);
        Cs = accumarray(sub(sub > 0), c2(sub > 0), [nt 1]);  Ss = accumarray(sub(sub > 0), s2(sub > 0), [nt 1]);
        small = find(sz > 0 & sz < cfg.min_sub);
        if isempty(small), return; end
        [~, o] = sort(sz(small));  small = small(o);
        changed = false;
        for t = small'
            if isempty(mem{t}) || numel(mem{t}) >= cfg.min_sub, continue; end
            pts = mem{t};
            nb = adj_idx(cell2mat(arrayfun(@(q) (adj_ptr(q):adj_ptr(q + 1) - 1)', pts, 'UniformOutput', false)));
            nb = unique(sub(nb));  nb = nb(nb > 0 & nb ~= t);
            if ~isempty(nb)
                dir_t = mod(0.5 * atan2d(Ss(t), Cs(t)), 180);
                da = axial_diff(mod(0.5 * atan2d(Ss(nb), Cs(nb)), 180), dir_t);
                [dmin, k] = min(da);
                if dmin <= cfg.angle
                    q = nb(k);  sub(pts) = q;  mem{q} = [mem{q}; pts];  mem{t} = zeros(0, 1);
                    Cs(q) = Cs(q) + Cs(t);  Ss(q) = Ss(q) + Ss(t);
                    info.n_small_merged = info.n_small_merged + 1;  changed = true;  continue
                end
            end
            if it == 3 || isempty(nb)
                info.n_small_dropped = info.n_small_dropped + 1;  info.n_small_dropped_pts = info.n_small_dropped_pts + numel(pts);
                sub(pts) = 0;  mem{t} = zeros(0, 1);  changed = true;
            end
        end
        if ~changed, break; end      % (v1.0 dev fix: a 'return' here skipped the final drop below)
    end
    % anything still small is dropped
    ids = unique(sub(sub > 0));
    if isempty(ids), return; end
    sz = accumarray(sub(sub > 0), 1);
    for t = ids(sz(ids) < cfg.min_sub)'
        k = sub == t;
        info.n_small_dropped = info.n_small_dropped + 1;  info.n_small_dropped_pts = info.n_small_dropped_pts + sum(k);
        sub(k) = 0;
    end
    if nr == 0, return; end
end

function [sub, face, n_att] = attach_joints(P, region, sub, face, joint, cfg, plane_thr)
% SPEC 3.2c.4, done as constrained face growth into the joint zone.  Per
% region (same PCA frame as the split):
%  CANDIDATES  sub-patch whose 2D centre line lies within half-width (p95
%              |across|) + joint_tol of the point and whose axial extent
%              (p2-p98) extended by r_d covers it (the SPEC centre-line rule);
%  ONE STRIP   a point inside exactly one candidate strip joins that
%              sub-patch (unambiguous at member level; its face is the
%              nearest face of the sub-patch, assign_pool_to_faces);
%  GROWTH      (points in >= 2 strips: X crossings, chord/post/brace overlaps)
%              rounds of a multi-source BFS over the link graph (r_link,
%              cross-cell rule): an unclaimed JOINT point adjacent to a point
%              of face F joins F if F's sub-patch is a candidate AND the point
%              lies within plane_thr of F's plane (PCA of F's non-joint points);
%              competing faces -> the nearest plane;
%  PHASE 2     still-contested points (edges / corners that no face plane
%              explains) take, in rounds, the candidate sub-patch held by most
%              of their labelled link neighbours (constrained propagation).
%  The 2D projection cannot separate a chord front (|y| = 0.15 m) from a brace
%  front (0.08 m) crossing it, nor a chord end cap from the post face 2 cm
%  behind it; the plane + adjacency test can.  Unclaimed points stay 0.
    n_att = 0;
    rid = unique(region(joint & sub == 0 & region > 0));
    for r = rid'
        ii = find(region == r);
        jl = find(joint(ii) & sub(ii) == 0);                    % local rows of the joint points
        ids = unique(sub(ii(sub(ii) > 0)));
        if isempty(jl) || isempty(ids), continue; end
        [~, V, mu] = sorted_eig(P(ii, :));
        nt = numel(ids);  cen = zeros(nt, 2);  dirv = zeros(nt, 2);  hw = zeros(nt, 1);  lo = zeros(nt, 1);  hi = zeros(nt, 1);
        for q = 1:nt
            Q = (P(ii(sub(ii) == ids(q)), :) - mu) * V(:, 1:2);  cen(q, :) = mean(Q, 1);
            Qc = Q - cen(q, :);  Cv = (Qc' * Qc) / size(Q, 1);
            [Vq, Dq] = eig((Cv + Cv') / 2);  [~, o] = max(diag(Dq));  dirv(q, :) = Vq(:, o)';
            al = Qc * dirv(q, :)';  ac = abs(Qc * [-dirv(q, 2); dirv(q, 1)]);
            hw(q) = prc(ac, 95);  lo(q) = prc(al, 2);  hi(q) = prc(al, 98);
        end
        X = (P(ii(jl), :) - mu) * V(:, 1:2);
        cand = false(numel(jl), nt);
        for q = 1:nt
            Xc = X - cen(q, :);
            al = Xc * dirv(q, :)';  ac = abs(Xc * [-dirv(q, 2); dirv(q, 1)]);
            cand(:, q) = ac <= hw(q) + cfg.joint_tol & al >= lo(q) - cfg.axial_ext & al <= hi(q) + cfg.axial_ext;
        end
        fl = face(ii);  sl = sub(ii);
        % inside exactly ONE candidate strip: unambiguous at member level -> that sub-patch
        % (face chosen later by assign_pool_to_faces, the nearest face of the sub-patch)
        one = sum(cand, 2) == 1;
        [~, qone] = max(cand(one, :), [], 2);
        sl(jl(one)) = ids(qone);
        cand(one, :) = false;                                    % not part of the contested growth below
        n_att = n_att + sum(one);
        sub(ii(jl(one))) = ids(qone);
        fid = unique(fl(fl > 0 & sl > 0));
        nf = numel(fid);
        if nf == 0, continue; end
        fmap = zeros(max(fid), 1);  fmap(fid) = 1:nf;
        fsub = zeros(nf, 1);  fmu = zeros(nf, 3);  fn = zeros(nf, 3);
        for q = 1:nf
            fi = ii(fl == fid(q));
            fsub(q) = find(ids == sub(fi(1)), 1);
            [~, Vf, muf] = sorted_eig(P(fi, :));  fmu(q, :) = muf;  fn(q, :) = Vf(:, 3)';
        end
        jrow = zeros(numel(ii), 1);  jrow(jl) = 1:numel(jl);    % local row -> joint index
        [A, B] = pairs_within(P(ii, :), cfg.r_link);
        E = [A B; B A];                                          % directed: source -> target
        E = E(jrow(E(:, 2)) > 0, :);                             % targets are joint points
        claimed = fl > 0 & sl > 0;                               % one-strip points (sl > 0, fl = 0) neither seed nor grow
        for it = 1:1000
            e = E(claimed(E(:, 1)) & ~claimed(E(:, 2)), :);
            if isempty(e), break; end
            f = reshape(fmap(fl(e(:, 1))), [], 1);  t = e(:, 2);  jt = reshape(jrow(t), [], 1);
            okc = reshape(cand(sub2ind(size(cand), jt, reshape(fsub(f), [], 1))), [], 1);   % (:) - cand may be a vector
            d = abs(sum((P(ii(t), :) - fmu(f, :)) .* fn(f, :), 2));
            keep = okc & d <= plane_thr;
            if ~any(keep), break; end
            [~, o] = sortrows([t(keep), d(keep), f(keep)]);
            tk = t(keep);  fk = f(keep);  tk = tk(o);  fk = fk(o);
            [tu, first] = unique(tk, 'stable');
            fl(tu) = fid(fk(first));  sl(tu) = ids(fsub(fk(first)));
            claimed(tu) = true;
        end
        got = jl(claimed(jl) & ~one);
        face(ii(got)) = fl(got);  sub(ii(got)) = sl(got);
        n_att = n_att + numel(got);
        % PHASE 2 (member level): contested points no face plane explains (edges, corners)
        % take the candidate sub-patch held by most of their already-labelled link
        % neighbours, in rounds (constrained label propagation); face chosen later.
        cidx = zeros(max(ids), 1);  cidx(ids) = 1:nt;
        open_ = false(numel(ii), 1);  open_(jl(sum(cand, 2) >= 1 & ~claimed(jl))) = true;
        for it = 1:1000
            e = E(sl(E(:, 1)) > 0 & open_(E(:, 2)), :);
            if isempty(e), break; end
            t = e(:, 2);  q = reshape(cidx(sl(e(:, 1))), [], 1);  jt = reshape(jrow(t), [], 1);
            ok = reshape(cand(sub2ind(size(cand), jt, q)), [], 1);
            if ~any(ok), break; end
            t = t(ok);  q = q(ok);
            [tq, ~, g] = unique([t q], 'rows');
            votes = accumarray(g, 1);
            [~, o] = sortrows([tq(:, 1), -votes, tq(:, 2)]);
            tq = tq(o, :);
            [tu, first] = unique(tq(:, 1), 'stable');
            sl(tu) = ids(tq(first, 2));  open_(tu) = false;
            sub(ii(tu)) = sl(tu);  n_att = n_att + numel(tu);
        end
    end
end

function d = axial_diff(a, b)
% Absolute axial (mod 180) angle difference in degrees; implicit expansion.
    d = abs(mod(a - b + 90, 180) - 90);
end

function [ptr, idx] = csr(I, J, n)
% Compressed adjacency: neighbours of i are idx(ptr(i):ptr(i+1)-1), sorted by (I, J).
    if isempty(I), ptr = ones(n + 1, 1);  idx = zeros(0, 1);  return; end
    [~, o] = sortrows([I J]);
    idx = J(o);
    ptr = [1; cumsum(accumarray(I, 1, [n 1])) + 1];
end

function sub = compact_ids(sub)
    ids = unique(sub(sub > 0));
    map = zeros(max([ids; 0]), 1);  map(ids) = 1:numel(ids);
    sub(sub > 0) = map(sub(sub > 0));
end

function pid = renumber_patches(raw, cid)
% Final ids 1..P ordered by S2 cluster, then size descending (ties: lowest point index).
    pid = zeros(size(raw));
    ids = unique(raw(raw > 0));
    if isempty(ids), return; end
    sz = accumarray(raw(raw > 0), 1);  first = accumarray(raw(raw > 0), find(raw > 0), [], @min);
    cl = accumarray(raw(raw > 0), cid(raw > 0), [], @min);
    [~, o] = sortrows([cl(ids), -sz(ids), first(ids)]);
    map = zeros(max(ids), 1);  map(ids(o)) = 1:numel(ids);
    pid(raw > 0) = map(raw(raw > 0));
end


%% ========================================================================
%  LOCAL FUNCTIONS - 3.3 PATCH FEATURES, ADJACENCY, OFFSET FLAG
%  ========================================================================

function cl = cluster_frames(P, isS, cid, clusters)
% Per S2 cluster: centroid and structure-plane normal (smallest PCA axis).
    K = max([clusters, 0]);
    cl = struct('centroid', nan(K, 3), 'normal', nan(K, 3));
    for c = clusters
        ii = find(isS & cid == c);
        if numel(ii) < 3, continue; end
        [~, V, mu] = sorted_eig(P(ii, :));
        cl.centroid(c, :) = mu;  cl.normal(c, :) = V(:, 3)';
    end
end

function [T, pf] = patch_features(P, pid, np, cid, cl, region_pre, is_joint, step, s_grid, rho, sigma_s2, cfg)
% SPEC 3.3 per-patch attributes.  pf carries per-patch fit data for the
% adjacency, offset flag and figure.
% v1.1: normal_cond = sqrt(l2/l3) of the final refit (ILL_COND_NORMAL < cfg.cond_flag,
% 5th confidence component conf_normal, face_class "undefined" < cfg.cond_min);
% DEGENERATE_PLANE (l2 <= 1e-6 l1 or len_v < s_grid: confidence 0, face_class
% "undefined"); NON_PLANAR (off_plane_frac = share of 3.2c off-plane pool points,
% step 6, >= cfg.nonplanar_frac and >= cfg.min_region points); pca_rms_m = sqrt(l3) of the patch moments (the union_rms_change
% estimator); sigma_s3 floored at cfg.sigma_floor.
    ord_members = cell(np, 1);
    if np > 0
        [~, o] = sort(pid);  o = o(pid(o) > 0);
        brk = [0; find(diff(pid(o))); numel(o)];
        for p = 1:np, ord_members{p} = sort(o(brk(p) + 1:brk(p + 1))); end
    end
    % first fit -> sigma_s3
    mad1 = nan(np, 1);  npts = zeros(np, 1);
    for p = 1:np
        ii = ord_members{p};  npts(p) = numel(ii);
        if npts(p) < 3, continue; end
        [~, V, mu] = sorted_eig(P(ii, :));
        res = (P(ii, :) - mu) * V(:, 3);
        mad1(p) = 1.4826 * median(abs(res - median(res)));
    end
    big = npts >= cfg.sigma_min_pts & isfinite(mad1);
    if any(big)
        sigma_s3 = median(mad1(big));  src = sprintf('median of %d patches >= %d pts', sum(big), cfg.sigma_min_pts);
    elseif any(isfinite(mad1))
        sigma_s3 = median(mad1(isfinite(mad1)));  src = 'no patch >= 100 pts: median of all patches';
    else
        sigma_s3 = sigma_s2;  src = 'no patches: sigma_S2';
    end
    if ~(sigma_s3 > 0), sigma_s3 = max(sigma_s2, eps);  src = [src ' (zero -> sigma_S2)']; end
    if ~(sigma_s3 >= cfg.sigma_floor), sigma_s3 = cfg.sigma_floor;  src = [src sprintf(' (floored at %.4f m)', cfg.sigma_floor)]; end
    thr = cfg.inlier_k * sigma_s3;
    Z = nan(np, 1);
    col = struct('n_points', npts, 'normal_x', Z, 'normal_y', Z, 'normal_z', Z, 'centroid_x', Z, 'centroid_y', Z, ...
        'centroid_z', Z, 'rms_m', Z, 'pca_rms_m', Z, 'inlier_ratio', Z, 'area_m2', Z, 'area_hull_m2', Z, 'u_x', Z, 'u_y', Z, 'u_z', Z, ...
        'v_x', Z, 'v_y', Z, 'v_z', Z, 'w_x', Z, 'w_y', Z, 'w_z', Z, 'len_u_m', Z, 'len_v_m', Z, 'elongation', Z, ...
        'linearity_2d', Z, 'normal_cond', Z, 'angle_to_struct_normal_deg', Z, 'incl_deg', Z, 'joint_frac', Z, 'n_joint_absorbed', Z, ...
        'n_off_plane', Z, 'off_plane_frac', Z, 'pre_split_region_id', Z, 'conf_support', Z, 'conf_planarity', Z, 'conf_normal', Z, 'confidence', Z, ...
        'mad_first_m', mad1);
    face = strings(np, 1);  flag = strings(np, 1);  cluster = zeros(np, 1);
    mom = struct('n', npts, 'S', zeros(np, 3), 'SS', zeros(np, 6), 'o', zeros(np, 3));
    for p = 1:np
        ii = ord_members{p};  Q = P(ii, :);  m = numel(ii);
        cluster(p) = cid(ii(1));
        c0 = mean(Q, 1);
        mom.o(p, :) = cl.centroid(cluster(p), :);  Qo = Q - mom.o(p, :);
        mom.S(p, :) = sum(Qo, 1);
        mom.SS(p, :) = [sum(Qo(:, 1).^2), sum(Qo(:, 2).^2), sum(Qo(:, 3).^2), sum(Qo(:, 1) .* Qo(:, 2)), ...
                        sum(Qo(:, 1) .* Qo(:, 3)), sum(Qo(:, 2) .* Qo(:, 3))];
        col.pca_rms_m(p) = sqrt(moment_l3(m, mom.S(p, :), mom.SS(p, :)));   % least-squares plane RMS (same moments as the union)
        col.centroid_x(p) = c0(1);  col.centroid_y(p) = c0(2);  col.centroid_z(p) = c0(3);
        col.joint_frac(p) = mean(is_joint(ii));  col.n_joint_absorbed(p) = sum(is_joint(ii));
        col.n_off_plane(p) = sum(step(ii) == 6);  col.off_plane_frac(p) = col.n_off_plane(p) / m;
        rp = region_pre(ii);  rp = rp(rp > 0);
        if ~isempty(rp), col.pre_split_region_id(p) = mode(rp); end
        if m < 3                                                   % degenerate: no plane
            flag(p) = "LOW_POINTS;LOW_CONF";  face(p) = "undefined";  col.confidence(p) = 0;  continue
        end
        [ev, V, mu] = sorted_eig(Q);  w = V(:, 3)';
        res = (Q - mu) * w';  inl = abs(res) <= thr;
        for it = 1:cfg.max_iter
            if sum(inl) < 3, break; end
            [evi, Vi, mui] = sorted_eig(Q(inl, :));
            ev = evi;  mu = mui;  w = Vi(:, 3)';                   % v1.1: keep the final refit's eigenvalues
            res = (Q - mu) * w';  inl2 = abs(res) <= thr;
            if isequal(inl2, inl), break; end
            inl = inl2;
        end
        % deterministic outward orientation
        dc = w * (c0 - cl.centroid(cluster(p), :))';
        if ~isfinite(dc) || abs(dc) < s_grid
            [~, k] = max(abs(w));  if w(k) < 0, w = -w; end
        elseif dc < 0
            w = -w;
        end
        col.rms_m(p) = sqrt(mean(res.^2));  col.inlier_ratio(p) = mean(inl);
        col.normal_x(p) = w(1);  col.normal_y(p) = w(2);  col.normal_z(p) = w(3);
        % UVW frame: U = first axis of the in-plane 2D PCA
        B = null(w);  B = B(:, 1:2);
        uv = (Q - c0) * B;
        Cuv = (uv' * uv) / m;  [Vu, Du] = eig((Cuv + Cuv') / 2);  [du, o] = sort(diag(Du), 'descend');  Vu = Vu(:, o);
        u = (B * Vu(:, 1))';  u = u / norm(u);
        [~, k] = max(abs(u));  if u(k) < 0, u = -u; end
        v = cross(w, u);
        col.u_x(p) = u(1);  col.u_y(p) = u(2);  col.u_z(p) = u(3);
        col.v_x(p) = v(1);  col.v_y(p) = v(2);  col.v_z(p) = v(3);
        col.w_x(p) = w(1);  col.w_y(p) = w(2);  col.w_z(p) = w(3);
        cu = (Q - c0) * u';  cv = (Q - c0) * v';
        lu = prc(cu, 98) - prc(cu, 2);  lv = prc(cv, 98) - prc(cv, 2);
        col.len_u_m(p) = lu;  col.len_v_m(p) = lv;
        col.elongation(p) = lu / max(lv, s_grid);
        col.linearity_2d(p) = 1 - max(du(2), 0) / max(du(1), eps);
        cell_sz = cfg.area_cell;
        col.area_m2(p) = size(unique(floor([cu cv] / cell_sz), 'rows'), 1) * cell_sz^2;
        col.area_hull_m2(p) = hull_area(cu, cv);
        ns = cl.normal(cluster(p), :);
        col.angle_to_struct_normal_deg(p) = acosd(min(1, abs(w * ns')));
        col.incl_deg(p) = asind(min(1, abs(u(3))));
        % v1.1: is the normal determined at all?  (in-plane minor spread vs noise; collinear patches)
        ncond = sqrt(ev(2) / max(ev(3), eps));
        degen = ev(2) <= 1e-6 * ev(1) || lv < s_grid;
        col.normal_cond(p) = ncond;
        if degen || ncond < cfg.cond_min
            face(p) = "undefined";                                 % the normal is noise: no face class
        elseif col.angle_to_struct_normal_deg(p) <= cfg.front_tol
            face(p) = "front";
        elseif acosd(min(1, abs(w(3)))) <= cfg.front_tol
            face(p) = "top";
        else
            face(p) = "side";
        end
        sup = min(1, sqrt(m / max(0.1 * rho * lu * max(lv, s_grid), eps)));
        pla = min(max(1 - col.rms_m(p) / (3 * sigma_s3), 0), 1);
        if degen, pla = 0; end                                     % no plane: planarity component 0 -> confidence 0
        cnr = min(1, max(0, (ncond - 1) / 2));
        comp5 = min(max([sup, pla, col.inlier_ratio(p), col.linearity_2d(p), cnr], 0), 1);
        col.conf_support(p) = sup;  col.conf_planarity(p) = pla;  col.conf_normal(p) = cnr;
        col.confidence(p) = prod(comp5)^(1 / 5);
        f = strings(0);
        if m < 2 * cfg.min_region,            f(end + 1) = "LOW_POINTS"; end %#ok<AGROW>
        if col.rms_m(p) > 2 * sigma_s3,       f(end + 1) = "HIGH_RMS"; end %#ok<AGROW>
        if col.inlier_ratio(p) < 0.8,         f(end + 1) = "LOW_INLIER"; end %#ok<AGROW>
        if col.joint_frac(p) > 0.3,           f(end + 1) = "JOINT_HEAVY"; end %#ok<AGROW>
        if col.elongation(p) < 2,             f(end + 1) = "NOT_ELONGATED"; end %#ok<AGROW>
        if col.confidence(p) < cfg.min_conf,  f(end + 1) = "LOW_CONF"; end %#ok<AGROW>
        if col.off_plane_frac(p) >= cfg.nonplanar_frac && col.n_off_plane(p) >= cfg.min_region
                                              f(end + 1) = "NON_PLANAR"; end %#ok<AGROW>
        if ncond < cfg.cond_flag,             f(end + 1) = "ILL_COND_NORMAL"; end %#ok<AGROW>
        if degen,                             f(end + 1) = "DEGENERATE_PLANE"; end %#ok<AGROW>
        flag(p) = strjoin(f, ";");
    end
    T = table((1:np)', cluster, 'VariableNames', {'patch_id', 'cluster_id'});
    for f = fieldnames(col)', T.(f{1}) = col.(f{1}); end
    T.face_class = face;  T.review_flag = flag;
    T = movevars(T, {'n_points'}, 'After', 'cluster_id');
    pf = struct('sigma_s3', sigma_s3, 'sigma_source', src, 'members', {ord_members}, 'mom', mom);
end

function l3 = moment_l3(m, S, SS)
% Smallest eigenvalue (>= 0) of the 1/m covariance from accumulated moments:
% S = [sum x, sum y, sum z], SS = [xx yy zz xy xz yz] (both about one origin).
% sqrt(l3) = RMS to the least-squares (PCA) plane.  Used for every patch and
% for every adjacency union, so union_rms_change compares like with like.
    if m < 1, l3 = NaN; return; end
    mu = S / m;
    Cv = [SS(1) SS(4) SS(5); SS(4) SS(2) SS(6); SS(5) SS(6) SS(3)] / m - mu' * mu;
    l3 = max(min(eig((Cv + Cv') / 2)), 0);
end

function a = hull_area(x, y)
    a = 0;
    if numel(x) < 3, return; end
    try
        [~, a] = convhull(x, y);
    catch
        a = 0;                                                     % collinear / duplicate points
    end
end

function A = patch_adjacency(P, pid, cid, r, T, pf)
% SPEC 3.3 adjacency: unordered patch pairs (same S2 cluster) with any point
% pair <= r, enumerated on the hash grid with the fixed cross-cell rule.
    vn = {'patch_a', 'patch_b', 'n_contacts', 'normal_angle_deg', 'centroid_gap_m', 'union_rms_change_m', 'dir_angle_deg', 'plane_offset_m'};
    A = cell2table(cell(0, numel(vn)), 'VariableNames', vn);
    ii = find(pid > 0);
    if numel(ii) < 2, return; end
    [a, b] = pairs_within(P(ii, :), r);
    pa = pid(ii(a));  pb = pid(ii(b));
    keep = pa ~= pb & cid(ii(a)) == cid(ii(b));
    pa = pa(keep);  pb = pb(keep);
    if isempty(pa), return; end
    lo = min(pa, pb);  hi = max(pa, pb);
    [pr, ~, g] = unique([lo hi], 'rows');
    nc = accumarray(g, 1);
    na = pr(:, 1);  nb = pr(:, 2);
    N = [T.normal_x T.normal_y T.normal_z];  C = [T.centroid_x T.centroid_y T.centroid_z];  U = [T.u_x T.u_y T.u_z];
    ang = acosd(min(1, abs(sum(N(na, :) .* N(nb, :), 2))));
    undef = T.face_class == "undefined";                          % v1.1: normal not determined (normal_cond / degenerate)
    ang(undef(na) | undef(nb)) = NaN;
    gap = sqrt(sum((C(na, :) - C(nb, :)).^2, 2));
    dang = acosd(min(1, abs(sum(U(na, :) .* U(nb, :), 2))));
    poff = abs(sum((C(nb, :) - C(na, :)) .* N(na, :), 2));
    % union refit RMS from patch moments (both about the same cluster origin).  v1.1: ONE estimator on
    % both sides - the least-squares (PCA) RMS sqrt(l3) of the union minus the larger per-patch PCA RMS
    % (pca_rms_m, same moments); v1.0 subtracted the robust-refit rms_m (>= the PCA RMS: biased low)
    mo = pf.mom;  ne = numel(na);  urms = nan(ne, 1);
    for e = 1:ne
        m = mo.n(na(e)) + mo.n(nb(e));
        S = mo.S(na(e), :) + mo.S(nb(e), :);  SS = mo.SS(na(e), :) + mo.SS(nb(e), :);
        urms(e) = sqrt(moment_l3(m, S, SS)) - max(T.pca_rms_m(na(e)), T.pca_rms_m(nb(e)));
    end
    A = table(na, nb, nc, ang, gap, urms, dang, poff, 'VariableNames', vn);
end

function [flag, off] = offset_flags(P, ~, np, pf, R, thr)
% Zhao 9.7 offset (flag only): offset_i = w_i - median(w_j) over the same-
% patch points within an in-plane radius R (a cylinder along the patch normal).
    n = size(P, 1);  flag = false(n, 1);  off = nan(n, 1);
    for p = 1:np
        ii = pf.members{p};
        if numel(ii) < 4, continue; end
        [~, V, mu] = sorted_eig(P(ii, :));
        X = (P(ii, :) - mu) * V;                                   % u, v, w (w = normal)
        [a, b] = pairs_within(X(:, 1:2), R);
        med = group_median([a; b], X([b; a], 3), numel(ii));
        o = X(:, 3) - med;  o(~isfinite(med)) = 0;
        off(ii) = o;  flag(ii) = abs(o) > thr;
    end
end

function med = group_median(g, val, n)
% Median of val within each group g (1..n), vectorised; NaN for empty groups.
    med = nan(n, 1);
    if isempty(g), return; end
    [~, o] = sortrows([g val]);  gs = g(o);  vs = val(o);
    cnt = accumarray(gs, 1, [n 1]);  last = cumsum(cnt);  first = last - cnt + 1;
    has = cnt > 0;
    lo = first + floor((cnt - 1) / 2);  hi = first + ceil((cnt - 1) / 2);
    med(has) = (vs(lo(has)) + vs(hi(has))) / 2;
end


%% ========================================================================
%  LOCAL FUNCTIONS - SPATIAL HASH GRID (copied from S1 v5.2) AND PAIRS
%  ========================================================================

function [D, I] = knn_exact_idx(P, q_idx, k, h)
% Exact k-NN distances AND indices (S1 v5.2 knn_exact widening): a row is
% exact once D(:,k) <= h (the 27-cell block holds every point within h);
% rows that are not are searched again with the cell size doubled until
% exact or the block covers the whole cloud.
    [D, I] = knn_block_idx(P, q_idx, k, h);
    ext = max(max(P, [], 1) - min(P, [], 1));
    todo = find(D(:, k) > h);
    while ~isempty(todo)
        h = 2 * h;
        [D(todo, :), I(todo, :)] = knn_block_idx(P, q_idx(todo), k, h);
        if h > ext, break; end
        todo = todo(D(todo, k) > h);
    end
end

function [D, I] = knn_block_idx(P, q_idx, k, h)
% Sorted distances / indices of the k nearest neighbours (self excluded)
% within the 27-cell block; Inf / 0 where the block holds fewer than k.
    G = build_grid(P, h);
    D = inf(numel(q_idx), k);  I = zeros(numel(q_idx), k);
    qcell = G.id(q_idx);
    [qc_sorted, qord] = sort(qcell);
    brk = [0; find(diff(qc_sorted)); numel(qc_sorted)];
    for b = 1:numel(brk) - 1
        rows = qord(brk(b) + 1:brk(b + 1));
        cand = block_members(G, qc_sorted(brk(b) + 1));
        d2 = sqdist(P(q_idx(rows), :), P(cand, :));
        d2(q_idx(rows) == cand') = inf;                           % exclude self
        m = min(k, size(d2, 2));
        [dk, ik] = mink(d2, m, 2);
        got = reshape(cand(ik), size(ik));
        got(~isfinite(dk)) = 0;
        D(rows, 1:m) = sqrt(dk);  I(rows, 1:m) = got;
    end
end

function h = choose_cell(P, target_occ)
% Pick a grid cell size so the median occupied cell holds ~target_occ points.
    ext = max(P, [], 1) - min(P, [], 1);
    h = max(ext) / 50;
    if ~(h > 0), h = 1; return; end
    for it = 1:6
        key = cell_keys(P, h);
        occ = accumarray(key.id, 1);
        m = median(occ(occ > 0));
        if abs(m - target_occ) < 1, break; end
        h = h * sqrt(target_occ / max(m, 1));
    end
end

function key = cell_keys(P, h)
    ijk = floor((P - min(P, [], 1)) / h) + 1;
    dims = max(ijk, [], 1) + 1;
    lin = ijk(:, 1) + dims(1) * (ijk(:, 2) - 1) + dims(1) * dims(2) * (ijk(:, 3) - 1);
    [ucell, ~, id] = unique(lin);
    key = struct('ijk', ijk, 'dims', dims, 'lin', lin, 'ucell', ucell, 'id', id, 'h', h);
end

function G = build_grid(P, h)
% Spatial hash grid: points bucketed by cell, and each occupied cell's
% occupied neighbours (3x3x3 block) precomputed.
    key = cell_keys(P, h);
    [~, order] = sort(key.id);
    counts = accumarray(key.id, 1);
    last = cumsum(counts);  first = last - counts + 1;
    nc = numel(key.ucell);
    [di, dj, dk] = ndgrid(-1:1, -1:1, -1:1);
    offs = di(:) + key.dims(1) * dj(:) + key.dims(1) * key.dims(2) * dk(:);
    nb_lin = key.ucell + offs';
    [tf, loc] = ismember(nb_lin, key.ucell);
    loc(~tf) = 0;
    G = struct('order', order, 'first', first, 'last', last, 'nbr', loc, 'id', key.id, 'nc', nc);
end

function idx = cell_members(G, c)
    idx = G.order(G.first(c):G.last(c));
end

function idx = block_members(G, c)
% Members of the 27-cell block around cell c (column vector).
    nb = G.nbr(c, :);  nb = nb(nb > 0);
    idx = cell2mat(arrayfun(@(x) cell_members(G, x), nb(:), 'UniformOutput', false));
    idx = idx(:);
end

function d2 = sqdist(Q, C)
% Squared distances between the rows of Q and C.  Both are re-centred on
% the block's first query point before the expanded |q|^2+|c|^2-2q.c form,
% so the result is translation-invariant (S1 v5.2).
    o = Q(1, :);
    Q = Q - o;  C = C - o;
    d2 = max(sum(Q.^2, 2) + sum(C.^2, 2)' - 2 * (Q * C'), 0);
end

function [S, how, cand_mean] = disk_sums(X, r, vals, cfg)
% S(i,:) = sum of vals(j,:) over every j (self included) with |x_j - x_i| <= r.
% 'exact': hash grid of cell r; each own cell against its 27-cell block (each
% point queries its full block, so no pair de-duplication is involved).  v1.1:
% own rows are chunked so rows x candidates <= 5e6 (bounded memory; never
% binds on V1-V5, max 5.8e5, so results are bit-identical to v1.0).  Because
% r_d is floored in metres, the exact cost grows as n x rho r^2: 'auto' switches
% to disk_sums_grid when the mean block holds > cfg.disk_exact_max points.
% X is n x 2 (in-plane coordinates).
    n = size(X, 1);  S = zeros(n, size(vals, 2));  how = 'exact';  cand_mean = 0;
    if n == 0, return; end
    method = 'exact';  cmax = Inf;  div = 12;
    if nargin >= 4
        method = cfg.disk_method;  cmax = cfg.disk_exact_max;  div = cfg.disk_grid_div;
    end
    if size(X, 2) == 2, X = [X, zeros(n, 1)]; end
    if ~strcmp(method, 'grid')
        G = build_grid(X, r);  r2 = r^2;
        cnt = G.last - G.first + 1;
        Cn = zeros(size(G.nbr));  Cn(G.nbr > 0) = cnt(G.nbr(G.nbr > 0));
        cand_mean = sum(cnt .* sum(Cn, 2)) / n;                   % mean candidates per point
        if strcmp(method, 'auto') && cand_mean > cmax, method = 'grid'; end
    end
    if strcmp(method, 'grid')
        S = disk_sums_grid(X(:, 1:2), r, vals, div);  how = 'grid';
        return
    end
    max_work = 5e6;
    for c = 1:G.nc
        own = cell_members(G, c);
        cand = block_members(G, c);
        step = max(1, floor(max_work / numel(cand)));
        if numel(own) <= step
            M = double(sqdist(X(own, :), X(cand, :)) <= r2);
            S(own, :) = M * vals(cand, :);
        else
            for s0 = 1:step:numel(own)
                rows = own(s0:min(numel(own), s0 + step - 1));
                M = double(sqdist(X(rows, :), X(cand, :)) <= r2);
                S(rows, :) = M * vals(cand, :);
            end
        end
    end
end

function S = disk_sums_grid(X, r, vals, div)
% v1.1 density-independent disk sums (dense exports): vals are summed per cell
% of a 2D grid of cell g = r / div, then, for every occupied cell, over the
% occupied cells whose CENTRES lie within r of its centre (~pi div^2 cells:
% 453 at div = 12); every point takes its cell's sum.  The disk is centred on
% the cell centre, so the error is < 1 cell.  Cost O(n + cells x disk cells).
    n = size(X, 1);  nv = size(vals, 2);  S = zeros(n, nv);
    if n == 0, return; end
    g = r / div;  pad = div + 1;
    ij = floor((X(:, 1:2) - min(X(:, 1:2), [], 1)) / g) + pad;     % >= pad: offsets stay >= 0
    d1 = max(ij(:, 1)) + pad + 1;  d2 = max(ij(:, 2)) + pad + 1;
    lin = ij(:, 1) + d1 * ij(:, 2);                                % 0-based key in [0, d1*d2)
    [uc, ~, cidx] = unique(lin);
    nc = numel(uc);  CS = zeros(nc, nv);
    for q = 1:nv, CS(:, q) = accumarray(cidx, vals(:, q), [nc 1]); end
    [di, dj] = ndgrid(-div:div, -div:div);
    keep = di.^2 + dj.^2 <= div^2;
    offs = di(keep) + d1 * dj(keep);
    dense = d1 * d2 <= 5e7;
    if dense, look = zeros(d1 * d2, 1);  look(uc + 1) = 1:nc; end
    T = zeros(nc, nv);
    for o = offs'
        key = uc + o;
        if dense
            loc = look(key + 1);
        else
            [~, loc] = ismember(key, uc);
        end
        h = loc > 0;
        T(h, :) = T(h, :) + CS(loc(h), :);
    end
    S = T(cidx, :);
end

function [A, B, D2] = pairs_within(X, r)
% Every unordered pair (a, b), a ~= b, with |x_a - x_b| <= r, exactly once.
% X is n x 2 (an in-plane grid: padded to a single z-layer) or n x 3.
% Cell pairs are enumerated one-sided (nb >= c); a CROSS-cell pair is seen
% once and kept whatever its row order, a SAME-cell pair is seen twice and
% kept as a < b - the S1/S2 v5.2 connected_components rule (brute-force
% verified; the v5.0 global a < b dropped ~50 % of cross-cell pairs).
    n = size(X, 1);
    A = zeros(0, 1);  B = zeros(0, 1);  D2 = zeros(0, 1);
    if n < 2, return; end
    if size(X, 2) == 2, X = [X, zeros(n, 1)]; end
    G = build_grid(X, r);  r2 = r^2;
    Ic = cell(G.nc, 1);  Jc = cell(G.nc, 1);  Dc = cell(G.nc, 1);
    for c = 1:G.nc
        own = cell_members(G, c);
        nb = G.nbr(c, :);  nb = nb(nb >= c);
        cand = cell2mat(arrayfun(@(x) cell_members(G, x), nb(:), 'UniformOutput', false));
        d2 = sqdist(X(own, :), X(cand, :));
        [a, b] = find(d2 <= r2);
        dd = d2(sub2ind(size(d2), a, b));
        a = reshape(own(a), [], 1);  b = reshape(cand(b), [], 1);  dd = dd(:);
        keep = a < b | G.id(b) ~= c;
        Ic{c} = a(keep);  Jc{c} = b(keep);  Dc{c} = dd(keep);
    end
    A = vertcat(Ic{:});  B = vertcat(Jc{:});  D2 = vertcat(Dc{:});
end

function [j, d] = nearest_in_set(P, q, t, r)
% For each query row q(i): the nearest target row of t within r (0 / Inf if none).
    nq = numel(q);  j = zeros(nq, 1);  d = inf(nq, 1);
    if nq == 0 || isempty(t), return; end
    nt = numel(t);  A = [P(t, :); P(q, :)];  isT = [true(nt, 1); false(nq, 1)];
    G = build_grid(A, r);  r2 = r^2;
    qc = G.id(nt + 1:end);
    [qs, qo] = sort(qc);  brk = [0; find(diff(qs)); nq];
    for b = 1:numel(brk) - 1
        rows = qo(brk(b) + 1:brk(b + 1));
        cand = block_members(G, qs(brk(b) + 1));  cand = cand(isT(cand));
        if isempty(cand), continue; end
        d2 = sqdist(A(nt + rows, :), A(cand, :));
        [mn, im] = min(d2, [], 2);
        ok = mn <= r2;
        j(rows(ok)) = t(cand(im(ok)));  d(rows(ok)) = sqrt(mn(ok));
    end
end

function j = nearest_widening(P, q, t, r0)
% Nearest target for every query (exact): nearest_in_set at r0, then the
% radius doubles for the queries still without a target (no O(n^2) block).
    j = zeros(numel(q), 1);  r = r0;  todo = (1:numel(q))';
    ext = max(max(P([q; t], :), [], 1) - min(P([q; t], :), [], 1));
    while ~isempty(todo)
        [jj, ~] = nearest_in_set(P, q(todo), t, r);
        j(todo) = jj;
        todo = todo(jj == 0);
        if r > 2 * ext, break; end
        r = 2 * r;
    end
end

function [ev, V, mu] = sorted_eig(X)
% Eigen-decomposition of the 1/m covariance of the rows of X: eigenvalues
% descending (clamped >= 0), eigenvectors as columns (V(:,3) = normal), centroid mu.
    mu = mean(X, 1);  Xc = X - mu;
    Cv = (Xc' * Xc) / max(size(X, 1), 1);  Cv = (Cv + Cv') / 2;
    [V, D] = eig(Cv);
    [ev, o] = sort(diag(D), 'descend');  V = V(:, o);  ev = max(ev, 0);
end

function q = prc(x, p)
% Nearest-rank percentile (p in percent), NaN ignored; no Statistics Toolbox.
    x = sort(x(isfinite(x)));
    if isempty(x), q = NaN; return; end
    q = x(min(numel(x), max(1, round(p / 100 * numel(x)))));
end

function q = subsample_idx(n, n_sub, seed)
% Deterministic subsample of 1..n (sorted), or everything when n <= n_sub.
    if n > n_sub
        rs = RandStream('mt19937ar', 'Seed', seed);
        q = sort(randperm(rs, n, n_sub))';
    else
        q = (1:n)';
    end
end


%% ========================================================================
%  LOCAL FUNCTIONS - QA FIGURE
%  ========================================================================

function save_qa_figure(P, isS, ~, pid, msub, region_pre, is_joint, curvature, kopt, edge_frac, T, A, cl, dataset_name, K, fpath)
% 2 x 2: (1) patches, front view of the viewer-side half (so front, back and
% side faces of one member do not overprint) | (2) curvature at k = K + k_opt
% inset | (3) 3.2c direction sub-patches with JOINT points | (4) adjacency.
    main = find(isfinite(cl.centroid(:, 1)), 1);
    if isempty(main)
        % v1.1: no S2 cluster with >= 3 structure points (SPEC 1 "defensive"): no structure plane to view
        % against; fixed X-Z front view about the cloud centroid so the figure is still written
        fprintf('  QA figure: no cluster with >= 3 structure points -> fixed X-Z view (no structure plane)\n');
        e1 = [1 0 0];  e2 = [0 0 1];  ns_main = [0 1 0];
        if isempty(P), o = zeros(1, 3); else, o = mean(P, 1); end
    else
        [e1, e2] = front_basis(cl.normal(main, :));
        o = cl.centroid(main, :);  ns_main = cl.normal(main, :);
    end
    xy = (P - o) * [e1' e2'];
    f = figure('Visible', 'off', 'Color', 'w', 'Position', [60 60 1900 1150]);
    theme(f, 'light');
    tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    title(tl, sprintf('S3 surface patches  -  %s   (%d patches, assigned %.3f)', strrep(dataset_name, '_', '\_'), ...
          max([pid; 0]), sum(pid > 0) / max(sum(isS), 1)), 'FontWeight', 'bold', 'Color', 'k');
    if any(isS), lim_pts = xy(isS, :); else, lim_pts = xy; end   % v1.1: no structure -> whole cloud
    if isempty(lim_pts), lim = [-1 -1; 1 1];
    else, lim = [min(lim_pts, [], 1); max(lim_pts, [], 1)]; end
    pad = 0.03 * max(lim(2, :) - lim(1, :));
    if ~(pad > 0), pad = 0.5; end                                % a single point / empty cloud
    lim = lim + [-pad; pad];
    np = max([pid; 0]);
    pal = patch_palette(np);

    ax = nexttile(tl);  hold(ax, 'on');
    ns = ns_main;  if ns(2) < 0, ns = -ns; end                 % viewer side = +normal half of the main cluster
    front = (P - o) * ns' >= 0;
    u = isS & pid == 0 & front;
    if any(u), scatter(ax, xy(u, 1), xy(u, 2), 4, [0.55 0.55 0.55], 'x'); end
    a = pid > 0 & front;
    if any(a), scatter(ax, xy(a, 1), xy(a, 2), 4, pal(pid(a), :), 'filled'); end
    fmt2(ax, lim);  title(ax, sprintf('Patches (shuffled palette), front view of the viewer-side half; grey x = unassigned (%d of %d)', ...
                                      sum(isS & pid == 0), sum(isS)));

    ax = nexttile(tl);  hold(ax, 'on');
    s = isS & isfinite(curvature);
    scatter(ax, xy(s, 1), xy(s, 2), 3, min(curvature(s), 0.25), 'filled');
    colormap(ax, turbo);  cb = colorbar(ax);  cb.Label.String = sprintf('curvature \\lambda_3/\\Sigma\\lambda at k = %d (clipped 0.25)', K);
    fmt2(ax, lim);
    title(ax, sprintf('Curvature k = %d; edge band (c > 0.11) = %.1f %% of structure', K, 100 * edge_frac));
    if isfield(kopt, 'kopt_values') && ~isempty(kopt.kopt_values)
        drawnow;
        pos = ax.Position;
        ai = axes(f, 'Position', [pos(1) + 0.02 * pos(3), pos(2) + 0.62 * pos(4), 0.26 * pos(3), 0.30 * pos(4)]);
        histogram(ai, kopt.kopt_values, kopt.range(1) - 0.5:5:kopt.range(2) + 0.5, 'FaceColor', [0.3 0.4 0.7]);
        xline(ai, K, 'r-', sprintf('k=%d', K));
        title(ai, sprintf('Weinmann k_{opt}: median %g, p10-p90 %g-%g; \\Deltan %.1f\\circ', kopt.kopt_median, ...
              kopt.kopt_p10, kopt.kopt_p90, kopt.normal_angle_median_deg), 'FontSize', 7);
        set(ai, 'FontSize', 7, 'Color', 'w');  box(ai, 'on');
    end

    ax = nexttile(tl);  hold(ax, 'on');
    ids = unique(msub(msub > 0));  map = zeros(max([ids; 0]), 1);  map(ids) = 1:numel(ids);
    palm = patch_palette(max(numel(ids), 1));
    a = msub > 0 & ~is_joint & isS;
    if any(a), scatter(ax, xy(a, 1), xy(a, 2), 3, palm(map(msub(a)), :), 'filled'); end
    j = is_joint & isS;
    if any(j), scatter(ax, xy(j, 1), xy(j, 2), 2, [0 0 0], 'filled'); end
    fmt2(ax, lim);
    title(ax, sprintf('3.2c: %d grown regions -> %d direction sub-patches (colour); black = JOINT points (%d, %d attached)', ...
          numel(unique(region_pre(region_pre > 0))), numel(ids), sum(j), sum(j & pid > 0)));

    ax = nexttile(tl);  hold(ax, 'on');
    if any(isS), scatter(ax, xy(isS, 1), xy(isS, 2), 1, [0.88 0.88 0.88], 'filled'); end
    if np > 0
        cxy = ([T.centroid_x T.centroid_y T.centroid_z] - o) * [e1' e2'];
        if height(A) > 0
            cm = parula(90);
            for e = 1:height(A)
                if isfinite(A.normal_angle_deg(e))
                    ec = cm(min(90, max(1, round(A.normal_angle_deg(e)) + 1)), :);
                else
                    ec = [0.6 0.6 0.6];                              % v1.1: a normal undefined -> grey edge
                end
                plot(ax, cxy([A.patch_a(e) A.patch_b(e)], 1), cxy([A.patch_a(e) A.patch_b(e)], 2), '-', 'Color', ec, 'LineWidth', 0.8);
            end
            colormap(ax, cm);  clim(ax, [0 90]);  cb = colorbar(ax);  cb.Label.String = 'edge: normal angle (deg)';
        end
        scatter(ax, cxy(:, 1), cxy(:, 2), 6 + 60 * sqrt(T.n_points / max(T.n_points)), pal(1:np, :), 'filled', 'MarkerEdgeColor', 'k');
    end
    fmt2(ax, lim);  title(ax, sprintf('Adjacency: %d patches, %d edges (node size ~ n; grey = a normal undefined, %d)', np, height(A), ...
                                      sum(~isfinite(A.normal_angle_deg))));

    exportgraphics(f, fpath, 'Resolution', 150);
    close(f);
    fprintf('Saved -> %s\n', fpath);
end

function [e1, e2] = front_basis(ns)
% In-plane axes of the structure plane: e1 horizontal, e2 "up".
    ns = ns(:)' / norm(ns);
    e1 = cross([0 0 1], ns);
    if norm(e1) < 0.3, e1 = cross([0 1 0], ns); end
    e1 = e1 / norm(e1);
    [~, k] = max(abs(e1));  if e1(k) < 0, e1 = -e1; end
    e2 = cross(ns, e1);  e2 = e2 / norm(e2);
    if e2(3) < 0, e2 = -e2; end
end

function pal = patch_palette(np)
% Deterministic "shuffled" palette: golden-ratio hue steps with alternating
% saturation / value, so consecutive ids (neighbouring patches) differ strongly.
    k = (0:max(np, 1) - 1)';
    h = mod(k * 0.618033988749895, 1);
    sat = 0.95 - 0.35 * mod(k, 2);  val = 0.95 - 0.30 * mod(floor(k / 2), 2);
    pal = hsv2rgb([h, sat, val]);
end

function fmt2(ax, lim)
    axis(ax, 'equal');  grid(ax, 'on');  box(ax, 'on');
    xlim(ax, lim(:, 1)');  ylim(ax, lim(:, 2)');
    xlabel(ax, 'along structure (m)');  ylabel(ax, 'up (m)');
    set(ax, 'Color', 'w', 'XColor', 'k', 'YColor', 'k');
end
