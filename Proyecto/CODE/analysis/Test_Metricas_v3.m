function R = Test_Metricas_v3(varargin)
%TEST_METRICAS_V3  Verificacion VISUAL de cada metrica sobre una o varias trayectorias + registro en Excel.
%
%   PARA QUE SIRVE
%     Por cada trayectoria y por cada funcion de metrica de extracted_metrics (12 de Pathfinder PF_* + 22 de RODA_*)
%     genera UNA figura: a la izquierda la alberca con la trayectoria y la CONSTRUCCION geometrica de la metrica
%     (p. ej. IPE: el recorrido real y el nado ideal), a la derecha una minitabla con el valor de la funcion, el valor
%     recalculado por la figura y las cantidades intermedias, para que TU confirmes a ojo que el numero tiene sentido.
%     Ademas mantiene un Excel de control (una fila por trayectoria) con una columna final de Comentarios.
%
%   USO
%     Test_Metricas_v3('PF-B6-311-07-03');
%     Test_Metricas_v3('PF-B6-311-01-01', 'PF-B6-311-09-01');            varias trayectorias seguidas
%     TTest_Metricas_v3('PF-B6-311-07-03');est_Metricas_v3('PF-B6-311-01-01', 'Familias', 'PF');             solo las 12 de Pathfinder
%     Test_Metricas_v3('PF-B6-311-01-01', 'Metricas', {'IPE','RODA_Focus'});   solo algunas (nombres de columna)
%     R = Test_Metricas_v3(...);                                          devuelve R.Resumen y rutas
%
%   OPCIONES (pares nombre-valor, despues de los IDs)
%     'Familias'      'TODAS'   'TODAS' | 'PF' | 'RODA'
%     'Metricas'      {}        lista de columnas a dibujar (vacio = todas las de las familias elegidas)
%     'Guardar'       true      guarda cada figura como PNG en <CarpetaSalida>/Figuras/<ID>/
%     'Excel'         true      actualiza el registro Excel
%     'VerFiguras'    true      false = las guarda y las cierra sin mostrarlas
%     'CarpetaSalida' ''        vacio = RESULTADOS/Analisis_Metricas_PF/Test_Metricas
%     'Perfil'        'auto'    perfil de arena (igual que PF_estandarizar_arena)
%     'RecortarRODA'  true      false = RODA usa la trayectoria completa (sin quitar los puntos finales sobre la plataforma)
%     'RegenerarGlosario' false true = vuelve a escribir el Excel del glosario (por defecto solo se crea si no existe)
%     'RaizProyecto'  ''        vacio = se deduce de la ubicacion de este archivo
%     'Mostrar'       true      imprime resumen en consola
%
%   EXCEL DE CONTROL  (<CarpetaSalida>/Test_Metricas_Registro.xlsx, hoja Registro)
%     Una fila por ID. Si corres X, luego Y, luego X otra vez: quedan 2 filas (X y Y); la de X se actualiza en su lugar y
%     SE CONSERVA lo que hayas escrito en la columna Comentarios. Columnas: ID, Ultima_corrida, Dataset, Fase, N_puntos,
%     Duracion_s, las metricas, Metricas_que_difieren y, siempre al final, Comentarios. CIERRA el Excel antes de correr.
%
%   NOTA SOBRE "coincide / DIFIERE"
%     Compara la funcion del proyecto contra un recalculo hecho dentro de la figura. Es una ayuda, no la prueba: la
%     validacion real es que TU veas que la construccion dibujada corresponde a la definicion de la metrica.
%     Para las metricas de elipse (centro, radios, inclinacion) el recalculo usa la misma elipse que RODA; lo que se
%     verifica a ojo es que la elipse dibujada envuelve la trayectoria.
%
%   CAMBIOS DE LA v3 RESPECTO A LA v2
%     - Figuras: cuadricula, ejes en cm y diametro de la alberca (como las demas graficas circulares). Leyenda debajo de los ejes.
%     - Se quita de la figura de distancia el tramo (0,0)->inicio; sigue en la minitabla para comparar con el PF original.
%     - Figuras RODA: circulo punteado con el UMBRAL DE RECORTE (1.5 x radio de plataforma, desde el centro) y opcion 'RecortarRODA'.
%     - Figura nueva (PF): Heading_resultant_error = rumbo de la SUMA VECTORIAL de las flechas (auxiliar: no es una funcion de extracted_metrics).
%     - L_max: se marca el punto de cruce del lazo y se explica mejor. Efficiency y Dmin_plat: aviso del efecto del recorte.
%     - Glosario de metricas: se crea UNA vez en <CarpetaSalida>/Glosario de metricas/Glosario_Metricas.xlsx (opcion 'RegenerarGlosario').
%
%   Requiere MATLAB R2021a o posterior. No ejecutado por el autor de este archivo.

    % ------------------------------- IDs y opciones -------------------------------
    optNames = {'Familias', 'Metricas', 'Guardar', 'Excel', 'VerFiguras', 'CarpetaSalida', 'RaizProyecto', 'Perfil', 'Mostrar', 'RecortarRODA', 'RegenerarGlosario'};
    ids = {};
    k = 1;
    while k <= numel(varargin)
        a = varargin{k};
        if (ischar(a) || (isstring(a) && isscalar(a))) && any(strcmpi(char(a), optNames)), break; end
        if iscell(a), ids = [ids, cellstr(string(a(:)'))]; else, ids{end+1} = char(a); end %#ok<AGROW>
        k = k + 1;
    end
    if isempty(ids), error('Test_Metricas_v3:ids', 'Indica al menos un ID, p. ej. Test_Metricas_v3(''PF-B6-311-01-01'').'); end
    p = inputParser;
    p.FunctionName = 'Test_Metricas_v3';
    addParameter(p, 'Familias', 'TODAS');
    addParameter(p, 'Metricas', {});
    addParameter(p, 'Guardar', true);
    addParameter(p, 'Excel', true);
    addParameter(p, 'VerFiguras', true);
    addParameter(p, 'CarpetaSalida', '');
    addParameter(p, 'RaizProyecto', '');
    addParameter(p, 'Perfil', 'auto');
    addParameter(p, 'Mostrar', true);
    addParameter(p, 'RecortarRODA', true);
    addParameter(p, 'RegenerarGlosario', false);
    parse(p, varargin{k:end});
    o = p.Results;
    fam = upper(char(o.Familias));
    if ~ismember(fam, {'TODAS', 'PF', 'RODA'}), error('Test_Metricas_v3:familias', '''Familias'' debe ser ''TODAS'', ''PF'' o ''RODA''.'); end

    P = rutas_proyecto(o.RaizProyecto);
    sch = standard_schema();

    % ------------------------------- registro de metricas -------------------------------
    % columna | funcion | titulo | unidad
    regPF = { ...
        'Distance_covered',                    'PF_distancia_recorrida',   'Distancia recorrida',                 'cm'; ...
        'IPE',                                 'PF_ipe',                   'IPE (Ideal Path Error)',              'cm*s'; ...
        'Average_heading_error',               'PF_error_rumbo_promedio',  'Error de rumbo promedio',             'grados'; ...
        'Heading_resultant_error',             '',                         'Rumbo de la suma de flechas (auxiliar)', 'grados'; ...
        'Average_distance_to_goal',            'PF_dist_media_meta',       'Distancia media a la plataforma',     'cm'; ...
        'Average_distance_to_centre_of_maze',  'PF_dist_media_centro',     'Distancia media al centro',           'cm'; ...
        'Distance_to_swim_path_centroid',      'PF_dist_centroide',        'Distancia media al centroide',        'cm'; ...
        'Percent_in_angular_corridor',         'PF_pct_corredor',          '% en el corredor angular',            'fraccion 0-1'; ...
        'Percent_in_annulus_zone',             'PF_pct_anillo',            '% en el anillo (chaining)',           'fraccion 0-1'; ...
        'Percent_in_smaller_thigmotaxis_zone', 'PF_pct_thigmo_chica',      '% en zona de pared chica',            'fraccion 0-1'; ...
        'Percent_in_full_thigmotaxis_zone',    'PF_pct_thigmo_completa',   '% en zona de pared completa',         'fraccion 0-1'; ...
        'Quadrants_visited',                   'PF_cuadrantes_visitados',  'Cuadrantes visitados',                'de 4'; ...
        'Percent_of_maze_traversed',           'PF_pct_alberca_recorrida', 'Cobertura de la alberca',             'celdas'};
    if strcmp(fam, 'RODA'), regPF = regPF(1:0, :); end
    regRODA = cell(0, 6);
    if ~strcmp(fam, 'PF')
        regRODA = RODA_registro_metricas();      % columna | funcion | unidad | familia | que mide | simbolo
    end
    if ~isempty(o.Metricas)
        sel = cellstr(string(o.Metricas));
        regPF = regPF(ismember(regPF(:, 1), sel), :);
        if ~isempty(regRODA), regRODA = regRODA(ismember(regRODA(:, 1), sel), :); end
    end
    if isempty(regPF) && isempty(regRODA), error('Test_Metricas_v3:vacio', 'Ninguna metrica coincide con las opciones.'); end
    faltan = {};
    for q = 1:size(regPF, 1), if ~isempty(regPF{q, 2}) && exist(regPF{q, 2}, 'file') ~= 2, faltan{end+1} = regPF{q, 2}; end, end %#ok<AGROW>
    for nm = {'PF_estandarizar_arena', 'fase_experimento_v2'}
        if exist(nm{1}, 'file') ~= 2, faltan{end+1} = nm{1}; end %#ok<AGROW>
    end
    if ~isempty(regRODA)
        for nm = {'RODA_metricas_trayectoria', 'RODA_config_proyecto', 'RODA_cargar_datos', 'RODA_elipse_minima', 'RODA_simplificar', 'RODA_perfil_velocidad'}
            if exist(nm{1}, 'file') ~= 2, faltan{end+1} = nm{1}; end %#ok<AGROW>
        end
    end
    if ~isempty(faltan), error('Test_Metricas_v3:funciones', 'No encuentro en el path: %s (CODE/extracted_metrics y CODE/common).', strjoin(faltan, ', ')); end

    carpBase = char(o.CarpetaSalida);
    if isempty(carpBase), carpBase = fullfile(P.analisis, 'Test_Metricas'); end
    if (o.Guardar || o.Excel) && ~isfolder(carpBase), mkdir(carpBase); end
    xlsx = fullfile(carpBase, 'Test_Metricas_Registro.xlsx');
    if o.Excel
        try
            generar_glosario(carpBase, o.RegenerarGlosario, o.Mostrar);
        catch MEg
            warning('Test_Metricas_v3:glosario', 'No pude crear el glosario (%s).', MEg.message);
        end
    end

    % ------------------------------- una trayectoria tras otra -------------------------------
    Resumen = table();
    for q = 1:numel(ids)
        try
            [fila, Rq, nFig] = procesar_id(ids{q}, o, P, sch, regPF, regRODA, carpBase);
            Resumen = [Resumen; Rq]; %#ok<AGROW>
            if o.Excel
                try
                    actualizar_excel(xlsx, fila, regPF, regRODA);
                    if o.Mostrar, fprintf('Excel actualizado: %s\n', xlsx); end
                catch MEx
                    warning('Test_Metricas_v3:excel', 'No pude actualizar el Excel (%s). Cierralo si esta abierto y vuelve a correr ese ID.', MEx.message);
                end
            end
            if o.Mostrar
                nd = sum(startsWith(Rq.Estado, 'DIFIERE') | startsWith(Rq.Estado, 'FUNCION') | startsWith(Rq.Estado, 'ERROR'));
                fprintf('%s: %d figuras | metricas con problema: %d\n', ids{q}, nFig, nd);
            end
        catch ME
            warning('Test_Metricas_v3:id', 'Se omite "%s": %s', ids{q}, ME.message);
        end
    end
    if o.Mostrar && ~isempty(Resumen), disp(Resumen); end
    R = struct('Resumen', Resumen, 'Excel', xlsx, 'Carpeta', carpBase);
    if nargout == 0, clear R; end
end


% =========================================================================================
%                                  PROCESO DE UNA TRAYECTORIA
% =========================================================================================

function [fila, Rq, nFig] = procesar_id(id, o, P, sch, regPF, regRODA, carpBase)
    archivo = localizar(id, P, sch);
    D = PF_estandarizar_arena(archivo, o.Perfil);
    if D.n == 0, error('El ensayo no tiene muestras con posicion.'); end
    idE = D.id;
    if isempty(idE), [~, idE] = fileparts(archivo); end
    partes = strsplit(idE, '-');
    dataset = upper(partes{1});
    dia = NaN;
    if numel(partes) >= 5, dia = str2double(partes{4}); end
    probe = false;
    try, S = load(archivo, 'probe'); probe = logical(S.probe(1)); catch, end %#ok<NOCOM>
    fase = string(fase_experimento_v2(dataset, dia, probe));
    carpFig = fullfile(carpBase, 'Figuras', idE);
    if o.Guardar && ~isfolder(carpFig), mkdir(carpFig); end
    fprintf('\n=== %s | %d muestras | %.1f s | %s ===\n', idE, D.n, D.T(end) - D.T(1), char(fase));

    cols = {}; vals = []; estados = strings(0, 1); nombres = strings(0, 1); funcs = strings(0, 1); unid = strings(0, 1); vfig = [];
    difieren = {};
    nFig = 0;

    % ---------------- Pathfinder ----------------
    for r = 1:size(regPF, 1)
        col = regPF{r, 1}; fn = regPF{r, 2}; titulo = regPF{r, 3}; unidad = regPF{r, 4};
        vf = NaN; errf = ''; aux = isempty(fn);
        if ~aux
            try, Tm = feval(fn, D); vf = double(Tm{1, 2}); catch ME, errf = ME.message; end
        end
        vd = NaN; estado = '';
        [f, axs] = crear_figura(o.VerFiguras);
        try
            [vd, filas, sub, serie, tol] = dib_pf(axs.main, D, col);
            if aux, vf = vd; end
            [estado, ok] = cerrar_figura(f, axs, idE, titulo, unidad, sub, vf, vd, tol, filas, serie, errf, aux);
            nFig = nFig + 1;
            if ~ok, difieren{end+1} = col; end %#ok<AGROW>
            guardar_figura(f, o, carpFig, nFig, col);
        catch ME
            estado = ['ERROR: ' ME.message]; difieren{end+1} = col; %#ok<AGROW>
            warning('Test_Metricas_v3:figura', '%s: %s', col, ME.message);
            if isgraphics(f), close(f); end
        end
        cols{end+1} = col; vals(end+1) = vf; vfig(end+1) = vd; estados(end+1) = string(estado); %#ok<AGROW>
        nombres(end+1) = string(titulo); funcs(end+1) = string(fn); unid(end+1) = string(unidad); %#ok<AGROW>
    end

    % ---------------- RODA ----------------
    nPtsRoda = NaN;
    if ~isempty(regRODA)
        regAll = RODA_registro_metricas();
        cfg = RODA_config_proyecto(D);
        [vr, ~, rinfo] = RODA_metricas_trayectoria(D, 'Extras', true, 'Recortar', logical(o.RecortarRODA));
        nPtsRoda = rinfo.n_puntos;
        pts = RODA_cargar_datos([D.T(:), D.X(:), D.Y(:)], 'Config', cfg, 'Recortar', logical(o.RecortarRODA), 'Set', 0);
        E = RODA_elipse_minima(pts, 'Preprocesar', false, 'Config', cfg);
        for r = 1:size(regRODA, 1)
            col = regRODA{r, 1}; fn = regRODA{r, 2}; unidad = regRODA{r, 3}; simb = regRODA{r, 6};
            titulo = [regRODA{r, 5}];
            titulo = [simb ' - ' strrep(strrep(col, 'RODA_', ''), '_', ' ')];
            j = find(strcmp(regAll(:, 1), col), 1);
            vf = vr(j); errf = '';
            if isfield(rinfo.errores, simb), errf = rinfo.errores.(simb); end
            vd = NaN; estado = '';
            [f, axs] = crear_figura(o.VerFiguras);
            try
                [vd, filas, sub, serie, tol] = dib_roda(axs.main, D, simb, pts, cfg, E, logical(o.RecortarRODA));
                [estado, ok] = cerrar_figura(f, axs, idE, titulo, unidad, sub, vf, vd, tol, filas, serie, errf, false);
                nFig = nFig + 1;
                if ~ok, difieren{end+1} = col; end %#ok<AGROW>
                guardar_figura(f, o, carpFig, nFig, col);
            catch ME
                estado = ['ERROR: ' ME.message]; difieren{end+1} = col; %#ok<AGROW>
                warning('Test_Metricas_v3:figura', '%s: %s', col, ME.message);
                if isgraphics(f), close(f); end
            end
            cols{end+1} = col; vals(end+1) = vf; vfig(end+1) = vd; estados(end+1) = string(estado); %#ok<AGROW>
            nombres(end+1) = string(titulo); funcs(end+1) = string(fn); unid(end+1) = string(unidad); %#ok<AGROW>
        end
    end

    Rq = table(repmat(string(idE), numel(cols), 1), string(cols(:)), nombres(:), funcs(:), unid(:), vals(:), vfig(:), estados(:), ...
        'VariableNames', {'ID', 'Columna', 'Metrica', 'Funcion', 'Unidad', 'Valor_funcion', 'Valor_figura', 'Estado'});

    % fila para el Excel
    fila = table(string(idE), string(datestr(now, 'yyyy-mm-dd HH:MM:SS')), string(dataset), fase, D.n, D.T(end) - D.T(1), ... %#ok<TNOW1,DATST>
        'VariableNames', {'ID', 'Ultima_corrida', 'Dataset', 'Fase', 'N_puntos', 'Duracion_s'});
    for q = 1:numel(cols), fila.(cols{q}) = vals(q); end
    if ~isempty(regRODA), fila.RODA_N_puntos = nPtsRoda; fila.RODA_recorte_activo = double(logical(o.RecortarRODA)); end
    fila.Metricas_que_difieren = string(strjoin(difieren, ', '));
end

function archivo = localizar(id, P, sch)
    id = char(id);
    if isfile(id), archivo = id; return; end
    id = regexprep(id, '\.mat$', '');
    for g = 1:numel(sch.groups)
        cand = fullfile(P.allraw, sch.groups{g}, [id '.mat']);
        if isfile(cand), archivo = cand; return; end
    end
    error('No encuentro el ensayo "%s" en %s (carpetas %s).', id, P.allraw, strjoin(sch.groups, ', '));
end

function guardar_figura(f, o, carpFig, k, col)
    if o.Guardar
        arch = fullfile(carpFig, sprintf('%02d_%s.png', k, col));
        try
            exportgraphics(f, arch, 'Resolution', 130);
        catch
            try, saveas(f, arch); catch, end %#ok<NOCOM>
        end
    end
    if ~o.VerFiguras, close(f); end
end


% =========================================================================================
%                                        EXCEL
% =========================================================================================

function actualizar_excel(xlsx, fila, regPF, regRODA) %#ok<INUSD>
% Una fila por ID: si existe se actualiza en su lugar (conservando Comentarios); si no, se agrega abajo.
    T = table();
    if isfile(xlsx)
        try, T = readtable(xlsx, 'Sheet', 'Registro', 'TextType', 'string'); catch, T = table(); end %#ok<NOCOM>
    end
    textCols = {'ID', 'Ultima_corrida', 'Dataset', 'Fase', 'Metricas_que_difieren', 'Comentarios'};
    if height(T) > 0
        for q = 1:numel(textCols)
            c = textCols{q};
            if ~ismember(c, T.Properties.VariableNames), T.(c) = strings(height(T), 1); continue; end
            v = T.(c);
            if isnumeric(v) || islogical(v)
                s = string(v); s(isnan(double(v))) = ""; T.(c) = s;
            else
                s = string(v); s(ismissing(s)) = ""; T.(c) = s;
            end
        end
    else
        T = table();
    end
    if height(T) == 0
        T = fila; T.Comentarios = "";
    else
        nuevas = setdiff(fila.Properties.VariableNames, T.Properties.VariableNames, 'stable');
        for q = 1:numel(nuevas)
            if isstring(fila.(nuevas{q})), T.(nuevas{q}) = strings(height(T), 1); else, T.(nuevas{q}) = nan(height(T), 1); end
        end
        idx = find(T.ID == fila.ID, 1);
        if isempty(idx)
            nuevaFila = T(1, :);
            for q = 1:width(T)
                v = T.Properties.VariableNames{q};
                if isstring(T.(v)), nuevaFila.(v) = ""; else, nuevaFila.(v) = NaN; end
                if ismember(v, fila.Properties.VariableNames), nuevaFila.(v) = fila.(v); end
            end
            T = [T; nuevaFila];
        else
            for q = 1:width(fila)
                v = fila.Properties.VariableNames{q};
                T.(v)(idx) = fila.(v);
            end
        end
    end
    T = movevars(T, 'Metricas_que_difieren', 'Before', 'Comentarios');
    T = movevars(T, 'Comentarios', 'After', width(T));
    writetable(T, xlsx, 'Sheet', 'Registro', 'WriteMode', 'overwritesheet');
end


% =========================================================================================
%                                 FIGURA: ESTRUCTURA COMUN
% =========================================================================================

function [f, axs] = crear_figura(ver)
    if ver, vis = 'on'; else, vis = 'off'; end
    f = figure('Color', 'w', 'Position', [30 50 1350 680], 'NumberTitle', 'off', 'Visible', vis);
    axs.main  = axes('Parent', f, 'Position', [0.06 0.24 0.44 0.60]);
    axs.tabla = axes('Parent', f, 'Position', [0.56 0.40 0.42 0.45]);
    axs.serie = axes('Parent', f, 'Position', [0.60 0.10 0.36 0.22]);
end

function [estado, ok] = cerrar_figura(f, axs, idE, titulo, unidad, sub, vf, vd, tol, filas, serie, errf, aux)
    if aux
        ok = true; estado = 'auxiliar (sin funcion)';
    elseif ~isempty(errf)
        ok = false; estado = ['FUNCION FALLO: ' errf];
    else
        ok = comparar(vd, vf, tol);
        if ok, estado = 'coincide'; else, estado = 'DIFIERE'; end
    end
    est = estado;
    if numel(est) > 38, est = [est(1:35) '...']; end
    cab = {'>> Valor de la funcion', fmt(vf), true; '>> Recalculado en la figura', fmt(vd), true; '>> Estado', est, true};
    F = [cab; [filas, repmat({false}, size(filas, 1), 1)]];
    dibujar_minitabla(axs.tabla, F);
    if isempty(serie)
        delete(axs.serie);
        set(axs.tabla, 'Position', [0.56 0.10 0.42 0.75]);
    else
        dibujar_serie(axs.serie, serie);
    end
    lg = legend(axs.main, 'Location', 'none', 'Box', 'off', 'FontSize', 8, 'Interpreter', 'none');
    try, set(lg, 'NumColumns', 2); catch, end %#ok<NOCOM>
    set(lg, 'Units', 'normalized', 'Position', [0.02 0.005 0.52 0.13]);
    poner_titulos(f, sprintf('%s   |   %s = %s %s', idE, titulo, fmt(vf), unidad), sub);
end

function ok = comparar(vd, vf, tol)
    if isequaln(vd, vf), ok = true; return; end
    if isnan(vd) || isnan(vf) || isinf(vd) || isinf(vf), ok = false; return; end
    ok = abs(vd - vf) <= tol + 1e-9 * abs(vf);
end

function dibujar_minitabla(ax, filas)
    set(ax, 'Visible', 'off', 'XLim', [0 1], 'YLim', [0 1], 'YDir', 'reverse');
    hold(ax, 'on');
    n = size(filas, 1);
    h = min(0.07, 0.97 / (n + 1));
    fill(ax, [0 1 1 0], [0 0 h h], [0.20 0.25 0.35], 'EdgeColor', 'none');
    text(ax, 0.02, h / 2, 'Concepto', 'Color', 'w', 'FontWeight', 'bold', 'VerticalAlignment', 'middle', 'FontSize', 10);
    text(ax, 0.98, h / 2, 'Valor', 'Color', 'w', 'FontWeight', 'bold', 'VerticalAlignment', 'middle', 'HorizontalAlignment', 'right', 'FontSize', 10);
    for i = 1:n
        y0 = i * h;
        if filas{i, 3}
            fill(ax, [0 1 1 0], [y0 y0 y0 + h y0 + h], [1.00 0.93 0.62], 'EdgeColor', 'none');
            pesoF = 'bold';
        else
            if mod(i, 2) == 0, fill(ax, [0 1 1 0], [y0 y0 y0 + h y0 + h], [0.95 0.95 0.95], 'EdgeColor', 'none'); end
            pesoF = 'normal';
        end
        text(ax, 0.02, y0 + h / 2, char(fmt(filas{i, 1})), 'Interpreter', 'none', 'VerticalAlignment', 'middle', 'FontSize', 10, 'FontWeight', pesoF);
        text(ax, 0.98, y0 + h / 2, char(fmt(filas{i, 2})), 'Interpreter', 'none', 'VerticalAlignment', 'middle', 'HorizontalAlignment', 'right', 'FontSize', 10, 'FontWeight', pesoF);
    end
end

function dibujar_serie(ax, s)
    hold(ax, 'on');
    if isfield(s, 'area') && s.area
        area(ax, s.t, s.y, 'FaceColor', [0.95 0.55 0.15], 'FaceAlpha', 0.35, 'EdgeColor', [0.95 0.55 0.15], 'DisplayName', s.l);
    else
        plot(ax, s.t, s.y, '-', 'Color', [0.15 0.40 0.85], 'LineWidth', 1.2, 'DisplayName', s.l);
    end
    if isfield(s, 'y2')
        area(ax, s.t2, s.y2, 'FaceColor', [0.15 0.40 0.85], 'FaceAlpha', 0.40, 'EdgeColor', [0.15 0.40 0.85], 'DisplayName', s.l2);
    end
    if isfield(s, 'h')
        plot(ax, [s.t(1) s.t(end)], [s.h s.h], '--', 'Color', [0.85 0.2 0.2], 'LineWidth', 1.6, 'DisplayName', s.hl);
    end
    xlabel(ax, 'tiempo (s)'); ylabel(ax, s.yl); grid(ax, 'on'); box(ax, 'on');
    legend(ax, 'Location', 'best', 'Box', 'off', 'FontSize', 8, 'Interpreter', 'none');
end

function poner_titulos(f, linea1, linea2)
    annotation(f, 'textbox', [0.02 0.92 0.96 0.07], 'String', linea1, 'EdgeColor', 'none', 'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'middle', 'FontSize', 15, 'FontWeight', 'bold', 'Interpreter', 'none');
    annotation(f, 'textbox', [0.02 0.86 0.96 0.07], 'String', linea2, 'EdgeColor', 'none', 'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'top', 'FontSize', 10.5, 'Color', [0.25 0.25 0.25], 'Interpreter', 'none');
end

function base_arena(ax, D)
% Alberca, plataforma, trayectoria completa (gris), inicio y final.
    hold(ax, 'on');
    R = D.A.maze_diam / 2;
    th = linspace(0, 2 * pi, 361);
    plot(ax, R * cos(th), R * sin(th), '-', 'Color', [0.15 0.15 0.15], 'LineWidth', 1.6, 'HandleVisibility', 'off');
    if all(isfinite(D.A.goal))
        r = D.A.goal_diam / 2;
        fill(ax, D.A.goal(1) + r * cos(th), D.A.goal(2) + r * sin(th), [0.97 0.78 0.20], 'EdgeColor', 'k', 'LineWidth', 1, ...
            'DisplayName', sprintf('plataforma (%g cm)', D.A.goal_diam));
    end
    plot(ax, D.X, D.Y, '-', 'Color', [0.62 0.62 0.62], 'LineWidth', 0.8, 'DisplayName', 'trayectoria completa');
    plot(ax, D.X(1), D.Y(1), 'o', 'MarkerFaceColor', [0.10 0.70 0.30], 'MarkerEdgeColor', 'k', 'MarkerSize', 9, 'DisplayName', 'inicio');
    plot(ax, D.X(end), D.Y(end), 's', 'MarkerFaceColor', [0.85 0.20 0.20], 'MarkerEdgeColor', 'k', 'MarkerSize', 8, 'DisplayName', 'final');
    axis(ax, 'equal');
    xlim(ax, 1.06 * [-R R]); ylim(ax, 1.06 * [-R R]);
    paso = R / 5; tk = -R:paso:R;
    set(ax, 'XTick', tk, 'YTick', tk, 'Box', 'on', 'FontSize', 8);
    grid(ax, 'on'); set(ax, 'GridAlpha', 0.25, 'Layer', 'bottom');
    xlabel(ax, sprintf('x (cm)   |   alberca: diametro %g cm, radio %g cm   |   cuadricula cada %g cm', 2 * R, R, paso), 'FontSize', 8);
    ylabel(ax, 'y (cm)', 'FontSize', 8);
end

function h = pl(ax, x, y, spec, varargin)
% plot que solo entra a la leyenda si trae DisplayName
    if any(strcmp(varargin, 'DisplayName'))
        h = plot(ax, x, y, spec, varargin{:});
    else
        h = plot(ax, x, y, spec, varargin{:}, 'HandleVisibility', 'off');
    end
end


% =========================================================================================
%                          PATHFINDER: CONSTRUCCION DE CADA METRICA
% =========================================================================================

function [vd, filas, sub, serie, tol] = dib_pf(ax, D, col)
    R = D.A.maze_diam / 2; g = D.A.goal; n = D.n; serie = []; tol = 1e-9;
    t = D.T - D.T(1);
    th = linspace(0, 2 * pi, 361);
    azul = [0.15 0.40 0.85]; rojo = [0.85 0.20 0.20]; verde = [0.10 0.65 0.35];
    switch col
        case 'Distance_covered'
            base_arena(ax, D);
            if n < 2, paso = 0; acum = zeros(n, 1); else, paso = hypot(diff(D.X), diff(D.Y)); acum = [0; cumsum(paso(:))]; end
            vd = sum(paso);
            scatter(ax, D.X, D.Y, 16, acum, 'filled', 'HandleVisibility', 'off');
            colormap(ax, parula(256)); cb = colorbar(ax, 'Location', 'eastoutside'); cb.Label.String = 'distancia acumulada (cm)';
            for hh = vd * [0.25 0.5 0.75]
                [~, i] = min(abs(acum - hh));
                pl(ax, D.X(i), D.Y(i), 'k.', 'MarkerSize', 16);
                text(ax, D.X(i), D.Y(i), sprintf('  %.0f cm', hh), 'FontSize', 9, 'FontWeight', 'bold');
            end
            L0 = hypot(D.X(1), D.Y(1));
            serie = struct('t', t, 'y', acum, 'l', 'distancia acumulada', 'yl', 'cm');
            filas = {'Muestras (n)', n; 'Pasos (n-1)', max(n - 1, 0); 'Suma de pasos (cm)', vd; ...
                     'Paso medio (cm)', mean(paso); 'Paso maximo (cm)', max(paso); ...
                     'Tramo (0,0)->inicio, no sumado (cm)', L0; 'PF original sumaria (cm)', vd + L0};
            sub = 'Suma de la longitud de cada paso entre muestras consecutivas. Los puntos negros marcan 25, 50 y 75 % del recorrido. (El tramo (0,0)->inicio solo aparece en la tabla.)';

        case 'IPE'
            base_arena(ax, D);
            if n < 2, dist = 0; else, dist = sum(hypot(diff(D.X), diff(D.Y))); end
            dur = D.T(end) - D.T(1);
            if dur ~= 0, vel = dist / dur; else, vel = 0; end
            if n < 2, sr = 1; else, sr = dur / (n - 1); end
            ideal = hypot(g(1) - D.X(1), g(2) - D.Y(1));
            d0 = ideal; tope = ceil(D.A.goal_diam / 2);
            acum = 0; lista = zeros(0, 1);
            while ideal > tope
                lista(end+1, 1) = ideal; %#ok<AGROW>
                acum = acum + ideal;
                ideal = ideal - vel * sr;
                if acum > 1000000, break; end
            end
            dg = hypot(D.X - g(1), D.Y - g(2));
            sumaReal = sum(dg);
            vd = max((sumaReal - acum) * sr, 0);
            ii = unique(round(linspace(1, n, min(25, n))));
            xs = [D.X(ii)'; repmat(g(1), 1, numel(ii)); NaN(1, numel(ii))];
            ys = [D.Y(ii)'; repmat(g(2), 1, numel(ii)); NaN(1, numel(ii))];
            pl(ax, xs(:), ys(:), '-', 'Color', [0.98 0.78 0.58], 'LineWidth', 0.9, 'DisplayName', 'distancia real a la plataforma (se suma)');
            pl(ax, [D.X(1) g(1)], [D.Y(1) g(2)], '--', 'Color', azul, 'LineWidth', 1.8, 'DisplayName', 'nado ideal (recta)');
            dirv = [D.X(1) - g(1), D.Y(1) - g(2)];
            if norm(dirv) > 0, u = dirv / norm(dirv); else, u = [0 0]; end
            if ~isempty(lista)
                jj = unique(round(linspace(1, numel(lista), min(150, numel(lista)))));
                pos = g + lista(jj) * u;
                pl(ax, pos(:, 1), pos(:, 2), '.', 'Color', azul, 'MarkerSize', 12, 'DisplayName', 'posiciones del nado ideal (una por muestra)');
            end
            serie = struct('t', t, 'y', dg, 'l', 'raton (real)', 'yl', 'distancia a plataforma (cm)', 'area', true);
            if ~isempty(lista), serie.t2 = (0:numel(lista) - 1)' * sr; serie.y2 = lista; serie.l2 = 'nado ideal'; end
            filas = {'Velocidad media (cm/s)', vel; 'Tiempo entre muestras dt (s)', sr; 'Distancia inicio-plataforma d0 (cm)', d0; ...
                     'Tope = ceil(radio plataforma) (cm)', tope; 'Terminos del nado ideal', numel(lista); ...
                     'Suma distancias real (cm)', sumaReal; 'Suma distancias ideal (cm)', acum; 'IPE = (real - ideal)*dt', vd};
            sub = 'IPE = area naranja (raton) - area azul (nado recto a la misma velocidad media). Si el ideal llega a la plataforma antes, la diferencia crece.';

        case 'Average_heading_error'
            gx = g(1); gy = g(2); sx = D.X(1);
            ang = zeros(n, 1); ev = false(n, 1); actual = 0; ox = 0; oy = 0;
            for k = 1:n
                xa = D.X(k); ya = D.Y(k);
                if ox ~= 0 && (xa - ox) ~= 0 && (xa - sx) ~= 0
                    actual = abs(angulo_entre([gx - xa, gy - ya], [xa - ox, ya - oy])); ev(k) = true;
                end
                ang(k) = actual; ox = xa; oy = ya;
            end
            vd = sum(ang) / n;
            base_arena(ax, D);
            scatter(ax, D.X(ev), D.Y(ev), 14, ang(ev), 'filled', 'HandleVisibility', 'off');
            colormap(ax, parula(256)); caxis(ax, [0 180]); cb = colorbar(ax, 'Location', 'eastoutside'); cb.Label.String = 'error de rumbo (grados)';
            pl(ax, D.X(~ev), D.Y(~ev), 'x', 'Color', [0.5 0.5 0.5], 'MarkerSize', 7, 'DisplayName', sprintf('sin evaluar (%d): arrastran el valor previo', sum(~ev)));
            idx = find(ev);
            if numel(idx) > 25, idx = idx(round(linspace(1, numel(idx), 25))); end
            if ~isempty(idx)
                Lf = 0.14 * R;
                px = D.X(idx); py = D.Y(idx);
                dp = [px - D.X(idx - 1), py - D.Y(idx - 1)]; dg = [gx - px, gy - py];
                dp = dp ./ max(hypot(dp(:, 1), dp(:, 2)), eps); dg = dg ./ max(hypot(dg(:, 1), dg(:, 2)), eps);
                quiver(ax, px, py, dg(:, 1) * Lf, dg(:, 2) * Lf, 'AutoScale', 'off', 'Color', verde, 'LineWidth', 1.4, 'MaxHeadSize', 0.7, 'DisplayName', 'direccion a la plataforma');
                quiver(ax, px, py, dp(:, 1) * Lf, dp(:, 2) * Lf, 'AutoScale', 'off', 'Color', 'k', 'LineWidth', 1.4, 'MaxHeadSize', 0.7, 'DisplayName', 'direccion del ultimo paso');
            end
            serie = struct('t', t, 'y', ang, 'l', 'error de rumbo por muestra', 'yl', 'grados (0 = directo)', 'h', vd, 'hl', sprintf('promedio %.1f', vd));
            filas = {'Muestras (n)', n; 'Muestras evaluadas', sum(ev); 'Muestras sin evaluar', sum(~ev); 'Promedio (grados)', vd; ...
                     'Minimo / maximo (grados)', sprintf('%.1f / %.1f', min(ang), max(ang))};
            sub = 'En cada muestra: angulo entre la flecha negra (ultimo paso) y la verde (hacia la plataforma); se promedian todas (las no evaluadas arrastran el valor previo).';

        case 'Heading_resultant_error'
            gx = g(1); gy = g(2); sx = D.X(1);
            ev = false(n, 1); uP = zeros(n, 2); uG = zeros(n, 2); ox = 0; oy = 0;
            for k = 1:n
                xa = D.X(k); ya = D.Y(k);
                if ox ~= 0 && (xa - ox) ~= 0 && (xa - sx) ~= 0
                    ev(k) = true; uP(k, :) = unitario([xa - ox, ya - oy]); uG(k, :) = unitario([gx - xa, gy - ya]);
                end
                ox = xa; oy = ya;
            end
            ne = sum(ev);
            A = sum(uP(ev, :), 1); B = sum(uG(ev, :), 1);
            if ne > 0 && norm(A) > 0 && norm(B) > 0, vd = angulo_entre(A, B); else, vd = NaN; end
            cosk = sum(uP .* uG, 2);
            alin = mean(cosk(ev));
            base_arena(ax, D);
            idx = find(ev);
            if numel(idx) > 25, idx = idx(round(linspace(1, numel(idx), 25))); end
            Lf = 0.10 * R;
            if ~isempty(idx)
                quiver(ax, D.X(idx), D.Y(idx), uG(idx, 1) * Lf, uG(idx, 2) * Lf, 'AutoScale', 'off', 'Color', [0.65 0.85 0.7], 'LineWidth', 1.0, 'MaxHeadSize', 0.7, 'DisplayName', 'flechas a la plataforma (ejemplos)');
                quiver(ax, D.X(idx), D.Y(idx), uP(idx, 1) * Lf, uP(idx, 2) * Lf, 'AutoScale', 'off', 'Color', [0.6 0.6 0.6], 'LineWidth', 1.0, 'MaxHeadSize', 0.7, 'DisplayName', 'flechas del ultimo paso (ejemplos)');
            end
            if ne > 0 && norm(A) > 0 && norm(B) > 0
                Ln = 0.85 * R; a1 = A / norm(A); b1 = B / norm(B);
                quiver(ax, 0, 0, b1(1) * Ln, b1(2) * Ln, 0, 'Color', verde, 'LineWidth', 3, 'MaxHeadSize', 0.4, 'DisplayName', 'suma de flechas a la plataforma');
                quiver(ax, 0, 0, a1(1) * Ln, a1(2) * Ln, 0, 'Color', 'k', 'LineWidth', 3, 'MaxHeadSize', 0.4, 'DisplayName', 'suma de flechas del movimiento');
            end
            serie = struct('t', t(ev), 'y', cosk(ev), 'l', 'cos(error) por muestra', 'yl', 'coseno (1 = directo)', 'h', alin, 'hl', sprintf('alineacion media %.2f', alin));
            filas = {'Muestras evaluadas', ne; 'Suma flechas movimiento |A| (de ne)', norm(A); 'Suma flechas a la plataforma |B| (de ne)', norm(B); ...
                     'Persistencia del rumbo |A|/ne (0 a 1)', norm(A) / max(ne, 1); 'Alineacion media = promedio cos(error)', alin; ...
                     'Error del rumbo resultante (grados)', vd; 'Error de rumbo promedio, para comparar (grados)', mean(acosd(min(max(cosk(ev), -1), 1)))};
            sub = 'Suma vectorial de las flechas unitarias: negra = ultimo paso, verde = hacia la plataforma. Se muestra el angulo entre ambas sumas. Metrica AUXILIAR (no es una funcion del proyecto).';

        case 'Average_distance_to_goal'
            [vd, filas, serie] = dib_dist(ax, D, g, 'plataforma', [0.97 0.78 0.20]);
            sub = 'Promedio de la distancia de cada muestra al centro de la plataforma. El circulo rojo tiene como radio ese promedio.';
        case 'Average_distance_to_centre_of_maze'
            [vd, filas, serie] = dib_dist(ax, D, D.A.centre, 'centro de la alberca', [0.6 0.6 0.6]);
            sub = 'Promedio de la distancia de cada muestra al centro de la alberca (0,0).';
        case 'Distance_to_swim_path_centroid'
            [vd, filas, serie] = dib_dist(ax, D, [mean(D.X) mean(D.Y)], 'centroide del camino', [0.6 0.2 0.65]);
            sub = 'Centroide = (media de X, media de Y). Se promedia la distancia de cada muestra a el: mide cuan concentrado es el nado.';

        case 'Percent_in_angular_corridor'
            sx = D.X(1); sy = D.Y(1);
            if (g(1) - sx) ~= 0, arco = atand((g(2) - sy) / (g(1) - sx)); else, arco = 0; end
            ls = arco + D.A.corridor_width / 2; li = arco - D.A.corridor_width / 2;
            cuenta = 0; ox = 0; ev = false(n, 1); dentro = false(n, 1);
            for k = 1:n
                xa = D.X(k); ya = D.Y(k);
                if ox ~= 0 && (xa - ox) ~= 0 && (xa - sx) ~= 0
                    an = atand((ya - sy) / (xa - sx)); ev(k) = true;
                    if li <= an && an <= ls, cuenta = cuenta + 1; dentro(k) = true; end
                end
                ox = xa;
            end
            vd = cuenta / n;
            gg = linspace(-1.06 * R, 1.06 * R, 320);
            [GX, GY] = meshgrid(gg, gg);
            angG = atand((GY - sy) ./ (GX - sx));
            reg = angG >= li & angG <= ls & hypot(GX, GY) <= R;
            hold(ax, 'on');
            image(ax, gg, gg, cat(3, 0.15 * ones(size(reg)), 0.65 * ones(size(reg)), 0.55 * ones(size(reg))), 'AlphaData', 0.28 * double(reg));
            set(ax, 'YDir', 'normal');
            base_arena(ax, D);
            for a = [arco li ls]
                if abs(a) <= 90, pl(ax, sx + [-2 * R 2 * R] * cosd(a), sy + [-2 * R 2 * R] * sind(a), '--', 'Color', [0.1 0.45 0.4], 'LineWidth', 1); end
            end
            pl(ax, D.X(dentro), D.Y(dentro), '.', 'Color', verde, 'MarkerSize', 12, 'DisplayName', sprintf('dentro (%d)', cuenta));
            pl(ax, D.X(ev & ~dentro), D.Y(ev & ~dentro), '.', 'Color', rojo, 'MarkerSize', 12, 'DisplayName', sprintf('fuera (%d)', sum(ev & ~dentro)));
            pl(ax, D.X(~ev), D.Y(~ev), 'x', 'Color', [0.5 0.5 0.5], 'MarkerSize', 6, 'DisplayName', sprintf('sin evaluar (%d), cuentan en el total', sum(~ev)));
            filas = {'Muestras (n)', n; 'Dentro del corredor', cuenta; 'Fuera', sum(ev & ~dentro); 'Sin evaluar', sum(~ev); ...
                     'Angulo recta inicio-plataforma (grados)', arco; 'Limites del corredor (grados)', sprintf('[%.1f, %.1f]', li, ls); 'Dentro / n', vd};
            sub = 'Cuenta la muestra si atand((y-y0)/(x-x0)) desde el inicio cae en el pasillo (region sombreada; regla exacta de Pathfinder, incluidas sus rarezas).';

        case 'Percent_in_annulus_zone'
            dc = hypot(D.X - D.A.centre(1), D.Y - D.A.centre(2));
            dgc = hypot(D.A.centre(1) - g(1), D.A.centre(2) - g(2));
            rmin = dgc - D.A.chaining_radius / 2; rmax = dgc + D.A.chaining_radius / 2;
            dentro = dc >= rmin & dc <= rmax;
            vd = sum(dentro) / n;
            zona_radial(ax, D, max(rmin, 0), rmax, dentro);
            filas = {'Radio del anillo = dist. centro-plataforma (cm)', dgc; 'Ancho del anillo (cm)', D.A.chaining_radius; ...
                     'Rango de distancias al centro (cm)', sprintf('[%.1f, %.1f]', rmin, rmax); 'Muestras dentro', sum(dentro); 'Muestras (n)', n; 'Dentro / n', vd};
            sub = 'Anillo centrado en la alberca con radio = distancia centro-plataforma. Cuenta la muestra cuya distancia al centro cae dentro del anillo.';

        case {'Percent_in_smaller_thigmotaxis_zone', 'Percent_in_full_thigmotaxis_zone'}
            if strcmp(col, 'Percent_in_smaller_thigmotaxis_zone'), ancho = D.A.thigmo_zone / 2; else, ancho = D.A.thigmo_zone; end
            dc = hypot(D.X - D.A.centre(1), D.Y - D.A.centre(2));
            rmin = R - ancho; dentro = dc > rmin;
            vd = sum(dentro) / n;
            zona_radial(ax, D, rmin, R, dentro);
            filas = {'Ancho de la banda (cm)', ancho; 'Distancia minima al centro para contar (cm)', rmin; 'Muestras dentro', sum(dentro); 'Muestras (n)', n; 'Dentro / n', vd};
            sub = sprintf('Banda de %g cm pegada a la pared (distancia al centro > %g cm). Cuenta la muestra que cae dentro de la banda.', ancho, rmin);

        case 'Quadrants_visited'
            cx = D.A.centre(1); cy = D.A.centre(2);
            m = {D.X >= cx & D.Y >= cy, D.X < cx & D.Y >= cy, D.X >= cx & D.Y < cy, D.X < cx & D.Y < cy};
            vis = cellfun(@any, m); npt = cellfun(@sum, m);
            vd = sum(double(vis));
            gg = linspace(-1.06 * R, 1.06 * R, 320);
            [GX, GY] = meshgrid(gg, gg);
            Q = 1 * (GX >= cx & GY >= cy) + 2 * (GX < cx & GY >= cy) + 3 * (GX >= cx & GY < cy) + 4 * (GX < cx & GY < cy);
            vp = vis(Q);
            hold(ax, 'on');
            image(ax, gg, gg, cat(3, 0.85 * double(~vp) + 0.15 * double(vp), 0.25 * double(~vp) + 0.70 * double(vp), 0.25 * double(~vp) + 0.35 * double(vp)), ...
                'AlphaData', 0.25 * double(hypot(GX, GY) <= R));
            set(ax, 'YDir', 'normal');
            base_arena(ax, D);
            pl(ax, [-R R], [cy cy], 'k:', 'LineWidth', 1); pl(ax, [cx cx], [-R R], 'k:', 'LineWidth', 1);
            nom = {'arriba-der.', 'arriba-izq.', 'abajo-der.', 'abajo-izq.'}; cen = 0.55 * R * [1 1; -1 1; 1 -1; -1 -1];
            for q = 1:4
                if vis(q), tx = 'VISITADO'; cc = [0.05 0.45 0.2]; else, tx = 'NO visitado'; cc = [0.7 0.1 0.1]; end
                text(ax, cen(q, 1), cen(q, 2), sprintf('%s\n%s\n%d muestras', nom{q}, tx, npt(q)), 'HorizontalAlignment', 'center', 'FontSize', 9, 'FontWeight', 'bold', 'Color', cc);
            end
            filas = {'Arriba-derecha (muestras)', npt(1); 'Arriba-izquierda (muestras)', npt(2); 'Abajo-derecha (muestras)', npt(3); 'Abajo-izquierda (muestras)', npt(4); 'Cuadrantes con >= 1 muestra', vd};
            sub = 'Un cuadrante cuenta si tiene al menos una muestra (X>=0 / X<0 y Y>=0 / Y<0 respecto al centro). Verde = visitado, rojo = no.';

        case 'Percent_of_maze_traversed'
            cx = D.A.centre(1); cy = D.A.centre(2);
            spread = abs((cx + R) - (cx - R)); a0 = abs(cx - R); b0 = abs(cy - R);
            nx = redondeo_py(((D.X - a0) / spread) * 10); ny = redondeo_py(((D.Y - b0) / spread) * 10);
            cel = unique([nx ny], 'rows'); nCel = size(cel, 1);
            vd = min(nCel, 100);
            paso = spread / 10;
            cxC = a0 + cel(:, 1) * paso; cyC = b0 + cel(:, 2) * paso;
            base_arena(ax, D);
            bx = a0 + (-10.5:1:0.5) * paso; by = b0 + (-10.5:1:0.5) * paso;
            for k = 1:numel(bx)
                pl(ax, [bx(k) bx(k)], [by(1) by(end)], '-', 'Color', [0.8 0.8 0.8], 'LineWidth', 0.6);
                pl(ax, [bx(1) bx(end)], [by(k) by(k)], '-', 'Color', [0.8 0.8 0.8], 'LineWidth', 0.6);
            end
            hh = paso / 2;
            patch(ax, [cxC' - hh; cxC' + hh; cxC' + hh; cxC' - hh], [cyC' - hh; cyC' - hh; cyC' + hh; cyC' + hh], verde, 'FaceAlpha', 0.35, ...
                'EdgeColor', [0.3 0.3 0.3], 'DisplayName', sprintf('celdas visitadas (%d de %d)', nCel, (numel(bx) - 1)^2));
            lim = R + paso / 2 + 2; xlim(ax, [-lim lim]); ylim(ax, [-lim lim]);
            filas = {'Rejilla', '11 x 11 celdas'; 'Lado de una celda (cm)', paso; 'Celdas unicas visitadas', nCel; 'Tope de Pathfinder', 100; 'Valor', vd};
            sub = 'Celdas unicas visitadas de la rejilla de 11 x 11 sobre el cuadrado de la alberca (cada celda cuenta aunque tenga una sola muestra; las de la orilla quedan medio fuera).';

        otherwise
            error('Metrica PF sin figura definida: %s', col);
    end
end

function [vd, filas, serie] = dib_dist(ax, D, punto, etiqueta, colp)
    base_arena(ax, D);
    dist = hypot(D.X - punto(1), D.Y - punto(2)); vd = mean(dist);
    ii = unique(round(linspace(1, D.n, min(40, D.n))));
    xs = [D.X(ii)'; repmat(punto(1), 1, numel(ii)); NaN(1, numel(ii))];
    ys = [D.Y(ii)'; repmat(punto(2), 1, numel(ii)); NaN(1, numel(ii))];
    pl(ax, xs(:), ys(:), '-', 'Color', [0.8 0.8 0.8], 'LineWidth', 0.8, 'DisplayName', 'distancia de algunas muestras al punto');
    scatter(ax, D.X, D.Y, 14, dist, 'filled', 'HandleVisibility', 'off');
    colormap(ax, parula(256)); cb = colorbar(ax, 'Location', 'eastoutside'); cb.Label.String = 'distancia al punto (cm)';
    th = linspace(0, 2 * pi, 361);
    pl(ax, punto(1) + vd * cos(th), punto(2) + vd * sin(th), '--', 'Color', [0.85 0.2 0.2], 'LineWidth', 1.8, 'DisplayName', sprintf('radio = promedio = %.2f cm', vd));
    pl(ax, punto(1), punto(2), 'd', 'MarkerFaceColor', colp, 'MarkerEdgeColor', 'k', 'MarkerSize', 10, 'DisplayName', etiqueta);
    serie = struct('t', D.T - D.T(1), 'y', dist, 'l', 'distancia por muestra', 'yl', 'cm', 'h', vd, 'hl', sprintf('promedio %.2f', vd));
    filas = {'Punto de referencia (x, y)', sprintf('(%.2f, %.2f)', punto(1), punto(2)); 'Muestras (n)', D.n; 'Promedio (cm)', vd; ...
             'Mediana (cm)', median(dist); 'Minimo / maximo (cm)', sprintf('%.2f / %.2f', min(dist), max(dist))};
end

function zona_radial(ax, D, rmin, rmax, dentro)
    verde = [0.10 0.65 0.35]; rojo = [0.85 0.20 0.20];
    th = linspace(0, 2 * pi, 361);
    base_arena(ax, D);
    fill(ax, [rmax * cos(th), rmin * cos(fliplr(th))], [rmax * sin(th), rmin * sin(fliplr(th))], [0.15 0.40 0.85], 'FaceAlpha', 0.25, 'EdgeColor', 'none', ...
        'DisplayName', sprintf('zona (de %.1f a %.1f cm del centro)', rmin, rmax));
    pl(ax, rmin * cos(th), rmin * sin(th), '-', 'Color', [0.15 0.40 0.85], 'LineWidth', 1);
    pl(ax, rmax * cos(th), rmax * sin(th), '-', 'Color', [0.15 0.40 0.85], 'LineWidth', 1);
    pl(ax, D.X(dentro), D.Y(dentro), '.', 'Color', verde, 'MarkerSize', 12, 'DisplayName', sprintf('dentro (%d)', sum(dentro)));
    pl(ax, D.X(~dentro), D.Y(~dentro), '.', 'Color', rojo, 'MarkerSize', 12, 'DisplayName', sprintf('fuera (%d)', sum(~dentro)));
end


% =========================================================================================
%                              RODA: CONSTRUCCION DE CADA METRICA
% =========================================================================================

function [vd, filas, sub, serie, tol] = dib_roda(ax, D, simb, pts, cfg, E, recortar)
    R = cfg.ARENA_R; serie = []; tol = 1e-9;
    nU = size(pts, 1);
    th = linspace(0, 2 * pi, 361);
    azul = [0.15 0.40 0.85]; rojo = [0.85 0.20 0.20];
    base_arena(ax, D);
    if nU >= 1
        pl(ax, pts(:, 2), pts(:, 3), '-', 'Color', [0.2 0.45 0.8], 'LineWidth', 1.8, 'DisplayName', sprintf('usada por RODA (%d de %d puntos)', nU, D.n));
    end
    rch = cfg.CHOP_FACTOR * cfg.PLATFORM_R;
    if recortar
        pl(ax, cfg.PLATFORM_X + rch * cos(th), cfg.PLATFORM_Y + rch * sin(th), ':', 'Color', rojo, 'LineWidth', 1.5, ...
            'DisplayName', sprintf('umbral de recorte RODA: %.2f cm del centro de la plataforma', rch));
    end
    if nU < D.n
        pl(ax, D.X(nU+1:end), D.Y(nU+1:end), '-', 'Color', rojo, 'LineWidth', 2.4, 'DisplayName', 'recortada por RODA (final sobre la plataforma)');
    end
    if nU >= 2, paso = hypot(diff(pts(:, 2)), diff(pts(:, 3))); else, paso = 0; end
    L = sum(paso);
    cx = cfg.CENTRE_X; cy = cfg.CENTRE_Y;
    tieneE = ~isempty(E.A) && E.b > 0 && all(isfinite(E.A(:)));
    if tieneE && any(strcmp(simb, {'x', 'y', 'r_a', 'r_b', 'inc', 'ecc', 'f', 'rho', 'D_ctr'}))
        dib_elipse(ax, E);
    end
    filasE = {'Centro de la elipse (x, y)', sprintf('(%.2f, %.2f)', E.x, E.y); 'Semieje menor a (cm)', E.a; 'Semieje mayor b (cm)', E.b; 'Inclinacion (rad)', E.inc};
    switch simb
        case 'L'
            vd = L;
            filas = {'Puntos del ensayo', D.n; 'Puntos usados (tras recorte)', nU; 'Puntos recortados', D.n - nU; 'Suma de pasos usados (cm)', L; ...
                     'Distancia PF sin recorte (cm)', sum(hypot(diff(D.X), diff(D.Y)))};
            sub = 'Longitud = suma de pasos de la trayectoria ya recortada (azul). La parte roja no cuenta.';
        case 'Lat'
            if nU > 0, vd = pts(end, 1) - pts(1, 1); else, vd = 0; end
            filas = {'Duracion del ensayo (s)', D.T(end) - D.T(1); 'Tiempo inicial / final usado (s)', sprintf('%.2f / %.2f', pts(1, 1), pts(end, 1)); ...
                     'Puntos recortados', D.n - nU; 'Latencia = T(final) - T(inicial)', vd};
            sub = 'Latencia de la trayectoria recortada: se quitan los puntos finales a <= 1.5 x radio de plataforma de la plataforma (rojo).';
        case 'v_m'
            dt = diff(pts(:, 1)); sp = paso(:) ./ dt(:); val = paso(:) > cfg.MIN_STEP_AVG_SPEED;
            if any(val), vd = mean(sp(val)); else, vd = NaN; end
            ii = find(val);
            if ~isempty(ii)
                xs = [pts(ii, 2), pts(ii + 1, 2), NaN(numel(ii), 1)]'; ys = [pts(ii, 3), pts(ii + 1, 3), NaN(numel(ii), 1)]';
                pl(ax, xs(:), ys(:), '-', 'Color', [0.95 0.55 0.15], 'LineWidth', 2.5, 'DisplayName', sprintf('pasos > %.2f cm (cuentan)', cfg.MIN_STEP_AVG_SPEED));
            end
            filas = {'Pasos totales', numel(paso); 'Pasos que cuentan (> umbral)', sum(val); 'Umbral (cm)', cfg.MIN_STEP_AVG_SPEED; 'Velocidad media (cm/s)', vd};
            sub = 'Promedio de len/dt solo en los pasos mayores al umbral (naranja): ignora el temblor.';
        case {'x', 'y', 'r_a', 'r_b', 'inc', 'ecc', 'f', 'rho', 'D_ctr'}
            switch simb
                case 'x', vd = E.x;
                case 'y', vd = E.y;
                case 'r_a', vd = E.a;
                case 'r_b', vd = E.b;
                case 'inc', vd = E.inc;
                case 'ecc', vd = sqrt(1 - E.a^2 / E.b^2);
                case 'f', vd = 1 - E.a * E.b / (L^2 / (4 * pi));
                case 'rho', vd = L / (E.a * E.b);
                case 'D_ctr'
                    vd = hypot(E.x - cx, E.y - cy) / R;
                    pl(ax, [cx E.x], [cy E.y], '-', 'Color', [0.6 0.2 0.65], 'LineWidth', 2, 'DisplayName', 'centro arena -> centro elipse');
            end
            filas = [filasE; {'Longitud L usada (cm)', L}];
            sub = 'Elipse de area minima que envuelve la trayectoria usada (la misma que usa RODA). Verifica a ojo que la elipse la contiene.';
        case {'r_12', 'r_iqr'}
            dd = hypot(pts(:, 2) - cx, pts(:, 3) - cy) / R;
            md = median(dd); q1 = pctl(dd, 25); q3 = pctl(dd, 75);
            if strcmp(simb, 'r_12'), vd = md; else, vd = q3 - q1; end
            pl(ax, cx + md * R * cos(th), cy + md * R * sin(th), '--', 'Color', rojo, 'LineWidth', 1.8, 'DisplayName', sprintf('mediana = %.3f R', md));
            pl(ax, cx + q1 * R * cos(th), cy + q1 * R * sin(th), ':', 'Color', azul, 'LineWidth', 1.6, 'DisplayName', sprintf('Q1 = %.3f R', q1));
            pl(ax, cx + q3 * R * cos(th), cy + q3 * R * sin(th), ':', 'Color', azul, 'LineWidth', 1.6, 'DisplayName', sprintf('Q3 = %.3f R', q3));
            filas = {'Radio de la arena R (cm)', R; 'Mediana de ||p-c||/R', md; 'Q1', q1; 'Q3', q3; 'IQR = Q3 - Q1', q3 - q1};
            sub = 'Distancia de cada punto usado al centro de la arena entre R (0 = centro, 1 = pared). Circulos: mediana (rojo) y cuartiles (azul).';
            serie = struct('t', pts(:, 1) - pts(1, 1), 'y', dd, 'l', 'distancia/R', 'yl', 'radios de arena', 'h', md, 'hl', 'mediana');
        case 'Ri_CV'
            ri = hypot(pts(:, 2) - E.x, pts(:, 3) - E.y) / R;
            md = median(ri); q1 = pctl(ri, 25); q3 = pctl(ri, 75);
            vd = (q3 - q1) / md;
            if tieneE, dib_elipse(ax, E); end
            pl(ax, E.x + md * R * cos(th), E.y + md * R * sin(th), '--', 'Color', rojo, 'LineWidth', 1.8, 'DisplayName', sprintf('mediana = %.3f R', md));
            pl(ax, E.x + q1 * R * cos(th), E.y + q1 * R * sin(th), ':', 'Color', azul, 'LineWidth', 1.6, 'DisplayName', 'Q1');
            pl(ax, E.x + q3 * R * cos(th), E.y + q3 * R * sin(th), ':', 'Color', azul, 'LineWidth', 1.6, 'DisplayName', 'Q3');
            filas = [filasE(1, :); {'Mediana de r_i', md; 'Q1 de r_i', q1; 'Q3 de r_i', q3; 'IQR / mediana', vd}];
            sub = 'r_i = distancia de cada punto al CENTRO DE LA ELIPSE (no de la alberca) entre R. Ri_CV = IQR / mediana.';
        case {'ang0', 'd_ang'}
            d = [pts(:, 2) - cx, pts(:, 3) - cy];
            nd = sqrt(d(:, 1).^2 + d(:, 2).^2);
            if strcmp(simb, 'ang0')
                nd(nd == 0) = 1e-5; d = d ./ repmat(nd, 1, 2);
                v = [sum(d(:, 1)), sum(d(:, 2))];
                vd = abs(acos(min(max(v(1) / norm(v), -1), 1)));
                if vd > pi, vd = 2 * pi - vd; end
                u = v / norm(v);
                pl(ax, [cx cx + R], [cy cy], '--', 'Color', [0.4 0.4 0.4], 'LineWidth', 1.2, 'DisplayName', 'eje de referencia (1,0)');
                quiver(ax, cx, cy, 0.8 * R * u(1), 0.8 * R * u(2), 0, 'Color', rojo, 'LineWidth', 2.5, 'MaxHeadSize', 0.6, 'DisplayName', 'suma de vectores unitarios centro->punto');
                filas = {'Suma de unitarios (x, y)', sprintf('(%.2f, %.2f)', v(1), v(2)); 'Angulo respecto a (1,0) (rad)', vd; 'Angulo (grados)', rad2deg(vd)};
                sub = 'Direccion media de los puntos vista desde el centro (flecha roja) y su angulo con el eje x. Depende de la orientacion de la arena.';
            else
                d = d ./ repmat(nd, 1, 2);
                an = abs(acos(min(max(d(:, 1), -1), 1))); an(d(:, 2) < 0) = -an(d(:, 2) < 0);
                vd = max(an) - min(an);
                [amx, imx] = max(an); [amn, imn] = min(an); %#ok<ASGLU>
                pl(ax, [cx cx + R * cos(max(an))], [cy cy + R * sin(max(an))], '-', 'Color', rojo, 'LineWidth', 2, 'DisplayName', sprintf('angulo maximo %.2f rad', max(an)));
                pl(ax, [cx cx + R * cos(min(an))], [cy cy + R * sin(min(an))], '-', 'Color', azul, 'LineWidth', 2, 'DisplayName', sprintf('angulo minimo %.2f rad', min(an)));
                filas = {'Angulo maximo (rad)', max(an); 'Angulo minimo (rad)', min(an); 'Dispersion = max - min (rad)', vd};
                sub = 'Diferencia entre el mayor y el menor angulo (con signo segun y) de los vectores centro->punto. Los dos rayos son esos extremos.';
            end
        case 'v_var'
            perf = RODA_perfil_velocidad(pts, 'Preprocesar', false, 'Config', cfg);
            vd = var(perf(:, 4));
            scatter(ax, perf(:, 2), perf(:, 3), 16, perf(:, 4), 'filled', 'HandleVisibility', 'off');
            colormap(ax, parula(256)); cb = colorbar(ax, 'Location', 'eastoutside'); cb.Label.String = 'velocidad suavizada (cm/s)';
            serie = struct('t', perf(:, 1) - perf(1, 1), 'y', perf(:, 4), 'l', 'velocidad suavizada', 'yl', 'cm/s', 'h', mean(perf(:, 4)), 'hl', 'media');
            filas = {'Muestras usadas', nU; 'Velocidad media del perfil (cm/s)', mean(perf(:, 4)); 'Varianza (N-1) (cm/s)^2', vd};
            sub = 'Varianza del perfil de velocidad suavizado (solo se actualiza cuando el desplazamiento supera el umbral). Color = velocidad.';
        case 'L_max'
            ps = RODA_simplificar(pts, 'Preprocesar', false, 'Config', cfg, 'Tolerancia', cfg.LOOP_SIMPLIFICATION);
            if size(ps, 1) >= 3, [vd, lazo] = bucle_mas_largo(ps, cfg.LONGEST_LOOP_EXTENSION); else, vd = 0; lazo = zeros(0, 2); end
            pl(ax, ps(:, 2), ps(:, 3), '.-', 'Color', [0.2 0.7 0.3], 'LineWidth', 1, 'MarkerSize', 8, 'DisplayName', sprintf('trayectoria simplificada (%d puntos)', size(ps, 1)));
            if ~isempty(lazo)
                pl(ax, lazo(:, 1), lazo(:, 2), '-', 'Color', rojo, 'LineWidth', 3, 'DisplayName', 'lazo mas largo (de cruce a cruce)');
                pl(ax, lazo(1, 1), lazo(1, 2), 'p', 'MarkerFaceColor', [1 0.9 0.1], 'MarkerEdgeColor', 'k', 'MarkerSize', 15, 'DisplayName', 'punto de cruce que cierra el lazo');
            end
            filas = {'Puntos tras simplificar', size(ps, 1); 'Tolerancia de simplificacion (cm)', cfg.LOOP_SIMPLIFICATION; 'Extension maxima (cm)', cfg.LONGEST_LOOP_EXTENSION; 'Longitud del lazo mas largo (cm)', vd; 'Fraccion del recorrido usado en el lazo', vd / max(L, eps)};
            sub = 'Lazo = tramo que sale de un punto de cruce (estrella) y vuelve a pasar por ese mismo punto. Se mide todo lo nadado entre ambas pasadas; puede ser gran parte del recorrido. 0 si nunca se cruza.';
        case 'P_plat'
            r = cfg.PROXIMITY_FACTOR * cfg.PLATFORM_R; c = [cfg.PLATFORM_X cfg.PLATFORM_Y];
            K = 200; tk = ((1:K) - 0.5) / K; lins = 0; frac = zeros(numel(paso), 1);
            for i = 1:numel(paso)
                xs = pts(i, 2) + tk * (pts(i + 1, 2) - pts(i, 2)); ys = pts(i, 3) + tk * (pts(i + 1, 3) - pts(i, 3));
                frac(i) = mean(hypot(xs - c(1), ys - c(2)) <= r);
                lins = lins + frac(i) * paso(i);
            end
            if L > 0, vd = lins / L; else, vd = NaN; end
            tol = 0.01;
            pl(ax, c(1) + r * cos(th), c(2) + r * sin(th), '--', 'Color', rojo, 'LineWidth', 1.8, 'DisplayName', sprintf('circulo de %.0f cm alrededor de la plataforma', r));
            ii = find(frac > 0);
            if ~isempty(ii)
                xs = [pts(ii, 2), pts(ii + 1, 2), NaN(numel(ii), 1)]'; ys = [pts(ii, 3), pts(ii + 1, 3), NaN(numel(ii), 1)]';
                pl(ax, xs(:), ys(:), '-', 'Color', [0.95 0.55 0.15], 'LineWidth', 3, 'DisplayName', 'tramos dentro del circulo');
            end
            filas = {'Radio del circulo (cm)', r; 'Longitud dentro (cm), muestreo fino', lins; 'Longitud total (cm)', L; 'Fraccion de longitud', vd};
            sub = 'Fraccion de la LONGITUD del recorrido dentro del circulo (6 x radio de plataforma). Aqui se recalcula por muestreo fino (200 subpuntos por paso): coincide aprox.';
        case 'Efic'
            mp = hypot(pts(1, 2) - cfg.PLATFORM_X, pts(1, 3) - cfg.PLATFORM_Y);
            if L ~= 0, vd = mp / L; else, vd = 0; end
            pl(ax, [pts(1, 2) cfg.PLATFORM_X], [pts(1, 3) cfg.PLATFORM_Y], '--', 'Color', azul, 'LineWidth', 1.8, 'DisplayName', 'camino minimo inicio -> plataforma');
            filas = {'Distancia inicio-plataforma (cm)', mp; 'Longitud del recorrido usado (cm)', L; 'Eficiencia = minima / longitud', vd};
            sub = 'Extra del proyecto (no esta en RODA). Distancia recta inicio->plataforma (azul) / longitud recorrida (ya recortada). 1 = camino recto.';
        case 'Dmin_plat'
            c = [cfg.PLATFORM_X cfg.PLATFORM_Y]; K = 200; best = Inf; bp = [NaN NaN];
            for i = 1:numel(paso)
                tt = linspace(0, 1, K + 1);
                xs = pts(i, 2) + tt * (pts(i + 1, 2) - pts(i, 2)); ys = pts(i, 3) + tt * (pts(i + 1, 3) - pts(i, 3));
                [m, j] = min(hypot(xs - c(1), ys - c(2)));
                if m < best, best = m; bp = [xs(j) ys(j)]; end
            end
            vd = max(best - cfg.PLATFORM_R, 0);
            tol = 0.1;
            if all(isfinite(bp)), pl(ax, [c(1) bp(1)], [c(2) bp(2)], '-', 'Color', rojo, 'LineWidth', 2, 'DisplayName', 'acercamiento minimo (centro plataforma -> camino)'); end
            filas = {'Distancia minima al centro (cm)', best; 'Radio de la plataforma (cm)', cfg.PLATFORM_R; 'max(dmin - radio, 0) (cm)', vd};
            sub = sprintf('Extra del proyecto (no esta en RODA). Con recorte activo, si el animal termina en la plataforma el resultado es >= ~%.2f cm por construccion: no informa en esos ensayos.', cfg.PLATFORM_R * (cfg.CHOP_FACTOR - 1));
        otherwise
            vd = NaN; filas = {'Sin figura especifica', simb}; sub = 'Metrica sin construccion definida.';
    end
    if recortar
        filas = [filas; {'Recorte RODA: radio desde el centro (cm)', rch; 'Puntos recortados', D.n - nU}];
    else
        filas = [filas; {'Recorte RODA', 'desactivado'}];
    end
end

function dib_elipse(ax, E)
    [U, S, ~] = svd(E.A);
    sa = 1 ./ sqrt(diag(S));
    t = linspace(0, 2 * pi, 200);
    xy = U * (sa .* [cos(t); sin(t)]);
    pl(ax, E.x + xy(1, :), E.y + xy(2, :), '-', 'Color', [0.85 0.2 0.2], 'LineWidth', 2, 'DisplayName', 'elipse de area minima');
    pl(ax, E.x + [-1 1] * U(1, 1) * sa(1), E.y + [-1 1] * U(2, 1) * sa(1), '-', 'Color', [0.15 0.40 0.85], 'LineWidth', 1.5, 'DisplayName', sprintf('semieje menor a = %.1f cm', sa(1)));
    pl(ax, E.x + [-1 1] * U(1, 2) * sa(2), E.y + [-1 1] * U(2, 2) * sa(2), '-', 'Color', [0.10 0.65 0.35], 'LineWidth', 1.5, 'DisplayName', sprintf('semieje mayor b = %.1f cm', sa(2)));
    pl(ax, E.x, E.y, 'k+', 'MarkerSize', 12, 'LineWidth', 1.5);
end

function [maxl, lazo] = bucle_mas_largo(ps, ext)
% Misma busqueda de autointersecciones que RODA_bucle_mas_largo, pero guardando el bucle ganador para dibujarlo.
    maxl = 0; lazo = zeros(0, 2);
    d = diff(ps(:, 2:3), 1, 1);
    nd = size(d, 1);
    i = 1;
    while i < nd
        for j = (i + 2):nd
            rs = cruz2(d(i, :), d(j, :));
            if rs ~= 0
                pq = ps(j, 2:3) - ps(i, 2:3);
                t = cruz2(pq, d(j, :)) / rs; u = cruz2(pq, d(i, :)) / rs;
                inter = false;
                if t >= 0 && t <= 1 && u >= 0 && u <= 1
                    inter = true;
                elseif (i == 1 && u >= 0 && u <= 1)
                    e = norm(d(i, :)) * abs(t) + norm(d(j, :)) * u;
                    if t < 0 && e <= ext, inter = true; end
                elseif (j == nd && t >= 0 && t <= 1)
                    e = norm(d(i, :)) * (1 - t) + norm(d(j, :)) * abs(u);
                    if u > 0 && e < ext, inter = true; end
                end
                if inter
                    l = sum(sqrt(d((i + 1):(j - 1), 1).^2 + d((i + 1):(j - 1), 2).^2)) + norm(d(i, :)) * (1 - t) + norm(d(j, :)) * u;
                    if l > maxl
                        maxl = l;
                        X0 = ps(i, 2:3) + t * d(i, :);
                        lazo = [X0; ps((i + 1):j, 2:3); X0];
                    end
                    i = j;
                    break;
                end
            end
        end
        i = i + 1;
    end
end

function v = cruz2(x, y)
    v = x(1) * y(2) - x(2) * y(1);
end

function q = pctl(x, p)
% Percentil con la definicion de prctile/iqr de MATLAB (posicion p/100*n + 0.5, interpolacion lineal).
    x = sort(x(~isnan(x))); n = numel(x);
    if n == 0, q = NaN; return; end
    pos = p / 100 * n + 0.5;
    if pos <= 1, q = x(1); elseif pos >= n, q = x(n); else, lo = floor(pos); q = x(lo) + (pos - lo) * (x(lo + 1) - x(lo)); end
end


% =========================================================================================
%                                 GLOSARIO DE METRICAS (una sola vez)
% =========================================================================================

function generar_glosario(carpBase, regenerar, mostrar)
% Crea <carpBase>/Glosario de metricas/Glosario_Metricas.xlsx SOLO si no existe (o si regenerar = true).
    carp = fullfile(carpBase, ['Glosario de m' char(233) 'tricas']);
    arch = fullfile(carp, 'Glosario_Metricas.xlsx');
    if isfile(arch) && ~regenerar, return; end
    if ~isfolder(carp), mkdir(carp); end
    G = cell(0, 13);
    % Familia | Columna | Simbolo | Nombre | Funcion | Unidad | Rango tipico | Que mide | Como se calcula | Como leerla | Utilidad probable | Advertencias y relaciones | Donde se usa
    G(end+1, :) = {'PF', 'Distance_covered', '-', 'Distancia recorrida', 'PF_distancia_recorrida', 'cm', '~50 a ~2000 (ensayo de 60 s)', ...
        'Largo total del camino que nado el animal.', ...
        'Suma de la distancia entre cada par de muestras consecutivas: sum ||p_i - p_(i-1)||.', ...
        'Alto = camino largo (busqueda extensa o nado rapido). Bajo = llego pronto a la plataforma o casi no se movio.', ...
        'Separa nados cortos y directos de nados largos de exploracion. Mezcla distancia con velocidad: dos nados igual de largos pueden ser uno lento de 60 s y uno rapido de 20 s.', ...
        'El PF original suma ademas el tramo (0,0)->primer punto (error de los autores); aqui NO se suma. Depende del radio de la alberca (para comparar arenas se divide entre el radio). Casi igual a RODA_Path_length.', ...
        'Cascada PF: Focal (100 a 400 cm), Directed (< 400), Thigmotaxis (> 400).'};
    G(end+1, :) = {'PF', 'IPE', '-', 'IPE (Ideal Path Error)', 'PF_ipe', 'cm*s', '0 a varios miles', ...
        'Cuanto peor nado el animal que un nado ideal en linea recta hacia la plataforma, a su misma velocidad media.', ...
        'Se simula un nado ideal que parte de la distancia inicio-plataforma y se acerca (velocidad media x dt) en cada muestra hasta llegar. IPE = (suma de distancias del animal a la plataforma - suma de las del nado ideal) x dt; minimo 0.', ...
        '0 = nado ideal. Crece cuanto mas tiempo pasa el animal lejos de la plataforma.', ...
        'Mide la eficiencia de la busqueda respecto a ir directo, tomando en cuenta donde esta la meta. Es la metrica central para separar Direct / Directed / Indirect.', ...
        'Depende de la duracion del ensayo (mas tiempo, mas acumulacion). Un nado recto perfecto no da exactamente 0: el animal tiene una muestra mas dentro de la plataforma que el ideal (depende de la frecuencia de muestreo). Unidad mixta (cm*s).', ...
        'Cascada PF: Direct <= 125, Directed <= 1500, Indirect < 300.'};
    G(end+1, :) = {'PF', 'Average_heading_error', '-', 'Error de rumbo promedio', 'PF_error_rumbo_promedio', 'grados', '0 a 180', ...
        'Cuanto se desvia, en promedio, la direccion de nado respecto de la direccion hacia la plataforma.', ...
        'En cada muestra: angulo entre el ultimo paso y la flecha hacia la plataforma. Se promedia sobre todas las muestras; si una muestra no se puede evaluar arrastra el valor anterior (herencia de Pathfinder).', ...
        '0 = va derecho a la plataforma; 90 = de lado; 180 = de espaldas. Un nado al azar tiende a ~90.', ...
        'Detecta si el animal se orienta hacia la meta aunque este lejos; complementa a IPE (que mezcla distancia y tiempo).', ...
        'Heredado de Pathfinder: el angulo solo se actualiza si la x previa es distinta de 0 y x distinta de la previa y de la inicial. Promedia angulos de cada muestra: no dice si el movimiento NETO apunta a la meta (ver Heading_resultant_error).', ...
        'Cascada PF: Direct <= 40 grados, Indirect < 70.'};
    G(end+1, :) = {'PF (auxiliar)', 'Heading_resultant_error', '-', 'Rumbo de la suma de flechas', '(solo en Test_Metricas_v3)', 'grados', '0 a 180', ...
        'Hacia donde apunta, en conjunto, el movimiento del animal comparado con hacia donde esta la plataforma.', ...
        'Con las flechas unitarias del ultimo paso (suma A) y las flechas unitarias hacia la plataforma (suma B) de las muestras evaluables, se calcula el angulo entre A y B. La figura tambien da la persistencia |A|/n y la alineacion media (promedio del coseno del error).', ...
        '0 = el movimiento neto apunta a la plataforma; 90 o mas = no se dirige a ella. Persistencia cercana a 0 = el animal cambia de direccion todo el tiempo y las flechas se cancelan.', ...
        'Responde si la suma de las flechas apunta a la meta; distingue un nado que va y viene de uno que avanza hacia la meta en promedio.', ...
        'NO es una funcion de extracted_metrics: se calcula solo dentro de la figura. Usa las mismas muestras evaluables que el error de rumbo (las no evaluables se omiten). Se suman vectores unitarios porque sumar angulos no tiene sentido.', ...
        'Ninguno (auxiliar).'};
    G(end+1, :) = {'PF', 'Average_distance_to_goal', '-', 'Distancia media a la plataforma', 'PF_dist_media_meta', 'cm', '0 a ~diametro de la alberca', ...
        'Que tan cerca de la plataforma estuvo el animal en promedio.', ...
        'Promedio de la distancia de cada muestra al centro de la plataforma.', ...
        'Bajo = estuvo cerca de la plataforma casi todo el ensayo. Alto = estuvo lejos.', ...
        'Distingue busqueda concentrada en la meta de busqueda en otras zonas.', ...
        'En un probe (sin plataforma) indica cuanto se concentro en la zona objetivo. Depende del radio de la alberca.', ...
        'Cascada PF: Focal < 30 % del radio.'};
    G(end+1, :) = {'PF', 'Average_distance_to_centre_of_maze', '-', 'Distancia media al centro', 'PF_dist_media_centro', 'cm', '0 a radio de la alberca', ...
        'Que tan cerca del centro de la alberca nado el animal en promedio.', ...
        'Promedio de la distancia de cada muestra al centro de la alberca (0,0).', ...
        'Bajo = nado por el interior; cercano al radio = nado pegado a la pared.', ...
        'Indicador simple de thigmotaxis y de nado interior (Scanning).', ...
        'Muy redundante con las zonas de pared y con RODA_Median_radius (miden casi lo mismo).', ...
        'Cascada PF: Scanning <= 60 % del radio.'};
    G(end+1, :) = {'PF', 'Distance_to_swim_path_centroid', '-', 'Distancia al centroide del camino', 'PF_dist_centroide', 'cm', '0 a radio de la alberca', ...
        'Dispersion del camino: concentrado en una zona o repartido.', ...
        'Centroide = (media de x, media de y). Se promedia la distancia de cada muestra al centroide.', ...
        'Bajo = nado concentrado en una zona. Alto = camino repartido por la alberca.', ...
        'Separa busqueda focalizada de busqueda extendida.', ...
        'Solo dice que tan disperso es el camino, no DONDE esta: un camino pegado a la pared tambien da valor alto aunque sea muy ordenado.', ...
        'Cascada PF: Focal < 30 % del radio.'};
    G(end+1, :) = {'PF', 'Percent_in_angular_corridor', '-', '% en el corredor angular', 'PF_pct_corredor', 'fraccion 0-1', '0 a 1', ...
        'Que fraccion del tiempo el animal estuvo dentro de un pasillo angular que parte del inicio y apunta a la plataforma.', ...
        'Pasillo de 40 grados de ancho total alrededor de la recta inicio->plataforma. Una muestra cuenta si atand((y-y0)/(x-x0)) desde el inicio cae dentro. Fraccion = muestras dentro / muestras totales.', ...
        'Alto = nado dirigido hacia la meta; bajo = se salio del pasillo.', ...
        'Mide direccionalidad respecto a la ruta inicio->meta (Directed Search).', ...
        'Usa atand (no atan2) y solo evalua muestras con ciertas condiciones de x (herencia de Pathfinder); el primer punto cuenta en el total pero no se evalua.', ...
        'Cascada PF: Directed >= 70 %.'};
    G(end+1, :) = {'PF', 'Percent_in_annulus_zone', '-', '% en el anillo', 'PF_pct_anillo', 'fraccion 0-1', '0 a 1', ...
        'Que fraccion del tiempo nado a la misma distancia del centro a la que esta la plataforma.', ...
        'Anillo centrado en la alberca con radio = distancia centro-plataforma y 25 cm de ancho. Fraccion de muestras dentro.', ...
        'Alto = el animal rodeo la alberca a la distancia de la plataforma sin ir hacia ella.', ...
        'Detecta el patron de Chaining.', ...
        'Depende de donde este la plataforma: si esta cerca de la pared el anillo se parece a la zona de thigmotaxis (redundancia).', ...
        'Cascada PF: Chaining > 90 %.'};
    G(end+1, :) = {'PF', 'Percent_in_smaller_thigmotaxis_zone', '-', '% en zona de pared chica', 'PF_pct_thigmo_chica', 'fraccion 0-1', '0 a 1', ...
        'Fraccion del tiempo pegado a la pared (banda de 7.5 cm).', ...
        'Fraccion de muestras con distancia al centro > radio - 7.5 cm.', ...
        'Alto = nado pegado a la pared.', ...
        'Cuantifica thigmotaxis estricta.', ...
        'Muy redundante con la zona completa y con la distancia media al centro.', ...
        'Cascada PF: Thigmotaxis >= 35 %.'};
    G(end+1, :) = {'PF', 'Percent_in_full_thigmotaxis_zone', '-', '% en zona de pared completa', 'PF_pct_thigmo_completa', 'fraccion 0-1', '0 a 1', ...
        'Fraccion del tiempo en la banda de 15 cm pegada a la pared.', ...
        'Fraccion de muestras con distancia al centro > radio - 15 cm.', ...
        'Alto = thigmotaxis.', ...
        'Cuantifica thigmotaxis (conducta de ansiedad / falta de estrategia espacial).', ...
        'Los 15 cm son fijos: en una alberca de 200 cm pesan menos que en una de 100 cm.', ...
        'Cascada PF: Thigmotaxis >= 65 % (y distancia > 400 cm).'};
    G(end+1, :) = {'PF', 'Quadrants_visited', '-', 'Cuadrantes visitados', 'PF_cuadrantes_visitados', 'entero 0-4', '0 a 4', ...
        'En cuantos de los 4 cuadrantes de la alberca estuvo el animal.', ...
        'Cuadrantes definidos por los ejes x,y que pasan por el centro; cuenta los que tienen al menos una muestra.', ...
        '4 = visito todos; 1 = se quedo en un cuadrante.', ...
        'Indicador grueso de cobertura espacial.', ...
        'Una sola muestra basta para contar un cuadrante, asi que en ensayos largos casi siempre vale 4. Los cuadrantes dependen de los ejes del archivo, no de la plataforma.', ...
        'Cascada PF: Chaining exige 4.'};
    G(end+1, :) = {'PF', 'Percent_of_maze_traversed', '-', 'Cobertura de la alberca', 'PF_pct_alberca_recorrida', 'celdas 0-100', '0 a 100', ...
        'Cuantas zonas distintas de la alberca visito el animal.', ...
        'Rejilla de 11 x 11 celdas sobre el cuadrado que rodea la alberca; cuenta celdas unicas visitadas (tope 100).', ...
        'Alto = exploro mucho; bajo = camino concentrado.', ...
        'Distingue exploracion amplia (Random, Scanning) de busqueda localizada.', ...
        'No es un porcentaje exacto del area circular (las celdas de las esquinas caen fuera del agua). El PF original usa otra rejilla (12 x 12 segun la comparacion).', ...
        'Cascada PF: Chaining < 40, Scanning 5 a 20, Random >= 10.'};

    G(end+1, :) = {'RODA', 'RODA_Path_length', 'L', 'Longitud del recorrido', 'RODA_longitud', 'cm', '0 a ~4000', ...
        'Largo del camino ya recortado.', 'Suma de pasos de la trayectoria despues del recorte final de RODA.', ...
        'Igual que Distance_covered.', 'Igual que Distance_covered; base de Focus y Density.', ...
        'Casi identica a Distance_covered de PF (solo cambia por el recorte). Redundante.', 'No esta entre las 8 del clustering de RODA.'};
    G(end+1, :) = {'RODA', 'RODA_Latency', 'Lat', 'Latencia', 'RODA_latencia', 's', '0 a duracion maxima', ...
        'Duracion de la trayectoria recortada.', 'T(final) - T(inicial) despues de quitar los puntos finales sobre la plataforma.', ...
        'Corta = encontro pronto la plataforma; cercana al maximo = no la encontro.', 'Medida clasica de aprendizaje.', ...
        'Es un poco menor que la duracion del ensayo por el recorte. Redundante con Duracion_s.', 'No esta entre las 8 del clustering de RODA.'};
    G(end+1, :) = {'RODA', 'RODA_Average_speed', 'v_m', 'Velocidad media', 'RODA_velocidad_media', 'cm/s', '~5 a 60', ...
        'Rapidez promedio de nado.', 'Promedio de longitud/dt solo en los pasos mayores a un umbral (ignora el temblor).', ...
        'Alto = nado rapido; bajo = lento o flotando.', 'Separa un camino largo por ser rapido de uno largo por buscar mas.', ...
        'NaN si ningun paso supera el umbral. El umbral se escala con el radio de la alberca.', 'No esta entre las 8 del clustering de RODA.'};
    G(end+1, :) = {'RODA', 'RODA_Boundary_centre_x', 'x', 'Centro de la elipse, x', 'RODA_elipse_centro_x', 'cm', '-radio a +radio', ...
        'Posicion horizontal del centro de la elipse de area minima que envuelve el camino.', 'Elipse de area minima (algoritmo de Khachiyan) sobre los puntos usados; se toma su centro.', ...
        'Coordenada respecto al centro de la alberca (0,0).', 'Indica en que zona de la alberca se concentro el nado.', ...
        'Depende de donde esta la plataforma y de la orientacion de la arena, no de COMO nado: se excluye por defecto en el Explorador. Grupo ELIPSE (ver hoja Grupos_de_metricas).', 'No esta entre las 8 del clustering.'};
    G(end+1, :) = {'RODA', 'RODA_Boundary_centre_y', 'y', 'Centro de la elipse, y', 'RODA_elipse_centro_y', 'cm', '-radio a +radio', ...
        'Posicion vertical del centro de la elipse de area minima.', 'Igual que x.', 'Igual que x.', 'Igual que x.', ...
        'Igual que x. Grupo ELIPSE.', 'No esta entre las 8 del clustering.'};
    G(end+1, :) = {'RODA', 'RODA_Boundary_min_radius', 'r_a', 'Semieje menor de la elipse', 'RODA_elipse_radio_menor', 'cm', '0 a ~radio', ...
        'Ancho de la zona que abarca el camino.', 'Semieje menor a de la elipse minima (a <= b).', ...
        'Chico = camino alargado o concentrado; grande = camino que cubre area en las dos direcciones.', 'Da el tamano de la zona usada.', ...
        'Junto con r_b determina ecc, focus y density. Grupo ELIPSE.', 'No esta entre las 8 del clustering.'};
    G(end+1, :) = {'RODA', 'RODA_Boundary_max_radius', 'r_b', 'Semieje mayor de la elipse', 'RODA_elipse_radio_mayor', 'cm', '0 a ~radio', ...
        'Largo de la zona que abarca el camino.', 'Semieje mayor b de la elipse minima.', ...
        'Grande = el camino se extiende mucho en alguna direccion.', 'Da la extension maxima del nado.', ...
        'Junto con r_a determina ecc, focus y density. Grupo ELIPSE.', 'No esta entre las 8 del clustering.'};
    G(end+1, :) = {'RODA', 'RODA_Boundary_inclination', 'inc', 'Inclinacion de la elipse', 'RODA_elipse_inclinacion', 'rad', '0 a pi', ...
        'Hacia donde esta girada la elipse.', 'Angulo acos(V(1,1)) de la descomposicion SVD de la matriz de la elipse.', ...
        'Solo informa la orientacion del eje largo en la alberca.', 'Practicamente ninguna para estrategia: solo orientacion.', ...
        'El signo depende de la version de MATLAB (puede salir theta o pi - theta). Depende de la orientacion de la arena: se excluye por defecto en el Explorador. Grupo ELIPSE.', 'No esta entre las 8 del clustering.'};
    G(end+1, :) = {'RODA', 'RODA_Boundary_eccentricity', 'ecc', 'Excentricidad de la elipse', 'RODA_excentricidad', 'adimensional', '0 a 1', ...
        'Que tan alargada es la zona que abarca el camino (forma, no tamano).', 'sqrt(1 - a^2 / b^2).', ...
        '0 = circulo (el camino abarca area redonda); cerca de 1 = muy alargado (camino tipo linea).', ...
        'Distingue caminos en linea (directos) de caminos que cubren un area redonda.', ...
        'Es funcion exclusiva de r_a y r_b: no aporta informacion que no este en ellas, solo la expresa como forma. Grupo ELIPSE.', 'Clustering RODA, posicion 7.'};
    G(end+1, :) = {'RODA', 'RODA_Median_radius', 'r_12', 'Radio mediano', 'RODA_radio_mediano', 'radios de arena', '0 a ~1', ...
        'Distancia tipica al centro de la alberca.', 'Mediana de ||p - c|| / R, con c el centro de la arena y R su radio.', ...
        '0 = centro; 1 = pared.', 'Cuantifica thigmotaxis frente a nado interior, ya normalizado por la alberca.', ...
        'Casi lo mismo que Average_distance_to_centre_of_maze (mediana en vez de media, dividida entre R). Redundante.', 'Clustering RODA, posicion 1.'};
    G(end+1, :) = {'RODA', 'RODA_IQR_radius', 'r_iqr', 'Rango intercuartil del radio', 'RODA_radio_iqr', 'radios de arena', '0 a ~0.5', ...
        'Cuanto varia la distancia al centro durante el nado.', 'Q3 - Q1 de ||p - c|| / R.', ...
        'Bajo = nada a distancia casi constante (circulos concentricos o pegado a la pared). Alto = cruza distintas distancias.', ...
        'Distingue nado en anillo de nado que cruza la alberca.', 'Se calcula respecto al centro de la alberca (no de la elipse).', 'Clustering RODA, posicion 2.'};
    G(end+1, :) = {'RODA', 'RODA_Focus', 'f', 'Focus', 'RODA_focus', 'adimensional', '< 1 (puede ser negativo)', ...
        'Cuanto recorrido hay respecto al area que abarca el camino.', '1 - a*b / (L^2 / (4*pi)), con a, b semiejes de la elipse y L la longitud.', ...
        'Un circulo perfecto da ~0.68. Un camino casi recto o con vueltas muy apretadas da valores cercanos a 1.', ...
        'Distingue caminos que rellenan una zona de caminos que solo la bordean.', ...
        'El articulo escribe otra formula (1 - 4A/(pi d^2)); aqui se implementa la del codigo. Depende de L, r_a y r_b. Grupo ELIPSE.', 'Clustering RODA, posicion 3.'};
    G(end+1, :) = {'RODA', 'RODA_Mean_angle', 'ang0', 'Angulo medio', 'RODA_angulo_medio', 'rad', '0 a pi', ...
        'Hacia que lado de la alberca se concentra el camino.', 'Angulo entre el eje x y la suma de los vectores unitarios centro->punto.', ...
        '0 = hacia +x; pi = hacia -x. Se lee junto con el angulo en que esta la plataforma.', ...
        'Si coincide con el angulo de la plataforma indica busqueda en esa zona; si no, busqueda en otro sector.', ...
        'Depende de la orientacion de la arena y de la posicion de la plataforma, no de la estrategia por si sola: se excluye por defecto en el Explorador. Es un valor absoluto (0 a pi, sin signo).', 'No esta entre las 8 del clustering.'};
    G(end+1, :) = {'RODA', 'RODA_Density', 'rho', 'Densidad', 'RODA_densidad', '1/cm', '> 0', ...
        'Cuanto camino hay por unidad de elipse.', 'L / (a*b).', 'Alto = mucho camino en poca zona (vueltas apretadas); bajo = camino espaciado.', ...
        'Complementa a Focus.', 'Infinito si a*b = 0. Depende del tamano de la alberca (unidades 1/cm). Redundante con Focus. Grupo ELIPSE.', 'No esta entre las 8 del clustering.'};
    G(end+1, :) = {'RODA', 'RODA_Angular_dispersion', 'd_ang', 'Dispersion angular', 'RODA_dispersion_angular', 'rad', '0 a 2*pi', ...
        'Cuanto del contorno de la alberca barrio el animal, visto desde el centro.', 'max - min del angulo (con signo segun y) de los vectores centro->punto.', ...
        'Cerca de 2*pi: rodeo todo el centro (p. ej. thigmotaxis circular); chico: se quedo en un sector.', ...
        'Distingue nado circular alrededor de la alberca de nado en un solo sector.', ...
        'NaN si algun punto cae exactamente en el centro. Sensible al corte en +-pi: un camino que cruza el eje -x mide como si diera toda la vuelta.', 'No esta entre las 8 del clustering.'};
    G(end+1, :) = {'RODA', 'RODA_Speed_variance', 'v_var', 'Varianza de la velocidad', 'RODA_varianza_velocidad', '(cm/s)^2', '>= 0', ...
        'Que tan irregular es la velocidad (parar y arrancar vs ritmo constante).', 'Varianza (N-1) del perfil de velocidad suavizado; la velocidad solo se actualiza cuando el desplazamiento supera un umbral.', ...
        'Alto = nado irregular; bajo = ritmo constante.', 'Capta estilo motor (pausas, cambios de ritmo) que ni PF ni las metricas geometricas ven.', ...
        'Depende de la velocidad media (un animal rapido tiene mas varianza absoluta).', 'No esta entre las 8 del clustering.'};
    G(end+1, :) = {'RODA', 'RODA_Longest_loop', 'L_max', 'Lazo mas largo', 'RODA_bucle_mas_largo', 'cm', '0 a la longitud L', ...
        'Cuanto camino nado el animal entre dos pasadas por el mismo punto.', ...
        'Se simplifica la trayectoria (quita puntos a < 4 cm; 2 cm en PF) y se buscan los cruces del camino consigo mismo. Para cada cruce, lazo = tramo que sale del punto de cruce y vuelve a el; se toma el mas largo.', ...
        '0 = el camino nunca se cruza. Grande = el animal regreso por lugares ya recorridos despues de un trecho largo.', ...
        'Distingue nados que se cruzan (busqueda en lazos, perseverancia) de nados que no se cruzan.', ...
        'Un lazo puede abarcar gran parte del recorrido, por eso no es un bucle pequeno. Esta en cm (no normalizado): conviene dividir entre L. Sensible a la simplificacion y al ruido del seguimiento.', 'Clustering RODA, posicion 8.'};
    G(end+1, :) = {'RODA', 'RODA_Centre_displacement', 'D_ctr', 'Desplazamiento del centro', 'RODA_desplazamiento_central', 'radios de arena', '0 a ~1', ...
        'Que tan descentrada esta la zona del camino respecto al centro de la alberca.', 'Distancia entre el centro de la elipse y el centro de la arena, entre R.', ...
        '0 = zona centrada; cerca de 1 = zona pegada a un borde.', 'Indica si el nado fue central o periferico.', ...
        'Es funcion de x e y de la elipse. Grupo ELIPSE.', 'Clustering RODA, posicion 4.'};
    G(end+1, :) = {'RODA', 'RODA_Platform_proximity', 'P_plat', 'Proximidad a la plataforma', 'RODA_proximidad_plataforma', 'fraccion 0-1', '0 a 1', ...
        'Que fraccion del recorrido se hizo cerca de la plataforma.', 'Longitud del camino dentro de un circulo de 6 x radio de plataforma alrededor de la plataforma, entre la longitud total.', ...
        'Alto = paso la mayor parte del camino cerca de la meta (focal). Bajo = lejos.', 'Equivalente a Focal Search en forma continua, medida en LONGITUD y no en tiempo.', ...
        'El circulo escala con la plataforma, no con la alberca (27 cm con plataforma de 9 cm; 36 cm con 12 cm): entre datasets con plataformas distintas no es directamente comparable.', 'Clustering RODA, posicion 6.'};
    G(end+1, :) = {'RODA', 'RODA_Inner_radius_variation', 'Ri_CV', 'Variacion del radio interno', 'RODA_variacion_radio_interno', 'adimensional', '>= 0', ...
        'Que tan circular es el camino alrededor del centro de SU PROPIA elipse.', ...
        'Se toma el centro de la elipse que envuelve el camino, se mide la distancia de cada punto a ese centro (en radios de arena) y se calcula IQR / mediana de esas distancias.', ...
        '0 = todos los puntos a la misma distancia del centro de la elipse (camino en forma de anillo o circulo). Alto = distancias muy distintas (camino que cruza el centro, va y viene o se llena por dentro).', ...
        'Distingue caminos en anillo (thigmotaxis circular, chaining) de caminos que cruzan su zona.', ...
        'A diferencia de Median_radius y IQR_radius, la referencia es el centro de la elipse y no el de la alberca. Grupo ELIPSE.', 'Clustering RODA, posicion 5.'};
    G(end+1, :) = {'RODA (extra del proyecto)', 'RODA_Efficiency', 'Efic', 'Eficiencia', 'RODA_eficiencia', 'adimensional', '0 a ~1', ...
        'Que tan recto fue el camino respecto a la distancia inicio->plataforma.', 'Distancia en linea recta inicio->plataforma / longitud del recorrido recortado (0 si L = 0).', ...
        '1 = camino recto; cerca de 0 = camino mucho mas largo que el minimo.', 'Version RODA de la idea de IPE, sin tiempo.', ...
        'No esta registrada en RODA y la funcion original esta defectuosa; este proyecto implementa lo que pretendia. Usa la longitud RECORTADA. Parecida al inverso de Distance_covered normalizado.', 'Ninguno (extra).'};
    G(end+1, :) = {'RODA (extra del proyecto)', 'RODA_Min_distance_to_platform', 'Dmin_plat', 'Distancia minima a la plataforma', 'RODA_distancia_minima_plataforma', 'cm', '0 a ~radio', ...
        'Cuanto se acerco el camino al borde de la plataforma.', 'max(distancia minima del centro de la plataforma a la poligonal - radio de la plataforma, 0).', ...
        '0 = toco la plataforma; mayor = no llego.', 'Solo tiene sentido en probes (sin plataforma) o en ensayos donde el animal NO llega a la meta.', ...
        'No esta registrada en RODA. Con el recorte activo, en un ensayo que termina en la plataforma da >= radio x 0.5 por construccion (el recorte quita justo la parte final): no es informativa ahi. Candidata a descartar.', 'Ninguno (extra).'};

    T = cell2table(G, 'VariableNames', {'Familia', 'Columna_Excel', 'Simbolo', 'Nombre', 'Funcion_MATLAB', 'Unidad', 'Rango_tipico', 'Que_mide', ...
        'Como_se_calcula', 'Como_leerla', 'Utilidad_probable', 'Advertencias_y_relaciones', 'Donde_se_usa'});

    Gr = {'Elipse de area minima', 'RODA_Boundary_centre_x, RODA_Boundary_centre_y, RODA_Boundary_min_radius, RODA_Boundary_max_radius, RODA_Boundary_inclination', ...
          'BASE: cinco numeros que describen UNA sola elipse: donde esta (x, y), cuanto mide (r_a, r_b) y cuanto esta girada (inc).', ...
          'Aportan informacion distinta entre si (posicion, tamano, orientacion), pero x, y e inc dependen del diseno (donde esta la plataforma, como esta orientada la arena), no de la estrategia. El tamano (r_a, r_b) si describe el nado.'; ...
          'Elipse de area minima (derivadas)', 'RODA_Boundary_eccentricity, RODA_Focus, RODA_Density, RODA_Centre_displacement, RODA_Inner_radius_variation', ...
          'DERIVADAS de la misma elipse: ecc solo usa r_a y r_b (forma); focus y density combinan r_a*r_b con la longitud L; D_ctr usa x e y; Ri_CV usa el centro de la elipse.', ...
          'Son recombinaciones de los numeros base: lo esperable es que muestren correlaciones altas entre si (verificable con Reducir_Metricas_v1). La informacion realmente propia de la elipse es TAMANO (area ~ r_a*r_b) y ALARGAMIENTO (ecc).'; ...
          'Cercania al centro / pared', 'Average_distance_to_centre_of_maze, Percent_in_smaller_thigmotaxis_zone, Percent_in_full_thigmotaxis_zone, RODA_Median_radius', ...
          'Todas cuantifican que tan cerca de la pared nado el animal.', 'Alta redundancia esperable (casi la misma informacion con distintos cortes).'; ...
          'Cercania a la plataforma', 'Average_distance_to_goal, IPE, RODA_Platform_proximity', ...
          'Cuanto tiempo o camino paso cerca de la meta.', 'Parcialmente redundantes; IPE agrega la dimension tiempo/velocidad.'; ...
          'Longitud / tiempo / velocidad', 'Distance_covered, RODA_Path_length, RODA_Latency, RODA_Average_speed, RODA_Speed_variance', ...
          'Cuanto, cuanto tiempo y a que ritmo nado.', 'Distance_covered y Path_length son casi iguales; longitud = velocidad x tiempo, asi que las tres no son independientes.'; ...
          'Direccion hacia la meta', 'Average_heading_error, Heading_resultant_error, Percent_in_angular_corridor', ...
          'Si el movimiento apunta a la plataforma.', 'El error promedio y el resultante responden a preguntas distintas (muestra a muestra vs movimiento neto).'; ...
          'Cobertura del espacio', 'Percent_of_maze_traversed, Quadrants_visited, RODA_Angular_dispersion', ...
          'Que parte de la alberca visito.', 'Quadrants_visited casi siempre vale 4 en ensayos largos: poca capacidad de discriminar.'};
    Tg = cell2table(Gr, 'VariableNames', {'Grupo', 'Metricas', 'Que_tienen_en_comun', 'Relacion_y_redundancia_esperada'});

    Nt = {'Recorte de RODA', ['RODA quita del FINAL de cada trayectoria los puntos que estan a <= 1.5 x radio de la plataforma desde su centro (el animal ya esta subiendo). ' ...
          'Se aplica UNA vez y TODAS las metricas de RODA se calculan sobre la trayectoria recortada. Con plataforma de 9 cm (PF) el umbral es 6.75 cm del centro, es decir 2.25 cm fuera del borde.']; ...
          'Tamano de plataforma que usa RODA aqui', ['RODA_config_proyecto toma el diametro de plataforma de cada ensayo (PF = 9 cm, RT = 11 cm, RD = 12 cm, CD y VC = 10 cm). ' ...
          'El original de RODA es 12 cm (radio 6), no 11 cm.']; ...
          'Que no se recorta', 'Las metricas de Pathfinder (PF_*) usan la trayectoria completa.'; ...
          'Extras del proyecto', 'RODA_Efficiency y RODA_Min_distance_to_platform no estan registradas en RODA; las agrego este proyecto.'; ...
          'Normalizacion', 'Solo r_12, r_iqr, D_ctr y Ri_CV estan en radios de arena; el resto esta en cm y depende del tamano de la alberca.'; ...
          'Como volver a generar este archivo', 'Test_Metricas_v3(id, ''RegenerarGlosario'', true)'};
    Tn = cell2table(Nt, 'VariableNames', {'Tema', 'Nota'});

    writetable(T, arch, 'Sheet', 'Glosario', 'WriteMode', 'overwritesheet');
    writetable(Tg, arch, 'Sheet', 'Grupos_de_metricas', 'WriteMode', 'overwritesheet');
    writetable(Tn, arch, 'Sheet', 'Notas_RODA', 'WriteMode', 'overwritesheet');
    if mostrar, fprintf('Glosario creado: %s\n', arch); end
end


% =========================================================================================
%                                        VARIOS
% =========================================================================================

function a = angulo_entre(v1, v2)
    a = acosd(min(max(dot(unitario(v1), unitario(v2)), -1), 1));
end

function u = unitario(v)
    n = norm(v);
    if n == 0, u = [0 0]; else, u = v / n; end
end

function r = redondeo_py(x)
% Redondeo de Python (empates .5 al par), como en PF_pct_alberca_recorrida.
    r = round(x);
    empate = abs(x - fix(x)) == 0.5;
    r(empate) = 2 * round(x(empate) / 2);
end

function s = fmt(x)
    if ischar(x), s = x; return; end
    if isstring(x), s = char(x); return; end
    if islogical(x), x = double(x); end
    if isnan(x), s = 'NaN'; elseif isinf(x), s = 'Inf'; else, s = sprintf('%.6g', x); end
end

function P = rutas_proyecto(raiz)
% Rutas del proyecto (este archivo vive en Proyecto/CODE/analysis) y path de common y extracted_metrics.
    aqui = fileparts(mfilename('fullpath'));
    if nargin < 1 || isempty(raiz), raiz = fileparts(fileparts(aqui)); end
    raiz = char(raiz);
    P.root = raiz;
    P.code = fullfile(raiz, 'CODE');
    addpath(fullfile(P.code, 'common'));
    sch = standard_schema();
    P.allraw = fullfile(raiz, 'DATA', sch.dir_all);
    P.analisis = fullfile(raiz, 'RESULTADOS', ['An' char(225) 'lisis_M' char(233) 'tricas_PF']);   % Analisis_Metricas_PF con acentos
    if isfolder(fullfile(P.code, 'extracted_metrics')), addpath(genpath(fullfile(P.code, 'extracted_metrics'))); end
end
