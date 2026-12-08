function valor = RODA_distancia_minima_plataforma(varargin)
%RODA_DISTANCIA_MINIMA_PLATAFORMA  [EXTRA, NO REGISTRADA EN RODA] Acercamiento minimo al borde de la plataforma (cm).
%   VALOR = RODA_DISTANCIA_MINIMA_PLATAFORMA(ENTRADA, ...) = max( d_min - PLATFORM_R, 0 ), donde d_min es
%   la distancia minima del CENTRO de la plataforma a la poligonal de la trayectoria.
%   Es la 3a salida ("minimum") de features/trajectory_distance_platform.m, que en el original
%   no se puede ejecutar tal cual (usa g_config sin declararlo global y recibe la matriz de puntos
%   en lugar del objeto trayectoria).
    [pts, cfg] = RODA_cargar_datos(varargin{:});
    xplat = cfg.PLATFORM_X;
    yplat = cfg.PLATFORM_Y;
    minimo = 1e6;
    for i = 2:size(pts, 1)
        A = xplat - pts(i - 1, 2);
        B = yplat - pts(i - 1, 3);
        C = pts(i, 2) - pts(i - 1, 2);
        D = pts(i, 3) - pts(i - 1, 3);
        punto = A * C + B * D;
        len2 = C * C + D * D;
        param = punto / len2;
        if param < 0
            xx = pts(i - 1, 2);
            yy = pts(i - 1, 3);
        elseif param > 1
            xx = pts(i, 2);
            yy = pts(i, 3);
        else
            xx = pts(i - 1, 2) + param * C;
            yy = pts(i - 1, 3) + param * D;
        end
        d = sqrt((xplat - xx) ^ 2 + (yplat - yy) ^ 2);
        minimo = min([minimo, d]);
    end
    valor = max(minimo - cfg.PLATFORM_R, 0);
end
