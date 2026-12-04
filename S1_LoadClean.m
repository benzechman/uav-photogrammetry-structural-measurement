%% ========================================================================
%  S1 / 4  -  LOAD AND CLEAN POINT CLOUD
%  Script file : S1_LoadClean.m
%  Version     : 5.2   (2026-09-25, S1 audit fixes; 5.1 connected-components fix; 5.0 rebuilt from Stage01_LoadClean v4.1)
%  CHANGELOG 5.1 -> 5.2  (audit of 16 findings; each reproduced before fixing)
%    - Distance kernel translation-invariant (sqdist re-centres each block):
%      v5.1 expanded |q|^2+|c|^2-2q.c on raw coordinates, so with a far origin
%      (ORIGIN_MANUAL = [0 0 0] on UTM) V3 gave s_nn_raw = 0, rho 815 vs 663 and
%      1356 changed removal codes.  Now: 0 radius-count mismatches and identical
%      components vs brute force at +1e4/1e5/4e6 m on V1-V5; manual [0 0 0] vs
%      auto origin gives 0 changed removal codes on V3/V5.  Warning printed when
%      local coordinates exceed 1e4 m.
%    - C2 fence width = GROSS_FENCE x the WIDEST axis P1-P99 range, applied to
%      every axis (was per axis: a 3 m truss over 60 m of ground lost 853/900
%      points at C2; now 0, blunders at +250/-180 m still removed).  V1-V5: C2 = 0.
%    - C4 exact: mean k-NN distance exact for every point (knn_exact widens the
%      reach), median/MAD over all points, rsig floored at SOR_SIGMA_FLOOR*med.
%      Removes the undocumented "k-th neighbour beyond h -> Inf -> removed" rule
%      and the finite-only median (thr was up to 5 % low).  thr/s_grid V1-V5 =
%      2.81/2.96/3.46/3.86/4.22 (v5.1 2.80/2.83/3.40/3.67/4.00).  Exact 2 cm grid
%      plate: C4 removals 1192 -> 12 (MAD had collapsed to 1e-15).
%      SOR_KSIGMA re-swept 3.0/3.5/4.0/4.5 on V1-V5: V1 structure loss
%      0.271/0.061/0.026/0.015 %, V5 flyers 81.4/80.7/80.4/80.4 %, V3 ground
%      removed 21.5/11.2/5.6/2.7 %.  4.0 kept (knee; S1 must not eat ground).
%    - estimate_spacing exact medians over all rows (V2 s_nn -0.44 %, rho +0.69 %
%      bias removed; V1/V3-V5 unchanged to 1e-12).
%    - Loader keeps every data row ('MissingRule','fill'; load_excel no row
%      filter): a missing field no longer shifts raw_idx or hides the leading
%      index column.  Missing XYZ -> removed and logged by C1; missing RGB /
%      intensity -> 0 with a warning.
%    - read_las errors on LAZ-compressed (point-format bits 6-7) or truncated
%      files instead of decoding compressed bytes as points.
%    - Clear errors when < max(SOR_K, DENSITY_K)+1 points survive C1 or C3, or
%      when the spacing estimate is not finite.
%    - PIPELINE_PARAMS accepts only configuration names (CFG_NAMES); INPUT_FILE
%      override switches INPUT_MODE to 'file'.  params saves every
%      configuration value, meta.overrides the override struct; removal_log
%      always has 6 rows (disabled steps logged as 'disabled').
%    - Folder mode skips by prefix (S1_..S5_, ~$, .) or whole word (summary,
%      ground_truth, log), prints each skipped file.  'Pass1_', 'Bridges1_',
%      'Catalog_' clouds are no longer skipped; Excel lock files are.
%    - QA figure: light theme forced, limits from the clean cloud (+5 %), points
%      outside the limits counted in titles.
%    - Header: DEDUP_MM and FRAG_MIN_AREA documented as deliberate physical
%      (metre) exceptions to the scale-free rule.
%    test_S1 (V1-V5): structure lost 0.026/0/0/0/0.011 % (v5.1 0.041/0.022/0/0/
%    0.011), flyers 95.3/92.2/88.5/80.4 % (v5.1 96.3/92.3/88.8/80.6), dups 100 %.
%  CHANGELOG 5.0 -> 5.1
%    - connected_components: the one-sided cell enumeration (nb >= c) combined
%      with a global a < b dedup dropped every cross-cell pair whose point in
%      the lower-numbered cell had the higher row index, i.e. ~50 % of all
%      cross-cell edges, so C6 split real components at grid-cell borders and
%      deleted the pieces as "fragments".  Cross-cell pairs are now always kept
%      (same-cell pairs still a < b).  Verified against a brute-force O(n^2)
%      threshold graph on 162 random clouds (500-2000 pts, r = 0.5-2 spacings,
%      3 seeds, uniform / sheet / clumped): 0 missing, 0 extra edges, 162/162
%      identical partitions (v5.0: 49.5 % of cross-cell edges missing, 154/162
%      partitions wrong).  Same fix as S2_Segment v5.2.
%    - FRAG_R_FACTOR 3.0 -> 2.5: with the full edge set 3.0 s_grid links far
%      more (C6 on V5 removed 150 -> 28 pts, V5 flyers 79.8 -> 78.9 %).  Sweep
%      with the fix (V1-V5, test_S1 scoring): 2.0 = V5 structure loss 0.137 %
%      (> 0.1 % limit); 2.5 = structure loss <= 0.041 % on every set (v5.0:
%      <= 0.063 %), flyers V3/V4/V5 92.3/88.8/80.6 % (v5.0 92.1/88.7/79.8 %),
%      duplicates 100 %; 3.0 = flyers 91.9/88.2/78.9 %.  2.5 kept.
%  ========================================================================
%  PIPELINE MAP (Fall 2026 restructure: old Stages 1-6 -> S1-S4, + S5)
%    S1  S1_LoadClean        load, fixed origin, spacing, point-level cleaning   <-- THIS
%    S2  S2_Segment          ground removal, object clustering, clutter rejection
%    S3  S3_SurfacePatches   3.1 normals | 3.2 region growing | 3.3 patch features
%    S4  S4_MemberModel      patches -> members (axis, endpoints, length, section, type)
%    S5  S5_Verify           score S1-S4 against synthetic ground truth (V1-V5)
%  ========================================================================
%  INPUT   : one point cloud file (.xyz .txt .csv .xlsx .xls .las)
%            set INPUT_FILE below, or define PIPELINE_INPUT_FILE before running
%  OUTPUT  : <OUTPUT_ROOT>/<dataset>/S1_clean.mat
%            <OUTPUT_ROOT>/<dataset>/S1_removal_log.csv
%            <OUTPUT_ROOT>/<dataset>/S1_qa_figure.png
%  ========================================================================
%  WHAT S1 DOES, AND WHAT IT DELIBERATELY DOES NOT DO
%    S1 removes only POINT-LEVEL errors: invalid rows, gross blunders,
%    duplicates, isolated points (flyers) and small floating fragments
%    (ghost blobs).  Every one of these is shape-agnostic.
%
%    S1 does NOT remove ground, vegetation or adjacent structures.  Those
%    are OBJECT-LEVEL decisions that need shape information and belong to
%    S2 (Stroner et al. 2021: shape first, then geometry; Anders et al.
%    2019: geometric filters outperform colour indices under trees).
%
%    S1 does NOT run a plane-consistency filter.  Wan et al. (2026) use a
%    0.02 m point-to-plane test, but it deletes member edges and corners
%    (Khaloo & Lattanzi 2017) and at V3-V5 jitter (12-35 mm) it would
%    delete a large share of true structure.  Plane logic lives in S3.
%
%    S1 does NOT use RGB for cleaning.  The synthetic V1-V5 colours are
%    class-coded, so any colour index would read the answer key.  A
%    vegetation index (ExG / VDVI, green share > ~0.36) is computed only as
%    an optional per-point attribute for S2 on natural-colour field data.
%
%  SCALE-FREE PARAMETERS
%    Every neighbourhood radius and outlier threshold is a multiple of the
%    measured point spacing.  Two deliberate physical (metre) exceptions:
%    DEDUP_MM (1 mm snap, below any photogrammetric noise) and FRAG_MIN_AREA
%    (smallest object area, m^2); both assume the cloud is in metres
%    (meta.units_assumed).  Two spacings are measured:
%      s_nn   = median nearest-neighbour distance              (what you see)
%      s_grid = 1/sqrt(rho), rho = k/(pi*d_k^2) median density (what papers mean
%               by "resolution"; ~2x s_nn for random sampling)
%    Radius parameters are expressed in s_grid so a paper's value converts by
%    r_mine = r_paper * sqrt(rho_paper / rho_mine)   (preserve neighbour count).
%
%  CLEANING CHAIN (each step logged: n in, n out, % removed, params in m and s)
%    C1  invalid rows          non-finite XYZ
%    C2  gross-error gate      percentile fence, one width (widest axis) on every axis
%    C3  duplicates            1 mm grid snap
%    --  spacing estimate      s_nn, rho, s_grid  (after dedup: duplicates give NN = 0)
%    C4  statistical outlier   k = 20 exact mean-NN distance, median + K*max(MAD, 0.1*median)
%    C5  radius outlier        neighbours within 3.5*s_grid >= 5
%    C6  fragment removal      connected components at 2.5*s_grid, drop small ones
%
%  BASE MATLAB ONLY.  Neighbour search uses a uniform spatial hash grid
%  (local function) instead of knnsearch/pdist2 (Statistics Toolbox).
%  Connected components use graph/conncomp (base MATLAB).
%  ========================================================================

clc; close all;
if exist('PIPELINE_INPUT_FILE', 'var'), input_override = PIPELINE_INPUT_FILE; else, input_override = ''; end
if exist('PIPELINE_OUTPUT_ROOT', 'var'), output_override = PIPELINE_OUTPUT_ROOT; else, output_override = ''; end
if exist('PIPELINE_PARAMS', 'var'), param_override = PIPELINE_PARAMS; else, param_override = struct(); end
clearvars -except input_override output_override param_override
t_start = tic;

%% ---- CONFIGURATION -----------------------------------------------------
SCRIPT_VERSION = '5.2';
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir), script_dir = pwd; end
cfg_pre__ = who;            % everything defined below (to the next %% block) is a configuration value

% --- Input --------------------------------------------------------------------
%  INPUT_MODE = 'folder' : automated. Drop the Pix4D export (.las/.xyz/.txt/
%                          .csv) into INPUT_FOLDER and press Run. If more than
%                          one cloud is there, the NEWEST is used and the
%                          choice is printed. Ground-truth / output files are
%                          ignored by name (every skipped file is printed).
%  INPUT_MODE = 'file'   : use INPUT_FILE exactly (used by S5 sweeps / tests).
%  A PIPELINE_INPUT_FILE variable in the workspace overrides both; so does an
%  INPUT_FILE entry in PIPELINE_PARAMS (it switches INPUT_MODE to 'file').
INPUT_MODE   = 'folder';
INPUT_FOLDER = fullfile(script_dir, 'Pix4D Exports');
DATA_ROOT    = fullfile(script_dir, '..', '..', '3. Data Sets', 'Synthetic:Artifical');
INPUT_FILE   = fullfile(DATA_ROOT, 'V3_MODERATE', 'greenway_truss_footbridge_V3_MODERATE.xyz');
INPUT_EXTS   = {'.las', '.xyz', '.txt', '.csv', '.xlsx', '.xls'};
%  Folder-mode skip rules (v5.2: no longer substring matches, which skipped
%  real clouds such as 'Pass1_...', 'Bridges1_...' or 'Catalog_...'):
%    INPUT_SKIP_PREFIX : file name STARTS with one of these (pipeline outputs,
%                        Excel lock files '~$x.xlsx', hidden files)
%    INPUT_SKIP_WORDS  : whole word in the name, delimited by _ - . space or the ends
INPUT_SKIP_PREFIX = {'S1_', 'S2_', 'S3_', 'S4_', 'S5_', '~$', '.'};
INPUT_SKIP_WORDS  = {'summary', 'ground_truth', 'log'};

% --- Output location ------------------------------------------------------
OUTPUT_ROOT = fullfile(script_dir, 'outputs');

% --- Origin (datum) --------------------------------------------------------
%  'auto'   : floor(median) of each axis, whole metres. Robust to flyers.
%  'manual' : use ORIGIN_MANUAL. Use this for multi-epoch work so every
%             scan of the same structure shares one datum.
ORIGIN_MODE   = 'auto';
ORIGIN_MANUAL = [568000.00, 3997000.00, 271.00];

% --- C2 gross-error gate ---------------------------------------------------
%  Keep points inside [q_lo - F*W, q_hi + F*W] on each axis, where q_lo/q_hi
%  are the 1st/99th percentiles per axis and W = max over axes of
%  (q_hi - q_lo), i.e. ONE fence width for all axes, set by the widest axis.
%  Replaces the old axis-wise 3*MAD filter, which cuts real structure when
%  one flat surface (ground) dominates the cloud and makes MAD(Z) tiny.
%  v5.2: the v5.0 per-axis width (F * own-axis P1-P99) had the same failure:
%  when ground is > ~99 % of the points, Z P1-P99 spans only the ground, so a
%  3 m truss over 60 m of ground lost 853/900 points at C2.  The widest-axis
%  width is never narrower than the per-axis one (C2 still removes 0 on V1-V5).
GROSS_PCT   = [1 99];
GROSS_FENCE = 0.5;

% --- C3 duplicates ---------------------------------------------------------
%  Deliberate PHYSICAL exception to the scale-free rule (see header): 1 mm is
%  below any photogrammetric noise, so it only merges true repeats.  Units are
%  assumed to be metres (a US-survey-feet cloud makes this 0.3 mm).
DEDUP_MM = 1.0;

% --- Spacing estimate ------------------------------------------------------
SPACING_SUBSAMPLE = 20000;  % points used for the spacing/density estimate
DENSITY_K         = 10;     % k for rho = k/(pi*d_k^2)

% --- C4 statistical outlier removal (Wan et al. 2026 form) ----------------
%  Wan: k = 20, mean + 2.0*std.  Mean/std have 0% breakdown, so on clean
%  data this removes ~2-3% of good points by construction.  Replaced with
%  the robust median + K*1.4826*MAD (Khaloo & Lattanzi 2017 reasoning).
SOR_ENABLED = true;
SOR_K       = 20;           % neighbour COUNT - transfers between datasets unchanged
SOR_KSIGMA  = 4.0;          % robust sigmas above the median mean-NN distance
SOR_SIGMA_FLOOR = 0.10;     % robust sigma >= this fraction of the median (v5.2)
%  Sweep 2026-09-24 (V1/V3/V5, K = 2.5/3/4/5): structure loss on clean V1 =
%  0.77/0.29/0.06/0.05 %; flyers removed on V5 = 83.9/81.9/79.8/79.3 %.
%  4.0 is the knee: below it the filter starts eating real member edges.
%  v5.2: mean k-NN distance is now EXACT for every point (the search reach
%  grows until the k-th neighbour is inside it) and median/MAD are taken over
%  all points.  v5.1 set dbar = Inf beyond a data-dependent reach (an
%  undocumented second rejection rule) and took median/MAD over finite dbar
%  only, which lowered thr by up to 5 %.  The MAD floor stops 1.4826*MAD
%  collapsing to ~0 on gridded / voxel-subsampled exports (thr = median then
%  deleted every border point of an exact 2 cm grid); rsig/med is 0.15-0.34
%  on V1-V5, so the floor does not bind there.  K re-swept in v5.2 (CHANGELOG).

% --- C5 radius outlier removal --------------------------------------------
%  Wan's 0.05 m / 6 neighbours would keep only ~6.3 expected neighbours at
%  800 pts/m^2 and delete about half the good points and every edge.
%  3.5*s_grid with 5 neighbours: check at a bar end at 35% dropout,
%  pi*3.5^2/4 * 0.65 = 6.3 expected neighbours >= 5.  Safe.
ROR_ENABLED  = true;
ROR_R_FACTOR = 3.5;         % radius = ROR_R_FACTOR * s_grid
ROR_MIN_NBRS = 5;

% --- C6 fragment removal ---------------------------------------------------
%  Replaces the old DBSCAN at a fixed 0.40 m (~11 spacings, bridged
%  vegetation into members).  Components at 2.5*s_grid; a component is
%  dropped if smaller than max(FRAG_MIN_PTS, FRAG_MIN_AREA * rho).
%  v5.1: 3.0 -> 2.5 with the corrected connected_components (see CHANGELOG).
FRAG_ENABLED   = true;
FRAG_R_FACTOR  = 2.5;       % linking distance = FRAG_R_FACTOR * s_grid (sweep 2.0/2.5/3.0, v5.1)
FRAG_MIN_PTS   = 20;
FRAG_MIN_AREA  = 0.02;      % m^2 of surface (~0.14 m x 0.14 m patch)
%  FRAG_MIN_AREA is a deliberate PHYSICAL object size (metres assumed), not a
%  spacing multiple.  At 800 pts/m^2 round(0.02*rho) = 16 < FRAG_MIN_PTS, so the
%  20-point floor governs on V1-V5 and the area term is not exercised.  The
%  S1 notes' 0.25*rho*(1-dropout)*A_min_face rule is NOT implemented.

% --- Optional colour attribute (field data only) --------------------------
COMPUTE_VEG_INDEX = true;   % stored as attribute, NEVER used to delete in S1

% --- Output ------------------------------------------------------------------
SAVE_FIGURE = true;
MIN_PTS_OUT = 200;

CFG_NAMES = setdiff(who, [cfg_pre__; {'cfg_pre__'}]);   % the configuration names above (v5.2)

%% ---- RESOLVE INPUT / OUTPUT --------------------------------------------
% PIPELINE_PARAMS (struct) overrides any configuration value by name, e.g.
%   PIPELINE_PARAMS = struct('SOR_KSIGMA', 3.0);   used by S5 parameter sweeps
% Only names in CFG_NAMES are accepted (v5.2: internal variables such as
% SCRIPT_VERSION, script_dir or the loop variable can no longer be set).
ovr_names__ = fieldnames(param_override);
for ovr_i__ = 1:numel(ovr_names__)
    ovr_fn__ = ovr_names__{ovr_i__};
    if ~any(strcmp(ovr_fn__, CFG_NAMES))
        error('S1_LoadClean: unknown parameter override "%s" (not a configuration value).', ovr_fn__);
    end
    eval([ovr_fn__ ' = param_override.(ovr_fn__);']);
    fprintf('Override: %s = %s\n', ovr_fn__, mat2str(param_override.(ovr_fn__)));
end
if isfield(param_override, 'INPUT_FILE')
    if isfield(param_override, 'INPUT_MODE') && strcmpi(param_override.INPUT_MODE, 'folder')
        error('S1_LoadClean: INPUT_FILE and INPUT_MODE = ''folder'' were both overridden; pick one.');
    end
    INPUT_MODE = 'file';
    fprintf('Override: INPUT_FILE given -> INPUT_MODE = ''file''\n');
end
if ~isempty(input_override)
    INPUT_FILE = char(input_override);
elseif strcmpi(INPUT_MODE, 'folder')
    INPUT_FILE = newest_cloud_in_folder(INPUT_FOLDER, INPUT_EXTS, INPUT_SKIP_PREFIX, INPUT_SKIP_WORDS);
end
if ~isempty(output_override), OUTPUT_ROOT = char(output_override); end
if ~isfile(INPUT_FILE)
    error('S1_LoadClean: input file not found:\n  %s', INPUT_FILE);
end
[~, dataset_name, fext] = fileparts(INPUT_FILE);
OUT_DIR = fullfile(OUTPUT_ROOT, dataset_name);
if ~isfolder(OUT_DIR), mkdir(OUT_DIR); end

fprintf('=== S1 LOAD & CLEAN  (v%s) ===\n', SCRIPT_VERSION);
fprintf('Input : %s\n', INPUT_FILE);
fprintf('Output: %s\n\n', OUT_DIR);

%% ---- LOAD ----------------------------------------------------------------
fprintf('[ LOAD ]\n');
switch lower(fext)
    case '.las'
        [XYZ_raw, RGB_raw, I_raw] = read_las(INPUT_FILE);
    case {'.xlsx', '.xls'}
        [XYZ_raw, RGB_raw, I_raw] = split_columns(load_excel(INPUT_FILE));
    case {'.xyz', '.txt', '.csv', ''}
        [XYZ_raw, RGB_raw, I_raw] = split_columns(load_plaintext(INPUT_FILE));
    otherwise
        error('S1_LoadClean: unsupported extension "%s".', fext);
end
n_raw = size(XYZ_raw, 1);
fprintf('  Rows loaded: %d   RGB: %s   Intensity: %s\n', n_raw, ...
        yesno(~isempty(RGB_raw)), yesno(~isempty(I_raw)));
if n_raw < 10, error('S1_LoadClean: only %d rows loaded. Check file format.', n_raw); end

% removal_code(i) records WHY raw row i was removed (0 = kept).
% S5 uses this with the ground-truth classes to score each cleaning step.
STEP_NAMES   = {'C1 invalid', 'C2 gross', 'C3 duplicate', 'C4 SOR', 'C5 ROR', 'C6 fragment'};
removal_code = zeros(n_raw, 1, 'uint8');
alive        = (1:n_raw)';                 % raw row index of surviving points
log_rows     = {};

%% ---- C1 INVALID ROWS -------------------------------------------------------
bad = ~all(isfinite(XYZ_raw), 2);
[alive, removal_code, log_rows] = apply_step(alive, bad(alive), 1, removal_code, log_rows, STEP_NAMES, '-', '-');
N_NEED = max([SOR_K, DENSITY_K]) + 1;          % fewest points the neighbour statistics can run on
check_count(alive, N_NEED, 'C1 invalid rows');

%% ---- ORIGIN ----------------------------------------------------------------
switch lower(ORIGIN_MODE)
    case 'auto',   origin = floor(median(XYZ_raw(alive, :), 1));
    case 'manual', origin = ORIGIN_MANUAL(:)';
    otherwise,     error('S1_LoadClean: ORIGIN_MODE must be ''auto'' or ''manual''.');
end
P_all = XYZ_raw - origin;       % local coordinates for every raw row (double precision safe)
fprintf('\n[ ORIGIN ] %s  X0=%.3f  Y0=%.3f  Z0=%.3f\n', ORIGIN_MODE, origin);

span = max(P_all(alive,:)) - min(P_all(alive,:));
fprintf('  Raw local spans: X=%.2f  Y=%.2f  Z=%.2f m\n', span);
if any(span > 5000), fprintf('  WARNING: span > 5 km - check CRS / mixed zones / units.\n'); end
max_abs = max(abs(P_all(alive,:)), [], 'all');
if max_abs > 1e4
    % Neighbour distances are translation-invariant since v5.2, so results do
    % not depend on this, but a far origin usually means ORIGIN_MANUAL is not
    % near the site (e.g. [0 0 0] with UTM coordinates).
    fprintf('  WARNING: local coordinates reach %.0f m from the origin - check ORIGIN_MANUAL.\n', max_abs);
end

%% ---- C2 GROSS-ERROR GATE -------------------------------------------------
P = P_all(alive, :);
q = prctile_base(P, GROSS_PCT);                 % 2x3
fence = GROSS_FENCE * max(q(2,:) - q(1,:));     % one width for every axis (v5.2)
lo = q(1,:) - fence;   hi = q(2,:) + fence;
bad = any(P < lo | P > hi, 2);
[alive, removal_code, log_rows] = apply_step(alive, bad, 2, removal_code, log_rows, STEP_NAMES, ...
    sprintf('fence %.2f x max P%d-P%d = %.2f m', GROSS_FENCE, GROSS_PCT, fence), '-');

%% ---- C3 DUPLICATES -------------------------------------------------------
P = P_all(alive, :);
[~, ia] = unique(round(P * (1000 / DEDUP_MM)), 'rows', 'stable');
bad = true(numel(alive), 1);  bad(ia) = false;
[alive, removal_code, log_rows] = apply_step(alive, bad, 3, removal_code, log_rows, STEP_NAMES, ...
    sprintf('%.1f mm', DEDUP_MM), '-');
check_count(alive, N_NEED, 'C3 duplicates');

%% ---- SPACING / DENSITY ESTIMATE ------------------------------------------
fprintf('\n[ SPACING ]\n');
P = P_all(alive, :);
[s_nn, rho, s_grid] = estimate_spacing(P, SPACING_SUBSAMPLE, DENSITY_K);
fprintf('  s_nn   = %.4f m   (median nearest-neighbour distance)\n', s_nn);
fprintf('  rho    = %.0f pts/m^2 (median local surface density, k=%d)\n', rho, DENSITY_K);
fprintf('  s_grid = %.4f m   (1/sqrt(rho); scale unit for all radii)\n', s_grid);
if ~(isfinite(s_grid) && s_grid > 0)
    error('S1_LoadClean: spacing estimate failed (s_nn = %g, rho = %g). Check the input cloud.', s_nn, rho);
end

%% ---- C4 STATISTICAL OUTLIER REMOVAL ----------------------------------------
if SOR_ENABLED
    P = P_all(alive, :);
    dbar = knn_mean_dist(P, SOR_K, s_grid);     % exact for every point (v5.2)
    med  = median(dbar);
    rsig = max(1.4826 * median(abs(dbar - med)), SOR_SIGMA_FLOOR * med);
    sor_thr = med + SOR_KSIGMA * rsig;
    bad = ~(dbar <= sor_thr);
    [alive, removal_code, log_rows] = apply_step(alive, bad, 4, removal_code, log_rows, STEP_NAMES, ...
        sprintf('k=%d, thr=%.4f m', SOR_K, sor_thr), sprintf('thr=%.2f s_grid', sor_thr / s_grid));
else
    log_rows = skip_step(alive, 4, log_rows, STEP_NAMES);
end

%% ---- C5 RADIUS OUTLIER REMOVAL ---------------------------------------------
if ROR_ENABLED
    P = P_all(alive, :);
    r_ror = ROR_R_FACTOR * s_grid;
    cnt = radius_count(P, r_ror);
    bad = cnt < ROR_MIN_NBRS;
    [alive, removal_code, log_rows] = apply_step(alive, bad, 5, removal_code, log_rows, STEP_NAMES, ...
        sprintf('r=%.3f m, min=%d', r_ror, ROR_MIN_NBRS), sprintf('r=%.1f s_grid', ROR_R_FACTOR));
else
    log_rows = skip_step(alive, 5, log_rows, STEP_NAMES);
end

%% ---- C6 FRAGMENT REMOVAL -------------------------------------------------
if FRAG_ENABLED
    P = P_all(alive, :);
    r_frag = FRAG_R_FACTOR * s_grid;
    comp = connected_components(P, r_frag);
    comp_size = accumarray(comp, 1);
    min_comp = max(FRAG_MIN_PTS, round(FRAG_MIN_AREA * rho));
    bad = comp_size(comp) < min_comp;
    fprintf('\n  C6: %d components at %.3f m; %d below %d pts\n', numel(comp_size), r_frag, ...
            sum(comp_size < min_comp), min_comp);
    [alive, removal_code, log_rows] = apply_step(alive, bad, 6, removal_code, log_rows, STEP_NAMES, ...
        sprintf('r=%.3f m, min=%d pts', r_frag, min_comp), sprintf('r=%.1f s_grid', FRAG_R_FACTOR));
else
    log_rows = skip_step(alive, 6, log_rows, STEP_NAMES);
end

%% ---- FINAL CLOUD -----------------------------------------------------------
raw_idx   = alive;                          % row in the input file for each clean point
pts_clean = P_all(raw_idx, :);
n_pts     = size(pts_clean, 1);
if n_pts < MIN_PTS_OUT
    error('S1_LoadClean: only %d points remain (minimum %d). See removal log.', n_pts, MIN_PTS_OUT);
end
RGB_c = [];  if ~isempty(RGB_raw), RGB_c = RGB_raw(raw_idx, :); end
I_c   = [];  if ~isempty(I_raw),   I_c   = I_raw(raw_idx);      end

veg_index = [];
if COMPUTE_VEG_INDEX && ~isempty(RGB_c)
    % Green chromatic share; ExG > 0.1 and VDVI > 0.05 both reduce to g > ~0.36.
    veg_index = RGB_c(:,2) ./ max(sum(RGB_c, 2), eps);
end

% Re-measure spacing on the clean cloud (S2-S4 read s_grid from here).
[s_nn_clean, rho_clean, s_grid_clean] = estimate_spacing(pts_clean, SPACING_SUBSAMPLE, DENSITY_K);

%% ---- REMOVAL LOG -----------------------------------------------------------
removal_log = cell2table(log_rows, 'VariableNames', ...
    {'step', 'n_in', 'n_removed', 'n_out', 'pct_removed', 'param_m', 'param_spacing'});
fprintf('\n--- S1 REMOVAL LOG ---\n');
disp(removal_log);
fprintf('  Retained %d of %d points (%.1f%%)\n', n_pts, n_raw, 100 * n_pts / n_raw);
fprintf('  Clean spacing: s_nn=%.4f m, rho=%.0f pts/m^2, s_grid=%.4f m\n', s_nn_clean, rho_clean, s_grid_clean);
if n_pts / n_raw < 0.40
    fprintf('  !! Less than 40%% retained - check the log before running S2.\n');
end

%% ---- SAVE ------------------------------------------------------------------
% v5.2: params holds EVERY configuration value as actually used (after
% overrides and input resolution), so the .mat reproduces its own run.
params = struct();
for cfg_i__ = 1:numel(CFG_NAMES)
    params.(CFG_NAMES{cfg_i__}) = eval(CFG_NAMES{cfg_i__});
end
spacing = struct('s_nn', s_nn_clean, 'rho', rho_clean, 's_grid', s_grid_clean, ...
                 's_nn_raw', s_nn, 'rho_raw', rho, 's_grid_raw', s_grid);
meta = struct('script', 'S1_LoadClean', 'version', SCRIPT_VERSION, 'input_file', INPUT_FILE, ...
              'dataset', dataset_name, 'n_raw', n_raw, 'n_clean', n_pts, ...
              'run_date', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')), ...
              'runtime_s', toc(t_start), 'step_names', {STEP_NAMES}, ...
              'overrides', param_override, 'units_assumed', 'metres');
X0 = origin(1);  Y0 = origin(2);  Z0 = origin(3);

save(fullfile(OUT_DIR, 'S1_clean.mat'), 'pts_clean', 'RGB_c', 'I_c', 'veg_index', ...
     'origin', 'X0', 'Y0', 'Z0', 'spacing', 'raw_idx', 'removal_code', 'removal_log', ...
     'params', 'meta');
writetable(removal_log, fullfile(OUT_DIR, 'S1_removal_log.csv'));
fprintf('\nSaved -> %s\n', fullfile(OUT_DIR, 'S1_clean.mat'));

if SAVE_FIGURE
    save_qa_figure(P_all, removal_code, STEP_NAMES, dataset_name, fullfile(OUT_DIR, 'S1_qa_figure.png'));
end
fprintf('S1 complete in %.1f s. Run S2_Segment next.\n\n', toc(t_start));


%% ========================================================================
%  LOCAL FUNCTIONS
%  ========================================================================

function [alive, removal_code, log_rows] = apply_step(alive, bad, code, removal_code, log_rows, names, pm, ps)
% Remove the flagged points, record the reason code, and append a log row.
    n_in = numel(alive);
    removal_code(alive(bad)) = code;
    alive = alive(~bad);
    n_rm = sum(bad);
    log_rows(end+1, :) = {names{code}, n_in, n_rm, numel(alive), 100 * n_rm / max(n_in, 1), pm, ps};
    fprintf('  %-13s removed %6d of %6d (%5.2f%%)  %s\n', names{code}, n_rm, n_in, 100 * n_rm / max(n_in, 1), pm);
end

function log_rows = skip_step(alive, code, log_rows, names)
% Disabled step: still write its row so removal_log row i is always step Ci (v5.2).
    n = numel(alive);
    log_rows(end+1, :) = {names{code}, n, 0, n, 0, 'disabled', 'disabled'};
    fprintf('  %-13s disabled\n', names{code});
end

function check_count(alive, n_need, step)
% Clear error instead of a later index error when too few points survive (v5.2).
    if numel(alive) < n_need
        error('S1_LoadClean: only %d usable points after %s (need >= %d).', numel(alive), step, n_need);
    end
end

function [XYZ, RGB, I] = split_columns(raw)
% Assign columns by count: 3 XYZ | 4 XYZI | 6 XYZRGB | 7 XYZIRGB.
% A leading sequential index column (Metashape / CloudCompare) is stripped.
% Rows are never dropped here: a row with a missing XYZ is removed and logged
% by C1; a missing intensity / colour field becomes 0 (normalise_rgb) (v5.2).
    while size(raw, 2) > 3 && all(isnan(raw(:, end))), raw(:, end) = []; end
    n = size(raw, 1);
    if size(raw, 2) >= 4 && all(raw(:,1) == round(raw(:,1))) && ...
            (isequal(raw(:,1), (1:n)') || isequal(raw(:,1), (0:n-1)'))
        raw(:, 1) = [];
        fprintf('  Leading index column stripped.\n');
    end
    nc = size(raw, 2);
    n_fill = sum(any(isnan(raw(:, 4:end)), 2) & all(isfinite(raw(:, 1:min(3, nc))), 2));
    if n_fill > 0
        fprintf('  WARNING: %d rows have a missing intensity/colour field (kept, set to 0).\n', n_fill);
    end
    XYZ = raw(:, 1:3);  RGB = [];  I = [];
    switch nc
        case 3
        case {4, 5},  I = raw(:, 4);
        case 6,       RGB = raw(:, 4:6);
        otherwise
            if nc >= 7, I = raw(:, 4); RGB = raw(:, 5:7);
            else, error('S1_LoadClean: need at least 3 columns (X Y Z), got %d.', nc); end
    end
    if ~isempty(I), I(~isfinite(I)) = 0; end
    if ~isempty(RGB), RGB(~isfinite(RGB)) = 0; end
    RGB = normalise_rgb(RGB);
end

function RGB = normalise_rgb(RGB)
    if isempty(RGB), return; end
    RGB = double(RGB);
    m = max(RGB(:));
    if m > 255, RGB = RGB / 65535; elseif m > 1, RGB = RGB / 255; end
    RGB = min(max(RGB, 0), 1);
end

function raw = load_plaintext(fpath)
% Space/tab/comma delimited numeric text; '#' comment lines skipped.
% v5.2: 'MissingRule','fill' (was 'omitrow'), so every data line keeps its row
% and raw_idx / removal_code index file data rows.  'omitrow' silently dropped
% rows with any empty field, shifted every later raw_idx, and broke the
% leading-index-column test (so the index column was read as X).
    try
        raw = readmatrix(fpath, 'FileType', 'text', 'Delimiter', {' ', '\t', ','}, ...
            'ConsecutiveDelimitersRule', 'join', 'LeadingDelimitersRule', 'ignore', ...
            'CommentStyle', '#', 'MissingRule', 'fill');
        if size(raw, 1) > 0 && size(raw, 2) >= 3, return; end
    catch
    end
    opts = detectImportOptions(fpath, 'FileType', 'text');
    opts = setvartype(opts, 'double');
    raw = readmatrix(fpath, opts);
    if size(raw, 2) < 3, error('S1_LoadClean: could not parse %s as numeric XYZ.', fpath); end
end

function raw = load_excel(fpath)
% Blank / partial rows are kept (v5.2) so raw_idx stays a sheet data-row index;
% C1 removes and logs rows without a finite XYZ.
    raw = readmatrix(fpath, 'Sheet', 1, 'OutputType', 'double');
end

function [XYZ, RGB, I] = read_las(fpath)
% Minimal base-MATLAB LAS reader (LAS 1.0-1.4, point formats 0-3 and 6-8).
% Pix4D exports LAS 1.2 point format 3 (XYZ, intensity, GPS time, RGB).
    fid = fopen(fpath, 'r', 'ieee-le');
    if fid < 0, error('S1_LoadClean: cannot open %s', fpath); end
    c = onCleanup(@() fclose(fid));
    if ~strcmp(char(fread(fid, 4, 'char=>char')'), 'LASF'), error('Not a LAS file: %s', fpath); end
    fseek(fid, 24, 'bof');  ver = fread(fid, 2, 'uint8')';
    fseek(fid, 96, 'bof');  data_off = fread(fid, 1, 'uint32');
    fseek(fid, 104, 'bof'); fmt = fread(fid, 1, 'uint8');  rec_len = fread(fid, 1, 'uint16');
    n = fread(fid, 1, 'uint32');
    fseek(fid, 131, 'bof'); scl = fread(fid, 3, 'double')';  off = fread(fid, 3, 'double')';
    if ver(2) >= 4 && n == 0, fseek(fid, 247, 'bof'); n = fread(fid, 1, 'uint64'); end
    if bitand(fmt, 192) ~= 0                             % LASzip flag bits (v5.2: was silently stripped)
        error('S1_LoadClean: %s is LAZ-compressed; decompress it to LAS first (e.g. laszip).', fpath);
    end
    fseek(fid, 0, 'eof');
    if data_off + double(n) * rec_len > ftell(fid)
        error('S1_LoadClean: %s is truncated or corrupt (%d records of %d bytes do not fit).', fpath, n, rec_len);
    end
    fseek(fid, data_off, 'bof');
    buf = fread(fid, [rec_len, n], 'uint8=>uint8');
    XYZ = double(reshape(typecast(reshape(buf(1:12, :), [], 1), 'int32'), 3, [])') .* scl + off;
    I   = double(typecast(reshape(buf(13:14, :), [], 1), 'uint16'));
    rgb_at = containers.Map({2, 3, 5, 7, 8, 10}, {20, 28, 28, 30, 30, 30});
    RGB = [];
    if isKey(rgb_at, fmt)
        b = rgb_at(fmt);
        RGB = double(reshape(typecast(reshape(buf(b+1:b+6, :), [], 1), 'uint16'), 3, [])');
        RGB = normalise_rgb(RGB);
    end
    fprintf('  LAS %d.%d, point format %d, %d points\n', ver, fmt, n);
end

function q = prctile_base(P, pcts)
% Percentiles per column without the Statistics Toolbox (nearest rank).
    n = size(P, 1);  S = sort(P, 1);
    q = zeros(numel(pcts), size(P, 2));
    for i = 1:numel(pcts)
        q(i, :) = S(min(n, max(1, round(pcts(i) / 100 * n))), :);
    end
end

function [s_nn, rho, s_grid] = estimate_spacing(P, n_sub, k)
% Median nearest-neighbour spacing and median local surface density.
    n = size(P, 1);
    if n > n_sub
        rs = RandStream('mt19937ar', 'Seed', 1);                 % repeatable
        q_idx = sort(randperm(rs, n, n_sub))';
    else
        q_idx = (1:n)';
    end
    h = choose_cell(P, 6);
    D = knn_exact(P, q_idx, k, h);                               % n_sub x k, sorted, exact
    % v5.2: medians over ALL query rows (v5.1 dropped rows whose k-th neighbour
    % was beyond the block reach, biasing s_nn low / rho high by ~0.5 % on V2).
    s_nn = median(D(:, 1));
    rho = median(k ./ (pi * D(:, k).^2));
    s_grid = 1 / sqrt(rho);
end

function dbar = knn_mean_dist(P, k, s_grid)
% Mean distance to the k nearest neighbours, for every point, EXACT (v5.2).
% v5.1 set dbar = Inf when the k-th neighbour lay beyond the first search
% reach h, an undocumented second rejection rule whose reach varied from
% 3.8 to 16.9 s_grid; knn_exact now widens the reach for those points.
    h = max(choose_cell(P, 6), 1.5 * sqrt(k / pi) * s_grid);
    D = knn_exact(P, (1:size(P, 1))', k, h);
    dbar = mean(D, 2);
end

function D = knn_exact(P, q_idx, k, h)
% Exact k-NN distances.  The 27-cell block of cell size h contains every
% point within h of the query, so a row is exact once D(:,k) <= h.  Rows
% that are not are searched again with the cell size doubled, until exact
% or the block covers the whole cloud.  Inf remains only where the cloud
% has fewer than k other points.
    D = knn_dists(P, q_idx, k, h);
    ext = max(max(P, [], 1) - min(P, [], 1));
    todo = find(D(:, k) > h);
    while ~isempty(todo)
        h = 2 * h;
        D(todo, :) = knn_dists(P, q_idx(todo), k, h);
        if h > ext, break; end
        todo = todo(D(todo, k) > h);
    end
end

function h = choose_cell(P, target_occ)
% Pick a grid cell size so the median occupied cell holds ~target_occ points.
    ext = max(P) - min(P);
    h = max(ext) / 50;
    for it = 1:6
        key = cell_keys(P, h);
        occ = accumarray(key.id, 1);
        m = median(occ(occ > 0));
        if abs(m - target_occ) < 1, break; end
        h = h * sqrt(target_occ / max(m, 1));        % surface sampling: occupancy ~ h^2
    end
end

function key = cell_keys(P, h)
    ijk = floor((P - min(P, [], 1)) / h) + 1;
    dims = max(ijk, [], 1) + 1;
    lin = ijk(:,1) + dims(1) * (ijk(:,2) - 1) + dims(1) * dims(2) * (ijk(:,3) - 1);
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
    nb_lin = key.ucell + offs';                                  % nc x 27
    [tf, loc] = ismember(nb_lin, key.ucell);
    loc(~tf) = 0;
    G = struct('order', order, 'first', first, 'last', last, 'nbr', loc, 'id', key.id, 'nc', nc);
end

function idx = cell_members(G, c)
    idx = G.order(G.first(c):G.last(c));
end

function D = knn_dists(P, q_idx, k, h)
% Sorted distances from each query point to its k nearest neighbours
% (self excluded), searched within the 27-cell block.  Inf where fewer
% than k neighbours exist in the block.
    G = build_grid(P, h);
    D = inf(numel(q_idx), k);
    qcell = G.id(q_idx);
    [qc_sorted, qord] = sort(qcell);
    brk = [0; find(diff(qc_sorted)); numel(qc_sorted)];
    for b = 1:numel(brk) - 1
        rows = qord(brk(b) + 1:brk(b + 1));
        c = qc_sorted(brk(b) + 1);
        nb = G.nbr(c, :);  nb = nb(nb > 0);
        cand = cell2mat(arrayfun(@(x) cell_members(G, x), nb(:), 'UniformOutput', false));
        Q = P(q_idx(rows), :);  C = P(cand, :);
        d2 = sqdist(Q, C);
        d2(q_idx(rows) == cand') = inf;                           % exclude self
        m = min(k, size(d2, 2));
        dk = sqrt(mink(d2, m, 2));
        D(rows, 1:m) = dk;
    end
end

function d2 = sqdist(Q, C)
% Squared distances between the rows of Q and C.  Both are re-centred on
% the block's first query point before the expanded |q|^2+|c|^2-2q.c form,
% so the result is translation-invariant (v5.2).  v5.1 expanded raw local
% coordinates: with the origin 1e4-4e6 m away (e.g. ORIGIN_MANUAL = [0 0 0]
% on UTM data) catastrophic cancellation corrupted knn / radius counts /
% components (V3 at UTM: s_nn = 0, 1356 removal codes changed).
    o = Q(1, :);
    Q = Q - o;  C = C - o;
    d2 = max(sum(Q.^2, 2) + sum(C.^2, 2)' - 2 * (Q * C'), 0);
end

function cnt = radius_count(P, r)
% Number of other points within distance r of each point.
    G = build_grid(P, r);
    cnt = zeros(size(P, 1), 1);
    r2 = r^2;
    for c = 1:G.nc
        own = cell_members(G, c);
        nb = G.nbr(c, :);  nb = nb(nb > 0);
        cand = cell2mat(arrayfun(@(x) cell_members(G, x), nb(:), 'UniformOutput', false));
        Q = P(own, :);  C = P(cand, :);
        d2 = sqdist(Q, C);
        cnt(own) = sum(d2 <= r2, 2) - 1;
    end
end

function comp = connected_components(P, r)
% Connected-component label per point, linking points closer than r.
% Edges from the spatial grid; components from base-MATLAB graph/conncomp.
    G = build_grid(P, r);
    r2 = r^2;
    I = cell(G.nc, 1);  J = cell(G.nc, 1);
    for c = 1:G.nc
        own = cell_members(G, c);
        nb = G.nbr(c, :);  nb = nb(nb >= c);                      % each cell pair once
        cand = cell2mat(arrayfun(@(x) cell_members(G, x), nb(:), 'UniformOutput', false));
        Q = P(own, :);  C = P(cand, :);
        d2 = sqdist(Q, C);
        [a, b] = find(d2 <= r2);
        a = reshape(own(a), [], 1);  b = reshape(cand(b), [], 1);   % single-point cells return rows
        % A cross-cell pair is enumerated exactly once (from its lower-numbered cell),
        % so it is kept whatever the row order; only same-cell pairs, seen twice, use
        % a < b (which also drops the self pair).  v5.0 kept a < b for ALL pairs and
        % so lost every cross-cell pair whose lower-cell point had the higher row
        % index: ~50 % of cross-cell edges (v5.1 fix, brute-force verified).
        keep = a < b | G.id(b) ~= c;
        I{c} = a(keep);  J{c} = b(keep);
    end
    n = size(P, 1);
    g = graph(vertcat(I{:}), vertcat(J{:}), [], n);
    comp = conncomp(g)';
end

function save_qa_figure(P_all, removal_code, names, dataset_name, fpath)
% 2x2 QA figure: raw input | removed points by step | clean cloud | clean oblique.
% v5.2: axis limits come from the CLEAN cloud (+5 % pad), so far blunders no
% longer shrink the structure to a sliver; points outside the limits are
% counted in the panel titles.  Light theme forced so the figure looks the
% same on every host (R2025a follows the OS theme: dark axes on a dark Mac).
    ok = all(isfinite(P_all), 2);
    kept = removal_code == 0 & ok;
    cols = [0.85 0.10 0.10; 0.95 0.55 0.00; 0.60 0.20 0.80; 0.00 0.45 0.85; 0.00 0.65 0.55; 0.90 0.20 0.60];
    src = kept;  if ~any(src), src = ok; end
    lim = [min(P_all(src,:), [], 1); max(P_all(src,:), [], 1)];
    pad = max(0.05 * max(lim(2,:) - lim(1,:)), 1e-3);
    lim = lim + [-pad; pad];
    inlim = ok & all(P_all >= lim(1,:) & P_all <= lim(2,:), 2);
    out_note = @(m) ternary_str(any(m & ~inlim), sprintf(', %d outside limits', sum(m & ~inlim)), '');
    f = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1500 900]);
    theme(f, 'light');
    tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    title(tl, sprintf('S1 cleaning  -  %s', strrep(dataset_name, '_', '\_')), 'FontWeight', 'bold', 'Color', 'k');

    m = inlim;
    nexttile; scatter3(P_all(m,1), P_all(m,2), P_all(m,3), 2, [0.4 0.4 0.4], 'filled');
    title(sprintf('Raw input (%d pts%s), front', sum(ok), out_note(ok))); fmt_axes(lim, [0 0]);

    nexttile; hold on; leg = {};
    for s = 1:numel(names)
        m = removal_code == s & ok;
        if any(m)
            mi = m & inlim;
            scatter3(P_all(mi,1), P_all(mi,2), P_all(mi,3), 4, cols(s,:), 'filled');
            leg{end+1} = sprintf('%s (%d%s)', names{s}, sum(m), out_note(m)); %#ok<AGROW>
        end
    end
    title(sprintf('Removed (%d pts), coloured by step', sum(removal_code > 0 & ok))); fmt_axes(lim, [0 0]);
    if ~isempty(leg), legend(leg, 'Location', 'northeast', 'FontSize', 8); end

    nexttile; scatter3(P_all(kept,1), P_all(kept,2), P_all(kept,3), 2, [0.2 0.2 0.2], 'filled');
    title(sprintf('Clean output (%d pts), front', sum(kept))); fmt_axes(lim, [0 0]);

    nexttile; scatter3(P_all(kept,1), P_all(kept,2), P_all(kept,3), 2, P_all(kept,3), 'filled');
    colormap(gca, parula); title('Clean output, oblique (colour = Z)'); fmt_axes(lim, [-35 20]);

    exportgraphics(f, fpath, 'Resolution', 150);
    close(f);
    fprintf('Saved -> %s\n', fpath);
end

function fmt_axes(lim, vw)
    axis equal; grid on; box on; view(vw);
    xlim(lim(:,1)'); ylim(lim(:,2)'); zlim(lim(:,3)');
    set(gca, 'Color', 'w', 'XColor', 'k', 'YColor', 'k', 'ZColor', 'k');
    set(get(gca, 'Title'), 'Color', 'k');
    xlabel('X local (m)'); ylabel('Y local (m)'); zlabel('Z local (m)');
end

function fpath = newest_cloud_in_folder(folder, exts, skip_prefix, skip_words)
% Pick the most recently modified point-cloud file in a watched folder.
% v5.2: skip by name PREFIX (pipeline outputs, '~$' lock files, hidden files)
% or by WHOLE WORD (summary / ground_truth / log), not by substring, and
% print every skipped candidate with the reason.
    if ~isfolder(folder)
        mkdir(folder);
        error('S1_LoadClean: created empty input folder. Drop a Pix4D export in it and rerun:\n  %s', folder);
    end
    d = dir(folder);  d = d(~[d.isdir]);
    keep = false(numel(d), 1);
    words = strjoin(regexptranslate('escape', lower(skip_words)), '|');
    for i = 1:numel(d)
        nm_full = d(i).name;
        [~, nm, ex] = fileparts(nm_full);
        if ~any(strcmpi(ex, exts)), continue; end
        why = '';
        hit = find(cellfun(@(p) startsWith(lower(nm_full), lower(p)), skip_prefix), 1);
        if ~isempty(hit)
            why = sprintf('name starts with "%s"', skip_prefix{hit});
        else
            w = regexp(lower(nm), ['(^|[_\-\s.])(' words ')($|[_\-\s.])'], 'tokens', 'once');
            if ~isempty(w), why = sprintf('name contains the word "%s"', w{2}); end
        end
        if isempty(why)
            keep(i) = true;
        else
            fprintf('  skipped %s  (%s)\n', nm_full, why);
        end
    end
    d = d(keep);
    if isempty(d)
        error('S1_LoadClean: no point-cloud file (%s) found in:\n  %s', strjoin(exts, ' '), folder);
    end
    [~, order] = sort([d.datenum], 'descend');
    d = d(order);
    fpath = fullfile(folder, d(1).name);
    if numel(d) > 1
        fprintf('  %d clouds in input folder - using the newest:\n', numel(d));
        for i = 1:numel(d)
            fprintf('    %s  %s  (%.1f MB)%s\n', datestr(d(i).datenum, 'yyyy-mm-dd HH:MM'), ...
                    d(i).name, d(i).bytes / 1e6, ternary_str(i == 1, '   <-- selected', ''));
        end
    else
        fprintf('  Input folder: using %s\n', d(1).name);
    end
end

function s = ternary_str(tf, a, b)
    if tf, s = a; else, s = b; end
end

function s = yesno(tf)
    if tf, s = 'yes'; else, s = 'no'; end
end
