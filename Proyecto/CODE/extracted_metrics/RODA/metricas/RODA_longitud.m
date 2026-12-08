function valor = RODA_longitud(varargin)
%RODA_LONGITUD  Longitud del recorrido (L, "Path length"), en cm.
%   VALOR = RODA_LONGITUD(ENTRADA, ...) suma las distancias entre puntos
%   consecutivos: L = sum( ||p_i - p_(i-1)|| ).   (ver RODA_cargar_datos para ENTRADA)
%   Origen: features/trajectory_length.m
%   Sin dependencias (solo RODA_cargar_datos).
    pts = RODA_cargar_datos(varargin{:});
    valor = 0;
    for i = 2:size(pts, 1)
        valor = valor + norm(pts(i, 2:3) - pts(i - 1, 2:3));
    end
end
