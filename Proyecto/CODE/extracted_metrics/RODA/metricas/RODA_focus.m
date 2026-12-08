function valor = RODA_focus(varargin)
%RODA_FOCUS  Focus (f): cuanto recorrido hay respecto al area que abarca. Adimensional.
%   VALOR = RODA_FOCUS(ENTRADA, ...) = 1 - a*b / ( L^2 / (4*pi) ),
%   con a, b = semiejes de la elipse minima y L = longitud del recorrido.
%   (Un circulo perfecto da ~0.68; una linea casi recta, ~1; puede ser negativo.)
%   Opcion 'Elipse': elipse ya calculada.
%   Origen: features/trajectory_focus.m
%   Depende de: RODA_elipse_minima, RODA_longitud.
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    E = RODA_elipse_minima(pts, 'Preprocesar', false, 'Config', cfg, 'Elipse', RODA_opcion(op, 'Elipse', []));
    L = RODA_longitud(pts, 'Preprocesar', false, 'Config', cfg);
    valor = 1 - E.a * E.b / (L ^ 2 / (4 * pi));
end
