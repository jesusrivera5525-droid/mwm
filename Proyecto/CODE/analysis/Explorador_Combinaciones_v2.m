function R = Explorador_Combinaciones_v2(entrada, varargin)
%EXPLORADOR_COMBINACIONES_V2  Como el v1, pero con las metricas de Pathfinder Y de RODA: primero quita las redundantes y luego busca combinaciones.
%
%   NOVEDADES RESPECTO A Explorador_Combinaciones_PF_v1
%     1) 'Metricas' = 'auto': las 12 de PF + las columnas RODA_ de la tabla, menos las excluidas (ver 'ExcluirMetricas').
%     2) REDUCCION POR REDUNDANCIA (Reducir_Metricas_v1): las metricas que miden casi lo mismo (|rho de Spearman| >= UmbralRedundancia
%        entre TODOS los pares del grupo) se agrupan y se conserva UNA por grupo (la mas representativa). Con las 30 candidatas de PF + RODA
%        y el umbral 0.85 quedan unas 19.
%     3) BUSQUEDA POR PASOS: con ~19 metricas hay cientos de miles de combinaciones, asi que ya no se prueban todas. Se evaluan todas las
%        triadas y despues se va agregando una metrica a la vez a las 'Beam' mejores de cada tamano (busqueda en haz). Si el numero de combinaciones
%        posibles es <= MaxCombos, se prueban todas como en el v1 ('Busqueda' 'auto'). El resultado es una BUENA busqueda, no una garantia de
%        haber encontrado la mejor combinacion posible.
%     4) Las metricas que no son de PF se preparan de forma generica: log1p si no tienen negativos y su asimetria es > 1, recorte de percentiles
%        1 y 99 y z-score. Valores centinela (>= 1e5, como el 999995.5 de RODA_Min_distance_to_platform) se avisan y quedan recortados.
%        No se normalizan por el radio de la arena: la tabla de PF tiene un solo radio; si mezclas datasets con radios distintos, avisa.
%
%   Lo demas (silhouette, Gap contra el dato nulo, peor grupo, estabilidad por raton, comparacion con la Cascada, fase) es igual al v1.
%   La Cascada sigue usando solo columnas de PF y NO interviene en agrupar ni en elegir.
%
%   USO
%     R = Explorador_Combinaciones_v2()                              tabla .mat mas reciente de la carpeta Pathfinder
%     R = Explorador_Combinaciones_v2('ruta\Tabla_Metricas_....xlsx')  o un .mat / .xlsx (hoja Metricas) concreto
%     R = Explorador_Combinaciones_v2(Tabla)                         Tabla = salida de Tabulador_Metricas_Trayectorias_v2
%     R = Explorador_Combinaciones_v2(Tabla, 'Metodo', 'ambos')      k-means y Ward
%     R = Explorador_Combinaciones_v2(Tabla, 'NSubmuestra', 0, 'NFinalistas', 40)   etapa 1 con todos los ensayos, mas finalistas
%
%   ETAPAS (el barrido completo seria demasiado lento, por eso es un embudo)
%     1) Rapida: TODAS las combinaciones, con una submuestra de 'NSubmuestra' ensayos y 'NNuloRapido' datos nulos. Solo sirve para ordenar.
%     2) Completa: las 'NFinalistas' mejores combinaciones (mejor Gap entre los K validos), con todos los ensayos, 'NNulo' datos nulos
%        y 'NSub' remuestreos por raton, para TODOS los K del rango. Aqui se calcula la tabla final (Etapa2) y si cada fila es 'Aceptable'.
%     3) Detalle: las 'NDetalle' mejores filas aceptables, una por K distinto (la de mayor Gap de cada K): asignacion, perfil, composicion
%        por FASE, cruce con la Cascada y trayectorias representativas.
%
%   'Aceptable' = Estabilidad >= UmbralEstab  Y  Gap >= UmbralGap  Y  silhouette del peor grupo >= UmbralSilGrupo  Y  grupo mas chico >= TamMinGrupoPct %.
%   Los umbrales son convenciones tuyas para filtrar; la tabla Etapa2 trae todos los numeros por si prefieres otro criterio.
%
%   EL DATO NULO (importante)  Es una nube con la MISMA distribucion de cada metrica (incluidos los valores discretos de Quadrants_visited y los
%   conteos de Percent_of_maze_traversed) y la misma correlacion por rangos (copula gaussiana calibrada), pero sin mas estructura. Un nulo gaussiano
%   simple daba ventaja falsa a toda combinacion con metricas discretas.  Gap grande = hay estructura mas alla de las formas individuales de las metricas.
%
%   OPCIONES (pares nombre-valor)
%     'Metricas'        'auto' = 12 de PF + columnas RODA_ de la tabla (menos ExcluirMetricas); o una lista de columnas
%     'TamMin' 3, 'TamMax' 8       tamanos de combinacion que se prueban (en la busqueda por pasos conviene TamMin <= 4)
%     'Reducir' true, 'UmbralRedundancia' 0.85, 'Preferir' 'ninguno'    reduccion previa (ver Reducir_Metricas_v1; Preferir = 'PF' | 'RODA' | 'ninguno')
%     'ExcluirMetricas' {RODA_N_puntos, RODA_Boundary_centre_x, RODA_Boundary_centre_y, RODA_Boundary_inclination, RODA_Mean_angle}
%                       conteo de contabilidad + 4 metricas que dependen de donde esta la plataforma y de la orientacion de la arena (no de la
%                       estrategia); pon {} para incluirlas
%     'Busqueda' 'auto', 'MaxCombos' 6000, 'Beam' 15    'auto' = exhaustiva si hay <= MaxCombos combinaciones, si no 'voraz' (busqueda por pasos)
%     'MaxCorr' 0.90    descarta combinaciones con algun par de metricas con |r| > MaxCorr (1 = no descartar ninguna)
%     'KRango' 2:8      valores de K
%     'Metodo' 'kmeans' 'kmeans' | 'ward' | 'ambos'
%     'VarianzaPCA' 0.90, 'LogColas' true     igual que el Agrupador (normalizacion, log1p, recorte 1-99, z-score, PCA)
%     'NSubmuestra' 700 (0 = todos), 'NNuloRapido' 2     etapa 1
%     'NFinalistas' 20, 'NNulo' 10, 'NSub' 20, 'FraccionRatones' 0.8     etapa 2
%     'TamMinGrupoPct' 3, 'UmbralEstab' 0.85, 'UmbralGap' 0.08, 'UmbralSilGrupo' 0.25     criterio de 'Aceptable' (y piso de la etapa 1)
%     'NDetalle' 3, 'NTray' 8      etapa 3: cuantas filas y cuantas trayectorias por grupo se grafican
%     'Cascada' true    compara con Cascada_Pathfinder_v2 (debe estar en el path; si falla, avisa y sigue sin comparar)
%     'Filtro' []       function handle @(T) -> vector logico (se aplica antes de todo)
%     'Mostrar' true, 'Graficar' true, 'Guardar' true, 'Excel' true
%     'CarpetaSalida' '', 'NombreSalida' '', 'RaizProyecto' ''     como en el Agrupador (subcarpeta Explorador_AAAAMMDD_HHMMSS)
%     'Semilla' 1
%
%   TIEMPO: en MATLAB espera del orden de decenas de minutos con los valores por defecto (la etapa 1 es la mas pesada). Para probar rapido:
%     'KRango', 2:5, 'NSubmuestra', 400, 'TamMax', 6, 'NFinalistas', 8, 'NNulo', 5, 'NSub', 10
%
%   DEVUELVE  struct R con: Tabla (ensayos usados, con Fase), Combinaciones, Etapa1, Etapa2, FrecuenciaMetricas, ResumenK, Detalle,
%             Asignacion, ResumenCascada, Parametros, Carpeta.
%   REQUIERE  Statistics and Machine Learning Toolbox (kmeans, linkage, cluster, silhouette) y, para las trayectorias, PF_estandarizar_arena.

    % ------------------------------- opciones -------------------------------
    if nargin < 1, entrada = []; end
    p = inputParser;
    p.FunctionName = 'Explorador_Combinaciones_v2';
    defMet = {'IPE', 'Average_heading_error', 'Distance_to_swim_path_centroid', 'Average_distance_to_goal', 'Distance_covered', ...
              'Percent_in_angular_corridor', 'Percent_in_annulus_zone', 'Quadrants_visited', 'Percent_of_maze_traversed', ...
              'Average_distance_to_centre_of_maze', 'Percent_in_smaller_thigmotaxis_zone', 'Percent_in_full_thigmotaxis_zone'};
    addParameter(p, 'Metricas', 'auto');
    addParameter(p, 'Reducir', true);
    addParameter(p, 'UmbralRedundancia', 0.85);
    addParameter(p, 'Preferir', 'ninguno');
    addParameter(p, 'ExcluirMetricas', {'RODA_N_puntos', 'RODA_Boundary_centre_x', 'RODA_Boundary_centre_y', 'RODA_Boundary_inclination', 'RODA_Mean_angle'});
    addParameter(p, 'Busqueda', 'auto');
    addParameter(p, 'MaxCombos', 6000);
    addParameter(p, 'Beam', 15);
    addParameter(p, 'TamMin', 3);
    addParameter(p, 'TamMax', 8);
    addParameter(p, 'MaxCorr', 0.90);
    addParameter(p, 'KRango', 2:8);
    addParameter(p, 'Metodo', 'kmeans');
    addParameter(p, 'VarianzaPCA', 0.90);
    addParameter(p, 'LogColas', true);
    addParameter(p, 'NSubmuestra', 700);
    addParameter(p, 'NNuloRapido', 2);
    addParameter(p, 'NFinalistas', 20);
    addParameter(p, 'NNulo', 10);
    addParameter(p, 'NSub', 20);
    addParameter(p, 'FraccionRatones', 0.8);
    addParameter(p, 'TamMinGrupoPct', 3);
    addParameter(p, 'UmbralEstab', 0.85);
    addParameter(p, 'UmbralGap', 0.08);
    addParameter(p, 'UmbralSilGrupo', 0.25);
    addParameter(p, 'NDetalle', 3);
    addParameter(p, 'NTray', 8);
    addParameter(p, 'Cascada', true);
    addParameter(p, 'Filtro', []);
    addParameter(p, 'Mostrar', true);
    addParameter(p, 'Graficar', true);
    addParameter(p, 'Guardar', true);
    addParameter(p, 'Excel', true);
    addParameter(p, 'CarpetaSalida', '');
    addParameter(p, 'NombreSalida', '');
    addParameter(p, 'RaizProyecto', '');
    addParameter(p, 'Semilla', 1);
    parse(p, varargin{:});
    o = p.Results;
    addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'common'));          % fase_experimento_v1, dataset_name_v1
    P = rutas_proyecto(o.RaizProyecto);
    KR = o.KRango(:)';
    nK = numel(KR);
    if ~ismember(lower(char(o.Busqueda)), {'auto', 'exhaustiva', 'voraz'}), error('Explorador:busqueda', 'Busqueda debe ser ''auto'', ''exhaustiva'' o ''voraz''.'); end
    if any(KR < 2), error('Explorador:K', 'KRango debe empezar en 2 o mas.'); end
    switch lower(char(o.Metodo))
        case 'ambos',          metodos = {'kmeans', 'ward'};
        case {'kmeans', 'ward'}, metodos = {lower(char(o.Metodo))};
        otherwise, error('Explorador:metodo', 'Metodo debe ser ''kmeans'', ''ward'' o ''ambos''.');
    end
    nM = numel(metodos);
    rng(o.Semilla);
    wOld = warning('off', 'stats:kmeans:FailedToConverge');
    limpiar = onCleanup(@() warning(wOld));

    % ------------------------------- cargar tabla -------------------------------
    if ~istable(entrada)
        if isempty(entrada)
            entrada = ultima_tabla(fullfile(P.analisis, carpeta_dataset('PF')));
        else
            entrada = char(entrada);
            if ~isfile(entrada)
                if ~isempty(regexp(entrada, '^[A-Za-z][A-Za-z0-9]*$', 'once'))
                    entrada = ultima_tabla(fullfile(P.analisis, carpeta_dataset(entrada)));
                else
                    error('Explorador:entrada', 'No encuentro "%s".', entrada);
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
                if ~isfield(S, 'Tabla'), error('Explorador:mat', 'El .mat no contiene la variable Tabla.'); end
                T = S.Tabla;
            case {'.xlsx', '.xls'}
                T = readtable(entrada, 'Sheet', 'Metricas');
            otherwise
                error('Explorador:entrada', 'Entrada no reconocida: usa una tabla, un .mat o un .xlsx.');
        end
    end
    if (ischar(o.Metricas) || isstring(o.Metricas)) && strcmpi(char(o.Metricas), 'auto')
        vn = T.Properties.VariableNames;
        mets = [defMet(ismember(defMet, vn)), vn(strncmp(vn, 'RODA_', 5))];
    else
        mets = cellstr(string(o.Metricas));
    end
    mets = mets(:)';
    mets = mets(~ismember(mets, cellstr(string(o.ExcluirMetricas))));
    necesarias = [mets, {'Raton', 'Dia', 'Arena_radio_cm', 'Duracion_s', 'Average_distance_to_goal'}];
    faltan = setdiff(necesarias, T.Properties.VariableNames);
    if ~isempty(faltan), error('Explorador:columnas', 'Faltan columnas en la tabla: %s', strjoin(faltan, ', ')); end
    if numel(mets) < 3, error('Explorador:metricas', 'Se necesitan al menos 3 metricas.'); end

    % ------------------------------- filtros -------------------------------
    if ~isempty(o.Filtro)
        f = logical(o.Filtro(T));
        T = T(f(:), :);
    end
    if ismember('Estado', T.Properties.VariableNames)
        T = T(string(T.Estado) == "OK", :);
    end
    if ismember('Dataset', T.Properties.VariableNames) && any(string(T.Dataset) ~= "PF")
        warning('Explorador:dataset', 'La tabla trae datasets distintos de PF: se usan solo las filas PF.');
        T = T(string(T.Dataset) == "PF", :);
    end
    if height(T) < 50, error('Explorador:pocos', 'Solo hay %d trayectorias utilizables.', height(T)); end

    % ------------------------------- Cascada (solo para comparar) -------------------------------
    casc = strings(height(T), 1);
    hayCascada = false;
    if o.Cascada
        try
            RC = Cascada_Pathfinder_v2(T, 'Graficar', false, 'Guardar', false, 'Excel', false, 'Mostrar', false, 'RaizProyecto', o.RaizProyecto);
            if height(RC.Tabla) == height(T)
                casc = string(RC.Tabla.Estrategia);
                hayCascada = true;
            else
                warning('Explorador:cascada', 'La Cascada devolvio otro numero de filas; se omite la comparacion.');
            end
        catch ME
            warning('Explorador:cascada', 'No se pudo correr la Cascada (%s); se omite la comparacion.', ME.message);
        end
    end

    % ------------------------------- metricas y fase -------------------------------
    F = preparar_features(T, mets, o.LogColas);
    okF = all(isfinite(F), 2);
    if any(~okF)
        fprintf('Se excluyen %d trayectorias con metricas no finitas.\n', sum(~okF));
        T = T(okF, :);  F = F(okF, :);  casc = casc(okF);
    end
    n = height(T);
    if any(std(F, 0, 1) == 0)
        cte = std(F, 0, 1) == 0;
        fprintf('Se omiten por constantes: %s\n', strjoin(mets(cte), ', '));
        mets = mets(~cte);  F = F(:, ~cte);
    end
    if numel(unique(double(T.Arena_radio_cm))) > 1 && any(strncmp(mets, 'RODA_', 5))
        warning('Explorador:radio', 'Hay arenas de radios distintos y las metricas RODA_ no se normalizan por el radio.');
    end
    Reduccion = struct('Seleccion', {mets}, 'Grupos', table(), 'Descartadas', {{}});
    if o.Reducir
        Reduccion = Reducir_Metricas_v1(T, 'Metricas', mets, 'Excluir', {}, 'Umbral', o.UmbralRedundancia, 'Preferir', o.Preferir, 'Mostrar', o.Mostrar);
        [~, ic] = ismember(Reduccion.Seleccion, mets);
        ic = sort(ic);
        mets = mets(ic);  F = F(:, ic);
    end
    d = numel(mets);
    if d < 3, error('Explorador:metricas', 'Tras la reduccion quedan menos de 3 metricas; baja UmbralRedundancia o usa Reducir=false.'); end
    if ismember('Dataset', T.Properties.VariableNames), ds = string(T.Dataset); else, ds = repmat("PF", n, 1); end
    if ismember('Probe', T.Properties.VariableNames), pr = logical(T.Probe); else, pr = false(n, 1); end
    fase = strings(n, 1);
    for i = 1:n
        fase(i) = string(fase_experimento_v1(char(ds(i)), double(T.Dia(i)), pr(i)));
    end
    if ismember('Cepa', T.Properties.VariableNames)
        raton = string(T.Cepa) + "_" + string(T.Raton);
    else
        raton = string(T.Raton);
    end
    T.Fase = fase;
    nRat = numel(unique(raton));
    fprintf('Trayectorias usadas: %d, ratones: %d.\n', n, nRat);
    if o.Mostrar
        [fu, ~, gf] = unique(fase);
        cf = accumarray(gf, 1);
        for i = 1:numel(fu), fprintf('   fase %-20s %5d ensayos\n', char(fu(i)), cf(i)); end
    end

    % ------------------------------- combinaciones y ETAPA 1 -------------------------------
    Cabs = abs(corrcoef(F));
    nTot = 0;
    for r = max(3, o.TamMin):min(d, o.TamMax), nTot = nTot + nchoosek(d, r); end
    busq = lower(char(o.Busqueda));
    if strcmp(busq, 'auto')
        if nTot <= o.MaxCombos, busq = 'exhaustiva'; else, busq = 'voraz'; end
    end
    usarBeam = strcmp(busq, 'voraz');

    % correlacion latente del nulo (se calibra UNA vez con todas las metricas; cada combinacion usa su sub-bloque)
    Clat = calibrar_copula(F);
    if o.NSubmuestra <= 0 || o.NSubmuestra >= n
        sel = (1:n)';
    else
        sel = sort(randperm(n, round(o.NSubmuestra)))';
    end
    lista = {};  E1 = {};
    t0 = tic;
    if ~usarBeam
        for r = max(3, o.TamMin):min(d, o.TamMax)
            comb = nchoosek(1:d, r);
            for i = 1:size(comb, 1)
                if par_ok(Cabs, comb(i, :), o.MaxCorr), lista{end + 1} = comb(i, :); end %#ok<AGROW>
            end
        end
        if isempty(lista), error('Explorador:sincombos', 'Ninguna combinacion cumple TamMin/TamMax/MaxCorr.'); end
        fprintf('Etapa 1 (busqueda exhaustiva): %d combinaciones de %d posibles, %d metodo(s), %d K, submuestra de %d ensayos...\n', numel(lista), nTot, nM, nK, numel(sel));
        for i = 1:numel(lista)
            E1{i} = etapa1_una(F, lista{i}, Clat, sel, KR, metodos, o); %#ok<AGROW>
            if mod(i, 100) == 0 || i == numel(lista)
                seg = toc(t0);
                fprintf('   %d/%d combinaciones, %.0f s, faltan ~%.0f s\n', i, numel(lista), seg, seg / i * (numel(lista) - i));
            end
        end
    else
        fprintf('Etapa 1 (busqueda por pasos, haz de %d): hay %d combinaciones posibles; se evaluan solo las prometedoras. %d metodo(s), %d K, submuestra de %d ensayos...\n', ...
            o.Beam, nTot, nM, nK, numel(sel));
        mapa = containers.Map('KeyType', 'char', 'ValueType', 'double');
        s0 = max(3, o.TamMin);
        cand = {};
        comb = nchoosek(1:d, s0);
        for i = 1:size(comb, 1)
            if par_ok(Cabs, comb(i, :), o.MaxCorr), cand{end + 1} = comb(i, :); end %#ok<AGROW>
        end
        if isempty(cand), error('Explorador:sincombos', 'Ninguna combinacion cumple TamMin/MaxCorr.'); end
        beam = {};
        for s = s0:min(d, o.TamMax)
            if s > s0, cand = extender_haz(beam, d, Cabs, o.MaxCorr, mapa); end
            if isempty(cand), break; end
            sc = zeros(numel(cand), 1);
            for q = 1:numel(cand)
                r1 = etapa1_una(F, cand{q}, Clat, sel, KR, metodos, o);
                lista{end + 1} = cand{q}; %#ok<AGROW>
                E1{end + 1} = r1; %#ok<AGROW>
                mapa(clave_comb(cand{q})) = numel(lista);
                sc(q) = score_etapa1(r1, o.TamMinGrupoPct);
            end
            [~, ord] = sort(sc, 'descend');
            beam = cand(ord(1:min(o.Beam, numel(cand))));
            fprintf('   tamano %d: %d combinaciones evaluadas, mejor Gap %.3f (%.0f s)\n', s, numel(cand), max(sc), toc(t0));
        end
    end
    nS = numel(lista);
    nomCombo = strings(nS, 1);
    nMetC = zeros(nS, 1);
    SIL = NaN(nS, nM, nK);  SILN = NaN(nS, nM, nK);  SILMIN = NaN(nS, nM, nK);  TAM = NaN(nS, nM, nK);
    for i = 1:nS
        nomCombo(i) = string(strjoin(mets(lista{i}), ' + '));
        nMetC(i) = numel(lista{i});
        SIL(i, :, :) = E1{i}.sil;  SILN(i, :, :) = E1{i}.silN;  SILMIN(i, :, :) = E1{i}.silMin;  TAM(i, :, :) = E1{i}.tam;
    end
    Combinaciones = table((1:nS)', nMetC, nomCombo, 'VariableNames', {'Id', 'N_metricas', 'Combinacion'});
    fprintf('Etapa 1 lista: %d combinaciones evaluadas (busqueda %s).\n', nS, busq);
    [Ii, Mi, Ki] = ndgrid(1:nS, 1:nM, 1:nK);
    strM = string(metodos(Mi(:)));  strM = strM(:);
    Etapa1 = table(strM, Ii(:), nMetC(Ii(:)), KR(Ki(:))', SIL(:), SILN(:), SIL(:) - SILN(:), SILMIN(:), 100 * TAM(:), ...
        'VariableNames', {'Metodo', 'Id_combinacion', 'N_metricas', 'K', 'Silhouette', 'Silhouette_nulo', 'Gap', 'Silhouette_peor_grupo', 'Grupo_mas_chico_pct'});
    Etapa1 = sortrows(Etapa1, 'Gap', 'descend');

    % finalistas: por metodo, las combinaciones con mejor Gap entre los K que cumplen el piso de tamano
    GAP = SIL - SILN;
    GAP(100 * TAM < o.TamMinGrupoPct | ~isfinite(GAP)) = -Inf;
    score = max(GAP, [], 3);                                  % nS x nM
    fin = zeros(0, 2);
    for mi = 1:nM
        [sv, ord] = sort(score(:, mi), 'descend');
        ord = ord(sv > -Inf);
        ord = ord(1:min(o.NFinalistas, numel(ord)));
        fin = [fin; [ord(:), repmat(mi, numel(ord), 1)]]; %#ok<AGROW>
    end
    if isempty(fin), error('Explorador:sinfinalistas', 'Ninguna combinacion cumple el piso de tamano de grupo (TamMinGrupoPct).'); end

    % ------------------------------- ETAPA 2: evaluacion completa de los finalistas -------------------------------
    fprintf('Etapa 2: %d finalistas x %d K con todos los ensayos, %d nulos, %d remuestreos por raton...\n', size(fin, 1), nK, o.NNulo, o.NSub);
    filas = {};
    t0 = tic;
    for f = 1:size(fin, 1)
        i = fin(f, 1);  mi = fin(f, 2);
        c = lista{i};
        Fs = F(:, c);
        X = pca_scores(zscore_simple(Fs), o.VarianzaPCA);
        [sil, silMin, tamMin, IDX] = evaluar_rango(X, KR, metodos{mi}, 10);
        silN = zeros(o.NNulo, nK);
        for b = 1:o.NNulo
            Xb = pca_scores(zscore_simple(nulo_copula(Fs, Clat(c, c))), o.VarianzaPCA);
            silN(b, :) = evaluar_rango(Xb, KR, metodos{mi}, 3);
        end
        for q = 1:nK
            idx = IDX(:, q);
            gap = sil(q) - mean(silN(:, q));
            sd = std(silN(:, q));
            zg = NaN;
            if sd > 0, zg = gap / sd; end
            est = estab_raton(X, raton, idx, KR(q), metodos{mi}, o.NSub, o.FraccionRatones);
            ariC = NaN;  nmiC = NaN;
            if hayCascada
                ariC = ari(casc, idx);
                nmiC = nmi_score(casc, idx);
            end
            acept = est >= o.UmbralEstab && gap >= o.UmbralGap && silMin(q) >= o.UmbralSilGrupo && 100 * tamMin(q) >= o.TamMinGrupoPct;
            filas(end + 1, :) = {string(metodos{mi}), i, nMetC(i), nomCombo(i), KR(q), sil(q), mean(silN(:, q)), gap, zg, silMin(q), ...
                100 * tamMin(q), ch_index(X, idx), est, ariC, nmiC, acept}; %#ok<AGROW>
        end
        fprintf('   finalista %d/%d (%.0f s)\n', f, size(fin, 1), toc(t0));
    end
    Etapa2 = cell2table(filas, 'VariableNames', {'Metodo', 'Id_combinacion', 'N_metricas', 'Combinacion', 'K', 'Silhouette', 'Silhouette_nulo', ...
        'Gap', 'Z_gap', 'Silhouette_peor_grupo', 'Grupo_mas_chico_pct', 'Calinski_Harabasz', 'Estabilidad_ARI', 'ARI_Cascada', 'NMI_Cascada', 'Aceptable'});
    Etapa2 = sortrows(Etapa2, {'Aceptable', 'Gap'}, {'descend', 'descend'});
    nAc = sum(Etapa2.Aceptable);

    % resumen por K y frecuencia de metricas entre las filas aceptables
    kk = unique(Etapa2.K);
    rk = zeros(numel(kk), 5);
    for j = 1:numel(kk)
        m = Etapa2.K == kk(j);
        rk(j, :) = [kk(j), sum(m), sum(m & Etapa2.Aceptable), max(Etapa2.Gap(m)), max(Etapa2.Estabilidad_ARI(m))];
    end
    ResumenK = array2table(rk, 'VariableNames', {'K', 'Filas', 'Aceptables', 'Gap_maximo', 'Estabilidad_maxima'});
    fm = zeros(d, 2);
    for r = 1:height(Etapa2)
        c = lista{Etapa2.Id_combinacion(r)};
        fm(c, 1) = fm(c, 1) + 1;
        if Etapa2.Aceptable(r), fm(c, 2) = fm(c, 2) + 1; end
    end
    FrecuenciaMetricas = table(string(mets(:)), 100 * fm(:, 1) / height(Etapa2), 100 * fm(:, 2) / max(nAc, 1), ...
        'VariableNames', {'Metrica', 'Pct_en_filas_finalistas', 'Pct_en_filas_aceptables'});
    if nAc == 0, FrecuenciaMetricas.Pct_en_filas_aceptables(:) = NaN; end

    if o.Mostrar
        fprintf('\nFilas aceptables: %d de %d.\n', nAc, height(Etapa2));
        disp(ResumenK);
        top = Etapa2(1:min(10, height(Etapa2)), {'Metodo', 'K', 'N_metricas', 'Silhouette', 'Gap', 'Silhouette_peor_grupo', 'Grupo_mas_chico_pct', 'Estabilidad_ARI', 'ARI_Cascada', 'Aceptable'});
        disp(top);
        if nAc == 0
            fprintf('Ninguna fila cumple los umbrales: con estas metricas no hay grupos que sean a la vez separados, estables y no triviales.\n');
        end
    end

    % ------------------------------- ETAPA 3: detalle de las mejores filas -------------------------------
    if nAc > 0, base3 = Etapa2(Etapa2.Aceptable, :); else, base3 = Etapa2; end
    kb = unique(base3.K);
    mejores = zeros(numel(kb), 1);
    for j = 1:numel(kb)
        rr = find(base3.K == kb(j));
        [~, im] = max(base3.Gap(rr));
        mejores(j) = rr(im);
    end
    [~, ord] = sort(base3.Gap(mejores), 'descend');
    mejores = mejores(ord(1:min(o.NDetalle, numel(ord))));
    sel3 = base3(mejores, :);
    if nAc == 0, warning('Explorador:detalle', 'Ninguna fila es aceptable: el detalle usa las de mayor Gap de cada K, que NO pasan todos los umbrales.'); end

    Zall = zscore_simple(F);
    canon = ["Adquisicion", "Probe", "Reentrenamiento", "Reversal", "Probe reversal", "Plataforma visible"];
    fU = unique(fase);
    ordenFase = [canon(ismember(canon, fU)), setdiff(fU(:)', canon, 'stable')];
    Asig = T(:, intersect({'ID', 'Dataset', 'Cepa', 'Raton', 'Dia', 'Ensayo', 'Probe', 'Fase'}, [T.Properties.VariableNames, {'Fase'}], 'stable'));
    if hayCascada, Asig.Cascada = casc; end
    nD = height(sel3);
    Detalle = struct('Metodo', {}, 'Combinacion', {}, 'K', {}, 'Resumen', {}, 'Perfil_z', {}, 'Fase_en_grupo_pct', {}, 'Grupo_en_fase_pct', {}, ...
                     'Cruce_Cascada', {}, 'Cruce_Cascada_pct', {}, 'Representantes', {});
    IDXd = cell(nD, 1);
    for t = 1:nD
        c = lista{sel3.Id_combinacion(t)};
        met = char(sel3.Metodo(t));
        K = sel3.K(t);
        X = pca_scores(zscore_simple(F(:, c)), o.VarianzaPCA);
        idx = agrupar_simple(X, K, met, 20);
        K = max(idx);
        mu = accumarray(idx, double(T.Average_distance_to_goal), [K 1], @mean);        % G1 = grupo mas cerca de la plataforma
        [~, oo] = sort(mu);
        map = zeros(K, 1);  map(oo) = 1:K;
        idx = map(idx);
        IDXd{t} = idx;
        grupos = "G" + string((1:K)');
        Asig.(sprintf('Grupo_Det%d', t)) = grupos(idx);

        cnt = accumarray(idx, 1, [K 1]);
        PZ = zeros(K, d);
        for g = 1:K, PZ(g, :) = mean(Zall(idx == g, :), 1); end
        Perfil = [table(grupos, cnt, 100 * cnt / n, 'VariableNames', {'Grupo', 'N', 'Porcentaje'}), array2table(round(PZ, 2), 'VariableNames', mets)];

        nF = numel(ordenFase);
        CF = zeros(K, nF);
        for g = 1:K, for h = 1:nF, CF(g, h) = sum(idx == g & fase == ordenFase(h)); end, end
        vn = strrep(cellstr(ordenFase), ' ', '_');
        FaseEnGrupo = [table(grupos, 'VariableNames', {'Grupo'}), array2table(round(100 * CF ./ max(sum(CF, 2), 1), 1), 'VariableNames', vn)];
        GrupoEnFase = [table(grupos, 'VariableNames', {'Grupo'}), array2table(round(100 * CF ./ max(sum(CF, 1), 1), 1), 'VariableNames', vn)];

        CruceCasc = table();  CruceCascPct = table();
        if hayCascada
            eU = unique(casc);
            CC = zeros(K, numel(eU));
            for g = 1:K, for h = 1:numel(eU), CC(g, h) = sum(idx == g & casc == eU(h)); end, end
            ve = strrep(strrep(cellstr(eU), ' ', '_'), '-', '_');
            CruceCasc = [table(grupos, 'VariableNames', {'Grupo'}), array2table(CC, 'VariableNames', ve)];
            CruceCascPct = [table(grupos, 'VariableNames', {'Grupo'}), array2table(round(100 * CC ./ max(sum(CC, 2), 1), 1), 'VariableNames', ve)];
        end

        rows = {};
        for g = 1:K
            mem = find(idx == g);
            Cg = mean(X(mem, :), 1);
            dd = sqrt(sum((X(mem, :) - Cg) .^ 2, 2));
            [~, oi] = sort(dd);
            for q = 1:min(o.NTray, numel(oi))
                a = mem(oi(q));
                if ismember('ID', T.Properties.VariableNames), idt = string(T.ID(a)); else, idt = string(a); end
                if ismember('Ruta', T.Properties.VariableNames), ru = string(T.Ruta(a)); else, ru = ""; end
                rows(end + 1, :) = {grupos(g), idt, fase(a), dd(oi(q)), ru}; %#ok<AGROW>
            end
        end
        Rep = cell2table(rows, 'VariableNames', {'Grupo', 'ID', 'Fase', 'Distancia_al_centro', 'Ruta'});

        Detalle(t).Metodo = met;
        Detalle(t).Combinacion = char(sel3.Combinacion(t));
        Detalle(t).K = K;
        Detalle(t).Resumen = sel3(t, :);
        Detalle(t).Perfil_z = Perfil;
        Detalle(t).Fase_en_grupo_pct = FaseEnGrupo;
        Detalle(t).Grupo_en_fase_pct = GrupoEnFase;
        Detalle(t).Cruce_Cascada = CruceCasc;
        Detalle(t).Cruce_Cascada_pct = CruceCascPct;
        Detalle(t).Representantes = Rep;
    end

    ResumenCascada = table();
    if hayCascada
        [eu, ~, ge] = unique(casc);
        ResumenCascada = table(eu, accumarray(ge, 1), round(100 * accumarray(ge, 1) / n, 1), 'VariableNames', {'Estrategia', 'N', 'Porcentaje'});
    end

    % ------------------------------- salida -------------------------------
    Param = o;
    Param.Metricas = mets;
    R = struct('Tabla', T, 'Combinaciones', Combinaciones, 'Etapa1', Etapa1, 'Etapa2', Etapa2, 'FrecuenciaMetricas', FrecuenciaMetricas, ...
               'ResumenK', ResumenK, 'Detalle', Detalle, 'Asignacion', Asig, 'ResumenCascada', ResumenCascada, 'Parametros', Param, 'Carpeta', '', 'Reduccion', Reduccion, 'Busqueda', busq);

    base = char(o.NombreSalida);
    if isempty(base), base = ['Explorador_' datestr(now, 'yyyymmdd_HHMMSS')]; end %#ok<TNOW1,DATST>
    carpeta = char(o.CarpetaSalida);
    if isempty(carpeta), carpeta = fullfile(P.analisis, carpeta_dataset('PF'), base); end
    R.Carpeta = carpeta;
    if o.Guardar || o.Graficar
        if ~isfolder(carpeta), mkdir(carpeta); end
        fprintf('Resultados en: %s\n', carpeta);
    end

    if o.Graficar
        th = linspace(0, 2 * pi, 100);
        % fig 1: gap vs K
        f1 = figure('Name', 'Gap vs K', 'Color', 'w', 'Position', [80 80 900 520]);
        hold on; grid on;
        jit = (rand(height(Etapa2), 1) - 0.5) * 0.25;
        scatter(Etapa2.K + jit, Etapa2.Gap, 28, Etapa2.Estabilidad_ARI, 'filled', 'MarkerFaceAlpha', 0.35);
        ac = Etapa2.Aceptable;
        scatter(Etapa2.K(ac) + jit(ac), Etapa2.Gap(ac), 60, Etapa2.Estabilidad_ARI(ac), 'filled', 'MarkerEdgeColor', 'k');
        yline(o.UmbralGap, 'r--', 'UmbralGap');
        colormap(parula); cb = colorbar; cb.Label.String = 'Estabilidad (ARI)';
        xlabel('K'); ylabel('Gap de silhouette (real - nulo)'); xticks(KR);
        title(sprintf('Finalistas: cada punto es una combinacion con un K (borde negro = aceptable; %d de %d)', nAc, height(Etapa2)), 'FontSize', 10);
        if o.Guardar, saveas(f1, fullfile(carpeta, [base '_fig1_gap_vs_K.png'])); end

        % fig 2: frecuencia de metricas
        f2 = figure('Name', 'Frecuencia de metricas', 'Color', 'w', 'Position', [100 100 1000 520]);
        bar([FrecuenciaMetricas.Pct_en_filas_finalistas, FrecuenciaMetricas.Pct_en_filas_aceptables]);
        set(gca, 'XTick', 1:d, 'XTickLabel', strrep(mets, '_', ' '), 'XTickLabelRotation', 40, 'TickLabelInterpreter', 'none');
        ylabel('% de filas que incluyen la metrica'); grid on;
        legend({'finalistas', 'aceptables'}, 'Location', 'best');
        title('Que metricas aparecen en las combinaciones que mejor separan');
        if o.Guardar, saveas(f2, fullfile(carpeta, [base '_fig2_frecuencia_metricas.png'])); end

        % figs de detalle
        for t = 1:nD
            Dt = Detalle(t);  K = Dt.K;
            f3 = figure('Name', sprintf('Detalle %d', t), 'Color', 'w', 'Position', [30 30 1700 520]);
            tl = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
            rs = Dt.Resumen;
            title(tl, sprintf('Detalle %d: %s, K=%d, silhouette %.2f, gap %.2f, estabilidad %.2f, ARI Cascada %.2f\n%s', t, Dt.Metodo, K, rs.Silhouette, rs.Gap, ...
                rs.Estabilidad_ARI, rs.ARI_Cascada, Dt.Combinacion), 'FontSize', 9, 'Interpreter', 'none');
            nexttile(tl);
            PZm = table2array(Dt.Perfil_z(:, 4:end));
            imagesc(PZm); colormap(gca, redblue_simple()); caxis([-2 2]); colorbar;
            set(gca, 'XTick', 1:d, 'XTickLabel', strrep(mets, '_', ' '), 'XTickLabelRotation', 60, 'YTick', 1:K, 'YTickLabel', cellstr(Dt.Perfil_z.Grupo), 'TickLabelInterpreter', 'none');
            title('Perfil: z medio de las 12 metricas (todas, no solo las usadas)', 'FontSize', 9);
            nexttile(tl);
            Fg = table2array(Dt.Fase_en_grupo_pct(:, 2:end));
            bar(Fg, 'stacked');
            set(gca, 'XTick', 1:K, 'XTickLabel', cellstr(Dt.Fase_en_grupo_pct.Grupo));
            ylabel('% de los ensayos del grupo'); ylim([0 100]);
            legend(strrep(cellstr(ordenFase), '_', ' '), 'Location', 'eastoutside', 'FontSize', 7);
            title('Fase del experimento dentro de cada grupo', 'FontSize', 9);
            nexttile(tl);
            if hayCascada
                Cp = table2array(Dt.Cruce_Cascada_pct(:, 2:end));
                imagesc(Cp); colormap(gca, flipud(gray)); colorbar; caxis([0 100]);
                en = Dt.Cruce_Cascada_pct.Properties.VariableNames(2:end);
                set(gca, 'XTick', 1:numel(en), 'XTickLabel', strrep(en, '_', ' '), 'XTickLabelRotation', 50, 'YTick', 1:K, 'YTickLabel', cellstr(Dt.Cruce_Cascada_pct.Grupo), 'TickLabelInterpreter', 'none');
                for g = 1:K, for h = 1:numel(en), if Cp(g, h) >= 5, text(h, g, sprintf('%.0f', Cp(g, h)), 'HorizontalAlignment', 'center', 'FontSize', 7, 'Color', ternario(Cp(g, h) > 55, 'w', 'k')); end, end, end
                title('% de cada grupo por estrategia de la Cascada', 'FontSize', 9);
            else
                axis off; text(0.1, 0.5, 'Sin comparacion con la Cascada');
            end
            if o.Guardar, saveas(f3, fullfile(carpeta, sprintf('%s_fig3_detalle%d.png', base, t))); end

            cols_g = lines(K);
            Rep = Dt.Representantes;
            nT = o.NTray;
            f4 = figure('Name', sprintf('Trayectorias detalle %d', t), 'Color', 'w', 'Position', [30 30 min(1800, 160 * nT) min(1000, 150 * K + 40)]);
            tlo = tiledlayout(K, nT, 'TileSpacing', 'compact', 'Padding', 'compact');
            title(tlo, sprintf('Detalle %d: trayectorias mas cercanas al centro de cada grupo (se indica la fase)', t), 'FontSize', 10);
            for g = 1:K
                selr = Rep(Rep.Grupo == "G" + string(g), :);
                for q = 1:nT
                    nexttile(tlo);
                    hold on; axis equal off;
                    plot(cos(th), sin(th), 'k-');
                    if q <= height(selr)
                        try
                            D = PF_estandarizar_arena(char(selr.Ruta(q)));
                            Rr = D.A.maze_diam / 2;
                            plot(D.A.goal(1) / Rr + (D.A.goal_diam / 2 / Rr) * cos(th), D.A.goal(2) / Rr + (D.A.goal_diam / 2 / Rr) * sin(th), 'r-', 'LineWidth', 1.5);
                            plot(D.X / Rr, D.Y / Rr, '-', 'Color', cols_g(g, :), 'LineWidth', 1);
                            plot(D.X(1) / Rr, D.Y(1) / Rr, 'go', 'MarkerFaceColor', 'g', 'MarkerSize', 4);
                            title(sprintf('%s | %s', char(selr.ID(q)), char(selr.Fase(q))), 'FontSize', 5, 'Interpreter', 'none');
                        catch
                            title('(archivo no disponible)', 'FontSize', 6);
                        end
                    end
                end
            end
            if o.Guardar, saveas(f4, fullfile(carpeta, sprintf('%s_fig4_trayectorias%d.png', base, t))); end
        end
    end

    if o.Guardar
        archivoMat = fullfile(carpeta, [base '.mat']);
        save(archivoMat, 'R');
        fprintf('Guardado: %s\n', archivoMat);
        if o.Excel
            try
                archivoXls = fullfile(carpeta, [base '.xlsx']);
                writetable(Etapa2, archivoXls, 'Sheet', 'Etapa2');
                writetable(FrecuenciaMetricas, archivoXls, 'Sheet', 'Frecuencia_metricas');
                writetable(ResumenK, archivoXls, 'Sheet', 'Resumen_K');
                writetable(Asig, archivoXls, 'Sheet', 'Asignacion');
                if hayCascada, writetable(ResumenCascada, archivoXls, 'Sheet', 'Resumen_Cascada'); end
                for t = 1:nD
                    writetable(Detalle(t).Perfil_z, archivoXls, 'Sheet', sprintf('D%d_Perfil_z', t));
                    writetable(Detalle(t).Fase_en_grupo_pct, archivoXls, 'Sheet', sprintf('D%d_Fase_en_grupo', t));
                    writetable(Detalle(t).Grupo_en_fase_pct, archivoXls, 'Sheet', sprintf('D%d_Grupo_en_fase', t));
                    if hayCascada, writetable(Detalle(t).Cruce_Cascada, archivoXls, 'Sheet', sprintf('D%d_Cascada', t)); end
                    writetable(Detalle(t).Representantes, archivoXls, 'Sheet', sprintf('D%d_Representantes', t));
                end
                if o.Reducir, writetable(Reduccion.Grupos, archivoXls, 'Sheet', 'Reduccion_grupos'); end
                writetable(Combinaciones, archivoXls, 'Sheet', 'Combinaciones');
                writetable(Etapa1(1:min(5000, height(Etapa1)), :), archivoXls, 'Sheet', 'Etapa1_top5000');
                fprintf('Guardado: %s\n', archivoXls);
            catch ME
                warning('Explorador:excel', 'No se pudo escribir el .xlsx (%s). El .mat si se guardo.', ME.message);
            end
        end
    end
end

% =====================================================================================================================
function F = preparar_features(T, mets, logColas)
% Mismos pasos que el Agrupador, SIN el z-score: comparables entre arenas, log1p a IPE y Distance_covered, recorte de percentiles 1 y 99.
    n = height(T);  d = numel(mets);
    F = zeros(n, d);
    Rad = double(T.Arena_radio_cm);
    Dur = double(T.Duracion_s);
    for j = 1:d
        v = double(T.(mets{j}));
        switch mets{j}
            case {'Distance_covered', 'Distance_to_swim_path_centroid', 'Average_distance_to_goal', 'Average_distance_to_centre_of_maze'}
                v = v ./ Rad;
            case 'IPE'
                v = v ./ (Rad .* Dur);
            case 'Percent_of_maze_traversed'
                v = v / 100;
            case 'Quadrants_visited'
                v = v / 4;
            case 'Average_heading_error'
                v = v / 180;
            case {'Percent_in_angular_corridor', 'Percent_in_annulus_zone', 'Percent_in_smaller_thigmotaxis_zone', 'Percent_in_full_thigmotaxis_zone'}
                % fracciones 0-1: ya son comparables
            otherwise
                % metrica que no es de PF: log1p si no tiene negativos y es muy asimetrica (los centinela se avisan y el recorte los neutraliza)
                fin = v(isfinite(v));
                if any(fin >= 1e5), fprintf('Aviso: %s tiene %d valores centinela (>= 1e5); quedan recortados.\n', mets{j}, sum(fin >= 1e5)); end
                if ~isempty(fin) && all(fin >= 0) && asimetria(fin) > 1, v = log1p(v); end
        end
        if logColas && ismember(mets{j}, {'IPE', 'Distance_covered'}), v = log1p(max(v, 0)); end
        F(:, j) = v;
    end
    ok = all(isfinite(F), 2);
    lim = prctile(F(ok, :), [1 99], 1);
    F = min(max(F, lim(1, :)), lim(2, :));
end

function sk = asimetria(v)
% coeficiente de asimetria (momento estandarizado de orden 3)
    v = v(:);
    s = std(v, 1);
    if s == 0, sk = 0; else, sk = mean((v - mean(v)) .^ 3) / s ^ 3; end
end

function r = etapa1_una(F, c, Clat, sel, KR, metodos, o)
% Etapa 1 para UNA combinacion: silhouette, silhouette del nulo, del peor grupo y tamano del grupo mas chico, por metodo y K.
    nM = numel(metodos);  nK = numel(KR);
    Fs = F(:, c);
    X = pca_scores(zscore_simple(Fs), o.VarianzaPCA);
    Xs = X(sel, :);
    Xn = cell(o.NNuloRapido, 1);
    for b = 1:o.NNuloRapido
        Xb = pca_scores(zscore_simple(nulo_copula(Fs, Clat(c, c))), o.VarianzaPCA);
        Xn{b} = Xb(sel, :);
    end
    r.sil = NaN(nM, nK);  r.silN = NaN(nM, nK);  r.silMin = NaN(nM, nK);  r.tam = NaN(nM, nK);
    for mi = 1:nM
        [sil, silMin, tamMin] = evaluar_rango(Xs, KR, metodos{mi}, 3);
        silN = zeros(o.NNuloRapido, nK);
        for b = 1:o.NNuloRapido
            silN(b, :) = evaluar_rango(Xn{b}, KR, metodos{mi}, 3);
        end
        r.sil(mi, :) = sil;  r.silN(mi, :) = mean(silN, 1);  r.silMin(mi, :) = silMin;  r.tam(mi, :) = tamMin;
    end
end

function s = score_etapa1(r, piso)
% Mejor Gap de una combinacion entre los K y metodos cuyo grupo mas chico cumple el piso (-Inf si ninguno).
    g = r.sil - r.silN;
    g(100 * r.tam < piso | ~isfinite(g)) = -Inf;
    s = max(g(:));
end

function cand = extender_haz(beam, d, Cabs, maxCorr, mapa)
% Candidatas del siguiente tamano: cada combinacion del haz mas UNA metrica, sin repetir las ya evaluadas.
    cand = {};
    vistos = containers.Map('KeyType', 'char', 'ValueType', 'logical');
    for b = 1:numel(beam)
        for j = 1:d
            if ~ismember(j, beam{b})
                nu = sort([beam{b}, j]);
                k = clave_comb(nu);
                if ~isKey(mapa, k) && ~isKey(vistos, k) && par_ok(Cabs, nu, maxCorr)
                    cand{end + 1} = nu; %#ok<AGROW>
                    vistos(k) = true;
                end
            end
        end
    end
end

function k = clave_comb(c)
    k = sprintf('%d,', c);
end

function ok = par_ok(Cabs, c, maxCorr)
% true si ningun par de metricas de la combinacion tiene |r| > maxCorr
    sc = Cabs(c, c);
    sc(1:size(sc, 1) + 1:end) = 0;
    ok = max(sc(:)) <= maxCorr;
end

function Z = zscore_simple(A)
% z-score por columna (columnas constantes quedan en 0).
    s = std(A, 0, 1);
    s(s == 0) = 1;
    Z = (A - mean(A, 1)) ./ s;
end

function X = pca_scores(Z, varFrac)
% Puntajes de los primeros componentes que explican varFrac de la varianza (al menos 2).
    Zc = Z - mean(Z, 1);
    [~, S, V] = svd(Zc, 'econ');
    ex = diag(S) .^ 2 / sum(diag(S) .^ 2);
    k = find(cumsum(ex) >= varFrac - 1e-12, 1);
    if isempty(k), k = numel(ex); end
    k = max(k, min(2, numel(ex)));
    X = Zc * V(:, 1:k);
end

function Fn = nulo_copula(F, Cl)
% Datos sin grupos: cada columna toma valores de SU PROPIA distribucion (valores discretos y colas incluidos) y la dependencia entre columnas
% es la de la correlacion latente Cl (copula gaussiana, calibrada para reproducir la correlacion de rangos real). Sin estructura adicional.
    [n, d] = size(F);
    L = chol(Cl + 1e-9 * eye(d), 'lower');
    Zn = randn(n, d) * L';
    U = 0.5 * erfc(-Zn / sqrt(2));
    S = sort(F, 1);
    ix = min(max(ceil(U * n), 1), n);
    Fn = zeros(n, d);
    for j = 1:d, Fn(:, j) = S(ix(:, j), j); end
end

function Cl = calibrar_copula(F)
% Correlacion latente Cl tal que, al pasar normales correlacionadas por las distribuciones reales de cada metrica, la correlacion de RANGOS
% del resultado sea la de los datos reales. Hace falta porque los valores discretos (Quadrants_visited, conteos) atenuan la correlacion.
% Se calibra con todas las metricas; el sub-bloque de una combinacion es la correlacion latente de esa combinacion.
    [n, d] = size(F);
    rk = rangos_medios(F);
    Rref = corrcoef(rk);
    Cl = corrcoef(sqrt(2) * erfinv(2 * (rk - 0.5) / n - 1));
    m = 20000;
    Zb = randn(m, d);
    S = sort(F, 1);
    for it = 1:6
        L = chol(Cl, 'lower');
        U = 0.5 * erfc(-(Zb * L') / sqrt(2));
        ix = min(max(ceil(U * n), 1), n);
        Fn = zeros(m, d);
        for j = 1:d, Fn(:, j) = S(ix(:, j), j); end
        Cl = Cl + (Rref - corrcoef(rangos_medios(Fn)));
        [V, W] = eig((Cl + Cl') / 2);
        Cl = V * diag(max(diag(W), 1e-6)) * V';
        sd = sqrt(diag(Cl));
        Cl = Cl ./ (sd * sd');
    end
end

function r = rangos_medios(A)
% Rangos por columna; los empates reciben el rango medio (no depende del orden arbitrario de los empatados).
    [n, d] = size(A);
    r = zeros(n, d);
    for j = 1:d
        [v, o] = sort(A(:, j));
        id = cumsum([true; diff(v) ~= 0]);
        i1 = accumarray(id, (1:n)', [], @min);
        i2 = accumarray(id, (1:n)', [], @max);
        rj = zeros(n, 1);
        rj(o) = (i1(id) + i2(id)) / 2;
        r(:, j) = rj;
    end
end

function [sil, silMin, tamMin, IDX] = evaluar_rango(X, KR, metodo, nrep)
% Para cada K: silhouette (Euclidiana), silhouette medio del peor grupo y fraccion del grupo mas chico.
    n = size(X, 1);  nK = numel(KR);
    sil = NaN(1, nK);  silMin = NaN(1, nK);  tamMin = NaN(1, nK);  IDX = zeros(n, nK);
    if strcmp(metodo, 'ward'), Zl = linkage(X, 'ward'); end
    for q = 1:nK
        k = KR(q);
        if strcmp(metodo, 'ward')
            idx = cluster(Zl, 'maxclust', k);
        else
            idx = kmeans(X, k, 'Replicates', nrep, 'MaxIter', 300, 'EmptyAction', 'singleton');
        end
        idx = idx(:);
        IDX(:, q) = idx;
        g = unique(idx);
        if numel(g) < 2, continue; end
        s = silhouette(X, idx, 'Euclidean');
        sil(q) = mean(s);
        mg = zeros(numel(g), 1);  cn = zeros(numel(g), 1);
        for u = 1:numel(g)
            mg(u) = mean(s(idx == g(u)));
            cn(u) = sum(idx == g(u));
        end
        silMin(q) = min(mg);
        tamMin(q) = min(cn) / n;
    end
end

function idx = agrupar_simple(X, k, metodo, nrep)
    if strcmp(metodo, 'ward')
        idx = cluster(linkage(X, 'ward'), 'maxclust', k);
    else
        idx = kmeans(X, k, 'Replicates', nrep, 'MaxIter', 500, 'EmptyAction', 'singleton');
    end
    idx = idx(:);
end

function s = estab_raton(X, raton, idxFull, k, metodo, nsub, frac)
% Estabilidad: se quita una fraccion de los RATONES (todos sus ensayos), se reagrupa y se compara (ARI) con el agrupamiento completo
% en los ensayos que quedan. Los ensayos de un mismo raton no son independientes, por eso se quitan juntos.
    [~, ~, gi] = unique(raton);
    nm = max(gi);
    m = min(nm - 1, max(2, round(frac * nm)));
    a = zeros(nsub, 1);
    for i = 1:nsub
        keep = randperm(nm, m);
        rows = ismember(gi, keep);
        isub = agrupar_simple(X(rows, :), k, metodo, 5);
        a(i) = ari(idxFull(rows), isub);
    end
    s = mean(a);
end

function CH = ch_index(X, idx)
% Calinski-Harabasz (mayor = mejor), calculado a mano.
    g = unique(idx);  k = numel(g);  n = size(X, 1);
    if k < 2, CH = NaN; return; end
    mu = mean(X, 1);  B = 0;  W = 0;
    for j = 1:k
        m = idx == g(j);
        Xj = X(m, :);
        cj = mean(Xj, 1);
        W = W + sum(sum((Xj - cj) .^ 2, 2));
        B = B + sum(m) * sum((cj - mu) .^ 2);
    end
    CH = (B / (k - 1)) / (W / (n - k));
end

function r = ari(a, b)
% Indice de Rand ajustado entre dos particiones (1 = identicas, ~0 = azar).
    [~, ~, ia] = unique(a);
    [~, ~, ib] = unique(b);
    C = accumarray([ia(:) ib(:)], 1);
    n = sum(C(:));
    c2 = @(x) x .* (x - 1) / 2;
    sumC = sum(c2(C(:)));
    sa = sum(c2(sum(C, 2)));
    sb = sum(c2(sum(C, 1)));
    esp = sa * sb / c2(n);
    mx = (sa + sb) / 2;
    if mx == esp, r = 1; else, r = (sumC - esp) / (mx - esp); end
end

function v = nmi_score(a, b)
% Informacion mutua normalizada (0 a 1, normalizacion por la media aritmetica de las entropias).
    [~, ~, ia] = unique(a);
    [~, ~, ib] = unique(b);
    C = accumarray([ia(:) ib(:)], 1);
    n = sum(C(:));
    Pj = C / n;
    pa = sum(Pj, 2);
    pb = sum(Pj, 1);
    Pe = pa * pb;
    nz = Pj > 0;
    mi = sum(Pj(nz) .* log(Pj(nz) ./ Pe(nz)));
    ha = -sum(pa(pa > 0) .* log(pa(pa > 0)));
    hb = -sum(pb(pb > 0) .* log(pb(pb > 0)));
    if ha + hb == 0, v = 1; else, v = 2 * mi / (ha + hb); end
end

function t = ternario(cond, a, b)
    if cond, t = a; else, t = b; end
end

function cm = redblue_simple()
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
        error('Explorador:sintabla', 'No hay tablas .mat en "%s". Corre primero Tabulador_Metricas_Trayectorias_v2 o pasa la ruta de un .xlsx.', carpeta);
    end
    [~, i] = max([L.datenum]);
    ruta = fullfile(L(i).folder, L(i).name);
    fprintf('Usando la tabla mas reciente: %s\n', ruta);
end

function P = rutas_proyecto(raiz)
% Deduce las rutas del proyecto a partir de la ubicacion de este archivo (Proyecto/CODE/analysis) y agrega al path CODE/extracted_metrics.
    if nargin < 1 || isempty(raiz)
        aqui = fileparts(mfilename('fullpath'));          % .../CODE/analysis
        raiz = fileparts(fileparts(aqui));                % .../Proyecto
    end
    raiz = char(raiz);
    P.root       = raiz;
    P.code       = fullfile(raiz, 'CODE');
    P.resultados = fullfile(raiz, 'RESULTADOS');
    P.analisis   = fullfile(P.resultados, ['An' char(225) 'lisis_M' char(233) 'tricas_PF']);   % Analisis_Metricas_PF
    P.all        = fullfile(P.analisis, 'ALL_RESULTADOS');
    if isfolder(P.code)
        d = dir(P.code);
        d = d([d.isdir]);
        hit = find(strcmpi({d.name}, 'extracted_metrics'), 1);
        if ~isempty(hit), addpath(genpath(fullfile(P.code, d(hit).name))); end   % incluye subcarpetas
    end
end
