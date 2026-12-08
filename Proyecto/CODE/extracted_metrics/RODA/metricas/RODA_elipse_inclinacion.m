function valor = RODA_elipse_inclinacion(varargin)
%RODA_ELIPSE_INCLINACION  Boundary inclination (inc): inclinacion de la elipse minima (rad; signo dependiente del SVD).
%   VALOR = RODA_ELIPSE_INCLINACION(ENTRADA, ...) devuelve el campo E.inc de RODA_ELIPSE_MINIMA.
%   Opcion 'Elipse': elipse ya calculada (evita recalcular).
%   Origen: features/trajectory_boundaries.m (salida registrada como feature de RODA).
%   Depende de: RODA_elipse_minima.
    E = RODA_elipse_minima(varargin{:});
    valor = E.inc;
end
