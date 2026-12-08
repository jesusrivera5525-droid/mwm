function R = Agrupador_Trayectorias_v3(entrada, varargin)
%AGRUPADOR_TRAYECTORIAS_V3  Agrupa trayectorias por SIMILITUD de sus metricas (sin usar las etiquetas focal/scanning/etc.).
%
%   UBICACION Y RUTAS (se detectan solas a partir de donde esta este archivo, Proyecto/CODE/analysis/)
%     metricas:   Proyecto/CODE/extracted_metrics   (se agrega al path automaticamente)
%     tablas:     Proyecto/RESULTADOS/Análisis_Métricas_PF/{Pathfinder, Rtrack, ALL_RESULTADOS}
%
%   USO
%     R = Agrupador_Trayectorias_v3()                                   usa la tabla MAS RECIENTE de ALL_RESULTADOS
%     R = Agrupador_Trayectorias_v3('Pathfinder')                       la mas reciente de la carpeta Pathfinder ('Rtrack', 'ALL')
%     R = Agrupador_Trayectorias_v3([], 'K', 5)                         sin tabla explicita, con opciones: pon [] como primer argumento
%     R = Agrupador_Trayectorias_v3(Tabla)                              Tabla = salida de Tabulador_Metricas_Trayectorias_v3
%     R = Agrupador_Trayectorias_v3('ruta\Tabla_Metricas_....mat')      o un .mat / .xlsx (hoja Metricas) concreto
%     R = Agrupador_Trayectorias_v3(Tabla, 'K', 5)                      fuerza 5 subgrupos
%     R = Agrupador_Trayectorias_v3(Tabla, 'Filtro', @(T) T.Dia >= 3)   solo un subconjunto (cualquier condicion sobre la tabla)
%     R = Agrupador_Trayectorias_v3(Tabla, 'Filtro', @(T) T.Fase == "Adquisicion")   solo una fase (la columna Fase la pone el Tabulador v3)
%     R = Agrupador_Trayectorias_v3(Tabla, 'Metodo', 'ward')            jerarquico de Ward en vez de k-means
%
%   OPCIONES (pares nombre-valor)
%     'K'              'auto'   numero de subgrupos: 'auto' o un entero
%     'KRango'         4:12     valores de K que se evaluan en modo 'auto' (en modo ForzarThigmo, dentro de CADA nivel de thigmotaxis)
%     'Metodo'         'kmeans' 'kmeans' | 'ward'
%     'VarianzaPCA'    0.90     fraccion de varianza que se conserva con PCA antes de agrupar
%     'Metricas'       las 12 de Pathfinder (cellstr con nombres de columna)
%     'Filtro'         []       function handle @(T) -> vector logico
%     'Estabilidad'    true     remuestreo (80 %) para medir que tan estable es cada K
%     'NSub'           30       numero de remuestreos
%     'UmbralEstab'    0.85     ARI minimo (estabilidad) para aceptar un K en modo 'auto'
%     'Criterio'       'resolucion'  como elegir K en modo 'auto':
%                               'silhouette'  = el K de mayor silhouette entre los estables (tiende a K pequenos si no hay grupos claros)
%                               'resolucion'  = (por defecto) el K MAS GRANDE cuya estabilidad >= UmbralEstab:
%                                               "cuantos subgrupos puedo distinguir de forma reproducible"
%     'ForzarThigmo'   true     true = PRIMERO separa por nivel de thigmotaxis y DESPUES agrupa dentro de cada nivel (false = sin ese paso)
%     'NivelesThigmo'  2        en cuantos niveles de thigmotaxis se parte (2 = baja/alta; 3 = baja/media/alta)
%     'MetricasThigmo' {'Average_distance_to_centre_of_maze','Percent_in_smaller_thigmotaxis_zone','Percent_in_full_thigmotaxis_zone'}
%     'LogColas'       true     log1p a IPE y Distance_covered (colas muy largas)
%     'NTray'          10       trayectorias que se grafican por subgrupo, de DOS tipos: las mas cercanas al centro (tipicas)
%                               y otras 'NTray' elegidas AL AZAR dentro del subgrupo (las que de verdad muestran su variedad)
%     'Graficar'       true     genera y guarda figuras PNG
%     'Guardar'        true     guarda .mat y .xlsx
%     'CarpetaSalida'  ''       vacio = se crea una subcarpeta Agrupacion_AAAAMMDD_HHMMSS dentro de la carpeta del dataset
%                               (si la tabla tiene un solo dataset) o de ALL_RESULTADOS (si tiene varios); o la ruta que des
%     'RaizProyecto'   ''       vacio = se deduce de la ubicacion de este archivo; o la ruta de la carpeta Proyecto
%     'NombreSalida'   ''       nombre de la subcarpeta y de los archivos (por defecto Agrupacion_AAAAMMDD_HHMMSS)
%     'Semilla'        1        semilla del azar (resultados reproducibles)
%
%   QUE HACE, PASO POR PASO
%     1) Toma las 12 metricas y las vuelve COMPARABLES entre arenas y duraciones (para poder mezclar PF y RT):
%          distancias en cm            / radio de la arena           (Distance_covered, dist. al centroide, a la meta, al centro)
%          IPE (cm*s)                  / (radio * duracion)          -> exceso medio de distancia, en radios de arena
%          Percent_of_maze_traversed   / 100;  Quadrants_visited / 4;  Average_heading_error / 180
%          las fracciones 0-1 ya son comparables.
%     2) log1p a IPE y Distance_covered, recorte de extremos (percentiles 1 y 99) y z-score por columna.
%     3) PCA: como muchas metricas miden casi lo mismo (zona de pared, dist. al centro, anillo...), se agrupa sobre los
%        componentes que explican VarianzaPCA, para que esas metricas no pesen de mas.
%     4) Para cada K del rango: agrupa, y calcula silhouette, Calinski-Harabasz, Davies-Bouldin y estabilidad (ARI).
%        K automatico (Criterio 'resolucion', por defecto) = el K mas grande cuya estabilidad >= UmbralEstab: los subgrupos mas
%        finos que todavia salen casi iguales al repetir el analisis con el 80 % de los datos. Si ninguno la alcanza, usa el de
%        mayor silhouette y avisa. (Criterio 'silhouette' = el de mayor silhouette entre los estables; tiende a K pequenos.)
%     5) Ordena los subgrupos G1..Gk por distancia media a la plataforma (G1 = mas cerca) y describe cada uno por sus
%        rasgos mas extremos (z promedio de cada metrica). Los nombres son neutros: el significado lo decides tu al ver
%        el perfil y las trayectorias representativas.
%
%   NOTA SOBRE SILHOUETTE: se calcula con distancia Euclidiana normal. (El valor por defecto de MATLAB es distancia al cuadrado,
%   que da numeros mas altos y no es la convencion: con ella 0.30 aparece como 0.47.) Referencia habitual: < 0.25 sin estructura,
%   0.26-0.50 estructura debil o continuo, > 0.50 grupos razonables, > 0.70 grupos fuertes.
%
%   MODO 'ForzarThigmo': calcula un puntaje de thigmotaxis (primer componente de las 3 metricas de pared), lo parte en
%   'NivelesThigmo' niveles (T1 = menos thigmotaxis ... Tn = mas), y luego corre este mismo agrupador DENTRO de cada nivel
%   con las demas metricas. Los subgrupos se llaman T1-G1, T1-G2, T2-G1... Cada nivel tiene su propia carpeta con sus figuras.
%   El corte entre niveles es una convencion: la thigmotaxis es un continuo, no tiene un hueco natural.
%
%   DEVUELVE  struct R con: Tabla (con columnas Subgrupo y Subgrupo_nombre), Resumen, Perfil_mediana, Perfil_z, SeleccionK,
%             Composicion, Representantes, Correlacion, Excluidos, PCA, Parametros.
%   REQUIERE  Statistics and Machine Learning Toolbox (pca, kmeans, linkage, silhouette, prctile) y, para las trayectorias
%             representativas, que las rutas de la columna Ruta sigan existiendo y PF_estandarizar_arena en el path.

    % ------------------------------- opciones -------------------------------
    if nargin < 1, entrada = []; end
    p = inputParser;
    p.FunctionName = 'Agrupador_Trayectorias_v3';
    defMet = {'IPE', 'Average_heading_error', 'Distance_to_swim_path_centroid', 'Average_distance_to_goal', 'Distance_covered', ...
              'Percent_in_angular_corridor', 'Percent_in_annulus_zone', 'Quadrants_visited', 'Percent_of_maze_traversed', ...
              'Average_distance_to_centre_of_maze', 'Percent_in_smaller_thigmotaxis_zone', 'Percent_in_full_thigmotaxis_zone'};
    addParameter(p, 'K', 'auto');
    addParameter(p, 'KRango', 4:12);
    addParameter(p, 'Metodo', 'kmeans');
    addParameter(p, 'VarianzaPCA', 0.90);
    addParameter(p, 'Metricas', defMet);
    addParameter(p, 'Filtro', []);
    addParameter(p, 'Estabilidad', true);
    addParameter(p, 'NSub', 30);
    addParameter(p, 'UmbralEstab', 0.85);
    addParameter(p, 'LogColas', true);
    addParameter(p, 'NTray', 10);
    addParameter(p, 'Criterio', 'resolucion');
    addParameter(p, 'ForzarThigmo', true);
    addParameter(p, 'NivelesThigmo', 2);
    addParameter(p, 'MetricasThigmo', {'Average_distance_to_centre_of_maze', 'Percent_in_smaller_thigmotaxis_zone', 'Percent_in_full_thigmotaxis_zone'});
    addParameter(p, 'Graficar', true);
    addParameter(p, 'Guardar', true);
    addParameter(p, 'CarpetaSalida', '');
    addParameter(p, 'NombreSalida', '');
    addParameter(p, 'Excel', true);
    addParameter(p, 'Semilla', 1);
    addParameter(p, 'RaizProyecto', '');
    parse(p, varargin{:});
    o = p.Results;
    P = rutas_proyecto(o.RaizProyecto);               % rutas del proyecto + agrega CODE/extracted_metrics al path
    metodo = lower(char(o.Metodo));
    if ~ismember(metodo, {'kmeans', 'ward'}), error('Agrupador:metodo', 'Metodo debe ser ''kmeans'' o ''ward''.'); end
    mets = cellstr(string(o.Metricas));
    mets = mets(:)';
    rng(o.Semilla);

    % ------------------------------- cargar tabla -------------------------------
    if ~istable(entrada)
        if isempty(entrada)
            entrada = ultima_tabla(P.all);
        else
            entrada = char(entrada);
            if ~isfile(entrada)
                if strcmpi(entrada, 'ALL')
                    entrada = ultima_tabla(P.all);
                elseif ~isempty(regexp(entrada, '^[A-Za-z][A-Za-z0-9]*$', 'once'))      % codigo o nombre de dataset (PF, Pathfinder, CD...)
                    entrada = ultima_tabla(fullfile(P.analisis, carpeta_dataset(entrada)));
                end
            end
        end
    end
    if istable(entrada)
        T = entrada;
    else
        [~, ~, ext] = fileparts(entrada);
        switch lower(ext)
            case '.mat'
                S = load(entrada);
                if ~isfield(S, 'Tabla'), error('Agrupador:mat', 'El .mat no contiene la variable Tabla.'); end
                T = S.Tabla;
            case {'.xlsx', '.xls'}
                T = readtable(entrada, 'Sheet', 'Metricas');
            otherwise
                error('Agrupador:entrada', 'Entrada no reconocida: usa una tabla, un .mat o un .xlsx.');
        end
    end
    faltan = setdiff(mets, T.Properties.VariableNames);
    if ~isempty(faltan), error('Agrupador:columnas', 'Faltan columnas en la tabla: %s', strjoin(faltan, ', ')); end

    % ------------------------------- filtros -------------------------------
    if ~isempty(o.Filtro)
        f = logical(o.Filtro(T));
        T = T(f(:), :);
    end
    if ismember('Estado', T.Properties.VariableNames)
        T = T(string(T.Estado) == "OK", :);
    end
    nTot = height(T);
    if nTot < 20, error('Agrupador:pocos', 'Solo hay %d trayectorias utilizables: son muy pocas para agrupar.', nTot); end

    if o.ForzarThigmo
        try
            R = agrupar_por_niveles_thigmo(T, o, mets, P, metodo);
            return;
        catch MEt
            warning('Agrupador:thigmo', 'No pude separar por thigmotaxis (%s). Se agrupa sin ese paso.', MEt.message);
        end
    end

    % ------------------------------- matriz de rasgos -------------------------------
    F = zeros(nTot, numel(mets));
    for j = 1:numel(mets), F(:, j) = double(T.(mets{j})); end

    tieneArena = all(ismember({'Arena_radio_cm', 'Duracion_s'}, T.Properties.VariableNames));
    if tieneArena
        Rad = double(T.Arena_radio_cm);
        Dur = double(T.Duracion_s);
    else
        warning('Agrupador:arena', 'La tabla no trae Arena_radio_cm / Duracion_s: las distancias NO se normalizan y mezclar PF con RT sesgara el resultado.');
    end
    Fn = F;
    for j = 1:numel(mets)
        switch mets{j}
            case {'Distance_covered', 'Distance_to_swim_path_centroid', 'Average_distance_to_goal', 'Average_distance_to_centre_of_maze'}
                if tieneArena, Fn(:, j) = F(:, j) ./ Rad; end
            case 'IPE'
                if tieneArena, Fn(:, j) = F(:, j) ./ (Rad .* Dur); end
            case 'Percent_of_maze_traversed'
                Fn(:, j) = F(:, j) / 100;
            case 'Quadrants_visited'
                Fn(:, j) = F(:, j) / 4;
            case 'Average_heading_error'
                Fn(:, j) = F(:, j) / 180;
        end
    end
    Fn(~isfinite(Fn)) = NaN;
    if o.LogColas
        for nm = {'IPE', 'Distance_covered'}
            j = find(strcmp(mets, nm{1}));
            if ~isempty(j), Fn(:, j) = log1p(max(Fn(:, j), 0)); end
        end
    end

    completo = all(isfinite(Fn), 2);
    Excluidos = T(~completo, intersect({'ID', 'Dataset', 'Estado'}, T.Properties.VariableNames, 'stable'));
    if ~isempty(Excluidos), Excluidos.Motivo = repmat("metrica NaN/Inf", height(Excluidos), 1); end
    if any(~completo)
        warning('Agrupador:nan', '%d trayectoria(s) con metricas NaN/Inf quedan fuera del agrupamiento (hoja Excluidos).', sum(~completo));
    end
    Tf = T;
    Fc = Fn(completo, :);
    n = size(Fc, 1);

    % columnas constantes no sirven
    sd0 = std(Fc, 0, 1);
    util = sd0 > 0;
    if any(~util), warning('Agrupador:constante', 'Se descartan por ser constantes: %s', strjoin(mets(~util), ', ')); end
    metsU = mets(util);
    Fc = Fc(:, util);
    Fn_u = Fc; %#ok<NASGU>

    % recorte de extremos + z-score
    Z = Fc;
    for j = 1:size(Z, 2)
        lo = prctile(Z(:, j), 1);  hi = prctile(Z(:, j), 99);
        Z(:, j) = min(max(Z(:, j), lo), hi);
    end
    mu = mean(Z, 1);  sg = std(Z, 0, 1);  sg(sg == 0) = 1;
    Z = (Z - mu) ./ sg;

    % redundancia entre metricas
    Cm = corrcoef(Z);
    Correlacion = array2table(Cm, 'VariableNames', metsU, 'RowNames', metsU);
    [fi, fj] = find(triu(abs(Cm) > 0.9, 1));
    if ~isempty(fi)
        pares = arrayfun(@(a, b) sprintf('%s~%s', metsU{a}, metsU{b}), fi, fj, 'UniformOutput', false);
        fprintf('Metricas casi redundantes (|r|>0.9): %s\n', strjoin(pares, ' | '));
    end

    % ------------------------------- PCA -------------------------------
    [coef, score, ~, ~, expl] = pca(Z);
    nPC = find(cumsum(expl) >= 100 * o.VarianzaPCA, 1);
    if isempty(nPC), nPC = size(Z, 2); end
    nPC = max(nPC, min(2, size(score, 2)));
    X = score(:, 1:nPC);
    fprintf('Agrupando %d trayectorias | %d metricas -> %d componentes (%.0f %% de la varianza)\n', n, size(Z, 2), nPC, sum(expl(1:nPC)));

    % ------------------------------- eleccion de K -------------------------------
    if ischar(o.K) || isstring(o.K)
        KR = o.KRango(:)';
        KR = KR(KR >= 2 & KR <= floor(n / 5));
        if isempty(KR), error('Agrupador:K', 'El rango de K no es compatible con %d trayectorias.', n); end
    else
        KR = round(o.K);
    end
    nK = numel(KR);
    Sil = nan(nK, 1);  CH = nan(nK, 1);  DB = nan(nK, 1);  Est = nan(nK, 1);
    IDX = zeros(n, nK);
    for a = 1:nK
        k = KR(a);
        IDX(:, a) = agrupar(X, k, metodo);
        s = silhouette(X, IDX(:, a), 'Euclidean');      % Euclidiana normal (el defecto de MATLAB es al cuadrado e infla el valor)
        Sil(a) = mean(s);
        [CH(a), DB(a)] = indices_internos(X, IDX(:, a), k);
        if o.Estabilidad
            Est(a) = estabilidad(X, IDX(:, a), k, metodo, o.NSub);
        end
    end
    if nK == 1
        aSel = 1;
    else
        candidatos = true(nK, 1);
        hayEstables = false;
        if o.Estabilidad
            candidatos = Est >= o.UmbralEstab;
            hayEstables = any(candidatos);
            if ~any(candidatos)
                warning('Agrupador:estabilidad', 'Ningun K alcanza estabilidad >= %.2f: la estructura de grupos es debil. Se usa el de mayor silhouette; interpretalo con cautela.', o.UmbralEstab);
                candidatos = true(nK, 1);
            end
        end
        sc = Sil;  sc(~candidatos) = -Inf;
        if strcmpi(o.Criterio, 'resolucion') && hayEstables
            aSel = find(candidatos, 1, 'last');          % el K mas grande que sigue siendo reproducible
        else
            if strcmpi(o.Criterio, 'resolucion'), warning('Agrupador:criterio', 'Criterio ''resolucion'' necesita Estabilidad=true y algun K estable; se usa silhouette.'); end
            [~, aSel] = max(sc);
        end
    end
    k = KR(aSel);
    idx = IDX(:, aSel);
    SeleccionK = table(KR(:), Sil, CH, DB, Est, KR(:) == k, 'VariableNames', {'K', 'Silhouette', 'CalinskiHarabasz', 'DaviesBouldin', 'Estabilidad_ARI', 'Elegido'});
    fprintf('K elegido = %d (silhouette %.2f%s)\n', k, Sil(aSel), ternario(o.Estabilidad, sprintf(', estabilidad %.2f', Est(aSel)), ''));

    % ------------------------------- ordenar y nombrar subgrupos -------------------------------
    jOrd = find(strcmp(metsU, 'Average_distance_to_goal'), 1);
    if isempty(jOrd), jOrd = 1; end
    medOrd = arrayfun(@(g) mean(Z(idx == g, jOrd)), 1:k);
    [~, ord] = sort(medOrd);
    nuevo = zeros(1, k);  nuevo(ord) = 1:k;
    idx = nuevo(idx);
    idx = idx(:);

    Zg = zeros(k, size(Z, 2));
    for g = 1:k, Zg(g, :) = mean(Z(idx == g, :), 1); end
    nombres = "G" + string((1:k)');
    rasgos = strings(k, 1);
    for g = 1:k
        [~, oo] = sort(abs(Zg(g, :)), 'descend');
        oo = oo(1:min(3, numel(oo)));
        txt = cell(1, numel(oo));
        for q = 1:numel(oo), txt{q} = sprintf('%s (%+.1f)', metsU{oo(q)}, Zg(g, oo(q))); end
        rasgos(g) = string(strjoin(txt, '; '));
    end
    Ng = accumarray(idx, 1, [k 1]);
    Resumen = table(nombres, Ng, 100 * Ng / n, rasgos, 'VariableNames', {'Subgrupo', 'N', 'Porcentaje', 'Rasgos_mas_marcados_z'});

    Perfil_z = array2table(Zg, 'VariableNames', metsU);
    Perfil_z = addvars(Perfil_z, nombres, 'Before', 1, 'NewVariableNames', 'Subgrupo');
    Tc = T(completo, :);
    Mmed = zeros(k, numel(metsU));
    for j = 1:numel(metsU)
        v = double(Tc.(metsU{j}));
        for g = 1:k, Mmed(g, j) = median(v(idx == g)); end
    end
    Perfil_mediana = array2table(Mmed, 'VariableNames', metsU);
    Perfil_mediana = addvars(Perfil_mediana, nombres, Ng, 'Before', 1, 'NewVariableNames', {'Subgrupo', 'N'});

    % ------------------------------- tabla con asignacion -------------------------------
    Sub = nan(nTot, 1);   Sub(completo) = idx;
    SubN = repmat("sin_subgrupo", nTot, 1);  SubN(completo) = "G" + string(idx);
    Tf.Subgrupo = Sub;
    Tf.Subgrupo_nombre = SubN;

    % ------------------------------- composicion -------------------------------
    cols = intersect({'Dataset', 'Cepa', 'Dia', 'Ensayo', 'Probe', 'Fase'}, Tc.Properties.VariableNames, 'stable');
    filas = {};
    for v = 1:numel(cols)
        sv = string(Tc.(cols{v}));
        uu = unique(sv, 'stable');
        for a = 1:numel(uu)
            tot = sum(sv == uu(a));
            for g = 1:k
                nn = sum(sv == uu(a) & idx == g);
                filas(end+1, :) = {string(cols{v}), uu(a), nombres(g), nn, 100 * nn / tot}; %#ok<AGROW>
            end
        end
    end
    if isempty(filas)
        Composicion = table();
    else
        Composicion = cell2table(filas, 'VariableNames', {'Variable', 'Valor', 'Subgrupo', 'N', 'Pct_dentro_del_valor'});
    end

    % ------------------------------- representantes -------------------------------
    rowsRep = {};
    IDc = string(Tc.ID);
    if ismember('Ruta', Tc.Properties.VariableNames), Rutac = string(Tc.Ruta); else, Rutac = strings(height(Tc), 1); end
    for g = 1:k
        mem = find(idx == g);
        cen = mean(X(mem, :), 1);
        d = sum((X(mem, :) - cen) .^ 2, 2);
        [~, oo] = sort(d);
        oo = oo(1:min(o.NTray, numel(oo)));
        for q = 1:numel(oo)          % las mas cercanas al centro del subgrupo (las mas "tipicas")
            rowsRep(end+1, :) = {nombres(g), "central", IDc(mem(oo(q))), sqrt(d(oo(q))), Rutac(mem(oo(q)))}; %#ok<AGROW>
        end
        pp = randperm(numel(mem), min(o.NTray, numel(mem)));
        for q = 1:numel(pp)          % al azar dentro del subgrupo (muestran la variedad real, no solo las mas limpias)
            rowsRep(end+1, :) = {nombres(g), "azar", IDc(mem(pp(q))), sqrt(d(pp(q))), Rutac(mem(pp(q)))}; %#ok<AGROW>
        end
    end
    Representantes = cell2table(rowsRep, 'VariableNames', {'Subgrupo', 'Tipo', 'ID', 'Distancia_al_centro', 'Ruta'});

    % ------------------------------- salida -------------------------------
    Parametros = struct('metricas_usadas', {metsU}, 'metodo', metodo, 'K', k, 'KRango', KR, 'VarianzaPCA', o.VarianzaPCA, ...
        'nPC', nPC, 'n_trayectorias', n, 'LogColas', o.LogColas, 'Semilla', o.Semilla, 'normalizado_por_arena', tieneArena);
    R = struct('Tabla', Tf, 'Resumen', Resumen, 'Perfil_mediana', Perfil_mediana, 'Perfil_z', Perfil_z, 'SeleccionK', SeleccionK, ...
        'Composicion', Composicion, 'Representantes', Representantes, 'Correlacion', Correlacion, 'Excluidos', Excluidos, ...
        'PCA', struct('coef', coef, 'explicada', expl, 'score', score(:, 1:nPC), 'metricas', {metsU}), 'Parametros', Parametros);

    disp(Resumen);

    base = char(o.NombreSalida);
    if isempty(base), base = ['Agrupacion_' datestr(now, 'yyyymmdd_HHMMSS')]; end %#ok<TNOW1,DATST>
    carpeta = char(o.CarpetaSalida);
    if isempty(carpeta)
        if ismember('Dataset', Tc.Properties.VariableNames)
            dsU = unique(string(Tc.Dataset));
        else
            dsU = strings(0, 1);
        end
        if numel(dsU) == 1, carpetaBase = fullfile(P.analisis, carpeta_dataset(char(dsU))); else, carpetaBase = P.all; end
        carpeta = fullfile(carpetaBase, base);
    end
    if (o.Guardar || o.Graficar) && ~isfolder(carpeta), mkdir(carpeta); end
    if o.Guardar || o.Graficar, fprintf('Resultados en: %s\n', carpeta); end

    % ------------------------------- figuras -------------------------------
    if o.Graficar
        cols_g = lines(k);

        f1 = figure('Name', 'Seleccion de K', 'Color', 'w', 'Position', [100 100 900 600]);
        tl = {'Silhouette (mayor = mejor)', 'Calinski-Harabasz (mayor = mejor)', 'Davies-Bouldin (menor = mejor)', 'Estabilidad ARI (mayor = mejor)'};
        vv = {Sil, CH, DB, Est};
        for q = 1:4
            subplot(2, 2, q); plot(KR, vv{q}, '-o', 'LineWidth', 1.5); hold on;
            plot(k, vv{q}(aSel), 'rp', 'MarkerSize', 14, 'MarkerFaceColor', 'r');
            title(tl{q}); xlabel('K'); grid on;
            if q == 4 && o.Estabilidad, yline(o.UmbralEstab, '--k'); end
        end
        if o.Guardar, saveas(f1, fullfile(carpeta, [base '_fig1_seleccionK.png'])); end

        f2 = figure('Name', 'PCA', 'Color', 'w', 'Position', [100 100 700 600]);
        hold on;
        for g = 1:k
            scatter(score(idx == g, 1), score(idx == g, 2), 14, cols_g(g, :), 'filled', 'MarkerFaceAlpha', 0.5);
        end
        legend(cellstr(nombres), 'Location', 'bestoutside');
        xlabel(sprintf('PC1 (%.0f %%)', expl(1))); ylabel(sprintf('PC2 (%.0f %%)', expl(2)));
        title(sprintf('Trayectorias en el espacio de metricas (K = %d)', k)); grid on;
        if o.Guardar, saveas(f2, fullfile(carpeta, [base '_fig2_PCA.png'])); end

        f3 = figure('Name', 'Perfil', 'Color', 'w', 'Position', [100 100 950 450]);
        imagesc(Zg); colormap(redblue_simple()); cl = max(abs(Zg(:))); caxis([-cl cl]); colorbar;
        set(gca, 'XTick', 1:numel(metsU), 'XTickLabel', metsU, 'XTickLabelRotation', 45, 'TickLabelInterpreter', 'none', ...
            'YTick', 1:k, 'YTickLabel', cellstr(nombres));
        title('Perfil de cada subgrupo (z promedio por metrica)');
        if o.Guardar, saveas(f3, fullfile(carpeta, [base '_fig3_perfil.png'])); end

        nT = max(1, o.NTray);
        th = linspace(0, 2 * pi, 100);
        tiposFig = {'central', 'azar'};
        nombresFig = {'_fig4_trayectorias_centrales.png', '_fig5_trayectorias_azar.png'};
        titulosFig = {'Fig 4: las trayectorias mas cercanas al centro de cada subgrupo (las mas tipicas)', ...
                      'Fig 5: trayectorias elegidas AL AZAR dentro de cada subgrupo (la variedad real)'};
        for tf = 1:2
            f4 = figure('Name', titulosFig{tf}, 'Color', 'w', 'Position', [30 30 min(1800, 160 * nT) min(1000, 150 * k + 40)]);
            tlo = tiledlayout(k, nT, 'TileSpacing', 'compact', 'Padding', 'compact');
            title(tlo, titulosFig{tf}, 'FontSize', 10);
            for g = 1:k
                sel = Representantes(Representantes.Subgrupo == nombres(g) & Representantes.Tipo == string(tiposFig{tf}), :);
                for q = 1:nT
                    nexttile(tlo);
                    hold on; axis equal off;
                    plot(cos(th), sin(th), 'k-');
                    if q <= height(sel)
                        try
                            D = PF_estandarizar_arena(char(sel.Ruta(q)));
                            Rr = D.A.maze_diam / 2;
                            plot(D.A.goal(1) / Rr + (D.A.goal_diam / 2 / Rr) * cos(th), D.A.goal(2) / Rr + (D.A.goal_diam / 2 / Rr) * sin(th), 'r-', 'LineWidth', 1.5);
                            plot(D.X / Rr, D.Y / Rr, '-', 'Color', cols_g(g, :), 'LineWidth', 1);
                            plot(D.X(1) / Rr, D.Y(1) / Rr, 'go', 'MarkerFaceColor', 'g', 'MarkerSize', 4);
                            title(char(sel.ID(q)), 'FontSize', 6, 'Interpreter', 'none');
                        catch
                            title('(archivo no disponible)', 'FontSize', 6);
                        end
                    end
                    if q == 1, text(-1.1, 0, char(nombres(g)), 'FontWeight', 'bold', 'HorizontalAlignment', 'right'); end
                end
            end
            if o.Guardar, saveas(f4, fullfile(carpeta, [base nombresFig{tf}])); end
        end
    end

    % ------------------------------- guardar tablas -------------------------------
    if o.Guardar
        archivoMat = fullfile(carpeta, [base '.mat']);
        save(archivoMat, 'R');
        fprintf('Guardado: %s\n', archivoMat);
        if o.Excel
            archivoXls = fullfile(carpeta, [base '.xlsx']);
            try
                Asig = Tf(:, intersect({'ID', 'Dataset', 'Cepa', 'Raton', 'Dia', 'Ensayo', 'Probe', 'Fase', 'Subgrupo', 'Subgrupo_nombre'}, Tf.Properties.VariableNames, 'stable'));
                writetable(Asig, archivoXls, 'Sheet', 'Asignacion');
                writetable(Resumen, archivoXls, 'Sheet', 'Resumen');
                writetable(Perfil_mediana, archivoXls, 'Sheet', 'Perfil_mediana');
                writetable(Perfil_z, archivoXls, 'Sheet', 'Perfil_z');
                writetable(SeleccionK, archivoXls, 'Sheet', 'Seleccion_K');
                if ~isempty(Composicion), writetable(Composicion, archivoXls, 'Sheet', 'Composicion'); end
                writetable(Representantes, archivoXls, 'Sheet', 'Representantes');
                writetable(Correlacion, archivoXls, 'Sheet', 'Correlacion', 'WriteRowNames', true);
                if ~isempty(Excluidos), writetable(Excluidos, archivoXls, 'Sheet', 'Excluidos'); end
                fprintf('Guardado: %s\n', archivoXls);
            catch MEx
                warning('Agrupador:excel', 'No pude escribir el Excel (%s). El .mat si se guardo.', MEx.message);
            end
        end
    end
end

% =====================================================================================
%                                   FUNCIONES AUXILIARES
% =====================================================================================

function idx = agrupar(X, k, metodo)
% Agrupa X en k grupos con el metodo elegido.
    switch metodo
        case 'kmeans'
            idx = kmeans(X, k, 'Replicates', 20, 'Start', 'plus', 'MaxIter', 500);
        case 'ward'
            Zl = linkage(X, 'ward');
            idx = cluster(Zl, 'maxclust', k);
    end
    idx = idx(:);
end

function [CH, DB] = indices_internos(X, idx, k)
% Calinski-Harabasz (mayor = mejor) y Davies-Bouldin (menor = mejor), calculados a mano.
    n = size(X, 1);
    mu = mean(X, 1);
    C = zeros(k, size(X, 2));  S = zeros(k, 1);  B = 0;  W = 0;
    for j = 1:k
        m = idx == j;
        Xj = X(m, :);
        C(j, :) = mean(Xj, 1);
        dj = sqrt(sum((Xj - C(j, :)) .^ 2, 2));
        S(j) = mean(dj);
        W = W + sum(dj .^ 2);
        B = B + sum(m) * sum((C(j, :) - mu) .^ 2);
    end
    CH = (B / (k - 1)) / (W / (n - k));
    Dc = squareform(pdist(C));
    Rj = zeros(k, 1);
    for j = 1:k
        r = (S(j) + S) ./ Dc(j, :)';
        r(j) = -Inf;
        Rj(j) = max(r);
    end
    DB = mean(Rj);
end

function s = estabilidad(X, idxFull, k, metodo, nsub)
% Estabilidad: agrupa 80 % al azar de las trayectorias y compara (ARI) con la agrupacion completa en esos mismos puntos.
    n = size(X, 1);
    m = round(0.8 * n);
    a = zeros(nsub, 1);
    for i = 1:nsub
        sub = randperm(n, m);
        isub = agrupar(X(sub, :), k, metodo);
        a(i) = ari(idxFull(sub), isub);
    end
    s = mean(a);
end

function r = ari(a, b)
% Indice de Rand ajustado entre dos particiones (1 = identicas, ~0 = azar).
    [~, ~, ia] = unique(a);
    [~, ~, ib] = unique(b);
    C = accumarray([ia ib], 1);
    n = sum(C(:));
    c2 = @(x) x .* (x - 1) / 2;
    sumC = sum(c2(C(:)));
    sa = sum(c2(sum(C, 2)));
    sb = sum(c2(sum(C, 1)));
    esp = sa * sb / c2(n);
    mx = (sa + sb) / 2;
    if mx == esp, r = 1; else, r = (sumC - esp) / (mx - esp); end
end

function t = ternario(cond, a, b)
    if cond, t = a; else, t = b; end
end

function cm = redblue_simple()
% Mapa de color azul-blanco-rojo (sin depender de toolboxes).
    n = 64;
    up = [linspace(0, 1, n/2)' linspace(0, 1, n/2)' ones(n/2, 1)];
    dn = [ones(n/2, 1) linspace(1, 0, n/2)' linspace(1, 0, n/2)'];
    cm = [up; dn];
end

function nom = carpeta_dataset(cod)
% codigo de dataset -> nombre de su carpeta de resultados (la tabla esta en CODE/common/dataset_name_v1.m)
    addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'common'));
    nom = dataset_name_v1(cod);
end

function ruta = ultima_tabla(carpeta)
% Devuelve el .mat mas reciente de una carpeta de resultados (sin entrar a subcarpetas).
    L = dir(fullfile(carpeta, '*.mat'));
    L = L(~[L.isdir]);
    if isempty(L)
        error('Agrupador:sintabla', 'No hay tablas .mat en "%s". Corre primero Tabulador_Metricas_Trayectorias_v3.', carpeta);
    end
    [~, i] = max([L.datenum]);
    ruta = fullfile(L(i).folder, L(i).name);
    fprintf('Usando la tabla mas reciente: %s\n', ruta);
end

function P = rutas_proyecto(raiz)
% Deduce las rutas del proyecto a partir de la ubicacion de este archivo (Proyecto/CODE/analysis) y agrega al path
% la carpeta CODE/extracted_metrics (carpeta de nombre fijo: extracted_metrics).
    if nargin < 1 || isempty(raiz)
        aqui = fileparts(mfilename('fullpath'));          % .../CODE/analysis
        raiz = fileparts(fileparts(aqui));                % .../Proyecto
    end
    raiz = char(raiz);
    P.root       = raiz;
    P.code       = fullfile(raiz, 'CODE');
    P.resultados = fullfile(raiz, 'RESULTADOS');
    P.analisis   = fullfile(P.resultados, ['An' char(225) 'lisis_M' char(233) 'tricas_PF']);   % Análisis_Métricas_PF
    P.all        = fullfile(P.analisis, 'ALL_RESULTADOS');
    if isfolder(P.code)
        d = dir(P.code);
        d = d([d.isdir]);
        hit = find(strcmpi({d.name}, 'extracted_metrics'), 1);
        if ~isempty(hit), addpath(genpath(fullfile(P.code, d(hit).name))); end   % incluye subcarpetas
    end
end

function R = agrupar_por_niveles_thigmo(T, o, mets, P, metodo)
% Modo 'ForzarThigmo': 1) puntaje de thigmotaxis -> niveles; 2) agrupa dentro de cada nivel (llamando de nuevo al Agrupador).
    mT = cellstr(string(o.MetricasThigmo));
    mT = mT(:)';
    faltan = setdiff(mT, T.Properties.VariableNames);
    if ~isempty(faltan), error('Agrupador:thigmo', 'Faltan columnas de thigmotaxis en la tabla: %s', strjoin(faltan, ', ')); end
    metsRama = mets(~ismember(mets, mT));
    if numel(metsRama) < 3, error('Agrupador:thigmo', 'Al quitar las metricas de pared quedan menos de 3 metricas para agrupar dentro de cada nivel.'); end
    nNiv = max(2, round(o.NivelesThigmo));

    [nivel, score] = nivel_thigmo(T, mT, nNiv);
    base = char(o.NombreSalida);
    if isempty(base), base = ['Agrupacion_' datestr(now, 'yyyymmdd_HHMMSS')]; end %#ok<TNOW1,DATST>
    carpeta = carpeta_agrupacion(P, T, o, base);
    if o.Guardar || o.Graficar, if ~isfolder(carpeta), mkdir(carpeta); end; fprintf('Resultados en: %s\n', carpeta); end

    % resumen de los niveles de thigmotaxis
    filasNiv = zeros(nNiv, 5 + numel(mT));
    for t = 1:nNiv
        m = nivel == t;
        filasNiv(t, 1:5) = [t, sum(m), 100 * sum(m) / sum(~isnan(nivel)), min(score(m)), max(score(m))];
        for j = 1:numel(mT), filasNiv(t, 5 + j) = median(double(T.(mT{j})(m))); end
    end
    Niveles = array2table(filasNiv, 'VariableNames', [{'Nivel', 'N', 'Porcentaje', 'Score_min', 'Score_max'}, cellfun(@(s) ['Mediana_' s], mT, 'UniformOutput', false)]);
    fprintf('Niveles de thigmotaxis (T1 = menos ... T%d = mas):\n', nNiv);
    disp(Niveles);

    Ramas = cell(nNiv, 1);
    partesT = cell(nNiv + 1, 1);
    partesR = cell(nNiv, 1);
    for t = 1:nNiv
        Tt = T(nivel == t, :);
        if height(Tt) < 40
            warning('Agrupador:rama', 'El nivel T%d tiene solo %d trayectorias: no se agrupa dentro de el.', t, height(Tt));
            Tb = Tt;
            Tb.Subgrupo = nan(height(Tb), 1);
            Tb.Subgrupo_nombre = repmat("sin_subgrupo", height(Tb), 1);
            Rb = [];
        else
            fprintf('\n===== Nivel de thigmotaxis T%d (%d trayectorias) =====\n', t, height(Tt));
            Rb = Agrupador_Trayectorias_v3(Tt, 'Metricas', metsRama, 'KRango', o.KRango, 'K', o.K, 'Metodo', metodo, ...
                'VarianzaPCA', o.VarianzaPCA, 'Estabilidad', o.Estabilidad, 'NSub', o.NSub, 'UmbralEstab', o.UmbralEstab, ...
                'Criterio', o.Criterio, 'LogColas', o.LogColas, 'NTray', o.NTray, 'Graficar', o.Graficar, 'Guardar', o.Guardar, ...
                'Excel', o.Excel, 'Semilla', o.Semilla, 'RaizProyecto', o.RaizProyecto, 'ForzarThigmo', false, ...
                'CarpetaSalida', fullfile(carpeta, sprintf('Thigmo_nivel_%d', t)), 'NombreSalida', sprintf('Agrupacion_T%d', t));
            Tb = Rb.Tabla;
            Rs = Rb.Resumen;
            Rs.Subgrupo = "T" + t + "-" + Rs.Subgrupo;
            Rs = addvars(Rs, repmat(t, height(Rs), 1), 'Before', 1, 'NewVariableNames', 'Nivel_thigmo');
            partesR{t} = Rs;
        end
        Tb.Subgrupo_nombre = "T" + t + "-" + Tb.Subgrupo_nombre;
        Tb.Nivel_thigmo = repmat(t, height(Tb), 1);
        partesT{t} = Tb;
        Ramas{t} = Rb;
    end
    Tn = T(isnan(nivel), :);
    Tn.Subgrupo = nan(height(Tn), 1);
    Tn.Subgrupo_nombre = repmat("sin_nivel_thigmo", height(Tn), 1);
    Tn.Nivel_thigmo = nan(height(Tn), 1);
    partesT{nNiv + 1} = Tn;

    Tcomb = vertcat(partesT{:});
    asignado = ~contains(Tcomb.Subgrupo_nombre, 'sin_');
    [~, ~, ig] = unique(Tcomb.Subgrupo_nombre(asignado));
    Tcomb.Subgrupo = nan(height(Tcomb), 1);
    Tcomb.Subgrupo(asignado) = ig;
    partesR = partesR(~cellfun(@isempty, partesR));
    Resumen = vertcat(partesR{:});
    Resumen.Porcentaje = 100 * Resumen.N / sum(Resumen.N);
    fprintf('\n===== RESUMEN FINAL (niveles de thigmotaxis x subgrupos) =====\n');
    disp(Resumen);

    R = struct('Tabla', Tcomb, 'Resumen', Resumen, 'Niveles_thigmo', Niveles, 'Ramas', {Ramas}, ...
        'Parametros', struct('modo', 'ForzarThigmo', 'NivelesThigmo', nNiv, 'metricas_thigmo', {mT}, 'metricas_en_ramas', {metsRama}, 'Semilla', o.Semilla));

    if o.Guardar
        save(fullfile(carpeta, [base '.mat']), 'R');
        fprintf('Guardado: %s\n', fullfile(carpeta, [base '.mat']));
        if o.Excel
            archivoXls = fullfile(carpeta, [base '.xlsx']);
            try
                Asig = Tcomb(:, intersect({'ID', 'Dataset', 'Cepa', 'Raton', 'Dia', 'Ensayo', 'Probe', 'Fase', 'Nivel_thigmo', 'Subgrupo', 'Subgrupo_nombre'}, Tcomb.Properties.VariableNames, 'stable'));
                writetable(Asig, archivoXls, 'Sheet', 'Asignacion');
                writetable(Resumen, archivoXls, 'Sheet', 'Resumen');
                writetable(Niveles, archivoXls, 'Sheet', 'Niveles_thigmo');
                fprintf('Guardado: %s\n', archivoXls);
            catch MEx
                warning('Agrupador:excel', 'No pude escribir el Excel (%s). El .mat si se guardo.', MEx.message);
            end
        end
    end
end

function [nivel, score] = nivel_thigmo(T, mT, nNiv)
% Puntaje de thigmotaxis = primer componente de las metricas de pared (orientado: mayor = mas pegado a la pared),
% partido en nNiv niveles con k-means de una dimension. Devuelve el nivel (1 = menos thigmotaxis) y el puntaje.
    n = height(T);
    M = nan(n, numel(mT));
    tieneR = ismember('Arena_radio_cm', T.Properties.VariableNames);
    for j = 1:numel(mT)
        v = double(T.(mT{j}));
        if tieneR && contains(lower(mT{j}), 'distance'), v = v ./ double(T.Arena_radio_cm); end
        M(:, j) = v;
    end
    ok = all(isfinite(M), 2);
    if sum(ok) < 20 * nNiv, error('Agrupador:thigmo', 'Muy pocas trayectorias con metricas de pared completas.'); end
    Mo = M(ok, :);
    Zt = (Mo - mean(Mo, 1)) ./ std(Mo, 0, 1);
    [~, sc] = pca(Zt);
    ts = sc(:, 1);
    if mean(corr(ts, Zt)) < 0, ts = -ts; end
    lab = kmeans(ts, nNiv, 'Replicates', 20, 'Start', 'plus');
    mu = arrayfun(@(g) mean(ts(lab == g)), 1:nNiv);
    [~, ord] = sort(mu);
    nuevo = zeros(1, nNiv);
    nuevo(ord) = 1:nNiv;
    nivel = nan(n, 1);
    nivel(ok) = reshape(nuevo(lab), [], 1);
    score = nan(n, 1);
    score(ok) = ts;
end

function carpeta = carpeta_agrupacion(P, T, o, base)
% Carpeta de salida: la que diste, o <carpeta del dataset | ALL_RESULTADOS>/<base>.
    carpeta = char(o.CarpetaSalida);
    if ~isempty(carpeta), return; end
    if ismember('Dataset', T.Properties.VariableNames)
        dsU = unique(string(T.Dataset));
    else
        dsU = strings(0, 1);
    end
    if numel(dsU) == 1, cb = fullfile(P.analisis, carpeta_dataset(char(dsU))); else, cb = P.all; end
    carpeta = fullfile(cb, base);
end
