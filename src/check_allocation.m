function [ok, msg] = check_allocation(F0, F, S)
% CHECK_ALLOCATION  Invariants every allocation must satisfy.
%   1) Reserved / control cells are unchanged.
%   2) Only previously free cells were assigned.
%   3) Half-duplex: no terminal holds two cells in the same time index.
%   4) No terminal receives more than its (post-cap) request.
%   5) Counts in S agree with F.
  ok = true; msg = '';
  ul = 3:size(F, 1);

  ctrl = true(size(F)); ctrl(ul, :) = (F0(ul, :) ~= 0);
  if any(F(ctrl) ~= F0(ctrl))
    ok = false; msg = 'reserved or pre-allocated cells were modified'; return;
  end
  newCells = (F0(ul, :) == 0) & (F(ul, :) ~= 0);
  blk = F(ul, :);
  if any(blk(newCells) <= 0)
    ok = false; msg = 'invalid status written into a free cell'; return;
  end
  blk = F(ul, :);
  for j = 1:size(blk, 2)
    v = blk(:, j); v = v(v > 0);
    if numel(v) ~= numel(unique(v))
      ok = false; msg = sprintf('half-duplex violation in time index %d', j); return;
    end
  end
  if nargin >= 3
    for k = 1:numel(S.term)
      t = S.term(k);
      cnt = sum(newCells(:) & (blk(:) == t.id));
      if cnt ~= t.alloc
        ok = false; msg = sprintf('S.alloc mismatch for SAT %d', t.id); return;
      end
      if t.alloc > t.req
        ok = false; msg = sprintf('SAT %d over-allocated', t.id); return;
      end
    end
  end
end
