function valor = RODA_proximidad_plataforma(varargin)
%RODA_PROXIMIDAD_PLATAFORMA  Proximidad a la plataforma (P_plat, "Platform proximity"): fraccion 0-1.
%   VALOR = RODA_PROXIMIDAD_PLATAFORMA(ENTRADA, ...) = (longitud del recorrido que cae dentro del
%   circulo de radio 6*PLATFORM_R = 36 cm centrado en la plataforma) / (longitud total).
%   Mide fraccion de LONGITUD, no de tiempo (a pesar del nombre original "time_within_radius").
%   Opciones: 'Radio' (cm, defecto 36), 'X0','Y0' (centro del circulo; defecto la plataforma).
%   Origen: features/trajectory_time_within_radius.m (con los parametros del registro de config_mwm.m)
%   Sin dependencias (solo RODA_cargar_datos).
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    r  = RODA_opcion(op, 'Radio', cfg.PROXIMITY_FACTOR * cfg.PLATFORM_R);
    x0 = RODA_opcion(op, 'X0', cfg.PLATFORM_X);
    y0 = RODA_opcion(op, 'Y0', cfg.PLATFORM_Y);
    ltot = 0;
    lins = 0;
    for i = 2:size(pts, 1)
        d = pts(i, 2:3) - pts(i - 1, 2:3);
        f = pts(i - 1, 2:3) - [x0, y0];
        a = d * d';
        b = 2 * (f * d');
        c = f * f' - r ^ 2;
        disc = b ^ 2 - 4 * a * c;
        lseg = norm(pts(i, 2:3) - pts(i - 1, 2:3));
        ltot = ltot + lseg;
        if disc >= 0
            disc = sqrt(disc);
            t1 = (-b - disc) / (2 * a);
            t2 = (-b + disc) / (2 * a);
            if t1 >= 0 && t1 <= 1
                if t2 >= 0 && t2 <= 1
                    lins = lins + (t2 - t1) * lseg;
                else
                    lins = lins + (1 - t1) * lseg;
                end
            elseif t2 >= 0 && t2 <= 1
                lins = lins + t2 * lseg;
            elseif norm(pts(i - 1, 2:3) - [x0, y0]) <= r ...
                    && norm(pts(i, 2:3) - [x0, y0]) <= r
                lins = lins + lseg;
            end
        end
    end
    valor = lins / ltot;
end
