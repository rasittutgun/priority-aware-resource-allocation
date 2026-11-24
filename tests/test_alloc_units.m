% TEST_ALLOC_UNITS  Unit and randomized stress tests for alloc_proposed.m.
% Each test is tied to a reviewer comment. Run:  >> test_alloc_units

clear; clc;
if exist('OCTAVE_VERSION', 'builtin'), rand('state', 2026); else, rng(2026); end
nPass = 0;

%% U1 (R1.4): cap before split never yields a negative regular request
F0 = make_frame(4, 11);
R  = [1 10 8 2 -1 5];                           % n = 10, e = 8, u = 5
[F, S] = alloc_proposed(F0, R, struct('shuffle', false));
assert(all(S.rows(:, 2) >= 0), 'U1: negative request entry');
assert(size(S.rows, 1) == 1 && S.rows(1, 2) == 5 && S.rows(1, 8) == 1, ...
       'U1: expected a single expiring entry of 5 packets');
assert(S.term.e == 5 && S.term.expCapped == 3, 'U1: e_k <- min(e_k, n_k) not applied');
assert(S.term.alloc == 5 && S.term.expServed == 5, 'U1: allocation wrong');
[ok, msg] = check_allocation(F0, F, S); assert(ok, ['U1: ' msg]);
fprintf('U1 (R1.4) cap-then-split clamping                     PASS\n'); nPass = nPass + 1;

%% U2 (R1.5): spill-over to a second channel when one channel is short
F0 = make_frame(4, 11);
F0(3, 4:7)  = 99;                               % ULSC1 busy T4-T7
F0(4, 8:10) = 98;                               % ULSC2 busy T8-T10
F0(5, 4:10) = 97;  F0(6, 4:10) = 96;            % ULSC3, ULSC4 full
R = [1 7 0 1 -1 -1];
[F, S] = alloc_proposed(F0, R, struct('shuffle', false));
assert(S.term.alloc == 7, 'U2: spill-over should give all 7 slots');
[ok, msg] = check_allocation(F0, F, S); assert(ok, ['U2: ' msg]);
[~, S2] = alloc_proposed(F0, R, struct('shuffle', false, 'spill', false));
assert(S2.term.alloc == 4, 'U2: without spill-over only 4 slots fit');
fprintf('U2 (R1.5) spill-over: 7 slots with, 4 without          PASS\n'); nPass = nPass + 1;

%% U3 (R1.5): least-loaded channel is not the most usable one
F0 = make_frame(4, 11);
F0(3, 4:8)  = 1;                                % SAT 1 already holds ULSC1 T4-T8
F0(4, 9:10) = 50;                               % ULSC2: 5 free cells, all at T4-T8
F0(5, 4:6)  = 51;                               % ULSC3: 4 free cells (T7-T10)
F0(6, 4:10) = 52;                               % ULSC4 full
R = [1 2 0 1 -1 -1];
cfgL = struct('expMode', 'global', 'colPick', 'earliest', 'shuffle', false, 'chanRule', 'leastload', 'spill', false, ...
              'threePass', false, 'admission', false);
[~, SL] = alloc_proposed(F0, R, cfgL);
[F, SM] = alloc_proposed(F0, R, struct('shuffle', false));
assert(SL.term.alloc == 0, 'U3: least-loaded rule should pick ULSC2 and fail');
assert(SM.term.alloc == 2, 'U3: max-usable rule should place both packets');
[ok, msg] = check_allocation(F0, F, SM); assert(ok, ['U3: ' msg]);
fprintf('U3 (R1.5) least-loaded 0 slots, max-usable 2 slots     PASS\n'); nPass = nPass + 1;

%% U4 (R1.3): admission control when sum of lower bounds exceeds capacity
F0 = make_frame(1, 11);                         % 7 free cells
R  = [(1:10)', 3 * ones(10, 1), zeros(10, 1), 3 * ones(10, 1), -ones(10, 2)];
[F, S] = alloc_proposed(F0, R, struct('shuffle', false, 'lmin', 2));
assert(sum([S.term.admitted]) == 3, 'U4: expected 3 admitted terminals');
assert(S.lbViolations == 0, 'U4: admitted terminal below its lower bound');
assert(S.used == 7, 'U4: capacity not fully used');
[ok, msg] = check_allocation(F0, F, S); assert(ok, ['U4: ' msg]);
fprintf('U4 (R1.3) admission: 3 of 10 admitted, all get l_k     PASS\n'); nPass = nPass + 1;

%% U5 (R1.3): with enough capacity, every terminal gets its lower bound
F0 = make_frame(2, 11);                         % 14 free cells
R  = [1 10 0 1 -1 -1; 2 5 0 3 -1 -1; 3 5 0 3 -1 -1; 4 5 0 3 -1 -1];
[F, S] = alloc_proposed(F0, R, struct('shuffle', false, 'lmin', 2));
assert(all([S.term.alloc] >= 2), 'U5: lower bound not met');
[~, SL] = alloc_proposed(F0, R, struct('expMode', 'global', 'colPick', 'earliest', 'shuffle', false, 'lmin', 2, ...
          'chanRule', 'leastload', 'spill', false, 'threePass', false, 'admission', false));
fprintf('U5 (R1.3) guarantee: min alloc %d (legacy: %d)          PASS\n', ...
        min([S.term.alloc]), min([SL.term.alloc])); nPass = nPass + 1;

%% U6: expiring packets of low-priority terminals are served first
F0 = make_frame(2, 11);
R  = [1 10 0 1 -1 -1; 2 5 4 3 -1 -1; 3 5 3 3 -1 -1];
[F, S] = alloc_proposed(F0, R, struct('shuffle', false));
assert(S.expServed == 7, 'U6: expiring packets not all served');
[ok, msg] = check_allocation(F0, F, S); assert(ok, ['U6: ' msg]);
fprintf('U6 expiring packets served first: 7/7                  PASS\n'); nPass = nPass + 1;

%% U8: expiring packets of a low class must not pre-empt a higher class
F0 = make_frame(1, 11);                         % 7 free cells
R  = [1 3 0 1 -1 -1; 2 7 7 3 -1 -1];             % class-1 terminal vs. class-3 backlog all expiring
[~, Sw] = alloc_proposed(F0, R, struct('shuffle', false, 'lmin', 1));
[~, Sg] = alloc_proposed(F0, R, struct('shuffle', false, 'lmin', 1, 'expMode', 'global'));
assert(Sw.term(1).alloc == 3, 'U8: within-class mode must serve the class-1 terminal fully');
assert(Sg.term(1).alloc == 0, 'U8: global mode should starve class 1 (domino effect)');
fprintf('U8 overload: class-1 gets 3/3 within-class, 0/3 global  PASS\n'); nPass = nPass + 1;

%% U7: randomized stress test of all invariants and configurations
nCases = 3000; lbViol = 0; lbCases = 0; expMiss = 0; expCases = 0;
rules = {'maxusable', 'leastload'};
for c = 1:nCases
  N = randi(8); M = 5 + randi(25); K = randi(40);
  F0 = make_frame(N, M);
  pre = rand(size(F0)) < 0.15 & F0 == 0;        % some cells already allocated
  F0(pre) = 1000 + (1:nnz(pre))';               % unique IDs: no pre-existing half-duplex clash
  n = randi([0 15], K, 1);
  e = min(randi([0 18], K, 1), n + 3) .* (rand(K, 1) < 0.4);
  p = randi(3, K, 1);
  l = -ones(K, 1); m = rand(K, 1) < 0.3; l(m) = randi([0 3], nnz(m), 1);
  u = -ones(K, 1); m = rand(K, 1) < 0.3; u(m) = randi(8, nnz(m), 1);
  R = [(1:K)', n, e, p, l, u];
  modes = {'withinClass', 'global'};
  cfg = struct('expMode', modes{randi(2)}, 'colPick', 'leastcontested', 'chanRule', rules{randi(2)}, 'spill', rand < 0.5, ...
               'threePass', rand < 0.5, 'admission', rand < 0.5, ...
               'fairness', rand < 0.5, 'lmin', randi([0 3]), 'split', rand < 0.8);
  [F, S] = alloc_proposed(F0, R, cfg);
  [ok, msg] = check_allocation(F0, F, S);
  assert(ok, sprintf('U7 case %d: %s', c, msg));
  if cfg.threePass && cfg.admission && strcmp(cfg.chanRule, 'maxusable') && cfg.spill
    lbCases = lbCases + 1; lbViol = lbViol + (S.lbViolations > 0);
    if cfg.split && S.expRequested <= S.C0 && strcmp(cfg.expMode, 'global')
      expCases = expCases + 1; expMiss = expMiss + (S.expServed < S.expRequested);
    end
  end
end
fprintf('U7 stress: %d random cases, invariants hold            PASS\n', nCases);
fprintf('   revised config: lower-bound violations in %d of %d cases\n', lbViol, lbCases);
fprintf('   global mode: expiring not fully served in %d of %d cases (sum e <= C)\n', ...
        expMiss, expCases);
nPass = nPass + 1;

fprintf('\nAll %d tests passed.\n', nPass);
