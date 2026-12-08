function valor = RODA_radio_iqr(varargin)
%RODA_RADIO_IQR  Rango intercuartil del radio (r_iqr, "IQR radius"): adimensional.
%   VALOR = RODA_RADIO_IQR(ENTRADA, ...) = iqr( ||p_i - c|| / ARENA_R ) = Q3 - Q1.
%   Opciones: 'CentroX','CentroY' (centro de referencia; defecto el de la arena).
%   Origen: features/trajectory_radius.m (salida 2, DispertionFunc = iqr).
%   Depende de: RODA_iqr.
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    x0 = RODA_opcion(op, 'CentroX', cfg.CENTRE_X);
    y0 = RODA_opcion(op, 'CentroY', cfg.CENTRE_Y);
    d = sqrt((pts(:, 2) - x0) .^ 2 + (pts(:, 3) - y0) .^ 2) / cfg.ARENA_R;
    valor = RODA_iqr(d);
end
