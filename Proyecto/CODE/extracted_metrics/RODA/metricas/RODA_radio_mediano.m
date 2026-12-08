function valor = RODA_radio_mediano(varargin)
%RODA_RADIO_MEDIANO  Radio mediano (r_12, "Median radius"): adimensional (0 centro, 1 pared).
%   VALOR = RODA_RADIO_MEDIANO(ENTRADA, ...) = mediana( ||p_i - c|| / ARENA_R ),
%   con c = centro de la arena (0,0) y ARENA_R = 100 cm.
%   Opciones: 'CentroX','CentroY' (centro de referencia; defecto el de la arena).
%   Origen: features/trajectory_radius.m (salida 1, AveragingFunc = median).
%   Sin dependencias (solo RODA_cargar_datos).
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    x0 = RODA_opcion(op, 'CentroX', cfg.CENTRE_X);
    y0 = RODA_opcion(op, 'CentroY', cfg.CENTRE_Y);
    d = sqrt((pts(:, 2) - x0) .^ 2 + (pts(:, 3) - y0) .^ 2) / cfg.ARENA_R;
    valor = median(d);
end
