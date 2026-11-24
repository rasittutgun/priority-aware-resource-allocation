function P = sim_params(varargin)
% SIM_PARAMS  Default simulation parameters (Table "Simulation parameters").
%   P = sim_params('K', 200, 'rho', 1.5, ...) overrides any field.
%
%   Frame model: each frame has Mslots SM time indices per ULSC plus the
%   four control columns of Table I (BC, RTS, CTS, BC). One packet occupies
%   one SM cell (one slot on one ULSC). Terminals are half-duplex
%   (one cell per time index) and frequency-agile (may retune between slots).

  % --- Air interface / frame ---
  P.N           = 8;        % number of ULSCs
  P.Mslots      = 40;       % SM time indices per frame and ULSC
  P.slotMs      = 0.5;      % slot duration [ms] (NR numerology mu = 1, 30 kHz SCS)
  P.bitsPerSlot = 900;      % payload per SM cell [bit] (~1.25 MHz, ~1.5 bit/s/Hz, 0.5 ms)
  P.capacityMode = 'fixedPerChannel';  % or 'fixedTotal' (N * Mslots = Ctot)
  P.Ctot        = 320;      % total SM cells per frame in 'fixedTotal' mode

  % --- Terminals and traffic ---
  P.K           = 100;      % number of terminals
  P.rho         = 1.0;      % offered load = mean arrivals / SM cells per frame
  P.classProb   = [0.2 0.3 0.5];   % share of terminals in class 1/2/3
  P.prio        = [1 2 3];         % priority p_k of each class (1 = highest)
  P.deadline    = [2 5 20];        % deadline of each class [frames after arrival]
  P.hetSigma    = 0.7;      % log-normal spread of per-terminal arrival rates
  P.traffic     = 'onoff';  % 'onoff' (bursty, default) or 'poisson'
  P.Ton         = 5;        % mean ON period [frames]  (geometric)
  P.Toff        = 15;       % mean OFF period [frames] (geometric); duty = Ton/(Ton+Toff)
  P.u           = [-1 -1 -1];      % upper limit u_k per class (-1 = none)
  P.lmin        = 1;        % global minimum allocation l_min

  % --- Run control ---
  P.nFrames     = 2000;     % simulated frames per run
  P.warmup      = 200;      % frames excluded from statistics
  P.tcPF        = 100;      % EWMA time constant of PF [frames]

  for i = 1:2:numel(varargin)
    P.(varargin{i}) = varargin{i + 1};
  end
  if strcmp(P.capacityMode, 'fixedTotal')
    P.Mslots = round(P.Ctot / P.N);
  end
  P.Mtot    = P.Mslots + 4;              % columns per frame incl. control
  P.frameMs = P.Mtot * P.slotMs;
  P.C       = P.N * P.Mslots;            % SM cells per frame
end
