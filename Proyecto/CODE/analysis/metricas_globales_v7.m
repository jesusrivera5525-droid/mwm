function metricas_globales = metricas_globales_v7(raton_in, dataset_in)
% METRICAS_GLOBALES_V7  Tabla de metricas globales (una fila por ensayo) de un raton o de todo un dataset.
%
% Sustituye a la parte de "Metadatos_metricas_globales" que hacia crear_tabla_trayectorias_v2.
% Ya no hace falta una "tabla larga": cada ensayo es un .mat del formato estandar y esta funcion
% los recorre y calcula, por ensayo: latencia, distancia nadada (H_total), distancia en linea recta
% (H_ideal), Indice, Eficiencia, velocidad media y maxima.
%
% Uso:   metricas_globales_v7                        % usa dataset_codigo y raton de la seccion de abajo
%        metricas_globales_v7('CD-B6-985-01-01')     % cualquier dataset: de un ID (o de 'CD-B6-985') salen dataset, cepa y raton
%        metricas_globales_v7('31-1')                % Pathfinder: caja-animal
%        T = metricas_globales_v7(311);              % o el numero que va en el ID (PF-B6-311-...), con el dataset de abajo
%        metricas_globales_v7(985, 'CD')             % numero de raton y dataset (si el numero se repite entre cepas, usa 'CD-B6-985')
%
% Genera, en RESULTADOS/Analisis_Metricas_PF/<Dataset>/Metadatos_Globales/ :
%     Metadatos_Globales_<Dataset>_<raton>_v7.xlsx   (tabla + mini tabla de fases al lado)
%     Metadatos_Globales_<Dataset>_<raton>_v7.mat
% El nombre lleva la VERSION (v7) y el DATASET y RATON de donde salen los datos.
% (La carpeta se escribe con acentos: Análisis_Métricas_PF.) Va en una SUBCARPETA Metadatos_Globales y no directamente en la carpeta del
% dataset porque Agrupador, Explorador y Cascada toman "el .mat mas reciente" de esa carpeta como si fuera la tabla del Tabulador.
%
% CAMBIOS DE LA v7 RESPECTO A LA v6
%   - La salida va a RESULTADOS/ (antes DATA/Resultados_Analisis/), igual que el resto de las funciones de analisis.
%   - Encabezado, nombre, identificadores de error y nombre del archivo de salida actualizados a v7.
%
% Requiere: MATLAB R2021a o posterior. Usa pdist2 (Statistics and Machine Learning Toolbox)
% si esta disponible, y la compara con la formula manual.



% =========================================================================
% ==========  QUE ANALIZAR  (modifica SOLO esta seccion)  =================
% =========================================================================

dataset_codigo = 'PF';      % prefijo del ID del dataset: 'PF', 'RT', 'VC', 'CD'...  (si 'raton' es un ID completo, se ignora)  <-- CAMBIA AQUI
raton = '31-1';             % un ID ('CD-B6-985-01-01' o 'CD-B6-985'), Pathfinder 'caja-animal' ('31-1') o el numero del ID (311).
                            % Pon [] para TODOS los ratones del dataset.   <-- CAMBIA AQUI

% Carpetas del proyecto: DATA (de ahi salen ALL_ADAPTED_RAW_DATA y METADATA_DATASETS) y RESULTADOS (ahi se guarda la salida).
% Si moviste el proyecto, cambia SOLO estas lineas.
carpeta_DATA       = fullfile(fileparts(mfilename('fullpath')), '..', '..', 'DATA');
carpeta_RESULTADOS = fullfile(fileparts(mfilename('fullpath')), '..', '..', 'RESULTADOS');

% =========================================================================



if nargin >= 1, raton = raton_in; end
if nargin >= 2, dataset_codigo = dataset_in; end
if ~ischar(raton) && ~isnumeric(raton) && ~isempty(raton), raton = char(raton); end            % acepta texto entre comillas dobles
if ~ischar(dataset_codigo), dataset_codigo = char(dataset_codigo); end
dataset_codigo = upper(dataset_codigo);

% Los nombres de carpeta y de dataset salen de CODE/common (standard_schema.m y dataset_name_v1.m)
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'common'));
sch = standard_schema();

% ----- Que raton es (y de que dataset y cepa) -----
cepa_filtro = '';                                  % '' = cualquier cepa
if isempty(raton)
    etiqueta_raton = 'todos';  raton_num = [];
elseif ischar(raton) && ~isempty(regexp(raton, '^[A-Za-z][A-Za-z0-9]*-[A-Za-z0-9]+-[0-9]+', 'once'))
    % un ID completo o de raton (CD-B6-985-01-01, CD-B6-985): de ahi salen dataset, cepa y raton
    partes = strsplit(raton, '-');
    dataset_codigo = upper(partes{1});  cepa_filtro = upper(partes{2});  raton_num = str2double(partes{3});
    etiqueta_raton = sprintf('%s-%d', cepa_filtro, raton_num);
elseif ischar(raton) && any(raton == '-')
    if ~strcmp(dataset_codigo, 'PF'), error('metricas_globales_v7:raton', 'El formato caja-animal (%s) es solo de Pathfinder. Usa un ID como CD-B6-985 o el numero del raton.', raton); end
    p = sscanf(raton, '%d-%d');                    % Pathfinder: raton = caja*10 + animal  (31-1 -> 311)
    if numel(p) ~= 2, error('metricas_globales_v7:raton', 'No entiendo raton = "%s" (se espera caja-animal, p. ej. 31-1).', raton); end
    raton_num = p(1) * 10 + p(2);  etiqueta_raton = raton;
elseif ischar(raton) && ~isnan(str2double(raton))
    raton_num = str2double(raton);  etiqueta_raton = sprintf('%d', raton_num);
elseif isnumeric(raton)
    raton_num = raton;  etiqueta_raton = sprintf('%d', raton);
else
    error('metricas_globales_v7:raton', 'No entiendo raton = "%s".', raton);
end

nombre_dataset = dataset_name_v1(dataset_codigo);
carpeta_datos  = fullfile(carpeta_DATA, sch.dir_all);
carpeta_salida = fullfile(carpeta_RESULTADOS, ['An' char(225) 'lisis_M' char(233) 'tricas_PF'], nombre_dataset, 'Metadatos_Globales');

% ----- Buscar los ensayos (WT y OTHER) -----
ids = {};  cepas_halladas = {};
for grupo = {'WT', 'OTHER'}
    L = dir(fullfile(carpeta_datos, grupo{1}, [dataset_codigo '-*.mat']));
    for k = 1:numel(L)
        id = L(k).name(1:end-4);
        partes = strsplit(id, '-');
        if numel(partes) == 5 && (isempty(raton_num) || str2double(partes{3}) == raton_num) ...
                && (isempty(cepa_filtro) || strcmpi(partes{2}, cepa_filtro))
            ids{end+1, 1} = id; %#ok<AGROW>
            cepas_halladas{end+1} = upper(partes{2}); %#ok<AGROW>
        end
    end
end
ids = sort(ids);
n = numel(ids);
if ~isempty(raton_num) && isempty(cepa_filtro) && numel(unique(cepas_halladas)) > 1
    % el mismo numero de raton existe en varias cepas (p. ej. RT-B6-9 y RT-D2-9): son animales distintos
    error('metricas_globales_v7:cepa', 'El raton %d existe en varias cepas (%s). Indica cual con un ID, p. ej. %s-%s-%d.', ...
          raton_num, strjoin(unique(cepas_halladas), ', '), dataset_codigo, cepas_halladas{1}, raton_num);
end
if n == 0
    error('metricas_globales_v7:vacio', 'No hay ensayos %s-*%s en %s. Revisa dataset_codigo, raton y carpeta_DATA.', dataset_codigo, ...
          ternario(isempty(raton_num), '', sprintf(' del raton %s', etiqueta_raton)), carpeta_datos);
end
fprintf('\n=== metricas_globales_v7: %s, raton %s: %d ensayos ===\n', nombre_dataset, etiqueta_raton, n);

% ----- Calcular cada ensayo -----
E = cell(n, 1);
for k = 1:n
    E{k} = cargar_ensayo(ids{k}, carpeta_datos);
end
origen = leer_origen(carpeta_DATA, nombre_dataset, ids);      % de que archivo/etiqueta/fecha viene cada ensayo

% ----- Tabla: UNA FILA POR ENSAYO -----
M.Ensayo     = (1:n)';
M.ID         = ids;
M.Fase       = cellfun(@(e) e.fase, E, 'UniformOutput', false);
M.Dia        = cellfun(@(e) e.dia, E);
M.EnsayoDia  = cellfun(@(e) e.ensayo_dia, E);
M.Probe      = cellfun(@(e) double(e.probe), E);
M.n_muestras = cellfun(@(e) numel(e.x), E);
M.n_NaN      = cellfun(@(e) e.n_NaN, E);
M.latencia   = cellfun(@(e) e.latencia, E);
M.H_total    = cellfun(@(e) e.H_total, E);
M.H_ideal    = cellfun(@(e) e.H_ideal, E);
M.Indice     = cellfun(@(e) e.Indice, E);
M.Eficiencia = cellfun(@(e) e.Eficiencia, E);
M.vel_media  = cellfun(@(e) e.vel_media, E);
M.vel_max    = cellfun(@(e) e.vel_max, E);
M.Origen     = origen;
metricas_globales = struct2table(M);
metricas_globales.Properties.VariableUnits = {'', '', '', '', '', '', '', '', 's', 'cm', 'cm', '', '', 'cm/s', 'cm/s', ''};
disp(metricas_globales)

errores = cellfun(@(e) e.error_pdist2, E);
if any(~isnan(errores))
    fprintf('Comprobacion pdist2 vs formula manual: error maximo = %.2g cm\n', max(errores(~isnan(errores))));
end
if any(M.n_NaN > 0), fprintf('Aviso: %d ensayo(s) con muestras sin posicion (NaN) descartadas renglon completo.\n', nnz(M.n_NaN > 0)); end

% =========================================================================
% ==========  HARDCODEADO: mini tabla de fases (solo Pathfinder)  =========
% =========================================================================
if strcmp(dataset_codigo, 'PF')
    F.Fase = {'Adquisicion'; 'Probe'; 'Reentrenamiento'; 'Reversal'; 'Probe reversal'; 'Plataforma visible'};
    F.Ensayos = {'1-32'; '33'; '34-37'; '38-49'; '50'; '51-54'};       % numero de ensayo DENTRO de un raton
    F.Dias = {'1 a 8'; '9'; '10'; '11 a 13'; '14'; '15'};
    F.Descripcion = { ...
        'Entrenamiento con plataforma escondida: 4 ensayos al dia durante 8 dias, maximo 60 s por ensayo (si no la encuentra, se le guia a la plataforma).'; ...
        'Prueba de memoria un dia despues de la adquisicion: un solo ensayo de 60 s SIN plataforma.'; ...
        'Un dia (4 ensayos) con la plataforma de vuelta en su lugar original, para reducir la extincion causada por el probe.'; ...
        'Aprendizaje de reversa: 3 dias con la plataforma movida al lado opuesto de la alberca.'; ...
        'Un ensayo de 60 s SIN plataforma para evaluar la memoria de la nueva ubicacion.'; ...
        'Un dia (4 ensayos) con la plataforma en otro lugar y marcada con una bandera de rayas, para comprobar vision y motivacion.'};
    Leyenda_fases = struct2table(F);
else
    Leyenda_fases = [];
end
% =========================================================================

% ----- Guardar (el nombre lleva version, dataset y raton) -----
if ~exist(carpeta_salida, 'dir'), mkdir(carpeta_salida); end
nombre_base = sprintf('Metadatos_Globales_%s_%s_v7', nombre_dataset, etiqueta_raton);
archivo_xlsx = fullfile(carpeta_salida, [nombre_base '.xlsx']);
archivo_mat  = fullfile(carpeta_salida, [nombre_base '.mat']);
if exist(archivo_xlsx, 'file'), delete(archivo_xlsx); end
writetable(metricas_globales, archivo_xlsx, 'Sheet', 'Metadatos', 'Range', 'A1');
if ~isempty(Leyenda_fases)
    col_leyenda = char('A' + width(metricas_globales) + 1);        % deja una columna vacia entre las dos tablas
    writetable(Leyenda_fases, archivo_xlsx, 'Sheet', 'Metadatos', 'Range', [col_leyenda '1']);
end
Metadatos_Globales = metricas_globales; %#ok<NASGU>
save(archivo_mat, 'Metadatos_Globales', 'Leyenda_fases');
fprintf('Guardado: %s\n         %s\n', archivo_xlsx, archivo_mat);
end



% =========================================================================
% ==========  FUNCIONES AUXILIARES (solo las usa este archivo)  ===========
% =========================================================================

function E = cargar_ensayo(id, carpeta_datos)
% Carga un ensayo (un .mat) y calcula distancias, velocidad y metricas globales.
% Las muestras con NaN se descartan renglon completo (igual que hacia la v2).

archivo = '';
for grupo = {'WT', 'OTHER'}
    f = fullfile(carpeta_datos, grupo{1}, [id '.mat']);
    if exist(f, 'file'), archivo = f; break, end
end
if isempty(archivo)
    error('metricas_globales_v7:noensayo', 'No se encuentra el ensayo %s en %s.', id, carpeta_datos);
end
S = load(archivo);
faltan = setdiff({'id', 'probe', 't', 'x', 'y', 'arena'}, fieldnames(S));
if ~isempty(faltan)
    error('metricas_globales_v7:formato', '%s no tiene las variables del formato estandar (faltan: %s).', archivo, strjoin(faltan, ', '));
end
partes = strsplit(id, '-');                 % {dataset, cepa, raton, dia, ensayo}
E.dia = str2double(partes{4});  E.ensayo_dia = str2double(partes{5});
E.probe = logical(S.probe);
E.fase = fase_experimento_v2(partes{1}, E.dia, E.probe);      % common/fase_experimento_v2.m
x = S.x(:);  y = S.y(:);  t = S.t(:);
ok = ~isnan(x) & ~isnan(y) & ~isnan(t);
E.n_NaN = numel(x) - nnz(ok);
x = x(ok);  y = y(ok);  t = t(ok);
E.x = x;
N = numel(x);
E.error_pdist2 = NaN;
if N < 2
    E.latencia = NaN;  E.H_total = NaN;  E.H_ideal = NaN;  E.Indice = NaN;  E.Eficiencia = NaN;  E.vel_media = NaN;  E.vel_max = NaN;
    return
end
h_manual = [0; hypot(diff(x), diff(y))];
if exist('pdist2', 'file')
    P = [x y];
    D = pdist2(P, P);                       % NxN: distancia entre TODOS los pares de puntos
    h = [0; diag(D, 1)];                    % paso entre muestras consecutivas = 1a superdiagonal
    E.error_pdist2 = max(abs(h - h_manual));
else
    h = h_manual;
end
E.latencia   = t(end) - t(1);
E.H_total    = sum(h);
E.H_ideal    = hypot(x(end) - x(1), y(end) - y(1));       % linea recta inicio -> fin
E.Indice     = ternario(E.H_ideal > 0, E.H_total / E.H_ideal, NaN);     % 1 = linea recta perfecta
E.Eficiencia = ternario(E.H_total > 0, E.H_ideal / E.H_total, NaN);     % inverso, en [0,1]
E.vel_media  = E.H_total / E.latencia;
dt = [NaN; diff(t)];
dt(dt <= 0) = NaN;                          % evita dividir entre 0 si hay tiempos repetidos
E.vel_max = max(h ./ dt);
end


function origen = leer_origen(carpeta_DATA, nombre_dataset, ids)
% Lee, de la tabla de metadatos que escribio el importador, de que archivo / etiqueta / fecha y hora
% viene cada ensayo (columna registro_en_original). Si no encuentra la tabla, deja el texto vacio.
origen = repmat({''}, numel(ids), 1);
sch = standard_schema();                                 % (common/ ya esta en el path)
f = fullfile(carpeta_DATA, sch.dir_meta, ['Metadatos_' nombre_dataset], ['metadatos_' nombre_dataset '.csv']);
if ~exist(f, 'file'), return, end
lineas = strsplit(strrep(fileread(f), char(13), ''), char(10));
archivos = cell(numel(lineas), 1);  regs = cell(numel(lineas), 1);
for k = 2:numel(lineas)
    c = strsplit(lineas{k}, ',', 'CollapseDelimiters', false);
    if numel(c) >= 6, archivos{k} = c{1}; regs{k} = c{6}; end
end
for k = 1:numel(ids)
    j = find(strcmp(archivos, [ids{k} '.mat']), 1);
    if ~isempty(j), origen{k} = regs{j}; end
end
end


function r = ternario(cond, a, b)
% Equivalente a "si cond entonces a, si no b" (MATLAB no tiene operador ?: ).
if cond, r = a; else, r = b; end
end
