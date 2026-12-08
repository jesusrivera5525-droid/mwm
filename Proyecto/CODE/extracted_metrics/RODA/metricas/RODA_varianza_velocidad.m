function valor = RODA_varianza_velocidad(varargin)
%RODA_VARIANZA_VELOCIDAD  Varianza de la velocidad (v_var, "Speed variance"), (cm/s)^2.
%   VALOR = RODA_VARIANZA_VELOCIDAD(ENTRADA, ...) = var(V) con V la 4a columna
%   de RODA_PERFIL_VELOCIDAD (var de MATLAB, normalizada por N-1).
%   Origen: features/trajectory_variance_speed.m
%   Depende de: RODA_perfil_velocidad.
    [pts, cfg] = RODA_cargar_datos(varargin{:});
    perfil = RODA_perfil_velocidad(pts, 'Preprocesar', false, 'Config', cfg);
    valor = var(perfil(:, 4));
end
