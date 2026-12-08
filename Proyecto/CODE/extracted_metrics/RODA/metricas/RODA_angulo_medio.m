function valor = RODA_angulo_medio(varargin)
%RODA_ANGULO_MEDIO  Angulo medio (ang0, "Mean angle"), en rad (0 a pi).
%   VALOR = RODA_ANGULO_MEDIO(ENTRADA, ...) = |acos( u.v / (|u||v|) )| donde u = (1,0) y
%   v = suma de los vectores UNITARIOS que van del centro de la arena a cada punto
%   (una norma 0 se sustituye por 1e-5). Indica hacia que lado de la arena se concentra el tramo.
%   Opciones: 'X0','Y0' (centro; defecto el de la arena), 'DirX','DirY' (direccion de referencia; defecto 1,0).
%   Error si el resultado es NaN (igual que el assert del original).
%   Origen: features/trajectory_mean_angle.m
%   Sin dependencias (solo RODA_cargar_datos).
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    x0 = RODA_opcion(op, 'X0', cfg.CENTRE_X);
    y0 = RODA_opcion(op, 'Y0', cfg.CENTRE_Y);
    dx = RODA_opcion(op, 'DirX', 1);
    dy = RODA_opcion(op, 'DirY', 0);
    d = [pts(:, 2) - x0, pts(:, 3) - y0];
    norm_d = sqrt(d(:, 1) .^ 2 + d(:, 2) .^ 2);
    norm_d(norm_d == 0) = 1e-5;
    d = d ./ repmat(norm_d, 1, 2);
    u = [dx, dy];
    v = [sum(d(:, 1)), sum(d(:, 2))];
    valor = abs(acos(dot(u, v) / (norm(u) * norm(v))));
    assert(~isnan(valor));
    if valor > pi
        valor = 2 * pi - valor;
    end
end
