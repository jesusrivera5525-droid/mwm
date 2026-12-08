function valor = RODA_elipse_centro_y(varargin)
%RODA_ELIPSE_CENTRO_Y  Boundary centre y (y): centro Y de la elipse minima (cm).
%   VALOR = RODA_ELIPSE_CENTRO_Y(ENTRADA, ...) devuelve el campo E.y de RODA_ELIPSE_MINIMA.
%   Opcion 'Elipse': elipse ya calculada (evita recalcular).
%   Origen: features/trajectory_boundaries.m (salida registrada como feature de RODA).
%   Depende de: RODA_elipse_minima.
    E = RODA_elipse_minima(varargin{:});
    valor = E.y;
end
