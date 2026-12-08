function valor = RODA_eficiencia(varargin)
%RODA_EFICIENCIA  [EXTRA, NO REGISTRADA EN RODA] Eficiencia = distancia inicio->plataforma / longitud.
%   VALOR = RODA_EFICIENCIA(ENTRADA, ...) = ||p_1 - plataforma|| / L  (0 si L = 0).
%   OJO: la funcion original (features/trajectory_efficiency.m) NO esta en el registro de
%   metricas de RODA y esta defectuosa: calcula  norm(dx, dy)  (norma-p de un escalar con p = dy)
%   en lugar de norm([dx dy]). Esta version implementa lo que pretendia: la distancia euclidiana.
%   Depende de: RODA_longitud.
    [pts, cfg] = RODA_cargar_datos(varargin{:});
    min_path = norm([pts(1, 2) - cfg.PLATFORM_X, pts(1, 3) - cfg.PLATFORM_Y]);
    len = RODA_longitud(pts, 'Preprocesar', false, 'Config', cfg);
    if len ~= 0
        valor = min_path / len;
    else
        valor = 0;
    end
end
