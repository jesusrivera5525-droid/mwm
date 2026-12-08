function S = RODA_segmentar(varargin)
%RODA_SEGMENTAR  Divide la trayectoria en segmentos de longitud constante con traslape.
%   S = RODA_SEGMENTAR(ENTRADA, 'Longitud', lseg, 'Traslape', ovlp, ...)
%     lseg = longitud de la ventana en cm de CAMINO recorrido (RODA usa 250 o 300)
%     ovlp = traslape entre 0 y 1 (RODA usa 0.70 o 0.90)
%   Opcion: 'MinimoSegmentos' (defecto 1 = devuelve todo lo que devuelve la funcion original;
%           usa 2 para replicar el filtro de trajectories.partition(..., nmin = 2), que
%           descarta las trayectorias mas cortas que la ventana).
%
%   Regla (igual que trajectory_segmentation_constant_len.m):
%     off  = lseg*(1 - ovlp);   si L > lseg:  nseg = ceil((L - lseg)/off) + 1  (si no, nseg = 1)
%     off  = off + (L - lseg - off*(nseg-1))/nseg      % ultima ventana termina en L
%     segmento k (k = 0..nseg-1) = puntos con  k*off <= camino_acumulado <= k*off + lseg
%
%   S es un arreglo de estructuras con campos:
%     segmento     numero (1..nseg)            offset   camino acumulado al inicio del segmento (cm)
%     start_index  indice del 1er punto (como en el original: 0 si nseg == 1)
%     idx          indices de los puntos de la trayectoria incluidos
%     puntos       matriz Mx3 [T X Y] del segmento     longitud  longitud real del segmento (cm)
%   Origen: trajectory_segmentation_constant_len.m
%   Depende de: RODA_longitud.
%   B2 (05/12/2026): los puntos e indices de cada segmento se llenan en un buffer preasignado (antes crecian con [spts; fila] y [idx; i]
%   dentro del bucle). Mismo resultado.
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    lseg = RODA_opcion(op, 'Longitud', []);
    ovlp = RODA_opcion(op, 'Traslape', []);
    if isempty(lseg) || isempty(ovlp)
        error('RODA:parametros', 'Indica ''Longitud'' (cm) y ''Traslape'' (0-1), p. ej. ''Longitud'', 250, ''Traslape'', 0.9.');
    end
    nmin = RODA_opcion(op, 'MinimoSegmentos', 1);
    S = struct('segmento', {}, 'offset', {}, 'start_index', {}, 'idx', {}, 'puntos', {}, 'longitud', {});
    n = size(pts, 1);
    if n < 1
        return;
    end
    cumdist = zeros(1, n);
    for i = 2:n
        cumdist(i) = cumdist(i - 1) + norm(pts(i, 2:3) - pts(i - 1, 2:3));
    end
    off = lseg * (1. - ovlp);
    if cumdist(end) > lseg
        nseg = ceil((cumdist(end) - lseg) / off) + 1;
        off = off + (cumdist(end) - lseg - off * (nseg - 1)) / nseg;
    else
        nseg = 1;
    end
    buf = zeros(n, size(pts, 2));
    ib = zeros(n, 1);
    for seg = 0:(nseg - 1)
        starti = 0;
        seg_off = 0;
        m = 0;
        if nseg == 1
            spts = pts;
            idx = (1:n)';
            m = n;
        else
            for i = 1:n
                if cumdist(i) >= seg * off
                    if starti == 0
                        starti = i;
                    end
                    if cumdist(i) > (seg * off + lseg)
                        break;
                    end
                    if m == 0
                        seg_off = cumdist(i);
                    end
                    m = m + 1;
                    buf(m, :) = pts(i, :);
                    ib(m) = i;
                end
            end
            spts = buf(1:m, :);
            idx = ib(1:m);
        end
        if m == 0
            continue;
        end
        k = numel(S) + 1;
        S(k).segmento = seg + 1;
        S(k).offset = seg_off;
        S(k).start_index = starti;
        S(k).idx = idx;
        S(k).puntos = spts;
        S(k).longitud = RODA_longitud(spts, 'Preprocesar', false, 'Config', cfg);
    end
    if numel(S) < nmin
        S = S(1:0);
    end
end
