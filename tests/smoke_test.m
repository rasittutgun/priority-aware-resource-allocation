function smoke_test()
% SMOKE_TEST  Runs the whole sweep pipeline on tiny runs (a few minutes):
% a subset of sweep_jobs with 40 frames, then collect_results, make_figures
% and make_numbers_tex, all inside the folder smoke/ (its own output/). Catches errors before
% the long sweep starts. The numbers are meaningless (runs are too short).

  here = pwd;
  if ~exist('smoke', 'dir'), mkdir('smoke'); end
  cd('smoke');
  cleanup = onCleanup(@() cd(here));
  if exist('OCTAVE_VERSION', 'builtin'), confirm_recursive_rmdir(false); end
  if exist('output', 'dir'), rmdir('output', 's'); end
  mkdir(fullfile('output', 'runs'));

  J = sweep_jobs();
  keep = false(size(J));
  for i = 1:numel(J)
    P = sim_params(J(i).params{:});
    switch J(i).exp
      case 'main',     keep(i) = J(i).seed <= 2 && any(abs(P.rho - [1.15 1.5]) < 1e-9);
      case 'poisson',  keep(i) = J(i).seed == 1 && abs(P.rho - 1.0) < 1e-9;
      case 'nscale',   keep(i) = J(i).seed == 1 && abs(P.rho - 1.0) < 1e-9;
      case 'runtime',  keep(i) = P.K <= 30;
      case 'ablation', keep(i) = J(i).seed == 1;
    end
  end
  J = J(keep);
  fprintf('smoke_test: %d tiny runs\n', numel(J));
  t0 = tic;
  for i = 1:numel(J)
    j = J(i);
    j.params = [j.params, {'nFrames', 40, 'warmup', 10}];
    P = sim_params(j.params{:});
    res = run_frames(j.scheme, P, j.seed);
    M = metrics(res);
    Q = nan(3, 99);
    del = (res.pStatus == 1);
    for c = 1:3
      L = sort(res.pLatMs(del & res.pClass == c));
      if ~isempty(L), Q(c, :) = L(max(1, ceil((1:99) / 100 * numel(L)))); end
    end
    job = j; %#ok<NASGU>
    save(fullfile('output', 'runs', [j.id '.mat']), 'M', 'Q', 'job', '-v7');
  end
  fprintf('smoke_test: runs done in %.0f s\n', toc(t0));
  collect_results();
  make_numbers_tex();
  make_figures();
  fprintf('SMOKE TEST PASSED\n');
end
