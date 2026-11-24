function res = run_frames(scheme, P, seed)
% RUN_FRAMES  Multi-frame simulation of one scheduler on one traffic realization.
%
%   res = run_frames(scheme, P, seed)
%
%   scheme.name    label used in tables and plots
%   scheme.type    'proposed' (alloc_proposed.m) | 'baseline' (alloc_baseline.m)
%   scheme.cfg     struct passed to the allocator (e.g. .method for baselines)
%   P              parameters from sim_params.m
%   seed           integer; same seed => same traffic for every scheme
%
%   Per frame t:
%     1) packets whose deadline frame < t are dropped;
%     2) every terminal with queued packets sends an RTS (ideal contention):
%        n_k = queue length, e_k = packets whose deadline is frame t
%        (last chance), p_k = class priority; rows in FCFS order (oldest
%        head-of-line packet first);
%     3) the scheduler fills the frame; each terminal sends its queued
%        packets earliest-deadline-first in its granted slots, in time order;
%     4) packets arriving during frame t join the queue for frame t + 1
%        (Poisson per terminal; with P.traffic = 'onoff', only while ON).
%   Statistics use packets arriving after P.warmup frames.

  set_seed(seed);
  T  = traffic_model(P);
  K  = P.K;
  % On/off sources: geometric ON/OFF periods; during ON the rate is
  % lambda_k / duty, so the mean offered load is still rho.
  duty = P.Ton / (P.Ton + P.Toff);
  on   = rand(K, 1) < duty;                    % stationary initial state
  F0 = make_frame(P.N, P.Mtot);
  ul = 3:(P.N + 2);
  cols = 4:(P.Mtot - 1);                       % SM columns

  % ---- packet store (preallocated) ----------------------------------
  cap = ceil(sum(T.lambda) * P.nFrames * 1.3) + 1000;
  pT  = zeros(cap, 1); pA = zeros(cap, 1); pAF = zeros(cap, 1);
  pDL = zeros(cap, 1); pSt = zeros(cap, 1, 'int8'); pLat = nan(cap, 1);
  np  = 0;
  Q   = zeros(0, 1);                           % indices of queued packets

  avgThr   = zeros(K, 1);
  usedM    = 0; capM = 0; framesM = 0;
  runtime  = zeros(P.nFrames, 1);
  switches = 0; lbViol = 0; expReq = 0; expSrv = 0;

  for t = 1:P.nFrames
    meas = (t > P.warmup);

    % 1) drop expired packets
    if ~isempty(Q)
      dead = pDL(Q) < t;
      pSt(Q(dead)) = 2;
      Q = Q(~dead);
    end

    allocK = zeros(K, 1);
    F = F0;
    if ~isempty(Q)
      % 2) requests
      qT  = pT(Q);
      nk  = accumarray(qT, 1, [K 1]);
      ek  = accumarray(qT, double(pDL(Q) == t), [K 1]);
      mdl = accumarray(qT, pDL(Q), [K 1], @min, Inf);
      hol = accumarray(qT, pA(Q),  [K 1], @min, Inf);
      act = find(nk > 0);
      [~, o] = sort(hol(act)); act = act(o);   % FCFS order
      R = [act, nk(act), ek(act), T.prio(act), -ones(numel(act), 1), T.u(act)];

      c = scheme.cfg;
      tic;
      if strcmp(scheme.type, 'proposed')
        if ~isfield(c, 'lmin'), c.lmin = P.lmin; end   % a scheme may fix its own l_min
        c.keepTrace = false;
        [F, S] = alloc_proposed(F0, R, c);
        lbViol = lbViol + meas * S.lbViolations;
      else
        c.rrStart = t;
        c.avgThr  = avgThr(act);
        c.slack   = mdl(act) - t;
        [F, S] = alloc_baseline(F0, R, c);
      end
      runtime(t) = toc;
      allocK(act) = S.alloc;
      if meas
        expReq = expReq + sum(ek);
      end

      % 3) serve queued packets EDF within each terminal
      [~, o] = sortrows([qT, pDL(Q), pA(Q)]);
      Qs  = Q(o); tq = qT(o);
      idx = (1:numel(Qs))';
      first = [true; diff(tq) ~= 0];
      starts = idx(first);
      rank = idx - starts(cumsum(first)) + 1;
      srv  = rank <= allocK(tq);
      Sidx = Qs(srv);                          % sorted by terminal, then EDF

      blk = F(ul, cols);
      [ch, cc] = find(blk > 0);
      cid = blk(sub2ind(size(blk), ch, cc));
      [~, o2] = sortrows([cid, cc]);
      ch = ch(o2); cc = cc(o2); cid = cid(o2);
      if numel(cid) ~= numel(Sidx)
        error('run_frames: %d cells but %d packets served in frame %d', ...
              numel(cid), numel(Sidx), t);
      end
      tDel = (t - 1) * P.frameMs + cols(cc)' * P.slotMs;   % end of the slot
      pLat(Sidx) = tDel - pA(Sidx);
      pSt(Sidx)  = 1;
      if meas
        expSrv = expSrv + sum(pDL(Sidx) == t);
        sameT  = [false; diff(cid) == 0];
        switches = switches + sum(sameT & [false; diff(ch) ~= 0]);
      end
      keep = true(numel(Qs), 1); keep(srv) = false;
      Q = Qs(keep);
    end

    % EWMA throughput for PF
    avgThr = (1 - 1 / P.tcPF) * avgThr + (1 / P.tcPF) * allocK;

    if meas
      usedM = usedM + sum(allocK); capM = capM + P.C; framesM = framesM + 1;
    end

    % 4) arrivals during frame t (eligible from frame t + 1)
    if strcmp(P.traffic, 'onoff')
      na = poisson_rnd(T.lambda / duty .* on);
      sw = rand(K, 1);
      on = (on & sw >= 1 / P.Ton) | (~on & sw < 1 / P.Toff);
    else
      na = poisson_rnd(T.lambda);
    end
    m  = sum(na);
    if m > 0
      if np + m > cap                          % grow store if needed
        extra = max(m, cap);
        pT = [pT; zeros(extra, 1)]; pA = [pA; zeros(extra, 1)];
        pAF = [pAF; zeros(extra, 1)]; pDL = [pDL; zeros(extra, 1)];
        pSt = [pSt; zeros(extra, 1, 'int8')]; pLat = [pLat; nan(extra, 1)];
        cap = cap + extra;
      end
      ids = repelem_compat((1:K)', na);
      new = (np + 1:np + m)';
      pT(new)  = ids;
      pA(new)  = (t - 1) * P.frameMs + rand(m, 1) * P.frameMs;
      pAF(new) = t;
      pDL(new) = t + T.deadline(ids);
      Q = [Q; new];                            %#ok<AGROW>
      np = np + m;
    end
  end

  % ---- results (measured packets only) -------------------------------
  sel = (pAF(1:np) > P.warmup);
  res.scheme   = scheme.name;
  res.P        = P;
  res.seed     = seed;
  res.cls      = T.cls;
  res.pTerm    = pT(sel);
  res.pClass   = T.cls(pT(sel));
  res.pStatus  = pSt(sel);                     % 0 still queued, 1 delivered, 2 dropped
  res.pLatMs   = pLat(sel);
  res.usedCells  = usedM;
  res.totalCells = capM;
  res.frames     = framesM;
  res.runtime    = runtime(P.warmup + 1:end);
  res.switches   = switches;
  res.lbViol     = lbViol;
  res.expReq     = expReq;
  res.expSrv     = expSrv;
end

% ======================================================================
function y = repelem_compat(v, n)
% repelem for a column vector (works on older Octave without repelem).
  n = n(:);
  idx = zeros(sum(n), 1);
  ends = cumsum(n);
  starts = ends - n + 1;
  nz = n > 0;
  idx(starts(nz)) = 1;
  vv = v(nz);
  y = vv(cumsum(idx));
end
