function [F, info] = RODA_segmentos_trayectoria(D, varargin)
%RODA_SEGMENTOS_TRAYECTORIA  Corta UN ensayo en tramos de longitud constante y calcula las 8 metricas de RODA en cada tramo.
%   [F, INFO] = RODA_SEGMENTOS_TRAYECTORIA(D, 'LongitudRel', 2.5, 'Traslape', 0.7, 'MinimoSegmentos', 2)
%     D            ensayo estandarizado (o ruta de un .mat de trayectoria)
%     LongitudRel  longitud de cada tramo en RADIOS DE ALBERCA (defecto 2.5). RODA usa 250 o 300 cm en su alberca de radio
%                  100 cm, o sea 2.5 o 3 radios; en tu alberca PF (radio 50 cm) 2.5 radios = 125 cm de CAMINO recorrido.
%     Traslape     0-1, cuanto se traslapan tramos consecutivos (RODA usa 0.70 o 0.90; 0.9 da muchisimos tramos casi iguales)
%     MinimoSegmentos  2 (defecto) = igual que RODA: si la trayectoria es mas corta que un tramo, no se segmenta (F vacia).
%                  Con 1 una trayectoria corta cuenta como un solo tramo (mas corto que los demas: no es comparable).
%   F      matriz K x 8 con [Median_radius IQR_radius Focus Centre_displacement Inner_radius_variation Platform_proximity
%          Boundary_eccentricity Longest_loop] de cada tramo (valores crudos, sin el reescalado por rango de RODA).
%   INFO   segmento, offset (camino acumulado al inicio, cm), longitud (cm), nombres de columna (prefijo RODA_) y longitud_ventana.
%   Depende de: RODA_metricas_segmentos (y de lo que ella usa), RODA_config_proyecto, RODA_registro_metricas.
    p = inputParser;
    addParameter(p, 'LongitudRel', 2.5);
    addParameter(p, 'Traslape', 0.7);
    addParameter(p, 'MinimoSegmentos', 2);
    parse(p, varargin{:});
    o = p.Results;
    if ~isstruct(D), D = PF_estandarizar_arena(D); end

    cfg = RODA_config_proyecto(D);
    REG = RODA_registro_metricas();
    simb = cfg.ORDEN_CLUSTERING;
    nombres = cell(1, numel(simb));
    for k = 1:numel(simb)
        nombres{k} = REG{find(strcmp(REG(:, 6), simb{k}), 1), 1};
    end
    lseg = o.LongitudRel * cfg.ARENA_R;
    F = zeros(0, numel(simb));
    info = struct('segmento', zeros(0, 1), 'offset', zeros(0, 1), 'longitud', zeros(0, 1), 'nombres', {nombres}, 'longitud_ventana', lseg);
    if D.n < 2, return; end

    M = [D.T(:), D.X(:), D.Y(:)];
    [F, si] = RODA_metricas_segmentos(M, 'Config', cfg, 'Set', 0, 'Longitud', lseg, 'Traslape', o.Traslape, ...
                                      'MinimoSegmentos', o.MinimoSegmentos);
    info.segmento = si.segmento(:);
    info.offset   = si.offset(:);
    info.longitud = si.longitud(:);
end
