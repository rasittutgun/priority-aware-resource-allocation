function M = metrics(res)
% METRICS  Summary metrics of one run_frames result.
%
%   Packets still queued at the end of the run are excluded (their outcome
%   is unknown); M.pendingShare reports how many that is.
%
%   M.pdr            delivered / (delivered + dropped), all classes
%   M.pdrClass       same per class (1 x 3)
%   M.dropClass      deadline-miss rate per class = 1 - pdrClass
%   M.latMeanClass   mean latency of delivered packets per class [ms]
%   M.latP95Class    95th percentile latency per class [ms]
%   M.jain           Jain's index of x_k = delivered_k / decided_k over
%                    terminals with at least one decided packet
%   M.util           used SM cells / available SM cells
%   M.thrMbps        delivered payload rate [Mbit/s]
%   M.runtimeMs      mean scheduler run time per frame [ms]
%   M.runtimeP99Ms   99th percentile scheduler run time per frame [ms]
%   M.switchesPerPkt channel changes between consecutive slots of a terminal,
%                    per delivered packet
%   M.lbViol         lower-bound violations (proposed scheme only)
  P   = res.P;
  st  = res.pStatus;
  dec = (st == 1) | (st == 2);
  del = (st == 1);

  M.scheme = res.scheme;
  M.pdr    = sum(del) / max(sum(dec), 1);
  for c = 1:3
    inC = (res.pClass == c);
    M.pdrClass(c)  = sum(del & inC) / max(sum(dec & inC), 1);
    L = res.pLatMs(del & inC);
    if isempty(L)
      M.latMeanClass(c) = NaN; M.latP95Class(c) = NaN;
    else
      M.latMeanClass(c) = mean(L);
      Ls = sort(L);
      M.latP95Class(c) = Ls(max(1, ceil(0.95 * numel(Ls))));
    end
  end
  M.dropClass = 1 - M.pdrClass;

  K = P.K;
  dK = accumarray(res.pTerm(dec), double(del(dec)), [K 1]);
  nK = accumarray(res.pTerm(dec), 1, [K 1]);
  a  = nK > 0;
  x  = dK(a) ./ nK(a);
  M.jain = jain(x);
  % Jain within each class: priority deliberately favours class 1, so the
  % all-terminal index mixes intended and unintended unfairness.
  for c = 1:3
    ac = a & (res.cls(:) == c);
    M.jainClass(c) = jain(dK(ac) ./ nK(ac));
  end

  M.util    = res.usedCells / max(res.totalCells, 1);
  M.thrMbps = sum(del) * P.bitsPerSlot / (res.frames * P.frameMs * 1e-3) / 1e6;
  rt = sort(res.runtime) * 1e3;
  M.runtimeMs    = mean(rt);
  M.runtimeP99Ms = rt(max(1, ceil(0.99 * numel(rt))));
  M.switchesPerPkt = res.switches / max(sum(del), 1);
  M.lbViol       = res.lbViol;
  M.pendingShare = mean(st == 0);
end

function J = jain(x)
  if isempty(x), J = NaN;
  elseif sum(x) == 0, J = NaN;
  else, J = sum(x)^2 / (numel(x) * sum(x.^2));
  end
end
