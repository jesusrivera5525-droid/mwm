function R = Cascada_Pathfinder_v3(entrada, varargin)
%CASCADA_PATHFINDER_V3  Reproduce el "modelo cascada" de Pathfinder: asigna UNA estrategia de nado a cada trayectoria
%   aplicando reglas en orden fijo sobre las 12 metricas de Pathfinder que ya calcula el Tabulador.
%
%   PARA QUE SIRVE
%     Verificacion cruzada. Antes de usar las metricas para agrupar sin etiquetas, se comprueba que sirven como le sirven
%     a sus autores: que esta cascada, alimentada con TUS metricas (las funciones PF_*), reproduce lo que reporta Pathfinder.
%
%   UBICACION Y RUTAS (se detectan solas a partir de donde esta este archivo, Proyecto/CODE/analysis/)
%     tablas:     Proyecto/RESULTADOS/Análisis_Métricas_PF/{Pathfinder, Rtrack, ALL_RESULTADOS}
%
%   USO
%     R = Cascada_Pathfinder_v3()                                  tabla MAS RECIENTE de ALL_RESULTADOS
%     R = Cascada_Pathfinder_v3('Pathfinder')                      la mas reciente de la carpeta Pathfinder (recomendado)
%     R = Cascada_Pathfinder_v3(Tabla)                             Tabla = salida de Tabulador_Metricas_Trayectorias_v3
%     R = Cascada_Pathfinder_v3('ruta\Tabla_Metricas_....mat')     o un .mat / .xlsx (hoja Metricas) concreto
%     R = Cascada_Pathfinder_v3('Pathfinder', 'Perfil', 'articulo')
%     R = Cascada_Pathfinder_v3('Pathfinder', 'Parametros', struct('chaining_anillo_min_pct', 85))
%
%   OPCIONES (pares nombre-valor)
%     'Perfil'            'codigo'   juego de umbrales:
%                                      'codigo'    = valores por defecto del codigo de Pathfinder (jsl-pathfinder 1.5.0)
%                                      'articulo'  = valores escritos en la Fig. 2 del articulo (Cooke 2020)
%                                    Los dos NO coinciden del todo (ver abajo). Se pueden correr ambos y comparar.
%     'Parametros'        struct()   cualquier umbral a mano, p. ej. struct('head_directo', 35). Nombres: ver Parametros del resultado.
%     'UsarSemifocal'     false      Pathfinder trae Semi-focal Search apagada por defecto
%     'ScanningV116'      false      true = scanning como en la version 1.1.6 (la del articulo): la condicion estaba escrita como
%                                    "min <= cobertura >= max", que equivale a cobertura >= max (sin tope superior)
%     'SesgoDistanciaCm'  0          cm que se SUMAN a Distance_covered. El codigo original suma el tramo (0,0)->primer punto;
%                                    en estos archivos eso es ~ la distancia inicio-centro (~40-45 cm). Tus PF_* ya lo corrigen
%                                    (resultado 0 = distancia real). Pon ~43 para imitar el comportamiento original.
%     'Filtro'            []         function handle @(T) -> vector logico (p. ej. @(T) T.Probe == 0)
%     'Mostrar'           true       imprime resumen en consola
%     'Graficar'          true       figura de estrategias por dia (compara con la Fig. 4 del articulo) y de latencias
%     'Guardar'           true       guarda .mat y .xlsx
%     'Excel'             true
%     'CarpetaSalida'     ''         vacio = subcarpeta Cascada_AAAAMMDD_HHMMSS dentro de la carpeta del dataset (o de ALL_RESULTADOS)
%     'RaizProyecto'      ''         vacio = se deduce de la ubicacion de este archivo
%
%   LA CASCADA (orden exacto del codigo de Pathfinder; la primera regla que se cumple gana)
%     1 Direct Path      IPE <= 125  y  error de rumbo promedio <= 40 grados
%     2 Focal Search     dist. al centroide < 30 % del radio, dist. a la meta < 30 % del radio, y 100 < distancia recorrida < 400 cm
%     3 Directed Search  % en corredor angular >= 70 %, IPE <= 1500 y distancia recorrida < 400 cm
%     4 Indirect Search  IPE < 300 y error de rumbo < 70 grados
%     (Semi-focal)       como focal con 50 % del radio y distancia < 500 cm (apagada por defecto)
%     5 Chaining         % en anillo > 90 %, 4 cuadrantes visitados y cobertura de alberca < 40
%     6 Scanning         5 <= cobertura < 20 y dist. media al centro <= 60 % del radio
%     7 Thigmotaxis      % zona de pared completa >= 65 %, % zona chica >= 35 % y distancia recorrida > 400 cm
%     8 Random Search    cobertura >= 10
%     9 No reconocida    no cumple ninguna
%   OJO: en el codigo, Thigmotaxis se evalua ANTES que Random (el articulo la lista al final). Si Random fuera antes, casi
%   ninguna trayectoria llegaria a ser thigmotaxis. Esta funcion sigue el orden del codigo.
%
%   DIFERENCIAS CONOCIDAS ENTRE EL CODIGO Y EL ARTICULO (por eso existen los dos perfiles)
%     error de rumbo directo   codigo 40   articulo 35          corredor angular   codigo 70 %   articulo 75 %
%     anillo de chaining       codigo 90 % articulo 85 %         IPE indirecta      codigo 300    articulo 250
%     cobertura de scanning    codigo 5-20 articulo 10-35
%   La captura de ajustes de la Fig. 1d del articulo coincide con el codigo; el texto de la Fig. 2 coincide con el articulo.
%
%   QUE HACE, PASO POR PASO
%     1) Carga la tabla del Tabulador y quita las filas con Estado distinto de OK o con alguna de las 12 metricas vacia.
%     2) Arma los umbrales del perfil elegido y aplica tus cambios de 'Parametros'.
%     3) Recorre la cascada en orden: a cada trayectoria aun sin estrategia le asigna la primera regla que cumple.
%     4) Pone el puntaje de Pathfinder (Direct 3; Focal, Directed, Indirect 2; Chaining, Scanning 1; Thigmotaxis, Random 0).
%     5) Resume: cuantas trayectorias por estrategia, latencia media por estrategia comparada con la que publica el articulo
%        (Direct 2.9 s, Focal 3.6, Directed 6.7, Indirect 5.8, Chaining 29, Scanning 32, Random 38, Thigmotaxis 58),
%        y el porcentaje de cada estrategia por dia de entrenamiento (Fig. 4 del articulo).
%     6) Guarda tabla, resumen y figuras.
%
%   CUIDADO AL INTERPRETAR
%     - Las zonas y distancias estan en cm y fueron pensadas para Pathfinder. Con Rtrack (alberca de 300 cm) los umbrales no valen.
%     - Percent_of_maze_traversed viene de PF_pct_alberca_recorrida (formula de la version 1.5.0). La version 1.1.6 lo calculaba distinto.
%     - Esta funcion NO tiene las etiquetas originales de Pathfinder: compara contra los numeros del articulo, no trayectoria por trayectoria.
%
%   DEVUELVE  struct R con: Tabla (la de entrada + Estrategia, Puntaje, Distancia_usada_cm), Resumen, PorDia, Parametros, Perfil, Archivos.

    if nargin < 1, entrada = []; end
    p = inputParser;
    p.FunctionName = 'Cascada_Pathfinder_v3';
    addParameter(p, 'Perfil', 'codigo');
    addParameter(p, 'Parametros', struct());
    addParameter(p, 'UsarSemifocal', false);
    addParameter(p, 'ScanningV116', false);
    addParameter(p, 'SesgoDistanciaCm', 0);
    addParameter(p, 'Filtro', []);
    addParameter(p, 'Mostrar', true);
    addParameter(p, 'Graficar', true);
    addParameter(p, 'Guardar', true);
    addParameter(p, 'Excel', true);
    addParameter(p, 'CarpetaSalida', '');
    addParameter(p, 'RaizProyecto', '');
    parse(p, varargin{:});
    o = p.Results;
    PR = rutas_proyecto(o.RaizProyecto);

    % ------------------------------- cargar tabla -------------------------------
    if ~istable(entrada)
        if isempty(entrada)
            entrada = ultima_tabla(PR.all);
        else
            entrada = char(entrada);
            if ~isfile(entrada)
                if strcmpi(entrada, 'ALL')
                    entrada = ultima_tabla(PR.all);
                elseif ~isempty(regexp(entrada, '^[A-Za-z][A-Za-z0-9]*$', 'once'))      % codigo o nombre de dataset (PF, Pathfinder, CD...)
                    entrada = ultima_tabla(fullfile(PR.analisis, carpeta_dataset(entrada)));
                else
                    error('Cascada:entrada', 'No encuentro "%s".', entrada);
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
                if ~isfield(S, 'Tabla'), error('Cascada:mat', 'El .mat no contiene la variable Tabla.'); end
                T = S.Tabla;
            case {'.xlsx', '.xls'}
                T = readtable(entrada, 'Sheet', 'Metricas');
            otherwise
                error('Cascada:entrada', 'Entrada no reconocida: usa una tabla, un .mat o un .xlsx.');
        end
    end
    mets = {'IPE', 'Average_heading_error', 'Distance_to_swim_path_centroid', 'Average_distance_to_goal', 'Distance_covered', ...
            'Percent_in_angular_corridor', 'Percent_in_annulus_zone', 'Quadrants_visited', 'Percent_of_maze_traversed', ...
            'Average_distance_to_centre_of_maze', 'Percent_in_smaller_thigmotaxis_zone', 'Percent_in_full_thigmotaxis_zone', ...
            'Arena_radio_cm'};
    faltan = setdiff(mets, T.Properties.VariableNames);
    if ~isempty(faltan), error('Cascada:columnas', 'Faltan columnas en la tabla: %s', strjoin(faltan, ', ')); end

    if ~isempty(o.Filtro)
        f = logical(o.Filtro(T));
        T = T(f(:), :);
    end
    if ismember('Estado', T.Properties.VariableNames)
        T = T(string(T.Estado) == "OK", :);
    end
    n = height(T);
    if n == 0, error('Cascada:vacia', 'No quedaron trayectorias utilizables.'); end
    if ismember('Dataset', T.Properties.VariableNames) && any(string(T.Dataset) ~= "PF")
        warning('Cascada:dataset', ['La tabla incluye datasets distintos de PF. Los umbrales estan en cm y son de Pathfinder: ' ...
                                    'filtra con ''Filtro'', @(T) string(T.Dataset) == "PF".']);
    end

    % ------------------------------- umbrales -------------------------------
    PA = parametros_perfil(o.Perfil);
    if ~isempty(fieldnames(o.Parametros))
        nom = fieldnames(o.Parametros);
        for k = 1:numel(nom)
            if ~isfield(PA, nom{k})
                error('Cascada:parametro', 'Parametro desconocido "%s". Validos: %s', nom{k}, strjoin(fieldnames(PA)', ', '));
            end
            PA.(nom{k}) = double(o.Parametros.(nom{k}));
        end
    end

    % ------------------------------- metricas -------------------------------
    IPE  = double(T.IPE);
    HE   = double(T.Average_heading_error);
    DC   = double(T.Distance_to_swim_path_centroid);
    DG   = double(T.Average_distance_to_goal);
    DIST = double(T.Distance_covered) + o.SesgoDistanciaCm;
    COR  = double(T.Percent_in_angular_corridor);
    ANN  = double(T.Percent_in_annulus_zone);
    QUAD = double(T.Quadrants_visited);
    PT   = double(T.Percent_of_maze_traversed);
    DCEN = double(T.Average_distance_to_centre_of_maze);
    SMA  = double(T.Percent_in_smaller_thigmotaxis_zone);
    FUL  = double(T.Percent_in_full_thigmotaxis_zone);
    RAD  = double(T.Arena_radio_cm);
    ok = all(isfinite([IPE HE DC DG DIST COR ANN QUAD PT DCEN SMA FUL RAD]), 2);

    % ------------------------------- condiciones de cada estrategia -------------------------------
    c.direct   = IPE <= PA.ipe_directo & HE <= PA.head_directo;
    c.focal    = DC < RAD .* PA.focal_dist_centroide_pct / 100 & DG < RAD .* PA.focal_dist_meta_pct / 100 & ...
                 DIST < PA.focal_dist_max & DIST > PA.focal_dist_min;
    c.directed = COR >= PA.dirigida_corredor_min_pct / 100 & IPE <= PA.dirigida_ipe_max & DIST < PA.dirigida_dist_max;
    c.indirect = IPE < PA.indirecta_ipe_max & HE < PA.indirecta_head_max;
    c.semi     = DC < RAD .* PA.semi_dist_centroide_pct / 100 & DG < RAD .* PA.semi_dist_meta_pct / 100 & ...
                 DIST < PA.semi_dist_max & DIST > PA.semi_dist_min;
    c.chaining = ANN > PA.chaining_anillo_min_pct / 100 & QUAD >= PA.chaining_cuadrantes_min & PT < PA.chaining_cobertura_max;
    if o.ScanningV116
        cobScan = PT >= PA.scanning_cobertura_min & PT >= PA.scanning_cobertura_max;
    else
        cobScan = PT >= PA.scanning_cobertura_min & PT < PA.scanning_cobertura_max;
    end
    c.scanning = cobScan & DCEN <= RAD .* PA.scanning_dist_centro_max_pct / 100;
    c.thigmo   = FUL >= PA.thigmo_completa_min_pct / 100 & SMA >= PA.thigmo_chica_min_pct / 100 & DIST > PA.thigmo_dist_min;
    c.random   = PT >= PA.random_cobertura_min;

    % ------------------------------- cascada (orden del codigo de Pathfinder) -------------------------------
    orden = { 'Direct Path',       'direct',   3, true;
              'Focal Search',      'focal',    2, true;
              'Directed Search',   'directed', 2, true;
              'Indirect Search',   'indirect', 2, true;
              'Semi-focal Search', 'semi',     2, logical(o.UsarSemifocal);
              'Chaining',          'chaining', 1, true;
              'Scanning',          'scanning', 1, true;
              'Thigmotaxis',       'thigmo',   0, true;
              'Random Search',     'random',   0, true };
    E = repmat("No reconocida", n, 1);
    Sc = zeros(n, 1);
    libre = ok;
    for k = 1:size(orden, 1)
        if ~orden{k, 4}, continue; end
        m = libre & c.(orden{k, 2});
        E(m) = string(orden{k, 1});
        Sc(m) = orden{k, 3};
        libre(m) = false;
    end
    E(~ok) = "Sin datos";
    Sc(~ok) = NaN;

    Tabla = T;
    Tabla.Estrategia = E;
    Tabla.Puntaje = Sc;
    Tabla.Distancia_usada_cm = DIST;

    % ------------------------------- resumen -------------------------------
    nombres = orden(cell2mat(orden(:, 4)), 1)';
    nombres = [nombres, {'No reconocida'}];
    ref = struct('Direct_Path', 2.9, 'Focal_Search', 3.6, 'Directed_Search', 6.7, 'Indirect_Search', 5.8, 'Chaining', 29, ...
                 'Scanning', 32, 'Random_Search', 38, 'Thigmotaxis', 58);
    ns = numel(nombres);
    N = zeros(ns, 1); Lat = NaN(ns, 1); Art = NaN(ns, 1); Pun = NaN(ns, 1);
    tieneLat = ismember('Duracion_s', Tabla.Properties.VariableNames);
    for k = 1:ns
        m = ok & E == string(nombres{k});
        N(k) = sum(m);
        if tieneLat && N(k) > 0, Lat(k) = mean(double(Tabla.Duracion_s(m)), 'omitnan'); end
        campo = strrep(strrep(nombres{k}, '-', '_'), ' ', '_');
        if isfield(ref, campo), Art(k) = ref.(campo); end
        if N(k) > 0, Pun(k) = mean(Sc(m)); end
    end
    nOk = sum(ok);
    Resumen = table(string(nombres(:)), N, round(100 * N / nOk, 1), round(Lat, 1), Art, round(Lat - Art, 1), ...
        'VariableNames', {'Estrategia', 'N', 'Porcentaje', 'Latencia_media_s', 'Latencia_articulo_s', 'Diferencia_s'});

    PorDia = table();
    if ismember('Dia', Tabla.Properties.VariableNames)
        dia = double(Tabla.Dia);
        dias = unique(dia(ok));
        M = zeros(numel(dias), ns);
        nEns = zeros(numel(dias), 1);
        for i = 1:numel(dias)
            mi = ok & dia == dias(i);
            nEns(i) = sum(mi);
            for k = 1:ns
                M(i, k) = 100 * sum(mi & E == string(nombres{k})) / max(nEns(i), 1);
            end
        end
        PorDia = [table(dias(:), nEns, 'VariableNames', {'Dia', 'N_ensayos'}), ...
                  array2table(round(M, 1), 'VariableNames', strrep(strrep(nombres, '-', '_'), ' ', '_'))];
    end

    if o.Mostrar
        fprintf('Cascada de Pathfinder | perfil "%s" | %d trayectorias clasificadas (%d sin datos)\n', char(o.Perfil), nOk, n - nOk);
        disp(Resumen);
        fprintf(['Latencia = duracion media del ensayo. Compara con el articulo (Direct 2.9, Focal 3.6, Directed 6.7, Indirect 5.8, ' ...
                 'Chaining 29, Scanning 32, Random 38, Thigmotaxis 58).\n']);
    end

    % ------------------------------- salida -------------------------------
    sello = datestr(now, 'yyyymmdd_HHMMSS');
    archivos = {};
    if o.Guardar || o.Graficar
        carpeta = char(o.CarpetaSalida);
        if isempty(carpeta)
            if ismember('Dataset', Tabla.Properties.VariableNames) && numel(unique(string(Tabla.Dataset))) == 1
                base = fullfile(PR.analisis, carpeta_dataset(char(string(Tabla.Dataset(1)))));
            else
                base = PR.all;
            end
            carpeta = fullfile(base, ['Cascada_' sello]);
        end
        if ~isfolder(carpeta), mkdir(carpeta); end
        stem = fullfile(carpeta, ['Cascada_' sello]);
    end

    Parametros = table(string(fieldnames(PA)), cell2mat(struct2cell(PA)), 'VariableNames', {'Parametro', 'Valor'});
    R = struct('Tabla', Tabla, 'Resumen', Resumen, 'PorDia', PorDia, 'Parametros', PA, 'Perfil', char(o.Perfil));

    if o.Graficar
        try
            f1 = dibujar(nombres, PorDia, Resumen);
            archivo = [stem '_fig1_estrategias_por_dia.png'];
            saveas(f1, archivo);
            close(f1);
            archivos{end + 1} = archivo; %#ok<AGROW>
            fprintf('Guardado: %s\n', archivo);
        catch MEg
            warning('Cascada:figura', 'No pude dibujar la figura (%s).', MEg.message);
        end
    end
    if o.Guardar
        archivoMat = [stem '.mat'];
        Perfil = char(o.Perfil); %#ok<NASGU>
        save(archivoMat, 'Tabla', 'Resumen', 'PorDia', 'Parametros', 'Perfil');
        archivos{end + 1} = archivoMat;
        fprintf('Guardado: %s\n', archivoMat);
        if o.Excel
            archivoXls = [stem '.xlsx'];
            try
                Asig = Tabla(:, intersect({'ID', 'Dataset', 'Raton', 'Dia', 'Ensayo', 'Probe', 'Fase', 'Duracion_s'}, ...
                    Tabla.Properties.VariableNames, 'stable'));
                Asig.Estrategia = Tabla.Estrategia;
                Asig.Puntaje = Tabla.Puntaje;
                writetable(Asig, archivoXls, 'Sheet', 'Asignacion');
                writetable(Resumen, archivoXls, 'Sheet', 'Resumen');
                if ~isempty(PorDia), writetable(PorDia, archivoXls, 'Sheet', 'Por_dia'); end
                writetable(Parametros, archivoXls, 'Sheet', 'Parametros');
                archivos{end + 1} = archivoXls;
                fprintf('Guardado: %s\n', archivoXls);
            catch MEx
                warning('Cascada:excel', 'No pude escribir el Excel (%s). El .mat si se guardo.', MEx.message);
            end
        end
    end
    R.Archivos = archivos;
end

function PA = parametros_perfil(perfil)
% Umbrales de la cascada. Distancias en cm; porcentajes 0-100; cobertura = celdas visitadas (0-100).
    PA = struct( ...
        'ipe_directo', 125, 'head_directo', 40, ...
        'focal_dist_centroide_pct', 30, 'focal_dist_meta_pct', 30, 'focal_dist_min', 100, 'focal_dist_max', 400, ...
        'dirigida_corredor_min_pct', 70, 'dirigida_ipe_max', 1500, 'dirigida_dist_max', 400, ...
        'indirecta_ipe_max', 300, 'indirecta_head_max', 70, ...
        'semi_dist_centroide_pct', 50, 'semi_dist_meta_pct', 50, 'semi_dist_min', 0, 'semi_dist_max', 500, ...
        'chaining_anillo_min_pct', 90, 'chaining_cuadrantes_min', 4, 'chaining_cobertura_max', 40, ...
        'scanning_cobertura_min', 5, 'scanning_cobertura_max', 20, 'scanning_dist_centro_max_pct', 60, ...
        'thigmo_completa_min_pct', 65, 'thigmo_chica_min_pct', 35, 'thigmo_dist_min', 400, ...
        'random_cobertura_min', 10);
    switch lower(char(perfil))
        case 'codigo'
            % valores por defecto de jsl-pathfinder 1.5.0 (ya cargados arriba)
        case 'articulo'
            PA.head_directo = 35;                 % Fig. 2: Direct Path, error de rumbo < 35
            PA.dirigida_corredor_min_pct = 75;    % Fig. 2: Directed Search, > 75 % del tiempo en el corredor
            PA.indirecta_ipe_max = 250;           % Fig. 2: Indirect Search, IPE < 250
            PA.chaining_anillo_min_pct = 85;      % Fig. 2: Chaining, > 85 % del tiempo en el anillo
            PA.scanning_cobertura_min = 10;       % Fig. 2: Scanning, cubre 10-35 % de la alberca
            PA.scanning_cobertura_max = 35;
        otherwise
            error('Cascada:perfil', 'Perfil desconocido "%s". Usa ''codigo'' o ''articulo''.', char(perfil));
    end
end

function f = dibujar(nombres, PorDia, Resumen)
% Figura: (izq) % de cada estrategia por dia, como la Fig. 4 del articulo; (der) latencia media por estrategia vs articulo.
    col = [0 0 1; 0 1 1; 0 1 0.5; 0.5 1 0; 1 0.8 0.6; 1 1 0; 1 0.55 0; 0.5 0 0; 1 0 0; 0 0 0];
    nombresCol = {'Direct Path', 'Focal Search', 'Directed Search', 'Indirect Search', 'Semi-focal Search', 'Chaining', ...
                  'Scanning', 'Thigmotaxis', 'Random Search', 'No reconocida'};
    f = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1200 450]);
    ns = numel(nombres);
    C = zeros(ns, 3);
    for k = 1:ns
        h = find(strcmp(nombresCol, nombres{k}), 1);
        if isempty(h), h = numel(nombresCol); end
        C(k, :) = col(h, :);
    end
    if ~isempty(PorDia)
        subplot(1, 2, 1);
        b = bar(PorDia.Dia, table2array(PorDia(:, 3:end)), 'stacked');
        for k = 1:ns, b(k).FaceColor = C(k, :); end
        ylim([0 100]); xlabel('Dia'); ylabel('% de ensayos'); title('Estrategias por dia');
        legend(nombres, 'Location', 'eastoutside', 'FontSize', 7);
    end
    subplot(1, 2, 2);
    bar([Resumen.Latencia_media_s, Resumen.Latencia_articulo_s]);
    xticks(1:ns); xticklabels(nombres); xtickangle(35);
    ylabel('Latencia media (s)'); title('Latencia por estrategia: matlab vs articulo');
    legend({'Matlab', 'Articulo'}, 'Location', 'northwest');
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
        error('Cascada:sintabla', 'No hay tablas .mat en "%s". Corre primero Tabulador_Metricas_Trayectorias_v3.', carpeta);
    end
    [~, i] = max([L.datenum]);
    ruta = fullfile(L(i).folder, L(i).name);
    fprintf('Usando la tabla mas reciente: %s\n', ruta);
end

function P = rutas_proyecto(raiz)
% Deduce las rutas del proyecto a partir de la ubicacion de este archivo (Proyecto/CODE/analysis).
    if nargin < 1 || isempty(raiz)
        aqui = fileparts(mfilename('fullpath'));          % .../CODE/analysis
        raiz = fileparts(fileparts(aqui));                % .../Proyecto
    end
    raiz = char(raiz);
    P.root       = raiz;
    P.resultados = fullfile(raiz, 'RESULTADOS');
    P.analisis   = fullfile(P.resultados, ['An' char(225) 'lisis_M' char(233) 'tricas_PF']);   % Análisis_Métricas_PF
    P.all        = fullfile(P.analisis, 'ALL_RESULTADOS');
end
