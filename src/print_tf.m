function print_tf(F)
% PRINT_TF  Print a time-frequency matrix in the layout of Table VI.
  N = size(F, 1) - 2;
  names = [{'DLCC', 'ULCC'}, arrayfun(@(i) sprintf('ULSC%d', i), 1:N, 'UniformOutput', false)];
  fprintf('%-7s', '');
  for j = 1:size(F, 2)
    fprintf('%6s', sprintf('T%d', j));
  end
  fprintf('\n');
  for r = 1:size(F, 1)
    fprintf('%-7s', names{r});
    for j = 1:size(F, 2)
      v = F(r, j);
      switch v
        case -1, s = 'CTS';
        case -2, s = 'RTS';
        case -3, s = 'BC';
        case -4, s = '--';
        case 0,  s = '.';
        otherwise, s = sprintf('%d', v);
      end
      fprintf('%6s', s);
    end
    fprintf('\n');
  end
end
