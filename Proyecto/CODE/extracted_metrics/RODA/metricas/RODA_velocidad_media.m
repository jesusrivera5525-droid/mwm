function valor = RODA_velocidad_media(varargin)
%RODA_VELOCIDAD_MEDIA  Velocidad media (v_m, "Average speed"), en cm/s.
%   VALOR = RODA_VELOCIDAD_MEDIA(ENTRADA, ...) promedia len/dt solo en los
%   pasos entre puntos consecutivos con len > MinLongitud (defecto 1 cm).
%   Opcion: 'MinLongitud' (cm).   Devuelve NaN si ningun paso supera el umbral.
%   Origen: features/trajectory_average_speed.m
%   Sin dependencias (solo RODA_cargar_datos).
%   B2 (05/12/2026): el vector de velocidades se preasigna (antes crecia con temp = [temp, x] dentro del bucle). Mismo resultado.
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    min_len = RODA_opcion(op, 'MinLongitud', cfg.MIN_STEP_AVG_SPEED);
    temp = zeros(1, size(pts, 1));
    k = 0;
    for i = 2:size(pts, 1)
        len = norm(pts(i, 2:3) - pts(i - 1, 2:3));
        if len > min_len
            dt = pts(i, 1) - pts(i - 1, 1);
            k = k + 1;
            temp(k) = len / dt;
        end
    end
    valor = mean(temp(1:k));
end
