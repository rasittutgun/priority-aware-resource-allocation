function J = sweep_jobs()
% SWEEP_JOBS  All simulation runs of the revision (Section 5).
%   Each job: .id (file name), .exp, .scheme, .variant, .params (name/value
%   cell for sim_params), .seed. Edit the lists below to change the sweep.
%
%   E1 main      all schedulers, on/off traffic, load sweep        (Figs. A-E, I)
%   E2 poisson   all schedulers, Poisson traffic, reduced sweep    (robustness)
%   E3 nscale    proposed, N = 4..32, fixed per-channel vs total   (Fig. F, R1.6)
%   E4 runtime   all schedulers, K = 10..1000, short runs          (Fig. G, R1.9)
%   E5 ablation  proposed with one component changed at a time     (Fig. H, R1.3/R1.5)

  base  = {'K', 100, 'N', 8, 'nFrames', 800, 'warmup', 100};
  S     = scheme_list();
  J     = struct('id', {}, 'exp', {}, 'scheme', {}, 'variant', {}, 'params', {}, 'seed', {});

  % ---- E1 main ----------------------------------------------------------
  for seed = 1:5
    for rho = [0.7 0.85 1.0 1.15 1.3 1.5 1.75 2.0]
      for s = 1:numel(S)
        J(end + 1) = job('main', S(s), '-', [base, {'traffic', 'onoff', 'rho', rho}], seed); %#ok<AGROW>
      end
    end
  end

  % ---- E2 poisson -------------------------------------------------------
  for seed = 1:2
    for rho = [0.85 1.0 1.15 1.5 2.0]
      for s = 1:numel(S)
        J(end + 1) = job('poisson', S(s), '-', [base, {'traffic', 'poisson', 'rho', rho}], seed); %#ok<AGROW>
      end
    end
  end

  % ---- E3 nscale --------------------------------------------------------
  for seed = 1:3
    for mode = {'fixedPerChannel', 'fixedTotal'}
      for N = [4 8 16 32]
        for rho = [1.0 1.5]
          p = [base, {'traffic', 'onoff', 'rho', rho, 'N', N, 'capacityMode', mode{1}}];
          J(end + 1) = job('nscale', S(1), mode{1}, p, seed);         %#ok<AGROW>
        end
      end
    end
  end

  % ---- E4 runtime -------------------------------------------------------
  for K = [10 30 100 300 1000]
    for s = 1:numel(S)
      p = [base, {'traffic', 'onoff', 'rho', 1.2, 'K', K, 'nFrames', 150, 'warmup', 50}];
      J(end + 1) = job('runtime', S(s), '-', p, 1);                   %#ok<AGROW>
    end
  end

  % ---- E5 ablation ------------------------------------------------------
  V = {'full',            struct();
       'global-expiring', struct('expMode', 'global');
       'least-loaded',    struct('chanRule', 'leastload');
       'no-spill',        struct('spill', false);
       'earliest-slots',  struct('colPick', 'earliest');
       'no-admission',    struct('admission', false);
       'no-largest-first',struct('largestFirst', false);
       'lmin0',           struct('lmin', 0);
       'lmin2',           struct('lmin', 2);
       'lmin3',           struct('lmin', 3)};
  for seed = 1:3
    for rho = [1.0 1.5]
      for v = 1:size(V, 1)
        sc = struct('name', ['Proposed/' V{v, 1}], 'type', 'proposed', 'cfg', V{v, 2});
        J(end + 1) = job('ablation', sc, V{v, 1}, [base, {'traffic', 'onoff', 'rho', rho}], seed); %#ok<AGROW>
      end
    end
  end
end

% ======================================================================
function j = job(ex, sc, variant, params, seed)
  P  = sim_params(params{:});
  tag = regexprep(sc.name, '[^A-Za-z0-9]+', '');
  vtag = regexprep(variant, '[^A-Za-z0-9]+', '');
  j.id = sprintf('%s_%s_%s_%s_N%d_K%d_rho%03d_s%d', ex, tag, vtag, P.traffic, ...
                 P.N, P.K, round(100 * P.rho), seed);
  j.exp = ex; j.scheme = sc; j.variant = variant; j.params = params; j.seed = seed;
end
