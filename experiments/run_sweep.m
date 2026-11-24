function run_sweep(shard, nShards, onlyExp)
% RUN_SWEEP  Run this shard's part of sweep_jobs() and save one file per run.
%
%   run_sweep(1, 2)  and  run_sweep(2, 2)  in two Octave processes share the
%   work (jobs are dealt out alternately, so both shards progress through the
%   main experiment first). Finished runs are skipped, so a stopped sweep
%   resumes where it left off. Optional third argument: cell array of
%   experiment names to run, e.g. {'main'}.
%
%   Output: output/runs/<job id>.mat with variables M (metrics), Q (latency
%   percentiles 1..99 per class, ms) and job.

  if nargin < 1, shard = 1; end
  if nargin < 2, nShards = 1; end
  if nargin < 3, onlyExp = {}; end
  runs = fullfile('output', 'runs');
  if ~exist(runs, 'dir'), mkdir(runs); end

  J = sweep_jobs();
  if ~isempty(onlyExp)
    J = J(ismember({J.exp}, onlyExp));
  end
  mine = shard:nShards:numel(J);
  todo = mine(arrayfun(@(i) ~exist(fullfile(runs, [J(i).id '.mat']), 'file'), mine));
  fprintf('[shard %d/%d] %d jobs assigned, %d already done, %d to run\n', ...
          shard, nShards, numel(mine), numel(mine) - numel(todo), numel(todo));

  t0 = tic;
  for c = 1:numel(todo)
    j  = J(todo(c));
    P  = sim_params(j.params{:});
    tj = tic;
    res = run_frames(j.scheme, P, j.seed);
    M   = metrics(res);
    Q   = latency_percentiles(res);
    job = j; %#ok<NASGU>
    f   = fullfile(runs, [j.id '.mat']);
    tmp = fullfile(runs, sprintf('tmp_shard%d.mat', shard));
    save(tmp, 'M', 'Q', 'job', '-v7');
    movefile(tmp, f);                                  % no half-written result files
    el  = toc(t0);
    fprintf('[shard %d] %4d/%d  %-60s %6.0f s   elapsed %5.1f h, ETA %5.1f h\n', ...
            shard, c, numel(todo), j.id, toc(tj), el / 3600, ...
            el / c * (numel(todo) - c) / 3600);
    if exist('OCTAVE_VERSION', 'builtin'), fflush(stdout); end
  end
  fprintf('[shard %d] done in %.1f h\n', shard, toc(t0) / 3600);
end

% ======================================================================
function Q = latency_percentiles(res)
% 3 x 99 matrix: percentiles 1..99 of delivered-packet latency per class [ms].
  Q = nan(3, 99);
  del = (res.pStatus == 1);
  for c = 1:3
    L = sort(res.pLatMs(del & res.pClass == c));
    if ~isempty(L)
      Q(c, :) = L(max(1, ceil((1:99) / 100 * numel(L))));
    end
  end
end
