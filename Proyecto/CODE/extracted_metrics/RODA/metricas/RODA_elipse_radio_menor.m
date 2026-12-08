function valor = RODA_elipse_radio_menor(varargin)
%RODA_ELIPSE_RADIO_MENOR  Boundary min radius (r_a): semieje menor a de la elipse minima (cm).
%   VALOR = RODA_ELIPSE_RADIO_MENOR(ENTRADA, ...) devuelve el campo E.a de RODA_ELIPSE_MINIMA.
%   Opcion 'Elipse': elipse ya calculada (evita recalcular).
%   Origen: features/trajectory_boundaries.m (salida registrada como feature de RODA).
%   Depende de: RODA_elipse_minima.
    E = RODA_elipse_minima(varargin{:});
    valor = E.a;
end
