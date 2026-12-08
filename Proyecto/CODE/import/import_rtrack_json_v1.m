function import_rtrack_json_v1(inputFile, dataDir)
% v1: ademas de lo anterior, crea DATA/All_RAW_BY_DATASET/Rtrack/RT_ALL_TRAJECTORIES.mat con TODAS las trayectorias del dataset concatenadas
%     (common/write_concat_dataset_v1; formato en el LEEME que se escribe junto al archivo). Lo demas es igual que en la version anterior.
% pasa el json de rtrack a un .mat para cada trayectoria (formato estandar)

% esto funciona si no muevo ninguna carpeta
here    = fileparts(mfilename('fullpath'));
rootDir = fileparts(fileparts(here)); 

% los nombres de las carpetas los define standard_schema (common/)
addpath(fullfile(fileparts(here), 'common'));
sch = standard_schema();

cfg.dataDir     = fullfile(rootDir, 'DATA');
% el original se lee de DATA/ORIGINAL_RAW_DATA/Rtrack/
cfg.inputFile   = fullfile(cfg.dataDir, sch.dir_original, 'Rtrack', 'Raw_Data_Rtrack.json');

cfg.datasetCode = 'RT';
cfg.datasetName = 'Rtrack';

% etiqueta en el json, codigo para el id, grupo
cfg.strainTable = { 'B6', 'B6', 'WT'; ...
                    'D2', 'D2', 'OTHER' };
% medidas de la alberca de Rtrack en cm 
cfg.arenaDiameterCm = 300; cfg.platformDiameterCm = 11;
cfg.crossCheck  = true;

if nargin >= 1 && ~isempty(inputFile), cfg.inputFile = inputFile; end
if nargin >= 2 && ~isempty(dataDir)
    cfg.dataDir = dataDir;
    % si no se indico el archivo, se busca el original dentro del DATA indicado
    if nargin < 1 || isempty(inputFile)
        cfg.inputFile = fullfile(cfg.dataDir, sch.dir_original, 'Rtrack', 'Raw_Data_Rtrack.json');
    end
end

importerName = 'import_rtrack_json_v1 v1.0';

% rtrack redondea lo normalizado, por eso la tolerancia
tolXY = 1e-3;
tolT  = 1e-4;

%Prints dummy para comprobar que si encontró el .json y que cada parte se leyó correctamente
fprintf('\n=== %s ===\n', importerName);
fprintf('Entrada: %s\n', cfg.inputFile);
fprintf('DATA   : %s\n', cfg.dataDir);
if ~exist(cfg.inputFile, 'file')
    error('import_rtrack_json_v1:nofile', ...
          'No se encuentra el archivo de entrada:\n  %s\nRevisa cfg.inputFile.', cfg.inputFile);
end

prefix = [cfg.dataDir filesep];
if strncmp(cfg.inputFile, prefix, numel(prefix))
    sourceRel = strrep(cfg.inputFile(numel(prefix)+1:end), filesep, '/');
else
    sourceRel = strrep(cfg.inputFile, filesep, '/');
end

S = jsondecode(fileread(cfg.inputFile));
if ~isstruct(S) || ~isfield(S, 'data')
    error('import_rtrack_json_v1:format', 'El JSON no tiene el campo "data": no parece un export de Rtrack.');
end
if isfield(S, 'schema') && isempty(strfind(lower(S.schema), 'rtrack'))
    warning('import_rtrack_json_v1:schema', 'El campo "schema" no menciona Rtrack: %s', S.schema);
end
D = S.data;
if ~isstruct(D)
    error('import_rtrack_json_v1:format', 'Las trayectorias del JSON no tienen campos homogeneos.');
end
N = numel(D);
fprintf('Registros en el JSON: %d\n', N);

maxDev = [0 0 0];
nSamplesTot = 0; nMissingTot = 0; nTrajMissing = 0; nOutside = 0;
goalRows = zeros(0, 4);
goalFiles = {};
probeRows = zeros(0, 2);
TLs = zeros(1, N); scs = zeros(1, N);

%%%%% Bucle de lectura de cada trayectoria dentro del .json

% Lectura de cada  ID original del .json como inicio de transcripción
for i = 1:N
    r = D(i);
    srcId = to_text(getf(r, 'id'));
    where = sprintf('registro %d (%s)', i, srcId);

% Separa el ratón en B6 o D2    
    label = to_text(getf(r, 'factor_Strain'));
    row = find(strcmp(cfg.strainTable(:, 1), label));
    if isempty(row)
        error('import_rtrack_json_v1:strain', ...
              'Cepa desconocida "%s" en %s.\nAgregala a cfg.strainTable indicando si es WT u OTHER.', label, where);
    end
    strainCode = cfg.strainTable{row, 2};
    group      = cfg.strainTable{row, 3};

% Detecta el nombre original del ratón (como B6_9) y comprueba que coincida con su cepa     
    target = to_text(getf(r, 'target'));
    tok = regexp(target, '^(.+)_([0-9]+)$', 'tokens', 'once');
    if isempty(tok)
        error('import_rtrack_json_v1:target', 'No se puede leer el raton de "%s" en %s (se esperaba p. ej. B6_9).', target, where);
    end
    if ~strcmp(tok{1}, label)
        error('import_rtrack_json_v1:target', ...
              'Inconsistencia en %s: target "%s" pero factor_Strain "%s".', where, target, label);
    end
    mouse = str2double(tok{2});

% Saca los metadatos de cada trayectoria    
    day   = to_int(getf(r, 'day'),   'day',   where);
    trial = to_int(getf(r, 'trial'), 'trial', where);
    probe = to_bool(getf(r, 'factor_Probe'), where);

% Comprueba que la arena tenga forma de MWM y el ensayo tenga una cantidad de lecturas coherentes
    ar = getf(r, 'arena');
    if ~strcmp(to_text(getf(ar, 'type')), 'mwm')
        error('import_rtrack_json_v1:arena', 'arena.type distinto de "mwm" en %s.', where);
    end
    b  = parse_circle(getf(ar, 'arena.bounds'), where);
    g  = parse_circle(getf(ar, 'goal'), where);
    TL = str2double(to_text(getf(ar, 'trial.length')));
    if ~isfinite(TL) || TL <= 0
        error('import_rtrack_json_v1:arena', 'trial.length invalido en %s.', where);
    end

% de unidades de rtrack a cm
    TLs(i) = TL; sc = (cfg.arenaDiameterCm / 2) / b(3); scs(i) = sc;
    if hasf(r, 'arena_name'), arenaFile = to_text(getf(r, 'arena_name')); else, arenaFile = ''; end

% Valida tener la misma "n" datos de X,Y,T en el mismo ensayo    
    rt = parse_vec(getf(r, 'raw.t'), where);
    rx = parse_vec(getf(r, 'raw.x'), where);
    ry = parse_vec(getf(r, 'raw.y'), where);
    if numel(rt) ~= numel(rx) || numel(rt) ~= numel(ry)
        error('import_rtrack_json_v1:length', ...
              'raw.t, raw.x y raw.y tienen distinta longitud en %s (%d, %d, %d).', where, numel(rt), numel(rx), numel(ry));
    end
    if any(isnan(rt)) || any(diff(rt) <= 0)
        error('import_rtrack_json_v1:time', 'raw.t no es estrictamente creciente (o tiene huecos) en %s.', where);
    end
    if any(isnan(rx) ~= isnan(ry))
        error('import_rtrack_json_v1:missing', 'Hay muestras con solo una coordenada faltante en %s.', where);
    end
    miss = isnan(rx);

% Compara los datos originales del .json con los transcritos a matlab para confirmar que se adaptaron sin errores    
    if cfg.crossCheck
        % rehace lo normalizado desde lo crudo y lo compara con lo que guardo rtrack
        pt = parse_vec(getf(r, 't'), where);
        px = parse_vec(getf(r, 'x'), where);
        py = parse_vec(getf(r, 'y'), where);
        keep = ~miss;
        if numel(pt) ~= nnz(keep) || numel(px) ~= numel(pt) || numel(py) ~= numel(pt)
            error('import_rtrack_json_v1:crosscheck', ...
                  'Las muestras procesadas por Rtrack (%d) no coinciden con las crudas validas (%d) en %s.', ...
                  numel(pt), nnz(keep), where);
        end
        if ~isempty(pt)
            dx = max(abs(px - (rx(keep) - b(1)) / b(3)));
            dy = max(abs(py - (ry(keep) - b(2)) / b(3)));
            dt = max(abs(pt - rt(keep) / TL));
            maxDev = max(maxDev, [dx dy dt]);
            if dx > tolXY || dy > tolXY || dt > tolT
                error('import_rtrack_json_v1:crosscheck', ...
                      ['Los datos crudos no concuerdan con los procesados por Rtrack en %s ' ...
                       '(desv. x=%.2g, y=%.2g, t=%.2g). No se guarda nada.'], where, dx, dy, dt);
            end
        end
    end

% Armado del registro con formato estándar (el que aplicaré para las datasets)    
    rec = struct();
    rec.id            = sprintf(sch.id_format, cfg.datasetCode, strainCode, mouse, day, trial);
    rec.dataset       = cfg.datasetCode;
    rec.strain        = strainCode;
    rec.group         = group;
    rec.mouse         = mouse;
    rec.day           = day;
    rec.trial         = trial;
    rec.probe         = probe;
    rec.t             = rt(:);
    rec.x             = rx(:) * sc;
    rec.y             = ry(:) * sc;
    rec.arena         = struct('cx', b(1) * sc, 'cy', b(2) * sc, 'r', cfg.arenaDiameterCm / 2, 'goal_x', g(1) * sc, 'goal_y', g(2) * sc, 'goal_r', cfg.platformDiameterCm / 2);
    rec.origin_record = srcId;
    trials(i) = rec; %#ok<AGROW>

% Contadores de NaNs, archivos vacios y muestras fuera de la alberca   
    nSamplesTot  = nSamplesTot + numel(rt);
    nMissingTot  = nMissingTot + nnz(miss);
    nTrajMissing = nTrajMissing + double(any(miss));
    nOutside     = nOutside + nnz(hypot(rx(~miss) - b(1), ry(~miss) - b(2)) > b(3));
    goalRows(end+1, :) = [g day]; %#ok<AGROW>
    goalFiles{end+1} = arenaFile; %#ok<AGROW>
    if probe, probeRows(end+1, :) = [day trial]; end %#ok<AGROW>
end

% Si todo fue bien, esto imprime un resumen de lo que se hizo
notes = {};
notes{end+1} = sprintf('Coordenadas originales en unidades de Rtrack (arena de radio %s). Se convirtieron a cm multiplicando x e y por %s (arena de %g cm de diametro, segun el usuario); ejes con la orientacion de la fuente. Plataforma de %g cm (segun el usuario): arena.goal_r = %g cm (no se uso el radio de goal del JSON).', strtrim(sprintf('%g ', unique(round((cfg.arenaDiameterCm / 2) ./ scs * 1e6) / 1e6))), strtrim(sprintf('%.6g ', unique(scs))), cfg.arenaDiameterCm, cfg.platformDiameterCm, cfg.platformDiameterCm / 2);
notes{end+1} = 't en segundos desde el inicio de cada ensayo. Valores crudos (raw.t, raw.x, raw.y) sin interpolar, suavizar ni recortar; x e y solo cambiaron de escala (a cm).';
tl = unique(TLs);
notes{end+1} = sprintf('Duracion nominal de ensayo segun la fuente: %s s (no se guarda en cada archivo). La duracion registrada varia por ensayo (= t(end)).', ...
                       strtrim(sprintf('%g ', tl)));
notes{end+1} = sprintf('Muestras sin posicion en la fuente: %d de %d (en %d de %d trayectorias). Se guardan como NaN en x e y; t conserva su instante.', ...
                       nMissingTot, nSamplesTot, nTrajMissing, N);
notes{end+1} = sprintf('Muestras fuera del radio de la arena segun la fuente: %d (se conservan tal cual).', nOutside);
[ug, ~, gi] = unique(goalRows(:, 1:3), 'rows');
for k = 1:size(ug, 1)
    dd = unique(goalRows(gi == k, 4));
    ff = unique(goalFiles(gi == k));
    ff = ff(~cellfun(@isempty, ff));
    ffs = ''; if ~isempty(ff), ffs = [' (arena original: ' strjoin(ff, ', ') ')']; end
    notes{end+1} = sprintf('Plataforma en x=%.6g, y=%.6g, radio=%.6g: dia(s) %s%s.', ug(k, 1), ug(k, 2), ug(k, 3), ...
                           strtrim(sprintf('%d ', dd)), ffs); %#ok<AGROW>
end
if isempty(probeRows)
    notes{end+1} = 'Ensayos marcados como probe por la fuente: ninguno.';
else
    pr = unique(probeRows, 'rows');
    ps = '';
    for k = 1:size(pr, 1), ps = [ps sprintf('dia %d ensayo %d; ', pr(k, 1), pr(k, 2))]; end %#ok<AGROW>
    notes{end+1} = ['Ensayos marcados como probe por la fuente (campo probe = true): ' ps(1:end-2) '.'];
end
if cfg.crossCheck
    notes{end+1} = sprintf(['Verificacion cruzada con las coordenadas normalizadas que Rtrack guardo en el mismo JSON: OK ' ...
                            '(desviacion maxima x=%.2g, y=%.2g, t=%.2g, por el redondeo de la fuente).'], maxDev);
end

% Arma la estructura de las carpetas, como las guarda y a donde van
ds = struct();
ds.code             = cfg.datasetCode;
ds.name             = cfg.datasetName;
ds.source_rel       = sourceRel;
ds.importer         = importerName;
ds.strain_table     = cfg.strainTable;
ds.n_source_records = N;
ds.notes            = notes;

fprintf('\n');

% Llama la función "write_standars:dataset" la cual genera las carpetas y los archivos .mat con los datos crudos adaptados
res = write_standard_dataset(trials, ds, cfg.dataDir);

% archivo concatenado: todas las trayectorias del dataset en un solo .mat (DATA/All_RAW_BY_DATASET/<dataset>/); se escribe solo si lo anterior salio bien
resCat = write_concat_dataset_v1(trials, ds, cfg.dataDir);

% Imprime el resumen si todo se creo y guardó apropiadamente
fprintf('\n--- RESUMEN ---\n');
fprintf('Registros en el original: %d | convertidos y verificados: %d  (WT: %d, OTHER: %d)\n', N, res.n_trials, res.n_wt, res.n_other);
fprintf('Muestras totales: %d | sin posicion (NaN): %d | fuera del radio de la arena: %d\n', nSamplesTot, nMissingTot, nOutside);
fprintf('Trayectorias: %s\n', fullfile(cfg.dataDir, sch.dir_raw, ['DATA_' cfg.datasetName]));
fprintf('Todas juntas: %s\n', fullfile(cfg.dataDir, sch.dir_all));
fprintf('Concatenado : %s\n', resCat.file);
fprintf('Metadatos   : %s\n', fullfile(cfg.dataDir, sch.dir_meta, ['Metadatos_' cfg.datasetName]));
fprintf('=== listo ===\n\n');
end


%%% Funciones de apoyo, principalmente para convertir de texto a número o para asegurarse que matlab lo lea independientemente si es mayuscula, perro o gato

% matlab/octave a veces cambian raw.t por raw_t, por eso se normaliza el nombre
function v = getf(s, name)
key = norm_name(name);
fn = fieldnames(s);
for k = 1:numel(fn)
    if strcmp(norm_name(fn{k}), key)
        v = s.(fn{k});
        return
    end
end
error('import_rtrack_json_v1:missingField', 'Falta el campo "%s" en el JSON.', name);
end

function tf = hasf(s, name)
key = norm_name(name);
fn = fieldnames(s);
tf = false;
for k = 1:numel(fn)
    if strcmp(norm_name(fn{k}), key), tf = true; return; end
end
end

function s = norm_name(s)
s = lower(regexprep(s, '[^a-zA-Z0-9]', ''));
end

function s = to_text(v)
if ischar(v)
    s = v;
elseif isnumeric(v) && isscalar(v)
    s = num2str(v);
else
    error('import_rtrack_json_v1:type', 'Se esperaba un texto o un numero.');
end
end

function n = to_int(v, name, where)
if ischar(v), n = str2double(v); else, n = double(v); end
if ~(isscalar(n) && isfinite(n) && n == round(n))
    error('import_rtrack_json_v1:type', '"%s" no es un entero valido en %s.', name, where);
end
end

function b = to_bool(v, where)
if islogical(v)
    b = v;
elseif ischar(v) && strcmpi(v, 'TRUE')
    b = true;
elseif ischar(v) && strcmpi(v, 'FALSE')
    b = false;
else
    error('import_rtrack_json_v1:type', 'factor_Probe debe ser TRUE o FALSE en %s.', where);
end
end

function c = parse_circle(s, where)
parts = strsplit(strtrim(to_text(s)));
if numel(parts) ~= 4 || ~strcmp(parts{1}, 'circle')
    error('import_rtrack_json_v1:geometry', 'Geometria no soportada ("%s") en %s: solo "circle cx cy r".', to_text(s), where);
end
c = str2double(parts(2:4));
if any(isnan(c)) || c(3) <= 0
    error('import_rtrack_json_v1:geometry', 'Numeros invalidos en la geometria "%s" (%s).', to_text(s), where);
end
end

% casilla vacia = dato faltante
function v = parse_vec(s, where)
parts = strsplit(to_text(s), ',', 'CollapseDelimiters', false);
isEmptyTok = cellfun(@(c) isempty(strtrim(c)), parts);
v = str2double(parts(:));
v(isEmptyTok) = NaN;
bad = isnan(v) & ~isEmptyTok(:);
if any(bad)
    error('import_rtrack_json_v1:parse', 'Valor no numerico ("%s") en un vector de %s.', parts{find(bad, 1)}, where);
end
end
