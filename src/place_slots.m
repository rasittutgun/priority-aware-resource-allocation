function [F, got, chUsed, colUsed] = place_slots(F, id, want, pcfg, ul, cols)
% PLACE_SLOTS  Place up to WANT slots for terminal ID in the SM channels.
%   Shared by the proposed allocator and all baselines, so that scheduling
%   policies are compared with identical slot placement.
%
%   Half-duplex: the terminal never gets two cells in the same time index.
%   Terminals are frequency-agile: consecutive slots may be on different ULSCs.
%
%   pcfg.chanRule  'maxusable' (most usable cells for ID, tie -> least load)
%                  | 'leastload' (Eq. (10) of the submitted manuscript)
%   pcfg.spill     continue on further channels if the first one is short
%   pcfg.colPick   'leastcontested' | 'earliest'
%   ul             row indices of ULSC_1..ULSC_N in F
%   cols           column indices eligible for SM allocation
  got = 0; chUsed = []; colUsed = [];
  nc = numel(cols);
  maxUsable = strcmp(pcfg.chanRule, 'maxusable');
  leastCont = strcmp(pcfg.colPick, 'leastcontested');
  blk = F(ul, cols);
  while want > 0
    freeM  = (blk == 0);
    busy   = any(blk == id, 1);                       % time indices already used by ID
    usable = bsxfun(@and, freeM, ~busy);
    ua     = sum(usable, 2);
    if maxUsable
      a = sum(freeM, 2);                              % free cells per channel (load)
      [~, i] = max(ua * (nc + 1) + a);                % most usable, tie -> least load
    else
      [~, i] = max(sum(freeM, 2));                    % least-loaded channel
    end
    if ua(i) == 0, break; end
    cand = find(usable(i, :));
    if leastCont
      fc = sum(freeM, 1);                             % free cells per time index
      [~, o] = sort(cand - fc(cand) * (nc + 1));      % most free first, tie -> earliest
      cand = cand(o);
    end
    js = sort(cand(1:min(want, ua(i))));
    blk(i, js) = id;
    got     = got + numel(js);
    want    = want - numel(js);
    chUsed  = [chUsed, i];                            %#ok<AGROW>
    colUsed = [colUsed, cols(js)];                    %#ok<AGROW>
    if ~pcfg.spill, break; end
  end
  if got > 0
    F(ul, cols) = blk;
  end
end
