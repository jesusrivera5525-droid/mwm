function valor = RODA_elipse_radio_mayor(varargin)
%RODA_ELIPSE_RADIO_MAYOR  Boundary max radius (r_b): semieje mayor b de la elipse minima (cm).
%   VALOR = RODA_ELIPSE_RADIO_MAYOR(ENTRADA, ...) devuelve el campo E.b de RODA_ELIPSE_MINIMA.
%   Opcion 'Elipse': elipse ya calculada (evita recalcular).
%   Origen: features/trajectory_boundaries.m (salida registrada como feature de RODA).
%   Depende de: RODA_elipse_minima.
    E = RODA_elipse_minima(varargin{:});
    valor = E.b;
end
