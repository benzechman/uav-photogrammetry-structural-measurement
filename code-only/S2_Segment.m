clc; close all;
if exist('PIPELINE_S1_FILE', 'var'),    s1_override    = PIPELINE_S1_FILE;    else, s1_override    = ''; end
if exist('PIPELINE_OUTPUT_DIR', 'var'), out_override   = PIPELINE_OUTPUT_DIR; else, out_override   = ''; end
if exist('PIPELINE_PARAMS', 'var'),     param_override = PIPELINE_PARAMS;     else, param_override = struct(); end
clearvars -except s1_override out_override param_override
t_start = tic;
SCRIPT_VERSION = '5.2';
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir), script_dir = pwd; end
INPUT_MODE = 'folder';
S1_FILE    = fullfile(script_dir, 'outputs', 'greenway_truss_footbridge_V3_MODERATE', 'S1_clean.mat');
OUTPUT_DIR = '';
NOISE_K         = 20;
NOISE_SUBSAMPLE = 3000;
GROUND_METHOD   = 'csf';
CSF_GR_SGRID    = 3.0;
CSF_RIGIDNESS   = 3;
CSF_TIME_STEP   = 0.65;
CSF_MAX_ITER    = 500;
CSF_SLOPE_POST  = false;
CSF_IHV         = 'median';
CSF_HCC_SGRID   = 3.0;
CSF_HCC_KSIGMA  = 3.0;
CSF_MEDIAN_SNAP = true;
CSF_MAX_NODES   = 1e6;
RANSAC_ITERS       = 500;
RANSAC_SUBSAMPLE   = 20000;
RANSAC_NZ_MIN      = cosd(10);
RANSAC_LOW_FRAC    = 0.20;
RANSAC_OVERLAP_MAX = 0.02;
GROUND_MIN_OUTSIDE_PTS  = 20;
GROUND_MIN_OUTSIDE_FRAC = 0.001;
GROUND_GUARD_NOISE_SGRID = 1;
GROUND_MIN_CELLS        = 10;
GROUND_NZ_MIN = 0.90;
GROUND_GATE_ENABLED = true;
GROUND_S_MAX        = 0.07;
GROUND_HAG_TRIM_KSIGMA = 5.0;
GROUND_HAG_TRIM_FLOOR_SGRID = 2;
GATE_ENABLED = true;
GATE_S_MAX   = 0.42;
CLUSTER_C          = 2.5;
MIN_CLUSTER_FLOOR  = 20;
MEMBER_LENGTH_M    = 0.5;
MEMBER_MIN_WIDTH_M = 0.12;
MEMBER_HALF_DEPTH_M = 0.15;
SPLIT_ENABLED   = true;
SPLIT_MAX_DEPTH = 3;
SPLIT_STOP_COPL = 0.95;
MERGE_GAP_FACTOR  = 2;
MERGE_INBAND_FRAC = 0.85;
FEATURE_R_SMALL_M     = 0.10;
FEATURE_R_MID_M       = 0.40;
FEATURE_R_LARGE_M     = 0.80;
FEATURE_R_FLOOR_SGRID = 3;
FEATURE_R_LARGE_CAP_M = 1.0;
FEATURE_SUBSAMPLE     = 3000;
HAG_GROUND_FACTOR = 1.0;
VER_GROUND_MAX    = 0.30;
HAG_ABOVE_M       = 1.0;
VOL_MIN_FRAC      = 0.15;
VER_IQR_MAX       = 0.50;
S_MID_MAX         = 0.32;
S_MID_MAX_FLAGGED = 0.25;
S_LARGE_PT        = 0.15;
S_LARGE_FRAC_MAX  = 0.50;
COPL_ENABLED      = true;
COPL_MIN          = 0.85;
SLAB_RATIO_MAX    = 0.30;
BAR_RATIO_MAX     = 0.30;
SPARSE_N_MULT     = 3;
SPARSE_VOL_FRAC   = 0.08;
REATTACH_FRAG_GAP_FACTOR  = 2;
REATTACH_FRAG_INBAND_FRAC = 0.85;
FRAG_SPARSE_NN_MULT       = 2.5;
REATTACH_POINT_GAP_FACTOR = 1.2;
REATTACH_MAX_ITER         = 6;
REATTACH_CONTACT_STEPS    = 2;
REATTACH_S_MAX            = 0.60;
RECLAIM_BBOX_HCC = 2;
RECLAIM_MAX_ITER = 4;
RECLAIM_NZ_MAX   = 0.5;
FLYER_RESID_ENABLED = true;
FLYER_K             = 12;
FLYER_KSIGMA        = 3.5;
FLYER_MIN_SGRID     = 1.25;
FLYER_PASSES        = 2;
FLYER_ISO_R_SGRID   = 2;
FLYER_ISO_MIN_NB    = 4;
FLYER_ISO_R2_SGRID  = 3.5;
FLYER_ISO_MIN_NB2   = 12;
SAVE_FIGURE = true;
for fn = fieldnames(param_override)'
    if ~exist(fn{1}, 'var'), error('S2_Segment: unknown parameter override "%s".', fn{1}); end
    eval([fn{1} ' = param_override.(fn{1});']);
    fprintf('Override: %s = %s\n', fn{1}, mat2str(param_override.(fn{1})));
end
if ~isempty(s1_override)
    S1_FILE = char(s1_override);
elseif strcmpi(INPUT_MODE, 'folder')
    S1_FILE = newest_s1_file(fullfile(script_dir, 'outputs'));
end
if ~isfile(S1_FILE), error('S2_Segment: S1 file not found:\n  %s', S1_FILE); end
if ~isempty(out_override), OUTPUT_DIR = char(out_override); end
if isempty(OUTPUT_DIR), OUTPUT_DIR = fileparts(S1_FILE); end
if ~isfolder(OUTPUT_DIR), mkdir(OUTPUT_DIR); end
if CSF_SLOPE_POST
    error('S2_Segment: CSF_SLOPE_POST must be false (steep-slope post-processing is the documented bridge failure).');
end
if ~any(strcmpi(GROUND_METHOD, {'csf', 'ransac'}))
    error('S2_Segment: GROUND_METHOD must be ''csf'' or ''ransac''.');
end
fprintf('=== S2 SEGMENT  (v%s) ===\n', SCRIPT_VERSION);
fprintf('Input : %s\nOutput: %s\n', S1_FILE, OUTPUT_DIR);
S1 = load(S1_FILE);
for req = {'pts_clean', 'spacing'}
    if ~isfield(S1, req{1}), error('S2_Segment: S1 file has no variable "%s".', req{1}); end
end
P = double(S1.pts_clean);
n = size(P, 1);
if n < 3 || size(P, 2) ~= 3, error('S2_Segment: pts_clean must be n x 3 with n >= 3.'); end
spacing = S1.spacing;
s_grid  = spacing.s_grid;
rho     = spacing.rho;
if isfield(spacing, 's_nn'), s_nn = spacing.s_nn; else, s_nn = 0.5 * s_grid; end
if isfield(S1, 'meta') && isfield(S1.meta, 'dataset'), dataset_name = S1.meta.dataset;
else, [~, dataset_name] = fileparts(fileparts(S1_FILE)); end
fprintf('Points: %d   s_grid = %.4f m   rho = %.0f pts/m^2   dataset %s\n', n, s_grid, rho, dataset_name);
r_cluster       = CLUSTER_C * s_grid;
min_cluster_pts = max(MIN_CLUSTER_FLOOR, round(0.5 * rho * MEMBER_LENGTH_M * MEMBER_MIN_WIDTH_M));
r_small = max(FEATURE_R_SMALL_M, FEATURE_R_FLOOR_SGRID * s_grid);
r_mid   = max(FEATURE_R_MID_M,   FEATURE_R_FLOOR_SGRID * s_grid);
r_large = min(max(FEATURE_R_LARGE_M, FEATURE_R_FLOOR_SGRID * s_grid), FEATURE_R_LARGE_CAP_M);
radii   = struct('small', r_small, 'mid', r_mid, 'large', r_large);
fprintf('Scales: r_cluster %.3f m (%.1f s_grid) | min cluster %d pts | r_small/mid/large %.3f / %.3f / %.3f m (%.1f / %.1f / %.1f s_grid)\n', ...
        r_cluster, CLUSTER_C, min_cluster_pts, r_small, r_mid, r_large, r_small / s_grid, r_mid / s_grid, r_large / s_grid);
label = -ones(n, 1);
log_rows = {};
fprintf('\n[ G1 NOISE ]\n');
noise_sigma = estimate_noise_sigma(P, NOISE_K, NOISE_SUBSAMPLE, s_grid);
band_noise  = max(3 * noise_sigma, 2 * s_grid);
slab_cfg = struct('half_depth', MEMBER_HALF_DEPTH_M, 'noise', band_noise, 'bin', s_grid, 'min_pts', min_cluster_pts);
fprintf('  noise_sigma = %.4f m (%.2f s_grid)   k = %d, %d query points\n', noise_sigma, noise_sigma / s_grid, NOISE_K, min(n, NOISE_SUBSAMPLE));
fprintf('  slab band   = min(%.2f m, p90|d|) + %.3f m   (half depth %.1f s_grid; noise term %.1f s_grid)\n', ...
        MEMBER_HALF_DEPTH_M, band_noise, MEMBER_HALF_DEPTH_M / s_grid, band_noise / s_grid);
log_rows = log_step(log_rows, 'G1 noise sigma', n, min(n, NOISE_SUBSAMPLE), label, ...
    sprintf('sigma = %.4f m (%.2f s_grid), k = %d', noise_sigma, noise_sigma / s_grid, NOISE_K));
fprintf('\n[ G2 GROUND CANDIDATES: %s ]\n', upper(GROUND_METHOD));
h_cc = max(CSF_HCC_SGRID * s_grid, CSF_HCC_KSIGMA * noise_sigma);
GR   = CSF_GR_SGRID * s_grid;
if strcmpi(GROUND_METHOD, 'csf')
    csf_cfg = struct('RI', CSF_RIGIDNESS, 'dT', CSF_TIME_STEP, 'max_iter', CSF_MAX_ITER, 'ihv', CSF_IHV, ...
                     'snap', CSF_MEDIAN_SNAP, 'max_nodes', CSF_MAX_NODES);
    [cand, hag, cloth] = csf_ground(P, GR, h_cc, csf_cfg);
    method_detail = sprintf('CSF RI=%d dT=%.2f ST=off IHV=%s, GR=%.3f m (%.1f s_grid), h_cc=%.3f m (%.1f s_grid), %d iterations, %d/%d nodes frozen', ...
        CSF_RIGIDNESS, CSF_TIME_STEP, CSF_IHV, cloth.GR, cloth.GR / s_grid, h_cc, h_cc / s_grid, cloth.iterations, cloth.n_frozen, cloth.n_nodes);
else
    ransac_cfg = struct('iters', RANSAC_ITERS, 'subsample', RANSAC_SUBSAMPLE, 'nz_min', RANSAC_NZ_MIN, ...
                        'low_frac', RANSAC_LOW_FRAC, 'overlap_max', RANSAC_OVERLAP_MAX);
    [cand, hag, cloth] = ransac_ground(P, GR, h_cc, r_cluster, slab_cfg, ransac_cfg);
    method_detail = sprintf('gated RANSAC: %s, tol h_cc=%.3f m (%.1f s_grid), overlap %.3f', cloth.status, h_cc, h_cc / s_grid, cloth.overlap);
end
fprintf('  %s\n  candidates |hag| < h_cc: %d of %d (%.1f%%)\n', method_detail, sum(cand), n, 100 * sum(cand) / n);
log_rows = log_step(log_rows, 'G2 ground candidates', n, sum(cand), label, method_detail);
fprintf('\n[ G3 AREAL-GROUND GUARD ]\n');
min_outside = max(GROUND_MIN_OUTSIDE_PTS, round(GROUND_MIN_OUTSIDE_FRAC * n));
guard_noise = max(3 * noise_sigma, GROUND_GUARD_NOISE_SGRID * s_grid);
[ground_detected, guard] = areal_ground_guard(P, cand, r_cluster, cloth.GR, slab_cfg, guard_noise, min_outside, GROUND_MIN_CELLS);
fprintf('  candidates %d | beyond the main object''s thickness (%.3f m + %.3f m noise): %d pts (need >= %d) in %d cells (need >= %d) | footprint axis ratio %.3f, coverage %.2f\n', ...
        guard.n_candidates, guard.main_thickness, guard_noise, guard.n_outside_slab, min_outside, guard.n_cells_outside, GROUND_MIN_CELLS, guard.xy_axis_ratio, guard.footprint_coverage);
if ground_detected
    fprintf('  ground DETECTED: %s\n', guard.reason);
else
    fprintf('  NO GROUND DETECTED: %s\n  -> nothing labelled ground, hag = NaN\n', guard.reason);
    cand(:) = false;  hag(:) = NaN;
end
log_rows = log_step(log_rows, 'G3 areal-ground guard', guard.n_candidates, sum(cand), label, ...
    sprintf('outside slab %d pts / %d cells (need %d / %d): %s', guard.n_outside_slab, guard.n_cells_outside, min_outside, GROUND_MIN_CELLS, guard.reason));
fprintf('\n[ G4 GROUND CONSOLIDATION ]\n');
[is_ground, n_moved, cons] = consolidate_ground(P, cand, r_cluster, min_outside, GROUND_NZ_MIN);
label(is_ground) = 0;
fprintf('  %d candidate components at %.3f m: %d kept as ground (%d pts), %d pts of detached low blobs sent to clustering\n', ...
        cons.n_components, r_cluster, cons.n_kept, sum(is_ground), n_moved);
log_rows = log_step(log_rows, 'G4 ground consolidation', sum(cand), sum(is_ground), label, ...
    sprintf('%d components, %d kept (largest + flat |n_z|>=%.2f with >= %d pts), %d pts moved to clustering', cons.n_components, cons.n_kept, GROUND_NZ_MIN, min_outside, n_moved));
fprintf('\n[ G5 GROUND SCATTERING GATE ]\n');
g_idx = find(label == 0);  n_ground_gated = 0;  n_hag_trim = 0;
if GROUND_GATE_ENABLED && ~isempty(g_idx)
    Fg = local_features(P(g_idx, :), (1:numel(g_idx))', r_mid);
    scattered = Fg(:, 4) > GROUND_S_MAX;
    high = false(size(scattered));
    if GROUND_HAG_TRIM_KSIGMA > 0
        rel = local_rel_height(P(g_idx, :), r_small);
        trim_thr = max(GROUND_HAG_TRIM_KSIGMA * noise_sigma, GROUND_HAG_TRIM_FLOOR_SGRID * s_grid);
        high = rel > trim_thr;
        n_hag_trim = sum(high & ~scattered);
    end
    gate_out = scattered | high;
    label(g_idx(gate_out)) = -1;  n_ground_gated = sum(gate_out);
end
fprintf('  S(r_mid = %.3f m) within the ground set > %.2f, or > max(%.1f sigma, %g s_grid) = %.3f m above the local ground sheet: %d of %d ground points sent to the object stage (%d by height alone)\n', ...
        r_mid, GROUND_S_MAX, GROUND_HAG_TRIM_KSIGMA, GROUND_HAG_TRIM_FLOOR_SGRID, max(GROUND_HAG_TRIM_KSIGMA * noise_sigma, GROUND_HAG_TRIM_FLOOR_SGRID * s_grid), n_ground_gated, numel(g_idx), n_hag_trim);
log_rows = log_step(log_rows, 'G5 ground scattering gate', numel(g_idx), numel(g_idx) - n_ground_gated, label, ...
    sprintf('S(r_mid=%.3f m, %.1f s_grid) on the ground set > %.2f, or > %.1f sigma above the local ground median: %d points -> object stage (%d by height; enabled=%d)', ...
            r_mid, r_mid / s_grid, GROUND_S_MAX, GROUND_HAG_TRIM_KSIGMA, n_ground_gated, n_hag_trim, GROUND_GATE_ENABLED));
fprintf('\n[ O1 SCATTERING GATE ]\n');
work = find(label < 0);
if GATE_ENABLED && ~isempty(work)
    Fw = local_features(P(work, :), (1:numel(work))', r_mid);
    S_point = Fw(:, 4);
    is_gated = S_point > GATE_S_MAX;
    gated = work(is_gated);  kept = work(~is_gated);
    S_gated = S_point(is_gated);
else
    gated = zeros(0, 1);  kept = work;  S_gated = zeros(0, 1);
end
fprintf('  S = lambda3/lambda1 at r_mid = %.3f m (%.1f s_grid) > %.2f: %d of %d points held back for re-attachment\n', ...
        r_mid, r_mid / s_grid, GATE_S_MAX, numel(gated), numel(work));
log_rows = log_step(log_rows, 'O1 scattering gate', numel(work), numel(kept), label, ...
    sprintf('S(r_mid=%.3f m, %.1f s_grid) > %.2f: %d points gated (enabled=%d)', r_mid, r_mid / s_grid, GATE_S_MAX, numel(gated), GATE_ENABLED));
fprintf('\n[ O2 CONNECTED COMPONENTS ]\n');
parts = components_as_lists(P, kept, r_cluster);
queue = {};  frag = {};
for j = 1:numel(parts)
    if numel(parts{j}) >= min_cluster_pts
        queue{end+1} = struct('idx', parts{j}, 'depth', 0, 'origin', sprintf('component %d', j));
    else
        frag{end+1} = parts{j};
    end
end
n_in_queue = sum(cellfun(@(q) numel(q.idx), queue));
fprintf('  %d components at %.3f m (%.1f s_grid): %d with >= %d pts (%d pts), %d fragments (%d pts)\n', ...
        numel(parts), r_cluster, CLUSTER_C, numel(queue), min_cluster_pts, n_in_queue, numel(frag), sum(cellfun(@numel, frag)));
log_rows = log_step(log_rows, 'O2 connected components', numel(kept), n_in_queue, label, ...
    sprintf('%d components at %.3f m (%.1f s_grid); %d >= %d pts, %d fragments (%d pts)', numel(parts), r_cluster, CLUSTER_C, numel(queue), min_cluster_pts, numel(frag), sum(cellfun(@numel, frag))));
fprintf('\n[ O3 SLAB SPLIT ]\n');
n_frag_before = numel(frag);
[C, frag, n_splits] = slab_split(P, queue, frag, slab_cfg, r_cluster, SPLIT_ENABLED, SPLIT_MAX_DEPTH, SPLIT_STOP_COPL);
fprintf('  %d splits (coplanarity < %.2f, depth <= %d): %d clusters, %d new fragments\n', n_splits, SPLIT_STOP_COPL, SPLIT_MAX_DEPTH, numel(C), numel(frag) - n_frag_before);
log_rows = log_step(log_rows, 'O3 slab split', numel(queue), numel(C), label, ...
    sprintf('%d splits at coplanarity < %.2f, max depth %d; clusters %d -> %d, +%d fragments', n_splits, SPLIT_STOP_COPL, SPLIT_MAX_DEPTH, numel(queue), numel(C), numel(frag) - n_frag_before));
fprintf('\n[ O4 RE-ATTACHMENT ]\n');
planar_k = reshape(find(arrayfun(@(c) c.slab.ok && c.slab.copl >= COPL_MIN, C)), 1, []);
n_reattached = zeros(numel(C), 1);
S_of = nan(n, 1);  S_of(gated) = S_gated;
pool = gated;
n_attachable = numel(pool);
for k = planar_k
    if isempty(pool), break; end
    got1 = attach_connected(P, pool, C(k), REATTACH_POINT_GAP_FACTOR * r_cluster, REATTACH_CONTACT_STEPS, REATTACH_POINT_GAP_FACTOR * r_cluster);
    C(k).idx = [C(k).idx; got1];  n_reattached(k) = n_reattached(k) + numel(got1);
    pool = setdiff(pool, got1, 'stable');
    low = pool(S_of(pool) <= REATTACH_S_MAX);
    got2 = attach_connected(P, low, C(k), REATTACH_POINT_GAP_FACTOR * r_cluster, max(REATTACH_MAX_ITER - REATTACH_CONTACT_STEPS, 0), REATTACH_POINT_GAP_FACTOR * r_cluster);
    C(k).idx = [C(k).idx; got2];  n_reattached(k) = n_reattached(k) + numel(got2);
    pool = setdiff(pool, got2, 'stable');
end
gated_excl = zeros(0, 1);
n_pt_re = n_attachable - numel(pool);
frag_sparse = false(numel(frag), 1);
for f = 1:numel(frag)
    frag_sparse(f) = numel(frag{f}) < 3 || median_nn(P(frag{f}, :)) > FRAG_SPARSE_NN_MULT * s_nn;
end
frag_target = zeros(numel(frag), 1);
frag_pts = zeros(0, 1);  frag_id = zeros(0, 1);
if ~isempty(frag), frag_pts = vertcat(frag{:});  frag_id = reshape(repelem((1:numel(frag))', cellfun(@numel, frag)), [], 1); end
for k = planar_k
    open = frag_target(frag_id) == 0;
    if ~any(open), break; end
    [near, inb] = near_and_inband(P, frag_pts(open), C(k), REATTACH_FRAG_GAP_FACTOR * r_cluster);
    frac_in  = accumarray(frag_id(open), double(inb),  [numel(frag) 1], @mean, 0);
    any_near = accumarray(frag_id(open), double(near), [numel(frag) 1], @max,  0);
    for f = find(frac_in >= REATTACH_FRAG_INBAND_FRAC & any_near > 0 & frag_target == 0 & ~frag_sparse)'
        C(k).idx = [C(k).idx; frag{f}];  n_reattached(k) = n_reattached(k) + numel(frag{f});  frag_target(f) = k;
    end
end
n_frag_re = sum(frag_target > 0);
for k = find(n_reattached > 0)', C(k).slab = fit_slab(P(C(k).idx, :), slab_cfg); end
fprintf('  gated points: %d of %d rejoined a planar cluster (within %.3f m and inside its band; chains only through S <= %.2f); %d left over\n', ...
        n_pt_re, numel(gated), REATTACH_POINT_GAP_FACTOR * r_cluster, REATTACH_S_MAX, numel(pool));
fprintf('  fragments   : %d of %d rejoined (within %.3f m, >= %.0f%% in band); %d sparse/isolated (NN > %.1f s_nn) stay fragments; %d left over (%d pts)\n', ...
        n_frag_re, numel(frag), REATTACH_FRAG_GAP_FACTOR * r_cluster, 100 * REATTACH_FRAG_INBAND_FRAC, sum(frag_sparse), FRAG_SPARSE_NN_MULT, ...
        sum(frag_target == 0 & ~frag_sparse), sum(cellfun(@numel, frag(frag_target == 0 & ~frag_sparse))));
log_rows = log_step(log_rows, 'O4 re-attachment', numel(gated) + numel(frag_pts), n_pt_re + sum(cellfun(@numel, frag(frag_target > 0))), label, ...
    sprintf('%d/%d gated points (connected at %.3f m = %.0f s_grid, <= %d growth steps, chains only through S <= %.2f) and %d/%d fragments (gap %.3f m, >= %.0f%% in band, dense; %d sparse excluded) rejoined planar clusters (coplanarity >= %.2f)', ...
            n_pt_re, numel(gated), REATTACH_POINT_GAP_FACTOR * r_cluster, REATTACH_POINT_GAP_FACTOR * CLUSTER_C, REATTACH_MAX_ITER, REATTACH_S_MAX, ...
            n_frag_re, numel(frag), REATTACH_FRAG_GAP_FACTOR * r_cluster, 100 * REATTACH_FRAG_INBAND_FRAC, sum(frag_sparse), COPL_MIN));
fprintf('\n[ O5 COPLANAR MERGE ]\n');
n_before_merge = numel(C);
[C, n_merges, merged_into] = merge_coplanar(P, C, slab_cfg, MERGE_GAP_FACTOR * r_cluster, MERGE_INBAND_FRAC, n_reattached);
n_reattached = arrayfun(@(c) c.n_reattached, C);
frag_target(frag_target > 0) = merged_into(frag_target(frag_target > 0));
fprintf('  %d merges (gap <= %.3f m = %.0f s_grid, in-band >= %.2f): %d -> %d clusters\n', ...
        n_merges, MERGE_GAP_FACTOR * r_cluster, MERGE_GAP_FACTOR * CLUSTER_C, MERGE_INBAND_FRAC, n_before_merge, numel(C));
log_rows = log_step(log_rows, 'O5 coplanar merge', n_before_merge, numel(C), label, ...
    sprintf('%d merges: gap <= %.3f m (%.0f s_grid), >= %.0f%% of the smaller piece inside the larger piece''s slab band', n_merges, MERGE_GAP_FACTOR * r_cluster, MERGE_GAP_FACTOR * CLUSTER_C, 100 * MERGE_INBAND_FRAC));
fprintf('\n[ O6 SHAPE RULES ]  (Tang ReliefF order: hag > density > verticality > scattering > coplanarity)\n');
K = numel(C);
rule_cfg = struct('h_cc', h_cc, 'vol_plane', 0.75 * rho / r_large, 'min_cluster_pts', min_cluster_pts, ...
    'HAG_GROUND_FACTOR', HAG_GROUND_FACTOR, 'VER_GROUND_MAX', VER_GROUND_MAX, 'VOL_MIN_FRAC', VOL_MIN_FRAC, ...
    'VER_IQR_MAX', VER_IQR_MAX, 'S_MID_MAX', S_MID_MAX, 'S_MID_MAX_FLAGGED', S_MID_MAX_FLAGGED, ...
    'S_LARGE_FRAC_MAX', S_LARGE_FRAC_MAX, 'COPL_ENABLED', COPL_ENABLED, 'COPL_MIN', COPL_MIN, ...
    'SLAB_RATIO_MAX', SLAB_RATIO_MAX, 'BAR_RATIO_MAX', BAR_RATIO_MAX, 'GROUND_S_MAX', GROUND_S_MAX, ...
    'SPARSE_N_MULT', SPARSE_N_MULT, 'SPARSE_VOL_FRAC', SPARSE_VOL_FRAC);
decision = ones(K, 1);  reason = repmat({''}, K, 1);  flags = repmat({''}, K, 1);
feat = repmat(empty_features(), K, 1);
for k = 1:K
    feat(k) = cluster_features(P, C(k).idx, hag, C(k).slab, radii, FEATURE_SUBSAMPLE, k, S_LARGE_PT);
    [decision(k), reason{k}, flags{k}] = shape_rules(feat(k), rule_cfg, ground_detected);
end
main = find(decision == 1, 1);
for k = 1:K
    if decision(k) == 1 && k ~= main && isfinite(feat(k).hag_min) && feat(k).hag_min > feat(main).hag_max + HAG_ABOVE_M
        decision(k) = 2;  reason{k} = 'hag_above';
    end
end
cand_of_point = zeros(n, 1);
for k = 1:K
    label(C(k).idx) = decision(k);  cand_of_point(C(k).idx) = k;
    fprintf('  cand %2d  %6d pts  %-9s %-14s S_mid %.2f  S_lrg>%.2f %.2f  Ver %.2f (IQR %.2f)  Vol %4.0f  copl %.2f  slab %.2f  bar %.2f  |nz| %.2f  hag %s  ext [%.2f %.2f %.2f]  flags [%s]\n', ...
        k, numel(C(k).idx), label_name(decision(k)), reason{k}, feat(k).scattering_med, S_LARGE_PT, feat(k).scattering_large_frac, ...
        feat(k).verticality_med, feat(k).verticality_iqr, feat(k).vol_density_med, feat(k).coplanarity_frac, feat(k).slab_ratio, ...
        feat(k).bar_ratio, feat(k).plane_nz, num2str(feat(k).hag_median, '%.2f'), feat(k).extent, flags{k});
end
label(pool) = 2;
label(gated_excl) = 2;
for f = find(frag_target == 0 & ~frag_sparse)', label(frag{f}) = 3; end
for f = find(frag_sparse)',                     label(frag{f}) = 3; end
struct_k = reshape(find(decision == 1), 1, []);
n_in_clusters = sum(arrayfun(@(c) numel(c.idx), C));
log_rows = log_step(log_rows, 'O6 shape rules', n_in_clusters, sum(label == 1), label, ...
    sprintf('%d clusters: %d structure, %d clutter, %d residual ground; %d gated points -> clutter, %d fragments (%d pts) stay fragments; S_mid <= %.2f (%.2f flagged), S_large frac <= %.2f, copl >= %.2f, slab ratio <= %.2f', ...
            K, sum(decision == 1), sum(decision == 2), sum(decision == 0), numel(pool), sum(frag_target == 0), sum(label == 3), S_MID_MAX, S_MID_MAX_FLAGGED, S_LARGE_FRAC_MAX, COPL_MIN, SLAB_RATIO_MAX));
fprintf('\n[ O7 GROUND-LEAK RECLAIM ]\n');
n_ground_before = sum(label == 0);
n_reclaimed = zeros(K, 1);
for k = struct_k
    if feat(k).coplanarity_frac < COPL_MIN, continue; end
    if ~(C(k).slab.nz <= RECLAIM_NZ_MAX), continue; end
    g = find(label == 0);
    if isempty(g), break; end
    got = attach_connected(P, g, C(k), r_cluster, RECLAIM_MAX_ITER, RECLAIM_BBOX_HCC * h_cc);
    C(k).idx = [C(k).idx; got];  label(got) = 1;  cand_of_point(got) = k;  n_reclaimed(k) = numel(got);
end
fprintf('  %d ground points inside a structure slab (coplanar, |n_z| <= %.2f), within %.3f m of its box and adjacent at %.3f m reclaimed (ground %d -> %d)\n', ...
        sum(n_reclaimed), RECLAIM_NZ_MAX, RECLAIM_BBOX_HCC * h_cc, r_cluster, n_ground_before, sum(label == 0));
log_rows = log_step(log_rows, 'O7 ground-leak reclaim', n_ground_before, sum(n_reclaimed), label, ...
    sprintf('%d ground points reclaimed: within %.0f x h_cc = %.3f m of a structure box (coplanarity >= %.2f, |n_z| <= %.2f), inside its slab band, connected at %.3f m (<= %d growth steps)', ...
            sum(n_reclaimed), RECLAIM_BBOX_HCC, RECLAIM_BBOX_HCC * h_cc, COPL_MIN, RECLAIM_NZ_MAX, r_cluster, RECLAIM_MAX_ITER));
fprintf('\n[ O8 OFF-SURFACE POINTS ]\n');
n_off = zeros(K, 1);
flyer_thr = max(FLYER_KSIGMA * noise_sigma, FLYER_MIN_SGRID * s_grid);
if FLYER_RESID_ENABLED
    for pass = 1:FLYER_PASSES
        n_pass = 0;
        for k = struct_k
            off = off_surface_points(P, C(k).idx, FLYER_K, flyer_thr, s_grid);
            n_off(k) = n_off(k) + sum(off);  n_pass = n_pass + sum(off);
            label(C(k).idx(off)) = 2;  C(k).idx = C(k).idx(~off);
        end
        if n_pass == 0, break; end
    end
    r_iso = FLYER_ISO_R_SGRID * s_grid;  r_iso2 = FLYER_ISO_R2_SGRID * s_grid;
    for k = struct_k
        cnt = count_within(P(C(k).idx, :), r_iso);
        iso = cnt < FLYER_ISO_MIN_NB;
        if any(iso)
            cnt2 = count_within(P(C(k).idx, :), r_iso2);
            iso = iso & cnt2 < FLYER_ISO_MIN_NB2;
        end
        n_off(k) = n_off(k) + sum(iso);  label(C(k).idx(iso)) = 2;  C(k).idx = C(k).idx(~iso);
    end
end
fprintf('  |residual to k=%d local plane| > %.3f m (%.1f s_grid), %d passes, then isolation (< %d nbrs in %.3f m AND < %d in %.3f m): %d points -> clutter (enabled=%d)\n', ...
        FLYER_K, flyer_thr, flyer_thr / s_grid, FLYER_PASSES, FLYER_ISO_MIN_NB, FLYER_ISO_R_SGRID * s_grid, FLYER_ISO_MIN_NB2, FLYER_ISO_R2_SGRID * s_grid, sum(n_off), FLYER_RESID_ENABLED);
log_rows = log_step(log_rows, 'O8 off-surface points', sum(label == 1) + sum(n_off), sum(n_off), label, ...
    sprintf('k=%d plane residual > max(%g sigma, %g s_grid) = %.3f m, %d passes: %d structure points -> clutter (enabled=%d)', FLYER_K, FLYER_KSIGMA, FLYER_MIN_SGRID, flyer_thr, FLYER_PASSES, sum(n_off), FLYER_RESID_ENABLED));
if any(label < 0), error('S2_Segment: %d points left unlabelled (internal error).', sum(label < 0)); end
sizes = arrayfun(@(c) numel(c.idx), C);
[~, order] = sort(sizes(struct_k), 'descend');
final_id = zeros(K, 1);  final_id(struct_k(order)) = 1:numel(struct_k);
cluster_id = zeros(n, 1);
for k = struct_k, cluster_id(C(k).idx) = final_id(k); end
n_struct_clusters = numel(struct_k);
label_out = uint8(label);
log_rows = log_step(log_rows, 'FINAL', n, n, label, sprintf('%d structure clusters; ground_detected=%d', n_struct_clusters, ground_detected));
cluster_table = build_cluster_table(P, C, feat, decision, reason, flags, final_id, n_reattached, n_reclaimed, n_off, ...
                                    frag, frag_target, frag_sparse, hag, slab_cfg, S_LARGE_PT);
label_log = cell2table(log_rows, 'VariableNames', {'step', 'n_in', 'n_out', 'n_ground', 'n_structure', 'n_clutter', 'n_fragment', 'n_pending', 'detail'});
fprintf('\n--- S2 LABEL LOG ---\n');
disp(label_log(:, 1:8));
fprintf('  Final: ground %d | structure %d in %d clusters | clutter %d | fragment %d   (n = %d)\n', ...
        sum(label == 0), sum(label == 1), n_struct_clusters, sum(label == 2), sum(label == 3), n);
ground = struct('method', lower(GROUND_METHOD), 'detected', ground_detected, ...
    'GR_m', cloth.GR, 'GR_sgrid', cloth.GR / s_grid, 'h_cc_m', h_cc, 'h_cc_sgrid', h_cc / s_grid, ...
    'rigidness', CSF_RIGIDNESS, 'time_step', CSF_TIME_STEP, 'slope_post', CSF_SLOPE_POST, 'ihv', CSF_IHV, 'median_snap', CSF_MEDIAN_SNAP, ...
    'iterations', cloth.iterations, 'n_candidates', guard.n_candidates, 'n_ground', sum(label == 0), ...
    'n_reclaimed', sum(n_reclaimed), 'n_moved_to_clustering', n_moved, 'n_scattered_to_objects', n_ground_gated, 'guard', guard, ...
    'X', cloth.X, 'Y', cloth.Y, 'Zcloth', cloth.Zcloth, 'Zcloth_raw', cloth.Zcloth_raw);
params = struct('SCRIPT_VERSION', SCRIPT_VERSION, 'INPUT_MODE', INPUT_MODE, ...
    'NOISE_K', NOISE_K, 'NOISE_SUBSAMPLE', NOISE_SUBSAMPLE, ...
    'GROUND_METHOD', GROUND_METHOD, 'CSF_GR_SGRID', CSF_GR_SGRID, 'CSF_RIGIDNESS', CSF_RIGIDNESS, 'CSF_TIME_STEP', CSF_TIME_STEP, ...
    'CSF_MAX_ITER', CSF_MAX_ITER, 'CSF_SLOPE_POST', CSF_SLOPE_POST, 'CSF_IHV', CSF_IHV, 'CSF_HCC_SGRID', CSF_HCC_SGRID, ...
    'CSF_HCC_KSIGMA', CSF_HCC_KSIGMA, 'CSF_MEDIAN_SNAP', CSF_MEDIAN_SNAP, 'CSF_MAX_NODES', CSF_MAX_NODES, ...
    'RANSAC_ITERS', RANSAC_ITERS, 'RANSAC_SUBSAMPLE', RANSAC_SUBSAMPLE, 'RANSAC_NZ_MIN', RANSAC_NZ_MIN, ...
    'RANSAC_LOW_FRAC', RANSAC_LOW_FRAC, 'RANSAC_OVERLAP_MAX', RANSAC_OVERLAP_MAX, ...
    'GROUND_MIN_OUTSIDE_PTS', GROUND_MIN_OUTSIDE_PTS, 'GROUND_MIN_OUTSIDE_FRAC', GROUND_MIN_OUTSIDE_FRAC, ...
    'GROUND_MIN_CELLS', GROUND_MIN_CELLS, 'GROUND_GUARD_NOISE_SGRID', GROUND_GUARD_NOISE_SGRID, 'GROUND_NZ_MIN', GROUND_NZ_MIN, 'GROUND_GATE_ENABLED', GROUND_GATE_ENABLED, 'GROUND_S_MAX', GROUND_S_MAX, 'GROUND_HAG_TRIM_KSIGMA', GROUND_HAG_TRIM_KSIGMA, 'GROUND_HAG_TRIM_FLOOR_SGRID', GROUND_HAG_TRIM_FLOOR_SGRID, ...
    'GATE_ENABLED', GATE_ENABLED, 'GATE_S_MAX', GATE_S_MAX, ...
    'CLUSTER_C', CLUSTER_C, 'MIN_CLUSTER_FLOOR', MIN_CLUSTER_FLOOR, 'MEMBER_LENGTH_M', MEMBER_LENGTH_M, 'MEMBER_MIN_WIDTH_M', MEMBER_MIN_WIDTH_M, ...
    'MEMBER_HALF_DEPTH_M', MEMBER_HALF_DEPTH_M, 'SPLIT_ENABLED', SPLIT_ENABLED, 'SPLIT_MAX_DEPTH', SPLIT_MAX_DEPTH, 'SPLIT_STOP_COPL', SPLIT_STOP_COPL, ...
    'MERGE_GAP_FACTOR', MERGE_GAP_FACTOR, 'MERGE_INBAND_FRAC', MERGE_INBAND_FRAC, ...
    'FEATURE_R_SMALL_M', FEATURE_R_SMALL_M, 'FEATURE_R_MID_M', FEATURE_R_MID_M, 'FEATURE_R_LARGE_M', FEATURE_R_LARGE_M, ...
    'FEATURE_R_FLOOR_SGRID', FEATURE_R_FLOOR_SGRID, 'FEATURE_R_LARGE_CAP_M', FEATURE_R_LARGE_CAP_M, 'FEATURE_SUBSAMPLE', FEATURE_SUBSAMPLE, ...
    'HAG_GROUND_FACTOR', HAG_GROUND_FACTOR, 'VER_GROUND_MAX', VER_GROUND_MAX, 'HAG_ABOVE_M', HAG_ABOVE_M, 'VOL_MIN_FRAC', VOL_MIN_FRAC, ...
    'VER_IQR_MAX', VER_IQR_MAX, 'S_MID_MAX', S_MID_MAX, 'S_MID_MAX_FLAGGED', S_MID_MAX_FLAGGED, 'S_LARGE_PT', S_LARGE_PT, ...
    'S_LARGE_FRAC_MAX', S_LARGE_FRAC_MAX, 'COPL_ENABLED', COPL_ENABLED, 'COPL_MIN', COPL_MIN, 'SLAB_RATIO_MAX', SLAB_RATIO_MAX, 'BAR_RATIO_MAX', BAR_RATIO_MAX, ...
    'SPARSE_N_MULT', SPARSE_N_MULT, 'SPARSE_VOL_FRAC', SPARSE_VOL_FRAC, ...
    'REATTACH_FRAG_GAP_FACTOR', REATTACH_FRAG_GAP_FACTOR, 'REATTACH_FRAG_INBAND_FRAC', REATTACH_FRAG_INBAND_FRAC, 'FRAG_SPARSE_NN_MULT', FRAG_SPARSE_NN_MULT, ...
    'REATTACH_POINT_GAP_FACTOR', REATTACH_POINT_GAP_FACTOR, 'REATTACH_MAX_ITER', REATTACH_MAX_ITER, 'REATTACH_CONTACT_STEPS', REATTACH_CONTACT_STEPS, 'REATTACH_S_MAX', REATTACH_S_MAX, ...
    'RECLAIM_BBOX_HCC', RECLAIM_BBOX_HCC, 'RECLAIM_MAX_ITER', RECLAIM_MAX_ITER, 'RECLAIM_NZ_MAX', RECLAIM_NZ_MAX, ...
    'FLYER_RESID_ENABLED', FLYER_RESID_ENABLED, 'FLYER_K', FLYER_K, 'FLYER_KSIGMA', FLYER_KSIGMA, 'FLYER_MIN_SGRID', FLYER_MIN_SGRID, 'FLYER_PASSES', FLYER_PASSES, ...
    'FLYER_ISO_R_SGRID', FLYER_ISO_R_SGRID, 'FLYER_ISO_MIN_NB', FLYER_ISO_MIN_NB, 'FLYER_ISO_R2_SGRID', FLYER_ISO_R2_SGRID, 'FLYER_ISO_MIN_NB2', FLYER_ISO_MIN_NB2, 'SAVE_FIGURE', SAVE_FIGURE, ...
    'derived', struct('s_grid', s_grid, 'rho', rho, 'noise_sigma', noise_sigma, 'band_noise', band_noise, 'r_cluster', r_cluster, ...
                      'min_cluster_pts', min_cluster_pts, 's_nn', s_nn, 'r_small', r_small, 'r_mid', r_mid, 'r_large', r_large, 'h_cc', h_cc, 'GR', cloth.GR, ...
                      'min_outside', min_outside, 'guard_noise', guard_noise, 'flyer_thr', flyer_thr, 'vol_plane', rule_cfg.vol_plane));
meta = struct('script', 'S2_Segment', 'version', SCRIPT_VERSION, 's1_file', S1_FILE, 'dataset', dataset_name, ...
    'run_date', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')), 'runtime_s', toc(t_start), 'n_points', n, ...
    'ground_detected', ground_detected, 'n_struct_clusters', n_struct_clusters);
label = label_out;
cand_id_of_point = cand_of_point;
save(fullfile(OUTPUT_DIR, 'S2_segments.mat'), 'label', 'cluster_id', 'hag', 'noise_sigma', 'ground_detected', ...
     'cluster_table', 'ground', 'params', 'spacing', 'meta', 'label_log', 'cand_id_of_point');
writetable(label_log, fullfile(OUTPUT_DIR, 'S2_label_log.csv'));
writetable(cluster_table, fullfile(OUTPUT_DIR, 'S2_cluster_table.csv'));
fprintf('\nSaved -> %s\n', fullfile(OUTPUT_DIR, 'S2_segments.mat'));
if SAVE_FIGURE
    save_qa_figure(P, double(label_out), cluster_id, hag, cloth, ground_detected, cluster_table, dataset_name, rule_cfg, ...
                   fullfile(OUTPUT_DIR, 'S2_qa_figure.png'));
end
fprintf('S2 complete in %.1f s. Run S3_SurfacePatches next.\n\n', toc(t_start));

function sigma = estimate_noise_sigma(P, k, n_sub, s_grid)
    n = size(P, 1);
    q = subsample_idx(n, n_sub, 2);
    h = max(choose_cell(P, 6), 1.5 * sqrt(k / pi) * s_grid);
    NB = knn_index(P, q, k, h);
    res = nan(numel(q), 1);
    for i = 1:numel(q)
        nb = NB(i, :);  nb = nb(nb > 0);
        if numel(nb) < 4, continue; end
        [~, V, mu] = sorted_eig(P(nb, :));
        res(i) = (P(q(i), :) - mu) * V(:, 3);
    end
    res = res(isfinite(res));
    if isempty(res), sigma = 0; else, sigma = 1.4826 * median(abs(res - median(res))); end
end

function [cand, hag, cloth] = csf_ground(P, GR, h_cc, cfg)
    n = size(P, 1);
    xmin = min(P(:, 1));  xmax = max(P(:, 1));  ymin = min(P(:, 2));  ymax = max(P(:, 2));
    buf = 2;
    while (floor((xmax - xmin) / GR) + 2 * buf) * (floor((ymax - ymin) / GR) + 2 * buf) > cfg.max_nodes
        GR = GR * 1.5;
    end
    W = floor((xmax - xmin) / GR) + 2 * buf;  H = floor((ymax - ymin) / GR) + 2 * buf;
    x0 = xmin - buf * GR;  y0 = ymin - buf * GR;
    xg = x0 + (0:W - 1) * GR;  yg = y0 + (0:H - 1) * GR;
    zi = -P(:, 3);
    ci = min(max(round((P(:, 1) - x0) / GR) + 1, 1), W);
    ri = min(max(round((P(:, 2) - y0) / GR) + 1, 1), H);
    lin = ri + (ci - 1) * H;
    switch lower(cfg.ihv)
        case 'median', IHV = reshape(accumarray(lin, zi, [H * W, 1], @median, -Inf), H, W);
        case 'min',    IHV = reshape(accumarray(lin, zi, [H * W, 1], @max, -Inf), H, W);
        otherwise,     error('S2_Segment: CSF_IHV must be ''median'' or ''min''.');
    end
    occ = isfinite(IHV);
    IHV = fill_empty_nodes(IHV, occ);
    Z = repmat(max(zi) + 0.05, H, W);  Zold = Z;  mov = true(H, W);
    gstep = -0.2 * cfg.dT^4;
    sm = single_move(cfg.RI);  dm = double_move(cfg.RI);
    RX = relax_prep(H, W);
    iters = 0;  maxDiff = 0;
    for it = 1:cfg.max_iter
        iters = it;
        Znew = Z + (Z - Zold) * (1 - 0.01) + gstep;
        Zold(mov) = Z(mov);  Z(mov) = Znew(mov);
        Z = relax_cloth(Z, mov, RX, sm, dm);
        dd = abs(Z(mov) - Zold(mov));
        if isempty(dd), maxDiff = 0; else, maxDiff = max(dd); end
        hit = mov & (Z < IHV);  Z(hit) = IHV(hit);  mov(hit) = false;
        if maxDiff ~= 0 && maxDiff < 0.005, break; end
        if ~any(mov(:)), break; end
    end
    Zc = -Z;
    hag = P(:, 3) - interp2(xg, yg, Zc, P(:, 1), P(:, 2), 'linear');
    hag(~isfinite(hag)) = Inf;
    cand = abs(hag) < h_cc;
    Zs = Zc;
    if cfg.snap && any(cand)
        m = accumarray(lin(cand), P(cand, 3), [H * W, 1], @median, NaN);
        ok = ~isnan(m);  Zs(ok) = m(ok);
        hag = P(:, 3) - interp2(xg, yg, Zs, P(:, 1), P(:, 2), 'linear');
        hag(~isfinite(hag)) = Inf;
        cand = abs(hag) < h_cc;
    end
    hag(~isfinite(hag)) = NaN;
    [X, Y] = meshgrid(xg, yg);
    cloth = struct('GR', GR, 'X', X, 'Y', Y, 'Zcloth', Zs, 'Zcloth_raw', Zc, 'iterations', iters, ...
                   'max_diff', maxDiff, 'n_nodes', H * W, 'n_frozen', sum(~mov(:)), 'occupied_frac', mean(occ(:)), ...
                   'status', 'csf', 'overlap', NaN);
    if n == 0, cand = false(0, 1); end
end

function f = single_move(RI)
    t = [0 0.3 0.51 0.657 0.7599 0.83193 0.88235 0.91765 0.94235 0.95965 0.97175 0.98023 0.98616 0.99031 0.99322];
    if RI > 14, f = 1; else, f = t(RI + 1); end
end

function f = double_move(RI)
    t = [0 0.3 0.42 0.468 0.4872 0.4949 0.498 0.4992 0.4997 0.4999 0.4999 0.5 0.5 0.5 0.5];
    if RI > 14, f = 0.5; else, f = t(RI + 1); end
end

function off = link_offsets()
    o1 = [0 1; 1 0; 1 1; 1 -1; 0 -1; -1 0; -1 -1; -1 1];
    off = [o1; 2 * o1];
end

function F = fill_empty_nodes(IHV, occ)
    [H, W] = size(occ);  F = IHV;
    colIdx = repmat(1:W, H, 1);  rowIdx = repmat((1:H)', 1, W);
    Rt = colIdx;  Rt(~occ) = Inf;   Rt = cummin(Rt, 2, 'reverse');
    Lt = colIdx;  Lt(~occ) = -Inf;  Lt = cummax(Lt, 2);
    Dn = rowIdx;  Dn(~occ) = -Inf;  Dn = cummax(Dn, 1);
    Up = rowIdx;  Up(~occ) = Inf;   Up = cummin(Up, 1, 'reverse');
    e = find(~occ);  [er, ec] = ind2sub([H, W], e);  src = zeros(size(e));
    u = isfinite(Rt(e));                 src(u) = er(u) + (Rt(e(u)) - 1) * H;
    u = src == 0 & isfinite(Lt(e));      src(u) = er(u) + (Lt(e(u)) - 1) * H;
    u = src == 0 & isfinite(Dn(e));      src(u) = Dn(e(u)) + (ec(u) - 1) * H;
    u = src == 0 & isfinite(Up(e));      src(u) = Up(e(u)) + (ec(u) - 1) * H;
    F(e(src > 0)) = IHV(src(src > 0));
    rest = e(src == 0);
    if ~isempty(rest)
        off = link_offsets();  reached = occ;  val = IHV;  val(~occ) = NaN;
        todo = false(H, W);  todo(rest) = true;
        while any(todo(:))
            newval = nan(H, W);
            for o = 1:size(off, 1)
                sr = max(1, 1 - off(o, 1)):min(H, H - off(o, 1));  sc = max(1, 1 - off(o, 2)):min(W, W - off(o, 2));
                tgt = false(H, W);  tgt(sr, sc) = reached(sr + off(o, 1), sc + off(o, 2));
                c = tgt & todo & isnan(newval);
                if any(c(:))
                    [cr, cc] = find(c);
                    newval(c) = val(cr + off(o, 1) + (cc + off(o, 2) - 1) * H);
                end
            end
            got = ~isnan(newval);
            if ~any(got(:)), break; end
            F(got) = newval(got);  todo(got) = false;  reached = reached | got;  val(got) = newval(got);
        end
    end
end

function RX = relax_prep(H, W)
    off = link_offsets();  [cc, rr] = meshgrid(1:W, 1:H);
    cls = mod(rr - 1, 3) + 3 * mod(cc - 1, 3) + 1;
    RX.s = cell(9, 16);  RX.n = cell(9, 16);
    for k = 1:9
        for o = 1:16
            m = cls == k & rr + off(o, 1) >= 1 & rr + off(o, 1) <= H & cc + off(o, 2) >= 1 & cc + off(o, 2) <= W;
            s = find(m);  RX.s{k, o} = s;  RX.n{k, o} = s + off(o, 1) + off(o, 2) * H;
        end
    end
end

function Z = relax_cloth(Z, mov, RX, sm, dm)
    for k = 1:9
        for o = 1:16
            s = RX.s{k, o};  nb = RX.n{k, o};
            if isempty(s), continue; end
            d = Z(nb) - Z(s);  ms = mov(s);  mn = mov(nb);
            b = ms & mn;   Z(s(b))  = Z(s(b))  + dm * d(b);   Z(nb(b)) = Z(nb(b)) - dm * d(b);
            q = ms & ~mn;  Z(s(q))  = Z(s(q))  + sm * d(q);
            q = ~ms & mn;  Z(nb(q)) = Z(nb(q)) - sm * d(q);
        end
    end
end

function [cand, hag, cloth] = ransac_ground(P, GR, h_cc, r_cluster, slab_cfg, cfg)
    n = size(P, 1);
    rs = RandStream('mt19937ar', 'Seed', 3);
    zmin = min(P(:, 3));  zr = max(P(:, 3)) - zmin;
    low = find(P(:, 3) <= zmin + 0.5 * zr);
    if numel(low) > cfg.subsample, low = low(sort(randperm(rs, numel(low), cfg.subsample))); end
    best = [];  best_n = 0;
    for it = 1:cfg.iters
        if numel(low) < 3, break; end
        A = P(low(randperm(rs, numel(low), 3)), :);
        nv = cross(A(2, :) - A(1, :), A(3, :) - A(1, :));
        if norm(nv) < eps, continue; end
        nv = nv / norm(nv);  if nv(3) < 0, nv = -nv; end
        if nv(3) < cfg.nz_min, continue; end
        dz = abs((P - A(1, :)) * nv') / nv(3);
        inl = dz < h_cc;
        if sum(inl) <= best_n, continue; end
        if median(P(inl, 3)) > zmin + cfg.low_frac * zr, continue; end
        best = struct('n', nv, 'p0', A(1, :), 'inl', inl);  best_n = sum(inl);
    end
    cand = false(n, 1);  hag = nan(n, 1);  overlap = NaN;  status = 'no admissible plane';
    xg = min(P(:, 1)) - 2 * GR:GR:max(P(:, 1)) + 2 * GR;  yg = min(P(:, 2)) - 2 * GR:GR:max(P(:, 2)) + 2 * GR;
    [X, Y] = meshgrid(xg, yg);  Zc = nan(size(X));
    if ~isempty(best)
        rest = find(~best.inl);  overlap = 0;
        if numel(rest) >= slab_cfg.min_pts
            comp = connected_components(P(rest, :), r_cluster);
            [~, big] = max(accumarray(comp, 1));  M = rest(comp == big);
            slab = fit_slab(P(M, :), slab_cfg);
            gi = find(best.inl);
            d = abs((P(gi, :) - slab.mu) * slab.n');
            overlap = mean(d <= slab.band & near_mask(P(gi, :), P(M, :), r_cluster));
        end
        if overlap <= cfg.overlap_max
            cand = best.inl;
            hag = ((P - best.p0) * best.n') / best.n(3);
            Zc = best.p0(3) - (best.n(1) * (X - best.p0(1)) + best.n(2) * (Y - best.p0(2))) / best.n(3);
            status = sprintf('plane accepted, %d inliers, |n_z| = %.3f', best_n, best.n(3));
        else
            status = sprintf('plane rejected: %.1f%% of inliers inside the largest object slab', 100 * overlap);
        end
    end
    cloth = struct('GR', GR, 'X', X, 'Y', Y, 'Zcloth', Zc, 'Zcloth_raw', Zc, 'iterations', cfg.iters, ...
                   'max_diff', NaN, 'n_nodes', numel(X), 'n_frozen', 0, 'occupied_frac', NaN, 'status', status, 'overlap', overlap);
end

function [ok, info] = areal_ground_guard(P, cand, r_cluster, GR, slab_cfg, noise_allow, min_outside, min_cells)
    n_cand = sum(cand);
    info = struct('n_candidates', n_cand, 'n_outside_slab', 0, 'n_cells_outside', 0, 'xy_axis_ratio', NaN, ...
                  'footprint_coverage', NaN, 'main_n', 0, 'main_thickness', NaN, 'main_nz', NaN, ...
                  'noise_allow', noise_allow, 'min_outside', min_outside, 'min_cells', min_cells, 'reason', '');
    ok = false;
    if n_cand == 0, info.reason = 'no ground candidates';  return; end
    ev = sorted_eig(P(cand, 1:2));
    if ev(1) > 0, info.xy_axis_ratio = sqrt(ev(2) / ev(1)); end
    info.footprint_coverage = size(unique(floor(P(cand, 1:2) / GR), 'rows'), 1) / size(unique(floor(P(:, 1:2) / GR), 'rows'), 1);
    rest = find(~cand);
    if numel(rest) < slab_cfg.min_pts
        info.n_outside_slab = n_cand;  info.n_cells_outside = size(unique(floor(P(cand, 1:2) / GR), 'rows'), 1);
        ok = n_cand >= min_outside && info.n_cells_outside >= min_cells;
        info.reason = 'no object large enough to confuse with ground';  return;
    end
    comp = connected_components(P(rest, :), r_cluster);
    [~, big] = max(accumarray(comp, 1));  M = rest(comp == big);
    slab = fit_slab(P(M, :), slab_cfg);
    thick = prc(slab.d(slab.d <= slab.band), 99);
    gi = find(cand);
    d = abs((P(gi, :) - slab.mu) * slab.n');
    out = d > thick + noise_allow;
    info.n_outside_slab  = sum(out);
    info.n_cells_outside = size(unique(floor(P(gi(out), 1:2) / GR), 'rows'), 1);
    info.main_n = numel(M);  info.main_thickness = thick;  info.main_nz = slab.nz;
    ok = info.n_outside_slab >= min_outside && info.n_cells_outside >= min_cells;
    if ok, info.reason = sprintf('%d candidates lie beyond the %d-pt main object (thickness %.3f m + %.3f m)', info.n_outside_slab, numel(M), thick, noise_allow);
    else,  info.reason = sprintf('only %d candidates beyond the %d-pt main object (thickness %.3f m + %.3f m): cloth settled on the structure', info.n_outside_slab, numel(M), thick, noise_allow);
    end
end

function [is_ground, n_moved, info] = consolidate_ground(P, cand, r_cluster, min_pts, nz_min)
    is_ground = false(size(cand));  gi = find(cand);  n_moved = 0;
    info = struct('n_components', 0, 'n_kept', 0);
    if isempty(gi), return; end
    comp = connected_components(P(gi, :), r_cluster);
    cs = accumarray(comp, 1);  [~, big] = max(cs);
    keep = false(numel(cs), 1);  keep(big) = true;
    for c = find(cs >= min_pts & ~keep)'
        [~, V] = sorted_eig(P(gi(comp == c), :));
        keep(c) = abs(V(3, 3)) >= nz_min;
    end
    is_ground(gi(keep(comp))) = true;
    n_moved = sum(~keep(comp));
    info.n_components = numel(cs);  info.n_kept = sum(keep);
end

function F = local_features(P, q_idx, r)
    nq = numel(q_idx);  F = nan(nq, 9);
    if nq == 0 || isempty(P), return; end
    G = build_grid(P, r);  r2 = r^2;  vol = 4 / 3 * pi * r^3;
    qcell = G.id(q_idx);
    [qc_sorted, qord] = sort(qcell);
    brk = [0; find(diff(qc_sorted)); numel(qc_sorted)];
    for b = 1:numel(brk) - 1
        rows = qord(brk(b) + 1:brk(b + 1));
        cand = block_members(G, qc_sorted(brk(b) + 1));  C = P(cand, :);
        for t = 1:numel(rows)
            p0 = P(q_idx(rows(t)), :);
            N = C(sum((C - p0).^2, 2) <= r2, :);  m = size(N, 1);
            F(rows(t), 9) = m;
            if m < 4, continue; end
            [ev, V] = sorted_eig(N);
            l1 = ev(1);  l2 = ev(2);  l3 = ev(3);
            if l1 <= eps, continue; end
            ver = 1 - abs(V(3, 3));  if l2 <= eps, ver = NaN; end
            F(rows(t), 1:8) = [(l1 - l2) / l1, (l2 - l3) / l1, (l1 - l3) / l1, l3 / l1, l3 / (l1 + l2 + l3), m / vol, ver, sqrt(l3)];
        end
    end
end

function parts = components_as_lists(P, idx, r)
    parts = {};
    if isempty(idx), return; end
    idx = idx(:);
    comp = connected_components(P(idx, :), r);
    cs = accumarray(comp, 1);  [~, order] = sort(cs, 'descend');
    parts = cell(numel(cs), 1);
    for j = 1:numel(cs), parts{j} = idx(comp == order(j)); end
end

function S = fit_slab(Q, cfg)
    m = size(Q, 1);
    S = struct('ok', false, 'mu', nan(1, 3), 'n', [0 0 1], 'band', NaN, 'd', nan(m, 1), 'copl', NaN, ...
               'nz', NaN, 'slab_ratio', NaN, 'extent', nan(1, 3));
    if m < 3, return; end
    [ev, V, mu0] = sorted_eig(Q);
    S.extent = sqrt(ev)';
    if ev(2) > eps, S.slab_ratio = sqrt(ev(3) / ev(2)); end
    e3 = V(:, 3)';
    band0 = cfg.half_depth + cfg.noise;
    u = (Q - mu0) * e3';
    edges = min(u):cfg.bin:max(u) + cfg.bin;
    if numel(edges) < 2, edges = [min(u) - cfg.bin, max(u) + cfg.bin]; end
    cnt = histcounts(u, edges);
    w = max(1, round(2 * band0 / cfg.bin));
    [~, j] = max(conv(cnt, ones(1, w), 'same'));
    u0 = (edges(j) + edges(j + 1)) / 2;
    sel = abs(u - u0) <= band0;
    if sum(sel) < 3, sel = true(m, 1); end
    for it = 1:5
        [~, Vs, mu] = sorted_eig(Q(sel, :));  nrm = Vs(:, 3)';
        d = abs((Q - mu) * nrm');
        band = min(cfg.half_depth, prc(d(sel), 90)) + cfg.noise;
        new = d <= band;
        if sum(new) < 3 || isequal(new, sel), break; end
        sel = new;
    end
    S.ok = true;  S.mu = mu;  S.n = nrm;  S.band = band;  S.d = d;
    S.copl = mean(d <= band);  S.nz = abs(nrm(3));
end

function [C, frag, n_splits] = slab_split(P, queue, frag, slab_cfg, r_cluster, enabled, max_depth, stop_copl)
    C = struct('idx', {}, 'slab', {}, 'depth', {}, 'origin', {}, 'note', {}, 'n_reattached', {}, 'members', {});
    n_splits = 0;
    while ~isempty(queue)
        q = queue{end};  queue(end) = [];
        slab = fit_slab(P(q.idx, :), slab_cfg);
        inb = slab.d <= slab.band;
        do_split = enabled && slab.ok && q.depth < max_depth && slab.copl < stop_copl && sum(inb) >= slab_cfg.min_pts;
        if ~do_split
            C(end + 1) = struct('idx', q.idx(:), 'slab', slab, 'depth', q.depth, 'origin', q.origin, 'note', '', 'n_reattached', 0, 'members', []);
            continue;
        end
        n_splits = n_splits + 1;
        [queue, frag] = enqueue_pieces(P, q.idx(inb),  r_cluster, slab_cfg.min_pts, q.depth + 1, [q.origin ' > in-slab'],  queue, frag);
        [queue, frag] = enqueue_pieces(P, q.idx(~inb), r_cluster, slab_cfg.min_pts, q.depth + 1, [q.origin ' > off-slab'], queue, frag);
    end
    C = sort_by_size(C);
end

function [queue, frag] = enqueue_pieces(P, idx, r_cluster, min_pts, depth, origin, queue, frag)
    parts = components_as_lists(P, idx, r_cluster);
    for j = 1:numel(parts)
        if numel(parts{j}) >= min_pts
            queue{end + 1} = struct('idx', parts{j}, 'depth', depth, 'origin', sprintf('%s %d', origin, j));
        else
            frag{end + 1} = parts{j};
        end
    end
end

function C = sort_by_size(C)
    if isempty(C), return; end
    [~, order] = sort(arrayfun(@(c) numel(c.idx), C), 'descend');
    C = C(order);
end

function [C, n_merged, merged_into] = merge_coplanar(P, C, slab_cfg, gap, inband_min, n_reattached)
    n_merged = 0;
    K0 = numel(C);
    for k = 1:K0, C(k).n_reattached = n_reattached(k);  C(k).members = k; end
    changed = true;
    while changed
        changed = false;
        C = sort_by_size(C);
        K = numel(C);
        for a = 1:K
            for b = a + 1:K
                A = C(a);  B = C(b);
                if ~A.slab.ok || ~B.slab.ok, continue; end
                bbA = [min(P(A.idx, :), [], 1); max(P(A.idx, :), [], 1)];
                bbB = [min(P(B.idx, :), [], 1); max(P(B.idx, :), [], 1)];
                if any(bbB(1, :) > bbA(2, :) + gap | bbB(2, :) < bbA(1, :) - gap), continue; end
                fin = mean(abs((P(B.idx, :) - A.slab.mu) * A.slab.n') <= A.slab.band);
                if fin < inband_min, continue; end
                if ~any(near_mask(P(B.idx, :), P(A.idx, :), gap)), continue; end
                C(a).idx  = [A.idx; B.idx];
                C(a).slab = fit_slab(P(C(a).idx, :), slab_cfg);
                C(a).note = [A.note sprintf('merged +%d pts [%s] (in-band %.2f); ', numel(B.idx), B.origin, fin)];
                C(a).n_reattached = A.n_reattached + B.n_reattached;
                C(a).members = [A.members, B.members];
                C(b) = [];
                n_merged = n_merged + 1;  changed = true;
                break;
            end
            if changed, break; end
        end
    end
    C = sort_by_size(C);
    merged_into = zeros(K0, 1);
    for k = 1:numel(C), merged_into(C(k).members) = k; end
end

function f = empty_features()
    f = struct('n_points', 0, 'bbox', nan(2, 3), 'centroid', nan(1, 3), 'hag_median', NaN, 'hag_max', NaN, 'hag_min', NaN, ...
        'vol_density_med', NaN, 'verticality_med', NaN, 'verticality_iqr', NaN, 'scattering_med', NaN, ...
        'scattering_large_frac', NaN, 'anisotropy_med', NaN, 'linearity_med', NaN, 'roughness_med', NaN, ...
        'coplanarity_frac', NaN, 'plane_nz', NaN, 'slab_ratio', NaN, 'bar_ratio', NaN, 'extent', nan(1, 3), 't_band', NaN);
end

function f = cluster_features(P, idx, hag, slab, radii, n_sub, seed, s_large_pt)
    f = empty_features();
    Q = P(idx, :);  m = numel(idx);
    f.n_points = m;  f.bbox = [min(Q, [], 1); max(Q, [], 1)];  f.centroid = mean(Q, 1);
    h = hag(idx);
    f.hag_median = median(h);  f.hag_max = max(h);  f.hag_min = min(h);
    f.coplanarity_frac = slab.copl;  f.plane_nz = slab.nz;  f.slab_ratio = slab.slab_ratio;  f.t_band = slab.band;
    f.extent = slab.extent;
    if slab.extent(1) > 0, f.bar_ratio = slab.extent(2) / slab.extent(1); end
    if m < 4, return; end
    q = subsample_idx(m, n_sub, seed);
    Fs = local_features(Q, q, radii.small);
    Fm = local_features(Q, q, radii.mid);
    Fl = local_features(Q, q, radii.large);
    f.roughness_med   = median(Fs(:, 8), 'omitnan');
    f.scattering_med  = median(Fm(:, 4), 'omitnan');
    f.anisotropy_med  = median(Fm(:, 3), 'omitnan');
    f.linearity_med   = median(Fm(:, 1), 'omitnan');
    f.vol_density_med = median(Fl(:, 6), 'omitnan');
    f.verticality_med = median(Fl(:, 7), 'omitnan');
    f.verticality_iqr = prc(Fl(:, 7), 75) - prc(Fl(:, 7), 25);
    sl = Fl(isfinite(Fl(:, 4)), 4);
    if ~isempty(sl), f.scattering_large_frac = mean(sl > s_large_pt); end
end

function [dec, reason, flags] = shape_rules(f, cfg, ground_detected)
    dec = 1;  reason = '';  fl = {};
    if ground_detected && f.hag_median < cfg.HAG_GROUND_FACTOR * cfg.h_cc && f.verticality_med < cfg.VER_GROUND_MAX ...
            && f.scattering_med <= cfg.GROUND_S_MAX
        dec = 0;  reason = 'hag_ground';  flags = '';  return;
    end
    if f.n_points < cfg.SPARSE_N_MULT * cfg.min_cluster_pts && f.vol_density_med < cfg.SPARSE_VOL_FRAC * cfg.vol_plane
        dec = 2;  reason = 'sparse_small';  flags = '';  return;
    end
    if f.vol_density_med < cfg.VOL_MIN_FRAC * cfg.vol_plane, fl{end + 1} = 'density'; end
    if f.verticality_iqr > cfg.VER_IQR_MAX,                 fl{end + 1} = 'vert_spread'; end
    flags = strjoin(fl, ',');
    s_max = cfg.S_MID_MAX;  if ~isempty(fl), s_max = cfg.S_MID_MAX_FLAGGED; end
    if f.scattering_med > s_max,                     dec = 2;  reason = 'scatter_mid';   return; end
    if f.scattering_large_frac > cfg.S_LARGE_FRAC_MAX, dec = 2;  reason = 'scatter_large'; return; end
    if cfg.COPL_ENABLED
        if f.coplanarity_frac < cfg.COPL_MIN,        dec = 2;  reason = 'noncoplanar';   return; end
        big_enough = f.n_points >= 3 * cfg.min_cluster_pts || ~isempty(fl);
        if big_enough && f.slab_ratio > cfg.SLAB_RATIO_MAX && f.bar_ratio > cfg.BAR_RATIO_MAX
            dec = 2;  reason = 'slab_ratio';  return;
        end
    end
end

function [near, inb] = near_and_inband(P, q, Ck, gap)
    inb = abs((P(q, :) - Ck.slab.mu) * Ck.slab.n') <= Ck.slab.band;
    near = false(size(inb));
    if any(inb), near(inb) = near_mask(P(q(inb), :), P(Ck.idx, :), gap); end
end

function got = attach_connected(P, q, Ck, r_link, max_iter, box_margin)
    Q = P(q, :);
    bb = [min(P(Ck.idx, :), [], 1) - box_margin; max(P(Ck.idx, :), [], 1) + box_margin];
    inbox = all(Q >= bb(1, :) & Q <= bb(2, :), 2);
    inb = abs((Q - Ck.slab.mu) * Ck.slab.n') <= Ck.slab.band;
    cand = q(inbox & inb);
    taken = false(numel(cand), 1);  front = Ck.idx;
    for it = 1:max_iter
        open = find(~taken);
        if isempty(open) || isempty(front), break; end
        near = near_mask(P(cand(open), :), P(front, :), r_link);
        if ~any(near), break; end
        taken(open(near)) = true;  front = cand(open(near));
    end
    got = cand(taken);
end

function off = off_surface_points(P, idx, k, thr, s_grid)
    m = numel(idx);  off = false(m, 1);
    if m < k + 2, return; end
    Q = P(idx, :);
    h = max(choose_cell(Q, 6), 1.5 * sqrt(k / pi) * s_grid);
    NB = knn_index(Q, (1:m)', k, h);
    for i = 1:m
        nb = NB(i, :);  nb = nb(nb > 0);
        if numel(nb) < 4, continue; end
        [~, V, mu] = sorted_eig(Q(nb, :));
        off(i) = abs((Q(i, :) - mu) * V(:, 3)) > thr;
    end
end

function [ev, V, mu] = sorted_eig(X)
    mu = mean(X, 1);  Xc = X - mu;
    Cv = (Xc' * Xc) / max(size(X, 1), 1);  Cv = (Cv + Cv') / 2;
    [V, D] = eig(Cv);
    [ev, o] = sort(diag(D), 'descend');  V = V(:, o);  ev = max(ev, 0);
end

function q = prc(x, p)
    x = sort(x(isfinite(x)));
    if isempty(x), q = NaN; return; end
    q = x(min(numel(x), max(1, round(p / 100 * numel(x)))));
end

function q = subsample_idx(n, n_sub, seed)
    if n > n_sub
        rs = RandStream('mt19937ar', 'Seed', seed);
        q = sort(randperm(rs, n, n_sub))';
    else
        q = (1:n)';
    end
end

function h = choose_cell(P, target_occ)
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
    nb = G.nbr(c, :);  nb = nb(nb > 0);
    idx = cell2mat(arrayfun(@(x) cell_members(G, x), nb(:), 'UniformOutput', false));
    idx = idx(:);
end

function NB = knn_index(P, q_idx, k, h)
    G = build_grid(P, h);
    NB = zeros(numel(q_idx), k);
    qcell = G.id(q_idx);
    [qc_sorted, qord] = sort(qcell);
    brk = [0; find(diff(qc_sorted)); numel(qc_sorted)];
    for b = 1:numel(brk) - 1
        rows = qord(brk(b) + 1:brk(b + 1));
        cand = block_members(G, qc_sorted(brk(b) + 1));
        Q = P(q_idx(rows), :);  C = P(cand, :);
        d2 = max(sum(Q.^2, 2) + sum(C.^2, 2)' - 2 * (Q * C'), 0);
        d2(q_idx(rows) == cand') = inf;
        m = min(k, size(d2, 2));
        [dk, ik] = mink(d2, m, 2);
        got = reshape(cand(ik), size(ik));
        got(~isfinite(dk)) = 0;
        NB(rows, 1:m) = got;
    end
end

function rel = local_rel_height(Q, r)
    m = size(Q, 1);  rel = zeros(m, 1);
    if m < 2, return; end
    G = build_grid([Q(:, 1:2), zeros(m, 1)], r);  r2 = r^2;
    for c = 1:G.nc
        own = cell_members(G, c);
        cand = block_members(G, c);
        d2 = sum(Q(own, 1:2).^2, 2) + sum(Q(cand, 1:2).^2, 2)' - 2 * (Q(own, 1:2) * Q(cand, 1:2)');
        for t = 1:numel(own)
            nb = cand(d2(t, :) <= r2 & cand' ~= own(t));
            if ~isempty(nb), rel(own(t)) = Q(own(t), 3) - median(Q(nb, 3)); end
        end
    end
end

function cnt = count_within(Q, r)
    m = size(Q, 1);  cnt = zeros(m, 1);
    if m < 2, return; end
    G = build_grid(Q, r);  r2 = r^2;
    for c = 1:G.nc
        own = cell_members(G, c);
        cand = block_members(G, c);
        d2 = sum(Q(own, :).^2, 2) + sum(Q(cand, :).^2, 2)' - 2 * (Q(own, :) * Q(cand, :)');
        cnt(own) = sum(d2 <= r2, 2) - 1;
    end
end

function d_med = median_nn(Q)
    m = size(Q, 1);
    if m < 2, d_med = Inf; return; end
    D = sum(Q.^2, 2) + sum(Q.^2, 2)' - 2 * (Q * Q');
    D(1:m + 1:end) = Inf;
    d_med = median(sqrt(max(min(D, [], 2), 0)));
end

function near = near_mask(Q, R, r)
    nq = size(Q, 1);  near = false(nq, 1);
    if nq == 0 || isempty(R), return; end
    A = [R; Q];  isR = [true(size(R, 1), 1); false(nq, 1)];  nR = size(R, 1);
    G = build_grid(A, r);  r2 = r^2;
    for c = 1:G.nc
        own = cell_members(G, c);  own = own(~isR(own));
        if isempty(own), continue; end
        cand = block_members(G, c);  cand = cand(isR(cand));
        if isempty(cand), continue; end
        d2 = sum(A(own, :).^2, 2) + sum(A(cand, :).^2, 2)' - 2 * (A(own, :) * A(cand, :)');
        near(own - nR) = any(d2 <= r2, 2);
    end
end

function comp = connected_components(P, r)
    n = size(P, 1);
    if n == 0, comp = zeros(0, 1); return; end
    G = build_grid(P, r);
    r2 = r^2;
    I = cell(G.nc, 1);  J = cell(G.nc, 1);
    for c = 1:G.nc
        own = cell_members(G, c);
        nb = G.nbr(c, :);  nb = nb(nb >= c);
        cand = cell2mat(arrayfun(@(x) cell_members(G, x), nb(:), 'UniformOutput', false));
        Q = P(own, :);  C = P(cand, :);
        d2 = sum(Q.^2, 2) + sum(C.^2, 2)' - 2 * (Q * C');
        [a, b] = find(d2 <= r2);
        a = reshape(own(a), [], 1);  b = reshape(cand(b), [], 1);
        keep = a < b | G.id(b) ~= c;
        I{c} = a(keep);  J{c} = b(keep);
    end
    g = graph(vertcat(I{:}), vertcat(J{:}), [], n);
    comp = conncomp(g)';
end

function rows = log_step(rows, step, n_in, n_out, label, detail)
    rows(end + 1, :) = {step, n_in, n_out, sum(label == 0), sum(label == 1), sum(label == 2), sum(label == 3), sum(label < 0), detail};
end

function s = label_name(code)
    names = {'ground', 'structure', 'clutter', 'fragment'};
    if code >= 0 && code <= 3, s = names{code + 1}; else, s = 'pending'; end
end

function T = build_cluster_table(P, C, feat, decision, reason, flags, final_id, n_reattached, n_reclaimed, n_off, ...
                                 frag, frag_target, frag_sparse, hag, slab_cfg, s_large_pt)
    rows = {};
    for k = 1:numel(C)
        f = feat(k);
        note = C(k).note;
        if n_reattached(k) > 0, note = [note sprintf('re-attached +%d; ', n_reattached(k))]; end
        if n_reclaimed(k) > 0,  note = [note sprintf('reclaimed +%d ground; ', n_reclaimed(k))]; end
        if n_off(k) > 0,        note = [note sprintf('off-surface -%d; ', n_off(k))]; end
        rows(end + 1, :) = {k, final_id(k), decision(k), label_name(decision(k)), numel(C(k).idx), reason{k}, flags{k}, ...
            C(k).origin, C(k).depth, strtrim(note), f.bbox(:, 1)', f.bbox(:, 2)', f.bbox(:, 3)', f.centroid(1), f.centroid(2), f.centroid(3), ...
            f.hag_median, f.hag_max, f.hag_min, f.vol_density_med, f.verticality_med, f.verticality_iqr, f.scattering_med, ...
            f.scattering_large_frac, f.anisotropy_med, f.linearity_med, f.roughness_med, f.coplanarity_frac, f.plane_nz, ...
            f.slab_ratio, f.bar_ratio, f.extent, f.t_band, n_reattached(k), n_reclaimed(k), n_off(k)};
    end
    for j = 1:numel(frag)
        idx = frag{j};  Q = P(idx, :);  slab = fit_slab(Q, slab_cfg);  h = hag(idx);
        if frag_target(j) > 0
            k = frag_target(j);
            lab = decision(k);  fid = final_id(k);
            rsn = reason{k};
            if lab == 1
                note = sprintf('fragment re-attached to cand %d', k);
            else
                note = sprintf('fragment re-attached to rejected cand %d', k);
            end
        elseif frag_sparse(j)
            lab = 3;  fid = 0;  rsn = 'sparse_isolated';  note = 'isolated flyer debris: 1-2 pts or in-fragment NN spacing above the surface spacing';
        else
            lab = 3;  fid = 0;  rsn = 'fragment_small';  note = sprintf('fewer than %d pts and not inside a structure slab', slab_cfg.min_pts);
        end
        rows(end + 1, :) = {numel(C) + j, fid, lab, label_name(lab), numel(idx), rsn, '', 'fragment', NaN, note, ...
            [min(Q(:, 1)) max(Q(:, 1))], [min(Q(:, 2)) max(Q(:, 2))], [min(Q(:, 3)) max(Q(:, 3))], mean(Q(:, 1)), mean(Q(:, 2)), mean(Q(:, 3)), ...
            median(h), max(h), min(h), NaN, NaN, NaN, NaN, NaN, NaN, NaN, NaN, slab.copl, slab.nz, slab.slab_ratio, NaN, slab.extent, slab.band, 0, 0, 0};
    end
    names = {'cand_id', 'cluster_id', 'label', 'label_name', 'n_points', 'reject_reason', 'flags', 'origin', 'split_depth', 'note', ...
             'bbox_x', 'bbox_y', 'bbox_z', 'centroid_x', 'centroid_y', 'centroid_z', 'hag_median', 'hag_max', 'hag_min', ...
             'vol_density_med', 'verticality_med', 'verticality_iqr', 'scattering_med', 'scattering_large_frac', 'anisotropy_med', ...
             'linearity_med', 'roughness_med', 'coplanarity_frac', 'plane_nz', 'slab_ratio', 'bar_ratio', 'extent', 't_band', 'n_reattached', 'n_reclaimed', 'n_off_surface'};
    if isempty(rows)
        T = cell2table(cell(0, numel(names)), 'VariableNames', names);
    else
        T = cell2table(rows, 'VariableNames', names);
        for v = {'label_name', 'reject_reason', 'flags', 'origin', 'note'}, T.(v{1}) = string(T.(v{1})); end
    end
end

function save_qa_figure(P, label, cluster_id, hag, cloth, ground_detected, T, dataset_name, rule_cfg, fpath)
    lim = [min(P, [], 1); max(P, [], 1)];
    f = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1600 1000]);
    tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    title(tl, sprintf('S2 segmentation  -  %s', strrep(dataset_name, '_', '\_')), 'FontWeight', 'bold');
    nexttile; hold on;
    if ground_detected
        scatter3(P(:, 1), P(:, 2), P(:, 3), 2, min(max(hag, -0.5), 3), 'filled');
        colormap(gca, parula);  cb = colorbar;  cb.Label.String = 'height above cloth (m), clipped to [-0.5, 3]';
        mesh(cloth.X, cloth.Y, cloth.Zcloth, 'EdgeColor', [0.55 0.30 0.10], 'FaceColor', 'none', 'EdgeAlpha', 0.45);
        title(sprintf('Settled cloth (GR %.3f m) and hag; %d ground', cloth.GR, sum(label == 0)));
    else
        scatter3(P(:, 1), P(:, 2), P(:, 3), 2, P(:, 3), 'filled');
        colormap(gca, parula);
        title('No ground detected (areal guard): colour = Z, hag = NaN');
    end
    fmt_axes(lim, [-35 20]);
    nexttile; hold on;
    K = max(cluster_id);
    other = cluster_id == 0;
    if any(other), scatter3(P(other, 1), P(other, 2), P(other, 3), 2, [0.8 0.8 0.8], 'filled'); end
    cols = lines(max(K, 1));  leg = {};
    if any(other), leg{end + 1} = sprintf('not structure (%d)', sum(other)); end
    for k = 1:K
        m = cluster_id == k;
        scatter3(P(m, 1), P(m, 2), P(m, 3), 3, cols(k, :), 'filled');
        leg{end + 1} = sprintf('cluster %d (%d)', k, sum(m));
    end
    title(sprintf('%d structure clusters, front view', K));  fmt_axes(lim, [0 0]);
    if ~isempty(leg), legend(leg(1:min(end, 8)), 'Location', 'northeast', 'FontSize', 8); end
    nexttile; hold on;
    lc = [0.75 0.45 0.15; 0.20 0.25 0.35; 0.10 0.70 0.20; 0.85 0.10 0.85];
    ln = {'ground', 'structure', 'clutter', 'fragment'};  leg = {};
    for c = [1 2 0 3] + 1
        m = label == c - 1;
        if ~any(m), continue; end
        scatter3(P(m, 1), P(m, 2), P(m, 3), 2 + (c - 1 > 1), lc(c, :), 'filled');
        leg{end + 1} = sprintf('%s (%d)', ln{c}, sum(m));
    end
    title('Final labels, front view');  fmt_axes(lim, [0 0]);
    if ~isempty(leg), legend(leg, 'Location', 'northeast', 'FontSize', 8); end
    nexttile; hold on;
    isc = T.split_depth >= 0 & isfinite(T.scattering_med);
    x = T.scattering_med(isc);  y = T.verticality_med(isc);  np = T.n_points(isc);
    lab = T.label(isc);  rsn = T.reject_reason(isc);  cid = T.cand_id(isc);
    sz = 20 + 12 * log10(max(np, 1));
    xline(rule_cfg.S_MID_MAX, '--', 'S\_MID\_MAX', 'Color', [0.5 0.5 0.5], 'HandleVisibility', 'off');
    xline(rule_cfg.S_MID_MAX_FLAGGED, ':', 'flagged', 'Color', [0.5 0.5 0.5], 'HandleVisibility', 'off');
    yline(rule_cfg.VER_GROUND_MAX, '--', 'VER\_GROUND\_MAX', 'Color', [0.5 0.5 0.5], 'HandleVisibility', 'off');
    leg = {};
    m = lab == 1;
    if any(m), scatter(x(m), y(m), sz(m), lc(2, :), 'filled');  leg{end + 1} = sprintf('structure (%d)', sum(m)); end
    m = lab == 0;
    if any(m), scatter(x(m), y(m), sz(m), lc(1, :), 'filled');  leg{end + 1} = sprintf('residual ground (%d)', sum(m)); end
    reasons = unique(rsn(lab == 2));  rc = [0.85 0.1 0.1; 0.95 0.55 0; 0.6 0.2 0.8; 0.1 0.7 0.2; 0.0 0.6 0.8; 0.9 0.2 0.6];
    for j = 1:numel(reasons)
        m = lab == 2 & rsn == reasons(j);
        scatter(x(m), y(m), sz(m), rc(mod(j - 1, size(rc, 1)) + 1, :), 'x', 'LineWidth', 1.5);
        leg{end + 1} = sprintf('clutter: %s (%d)', strrep(char(reasons(j)), '_', '\_'), sum(m));
    end
    for j = 1:numel(cid), text(x(j) + 0.005, y(j) + 0.01, sprintf('%d', cid(j)), 'FontSize', 7, 'Color', [0.3 0.3 0.3]); end
    xlabel('scattering median  \lambda_3/\lambda_1 (r\_mid)');  ylabel('verticality median (r\_large)');
    title('Cluster shape rules: size ~ log n, number = cand\_id');  grid on;  box on;
    xlim([0 max(0.5, max([x; 0.5]) * 1.05)]);  ylim([-0.05 1.05]);
    if ~isempty(leg), legend(leg, 'Location', 'southeast', 'FontSize', 8); end
    exportgraphics(f, fpath, 'Resolution', 150);
    close(f);
    fprintf('Saved -> %s\n', fpath);
end

function fmt_axes(lim, vw)
    axis equal; grid on; box on; view(vw);
    xlim(lim(:, 1)' + [-1e-6 1e-6]); ylim(lim(:, 2)' + [-1e-6 1e-6]); zlim(lim(:, 3)' + [-1e-6 1e-6]);
    xlabel('X local (m)'); ylabel('Y local (m)'); zlabel('Z local (m)');
end

function fpath = newest_s1_file(outputs_root)
    d = dir(fullfile(outputs_root, '*', 'S1_clean.mat'));
    if isempty(d)
        error('S2_Segment: no S1_clean.mat found under:\n  %s\nRun S1_LoadClean first or set PIPELINE_S1_FILE.', outputs_root);
    end
    [~, order] = sort([d.datenum], 'descend');
    fpath = fullfile(d(order(1)).folder, d(order(1)).name);
    if numel(d) > 1, fprintf('  %d S1 outputs found - using the newest: %s\n', numel(d), fpath); end
end
