function valor = RODA_dispersion_angular(varargin)
%RODA_DISPERSION_ANGULAR  Dispersion angular (d_ang, "Angular dispersion"), en rad.
%   VALOR = RODA_DISPERSION_ANGULAR(ENTRADA, ...) = max(ang) - min(ang), donde ang es el angulo
%   (con signo segun la coordenada y) entre (1,0) y el vector unitario centro-de-arena -> punto.
%   Si algun punto cae exactamente en el centro, el resultado es NaN (igual que el original).
%   Opciones: 'X0','Y0' (centro; defecto el de la arena).
%   Origen: features/trajectory_angular_dispersion.m
%   Sin dependencias (solo RODA_cargar_datos).
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    x0 = RODA_opcion(op, 'X0', cfg.CENTRE_X);
    y0 = RODA_opcion(op, 'Y0', cfg.CENTRE_Y);
    d = [pts(:, 2) - x0, pts(:, 3) - y0];
    d = d ./ repmat(sqrt(d(:, 1) .^ 2 + d(:, 2) .^ 2), 1, 2);
    u = [1, 0];
    ang_min = [];
    ang_max = [];
    for i = 1:size(d, 1)
        ang = abs(acos(dot(u, d(i, :)) / (norm(u) * norm(d(i, :)))));
        if d(i, 2) < 0
            ang = -ang;
        end
        if isempty(ang_min) || ang < ang_min
            ang_min = ang;
        end
        if isempty(ang_max) || ang > ang_max
            ang_max = ang;
        end
    end
    valor = ang_max - ang_min;
end
