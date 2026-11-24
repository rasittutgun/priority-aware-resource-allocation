% RUN_PILOT  Short pilot: all schedulers at three loads, one realization.
% Purpose: check the simulator end to end and choose the sweep ranges.
% Writes output/pilot_results.csv and prints a summary table.
%
% Run from the revised/ folder after setup_paths:  >> run_pilot   (about 5-15 min)

clear; clc;
loads   = [0.6 1.0 1.5];
schemes = scheme_list();
P0      = sim_params('K', 100, 'nFrames', 600, 'warmup', 100);

fid = fopen(fullfile('output', 'pilot_results.csv'), 'w');
fprintf(fid, ['scheme,rho,pdr,pdr1,pdr2,pdr3,lat1_mean,lat2_mean,lat3_mean,' ...
              'lat1_p95,jain,jain1,jain2,jain3,util,thr_mbps,runtime_ms,' ...
              'switches_per_pkt,lb_viol,pending\n']);
fprintf('%-16s %4s %6s %6s %6s %6s %8s %8s %6s %6s %8s\n', 'Scheme', 'rho', 'PDR', ...
        'PDR1', 'PDR2', 'PDR3', 'lat1 ms', 'lat3 ms', 'Jain', 'util', 'rt ms');
for rho = loads
  P = sim_params('K', P0.K, 'nFrames', P0.nFrames, 'warmup', P0.warmup, 'rho', rho);
  for s = 1:numel(schemes)
    t0  = tic;
    res = run_frames(schemes(s), P, 1);
    M   = metrics(res);
    fprintf('%-16s %4.1f %6.3f %6.3f %6.3f %6.3f %8.1f %8.1f %6.3f %6.3f %8.3f  (%.0f s)\n', ...
            M.scheme, rho, M.pdr, M.pdrClass, M.latMeanClass(1), M.latMeanClass(3), ...
            M.jain, M.util, M.runtimeMs, toc(t0));
    fprintf(fid, '%s,%.2f,%.5f,%.5f,%.5f,%.5f,%.3f,%.3f,%.3f,%.3f,%.5f,%.5f,%.5f,%.5f,%.5f,%.4f,%.5f,%.5f,%d,%.5f\n', ...
            M.scheme, rho, M.pdr, M.pdrClass, M.latMeanClass, M.latP95Class(1), ...
            M.jain, M.jainClass, M.util, M.thrMbps, M.runtimeMs, M.switchesPerPkt, ...
            M.lbViol, M.pendingShare);
  end
  fprintf('\n');
end
fclose(fid);
fprintf('Saved output/pilot_results.csv\n');
