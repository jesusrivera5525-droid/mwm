function R = Variabilidad_Mismo_Inicio_Final(entrada, varargin)
%VARIABILIDAD_MISMO_INICIO_FINAL  Compara nados del MISMO raton, desde el MISMO inicio y en la MISMA fase.
%
%   R = Variabilidad_Mismo_Inicio_Final([], 'Raton', 251)
%
%   entrada = tabla del Tabulador v4 (variable o ruta .mat; [] = la mas reciente).
%   Ver Variabilidad_Mismo_Inicio_Final_LEEME.txt para el detalle.
%
%   OPCIONES
%     'Raton'        []     [] = el primero; numero o vector; 'todos'
%     'Dataset'      'PF'
%     'Fases'        ["Adquisicion" "Reversal"]   fases en las que se mide variabilidad
%     'TolInicio'    0.35   (radios) distancia maxima de un inicio al centro de su zona
%     'NInicios'     4
%     'TolMeta'      0.05   (radios)
%     'SaltoMin'     0.30   (radios) paso minimo entre dos muestras para marcarlo como salto
%     'MargenFuera'  1.10   (radios) mas lejos del centro = fuera de la alberca
%     'TiempoMax'    60     (s)
%     'NPuntos'      101
%     'Guardar'      true
%     'VerFiguras'   []     [] = visibles, salvo con 'todos'
%     'MapaInicios'  false  true = agrega el mapa de zonas de inicio
%     'FiguraGeneral' true  variabilidad de todos los ratones (una ventana)
%     'FiguraRetencion' false  true = ventana con retencion dia 8 vs 10 de todos los ratones (la tabla siempre se guarda)

    if nargin < 1, entrada = []; end
    p = inputParser;  p.FunctionName = 'Variabilidad_Mismo_Inicio_Final';
    addParameter(p, 'Raton', []);
    addParameter(p, 'Dataset', 'PF');
    addParameter(p, 'Fases', ["Adquisicion" "Reversal"]);
    addParameter(p, 'TolInicio', 0.35);
    addParameter(p, 'NInicios', 4);
    addParameter(p, 'TolMeta', 0.05);
    addParameter(p, 'SaltoMin', 0.30);
    addParameter(p, 'MargenFuera', 1.10);
    addParameter(p, 'TiempoMax', 60);
    addParameter(p, 'NPuntos', 101);
    addParameter(p, 'Guardar', true);
    addParameter(p, 'VerFiguras', []);
    addParameter(p, 'MapaInicios', false);
    addParameter(p, 'FiguraGeneral', true);
    addParameter(p, 'FiguraRetencion', false);
    parse(p, varargin{:});  o = p.Results;
    fases = string(o.Fases);  fases = fases(:);

    % ------------------------------ rutas y tabla ------------------------------
    raiz = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    addpath(fullfile(raiz, 'CODE', 'common'));
    addpath(genpath(fullfile(raiz, 'CODE', 'extracted_metrics')));
    sch = standard_schema();
    carpDS = fullfile(raiz, 'RESULTADOS', ['An' char(225) 'lisis_M' char(233) 'tricas_PF'], dataset_name_v1(o.Dataset));
    T = cargar_tabla(entrada, carpDS);
    T = T(string(T.Dataset) == string(o.Dataset) & string(T.Estado) == "OK", :);
    if height(T) == 0, error('MismoInicio:vacia', 'No quedan ensayos utilizables.'); end
    T = sortrows(T, {'Cepa', 'Raton', 'Dia', 'Ensayo'});

    % ------------------------------ lectura, zonas y control de rastreo ------------------------------
    [E, Tray, Cam] = leer_ensayos(T, raiz, sch, o);
    E.Meta = zonas_meta([E.Meta_x E.Meta_y] ./ E.Radio, E.Dia, o.TolMeta);
    [zona, Anclas] = zonas_inicio([E.Inicio_x E.Inicio_y] ./ E.Radio, o.NInicios, o.TolInicio);
    E.Inicio = zona;
    [E, Saltos, Discrepancias] = revisar_rastreo(E, Tray, o);      % revisa TODOS los ensayos
    Orden = orden_inicios(E);
    completos = ~contains(Orden.Secuencia, '-') & ~contains(Orden.Secuencia, 'A');
    fprintf('Dias-raton con los 4 inicios, uno por ensayo: %d de %d (secuencias distintas: %d)\n', sum(completos), height(Orden), numel(unique(Orden.Secuencia(completos))));

    % ------------------------------ exclusiones ------------------------------
    motivo = strings(height(E), 1);
    motivo(~ismember(E.Fase, [fases; "Reentrenamiento"])) = "fase no incluida";
    motivo(E.Probe == 1) = "probe (sin plataforma)";
    motivo(motivo == "" & E.Inicio == "Atipico") = "inicio atipico";
    motivo(motivo == "" & E.Meta == "M?") = "meta en posicion rara";
    usar = motivo == "";
    Excluidos = E(~usar, {'ID', 'Sujeto', 'Fase', 'Dia', 'Ensayo'});
    Excluidos.Motivo = motivo(~usar);
    E = E(usar, :);  Tray = Tray(usar);  Cam = Cam(usar);  Saltos = Saltos(usar);

    % ------------------------------ estadistica ------------------------------
    [E, Grupos] = estadistica_grupos(E, Cam, fases);
    if height(Grupos) == 0, error('MismoInicio:singrupos', 'No hay grupos en las fases pedidas.'); end
    Promedios = promedios_por_inicio(Grupos, fases);
    Retencion = retencion_dia(E, Cam);
    disp(Promedios);
    fprintf('Trayectorias con discrepancia de rastreo: %d\n', height(Discrepancias));

    % ------------------------------ ratones y carpeta ------------------------------
    todos = (ischar(o.Raton) || isstring(o.Raton)) && strcmpi(o.Raton, 'todos');
    if todos
        sel = unique(E.Sujeto, 'stable');
    elseif isempty(o.Raton)
        sel = E.Sujeto(1);
    else
        sel = unique(E.Sujeto(ismember(E.Raton, o.Raton)), 'stable');
        if isempty(sel), error('MismoInicio:raton', 'No hay nados del raton pedido. Ratones: %s', num2str(unique(E.Raton)')); end
    end
    if isempty(o.VerFiguras), ver = ~todos; else, ver = logical(o.VerFiguras); end
    carp = '';
    if o.Guardar
        carp = fullfile(carpDS, ['Mismo_Inicio_Final_' datestr(now, 'yyyymmdd_HHMMSS')]); %#ok<TNOW1,DATST>
        if ~isfolder(carp), mkdir(carp); end
    end

    % ------------------------------ figuras ------------------------------
    if o.Guardar || ver
        if o.MapaInicios, terminar(fig_zonas(E, Anclas, o, ver), carp, 'zonas_de_inicio', ver); end
        if o.FiguraGeneral
            terminar(fig_general(Grupos, sel, ver), carp, 'variabilidad_todos_los_ratones', ver);
            terminar(fig_todos_inicios(E, sprintf('TODOS los ratones (%d)', numel(unique(E.Sujeto))), true(height(E), 1), ver), ...
                carp, 'todos_los_inicios_todos_los_ratones', ver);
        end
        if o.FiguraRetencion && height(Retencion) > 0
            terminar(fig_retencion_todos(Retencion, sel, ver), carp, 'retencion_todos_los_ratones', ver);
        end
        for s = 1:numel(sel)
            carpR = '';
            if o.Guardar
                carpR = fullfile(carp, char(sel(s)));
                if ~isfolder(carpR), mkdir(carpR); end
            end
            delRaton = E.Sujeto == sel(s);
            terminar(fig_general_raton(E, sel(s), ver), carpR, 'variabilidad_del_raton', ver);
            terminar(fig_todos_inicios(E, sel(s), delRaton, ver), carpR, 'todos_los_inicios', ver);
            for f = 1:numel(fases)
                if any(delRaton & E.Fase == fases(f))
                    terminar(fig_nados(E, Tray, Saltos, delRaton & E.Fase == fases(f), ver), carpR, sprintf('nados_%s', fases(f)), ver);
                end
            end
            terminar(fig_comparativa(E, delRaton, sel(s), Orden, ver), carpR, 'comparativa', ver);
            terminar(fig_inicios_juntos(E, delRaton, sel(s), ver), carpR, 'comparativa_inicios_juntos', ver);
            terminar(fig_inicio_fin(E, Tray, Saltos, delRaton, fases, sel(s), ver), carpR, 'inicio_fin_y_retencion', ver);
        end
    end

    % ------------------------------ guardar tablas ------------------------------
    R = struct('Ensayos', E, 'Grupos', Grupos, 'Promedios', Promedios, 'Retencion', Retencion, ...
               'Discrepancias', Discrepancias, 'Orden', Orden, 'Excluidos', Excluidos, 'Anclas', Anclas, 'Carpeta', carp, 'Parametros', o);
    if o.Guardar
        save(fullfile(carp, 'Mismo_Inicio_Final.mat'), 'R');
        xls = fullfile(carp, 'Mismo_Inicio_Final.xlsx');
        writetable(Promedios, xls, 'Sheet', 'Promedios');
        writetable(Grupos, xls, 'Sheet', 'Grupos');
        writetable(E, xls, 'Sheet', 'Ensayos');
        writetable(Anclas, xls, 'Sheet', 'Anclas');
        if height(Retencion) > 0, writetable(Retencion, xls, 'Sheet', 'Retencion'); end
        writetable(Orden, xls, 'Sheet', 'Orden_inicios');
        if height(Excluidos) > 0, writetable(Excluidos, xls, 'Sheet', 'Excluidos'); end
        if height(Discrepancias) > 0
            writetable(Discrepancias, fullfile(carp, 'Discrepancias_trayectoria.xlsx'));
        end
        fprintf('Guardado en: %s\n', carp);
    end
end

% =====================================================================================
%                                   DATOS Y AGRUPACION
% =====================================================================================
function T = cargar_tabla(entrada, carpDS)
    if istable(entrada), T = entrada; return; end
    entrada = char(entrada);
    if isempty(entrada)
        L = dir(fullfile(carpDS, 'Tabla_Metricas_*.mat'));
        if isempty(L), error('MismoInicio:sintabla', 'No hay tablas en %s. Corre primero el Tabulador v4.', carpDS); end
        [~, i] = max([L.datenum]);
        entrada = fullfile(L(i).folder, L(i).name);
        fprintf('Usando la tabla: %s\n', entrada);
    end
    S = load(entrada, 'Tabla');
    T = S.Tabla;
end

function [E, Tray, Cam] = leer_ensayos(T, raiz, sch, o)
    n = height(T);
    v = nan(n, 8);                       % Inicio_x Inicio_y Meta_x Meta_y Radio Dist Dur IPE
    radioMeta = nan(n, 1);
    Tray = cell(n, 1);  Cam = cell(n, 1);
    for i = 1:n
        ruta = char(string(T.Ruta(i)));
        if ~isfile(ruta)
            ruta = fullfile(raiz, 'DATA', sch.dir_all, char(string(T.Grupo_WT_OTHER(i))), [char(string(T.ID(i))) '.mat']);
        end
        D = PF_estandarizar_arena(ruta);
        if D.n < 2, continue; end
        a = PF_distancia_recorrida(D);
        b = PF_ipe(D);
        v(i, :) = [D.X(1), D.Y(1), D.A.goal(1), D.A.goal(2), D.A.maze_diam / 2, a{1, 2}, D.T(end) - D.T(1), b{1, 2}];
        radioMeta(i) = D.A.goal_diam / 2;
        Tray{i} = [D.X, D.Y, D.T];
        Cam{i} = remuestrear(D.X, D.Y, o.NPuntos);
    end
    ok = all(isfinite(v(:, 1:5)), 2);
    T = T(ok, :);  v = v(ok, :);  Tray = Tray(ok);  Cam = Cam(ok);
    E = table(string(T.ID), string(T.Dataset) + "-" + string(T.Cepa) + "-" + string(T.Raton), T.Raton, string(T.Fase), ...
        T.Dia, T.Ensayo, T.Probe, 'VariableNames', {'ID', 'Sujeto', 'Raton', 'Fase', 'Dia', 'Ensayo', 'Probe'});
    nombres = {'Inicio_x', 'Inicio_y', 'Meta_x', 'Meta_y', 'Radio', 'Dist_cm', 'Dur_s', 'IPE'};
    for k = 1:numel(nombres), E.(nombres{k}) = v(:, k); end
    E.Radio_meta = radioMeta(ok);
    E.Tiempo_agotado = E.Dur_s >= o.TiempoMax - 1;
    E.D0_cm = hypot(E.Meta_x - E.Inicio_x, E.Meta_y - E.Inicio_y);      % distancia recta inicio-plataforma
    E.Dist_rel = E.Dist_cm ./ E.D0_cm;                                   % 1 = nado directo
    E.Ensayo_acum = zeros(height(E), 1);                                 % nado numero N del raton (todas las fases)
    [~, ~, gs] = unique(E.Sujeto, 'stable');
    for q = 1:max(gs)
        ig = find(gs == q);
        [~, o2] = sortrows([E.Dia(ig) E.Ensayo(ig)]);
        E.Ensayo_acum(ig(o2)) = (1:numel(ig))';
    end
end

function meta = zonas_meta(G, dia, tol)
% Posiciones de meta distintas, numeradas M1, M2... por dia mediano. Las de menos del 1 % quedan como "M?".
    n = size(G, 1);
    id = zeros(n, 1);  k = 0;
    while any(id == 0)
        c = find(id == 0, 1);
        k = k + 1;
        id(id == 0 & hypot(G(:, 1) - G(c, 1), G(:, 2) - G(c, 2)) <= tol) = k;
    end
    cuenta = accumarray(id, 1);
    validas = find(cuenta >= 0.01 * n);
    [~, orden] = sort(arrayfun(@(j) median(dia(id == j)), validas));
    validas = validas(orden);
    meta = repmat("M?", n, 1);
    for j = 1:numel(validas), meta(id == validas(j)) = "M" + j; end
end

function [zona, Anclas] = zonas_inicio(P, nMax, tol)
% Busca las concentraciones de puntos de inicio (en radios) y asigna cada nado a la mas cercana.
    n = size(P, 1);
    D = hypot(P(:, 1) - P(:, 1)', P(:, 2) - P(:, 2)');
    libre = true(n, 1);  anc = zeros(0, 2);  vecino = 0.30;
    while size(anc, 1) < nMax && any(libre)
        cuenta = sum(D <= vecino & libre', 2);
        cuenta(~libre) = -1;
        [m, c] = max(cuenta);
        if m < 0.05 * n, break; end
        anc(end + 1, :) = median(P(D(:, c) <= vecino & libre, :), 1); %#ok<AGROW>
        libre(D(:, c) <= 2 * vecino) = false;
    end
    if isempty(anc), error('MismoInicio:anclas', 'No encontre zonas de inicio.'); end
    for it = 1:3
        [dmin, j] = min(hypot(P(:, 1) - anc(:, 1)', P(:, 2) - anc(:, 2)'), [], 2);
        for q = 1:size(anc, 1)
            m = j == q & dmin <= tol;
            if any(m), anc(q, :) = median(P(m, :), 1); end
        end
    end
    [dmin, j] = min(hypot(P(:, 1) - anc(:, 1)', P(:, 2) - anc(:, 2)'), [], 2);
    puntos = ["Este"; "Norte"; "Oeste"; "Sur"];
    nombre = puntos(mod(round(atan2d(anc(:, 2), anc(:, 1)) / 90), 4) + 1);
    for q = 2:numel(nombre)
        r = sum(startsWith(nombre(1:q - 1), nombre(q)));
        if r > 0, nombre(q) = nombre(q) + "_" + (r + 1); end
    end
    zona = nombre(j);
    zona(dmin > tol) = "Atipico";
    Anclas = table(nombre, anc(:, 1), anc(:, 2), 'VariableNames', {'Inicio', 'X_radios', 'Y_radios'});
end

function [E, Saltos, Disc] = revisar_rastreo(E, Tray, o)
% Marca (sin borrar) saltos entre muestras consecutivas y puntos fuera de la alberca.
    n = height(E);
    Saltos = cell(n, 1);
    E.Revisar_rastreo = false(n, 1);
    filas = cell(0, 15);
    for i = 1:n
        xy = Tray{i}(:, 1:2);  t = Tray{i}(:, 3);
        paso = hypot(diff(xy(:, 1)), diff(xy(:, 2)));
        dt = diff(t);
        umbral = max(o.SaltoMin * E.Radio(i), 4 * median(paso));
        s = find(paso > umbral);
        radial = hypot(xy(:, 1), xy(:, 2));
        fuera = find(radial > o.MargenFuera * E.Radio(i));
        Saltos{i} = s;
        if isempty(s) && isempty(fuera), continue; end
        E.Revisar_rastreo(i) = true;
        texto = strings(0, 1);  tipo = strings(0, 1);
        largo = 0;  seg = NaN;  inter = NaN;  vel = NaN;
        if ~isempty(s)
            [largo, k] = max(paso(s));  k = s(k);
            seg = t(k) - t(1);  inter = dt(k);  vel = largo / inter;
            if inter > 2 * median(dt)
                tipo(end + 1) = "hueco sin muestras"; %#ok<AGROW>
                texto(end + 1) = sprintf('En el segundo %.1f faltan muestras durante %.2f s y la trayectoria une %.1f cm en linea recta.', seg, inter, largo); %#ok<AGROW>
            else
                tipo(end + 1) = "salto de posicion"; %#ok<AGROW>
                texto(end + 1) = sprintf('En el segundo %.1f la posicion salta %.1f cm en %.2f s (%.0f cm/s).', seg, largo, inter, vel); %#ok<AGROW>
            end
        end
        if ~isempty(fuera)
            tipo(end + 1) = "fuera de la alberca"; %#ok<AGROW>
            texto(end + 1) = sprintf('%d muestra(s) fuera de la alberca; la mas lejana a %.1f cm del centro (radio %.0f cm).', numel(fuera), max(radial), E.Radio(i)); %#ok<AGROW>
            if radial(end) > o.MargenFuera * E.Radio(i)
                texto(end) = texto(end) + " La trayectoria TERMINA fuera de la alberca: probable retiro anticipado del animal.";
            end
        end
        pct = 100 * sum(paso(s)) / max(sum(paso), eps);
        filas(end + 1, :) = {E.ID(i), E.Sujeto(i), E.Fase(i), E.Dia(i), E.Ensayo(i), E.Inicio(i), strjoin(tipo', " + "), ...
            numel(s), largo, seg, inter, vel, numel(fuera), pct, strjoin(texto', " ")}; %#ok<AGROW>
    end
    Disc = cell2table(filas, 'VariableNames', {'ID', 'Sujeto', 'Fase', 'Dia', 'Ensayo', 'Inicio', 'Tipo', 'N_saltos', ...
        'Salto_max_cm', 'Segundo_del_salto', 'Intervalo_s', 'Velocidad_cm_s', 'N_puntos_fuera', 'Pct_distancia_en_saltos', 'Explicacion'});
end

function [E, Grupos] = estadistica_grupos(E, Cam, fases)
% Grupo = raton + fase + meta + inicio. El reentrenamiento no forma grupos (1 nado por inicio).
    n = height(E);
    E.Grupo = zeros(n, 1);
    E.Nado_en_grupo = zeros(n, 1);
    E.Forma_vs_primero_cm = nan(n, 1);
    E.Forma_media_vs_otros_cm = nan(n, 1);
    en = find(ismember(E.Fase, fases));
    Grupos = table();
    if isempty(en), return; end
    [~, ~, g] = unique(E.Sujeto(en) + "|" + E.Fase(en) + "|" + E.Meta(en) + "|" + E.Inicio(en), 'stable');
    E.Grupo(en) = g;
    filas = cell(max(g), 17);
    for q = 1:max(g)
        ig = en(g == q);                           % ya en orden de dia y ensayo
        k = numel(ig);
        E.Nado_en_grupo(ig) = 1:k;
        M = zeros(k);
        for a = 1:k
            for b = 1:k
                M(a, b) = distancia_forma(Cam{ig(a)}, Cam{ig(b)});
            end
        end
        E.Forma_vs_primero_cm(ig) = M(:, 1);
        vd = NaN;  dispt = NaN;  forma = NaN;
        if k >= 2
            E.Forma_media_vs_otros_cm(ig) = sum(M, 2) / (k - 1);
            vd = var(E.Dist_cm(ig));
            dispt = mean(sum(var(cat(3, Cam{ig}), 0, 3), 2));
            forma = M(k, 1);
        end
        i1 = ig(1);  iz = ig(end);
        filas(q, :) = {E.Sujeto(i1), E.Fase(i1), E.Meta(i1), E.Inicio(i1), k, sum(E.Revisar_rastreo(ig)), mean(E.Dist_cm(ig)), vd, ...
            sqrt(vd), dispt, sqrt(dispt), E.ID(i1), E.ID(iz), E.Dist_cm(iz) - E.Dist_cm(i1), E.Dur_s(iz) - E.Dur_s(i1), ...
            E.IPE(iz) - E.IPE(i1), forma};
    end
    Grupos = cell2table(filas, 'VariableNames', {'Sujeto', 'Fase', 'Meta', 'Inicio', 'N', 'N_revisar_rastreo', 'Dist_media_cm', ...
        'Var_dist_cm2', 'DE_dist_cm', 'Dispersion_tray_cm2', 'Dispersion_RMS_cm', 'ID_primero', 'ID_ultimo', ...
        'Ultimo_menos_primero_dist_cm', 'Ultimo_menos_primero_dur_s', 'Ultimo_menos_primero_IPE', 'Ultimo_vs_primero_forma_cm'});
end

function P = promedios_por_inicio(G, fases)
% Promedio entre ratones de la varianza, SIN mezclar inicios ni fases.
    G = G(G.N >= 2, :);
    zonas = ordenar_zonas(unique(G.Inicio));
    filas = cell(0, 8);
    for f = 1:numel(fases)
        for z = 1:numel(zonas)
            H = G(G.Fase == fases(f) & G.Inicio == zonas(z), :);
            if height(H) == 0, continue; end
            filas(end + 1, :) = {fases(f), zonas(z), height(H), median(H.N), mean(H.Var_dist_cm2), mean(H.DE_dist_cm), ...
                mean(H.Dispersion_tray_cm2), mean(H.Dispersion_RMS_cm)}; %#ok<AGROW>
        end
    end
    P = cell2table(filas, 'VariableNames', {'Fase', 'Inicio', 'N_ratones', 'Nados_por_raton', 'Var_dist_cm2_media', ...
        'DE_dist_cm_media', 'Dispersion_tray_cm2_media', 'Dispersion_RMS_cm_media'});
end

function Ret = retencion_dia(E, Cam)
% Ultimo dia de adquisicion (PF: dia 8) contra reentrenamiento (PF: dia 10), mismo raton y mismo inicio.
    filas = cell(0, 13);
    adq = E.Fase == "Adquisicion";
    ree = E.Fase == "Reentrenamiento";
    if any(adq) && any(ree)
        ultimo = max(E.Dia(adq));
        for i = find(ree)'
            j = find(adq & E.Dia == ultimo & E.Sujeto == E.Sujeto(i) & E.Inicio == E.Inicio(i) & E.Meta == E.Meta(i), 1, 'last');
            if isempty(j), continue; end
            filas(end + 1, :) = {E.Sujeto(i), E.Inicio(i), E.ID(j), E.ID(i), E.Dist_cm(j), E.Dist_cm(i), E.Dur_s(j), E.Dur_s(i), ...
                E.IPE(j), E.IPE(i), E.Dist_cm(i) - E.Dist_cm(j), E.IPE(i) - E.IPE(j), distancia_forma(Cam{i}, Cam{j})}; %#ok<AGROW>
        end
    end
    Ret = cell2table(filas, 'VariableNames', {'Sujeto', 'Inicio', 'ID_antes', 'ID_reentreno', 'Dist_antes_cm', 'Dist_reentreno_cm', ...
        'Dur_antes_s', 'Dur_reentreno_s', 'IPE_antes', 'IPE_reentreno', 'Cambio_dist_cm', 'Cambio_IPE', 'Diferencia_forma_cm'});
end

function d = distancia_forma(A, B)
    d = sqrt(mean(sum((A - B) .^ 2, 2)));
end

function C = remuestrear(x, y, m)
% m puntos equidistantes en longitud de arco.
    s = [0; cumsum(hypot(diff(x), diff(y)))];
    if s(end) == 0, C = repmat([x(1) y(1)], m, 1); return; end
    [s, i] = unique(s);
    q = linspace(0, s(end), m)';
    C = [interp1(s, x(i), q), interp1(s, y(i), q)];
end

% =====================================================================================
%                                        FIGURAS
% =====================================================================================
function c = color_zona(z)
% Norte azul, Este rojo, Sur verde, Oeste morado.
    nombres = ["Norte", "Este", "Sur", "Oeste"];
    colores = [0.000 0.447 0.741; 0.835 0.153 0.157; 0.173 0.627 0.173; 0.494 0.184 0.556];
    c = [0.35 0.35 0.35];
    for k = 1:numel(nombres)
        if startsWith(z, nombres(k)), c = colores(k, :); return; end
    end
end

function c = color_fase(f)
    switch char(f)
        case 'Adquisicion',     c = [0.000 0.550 0.550];
        case 'Reversal',        c = [0.850 0.500 0.000];
        case 'Reentrenamiento', c = [0.780 0.150 0.520];
        otherwise,              c = [0.200 0.200 0.200];
    end
end

function z = ordenar_zonas(z)
    [~, pos] = ismember(z, ["Norte"; "Este"; "Sur"; "Oeste"]);
    pos(pos == 0) = 5;
    [~, i] = sort(pos);
    z = z(i);
end

function f = nueva_figura(ver, ancho, alto)
    estado = 'off';
    if ver, estado = 'on'; end
    f = figure('Color', 'w', 'Visible', estado, 'Position', [50 50 ancho alto]);
end

function terminar(f, carp, nombre, ver)
    if ~isempty(carp), exportgraphics(f, fullfile(carp, [char(nombre) '.png']), 'Resolution', 150); end
    if ~ver, close(f); end
end

function dibujar_nado(ax, E, Tray, Saltos, i, holgura)
% Un solo nado: inicio (color = zona, forma = plataforma: M1 circulo, M2 cuadrado, M3 triangulo),
% final (rombo negro), meta (estrella), saltos de rastreo (negro punteado) y "Ensayo N" (N = ensayo acumulado del raton).
    if nargin < 6, holgura = 0; end            % espacio extra arriba, entre el titulo y "Ensayo N"
    th = linspace(0, 2 * pi, 361);
    R = E.Radio(i);  c = color_zona(E.Inicio(i));
    hold(ax, 'on');
    try, ax.Toolbar.Visible = 'off'; catch, end   % quita los iconos que MATLAB muestra al pasar el raton y tapan el texto
    plot(ax, R * cos(th), R * sin(th), 'k-', 'LineWidth', 1.2);
    plot(ax, E.Meta_x(i) + E.Radio_meta(i) * cos(th), E.Meta_y(i) + E.Radio_meta(i) * sin(th), 'k--');
    plot(ax, E.Meta_x(i), E.Meta_y(i), 'kp', 'MarkerFaceColor', 'y', 'MarkerSize', 12);
    xy = Tray{i}(:, 1:2);
    plot(ax, xy(:, 1), xy(:, 2), '-', 'Color', c, 'LineWidth', 1.4);
    for k = Saltos{i}(:)'
        plot(ax, xy(k:k + 1, 1), xy(k:k + 1, 2), 'k:', 'LineWidth', 2.5);
    end
    plot(ax, xy(1, 1), xy(1, 2), marcador(E.Meta(i)), 'MarkerFaceColor', c, 'MarkerEdgeColor', 'k', 'MarkerSize', 9);
    plot(ax, xy(end, 1), xy(end, 2), 'kd', 'MarkerFaceColor', 'k', 'MarkerSize', 6);
    text(ax, 0, 1.27 * R, sprintf('Ensayo %d', E.Ensayo_acum(i)), 'HorizontalAlignment', 'center', ...
        'FontWeight', 'bold', 'FontSize', 12, 'Color', c);
    axis(ax, 'equal');  axis(ax, 'off');
    xlim(ax, 1.15 * [-R R]);  ylim(ax, [-1.15 * R, (1.45 + holgura) * R]);
end

function m = marcador(meta)
% Forma segun la plataforma a la que iba el nado.
    switch char(meta)
        case 'M1', m = 'o';
        case 'M2', m = 's';
        case 'M3', m = '^';
        otherwise, m = 'd';
    end
end

function s = rotulo(E, i, conDia)
    if nargin < 3, conDia = false; end
    s = {sprintf('%.0f cm | %.1f s | IPE %.0f', E.Dist_cm(i), E.Dur_s(i), E.IPE(i))};
    if conDia, s{1} = sprintf('Dia %d | %s', E.Dia(i), s{1}); end
    aviso = strings(0, 1);
    if E.Tiempo_agotado(i), aviso(end + 1) = "TIEMPO AGOTADO"; end
    if E.Revisar_rastreo(i), aviso(end + 1) = "RASTREO"; end
    if ~isempty(aviso), s{end + 1} = char(strjoin(aviso', " + ")); end
end

function etiqueta_fila(ax, zona)
    text(ax, -0.04, 0.5, zona, 'Units', 'normalized', 'Rotation', 90, 'HorizontalAlignment', 'center', ...
        'FontWeight', 'bold', 'FontSize', 11, 'Color', color_zona(zona), 'Interpreter', 'none');
end

function f = fig_nados(E, Tray, Saltos, enFase, ver)
% Una ventana por raton y fase: filas = inicio, columnas = dia (encabezado "Dia N"), numero = ensayo acumulado.
    zonas = ordenar_zonas(unique(E.Inicio(enFase)));
    dias = unique(E.Dia(enFase))';
    nz = numel(zonas);
    colDia = [];
    for d = dias
        ns = 1;
        for z = 1:nz, ns = max(ns, nnz(enFase & E.Inicio == zonas(z) & E.Dia == d)); end
        colDia = [colDia, repmat(d, 1, ns)]; %#ok<AGROW>
    end
    nc = numel(colDia);
    f = nueva_figura(ver, min(max(230 * nc, 800), 1850), min(290 * nz + 80, 1100));
    tl = tiledlayout(f, nz, nc, 'TileSpacing', 'tight', 'Padding', 'compact');
    for z = 1:nz
        for a = 1:nc
            ax = nexttile(tl, (z - 1) * nc + a);
            slot = a - find(colDia == colDia(a), 1) + 1;
            ig = find(enFase & E.Inicio == zonas(z) & E.Dia == colDia(a));
            encabezado = sprintf('Dia %d', colDia(a));
            if slot > 1, encabezado = sprintf('Dia %d (otro nado)', colDia(a)); end
            if numel(ig) >= slot
                i = ig(slot);
                dibujar_nado(ax, E, Tray, Saltos, i);
                if z == 1
                    title(ax, encabezado, 'FontSize', 12);
                    subtitle(ax, rotulo(E, i), 'FontSize', 7, 'FontWeight', 'normal', 'Interpreter', 'none');
                else
                    title(ax, rotulo(E, i), 'FontSize', 7, 'FontWeight', 'normal', 'Interpreter', 'none');
                end
            else
                axis(ax, 'off');
                if z == 1, title(ax, encabezado, 'FontSize', 12); end
            end
            if a == 1, etiqueta_fila(ax, zonas(z)); end
        end
    end
    i = find(enFase, 1);
    title(tl, sprintf('%s | %s | meta %s | filas = inicio, columnas = dia; "Ensayo N" = numero de nado acumulado del raton', ...
        E.Sujeto(i), E.Fase(i), E.Meta(i)), 'Color', color_fase(E.Fase(i)), 'Interpreter', 'none');
end

function panel_orden(ax, E, delRaton, O)
% Matriz dia x ensayo: de que inicio fue cada ensayo. Los dias sin analisis salen en gris con el nombre de su fase.
    hold(ax, 'on');
    Om = O(O.Sujeto == E.Sujeto(find(delRaton, 1)), :);
    for q = 1:height(Om)
        d = Om.Dia(q);
        ig = find(delRaton & E.Dia == d);
        if isempty(ig)
            rectangle(ax, 'Position', [d - 0.45, 0.55, 0.9, 3.9], 'FaceColor', [0.85 0.85 0.85], 'EdgeColor', 'w');
            text(ax, d, 2.5, char(Om.Fase(q)), 'Rotation', 90, 'HorizontalAlignment', 'center', 'FontWeight', 'bold', ...
                'FontSize', 8, 'Color', [0.25 0.25 0.25]);
        else
            for k = ig'
                rectangle(ax, 'Position', [d - 0.45, E.Ensayo(k) - 0.45, 0.9, 0.9], 'FaceColor', color_zona(E.Inicio(k)), 'EdgeColor', 'w');
                text(ax, d, E.Ensayo(k), char(extractBefore(E.Inicio(k), 2)), 'Color', 'w', 'FontWeight', 'bold', ...
                    'HorizontalAlignment', 'center', 'FontSize', 9);
            end
        end
    end
    set(ax, 'YDir', 'reverse');
    xlim(ax, [min(Om.Dia) - 0.6, max(Om.Dia) + 0.6]);  ylim(ax, [0.4 4.6]);
    ax.XTick = Om.Dia;  ax.YTick = 1:4;  ylabel(ax, 'ensayo del dia');  box(ax, 'on');
    title(ax, 'Orden de los inicios: cada celda es un ensayo (N, E, S, O). Gris = dia que no se analiza aqui, con el nombre de su fase', 'FontSize', 9);
end

function lim = limite_metrica(E, delRaton, campo)
% Misma escala para todos los paneles de una metrica. Duracion: 0 a 62 s (maximo del protocolo = 60 s).
    if strcmp(campo, 'Dur_s'), lim = [0 62]; return; end
    m = max(E.(campo)(delRaton));
    if ~isfinite(m) || m <= 0, m = 1; end
    lim = [0 1.08 * m];
end

function dibujar_serie(ax, E, en, campo, col, etiquetas, dx)
% Une los puntos de cada fase por separado (nunca une fases ni plataformas distintas). Numero = ensayo acumulado.
    fs = unique(E.Fase(en), 'stable');
    for j = 1:numel(fs)
        ig = find(en & E.Fase == fs(j));
        x = E.Dia(ig) + dx;  y = E.(campo)(ig);
        plot(ax, x, y, ['-' marcador(E.Meta(ig(1)))], 'Color', col, 'MarkerFaceColor', col, 'LineWidth', 1.6, 'MarkerSize', 8);
        if etiquetas
            text(ax, x, y, cellstr(" " + string(E.Ensayo_acum(ig))), 'FontSize', 7, 'Color', [0.3 0.3 0.3]);
        end
        r = E.Revisar_rastreo(ig);
        plot(ax, x(r), y(r), 'kx', 'MarkerSize', 12, 'LineWidth', 2);
    end
end

function f = fig_comparativa(E, delRaton, sujeto, O, ver)
% Una ventana por raton. Arriba: orden de los inicios. Debajo: una columna por inicio, partida en dos cortes
% (adquisicion | reentrenamiento y reversal), una fila por metrica, MISMA escala en todos los paneles de una fila.
    campos = {'Dist_cm', 'Dur_s', 'IPE', 'Forma_media_vs_otros_cm'};
    etiq = {'Distancia (cm)', 'Duracion (s)', 'IPE (cm s)', 'Dif. de forma (cm)'};
    zonas = ordenar_zonas(unique(E.Inicio(delRaton)));
    nz = numel(zonas);  nr = numel(campos);
    f = nueva_figura(ver, max(420 * nz, 1100), 1100);
    tl = tiledlayout(f, nr + 1, 3 * nz, 'TileSpacing', 'compact', 'Padding', 'compact');
    panel_orden(nexttile(tl, 1, [1 3 * nz]), E, delRaton, O);
    cortes = {delRaton & E.Fase == "Adquisicion", delRaton & E.Fase ~= "Adquisicion"};
    titulos = {'Adq', 'Ree+Rev'};
    for c = 1:nr
        lim = limite_metrica(E, delRaton, campos{c});
        for z = 1:nz
            col = color_zona(zonas(z));
            for k = 1:2
                ax = tile_corte(tl, c + 1, z, k, nz);
                hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
                dibujar_serie(ax, E, cortes{k} & E.Inicio == zonas(z), campos{c}, col, true, 0);
                dias = unique(E.Dia(cortes{k}));
                if isempty(dias), axis(ax, 'off'); continue; end
                xlim(ax, [min(dias) - 0.5, max(dias) + 0.5]);  ax.XTick = dias;
                ylim(ax, lim);
                if ~(z == 1 && k == 1), ax.YTickLabel = {}; end
                if c == 1, title(ax, sprintf('%s | %s', zonas(z), titulos{k}), 'Color', col, 'FontSize', 9, 'Interpreter', 'none'); end
                if c == nr, xlabel(ax, 'dia'); end
                if z == 1 && k == 1, ylabel(ax, etiq{c}); end
            end
        end
    end
    title(tl, {sprintf('%s | misma escala en todos los paneles | circulo = plataforma M1, cuadrado = M2 | numero junto al punto = ensayo acumulado | x negra = revisar rastreo', sujeto), ...
        'Adq = Adquisicion (dias 1-8) | Ree = Reentrenamiento (dia 10) | Rev = Reversal (dias 11-13)'}, 'Interpreter', 'none');
end

function ax = tile_corte(tl, fila, z, corte, nz)
% Rejilla de 3 columnas por inicio: 2 para el corte de adquisicion y 1 para el de reentrenamiento + reversal.
    base = (fila - 1) * 3 * nz + (z - 1) * 3;
    if corte == 1, ax = nexttile(tl, base + 1, [1 2]); else, ax = nexttile(tl, base + 3); end
end

function f = fig_inicios_juntos(E, delRaton, sujeto, ver)
% Los 4 inicios superpuestos en el mismo panel, para ver si la posicion de inicio cambia el desempeno.
% Ultima fila: distancia / distancia en linea recta inicio-plataforma (1 = nado directo).
    campos = {'Dist_cm', 'Dur_s', 'IPE', 'Forma_media_vs_otros_cm', 'Dist_rel'};
    etiq = {'Distancia (cm)', 'Duracion (s)', 'IPE (cm s)', 'Dif. de forma (cm)', 'Dist. / recta (1 = directo)'};
    zonas = ordenar_zonas(unique(E.Inicio(delRaton)));
    nz = numel(zonas);  nr = numel(campos);
    f = nueva_figura(ver, 1300, 1200);
    tl = tiledlayout(f, nr, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
    cortes = {delRaton & E.Fase == "Adquisicion", delRaton & E.Fase ~= "Adquisicion"};
    titulos = {'Adquisicion', 'Reentrenamiento y Reversal'};
    h = gobjects(1, nz);  ax1 = [];
    for c = 1:nr
        lim = limite_metrica(E, delRaton, campos{c});
        for k = 1:2
            if k == 1, ax = nexttile(tl, (c - 1) * 3 + 1, [1 2]); else, ax = nexttile(tl, (c - 1) * 3 + 3); end
            hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
            for z = 1:nz
                col = color_zona(zonas(z));
                dibujar_serie(ax, E, cortes{k} & E.Inicio == zonas(z), campos{c}, col, false, (z - (nz + 1) / 2) * 0.07);
                if c == 1 && k == 1
                    h(z) = plot(ax, NaN, NaN, '-o', 'Color', col, 'MarkerFaceColor', col);
                    ax1 = ax;
                end
            end
            if strcmp(campos{c}, 'Dist_rel'), yline(ax, 1, 'k:'); end
            dias = unique(E.Dia(cortes{k}));
            if isempty(dias), axis(ax, 'off'); continue; end
            xlim(ax, [min(dias) - 0.5, max(dias) + 0.5]);  ax.XTick = dias;
            ylim(ax, lim);
            if k == 2, ax.YTickLabel = {}; end
            if c == 1, title(ax, titulos{k}, 'FontSize', 10); end
            if c == nr, xlabel(ax, 'dia'); end
            if k == 1, ylabel(ax, etiq{c}); end
        end
    end
    lg = legend(ax1, h, cellstr(zonas), 'Orientation', 'horizontal');
    lg.Layout.Tile = 'south';
    title(tl, {sprintf('%s | los 4 inicios juntos (circulo = M1, cuadrado = M2, x negra = revisar rastreo)', sujeto), ...
        'Ultima fila: distancia recorrida / distancia en linea recta del inicio a la plataforma (1 = nado directo; 2 = el doble de lo minimo)'}, 'Interpreter', 'none');
end

function f = fig_inicio_fin(E, Tray, Saltos, delRaton, fases, sujeto, ver)
% Una ventana por raton: primer y ultimo nado de cada fase, mas el reentrenamiento. Filas = inicio.
    cols = struct('fase', {}, 'ultimo', {}, 'texto', {});
    orden = fases;
    if any(delRaton & E.Fase == "Reentrenamiento")
        k = find(orden == "Adquisicion", 1);
        if isempty(k), k = numel(orden); end
        orden = [orden(1:k); "Reentrenamiento"; orden(k + 1:end)];
    end
    for j = 1:numel(orden)
        if orden(j) == "Reentrenamiento"
            cols(end + 1) = struct('fase', orden(j), 'ultimo', false, 'texto', "REENTRENAMIENTO"); %#ok<AGROW>
        else
            cols(end + 1) = struct('fase', orden(j), 'ultimo', false, 'texto', "PRIMERO " + orden(j)); %#ok<AGROW>
            cols(end + 1) = struct('fase', orden(j), 'ultimo', true, 'texto', "ULTIMO " + orden(j)); %#ok<AGROW>
        end
    end
    zonas = ordenar_zonas(unique(E.Inicio(delRaton)));
    nz = numel(zonas);  nc = numel(cols);
    f = nueva_figura(ver, min(max(280 * nc, 900), 1700), min(290 * nz + 90, 1100));
    tl = tiledlayout(f, nz, nc, 'TileSpacing', 'tight', 'Padding', 'compact');
    for z = 1:nz
        for c = 1:nc
            ig = find(delRaton & E.Inicio == zonas(z) & E.Fase == cols(c).fase);
            if isempty(ig), continue; end
            if cols(c).ultimo, i = ig(end); else, i = ig(1); end
            ax = nexttile(tl, (z - 1) * nc + c);
            dibujar_nado(ax, E, Tray, Saltos, i, 0.30);
            title(ax, [{char(cols(c).texto)}, rotulo(E, i, true)], 'FontSize', 7, 'Color', color_fase(cols(c).fase), 'Interpreter', 'none');
            if c == 1, etiqueta_fila(ax, zonas(z)); end
        end
    end
    title(tl, {sprintf('%s | como empieza y como termina cada fase (cada fila es un inicio; "Ensayo N" = nado acumulado del raton)', sujeto), ...
        'Retencion: comparar ULTIMO Adquisicion (dia 8) con REENTRENAMIENTO (dia 10); en medio hubo un probe sin plataforma'}, ...
        'Interpreter', 'none');
end

function f = fig_todos_inicios(E, sujeto, delRaton, ver)
% Una sola alberca con el punto de inicio de TODOS los nados analizados del raton.
% Color = zona de inicio; forma = plataforma; la plataforma M2 va en color pastel translucido.
    th = linspace(0, 2 * pi, 361);
    idx = find(delRaton);
    R = E.Radio(idx(1));
    metas = unique(E.Meta(idx));
    zonas = ordenar_zonas(unique(E.Inicio(idx)));
    f = nueva_figura(ver, 920, 980);
    muchos = numel(unique(E.Sujeto(idx))) > 1;          % version con todos los ratones: marcadores mas chicos
    tam = 95;  tamAro = 15;
    if muchos, tam = 22;  tamAro = 9; end
    ax = axes(f);  hold(ax, 'on');  axis(ax, 'equal');
    plot(ax, R * cos(th), R * sin(th), 'k-', 'LineWidth', 1.5);
    for m = 1:numel(metas)
        jm = idx(E.Meta(idx) == metas(m));
        mx = median(E.Meta_x(jm));  my = median(E.Meta_y(jm));  rm = median(E.Radio_meta(jm));
        plot(ax, mx + rm * cos(th), my + rm * sin(th), 'k--');
        plot(ax, mx, my, marcador(metas(m)), 'MarkerFaceColor', 'y', 'MarkerEdgeColor', 'k', 'MarkerSize', 16, 'LineWidth', 1.5);
        text(ax, mx, my - 0.14 * R, "Plataforma " + metas(m), 'HorizontalAlignment', 'center', 'FontWeight', 'bold');
    end
    resZ = strings(numel(zonas), 1);
    for z = 1:numel(zonas)
        col = color_zona(zonas(z));
        resumen = strings(0, 1);
        for m = 1:numel(metas)
            ig = idx(E.Inicio(idx) == zonas(z) & E.Meta(idx) == metas(m));
            if isempty(ig), continue; end
            if m == 1
                cara = col;  alfa = 0.9;  borde = 'k';
            else
                cara = 0.45 * col + 0.55 * [1 1 1];  alfa = 0.6;  borde = col;
            end
            scatter(ax, E.Inicio_x(ig), E.Inicio_y(ig), tam, repmat(cara, numel(ig), 1), marcador(metas(m)), 'filled', ...
                'MarkerEdgeColor', borde, 'MarkerFaceAlpha', alfa, 'LineWidth', 1);
            r = E.Fase(ig) == "Reentrenamiento";
            if any(r)
                plot(ax, E.Inicio_x(ig(r)), E.Inicio_y(ig(r)), marcador(metas(m)), 'MarkerSize', tamAro, 'MarkerEdgeColor', 'k', 'LineWidth', 2);
            end
            resumen(end + 1) = sprintf('%s: %d', metas(m), numel(ig)); %#ok<AGROW>
        end
        ii = idx(E.Inicio(idx) == zonas(z));
        resZ(z) = strjoin(resumen', " | ");
        if ~muchos      % con todos los ratones el texto se encimaria con los puntos: va en la leyenda
            text(ax, 0.62 * mean(E.Inicio_x(ii)), 0.62 * mean(E.Inicio_y(ii)), {char(zonas(z)), char(resZ(z))}, ...
                'HorizontalAlignment', 'center', 'Color', col, 'FontWeight', 'bold', 'Interpreter', 'none');
        end
    end
    % leyenda: color = zona; forma = plataforma, con las fases que contiene (se cuentan en la primera zona)
    hl = gobjects(0);  et = strings(0, 1);
    for z = 1:numel(zonas)
        col = color_zona(zonas(z));
        hl(end + 1) = plot(ax, NaN, NaN, 's', 'MarkerFaceColor', col, 'MarkerEdgeColor', col, 'MarkerSize', 9); %#ok<AGROW>
        et(end + 1) = "Inicio " + zonas(z); %#ok<AGROW>
        if muchos, et(end) = "Inicio " + zonas(z) + " (" + resZ(z) + ")"; end
    end
    for m = 1:numel(metas)
        z1 = idx(E.Inicio(idx) == zonas(1) & E.Meta(idx) == metas(m));
        fs = unique(E.Fase(z1), 'stable');
        partes = strings(0, 1);
        for k = 1:numel(fs), partes(end + 1) = sprintf('%d %s', nnz(E.Fase(z1) == fs(k)), fs(k)); end %#ok<AGROW>
        if m == 1, cara = [0.6 0.6 0.6]; else, cara = [0.85 0.85 0.85]; end
        hl(end + 1) = plot(ax, NaN, NaN, marcador(metas(m)), 'MarkerFaceColor', cara, 'MarkerEdgeColor', 'k', 'MarkerSize', 9); %#ok<AGROW>
        if muchos, sufijo = 'en cada inicio'; else, sufijo = 'por inicio'; end
        et(end + 1) = sprintf('plataforma %s: %s %s', metas(m), strjoin(partes', ' + '), sufijo); %#ok<AGROW>
    end
    if any(E.Fase(idx) == "Reentrenamiento")
        hl(end + 1) = plot(ax, NaN, NaN, 'o', 'MarkerSize', 12, 'MarkerEdgeColor', 'k', 'LineWidth', 2); %#ok<AGROW>
        et(end + 1) = "aro negro = reentrenamiento (dia 10)"; %#ok<AGROW>
    end
    paso = 10;  tope = paso * floor(R / paso);
    axis(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
    ax.XTick = -tope:paso:tope;  ax.YTick = -tope:paso:tope;
    xlabel(ax, 'x (cm)');  ylabel(ax, 'y (cm)');
    xlim(ax, 1.15 * [-R R]);  ylim(ax, 1.15 * [-R R]);
    legend(ax, hl, cellstr(et), 'Location', 'southoutside', 'NumColumns', 2);
    title(ax, sprintf('%s | inicio de todos los nados analizados (color = zona, forma = plataforma)', sujeto), 'Interpreter', 'none');
end

function f = fig_general(G, sel, ver)
% Todos los ratones. Un punto = UN RATON: la desviacion estandar de la distancia (o la dispersion de la trayectoria)
% entre SUS nados del mismo inicio y la misma plataforma. Una columna por inicio; filas por plataforma y metrica.
% Misma escala vertical en todos los paneles de una metrica.
    G = G(G.N >= 2, :);
    zonas = ordenar_zonas(unique(G.Inicio));
    metas = unique(G.Meta);
    nz = numel(zonas);  nm = numel(metas);
    campos = {'DE_dist_cm', 'Dispersion_RMS_cm'};
    etiq = {'DE de la distancia (cm)', 'Dispersion de trayectoria (cm)'};
    f = nueva_figura(ver, max(330 * nz, 1000), 270 * 2 * nm + 120);
    tl = tiledlayout(f, 2 * nm, nz, 'TileSpacing', 'compact', 'Padding', 'compact');
    for m = 1:nm
        for c = 1:2
            tope = max(G.(campos{c}));
            if ~isfinite(tope) || tope <= 0, tope = 1; end
            for z = 1:nz
                H = G(G.Inicio == zonas(z) & G.Meta == metas(m), :);
                col = color_zona(zonas(z));
                ax = nexttile(tl, ((m - 1) * 2 + c - 1) * nz + z);  hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
                y = H.(campos{c});
                scatter(ax, 1 + 0.3 * (rand(numel(y), 1) - 0.5), y, 30, repmat(col, numel(y), 1), marcador(metas(m)), 'filled', 'MarkerFaceAlpha', 0.6);
                plot(ax, [0.7 1.3], mean(y) * [1 1], 'k-', 'LineWidth', 3);
                if numel(sel) == 1
                    ys = y(H.Sujeto == sel(1));
                    plot(ax, ones(size(ys)), ys, 'ko', 'MarkerSize', 12, 'LineWidth', 1.5);
                end
                xlim(ax, [0.5 1.5]);  ax.XTick = [];
                ylim(ax, [0 1.08 * tope]);
                if z > 1, ax.YTickLabel = {}; end
                if c == 1, title(ax, sprintf('%s - %s (%s)', zonas(z), metas(m), strjoin(unique(H.Fase)', ' + ')), 'Color', col, 'FontSize', 9, 'Interpreter', 'none'); end
                if c == 2, xlabel(ax, sprintf('%d ratones', height(H))); end
                if z == 1, ylabel(ax, etiq{c}); end
            end
        end
    end
    texto = 'Cada punto = un raton (variabilidad entre sus nados del mismo inicio y la misma plataforma); raya negra = media de los ratones';
    if numel(sel) == 1, texto = sprintf('%s; aro = %s', texto, sel(1)); end
    title(tl, texto, 'Interpreter', 'none', 'FontSize', 10);
end

function f = fig_general_raton(E, sujeto, ver)
% Igual que fig_general, pero de UN raton: un punto = un NADO (de izquierda a derecha en orden cronologico, con su
% numero de ensayo acumulado); raya negra = media de los nados de ese raton en ese inicio y esa plataforma.
% Filas por plataforma: Distancia del nado y Dif. de forma (distancia RMS de ese nado a los otros del grupo).
% Misma escala vertical en todos los paneles de una metrica. El reentrenamiento (dia 10) no entra: no forma grupo.
    en = E.Sujeto == sujeto & E.Grupo > 0;
    zonas = ordenar_zonas(unique(E.Inicio(en)));
    metas = unique(E.Meta(en));
    nz = numel(zonas);  nm = numel(metas);
    campos = {'Dist_cm', 'Forma_media_vs_otros_cm'};
    etiq = {'Distancia del nado (cm)', 'Dif. de forma del nado (cm)'};
    f = nueva_figura(ver, max(330 * nz, 1000), 270 * 2 * nm + 120);
    tl = tiledlayout(f, 2 * nm, nz, 'TileSpacing', 'compact', 'Padding', 'compact');
    for m = 1:nm
        for c = 1:2
            tope = max(E.(campos{c})(en));
            if ~isfinite(tope) || tope <= 0, tope = 1; end
            for z = 1:nz
                ig = find(en & E.Inicio == zonas(z) & E.Meta == metas(m));
                col = color_zona(zonas(z));
                ax = nexttile(tl, ((m - 1) * 2 + c - 1) * nz + z);  hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
                if isempty(ig), axis(ax, 'off'); continue; end
                y = E.(campos{c})(ig);
                x = linspace(0.65, 1.35, numel(ig))';
                if numel(ig) == 1, x = 1; end
                plot(ax, x, y, ['-' marcador(metas(m))], 'Color', col, 'MarkerFaceColor', col, 'LineWidth', 0.8, 'MarkerSize', 7);
                text(ax, x, y, cellstr(string(E.Ensayo_acum(ig))), 'FontSize', 7, 'Color', [0.3 0.3 0.3], ...
                    'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom');
                r = E.Revisar_rastreo(ig);
                plot(ax, x(r), y(r), 'kx', 'MarkerSize', 11, 'LineWidth', 2);
                plot(ax, [0.5 1.5], mean(y, 'omitnan') * [1 1], 'k-', 'LineWidth', 3);
                xlim(ax, [0.5 1.5]);  ax.XTick = [];
                ylim(ax, [0 1.12 * tope]);
                if z > 1, ax.YTickLabel = {}; end
                if c == 1, title(ax, sprintf('%s - %s (%s)', zonas(z), metas(m), strjoin(unique(E.Fase(ig))', ' + ')), 'Color', col, 'FontSize', 9, 'Interpreter', 'none'); end
                if c == 2, xlabel(ax, sprintf('%d nados', numel(ig))); end
                if z == 1, ylabel(ax, etiq{c}); end
            end
        end
    end
    title(tl, sprintf('%s | cada punto = un nado (izq. a der. = orden cronologico; numero = ensayo acumulado); raya negra = media de los nados de este raton; x negra = revisar rastreo', sujeto), ...
        'Interpreter', 'none', 'FontSize', 10);
end

function f = fig_retencion_todos(Ret, sel, ver)
% Opcional ('FiguraRetencion', true): dia 8 vs dia 10, mismo raton y mismo inicio. Misma escala en todas las columnas.
    zonas = ordenar_zonas(unique(Ret.Inicio));
    nz = numel(zonas);
    antes = {'Dist_antes_cm', 'Dur_antes_s', 'IPE_antes'};
    desp = {'Dist_reentreno_cm', 'Dur_reentreno_s', 'IPE_reentreno'};
    etiq = {'Distancia (cm)', 'Duracion (s)', 'IPE (cm s)'};
    f = nueva_figura(ver, max(300 * nz, 900), 800);
    tl = tiledlayout(f, 3, nz, 'TileSpacing', 'compact', 'Padding', 'compact');
    for c = 1:3
        tope = max([Ret.(antes{c}); Ret.(desp{c})]);
        if ~isfinite(tope) || tope <= 0, tope = 1; end
        for z = 1:nz
            H = Ret(Ret.Inicio == zonas(z), :);
            col = color_zona(zonas(z));
            ax = nexttile(tl);  hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
            a = H.(antes{c});  b = H.(desp{c});
            plot(ax, [1 2], [a b]', '-', 'Color', [col 0.3]);
            plot(ax, [1 2], [median(a) median(b)], 'k-o', 'LineWidth', 3, 'MarkerFaceColor', 'k');
            if numel(sel) == 1
                m = H.Sujeto == sel(1);
                plot(ax, [1 2], [a(m) b(m)]', 'k--o', 'LineWidth', 1.2);
            end
            xlim(ax, [0.7 2.3]);  ax.XTick = [1 2];  ax.XTickLabel = {'dia 8', 'dia 10'};
            ylim(ax, [0 1.05 * tope]);
            if c == 1, title(ax, sprintf('Inicio %s (%d ratones)', zonas(z), height(H)), 'Color', col); end
            if z == 1, ylabel(ax, etiq{c}); end
        end
    end
    title(tl, 'Retencion: ultimo dia de adquisicion (dia 8) vs reentrenamiento (dia 10). Linea gruesa = mediana', 'Interpreter', 'none');
end

function O = orden_inicios(E)
% Que inicio le toco a cada ensayo de cada dia, para cada raton (sin excluir nada).
    [~, ~, g] = unique(E.Sujeto + "|" + string(E.Dia), 'stable');
    filas = cell(max(g), 9);
    for q = 1:max(g)
        ig = find(g == q);
        s = strings(1, 4);  s(:) = "-";
        for k = ig'
            if E.Ensayo(k) >= 1 && E.Ensayo(k) <= 4, s(E.Ensayo(k)) = E.Inicio(k); end
        end
        letras = "";
        for k = 1:4
            c = char(s(k));  letras = letras + string(c(1));
        end
        usadas = unique(s(s ~= "-" & s ~= "Atipico"));
        filas(q, :) = {E.Sujeto(ig(1)), E.Dia(ig(1)), E.Fase(ig(1)), s(1), s(2), s(3), s(4), letras, numel(usadas)};
    end
    O = cell2table(filas, 'VariableNames', {'Sujeto', 'Dia', 'Fase', 'Ensayo1', 'Ensayo2', 'Ensayo3', 'Ensayo4', ...
        'Secuencia', 'N_inicios_distintos'});
end

function f = fig_zonas(E, A, o, ver)
    th = linspace(0, 2 * pi, 361);
    f = nueva_figura(ver, 760, 780);
    ax = axes(f);  hold(ax, 'on');  axis(ax, 'equal');  box(ax, 'on');
    plot(ax, cos(th), sin(th), 'k-', 'LineWidth', 1.5);
    for q = 1:height(A)
        col = color_zona(A.Inicio(q));
        m = E.Inicio == A.Inicio(q);
        scatter(ax, E.Inicio_x(m) ./ E.Radio(m), E.Inicio_y(m) ./ E.Radio(m), 18, col, 'filled', 'MarkerFaceAlpha', 0.4);
        plot(ax, A.X_radios(q) + o.TolInicio * cos(th), A.Y_radios(q) + o.TolInicio * sin(th), '--', 'Color', col);
        text(ax, 0.6 * A.X_radios(q), 0.6 * A.Y_radios(q), sprintf('%s (n=%d)', A.Inicio(q), sum(m)), ...
            'HorizontalAlignment', 'center', 'Color', col, 'FontWeight', 'bold', 'Interpreter', 'none');
    end
    [~, i] = unique(E.Meta);
    for j = i'
        gx = E.Meta_x(j) / E.Radio(j);  gy = E.Meta_y(j) / E.Radio(j);
        plot(ax, gx, gy, 'kp', 'MarkerFaceColor', 'y', 'MarkerSize', 15);
        text(ax, gx + 0.06, gy, E.Meta(j), 'FontWeight', 'bold');
    end
    xlim(ax, [-1.2 1.2]);  ylim(ax, [-1.2 1.2]);
    title(ax, 'Zonas de inicio y de meta usadas');
end
