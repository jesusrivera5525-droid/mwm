function [Tabla, Errores] = Tabulador_Metricas_Trayectorias_v3(entrada, varargin)
%TABULADOR_METRICAS_TRAYECTORIAS_V3  Aplica las 12 metricas de Pathfinder a una o varias trayectorias y arma una tabla.
%
%   NOTA: en MATLAB un nombre de funcion no admite acentos, por eso es "Metricas" y no "Métricas".
%
%   UBICACION Y RUTAS (se detectan solas a partir de donde esta este archivo)
%     Este archivo vive en  Proyecto/CODE/analysis/.  De ahi se deducen:
%       metricas:   Proyecto/CODE/extracted_metrics   (se agrega al path automaticamente)
%       datos:      Proyecto/DATA/ALL_ADAPTED_RAW_DATA/WT|OTHER   (el nombre sale de CODE/common/standard_schema.m)
%       resultados: Proyecto/RESULTADOS/Analisis_Metricas_PF/{Pathfinder, Rtrack, ALL_RESULTADOS}
%     (las carpetas con acento se crean con acento: Análisis_Métricas_PF)
%
%   USO
%     T = Tabulador_Metricas_Trayectorias_v3()                          TODAS las trayectorias de DATA/ALL_ADAPTED_RAW_DATA/WT
%     T = Tabulador_Metricas_Trayectorias_v3('WT')                      igual ('OTHER' = otras cepas; 'TODO' = WT + OTHER)
%     T = Tabulador_Metricas_Trayectorias_v3('PF-B6-211-01-01')         UNA trayectoria: basta el id (la busca en ALL_ADAPTED_RAW_DATA)
%     T = Tabulador_Metricas_Trayectorias_v3('D:\otra\carpeta')         cualquier carpeta con .mat (busca en subcarpetas)
%     T = Tabulador_Metricas_Trayectorias_v3('WT', 'Dataset', 'PF')     solo los ids que empiezan con PF
%     T = Tabulador_Metricas_Trayectorias_v3('PF-B6-211-01-01', 'Guardar', true)   una sola trayectoria, guardando
%
%   DONDE GUARDA (cuando guarda: carpeta/'TODO'/'WT'/'OTHER' por defecto, una trayectoria solo con 'Guardar', true)
%     - La tabla de cada dataset presente (.mat y .xlsx) en  RESULTADOS/Análisis_Métricas_PF/<Pathfinder|Rtrack|RODA>/
%     - Una COPIA con todo lo analizado en esa corrida en  RESULTADOS/Análisis_Métricas_PF/ALL_RESULTADOS/
%     Los nombres llevan fecha y hora: Tabla_Metricas_<Dataset>_AAAAMMDD_HHMMSS (y ..._ALL_...). Nunca se sobrescribe nada.
%     Si das 'CarpetaSalida', todo va a esa sola carpeta (sin separar por dataset).
%
%   OPCIONES (pares nombre-valor)
%     'Dataset'       ''  (todos) | 'PF' | 'RT' | 'RD' | {'PF','RT'}   filtra por el codigo del id (RD = RODA)
%     'Recursivo'     true      busca .mat tambien en subcarpetas (necesario para DATASET_ADAPTED_RAW_DATA)
%     'Perfil'        'auto'    'auto' | 'PF' | 'RT' | 'RD' | 'GEN'  (se pasa a PF_estandarizar_arena; 'auto' usa el prefijo del id;
%                               un dataset sin perfil propio, p. ej. VC o CD, usa GEN = la alberca y la plataforma de su archivo)
%     'Guardar'       []        [] = automatico (guarda si la entrada es carpeta); true | false para forzar
%     'CarpetaSalida' ''        vacio = carpetas del proyecto (ver arriba); si das una ruta, todo se guarda alli
%     'RaizProyecto'  ''        vacio = se deduce de la ubicacion de este archivo; o la ruta de la carpeta Proyecto
%     'NombreSalida'  ''        prefijo de los archivos (por defecto Tabla_Metricas; entonces se agrega fecha y hora)
%     'Familias'      'TODAS'   'TODAS' | 'PF' | 'RODA'  (ver arriba)
%     'ExtrasRODA'    true      incluye las 2 metricas extra de RODA (RODA_Efficiency, RODA_Min_distance_to_platform)
%     'Segmentos'     false     true = tambien la tabla de tramos de RODA
%     'LongitudSegmento' 2.5    longitud de cada tramo en RADIOS de alberca (RODA: 250-300 cm en radio 100 = 2.5-3; en PF = 125 cm)
%     'TraslapeSegmento' 0.7    traslape entre tramos consecutivos (RODA: 0.7 o 0.9)
%     'MinSegmentos'  2         2 = como RODA: ensayos mas cortos que un tramo no se segmentan
%     'Excel'         true      ademas del .mat escribe un .xlsx (hojas: Metricas, Errores, Diccionario y, si hay, Segmentos)
%     'Verbose'       true      avisos de avance en la ventana de comandos
%
%   FAMILIAS DE METRICAS (opcion 'Familias')
%     'TODAS' (defecto) = las 12 de Pathfinder + las de RODA (20 registradas + 2 extras, prefijo RODA_)
%     'PF' = solo Pathfinder          'RODA' = solo RODA
%     Las metricas de RODA salen de RODA_metricas_trayectoria (usa las funciones RODA_* originales, sin modificar, con las
%     constantes de la arena de cada ensayo). Si una metrica de RODA falla, queda NaN y se anota en Errores con Etapa 'RODA:<simbolo>';
%     eso NO cambia el Estado del ensayo (el Estado solo habla de las metricas de Pathfinder y de la lectura).
%     RODA recorta los puntos finales que estan sobre la plataforma: la columna RODA_N_puntos dice cuantos puntos quedaron.
%   TRAMOS DE RODA (opcion 'Segmentos', false por defecto)
%     true = ademas corta cada ensayo en tramos de longitud constante y mide en cada tramo las 8 metricas de clustering de RODA.
%     Sale una SEGUNDA tabla (Segmentos, una fila por tramo) en la variable Segmentos del .mat y la hoja Segmentos del .xlsx.
%     Los ensayos mas cortos que un tramo no se segmentan (igual que RODA). Ver LongitudSegmento, TraslapeSegmento, MinSegmentos.
%
%   QUE HACE, PASO POR PASO
%     1) Junta los .mat (uno o muchos). Ignora los archivos de resultados Tabla_Metricas_* y Agrupacion_*.
%        Si un mismo id aparece dos veces (p.ej. en ALL_ADAPTED_RAW_DATA y en DATASET_ADAPTED_RAW_DATA) se usa solo la primera.
%     2) Por cada archivo: lo lee UNA vez con PF_estandarizar_arena (lo deja en cm, centro en (0,0)) y le pasa ese
%        mismo ensayo estandarizado a cada una de las 12 funciones PF_*. Las funciones PF_* NO se modificaron.
%     3) Separa el id (DATASET-CEPA-RATON-DIA-ENSAYO) en columnas y agrega columnas de contexto (arena, duracion...).
%     4) Si un archivo o una metrica falla, NO se detiene: deja NaN, lo anota en la tabla Errores y sigue.
%
%   DEVUELVE
%     Tabla    una fila por trayectoria. Columnas de contexto:
%                ID, Dataset, Cepa, Grupo_WT_OTHER (B6 -> WT, otra cepa -> OTHER), Raton, Dia, Ensayo, Probe (0/1, NaN si no hay),
%                Fase (fase del experimento segun dataset y dia: Adquisicion, Probe, Reversal...; sale de common/fase_experimento_v2; sirve para filtrar),
%                Perfil_arena (PF/RT/RD/GEN usada), Arena_radio_cm, Duracion_s, N_puntos, Dist_inicio_meta_cm, Escala, Estado
%              seguidas de las 12 metricas (nombres de la columna_en_la_tabla del CSV de metadatos) y al final Ruta.
%     Errores  tabla con ID, Etapa y Mensaje de todo lo que fallo (vacia si todo salio bien).
%   Cada .mat guardado trae las variables Tabla, Errores e Info; cada .xlsx, las hojas Metricas, Errores y Diccionario.
%
%   REQUIERE  PF_estandarizar_arena, RT_estandarizar_arena, RD_estandarizar_arena, GEN_estandarizar_arena y las 12 funciones PF_* en el path de MATLAB
%             (extracted_metrics), y common/fase_experimento_v2 (se agrega solo).

    % ------------------------------- opciones -------------------------------
    if nargin < 1, entrada = ''; end
    p = inputParser;
    p.FunctionName = 'Tabulador_Metricas_Trayectorias_v3';
    addParameter(p, 'Perfil', 'auto');
    addParameter(p, 'Recursivo', true);
    addParameter(p, 'Dataset', {});
    addParameter(p, 'Guardar', []);
    addParameter(p, 'CarpetaSalida', '');
    addParameter(p, 'NombreSalida', '');
    addParameter(p, 'Excel', true);
    addParameter(p, 'Verbose', true);
    addParameter(p, 'RaizProyecto', '');
    addParameter(p, 'Familias', 'TODAS');
    addParameter(p, 'ExtrasRODA', true);
    addParameter(p, 'Segmentos', false);
    addParameter(p, 'LongitudSegmento', 2.5);
    addParameter(p, 'TraslapeSegmento', 0.7);
    addParameter(p, 'MinSegmentos', 2);
    parse(p, varargin{:});
    o = p.Results;
    o.Perfil = char(o.Perfil);
    P = rutas_proyecto(o.RaizProyecto);               % rutas del proyecto + agrega CODE/extracted_metrics al path
    filtroDS = upper(cellstr(string(o.Dataset)));
    filtroDS = filtroDS(~cellfun(@isempty, filtroDS));

    % ------------------------ registro de las 12 metricas ------------------------
    % columna | funcion | unidad | familia (G geometrica, D direccional/cinematica, H hibrida) | que mide
    REG = { ...
        'IPE',                                  'PF_ipe',                   'cm*s',        'H', 'Error respecto al nado ideal a la misma velocidad media (0 = ideal)'; ...
        'Average_heading_error',                'PF_error_rumbo_promedio',  'grados',      'D', 'Angulo medio entre el ultimo paso y la direccion a la plataforma (0-180)'; ...
        'Distance_to_swim_path_centroid',       'PF_dist_centroide',        'cm',          'G', 'Dispersion: distancia media al centroide de la trayectoria'; ...
        'Average_distance_to_goal',             'PF_dist_media_meta',       'cm',          'G', 'Distancia media a la plataforma'; ...
        'Distance_covered',                     'PF_distancia_recorrida',   'cm',          'D', 'Longitud total del recorrido'; ...
        'Percent_in_angular_corridor',          'PF_pct_corredor',          'fraccion 0-1','D', 'Fraccion de puntos dentro del corredor angular inicio->plataforma'; ...
        'Percent_in_annulus_zone',              'PF_pct_anillo',            'fraccion 0-1','G', 'Fraccion de puntos en el anillo a la distancia centro-plataforma'; ...
        'Quadrants_visited',                    'PF_cuadrantes_visitados',  'entero 0-4',  'G', 'Cuadrantes (desde el centro) con al menos un punto'; ...
        'Percent_of_maze_traversed',            'PF_pct_alberca_recorrida', 'celdas 0-100','G', 'Celdas unicas visitadas de una rejilla 11x11'; ...
        'Average_distance_to_centre_of_maze',   'PF_dist_media_centro',     'cm',          'G', 'Distancia media al centro de la alberca'; ...
        'Percent_in_smaller_thigmotaxis_zone',  'PF_pct_thigmo_chica',      'fraccion 0-1','G', 'Fraccion de puntos en la zona de pared chica (mitad del ancho)'; ...
        'Percent_in_full_thigmotaxis_zone',     'PF_pct_thigmo_completa',   'fraccion 0-1','G', 'Fraccion de puntos en la zona de pared completa'};
    fam = upper(char(o.Familias));
    if ~ismember(fam, {'PF', 'RODA', 'TODAS'}), error('Tabulador:familias', '''Familias'' debe ser ''TODAS'', ''PF'' o ''RODA''.'); end
    usarPF   = ismember(fam, {'PF', 'TODAS'});
    usarRODA = ismember(fam, {'RODA', 'TODAS'});
    necesitaRODA = usarRODA || logical(o.Segmentos);
    if ~usarPF, REG = REG(1:0, :); end
    nM = size(REG, 1);

    faltan = {};
    for m = 1:nM
        if exist(REG{m, 2}, 'file') ~= 2, faltan{end+1} = REG{m, 2}; end %#ok<AGROW>
    end
    nombresNecesarios = {'PF_estandarizar_arena', 'RT_estandarizar_arena', 'RD_estandarizar_arena', 'GEN_estandarizar_arena', 'fase_experimento_v2'};
    if necesitaRODA
        nombresNecesarios = [nombresNecesarios, {'RODA_registro_metricas', 'RODA_metricas_trayectoria', 'RODA_segmentos_trayectoria', ...
                                                 'RODA_config_proyecto', 'RODA_todas_las_metricas', 'RODA_metricas_segmentos'}];
    end
    for nombreF = nombresNecesarios
        if exist(nombreF{1}, 'file') ~= 2, faltan{end+1} = nombreF{1}; end %#ok<AGROW>
    end
    if ~isempty(faltan)
        error('Tabulador:funciones', 'No encuentro en el path: %s. Revisa que esten dentro de CODE/extracted_metrics (en sus subcarpetas).', strjoin(faltan, ', '));
    end
    % metricas de RODA que entran a la tabla (keepR = columnas de RODA_registro_metricas que se conservan)
    REGR = cell(0, 6);
    keepR = [];
    if usarRODA
        REGR = RODA_registro_metricas();
        keepR = 1:size(REGR, 1);
        if ~o.ExtrasRODA, keepR = find(~strcmp(REGR(:, 4), 'Extra RODA'))'; end
        REGR = REGR(keepR, :);
    end
    nR = size(REGR, 1);

    % ------------------------------- lista de archivos -------------------------------
    entrada = char(entrada);
    if isempty(entrada)
        entrada = fullfile(P.allraw, 'WT');
    elseif ~isfolder(entrada) && ~isfile(entrada) && ~isfile([entrada '.mat'])
        atajo = upper(entrada);
        if strcmp(atajo, 'WT') || strcmp(atajo, 'OTHER')
            entrada = fullfile(P.allraw, atajo);
        elseif strcmp(atajo, 'TODO')
            entrada = P.allraw;
        else                                           % quiza es solo un id: buscarlo en ALL_ADAPTED_RAW_DATA
            nom = entrada;
            if ~endsWith(nom, '.mat'), nom = [nom '.mat']; end
            for sub = {'WT', 'OTHER'}
                cand = fullfile(P.allraw, sub{1}, nom);
                if isfile(cand), entrada = cand; break; end
            end
        end
    end
    esCarpeta = isfolder(entrada);
    if esCarpeta
        if o.Recursivo
            L = dir(fullfile(entrada, '**', '*.mat'));
        else
            L = dir(fullfile(entrada, '*.mat'));
        end
        L = L(~[L.isdir]);
        nombresL = {L.name};
        quitar = startsWith(nombresL, 'Tabla_Metricas_') | startsWith(nombresL, 'Agrupacion_');
        L = L(~quitar);
        rutas = fullfile({L.folder}, {L.name});
    elseif isfile(entrada)
        rutas = {entrada};
    elseif isfile([entrada '.mat'])
        rutas = {[entrada '.mat']};
    else
        error('Tabulador:entrada', 'No encuentro "%s" (ni como archivo ni como carpeta).', entrada);
    end
    rutas = rutas(:);

    % filtro por dataset (prefijo del nombre del archivo)
    if ~isempty(filtroDS) && ~isempty(rutas)
        pref = cell(size(rutas));
        for i = 1:numel(rutas)
            [~, nm] = fileparts(rutas{i});
            pref{i} = upper(strtok(nm, '-'));
        end
        rutas = rutas(ismember(pref, filtroDS));
    end

    % quitar ids repetidos (se queda la primera aparicion)
    if numel(rutas) > 1
        nomsBase = cell(size(rutas));
        for i = 1:numel(rutas)
            [~, nomsBase{i}] = fileparts(rutas{i});
        end
        [~, ia] = unique(nomsBase, 'stable');
        if numel(ia) < numel(rutas)
            if o.Verbose
                fprintf('Aviso: %d archivos repetidos (mismo nombre en varias carpetas); se usa solo el primero de cada uno.\n', numel(rutas) - numel(ia));
            end
            rutas = rutas(ia);
        end
    end

    nF = numel(rutas);
    if nF == 0
        error('Tabulador:vacio', 'No se encontro ningun archivo .mat que analizar con esos criterios.');
    end
    if isempty(o.Guardar), guardar = esCarpeta; else, guardar = logical(o.Guardar); end
    if o.Verbose, fprintf('Tabulador: %d trayectoria(s) por analizar...\n', nF); end
    tic;

    % ------------------------------- reserva de memoria -------------------------------
    ID = strings(nF, 1);  Dataset = strings(nF, 1);  Cepa = strings(nF, 1);  GrupoWT = strings(nF, 1);
    Raton = nan(nF, 1);   Dia = nan(nF, 1);          Ensayo = nan(nF, 1);     Probe = nan(nF, 1);     Fase = strings(nF, 1);
    PerfilArena = strings(nF, 1);  Radio = nan(nF, 1);  Dur = nan(nF, 1);  Npts = nan(nF, 1);
    Dist0 = nan(nF, 1);   Escala = nan(nF, 1);       Estado = strings(nF, 1);  Ruta = strings(nF, 1);
    V = nan(nF, nM);
    VR = nan(nF, nR);  RodaN = nan(nF, 1);
    SegF = {};  SegInfo = {};  SegFila = [];  nombresSeg = {};
    errs = cell(0, 3);
    datasetsRaros = {};

    % ------------------------------- bucle principal -------------------------------
    for i = 1:nF
        ruta = rutas{i};
        [~, nombre] = fileparts(ruta);
        ID(i) = string(nombre);
        Ruta(i) = string(ruta);
        Estado(i) = "OK";
        Dataset(i) = string(upper(strtok(nombre, '-')));      % por si la lectura falla, la fila igual cae en su dataset
        try
            % --- id y probe tal como vienen en el archivo
            S = load(ruta, 'id', 'probe');
            if isfield(S, 'id') && ~isempty(S.id), ID(i) = string(char(S.id)); end
            if isfield(S, 'probe') && ~isempty(S.probe), Probe(i) = double(logical(S.probe(1))); end

            % --- id -> columnas (DATASET-CEPA-RATON-DIA-ENSAYO)
            partes = strsplit(char(ID(i)), '-');
            Dataset(i) = string(upper(partes{1}));
            if numel(partes) >= 5
                Cepa(i)   = string(upper(partes{2}));
                Raton(i)  = str2double(partes{3});
                Dia(i)    = str2double(partes{4});
                Ensayo(i) = str2double(partes{5});
            end
            if Cepa(i) == "B6", GrupoWT(i) = "WT"; elseif strlength(Cepa(i)) > 0, GrupoWT(i) = "OTHER"; end
            Fase(i) = string(fase_experimento_v2(char(Dataset(i)), Dia(i), Probe(i) == 1));   % common/fase_experimento_v2.m

            % --- arena usada
            if strcmpi(o.Perfil, 'auto')
                if any(Dataset(i) == ["PF", "RT", "RD"]), PerfilArena(i) = Dataset(i); else, PerfilArena(i) = "GEN"; end
                if ~ismember(char(Dataset(i)), {'PF', 'RT', 'RD'}) && ~ismember(char(Dataset(i)), datasetsRaros)
                    datasetsRaros{end+1} = char(Dataset(i)); %#ok<AGROW>
                    if o.Verbose, fprintf('Dataset "%s": sin perfil de arena propio; se usa la alberca y la plataforma de su archivo (perfil GEN, escala 1).\n', char(Dataset(i))); end
                end
            else
                PerfilArena(i) = string(upper(o.Perfil));
            end

            % --- lectura unica y estandarizacion
            D = PF_estandarizar_arena(ruta, o.Perfil);
            Radio(i)  = D.A.maze_diam / 2;
            Npts(i)   = D.n;
            Escala(i) = D.escala;
            if D.n > 0
                Dur(i)   = D.T(end) - D.T(1);
                Dist0(i) = hypot(D.A.goal(1) - D.X(1), D.A.goal(2) - D.Y(1));
            else
                Estado(i) = "SIN_PUNTOS";
            end

            % --- las 12 metricas, reutilizando D
            for m = 1:nM
                try
                    Tm = feval(REG{m, 2}, D);
                    V(i, m) = Tm{1, 2};
                catch MEm
                    V(i, m) = NaN;
                    errs(end+1, :) = {ID(i), string(REG{m, 1}), string(MEm.message)}; %#ok<AGROW>
                    if Estado(i) == "OK", Estado(i) = "METRICA_FALLIDA"; end
                end
            end

            % --- las metricas de RODA (una llamada por ensayo; sus fallos se anotan pero no cambian el Estado)
            if usarRODA && D.n > 0
                try
                    [vr, ~, rinfo] = RODA_metricas_trayectoria(D, 'Extras', o.ExtrasRODA);
                    VR(i, :) = vr(keepR);
                    RodaN(i) = rinfo.n_puntos;
                    enm = fieldnames(rinfo.errores);
                    for q = 1:numel(enm)
                        errs(end+1, :) = {ID(i), "RODA:" + string(enm{q}), string(rinfo.errores.(enm{q}))}; %#ok<AGROW>
                    end
                catch MEr
                    errs(end+1, :) = {ID(i), "RODA", string(MEr.message)}; %#ok<AGROW>
                end
            end

            % --- tramos de RODA (opcional)
            if o.Segmentos && D.n > 1
                try
                    [Fs, si] = RODA_segmentos_trayectoria(D, 'LongitudRel', o.LongitudSegmento, 'Traslape', o.TraslapeSegmento, ...
                                                          'MinimoSegmentos', o.MinSegmentos);
                    if ~isempty(Fs)
                        SegF{end+1} = Fs;                                      %#ok<AGROW>
                        SegInfo{end+1} = [si.segmento, si.offset, si.longitud]; %#ok<AGROW>
                        SegFila(end+1) = i;                                    %#ok<AGROW>
                        nombresSeg = si.nombres;
                    end
                catch MEs
                    errs(end+1, :) = {ID(i), "RODA:segmentos", string(MEs.message)}; %#ok<AGROW>
                end
            end
        catch ME
            Estado(i) = "ERROR";
            errs(end+1, :) = {ID(i), "lectura", string(ME.message)}; %#ok<AGROW>
        end

        if o.Verbose && nF > 1 && (mod(i, 100) == 0 || i == nF)
            fprintf('  %d / %d  (%.0f s)\n', i, nF, toc);
        end
    end

    % ------------------------------- armar tablas -------------------------------
    T0 = table(ID, Dataset, Cepa, GrupoWT, Raton, Dia, Ensayo, Probe, Fase, PerfilArena, Radio, Dur, Npts, Dist0, Escala, Estado, ...
        'VariableNames', {'ID', 'Dataset', 'Cepa', 'Grupo_WT_OTHER', 'Raton', 'Dia', 'Ensayo', 'Probe', 'Fase', 'Perfil_arena', ...
                          'Arena_radio_cm', 'Duracion_s', 'N_puntos', 'Dist_inicio_meta_cm', 'Escala', 'Estado'});
    partes = {T0};
    if nM > 0, partes{end+1} = array2table(V, 'VariableNames', REG(:, 1)'); end
    if nR > 0
        partes{end+1} = table(RodaN, 'VariableNames', {'RODA_N_puntos'});
        partes{end+1} = array2table(VR, 'VariableNames', REGR(:, 1)');
    end
    partes{end+1} = table(Ruta);
    Tabla = [partes{:}];

    Segmentos = table();
    if ~isempty(SegF)
        filasT = [];  Fall = [];  Iall = [];
        for q = 1:numel(SegF)
            ks = size(SegF{q}, 1);
            filasT = [filasT; repmat(SegFila(q), ks, 1)]; %#ok<AGROW>
            Fall = [Fall; SegF{q}];                        %#ok<AGROW>
            Iall = [Iall; SegInfo{q}];                     %#ok<AGROW>
        end
        Segmentos = [T0(filasT, {'ID', 'Dataset', 'Cepa', 'Raton', 'Dia', 'Ensayo', 'Probe', 'Fase'}), ...
                     array2table(Iall, 'VariableNames', {'Segmento', 'Offset_cm', 'Longitud_cm'}), ...
                     array2table(Fall, 'VariableNames', nombresSeg)];
    end
    if o.Verbose && o.Segmentos
        fprintf('Tramos de RODA: %d tramos en %d de %d ensayos (los demas son mas cortos que un tramo o no tienen puntos)\n', height(Segmentos), numel(SegF), nF);
    end

    if isempty(errs)
        Errores = table(strings(0, 1), strings(0, 1), strings(0, 1), 'VariableNames', {'ID', 'Etapa', 'Mensaje'});
    else
        Errores = cell2table(errs, 'VariableNames', {'ID', 'Etapa', 'Mensaje'});
    end

    if o.Verbose
        fprintf('Listo: %d filas | OK: %d | con problemas: %d | %.1f s\n', nF, sum(Estado == "OK"), sum(Estado ~= "OK"), toc);
        if ~isempty(Errores), fprintf('  (revisa la tabla Errores: %d registro(s))\n', height(Errores)); end
    end

    % ------------------------------- guardar -------------------------------
    if guardar
        stamp = datestr(now, 'yyyymmdd_HHMMSS'); %#ok<TNOW1,DATST>
        if isempty(char(o.NombreSalida))
            prefijo = 'Tabla_Metricas';  sufijo = ['_' stamp];
        else
            prefijo = char(o.NombreSalida);  sufijo = '';
        end
        Dicc = cell2table([REG; REGR(:, 1:5)], 'VariableNames', {'Columna', 'Funcion', 'Unidad', 'Familia', 'Que_mide'});
        Info = struct('fecha', datestr(now), 'entrada', entrada, 'n_archivos', nF, 'perfil', o.Perfil, 'dataset', 'ALL', ... %#ok<TNOW1,DATST>
                      'dataset_filtro', {filtroDS}, 'metricas', {[REG(:, 1)', REGR(:, 1)']}, 'familias', fam, 'version', 'Tabulador_Metricas_Trayectorias_v3');

        if ~isempty(char(o.CarpetaSalida))
            % carpeta elegida a mano: todo junto en un solo lugar
            guardar_tabla(Tabla, Errores, Info, Segmentos, char(o.CarpetaSalida), [prefijo sufijo], Dicc, o);
        else
            % 1) la tabla de cada dataset, en su carpeta
            codigos = unique(Tabla.Dataset, 'stable');
            for q = 1:numel(codigos)
                cod = codigos(q);
                if strlength(cod) == 0, continue; end
                Tsub = Tabla(Tabla.Dataset == cod, :);
                Esub = Errores(ismember(Errores.ID, Tsub.ID), :);
                nomDS = carpeta_dataset(char(cod));
                Is = Info;  Is.dataset = char(cod);  Is.n_archivos = height(Tsub);
                Ssub = Segmentos;
                if ~isempty(Segmentos), Ssub = Segmentos(Segmentos.Dataset == cod, :); end
                guardar_tabla(Tsub, Esub, Is, Ssub, fullfile(P.analisis, nomDS), [prefijo '_' nomDS sufijo], Dicc, o);
            end
            % 2) la copia con todo en ALL_RESULTADOS
            guardar_tabla(Tabla, Errores, Info, Segmentos, P.all, [prefijo '_ALL' sufijo], Dicc, o);
        end
    end

    if nargout == 0, disp(Tabla); clear Tabla Errores; end
end

% =====================================================================================
%                                   FUNCIONES AUXILIARES
% =====================================================================================

function guardar_tabla(Tabla, Errores, Info, Segmentos, carpeta, base, Dicc, o) %#ok<INUSL>
% Escribe <base>.mat y <base>.xlsx en la carpeta (la crea si no existe).
    if ~isfolder(carpeta), mkdir(carpeta); end
    archivoMat = fullfile(carpeta, [base '.mat']);
    if isempty(Segmentos)
        save(archivoMat, 'Tabla', 'Errores', 'Info');
    else
        save(archivoMat, 'Tabla', 'Errores', 'Info', 'Segmentos');
    end
    if o.Verbose, fprintf('Guardado: %s\n', archivoMat); end
    if o.Excel
        archivoXls = fullfile(carpeta, [base '.xlsx']);
        try
            writetable(Tabla, archivoXls, 'Sheet', 'Metricas');
            if ~isempty(Errores), writetable(Errores, archivoXls, 'Sheet', 'Errores'); end
            if ~isempty(Segmentos), writetable(Segmentos, archivoXls, 'Sheet', 'Segmentos'); end
            writetable(Dicc, archivoXls, 'Sheet', 'Diccionario');
            if o.Verbose, fprintf('Guardado: %s\n', archivoXls); end
        catch MEx
            warning('Tabulador:excel', 'No pude escribir el Excel (%s). El .mat si se guardo.', MEx.message);
        end
    end
end

function nom = carpeta_dataset(cod)
% codigo de dataset -> nombre de su carpeta de resultados (la tabla esta en CODE/common/dataset_name_v1.m)
    addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'common'));
    nom = dataset_name_v1(cod);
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
    addpath(fullfile(P.code, 'common'));                 % standard_schema: define los nombres de las carpetas de DATA
    sch = standard_schema();
    P.allraw     = fullfile(raiz, 'DATA', sch.dir_all);   % ALL_ADAPTED_RAW_DATA
    P.resultados = fullfile(raiz, 'RESULTADOS');
    P.analisis   = fullfile(P.resultados, ['An' char(225) 'lisis_M' char(233) 'tricas_PF']);   % Análisis_Métricas_PF
    P.all        = fullfile(P.analisis, 'ALL_RESULTADOS');
    P.metricas   = '';
    if isfolder(P.code)
        d = dir(P.code);
        d = d([d.isdir]);
        hit = find(strcmpi({d.name}, 'extracted_metrics'), 1);
        if ~isempty(hit)
            P.metricas = fullfile(P.code, d(hit).name);
            addpath(genpath(P.metricas));          % incluye las subcarpetas (PF/, RODA/...)
        end
    end
    if exist('PF_estandarizar_arena', 'file') ~= 2
        warning('Tabulador:rutas', ['No encuentro PF_estandarizar_arena. Se esperaba en CODE/extracted_metrics (junto a las demas PF_*). ' ...
                'Raiz del proyecto deducida: %s  (si no es correcta, usa ''RaizProyecto'').'], raiz);
    end
end
