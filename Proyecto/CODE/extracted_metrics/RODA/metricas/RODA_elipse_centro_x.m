function valor = RODA_elipse_centro_x(varargin)
%RODA_ELIPSE_CENTRO_X  Boundary centre x (x): centro X de la elipse minima (cm).
%   VALOR = RODA_ELIPSE_CENTRO_X(ENTRADA, ...) devuelve el campo E.x de RODA_ELIPSE_MINIMA.
%   Opcion 'Elipse': elipse ya calculada (evita recalcular).
%   Origen: features/trajectory_boundaries.m (salida registrada como feature de RODA).
%   Depende de: RODA_elipse_minima.
    E = RODA_elipse_minima(varargin{:});
    valor = E.x;
end
