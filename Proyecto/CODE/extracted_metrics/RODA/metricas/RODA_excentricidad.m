function valor = RODA_excentricidad(varargin)
%RODA_EXCENTRICIDAD  Excentricidad (ecc, "Boundary eccentricity"): 0 = circulo, ->1 = muy alargado.
%   VALOR = RODA_EXCENTRICIDAD(ENTRADA, ...) = sqrt(1 - a^2/b^2), con a <= b los
%   semiejes de la elipse minima que envuelve la trayectoria.
%   Opcion 'Elipse': elipse ya calculada.
%   Origen: features/trajectory_eccentricity.m
%   Depende de: RODA_elipse_minima.
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    E = RODA_elipse_minima(pts, 'Preprocesar', false, 'Config', cfg, 'Elipse', RODA_opcion(op, 'Elipse', []));
    valor = sqrt(1 - E.a ^ 2 / E.b ^ 2);
end
