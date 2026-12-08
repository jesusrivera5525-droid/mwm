function valor = RODA_variacion_radio_interno(varargin)
%RODA_VARIACION_RADIO_INTERNO  Variacion del radio interno (Ri_CV, "Inner radius variation").
%   VALOR = RODA_VARIACION_RADIO_INTERNO(ENTRADA, ...) = iqr(r_i) / mediana(r_i), con
%   r_i = ||p_i - centro de la elipse minima|| / ARENA_R. 0 = circulo perfecto.
%   Opcion 'Elipse': elipse ya calculada.
%   Origen: features/trajectory_cv_inner_radius.m
%   Depende de: RODA_elipse_minima, RODA_radio_iqr, RODA_radio_mediano.
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    E = RODA_elipse_minima(pts, 'Preprocesar', false, 'Config', cfg, 'Elipse', RODA_opcion(op, 'Elipse', []));
    iqr_r = RODA_radio_iqr(pts, 'Preprocesar', false, 'Config', cfg, 'CentroX', E.x, 'CentroY', E.y);
    r = RODA_radio_mediano(pts, 'Preprocesar', false, 'Config', cfg, 'CentroX', E.x, 'CentroY', E.y);
    valor = iqr_r / r;
end
