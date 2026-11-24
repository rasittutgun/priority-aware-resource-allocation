function x = poisson_rnd(lambda)
% POISSON_RND  Poisson samples without the statistics package.
%   Inversion for lambda <= 30, normal approximation above (exp(-lambda)
%   underflows for large lambda; the approximation error there is negligible).
  lambda = lambda(:);
  x = zeros(size(lambda));

  big = lambda > 30;
  x(big) = max(0, round(lambda(big) + sqrt(lambda(big)) .* randn(nnz(big), 1)));

  sm = find(~big);
  if isempty(sm), return; end
  l = lambda(sm);
  p = exp(-l); F = p; u = rand(size(l));
  y = zeros(size(l));
  todo = u > F; k = 0;
  while any(todo) && k < 200
    k = k + 1;
    p(todo) = p(todo) .* l(todo) / k;
    F(todo) = F(todo) + p(todo);
    y(todo) = k;
    todo = todo & (u > F);
  end
  x(sm) = y;
end
