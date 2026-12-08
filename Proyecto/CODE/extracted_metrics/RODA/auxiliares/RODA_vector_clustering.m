function [v, nombres] = RODA_vector_clustering(varargin)
%RODA_VECTOR_CLUSTERING  Las 8 metricas que RODA usa para el clustering (valores crudos).
%   [V, NOMBRES] = RODA_VECTOR_CLUSTERING(ENTRADA, ...) devuelve el vector fila 1x8 en el
%   orden de DEFAULT_FEATURE_SET de config_mwm.m:
%     [ r_12, r_iqr, f, D_ctr, Ri_CV, P_plat, ecc, L_max ]
%   (sin el reescalado por rango, que RODA hace sobre TODO el dataset: ver RODA_reescalar_features).
%   Calcula la elipse una sola vez y la reutiliza.
%   Depende de: RODA_elipse_minima y las 8 metricas.
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    E = RODA_elipse_minima(pts, 'Preprocesar', false, 'Config', cfg, 'Elipse', RODA_opcion(op, 'Elipse', []));
    c = {'Preprocesar', false, 'Config', cfg, 'Elipse', E};
    v = [RODA_radio_mediano(pts, c{:}), RODA_radio_iqr(pts, c{:}), RODA_focus(pts, c{:}), ...
         RODA_desplazamiento_central(pts, c{:}), RODA_variacion_radio_interno(pts, c{:}), ...
         RODA_proximidad_plataforma(pts, c{:}), RODA_excentricidad(pts, c{:}), RODA_bucle_mas_largo(pts, c{:})];
    nombres = cfg.ORDEN_CLUSTERING;
end
