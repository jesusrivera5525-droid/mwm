function valor = RODA_densidad(varargin)
%RODA_DENSIDAD  Densidad (rho, "Density"): longitud por unidad de "area" a*b, en 1/cm.
%   VALOR = RODA_DENSIDAD(ENTRADA, ...) = L / (a*b)   (a, b = semiejes de la elipse minima).
%   Opcion 'Elipse': elipse ya calculada.
%   Origen: features/trajectory_density.m
%   Depende de: RODA_elipse_minima, RODA_longitud.
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    E = RODA_elipse_minima(pts, 'Preprocesar', false, 'Config', cfg, 'Elipse', RODA_opcion(op, 'Elipse', []));
    L = RODA_longitud(pts, 'Preprocesar', false, 'Config', cfg);
    valor = L / (E.a * E.b);
end
