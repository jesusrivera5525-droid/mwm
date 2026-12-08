function valor = RODA_desplazamiento_central(varargin)
%RODA_DESPLAZAMIENTO_CENTRAL  Desplazamiento central (D_ctr, "Centre displacement"): adimensional.
%   VALOR = RODA_DESPLAZAMIENTO_CENTRAL(ENTRADA, ...) = distancia entre el centro de la
%   elipse minima y el centro de la ARENA, dividida entre ARENA_R (100 cm).
%   Opcion 'Elipse': elipse ya calculada.
%   Origen: features/trajectory_centre_displacement.m
%   Depende de: RODA_elipse_minima.
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    E = RODA_elipse_minima(pts, 'Preprocesar', false, 'Config', cfg, 'Elipse', RODA_opcion(op, 'Elipse', []));
    valor = sqrt((E.x - cfg.CENTRE_X) ^ 2 + (E.y - cfg.CENTRE_Y) ^ 2) / cfg.ARENA_R;
end
