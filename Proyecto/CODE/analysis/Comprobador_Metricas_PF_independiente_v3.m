function R = Comprobador_Metricas_PF_independiente_v3(varargin)
%COMPROBADOR_METRICAS_PF_INDEPENDIENTE_V3  Comprueba VISUALMENTE las metricas de Pathfinder (PF) sobre trayectorias reales.
%
%   (El nombre no lleva acento porque MATLAB no admite acentos en nombres de funcion.)
%   Guia completa de preparacion y uso: Informe_Comprobador_Metricas_PF_independiente_v3.txt
%   Detalle de lo que cambio respecto a la v2:  CAMBIOS_v3_Figuras_y_corredor_mejorado.txt
%
%   USO
%     R = Comprobador_Metricas_PF_independiente_v3('PF-B6-311-01-01')
%     R = Comprobador_Metricas_PF_independiente_v3('PF-B6-311-01-01', 'PF-B6-311-09-01')   % varias: figuras y tablas independientes
%     R = Comprobador_Metricas_PF_independiente_v3('PF-B6-311-01-01', 'Recorte', 'adaptado')
%     R = Comprobador_Metricas_PF_independiente_v3('PF-B6-311-01-01', 'VerFiguras', false)  % solo guarda PNG
%
%   Las 12 metricas de PF + la metrica NUEVA "% en el corredor angular MEJORADO" (atan2, triangulo inicio -> plataforma).
%   Cada metrica se calcula TRES veces: INDEPENDIENTE (codigo propio, sin llamar a PF_*), FUNCION (la PF_* de extracted_metrics;
%   para el corredor mejorado es PF_pct_corredor_mejorado.m) y ORIGINAL PF (CSV de resultados del software original; solo ensayos PF
%   y 6 metricas). Una figura por metrica con la trayectoria real y el calculo dibujado; tabla resumen con las columnas "de 3 en 3";
%   una tabla por punto por metrica.
%
%   RECORTE (opcional): las x, y, t NUNCA se modifican. Se detecta el final del ensayo con la formula de RODA (desde el final, muestras a
%   <= FactorRecorte x radio de la plataforma) y se calculan las metricas en tres variantes: completa | "RODA sin modificar" |
%   "RODA adaptado". Las tres salen siempre en la hoja Recorte_RODA_vs_adaptado. La opcion 'Recorte' decide cual dibujan las figuras.
%
%   OPCIONES (pares nombre-valor, despues de los IDs)
%     'Recorte' 'ninguno' | 'roda' | 'adaptado'   variante que se dibuja y va a la columna Independiente (defecto 'ninguno')
%     'FactorRecorte' 1.5 | 'Guardar' true | 'Excel' true | 'VerFiguras' true | 'PNGzoom' true | 'MaxEjemplos' Inf
%     'Tolerancia' 1e-9 | 'RaizProyecto' '' | 'Mostrar' true
%
%   SALIDA: struct R (uno por ID) con ID, Archivo, Carpeta, Resumen, Detalle, Escalares, Original, Recorte, Comparacion_recorte,
%   Notas, Figuras, Archivos. Carpeta: RESULTADOS/evaluación de métricas de PF/<AAAAMMDD>_<ID>/
%   NO ejecutado en MATLAB al momento de entregarlo. Requiere MATLAB R2021a o posterior (datatips: R2019b+).

    % ------------------------------- opciones -------------------------------
    o = struct('Guardar', true, 'Excel', true, 'VerFiguras', true, 'MaxEjemplos', Inf, 'Tolerancia', 1e-9, 'RaizProyecto', '', ...
               'Mostrar', true, 'Recorte', 'ninguno', 'FactorRecorte', 1.5, 'PNGzoom', true);
    ids = {};
    i = 1;
    while i <= numel(varargin)
        a = varargin{i};
        if (ischar(a) || isstring(a)) && ~isempty(regexp(char(a), '^[A-Za-z0-9]+-[A-Za-z0-9]+-\d+-\d+-\d+(\.mat)?$', 'once'))
            ids{end+1} = regexprep(char(a), '\.mat$', ''); %#ok<AGROW>
            i = i + 1;
        elseif (ischar(a) || isstring(a)) && isfield(o, char(a)) && i < numel(varargin)
            o.(char(a)) = varargin{i + 1};
            i = i + 2;
        else
            error('Comprobador:entrada', 'Argumento %d no reconocido. Usa IDs (DATASET-CEPA-RATON-DIA-ENSAYO) y opciones nombre-valor.', i);
        end
    end
    if isempty(ids), error('Comprobador:sinid', 'Indica al menos un ID, p. ej. Comprobador_Metricas_PF_independiente_v3(''PF-B6-311-01-01'').'); end
    o.Recorte = lower(char(o.Recorte));
    if ~ismember(o.Recorte, {'ninguno', 'roda', 'adaptado'}), error('Comprobador:recorte', '''Recorte'' debe ser ''ninguno'', ''roda'' o ''adaptado''.'); end
    if ~(isnumeric(o.FactorRecorte) && isscalar(o.FactorRecorte) && o.FactorRecorte >= 1), error('Comprobador:factor', '''FactorRecorte'' debe ser un numero >= 1.'); end

    % ------------------------------- rutas -------------------------------
    aqui = fileparts(mfilename('fullpath'));                       % .../Proyecto/CODE/analysis
    raiz = fileparts(fileparts(aqui));
    if ~isempty(o.RaizProyecto), raiz = char(o.RaizProyecto); end
    addpath(fullfile(raiz, 'CODE', 'common'));
    d = dir(fullfile(raiz, 'CODE')); d = d([d.isdir]);
    hit = find(strcmpi({d.name}, 'extracted_metrics'), 1);
    if ~isempty(hit), addpath(genpath(fullfile(raiz, 'CODE', d(hit).name))); end
    sch = standard_schema();
    c.allraw   = fullfile(raiz, 'DATA', sch.dir_all);
    c.carpOrig = fullfile(raiz, 'DATA', sch.dir_original, dataset_name_v1('PF'), 'ORIGINAL_OUTPUT_DATA');
    c.salida   = fullfile(raiz, 'RESULTADOS', ['evaluaci' char(243) 'n de m' char(233) 'tricas de PF']);
    c.maxEj    = max(1, round(o.MaxEjemplos));
    c.tol      = o.Tolerancia;
    c.factor   = o.FactorRecorte;
    c.dibujar  = true;
    c.dt       = logical(o.VerFiguras);                            % datatips solo si las figuras se van a ver
    if o.VerFiguras, c.vis = 'on'; else, c.vis = 'off'; end
    c.col = struct('traj', [0.35 0.45 0.65], 'gris', [0.62 0.62 0.62], 'ok', [0.10 0.65 0.35], 'no', [0.85 0.25 0.20], ...
                   'meta', [0.97 0.78 0.20], 'azul', [0.15 0.40 0.85], 'naranja', [0.95 0.55 0.15], 'morado', [0.60 0.20 0.65]);
    reg = registro();
    faltan = {};
    for k = 1:size(reg, 1)
        if isempty(reg{k, 4}), continue; end
        if exist(reg{k, 4}, 'file') ~= 2
            if strcmp(reg{k, 1}, 'corredor_mej')
                warning('Comprobador:funcion', 'No encuentro PF_pct_corredor_mejorado.m en extracted_metrics: el corredor mejorado se calcula solo con el codigo independiente.');
                reg{k, 4} = '';
            else
                faltan{end+1} = reg{k, 4}; %#ok<AGROW>
            end
        end
    end
    if ~isempty(faltan), error('Comprobador:funciones', 'No encuentro en el path: %s (CODE/extracted_metrics). Raiz usada: %s', strjoin(faltan, ', '), raiz); end

    % ------------------------------- maestro del PF original (una sola lectura) -------------------------------
    M = [];
    if any(strncmpi(ids, 'PF-', 3))
        try
            M = leer_maestro(c.carpOrig);
        catch ME
            warning('Comprobador:original', 'No pude leer los resultados originales de PF (%s). La columna Original_PF quedara en NaN.', ME.message);
        end
    end

    % ------------------------------- cada ID -------------------------------
    salidas = cell(1, numel(ids));
    for k = 1:numel(ids)
        salidas{k} = procesar_id(ids{k}, reg, c, o, M);
    end
    R = [salidas{:}];
end


% =========================================================================================
%                                   REGISTRO DE METRICAS
% =========================================================================================

function reg = registro()
% clave | titulo | columna del Tabulador | funcion PF_* | unidad | manejador | campo del original | necesita plataforma | nota
    reg = { ...
      'distancia',       'Distancia recorrida',             'Distance_covered',                    'PF_distancia_recorrida',   'cm',           @m_distancia,   'totaldist', false, ...
          'El original suma un tramo extra (inicio desde (0,0)): no se espera coincidencia'; ...
      'ipe',             'IPE (Ideal Path Error)',          'IPE',                                 'PF_ipe',                   'cm*s',         @m_ipe,         'ipe',       true,  ...
          'Posible consecuencia del tramo extra del original en la distancia (ver hoja Notas)'; ...
      'rumbo',           'Error de rumbo promedio',         'Average_heading_error',               'PF_error_rumbo_promedio',  'grados',       @m_rumbo,       'headerr',   true,  'Diferencia con el original no explicada'; ...
      'dist_meta',       'Distancia media a la plataforma', 'Average_distance_to_goal',            'PF_dist_media_meta',       'cm',           @(D,c) m_distpunto(D, c, 'meta'),      'distavg', true, 'Diferencia con el original no explicada'; ...
      'dist_centro',     'Distancia media al centro',       'Average_distance_to_centre_of_maze',  'PF_dist_media_centro',     'cm',           @(D,c) m_distpunto(D, c, 'centro'),    '',        false, 'El original no exporta esta metrica'; ...
      'centroide',       'Distancia al centroide',          'Distance_to_swim_path_centroid',      'PF_dist_centroide',        'cm',           @(D,c) m_distpunto(D, c, 'centroide'), '',        false, 'El original no exporta esta metrica'; ...
      'corredor',        '% en el corredor angular',        'Percent_in_angular_corridor',         'PF_pct_corredor',          'fraccion 0-1', @m_corredor,    'corridor',  true,  'El original redondea a 2 decimales'; ...
      'anillo',          '% en el anillo (chaining)',       'Percent_in_annulus_zone',             'PF_pct_anillo',            'fraccion 0-1', @m_anillo,      '',          true,  'El original no exporta esta metrica'; ...
      'thigmo_chica',    '% en zona de pared chica',        'Percent_in_smaller_thigmotaxis_zone', 'PF_pct_thigmo_chica',      'fraccion 0-1', @(D,c) m_thigmo(D, c, true),  '', false, 'El original no exporta esta metrica'; ...
      'thigmo_completa', '% en zona de pared completa',     'Percent_in_full_thigmotaxis_zone',    'PF_pct_thigmo_completa',   'fraccion 0-1', @(D,c) m_thigmo(D, c, false), '', false, 'El original no exporta esta metrica'; ...
      'cuadrantes',      'Cuadrantes visitados',            'Quadrants_visited',                   'PF_cuadrantes_visitados',  'de 4',         @m_cuadrantes,  '',          false, 'El original no exporta esta metrica'; ...
      'cobertura',       'Cobertura de la alberca',         'Percent_of_maze_traversed',           'PF_pct_alberca_recorrida', 'celdas',       @m_cobertura,   'pcttrav',   false, ...
          'El original solo toma multiplos de 1/144 (rejilla 12x12); la nuestra es 11x11: no se espera coincidencia'; ...
      'corredor_mej',    '% en el corredor angular MEJORADO', 'Percent_in_angular_corridor_mejorado', 'PF_pct_corredor_mejorado', 'fraccion 0-1', @m_corredor_mej, '',        true, ...
          'Metrica NUEVA (atan2, triangulo inicio-plataforma): no existe en el original'};
end


% =========================================================================================
%                                   PROCESAR UN ID
% =========================================================================================

function S = procesar_id(id, reg, c, o, M)
    ruta = '';
    for g = {'WT', 'OTHER'}
        f = fullfile(c.allraw, g{1}, [id '.mat']);
        if isfile(f), ruta = f; break; end
    end
    if isempty(ruta), error('Comprobador:noexiste', 'No encuentro %s.mat en %s (carpetas WT y OTHER).', id, c.allraw); end
    D = estandarizar_indep(ruta, id);
    if D.n == 0, error('Comprobador:vacio', 'El ensayo %s no tiene muestras con posicion.', id); end

    % ---- recorte (las x, y, t de D no se tocan; solo se decide cuantas muestras usa cada variante) ----
    Cn = indice_recorte(D, c.factor);
    Dm = con_marca(D, Cn);
    modoAct = 'ninguno';
    if Cn.hay && strcmp(o.Recorte, 'roda')
        if Cn.nRODA >= 2
            Dm = recortar(D, Cn.nRODA, sprintf('descartadas por el recorte RODA sin modificar (%d)', D.n - Cn.nRODA)); modoAct = 'roda';
        else
            warning('Comprobador:recorte', 'El recorte RODA sin modificar dejaria %d muestra(s): se dibuja la trayectoria completa.', Cn.nRODA);
        end
    elseif Cn.hay && strcmp(o.Recorte, 'adaptado')
        Dm = recortar(D, Cn.nAdapt, sprintf('descartadas por el recorte RODA adaptado (%d)', D.n - Cn.nAdapt)); modoAct = 'adaptado';
    end

    if o.Mostrar
        fprintf('\n=== Comprobador_Metricas_PF_independiente_v3: %s ===\n', id);
        fprintf('Perfil de arena: %s | alberca %g cm | plataforma %s | %d muestras | duracion %.2f s\n', D.perfil, 2 * D.R, ...
            ternario(all(isfinite(D.goal)), sprintf('%g cm', D.goal_diam), 'NO conocida'), D.n, D.T(end) - D.T(1));
        if Cn.hay
            fprintf('Recorte (factor %.2f x radio de plataforma = %.2f cm): la cola final empieza en la muestra %d de %d | RODA sin modificar usa %d | RODA adaptado usa %d | modo dibujado: %s\n', ...
                c.factor, Cn.umbral, Cn.i0, D.n, Cn.nRODA, Cn.nAdapt, modoAct);
        else
            fprintf('Recorte: no aplica (%s).\n', Cn.motivo);
        end
    end

    carp = '';
    if o.Guardar
        carp = fullfile(c.salida, [datestr(now, 'yyyymmdd') '_' id]); %#ok<TNOW1,DATST>
        if ~isfolder(carp), mkdir(carp); end
    end

    % valores originales de PF (solo ensayos PF)
    O = struct('ok', false, 'trial_code', "", 'latencia', NaN, 'valores', struct());
    if strcmpi(D.codigo, 'PF') && ~isempty(M), O = emparejar_original(M, D, id); end
    if o.Mostrar && strcmpi(D.codigo, 'PF')
        if O.ok, fprintf('Original PF emparejado: Trial Code "%s", latencia %.2f s\n', char(O.trial_code), O.latencia);
        else, fprintf('Original PF: no se encontro pareja (raton + dia + latencia) o no hay archivo maestro.\n'); end
    end

    % ---- las tres variantes de recorte, solo valores (sin figuras) ----
    nM = size(reg, 1);
    c0 = c; c0.dibujar = false;
    vCom = valores_variante(reg, D, D.n, c0);
    if Cn.hay
        if Cn.nRODA >= 2, vRod = valores_variante(reg, D, Cn.nRODA, c0); else, vRod = NaN(nM, 1); end
        vAda = valores_variante(reg, D, Cn.nAdapt, c0);
    else
        vRod = vCom; vAda = vCom;
    end

    vInd = NaN(nM, 1); vFun = NaN(nM, 1); vOri = NaN(nM, 1);
    Detalle = struct(); escRows = cell(0, 3); figs = gobjects(nM, 1); archivos = {}; msgFun = strings(nM, 1);
    for m = 1:nM
        clave = reg{m, 1};
        if reg{m, 8} && ~all(isfinite(D.goal))
            [v, tpp, esc, f] = m_sin_meta(Dm, c, reg{m, 2});
        else
            [v, tpp, esc, f] = reg{m, 6}(Dm, c);
        end
        vInd(m) = v;
        if ~isempty(reg{m, 4})
            try
                Tm = feval(reg{m, 4}, ruta);
                vFun(m) = double(Tm{1, 2});
            catch ME
                msgFun(m) = string(ME.message);
            end
        end
        if ~isempty(reg{m, 7}) && O.ok && isfield(O.valores, reg{m, 7}), vOri(m) = O.valores.(reg{m, 7}); end
        Detalle.(clave) = tpp;
        for q = 1:size(esc, 1), escRows(end+1, :) = {string(reg{m, 2}), string(esc{q, 1}), double(esc{q, 2})}; end %#ok<AGROW>

        etiqRec = '';
        if ~strcmp(modoAct, 'ninguno'), etiqRec = sprintf(' | Independiente con recorte %s (%d de %d muestras)', modoAct, Dm.n, D.n); end
        if isempty(reg{m, 4}), txtFun = 'Funcion PF_*: no existe'; else, txtFun = sprintf('Funcion %s: %s', reg{m, 4}, fmt(vFun(m))); end
        pie_figura(f, sprintf('Independiente: %s | %s | Original PF: %s | %s%s', fmt(v), txtFun, ...
            ternario(isnan(vOri(m)), 'no aplica', fmt(vOri(m))), reg{m, 5}, etiqRec));
        if o.Guardar
            arch = fullfile(carp, sprintf('%s_%02d_%s.png', id, m, clave));
            archivos{end+1} = guardar_png(f, arch); %#ok<AGROW>
            if o.PNGzoom
                az = guardar_zoom(f, strrep(arch, '.png', '_zoom.png'));
                if ~isempty(az), archivos{end+1} = az; end %#ok<AGROW>
            end
        end
        if o.VerFiguras
            agregar_deslizador(f); agregar_vista_menu(f);
            figs(m) = f;
        else
            close(f);
        end
    end

    % ---- tabla resumen: columnas de 3 en 3 ----
    est = strings(nM, 1);
    for m = 1:nM
        if ~strcmp(modoAct, 'ninguno'), est(m) = "n/a (recorte activo)";
        elseif isempty(reg{m, 4}), est(m) = "n/a (sin funcion PF_*)";
        else, est(m) = string(estado(vInd(m), vFun(m), c.tol)); end
    end
    Resumen = table(string(reg(:, 2)), string(reg(:, 5)), vInd, vFun, vOri, vInd - vFun, vInd - vOri, est, string(reg(:, 3)), string(reg(:, 4)), string(reg(:, 9)), ...
        'VariableNames', {'Metrica', 'Unidad', 'Independiente', 'Funcion_PF', 'Original_PF', 'Dif_Indep_menos_Funcion', 'Dif_Indep_menos_Original', ...
                          'Comparacion_Indep_vs_Funcion', 'Columna_Tabulador', 'Funcion', 'Nota'});
    Escalares = cell2table(escRows, 'VariableNames', {'Metrica', 'Concepto', 'Valor'});

    % ---- hoja de recorte: completa | RODA sin modificar | RODA adaptado ----
    Comp = table(string(reg(:, 2)), string(reg(:, 5)), vCom, vRod, vAda, vRod - vCom, vAda - vCom, vAda - vRod, vFun, vOri, ...
        'VariableNames', {'Metrica', 'Unidad', 'Completa_sin_recorte', 'RODA_sin_modificar', 'RODA_adaptado', 'Dif_RODA_menos_Completa', ...
                          'Dif_Adaptado_menos_Completa', 'Dif_Adaptado_menos_RODA', 'Funcion_PF_completa', 'Original_PF'});
    InfoRecorte = info_recorte(D, Cn, c, modoAct);
    nn = D.n; idx = (1:nn)';
    RecPunto = table(idx, D.T - D.T(1), D.X, D.Y, Cn.dist, double(Cn.enzona), double(idx >= Cn.i0), double(idx <= Cn.nRODA), double(idx <= Cn.nAdapt), ...
        'VariableNames', {'N', 't_s', 'x_cm', 'y_cm', 'Dist_a_plataforma_cm', 'En_zona_umbral', 'En_cola_final', 'Usada_RODA_sin_modificar', 'Usada_RODA_adaptado'});
    Notas = notas_excel(D, reg, vCom, O, Cn);

    if any(msgFun ~= ""), disp(table(Resumen.Metrica(msgFun ~= ""), msgFun(msgFun ~= ""), 'VariableNames', {'Metrica', 'Error_de_la_funcion_PF'})); end
    if o.Mostrar
        disp(Resumen(:, {'Metrica', 'Independiente', 'Funcion_PF', 'Original_PF', 'Comparacion_Indep_vs_Funcion'}));
        fprintf('Independiente = Funcion en %d de %d metricas.\n', sum(est == "iguales"), nM);
        if Cn.hay, fprintf('Variantes de recorte (completa | RODA sin modificar | RODA adaptado): ver hoja Recorte_RODA_vs_adaptado.\n'); end
    end

    filasInfo = {'ID', id; 'Archivo', ruta; 'Perfil_arena', D.perfil; 'Escala_a_cm', num2str(D.escala); 'Radio_alberca_cm', num2str(D.R); ...
                 'Plataforma_x_cm', num2str(D.goal(1)); 'Plataforma_y_cm', num2str(D.goal(2)); 'Diametro_plataforma_cm', num2str(D.goal_diam); ...
                 'N_muestras', num2str(D.n); 'Duracion_s', num2str(D.T(end) - D.T(1)); 'Original_PF_emparejado', ternario(O.ok, 'si', 'no'); ...
                 'Original_Trial_Code', char(O.trial_code); 'Recorte_modo_dibujado', modoAct; 'Factor_recorte', num2str(c.factor); ...
                 'Fecha_corrida', datestr(now); 'Version', 'Comprobador_Metricas_PF_independiente_v3'}; %#ok<TNOW1,DATST>
    Info = cell2table(filasInfo, 'VariableNames', {'Campo', 'Valor'});

    S = struct('ID', id, 'Archivo', ruta, 'Carpeta', carp, 'Resumen', Resumen, 'Detalle', Detalle, 'Escalares', Escalares, ...
               'Original', O, 'Recorte', Cn, 'Comparacion_recorte', Comp, 'Notas', Notas, 'Figuras', figs, 'Archivos', {archivos});
    if o.Guardar
        archMat = fullfile(carp, [id '_evaluacion_metricas.mat']);
        save(archMat, 'Resumen', 'Detalle', 'Escalares', 'Info', 'Comp', 'InfoRecorte', 'RecPunto', 'Notas');
        S.Archivos{end+1} = archMat;
        if o.Excel
            archX = fullfile(carp, [id '_evaluacion_metricas.xlsx']);
            try
                if isfile(archX), delete(archX); end
                writetable(Resumen, archX, 'Sheet', 'Resumen');
                writetable(Comp, archX, 'Sheet', 'Recorte_RODA_vs_adaptado');
                writetable(InfoRecorte, archX, 'Sheet', 'Recorte_info');
                writetable(RecPunto, archX, 'Sheet', 'Recorte_por_punto');
                writetable(Escalares, archX, 'Sheet', 'Intermedios_escalares');
                writetable(Notas, archX, 'Sheet', 'Notas');
                writetable(Info, archX, 'Sheet', 'Info');
                for m = 1:nM
                    writetable(Detalle.(reg{m, 1}), archX, 'Sheet', sprintf('%02d_%s', m, reg{m, 1}));
                end
                S.Archivos{end+1} = archX;
                if o.Mostrar, fprintf('Guardado: %s\n', archX); end
            catch MEx
                warning('Comprobador:excel', 'No pude escribir el Excel (%s). El .mat y los PNG si se guardaron.', MEx.message);
            end
        end
        if o.Mostrar, fprintf('Resultados en: %s\n', carp); end
    end
end

function s = estado(v, vf, tol)
    if isnan(v) && isnan(vf), s = 'iguales';
    elseif isnan(v) || isnan(vf), s = 'DIFIEREN';
    elseif abs(v - vf) <= tol * max(1, abs(vf)), s = 'iguales';
    else, s = 'DIFIEREN'; end
end

function v = valores_variante(reg, D, nKeep, c0)
% Valor de las metricas usando solo las primeras nKeep muestras (sin figuras). D no se modifica.
    nM = size(reg, 1); v = NaN(nM, 1);
    if nKeep < 2, return; end
    Dv = D; Dv.X = D.X(1:nKeep); Dv.Y = D.Y(1:nKeep); Dv.T = D.T(1:nKeep); Dv.n = nKeep; Dv.cola = cola_vacia();
    for m = 1:nM
        if reg{m, 8} && ~all(isfinite(Dv.goal)), continue; end
        try
            [vm, ~, ~, ~] = reg{m, 6}(Dv, c0);
            v(m) = vm;
        catch
            v(m) = NaN;
        end
    end
end


% =========================================================================================
%                                   RECORTE (formula de RODA)
% =========================================================================================

function Cn = indice_recorte(D, factor)
% RODA_preprocesar, paso 4: desde el FINAL, mientras la muestra este a <= factor x radio de plataforma de la plataforma, se descarta.
%   i0 = primera muestra de esa cola final contigua.
%   RODA sin modificar: usa las muestras 1 .. i0-1   (descarta tambien la primera muestra de la cola, como RODA)
%   RODA adaptado     : usa las muestras 1 .. i0     (conserva la primera muestra que entro a la zona)
    n = D.n;
    Cn = struct('hay', false, 'i0', n + 1, 'nRODA', n, 'nAdapt', n, 'umbral', factor * D.goal_diam / 2, 'motivo', '', ...
                'dist', NaN(n, 1), 'enzona', false(n, 1), 'contacto', NaN);
    if all(isfinite(D.goal))
        Cn.dist = sqrt((D.X - D.goal(1)) .^ 2 + (D.Y - D.goal(2)) .^ 2);
        Cn.enzona = Cn.dist <= Cn.umbral;
    end
    if D.probe, Cn.motivo = 'ensayo probe: no hay plataforma, no se recorta'; return; end
    if ~all(isfinite(D.goal)), Cn.motivo = 'plataforma desconocida'; return; end
    k = n;
    while k >= 1 && Cn.enzona(k), k = k - 1; end
    i0 = k + 1;
    if i0 > n, Cn.motivo = 'la ultima muestra esta fuera de la zona: el ensayo no termino sobre la plataforma'; return; end
    if i0 < 2, Cn.motivo = 'toda la trayectoria esta dentro de la zona (empieza sobre la plataforma)'; return; end
    Cn.hay = true; Cn.i0 = i0; Cn.nAdapt = i0; Cn.nRODA = i0 - 1;
    kk = find(Cn.dist(i0:n) <= D.goal_diam / 2, 1);
    if ~isempty(kk), Cn.contacto = i0 + kk - 1; end
    Cn.motivo = 'recorte aplicado';
end

function Dm = recortar(D, nKeep, txt)
% Usa solo las primeras nKeep muestras; las demas quedan en Dm.cola (solo para dibujarlas). D no se modifica.
    Dm = D;
    Dm.X = D.X(1:nKeep); Dm.Y = D.Y(1:nKeep); Dm.T = D.T(1:nKeep); Dm.n = nKeep;
    ii = (nKeep + 1:D.n)';
    Dm.cola = struct('X', D.X(ii), 'Y', D.Y(ii), 'T', D.T(ii), 'idx', ii, 'descartada', true, 'txt', txt);
end

function Dm = con_marca(D, Cn)
% Sin recortar: las muestras que descartaria el recorte adaptado se marcan con un aro gris (informativo; siguen contando).
    Dm = D;
    if Cn.hay && Cn.nAdapt < D.n
        ii = (Cn.nAdapt + 1:D.n)';
        Dm.cola = struct('X', D.X(ii), 'Y', D.Y(ii), 'T', D.T(ii), 'idx', ii, 'descartada', false, ...
                         'txt', sprintf('descartaria el recorte RODA adaptado (%d; siguen contando)', numel(ii)));
    else
        Dm.cola = cola_vacia();
    end
end

function cv = cola_vacia()
    cv = struct('X', zeros(0, 1), 'Y', zeros(0, 1), 'T', zeros(0, 1), 'idx', zeros(0, 1), 'descartada', false, 'txt', '');
end

function Tb = info_recorte(D, Cn, c, modoAct)
    tf = @(k) D.T(k) - D.T(1);
    filas = {'Muestras totales', num2str(D.n); 'Factor de recorte (x radio de plataforma)', num2str(c.factor); 'Radio de plataforma (cm)', num2str(D.goal_diam / 2); ...
             'Umbral de la zona (cm)', num2str(Cn.umbral); 'Hay recorte', ternario(Cn.hay, 'si', 'no'); 'Motivo', Cn.motivo; ...
             'Primera muestra de la cola final (i0)', ternario(Cn.hay, num2str(Cn.i0), '-'); ...
             'Primera muestra dentro del radio real de la plataforma (dentro de la cola)', ternario(isnan(Cn.contacto), '-', num2str(Cn.contacto)); ...
             'Muestras que usa RODA sin modificar', num2str(Cn.nRODA); 'Muestras que usa RODA adaptado', num2str(Cn.nAdapt); ...
             'Muestras descartadas RODA sin modificar', num2str(D.n - Cn.nRODA); 'Muestras descartadas RODA adaptado', num2str(D.n - Cn.nAdapt); ...
             'Tiempo final completa (s)', num2str(tf(D.n)); 'Tiempo final RODA sin modificar (s)', ternario(Cn.nRODA >= 1, num2str(tf(max(Cn.nRODA, 1))), '-'); ...
             'Tiempo final RODA adaptado (s)', num2str(tf(Cn.nAdapt)); 'Variante dibujada en las figuras', modoAct};
    Tb = cell2table(filas, 'VariableNames', {'Concepto', 'Valor'});
end

function Nt = notas_excel(D, reg, vCom, O, Cn)
    iD = find(strcmp(reg(:, 1), 'distancia'), 1); iI = find(strcmp(reg(:, 1), 'ipe'), 1);
    t1 = ['El software original de Pathfinder suma a la distancia recorrida un tramo extra (desde (0,0) hasta el primer punto), segun lo documentado en el proyecto; ' ...
          'PF_distancia_recorrida y este comprobador NO lo suman. Como la velocidad media (distancia / duracion) alimenta al IPE, una distancia distinta cambia el nado ideal ' ...
          'y con ello el IPE del original. Es una HIPOTESIS: se prueba ensayo por ensayo en la fila siguiente y no se cumple siempre.'];
    t2 = 'No hay valor original emparejado para este ensayo (o no es PF): no se pudo evaluar la hipotesis con numeros.';
    if O.ok && all(isfinite(D.goal)) && isfield(O.valores, 'totaldist') && isfinite(O.valores.totaldist) && isfinite(vCom(iD))
        extra = O.valores.totaldist - vCom(iD);
        if extra > 0
            ipeH = ipe_hipotesis(D, extra); ipeI = vCom(iI); ipeO = O.valores.ipe;
            if abs(ipeH - ipeO) < abs(ipeI - ipeO), vered = 'El recalculado se acerca MAS al original que el independiente: apoya la hipotesis en este ensayo.';
            else, vered = 'El recalculado NO se acerca mas al original que el independiente: la hipotesis NO explica este ensayo.'; end
            t2 = sprintf(['En este ensayo: distancia original %.2f cm vs independiente %.2f cm (diferencia %.2f cm; distancia centro->inicio %.2f cm). ' ...
                          'IPE recalculado sumando esa diferencia a la distancia: %.2f; IPE original: %.2f; IPE independiente sin esa suma: %.2f. %s'], ...
                          O.valores.totaldist, vCom(iD), extra, hypot(D.X(1), D.Y(1)), ipeH, ipeO, ipeI, vered);
        end
    end
    filas = {'Diferencias con el original PF (hipotesis)', t1; 'Esta hipotesis en este ensayo', t2; ...
             'Cobertura', 'El original solo toma multiplos de 1/144 (rejilla 12x12); la nuestra es 11x11: no se esperan valores iguales.'; ...
             'Corredor angular', 'El original parece redondear a 2 decimales; una diferencia de ese orden es esperable.'; ...
             'Corredor angular MEJORADO', ['Metrica nueva (no existe en Pathfinder): angulo con atan2 respecto a la recta inicio->plataforma (+/- 20 grados) y proyeccion sobre ese eje <= distancia a la plataforma. ' ...
                                           'Forma un triangulo: no cuenta lo que queda detras del inicio ni mas alla de la meta. Se corta a la altura del CENTRO de la plataforma.']; ...
             'Error de rumbo y distancia media a la plataforma', 'Sus diferencias con el original NO estan explicadas: no se asume que el error este de un lado u otro.'; ...
             'Que compara la columna Comparacion_Indep_vs_Funcion', 'Solo independiente contra funcion PF_*. NO incluye al original PF.'; ...
             'Recorte (RODA)', ['Las columnas Independiente, Funcion_PF y Original_PF usan la trayectoria completa (salvo que se pida la opcion Recorte). ' ...
                                'La hoja Recorte_RODA_vs_adaptado compara completa, RODA sin modificar y RODA adaptado. Las x, y, t originales nunca se modifican.']; ...
             'Recorte en este ensayo', Cn.motivo};
    Nt = cell2table(filas, 'VariableNames', {'Tema', 'Nota'});
end

function v = ipe_hipotesis(D, extra)
% IPE con la distancia aumentada en "extra" cm (solo para probar la hipotesis del tramo extra del original).
    n = D.n; g = D.goal;
    dist = sum(sqrt(diff(D.X) .^ 2 + diff(D.Y) .^ 2)) + extra;
    dur = D.T(end) - D.T(1);
    if dur ~= 0, vel = dist / dur; else, vel = 0; end
    if n < 2, sr = 1; else, sr = dur / (n - 1); end
    ideal = hypot(g(1) - D.X(1), g(2) - D.Y(1)); tope = ceil(D.goal_diam / 2); acum = 0;
    while ideal > tope
        acum = acum + ideal; ideal = ideal - vel * sr;
        if acum > 1000000, break; end
    end
    v = max((sum(hypot(D.X - g(1), D.Y - g(2))) - acum) * sr, 0);
end


% =========================================================================================
%                          ARENA ESTANDAR (calculo propio, independiente de PF_estandarizar_arena)
% =========================================================================================

function D = estandarizar_indep(ruta, id)
% Mismos perfiles que PF_/RT_/RD_/GEN_estandarizar_arena: PF 100/9 cm, RT 300/11, RD 200/12, otro = la arena del propio archivo.
% Corredor 40 grados (total), anillo 25 cm, zona de pared 15 cm (la "chica" es la mitad). Las x, y, t del .mat NO se modifican
% (solo se pasa a cm con el centro en (0,0) y se descartan las muestras con NaN, igual que las funciones PF_*).
    S = load(ruta);
    x = double(S.x(:)); y = double(S.y(:)); t = double(S.t(:));
    ok = ~(isnan(x) | isnan(y) | isnan(t));
    codigo = upper(strtok(id, '-'));
    switch codigo
        case 'PF', diam = 100; gd = 9;  perfil = 'PF';  escala = diam / (2 * S.arena.r);
        case 'RT', diam = 300; gd = 11; perfil = 'RT';  escala = diam / (2 * S.arena.r);
        case 'RD', diam = 200; gd = 12; perfil = 'RD';  escala = diam / (2 * S.arena.r);
        otherwise, diam = 2 * S.arena.r; gd = 2 * S.arena.goal_r; perfil = 'GEN'; escala = 1;
    end
    D.id = id; D.codigo = codigo; D.perfil = perfil; D.escala = escala;
    D.X = (x(ok) - S.arena.cx) * escala;
    D.Y = (y(ok) - S.arena.cy) * escala;
    D.T = t(ok);
    D.n = numel(D.X);
    D.R = diam / 2;
    D.goal = [(S.arena.goal_x - S.arena.cx) * escala, (S.arena.goal_y - S.arena.cy) * escala];
    D.goal_diam = gd;
    D.corr = 40; D.chain = 25; D.thig = 15;
    D.probe = isfield(S, 'probe') && ~isempty(S.probe) && logical(S.probe(1));
    D.cola = cola_vacia();
end


% =========================================================================================
%                                   LAS METRICAS (calculo + figura)
%   cada funcion devuelve: v (valor), tpp (tabla POR PUNTO), esc (celdas {concepto, valor}), f (figura; [] si c.dibujar = false)
% =========================================================================================

function [v, tpp, esc, f] = m_distancia(D, c)
    n = D.n;
    if n < 2, paso = zeros(n, 1); else, paso = [0; sqrt(diff(D.X) .^ 2 + diff(D.Y) .^ 2)]; end
    acum = cumsum(paso);
    v = acum(end);
    tpp = base(D); tpp.Paso_cm = paso; tpp.Acumulada_cm = acum;
    esc = {'Numero de pasos', max(n - 1, 0); 'Distancia recorrida (suma de pasos)', v; 'Distancia centro -> inicio (referencia, NO se suma)', hypot(D.X(1), D.Y(1))};
    f = []; if ~c.dibujar, return; end

    t = D.T - D.T(1);
    [f, ax, axd] = nueva_fig(c, 'Distancia recorrida', true);
    hA = dibujar_arena(ax, D, c);
    plot(ax, D.X, D.Y, '-', 'Color', c.col.gris, 'LineWidth', 0.8, 'HandleVisibility', 'off');
    hS = scatter(ax, D.X, D.Y, 16, acum, 'filled', 'HandleVisibility', 'off');
    poner_datatip(hS, {'Muestra', (1:n)'; 't (s)', t; 'Distancia acumulada (cm)', acum; 'Paso (cm)', paso});
    colormap(ax, parula(256)); cb = colorbar(ax, 'Location', 'eastoutside'); cb.Label.String = 'distancia acumulada (cm)';
    filas = cell(max(n - 1, 0), 1);
    for k = 2:n, filas{k - 1} = {'Paso (numero)', k - 1; 'Longitud del paso (cm)', paso(k); 'Distancia acumulada (cm)', acum(k)}; end
    hT = trazos(ax, D.X(1:n - 1), D.Y(1:n - 1), D.X(2:n), D.Y(2:n), ':', c.col.no, 2.2, 'trayectoria', filas, c);
    if v > 0
        cand = [25 50 100 200 250 500 1000 2000 5000];
        kk = find(v ./ cand <= 14, 1, 'first'); if isempty(kk), kk = numel(cand); end
        for hito = cand(kk):cand(kk):floor(v)
            [~, q] = min(abs(acum - hito));
            plot(ax, D.X(q), D.Y(q), 'k.', 'MarkerSize', 16, 'HandleVisibility', 'off');
            text(ax, D.X(q), D.Y(q), sprintf('  %d cm', hito), 'FontSize', 9, 'FontWeight', 'bold');
        end
    end
    hs = ini_fin(ax, D); hc = marcar_cola(ax, D);
    leyenda(ax, [hA(:); hs(:); hT(:); hc(:)]);
    hold(axd, 'on');
    h1 = plot(axd, t, acum, '.-', 'Color', c.col.azul, 'LineWidth', 1.5, 'MarkerSize', 10);
    poner_datatip(h1, {'Muestra', (1:n)'; 't (s)', t; 'Distancia acumulada (cm)', acum}, false);
    xlabel(axd, 'tiempo (s)'); ylabel(axd, 'distancia acumulada (cm)'); grid(axd, 'on'); box(axd, 'on');
    marcar_corte_t(axd, D);
    titulos(f, sprintf('Distancia recorrida = %.2f cm', v), sprintf('Suma de la longitud de cada paso entre muestras consecutivas (%d pasos). Lineas punteadas: la trayectoria, paso a paso (clic = dato).', max(n - 1, 0)));

    seg = cell(n, 1); txt = cell(n, 1);
    for k = 1:n
        if k > 1, seg{k} = [D.X(k - 1) D.Y(k - 1); D.X(k) D.Y(k)]; end
        txt{k} = sprintf('t = %.2f s | paso = %.2f cm | acumulada = %.2f cm', t(k), paso(k), acum(k));
    end
    guardar_ayuda(f, struct('X', D.X, 'Y', D.Y, 'seg', {seg}, 'txt', {txt}, 't', t, 'ser', acum, 'ax', ax, 'axd', axd, 'yy', false));
end

function [v, tpp, esc, f] = m_ipe(D, c)
% IPE = (suma de distancias reales a la plataforma - suma de las de un nado recto a la misma velocidad media) x tiempo entre muestras (min 0)
    n = D.n; g = D.goal; X = D.X; Y = D.Y;
    dist = sum(sqrt(diff(X) .^ 2 + diff(Y) .^ 2));
    dur = D.T(end) - D.T(1);
    if dur ~= 0, vel = dist / dur; else, vel = 0; end
    if n < 2, sr = 1; else, sr = dur / (n - 1); end
    d0 = hypot(g(1) - X(1), g(2) - Y(1));
    tope = ceil(D.goal_diam / 2);
    lista = zeros(0, 1); ideal = d0; acc = 0;                    % nado ideal construido paso a paso (lo que se dibuja)
    while ideal > tope
        lista(end + 1, 1) = ideal; %#ok<AGROW>
        acc = acc + ideal;
        ideal = ideal - vel * sr;
        if acc > 1000000, break; end
    end
    s = vel * sr; acumCF = NaN;                                  % valor independiente: serie aritmetica (formula cerrada)
    if d0 <= tope
        acum = 0; acumCF = 0;
    elseif s > 0
        mm = ceil((d0 - tope) / s);
        acumCF = mm * d0 - s * mm * (mm - 1) / 2;
        if acumCF > 1000000, acum = acc; else, acum = acumCF; end
    else
        acum = acc;
    end
    dg = hypot(X - g(1), Y - g(2));
    sumaReal = sum(dg);
    v = max((sumaReal - acum) * sr, 0);

    nr = max(n, numel(lista));
    pad = @(a) [a(:); NaN(nr - numel(a), 1)];
    tpp = table((1:nr)', pad(D.T - D.T(1)), pad(X), pad(Y), pad(dg), pad(lista), ...
        'VariableNames', {'N', 't_s', 'x_cm', 'y_cm', 'Dist_real_a_meta_cm', 'Dist_ideal_a_meta_cm'});
    esc = {'Velocidad media (cm/s)', vel; 'Tiempo entre muestras (s)', sr; 'Distancia inicio -> plataforma (cm)', d0; 'Radio de plataforma redondeado (cm)', tope; ...
           'Pasos del nado ideal', numel(lista); 'Suma real de distancias (cm)', sumaReal; 'Suma ideal paso a paso (cm)', acc; 'Suma ideal formula cerrada (cm)', acumCF; ...
           'Suma ideal usada (cm)', acum};
    f = []; if ~c.dibujar, return; end

    t = D.T - D.T(1);
    idealK = [lista; NaN(max(n - numel(lista), 0), 1)]; idealK = idealK(1:n);
    [f, ax, axd] = nueva_fig(c, 'IPE', true);
    hA = dibujar_arena(ax, D, c);
    plot(ax, X, Y, '-', 'Color', c.col.gris, 'LineWidth', 0.8, 'HandleVisibility', 'off');
    hS = scatter(ax, X, Y, 14, t, 'filled', 'HandleVisibility', 'off');
    poner_datatip(hS, {'Muestra', (1:n)'; 't (s)', t; 'Distancia real a la plataforma (cm)', dg; 'Distancia ideal en esta muestra (cm)', idealK});
    colormap(ax, parula(256)); cb = colorbar(ax, 'Location', 'eastoutside'); cb.Label.String = 'tiempo (s)';
    filas = cell(n, 1);
    for k = 1:n, filas{k} = {'Muestra', k; 't (s)', t(k); 'Distancia real a la plataforma (cm)', dg(k); 'Distancia ideal en esta muestra (cm)', idealK(k)}; end
    h1 = trazos(ax, X, Y, repmat(g(1), n, 1), repmat(g(2), n, 1), ':', c.col.naranja, 1.3, 'distancia real a la plataforma', filas, c);
    h2 = plot(ax, [X(1) g(1)], [Y(1) g(2)], '--', 'Color', c.col.azul, 'LineWidth', 1.8, 'DisplayName', 'nado ideal (recta)');
    poner_datatip(h2, {'Distancia inicio -> plataforma (cm)', d0; 'Velocidad media (cm/s)', vel});
    u = [X(1) - g(1), Y(1) - g(2)]; if norm(u) > 0, u = u / norm(u); end
    h3 = gobjects(0);
    if ~isempty(lista)
        pos = [g(1) g(2)] + lista * u;
        h3 = scatter(ax, pos(:, 1), pos(:, 2), 14, c.col.azul, 'filled', 'DisplayName', 'posiciones del nado ideal (una por muestra)');
        poner_datatip(h3, {'Muestra ideal', (1:numel(lista))'; 'Distancia ideal a la plataforma (cm)', lista});
    end
    hs = ini_fin(ax, D); hc = marcar_cola(ax, D);
    leyenda(ax, [hA(:); hs(:); h1(:); h2; h3(:); hc(:)]);
    hold(axd, 'on');
    area(axd, t, dg, 'FaceColor', c.col.naranja, 'FaceAlpha', 0.30, 'EdgeColor', 'none', 'HandleVisibility', 'off');
    hr = plot(axd, t, dg, '.-', 'Color', c.col.naranja, 'LineWidth', 1.3, 'MarkerSize', 9, 'DisplayName', 'raton (real)');
    poner_datatip(hr, {'Muestra', (1:n)'; 't (s)', t; 'Distancia real a la plataforma (cm)', dg}, false);
    if ~isempty(lista)
        ti = (0:numel(lista) - 1)' * sr;
        area(axd, ti, lista, 'FaceColor', c.col.azul, 'FaceAlpha', 0.35, 'EdgeColor', 'none', 'HandleVisibility', 'off');
        hi = plot(axd, ti, lista, '.-', 'Color', c.col.azul, 'LineWidth', 1.3, 'MarkerSize', 9, 'DisplayName', 'nado ideal');
        poner_datatip(hi, {'Muestra ideal', (1:numel(lista))'; 't (s)', ti; 'Distancia ideal a la plataforma (cm)', lista}, false);
    end
    marcar_corte_t(axd, D);
    xlabel(axd, 'tiempo (s)'); ylabel(axd, 'distancia a la plataforma (cm)'); grid(axd, 'on'); box(axd, 'on'); legend(axd, 'Location', 'northeast');
    title(axd, sprintf('IPE = (%.1f - %.1f) x %.4f s', sumaReal, acum, sr), 'FontSize', 10);
    titulos(f, sprintf('IPE = %.2f cm*s', v), sprintf('Compara la distancia a la plataforma del raton con la de un nado recto a su misma velocidad media (%.2f cm/s). IPE = area naranja - area azul (minimo 0). Clic en una linea = dato.', vel));

    seg = cell(n, 1); txt = cell(n, 1);
    for k = 1:n
        seg{k} = [X(k) Y(k); g(1) g(2)];
        txt{k} = sprintf('t = %.2f s | distancia real = %.2f cm | ideal = %s', t(k), dg(k), ternario(isnan(idealK(k)), 'ya llego (sin valor)', sprintf('%.2f cm', idealK(k))));
    end
    guardar_ayuda(f, struct('X', X, 'Y', Y, 'seg', {seg}, 'txt', {txt}, 't', t, 'ser', dg, 'ax', ax, 'axd', axd, 'yy', false));
end

function [v, tpp, esc, f] = m_rumbo(D, c)
% Angulo entre el ultimo paso y la direccion a la plataforma; se actualiza solo si x previa ~= 0, x ~= x previa y x ~= x inicial (regla heredada de PF).
    n = D.n; g = D.goal; X = D.X; Y = D.Y; sx = X(1); R = D.R;
    px = [0; X(1:n - 1)]; py = [0; Y(1:n - 1)];
    evalu = (px ~= 0) & ((X - px) ~= 0) & ((X - sx) ~= 0);
    ang = NaN(n, 1); ugo = zeros(n, 2); ust = zeros(n, 2);
    for k = find(evalu)'
        ugo(k, :) = unitario([g(1) - X(k), g(2) - Y(k)]);
        ust(k, :) = unitario([X(k) - px(k), Y(k) - py(k)]);
        ang(k) = abs(acosd(min(max(dot(ugo(k, :), ust(k, :)), -1), 1)));
    end
    ult = cummax(double(evalu) .* (1:n)');                       % indice de la ultima muestra evaluada
    serie = zeros(n, 1); hay = ult > 0; serie(hay) = ang(ult(hay));
    acumS = cumsum(serie); promAcum = acumS ./ (1:n)';
    v = acumS(end) / n;
    tpp = base(D); tpp.Evaluada = double(evalu); tpp.Angulo_calculado_grados = ang; tpp.Angulo_vigente_grados = serie;
    tpp.Suma_acumulada_grados = acumS; tpp.Promedio_acumulado_grados = promAcum;
    esc = {'Muestras evaluadas', nnz(evalu); 'Muestras sin evaluar (arrastran el valor anterior)', n - nnz(evalu); 'Suma de angulos vigentes', acumS(end); 'Muestras totales', n};
    f = []; if ~c.dibujar, return; end

    t = D.T - D.T(1);
    [f, ax, axd] = nueva_fig(c, 'Error de rumbo', true);
    hA = dibujar_arena(ax, D, c);
    plot(ax, X, Y, '-', 'Color', c.col.gris, 'LineWidth', 0.8, 'HandleVisibility', 'off');
    hS = scatter(ax, X, Y, 20, serie, 'filled', 'HandleVisibility', 'off');
    poner_datatip(hS, {'Muestra', (1:n)'; 't (s)', t; 'Angulo calculado (grados)', ang; 'Angulo vigente (grados)', serie; 'Evaluada (1 = si)', double(evalu)});
    colormap(ax, parula(256)); caxis(ax, [0 180]); cb = colorbar(ax, 'Location', 'eastoutside'); cb.Label.String = 'error de rumbo (grados)';
    h0 = plot(ax, X(~evalu), Y(~evalu), 'x', 'Color', c.col.gris, 'MarkerSize', 7, 'LineWidth', 1.2, 'DisplayName', sprintf('sin evaluar (%d)', nnz(~evalu)));
    ie = find(evalu);
    if numel(ie) > c.maxEj, ie = unique(ie(round(linspace(1, numel(ie), c.maxEj)))); end
    hg = gobjects(0); hp = gobjects(0);
    if ~isempty(ie)
        if n >= 2, L = max(1.2 * median(hypot(diff(X), diff(Y))), 0.03 * R); else, L = 0.1 * R; end
        filasG = cell(numel(ie), 1); filasS = cell(numel(ie), 1);
        for q = 1:numel(ie)
            k = ie(q);
            filasG{q} = {'Muestra', k; 't (s)', t(k); 'Angulo de error (grados)', ang(k); 'Linea (1 = hacia la plataforma)', 1};
            filasS{q} = {'Muestra', k; 't (s)', t(k); 'Angulo de error (grados)', ang(k); 'Linea (2 = ultimo paso)', 2};
        end
        hg = trazos(ax, X(ie), Y(ie), X(ie) + L * ugo(ie, 1), Y(ie) + L * ugo(ie, 2), ':', c.col.ok, 1.6, 'direccion hacia la plataforma', filasG, c);
        hp = trazos(ax, X(ie), Y(ie), X(ie) + L * ust(ie, 1), Y(ie) + L * ust(ie, 2), ':', 'k', 1.8, 'direccion del ultimo paso', filasS, c);
    end
    hs = ini_fin(ax, D); hc = marcar_cola(ax, D);
    leyenda(ax, [hA(:); hs(:); h0; hg(:); hp(:); hc(:)]);

    hold(axd, 'on');                                              % eje izquierdo: angulo en cada muestra y promedio
    h1 = plot(axd, t, serie, '.-', 'Color', c.col.azul, 'LineWidth', 1, 'MarkerSize', 9, 'DisplayName', 'error vigente en cada muestra');
    poner_datatip(h1, {'Muestra', (1:n)'; 't (s)', t; 'Angulo vigente (grados)', serie; 'Evaluada (1 = si)', double(evalu)}, false);
    plot(axd, t(~evalu), serie(~evalu), 'x', 'Color', c.col.gris, 'MarkerSize', 6, 'DisplayName', 'sin evaluar');
    h3 = plot(axd, [t(1) t(end)], [v v], '--', 'Color', c.col.no, 'LineWidth', 1.8, 'DisplayName', sprintf('promedio = %.2f grados', v));
    poner_datatip(h3, {'Promedio (grados)', v}, false);
    marcar_corte_t(axd, D);
    yyaxis(axd, 'right');                                          % eje derecho: SUMA ACUMULADA de los angulos (su total / n = el promedio)
    hold(axd, 'on');
    h4 = plot(axd, t, acumS, '-', 'Color', [0.55 0.35 0.75], 'LineWidth', 1.6, 'DisplayName', sprintf('suma acumulada de angulos (total = %.0f grados)', acumS(end)));
    poner_datatip(h4, {'Muestra', (1:n)'; 't (s)', t; 'Suma acumulada (grados)', acumS; 'Promedio hasta aqui (grados)', promAcum}, false);
    ylabel(axd, 'suma acumulada de angulos (grados)');
    yyaxis(axd, 'left');
    ylim(axd, [0 180]); xlabel(axd, 'tiempo (s)'); ylabel(axd, 'grados (0 = directo, 180 = de espaldas)'); grid(axd, 'on'); box(axd, 'on'); legend(axd, 'Location', 'best');
    title(axd, sprintf('suma total = %.0f grados / %d muestras = promedio %.2f grados', acumS(end), n, v), 'FontSize', 10);
    titulos(f, sprintf('Error de rumbo promedio = %.2f grados', v), sprintf(['Angulo entre la linea punteada negra (ultimo paso) y la verde (hacia la plataforma). Todas las muestras; clic = dato. ' ...
        'Suma total de los angulos = %.0f grados en %d muestras.'], acumS(end), n));

    seg = cell(n, 1); txt = cell(n, 1);
    for k = 1:n
        if evalu(k)
            seg{k} = [X(k) Y(k); g(1) g(2); NaN NaN; X(k) Y(k); X(k) + 0.25 * R * ust(k, 1), Y(k) + 0.25 * R * ust(k, 2)];
            txt{k} = sprintf('t = %.2f s | angulo calculado = %.1f grados | suma acumulada = %.0f | promedio hasta aqui = %.1f', t(k), ang(k), acumS(k), promAcum(k));
        else
            txt{k} = sprintf('t = %.2f s | sin evaluar: arrastra %.1f grados | suma acumulada = %.0f | promedio hasta aqui = %.1f', t(k), serie(k), acumS(k), promAcum(k));
        end
    end
    guardar_ayuda(f, struct('X', X, 'Y', Y, 'seg', {seg}, 'txt', {txt}, 't', t, 'ser', serie, 'ax', ax, 'axd', axd, 'yy', true));
end

function [v, tpp, esc, f] = m_distpunto(D, c, tipo)
% Distancia media de las muestras a un punto: plataforma ('meta'), centro de la alberca ('centro') o centroide de la trayectoria ('centroide').
    switch tipo
        case 'meta',      p = D.goal;                  nom = 'Distancia media a la plataforma'; et = 'plataforma';  col = c.col.meta;
        case 'centro',    p = [0 0];                   nom = 'Distancia media al centro';       et = 'centro de la alberca'; col = c.col.gris;
        case 'centroide', p = [mean(D.X) mean(D.Y)];   nom = 'Distancia al centroide';          et = 'centroide de la trayectoria'; col = c.col.morado;
    end
    X = D.X; Y = D.Y; n = D.n;
    dist = sqrt((X - p(1)) .^ 2 + (Y - p(2)) .^ 2);
    v = mean(dist);
    tpp = base(D); tpp.Punto_x_cm = repmat(p(1), n, 1); tpp.Punto_y_cm = repmat(p(2), n, 1); tpp.Distancia_al_punto_cm = dist;
    esc = {'Punto de referencia x (cm)', p(1); 'Punto de referencia y (cm)', p(2); 'Suma de distancias (cm)', sum(dist); 'Muestras', n; 'Promedio (cm)', v};
    f = []; if ~c.dibujar, return; end

    t = D.T - D.T(1);
    [f, ax, axd] = nueva_fig(c, nom, true);
    hA = dibujar_arena(ax, D, c);
    filas = cell(n, 1);
    for k = 1:n, filas{k} = {'Muestra', k; 't (s)', t(k); 'Distancia al punto (cm)', dist(k)}; end
    h1 = trazos(ax, X, Y, repmat(p(1), n, 1), repmat(p(2), n, 1), ':', [0.35 0.35 0.35 0.5], 1.0, 'distancia de cada muestra al punto', filas, c);
    plot(ax, X, Y, '-', 'Color', c.col.gris, 'LineWidth', 0.8, 'HandleVisibility', 'off');
    hS = scatter(ax, X, Y, 16, dist, 'filled', 'HandleVisibility', 'off');
    poner_datatip(hS, {'Muestra', (1:n)'; 't (s)', t; 'Distancia al punto (cm)', dist});
    colormap(ax, parula(256)); cb = colorbar(ax, 'Location', 'eastoutside'); cb.Label.String = 'distancia al punto (cm)';
    th = linspace(0, 2 * pi, 721);                                % circulo de radio = promedio, RECORTADO a la alberca
    cx = p(1) + v * cos(th); cy = p(2) + v * sin(th);
    fuera = sqrt(cx .^ 2 + cy .^ 2) > D.R; cx(fuera) = NaN; cy(fuera) = NaN;
    h2 = plot(ax, cx, cy, '--', 'Color', c.col.no, 'LineWidth', 1.8, 'DisplayName', sprintf('radio = promedio = %.2f cm (recortado a la alberca)', v));
    poner_datatip(h2, {'Radio = promedio (cm)', v});
    h3 = plot(ax, p(1), p(2), 'd', 'MarkerFaceColor', col, 'MarkerEdgeColor', 'k', 'MarkerSize', 10, 'DisplayName', et);
    hs = ini_fin(ax, D); hc = marcar_cola(ax, D);
    leyenda(ax, [hA(:); hs(:); h3; h1(:); h2; hc(:)]);
    hold(axd, 'on');
    area(axd, t, dist, 'FaceColor', c.col.azul, 'FaceAlpha', 0.25, 'EdgeColor', 'none', 'HandleVisibility', 'off');
    hr = plot(axd, t, dist, '.-', 'Color', c.col.azul, 'LineWidth', 1.2, 'MarkerSize', 9, 'DisplayName', 'distancia en cada muestra');
    poner_datatip(hr, {'Muestra', (1:n)'; 't (s)', t; 'Distancia al punto (cm)', dist}, false);
    hm = plot(axd, [t(1) t(end)], [v v], '--', 'Color', c.col.no, 'LineWidth', 1.8, 'DisplayName', sprintf('promedio = %.2f cm', v));
    poner_datatip(hm, {'Promedio (cm)', v}, false);
    marcar_corte_t(axd, D);
    xlabel(axd, 'tiempo (s)'); ylabel(axd, 'distancia (cm)'); grid(axd, 'on'); box(axd, 'on'); legend(axd, 'Location', 'best');
    titulos(f, sprintf('%s = %.2f cm', nom, v), sprintf('Promedio de la distancia de cada muestra al %s (%d muestras). Clic en una linea = dato; el circulo se recorta al borde de la alberca.', et, n));

    seg = cell(n, 1); txt = cell(n, 1);
    for k = 1:n
        seg{k} = [X(k) Y(k); p(1) p(2)];
        txt{k} = sprintf('t = %.2f s | distancia al punto = %.2f cm', t(k), dist(k));
    end
    guardar_ayuda(f, struct('X', X, 'Y', Y, 'seg', {seg}, 'txt', {txt}, 't', t, 'ser', dist, 'ax', ax, 'axd', axd, 'yy', false));
end

function [v, tpp, esc, f] = m_corredor(D, c)
% Corredor angular de PF: pasillo desde el inicio hacia la plataforma de +/- (corr/2) grados; usa atand (no atan2): cuenta tambien lo que queda detras del inicio.
    n = D.n; X = D.X; Y = D.Y; g = D.goal; sx = X(1); sy = Y(1); R = D.R;
    if (g(1) - sx) ~= 0, arco = atand((g(2) - sy) / (g(1) - sx)); else, arco = 0; end
    lsup = arco + D.corr / 2; linf = arco - D.corr / 2;
    px = [0; X(1:n - 1)];
    evalu = (px ~= 0) & ((X - px) ~= 0) & ((X - sx) ~= 0);
    ang = NaN(n, 1); ang(evalu) = atand((Y(evalu) - sy) ./ (X(evalu) - sx));
    dentro = evalu & ang >= linf & ang <= lsup;
    v = sum(dentro) / n;
    tpp = base(D); tpp.Evaluada = double(evalu); tpp.Angulo_desde_inicio_grados = ang; tpp.Dentro_del_corredor = double(dentro);
    esc = {'Angulo recta inicio-plataforma (grados)', arco; 'Limite inferior (grados)', linf; 'Limite superior (grados)', lsup; 'Muestras dentro', nnz(dentro); ...
           'Muestras evaluadas', nnz(evalu); 'Muestras sin evaluar (cuentan en el total)', n - nnz(evalu); 'Muestras totales', n};
    f = []; if ~c.dibujar, return; end

    t = D.T - D.T(1);
    [f, ax] = nueva_fig(c, 'Corredor angular', false);
    gg = linspace(-1.06 * R, 1.06 * R, 320); [GX, GY] = meshgrid(gg, gg);
    angG = atand((GY - sy) ./ (GX - sx));
    reg = (angG >= linf) & (angG <= lsup) & (hypot(GX, GY) <= R);
    rgb = cat(3, 0.15 * ones(size(reg)), 0.65 * ones(size(reg)), 0.55 * ones(size(reg)));
    image(ax, gg, gg, rgb, 'AlphaData', 0.28 * double(reg)); set(ax, 'YDir', 'normal'); hold(ax, 'on');
    hA = dibujar_arena(ax, D, c);
    s = [-2 * R, 2 * R];
    for a = [arco, linf, lsup]
        if abs(a) <= 90
            hl = plot(ax, sx + s * cosd(a), sy + s * sind(a), '--', 'Color', [0.1 0.45 0.4], 'LineWidth', ternario(a == arco, 1.6, 1), 'HandleVisibility', 'off');
            poner_datatip(hl, {'Angulo de la linea (grados)', a});
        end
    end
    ie = find(evalu); if numel(ie) > c.maxEj, ie = unique(ie(round(linspace(1, numel(ie), c.maxEj)))); end
    filas = cell(numel(ie), 1);
    for q = 1:numel(ie), k = ie(q); filas{q} = {'Muestra', k; 't (s)', t(k); 'Angulo desde el inicio (grados)', ang(k); 'Dentro del corredor (1 = si)', double(dentro(k))}; end
    hl2 = trazos(ax, repmat(sx, numel(ie), 1), repmat(sy, numel(ie), 1), X(ie), Y(ie), ':', [0.4 0.4 0.4 0.5], 1.0, 'inicio -> muestra (angulo medido)', filas, c);
    plot(ax, X, Y, '-', 'Color', c.col.gris, 'LineWidth', 0.7, 'HandleVisibility', 'off');
    iD = find(dentro); iF = find(evalu & ~dentro); iN = find(~evalu);
    h1 = scatter(ax, X(iD), Y(iD), 24, c.col.ok, 'filled', 'DisplayName', sprintf('dentro (%d)', numel(iD)));
    poner_datatip(h1, {'Muestra', iD; 't (s)', t(iD); 'Angulo desde el inicio (grados)', ang(iD)});
    h2 = scatter(ax, X(iF), Y(iF), 24, c.col.no, 'filled', 'DisplayName', sprintf('fuera (%d)', numel(iF)));
    poner_datatip(h2, {'Muestra', iF; 't (s)', t(iF); 'Angulo desde el inicio (grados)', ang(iF)});
    h3 = plot(ax, X(iN), Y(iN), 'x', 'Color', c.col.gris, 'MarkerSize', 7, 'DisplayName', sprintf('sin evaluar (%d): cuentan en el total', numel(iN)));
    h4 = patch(ax, NaN, NaN, [0.15 0.65 0.55], 'FaceAlpha', 0.28, 'EdgeColor', 'none', 'DisplayName', 'region que la regla da por buena (incluye lo de atras)');
    hs = ini_fin(ax, D); hc = marcar_cola(ax, D);
    leyenda(ax, [hA(:); hs(:); h4; hl2(:); h1; h2; h3; hc(:)]);
    titulos(f, sprintf('%% en el corredor angular = %.4f  (%.1f %%)', v, 100 * v), ...
        sprintf('Cuenta la muestra si atand((y-y0)/(x-x0)) desde el inicio esta en [%.1f, %.1f] grados (recta inicio-plataforma %.1f +/- %g). Total = %d muestras.', linf, lsup, arco, D.corr / 2, n));

    seg = cell(n, 1); txt = cell(n, 1);
    for k = 1:n
        if evalu(k)
            seg{k} = [sx sy; X(k) Y(k)];
            txt{k} = sprintf('t = %.2f s | angulo desde el inicio = %.1f grados | %s', t(k), ang(k), ternario(dentro(k), 'DENTRO', 'fuera'));
        else
            txt{k} = sprintf('t = %.2f s | sin evaluar (cuenta en el total)', t(k));
        end
    end
    guardar_ayuda(f, struct('X', X, 'Y', Y, 'seg', {seg}, 'txt', {txt}, 't', t, 'ser', [], 'ax', ax, 'axd', [], 'yy', false));
end

function [v, tpp, esc, f] = m_corredor_mej(D, c)
% Corredor angular MEJORADO: triangulo con vertice en el inicio y eje hacia la plataforma. Cuenta la muestra si su angulo (atan2) respecto a la recta
% inicio->plataforma esta a +/- corr/2 grados Y su proyeccion sobre ese eje es <= la distancia inicio->plataforma (no cuenta lo de atras ni lo de mas alla).
    n = D.n; X = D.X; Y = D.Y; g = D.goal; sx = X(1); sy = Y(1); R = D.R;
    d0 = hypot(g(1) - sx, g(2) - sy);
    if ~(d0 > 0)
        [v, tpp, esc, f] = m_sin_meta(D, c, '% en el corredor angular MEJORADO (inicio sobre el centro de la plataforma)'); return;
    end
    ugx = (g(1) - sx) / d0; ugy = (g(2) - sy) / d0;
    angm = atan2d(g(2) - sy, g(1) - sx);
    vx = X - sx; vy = Y - sy; r = hypot(vx, vy);
    ang = mod(atan2d(vy, vx) - angm + 180, 360) - 180;           % con signo, respecto a la recta inicio -> plataforma
    proy = vx * ugx + vy * ugy;                                  % avance sobre el eje inicio -> plataforma
    valido = r > 0;
    dentro = valido & abs(ang) <= D.corr / 2 & proy <= d0;
    ang(~valido) = NaN;
    v = sum(dentro) / n;
    tpp = base(D); tpp.Dist_desde_inicio_cm = r; tpp.Angulo_respecto_a_meta_grados = ang; tpp.Proyeccion_sobre_eje_cm = proy;
    tpp.Valida = double(valido); tpp.Dentro_del_triangulo = double(dentro);
    esc = {'Distancia inicio -> plataforma (cm)', d0; 'Direccion inicio -> plataforma (grados)', angm; 'Semiangulo del corredor (grados)', D.corr / 2; ...
           'Corte a la altura del centro de la plataforma (cm sobre el eje)', d0; 'Muestras dentro', nnz(dentro); 'Muestras validas (distintas del inicio)', nnz(valido); 'Muestras totales', n};
    f = []; if ~c.dibujar, return; end

    t = D.T - D.T(1);
    [f, ax] = nueva_fig(c, 'Corredor angular mejorado', false);
    gg = linspace(-1.06 * R, 1.06 * R, 320); [GX, GY] = meshgrid(gg, gg);
    vxg = GX - sx; vyg = GY - sy;
    angG = mod(atan2d(vyg, vxg) - angm + 180, 360) - 180;
    projG = vxg * ugx + vyg * ugy;
    reg = (abs(angG) <= D.corr / 2) & (projG <= d0) & (hypot(vxg, vyg) > 0) & (hypot(GX, GY) <= R);
    rgb = cat(3, 0.15 * ones(size(reg)), 0.65 * ones(size(reg)), 0.55 * ones(size(reg)));
    image(ax, gg, gg, rgb, 'AlphaData', 0.28 * double(reg)); set(ax, 'YDir', 'normal'); hold(ax, 'on');
    hA = dibujar_arena(ax, D, c);
    Lc = d0 / cosd(D.corr / 2);                                  % largo del lado inclinado para que la base quede a la altura de la plataforma
    P1 = [sx + Lc * cosd(angm + D.corr / 2), sy + Lc * sind(angm + D.corr / 2)];
    P2 = [sx + Lc * cosd(angm - D.corr / 2), sy + Lc * sind(angm - D.corr / 2)];
    hb = plot(ax, [sx P1(1) P2(1) sx], [sy P1(2) P2(2) sy], '--', 'Color', [0.1 0.45 0.4], 'LineWidth', 1.5, 'HandleVisibility', 'off');
    poner_datatip(hb, {'Semiangulo del corredor (grados)', D.corr / 2; 'Largo del eje inicio -> plataforma (cm)', d0});
    he = plot(ax, [sx g(1)], [sy g(2)], '-', 'Color', [0.1 0.45 0.4], 'LineWidth', 1.1, 'HandleVisibility', 'off');
    poner_datatip(he, {'Distancia inicio -> plataforma (cm)', d0});
    iv = find(valido); if numel(iv) > c.maxEj, iv = unique(iv(round(linspace(1, numel(iv), c.maxEj)))); end
    filas = cell(numel(iv), 1);
    for q = 1:numel(iv)
        k = iv(q);
        filas{q} = {'Muestra', k; 't (s)', t(k); 'Angulo respecto a la meta (grados)', ang(k); 'Proyeccion sobre el eje (cm)', proy(k); 'Dentro (1 = si)', double(dentro(k))};
    end
    hl = trazos(ax, repmat(sx, numel(iv), 1), repmat(sy, numel(iv), 1), X(iv), Y(iv), ':', [0.4 0.4 0.4 0.5], 1.0, 'inicio -> muestra (angulo medido)', filas, c);
    plot(ax, X, Y, '-', 'Color', c.col.gris, 'LineWidth', 0.7, 'HandleVisibility', 'off');
    iD = find(dentro); iF = find(valido & ~dentro); iN = find(~valido);
    h1 = scatter(ax, X(iD), Y(iD), 24, c.col.ok, 'filled', 'DisplayName', sprintf('dentro (%d)', numel(iD)));
    poner_datatip(h1, {'Muestra', iD; 't (s)', t(iD); 'Angulo respecto a la meta (grados)', ang(iD); 'Proyeccion sobre el eje (cm)', proy(iD)});
    h2 = scatter(ax, X(iF), Y(iF), 24, c.col.no, 'filled', 'DisplayName', sprintf('fuera (%d)', numel(iF)));
    poner_datatip(h2, {'Muestra', iF; 't (s)', t(iF); 'Angulo respecto a la meta (grados)', ang(iF); 'Proyeccion sobre el eje (cm)', proy(iF)});
    h3 = plot(ax, X(iN), Y(iN), 'x', 'Color', c.col.gris, 'MarkerSize', 7, 'DisplayName', sprintf('sin angulo definido (%d): cuentan en el total', numel(iN)));
    h4 = patch(ax, NaN, NaN, [0.15 0.65 0.55], 'FaceAlpha', 0.28, 'EdgeColor', 'none', 'DisplayName', 'triangulo inicio -> plataforma (region valida)');
    hs = ini_fin(ax, D); hc = marcar_cola(ax, D);
    leyenda(ax, [hA(:); hs(:); h4; hl(:); h1; h2; h3; hc(:)]);
    titulos(f, sprintf('%% en el corredor angular MEJORADO = %.4f  (%.1f %%)', v, 100 * v), ...
        sprintf(['Triangulo con vertice en el inicio y eje hacia la plataforma: angulo (atan2) respecto a la meta <= +/-%g grados y avance sobre el eje <= %.1f cm. ' ...
                 'No cuenta lo de atras del inicio ni lo de mas alla de la meta. Total = %d muestras.'], D.corr / 2, d0, n));

    seg = cell(n, 1); txt = cell(n, 1);
    for k = 1:n
        if valido(k)
            seg{k} = [sx sy; X(k) Y(k)];
            txt{k} = sprintf('t = %.2f s | angulo respecto a la meta = %.1f grados | avance sobre el eje = %.1f cm | %s', t(k), ang(k), proy(k), ternario(dentro(k), 'DENTRO', 'fuera'));
        else
            txt{k} = sprintf('t = %.2f s | coincide con el inicio: sin angulo (cuenta en el total)', t(k));
        end
    end
    guardar_ayuda(f, struct('X', X, 'Y', Y, 'seg', {seg}, 'txt', {txt}, 't', t, 'ser', [], 'ax', ax, 'axd', [], 'yy', false));
end

function [v, tpp, esc, f] = m_anillo(D, c)
% Anillo centrado en la alberca: radio = distancia centro-plataforma, ancho = D.chain.
    dc = sqrt(D.X .^ 2 + D.Y .^ 2);
    dgc = hypot(D.goal(1), D.goal(2));
    rmin = dgc - D.chain / 2; rmax = dgc + D.chain / 2;
    dentro = dc >= rmin & dc <= rmax;
    v = sum(dentro) / D.n;
    tpp = base(D); tpp.Dist_al_centro_cm = dc; tpp.Dentro_del_anillo = double(dentro);
    esc = {'Radio del anillo = distancia centro-plataforma (cm)', dgc; 'Limite interior (cm)', rmin; 'Limite exterior (cm)', rmax; 'Muestras dentro', nnz(dentro); 'Muestras totales', D.n};
    f = []; if ~c.dibujar, return; end
    f = figura_zona(D, c, 'Anillo (chaining)', max(rmin, 0), rmax, dc, dentro, dgc, sprintf('radio del anillo = distancia centro-plataforma = %.1f cm', dgc), ...
        sprintf('%% en el anillo = %.4f  (%.1f %%)', v, 100 * v), ...
        sprintf('Anillo centrado en la alberca: radio %.1f cm +/- %g cm. Cuenta la muestra cuya distancia al centro cae dentro. Clic en una linea = dato.', dgc, D.chain / 2));
end

function [v, tpp, esc, f] = m_thigmo(D, c, chica)
% Banda pegada a la pared: chica = D.thig/2 de ancho; completa = D.thig.
    dc = sqrt(D.X .^ 2 + D.Y .^ 2);
    if chica, ancho = D.thig / 2; nom = '% en zona de pared chica'; else, ancho = D.thig; nom = '% en zona de pared completa'; end
    rmin = D.R - ancho;
    dentro = dc > rmin;
    v = sum(dentro) / D.n;
    tpp = base(D); tpp.Dist_al_centro_cm = dc; tpp.Dentro_de_la_zona = double(dentro);
    esc = {'Ancho de la zona (cm)', ancho; 'Radio interior de la zona (cm)', rmin; 'Radio de la alberca (cm)', D.R; 'Muestras dentro', nnz(dentro); 'Muestras totales', D.n};
    f = []; if ~c.dibujar, return; end
    f = figura_zona(D, c, nom, rmin, D.R, dc, dentro, NaN, '', sprintf('%s = %.4f  (%.1f %%)', nom, v, 100 * v), ...
        sprintf('Banda de %g cm pegada a la pared (distancia al centro > %g cm). Clic en una linea = distancia al centro de esa muestra.', ancho, rmin));
end

function f = figura_zona(D, c, nombreFig, rmin, rmax, dc, dentro, rExtra, etExtra, t1, t2)
    X = D.X; Y = D.Y; n = D.n; t = D.T - D.T(1);
    [f, ax] = nueva_fig(c, nombreFig, false);
    hA = dibujar_arena(ax, D, c);
    th = linspace(0, 2 * pi, 361);
    hz = fill(ax, [rmax * cos(th), rmin * cos(fliplr(th))], [rmax * sin(th), rmin * sin(fliplr(th))], c.col.azul, 'FaceAlpha', 0.25, 'EdgeColor', 'none', ...
        'DisplayName', sprintf('zona (de %.1f a %.1f cm del centro)', rmin, rmax));
    hi = plot(ax, rmin * cos(th), rmin * sin(th), '-', 'Color', c.col.azul, 'LineWidth', 1, 'HandleVisibility', 'off'); poner_datatip(hi, {'Radio interior (cm)', rmin});
    ho = plot(ax, rmax * cos(th), rmax * sin(th), '-', 'Color', c.col.azul, 'LineWidth', 1, 'HandleVisibility', 'off'); poner_datatip(ho, {'Radio exterior (cm)', rmax});
    hx = gobjects(0);
    if ~isnan(rExtra)
        hx = plot(ax, rExtra * cos(th), rExtra * sin(th), ':', 'Color', c.col.azul, 'LineWidth', 1.4, 'DisplayName', etExtra);
        poner_datatip(hx, {'Radio (cm)', rExtra});
    end
    filas = cell(n, 1);
    for k = 1:n, filas{k} = {'Muestra', k; 't (s)', t(k); 'Distancia al centro (cm)', dc(k); 'Dentro de la zona (1 = si)', double(dentro(k))}; end
    ii = (1:n)'; if n > c.maxEj, ii = unique(round(linspace(1, n, c.maxEj)))'; end
    hl = trazos(ax, zeros(numel(ii), 1), zeros(numel(ii), 1), X(ii), Y(ii), ':', [0.4 0.4 0.4 0.5], 1.0, 'centro -> muestra (distancia medida)', filas(ii), c);
    plot(ax, X, Y, '-', 'Color', c.col.gris, 'LineWidth', 0.7, 'HandleVisibility', 'off');
    iD = find(dentro); iF = find(~dentro);
    h1 = scatter(ax, X(iD), Y(iD), 24, c.col.ok, 'filled', 'DisplayName', sprintf('dentro (%d)', numel(iD)));
    poner_datatip(h1, {'Muestra', iD; 't (s)', t(iD); 'Distancia al centro (cm)', dc(iD)});
    h2 = scatter(ax, X(iF), Y(iF), 24, c.col.no, 'filled', 'DisplayName', sprintf('fuera (%d)', numel(iF)));
    poner_datatip(h2, {'Muestra', iF; 't (s)', t(iF); 'Distancia al centro (cm)', dc(iF)});
    hs = ini_fin(ax, D); hc = marcar_cola(ax, D);
    leyenda(ax, [hA(:); hs(:); hz; hx(:); hl(:); h1; h2; hc(:)]);
    titulos(f, t1, [t2 sprintf(' Total = %d muestras.', n)]);
    seg = cell(n, 1); txt = cell(n, 1);
    for k = 1:n
        seg{k} = [0 0; X(k) Y(k)];
        txt{k} = sprintf('t = %.2f s | distancia al centro = %.2f cm | %s', t(k), dc(k), ternario(dentro(k), 'DENTRO', 'fuera'));
    end
    guardar_ayuda(f, struct('X', X, 'Y', Y, 'seg', {seg}, 'txt', {txt}, 't', t, 'ser', [], 'ax', ax, 'axd', [], 'yy', false));
end

function [v, tpp, esc, f] = m_cuadrantes(D, c)
% 4 cuadrantes alrededor del centro: X>=0 / X<0 y Y>=0 / Y<0. Cuenta cuantos tienen al menos una muestra.
    X = D.X; Y = D.Y; R = D.R; n = D.n;
    q = 1 * (X >= 0 & Y >= 0) + 2 * (X < 0 & Y >= 0) + 3 * (X >= 0 & Y < 0) + 4 * (X < 0 & Y < 0);
    npt = accumarray(q, 1, [4 1]); vis = npt > 0;
    v = sum(vis);
    tpp = base(D); tpp.Cuadrante = q;
    esc = {'Muestras en cuadrante 1 (arriba-derecha)', npt(1); 'Muestras en cuadrante 2 (arriba-izquierda)', npt(2); 'Muestras en cuadrante 3 (abajo-derecha)', npt(3); ...
           'Muestras en cuadrante 4 (abajo-izquierda)', npt(4); 'Cuadrantes visitados', v};
    f = []; if ~c.dibujar, return; end

    t = D.T - D.T(1);
    [f, ax] = nueva_fig(c, 'Cuadrantes visitados', false);
    ud_set(f, 'sinZoom', true);
    gg = linspace(-1.06 * R, 1.06 * R, 320); [GX, GY] = meshgrid(gg, gg);
    Qg = 1 * (GX >= 0 & GY >= 0) + 2 * (GX < 0 & GY >= 0) + 3 * (GX >= 0 & GY < 0) + 4 * (GX < 0 & GY < 0);
    visP = vis(Qg);
    rgb = cat(3, 0.85 * double(~visP) + 0.15 * double(visP), 0.25 * double(~visP) + 0.70 * double(visP), 0.25 * double(~visP) + 0.35 * double(visP));
    image(ax, gg, gg, rgb, 'AlphaData', 0.25 * double(hypot(GX, GY) <= R)); set(ax, 'YDir', 'normal'); hold(ax, 'on');
    hA = dibujar_arena(ax, D, c);
    plot(ax, [-R R], [0 0], 'k:', 'LineWidth', 1, 'HandleVisibility', 'off'); plot(ax, [0 0], [-R R], 'k:', 'LineWidth', 1, 'HandleVisibility', 'off');
    plot(ax, X, Y, '-', 'Color', c.col.traj, 'LineWidth', 1.1, 'HandleVisibility', 'off');
    hS = scatter(ax, X, Y, 16, c.col.traj, 'filled', 'HandleVisibility', 'off');
    poner_datatip(hS, {'Muestra', (1:n)'; 't (s)', t; 'Cuadrante (1 a 4)', q});
    nom = {'arriba-derecha', 'arriba-izquierda', 'abajo-derecha', 'abajo-izquierda'}; ctr = 0.55 * R * [1 1; -1 1; 1 -1; -1 -1];
    for k = 1:4
        text(ax, ctr(k, 1), ctr(k, 2), sprintf('%s\n%s\n%d muestras', nom{k}, ternario(vis(k), 'VISITADO', 'NO visitado'), npt(k)), 'HorizontalAlignment', 'center', ...
            'FontSize', 10, 'FontWeight', 'bold', 'Color', ternario(vis(k), [0.05 0.45 0.2], [0.7 0.1 0.1]));
    end
    hs = ini_fin(ax, D); hc = marcar_cola(ax, D);
    leyenda(ax, [hA(:); hs(:); hc(:)]);
    titulos(f, sprintf('Cuadrantes visitados = %d de 4', v), 'Un cuadrante cuenta si tiene al menos una muestra (lineas punteadas = ejes desde el centro). Verde = visitado, rojo = no.');
end

function [v, tpp, esc, f] = m_cobertura(D, c)
% Rejilla de 11 x 11 sobre el cuadrado de la alberca; cuenta celdas UNICAS visitadas (tope 100). Redondeo estilo Python (empates .5 al par).
    R = D.R; spread = 2 * R; a = R; n = D.n;
    nx = medio_par(((D.X - a) / spread) * 10); ny = medio_par(((D.Y - a) / spread) * 10);
    celdas = unique([nx ny], 'rows'); nC = size(celdas, 1);
    v = min(nC, 100);
    tpp = base(D); tpp.Celda_i = nx; tpp.Celda_j = ny;
    esc = {'Celdas unicas visitadas', nC; 'Celdas de la rejilla', 121; 'Tope', 100; 'Valor', v};
    f = []; if ~c.dibujar, return; end

    t = D.T - D.T(1);
    paso = spread / 10;
    cxC = a + celdas(:, 1) * paso; cyC = a + celdas(:, 2) * paso;
    [f, ax] = nueva_fig(c, 'Cobertura de la alberca', false);
    ud_set(f, 'sinZoom', true);
    hA = dibujar_arena(ax, D, c);
    grid(ax, 'off');                                              % la rejilla de celdas ya es la cuadricula de esta figura
    bx = a + (-10.5:1:0.5) * paso;
    for k = 1:numel(bx)
        plot(ax, [bx(k) bx(k)], [bx(1) bx(end)], ':', 'Color', [0.55 0.55 0.55], 'LineWidth', 0.7, 'HandleVisibility', 'off');
        plot(ax, [bx(1) bx(end)], [bx(k) bx(k)], ':', 'Color', [0.55 0.55 0.55], 'LineWidth', 0.7, 'HandleVisibility', 'off');
    end
    h = paso / 2;
    hC = patch(ax, [cxC' - h; cxC' + h; cxC' + h; cxC' - h], [cyC' - h; cyC' - h; cyC' + h; cyC' + h], c.col.ok, 'FaceAlpha', 0.35, 'EdgeColor', [0.3 0.3 0.3], ...
        'DisplayName', sprintf('celdas visitadas (%d de 121)', nC));
    plot(ax, D.X, D.Y, '-', 'Color', c.col.traj, 'LineWidth', 1.1, 'HandleVisibility', 'off');
    hS = scatter(ax, D.X, D.Y, 14, c.col.traj, 'filled', 'HandleVisibility', 'off');
    poner_datatip(hS, {'Muestra', (1:n)'; 't (s)', t; 'Celda i', nx; 'Celda j', ny});
    lim = R + paso / 2 + 2; xlim(ax, [-lim lim]); ylim(ax, [-lim lim]);
    hs = ini_fin(ax, D); hc = marcar_cola(ax, D);
    leyenda(ax, [hA(:); hs(:); hC; hc(:)]);
    titulos(f, sprintf('Cobertura de la alberca = %d celdas', v), 'Celdas unicas visitadas de la rejilla de 11 x 11 (lineas punteadas = bordes de celda; las de la orilla quedan medio fuera de la alberca).');
end

function [v, tpp, esc, f] = m_sin_meta(D, c, titulo)
    v = NaN; tpp = base(D); esc = cell(0, 2); f = [];
    if ~c.dibujar, return; end
    [f, ax] = nueva_fig(c, ['Sin plataforma: ' titulo], false);
    ud_set(f, 'sinZoom', true);
    dibujar_arena(ax, D, c); plot(ax, D.X, D.Y, '-', 'Color', c.col.traj, 'LineWidth', 1.1);
    text(ax, 0, 0, sprintf('Este ensayo no tiene plataforma conocida\n(arena.goal_x / goal_y = NaN) o la metrica no se puede calcular.'), 'HorizontalAlignment', 'center', ...
        'FontSize', 12, 'FontWeight', 'bold', 'Color', c.col.no, 'BackgroundColor', 'w');
    titulos(f, ['Metrica no calculable: ' titulo], 'Sin plataforma conocida en este ensayo');
end


% =========================================================================================
%                                   PF ORIGINAL (CSV maestro)
% =========================================================================================

function M = leer_maestro(carp)
    L = dir(fullfile(carp, 'COMPILED OUTPUT*.csv'));
    if numel(L) ~= 1, error('se esperaba 1 archivo "COMPILED OUTPUT*.csv" en %s y hay %d', carp, numel(L)); end
    txt = strrep(fileread(fullfile(carp, L(1).name)), char(13), '');
    if ~isempty(txt) && double(txt(1)) == 65279, txt = txt(2:end); end
    if numel(txt) >= 3 && double(txt(1)) == 239 && double(txt(2)) == 187 && double(txt(3)) == 191, txt = txt(4:end); end
    lin = strsplit(txt, char(10), 'CollapseDelimiters', false);
    while ~isempty(lin) && isempty(strtrim(lin{end})), lin(end) = []; end
    hdr = strtrim(strsplit(lin{1}, ',', 'CollapseDelimiters', false));
    need = {'Trial Code', 'IPE', 'averageHeadingError', 'distanceAverage', 'totalDistance', 'corridorAverage', 'percentTraversed', 'latency'};
    jc = zeros(1, numel(need));
    for q = 1:numel(need)
        j = find(strcmp(hdr, need{q}), 1);
        if isempty(j), error('al archivo maestro le falta la columna "%s"', need{q}); end
        jc(q) = j;
    end
    n = numel(lin) - 1;
    M = struct('code', strings(n, 1), 'mouse', NaN(n, 1), 'day', NaN(n, 1), 'trial', NaN(n, 1), 'ipe', NaN(n, 1), 'headerr', NaN(n, 1), 'distavg', NaN(n, 1), ...
               'totaldist', NaN(n, 1), 'corridor', NaN(n, 1), 'pcttrav', NaN(n, 1), 'latency', NaN(n, 1));
    k = 0;
    for r = 2:numel(lin)
        f = strtrim(strsplit(lin{r}, ',', 'CollapseDelimiters', false));
        if numel(f) ~= numel(hdr), continue; end
        tok = regexp(f{jc(1)}, '^(\d+)-(\d+)\*?\s+(\d+)\s+(\d+)$', 'tokens', 'once');
        if isempty(tok), continue; end
        k = k + 1;
        M.code(k) = string(f{jc(1)});
        M.mouse(k) = str2double(tok{1}) * 10 + str2double(tok{2});
        M.day(k) = str2double(tok{3}); M.trial(k) = str2double(tok{4});
        M.ipe(k) = str2double(f{jc(2)}); M.headerr(k) = str2double(f{jc(3)}); M.distavg(k) = str2double(f{jc(4)}); M.totaldist(k) = str2double(f{jc(5)});
        M.corridor(k) = str2double(f{jc(6)}); M.pcttrav(k) = str2double(f{jc(7)}); M.latency(k) = str2double(f{jc(8)});
    end
    for fn = fieldnames(M)', M.(fn{1}) = M.(fn{1})(1:k); end
end

function O = emparejar_original(M, D, id)
% Pareja = mismo raton y dia con latencia igual (el original redondea a 0.01 s); si hay varias, se prefiere el mismo numero de ensayo.
    O = struct('ok', false, 'trial_code', "", 'latencia', NaN, 'valores', struct());
    p = strsplit(id, '-');
    mouse = str2double(p{3}); day = str2double(p{4}); trial = str2double(p{5});
    dur = D.T(end) - D.T(1);
    cand = find(M.mouse == mouse & M.day == day & abs(M.latency - dur) <= 0.011);
    if isempty(cand), return; end
    same = cand(M.trial(cand) == trial);
    if ~isempty(same), i = same(1); else, [~, q] = min(abs(M.latency(cand) - dur)); i = cand(q); end
    O.ok = true; O.trial_code = M.code(i); O.latencia = M.latency(i);
    O.valores = struct('ipe', M.ipe(i), 'headerr', M.headerr(i), 'distavg', M.distavg(i), 'totaldist', M.totaldist(i), 'corridor', M.corridor(i), 'pcttrav', M.pcttrav(i));
end


% =========================================================================================
%                                   AYUDAS DE DIBUJO E INTERACCION
% =========================================================================================

function T = base(D)
    T = table((1:D.n)', D.T - D.T(1), D.X, D.Y, 'VariableNames', {'N', 't_s', 'x_cm', 'y_cm'});
end

function u = unitario(v)
    nv = norm(v);
    if nv == 0, u = [0 0]; else, u = v / nv; end
end

function r = medio_par(x)
% Redondeo estilo Python: los empates .5 van al entero PAR.
    fl = floor(x); d = x - fl;
    r = fl + (d > 0.5) + (d == 0.5) .* mod(fl, 2);
end

function s = fmt(x)
    if isnan(x), s = 'NaN'; else, s = sprintf('%.8g', x); end
end

function r = ternario(cond, a, b)
    if cond, r = a; else, r = b; end
end

function [f, ax, axd] = nueva_fig(c, nombre, dos)
% Figura grande. Se reserva abajo una zona para la leyenda (apilada en vertical); el deslizador y el menu de vista van a la derecha (dos paneles) o bajo la alberca.
    ud = struct('dos', dos, 'sinZoom', false);
    if dos
        f = figure('Color', 'w', 'Name', nombre, 'NumberTitle', 'off', 'Position', [30 30 1400 900], 'Visible', c.vis);
        ax  = axes('Parent', f, 'Position', [0.06 0.30 0.48 0.54]);
        axd = axes('Parent', f, 'Position', [0.64 0.38 0.34 0.45]);
        ud.posLey = [0.04 0.03 0.50 0.21];
    else
        f = figure('Color', 'w', 'Name', nombre, 'NumberTitle', 'off', 'Position', [100 30 860 960], 'Visible', c.vis);
        ax = axes('Parent', f, 'Position', [0.12 0.37 0.66 0.47]);
        axd = [];
        ud.posLey = [0.07 0.015 0.86 0.20];
    end
    f.UserData = ud;
end

function ud_set(f, campo, valor)
    ud = f.UserData; ud.(campo) = valor; f.UserData = ud;
end

function guardar_ayuda(f, a)
    ud_set(f, 'ayuda', a);
end

function h = dibujar_arena(ax, D, c)
% Alberca con REGLA: marcas y cuadricula punteada en cm (cada "paso" cm) para ver los tamanos; el diametro va en la leyenda.
    hold(ax, 'on');
    th = linspace(0, 2 * pi, 361);
    paso = paso_regla(D.R);
    h = plot(ax, D.R * cos(th), D.R * sin(th), '-', 'Color', [0.15 0.15 0.15], 'LineWidth', 1.6, ...
        'DisplayName', sprintf('alberca: diametro %g cm (cuadricula cada %g cm)', 2 * D.R, paso));
    if all(isfinite(D.goal))
        r = D.goal_diam / 2;
        h(end+1, 1) = fill(ax, D.goal(1) + r * cos(th), D.goal(2) + r * sin(th), c.col.meta, 'EdgeColor', 'k', 'LineWidth', 1, 'DisplayName', sprintf('plataforma (%g cm)', D.goal_diam));
    end
    plot(ax, 0, 0, '+', 'Color', c.col.gris, 'MarkerSize', 9, 'HandleVisibility', 'off');
    axis(ax, 'equal'); xlim(ax, 1.06 * [-D.R D.R]); ylim(ax, 1.06 * [-D.R D.R]);
    k = floor(D.R / paso); tk = (-k:k) * paso;
    set(ax, 'XTick', tk, 'YTick', tk, 'Box', 'on', 'FontSize', 8, 'XGrid', 'on', 'YGrid', 'on', 'GridLineStyle', ':', 'GridAlpha', 0.45);
    xlabel(ax, 'x (cm)  [centro de la alberca = 0]', 'FontSize', 8); ylabel(ax, 'y (cm)', 'FontSize', 8);
    f = ancestor(ax, 'figure'); ud = f.UserData; ud.ax = ax; ud.R = D.R; ud.limFit = limites_ajuste(D); f.UserData = ud;
end

function p = paso_regla(R)
% Paso de la cuadricula: el menor de la lista que deja <= 12 divisiones en el diametro.
    cand = [1 2 5 10 20 25 50 100 200];
    i = find(2 * R ./ cand <= 12, 1);
    if isempty(i), p = cand(end); else, p = cand(i); end
end

function lim = limites_ajuste(D)
% Cuadro que encierra el recorrido (y la plataforma), con margen, para la vista "ajustar al recorrido".
    xs = [D.X; D.cola.X]; ys = [D.Y; D.cola.Y];
    if all(isfinite(D.goal)), xs = [xs; D.goal(1)]; ys = [ys; D.goal(2)]; end
    span = max(max(xs) - min(xs), max(ys) - min(ys));
    half = span / 2 + 0.12 * span + 0.04 * D.R;
    cx = (max(xs) + min(xs)) / 2; cy = (max(ys) + min(ys)) / 2;
    lim = [max(cx - half, -1.06 * D.R), min(cx + half, 1.06 * D.R), max(cy - half, -1.06 * D.R), min(cy + half, 1.06 * D.R)];
end

function h = ini_fin(ax, D)
    h = gobjects(0);
    h(1) = plot(ax, D.X(1), D.Y(1), 'o', 'MarkerFaceColor', [0.10 0.70 0.30], 'MarkerEdgeColor', 'k', 'MarkerSize', 10, 'DisplayName', 'inicio');
    h(2) = plot(ax, D.X(end), D.Y(end), 's', 'MarkerFaceColor', [0.85 0.20 0.20], 'MarkerEdgeColor', 'k', 'MarkerSize', 9, 'DisplayName', 'final');
end

function h = marcar_cola(ax, D)
% Muestras de la cola final del recorte: gris con x = descartadas (no cuentan); aro gris = las descartaria el recorte adaptado (siguen contando).
    h = gobjects(0);
    if isempty(D.cola.X), return; end
    if D.cola.descartada
        h = plot(ax, D.cola.X, D.cola.Y, 'x', 'Color', [0.45 0.45 0.45], 'MarkerSize', 9, 'LineWidth', 1.5, 'DisplayName', D.cola.txt);
    else
        h = plot(ax, D.cola.X, D.cola.Y, 'o', 'MarkerEdgeColor', [0.30 0.30 0.30], 'MarkerSize', 12, 'LineWidth', 1.3, 'DisplayName', D.cola.txt);
    end
    poner_datatip(h, {'Muestra', D.cola.idx; 't (s)', D.cola.T - D.T(1)});
end

function marcar_corte_t(axd, D)
    if isempty(D.cola.X), return; end
    try
        xline(axd, D.cola.T(1) - D.T(1), '--', 'Color', [0.45 0.45 0.45], 'LineWidth', 1.2, 'DisplayName', 'recorte: la cola empieza aqui');
    catch
    end
end

function hk = linea_c(ax, x, y, estilo, color, ancho, varargin)
% plot con color RGB o RGBA (el 4o valor = transparencia). Si esta version de MATLAB no admite RGBA, se mezcla el color con blanco.
    try
        hk = plot(ax, x, y, estilo, 'Color', color, 'LineWidth', ancho, varargin{:});
    catch
        if isnumeric(color) && numel(color) == 4, color = color(1:3) * color(4) + (1 - color(4)); end
        hk = plot(ax, x, y, estilo, 'Color', color, 'LineWidth', ancho, varargin{:});
    end
end

function h1 = trazos(ax, XA, YA, XB, YB, estilo, color, ancho, nombre, filas, c)
% Un trazo A->B por muestra. Con figuras visibles (c.dt) cada trazo es un objeto propio con datatip (clic = dato);
% si no, un solo objeto con separadores NaN (mas rapido). "color" puede ser RGBA (translucido). Devuelve el handle que representa al conjunto en la leyenda.
    m = numel(XA); h1 = gobjects(0);
    if m == 0, return; end
    XA = XA(:); YA = YA(:); XB = XB(:); YB = YB(:);
    if c.dt
        for k = 1:m
            if k == 1
                hk = linea_c(ax, [XA(k) XB(k)], [YA(k) YB(k)], estilo, color, ancho, 'DisplayName', nombre);
                h1 = hk;
            else
                hk = linea_c(ax, [XA(k) XB(k)], [YA(k) YB(k)], estilo, color, ancho, 'HandleVisibility', 'off');
            end
            poner_datatip(hk, filas{k});
        end
    else
        xs = [XA'; XB'; NaN(1, m)]; ys = [YA'; YB'; NaN(1, m)];
        h1 = linea_c(ax, xs(:), ys(:), estilo, color, ancho, 'DisplayName', nombre);
    end
end

function poner_datatip(h, filas, conXY)
% filas: cell Nx2 {etiqueta, valor}; valor escalar (se repite en cada vertice), vector (uno por vertice) o texto.
% conXY (defecto true): incluye x, y en cm. Falla en silencio en versiones sin DataTipTemplate.
    if nargin < 3, conXY = true; end
    if isempty(h) || ~isgraphics(h), return; end
    try
        sz = size(h.XData);
        if prod(sz) == 0, return; end
        rows = {};
        if conXY, rows = {dataTipTextRow('x (cm)', 'XData'), dataTipTextRow('y (cm)', 'YData')}; end
        for q = 1:size(filas, 1)
            val = filas{q, 2};
            if ischar(val) || isstring(val)
                rows{end+1} = dataTipTextRow(filas{q, 1}, repmat({char(val)}, sz)); %#ok<AGROW>
            else
                val = double(val);
                if isscalar(val), dat = repmat(val, sz); else, dat = reshape(val, sz); end
                rows{end+1} = dataTipTextRow(filas{q, 1}, dat, '%.4g'); %#ok<AGROW>
            end
        end
        h.DataTipTemplate.DataTipRows = [rows{:}];
    catch
    end
end

function leyenda(ax, h)
% Leyenda apilada en VERTICAL en la zona reservada debajo de la alberca.
    h = h(isgraphics(h));
    if isempty(h), return; end
    f = ancestor(ax, 'figure');
    lg = legend(ax, h, 'Box', 'off', 'FontSize', 9, 'Interpreter', 'none', 'Orientation', 'vertical');
    ud = f.UserData;
    if isfield(ud, 'posLey')
        hpx = f.Position(4);
        ph = min(ud.posLey(4), (numel(h) * 18 + 10) / hpx);
        set(lg, 'Units', 'normalized', 'Position', [ud.posLey(1), ud.posLey(2) + ud.posLey(4) - ph, ud.posLey(3), ph]);
    end
end

function titulos(f, l1, l2)
    annotation(f, 'textbox', [0.03 0.915 0.94 0.07], 'String', l1, 'EdgeColor', 'none', 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
        'FontSize', 15, 'FontWeight', 'bold', 'Interpreter', 'none');
    annotation(f, 'textbox', [0.03 0.845 0.94 0.07], 'String', l2, 'EdgeColor', 'none', 'HorizontalAlignment', 'center', 'VerticalAlignment', 'top', ...
        'FontSize', 10.5, 'Color', [0.25 0.25 0.25], 'Interpreter', 'none');
end

function pie_figura(f, texto)
    annotation(f, 'textbox', [0.01 0.003 0.98 0.035], 'String', texto, 'EdgeColor', 'none', 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
        'FontSize', 10, 'Color', [0.2 0.2 0.2], 'Interpreter', 'none');
end

function arch = guardar_png(f, arch)
    try
        exportgraphics(f, arch, 'Resolution', 150);
    catch
        saveas(f, arch);
    end
end

function arch = guardar_zoom(f, arch)
% PNG con la alberca ajustada al recorrido. Si el recorrido ya ocupa casi toda la alberca el ajuste no cambia nada y NO se genera (devuelve vacio).
    ud = f.UserData;
    if ~isfield(ud, 'limFit') || (isfield(ud, 'sinZoom') && ud.sinZoom), arch = ''; return; end
    ax = ud.ax; lx = xlim(ax); ly = ylim(ax);
    if diff(ud.limFit(1:2)) >= 0.9 * diff(lx) && diff(ud.limFit(3:4)) >= 0.9 * diff(ly), arch = ''; return; end
    xlim(ax, ud.limFit(1:2)); ylim(ax, ud.limFit(3:4));
    arch = guardar_png(f, arch);
    xlim(ax, lx); ylim(ax, ly);
end

function agregar_deslizador(f)
% Deslizador para recorrer las muestras UNA POR UNA: resalta la muestra (gris oscuro), su trazo y su dato con la posicion x, y.
% Se crea despues de guardar el PNG, asi que no aparece en el PNG.
    ud = f.UserData;
    if ~isfield(ud, 'ayuda'), return; end
    a = ud.ayuda; n = numel(a.X);
    if n < 2, return; end
    gr = [0.25 0.25 0.25];                                        % 75 % negro, 25 % blanco
    S.a = a; S.n = n; S.f = f;
    S.hP = plot(a.ax, a.X(1), a.Y(1), 'o', 'MarkerSize', 17, 'LineWidth', 2.5, 'MarkerEdgeColor', gr, 'HandleVisibility', 'off');
    S.hS = plot(a.ax, NaN, NaN, '-', 'Color', gr, 'LineWidth', 2.2, 'HandleVisibility', 'off');
    S.hD = gobjects(0);
    if ~isempty(a.axd) && ~isempty(a.ser)
        if isfield(a, 'yy') && a.yy, yyaxis(a.axd, 'left'); end
        S.hD = plot(a.axd, a.t(1), a.ser(1), 'o', 'MarkerSize', 11, 'LineWidth', 2.5, 'MarkerEdgeColor', gr, 'HandleVisibility', 'off');
    end
    if ud.dos, posT = [0.64 0.215 0.34 0.06]; posS = [0.64 0.185 0.34 0.026];
    else,      posT = [0.10 0.225 0.70 0.05]; posS = [0.10 0.280 0.70 0.022]; end
    S.hT = uicontrol(f, 'Style', 'text', 'Units', 'normalized', 'Position', posT, 'String', '', 'HorizontalAlignment', 'left', 'BackgroundColor', 'w', 'FontSize', 9);
    sl = uicontrol(f, 'Style', 'slider', 'Units', 'normalized', 'Position', posS, 'Min', 1, 'Max', n, 'Value', 1, ...
                   'SliderStep', [1 / (n - 1), min(1, 10 / (n - 1))]);
    sl.Callback = @(src, ~) act_desl(round(src.Value), S);
    try, addlistener(sl, 'ContinuousValueChange', @(src, ~) act_desl(round(src.Value), S)); catch, end %#ok<NOCOM>
    act_desl(1, S);
end

function act_desl(k, S)
    a = S.a; k = min(max(k, 1), S.n);
    try
        set(S.hP, 'XData', a.X(k), 'YData', a.Y(k));
        s = a.seg{k};
        if isempty(s), set(S.hS, 'XData', NaN, 'YData', NaN); else, set(S.hS, 'XData', s(:, 1), 'YData', s(:, 2)); end
        if ~isempty(S.hD), set(S.hD, 'XData', a.t(k), 'YData', a.ser(k)); end
        set(S.hT, 'String', sprintf('Muestra %d de %d | posicion x = %.2f, y = %.2f cm | %s', k, S.n, a.X(k), a.Y(k), a.txt{k}));
        ud = S.f.UserData; ud.kActual = k; S.f.UserData = ud;
        if isfield(ud, 'vista') && strcmp(ud.vista.modo, 'seguir'), aplicar_vista(S.f); end
    catch
    end
end

function agregar_vista_menu(f)
% Menu de VISTA de la alberca: completa | ajustada al recorrido | seguir la muestra del deslizador con ventana grande / media / chica.
    ud = f.UserData;
    if ~isfield(ud, 'ayuda') || ~isfield(ud, 'limFit') || (isfield(ud, 'sinZoom') && ud.sinZoom), return; end
    ud.vista = struct('modo', 'completa', 'frac', 0.25, 'full', [xlim(ud.ax) ylim(ud.ax)]);
    if ~isfield(ud, 'kActual'), ud.kActual = 1; end
    f.UserData = ud;
    if ud.dos, pos = [0.64 0.13 0.34 0.04]; else, pos = [0.80 0.275 0.18 0.04]; end
    items = {'Vista: alberca completa', 'Vista: ajustar al recorrido', 'Vista: seguir la muestra (ventana grande)', ...
             'Vista: seguir la muestra (ventana media)', 'Vista: seguir la muestra (ventana chica)'};
    uicontrol(f, 'Style', 'popupmenu', 'Units', 'normalized', 'Position', pos, 'String', items, 'Value', 1, 'FontSize', 9, ...
              'TooltipString', 'Cambia el zoom de la alberca. "Seguir la muestra" centra la vista en la muestra elegida con el deslizador.', ...
              'Callback', @(src, ~) cambiar_vista(src, f));
end

function cambiar_vista(src, f)
    ud = f.UserData; fr = [NaN NaN 0.50 0.25 0.12];              % semiancho de la ventana = fraccion x radio de la alberca
    switch src.Value
        case 1, ud.vista.modo = 'completa';
        case 2, ud.vista.modo = 'recorrido';
        otherwise, ud.vista.modo = 'seguir'; ud.vista.frac = fr(src.Value);
    end
    f.UserData = ud;
    aplicar_vista(f);
end

function aplicar_vista(f)
    ud = f.UserData;
    if ~isfield(ud, 'vista'), return; end
    ax = ud.ax; v = ud.vista;
    switch v.modo
        case 'completa',  xlim(ax, v.full(1:2)); ylim(ax, v.full(3:4));
        case 'recorrido', xlim(ax, ud.limFit(1:2)); ylim(ax, ud.limFit(3:4));
        case 'seguir'
            k = ud.kActual; hw = v.frac * ud.R;
            xlim(ax, ud.ayuda.X(k) + [-hw hw]); ylim(ax, ud.ayuda.Y(k) + [-hw hw]);
    end
end
