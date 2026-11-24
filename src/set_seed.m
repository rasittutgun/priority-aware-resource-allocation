function set_seed(s)
% SET_SEED  Reproducible random numbers in Octave and MATLAB.
  if exist('OCTAVE_VERSION', 'builtin')
    rand('state', s); randn('state', s);   %#ok<RAND>
  else
    rng(s, 'twister');
  end
end
