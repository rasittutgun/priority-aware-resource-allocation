function setup_paths()
% SETUP_PATHS  Add src/, tests/ and experiments/ to the Octave path and move
% to this folder, so that output/ and logs/ resolve correctly.
%
%   >> cd <...>/code/revised
%   >> setup_paths

  root = fileparts(mfilename('fullpath'));
  addpath(fullfile(root, 'src'), fullfile(root, 'tests'), fullfile(root, 'experiments'));
  cd(root);
end
