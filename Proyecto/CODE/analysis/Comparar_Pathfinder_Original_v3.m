function R = Comparar_Pathfinder_Original_v3(varargin)
%COMPARAR_PATHFINDER_ORIGINAL_V3  Compara NUESTRA version de Pathfinder (metricas extraidas + Cascada) con los resultados
%   que el software ORIGINAL de Pathfinder produjo sobre su propio dataset (los mismos 1890 ensayos, menos los de 1 muestra NaN).
%
%   COMO CAMBIAR LA TOLERANCIA  (novedad de la v3: ahora la opcion 'Tolerancia' se respeta en TODA la funcion)
%     La tolerancia es la diferencia maxima de LATENCIA (en segundos) para dar por buena una pareja ensayo-original / ensayo-nuestro.
%     El original redondea la latencia a 0.01 s, por eso el valor por defecto es 0.011.
%       - Una sola corrida:      R = Comparar_Pathfinder_Original_v3('Tolerancia', 0.05);       % mas permisiva
%                                R = Comparar_Pathfinder_Original_v3('Tolerancia', 0.005);      % mas estricta
%       - Cambiarla para siempre: en la seccion de opciones, linea  addParameter(p, 'Tolerancia', 0.011);  cambia 0.011 por el valor que quieras.
%     Donde actua (los cuatro lugares usan el MISMO valor):
%       1) el costo del emparejamiento por huella (latencia + distancia): una diferencia de latencia igual a la tolerancia "cuesta" 1;
%       2) el calculo del desfase mediano de distancia (solo parejas cuya latencia ya coincide dentro de la tolerancia);
%       3) la columna Latencia_ok de la tabla Emparejado (v2 usaba 0.011 fijo aqui: era el defecto corregido en la v3);
%       4) el conteo de parejas SOSPECHOSAS del nivel 1 (las que quedan con latencia distinta a mas de la tolerancia).
%     Subir la tolerancia hace que menos parejas salgan sospechosas, pero puede aceptar parejas incorrectas; bajarla hace lo contrario.
%     Otros parametros de emparejamiento que NO son la tolerancia (se editan en CONFIGURACION): cfg.escala_dist_cm (cm de distancia que cuestan
%     igual que 1 tolerancia), cfg.max_perm (tamano maximo de grupo para probar todos los emparejamientos) y cfg.tol_ventana_s (ventana de los probes).
%
%   PARA QUE SIRVE
%     Saber si una diferencia con el articulo viene de las METRICAS (como las calculamos) o de la CASCADA (como clasificamos).
%     Se compara en tres niveles:
%       1) COBERTURA   cuantos ensayos hay de cada lado, cuales faltan, y si el numero de ensayo coincide.
%       2) METRICAS    ensayo por ensayo: correlacion, diferencia mediana, pendiente, etc. de las metricas que existen en ambos lados.
%       3) ESTRATEGIAS matriz de confusion Pathfinder original vs nuestra Cascada (perfiles 'codigo' y 'articulo'), acuerdo entre
%                      todos los "evaluadores" (incluidas las 2 clasificaciones manuales del dataset original) y una prueba de
%                      sensibilidad: reemplazar UNA metrica nuestra por la original y ver cuanto sube el acuerdo.
%     Aparte (sin mezclarlos con lo anterior) se comparan los PROBES TRUNCADOS a 10, 20 y 30 s: se recalculan nuestras metricas sobre
%     los primeros 10/20/30 s de cada probe (dias 9 y 14) y se comparan con los archivos "probe 10s/20s/30s" del original.
%
%   DECLARACION SOBRE LAS ETIQUETAS MANUALES
%     Las columnas "Brittany Strategy Corrected" y "Matthew Strategy Corrected" son clasificaciones hechas a mano por dos personas
%     y vienen DENTRO del dataset original de Pathfinder. Aqui se usan SOLO como referencia externa de comparacion: no se usan para
%     entrenar, ajustar umbrales ni elegir nada en nuestro codigo.
%
%   DONDE VAN LOS ARCHIVOS ORIGINALES
%     DATA/ORIGINAL_RAW_DATA/Pathfinder/ORIGINAL_OUTPUT_DATA/      (los 15 .csv del zip "Resultados originales de Pathfinder")
%     Debe ser una SUBCARPETA: import_pathfinder_csv lee todos los .csv sueltos de DATA/ORIGINAL_RAW_DATA/Pathfinder/ como
%     trayectorias, asi que estos archivos NO deben quedar junto a los 16 originales.
%     Los nombres de DATA/ORIGINAL_RAW_DATA y de Pathfinder salen de standard_schema.m y dataset_name_v1.m; el nombre de la
%     subcarpeta ORIGINAL_OUTPUT_DATA y los de los archivos estan solo aqui, en el bloque CONFIGURACION.
%
%   ARCHIVOS QUE SE USAN (de los 15)
%     COMPILED OUTPUT METADATA A ANALIZAR.csv   archivo maestro: 1888 ensayos, metricas, estrategia de Pathfinder y 2 manuales.
%     Acq probe 10s/20s/30s NW.csv, rev probe 10s/20s/30s SE.csv   probes truncados (sin encabezado; ver orden de columnas abajo).
%     NO se usan en esta version: Platform NW/SE raw, Visible platform day raw (el maestro ya los contiene: dias 1-10 NW,
%     11-14 SE, 15 visible, verificado ensayo por ensayo), Classifier 1/2 (= columnas manuales del maestro) y
%     "truncated acq with heading for indirect".
%
%   USO
%     R = Comparar_Pathfinder_Original_v3()                          % tabla mas reciente de la carpeta Pathfinder
%     R = Comparar_Pathfinder_Original_v3('Tabla', T)                % T = tabla del Tabulador (o ruta a su .mat/.xlsx)
%     R = Comparar_Pathfinder_Original_v3('ExcluirProbes', true)     % los dias de probe fuera de los niveles 2 y 3
%     R = Comparar_Pathfinder_Original_v3('OpcionesCascada', {'SesgoDistanciaCm', 43})   % opciones que se pasan a la Cascada
%     R = Comparar_Pathfinder_Original_v3('Tolerancia', 0.05)        % otra tolerancia de latencia (ver arriba)
%
%   OPCIONES (pares nombre-valor)
%     'Tabla'            ''        tabla del Tabulador v3 (variable, .mat o .xlsx). Vacio = la mas reciente de la carpeta Pathfinder.
%     'CarpetaOriginal'  ''        carpeta con los .csv originales. Vacio = la ruta estandar de arriba.
%     'Perfiles'         {'codigo','articulo'}   perfiles de la Cascada a comparar.
%     'OpcionesCascada'  {}        opciones extra para Cascada_Pathfinder_v3 (p. ej. {'SesgoDistanciaCm', 43}).
%     'Tolerancia'       0.011     diferencia maxima de latencia (s) para dar por buena una pareja (el original redondea a 0.01). Ver "COMO CAMBIAR LA TOLERANCIA".
%     'ExcluirProbes'    false     true = los ensayos de probe (60 s) no entran a los niveles 2 y 3.
%     'Probes'           true      comparar los probes truncados (10, 20, 30 s).
%     'Mostrar'          true      imprime resumen en consola.
%     'Guardar'          true      guarda .mat y .xlsx.   'Excel' true.
%     'Graficar'         true      guarda figuras PNG (una por figura, no varios paneles).
%     'VerFiguras'       false     true = deja las figuras abiertas ademas de guardarlas.
%     'CarpetaSalida'    ''        vacio = Pathfinder/Comparacion_Original_AAAAMMDD_HHMMSS dentro de RESULTADOS.
%     'RaizProyecto'     ''        vacio = se deduce de la ubicacion de este archivo (Proyecto/CODE/analysis/).
%
%   COMO SE EMPAREJA CADA ENSAYO (el punto delicado)
%     Clave: columna "Trial Code" del original ("21-1 1 2" = caja 21, animal 1, dia 1, ensayo 2; el asterisco se quita).
%     Raton = caja*10 + animal (igual que import_pathfinder_csv: 21-1 -> 211). La columna "Animal" NO se usa: Excel la volvio
%     fecha ("21-Jan") o numero serial.
%     El numero de ensayo se asigna distinto en cada lado: el importador usa la POSICION dentro del dia en el CSV crudo y el original
%     usa su propio numero (los ensayos con asterisco aparecen al final en el maestro). Por eso NO se confia en el numero:
%     dentro de cada (raton, dia) se prueban todos los emparejamientos posibles y se elige el que mejor coincide en
%     LATENCIA (Duracion_s vs latency) y DISTANCIA (Distance_covered vs totalDistance, descontando el desfase mediano que haya
%     entre ambas). Si el emparejamiento por numero ya es el mejor, no se cambia nada. Se reporta cuantos ensayos quedaron con
%     numero distinto y cuantos parejas siguen sin coincidir en latencia (sospechosas).
%
%   COLUMNAS DE LOS ARCHIVOS ORIGINALES (comprobadas en los datos; la de los probes se leen por POSICION, sin encabezado)
%     maestro (con encabezado): Day, Trial, Trial Code, Search Strategy (= estrategia de Pathfinder), IPE, velocity, totalDistance,
%       distanceAverage, averageHeadingError, percentTraversed, latency, corridorAverage, score, initial heading error, Entropy,
%       Brittany Strategy Corrected, Matthew Strategy Corrected.
%     probes (posicion, base 1): 3 Day, 4 Trial, 7 Trial Code, 8 estrategia, 9 IPE, 10 velocity, 11 totalDistance, 12 distanceAverage,
%       13 averageHeadingError, 14 percentTraversed, 15 latency, 16 corridorAverage, 17 score, 18 initial heading error (+ entropy en
%       algunos). Comprobacion automatica: la latencia debe estar cerca de la ventana (10/20/30 s); si no, la funcion se detiene.
%
%   METRICAS QUE SE PUEDEN COMPARAR (las unicas que existen en AMBOS lados)
%     IPE, Average_heading_error ~ averageHeadingError, Average_distance_to_goal ~ distanceAverage, Distance_covered ~ totalDistance,
%     Percent_in_angular_corridor ~ corridorAverage, Percent_of_maze_traversed ~ percentTraversed, Duracion_s ~ latency y la
%     velocidad (= distancia / duracion, derivada en ambos lados). El original NO exporta distancia al centroide, % en anillo,
%     cuadrantes, distancia al centro ni % en zonas de thigmotaxis (la Cascada las usa), ni nosotros calculamos "initial heading
%     error" ni "entropy": esas no se comparan. Que el CSV no las exporte NO prueba que el software no las use.
%
%   DEVUELVE  struct R con: Cobertura, SoloOriginal, SoloNuestra, Emparejado, Metricas, MetricasPorFase, Estrategias (por perfil:
%     Resumen y Confusion), Acuerdo (pares de evaluadores), Sensibilidad, Probes (Metricas, Estrategias, Emparejado), Info, Archivos.
%
%   CAMBIOS DE LA v3 RESPECTO A LA v2
%     - La tolerancia de latencia ahora llega a armar_emparejado: Latencia_ok y las parejas sospechosas obedecen a 'Tolerancia' (antes 0.011 fijo).
%     - Seccion "COMO CAMBIAR LA TOLERANCIA" en esta cabecera. Nombre y version (Info.version) actualizados.
%
%   CAMBIOS DE LA v2 RESPECTO A LA v1 (solo figuras y salida; los calculos no cambian)
%     - Las matrices de confusion y el mapa de acuerdo ahora son a COLOR (antes blanco y negro). El color es el % de cada fila
%       (asi se ve que tan bien cae cada clase aunque haya clases con pocos ensayos) y el numero escrito es la cantidad de ensayos.
%     - Figura nueva *_confusion_pares.png: 5 matrices de confusion en una sola figura (cfg.pares): Codigo PF vs PF Matlab,
%       Codigo PF vs cada experto y PF Matlab vs cada experto.
%       Los pares y los nombres que se muestran se editan en el bloque CONFIGURACION (cfg.pares, cfg.etiquetas).
%     - R.Pares (matriz y estadisticos de cada par) y hojas 'Pares_resumen' y 'Par1'... en el Excel.
%     - "Codigo PF" = estrategia del software original de Pathfinder (columna Search Strategy del archivo maestro);
%       "PF Matlab" = nuestra Cascada con el perfil 'codigo'. El perfil 'articulo' ya no aparece en esta figura.
%     - "Experto 1" = Matthew, "Experto 2" = Brittany (etiquetas manuales del dataset original; solo comparacion externa).
%
%   Requiere: MATLAB R2021a o posterior (tables y strings, como el Tabulador v3), Cascada_Pathfinder_v3 y dataset_name_v1 en el
%   path (se agregan solos desde CODE/analysis y CODE/common). No necesita Statistics Toolbox.

    % =====================================================================================
    % ============================  CONFIGURACION (editar solo aqui)  =====================
    % =====================================================================================
    cfg.subcarpeta       = 'ORIGINAL_OUTPUT_DATA';        % subcarpeta de DATA/ORIGINAL_RAW_DATA/Pathfinder con los .csv originales
    cfg.patron_maestro   = 'COMPILED OUTPUT*.csv';        % archivo maestro (hay dos espacios en el nombre real: se usa comodin)
    cfg.patron_probe     = {'Acq probe %ds NW.csv', 'rev probe %ds SE.csv'};   % probes truncados: adquisicion y reversal
    cfg.ventanas_s       = [10 20 30];                    % ventanas de los probes truncados (s)
    cfg.mouse_factor     = 10;                            % raton = caja*10 + animal (el mismo cfg.mouseFactor de import_pathfinder_csv)
    cfg.escala_dist_cm   = 5;                             % cm de diferencia de distancia que "cuestan" igual que 1 tolerancia de latencia
    cfg.max_perm         = 6;                             % tamano maximo de un grupo (raton, dia) para probar todos los emparejamientos
    cfg.tol_ventana_s    = 0.5;                           % la latencia de un probe truncado debe estar a menos de esto de su ventana
    % Metricas nuestras (columna de la tabla del Tabulador, funcion). DEBE coincidir con el registro del Tabulador v3.
    cfg.registro = { ...
        'IPE',                                 'PF_ipe'; ...
        'Average_heading_error',               'PF_error_rumbo_promedio'; ...
        'Distance_to_swim_path_centroid',      'PF_dist_centroide'; ...
        'Average_distance_to_goal',            'PF_dist_media_meta'; ...
        'Distance_covered',                    'PF_distancia_recorrida'; ...
        'Percent_in_angular_corridor',         'PF_pct_corredor'; ...
        'Percent_in_annulus_zone',             'PF_pct_anillo'; ...
        'Quadrants_visited',                   'PF_cuadrantes_visitados'; ...
        'Percent_of_maze_traversed',           'PF_pct_alberca_recorrida'; ...
        'Average_distance_to_centre_of_maze',  'PF_dist_media_centro'; ...
        'Percent_in_smaller_thigmotaxis_zone', 'PF_pct_thigmo_chica'; ...
        'Percent_in_full_thigmotaxis_zone',    'PF_pct_thigmo_completa'};
    % Metricas comparables: etiqueta | columna nuestra | campo del original | unidad
    cfg.comparables = { ...
        'IPE',                  'IPE',                       'IPE',          'cm*s'; ...
        'Error_de_rumbo',       'Average_heading_error',     'headerr',      'grados'; ...
        'Distancia_media_meta', 'Average_distance_to_goal',  'distavg',      'cm'; ...
        'Distancia_recorrida',  'Distance_covered',          'totaldist',    'cm'; ...
        'Corredor_angular',     'Percent_in_angular_corridor', 'corridor',   'fraccion 0-1'; ...
        'Cobertura_alberca',    'Percent_of_maze_traversed', 'pcttrav',      'celdas 0-100'; ...
        'Duracion',             'Duracion_s',                'latency',      's'; ...
        'Velocidad_derivada',   'Velocidad_derivada',        'velocity',     'cm/s'};
    % Sustituibles en la prueba de sensibilidad (columna nuestra -> campo del original). La velocidad y la duracion no entran a la Cascada.
    cfg.sustituibles = {'IPE', 'IPE'; 'Average_heading_error', 'headerr'; 'Average_distance_to_goal', 'distavg'; ...
                        'Distance_covered', 'totaldist'; 'Percent_in_angular_corridor', 'corridor'; 'Percent_of_maze_traversed', 'pcttrav'};
    % Nombres canonicos de estrategia (orden fijo de las matrices)
    cfg.canon = {'Direct Path', 'Focal Search', 'Directed Search', 'Indirect Search', 'Chaining', 'Scanning', 'Thigmotaxis', 'Random Search', 'No reconocida'};
    % Figura de pares (v2): cada fila = (evaluador de las FILAS, evaluador de las COLUMNAS). Nombres de evaluador: PF_original,
    % Cascada_<perfil> (perfiles de la opcion 'Perfiles'), Manual_Matthew, Manual_Brittany. Un par con un evaluador inexistente se omite con aviso.
    cfg.pares = { ...
        'PF_original',    'Cascada_codigo'; ...
        'PF_original',    'Manual_Matthew'; ...
        'PF_original',    'Manual_Brittany'; ...
        'Cascada_codigo', 'Manual_Matthew'; ...
        'Cascada_codigo', 'Manual_Brittany'};
    cfg.etiquetas = { ...
        'PF_original',      ['C' char(243) 'digo PF']; ...   % char(243) = o con acento (evita problemas de codificacion del archivo)
        'Cascada_codigo',   'PF Matlab'; ...
        'Manual_Matthew',   'Experto 1 (Matthew)'; ...
        'Manual_Brittany',  'Experto 2 (Brittany)'};
    cfg.cortas = {'Direct', 'Focal', 'Directed', 'Indirect', 'Chaining', 'Scanning', 'Thigmo', 'Random', 'No recon.'};   % mismo orden que cfg.canon
    % Mapa de color (blanco -> amarillo -> naranja -> rojo -> morado oscuro); el blanco = 0 %.
    cfg.colores = [1 1 1; 1.00 0.93 0.60; 0.99 0.68 0.30; 0.86 0.25 0.18; 0.40 0.05 0.30];
    % =====================================================================================

    p = inputParser;
    p.FunctionName = 'Comparar_Pathfinder_Original_v3';
    addParameter(p, 'Tabla', '');
    addParameter(p, 'CarpetaOriginal', '');
    addParameter(p, 'Perfiles', {'codigo', 'articulo'});
    addParameter(p, 'OpcionesCascada', {});
    addParameter(p, 'Tolerancia', 0.011);                 % <-- para cambiar la tolerancia de latencia (s) de forma permanente, edita este valor
    addParameter(p, 'ExcluirProbes', false);
    addParameter(p, 'Probes', true);
    addParameter(p, 'Mostrar', true);
    addParameter(p, 'Guardar', true);
    addParameter(p, 'Excel', true);
    addParameter(p, 'Graficar', true);
    addParameter(p, 'VerFiguras', false);
    addParameter(p, 'CarpetaSalida', '');
    addParameter(p, 'RaizProyecto', '');
    parse(p, varargin{:});
    o = p.Results;
    perfiles = cellstr(string(o.Perfiles));
    perfiles = perfiles(:)';
    tol = o.Tolerancia;
    P = rutas_proyecto(o.RaizProyecto);
    if exist('Cascada_Pathfinder_v3', 'file') ~= 2
        error('compararPF:cascada', 'No encuentro Cascada_Pathfinder_v3 en el path (debe estar en CODE/analysis).');
    end
    if exist('PF_estandarizar_arena', 'file') ~= 2 && o.Probes
        error('compararPF:metricas', 'No encuentro PF_estandarizar_arena en el path (CODE/extracted_metrics). Revisa la raiz del proyecto: %s', P.root);
    end
    sch = standard_schema();
    nomPF = dataset_name_v1('PF');

    % ------------------------------- 1) tabla nuestra -------------------------------
    T = cargar_tabla(o.Tabla, fullfile(P.analisis, nomPF));
    req = [{'ID', 'Raton', 'Dia', 'Ensayo', 'Probe', 'Fase', 'Estado', 'Duracion_s', 'Arena_radio_cm', 'Dataset'}, cfg.registro(:, 1)'];
    faltan = setdiff(req, T.Properties.VariableNames);
    if ~isempty(faltan)
        error('compararPF:columnas', 'La tabla no tiene las columnas: %s. Genera la tabla con Tabulador_Metricas_Trayectorias_v3 (familia PF).', strjoin(faltan, ', '));
    end
    T = T(string(T.Dataset) == "PF", :);
    if height(T) == 0, error('compararPF:vacia', 'La tabla no tiene ensayos de Pathfinder (Dataset = PF).'); end
    T.ID = string(T.ID);
    T.Estado = string(T.Estado);
    T.Fase = string(T.Fase);
    nNuestra = height(T);

    % ------------------------------- 2) archivos originales -------------------------------
    carpO = char(o.CarpetaOriginal);
    if isempty(carpO)
        carpO = fullfile(P.root, 'DATA', sch.dir_original, nomPF, cfg.subcarpeta);
    end
    if ~isfolder(carpO)
        error('compararPF:carpeta', ['No existe la carpeta de resultados originales:\n  %s\n' ...
              'Crea la subcarpeta "%s" dentro de DATA/%s/%s y copia ahi los .csv del zip de resultados originales de Pathfinder.'], ...
              carpO, cfg.subcarpeta, sch.dir_original, nomPF);
    end
    Lm = dir(fullfile(carpO, cfg.patron_maestro));
    if numel(Lm) ~= 1
        error('compararPF:maestro', 'Se esperaba 1 archivo "%s" en %s y hay %d.', cfg.patron_maestro, carpO, numel(Lm));
    end
    if o.Mostrar, fprintf('\n=== Comparar_Pathfinder_Original_v3 ===\nOriginales: %s\nMaestro   : %s\nTolerancia de latencia: %g s\n', carpO, Lm(1).name, tol); end
    M = leer_maestro(fullfile(carpO, Lm(1).name), cfg);
    nOrig = numel(M.mouse);

    % ------------------------------- 3) emparejar -------------------------------
    [pO, pN, info] = emparejar(M, T, cfg, tol);
    nPar = numel(pO);
    soloO = setdiff((1:nOrig)', pO);
    soloN = setdiff((1:nNuestra)', pN);
    E = armar_emparejado(M, T, pO, pN, info, cfg, tol);

    nOkN = sum(T.Estado == "OK");
    Concepto = {'Ensayos en el original (archivo maestro)'; 'Ensayos en tu tabla de Pathfinder'; 'Ensayos de tu tabla con Estado OK'; ...
                'Emparejados'; 'Solo en el original'; 'Solo en tu tabla'; ...
                'Emparejados con numero de ensayo distinto (original vs importador)'; ...
                'Emparejados reasignados por huella (latencia + distancia)'; ...
                'Parejas con latencia distinta (> tolerancia): SOSPECHOSAS'; ...
                'Grupos (raton, dia) con distinto numero de ensayos'; ...
                'Desfase mediano de distancia (original - nuestra), cm'};
    Valor = [nOrig; nNuestra; nOkN; nPar; numel(soloO); numel(soloN); ...
             sum(E.Ensayo_nuestro ~= E.Ensayo_original); sum(E.Reasignado); sum(~E.Latencia_ok); info.n_grupos_distintos; info.offset];
    Cobertura = table(string(Concepto), Valor, 'VariableNames', {'Concepto', 'Valor'});
    SoloOriginal = table(M.code(soloO), M.mouse(soloO), M.day(soloO), M.trial(soloO), M.latency(soloO), M.totaldist(soloO), ...
        'VariableNames', {'Trial_Code', 'Raton', 'Dia', 'Ensayo_original', 'Latencia_s', 'Distancia_original_cm'});
    SoloNuestra = T(soloN, {'ID', 'Raton', 'Dia', 'Ensayo', 'Probe', 'Estado', 'Duracion_s'});

    if o.Mostrar
        fprintf('\n--- NIVEL 1: COBERTURA ---\n');
        for k = 1:height(Cobertura), fprintf('  %-72s %g\n', char(Cobertura.Concepto(k)), Cobertura.Valor(k)); end
        if ~isempty(soloO), fprintf('  Solo en el original: %s\n', strjoin(cellstr(M.code(soloO(1:min(10, end)))'), '; ')); end
        if ~isempty(soloN), fprintf('  Solo en tu tabla   : %s\n', strjoin(cellstr(T.ID(soloN(1:min(10, end)))'), '; ')); end
    end

    % ------------------------------- 4) nivel 2: metricas -------------------------------
    if o.ExcluirProbes, Ep = E(E.Probe ~= 1, :); else, Ep = E; end
    Ep = Ep(Ep.Estado == "OK", :);
    [Metricas, MetricasPorFase] = comparar_metricas(Ep, cfg);
    if o.Mostrar
        fprintf('\n--- NIVEL 2: METRICAS (nuestra - original; %d ensayos con Estado OK%s) ---\n', height(Ep), ternario(o.ExcluirProbes, ', sin probes', ''));
        disp(Metricas);
    end

    % ------------------------------- 5) nivel 3: estrategias -------------------------------
    Tok = T(T.Estado == "OK", :);
    estPF  = canon_idx(E.Estrategia_PF, cfg.canon);
    estMB  = canon_idx(E.Manual_Brittany, cfg.canon);
    estMM  = canon_idx(E.Manual_Matthew, cfg.canon);
    nPerf = numel(perfiles);
    Estr = struct();
    estNuestra = zeros(height(E), nPerf);
    for q = 1:nPerf
        Rc = correr_cascada(Tok, perfiles{q}, o.OpcionesCascada, P.root);
        estNuestra(:, q) = estrategia_por_id(Rc.Tabla, E.ID, cfg.canon);
        Estr.(perfiles{q}).Resumen_cascada = Rc.Resumen;
        if q == 1, refResumen = Rc.Resumen; end
    end
    usar = Ep_mascara(E, o.ExcluirProbes);
    for q = 1:nPerf
        v = usar & estNuestra(:, q) > 0 & estPF > 0;
        Estr.(perfiles{q}).Confusion = tabla_confusion(estPF(v), estNuestra(v, q), cfg.canon);
        Estr.(perfiles{q}).Resumen = resumen_clases(estPF(v), estNuestra(v, q), E.Latencia_original(v), E.Duracion_nuestra(v), cfg.canon, refResumen);
        Estr.(perfiles{q}).N = sum(v);
        Estr.(perfiles{q}).Acuerdo_pct = 100 * mean(estPF(v) == estNuestra(v, q));
        Estr.(perfiles{q}).Kappa = kappa_cohen(estPF(v), estNuestra(v, q), numel(cfg.canon));
    end
    % acuerdo entre todos los evaluadores
    nomEval = [{'PF_original'}, strcat('Cascada_', perfiles), {'Manual_Brittany', 'Manual_Matthew'}];
    matEval = [estPF, estNuestra, estMB, estMM];
    Acuerdo = acuerdo_pares(matEval, nomEval, usar, cfg);
    Pares = confusiones_pares(matEval, nomEval, usar, cfg);
    % sensibilidad: reemplazar metricas nuestras por las originales
    Sens = sensibilidad(Tok, E, estPF, usar, perfiles, o.OpcionesCascada, P.root, cfg);

    if o.Mostrar
        fprintf('\n--- NIVEL 3: ESTRATEGIAS ---\n');
        for q = 1:nPerf
            fprintf('Perfil "%s": Pathfinder original vs nuestra Cascada: %d ensayos | acuerdo %.1f %% | kappa %.2f\n', perfiles{q}, ...
                Estr.(perfiles{q}).N, Estr.(perfiles{q}).Acuerdo_pct, Estr.(perfiles{q}).Kappa);
        end
        fprintf('\nResumen por estrategia (perfil "%s"). N_original = lo que dice Pathfinder; N_nuestra = lo que dice la Cascada:\n', perfiles{1});
        disp(Estr.(perfiles{1}).Resumen);
        fprintf('Acuerdo entre evaluadores (%% de ensayos con la misma estrategia; kappa de Cohen entre parentesis en la tabla Acuerdo):\n');
        disp(Acuerdo);
        fprintf('Pares de la figura de confusiones (filas vs columnas):\n');
        for k = 1:numel(Pares)
            fprintf('  Par%d  %-24s vs %-24s N = %4d | acuerdo %5.1f %% | kappa %.2f\n', k, etiqueta_eval(Pares(k).A, cfg), etiqueta_eval(Pares(k).B, cfg), ...
                Pares(k).N, Pares(k).Acuerdo_pct, Pares(k).Kappa);
        end
        fprintf('Sensibilidad: que pasa con el acuerdo (vs Pathfinder original) al sustituir metricas nuestras por las originales:\n');
        disp(Sens);
    end

    % ------------------------------- 6) probes truncados (aparte) -------------------------------
    Probes = struct('Metricas', table(), 'Estrategias', table(), 'Emparejado', table(), 'Confusion', struct());
    if o.Probes
        Probes = comparar_probes(carpO, T, cfg, perfiles, o.OpcionesCascada, P, tol);
        if o.Mostrar && height(Probes.Estrategias) > 0
            fprintf('\n--- PROBES TRUNCADOS (aparte del resto; %d filas emparejadas) ---\n', height(Probes.Emparejado));
            disp(Probes.Estrategias);
        end
    end

    % ------------------------------- 7) salida -------------------------------
    Info = struct('fecha', datestr(now), 'carpeta_original', carpO, 'maestro', Lm(1).name, 'perfiles', {perfiles}, ... %#ok<TNOW1,DATST>
                  'tolerancia_latencia_s', tol, 'excluir_probes', o.ExcluirProbes, 'opciones_cascada', {o.OpcionesCascada}, ...
                  'version', 'Comparar_Pathfinder_Original_v3', ...
                  'declaracion', ['Las clasificaciones manuales (Brittany, Matthew) vienen del dataset original de Pathfinder y se usan solo como ' ...
                                  'comparacion externa; no se usan para entrenar ni ajustar nada.']);
    R = struct('Cobertura', Cobertura, 'SoloOriginal', SoloOriginal, 'SoloNuestra', SoloNuestra, 'Emparejado', E, ...
               'Metricas', Metricas, 'MetricasPorFase', MetricasPorFase, 'Estrategias', Estr, 'Acuerdo', Acuerdo, 'Pares', Pares, ...
               'Sensibilidad', Sens, 'Probes', Probes, 'Info', Info, 'Archivos', {{}});

    if o.Guardar || o.Graficar
        sello = datestr(now, 'yyyymmdd_HHMMSS'); %#ok<TNOW1,DATST>
        carpS = char(o.CarpetaSalida);
        if isempty(carpS), carpS = fullfile(P.analisis, nomPF, ['Comparacion_Original_' sello]); end
        if ~isfolder(carpS), mkdir(carpS); end
        stem = fullfile(carpS, ['Comparacion_Original_' sello]);
        archivos = {};
        if o.Graficar
            archivos = [archivos, dibujar_todo(stem, Ep, cfg, Estr, perfiles, Acuerdo, nomEval, Pares, o.VerFiguras)];
        end
        if o.Guardar
            archivoMat = [stem '.mat'];
            save(archivoMat, 'R');
            archivos{end+1} = archivoMat; %#ok<AGROW>
            fprintf('Guardado: %s\n', archivoMat);
            if o.Excel
                archivoXls = [stem '.xlsx'];
                try
                    writetable(Cobertura, archivoXls, 'Sheet', 'Cobertura');
                    if ~isempty(soloO), writetable(SoloOriginal, archivoXls, 'Sheet', 'Solo_original'); end
                    if ~isempty(soloN), writetable(SoloNuestra, archivoXls, 'Sheet', 'Solo_nuestra'); end
                    writetable(Metricas, archivoXls, 'Sheet', 'Metricas');
                    writetable(MetricasPorFase, archivoXls, 'Sheet', 'Metricas_por_fase');
                    for q = 1:nPerf
                        writetable(Estr.(perfiles{q}).Confusion, archivoXls, 'Sheet', ['Confusion_' perfiles{q}]);
                        writetable(Estr.(perfiles{q}).Resumen, archivoXls, 'Sheet', ['PorClase_' perfiles{q}]);
                    end
                    writetable(Acuerdo, archivoXls, 'Sheet', 'Acuerdo_evaluadores');
                    if ~isempty(Pares)
                        hoja = strings(numel(Pares), 1);
                        for k = 1:numel(Pares)
                            hoja(k) = "Par" + k;
                            Ck = [table(string(cfg.canon(:)), 'VariableNames', {'Fila'}), ...
                                  array2table(Pares(k).M, 'VariableNames', matlab.lang.makeValidName(strcat('Col_', cfg.canon)))];
                            writetable(Ck, archivoXls, 'Sheet', char(hoja(k)));
                        end
                        Pr = table(hoja, string({Pares.A}'), string({Pares.B}'), [Pares.N]', round([Pares.Acuerdo_pct]', 1), round([Pares.Kappa]', 3), ...
                            'VariableNames', {'Hoja', 'Evaluador_filas', 'Evaluador_columnas', 'N', 'Acuerdo_pct', 'Kappa'});
                        writetable(Pr, archivoXls, 'Sheet', 'Pares_resumen');
                    end
                    writetable(Sens, archivoXls, 'Sheet', 'Sensibilidad');
                    if height(Probes.Metricas) > 0
                        writetable(Probes.Metricas, archivoXls, 'Sheet', 'Probes_metricas');
                        writetable(Probes.Estrategias, archivoXls, 'Sheet', 'Probes_estrategias');
                    end
                    writetable(E, archivoXls, 'Sheet', 'Emparejado');
                    archivos{end+1} = archivoXls; %#ok<AGROW>
                    fprintf('Guardado: %s\n', archivoXls);
                catch MEx
                    warning('compararPF:excel', 'No pude escribir el Excel (%s). El .mat si se guardo.', MEx.message);
                end
            end
        end
        R.Archivos = archivos;
    end
    if o.Mostrar, fprintf('=== listo ===\n\n'); end
end


% =========================================================================================
%                                   LECTURA DE LOS ORIGINALES
% =========================================================================================

function filas = leer_csv(archivo)
% Lee un .csv sin comillas y devuelve una celda de filas, cada una con sus campos (texto). Quita el BOM.
    txt = fileread(archivo);
    txt = strrep(txt, char(13), '');
    if ~isempty(txt) && double(txt(1)) == 65279, txt = txt(2:end); end
    if numel(txt) >= 3 && double(txt(1)) == 239 && double(txt(2)) == 187 && double(txt(3)) == 191, txt = txt(4:end); end
    L = strsplit(txt, char(10), 'CollapseDelimiters', false);
    while ~isempty(L) && isempty(strtrim(L{end})), L(end) = []; end
    filas = cell(numel(L), 1);
    for i = 1:numel(L)
        filas{i} = strtrim(strsplit(L{i}, ',', 'CollapseDelimiters', false));
    end
end

function M = leer_maestro(archivo, cfg)
% Archivo maestro (con encabezado) -> struct de vectores columna.
    filas = leer_csv(archivo);
    hdr = filas{1};
    datos = filas(2:end);
    n = numel(datos);
    for i = 1:n
        if numel(datos{i}) ~= numel(hdr)
            error('compararPF:formato', '%s: la linea %d tiene %d campos y el encabezado %d.', archivo, i + 1, numel(datos{i}), numel(hdr));
        end
    end
    M.code = strings(n, 1); M.mouse = zeros(n, 1); M.day = zeros(n, 1); M.trial = zeros(n, 1); M.star = false(n, 1);
    cod = colTxt('Trial Code');
    for i = 1:n
        tok = regexp(cod{i}, '^(\d+)-(\d+)(\*?)\s+(\d+)\s+(\d+)$', 'tokens', 'once');
        if isempty(tok), error('compararPF:codigo', 'Trial Code no reconocido: "%s" (se esperaba "caja-animal dia ensayo").', cod{i}); end
        M.code(i)  = string(cod{i});
        M.mouse(i) = str2double(tok{1}) * cfg.mouse_factor + str2double(tok{2});
        M.star(i)  = ~isempty(tok{3});
        M.day(i)   = str2double(tok{4});
        M.trial(i) = str2double(tok{5});
    end
    if any(M.trial < 1) || any(M.day < 1), error('compararPF:codigo', 'Dia o ensayo invalido en algun Trial Code.'); end
    dayCol = colNum('Day'); trialCol = colNum('Trial');
    if any(dayCol ~= M.day) || any(trialCol ~= M.trial)
        error('compararPF:codigo', 'Las columnas Day/Trial no coinciden con el Trial Code en %d filas.', sum(dayCol ~= M.day | trialCol ~= M.trial));
    end
    llave = M.mouse * 1e6 + M.day * 1e3 + M.trial;
    if numel(unique(llave)) ~= n, error('compararPF:duplicados', 'Hay Trial Code repetidos (mismo raton, dia y ensayo) en el archivo maestro.'); end
    M.strategy = string(colTxt('Search Strategy'));
    M.score    = colNum('score');
    M.ipe      = colNum('IPE');
    M.velocity = colNum('velocity');
    M.totaldist = colNum('totalDistance');
    M.distavg  = colNum('distanceAverage');
    M.headerr  = colNum('averageHeadingError');
    M.pcttrav  = colNum('percentTraversed');
    M.latency  = colNum('latency');
    M.corridor = colNum('corridorAverage');
    M.IPE      = M.ipe;
    M.brittany = string(colTxt('Brittany Strategy Corrected'));
    M.matthew  = string(colTxt('Matthew Strategy Corrected'));

    function c = colTxt(nombre)
        j = find(strcmp(hdr, nombre));
        if numel(j) ~= 1, error('compararPF:encabezado', 'El archivo maestro debe tener exactamente una columna "%s" (hay %d).', nombre, numel(j)); end
        c = cellfun(@(r) r{j}, datos, 'UniformOutput', false);
    end
    function v = colNum(nombre)
        c = colTxt(nombre);
        v = str2double(c);
        malos = isnan(v);
        if any(malos), error('compararPF:numero', 'La columna "%s" tiene %d valores no numericos (p. ej. "%s").', nombre, sum(malos), c{find(malos, 1)}); end
    end
end

function B = leer_probe(archivo, ventana, cfg)
% Archivo de probe truncado (SIN encabezado), columnas por posicion (base 1): ver la cabecera de la funcion principal.
    filas = leer_csv(archivo);
    n = numel(filas);
    B.code = strings(n, 1); B.mouse = zeros(n, 1); B.day = zeros(n, 1); B.trial = zeros(n, 1);
    num = zeros(n, 6); B.strategy = strings(n, 1);
    nm = zeros(n, 1);
    for i = 1:n
        f = filas{i};
        if numel(f) < 18, error('compararPF:formato', '%s: la linea %d tiene %d campos (se esperaban 18 o 19).', archivo, i, numel(f)); end
        tok = regexp(f{7}, '^(\d+)-(\d+)(\*?)\s+(\d+)\s+(\d+)$', 'tokens', 'once');
        if isempty(tok), error('compararPF:codigo', '%s: Trial Code no reconocido en la linea %d: "%s".', archivo, i, f{7}); end
        B.code(i)  = string(f{7});
        B.mouse(i) = str2double(tok{1}) * cfg.mouse_factor + str2double(tok{2});
        B.day(i)   = str2double(tok{4});
        B.trial(i) = str2double(tok{5});
        B.strategy(i) = string(f{8});
        vals = str2double(f([9 10 11 12 13 14 15 16 17 18]));
        if any(isnan(vals)), error('compararPF:numero', '%s: valor no numerico en la linea %d.', archivo, i); end
        num(i, :) = vals([1 2 3 4 5 6]);   % IPE, velocity, totalDistance, distanceAverage, averageHeadingError, percentTraversed
        B.latency(i, 1)  = vals(7);
        B.corridor(i, 1) = vals(8);
        nm(i) = vals(7);
    end
    B.IPE = num(:, 1); B.velocity = num(:, 2); B.totaldist = num(:, 3); B.distavg = num(:, 4); B.headerr = num(:, 5); B.pcttrav = num(:, 6);
    if any(abs(nm - ventana) > cfg.tol_ventana_s)
        error('compararPF:ventana', '%s: la columna 15 (latencia) no esta cerca de %d s en %d filas: el orden de columnas no es el esperado.', ...
              archivo, ventana, sum(abs(nm - ventana) > cfg.tol_ventana_s));
    end
    if numel(unique(B.day)) ~= 1, error('compararPF:formato', '%s: mezcla varios dias.', archivo); end
    if numel(unique(B.mouse)) ~= n, error('compararPF:duplicados', '%s: hay ratones repetidos (se esperaba 1 probe por raton).', archivo); end
end


% =========================================================================================
%                                        EMPAREJAMIENTO
% =========================================================================================

function [pO, pN, info] = emparejar(M, T, cfg, tol)
% Empareja ensayos originales (M) con los de nuestra tabla (T) dentro de cada (raton, dia). Devuelve indices en M y en T.
    nO = numel(M.mouse); nN = height(T);
    keyO = M.mouse * 1000 + M.day;
    keyN = double(T.Raton) * 1000 + double(T.Dia);
    latN = double(T.Duracion_s);
    if ismember('Distance_covered', T.Properties.VariableNames), distN = double(T.Distance_covered); else, distN = NaN(nN, 1); end
    grupos = unique([keyO; keyN(isfinite(keyN))]);
    G = struct('iO', {}, 'iN', {});
    nDistintos = 0;
    for g = 1:numel(grupos)
        iO = find(keyO == grupos(g));
        iN = find(keyN == grupos(g));
        if isempty(iO) || isempty(iN), continue; end
        [~, so] = sort(M.trial(iO)); iO = iO(so);
        [~, sn] = sort(double(T.Ensayo(iN))); iN = iN(sn);
        if numel(iO) ~= numel(iN)
            nDistintos = nDistintos + 1;
            % conteo distinto: solo por numero de ensayo
            [tf, loc] = ismember(M.trial(iO), double(T.Ensayo(iN)));
            iO = iO(tf); iN = iN(loc(tf));
        end
        G(end+1) = struct('iO', iO(:), 'iN', iN(:)); %#ok<AGROW>
    end
    % desfase de distancia: mediana en las parejas por posicion cuya latencia ya coincide
    dd = [];
    for g = 1:numel(G)
        for k = 1:numel(G(g).iO)
            a = G(g).iO(k); b = G(g).iN(k);
            if isfinite(latN(b)) && isfinite(distN(b)) && abs(M.latency(a) - latN(b)) <= tol
                dd(end+1) = M.totaldist(a) - distN(b); %#ok<AGROW>
            end
        end
    end
    if isempty(dd), offset = 0; else, offset = median(dd); end
    pO = zeros(0, 1); pN = zeros(0, 1); reas = false(0, 1);
    for g = 1:numel(G)
        iO = G(g).iO; iN = G(g).iN; n = numel(iO);
        orden = 1:n;
        if n >= 2 && n <= cfg.max_perm && numel(iO) == numel(iN)
            Cm = zeros(n, n);
            for a = 1:n
                for b = 1:n
                    Cm(a, b) = costo(iO(a), iN(b));
                end
            end
            costoId = sum(diag(Cm));
            PP = perms(1:n);
            mejor = costoId;
            for r = 1:size(PP, 1)
                c = 0;
                for a = 1:n, c = c + Cm(a, PP(r, a)); end
                if c < mejor - 1e-9, mejor = c; orden = PP(r, :); end
            end
        end
        for a = 1:n
            pO(end+1, 1) = iO(a); %#ok<AGROW>
            pN(end+1, 1) = iN(orden(a)); %#ok<AGROW>
            reas(end+1, 1) = orden(a) ~= a; %#ok<AGROW>
        end
    end
    info.reasignado = reas;
    info.offset = offset;
    info.n_grupos_distintos = nDistintos;

    function c = costo(a, b)
        if isfinite(latN(b)), c1 = abs(M.latency(a) - latN(b)) / tol; else, c1 = 100; end
        if isfinite(distN(b)), c2 = abs((M.totaldist(a) - distN(b)) - offset) / cfg.escala_dist_cm; else, c2 = 100; end
        c = c1 + c2;
    end
end

function E = armar_emparejado(M, T, pO, pN, info, cfg, tol) %#ok<INUSD>
% Una fila por pareja con las metricas nuestras, las originales y las estrategias. tol = tolerancia de latencia (s) de la opcion 'Tolerancia'.
    n = numel(pO);
    dist = double(T.Distance_covered(pN));
    dur = double(T.Duracion_s(pN));
    E = table(T.ID(pN), double(T.Raton(pN)), double(T.Dia(pN)), double(T.Ensayo(pN)), M.trial(pO), double(T.Probe(pN)), T.Fase(pN), T.Estado(pN), ...
        'VariableNames', {'ID', 'Raton', 'Dia', 'Ensayo_nuestro', 'Ensayo_original', 'Probe', 'Fase', 'Estado'});
    E.Trial_Code = M.code(pO);
    E.Reasignado = info.reasignado;
    E.Latencia_original = M.latency(pO);
    E.Duracion_nuestra = dur;
    E.Latencia_ok = abs(dur - M.latency(pO)) <= tol & isfinite(dur);
    E.Estrategia_PF = M.strategy(pO);
    E.Manual_Brittany = M.brittany(pO);
    E.Manual_Matthew = M.matthew(pO);
    % metricas: nuestras (prefijo N_) y originales (prefijo O_)
    E.N_IPE = double(T.IPE(pN));                     E.O_IPE = M.IPE(pO);
    E.N_Error_de_rumbo = double(T.Average_heading_error(pN));          E.O_Error_de_rumbo = M.headerr(pO);
    E.N_Distancia_media_meta = double(T.Average_distance_to_goal(pN)); E.O_Distancia_media_meta = M.distavg(pO);
    E.N_Distancia_recorrida = dist;                  E.O_Distancia_recorrida = M.totaldist(pO);
    E.N_Corredor_angular = double(T.Percent_in_angular_corridor(pN));  E.O_Corredor_angular = M.corridor(pO);
    E.N_Cobertura_alberca = double(T.Percent_of_maze_traversed(pN));   E.O_Cobertura_alberca = M.pcttrav(pO);
    E.N_Duracion = dur;                              E.O_Duracion = M.latency(pO);
    E.N_Velocidad_derivada = dist ./ dur;            E.O_Velocidad_derivada = M.velocity(pO);
    if n == 0, error('compararPF:sinpares', 'No se pudo emparejar ningun ensayo: revisa la tabla y la carpeta de originales.'); end
end


% =========================================================================================
%                                   NIVEL 2: METRICAS
% =========================================================================================

function [Met, MetFase] = comparar_metricas(Ep, cfg)
    nm = cfg.comparables;
    filas = cell(0, 1);
    for k = 1:size(nm, 1)
        a = Ep.(['N_' nm{k, 1}]); b = Ep.(['O_' nm{k, 1}]);
        filas{end+1, 1} = estadisticas_par(a, b); %#ok<AGROW>
    end
    Met = struct2table([filas{:}]');
    Met = [table(string(nm(:, 1)), string(nm(:, 4)), 'VariableNames', {'Metrica', 'Unidad'}), Met];
    fases = unique(Ep.Fase, 'stable');
    out = table();
    for f = 1:numel(fases)
        sub = Ep(Ep.Fase == fases(f), :);
        for k = 1:size(nm, 1)
            s = estadisticas_par(sub.(['N_' nm{k, 1}]), sub.(['O_' nm{k, 1}]));
            fila = [table(fases(f), string(nm{k, 1}), 'VariableNames', {'Fase', 'Metrica'}), struct2table(s)];
            out = [out; fila]; %#ok<AGROW>
        end
    end
    MetFase = out;
end

function s = estadisticas_par(a, b)
% Compara a (nuestra) con b (original). Todo sobre los pares con ambos valores finitos.
    a = double(a(:)); b = double(b(:));
    ok = isfinite(a) & isfinite(b);
    a = a(ok); b = b(ok);
    n = numel(a);
    s = struct('N', n, 'Pearson_r', NaN, 'Spearman_rho', NaN, 'Dif_mediana', NaN, 'Dif_relativa_mediana_pct', NaN, ...
               'Dif_abs_p95', NaN, 'Pct_dentro_10pct', NaN, 'Pendiente', NaN, 'Intercepto', NaN);
    if n < 3, return; end
    d = a - b;
    s.Dif_mediana = median(d);
    nz = b ~= 0;
    if any(nz), s.Dif_relativa_mediana_pct = median(100 * d(nz) ./ abs(b(nz))); end
    ad = sort(abs(d));
    s.Dif_abs_p95 = ad(max(1, ceil(0.95 * n)));
    s.Pct_dentro_10pct = 100 * mean(abs(d) <= 0.1 * abs(b));
    if std(a) > 0 && std(b) > 0
        c = corrcoef(a, b);
        s.Pearson_r = c(1, 2);
        ra = rangos(a); rb = rangos(b);
        c2 = corrcoef(ra, rb);
        s.Spearman_rho = c2(1, 2);
        pp = polyfit(b, a, 1);
        s.Pendiente = pp(1); s.Intercepto = pp(2);
    end
end

function r = rangos(v)
% Rangos con empates promediados (para Spearman sin Statistics Toolbox).
    v = v(:);
    n = numel(v);
    [sv, ord] = sort(v);
    r = zeros(n, 1);
    i = 1;
    while i <= n
        j = i;
        while j < n && sv(j + 1) == sv(i), j = j + 1; end
        r(ord(i:j)) = (i + j) / 2;
        i = j + 1;
    end
end


% =========================================================================================
%                                   NIVEL 3: ESTRATEGIAS
% =========================================================================================

function usar = Ep_mascara(E, excluirProbes)
% Filas de E que entran al nivel 3: Estado OK y, si se pide, sin probes.
    usar = E.Estado == "OK";
    if excluirProbes, usar = usar & E.Probe ~= 1; end
end

function idx = canon_idx(nombres, canon)
% Nombre de estrategia (de cualquier fuente) -> indice en la lista canonica. Un nombre desconocido detiene la funcion.
    nombres = string(nombres(:));
    idx = zeros(numel(nombres), 1);
    for i = 1:numel(nombres)
        s = lower(strtrim(char(nombres(i))));
        s = strtrim(strrep(s, '(m)', ''));
        switch s
            case {'direct path', 'direct swim'},          idx(i) = 1;
            case 'focal search',                          idx(i) = 2;
            case 'directed search',                       idx(i) = 3;
            case {'indirect search', 'spatial indirect'}, idx(i) = 4;
            case 'chaining',                              idx(i) = 5;
            case 'scanning',                              idx(i) = 6;
            case 'thigmotaxis',                           idx(i) = 7;
            case 'random search',                         idx(i) = 8;
            case {'not recognized', 'no reconocida'},     idx(i) = 9;
            case 'sin datos',                             idx(i) = 0;
            otherwise
                error('compararPF:estrategia', 'Nombre de estrategia desconocido: "%s". Lista canonica: %s.', char(nombres(i)), strjoin(canon, ', '));
        end
    end
end

function Rc = correr_cascada(Tok, perfil, extra, raiz)
% Corre Cascada_Pathfinder_v3 sobre las filas OK (misma tabla, mismo orden) sin imprimir ni guardar nada.
    Rc = Cascada_Pathfinder_v3(Tok, 'Perfil', perfil, 'Mostrar', false, 'Graficar', false, 'Guardar', false, 'RaizProyecto', raiz, extra{:});
    if height(Rc.Tabla) ~= height(Tok)
        error('compararPF:cascada', 'La Cascada devolvio %d filas y se le dieron %d.', height(Rc.Tabla), height(Tok));
    end
end

function idx = estrategia_por_id(TablaCascada, ids, canon)
% Estrategia de la Cascada (indice canonico) para cada ID de ids; 0 = sin datos / no esta en la tabla.
    [tf, loc] = ismember(string(ids), string(TablaCascada.ID));
    idx = zeros(numel(ids), 1);
    est = canon_idx(TablaCascada.Estrategia, canon);
    idx(tf) = est(loc(tf));
end

function C = tabla_confusion(a, b, canon)
% Filas = original; columnas = nuestra. Devuelve tabla con nombres.
    K = numel(canon);
    M = accumarray([a(:), b(:)], 1, [K K]);
    C = array2table(M, 'VariableNames', matlab.lang.makeValidName(strcat('Nuestra_', canon)));
    C = [table(string(canon(:)), 'VariableNames', {'Original'}), C];
end

function Res = resumen_clases(a, b, latO, durN, canon, refResumen)
% a = original, b = nuestra (indices). Por estrategia: N de cada lado, coincidencias, y latencia media.
    K = numel(canon);
    Norig = zeros(K, 1); Nnues = zeros(K, 1); Coin = zeros(K, 1); LatO = NaN(K, 1); LatN = NaN(K, 1); Art = NaN(K, 1);
    for k = 1:K
        mo = a == k; mn = b == k;
        Norig(k) = sum(mo); Nnues(k) = sum(mn); Coin(k) = sum(mo & mn);
        if Norig(k) > 0, LatO(k) = mean(latO(mo)); end
        if Nnues(k) > 0, LatN(k) = mean(durN(mn), 'omitnan'); end
        j = find(string(refResumen.Estrategia) == string(canon{k}), 1);
        if ~isempty(j), Art(k) = refResumen.Latencia_articulo_s(j); end
    end
    Recall = round(100 * Coin ./ max(Norig, 1), 1);
    Prec = round(100 * Coin ./ max(Nnues, 1), 1);
    Recall(Norig == 0) = NaN; Prec(Nnues == 0) = NaN;
    Res = table(string(canon(:)), Norig, Nnues, Coin, Recall, Prec, round(LatO, 1), round(LatN, 1), Art, ...
        'VariableNames', {'Estrategia', 'N_original', 'N_nuestra', 'Coinciden', 'Recall_pct', 'Precision_pct', 'Latencia_original_s', 'Latencia_nuestra_s', 'Latencia_articulo_s'});
end

function k = kappa_cohen(a, b, K)
    a = a(:); b = b(:);
    n = numel(a);
    if n == 0, k = NaN; return; end
    M = accumarray([a, b], 1, [K K]);
    po = trace(M) / n;
    pe = sum(sum(M, 2) .* sum(M, 1)') / n^2;
    if pe >= 1, k = NaN; else, k = (po - pe) / (1 - pe); end
end

function Ac = acuerdo_pares(mat, nombres, usar, cfg)
% Acuerdo y kappa entre cada par de evaluadores (sobre los ensayos donde ambos tienen estrategia).
    K = numel(cfg.canon);
    nE = numel(nombres);
    filas = cell(0, 5);
    for i = 1:nE
        for j = i + 1:nE
            v = usar & mat(:, i) > 0 & mat(:, j) > 0;
            filas(end+1, :) = {string(nombres{i}), string(nombres{j}), sum(v), round(100 * mean(mat(v, i) == mat(v, j)), 1), ... %#ok<AGROW>
                               round(kappa_cohen(mat(v, i), mat(v, j), K), 3)};
        end
    end
    Ac = cell2table(filas, 'VariableNames', {'Evaluador_A', 'Evaluador_B', 'N', 'Acuerdo_pct', 'Kappa'});
end

function S = sensibilidad(Tok, E, estPF, usar, perfiles, extra, raiz, cfg)
% Reemplaza metricas nuestras por las originales (en los ensayos emparejados) y mide el acuerdo con Pathfinder original.
    sus = cfg.sustituibles;
    nVar = size(sus, 1) + 2;
    nombre = strings(nVar, 1);
    nombre(1) = "Nuestras metricas (base)";
    for k = 1:size(sus, 1), nombre(k + 1) = "Reemplazar solo " + string(sus{k, 1}); end
    nombre(nVar) = "Reemplazar las " + string(size(sus, 1)) + " a la vez";
    nP = numel(perfiles);
    Ac = NaN(nVar, nP); Ka = NaN(nVar, nP);
    [tf, loc] = ismember(string(Tok.ID), string(E.ID));      % fila de Tok -> fila de E
    for v = 1:nVar
        Tv = Tok;
        if v >= 2
            if v == nVar, cols = 1:size(sus, 1); else, cols = v - 1; end
            for c = cols
                col = sus{c, 1};
                orig = original_col(E, sus{c, 2});
                x = double(Tv.(col));
                x(tf) = orig(loc(tf));
                Tv.(col) = x;
            end
        end
        for q = 1:nP
            Rc = correr_cascada(Tv, perfiles{q}, extra, raiz);
            est = estrategia_por_id(Rc.Tabla, E.ID, cfg.canon);
            m = usar & est > 0 & estPF > 0;
            Ac(v, q) = round(100 * mean(estPF(m) == est(m)), 1);
            Ka(v, q) = round(kappa_cohen(estPF(m), est(m), numel(cfg.canon)), 3);
        end
    end
    S = table(nombre, 'VariableNames', {'Variante'});
    for q = 1:nP
        S.(matlab.lang.makeValidName(['Acuerdo_' perfiles{q} '_pct'])) = Ac(:, q);
        S.(matlab.lang.makeValidName(['Kappa_' perfiles{q}])) = Ka(:, q);
    end
end

function v = original_col(E, campo)
% Valores ORIGINALES de una metrica (campo del original) tomados de la tabla emparejada.
    switch campo
        case 'IPE',       v = E.O_IPE;
        case 'headerr',   v = E.O_Error_de_rumbo;
        case 'distavg',   v = E.O_Distancia_media_meta;
        case 'totaldist', v = E.O_Distancia_recorrida;
        case 'corridor',  v = E.O_Corredor_angular;
        case 'pcttrav',   v = E.O_Cobertura_alberca;
        otherwise, error('compararPF:campo', 'Campo original desconocido: %s', campo);
    end
end


% =========================================================================================
%                              PROBES TRUNCADOS (se calculan aparte)
% =========================================================================================

function Pr = comparar_probes(carpO, T, cfg, perfiles, extra, P, tol) %#ok<INUSD>
% Para cada archivo de probe truncado (adquisicion NW y reversal SE; 10, 20 y 30 s): recalcula NUESTRAS metricas sobre los primeros
% 10/20/30 s de la trayectoria (t - t(1) <= ventana), corre la Cascada y compara con el original. No toca los niveles 1 a 3.
    for q = 1:size(cfg.registro, 1)
        if exist(cfg.registro{q, 2}, 'file') ~= 2
            error('compararPF:metricas', 'No encuentro %s en el path (CODE/extracted_metrics).', cfg.registro{q, 2});
        end
    end
    cache = containers.Map('KeyType', 'char', 'ValueType', 'any');
    MetAll = table(); EstAll = table(); EmpAll = table();
    Conf = struct();
    for tipo = 1:numel(cfg.patron_probe)
        for w = cfg.ventanas_s
            archivo = fullfile(carpO, sprintf(cfg.patron_probe{tipo}, w));
            if ~isfile(archivo)
                warning('compararPF:probe', 'No encuentro %s: se omite esa ventana.', archivo);
                continue
            end
            B = leer_probe(archivo, w, cfg);
            n = numel(B.mouse);
            dia = B.day(1);
            % filas de nuestra tabla: mismo raton, mismo dia, probe
            iN = zeros(n, 1);
            for i = 1:n
                j = find(double(T.Raton) == B.mouse(i) & double(T.Dia) == dia & double(T.Probe) == 1 & T.Estado == "OK");
                if numel(j) == 1, iN(i) = j; end
            end
            tiene = iN > 0;
            if ~any(tiene), warning('compararPF:probe', '%s: ningun probe emparejado.', archivo); continue; end
            Tp = T(iN(tiene), :);
            Tp.Estado(:) = "OK";
            m = size(cfg.registro, 1);
            V = NaN(height(Tp), m); dur = NaN(height(Tp), 1); rad = NaN(height(Tp), 1);
            for r = 1:height(Tp)
                D = datos_ensayo(Tp, r, cache, P);
                if isempty(D), continue; end
                keep = (D.T - D.T(1)) <= w + 1e-9;
                if sum(keep) < 3, continue; end
                D2 = D;
                D2.X = D.X(keep); D2.Y = D.Y(keep); D2.T = D.T(keep); D2.n = sum(keep);
                for c = 1:m
                    try
                        tt = feval(cfg.registro{c, 2}, D2);
                        V(r, c) = tt{1, 2};
                    catch
                        V(r, c) = NaN;
                    end
                end
                dur(r) = D2.T(end) - D2.T(1);
                rad(r) = D2.A.maze_diam / 2;
            end
            for c = 1:m, Tp.(cfg.registro{c, 1}) = V(:, c); end
            Tp.Duracion_s = dur; Tp.Arena_radio_cm = rad;
            B = recortar(B, tiene);
            tipoTxt = ternario(tipo == 1, 'Adquisicion', 'Reversal');
            % emparejado
            Em = table(repmat(string(tipoTxt), height(Tp), 1), repmat(w, height(Tp), 1), Tp.ID, Tp.Raton, Tp.Dia, B.code, B.strategy, ...
                'VariableNames', {'Probe', 'Ventana_s', 'ID', 'Raton', 'Dia', 'Trial_Code', 'Estrategia_PF'});
            dist = double(Tp.Distance_covered);
            Em.N_IPE = double(Tp.IPE);                     Em.O_IPE = B.IPE;
            Em.N_Error_de_rumbo = double(Tp.Average_heading_error);          Em.O_Error_de_rumbo = B.headerr;
            Em.N_Distancia_media_meta = double(Tp.Average_distance_to_goal); Em.O_Distancia_media_meta = B.distavg;
            Em.N_Distancia_recorrida = dist;               Em.O_Distancia_recorrida = B.totaldist;
            Em.N_Corredor_angular = double(Tp.Percent_in_angular_corridor);  Em.O_Corredor_angular = B.corridor;
            Em.N_Cobertura_alberca = double(Tp.Percent_of_maze_traversed);   Em.O_Cobertura_alberca = B.pcttrav;
            Em.N_Duracion = dur;                           Em.O_Duracion = B.latency;
            Em.N_Velocidad_derivada = dist ./ dur;         Em.O_Velocidad_derivada = B.velocity;
            % metricas
            for k = 1:size(cfg.comparables, 1)
                s = estadisticas_par(Em.(['N_' cfg.comparables{k, 1}]), Em.(['O_' cfg.comparables{k, 1}]));
                fila = [table(string(tipoTxt), w, string(cfg.comparables{k, 1}), 'VariableNames', {'Probe', 'Ventana_s', 'Metrica'}), struct2table(s)];
                MetAll = [MetAll; fila]; %#ok<AGROW>
            end
            % estrategias
            pf = canon_idx(B.strategy, cfg.canon);
            for q = 1:numel(perfiles)
                Rc = correr_cascada(Tp, perfiles{q}, extra, P.root);
                est = estrategia_por_id(Rc.Tabla, Tp.ID, cfg.canon);
                cn = string(cfg.canon(:));
                lab = repmat("Sin datos", numel(est), 1);
                lab(est > 0) = cn(est(est > 0));
                Em.(matlab.lang.makeValidName(['Estrategia_Cascada_' perfiles{q}])) = lab;
                v = est > 0 & pf > 0;
                fila = table(string(tipoTxt), w, string(perfiles{q}), sum(v), round(100 * mean(pf(v) == est(v)), 1), round(kappa_cohen(pf(v), est(v), numel(cfg.canon)), 3), ...
                    'VariableNames', {'Probe', 'Ventana_s', 'Perfil', 'N', 'Acuerdo_pct', 'Kappa'});
                EstAll = [EstAll; fila]; %#ok<AGROW>
                Conf.(matlab.lang.makeValidName(sprintf('%s_%ds_%s', tipoTxt, w, perfiles{q}))) = tabla_confusion(pf(v), est(v), cfg.canon);
            end
            EmpAll = [EmpAll; Em]; %#ok<AGROW>
        end
    end
    Pr = struct('Metricas', MetAll, 'Estrategias', EstAll, 'Emparejado', EmpAll, 'Confusion', Conf);
end

function B = recortar(B, tiene)
% Deja en B solo las filas indicadas.
    campos = fieldnames(B);
    for k = 1:numel(campos)
        v = B.(campos{k});
        if numel(v) == numel(tiene), B.(campos{k}) = v(tiene); end
    end
end

function D = datos_ensayo(Tp, r, cache, P)
% Trayectoria estandarizada (cm, centro en 0,0) de la fila r de Tp, con cache por ID. Vacio si no se encuentra el archivo.
    id = char(Tp.ID(r));
    if isKey(cache, id), D = cache(id); return; end
    ruta = '';
    if ismember('Ruta', Tp.Properties.VariableNames), ruta = char(string(Tp.Ruta(r))); end
    if isempty(ruta) || ~isfile(ruta)
        ruta = fullfile(P.allraw, 'WT', [id '.mat']);
    end
    if ~isfile(ruta)
        warning('compararPF:archivo', 'No encuentro el .mat de %s (ni en la ruta de la tabla ni en %s).', id, P.allraw);
        D = [];
    else
        D = PF_estandarizar_arena(ruta, 'auto');
        if D.n == 0, D = []; end
    end
    cache(id) = D;
end


% =========================================================================================
%                                           FIGURAS
% =========================================================================================

function archivos = dibujar_todo(stem, Ep, cfg, Estr, perfiles, Acuerdo, nomEval, Pares, ver)
% Una figura por grafica (no paneles): un dispersograma por metrica, una matriz de confusion por perfil y el mapa de acuerdo.
    archivos = {};
    nm = cfg.comparables;
    for k = 1:size(nm, 1)
        a = Ep.(['N_' nm{k, 1}]); b = Ep.(['O_' nm{k, 1}]);
        ok = isfinite(a) & isfinite(b);
        f = nueva_fig(ver, [100 100 700 650]);
        if any(ok)
            plot(b(ok), a(ok), '.', 'MarkerSize', 9, 'Color', [0.20 0.45 0.75]); hold on
            lim = [min([a(ok); b(ok)]) max([a(ok); b(ok)])];
            if lim(2) > lim(1), plot(lim, lim, 'k--'); end
            c = estadisticas_par(a, b);
            title(sprintf('%s   (r = %.3f, dif. mediana = %.3g %s, N = %d)', strrep(nm{k, 1}, '_', ' '), c.Pearson_r, c.Dif_mediana, nm{k, 4}, c.N));
        else
            title(strrep(nm{k, 1}, '_', ' '));
        end
        xlabel(sprintf('original (%s)', nm{k, 4})); ylabel(sprintf('nuestra (%s)', nm{k, 4})); box on; grid on
        archivos{end+1} = guardar_fig(f, [stem '_metrica_' nm{k, 1} '.png'], ver); %#ok<AGROW>
    end
    for q = 1:numel(perfiles)
        C = Estr.(perfiles{q}).Confusion;
        M = table2array(C(:, 2:end));
        f = nueva_fig(ver, [100 100 800 700]);
        ax = axes('Parent', f);
        dibujar_confusion(ax, M, cfg, 10);
        cb = colorbar(ax); cb.Label.String = '% de cada fila (el numero es la cantidad de ensayos)';
        xlabel(ax, 'Cascada nuestra'); ylabel(ax, 'Pathfinder original');
        title(ax, sprintf('Estrategias, perfil "%s": acuerdo %.1f %%, kappa %.2f', perfiles{q}, Estr.(perfiles{q}).Acuerdo_pct, Estr.(perfiles{q}).Kappa));
        archivos{end+1} = guardar_fig(f, [stem '_confusion_' perfiles{q} '.png'], ver); %#ok<AGROW>
    end
    nE = numel(nomEval);
    A = NaN(nE, nE);
    for k = 1:height(Acuerdo)
        i = find(strcmp(nomEval, char(Acuerdo.Evaluador_A(k)))); j = find(strcmp(nomEval, char(Acuerdo.Evaluador_B(k))));
        A(i, j) = Acuerdo.Acuerdo_pct(k); A(j, i) = Acuerdo.Acuerdo_pct(k);
    end
    A(1:nE+1:end) = 100;
    f = nueva_fig(ver, [100 100 700 620]);
    imagesc(A, [0 100]); colormap(f, mapa_color(cfg.colores)); colorbar
    for i = 1:nE
        for j = 1:nE
            text(j, i, sprintf('%.0f', A(i, j)), 'HorizontalAlignment', 'center', 'Color', ternario(A(i, j) > 65, 'w', 'k'));
        end
    end
    set(gca, 'XTick', 1:nE, 'XTickLabel', nomEval, 'YTick', 1:nE, 'YTickLabel', nomEval, 'TickLabelInterpreter', 'none');
    try, xtickangle(30); catch, end
    title('Acuerdo entre evaluadores (% de ensayos con la misma estrategia)');
    archivos{end+1} = guardar_fig(f, [stem '_acuerdo_evaluadores.png'], ver);

    % ---- figura de pares: varias matrices de confusion en UNA figura (pedida expresamente) ----
    nP = numel(Pares);
    if nP > 0
        nCol = 3; nFil = ceil(nP / nCol);
        f = nueva_fig(ver, [20 20 1250 440 * nFil]);
        tl = tiledlayout(f, nFil, nCol, 'TileSpacing', 'compact', 'Padding', 'compact');
        axUlt = [];
        for k = 1:nP
            ax = nexttile(tl);
            dibujar_confusion(ax, Pares(k).M, cfg, 8);
            ylabel(ax, [etiqueta_eval(Pares(k).A, cfg) '  (filas)'], 'FontWeight', 'bold', 'FontSize', 10);
            xlabel(ax, [etiqueta_eval(Pares(k).B, cfg) '  (columnas)'], 'FontWeight', 'bold', 'FontSize', 10);
            title(ax, sprintf('N = %d | acuerdo %.1f %% | kappa %.2f', Pares(k).N, Pares(k).Acuerdo_pct, Pares(k).Kappa), 'FontSize', 10, 'FontWeight', 'normal');
            axUlt = ax;
        end
        try
            cb = colorbar(axUlt); cb.Layout.Tile = 'east'; cb.Label.String = '% de cada fila';
        catch
        end
        title(tl, 'Matrices de confusion entre evaluadores de estrategia de nado (Morris water maze, Pathfinder)', 'FontWeight', 'bold');
        archivos{end+1} = guardar_fig(f, [stem '_confusion_pares.png'], ver, 200); %#ok<AGROW>
    end
end

function dibujar_confusion(ax, M, cfg, fs)
% Matriz de confusion a color: el color es el % de cada fila, el texto es el numero de ensayos, la diagonal va enmarcada.
    K = size(M, 1);
    P = 100 * M ./ max(sum(M, 2), 1);
    imagesc(ax, P, [0 100]);
    colormap(ax, mapa_color(cfg.colores));
    hold(ax, 'on');
    for i = 1:K
        for j = 1:K
            if M(i, j) > 0
                text(ax, j, i, sprintf('%d', M(i, j)), 'HorizontalAlignment', 'center', 'FontSize', fs, ...
                    'Color', ternario(P(i, j) > 65, 'w', 'k'), 'FontWeight', ternario(i == j, 'bold', 'normal'));
            end
        end
        rectangle(ax, 'Position', [i - 0.5, i - 0.5, 1, 1], 'EdgeColor', [0.2 0.2 0.2], 'LineWidth', 1);
    end
    set(ax, 'XTick', 1:K, 'XTickLabel', cfg.cortas, 'YTick', 1:K, 'YTickLabel', cfg.cortas, 'TickLabelInterpreter', 'none', 'FontSize', fs);
    try, xtickangle(ax, 45); catch, end
    axis(ax, 'image');
    box(ax, 'on');
end

function m = mapa_color(anclas)
% Mapa de color de 256 filas, interpolado linealmente entre las filas de "anclas" (n x 3).
    x = linspace(0, 1, size(anclas, 1));
    xi = linspace(0, 1, 256);
    m = [interp1(x, anclas(:, 1), xi)', interp1(x, anclas(:, 2), xi)', interp1(x, anclas(:, 3), xi)'];
end

function s = etiqueta_eval(nombre, cfg)
    j = find(strcmp(cfg.etiquetas(:, 1), nombre), 1);
    if isempty(j), s = strrep(nombre, '_', ' '); else, s = cfg.etiquetas{j, 2}; end
end

function Pares = confusiones_pares(mat, nombres, usar, cfg)
% Matriz de confusion, acuerdo y kappa de cada par de cfg.pares (solo ensayos donde ambos evaluadores tienen estrategia).
    K = numel(cfg.canon);
    Pares = struct('A', {}, 'B', {}, 'N', {}, 'Acuerdo_pct', {}, 'Kappa', {}, 'M', {});
    for k = 1:size(cfg.pares, 1)
        i = find(strcmp(nombres, cfg.pares{k, 1}), 1);
        j = find(strcmp(nombres, cfg.pares{k, 2}), 1);
        if isempty(i) || isempty(j)
            warning('compararPF:par', 'Par omitido: %s vs %s (no existe ese evaluador). Disponibles: %s.', cfg.pares{k, 1}, cfg.pares{k, 2}, strjoin(nombres, ', '));
            continue
        end
        v = usar & mat(:, i) > 0 & mat(:, j) > 0;
        n = sum(v);
        if n > 0
            M = accumarray([mat(v, i), mat(v, j)], 1, [K K]);
            ac = 100 * mean(mat(v, i) == mat(v, j));
            ka = kappa_cohen(mat(v, i), mat(v, j), K);
        else
            M = zeros(K); ac = NaN; ka = NaN;
        end
        Pares(end+1) = struct('A', cfg.pares{k, 1}, 'B', cfg.pares{k, 2}, 'N', n, 'Acuerdo_pct', ac, 'Kappa', ka, 'M', M); %#ok<AGROW>
    end
end

function f = nueva_fig(ver, pos)
    if ver, vis = 'on'; else, vis = 'off'; end
    f = figure('Visible', vis, 'Color', 'w', 'Position', pos);
end

function arch = guardar_fig(f, arch, ver, res)
    try
        if nargin >= 4 && exist('exportgraphics', 'file') == 2
            exportgraphics(f, arch, 'Resolution', res);
        else
            saveas(f, arch);
        end
        fprintf('Guardado: %s\n', arch);
    catch MEg
        warning('compararPF:figura', 'No pude guardar %s (%s).', arch, MEg.message);
    end
    if ~ver, close(f); end
end


% =========================================================================================
%                                           VARIOS
% =========================================================================================

function T = cargar_tabla(entrada, carpetaPF)
% Tabla del Tabulador: variable, ruta a .mat/.xlsx, o vacio (= .mat mas reciente de la carpeta Pathfinder).
    if istable(entrada)
        T = entrada;
        return
    end
    entrada = char(entrada);
    if isempty(entrada)
        L = dir(fullfile(carpetaPF, 'Tabla_Metricas_*.mat'));
        if isempty(L)
            error('compararPF:sintabla', 'No hay tablas Tabla_Metricas_*.mat en "%s". Corre primero Tabulador_Metricas_Trayectorias_v3.', carpetaPF);
        end
        [~, i] = max([L.datenum]);
        entrada = fullfile(L(i).folder, L(i).name);
        fprintf('Usando la tabla mas reciente: %s\n', entrada);
    elseif ~isfile(entrada)
        error('compararPF:tabla', 'No encuentro la tabla "%s".', entrada);
    end
    [~, ~, ext] = fileparts(entrada);
    switch lower(ext)
        case '.mat'
            S = load(entrada);
            if ~isfield(S, 'Tabla'), error('compararPF:mat', 'El .mat no contiene la variable Tabla.'); end
            T = S.Tabla;
        case {'.xlsx', '.xls'}
            T = readtable(entrada, 'Sheet', 'Metricas');
        otherwise
            error('compararPF:tabla', 'Entrada no reconocida: usa una tabla, un .mat o un .xlsx.');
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
