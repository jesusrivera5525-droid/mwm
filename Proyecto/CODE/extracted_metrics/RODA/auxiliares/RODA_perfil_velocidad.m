function perfil = RODA_perfil_velocidad(varargin)
%RODA_PERFIL_VELOCIDAD  Perfil de velocidad suavizado: matriz Nx4 [T X Y V] (cm/s).
%   PERFIL = RODA_PERFIL_VELOCIDAD(ENTRADA, ...)
%   La velocidad solo se actualiza cuando el desplazamiento desde el ultimo
%   punto de referencia supera 3 cm; entonces v = 0.5*v_previa + 0.5*len/dt.
%   Los puntos finales posteriores al ultimo salto quedan con v = 0.
%   Opcion: 'Umbral' (cm, defecto 3).
%   Origen: data_representation/trajectory_speed_impl.m (representacion 'Speed').
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    umbral = RODA_opcion(op, 'Umbral', cfg.MIN_STEP_SPEED_PROFILE);
    spd = zeros(1, size(pts, 1));
    prev = 1;
    for i = 2:size(pts, 1)
        len = norm(pts(i, 2:3) - pts(prev, 2:3));
        if len > umbral
            dt = pts(i, 1) - pts(prev, 1);
            if prev > 1
                spd(prev:i) = 0.5 * spd(prev - 1) + 0.5 * len / dt;
            else
                spd(1:i) = len / dt;
            end
            prev = i;
        end
    end
    perfil = [pts(:, 1), pts(:, 2), pts(:, 3), spd'];
end
