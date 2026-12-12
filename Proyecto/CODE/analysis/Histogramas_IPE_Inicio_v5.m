function R = Histogramas_IPE_Inicio_v5(entrada, varargin)
%HISTOGRAMAS_IPE_INICIO_V5  IPE original y mejorado por grupo comparable: (plataforma) x (punto de inicio) x (entrenamiento | probe).
%
%   CAMBIOS DE LA v5 RESPECTO A LA v4
%     - Los PROBES quedan fuera de todo el analisis (opcion 'IncluirProbes', false por defecto): no hay fig. de probes y sus ensayos no entran
%       a las anclas, plataformas, grupos ni discrepancias. Con 'IncluirProbes', true se recupera el comportamiento de la v4.
%     - fig. 2: ahora un panel POR FASE (Adquisicion, Reentrenamiento, Reversal, Plataforma visible), cada uno con la plataforma de esa fase.
%     - fig. 5: las cajas se separan por FASE (eje x) y el color sigue siendo el inicio (antes se mezclaban las fases de una plataforma).
%
%   CAMBIOS DE LA v4 RESPECTO A LA v3 (solo la fig. 1; los calculos y las demas figuras no cambian)
%     - Se quitan los IDs rotulados de las discrepancias: solo quedan las x negras (los nombres estan en Discrepancias_inicio.xlsx).
%     - El "rango de tolerancia" ahora es una ZONA SOMBREADA por ancla (recortada a la alberca), con entrada propia en la leyenda que
%       dice el radio en radios y en cm. Un inicio pertenece a un ancla si cae dentro de su zona; si cae fuera de todas, es discrepancia.
%     - Las plataformas se rotulan solo "M1/M2/M3" (con fondo blanco) y su n va en la leyenda: ya no se encima con otros textos.
%
%   CAMBIOS DE LA v3 RESPECTO A LA v2 (a partir de la primera corrida con PF)
%     1) INICIOS PRINCIPALES: ya no se agrupa por tolerancia fina (salian 41 "inicios"). Se detectan ANCLAS: los puntos de inicio
%        dominantes (en PF, 4) y cada ensayo se asigna a su ancla mas cercana si queda a <= 'TolAncla' radios de ella.
%        Las anclas se nombran por su posicion en el grafico (Norte, Este, Sur, Oeste; arriba = +y de los datos).
%     2) PLATAFORMAS: se detectan con 'TolMeta' y se numeran M1, M2... por dia mediano (en PF: M1 dias 1-10, M2 dias 11-14, M3 dia 15).
%     3) PROBE (plataforma retirada): los ensayos con Probe = 1 forman sus propios grupos y NUNCA se mezclan con los de entrenamiento.
%     4) DISCREPANCIAS: ensayos cuyo inicio queda lejos de todas las anclas (o cuya plataforma es rara) van a un grupo aparte y se
%        listan en Discrepancias_inicio.xlsx para revisarlos a mano. No entran a ninguna comparacion.
%     5) FIGURAS: IPE original (arriba) e IPE mejorado (abajo) en la MISMA figura, una figura por plataforma, una columna por inicio.
%
%   GRUPO COMPARABLE = dataset + plataforma + inicio + tipo (Entrenamiento | Probe). En PF: 4 inicios x 3 plataformas = 12 grupos
%   de entrenamiento, mas los de probe.
%
%   IPE_medio_cm = IPE / duracion  |  IPE_rel = IPE / (duracion * D0)   (D0 = distancia inicio-plataforma). Ver el informe.
%
%   USO
%     R = Histogramas_IPE_Inicio_v5()                                  tabla mas reciente de la carpeta del dataset
%     R = Histogramas_IPE_Inicio_v5(Tabla)                             Tabla = salida del Tabulador (o ruta a su .mat/.xlsx)
%     R = Histogramas_IPE_Inicio_v5([], 'AgruparPor', 'Dia')           superpone por dia en lugar de por fase
%     R = Histogramas_IPE_Inicio_v5([], 'TolAncla', 0.25)              discrepancias mas estrictas
%
%   OPCIONES (pares nombre-valor)
%     'Dataset'          'PF'     codigo del dataset ('' = todos; cada uno se analiza por separado)
%     'AgruparPor'       'Fase'   columna que se superpone DENTRO de cada grupo (Fase | Dia | ...)
%     'IncluirProbes'    false    true = incluye los ensayos probe (plataforma retirada) en todo el analisis
%     'TolSemilla'       0.30     (radios) tolerancia para encontrar los inicios dominantes
%     'MinFracInicio'    0.05     una semilla es ancla si reune al menos esta fraccion de los ensayos
%     'NInicios'         []       si se da un numero (p. ej. 4), se toman las N semillas mas grandes en vez de usar MinFracInicio
%     'TolAncla'         0.35     (radios) distancia maxima de un inicio a su ancla; mas lejos = discrepancia
%     'TolMeta'          0.05     (radios) tolerancia para considerar la misma plataforma
%     'MinFracMeta'      0.01     plataformas con menos de esta fraccion de ensayos se tratan como "plataforma rara" (discrepancia)
%     'MinEnsayos'       8        minimo de ensayos para que un grupo de ENTRENAMIENTO sea comparable
%     'MinEnsayosProbe'  4        idem para grupos de PROBE
%     'NBins'            25       bins de los histogramas (bordes comunes por fila de cada figura)
%     'Escala'           'log'    'log' = log10(1+IPE) en el IPE original | 'lineal'
%     'Guardar'          true     PNG, .mat, .xlsx y Discrepancias_inicio.xlsx
%     'VerFiguras'       true     false = las cierra tras guardarlas
%     'CarpetaSalida'    ''       vacio = RESULTADOS/Analisis_Metricas_PF/<Dataset>/Histogramas_IPE_Inicio_<fecha>
%
%   FIGURAS (por dataset)
%     fig1  mapa de inicios: anclas, circulo de tolerancia, discrepancias (con ID) y plataformas
%     fig2  inicios separados por FASE (un panel por fase, con la plataforma de esa fase)
%     fig3  una por plataforma: filas = IPE original / IPE mejorado; columnas = inicio; lineas = niveles de 'AgruparPor'
%     fig4  probes (solo con 'IncluirProbes', true)
%     fig5  resumen: cajas por FASE (color = inicio), original y mejorado (comparacion ENTRE inicios solo orientativa)
%
%   DEVUELVE struct R con: Inicio (una fila por ensayo), Grupos, Resumen, Discrepancias, Anclas, Carpeta, Figuras.
%   Requiere MATLAB R2021a o posterior (boxchart con GroupByColor, tiledlayout, exportgraphics). kruskalwallis es opcional.
%   No ejecutado en MATLAB por quien lo escribio.

    if nargin < 1, entrada = []; end
    p = inputParser;  p.FunctionName = 'Histogramas_IPE_Inicio_v5';
    addParameter(p, 'Dataset', 'PF');
    addParameter(p, 'AgruparPor', 'Fase');
    addParameter(p, 'IncluirProbes', false);
    addParameter(p, 'TolSemilla', 0.30);
    addParameter(p, 'MinFracInicio', 0.05);
    addParameter(p, 'NInicios', []);
    addParameter(p, 'TolAncla', 0.35);
    addParameter(p, 'TolMeta', 0.05);
    addParameter(p, 'MinFracMeta', 0.01);
    addParameter(p, 'MinEnsayos', 8);
    addParameter(p, 'MinEnsayosProbe', 4);
    addParameter(p, 'NBins', 25);
    addParameter(p, 'Escala', 'log');
    addParameter(p, 'Guardar', true);
    addParameter(p, 'VerFiguras', true);
    addParameter(p, 'CarpetaSalida', '');
    parse(p, varargin{:});  o = p.Results;

    % ---------- rutas ----------
    aqui = fileparts(mfilename('fullpath'));  raiz = fileparts(fileparts(aqui));
    addpath(fullfile(raiz, 'CODE', 'common'));
    if isfolder(fullfile(raiz, 'CODE', 'extracted_metrics')), addpath(genpath(fullfile(raiz, 'CODE', 'extracted_metrics'))); end
    if exist('PF_estandarizar_arena', 'file') ~= 2, error('HistIPE:path', 'No encuentro PF_estandarizar_arena (CODE/extracted_metrics). Raiz deducida: %s', raiz); end
    analisis = fullfile(raiz, 'RESULTADOS', ['An' char(225) 'lisis_M' char(233) 'tricas_PF']);

    % ---------- tabla ----------
    ds = upper(char(o.Dataset));
    T = cargar_tabla(entrada, fullfile(analisis, ternario(isempty(ds), 'ALL_RESULTADOS', dataset_name_v1(ds))));
    req = {'ID', 'IPE', 'Duracion_s', 'Ruta', 'Estado', 'Dataset', char(o.AgruparPor)};
    faltan = setdiff(req, T.Properties.VariableNames);
    if ~isempty(faltan), error('HistIPE:columnas', 'Faltan columnas en la tabla: %s', strjoin(faltan, ', ')); end
    if ~isempty(ds), T = T(string(T.Dataset) == ds, :); end
    T = T(string(T.Estado) == "OK", :);
    if ~o.IncluirProbes && ismember('Probe', T.Properties.VariableNames), T = T(~(double(T.Probe) == 1), :); end
    if height(T) < 10, error('HistIPE:pocos', 'Solo %d ensayos utilizables.', height(T)); end

    carp = char(o.CarpetaSalida);
    if isempty(carp)
        carp = fullfile(analisis, ternario(isempty(ds), 'ALL_RESULTADOS', dataset_name_v1(ds)), ['Histogramas_IPE_Inicio_' datestr(now, 'yyyymmdd_HHMMSS')]); %#ok<TNOW1,DATST>
    end
    if o.Guardar && ~isfolder(carp), mkdir(carp); end

    % ---------- un analisis por dataset ----------
    dsList = unique(string(T.Dataset), 'stable');
    Inicio = table(); Grupos = table(); Resumen = table(); Disc = table(); Anclas = table(); figs = {};
    for d = 1:numel(dsList)
        Td = T(string(T.Dataset) == dsList(d), :);
        fprintf('\n=== Dataset %s: %d ensayos ===\n', char(dsList(d)), height(Td));
        [I1, G1, R1, D1, A1, F1] = analizar_dataset(Td, o, carp, char(dsList(d)));
        if isempty(I1), continue; end
        Inicio = [Inicio; I1]; Grupos = [Grupos; G1]; Resumen = [Resumen; R1]; Disc = [Disc; D1]; Anclas = [Anclas; A1]; figs = [figs, F1]; %#ok<AGROW>
    end

    if o.Guardar
        save(fullfile(carp, 'Histogramas_IPE_Inicio.mat'), 'Inicio', 'Grupos', 'Resumen', 'Disc', 'Anclas');
        try
            xl = fullfile(carp, 'Histogramas_IPE_Inicio.xlsx');
            writetable(Grupos, xl, 'Sheet', 'Grupos');
            if ~isempty(Resumen), writetable(Resumen, xl, 'Sheet', 'Resumen'); end
            writetable(Anclas, xl, 'Sheet', 'Anclas');
            writetable(Inicio, xl, 'Sheet', 'Inicio');
            if ~isempty(Disc)
                xd = fullfile(carp, 'Discrepancias_inicio.xlsx');
                writetable(Disc, xd, 'Sheet', 'Discrepancias');
                writetable(Anclas, xd, 'Sheet', 'Anclas');
                fprintf('Discrepancias de inicio: %d ensayos -> %s\n', height(Disc), xd);
            else
                fprintf('No hay discrepancias de inicio (no se escribe Discrepancias_inicio.xlsx).\n');
            end
        catch ME
            warning('HistIPE:excel', 'No pude escribir algun Excel (%s). El .mat si se guardo.', ME.message);
        end
        fprintf('Guardado en: %s\n', carp);
    end
    R = struct('Inicio', Inicio, 'Grupos', Grupos, 'Resumen', Resumen, 'Discrepancias', Disc, 'Anclas', Anclas, 'Carpeta', carp, 'Figuras', {figs});
end


% =====================================================================================
function [Inicio, Grupos, Resumen, Disc, Anclas, figs] = analizar_dataset(T, o, carp, cod)
    figs = {};  Inicio = table(); Grupos = table(); Resumen = table(); Disc = table(); Anclas = table();
    n0 = height(T);
    ipe = double(T.IPE);  dur = double(T.Duracion_s);

    % ---- inicio y plataforma de cada ensayo (cm, centro en (0,0)) ----
    sxc = nan(n0, 1); syc = nan(n0, 1); gxc = nan(n0, 1); gyc = nan(n0, 1); Rr = nan(n0, 1);
    for i = 1:n0
        try
            D = PF_estandarizar_arena(char(T.Ruta(i)));
            if D.n > 0
                Rr(i) = D.A.maze_diam / 2;  sxc(i) = D.X(1);  syc(i) = D.Y(1);
                gxc(i) = D.A.goal(1);  gyc(i) = D.A.goal(2);
            end
        catch ME
            warning('HistIPE:lectura', '%s: %s', char(T.ID(i)), ME.message);
        end
    end
    D0 = hypot(gxc - sxc, gyc - syc);
    ok = isfinite(sxc) & isfinite(gxc) & isfinite(ipe) & dur > 0 & D0 > 0;
    if any(~ok), fprintf('Se excluyen %d ensayos sin inicio/plataforma/IPE validos o con duracion 0.\n', sum(~ok)); end
    T = T(ok, :);  ipe = ipe(ok);  dur = dur(ok);  sxc = sxc(ok); syc = syc(ok); gxc = gxc(ok); gyc = gyc(ok); Rr = Rr(ok); D0 = D0(ok);
    n = height(T);
    if n < 10, warning('HistIPE:pocos', 'Dataset %s: solo %d ensayos validos; se omite.', cod, n); return; end
    if numel(unique(round(Rr))) > 1, warning('HistIPE:radio', 'Dataset %s tiene albercas de radios distintos; se normaliza por el radio de cada ensayo.', cod); end

    dia = colopt(T, 'Dia');  rat = colopt(T, 'Raton');  ens = colopt(T, 'Ensayo');
    esProbe = colopt(T, 'Probe') == 1;
    ipeMedio = ipe ./ dur;
    ipeRel   = ipe ./ (dur .* D0);
    sx = sxc ./ Rr;  sy = syc ./ Rr;  gx = gxc ./ Rr;  gy = gyc ./ Rr;
    grp = string(T.(char(o.AgruparPor)));
    [gn, ~, gi] = unique(grp, 'stable');
    col = lines(max(numel(gn), 7));

    % ---- plataformas: M1, M2... ordenadas por dia mediano; las raras -> 0 ----
    m0 = agrupar_puntos([gx gy], o.TolMeta);
    nm0 = accumarray(m0, 1);
    valida = find(nm0 >= max(1, o.MinFracMeta * n));
    if isempty(valida), valida = (1:max(m0))'; end
    if all(isnan(dia))
        clave = -nm0(valida);
    else
        clave = arrayfun(@(j) median(dia(m0 == j), 'omitnan'), valida);
    end
    [~, oo] = sort(clave);  valida = valida(oo);
    nM = numel(valida);  mi = zeros(n, 1);  mc = zeros(nM, 2);
    for j = 1:nM
        mj = m0 == valida(j);  mi(mj) = j;
        mc(j, :) = mean([gx(mj) gy(mj)], 1);
    end

    % ---- inicios: anclas = semillas dominantes ----
    [s0, sc0] = agrupar_puntos([sx sy], o.TolSemilla);
    ns0 = accumarray(s0, 1);
    if ~isempty(o.NInicios), k = min(o.NInicios, numel(ns0)); else, k = sum(ns0 >= o.MinFracInicio * n); end
    k = max(k, 1);
    anc = sc0(1:k, :);
    angA = atan2d(anc(:, 2), anc(:, 1));
    [~, o2] = sort(mod(90 - angA, 360));                    % orden horario desde el Norte
    anc = anc(o2, :);  angA = angA(o2);
    for it = 1:3                                            % refinar el centro de cada ancla con sus ensayos asignados
        dA = sqrt((sx - anc(:, 1)') .^ 2 + (sy - anc(:, 2)') .^ 2);
        [dmin, jmin] = min(dA, [], 2);
        asig = dmin <= o.TolAncla;
        for q = 1:k
            mq = asig & jmin == q;
            if any(mq), anc(q, :) = median([sx(mq) sy(mq)], 1); end
        end
    end
    dA = sqrt((sx - anc(:, 1)') .^ 2 + (sy - anc(:, 2)') .^ 2);
    [dmin, jmin] = min(dA, [], 2);
    ini = jmin;  ini(dmin > o.TolAncla) = 0;
    angA = atan2d(anc(:, 2), anc(:, 1));
    nombre = strings(k, 1);
    for q = 1:k
        if angA(q) >= 45 && angA(q) < 135, nombre(q) = "Norte";
        elseif angA(q) >= -45 && angA(q) < 45, nombre(q) = "Este";
        elseif angA(q) >= -135 && angA(q) < -45, nombre(q) = "Sur";
        else, nombre(q) = "Oeste";
        end
    end
    for q = 1:k                                             % nombres repetidos -> sufijo
        rep = find(nombre == nombre(q));
        if numel(rep) > 1 && rep(1) == q, for r = 2:numel(rep), nombre(rep(r)) = nombre(rep(r)) + "_" + r; end, end
    end
    fprintf('Anclas de inicio (%d): %s | plataformas (%d)\n', k, strjoin(nombre' + " (n=" + string(accumarray(max(ini, 1), ini > 0))' + ")", ', '), nM);

    % ---- discrepancias, tipo y grupo ----
    mA = ini == 0;  mB = mi == 0;
    esDisc = mA | mB;
    motivo = strings(n, 1);
    motivo(mA & ~mB) = "inicio lejos de las anclas (> TolAncla)";
    motivo(~mA & mB) = "plataforma en posicion rara";
    motivo(mA & mB)  = "inicio lejos de las anclas y plataforma rara";
    tipo = repmat("Entrenamiento", n, 1);  tipo(esProbe) = "Probe";
    metaN = "M" + string(mi);  metaN(mB) = "M?";
    iniN = repmat("Discrepancia", n, 1);  iniN(~mA) = nombre(ini(~mA));
    grupo = metaN + "|" + iniN + "|" + tipo;
    grupo(esDisc) = "Discrepancia";
    [ug, ~, gidx] = unique(grupo);
    nGrp = accumarray(gidx, 1);  nGrp = nGrp(gidx);
    minReq = ternario2(esProbe, o.MinEnsayosProbe, o.MinEnsayos);
    comp = ~esDisc & nGrp >= minReq;
    ancN = nombre(jmin);

    % ---- tabla por ensayo ----
    Inicio = table(repmat(string(cod), n, 1), string(T.ID), grp, tipo, metaN, iniN, grupo, esDisc, comp, motivo, dmin, ancN, ...
        ipe, ipeMedio, ipeRel, dur, D0, sxc, syc, sx, sy, gxc, gyc, Rr - hypot(sxc, syc), dia, rat, ens, string(T.Ruta), ...
        'VariableNames', {'Dataset', 'ID', 'Nivel', 'Tipo', 'Meta_id', 'Inicio', 'Grupo_clave', 'Discrepancia', 'Comparable', 'Motivo', ...
                          'Dist_a_ancla_radios', 'Ancla_mas_cercana', 'IPE_cms', 'IPE_medio_cm', 'IPE_rel', 'Duracion_s', 'D0_inicio_meta_cm', ...
                          'X_ini_cm', 'Y_ini_cm', 'X_ini_rel', 'Y_ini_rel', 'X_meta_cm', 'Y_meta_cm', 'Dist_ini_pared_cm', 'Dia', 'Raton', 'Ensayo', 'Ruta'});

    % ---- anclas ----
    Anclas = table(repmat(string(cod), k, 1), nombre, anc(:, 1) .* median(Rr), anc(:, 2) .* median(Rr), anc(:, 1), anc(:, 2), angA, ...
        accumarray(max(ini, 1), ini > 0, [k 1]), 'VariableNames', {'Dataset', 'Inicio', 'X_cm', 'Y_cm', 'X_rel', 'Y_rel', 'Angulo_deg', 'N_asignados'});

    % ---- discrepancias ----
    if any(esDisc)
        Disc = Inicio(esDisc, {'Dataset', 'ID', 'Motivo', 'Dist_a_ancla_radios', 'Ancla_mas_cercana', 'Nivel', 'Tipo', 'Dia', 'Raton', 'Ensayo', 'Meta_id', ...
                               'X_ini_cm', 'Y_ini_cm', 'X_ini_rel', 'Y_ini_rel', 'IPE_cms', 'IPE_rel', 'Duracion_s', 'Ruta'});
        Disc = sortrows(Disc, 'Dist_a_ancla_radios', 'descend');
    end
    fprintf('Discrepancias: %d de %d ensayos (%.1f %%).\n', nnz(esDisc), n, 100 * nnz(esDisc) / n);

    % ---- tabla de grupos ----
    filas = cell(numel(ug), 18);
    for u = 1:numel(ug)
        m = gidx == u;  f1 = find(m, 1);
        esD = esDisc(f1);
        filas(u, :) = {string(cod), ug(u), ternario(esD, "-", metaN(f1)), ternario(esD, "Discrepancia", iniN(f1)), ternario(esD, "-", tipo(f1)), ...
            nnz(m), ~esD && nnz(m) >= minReq(f1), median(gx(m)), median(gy(m)), median(sx(m)), median(sy(m)), median(D0(m)), ...
            median(Rr(m) - hypot(sxc(m), syc(m))), median(dur(m)), median(ipe(m)), median(ipeMedio(m)), median(ipeRel(m)), ...
            strjoin(cellstr(unique(grp(m), 'stable'))', ', ')};
    end
    Grupos = cell2table(filas, 'VariableNames', {'Dataset', 'Grupo_clave', 'Meta_id', 'Inicio', 'Tipo', 'N', 'Comparable', 'Meta_x_rel', 'Meta_y_rel', ...
        'Ini_x_rel', 'Ini_y_rel', 'D0_mediana_cm', 'Ini_dist_pared_cm', 'Duracion_mediana_s', 'IPE_cms_mediana', 'IPE_medio_cm_mediana', 'IPE_rel_mediana', 'Niveles'});
    Grupos = sortrows(Grupos, {'Meta_id', 'Tipo'});
    disp(Grupos(:, {'Meta_id', 'Inicio', 'Tipo', 'N', 'Comparable', 'D0_mediana_cm', 'Duracion_mediana_s', 'IPE_cms_mediana', 'IPE_medio_cm_mediana', 'IPE_rel_mediana'}));

    % ---- resumen por grupo comparable x nivel ----
    filasR = {};
    for u = 1:numel(ug)
        m = gidx == u;  f1 = find(m, 1);
        if ~comp(f1), continue; end
        pKW = NaN;
        try, pKW = kruskalwallis(ipeRel(m), grp(m), 'off'); catch, end %#ok<NOCOM>
        for g = 1:numel(gn)
            mg = m & gi == g;
            if ~any(mg), continue; end
            filasR(end+1, :) = {string(cod), metaN(f1), iniN(f1), tipo(f1), gn(g), nnz(mg), median(ipe(mg)), prctile(ipe(mg), 25), prctile(ipe(mg), 75), ...
                median(ipeMedio(mg)), median(ipeRel(mg)), prctile(ipeRel(mg), 25), prctile(ipeRel(mg), 75), pKW}; %#ok<AGROW>
        end
    end
    if ~isempty(filasR)
        Resumen = cell2table(filasR, 'VariableNames', {'Dataset', 'Meta_id', 'Inicio', 'Tipo', 'Nivel', 'N', 'IPE_cms_mediana', 'IPE_cms_Q1', 'IPE_cms_Q3', ...
            'IPE_medio_cm_mediana', 'IPE_rel_mediana', 'IPE_rel_Q1', 'IPE_rel_Q3', 'p_KruskalWallis_en_grupo'});
    end
    if ~any(comp), warning('HistIPE:sincomparables', 'Ningun grupo es comparable. Revisa tolerancias y la figura 1.'); end

    % ---- contexto para las figuras ----
    esLog = strcmpi(o.Escala, 'log');
    if esLog, vOrig = log10(1 + ipe); else, vOrig = ipe; end
    ctx = struct('mi', mi, 'ini', ini, 'probe', esProbe, 'comp', comp, 'grp', grp, 'gi', gi, 'gn', gn, 'col', col, 'iniNames', nombre, 'nM', nM, ...
                 'nb', o.NBins, 'esLog', esLog, 'vals', {{vOrig, ipeRel}}, 'valMostrar', {{ipe, ipeRel}}, 'AgruparPor', char(o.AgruparPor));
    th = linspace(0, 2*pi, 361);
    colI = lines(max(k, 7));

    % ---- fig 1: mapa de inicios ----
    f = figure('Color', 'w', 'Name', [cod ' inicios'], 'Position', [80 40 840 880]); hold on; axis equal
    ax1 = gca;
    rTolCm = o.TolAncla * median(Rr);
    pool = polyshape(cos(th(1:end-1)), sin(th(1:end-1)));
    plot(cos(th), sin(th), 'k-', 'LineWidth', 1.5, 'HandleVisibility', 'off');
    for b = 1:k                                              % zona de pertenencia de cada ancla (circulo de radio TolAncla, recortado a la alberca)
        zona = intersect(polyshape(anc(b, 1) + o.TolAncla * cos(th(1:end-1)), anc(b, 2) + o.TolAncla * sin(th(1:end-1))), pool);
        plot(ax1, zona, 'FaceColor', colI(b, :), 'FaceAlpha', 0.10, 'EdgeColor', colI(b, :), 'LineStyle', '--', 'LineWidth', 1.2, 'HandleVisibility', 'off');
    end
    for b = 1:k
        m = ini == b;
        scatter(sx(m) + 0.008 * randn(nnz(m), 1), sy(m) + 0.008 * randn(nnz(m), 1), 20, colI(b, :), 'filled', 'MarkerFaceAlpha', 0.4, ...
            'DisplayName', sprintf('%s (n=%d)', nombre(b), nnz(m)));
        plot(anc(b, 1), anc(b, 2), 'k+', 'MarkerSize', 12, 'LineWidth', 1.5, 'HandleVisibility', 'off');
    end
    if any(mA)
        scatter(sx(mA), sy(mA), 40, 'k', 'x', 'LineWidth', 1.3, 'DisplayName', sprintf('discrepancia de inicio (n=%d)', nnz(mA)));
    end
    patch(ax1, NaN, NaN, [0.6 0.6 0.6], 'FaceAlpha', 0.15, 'EdgeColor', [0.4 0.4 0.4], 'LineStyle', '--', ...
        'DisplayName', sprintf('zona de pertenencia (radio %.2f R = %.0f cm desde la cruz +)', o.TolAncla, rTolCm));
    for a = 1:nM
        plot(mc(a, 1), mc(a, 2), 'kp', 'MarkerFaceColor', 'y', 'MarkerSize', 15, 'DisplayName', sprintf('plataforma M%d (n=%d)', a, sum(mi == a)));
        text(mc(a, 1) + 0.07, mc(a, 2) + 0.05, sprintf('M%d', a), 'FontWeight', 'bold', 'BackgroundColor', 'w', 'Margin', 1);
    end
    xlim([-1.15 1.15]); ylim([-1.15 1.15]); xlabel('x / radio'); ylabel('y / radio'); box on; legend('Location', 'southoutside', 'NumColumns', 2);
    title(ax1, sprintf('%s: puntos de inicio por ancla', cod));
    subtitle(ax1, 'zona sombreada = pertenencia a un ancla; fuera de todas las zonas = discrepancia (x). IDs en Discrepancias_inicio.xlsx', 'FontSize', 8);
    figs{end+1} = guardar(f, carp, [cod '_fig1_inicios'], o.Guardar, o.VerFiguras);

    % ---- fig 2: inicios por FASE (un panel por fase, con la plataforma de esa fase) ----
    fasePanel = grp;
    if ismember('Fase', T.Properties.VariableNames), fasePanel = string(T.Fase); end
    fasesU = unique(fasePanel(~esProbe), 'stable');
    if any(~isnan(dia))
        mdia = arrayfun(@(q) median(dia(fasePanel == q & ~esProbe), 'omitnan'), fasesU);
        [~, oF] = sort(mdia);  fasesU = fasesU(oF);                % orden cronologico de las fases
    end
    nF = numel(fasesU);
    f = figure('Color', 'w', 'Name', [cod ' inicios por fase'], 'Position', [60 60 1150 ternario(nF > 2, 1000, 520)]);
    tl = tiledlayout(f, 'flow', 'TileSpacing', 'compact');
    for q = 1:nF
        mF = fasePanel == fasesU(q) & ~esProbe;
        ax = nexttile(tl); hold(ax, 'on'); axis(ax, 'equal');
        plot(ax, cos(th), sin(th), 'k-');
        for b = 1:k
            m = mF & ini == b;
            if any(m), scatter(ax, sx(m) + 0.008 * randn(nnz(m), 1), sy(m) + 0.008 * randn(nnz(m), 1), 16, colI(b, :), 'filled', 'MarkerFaceAlpha', 0.5); end
        end
        md = mF & mA;
        if any(md), scatter(ax, sx(md), sy(md), 30, 'k', 'x'); end
        mm = mi(mF & mi > 0);
        if ~isempty(mm)
            aM = mode(mm);
            plot(ax, mc(aM, 1), mc(aM, 2), 'kp', 'MarkerFaceColor', 'y', 'MarkerSize', 14);
            titulo = sprintf('%s (plataforma M%d, n=%d)', fasesU(q), aM, nnz(mF));
        else
            titulo = sprintf('%s (n=%d)', fasesU(q), nnz(mF));
        end
        xlim(ax, [-1.15 1.15]); ylim(ax, [-1.15 1.15]); box(ax, 'on');
        title(ax, titulo, 'FontSize', 10, 'Interpreter', 'none');
    end
    title(tl, [cod ': inicios por fase (color = ancla, igual que fig. 1; x negra = discrepancia; estrella = plataforma de la fase)']);
    figs{end+1} = guardar(f, carp, [cod '_fig2_inicios_por_fase'], o.Guardar, o.VerFiguras);

    % ---- fig 3: una por plataforma (entrenamiento) ----
    for a = 1:nM
        f = fig_meta(ctx, a, cod);
        if ~isempty(f), figs{end+1} = guardar(f, carp, sprintf('%s_fig3_IPE_M%d', cod, a), o.Guardar, o.VerFiguras); end %#ok<AGROW>
    end

    % ---- fig 4: probes ----
    f = fig_probe(ctx, cod);
    if ~isempty(f), figs{end+1} = guardar(f, carp, [cod '_fig4_probes'], o.Guardar, o.VerFiguras); end

    % ---- fig 5: resumen entre grupos de entrenamiento ----
    use = comp & ~esProbe;
    if any(use)
        f = figure('Color', 'w', 'Name', [cod ' resumen'], 'Position', [60 60 1500 560]);
        tl = tiledlayout(f, 1, 2, 'TileSpacing', 'compact');
        et = {'IPE original', 'IPE mejorado (IPE_{rel})'};
        for r = 1:2
            ax = nexttile(tl);
            boxchart(ax, categorical(cellstr(fasePanel(use)), cellstr(fasesU)), ctx.vals{r}(use), 'GroupByColor', categorical(cellstr(iniN(use)), cellstr(nombre)), 'MarkerStyle', '.');
            grid(ax, 'on'); title(ax, et{r}); xlabel(ax, 'fase');
            if r == 1
                ylabel(ax, ternario(esLog, 'IPE (cm\cdots), escala log', 'IPE (cm\cdots)')); if esLog, aplicar_ticks(ax, 'y'); end
            else
                ylabel(ax, 'IPE_{rel}'); legend(ax, 'Location', 'eastoutside');
            end
        end
        title(tl, sprintf('%s: entrenamiento por fase (color = inicio). Cada caja = un grupo comparable (fase x inicio); entre inicios solo orientativo', cod), 'FontSize', 10);
        figs{end+1} = guardar(f, carp, [cod '_fig5_resumen'], o.Guardar, o.VerFiguras);
    end
end


function f = fig_meta(ctx, a, cod)
% Una figura para la plataforma a: fila 1 = IPE original, fila 2 = IPE mejorado; una columna por inicio; lineas por nivel.
    nI = numel(ctx.iniNames);
    base = ctx.mi == a & ctx.ini > 0 & ~ctx.probe;
    use = base & ctx.comp;
    f = [];
    if ~any(use), return; end
    f = figure('Color', 'w', 'Name', sprintf('%s M%d', cod, a), 'Position', [30 40 1550 760]);
    tl = tiledlayout(f, 2, nI, 'TileSpacing', 'compact', 'Padding', 'compact');
    xl = {'IPE original (cm\cdots)', 'IPE mejorado (IPE_{rel})'};
    axs = gobjects(2, nI);  tiene = false(2, nI);
    usados = unique(ctx.gi(use))';
    for r = 1:2
        v = ctx.vals{r};
        ed = linspace(min(v(use)), max(v(use)), ctx.nb + 1);
        if ed(1) == ed(end), ed = linspace(ed(1) - 0.5, ed(1) + 0.5, ctx.nb + 1); end
        for b = 1:nI
            ax = nexttile(tl);  hold(ax, 'on');  axs(r, b) = ax;
            mtot = base & ctx.ini == b;  mu = use & ctx.ini == b;
            if r == 1, title(ax, sprintf('%s (n=%d)', ctx.iniNames(b), nnz(mtot)), 'Interpreter', 'none'); end
            if ~any(mu)
                text(ax, 0.5, 0.5, sprintf('sin grupo comparable\n(n=%d)', nnz(mtot)), 'Units', 'normalized', 'HorizontalAlignment', 'center', 'Color', [0.5 0.5 0.5]);
                set(ax, 'XTick', [], 'YTick', []);
                continue
            end
            tiene(r, b) = true;  q = 0;
            for g = usados
                mg = mu & ctx.gi == g;
                if nnz(mg) < 2, continue; end
                histogram(ax, v(mg), ed, 'Normalization', 'probability', 'DisplayStyle', 'stairs', 'LineWidth', 1.8, 'EdgeColor', ctx.col(g, :), 'HandleVisibility', 'off');
                xline(ax, median(v(mg)), '--', 'Color', ctx.col(g, :), 'LineWidth', 1.2, 'HandleVisibility', 'off');
                q = q + 1;
                text(ax, 0.98, 1 - 0.085 * q, sprintf('%s: n=%d, med %s', abreviar(ctx.gn(g)), nnz(mg), num2str(median(ctx.valMostrar{r}(mg)), 3)), ...
                    'Units', 'normalized', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'top', 'Color', ctx.col(g, :), 'FontSize', 8, 'FontWeight', 'bold');
            end
            xlim(ax, [ed(1) ed(end)]);  grid(ax, 'on');  box(ax, 'on');
            xlabel(ax, xl{r}, 'FontSize', 9);
            if r == 1 && ctx.esLog, aplicar_ticks(ax, 'x'); end
            if b == 1, ylabel(ax, 'proporcion de ensayos'); end
        end
        yl = 0;
        for b = 1:nI, if tiene(r, b), yl = max(yl, axs(r, b).YLim(2)); end, end
        for b = 1:nI, if tiene(r, b), ylim(axs(r, b), [0 yl * 1.45]); end, end
    end
    ax = axs(2, nI);  hold(ax, 'on');                         % leyenda unica con entradas ficticias
    for g = usados, plot(ax, NaN, NaN, '-', 'Color', ctx.col(g, :), 'LineWidth', 2, 'DisplayName', char(ctx.gn(g))); end
    plot(ax, NaN, NaN, 'k--', 'LineWidth', 1.2, 'DisplayName', 'mediana');
    lg = legend(ax, 'Location', 'eastoutside');
    try, lg.Layout.Tile = 'east'; catch, end %#ok<NOCOM>
    fasesM = strjoin(cellstr(unique(ctx.grp(base), 'stable'))', ', ');
    title(tl, sprintf('%s, plataforma M%d (%s): IPE original (arriba) e IPE mejorado (abajo), un panel por punto de inicio', cod, a, fasesM), 'Interpreter', 'none');
    subtitle(tl, 'linea escalonada = histograma (proporcion de ensayos, bordes comunes por fila); punteada = mediana; escalas x iguales entre inicios');
end


function f = fig_probe(ctx, cod)
% Probes: pocos ensayos por grupo, asi que se muestran los puntos individuales (no histogramas).
    nI = numel(ctx.iniNames);
    base = ctx.probe & ctx.ini > 0 & ctx.mi > 0;
    f = [];
    if ~any(base), return; end
    ma = unique(ctx.mi(base))';
    colM = lines(max(ctx.nM, 7));
    f = figure('Color', 'w', 'Name', [cod ' probes'], 'Position', [30 40 1500 640]);
    tl = tiledlayout(f, 2, nI, 'TileSpacing', 'compact', 'Padding', 'compact');
    xl = {'IPE original (cm\cdots)', 'IPE mejorado (IPE_{rel})'};
    etq = strings(1, numel(ma));
    for j = 1:numel(ma), etq(j) = sprintf('M%d: %s', ma(j), strjoin(cellstr(unique(ctx.grp(base & ctx.mi == ma(j)), 'stable'))', '/')); end
    for r = 1:2
        v = ctx.vals{r};
        lim = [min(v(base)) max(v(base))];  if lim(1) == lim(2), lim = lim + [-0.5 0.5]; end
        pad = 0.05 * diff(lim);
        for b = 1:nI
            ax = nexttile(tl);  hold(ax, 'on');
            if r == 1, title(ax, sprintf('%s (n=%d)', ctx.iniNames(b), nnz(base & ctx.ini == b)), 'Interpreter', 'none'); end
            for j = 1:numel(ma)
                m = base & ctx.ini == b & ctx.mi == ma(j);
                if ~any(m), continue; end
                scatter(ax, v(m), j + 0.10 * randn(nnz(m), 1), 40, colM(ma(j), :), 'filled', 'MarkerFaceAlpha', 0.7);
                plot(ax, median(v(m)) * [1 1], j + [-0.3 0.3], 'k-', 'LineWidth', 2);
            end
            xlim(ax, [lim(1) - pad, lim(2) + pad]);  ylim(ax, [0.4 numel(ma) + 0.6]);
            set(ax, 'YTick', 1:numel(ma), 'YTickLabel', ternario(b == 1, cellstr(etq), {}));
            xlabel(ax, xl{r}, 'FontSize', 9);  grid(ax, 'on');  box(ax, 'on');
            if r == 1 && ctx.esLog, aplicar_ticks(ax, 'x'); end
        end
    end
    title(tl, sprintf('%s: PROBES (plataforma retirada, 60 s). Puntos = ensayos; raya negra = mediana. Arriba IPE original, abajo IPE mejorado', cod), 'Interpreter', 'none');
    subtitle(tl, 'n muy chico por grupo: no hay estadistica inferencial confiable, solo descripcion');
end


function aplicar_ticks(ax, eje)
% Marcas legibles en unidades reales cuando el eje esta en log10(1+IPE).
    t = [0 10 100 1000 3000];
    if strcmp(eje, 'x'), set(ax, 'XTick', log10(1 + t), 'XTickLabel', string(t));
    else, set(ax, 'YTick', log10(1 + t), 'YTickLabel', string(t));
    end
end


function s = abreviar(x)
    s = char(x);
    if numel(s) > 15, s = s(1:15); end
end


function v = colopt(T, nom)
    if ismember(nom, T.Properties.VariableNames), v = double(T.(nom)); else, v = nan(height(T), 1); end
end


function [idx, cen] = agrupar_puntos(P, tol)
% Agrupa puntos 2D: repetidamente toma el punto con mas vecinos libres a distancia <= tol y le asigna a todos esos vecinos.
% Los grupos salen ordenados del mas grande al mas chico.
    n = size(P, 1);
    D2 = (P(:, 1) - P(:, 1)') .^ 2 + (P(:, 2) - P(:, 2)') .^ 2;
    vec = D2 <= tol ^ 2;
    libre = true(n, 1);  idx = zeros(n, 1);  k = 0;
    while any(libre)
        cnt = vec * double(libre);
        cnt(~libre) = -1;
        [~, c] = max(cnt);
        miem = vec(:, c) & libre;
        k = k + 1;  idx(miem) = k;  libre(miem) = false;
    end
    cnts = accumarray(idx, 1);
    [~, ord] = sort(cnts, 'descend');
    nuevo = zeros(1, k);  nuevo(ord) = 1:k;
    idx = nuevo(idx);  idx = idx(:);
    cen = zeros(k, 2);
    for j = 1:k, cen(j, :) = mean(P(idx == j, :), 1); end
end


function a = guardar(f, carp, nombre, flag, ver)
    a = '';
    if flag
        a = fullfile(carp, [nombre '.png']);
        exportgraphics(f, a, 'Resolution', 150);
    end
    if ~ver, close(f); end
end


function T = cargar_tabla(entrada, carpeta)
    if istable(entrada), T = entrada; return; end
    entrada = char(entrada);
    if isempty(entrada)
        L = dir(fullfile(carpeta, 'Tabla_Metricas_*.mat'));
        if isempty(L), error('HistIPE:sintabla', 'No hay Tabla_Metricas_*.mat en %s. Corre antes el Tabulador.', carpeta); end
        [~, i] = max([L.datenum]);  entrada = fullfile(L(i).folder, L(i).name);
        fprintf('Usando la tabla mas reciente: %s\n', entrada);
    elseif ~isfile(entrada)
        error('HistIPE:tabla', 'No encuentro la tabla "%s".', entrada);
    end
    [~, ~, ext] = fileparts(entrada);
    if strcmpi(ext, '.mat')
        S = load(entrada);
        if ~isfield(S, 'Tabla'), error('HistIPE:mat', 'El .mat no contiene la variable Tabla.'); end
        T = S.Tabla;
    else
        T = readtable(entrada, 'Sheet', 'Metricas');
    end
end


function r = ternario(c, a, b)
    if c, r = a; else, r = b; end
end


function v = ternario2(mascara, a, b)
% vector: a donde la mascara es true, b donde es false
    v = repmat(b, size(mascara));
    v(mascara) = a;
end
