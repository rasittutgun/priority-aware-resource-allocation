function [F, S] = alloc_baseline(F, R, cfg)
% ALLOC_BASELINE  Reference schedulers for the comparison in Section 5 (R1.8).
%
%   [F, S] = alloc_baseline(F, R, cfg)
%
%   F, R   as in alloc_proposed.m. Rows of R are expected in FCFS order
%          (oldest head-of-line packet first); run_frames.m builds R that way.
%   cfg.method
%     'fcfs'  FCFS-DAMA: terminals served in request order, full demand each.
%     'rr'    Round-Robin: one slot per terminal per round, rotating start.
%     'sp'    Strict Priority: by p_k (random ties), full demand each,
%             no expiring split, no lower bound.
%     'pf'    Proportional Fair: slot by slot to argmax 1/(Tavg_k + a_k),
%             Tavg_k = EWMA of past allocations (equal per-slot rate).
%     'edf'   Earliest Deadline First: expiring packets of all terminals
%             first, then remaining demand by deadline slack.
%   cfg.rrStart  RR start index (rotated by the simulator every frame)  [1]
%   cfg.avgThr   K x 1 EWMA throughput for PF (slots/frame)             [zeros]
%   cfg.slack    K x 1 frames until the earliest deadline, for EDF      [zeros]
%   cfg.cols     columns eligible for SM allocation                     [all]
%
%   All schemes apply the upper limit u_k and use place_slots.m with the
%   same placement settings as the proposed scheme (max-usable channel,
%   spill-over, least-contested time indices), so differences come from the
%   scheduling policy only. S.alloc is K x 1 in the order of R.

  if nargin < 3, cfg = struct(); end
  if ~isfield(cfg, 'cols'),    cfg.cols = []; end
  if ~isfield(cfg, 'rrStart'), cfg.rrStart = 1; end
  pcfg = struct('chanRule', 'maxusable', 'spill', true, 'colPick', 'leastcontested');
  if isfield(cfg, 'chanRule'), pcfg.chanRule = cfg.chanRule; end
  if isfield(cfg, 'spill'),    pcfg.spill    = cfg.spill;    end
  if isfield(cfg, 'colPick'),  pcfg.colPick  = cfg.colPick;  end

  N  = size(F, 1) - 2;
  ul = 3:(N + 2);
  if isempty(cfg.cols), cols = 1:size(F, 2); else cols = cfg.cols(:)'; end

  R   = double(R);
  K   = size(R, 1);
  ids = R(:, 1); n = R(:, 2); e = R(:, 3); p = R(:, 4); u = R(:, 6);
  capped = (u >= 0);
  n(capped) = min(n(capped), u(capped));
  e = min(e, n);

  C0    = sum(sum(F(ul, cols) == 0));
  free  = C0;
  alloc = zeros(K, 1);

  switch cfg.method
    case 'fcfs'
      for k = 1:K
        if free == 0, break; end
        [F, got] = place_slots(F, ids(k), n(k), pcfg, ul, cols);
        alloc(k) = got; free = free - got;
      end

    case 'sp'
      ord = stable_shuffled_order(p);
      for k = ord
        if free == 0, break; end
        [F, got] = place_slots(F, ids(k), n(k), pcfg, ul, cols);
        alloc(k) = got; free = free - got;
      end

    case 'edf'
      if isfield(cfg, 'slack'), s = cfg.slack(:); else s = zeros(K, 1); end
      [~, ord] = sort(s);                              % stable: ties keep FCFS order
      for k = ord'                                     % pass 1: expiring packets
        if free == 0, break; end
        if e(k) > 0
          [F, got] = place_slots(F, ids(k), e(k), pcfg, ul, cols);
          alloc(k) = got; free = free - got;
        end
      end
      for k = ord'                                     % pass 2: remaining demand
        if free == 0, break; end
        w = n(k) - alloc(k);
        if w > 0
          [F, got] = place_slots(F, ids(k), w, pcfg, ul, cols);
          alloc(k) = alloc(k) + got; free = free - got;
        end
      end

    case 'rr'
      start = mod(cfg.rrStart - 1, max(K, 1)) + 1;
      ord = [start:K, 1:start - 1];
      active = (n > 0);
      while free > 0 && any(active)
        progress = false;
        for k = ord
          if ~active(k), continue; end
          [F, got] = place_slots(F, ids(k), 1, pcfg, ul, cols);
          if got == 0
            active(k) = false;                         % half-duplex: no usable cell left
          else
            alloc(k) = alloc(k) + 1; free = free - 1; progress = true;
            if alloc(k) >= n(k), active(k) = false; end
          end
          if free == 0, break; end
        end
        if ~progress, break; end
      end

    case 'pf'
      if isfield(cfg, 'avgThr'), T = cfg.avgThr(:); else T = zeros(K, 1); end
      active = (n > 0);
      while free > 0 && any(active)
        m = 1 ./ (T + alloc + 1e-6);
        m(~active) = -Inf;
        [~, k] = max(m);                               % ties -> FCFS order
        [F, got] = place_slots(F, ids(k), 1, pcfg, ul, cols);
        if got == 0
          active(k) = false;
        else
          alloc(k) = alloc(k) + 1; free = free - 1;
          if alloc(k) >= n(k), active(k) = false; end
        end
      end

    otherwise
      error('alloc_baseline: unknown method ''%s''', cfg.method);
  end

  S.alloc = alloc;
  S.C0    = C0;
  S.used  = sum(alloc);
  S.util  = S.used / max(C0, 1);
end

% ======================================================================
function ord = stable_shuffled_order(p)
% Indices sorted by priority, random order inside each priority group.
  ord = [];
  for q = unique(p(:))'
    g = find(p(:) == q)';
    ord = [ord, g(randperm(numel(g)))];               %#ok<AGROW>
  end
end
