function T = read_results(file)
% READ_RESULTS  Load results.csv into a struct of column vectors / cellstr.
  if nargin < 1, file = fullfile('output', 'results.csv'); end
  fid = fopen(file, 'r');
  hdr = strsplit(strtrim(fgetl(fid)), ',');
  nStr = 5;                                            % exp,scheme,variant,traffic,mode
  fmt  = [repmat('%s', 1, nStr), repmat('%f', 1, numel(hdr) - nStr)];
  C = textscan(fid, fmt, 'Delimiter', ',', 'TreatAsEmpty', {'NaN', 'nan'});
  fclose(fid);
  for i = 1:numel(hdr)
    T.(hdr{i}) = C{i};
  end
end
