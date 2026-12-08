function [F, info] = RODA_metricas_segmentos(varargin)
%RODA_METRICAS_SEGMENTOS  Segmenta la trayectoria y calcula las 8 metricas de cada segmento.
%   [F, INFO] = RODA_METRICAS_SEGMENTOS(ENTRADA, 'Longitud', 250, 'Traslape', 0.9, ...)
%   F = matriz K x 8 (orden de RODA_vector_clustering); INFO.offset, INFO.longitud, INFO.segmento
%   describen cada fila. Acepta las mismas opciones que RODA_segmentar.
%   Depende de: RODA_segmentar, RODA_vector_clustering.
    [~, cfg] = RODA_cargar_datos(varargin{:});
    S = RODA_segmentar(varargin{:});
    F = zeros(numel(S), 8);
    info = struct('segmento', zeros(numel(S), 1), 'offset', zeros(numel(S), 1), 'longitud', zeros(numel(S), 1));
    for k = 1:numel(S)
        F(k, :) = RODA_vector_clustering(S(k).puntos, 'Preprocesar', false, 'Config', cfg);
        info.segmento(k) = S(k).segmento;
        info.offset(k) = S(k).offset;
        info.longitud(k) = S(k).longitud;
    end
end
