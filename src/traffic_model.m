function T = traffic_model(P)
% TRAFFIC_MODEL  Per-terminal traffic class, priority, deadline and rate.
%   Class of each terminal drawn from P.classProb. Mean arrivals per frame
%   lambda_k = rho * C * w_k / sum(w), with w_k log-normal (P.hetSigma),
%   so the offered load is exactly rho on average while terminals differ.
  K = P.K;
  cp = cumsum(P.classProb(:)') / sum(P.classProb);
  r  = rand(K, 1);
  T.cls = 1 + sum(r > cp(1:end - 1), 2);
  T.prio     = P.prio(T.cls)';      T.prio = T.prio(:);
  T.deadline = P.deadline(T.cls)';  T.deadline = T.deadline(:);
  T.u        = P.u(T.cls)';         T.u = T.u(:);
  w = exp(P.hetSigma * randn(K, 1));
  T.lambda = P.rho * P.C * w / sum(w);
end
