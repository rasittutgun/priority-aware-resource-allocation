function [F, S] = alloc_proposed(F, R, cfg)
% ALLOC_PROPOSED  Priority-aware reservation-based uplink allocation
%                 (revised Algorithm 1, IJSCN revision).
%
%   [F, S] = alloc_proposed(F, R, cfg)
%
%   F   : (N+2) x M time-frequency matrix, Eq. (1).
%         Row 1 = DLCC, row 2 = ULCC, rows 3..N+2 = ULSC_1..ULSC_N.
%         -1 CTS, -2 RTS, -3 BC, -4 NA, 0 free, k > 0 allocated to SAT k.
%   R   : K x 6 request matrix, one row per terminal, Eq. (2):
%         [ID n e p l u]   (l = -1: no lower bound, u = -1: unlimited)
%         With cfg.presorted = true, R is an already split and sorted
%         request matrix (Table V form) and preprocessing is skipped.
%   cfg : struct, every field optional (default in brackets)
%     .fairness         l_k <- max(l_k, lmin), Eq. (3)               [true]
%     .lmin             global minimum allocation                     [1]
%     .split            split expiring packets into p = 0 entries     [true]
%     .shuffle          random order inside each priority group       [true]
%     .chanRule         'maxusable' (revised) | 'leastload' (legacy)  ['maxusable']
%     .spill            continue on further channels if one is short  [true]
%     .threePass        expiring -> guarantee -> remainder passes     [true]
%     .admission        admission control for lower bounds            [true]
%     .demandReduction  legacy bottom-up demand reduction (Sec. IV-F) [false]
%     .presorted        see R above                                   [false]
%     .cols             columns eligible for SM allocation            [all]
%     .colPick          'leastcontested' | 'earliest' (legacy)        ['leastcontested']
%                       time indices chosen inside the selected channel
%     .largestFirst     passes 1-2 serve the largest need first       [true]
%     .expMode          'withinClass': expiring entries first within  ['withinClass']
%                       their own priority class (p_k - 0.5);
%                       'global': p = 0 for all expiring entries
%                       (submitted design)
%     .keepTrace        record every placement in S.trace (slow in   [true]
%                       long simulations; run_frames.m turns it off)
%
%   Legacy (submitted manuscript) behaviour:
%     cfg = struct('chanRule','leastload','spill',false,'threePass',false, ...
%                  'admission',false,'demandReduction',true,'colPick','earliest', ...
%                  'expMode','global');
%
%   S   : statistics
%     .term   struct array per terminal: id, nOrig, req, e, expCapped,
%             l, admitted, alloc, expServed, lbMet, deferred
%     .rows   preprocessed request matrix [ID n e p l u termIdx kind]
%             kind: 0 unsplit, 1 expiring entry, 2 regular entry
%     .trace  struct array per placement: pass, id, channels, cols
%     .C0, .used, .util, .jain, .lbViolations, .expRequested, .expServed
%
%   Tested on Octave 8.x / 9.x. MATLAB-compatible syntax.

  if nargin < 3, cfg = struct(); end
  cfg = set_defaults(cfg);

  N  = size(F, 1) - 2;
  ul = 3:(N + 2);
  if isempty(cfg.cols), cols = 1:size(F, 2); else cols = cfg.cols(:)'; end

  freeM = (F(ul, cols) == 0);
  C0    = sum(freeM(:));                 % free SM cells
  Tfree = sum(any(freeM, 1));            % distinct usable time indices

  % ------------------------------------------------------------------
  % 1) Terminal-level preprocessing  (Sec. IV-B ... IV-E)
  % ------------------------------------------------------------------
  if ~cfg.presorted
    R   = double(R);
    K   = size(R, 1);
    ids = R(:, 1); n = R(:, 2); e = R(:, 3);
    p   = R(:, 4); l = R(:, 5); u = R(:, 6);
    nOrig = n;

    l(l < 0) = 0;
    if cfg.fairness
      l = max(l, cfg.lmin);                          % Eq. (3)
    end
    capped = (u >= 0);
    n(capped) = min(n(capped), u(capped));           % Eq. (4)

    % Expiring packets count against the cap first (R1.4):
    % e_k <- min(e_k, n_k), so n_k - e_k >= 0 always holds.
    eIn = e;
    e = min(e, n);
    expCapped = eIn - e;

    % Half-duplex feasibility: a terminal can use each time index once,
    % so it can never receive more than Tfree slots in this frame.
    n = min(n, Tfree);
    e = min(e, n);
    l = min(l, n);                                   % cannot guarantee more than requested

    % Split, Eqs. (5)-(6): expiring entries first in the matrix, then the
    % regular entries; the stable sort below makes this equivalent to
    % placing each expiring entry next to its regular entry.
    tk  = (1:K)';
    spl = cfg.split & (e > 0);
    if strcmp(cfg.expMode, 'global'), pe = zeros(K, 1); else, pe = p - 0.5; end
    rowsE = [ids(spl), e(spl), e(spl), pe(spl), l(spl), u(spl), tk(spl), ones(nnz(spl), 1)];
    rowsR = [ids, n - e .* spl, e, p, l, u, tk, 2 * spl];
    rows  = [rowsE; rowsR];

    % Priority ordering (stable) with intra-group randomization, Eq. (7)
    [~, ord] = sort(rows(:, 4));
    rows = rows(ord, :);
    if cfg.shuffle
      pv  = unique(rows(:, 4))';
      out = zeros(0, 8);
      for q = pv
        g   = rows(rows(:, 4) == q, :);
        out = [out; g(randperm(size(g, 1)), :)]; %#ok<AGROW>
      end
      rows = out;
    end
  else
    % Presorted input (Table V form): rebuild terminal-level quantities.
    rows = double(R);
    [ids, firstIdx, termIdx] = unique(rows(:, 1), 'first');
    [~, o] = sort(firstIdx);                    % keep first-appearance order
    ids = ids(o);
    remap(o) = 1:numel(o);
    termIdx = remap(termIdx(:))';
    K = numel(ids);
    kind = zeros(size(rows, 1), 1);
    kind(rows(:, 4) == 0 & rows(:, 3) > 0) = 1;
    kind(rows(:, 4) ~= 0 & rows(:, 3) > 0) = 2;
    rows = [rows(:, 1:6), termIdx(:), kind];
    n = accumarray(termIdx(:), rows(:, 2), [K 1]);
    e = accumarray(termIdx(:), rows(:, 2) .* (kind == 1), [K 1]);
    l = accumarray(termIdx(:), max(rows(:, 5), 0), [K 1], @max);
    if cfg.fairness, l = max(l, cfg.lmin); end
    l = min(l, n);
    nOrig = n; expCapped = zeros(K, 1);
  end

  rows = rows(rows(:, 2) > 0, :);        % drop empty entries (e.g. n_k - e_k = 0)

  % ------------------------------------------------------------------
  % 2) Legacy demand reduction (Sec. IV-F of the submitted manuscript)
  % ------------------------------------------------------------------
  if cfg.demandReduction
    excess = sum(rows(:, 2)) - C0;
    r = size(rows, 1);
    while excess > 0 && r >= 1
      cut = min(excess, max(rows(r, 2) - rows(r, 5), 0));   % keep n >= l, Eq. (8)
      rows(r, 2) = rows(r, 2) - cut;
      excess = excess - cut;
      r = r - 1;
    end
  end

  % ------------------------------------------------------------------
  % 3) Allocation
  % ------------------------------------------------------------------
  remD       = rows(:, 2);                % remaining demand per entry
  alloc     = zeros(K, 1);
  expServed = zeros(K, 1);
  admitted  = true(K, 1);
  trace     = struct('pass', {}, 'id', {}, 'channels', {}, 'cols', {});

  if cfg.threePass
    % 'global'      : expiring entries have p = 0 and are served first
    %                 (submitted design; collapses in overload, see ablation)
    % 'withinClass' : expiring entries have p_k - 0.5, i.e. they go first
    %                 only among terminals of the same priority class
    sepExp = strcmp(cfg.expMode, 'global');

    % Pass 1 (global mode only) - expiring entries; largest first if enabled
    if sepExp
      p1 = find(rows(:, 8) == 1)';
      if cfg.largestFirst
        [~, o] = sort(-rows(p1, 2)); p1 = p1(o);     % stable: ties keep shuffled order
      end
      for r = p1
        k = rows(r, 7);
        [F, got, cc, trace] = place(F, rows(r, 1), remD(r), cfg, ul, cols, trace, 1);
        remD(r) = remD(r) - got; alloc(k) = alloc(k) + got; expServed(k) = expServed(k) + got;
      end
    end

    % Admission control on the residual capacity (R1.3).
    % Terminals are considered in priority order (first appearance in the
    % sorted matrix); first-fit: a terminal is admitted if its residual
    % guarantee fits in the residual capacity.
    need = max(l - alloc, 0);
    [~, firstRow] = unique(rows(:, 7), 'first');
    tSeen = rows(sort(firstRow), 7)';
    if cfg.admission
      Cres = sum(sum(F(ul, cols) == 0));
      admitted(:) = false;
      for k = [tSeen, setdiff(1:K, tSeen)]
        if need(k) <= Cres
          admitted(k) = true;
          Cres = Cres - need(k);
        end
      end
    end

    % Pass 2 - lower-bound guarantee for admitted terminals
    p2 = tSeen;
    if cfg.largestFirst
      [~, o] = sort(-need(p2)); p2 = p2(o);           % every admitted terminal is guaranteed,
    end                                               % so order only affects packing
    for k = p2
      if ~admitted(k) || need(k) <= 0, continue; end
      [F, got, cc, trace] = place(F, ids(k), need(k), cfg, ul, cols, trace, 2);
      alloc(k) = alloc(k) + got;
      % charge the guaranteed slots to this terminal's entries, expiring
      % entries first (each terminal sends its packets earliest-deadline-first)
      rk = [find(rows(:, 7) == k & rows(:, 8) == 1); find(rows(:, 7) == k & rows(:, 8) ~= 1)]';
      for r = rk
        take = min(got, remD(r)); remD(r) = remD(r) - take; got = got - take;
        if rows(r, 8) == 1, expServed(k) = expServed(k) + take; end
      end
    end

    % Pass 3 - remaining demand, in priority order
    freeLeft = sum(sum(F(ul, cols) == 0));
    for r = 1:size(rows, 1)
      if freeLeft == 0, break; end                    % frame full: stop early
      if sepExp && rows(r, 8) == 1, continue; end     % already handled in pass 1
      if remD(r) <= 0, continue; end
      k = rows(r, 7);
      [F, got, cc, trace] = place(F, rows(r, 1), remD(r), cfg, ul, cols, trace, 3);
      remD(r) = remD(r) - got; alloc(k) = alloc(k) + got;
      if rows(r, 8) == 1, expServed(k) = expServed(k) + got; end
      freeLeft = freeLeft - got;
    end
  else
    % Legacy single pass over the sorted matrix
    for r = 1:size(rows, 1)
      k = rows(r, 7);
      [F, got, cc, trace] = place(F, rows(r, 1), remD(r), cfg, ul, cols, trace, 0);
      remD(r) = remD(r) - got; alloc(k) = alloc(k) + got;
      if rows(r, 8) == 1, expServed(k) = expServed(k) + got; end
    end
  end

  % ------------------------------------------------------------------
  % 4) Statistics
  % ------------------------------------------------------------------
  req = n;                               % post-cap, post-feasibility demand
  lbMet = (alloc >= l);
  S.term = struct('id', num2cell(ids(:)), 'nOrig', num2cell(nOrig(:)), ...
                  'req', num2cell(req(:)), 'e', num2cell(e(:)), ...
                  'expCapped', num2cell(expCapped(:)), 'l', num2cell(l(:)), ...
                  'admitted', num2cell(admitted(:)), 'alloc', num2cell(alloc(:)), ...
                  'expServed', num2cell(expServed(:)), 'lbMet', num2cell(lbMet(:)), ...
                  'deferred', num2cell(req(:) - alloc(:)));
  S.alloc = alloc;                       % K x 1, same order as R (common interface)
  S.rows  = rows;
  S.trace = trace;
  S.C0    = C0;
  S.used  = sum(alloc);
  S.util  = S.used / max(C0, 1);
  act     = req > 0;
  x       = alloc(act) ./ req(act);                  % fulfilment ratio
  if isempty(x)
    S.jain = 1;                                      % nobody requested anything
  elseif sum(x) == 0
    S.jain = NaN;                                    % nobody served: index undefined
  else
    S.jain = sum(x)^2 / (numel(x) * sum(x.^2));      % Eq. (12), x = alloc / request
  end
  S.lbViolations = sum(admitted & ~lbMet);
  S.expRequested = sum(e);
  S.expServed    = sum(expServed);
end

% ======================================================================
function [F, got, cells, trace] = place(F, id, want, cfg, ul, cols, trace, pass)
% Wrapper around PLACE_SLOTS (shared with the baselines) that records the trace.
  [F, got, chUsed, colUsed] = place_slots(F, id, want, cfg, ul, cols);
  cells = [];
  if got > 0 && cfg.keepTrace
    trace(end + 1) = struct('pass', pass, 'id', id, 'channels', chUsed, 'cols', colUsed);
  end
end

% ======================================================================
function cfg = set_defaults(cfg)
  d = struct('fairness', true, 'lmin', 1, 'split', true, 'shuffle', true, ...
             'chanRule', 'maxusable', 'spill', true, 'threePass', true, ...
             'admission', true, 'demandReduction', false, 'presorted', false, ...
             'cols', [], 'colPick', 'leastcontested', 'largestFirst', true, ...
             'keepTrace', true, 'expMode', 'withinClass');
  f = fieldnames(d);
  for i = 1:numel(f)
    if ~isfield(cfg, f{i}), cfg.(f{i}) = d.(f{i}); end
  end
end
