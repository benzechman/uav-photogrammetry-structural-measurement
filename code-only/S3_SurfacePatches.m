clc; close all;
if exist('PIPELINE_S1_FILE', 'var'),    s1_override    = PIPELINE_S1_FILE;    else, s1_override    = ''; end
if exist('PIPELINE_S2_FILE', 'var'),    s2_override    = PIPELINE_S2_FILE;    else, s2_override    = ''; end
if exist('PIPELINE_OUTPUT_DIR', 'var'), out_override   = PIPELINE_OUTPUT_DIR; else, out_override   = ''; end
if exist('PIPELINE_PARAMS', 'var'),     param_override = PIPELINE_PARAMS;     else, param_override = struct(); end
clearvars -except s1_override s2_override out_override param_override
t_start = tic;
SCRIPT_VERSION = '1.1';
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir), script_dir = pwd; end
cfg_pre__ = who;
INPUT_MODE = 'folder';
S2_FILE    = fullfile(script_dir, 'outputs', 'greenway_truss_footbridge_V3_MODERATE', 'S2_segments.mat');
S1_FILE    = '';
OUTPUT_DIR = '';
RUN_STAGE  = 1;
NORMAL_K = 50;
KOPT_REPORT    = true;
KOPT_SUBSAMPLE = 2000;
KOPT_RANGE     = 10:100;
KOPT_SEED      = 31;
EDGE_BAND_C    = 0.11;
THETA_DEG = 15;
THETA_REF = 'point';
THETA_REGION_UPDATE = 50;
QN_CONST = 2.2219;
MIN_REGION_PTS = 15;
ABSORB_ENABLED    = true;
ABSORB_R_SGRID    = 3.0;
ABSORB_KSIGMA     = 3.0;
ABSORB_MAX_PASSES = 5;
SPLIT_ENABLED    = true;
SPLIT_METHOD     = 'grow';
SPLIT_MIN_PTS    = 30;
SPLIT_R_SGRID    = 6;
SPLIT_R_MIN_M    = 0.30;
SPLIT_LINK_SGRID = 2.5;
SPLIT_ANGLE_DEG  = 15;
SPLIT_L_MIN      = 0.5;
SPLIT_SPREAD_DEG = 25;
SIGMA_LOCAL_K    = 10;
SIGMA_FLOOR_SGRID = 0.03;
SPLIT_DISK_METHOD  = 'auto';
SPLIT_DISK_EXACT_MAX = 5000;
SPLIT_DISK_GRID_DIV  = 12;
FACE_SPLIT_ENABLED = true;
FACE_K = 15;
FACE_KSIGMA    = 3;
FACE_MIN_FRAC  = 0.01;
FACE_MAX_VOTES = 4000;
FACE_MAX_CAND  = 1000;
REFINE_MIN_PTS = 45;
RESIDUAL_FACE_ENABLED = false;
NON_PLANAR_FRAC = 0.10;
SPLIT_JOINT_KSIGMA = 2;
JOINT_AXIAL_RD     = 2;
JOINT_PLANE_KSIGMA = 3;
INLIER_KSIGMA   = 2.5;
REFIT_MAX_ITER  = 3;
SIGMA_MIN_PTS   = 100;
AREA_CELL_SGRID = 2;
FRONT_TOL_DEG   = 30;
MIN_PATCH_CONF  = 0.5;
NORMAL_COND_FLAG = 3;
NORMAL_COND_MIN  = 2;
ADJ_R_SGRID     = 2;
OFFSET_ENABLED  = true;
OFFSET_R_SGRID  = 3;
OFFSET_KSIGMA   = 2.5;
OFFSET_MIN_M    = 0.05;
SAVE_FIGURE = true;
CFG_NAMES = setdiff(who, [cfg_pre__; {'cfg_pre__'}]);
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
params = struct();
for cfg_i__ = 1:numel(CFG_NAMES), params.(CFG_NAMES{cfg_i__}) = eval(CFG_NAMES{cfg_i__}); end
STAGE1_NAMES = {'NORMAL_K', 'KOPT_REPORT', 'KOPT_SUBSAMPLE', 'KOPT_RANGE', 'KOPT_SEED', 'EDGE_BAND_C'};
STAGE2_NAMES = {'THETA_DEG', 'THETA_REF', 'THETA_REGION_UPDATE', 'QN_CONST', 'MIN_REGION_PTS', 'SIGMA_MIN_PTS', ...
    'ABSORB_ENABLED', 'ABSORB_R_SGRID', 'ABSORB_KSIGMA', 'ABSORB_MAX_PASSES', 'SPLIT_ENABLED', 'SPLIT_METHOD', ...
    'SPLIT_MIN_PTS', 'SPLIT_R_SGRID', 'SPLIT_R_MIN_M', 'SPLIT_LINK_SGRID', 'SPLIT_ANGLE_DEG', 'SPLIT_L_MIN', ...
    'SPLIT_SPREAD_DEG', 'SPLIT_JOINT_KSIGMA', 'SIGMA_LOCAL_K', 'JOINT_AXIAL_RD', 'JOINT_PLANE_KSIGMA', 'FACE_SPLIT_ENABLED', 'FACE_K', 'FACE_KSIGMA', 'REFINE_MIN_PTS', 'FACE_MIN_FRAC', 'FACE_MAX_VOTES', 'FACE_MAX_CAND', ...
    'SIGMA_FLOOR_SGRID', 'SPLIT_DISK_METHOD', 'SPLIT_DISK_EXACT_MAX', 'SPLIT_DISK_GRID_DIV', 'RESIDUAL_FACE_ENABLED'};
params_stage1 = sub_struct(params, STAGE1_NAMES);
params_stage2 = sub_struct(params, STAGE2_NAMES);
fprintf('=== S3 SURFACE PATCHES  (v%s) ===\n', SCRIPT_VERSION);
fprintf('S1    : %s\nS2    : %s\nOutput: %s\nRUN_STAGE = %d\n', S1_FILE, S2_FILE, OUTPUT_DIR, RUN_STAGE);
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
isS = lab == 1 & cid > 0;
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
identity = struct('s1_file', S1_FILE, 's2_file', S2_FILE, 'n_points', n, 'n_structure', n_structure, ...
                  'struct_cid', int32(cid .* isS));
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
    knn_idx = zeros(numel(struct_idx), NORMAL_K, 'int32');
    row_of = zeros(n, 1);  row_of(struct_idx) = 1:numel(struct_idx);
    eig_check = struct('n', 0, 'max_normal_deg', 0, 'max_rel_lambda', 0);
    for c = clusters
        gi = find(isS & cid == c);  m = numel(gi);
        if m < 3
            fprintf('  cluster %d: %d points (< 3) - no normals, left unassigned\n', c, m);
            log1(end + 1, :) = {sprintf('3.1 normals cluster %d', c), m, 0, 0, 'fewer than 3 points: skipped'};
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
                    kc, r_k, r_k / s_grid, median(F.surface_variation, 'omitnan'))};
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
if RUN_STAGE <= 2
    t2 = tic;
    log2 = {};
    row_of = zeros(n, 1);  row_of(struct_idx) = 1:numel(struct_idx);
    qn_test = qn_selftest(QN_CONST);
    fprintf('\n[ 3.2 REGION GROWING ]  THETA = %g deg (%s reference), CD_th = median + 2 Qn, ED_th = median, min region %d pts\n', ...
            THETA_DEG, THETA_REF, MIN_REGION_PTS);
    fprintf('  Qn self-test: constant -> %.3g | N(0,1), n = 51: mean %.3f (asymptotic constant, no finite-sample factor) | n = 2001: %.3f\n', ...
            qn_test.constant, qn_test.gauss_51, qn_test.gauss_2001);
    region_pre = zeros(n, 1);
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
                    median(edt, 'omitnan') / s_grid, ginfo.n_dissolved, MIN_REGION_PTS, ginfo.n_dissolved_pts)};
    end
    n_regions_grown = r_off;
    sigma_floor = SIGMA_FLOOR_SGRID * s_grid;
    sigma_loc_raw = local_sigma(P, isS, knn_idx, row_of, knn_k_eff, SIGMA_LOCAL_K);
    sigma_loc = max(sigma_loc_raw, sigma_floor);
    fprintf('  sigma_loc (1.4826 MAD of each point''s residual to its %d-NN plane) = %.4f m (%.2f s_grid; floor %.2f s_grid%s); sigma_S2 = %.4f m\n', ...
            SIGMA_LOCAL_K, sigma_loc, sigma_loc / s_grid, SIGMA_FLOOR_SGRID, ternary_str(~(sigma_loc_raw >= sigma_floor), ' BINDS', ''), sigma_s2);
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
    [normals_f, curv_f] = subset_normals(P, isS, knn_idx, row_of, knn_k_eff, FACE_K);
    face_cfg = struct('angle', THETA_DEG, 'thr', FACE_KSIGMA * sigma_loc, 'min_region', MIN_REGION_PTS, ...
                      'min_frac', FACE_MIN_FRAC, 'r_link', r_link, 'max_votes', FACE_MAX_VOTES, 'max_cand', FACE_MAX_CAND, ...
                      'min_pts', SPLIT_MIN_PTS);
    fprintf('\n[ 3.2c PLANARITY GUARD: FACE SPLIT ]  sequential planes, band %.4f m (%g sigma_loc, %.2f s_grid), components at %.3f m (%.1f s_grid)\n', ...
            face_cfg.thr, FACE_KSIGMA, face_cfg.thr / s_grid, r_link, SPLIT_LINK_SGRID);
    [face_raw, finfo] = face_split_all(P, member_patch, normals_f, curv_f, face_cfg, FACE_SPLIT_ENABLED);
    n_between = sum(member_patch > 0 & face_raw == 0);
    assign_step = zeros(n, 1, 'uint8');
    assign_step(face_raw > 0) = 1;
    fprintf('  %d sub-patches -> %d planar faces (%d planes) | %d points on no plane / in small pieces -> a face of their own sub-patch (after the joints)\n', ...
            sinfo.n_sub, numel(unique(face_raw(face_raw > 0))), finfo.n_modes, n_between);
    log2(end + 1, :) = {'3.2c face split', sum(member_patch > 0), sum(face_raw > 0), numel(unique(face_raw(face_raw > 0))), ...
        sprintf('planarity guard (v1.0): sequential planes in each sub-patch (band %g sigma_loc = %.4f m = %.2f s_grid, hypotheses = flattest points with k = %d normals, >= max(%d, %.0f %% of the piece)), components at %.3f m = %.1f s_grid; %d planes; %d off-plane points -> a face of the same sub-patch; enabled = %d', ...
                FACE_KSIGMA, face_cfg.thr, face_cfg.thr / s_grid, FACE_K, MIN_REGION_PTS, 100 * FACE_MIN_FRAC, r_link, SPLIT_LINK_SGRID, finfo.n_modes, n_between, FACE_SPLIT_ENABLED)};
    sigma_pre_raw = region_sigma(P, face_raw, SIGMA_MIN_PTS, sigma_loc);
    sigma_pre = max(sigma_pre_raw, sigma_floor);
    fprintf('  sigma_pre (median over faces >= %d pts of 1.4826 MAD of plane residuals) = %.4f m (%.2f s_grid; floor %.2f s_grid%s)\n', ...
            SIGMA_MIN_PTS, sigma_pre, sigma_pre / s_grid, SIGMA_FLOOR_SGRID, ternary_str(~(sigma_pre_raw >= sigma_floor), ' BINDS', ''));
    [face_raw, n_off_face] = clean_faces(P, face_raw, curv_f, JOINT_PLANE_KSIGMA * sigma_pre);
    assign_step(assign_step == 1 & face_raw == 0) = 0;
    fprintf('  face clean-up: %d points > %.4f m (%g sigma_pre) off their face plane (fit on the flatter half) returned to the pool\n', ...
            n_off_face, JOINT_PLANE_KSIGMA * sigma_pre, JOINT_PLANE_KSIGMA);
    joint_plane_thr = JOINT_PLANE_KSIGMA * sigma_pre;
    [member_patch, face_raw, sinfo.n_joint_assigned] = attach_joints(P, region_pre, member_patch, face_raw, is_joint, split_cfg, joint_plane_thr);
    assign_step(face_raw > 0 & assign_step == 0) = 3;
    fprintf('  JOINT points: %d of %d attached (face growth: adjacent at %.3f m, within %.4f m of the face plane, inside the sub-patch strip +%.4f m)\n', ...
            sinfo.n_joint_assigned, sum(is_joint), r_link, joint_plane_thr, split_cfg.joint_tol);
    log2(end + 1, :) = {'3.2c joint attach', sum(is_joint), sinfo.n_joint_assigned, numel(unique(face_raw(face_raw > 0))), ...
        sprintf('candidates = sub-patch strips (p95 half-width + %g sigma_loc = %.4f m, axial p2-p98 +- %g r_d = %.3f m); one strip -> that sub-patch; contested -> face growth (adjacent at %.3f m, |d to face plane| <= %g sigma_pre = %.4f m, nearest plane wins), then constrained label propagation', ...
                SPLIT_JOINT_KSIGMA, split_cfg.joint_tol, JOINT_AXIAL_RD, split_cfg.axial_ext, r_link, JOINT_PLANE_KSIGMA, joint_plane_thr)};
    [face_raw, n_pool_assigned] = assign_pool_to_faces(P, member_patch, face_raw, r_link, knn_idx, row_of);
    assign_step(face_raw > 0 & assign_step == 0) = 2;
    fprintf('  off-plane / joint points assigned to a face of their own sub-patch: %d\n', n_pool_assigned);
    [face_raw, n_refined, n_new_faces, off_left] = refine_faces(P, member_patch, face_raw, assign_step, normals_f, curv_f, ...
                                                      JOINT_PLANE_KSIGMA * sigma_pre, setfield(face_cfg, 'min_region', REFINE_MIN_PTS));
    fprintf('  plane refinement: %d off-plane points -> %d new faces\n', n_refined, n_new_faces);
    log2(end + 1, :) = {'3.2c plane refine', sum(face_raw > 0), n_refined, numel(unique(face_raw(face_raw > 0))), ...
        sprintf('points placed by the pool step > %g sigma_pre = %.4f m off their face plane -> sequential planes within the same sub-patch (band %.4f m): %d new faces', ...
                JOINT_PLANE_KSIGMA, JOINT_PLANE_KSIGMA * sigma_pre, face_cfg.thr, n_new_faces)};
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
    [patch_raw, n_small1, n_small1_pts] = drop_small_patches(patch_raw, MIN_REGION_PTS);
    assign_step(patch_raw == 0) = 0;  member_patch(patch_raw == 0) = 0;
    n_before_left = sum(patch_raw > 0);
    moved_left = zeros(1, 0);
    if ABSORB_ENABLED
        piece_of = zeros(max([patch_raw; 0]), 1);
        k_ = patch_raw > 0 & member_patch > 0;  piece_of(patch_raw(k_)) = member_patch(k_);
        no_target = false(max([patch_raw; 0]), 1);  no_target(res_ids) = true;
        [patch_raw, moved_left] = absorb_leftovers(P, isS, patch_raw, knn_idx, row_of, ABSORB_KSIGMA * sigma_pre, r_abs, ABSORB_MAX_PASSES, no_target);
        k_ = patch_raw > 0 & assign_step == 0;
        member_patch(k_) = piece_of(patch_raw(k_));
    end
    assign_step(patch_raw > 0 & assign_step == 0) = 4;
    n_left_faces = 0;
    if ABSORB_ENABLED
        for c = clusters
            U = find(isS & cid == c & patch_raw == 0);
            if numel(U) < MIN_REGION_PTS, continue; end
            lab = face_split(P(U, :), normals_f(U, :), curv_f(U), setfield(face_cfg, 'min_frac', 0), 900 + c);
            ok = lab > 0;
            patch_raw(U(ok)) = lab(ok) + max([patch_raw; 0]);
            member_patch(U(ok)) = lab(ok) + max([member_patch; 0]);
            n_left_faces = n_left_faces + max([lab; 0]);
        end
    end
    assign_step(patch_raw > 0 & assign_step == 0) = 5;
    fprintf('  leftover faces: %d new patches (%d pts) from still-unassigned points (normal modes + components, >= %d pts)\n', ...
            n_left_faces, sum(assign_step == 5), MIN_REGION_PTS);
    fprintf('  leftovers: %d faces < %d pts returned to the pool (%d pts); nearest patch point within %.3f m and |d to that patch''s plane| <= %.1f sigma_pre = %.4f m (residual faces excluded): moved per pass %s; %d remain unassigned\n', ...
            n_small1, MIN_REGION_PTS, n_small1_pts, r_abs, ABSORB_KSIGMA, ABSORB_KSIGMA * sigma_pre, mat2str(moved_left), sum(isS & patch_raw == 0));
    log2(end + 1, :) = {'3.2b leftover absorb', sum(isS) - n_before_left, sum(patch_raw > 0) - n_before_left, numel(unique(patch_raw(patch_raw > 0))), ...
        sprintf('%d faces < %d pts -> pool (%d pts); nearest patch point within %.3f m = %.1f s_grid, |d to the patch PCA plane| <= %.1f x sigma_pre = %.4f m = %.2f s_grid (not into residual faces); moved per pass %s; %d leftover faces; enabled = %d', ...
                n_small1, MIN_REGION_PTS, n_small1_pts, r_abs, ABSORB_R_SGRID, ABSORB_KSIGMA, ABSORB_KSIGMA * sigma_pre, ABSORB_KSIGMA * sigma_pre / s_grid, mat2str(moved_left), n_left_faces, ABSORB_ENABLED)};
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

function [s1, s2] = newest_s2_pair(outputs_root)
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
            fprintf('    %s  %s%s\n', datestr(d(j).datenum, 'yyyy-mm-dd HH:MM'), d(j).folder, ternary_str(i == 1, '   <-- selected', ''));
        end
    end
end

function p = canon_path(p)
    p = strrep(char(p), '/private/', '/');
end

function S = sub_struct(params, names)
    S = struct();
    for i = 1:numel(names), S.(names{i}) = params.(names{i}); end
end

function C = load_checkpoint(fpath, identity, params_stage1, names1, stage, run_stage)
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

function [lam, nrm] = neighbourhood_eig(Pc, N)
    m = size(N, 1);  lam = nan(m, 3);  nrm = nan(m, 3);
    bs = 20000;
    for s = 1:bs:m
        r = (s:min(m, s + bs - 1))';
        Nr = N(r, :);  kk = size(Nr, 2);
        X = reshape(Pc(Nr, 1), [], kk);  Y = reshape(Pc(Nr, 2), [], kk);  Z = reshape(Pc(Nr, 3), [], kk);
        X = X - X(:, 1);  Y = Y - Y(:, 1);  Z = Z - Z(:, 1);
        ex = X - mean(X, 2);  ey = Y - mean(Y, 2);  ez = Z - mean(Z, 2);
        C = zeros(3, 3, numel(r));
        C(1, 1, :) = mean(ex .* ex, 2);  C(2, 2, :) = mean(ey .* ey, 2);  C(3, 3, :) = mean(ez .* ez, 2);
        C(1, 2, :) = mean(ex .* ey, 2);  C(1, 3, :) = mean(ex .* ez, 2);  C(2, 3, :) = mean(ey .* ez, 2);
        C(2, 1, :) = C(1, 2, :);  C(3, 1, :) = C(1, 3, :);  C(3, 2, :) = C(2, 3, :);
        [V, D] = pageeig(C);
        d = [squeeze(D(3, 3, :)), squeeze(D(2, 2, :)), squeeze(D(1, 1, :))];
        if numel(r) == 1, d = reshape(d, 1, 3); end
        lam(r, :) = max(d, 0);
        nrm(r, :) = reshape(V(:, 1, :), 3, [])';
    end
end

function [nrm, curv] = subset_normals(P, isS, knn_idx, row_of, k_eff, k)
    n = size(P, 1);  nrm = nan(n, 3);  curv = nan(n, 1);
    ii = find(isS & k_eff >= 2);
    if isempty(ii), return; end
    kk = min(k, size(knn_idx, 2));
    kr = min(kk, k_eff(ii));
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
        cols = ks + 1;  cnt = cols;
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
        ev = max([reshape(D(1, 1, :), [], 1), reshape(D(2, 2, :), [], 1), reshape(D(3, 3, :), [], 1)], 0);
        e = ev ./ max(sum(ev, 2), eps);  el = e .* log(e);  el(e <= 0) = 0;
        H = reshape(-sum(el, 2), nq, nk);
        curv = reshape(ev(:, 1) ./ max(sum(ev, 2), eps), nq, nk);
        Nv = reshape(V(:, 1, :), 3, [])';
        [~, j] = min(H, [], 2);
        jK = find(ks == K);
        pk = sub2ind([nq nk], (1:nq)', j);  pK = sub2ind([nq nk], (1:nq)', repmat(jK, nq, 1));
        kopt = [kopt; ks(j)'];
        ang = [ang; acosd(min(1, abs(sum(Nv(pk, :) .* Nv(pK, :), 2))))];
        c50 = [c50; curv(pK)];  cko = [cko; curv(pk)];
        r50 = [r50; Dk(:, K)];  rko = [rko; Dk(sub2ind(size(Dk), (1:nq)', ks(j)'))];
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

function NBl = local_nbrs(NBg, gi, n)
    loc = zeros(n, 1);  loc(gi) = 1:numel(gi);
    NBl = loc(double(NBg));
    NBl = reshape(NBl, size(NBg));
end

function q = qn_scale(X, qn_const)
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
    rs = RandStream('mt19937ar', 'Seed', 5);
    T.constant = qn_scale(3 * ones(1, 51), qn_const);
    T.gauss_51 = mean(qn_scale(randn(rs, 400, 51), qn_const));
    T.gauss_2001 = qn_scale(randn(rs, 1, 2001), qn_const);
    if T.constant ~= 0 || abs(T.gauss_2001 - 1) > 0.1
        error('S3_SurfacePatches: qn_scale self-test failed (constant %g, gaussian %g).', T.constant, T.gauss_2001);
    end
end

function [reg, cd_th, ed_th, info] = grow_regions(Pc, NB, Nrm, curv, theta, ref, upd, min_pts, qn_const)
    m = size(Pc, 1);  k = size(NB, 2);
    valid = all(isfinite(Nrm), 2) & isfinite(curv);
    dx = reshape(Pc(NB, 1), m, k) - Pc(:, 1);
    dy = reshape(Pc(NB, 2), m, k) - Pc(:, 2);
    dz = reshape(Pc(NB, 3), m, k) - Pc(:, 3);
    ED = sqrt(dx.^2 + dy.^2 + dz.^2);
    CD = abs(dx .* Nrm(:, 1) + dy .* Nrm(:, 2) + dz .* Nrm(:, 3));
    cd_th = median(CD, 2) + 2 * qn_scale(CD, qn_const);
    ed_th = median(ED, 2);
    geo = CD <= cd_th & ED <= ed_th;
    cosT = abs(reshape(Nrm(NB, 1), m, k) .* Nrm(:, 1) + reshape(Nrm(NB, 2), m, k) .* Nrm(:, 2) + ...
               reshape(Nrm(NB, 3), m, k) .* Nrm(:, 3));
    cmin = cosd(theta);
    accT = (geo & cosT >= cmin)';
    geoT = geo';  NBt = NB';
    key = curv;  key(~valid) = Inf;
    [~, order] = sortrows([key, (1:m)']);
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
        if tail < min_pts
            reg(queue(1:tail)) = 0;  r = r - 1;  n_dis = n_dis + 1;
        end
    end
    n_dis_pts = sum(valid & reg == 0);
    info = struct('n_regions', r, 'n_dissolved', n_dis, 'n_dissolved_pts', n_dis_pts);
end

function sigma = region_sigma(P, reg, min_pts, fallback)
    ids = unique(reg(reg > 0));  v = [];
    for r = ids'
        ii = find(reg == r);
        if numel(ii) < min_pts, continue; end
        [~, V, mu] = sorted_eig(P(ii, :));
        res = (P(ii, :) - mu) * V(:, 3);
        v(end + 1) = 1.4826 * median(abs(res - median(res)));
    end
    if isempty(v), sigma = fallback; else, sigma = median(v); end
end

function [reg, moved] = absorb_points(P, isS, cid, reg, knn_idx, row_of, k_eff, Nrm, cd_th, sig_thr, r_abs, max_pass)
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
            M = M & reshape(reg(NBs), size(NBs)) == tr;
            d = local_plane_dist(P, U, NBs, M, j, Nrm);
            thr = max(cd_th(U), sig_thr);  thr(~isfinite(thr)) = sig_thr;
            acc = d <= thr;
            new = [new; U(acc), tr(acc)];
        end
        if isempty(new), break; end
        reg(new(:, 1)) = new(:, 2);
        moved(end + 1) = size(new, 1);
    end
end

function [reg, moved] = absorb_leftovers(P, isS, reg, knn_idx, row_of, thr, r_abs, max_pass, no_target)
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
        moved(end + 1) = sum(acc);
    end
end

function [mu, nv] = group_planes(X, g, ng)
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
    d = abs(-mx .* nv(:, 1) - my .* nv(:, 2) - mz .* nv(:, 3));
    few = cnt < 3;
    if any(few)
        nj = Nrm(j(few), :);
        dj = abs(sum((P(U(few), :) - P(j(few), :)) .* nj, 2));
        dj(~isfinite(dj)) = Inf;
        d(few) = dj;
    end
end

function sigma = local_sigma(P, isS, knn_idx, row_of, k_eff, k)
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
    n_moved = 0;  n_new = 0;  left = zeros(0, 1);
    next = max([face; 0]);
    q = find(face > 0 & step == 2);
    if isempty(q), return; end
    fids = unique(face(face > 0 & step == 1));
    if isempty(fids)
        off = q;
    else
        [cmu, cnv] = group_planes(P(face > 0 & step == 1, :), face(face > 0 & step == 1), max(face));
        d = abs(sum((P(q, :) - cmu(face(q), :)) .* cnv(face(q), :), 2));
        off = q(~(d <= thr));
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
    n_res = 0;  n_res_pts = 0;  res_ids = zeros(0, 1);
    if isempty(left), return; end
    step(left) = 6;
    if ~make_faces, return; end
    next = max([face; 0]);
    [ss, o] = sort(sub(left));  lf = left(o);
    brk = [0; find(diff(ss)); numel(ss)];
    for b = 1:numel(brk) - 1
        io = lf(brk(b) + 1:brk(b + 1));
        if ss(brk(b) + 1) <= 0 || numel(io) < min_pts, continue; end
        next = next + 1;  face(io) = next;  res_ids(end + 1, 1) = next;
        n_res = n_res + 1;  n_res_pts = n_res_pts + numel(io);
    end
end

function [raw, n_drop, n_pts] = drop_small_patches(raw, min_pts)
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
    nr = size(X, 1);  lab = zeros(nr, 1);  n_planes = 0;
    ok = all(isfinite(Nrm), 2) & isfinite(curv);
    if nr < cfg.min_region || sum(ok) < 3, return; end
    v = find(ok & curv <= median(curv(ok)));
    h = v(subsample_idx(numel(v), cfg.max_cand, 2000 + seed));
    Hn = Nrm(h, :);  Hd = sum(Hn .* X(h, :), 2);
    sc = subsample_idx(nr, cfg.max_votes, 1000 + seed);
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
        planes(end + 1, :) = [nv d0];
        plab(inl) = size(planes, 1);  alive(inl) = false;
        par = abs(Hn * nv') >= cosA & abs(Hd .* sign(Hn * nv') - d0) <= 2 * cfg.thr;
        valid(par) = false;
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
    nr = size(X3, 1);
    info = struct('n_joint_assigned', 0, 'n_small_merged', 0, 'n_small_dropped', 0, 'n_small_dropped_pts', 0, 'all_joint', 0, ...
                  'disk_how', '', 'disk_cand', 0);
    [~, V, mu] = sorted_eig(X3);
    UV = (X3 - mu) * V(:, 1:2);
    [Mo, info.disk_how, info.disk_cand] = disk_sums(UV, cfg.r_d, [ones(nr, 1), UV, UV.^2, UV(:, 1) .* UV(:, 2)], cfg);
    dcfg = cfg;  dcfg.disk_method = info.disk_how;
    cnt = Mo(:, 1);
    mu_u = Mo(:, 2) ./ cnt;  mu_v = Mo(:, 3) ./ cnt;
    cuu = Mo(:, 4) ./ cnt - mu_u.^2;  cvv = Mo(:, 5) ./ cnt - mu_v.^2;  cuv = Mo(:, 6) ./ cnt - mu_u .* mu_v;
    tr = (cuu + cvv) / 2;  dd = sqrt(((cuu - cvv) / 2).^2 + cuv.^2);
    l1 = tr + dd;  l2 = max(tr - dd, 0);
    L = 1 - l2 ./ max(l1, eps);  L(l1 <= eps) = 0;
    phi = mod(0.5 * atan2d(2 * cuv, cuu - cvv), 180);
    c2 = cosd(2 * phi);  s2 = sind(2 * phi);
    Ms = disk_sums(UV, cfg.r_d, [c2, s2], dcfg);
    Rb = min(sqrt(Ms(:, 1).^2 + Ms(:, 2).^2) ./ cnt, 1);
    spread = 0.5 * sqrt(-2 * log(max(Rb, 1e-12))) * 180 / pi;
    joint = L < cfg.L_min | spread > cfg.spread | cnt < 3;
    dg = struct('L', L, 'phi', phi, 'spread', spread, 'cnt', cnt);
    [A, B] = pairs_within(UV, cfg.r_link);
    [adj_ptr, adj_idx] = csr([A; B], [B; A], nr);
    sub = zeros(nr, 1);
    if all(joint)
        info.all_joint = 1;  sub(:) = 1;  joint(:) = false;
        return
    end
    if strcmp(cfg.method, 'histogram')
        sub = histogram_split(phi, joint, adj_ptr, adj_idx, cfg);
    else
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
    [sub, info] = merge_small(sub, phi, c2, s2, adj_ptr, adj_idx, cfg, info);
    joint = joint | sub == 0;
    sub = compact_ids(sub);
end

function sub = histogram_split(phi, joint, adj_ptr, adj_idx, cfg)
    edges = 0:5:180;  h = histcounts(phi(~joint), edges);
    hs = h + 0.5 * circshift(h, 1) + 0.5 * circshift(h, -1);
    pk = find(islocalmax([hs(end) hs hs(1)]));  pk = pk - 1;  pk = pk(pk >= 1 & pk <= numel(hs));
    pk = pk(hs(pk) >= max(1, 0.02 * sum(h)));
    if isempty(pk), [~, pk] = max(hs); end
    modes = edges(pk) + 2.5;
    dm = axial_diff(phi, modes);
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

function [sub, info] = merge_small(sub, phi, c2, s2, adj_ptr, adj_idx, cfg, info)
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
        if ~changed, break; end
    end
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
    n_att = 0;
    rid = unique(region(joint & sub == 0 & region > 0));
    for r = rid'
        ii = find(region == r);
        jl = find(joint(ii) & sub(ii) == 0);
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
        one = sum(cand, 2) == 1;
        [~, qone] = max(cand(one, :), [], 2);
        sl(jl(one)) = ids(qone);
        cand(one, :) = false;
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
        jrow = zeros(numel(ii), 1);  jrow(jl) = 1:numel(jl);
        [A, B] = pairs_within(P(ii, :), cfg.r_link);
        E = [A B; B A];
        E = E(jrow(E(:, 2)) > 0, :);
        claimed = fl > 0 & sl > 0;
        for it = 1:1000
            e = E(claimed(E(:, 1)) & ~claimed(E(:, 2)), :);
            if isempty(e), break; end
            f = reshape(fmap(fl(e(:, 1))), [], 1);  t = e(:, 2);  jt = reshape(jrow(t), [], 1);
            okc = reshape(cand(sub2ind(size(cand), jt, reshape(fsub(f), [], 1))), [], 1);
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
    d = abs(mod(a - b + 90, 180) - 90);
end

function [ptr, idx] = csr(I, J, n)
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
    pid = zeros(size(raw));
    ids = unique(raw(raw > 0));
    if isempty(ids), return; end
    sz = accumarray(raw(raw > 0), 1);  first = accumarray(raw(raw > 0), find(raw > 0), [], @min);
    cl = accumarray(raw(raw > 0), cid(raw > 0), [], @min);
    [~, o] = sortrows([cl(ids), -sz(ids), first(ids)]);
    map = zeros(max(ids), 1);  map(ids(o)) = 1:numel(ids);
    pid(raw > 0) = map(raw(raw > 0));
end

function cl = cluster_frames(P, isS, cid, clusters)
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
    ord_members = cell(np, 1);
    if np > 0
        [~, o] = sort(pid);  o = o(pid(o) > 0);
        brk = [0; find(diff(pid(o))); numel(o)];
        for p = 1:np, ord_members{p} = sort(o(brk(p) + 1:brk(p + 1))); end
    end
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
        col.pca_rms_m(p) = sqrt(moment_l3(m, mom.S(p, :), mom.SS(p, :)));
        col.centroid_x(p) = c0(1);  col.centroid_y(p) = c0(2);  col.centroid_z(p) = c0(3);
        col.joint_frac(p) = mean(is_joint(ii));  col.n_joint_absorbed(p) = sum(is_joint(ii));
        col.n_off_plane(p) = sum(step(ii) == 6);  col.off_plane_frac(p) = col.n_off_plane(p) / m;
        rp = region_pre(ii);  rp = rp(rp > 0);
        if ~isempty(rp), col.pre_split_region_id(p) = mode(rp); end
        if m < 3
            flag(p) = "LOW_POINTS;LOW_CONF";  face(p) = "undefined";  col.confidence(p) = 0;  continue
        end
        [ev, V, mu] = sorted_eig(Q);  w = V(:, 3)';
        res = (Q - mu) * w';  inl = abs(res) <= thr;
        for it = 1:cfg.max_iter
            if sum(inl) < 3, break; end
            [evi, Vi, mui] = sorted_eig(Q(inl, :));
            ev = evi;  mu = mui;  w = Vi(:, 3)';
            res = (Q - mu) * w';  inl2 = abs(res) <= thr;
            if isequal(inl2, inl), break; end
            inl = inl2;
        end
        dc = w * (c0 - cl.centroid(cluster(p), :))';
        if ~isfinite(dc) || abs(dc) < s_grid
            [~, k] = max(abs(w));  if w(k) < 0, w = -w; end
        elseif dc < 0
            w = -w;
        end
        col.rms_m(p) = sqrt(mean(res.^2));  col.inlier_ratio(p) = mean(inl);
        col.normal_x(p) = w(1);  col.normal_y(p) = w(2);  col.normal_z(p) = w(3);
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
        ncond = sqrt(ev(2) / max(ev(3), eps));
        degen = ev(2) <= 1e-6 * ev(1) || lv < s_grid;
        col.normal_cond(p) = ncond;
        if degen || ncond < cfg.cond_min
            face(p) = "undefined";
        elseif col.angle_to_struct_normal_deg(p) <= cfg.front_tol
            face(p) = "front";
        elseif acosd(min(1, abs(w(3)))) <= cfg.front_tol
            face(p) = "top";
        else
            face(p) = "side";
        end
        sup = min(1, sqrt(m / max(0.1 * rho * lu * max(lv, s_grid), eps)));
        pla = min(max(1 - col.rms_m(p) / (3 * sigma_s3), 0), 1);
        if degen, pla = 0; end
        cnr = min(1, max(0, (ncond - 1) / 2));
        comp5 = min(max([sup, pla, col.inlier_ratio(p), col.linearity_2d(p), cnr], 0), 1);
        col.conf_support(p) = sup;  col.conf_planarity(p) = pla;  col.conf_normal(p) = cnr;
        col.confidence(p) = prod(comp5)^(1 / 5);
        f = strings(0);
        if m < 2 * cfg.min_region,            f(end + 1) = "LOW_POINTS"; end
        if col.rms_m(p) > 2 * sigma_s3,       f(end + 1) = "HIGH_RMS"; end
        if col.inlier_ratio(p) < 0.8,         f(end + 1) = "LOW_INLIER"; end
        if col.joint_frac(p) > 0.3,           f(end + 1) = "JOINT_HEAVY"; end
        if col.elongation(p) < 2,             f(end + 1) = "NOT_ELONGATED"; end
        if col.confidence(p) < cfg.min_conf,  f(end + 1) = "LOW_CONF"; end
        if col.off_plane_frac(p) >= cfg.nonplanar_frac && col.n_off_plane(p) >= cfg.min_region
                                              f(end + 1) = "NON_PLANAR"; end
        if ncond < cfg.cond_flag,             f(end + 1) = "ILL_COND_NORMAL"; end
        if degen,                             f(end + 1) = "DEGENERATE_PLANE"; end
        flag(p) = strjoin(f, ";");
    end
    T = table((1:np)', cluster, 'VariableNames', {'patch_id', 'cluster_id'});
    for f = fieldnames(col)', T.(f{1}) = col.(f{1}); end
    T.face_class = face;  T.review_flag = flag;
    T = movevars(T, {'n_points'}, 'After', 'cluster_id');
    pf = struct('sigma_s3', sigma_s3, 'sigma_source', src, 'members', {ord_members}, 'mom', mom);
end

function l3 = moment_l3(m, S, SS)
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
        a = 0;
    end
end

function A = patch_adjacency(P, pid, cid, r, T, pf)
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
    undef = T.face_class == "undefined";
    ang(undef(na) | undef(nb)) = NaN;
    gap = sqrt(sum((C(na, :) - C(nb, :)).^2, 2));
    dang = acosd(min(1, abs(sum(U(na, :) .* U(nb, :), 2))));
    poff = abs(sum((C(nb, :) - C(na, :)) .* N(na, :), 2));
    mo = pf.mom;  ne = numel(na);  urms = nan(ne, 1);
    for e = 1:ne
        m = mo.n(na(e)) + mo.n(nb(e));
        S = mo.S(na(e), :) + mo.S(nb(e), :);  SS = mo.SS(na(e), :) + mo.SS(nb(e), :);
        urms(e) = sqrt(moment_l3(m, S, SS)) - max(T.pca_rms_m(na(e)), T.pca_rms_m(nb(e)));
    end
    A = table(na, nb, nc, ang, gap, urms, dang, poff, 'VariableNames', vn);
end

function [flag, off] = offset_flags(P, ~, np, pf, R, thr)
    n = size(P, 1);  flag = false(n, 1);  off = nan(n, 1);
    for p = 1:np
        ii = pf.members{p};
        if numel(ii) < 4, continue; end
        [~, V, mu] = sorted_eig(P(ii, :));
        X = (P(ii, :) - mu) * V;
        [a, b] = pairs_within(X(:, 1:2), R);
        med = group_median([a; b], X([b; a], 3), numel(ii));
        o = X(:, 3) - med;  o(~isfinite(med)) = 0;
        off(ii) = o;  flag(ii) = abs(o) > thr;
    end
end

function med = group_median(g, val, n)
    med = nan(n, 1);
    if isempty(g), return; end
    [~, o] = sortrows([g val]);  gs = g(o);  vs = val(o);
    cnt = accumarray(gs, 1, [n 1]);  last = cumsum(cnt);  first = last - cnt + 1;
    has = cnt > 0;
    lo = first + floor((cnt - 1) / 2);  hi = first + ceil((cnt - 1) / 2);
    med(has) = (vs(lo(has)) + vs(hi(has))) / 2;
end

function [D, I] = knn_exact_idx(P, q_idx, k, h)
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
    G = build_grid(P, h);
    D = inf(numel(q_idx), k);  I = zeros(numel(q_idx), k);
    qcell = G.id(q_idx);
    [qc_sorted, qord] = sort(qcell);
    brk = [0; find(diff(qc_sorted)); numel(qc_sorted)];
    for b = 1:numel(brk) - 1
        rows = qord(brk(b) + 1:brk(b + 1));
        cand = block_members(G, qc_sorted(brk(b) + 1));
        d2 = sqdist(P(q_idx(rows), :), P(cand, :));
        d2(q_idx(rows) == cand') = inf;
        m = min(k, size(d2, 2));
        [dk, ik] = mink(d2, m, 2);
        got = reshape(cand(ik), size(ik));
        got(~isfinite(dk)) = 0;
        D(rows, 1:m) = sqrt(dk);  I(rows, 1:m) = got;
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

function d2 = sqdist(Q, C)
    o = Q(1, :);
    Q = Q - o;  C = C - o;
    d2 = max(sum(Q.^2, 2) + sum(C.^2, 2)' - 2 * (Q * C'), 0);
end

function [S, how, cand_mean] = disk_sums(X, r, vals, cfg)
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
        cand_mean = sum(cnt .* sum(Cn, 2)) / n;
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
    n = size(X, 1);  nv = size(vals, 2);  S = zeros(n, nv);
    if n == 0, return; end
    g = r / div;  pad = div + 1;
    ij = floor((X(:, 1:2) - min(X(:, 1:2), [], 1)) / g) + pad;
    d1 = max(ij(:, 1)) + pad + 1;  d2 = max(ij(:, 2)) + pad + 1;
    lin = ij(:, 1) + d1 * ij(:, 2);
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

function save_qa_figure(P, isS, ~, pid, msub, region_pre, is_joint, curvature, kopt, edge_frac, T, A, cl, dataset_name, K, fpath)
    main = find(isfinite(cl.centroid(:, 1)), 1);
    if isempty(main)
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
    if any(isS), lim_pts = xy(isS, :); else, lim_pts = xy; end
    if isempty(lim_pts), lim = [-1 -1; 1 1];
    else, lim = [min(lim_pts, [], 1); max(lim_pts, [], 1)]; end
    pad = 0.03 * max(lim(2, :) - lim(1, :));
    if ~(pad > 0), pad = 0.5; end
    lim = lim + [-pad; pad];
    np = max([pid; 0]);
    pal = patch_palette(np);
    ax = nexttile(tl);  hold(ax, 'on');
    ns = ns_main;  if ns(2) < 0, ns = -ns; end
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
                    ec = [0.6 0.6 0.6];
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
    ns = ns(:)' / norm(ns);
    e1 = cross([0 0 1], ns);
    if norm(e1) < 0.3, e1 = cross([0 1 0], ns); end
    e1 = e1 / norm(e1);
    [~, k] = max(abs(e1));  if e1(k) < 0, e1 = -e1; end
    e2 = cross(ns, e1);  e2 = e2 / norm(e2);
    if e2(3) < 0, e2 = -e2; end
end

function pal = patch_palette(np)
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
