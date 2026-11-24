% TEST_TRACE  Reproduces the worked example of the manuscript (Tables I-VI)
% with the legacy settings, then runs the revised algorithm on the same
% input to produce the corrected example for the revision.
%
% Run from this folder:  >> test_trace

clear; clc;
fprintf('=== Worked example: N = 4 ULSCs, M = 11 slots, K = 7 SATs ===\n\n');

N = 4; M = 11;
F0 = make_frame(N, M);                         % Table I

% Table IV: [ID n e p l u]
R = [9641 5 2 3 -1 -1;
     6498 6 5 3 -1 -1;
      821 7 0 1 -1  5;
     1880 2 0 3 -1 -1;
     7315 4 0 3 -1 -1;
     8437 2 0 3 -1 -1;
     5446 5 0 2 -1 -1];

legacy = struct('expMode', 'global', 'colPick', 'earliest', 'fairness', true, 'lmin', 1, 'split', true, 'shuffle', false, ...
                'chanRule', 'leastload', 'spill', false, 'threePass', false, ...
                'admission', false, 'demandReduction', false);

%% A) Preprocessing: split rows must match Table V (as a multiset per priority)
[~, SA] = alloc_proposed(F0, R, legacy);
rowsA = sortrows(SA.rows(:, [4 1 2]));          % [p ID n]
expA  = sortrows([0 6498 5; 0 9641 2; 1 821 5; 2 5446 5; ...
                  3 1880 2; 3 9641 3; 3 8437 2; 3 6498 1; 3 7315 4]);
assert(isequal(rowsA, expA), 'A: preprocessing does not match Table V');
assert(all([SA.term.l] == 1), 'A: fairness update l_k = l_min failed');
assert(SA.term(3).req == 5, 'A: upper limit for SAT 821 not applied');
fprintf('A) Preprocessing matches Table V (before demand reduction).   PASS\n');

%% B) Legacy allocation on Table V must reproduce Table VI exactly
TV = [6498 5 5 0 1 -1;
      9641 2 2 0 1 -1;
       821 5 0 1 1  5;
      5446 5 0 2 1 -1;
      1880 2 0 3 1 -1;
      9641 3 2 3 1 -1;
      8437 2 0 3 1 -1;
      6498 1 5 3 1 -1;
      7315 3 0 3 1 -1];                         % Table V (after demand reduction)
cfgB = legacy; cfgB.presorted = true;
[FB, SB] = alloc_proposed(F0, TV, cfgB);

TVI = F0;                                       % Table VI, ULSC rows
TVI(3, 4:10) = [6498 6498 6498 6498 6498 8437 8437];
TVI(4, 4:10) = [9641 9641 1880 1880 9641 9641 9641];
TVI(5, 4:10) = [ 821  821  821  821  821 6498    0];
TVI(6, 4:10) = [5446 5446 5446 5446 5446 7315 7315];
assert(isequal(FB, TVI), 'B: legacy allocation does not reproduce Table VI');
[ok, msg] = check_allocation(F0, FB, SB); assert(ok, ['B: ' msg]);
fprintf('B) Legacy allocation reproduces Table VI exactly.             PASS\n');

%% C) Correct metrics of the submitted example
ids  = R(:, 1);
reqC = [5 6 5 2 4 2 5]';                        % post-cap requests (Table IV, u applied)
allocC = arrayfun(@(id) sum(FB(:) == id), ids);
x = allocC ./ reqC;
jainC = sum(x)^2 / (numel(x) * sum(x.^2));
fprintf('C) Submitted example: utilization %d/%d = %.1f%%, Jain = %.3f\n', ...
        sum(allocC), SB.C0, 100 * sum(allocC) / SB.C0, jainC);
fprintf('   (manuscript Sec. V reports 99.2%%; conclusion reports 0.96)\n');
assert(abs(jainC - 0.9657) < 1e-3, 'C: Jain index recomputation changed');
fprintf('   Free cell left: ULSC3-T10 (SAT 7315 cannot use it: already on ULSC4 at T10)\n\n');
print_tf(FB); fprintf('\n');

%% D) Revised algorithm on the same input (corrected example for the revision)
revised = struct('fairness', true, 'lmin', 1, 'shuffle', false);   % other fields: defaults
[FD, SD] = alloc_proposed(F0, R, revised);
[ok, msg] = check_allocation(F0, FD, SD); assert(ok, ['D: ' msg]);
assert(SD.expServed == SD.expRequested, 'D: not all expiring packets served');
assert(SD.lbViolations == 0, 'D: lower bound violated');
assert(SD.used == 28, 'D: expected all 28 cells used');
assert(abs(SD.jain - 0.9918) < 1e-3, 'D: Jain index changed');

fprintf('D) Revised algorithm (max-usable channel, spill-over, 3 passes, admission)\n');
fprintf('   %-6s %-6s %-4s %-4s %-6s %-6s %-9s\n', 'Pass', 'SAT', 'Ch', '#', 'Slots', '', '');
for s = 1:numel(SD.trace)
  t = SD.trace(s);
  fprintf('   %-6d %-6d %-4s %-4d %s\n', t.pass, t.id, mat2str(unique(t.channels)), ...
          numel(t.cols), mat2str(t.cols));
end
fprintf('\n   %-6s %-5s %-5s %-5s %-6s %-9s\n', 'SAT', 'req', 'l', 'alloc', 'expSrv', 'admitted');
for k = 1:numel(SD.term)
  t = SD.term(k);
  fprintf('   %-6d %-5d %-5d %-5d %-6d %-9d\n', t.id, t.req, t.l, t.alloc, t.expServed, t.admitted);
end
fprintf('\n   Utilization %d/%d = %.1f%%, Jain = %.3f, expiring served %d/%d\n\n', ...
        SD.used, SD.C0, 100 * SD.util, SD.jain, SD.expServed, SD.expRequested);
print_tf(FD);
fprintf('\nD) Revised allocation satisfies all invariants.               PASS\n');
