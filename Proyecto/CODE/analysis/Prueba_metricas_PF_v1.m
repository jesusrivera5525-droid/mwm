function R = Prueba_metricas_PF_v1(entrada, varargin)
%PRUEBA_METRICAS_PF_V1  Dibuja, para UN ensayo, cada metrica de Pathfinder (PF) sobre su trayectoria.
%
%   PARA QUE SIRVE
%     Revisar a ojo que cada metrica se calcula como debe. Si la tabla dice "1200 cm recorridos", aqui se ve el camino con su
%     distancia acumulada; si dice "IPE = 3000", se ve de donde sale ese numero. Se genera UNA FIGURA POR METRICA (12 en total)
%     que reproduce el calculo paso a paso sobre la trayectoria, con el valor numerico en el titulo.
%
%   USO
%     Prueba_metricas_PF_v1                        % ensayo ALEATORIO de Pathfinder (el ID elegido se imprime)
%     Prueba_metricas_PF_v1('PF-B6-311-01-01')     % el ensayo con ese ID (entre comillas)
%     Prueba_metricas_PF_v1('ruta\PF-B6-311-01-01.mat')     % o la ruta de un .mat estandar
%     R = Prueba_metricas_PF_v1('PF-B6-311-01-01', 'Metricas', {'ipe','rumbo'})   % solo algunas figuras
%     R = Prueba_metricas_PF_v1(id, 'Guardar', true)        % ademas guarda cada figura como PNG
%
%   OPCIONES (pares nombre-valor)
%     'Metricas'      {}      claves a dibujar (vacio = todas). Claves: distancia, ipe, rumbo, dist_meta, dist_centro, centroide,
%                             corredor, anillo, thigmo_chica, thigmo_completa, cuadrantes, cobertura (o sus numeros 1 a 12).
%     'Guardar'       false   true = guarda PNG de cada figura en CarpetaSalida.
%     'CarpetaSalida' ''      vacio = RESULTADOS/Analisis_Metricas_PF/<dataset>/Prueba_metricas/<ID>.
%     'Tabla'         ''      tabla del Tabulador v3 (variable, .mat o .xlsx) para mostrar al lado el valor que dice la tabla.
%                             Vacio = intenta la mas reciente de la carpeta del dataset (si no hay, simplemente no la muestra).
%                             false = no buscar tabla.
%     'Perfil'        'auto'  arena que se usa (igual que en las funciones PF_*: 'auto', 'PF', 'RT', 'RD', 'GEN').
%     'RaizProyecto'  ''      vacio = se deduce de la ubicacion de este archivo (Proyecto/CODE/analysis/).
%     'Mostrar'       true    imprime el resumen en consola.
%
%   COMO SE HACE LA COMPROBACION
%     Cada figura recalcula la metrica POR SU CUENTA (copiando el procedimiento de la funcion PF_* correspondiente, incluidos sus
%     detalles heredados de Pathfinder) y la dibuja. Despues se llama a la funcion PF_* de extracted_metrics y se comparan los dos
%     numeros; si algun dia difieren, la consola avisa. Asi las figuras no son "adornos": son una segunda implementacion.
%     Lo que ves en las figuras es lo que hace NUESTRO codigo; si el PF original se desviara de esto (p. ej. suma el tramo desde
%     (0,0)), la figura lo marca cuando se sabe, pero no tiene como ver el interior del PF original.
%
%   DEVUELVE  struct R con: ID, Archivo, Resumen (tabla: metrica, valor de la figura, valor de PF_*, valor de la tabla, estado)
%     y Figuras (handles).
%
%   Requiere: MATLAB R2021a o posterior. Usa extracted_metrics (PF_*) y common (standard_schema, dataset_name_v1).

    % =====================================================================================
    % ============================  CONFIGURACION (editar solo aqui)  =====================
    % =====================================================================================
    cfg.dataset_aleatorio = 'PF';         % codigo del dataset del que sale el ensayo aleatorio (prefijo del ID)
    cfg.n_flechas         = 25;           % maximo de flechas / segmentos de ejemplo que se dibujan por figura
    cfg.tol_comparacion   = 1e-9;         % tolerancia relativa entre el valor de la figura y el de PF_*
    cfg.subcarpeta_salida = 'Prueba_metricas';    % subcarpeta de resultados (dentro de la carpeta del dataset)
    % clave | titulo | columna de la tabla del Tabulador | funcion PF_* | unidad
    cfg.metricas = { ...
        'distancia',       'Distancia recorrida',               'Distance_covered',                     'PF_distancia_recorrida',   'cm'; ...
        'ipe',             'IPE (Ideal Path Error)',            'IPE',                                  'PF_ipe',                   'cm*s'; ...
        'rumbo',           'Error de rumbo promedio',           'Average_heading_error',                'PF_error_rumbo_promedio',  'grados'; ...
        'dist_meta',       'Distancia media a la plataforma',   'Average_distance_to_goal',             'PF_dist_media_meta',       'cm'; ...
        'dist_centro',     'Distancia media al centro',         'Average_distance_to_centre_of_maze',   'PF_dist_media_centro',     'cm'; ...
        'centroide',       'Distancia al centroide',            'Distance_to_swim_path_centroid',       'PF_dist_centroide',        'cm'; ...
        'corredor',        '% en el corredor angular',          'Percent_in_angular_corridor',          'PF_pct_corredor',          'fraccion 0-1'; ...
        'anillo',          '% en el anillo (chaining)',         'Percent_in_annulus_zone',              'PF_pct_anillo',            'fraccion 0-1'; ...
        'thigmo_chica',    '% en la zona de pared chica',       'Percent_in_smaller_thigmotaxis_zone',  'PF_pct_thigmo_chica',      'fraccion 0-1'; ...
        'thigmo_completa', '% en la zona de pared completa',    'Percent_in_full_thigmotaxis_zone',     'PF_pct_thigmo_completa',   'fraccion 0-1'; ...
        'cuadrantes',      'Cuadrantes visitados',              'Quadrants_visited',                    'PF_cuadrantes_visitados',  'de 4'; ...
        'cobertura',       'Cobertura de la alberca',           'Percent_of_maze_traversed',            'PF_pct_alberca_recorrida', 'celdas'};
    % colores
    cfg.colores = struct('traj', [0.35 0.45 0.65], 'gris', [0.62 0.62 0.62], 'ok', [0.10 0.65 0.35], 'no', [0.85 0.25 0.20], ...
                         'meta', [0.97 0.78 0.20], 'azul', [0.15 0.40 0.85], 'naranja', [0.95 0.55 0.15], 'morado', [0.60 0.20 0.65]);
    % =====================================================================================

    if nargin < 1, entrada = ''; end
    p = inputParser;
    p.FunctionName = 'Prueba_metricas_PF_v1';
    addParameter(p, 'Metricas', {});
    addParameter(p, 'Guardar', false);
    addParameter(p, 'CarpetaSalida', '');
    addParameter(p, 'Tabla', '');
    addParameter(p, 'Perfil', 'auto');
    addParameter(p, 'RaizProyecto', '');
    addParameter(p, 'Mostrar', true);
    parse(p, varargin{:});
    o = p.Results;

    P = rutas_proyecto(o.RaizProyecto);
    sch = standard_schema();
    for k = 1:size(cfg.metricas, 1)
        if exist(cfg.metricas{k, 4}, 'file') ~= 2
            error('Prueba_metricas_PF_v1:funcion', 'No encuentro %s en el path (CODE/extracted_metrics). Raiz usada: %s', cfg.metricas{k, 4}, P.root);
        end
    end

    % ------------------------------- ensayo -------------------------------
    [archivo, azar] = localizar_ensayo(entrada, P, sch, cfg);
    D = PF_estandarizar_arena(archivo, o.Perfil);
    if D.n == 0
        error('Prueba_metricas_PF_v1:vacio', 'El ensayo %s no tiene ninguna muestra con posicion: no hay nada que dibujar.', archivo);
    end
    idEnsayo = D.id;
    if isempty(idEnsayo), [~, idEnsayo] = fileparts(archivo); end
    if o.Mostrar
        fprintf('\n=== Prueba_metricas_PF_v1 ===\n');
        if azar
            fprintf('Ensayo ALEATORIO: %s\n(para repetirlo: Prueba_metricas_PF_v1(''%s''))\n', idEnsayo, idEnsayo);
        else
            fprintf('Ensayo: %s\n', idEnsayo);
        end
        fprintf('Archivo: %s\n', archivo);
        fprintf('%d muestras con posicion | duracion %.2f s | escala a cm = %g | plataforma %s\n', D.n, D.T(end) - D.T(1), D.escala, ...
            ternario(all(isfinite(D.A.goal)), 'conocida', 'NO conocida (las metricas que la usan dan NaN)'));
    end

    % ------------------------------- tabla del Tabulador (opcional) -------------------------------
    Ttab = [];
    if ~isequal(o.Tabla, false)
        codigoDS = strtok(idEnsayo, '-');
        if isempty(codigoDS), codigoDS = cfg.dataset_aleatorio; end
        try
            Ttab = cargar_tabla_silenciosa(o.Tabla, fullfile(P.analisis, dataset_name_v1(codigoDS)));
        catch
            Ttab = [];
        end
    end

    % ------------------------------- que metricas -------------------------------
    idx = seleccionar_metricas(o.Metricas, cfg.metricas);
    nM = numel(idx);
    Valor = NaN(nM, 1); ValorPF = NaN(nM, 1); ValorTabla = NaN(nM, 1); Estado = strings(nM, 1);
    figs = gobjects(nM, 1);
    for q = 1:nM
        m = idx(q);
        clave = cfg.metricas{m, 1};
        [v, f] = dibujar_metrica(clave, D, cfg);
        Tm = feval(cfg.metricas{m, 4}, D);
        vpf = double(Tm{1, 2});
        vt = valor_de_tabla(Ttab, idEnsayo, cfg.metricas{m, 3});
        iguales = (isnan(v) && isnan(vpf)) || abs(v - vpf) <= cfg.tol_comparacion * max(1, abs(vpf));
        if iguales, Estado(q) = "coincide"; else, Estado(q) = "DIFIERE"; end
        Valor(q) = v; ValorPF(q) = vpf; ValorTabla(q) = vt; figs(q) = f;
        if ~iguales
            warning('Prueba_metricas_PF_v1:difiere', 'La figura de "%s" da %.6g y %s da %.6g: revisar.', cfg.metricas{m, 2}, v, cfg.metricas{m, 4}, vpf);
        end
        pie_figura(f, sprintf('Valor de esta figura: %s %s  |  %s: %s  |  Tabla del Tabulador: %s  |  %s', ...
            fmt(v), cfg.metricas{m, 5}, cfg.metricas{m, 4}, fmt(vpf), ternario(isnan(vt), 'no disponible', fmt(vt)), char(Estado(q))));
    end

    Resumen = table(string(cfg.metricas(idx, 2)), string(cfg.metricas(idx, 5)), Valor, ValorPF, ValorTabla, Estado, ...
        'VariableNames', {'Metrica', 'Unidad', 'Valor_figura', 'Valor_PF', 'Valor_tabla', 'Estado'});
    if o.Mostrar
        fprintf('\n%-36s %14s %14s %14s  %s\n', 'Metrica', 'Valor figura', 'PF_*', 'Tabla', 'Estado');
        for q = 1:nM
            fprintf('%-36s %14s %14s %14s  %s\n', char(Resumen.Metrica(q)), fmt(Valor(q)), fmt(ValorPF(q)), ...
                ternario(isnan(ValorTabla(q)), '-', fmt(ValorTabla(q))), char(Estado(q)));
        end
        if isempty(Ttab)
            fprintf('(No se mostro valor de tabla: no hay tabla del Tabulador disponible o no contiene este ID.)\n');
        end
    end

    % ------------------------------- guardar -------------------------------
    archivos = {};
    if o.Guardar
        carp = char(o.CarpetaSalida);
        if isempty(carp)
            carp = fullfile(P.analisis, dataset_name_v1(strtok(idEnsayo, '-')), cfg.subcarpeta_salida, idEnsayo);
        end
        if ~isfolder(carp), mkdir(carp); end
        for q = 1:nM
            arch = fullfile(carp, sprintf('%s_%02d_%s.png', idEnsayo, idx(q), cfg.metricas{idx(q), 1}));
            try
                exportgraphics(figs(q), arch, 'Resolution', 150);
                archivos{end+1} = arch; %#ok<AGROW>
            catch MEg
                warning('Prueba_metricas_PF_v1:guardar', 'No pude guardar %s (%s).', arch, MEg.message);
            end
        end
        if o.Mostrar, fprintf('Figuras guardadas en: %s\n', carp); end
    end
    if o.Mostrar, fprintf('=== listo ===\n\n'); end
    R = struct('ID', idEnsayo, 'Archivo', archivo, 'Resumen', Resumen, 'Figuras', figs, 'Archivos', {archivos});
end


% =========================================================================================
%                                   LOCALIZAR Y SELECCIONAR
% =========================================================================================

function [archivo, azar] = localizar_ensayo(entrada, P, sch, cfg)
% Devuelve la ruta del .mat. Entrada vacia = ensayo aleatorio del dataset cfg.dataset_aleatorio (carpetas WT y OTHER).
    azar = false;
    if isstring(entrada), entrada = char(entrada); end
    if ~ischar(entrada)
        error('Prueba_metricas_PF_v1:entrada', 'El ID va entre comillas, p. ej. Prueba_metricas_PF_v1(''PF-B6-311-01-01'').');
    end
    if isempty(entrada)
        azar = true;
        L = [];
        for g = 1:numel(sch.groups)
            L = [L; dir(fullfile(P.allraw, sch.groups{g}, [cfg.dataset_aleatorio '-*.mat']))]; %#ok<AGROW>
        end
        if isempty(L)
            error('Prueba_metricas_PF_v1:sinensayos', 'No hay archivos %s-*.mat en %s (carpetas %s). Corre primero el importador.', ...
                cfg.dataset_aleatorio, P.allraw, strjoin(sch.groups, ', '));
        end
        i = randi(numel(L));
        archivo = fullfile(L(i).folder, L(i).name);
        return
    end
    if isfile(entrada), archivo = entrada; return; end
    id = regexprep(entrada, '\.mat$', '');
    for g = 1:numel(sch.groups)
        cand = fullfile(P.allraw, sch.groups{g}, [id '.mat']);
        if isfile(cand), archivo = cand; return; end
    end
    error('Prueba_metricas_PF_v1:noexiste', ['No encuentro el ensayo "%s" en %s (carpetas %s).\n' ...
          'El ID es DATASET-CEPA-RATON-DIA-ENSAYO; en Pathfinder el raton es caja*10+animal, p. ej. PF-B6-311-01-01.'], ...
          entrada, P.allraw, strjoin(sch.groups, ', '));
end

function idx = seleccionar_metricas(sel, tabla)
    n = size(tabla, 1);
    if isempty(sel), idx = 1:n; return; end
    if isnumeric(sel)
        idx = sel(:)';
    else
        sel = cellstr(string(sel));
        idx = zeros(1, numel(sel));
        for k = 1:numel(sel)
            j = find(strcmp(tabla(:, 1), sel{k}), 1);
            if isempty(j)
                error('Prueba_metricas_PF_v1:metrica', 'Metrica desconocida "%s". Claves validas: %s.', sel{k}, strjoin(tabla(:, 1)', ', '));
            end
            idx(k) = j;
        end
    end
    if any(idx < 1 | idx > n | idx ~= round(idx))
        error('Prueba_metricas_PF_v1:metrica', 'Los numeros de metrica van de 1 a %d.', n);
    end
end

function [v, f] = dibujar_metrica(clave, D, cfg)
% Dibuja la metrica pedida. Las que necesitan la plataforma dan una figura de aviso (y NaN) si no se conoce.
    usaMeta = any(strcmp(clave, {'ipe', 'rumbo', 'dist_meta', 'corredor', 'anillo'}));
    if usaMeta && ~all(isfinite(D.A.goal))
        [v, f] = fig_sin_meta(cfg, D, clave);
        return
    end
    switch clave
        case 'distancia',       [v, f] = fig_distancia(cfg, D);
        case 'ipe',             [v, f] = fig_ipe(cfg, D);
        case 'rumbo',           [v, f] = fig_rumbo(cfg, D);
        case 'dist_meta'
            [v, f] = fig_distancia_a_punto(cfg, D, 'Distancia media a la plataforma', D.A.goal, 'plataforma', 'Distancia media a la plataforma', ...
                'Promedio de la distancia de cada muestra al centro de la plataforma', cfg.colores.meta);
        case 'dist_centro'
            [v, f] = fig_distancia_a_punto(cfg, D, 'Distancia media al centro', D.A.centre, 'centro de la alberca', 'Distancia media al centro de la alberca', ...
                'Promedio de la distancia de cada muestra al centro de la alberca (0,0)', cfg.colores.gris);
        case 'centroide'
            [v, f] = fig_distancia_a_punto(cfg, D, 'Distancia al centroide', [mean(D.X) mean(D.Y)], 'centroide de la trayectoria', 'Distancia media al centroide', ...
                'Centroide = (promedio de X, promedio de Y); se promedia la distancia de cada muestra a el (mide cuan concentrado es el nado)', cfg.colores.morado);
        case 'corredor',        [v, f] = fig_corredor(cfg, D);
        case 'anillo',          [v, f] = fig_anillo(cfg, D);
        case 'thigmo_chica',    [v, f] = fig_thigmo(cfg, D, true);
        case 'thigmo_completa', [v, f] = fig_thigmo(cfg, D, false);
        case 'cuadrantes',      [v, f] = fig_cuadrantes(cfg, D);
        case 'cobertura',       [v, f] = fig_cobertura(cfg, D);
        otherwise
            error('Prueba_metricas_PF_v1:clave', 'Clave de metrica desconocida: %s', clave);
    end
end


% =========================================================================================
%                                   FIGURAS (una por metrica)
% =========================================================================================

function [v, f] = fig_distancia(cfg, D)
% Camino coloreado por distancia acumulada, con hitos cada N cm. Se marca (sin sumarlo) el tramo (0,0)->primer punto.
    C = cfg.colores;
    [f, ax] = nueva_figura('Distancia recorrida', false);
    hArena = dibujar_arena(ax, D, cfg);
    if D.n < 2
        paso = 0; acum = zeros(D.n, 1);
    else
        paso = hypot(diff(D.X), diff(D.Y)); acum = [0; cumsum(paso(:))];
    end
    v = sum(paso);
    plot(ax, D.X, D.Y, '-', 'Color', C.gris, 'LineWidth', 0.8, 'HandleVisibility', 'off');
    scatter(ax, D.X, D.Y, 14, acum, 'filled', 'HandleVisibility', 'off');
    colormap(ax, parula(256));
    cb = colorbar(ax, 'Location', 'eastoutside'); cb.Label.String = 'distancia acumulada (cm)';
    if v > 0
        cand = [25 50 100 200 250 500 1000 2000 5000];
        k = find(v ./ cand <= 14, 1, 'first');
        if isempty(k), k = numel(cand); end
        for hito = cand(k):cand(k):floor(v)
            [~, i] = min(abs(acum - hito));
            plot(ax, D.X(i), D.Y(i), 'k.', 'MarkerSize', 16, 'HandleVisibility', 'off');
            text(ax, D.X(i), D.Y(i), sprintf('  %d cm', hito), 'FontSize', 9, 'FontWeight', 'bold');
        end
    end
    L0 = hypot(D.X(1), D.Y(1));
    h0 = plot(ax, [0 D.X(1)], [0 D.Y(1)], ':', 'Color', C.no, 'LineWidth', 2, ...
        'DisplayName', sprintf('tramo (0,0) -> inicio (%.0f cm): lo suma el PF original, aqui NO', L0));
    plot(ax, 0, 0, 'x', 'Color', C.no, 'MarkerSize', 9, 'LineWidth', 1.5, 'HandleVisibility', 'off');
    hs = marcar_inicio_fin(ax, D);
    poner_leyenda(ax, [hArena(:); hs(:); h0]);
    poner_titulos(f, sprintf('Distancia recorrida = %.1f cm', v), ...
        sprintf('Suma de la longitud de cada paso entre muestras consecutivas (%d muestras = %d pasos). Los puntos negros marcan la distancia acumulada.', D.n, max(D.n - 1, 0)));
end

function [v, f] = fig_ipe(cfg, D)
% IPE = (suma de distancias a la plataforma del raton - suma de las de un nado recto a su misma velocidad media) x dt.
    C = cfg.colores;
    [f, ax, axd] = nueva_figura('IPE', true);
    gx = D.A.goal(1); gy = D.A.goal(2);
    if D.n < 2, dist = 0; else, dist = sum(hypot(diff(D.X), diff(D.Y))); end
    dur = D.T(end) - D.T(1);
    if dur ~= 0, vel = dist / dur; else, vel = 0; end
    if D.n < 2, sr = 1; else, sr = dur / (D.n - 1); end
    ideal = hypot(gx - D.X(1), gy - D.Y(1));
    tope = ceil(D.A.goal_diam / 2);
    acum = 0; lista = zeros(0, 1);
    while ideal > tope
        lista(end+1, 1) = ideal; %#ok<AGROW>
        acum = acum + ideal;
        ideal = ideal - vel * sr;
        if acum > 1000000, break; end
    end
    dg = hypot(D.X - gx, D.Y - gy);
    sumaReal = sum(dg);
    v = (sumaReal - acum) * sr;
    if v < 0, v = 0; end

    % --- panel izquierdo: trayectoria, nado ideal y distancias reales que se suman
    hArena = dibujar_arena(ax, D, cfg);
    plot(ax, D.X, D.Y, '-', 'Color', C.gris, 'LineWidth', 0.8, 'HandleVisibility', 'off');
    scatter(ax, D.X, D.Y, 12, D.T - D.T(1), 'filled', 'HandleVisibility', 'off');
    colormap(ax, parula(256));
    cb = colorbar(ax, 'Location', 'eastoutside'); cb.Label.String = 'tiempo (s)';
    ii = unique(round(linspace(1, D.n, min(cfg.n_flechas, D.n))));
    xs = [D.X(ii)'; repmat(gx, 1, numel(ii)); NaN(1, numel(ii))];
    ys = [D.Y(ii)'; repmat(gy, 1, numel(ii)); NaN(1, numel(ii))];
    h1 = plot(ax, xs(:), ys(:), '-', 'Color', [0.98 0.78 0.58], 'LineWidth', 0.9, 'DisplayName', 'distancia real a la plataforma (la que se suma)');
    h2 = plot(ax, [D.X(1) gx], [D.Y(1) gy], '--', 'Color', C.azul, 'LineWidth', 1.8, 'DisplayName', 'nado ideal (linea recta)');
    dirv = [D.X(1) - gx, D.Y(1) - gy];
    if norm(dirv) > 0, u = dirv / norm(dirv); else, u = [0 0]; end
    h3 = gobjects(0);
    if ~isempty(lista)
        jj = unique(round(linspace(1, numel(lista), min(150, numel(lista)))));
        pos = [gx gy] + lista(jj) * u;
        h3 = plot(ax, pos(:, 1), pos(:, 2), '.', 'Color', C.azul, 'MarkerSize', 12, 'DisplayName', 'posiciones del nado ideal (una por muestra)');
    end
    hs = marcar_inicio_fin(ax, D);
    poner_leyenda(ax, [hArena(:); hs(:); h1; h2; h3(:)]);

    % --- panel derecho: distancia a la plataforma en el tiempo; IPE = area naranja - area azul
    t = D.T - D.T(1);
    hold(axd, 'on');
    area(axd, t, dg, 'FaceColor', C.naranja, 'FaceAlpha', 0.35, 'EdgeColor', C.naranja, 'LineWidth', 1.3, 'DisplayName', 'raton (real)');
    if ~isempty(lista)
        area(axd, (0:numel(lista) - 1)' * sr, lista, 'FaceColor', C.azul, 'FaceAlpha', 0.45, 'EdgeColor', C.azul, 'LineWidth', 1.3, 'DisplayName', 'nado ideal');
    end
    xlabel(axd, 'tiempo (s)'); ylabel(axd, 'distancia a la plataforma (cm)'); grid(axd, 'on'); box(axd, 'on');
    legend(axd, 'Location', 'northeast');
    title(axd, sprintf('IPE = (suma real %.0f - suma ideal %.0f) x %.3f s', sumaReal, acum, sr), 'FontSize', 10);
    poner_titulos(f, sprintf('IPE (Ideal Path Error) = %.1f cm*s', v), ...
        sprintf('Compara la distancia a la plataforma del raton con la de un nado recto a su misma velocidad media (%.1f cm/s). IPE = area naranja - area azul (minimo 0).', vel));
end

function [v, f] = fig_rumbo(cfg, D)
% En cada muestra: angulo entre el ultimo paso y la direccion a la plataforma. Se dibujan flechas de ejemplo y la serie de angulos.
    C = cfg.colores;
    [f, ax, axd] = nueva_figura('Error de rumbo', true);
    R = D.A.maze_diam / 2;
    gx = D.A.goal(1); gy = D.A.goal(2); sx = D.X(1);
    serie = zeros(D.n, 1); evaluado = false(D.n, 1);
    actual = 0; ox = 0; oy = 0;
    for k = 1:D.n
        xa = D.X(k); ya = D.Y(k);
        if ox ~= 0 && (xa - ox) ~= 0 && (xa - sx) ~= 0          % condicion heredada de Pathfinder
            actual = abs(angulo_entre([gx - xa, gy - ya], [xa - ox, ya - oy]));
            evaluado(k) = true;
        end
        serie(k) = actual;
        ox = xa; oy = ya;
    end
    v = sum(serie) / D.n;
    nNo = sum(~evaluado);

    hArena = dibujar_arena(ax, D, cfg);
    plot(ax, D.X, D.Y, '-', 'Color', C.gris, 'LineWidth', 0.8, 'HandleVisibility', 'off');
    scatter(ax, D.X(evaluado), D.Y(evaluado), 14, serie(evaluado), 'filled', 'HandleVisibility', 'off');
    colormap(ax, parula(256)); caxis(ax, [0 180]);
    cb = colorbar(ax, 'Location', 'eastoutside'); cb.Label.String = 'error de rumbo (grados)';
    h0 = plot(ax, D.X(~evaluado), D.Y(~evaluado), 'x', 'Color', C.gris, 'MarkerSize', 7, 'LineWidth', 1.2, ...
        'DisplayName', sprintf('sin evaluar (%d): arrastran el valor anterior', nNo));
    idx = find(evaluado);
    if numel(idx) > cfg.n_flechas, idx = idx(round(linspace(1, numel(idx), cfg.n_flechas))); end
    L = 0.14 * R;
    hq = gobjects(0);
    if ~isempty(idx)
        px = D.X(idx); py = D.Y(idx);
        dp = [px - D.X(idx - 1), py - D.Y(idx - 1)];                 % ultimo paso
        dg = [gx - px, gy - py];                                     % hacia la plataforma
        dp = dp ./ max(hypot(dp(:, 1), dp(:, 2)), eps);
        dg = dg ./ max(hypot(dg(:, 1), dg(:, 2)), eps);
        hq(1) = quiver(ax, px, py, dg(:, 1) * L, dg(:, 2) * L, 'AutoScale', 'off', 'Color', C.ok, 'LineWidth', 1.4, 'MaxHeadSize', 0.7, ...
            'DisplayName', 'direccion hacia la plataforma');
        hq(2) = quiver(ax, px, py, dp(:, 1) * L, dp(:, 2) * L, 'AutoScale', 'off', 'Color', 'k', 'LineWidth', 1.4, 'MaxHeadSize', 0.7, ...
            'DisplayName', 'direccion del ultimo paso');
    end
    hs = marcar_inicio_fin(ax, D);
    poner_leyenda(ax, [hArena(:); hs(:); h0; hq(:)]);

    t = D.T - D.T(1);
    hold(axd, 'on');
    plot(axd, t, serie, '-', 'Color', C.azul, 'LineWidth', 1, 'DisplayName', 'error de rumbo en cada muestra');
    plot(axd, t(~evaluado), serie(~evaluado), 'x', 'Color', C.gris, 'MarkerSize', 6, 'DisplayName', 'sin evaluar');
    plot(axd, [t(1) t(end)], [v v], '--', 'Color', C.no, 'LineWidth', 1.8, 'DisplayName', sprintf('promedio = %.1f grados', v));
    ylim(axd, [0 180]); xlabel(axd, 'tiempo (s)'); ylabel(axd, 'angulo (grados): 0 = directo, 180 = de espaldas');
    grid(axd, 'on'); box(axd, 'on'); legend(axd, 'Location', 'best');
    poner_titulos(f, sprintf('Error de rumbo promedio = %.1f grados', v), ...
        'En cada muestra: angulo entre la flecha negra (ultimo paso) y la verde (hacia la plataforma); el resultado es el promedio de todas las muestras.');
end

function [v, f] = fig_distancia_a_punto(cfg, D, nombreFig, punto, etiquetaPunto, titulo1, titulo2, colorPunto)
% Distancia de cada muestra a un punto (plataforma, centro o centroide) y su promedio; anillo punteado = radio promedio.
    C = cfg.colores;
    [f, ax, axd] = nueva_figura(nombreFig, true);
    px = punto(1); py = punto(2);
    dist = hypot(D.X - px, D.Y - py);
    v = mean(dist);
    hArena = dibujar_arena(ax, D, cfg);
    ii = unique(round(linspace(1, D.n, min(2 * cfg.n_flechas, D.n))));
    xs = [D.X(ii)'; repmat(px, 1, numel(ii)); NaN(1, numel(ii))];
    ys = [D.Y(ii)'; repmat(py, 1, numel(ii)); NaN(1, numel(ii))];
    h1 = plot(ax, xs(:), ys(:), '-', 'Color', [0.78 0.78 0.78], 'LineWidth', 0.8, 'DisplayName', 'distancia de una muestra al punto (ejemplos)');
    plot(ax, D.X, D.Y, '-', 'Color', C.gris, 'LineWidth', 0.8, 'HandleVisibility', 'off');
    scatter(ax, D.X, D.Y, 14, dist, 'filled', 'HandleVisibility', 'off');
    colormap(ax, parula(256));
    cb = colorbar(ax, 'Location', 'eastoutside'); cb.Label.String = 'distancia al punto (cm)';
    th = linspace(0, 2 * pi, 361);
    h2 = plot(ax, px + v * cos(th), py + v * sin(th), '--', 'Color', C.no, 'LineWidth', 1.8, 'DisplayName', sprintf('radio = promedio = %.1f cm', v));
    h3 = plot(ax, px, py, 'd', 'MarkerFaceColor', colorPunto, 'MarkerEdgeColor', 'k', 'MarkerSize', 10, 'DisplayName', etiquetaPunto);
    hs = marcar_inicio_fin(ax, D);
    poner_leyenda(ax, [hArena(:); hs(:); h3; h1; h2]);
    t = D.T - D.T(1);
    hold(axd, 'on');
    area(axd, t, dist, 'FaceColor', C.azul, 'FaceAlpha', 0.30, 'EdgeColor', C.azul, 'LineWidth', 1.2, 'DisplayName', 'distancia en cada muestra');
    plot(axd, [t(1) t(end)], [v v], '--', 'Color', C.no, 'LineWidth', 1.8, 'DisplayName', sprintf('promedio = %.1f cm', v));
    xlabel(axd, 'tiempo (s)'); ylabel(axd, 'distancia (cm)'); grid(axd, 'on'); box(axd, 'on'); legend(axd, 'Location', 'best');
    poner_titulos(f, sprintf('%s = %.1f cm', titulo1, v), titulo2);
end

function [v, f] = fig_corredor(cfg, D)
% Corredor angular de Pathfinder: la region sombreada es la regla EXACTA (atand de la pendiente desde el inicio), incluidas sus rarezas.
    C = cfg.colores;
    [f, ax] = nueva_figura('Corredor angular', false);
    R = D.A.maze_diam / 2;
    gx = D.A.goal(1); gy = D.A.goal(2); sx = D.X(1); sy = D.Y(1);
    if (gx - sx) ~= 0, arco = atand((gy - sy) / (gx - sx)); else, arco = 0; end
    lim_sup = arco + D.A.corridor_width / 2;
    lim_inf = arco - D.A.corridor_width / 2;
    cuenta = 0; ox = 0; evaluado = false(D.n, 1); dentro = false(D.n, 1);
    for k = 1:D.n
        xa = D.X(k); ya = D.Y(k);
        if ox ~= 0 && (xa - ox) ~= 0 && (xa - sx) ~= 0          % condicion heredada de Pathfinder
            ang = atand((ya - sy) / (xa - sx));
            evaluado(k) = true;
            if lim_inf <= ang && ang <= lim_sup
                cuenta = cuenta + 1; dentro(k) = true;
            end
        end
        ox = xa;
    end
    v = cuenta / D.n;

    % region que la regla da por buena (se evalua la misma desigualdad en una cuadricula de puntos)
    g = linspace(-1.06 * R, 1.06 * R, 320);
    [GX, GY] = meshgrid(g, g);
    angG = atand((GY - sy) ./ (GX - sx));
    reg = angG >= lim_inf & angG <= lim_sup & hypot(GX, GY) <= R;
    rgb = cat(3, 0.15 * ones(size(reg)), 0.65 * ones(size(reg)), 0.55 * ones(size(reg)));
    image(ax, g, g, rgb, 'AlphaData', 0.28 * double(reg));
    set(ax, 'YDir', 'normal'); hold(ax, 'on');
    hArena = dibujar_arena(ax, D, cfg);
    s = [-2 * R, 2 * R];
    for a = [arco, lim_inf, lim_sup]                      % solo se dibujan las rectas que atand puede alcanzar (|angulo| <= 90)
        if abs(a) <= 90
            plot(ax, sx + s * cosd(a), sy + s * sind(a), '--', 'Color', [0.1 0.45 0.4], 'LineWidth', ternario(a == arco, 1.6, 1), 'HandleVisibility', 'off');
        end
    end
    plot(ax, D.X, D.Y, '-', 'Color', C.gris, 'LineWidth', 0.7, 'HandleVisibility', 'off');
    hA = plot(ax, D.X(dentro), D.Y(dentro), '.', 'Color', C.ok, 'MarkerSize', 12, 'DisplayName', sprintf('dentro (%d)', cuenta));
    hB = plot(ax, D.X(evaluado & ~dentro), D.Y(evaluado & ~dentro), '.', 'Color', C.no, 'MarkerSize', 12, 'DisplayName', sprintf('fuera (%d)', sum(evaluado & ~dentro)));
    hC = plot(ax, D.X(~evaluado), D.Y(~evaluado), 'x', 'Color', C.gris, 'MarkerSize', 6, 'DisplayName', sprintf('sin evaluar (%d): cuentan en el total', sum(~evaluado)));
    hR = patch(ax, NaN, NaN, [0.15 0.65 0.55], 'FaceAlpha', 0.28, 'EdgeColor', 'none', 'DisplayName', 'region que PF da por buena');
    hs = marcar_inicio_fin(ax, D);
    poner_leyenda(ax, [hArena(:); hs(:); hR; hA; hB; hC]);
    poner_titulos(f, sprintf('%% en el corredor angular = %.3f  (%.1f %%)', v, 100 * v), ...
        sprintf('Cuenta la muestra si atand((y-y0)/(x-x0)) desde el inicio esta en [%.1f, %.1f] grados (recta inicio-plataforma %.1f, +/-%g). Total = %d muestras.', ...
        lim_inf, lim_sup, arco, D.A.corridor_width / 2, D.n));
end

function [v, f] = fig_anillo(cfg, D)
% Anillo centrado en el centro de la alberca, de radio = distancia centro-plataforma y ancho chaining_radius.
    dc  = hypot(D.X - D.A.centre(1), D.Y - D.A.centre(2));
    dgc = hypot(D.A.centre(1) - D.A.goal(1), D.A.centre(2) - D.A.goal(2));
    rmin = dgc - D.A.chaining_radius / 2;
    rmax = dgc + D.A.chaining_radius / 2;
    dentro = dc >= rmin & dc <= rmax;
    v = sum(dentro) / D.n;
    [f, ~] = figura_zona_radial(cfg, D, '% en el anillo (chaining)', max(rmin, 0), rmax, dentro, dgc, sprintf('radio del anillo = distancia centro-plataforma = %.1f cm', dgc), ...
        sprintf('%% en el anillo = %.3f  (%.1f %%)', v, 100 * v), ...
        sprintf('Anillo centrado en la alberca: radio %.1f cm (centro-plataforma) +/- %g cm. Cuenta la muestra cuya distancia al centro cae dentro del anillo.', dgc, D.A.chaining_radius / 2));
end

function [v, f] = fig_thigmo(cfg, D, chica)
% Banda pegada a la pared: chica = ancho thigmo_zone/2; completa = ancho thigmo_zone.
    R = D.A.maze_diam / 2;
    dc = hypot(D.X - D.A.centre(1), D.Y - D.A.centre(2));
    if chica
        ancho = D.A.thigmo_zone / 2; nombre = '% en la zona de pared chica';
    else
        ancho = D.A.thigmo_zone; nombre = '% en la zona de pared completa';
    end
    rmin = R - ancho;
    dentro = dc > rmin;
    v = sum(dentro) / D.n;
    [f, ~] = figura_zona_radial(cfg, D, nombre, rmin, R, dentro, NaN, '', ...
        sprintf('%s = %.3f  (%.1f %%)', nombre, v, 100 * v), ...
        sprintf('Banda de %g cm pegada a la pared (distancia al centro > %g cm). Cuenta la muestra que cae dentro de la banda.', ancho, rmin));
end

function [f, ax] = figura_zona_radial(cfg, D, nombreFig, rmin, rmax, dentro, rExtra, etiquetaExtra, titulo1, titulo2)
% Dibuja una corona (rmin..rmax) centrada en la alberca y colorea las muestras segun esten dentro o fuera.
    C = cfg.colores;
    [f, ax] = nueva_figura(nombreFig, false);
    hArena = dibujar_arena(ax, D, cfg);
    th = linspace(0, 2 * pi, 361);
    hz = fill(ax, [rmax * cos(th), rmin * cos(fliplr(th))], [rmax * sin(th), rmin * sin(fliplr(th))], C.azul, ...
        'FaceAlpha', 0.25, 'EdgeColor', 'none', 'DisplayName', sprintf('zona (de %.1f a %.1f cm del centro)', rmin, rmax));
    plot(ax, rmin * cos(th), rmin * sin(th), '-', 'Color', C.azul, 'LineWidth', 1, 'HandleVisibility', 'off');
    plot(ax, rmax * cos(th), rmax * sin(th), '-', 'Color', C.azul, 'LineWidth', 1, 'HandleVisibility', 'off');
    hx = gobjects(0);
    if ~isnan(rExtra)
        hx = plot(ax, rExtra * cos(th), rExtra * sin(th), ':', 'Color', C.azul, 'LineWidth', 1.4, 'DisplayName', etiquetaExtra);
    end
    plot(ax, D.X, D.Y, '-', 'Color', C.gris, 'LineWidth', 0.7, 'HandleVisibility', 'off');
    hA = plot(ax, D.X(dentro), D.Y(dentro), '.', 'Color', C.ok, 'MarkerSize', 12, 'DisplayName', sprintf('dentro (%d)', sum(dentro)));
    hB = plot(ax, D.X(~dentro), D.Y(~dentro), '.', 'Color', C.no, 'MarkerSize', 12, 'DisplayName', sprintf('fuera (%d)', sum(~dentro)));
    plot(ax, 0, 0, '+', 'Color', C.gris, 'MarkerSize', 9, 'HandleVisibility', 'off');
    hs = marcar_inicio_fin(ax, D);
    poner_leyenda(ax, [hArena(:); hs(:); hz; hx(:); hA; hB]);
    poner_titulos(f, titulo1, [titulo2 sprintf(' Total = %d muestras.', D.n)]);
end

function [v, f] = fig_cuadrantes(cfg, D)
% Cuatro cuadrantes alrededor del centro: verde = al menos una muestra, rojo = ninguna.
    C = cfg.colores;
    [f, ax] = nueva_figura('Cuadrantes visitados', false);
    R = D.A.maze_diam / 2;
    cx = D.A.centre(1); cy = D.A.centre(2);
    m1 = D.X >= cx & D.Y >= cy;  m2 = D.X < cx & D.Y >= cy;
    m3 = D.X >= cx & D.Y < cy;   m4 = D.X < cx & D.Y < cy;
    vis = [any(m1) any(m2) any(m3) any(m4)];
    npt = [sum(m1) sum(m2) sum(m3) sum(m4)];
    v = sum(double(vis));
    g = linspace(-1.06 * R, 1.06 * R, 320);
    [GX, GY] = meshgrid(g, g);
    Qid = 1 * (GX >= cx & GY >= cy) + 2 * (GX < cx & GY >= cy) + 3 * (GX >= cx & GY < cy) + 4 * (GX < cx & GY < cy);
    visP = vis(Qid);
    rgb = cat(3, 0.85 * double(~visP) + 0.15 * double(visP), 0.25 * double(~visP) + 0.70 * double(visP), 0.25 * double(~visP) + 0.35 * double(visP));
    image(ax, g, g, rgb, 'AlphaData', 0.25 * double(hypot(GX, GY) <= R));
    set(ax, 'YDir', 'normal'); hold(ax, 'on');
    hArena = dibujar_arena(ax, D, cfg);
    plot(ax, [-R R], [cy cy], 'k:', 'LineWidth', 1, 'HandleVisibility', 'off');
    plot(ax, [cx cx], [-R R], 'k:', 'LineWidth', 1, 'HandleVisibility', 'off');
    plot(ax, D.X, D.Y, '-', 'Color', C.traj, 'LineWidth', 1.1, 'HandleVisibility', 'off');
    centros = 0.55 * R * [1 1; -1 1; 1 -1; -1 -1];
    nombres = {'arriba-derecha', 'arriba-izquierda', 'abajo-derecha', 'abajo-izquierda'};
    for k = 1:4
        text(ax, centros(k, 1), centros(k, 2), sprintf('%s\n%s\n%d muestras', nombres{k}, ternario(vis(k), 'VISITADO', 'NO visitado'), npt(k)), ...
            'HorizontalAlignment', 'center', 'FontSize', 10, 'FontWeight', 'bold', 'Color', ternario(vis(k), [0.05 0.45 0.2], [0.7 0.1 0.1]));
    end
    hs = marcar_inicio_fin(ax, D);
    poner_leyenda(ax, [hArena(:); hs(:)]);
    poner_titulos(f, sprintf('Cuadrantes visitados = %d de 4', v), ...
        'Un cuadrante cuenta si tiene al menos una muestra (X>=0 / X<0 y Y>=0 / Y<0 respecto al centro). Verde = visitado, rojo = no.');
end

function [v, f] = fig_cobertura(cfg, D)
% Rejilla de 11 x 11 celdas sobre el cuadrado de la alberca (celdas centradas en multiplos del paso); se cuentan celdas UNICAS visitadas.
    C = cfg.colores;
    [f, ax] = nueva_figura('Cobertura de la alberca', false);
    R  = D.A.maze_diam / 2;
    cx = D.A.centre(1); cy = D.A.centre(2);
    spread = abs((cx + R) - (cx - R));
    a = abs(cx - R); b = abs(cy - R);
    nx = redondeo_py(((D.X - a) / spread) * 10);
    ny = redondeo_py(((D.Y - b) / spread) * 10);
    celdas = unique([nx ny], 'rows');
    nCel = size(celdas, 1);
    v = nCel;
    if v > 100, v = 100; end                                  % tope de Pathfinder
    paso = spread / 10;
    cxC = a + celdas(:, 1) * paso;                            % centro de cada celda visitada
    cyC = b + celdas(:, 2) * paso;
    hArena = dibujar_arena(ax, D, cfg);
    bordesX = a + (-10.5:1:0.5) * paso;
    bordesY = b + (-10.5:1:0.5) * paso;
    for k = 1:numel(bordesX)
        plot(ax, [bordesX(k) bordesX(k)], [bordesY(1) bordesY(end)], '-', 'Color', [0.8 0.8 0.8], 'LineWidth', 0.6, 'HandleVisibility', 'off');
        plot(ax, [bordesX(1) bordesX(end)], [bordesY(k) bordesY(k)], '-', 'Color', [0.8 0.8 0.8], 'LineWidth', 0.6, 'HandleVisibility', 'off');
    end
    h = paso / 2;
    hC = patch(ax, [cxC' - h; cxC' + h; cxC' + h; cxC' - h], [cyC' - h; cyC' - h; cyC' + h; cyC' + h], C.ok, ...
        'FaceAlpha', 0.35, 'EdgeColor', [0.3 0.3 0.3], 'DisplayName', sprintf('celdas visitadas (%d de %d)', nCel, (numel(bordesX) - 1)^2));
    plot(ax, D.X, D.Y, '-', 'Color', C.traj, 'LineWidth', 1.1, 'HandleVisibility', 'off');
    plot(ax, D.X, D.Y, '.', 'Color', C.traj, 'MarkerSize', 6, 'HandleVisibility', 'off');
    lim = R + paso / 2 + 2;
    xlim(ax, [-lim lim]); ylim(ax, [-lim lim]);
    hs = marcar_inicio_fin(ax, D);
    poner_leyenda(ax, [hArena(:); hs(:); hC]);
    poner_titulos(f, sprintf('Cobertura de la alberca = %d celdas', v), ...
        sprintf('Celdas unicas visitadas de la rejilla de 11 x 11 (%d celdas, tope 100): cada celda cuenta aunque solo tenga una muestra. Las de la orilla quedan medio fuera de la alberca.', 11 * 11));
end

function [v, f] = fig_sin_meta(cfg, D, clave)
% Figura de aviso cuando la metrica necesita la plataforma y el ensayo no la tiene (la funcion PF_* tambien da NaN).
    [f, ax] = nueva_figura(['Sin plataforma: ' clave], false);
    dibujar_arena(ax, D, cfg);
    plot(ax, D.X, D.Y, '-', 'Color', cfg.colores.traj, 'LineWidth', 1.1);
    text(ax, 0, 0, sprintf('Este ensayo no tiene plataforma conocida\n(arena.goal_x / goal_y = NaN).\nLa metrica no se puede calcular.'), ...
        'HorizontalAlignment', 'center', 'FontSize', 12, 'FontWeight', 'bold', 'Color', cfg.colores.no, 'BackgroundColor', 'w');
    poner_titulos(f, ['Metrica no calculable: ' clave], 'Sin plataforma conocida en este ensayo');
    v = NaN;
end


% =========================================================================================
%                                   AYUDAS DE DIBUJO
% =========================================================================================

function [f, ax, axd] = nueva_figura(nombre, dos)
% Figura con un eje principal (la alberca) y, si dos = true, un eje secundario a la derecha (serie en el tiempo).
    if dos
        f = figure('Color', 'w', 'Name', nombre, 'NumberTitle', 'off', 'Position', [40 60 1350 700]);
        ax  = axes('Parent', f, 'Position', [0.04 0.19 0.52 0.64]);
        axd = axes('Parent', f, 'Position', [0.64 0.21 0.34 0.56]);
    else
        f = figure('Color', 'w', 'Name', nombre, 'NumberTitle', 'off', 'Position', [100 60 780 830]);
        ax = axes('Parent', f, 'Position', [0.07 0.17 0.78 0.67]);
        axd = [];
    end
end

function h = dibujar_arena(ax, D, cfg)
% Circulo de la alberca y plataforma. Devuelve el handle de la plataforma (vacio si no se conoce).
    hold(ax, 'on');
    R = D.A.maze_diam / 2;
    th = linspace(0, 2 * pi, 361);
    plot(ax, R * cos(th), R * sin(th), '-', 'Color', [0.15 0.15 0.15], 'LineWidth', 1.6, 'HandleVisibility', 'off');
    h = gobjects(0);
    if all(isfinite(D.A.goal))
        r = D.A.goal_diam / 2;
        h = fill(ax, D.A.goal(1) + r * cos(th), D.A.goal(2) + r * sin(th), cfg.colores.meta, 'EdgeColor', 'k', 'LineWidth', 1, ...
            'DisplayName', sprintf('plataforma (%g cm)', D.A.goal_diam));
    end
    axis(ax, 'equal');
    xlim(ax, 1.06 * [-R R]); ylim(ax, 1.06 * [-R R]);
    set(ax, 'XTick', [], 'YTick', [], 'Box', 'on');
end

function h = marcar_inicio_fin(ax, D)
    h = gobjects(0);
    h(1) = plot(ax, D.X(1), D.Y(1), 'o', 'MarkerFaceColor', [0.10 0.70 0.30], 'MarkerEdgeColor', 'k', 'MarkerSize', 10, 'DisplayName', 'inicio');
    h(2) = plot(ax, D.X(end), D.Y(end), 's', 'MarkerFaceColor', [0.85 0.20 0.20], 'MarkerEdgeColor', 'k', 'MarkerSize', 9, 'DisplayName', 'final');
end

function poner_leyenda(ax, h)
    h = h(isgraphics(h));
    if isempty(h), return; end
    legend(ax, h, 'Location', 'southoutside', 'Orientation', 'horizontal', 'Box', 'off', 'FontSize', 9, 'Interpreter', 'none');
end

function poner_titulos(f, linea1, linea2)
    annotation(f, 'textbox', [0.03 0.915 0.94 0.07], 'String', linea1, 'EdgeColor', 'none', 'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'middle', 'FontSize', 15, 'FontWeight', 'bold', 'Interpreter', 'none');
    annotation(f, 'textbox', [0.03 0.845 0.94 0.07], 'String', linea2, 'EdgeColor', 'none', 'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'top', 'FontSize', 10.5, 'Color', [0.25 0.25 0.25], 'Interpreter', 'none');
end

function pie_figura(f, texto)
    annotation(f, 'textbox', [0.03 0.005 0.94 0.05], 'String', texto, 'EdgeColor', 'none', 'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'middle', 'FontSize', 10, 'Color', [0.2 0.2 0.2], 'Interpreter', 'none');
end


% =========================================================================================
%                                   CALCULO Y VARIOS
% =========================================================================================

function a = angulo_entre(v1, v2)
% Angulo (grados, 0 a 180) entre dos vectores; igual que en PF_error_rumbo_promedio.
    a = acosd(min(max(dot(unitario(v1), unitario(v2)), -1), 1));
end

function u = unitario(v)
    n = norm(v);
    if n == 0, u = [0 0]; else, u = v / n; end
end

function r = redondeo_py(x)
% Redondeo de Python (los empates .5 van al par), como en PF_pct_alberca_recorrida.
    r = round(x);
    empate = abs(x - fix(x)) == 0.5;
    r(empate) = 2 * round(x(empate) / 2);
end

function s = fmt(x)
    if isnan(x), s = 'NaN'; else, s = sprintf('%.6g', x); end
end

function vt = valor_de_tabla(T, id, columna)
% Valor de la metrica para este ID en la tabla del Tabulador (NaN si no hay tabla, ID o columna).
    vt = NaN;
    if isempty(T) || ~istable(T), return; end
    if ~ismember('ID', T.Properties.VariableNames) || ~ismember(columna, T.Properties.VariableNames), return; end
    i = find(string(T.ID) == string(id), 1);
    if isempty(i), return; end
    x = T.(columna)(i);
    if isnumeric(x) || islogical(x), vt = double(x); end
end

function T = cargar_tabla_silenciosa(entrada, carpetaPF)
% Igual que cargar_tabla de Comparar_Pathfinder_Original_v2 pero sin imprimir; si algo falla, el llamador lo ignora.
    if istable(entrada), T = entrada; return; end
    entrada = char(entrada);
    if isempty(entrada)
        L = dir(fullfile(carpetaPF, 'Tabla_Metricas_*.mat'));
        if isempty(L), error('Prueba_metricas_PF_v1:sintabla', 'Sin tablas en %s.', carpetaPF); end
        [~, i] = max([L.datenum]);
        entrada = fullfile(L(i).folder, L(i).name);
    elseif ~isfile(entrada)
        error('Prueba_metricas_PF_v1:tabla', 'No encuentro la tabla "%s".', entrada);
    end
    [~, ~, ext] = fileparts(entrada);
    switch lower(ext)
        case '.mat'
            S = load(entrada);
            if ~isfield(S, 'Tabla'), error('Prueba_metricas_PF_v1:mat', 'El .mat no contiene la variable Tabla.'); end
            T = S.Tabla;
        case {'.xlsx', '.xls'}
            T = readtable(entrada, 'Sheet', 'Metricas');
        otherwise
            error('Prueba_metricas_PF_v1:tabla', 'Entrada no reconocida.');
    end
end

function P = rutas_proyecto(raiz)
% Rutas del proyecto (Proyecto/CODE/analysis) y path de CODE/analysis, CODE/common y CODE/extracted_metrics.
    aqui = fileparts(mfilename('fullpath'));
    if nargin < 1 || isempty(raiz), raiz = fileparts(fileparts(aqui)); end
    raiz = char(raiz);
    P.root = raiz;
    P.code = fullfile(raiz, 'CODE');
    addpath(aqui);
    addpath(fullfile(P.code, 'common'));
    sch = standard_schema();
    P.allraw = fullfile(raiz, 'DATA', sch.dir_all);
    P.resultados = fullfile(raiz, 'RESULTADOS');
    P.analisis = fullfile(P.resultados, ['An' char(225) 'lisis_M' char(233) 'tricas_PF']);   % Analisis_Metricas_PF con acentos
    if isfolder(fullfile(P.code, 'extracted_metrics')), addpath(genpath(fullfile(P.code, 'extracted_metrics'))); end
end

function r = ternario(cond, a, b)
    if cond, r = a; else, r = b; end
end
