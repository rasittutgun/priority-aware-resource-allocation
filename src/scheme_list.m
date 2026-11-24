function S = scheme_list()
% SCHEME_LIST  Schedulers compared in Section 5.
  legacy = struct('chanRule', 'leastload', 'spill', false, 'threePass', false, ...
                  'admission', false, 'demandReduction', true, 'colPick', 'earliest', ...
                  'expMode', 'global');
  S = struct('name', {}, 'type', {}, 'cfg', {});
  S(end + 1) = struct('name', 'Proposed',        'type', 'proposed', 'cfg', struct());
  S(end + 1) = struct('name', 'Proposed (lmin=2)', 'type', 'proposed', 'cfg', struct('lmin', 2));
  S(end + 1) = struct('name', 'Proposed (v1)',   'type', 'proposed', 'cfg', legacy);
  S(end + 1) = struct('name', 'FCFS-DAMA',       'type', 'baseline', 'cfg', struct('method', 'fcfs'));
  S(end + 1) = struct('name', 'Round-Robin',     'type', 'baseline', 'cfg', struct('method', 'rr'));
  S(end + 1) = struct('name', 'Strict Priority', 'type', 'baseline', 'cfg', struct('method', 'sp'));
  S(end + 1) = struct('name', 'Prop. Fair',      'type', 'baseline', 'cfg', struct('method', 'pf'));
  S(end + 1) = struct('name', 'EDF',             'type', 'baseline', 'cfg', struct('method', 'edf'));
end
