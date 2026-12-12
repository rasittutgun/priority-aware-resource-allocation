function make_figures()
% MAKE_FIGURES  All evaluation figures from output/results.csv and
%   output/results_latq.mat. Output: output/figures/fig_*.pdf and .eps.
%   Points are means over seeds; error bars are 95% confidence intervals
%   (Student t). Every series has a fixed
%   color, marker and line style (readable in grayscale print). Legends sit
%   in a strip below the plots so they never cover data.
%   Each figure is drawn separately: a failure in one is reported (FIGURE
%   ERROR) and does not stop the others.

  T = read_results(fullfile('output', 'results.csv'));
  figdir = fullfile('output', 'figures');
  if ~exist(figdir, 'dir'), mkdir(figdir); end
  set(0, 'defaultfigurevisible', 'off');

  names = {'Proposed', 'Proposed (lmin=2)', 'Proposed (v1)', 'FCFS-DAMA', ...
           'Round-Robin', 'Strict Priority', 'Prop. Fair', 'EDF'};
  labels = {'Proposed (ℓ_{min}=1)', 'Proposed (ℓ_{min}=2)', 'GEV', ...
            'FCFS-DAMA', 'Round-Robin', 'Strict priority', 'Prop. fair', 'EDF'};
  st = series_styles();
  failed = {};

  % ---- Fig. A: delivery ratio per class vs load ----------------------------
  try
    [f, W, H, S] = new_fig(7.0, 2.9, 2);
    ttl = {'Class 1', 'Class 2', 'Class 3'};
    for c = 1:3
      panel(3, c, W, H, S); hold on;
      for s = 1:numel(names)
        m = strcmp(T.exp, 'main') & strcmp(T.scheme, names{s});
        [x, y, ci] = agg(T.rho(m), T.(sprintf('pdr%d', c))(m));
        plot_series(x, y, ci, st(s));
      end
      style_axes('Offered load \rho', ylab_if(c == 1, 'Packet delivery ratio'));
      title(ttl{c}, 'FontSize', 8); ylim([0 1.02]); xlim([0.65 2.05]);
    end
    legend_strip(labels, st, H, S, 4);
    save_fig(f, 'fig_A_pdr_per_class');
  catch err
    failed{end + 1} = ['A: ' err.message]; close all;
  end

  % ---- Fig. B: overall PDR vs load ------------------------------------------
  try
    [f, W, H, S] = new_fig(3.5, 3.4, 3);
    panel(1, 1, W, H, S); hold on;
    for s = 1:numel(names)
      m = strcmp(T.exp, 'main') & strcmp(T.scheme, names{s});
      [x, y, ci] = agg(T.rho(m), T.pdr(m));
      plot_series(x, y, ci, st(s));
    end
    xr = 0.65:0.05:2.05;
    plot(xr, min(1, 1 ./ xr), ':', 'Color', [0.55 0.55 0.55], 'LineWidth', 1);
    style_axes('Offered load \rho', 'PDR, all classes');
    xlim([0.65 2.05]); ylim([0.45 1.02]);
    ref = struct('color', [0.55 0.55 0.55], 'marker', 'none', 'line', ':', 'width', 1);
    legend_strip([labels, {'min(1, 1/\rho)'}], [st, ref], H, S, 3);
    save_fig(f, 'fig_B_pdr_total');
  catch err
    failed{end + 1} = ['B: ' err.message]; close all;
  end

  % ---- Fig. C: Jain's index vs load ---------------------------------------
  try
    [f, W, H, S] = new_fig(3.5, 3.4, 3);
    panel(1, 1, W, H, S); hold on;
    for s = 1:numel(names)
      m = strcmp(T.exp, 'main') & strcmp(T.scheme, names{s});
      [x, y, ci] = agg(T.rho(m), T.jain(m));
      plot_series(x, y, ci, st(s));
    end
    style_axes('Offered load \rho', 'Jain''s fairness index');
    xlim([0.65 2.05]); ylim([0.5 1.02]);
    legend_strip(labels, st, H, S, 3);
    save_fig(f, 'fig_C_jain');
  catch err
    failed{end + 1} = ['C: ' err.message]; close all;
  end

  % ---- Fig. D: latency CDF, classes 1 and 3, rho = 1.15 ---------------------
  try
    L = load(fullfile('output', 'results_latq.mat')); LQ = L.LQ;
    [f, W, H, S] = new_fig(7.0, 2.9, 2);
    cls = [1 3];
    for k = 1:2
      c = cls(k);
      panel(2, k, W, H, S); hold on;
      for s = 1:numel(names)
        sel = arrayfun(@(q) strcmp(q.exp, 'main') && strcmp(q.scheme, names{s}) && ...
                      abs(q.rho - 1.15) < 1e-6, LQ);
        if ~any(sel), continue; end
        Qs = arrayfun(@(q) q.Q(c, :), LQ(sel), 'UniformOutput', false);
        Qm = mean(cell2mat(Qs(:)), 1);               % mean percentile curve over seeds
        if all(isnan(Qm)), continue; end
        plot(Qm, (1:99) / 100, st(s).line, 'Color', st(s).color, 'LineWidth', st(s).width);
      end
      style_axes('Latency [ms]', ylab_if(k == 1, 'CDF'));
      title(sprintf('Class %d, \\rho = 1.15', c), 'FontSize', 8); ylim([0 1]);
    end
    lines = st; for s = 1:numel(lines), lines(s).marker = 'none'; end
    legend_strip(labels, lines, H, S, 4);
    save_fig(f, 'fig_D_latency_cdf');
  catch err
    failed{end + 1} = ['D: ' err.message]; close all;
  end

  % ---- Fig. E: utilization vs load ------------------------------------------
  try
    [f, W, H, S] = new_fig(3.5, 3.4, 3);
    panel(1, 1, W, H, S); hold on;
    for s = 1:numel(names)
      m = strcmp(T.exp, 'main') & strcmp(T.scheme, names{s});
      [x, y, ci] = agg(T.rho(m), T.util(m));
      plot_series(x, y, ci, st(s));
    end
    style_axes('Offered load \rho', 'SM cell utilization');
    xlim([0.65 2.05]); ylim([0.6 1.01]);
    legend_strip(labels, st, H, S, 3);
    save_fig(f, 'fig_E_utilization');
  catch err
    failed{end + 1} = ['E: ' err.message]; close all;
  end

  % ---- Fig. F: number of channels ---------------------------------------------
  try
    modes = {'fixedPerChannel', 'fixedTotal'};
    mlab  = {'Fixed capacity per ULSC (40 SM slots)', 'Fixed total capacity (N(M-4) = 320 cells)'};
    [f, W, H, S] = new_fig(7.0, 2.8, 1);
    for k = 1:2
      panel(2, k, W, H, S); hold on;
      rr = [1.0 1.5];
      for r = 1:2
        for c = [1 3]
          m = strcmp(T.exp, 'nscale') & strcmp(T.mode, modes{k}) & abs(T.rho - rr(r)) < 1e-6;
          [x, y, ci] = agg(T.N(m), T.(sprintf('pdr%d', c))(m));
          plot_series(x, y, ci, st(1 + (r - 1) * 2 + (c == 3)));
        end
      end
      set(gca, 'XScale', 'log', 'XTick', [4 8 16 32], 'XTickLabel', {'4', '8', '16', '32'});
      style_axes('Number of ULSCs N', ylab_if(k == 1, 'Packet delivery ratio'));
      title(mlab{k}, 'FontSize', 8); ylim([0 1.02]); xlim([3.5 36]);
    end
    legend_strip({'\rho = 1.0, class 1', '\rho = 1.0, class 3', '\rho = 1.5, class 1', ...
                  '\rho = 1.5, class 3'}, st(1:4), H, S, 4);
    save_fig(f, 'fig_F_channels');
  catch err
    failed{end + 1} = ['F: ' err.message]; close all;
  end

  % ---- Fig. G: scheduler run time vs K ---------------------------------------
  try
    [f, W, H, S] = new_fig(3.5, 3.4, 3);
    panel(1, 1, W, H, S); hold on;
    for s = 1:numel(names)
      m = strcmp(T.exp, 'runtime') & strcmp(T.scheme, names{s});
      [x, y] = agg(T.K(m), T.rt_ms(m));
      plot(x, y, [st(s).line st(s).marker], 'Color', st(s).color, 'LineWidth', st(s).width, ...
           'MarkerSize', 4, 'MarkerFaceColor', 'w');
    end
    set(gca, 'XScale', 'log', 'YScale', 'log', 'XTick', [10 30 100 300 1000], ...
        'XTickLabel', {'10', '30', '100', '300', '1000'}, ...
        'YTick', [1 3 10 30 100 300], 'YTickLabel', {'1', '3', '10', '30', '100', '300'});
    style_axes('Number of terminals K', 'Run time per frame [ms], Octave');
    xlim([8 1250]);
    legend_strip(labels, st, H, S, 3);
    save_fig(f, 'fig_G_runtime');
  catch err
    failed{end + 1} = ['G: ' err.message]; close all;
  end

  % ---- Fig. H: ablation, difference to the full scheme ------------------------
  try
    vars = {'global-expiring', 'least-loaded', 'no-spill', 'earliest-slots', ...
            'no-admission', 'no-largest-first', 'lmin0', 'lmin2', 'lmin3'};
    vlab = {'Global expiring (p = 0)', 'Least-loaded channel', 'No spill-over', ...
            'Earliest slots', 'No admission control', 'No largest-first', ...
            'ℓ_{min} = 0', 'ℓ_{min} = 2', 'ℓ_{min} = 3'};
    mets  = {'pdr', 'pdr1', 'pdr3', 'jain'};
    mlabs = {'\Delta PDR, all [pp]', '\Delta PDR, class 1 [pp]', '\Delta PDR, class 3 [pp]', ...
             '\Delta Jain \times 100'};
    rr = [1.0 1.5]; rs = st([1 7]); rs(1).marker = 'o'; rs(2).marker = 's';
    [f, W, H, S] = new_fig(7.0, 3.3, 1, 1.35);
    for k = 1:numel(mets)
      panel(numel(mets), k, W, H, S); hold on;
      lim = 1;
      for r = 1:2
        for v = 1:numel(vars)
          [dm, dci] = paired_diff(T, vars{v}, rr(r), mets{k});
          y = v + (r - 1.5) * 0.3;
          if ~isnan(dm)
            plot(dm + [-dci dci], [y y], '-', 'Color', rs(r).color, 'LineWidth', 0.8);
            hm = plot(dm, y, rs(r).marker, 'Color', rs(r).color, 'MarkerSize', 4);
            if r == 2, set(hm, 'MarkerFaceColor', rs(r).color); else, set(hm, 'MarkerFaceColor', 'w'); end
            lim = max(lim, abs(dm) + dci);
          end
        end
      end
      plot([0 0], [0.4 numel(vars) + 0.6], '-', 'Color', [0.32 0.32 0.31], 'LineWidth', 0.6);
      set(gca, 'YDir', 'reverse', 'YTick', 1:numel(vars));
      if k == 1, set(gca, 'YTickLabel', vlab); else, set(gca, 'YTickLabel', {}); end
      ylim([0.4 numel(vars) + 0.6]); xlim(1.1 * [-lim lim]);
      style_axes(mlabs{k}, '');
    end
    rs(1).line = 'none'; rs(2).line = 'none'; rs(1).fill = false; rs(2).fill = true;
    legend_strip({'\rho = 1.0', '\rho = 1.5 (filled)'}, rs, H, S, 2);
    save_fig(f, 'fig_H_ablation');
  catch err
    failed{end + 1} = ['H: ' err.message]; close all;
  end

  % ---- Fig. I: trade-off, class-1 PDR vs Jain ---------------------------------
  try
    [f, W, H, S] = new_fig(3.5, 3.6, 4);
    panel(1, 1, W, H, S); hold on;
    for s = 1:numel(names)
      for rr = [1.5 2.0]
        m = strcmp(T.exp, 'main') & strcmp(T.scheme, names{s}) & abs(T.rho - rr) < 1e-6;
        if ~any(m), continue; end
        h = plot(mean(T.jain(m)), mean(T.pdr1(m)), st(s).marker, 'Color', st(s).color, ...
                 'MarkerSize', 6, 'LineWidth', 1.2);
        if rr == 2.0, set(h, 'MarkerFaceColor', st(s).color); else, set(h, 'MarkerFaceColor', 'w'); end
      end
    end
    % l_min frontier of the proposed scheme (ablation runs, rho = 1.5)
    fx = []; fy = []; fl = {};
    vl = {'lmin0', 'full', 'lmin2', 'lmin3'};
    for v = 1:numel(vl)
      m = strcmp(T.exp, 'ablation') & strcmp(T.variant, vl{v}) & abs(T.rho - 1.5) < 1e-6;
      if any(m)
        fx(end + 1) = mean(T.jain(m)); fy(end + 1) = mean(T.pdr1(m)); %#ok<AGROW>
        fl{end + 1} = sprintf('%d', v - 1);                            %#ok<AGROW>
      end
    end
    if numel(fx) > 1
      plot(fx, fy, '-', 'Color', st(1).color, 'LineWidth', 1);
      % labels alternate left/right of the points so that close points
      % (e.g. ℓ_min = 0 and 1) do not overlap
      for i = 1:numel(fx)
        if mod(i, 2) == 1, dx = -0.012; ha = 'right'; else, dx = 0.012; ha = 'left'; end
        text(fx(i) + dx, fy(i) - 0.03, ['ℓ_{min}=' fl{i}], 'FontSize', 6, 'Color', st(1).color, ...
             'HorizontalAlignment', ha);
      end
    end
    style_axes('Jain''s fairness index', 'PDR, class 1');
    xlim([0.5 1.0]); ylim([-0.03 1.05]);
    mk = st; for s = 1:numel(mk), mk(s).line = 'none'; mk(s).fill = false; end
    o15 = struct('color', [0.32 0.32 0.31], 'marker', 'o', 'line', 'none', 'width', 1, 'fill', false);
    f20 = o15; f20.fill = true;
    legend_strip([labels, {'\rho = 1.5 (open)', '\rho = 2.0 (filled)'}], [mk, o15, f20], H, S, 3);
    save_fig(f, 'fig_I_tradeoff');
  catch err
    failed{end + 1} = ['I: ' err.message]; close all;
  end

  % ---- Fig. P: Poisson traffic (robustness) ---------------------------------
  try
    [f, W, H, S] = new_fig(7.0, 2.9, 2);
    met = {'pdr', 'pdr1'}; yl = {'PDR, all classes', 'PDR, class 1'};
    for k = 1:2
      panel(2, k, W, H, S); hold on;
      for s = 1:numel(names)
        m = strcmp(T.exp, 'poisson') & strcmp(T.scheme, names{s});
        [x, y, ci] = agg(T.rho(m), T.(met{k})(m));
        plot_series(x, y, ci, st(s));
      end
      style_axes('Offered load \rho', yl{k});
      title('Poisson traffic', 'FontSize', 8); xlim([0.8 2.05]); ylim([0 1.02]);
    end
    legend_strip(labels, st, H, S, 4);
    save_fig(f, 'fig_P_poisson');
  catch err
    failed{end + 1} = ['P: ' err.message]; close all;
  end

  if ~isempty(failed)
    fprintf('FIGURE ERROR %s\n', failed{:});
    error('make_figures: %d figure(s) failed (see FIGURE ERROR lines)', numel(failed));
  end
  fprintf('make_figures: figures written to output/figures/\n');
end

% =========================================================================
function st = series_styles()
% Fixed categorical order (validated reference palette, light mode),
% plus marker and line style so identity never relies on color alone.
  hex = {'#2a78d6', '#6250d6', '#e87ba4', '#eb6834', '#1baf7a', '#e34948', '#eda100', '#008300'};
  mk  = {'o', 's', 'd', 'v', '^', 'x', '+', '*'};
  ls  = {'-', '-', '-.', '--', '--', '--', '--', '--'};
  wd  = [1.5 1.5 1.0 1.0 1.0 1.0 1.0 1.0];
  for i = 1:8
    h = hex{i};
    st(i).color  = [hex2dec(h(2:3)), hex2dec(h(4:5)), hex2dec(h(6:7))] / 255; %#ok<AGROW>
    st(i).marker = mk{i};
    st(i).line   = ls{i};
    st(i).width  = wd(i);
  end
end

function s = ylab_if(cond, txt)
  if cond, s = txt; else, s = ''; end
end

function plot_series(x, y, ci, s)
  if isempty(x), return; end
  if any(ci > 0)
    % Octave's errorbar takes no property pairs: draw, then style the handle.
    h = errorbar(x, y, ci);
    try
      set(h, 'Color', s.color, 'LineStyle', 'none', 'Marker', 'none', 'LineWidth', 0.6);
    catch
      set(h, 'Color', s.color);
    end
  end
  plot(x, y, [s.line s.marker], 'Color', s.color, 'LineWidth', s.width, ...
       'MarkerSize', 4, 'MarkerFaceColor', 'w');
end

function [x, y, ci] = agg(g, v)
% Mean and 95% CI half-width of v per unique value of g (NaN-safe).
  x = unique(g(:))'; y = nan(size(x)); ci = zeros(size(x));
  for i = 1:numel(x)
    w = v(g == x(i)); w = w(~isnan(w));
    if isempty(w), continue; end
    y(i) = mean(w);
    ci(i) = tci(w);
  end
end

function c = tci(w)
  tq = [12.706 4.303 3.182 2.776 2.571 2.447 2.365 2.306 2.262];  % t(0.975, df = 1..9)
  if numel(w) > 1
    c = tq(min(numel(w) - 1, numel(tq))) * std(w) / sqrt(numel(w));
  else
    c = 0;
  end
end

function [dm, dci] = paired_diff(T, variant, rho, met)
% Mean and 95% CI of (variant - full) over seeds, in percentage points.
  base = strcmp(T.exp, 'ablation') & abs(T.rho - rho) < 1e-6;
  a = base & strcmp(T.variant, variant);
  b = base & strcmp(T.variant, 'full');
  seeds = intersect(T.seed(a), T.seed(b));
  d = nan(numel(seeds), 1);
  for i = 1:numel(seeds)
    va = T.(met)(a & T.seed == seeds(i)); vb = T.(met)(b & T.seed == seeds(i));
    d(i) = 100 * (va(1) - vb(1));
  end
  d = d(~isnan(d));
  if isempty(d), dm = NaN; dci = 0; else, dm = mean(d); dci = tci(d); end
end

function [f, W, H, S] = new_fig(wIn, hIn, legRows, leftIn)
% Figure of wIn x hIn inches with a legend strip of legRows rows at the bottom.
  if nargin < 4, leftIn = 0.5; end
  f = figure('Units', 'inches', 'Position', [1 1 wIn hIn], 'Color', 'w');
  set(f, 'PaperUnits', 'inches', 'PaperSize', [wIn hIn], 'PaperPosition', [0 0 wIn hIn]);
  W = wIn; H = hIn;
  % Legend rows are about 0.22 in tall with Octave's default fonts on macOS
  % (0.15 in on Linux); reserve 0.23 in per row so the legend never reaches
  % the x-axis label. The figure size stays the same; the axes get shorter.
  S = struct('strip', 0.10 + 0.23 * legRows, 'left', leftIn);
end

function ax = panel(n, k, W, H, S)
% k-th of n side-by-side axes above the legend strip.
  bottom = S.strip + 0.42; top = 0.28; right = 0.12; gap = 0.42;
  w = (W - S.left - right - (n - 1) * gap) / n;
  h = H - bottom - top;
  ax = axes('Units', 'inches', 'Position', [S.left + (k - 1) * (w + gap), bottom, w, h]);
  set(ax, 'Units', 'normalized');
end

function style_axes(xl, yl)
  set(gca, 'FontSize', 7, 'Box', 'off', 'TickDir', 'out', 'LineWidth', 0.5, ...
      'XColor', [0.32 0.32 0.31], 'YColor', [0.32 0.32 0.31], ...
      'XGrid', 'off', 'YGrid', 'on');
  try                                               % recessive grid (newer Octave/MATLAB)
    set(gca, 'GridColor', [0.85 0.85 0.85], 'GridAlpha', 1);
  catch
  end
  if ~isempty(xl), xlabel(xl, 'FontSize', 7, 'Color', [0.04 0.04 0.04]); end
  if ~isempty(yl), ylabel(yl, 'FontSize', 7, 'Color', [0.04 0.04 0.04]); end
end

function legend_strip(labels, st, H, S, nCols)
% Legend from invisible proxy lines (error bars never enter it), placed in
% the strip below the axes, nCols entries per row.
  h = zeros(1, numel(st));
  for s = 1:numel(st)
    spec = st(s).line;
    if ~strcmp(st(s).marker, 'none'), spec = [spec st(s).marker]; end
    if strcmp(spec, 'none'), spec = 'o'; end
    spec = strrep(spec, 'none', '');
    fc = 'w';
    if isfield(st(s), 'fill') && ~isempty(st(s).fill) && st(s).fill, fc = st(s).color; end
    h(s) = plot(nan, nan, spec, 'Color', st(s).color, 'LineWidth', st(s).width, ...
                'MarkerSize', 4, 'MarkerFaceColor', fc);
  end
  hl = legend(h, labels(1:numel(h)));
  try, set(hl, 'FontSize', 6); catch, end
  try, set(hl, 'NumColumns', nCols); catch, try, set(hl, 'Orientation', 'horizontal'); catch, end, end
  try, legend(gca, 'boxoff'); catch, end
  try
    set(hl, 'Units', 'normalized', 'Position', [0.03, 0.02, 0.94, (S.strip - 0.04) / H]);
  catch
    try, set(hl, 'Location', 'southoutside'); catch, end
  end
end

function save_fig(f, name)
  base = fullfile('output', 'figures', name);
  print(f, [base '.pdf'], '-dpdf');
  print(f, [base '.eps'], '-depsc2');
  close(f);
end
