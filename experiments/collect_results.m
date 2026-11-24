function collect_results()
% COLLECT_RESULTS  Merge output/runs/*.mat into output/results.csv (one row
% per run) and output/results_latq.mat (latency percentiles for the CDF figure).

  runs = fullfile('output', 'runs');
  d = dir(fullfile(runs, '*.mat'));
  d = d(~strncmp({d.name}, 'tmp_', 4));               % skip unfinished temporary files
  if isempty(d), error('collect_results: no files in output/runs/'); end
  fid = fopen(fullfile('output', 'results.csv'), 'w');
  fprintf(fid, ['exp,scheme,variant,traffic,mode,N,K,rho,seed,pdr,pdr1,pdr2,pdr3,' ...
                'lat1,lat2,lat3,p95_1,p95_2,p95_3,jain,jain1,jain2,jain3,util,' ...
                'thr_mbps,rt_ms,rt_p99_ms,switches_per_pkt,lb_viol,pending\n']);
  LQ = struct('id', {}, 'exp', {}, 'scheme', {}, 'traffic', {}, 'rho', {}, ...
              'N', {}, 'K', {}, 'seed', {}, 'Q', {});
  for i = 1:numel(d)
    S = load(fullfile(runs, d(i).name));
    M = S.M; j = S.job;
    P = sim_params(j.params{:});
    fprintf(fid, '%s,%s,%s,%s,%s,%d,%d,%.3f,%d', j.exp, j.scheme.name, j.variant, ...
            P.traffic, P.capacityMode, P.N, P.K, P.rho, j.seed);
    fprintf(fid, ',%.6f', [M.pdr, M.pdrClass, M.latMeanClass, M.latP95Class, M.jain, ...
            M.jainClass, M.util, M.thrMbps, M.runtimeMs, M.runtimeP99Ms, M.switchesPerPkt]);
    fprintf(fid, ',%d,%.6f\n', M.lbViol, M.pendingShare);
    LQ(end + 1) = struct('id', j.id, 'exp', j.exp, 'scheme', j.scheme.name, ...
                         'traffic', P.traffic, 'rho', P.rho, 'N', P.N, 'K', P.K, ...
                         'seed', j.seed, 'Q', S.Q);    %#ok<AGROW>
  end
  fclose(fid);
  save(fullfile('output', 'results_latq.mat'), 'LQ', '-v7');
  fprintf('collect_results: %d runs -> output/results.csv, output/results_latq.mat\n', numel(d));
end
