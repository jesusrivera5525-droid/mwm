function [v, nombres, info] = RODA_metricas_trayectoria(D, varargin)
%RODA_METRICAS_TRAYECTORIA  Las metricas de RODA (20 registradas + 2 extras) de UN ensayo, para el Tabulador.
%   [V, NOMBRES, INFO] = RODA_METRICAS_TRAYECTORIA(D)
%     D        ensayo ya estandarizado (D = PF_estandarizar_arena(ruta)), o la ruta de un .mat de trayectoria.
%     V        vector fila 1 x 22 con los valores, en el orden de RODA_registro_metricas().
%     NOMBRES  nombres de columna (prefijo RODA_), mismo orden.
%     INFO     n_puntos (despues del recorte), n_recortados y errores (struct: simbolo -> mensaje, solo las que fallaron).
%   Opciones: 'Extras' (true) incluye las 2 metricas extra; 'Recortar' (true) aplica el recorte de RODA de los puntos
%   finales que estan a <= 1.5 x radio de plataforma de la plataforma (en ensayos de entrenamiento el raton ya esta subiendo).
%
%   Pasos: 1) arma las constantes con la arena del ensayo (RODA_config_proyecto); 2) preprocesa UNA vez con RODA_cargar_datos
%   (recorte final; sin calibracion ni centrado, tus datos ya vienen en cm y centrados); 3) corre RODA_todas_las_metricas
%   (la elipse se calcula una sola vez); 4) las 2 extras con sus funciones. Si una metrica falla queda NaN y el motivo en INFO.errores.
%   Las metricas de RODA NO se modificaron: este archivo solo les entrega los datos y las constantes correctas.
    p = inputParser;
    addParameter(p, 'Extras', true);
    addParameter(p, 'Recortar', true);
    parse(p, varargin{:});
    o = p.Results;
    if ~isstruct(D), D = PF_estandarizar_arena(D); end

    REG = RODA_registro_metricas();
    nR = size(REG, 1);
    v = nan(1, nR);
    nombres = REG(:, 1)';
    info = struct('n_puntos', 0, 'n_recortados', 0, 'errores', struct());
    if D.n < 1, return; end

    cfg = RODA_config_proyecto(D);
    M = [D.T(:), D.X(:), D.Y(:)];
    [pts, ~, ~, cinfo] = RODA_cargar_datos(M, 'Config', cfg, 'Recortar', logical(o.Recortar), 'Set', 0);
    info.n_puntos = size(pts, 1);
    if isfield(cinfo, 'preproceso'), info.n_recortados = cinfo.preproceso.n_recortados; end

    R = RODA_todas_las_metricas(pts, 'Preprocesar', false, 'Config', cfg);
    info.errores = R.errores;
    for k = 1:nR
        s = REG{k, 6};
        if isfield(R, s)
            x = R.(s);
            if isscalar(x), v(k) = x; end
        elseif o.Extras
            try
                x = feval(REG{k, 2}, pts, 'Preprocesar', false, 'Config', cfg);
                if isscalar(x), v(k) = x; end
            catch ME
                info.errores.(s) = ME.message;
            end
        end
    end
end
