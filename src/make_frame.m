function F = make_frame(N, M)
% MAKE_FRAME  Initialized time-frequency matrix as in Table I.
%   Column 1 and M: BC.  Column 2: RTS only.  Column 3: CTS.
%   Columns 4..M-1: RTS on ULCC, free SM cells on ULSC_1..ULSC_N.
  if nargin < 2, M = 11; end
  F = -4 * ones(N + 2, M);
  F(1, [1 M]) = -3;                  % BC
  F(1, 3)     = -1;                  % CTS
  F(2, [2, 4:M-1]) = -2;             % RTS
  F(3:end, 4:M-1)  = 0;              % available for SM
end
