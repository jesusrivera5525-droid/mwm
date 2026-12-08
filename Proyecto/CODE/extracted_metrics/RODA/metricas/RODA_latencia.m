function valor = RODA_latencia(varargin)
%RODA_LATENCIA  Latencia (Lat, "Latency") en segundos.
%   VALOR = RODA_LATENCIA(ENTRADA, ...) = T(final) - T(inicial) de la
%   trayectoria YA recortada (se eliminan los puntos finales sobre la
%   plataforma, como hace RODA al cargar). Devuelve 0 si no quedan puntos.
%   Origen: features/trajectory_latency.m
%   Sin dependencias (solo RODA_cargar_datos).
    pts = RODA_cargar_datos(varargin{:});
    if size(pts, 1) > 0
        valor = pts(end, 1) - pts(1, 1);
    else
        valor = 0;
    end
end
