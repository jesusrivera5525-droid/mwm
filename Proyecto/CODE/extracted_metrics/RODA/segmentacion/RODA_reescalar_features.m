function Fn = RODA_reescalar_features(F)
%RODA_REESCALAR_FEATURES  Reescalado por rango que RODA aplica antes del clustering.
%   FN = RODA_REESCALAR_FEATURES(F) divide cada columna de F (segmentos x metricas) entre
%   (max - min) de esa columna. No resta el minimo (igual que semisupervised_clustering.m).
%   Debe aplicarse sobre TODOS los segmentos del dataset, no sobre un segmento aislado.
    Fn = F ./ repmat(max(F) - min(F), size(F, 1), 1);
end
