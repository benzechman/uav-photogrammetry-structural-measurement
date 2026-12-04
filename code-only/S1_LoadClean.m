clc; close all;
if exist('PIPELINE_INPUT_FILE', 'var'), input_override = PIPELINE_INPUT_FILE; else, input_override = ''; end
if exist('PIPELINE_OUTPUT_ROOT', 'var'), output_override = PIPELINE_OUTPUT_ROOT; else, output_override = ''; end
if exist('PIPELINE_PARAMS', 'var'), param_override = PIPELINE_PARAMS; else, param_override = struct(); end
clearvars -except input_override output_override param_override
t_start = tic;
SCRIPT_VERSION = '5.2';
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir), script_dir = pwd; end
cfg_pre__ = who;
INPUT_MODE   = 'folder';
INPUT_FOLDER = fullfile(script_dir, 'Pix4D Exports');
DATA_ROOT    = fullfile(script_dir, '..', '..', '3. Data Sets', 'Synthetic:Artifical');
INPUT_FILE   = fullfile(DATA_ROOT, 'V3_MODERATE', 'greenway_truss_footbridge_V3_MODERATE.xyz');
INPUT_EXTS   = {'.las', '.xyz', '.txt', '.csv', '.xlsx', '.xls'};
INPUT_SKIP_PREFIX = {'S1_', 'S2_', 'S3_', 'S4_', 'S5_', '~$', '.'};
INPUT_SKIP_WORDS  = {'summary', 'ground_truth', 'log'};
OUTPUT_ROOT = fullfile(script_dir, 'outputs');
ORIGIN_MODE   = 'auto';
ORIGIN_MANUAL = [568000.00, 3997000.00, 271.00];
GROSS_PCT   = [1 99];
GROSS_FENCE = 0.5;
DEDUP_MM = 1.0;
SPACING_SUBSAMPLE = 20000;
DENSITY_K         = 10;
SOR_ENABLED = true;
SOR_K       = 20;
SOR_KSIGMA  = 4.0;
SOR_SIGMA_FLOOR = 0.10;
ROR_ENABLED  = true;
ROR_R_FACTOR = 3.5;
ROR_MIN_NBRS = 5;
FRAG_ENABLED   = true;
FRAG_R_FACTOR  = 2.5;
FRAG_MIN_PTS   = 20;
FRAG_MIN_AREA  = 0.02;
COMPUTE_VEG_INDEX = true;
SAVE_FIGURE = true;
MIN_PTS_OUT = 200;
CFG_NAMES = setdiff(who, [cfg_pre__; {'cfg_pre__'}]);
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
STEP_NAMES   = {'C1 invalid', 'C2 gross', 'C3 duplicate', 'C4 SOR', 'C5 ROR', 'C6 fragment'};
removal_code = zeros(n_raw, 1, 'uint8');
alive        = (1:n_raw)';
log_rows     = {};
bad = ~all(isfinite(XYZ_raw), 2);
[alive, removal_code, log_rows] = apply_step(alive, bad(alive), 1, removal_code, log_rows, STEP_NAMES, '-', '-');
N_NEED = max([SOR_K, DENSITY_K]) + 1;
check_count(alive, N_NEED, 'C1 invalid rows');
switch lower(ORIGIN_MODE)
    case 'auto',   origin = floor(median(XYZ_raw(alive, :), 1));
    case 'manual', origin = ORIGIN_MANUAL(:)';
    otherwise,     error('S1_LoadClean: ORIGIN_MODE must be ''auto'' or ''manual''.');
end
P_all = XYZ_raw - origin;
fprintf('\n[ ORIGIN ] %s  X0=%.3f  Y0=%.3f  Z0=%.3f\n', ORIGIN_MODE, origin);
span = max(P_all(alive,:)) - min(P_all(alive,:));
fprintf('  Raw local spans: X=%.2f  Y=%.2f  Z=%.2f m\n', span);
if any(span > 5000), fprintf('  WARNING: span > 5 km - check CRS / mixed zones / units.\n'); end
max_abs = max(abs(P_all(alive,:)), [], 'all');
if max_abs > 1e4
    fprintf('  WARNING: local coordinates reach %.0f m from the origin - check ORIGIN_MANUAL.\n', max_abs);
end
P = P_all(alive, :);
q = prctile_base(P, GROSS_PCT);
fence = GROSS_FENCE * max(q(2,:) - q(1,:));
lo = q(1,:) - fence;   hi = q(2,:) + fence;
bad = any(P < lo | P > hi, 2);
[alive, removal_code, log_rows] = apply_step(alive, bad, 2, removal_code, log_rows, STEP_NAMES, ...
    sprintf('fence %.2f x max P%d-P%d = %.2f m', GROSS_FENCE, GROSS_PCT, fence), '-');
P = P_all(alive, :);
[~, ia] = unique(round(P * (1000 / DEDUP_MM)), 'rows', 'stable');
bad = true(numel(alive), 1);  bad(ia) = false;
[alive, removal_code, log_rows] = apply_step(alive, bad, 3, removal_code, log_rows, STEP_NAMES, ...
    sprintf('%.1f mm', DEDUP_MM), '-');
check_count(alive, N_NEED, 'C3 duplicates');
fprintf('\n[ SPACING ]\n');
P = P_all(alive, :);
[s_nn, rho, s_grid] = estimate_spacing(P, SPACING_SUBSAMPLE, DENSITY_K);
fprintf('  s_nn   = %.4f m   (median nearest-neighbour distance)\n', s_nn);
fprintf('  rho    = %.0f pts/m^2 (median local surface density, k=%d)\n', rho, DENSITY_K);
fprintf('  s_grid = %.4f m   (1/sqrt(rho); scale unit for all radii)\n', s_grid);
if ~(isfinite(s_grid) && s_grid > 0)
    error('S1_LoadClean: spacing estimate failed (s_nn = %g, rho = %g). Check the input cloud.', s_nn, rho);
end
if SOR_ENABLED
    P = P_all(alive, :);
    dbar = knn_mean_dist(P, SOR_K, s_grid);
    med  = median(dbar);
    rsig = max(1.4826 * median(abs(dbar - med)), SOR_SIGMA_FLOOR * med);
    sor_thr = med + SOR_KSIGMA * rsig;
    bad = ~(dbar <= sor_thr);
    [alive, removal_code, log_rows] = apply_step(alive, bad, 4, removal_code, log_rows, STEP_NAMES, ...
        sprintf('k=%d, thr=%.4f m', SOR_K, sor_thr), sprintf('thr=%.2f s_grid', sor_thr / s_grid));
else
    log_rows = skip_step(alive, 4, log_rows, STEP_NAMES);
end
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
raw_idx   = alive;
pts_clean = P_all(raw_idx, :);
n_pts     = size(pts_clean, 1);
if n_pts < MIN_PTS_OUT
    error('S1_LoadClean: only %d points remain (minimum %d). See removal log.', n_pts, MIN_PTS_OUT);
end
RGB_c = [];  if ~isempty(RGB_raw), RGB_c = RGB_raw(raw_idx, :); end
I_c   = [];  if ~isempty(I_raw),   I_c   = I_raw(raw_idx);      end
veg_index = [];
if COMPUTE_VEG_INDEX && ~isempty(RGB_c)
    veg_index = RGB_c(:,2) ./ max(sum(RGB_c, 2), eps);
end
[s_nn_clean, rho_clean, s_grid_clean] = estimate_spacing(pts_clean, SPACING_SUBSAMPLE, DENSITY_K);
removal_log = cell2table(log_rows, 'VariableNames', ...
    {'step', 'n_in', 'n_removed', 'n_out', 'pct_removed', 'param_m', 'param_spacing'});
fprintf('\n--- S1 REMOVAL LOG ---\n');
disp(removal_log);
fprintf('  Retained %d of %d points (%.1f%%)\n', n_pts, n_raw, 100 * n_pts / n_raw);
fprintf('  Clean spacing: s_nn=%.4f m, rho=%.0f pts/m^2, s_grid=%.4f m\n', s_nn_clean, rho_clean, s_grid_clean);
if n_pts / n_raw < 0.40
    fprintf('  !! Less than 40%% retained - check the log before running S2.\n');
end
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

function [alive, removal_code, log_rows] = apply_step(alive, bad, code, removal_code, log_rows, names, pm, ps)
    n_in = numel(alive);
    removal_code(alive(bad)) = code;
    alive = alive(~bad);
    n_rm = sum(bad);
    log_rows(end+1, :) = {names{code}, n_in, n_rm, numel(alive), 100 * n_rm / max(n_in, 1), pm, ps};
    fprintf('  %-13s removed %6d of %6d (%5.2f%%)  %s\n', names{code}, n_rm, n_in, 100 * n_rm / max(n_in, 1), pm);
end

function log_rows = skip_step(alive, code, log_rows, names)
    n = numel(alive);
    log_rows(end+1, :) = {names{code}, n, 0, n, 0, 'disabled', 'disabled'};
    fprintf('  %-13s disabled\n', names{code});
end

function check_count(alive, n_need, step)
    if numel(alive) < n_need
        error('S1_LoadClean: only %d usable points after %s (need >= %d).', numel(alive), step, n_need);
    end
end

function [XYZ, RGB, I] = split_columns(raw)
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
    raw = readmatrix(fpath, 'Sheet', 1, 'OutputType', 'double');
end

function [XYZ, RGB, I] = read_las(fpath)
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
    if bitand(fmt, 192) ~= 0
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
    n = size(P, 1);  S = sort(P, 1);
    q = zeros(numel(pcts), size(P, 2));
    for i = 1:numel(pcts)
        q(i, :) = S(min(n, max(1, round(pcts(i) / 100 * n))), :);
    end
end

function [s_nn, rho, s_grid] = estimate_spacing(P, n_sub, k)
    n = size(P, 1);
    if n > n_sub
        rs = RandStream('mt19937ar', 'Seed', 1);
        q_idx = sort(randperm(rs, n, n_sub))';
    else
        q_idx = (1:n)';
    end
    h = choose_cell(P, 6);
    D = knn_exact(P, q_idx, k, h);
    s_nn = median(D(:, 1));
    rho = median(k ./ (pi * D(:, k).^2));
    s_grid = 1 / sqrt(rho);
end

function dbar = knn_mean_dist(P, k, s_grid)
    h = max(choose_cell(P, 6), 1.5 * sqrt(k / pi) * s_grid);
    D = knn_exact(P, (1:size(P, 1))', k, h);
    dbar = mean(D, 2);
end

function D = knn_exact(P, q_idx, k, h)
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
    ext = max(P) - min(P);
    h = max(ext) / 50;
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
    lin = ijk(:,1) + dims(1) * (ijk(:,2) - 1) + dims(1) * dims(2) * (ijk(:,3) - 1);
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

function D = knn_dists(P, q_idx, k, h)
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
        d2(q_idx(rows) == cand') = inf;
        m = min(k, size(d2, 2));
        dk = sqrt(mink(d2, m, 2));
        D(rows, 1:m) = dk;
    end
end

function d2 = sqdist(Q, C)
    o = Q(1, :);
    Q = Q - o;  C = C - o;
    d2 = max(sum(Q.^2, 2) + sum(C.^2, 2)' - 2 * (Q * C'), 0);
end

function cnt = radius_count(P, r)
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
    G = build_grid(P, r);
    r2 = r^2;
    I = cell(G.nc, 1);  J = cell(G.nc, 1);
    for c = 1:G.nc
        own = cell_members(G, c);
        nb = G.nbr(c, :);  nb = nb(nb >= c);
        cand = cell2mat(arrayfun(@(x) cell_members(G, x), nb(:), 'UniformOutput', false));
        Q = P(own, :);  C = P(cand, :);
        d2 = sqdist(Q, C);
        [a, b] = find(d2 <= r2);
        a = reshape(own(a), [], 1);  b = reshape(cand(b), [], 1);
        keep = a < b | G.id(b) ~= c;
        I{c} = a(keep);  J{c} = b(keep);
    end
    n = size(P, 1);
    g = graph(vertcat(I{:}), vertcat(J{:}), [], n);
    comp = conncomp(g)';
end

function save_qa_figure(P_all, removal_code, names, dataset_name, fpath)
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
            leg{end+1} = sprintf('%s (%d%s)', names{s}, sum(m), out_note(m));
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
