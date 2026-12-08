function import_cyclinD2_mwm_xlsx_v2(inputDir, dataDir)
% v2: ademas de lo anterior, crea DATA/All_RAW_BY_DATASET/CyclinD2/CD_ALL_TRAJECTORIES.mat con TODAS las trayectorias del dataset concatenadas
%     (common/write_concat_dataset_v1; formato en el LEEME que se escribe junto al archivo). Lo demas es igual que en la version anterior.
% pasa los xlsx de EthoVision del dataset Cyclin D2 (EEG and Morris water maze) a un .mat para cada trayectoria (formato estandar)
% estructura esperada: <inputDir>/{WT|KO}/GK-XXXX/Day_N/Trial_M.xlsx (se busca de forma recursiva)
% t, x, y son los valores crudos (x e y ya estan en cm); un "-" es dato faltante y queda como NaN

% las rutas se deducen de donde esta este archivo (CODE/import)
here    = fileparts(mfilename('fullpath'));
rootDir = fileparts(fileparts(here));

% los nombres de las carpetas los define standard_schema (common/)
addpath(fullfile(fileparts(here), 'common'));
sch = standard_schema();

cfg.dataDir     = fullfile(rootDir, 'DATA');
% los xlsx originales se leen de DATA/ORIGINAL_RAW_DATA/CyclinD2/ (la carpeta que contiene Raw_MWM_Data)
cfg.inputDir    = fullfile(cfg.dataDir, sch.dir_original, 'CyclinD2');
cfg.datasetCode = 'CD';
cfg.datasetName = 'CyclinD2';

% nombre de la carpeta, codigo para el id, grupo (WT = hermanos Cyclin D2+/+ en C57BL/6J, KO = Cyclin D2-/-)
cfg.strainTable = { 'WT', 'B6',    'WT'; ...
                    'KO', 'CD2KO', 'OTHER' };

% alberca de 200 cm de diametro (articulo); se supone que el origen de X center, Y center es el centro
% la plataforma no la da el articulo: 10 cm de diametro segun el usuario (tabla de datasets, 27 nov 2026)
cfg.arenaDiameterCm    = 200;
cfg.arenaCenterCm      = [0 0];
cfg.platformDiameterCm = 10;
% columnas de EthoVision que marcan la zona de la plataforma (su nombre cambia entre versiones del export)
cfg.zonePrefix         = 'In zone 3';

% tiempo: 'Recording time' = desde que EthoVision empezo a seguir al raton, 'Trial time' = desde que se inicio el ensayo
cfg.timeColumn  = 'Recording time';

% minimo de muestras por trayectoria (si no, se excluye) y de muestras en la zona para estimar la plataforma
cfg.minSamples      = 2;
cfg.minZoneSamples  = 20;

if nargin >= 1 && ~isempty(inputDir), cfg.inputDir = inputDir; end
if nargin >= 2 && ~isempty(dataDir)
    cfg.dataDir = dataDir;
    % si no se indico la carpeta de xlsx, se busca dentro del DATA indicado
    if nargin < 1 || isempty(inputDir)
        cfg.inputDir = fullfile(cfg.dataDir, sch.dir_original, 'CyclinD2');
    end
end

importerName = 'import_cyclinD2_mwm_xlsx_v2 v2.0';

% prints para comprobar que encontro la carpeta y que cada parte se leyo bien
fprintf('\n=== %s ===\n', importerName);
fprintf('Entrada: %s\n', cfg.inputDir);
fprintf('DATA   : %s\n', cfg.dataDir);
if ~exist(cfg.inputDir, 'dir')
    error('import_cd2:nodir', 'No existe la carpeta de entrada:\n  %s\nRevisa cfg.inputDir.', cfg.inputDir);
end

% busca los xlsx y saca de la ruta cepa, raton, dia y ensayo (WT|KO / GK-XXXX / Day_N / Trial_M)
L = dir(fullfile(cfg.inputDir, '**', '*.xlsx'));
L = L(~[L.isdir]);
L = L(~strncmp({L.name}, '~$', 2));                  % archivos temporales de Excel
if isempty(L), error('import_cd2:nofiles', 'No hay archivos .xlsx en:\n  %s', cfg.inputDir); end
nF = numel(L);
info = struct('file', {}, 'rel', {}, 'folder', {}, 'animal', {}, 'mouse', {}, 'day', {}, 'trial', {});
skipped = {};
prefix = [cfg.inputDir filesep];
for f = 1:nF
    tk = regexp(L(f).folder, '[\\/](WT|KO)[\\/](GK-\d+)[\\/]Day_(\d+)$', 'tokens', 'once', 'ignorecase');
    tn = regexp(L(f).name, '^Trial_(\d+)\.xlsx$', 'tokens', 'once', 'ignorecase');
    if isempty(tk) || isempty(tn)
        skipped{end+1} = fullfile(L(f).folder, L(f).name); %#ok<AGROW>
        continue
    end
    q = struct();
    q.file   = fullfile(L(f).folder, L(f).name);
    if strncmp(q.file, prefix, numel(prefix)), q.rel = strrep(q.file(numel(prefix)+1:end), filesep, '/'); else, q.rel = q.file; end
    q.folder = upper(tk{1});
    q.animal = upper(tk{2});
    q.mouse  = str2double(regexprep(tk{2}, '\D', ''));
    q.day    = str2double(tk{3});
    q.trial  = str2double(tn{1});
    info(end+1) = q; %#ok<AGROW>
end
if ~isempty(skipped)
    warning('import_cd2:skipped', 'Se ignoran %d archivos .xlsx que no siguen WT|KO/GK-XXXX/Day_N/Trial_M.xlsx (ej.: %s).', numel(skipped), skipped{1});
end
N = numel(info);
if N == 0, error('import_cd2:nofiles', 'Ningun .xlsx sigue la estructura WT|KO/GK-XXXX/Day_N/Trial_M.xlsx.'); end
fprintf('Archivos de ensayo: %d\n', N);

% orden estable: grupo, raton, dia, ensayo
[~, ord] = sortrows([double(strcmp({info.folder}, 'KO')); [info.mouse]; [info.day]; [info.trial]]');
info = info(ord);

% un raton no puede estar en WT y en KO a la vez; no puede haber ensayos repetidos
mk = [[info.mouse]', [info.day]', [info.trial]'];
if size(unique(mk, 'rows'), 1) ~= N
    error('import_cd2:duplicate', 'Hay ensayos repetidos (mismo raton, dia y ensayo) en las carpetas.');
end
for m = unique([info.mouse])
    if numel(unique({info([info.mouse] == m).folder})) > 1
        error('import_cd2:duplicate', 'El raton %d aparece en WT y en KO.', m);
    end
end

% lee cada archivo (en memoria)
R = cell(N, 1); readErr = {};
for i = 1:N
    if mod(i, 20) == 1 || i == N, fprintf('  leyendo %d / %d ...\n', i, N); end
    try
        R{i} = read_trial(info(i).file, info(i).rel, cfg.timeColumn, cfg.zonePrefix);
    catch ME
        readErr{end+1} = ME.message; %#ok<AGROW>
    end
end
if ~isempty(readErr)
    nShow = min(10, numel(readErr));
    error('import_cd2:read', 'No se pudieron leer %d de %d archivos. Primeros %d errores:\n  %s\nNo se guarda nada.', ...
          numel(readErr), N, nShow, strjoin(readErr(1:nShow), sprintf('\n  ')));
end

% plataforma inferida de la zona de EthoVision, por configuracion (arena + deteccion, puede cambiar la calibracion)
% en cada configuracion se elige la columna de zona candidata que reune mas muestras
cfgKey = cellfun(@(r) [r.arenaSettings ' | deteccion ' r.detection], R, 'UniformOutput', false);
[us, ~, si] = unique(cfgKey);
nU = numel(us);
platXY = NaN(nU, 2); platHalf = NaN(nU, 1); platN = zeros(nU, 1); platTr = zeros(nU, 1);
platLabel = cell(nU, 1); platCand = cell(nU, 1); platPooled = false(nU, 1);
for g = 1:nU
    [platXY(g, :), platHalf(g), platN(g), platTr(g), platLabel{g}, platCand{g}] = estimate_platform(R(si' == g), cfg.minZoneSamples);
    if isnan(platXY(g, 1))                         % pocos datos: se usan todas las calibraciones de la misma configuracion de arena
        arenaOnly = cellfun(@(r) r.arenaSettings, R, 'UniformOutput', false);
        same = strcmp(arenaOnly, R{find(si' == g, 1)}.arenaSettings);
        [platXY(g, :), platHalf(g), platN(g), platTr(g), platLabel{g}, platCand{g}] = estimate_platform(R(same), cfg.minZoneSamples);
        platPooled(g) = true;
    end
    if isnan(platXY(g, 1))
        error('import_cd2:platform', ['No hay muestras suficientes (minimo %d) en las columnas de zona "%s..." para estimar la plataforma (configuracion "%s").\n' ...
                                       'Revisa cfg.zonePrefix.'], cfg.minZoneSamples, cfg.zonePrefix, us{g});
    end
end

% armado de las trayectorias en formato estandar (en memoria)
trials = struct('id', {}, 'dataset', {}, 'strain', {}, 'group', {}, 'mouse', {}, 'day', {}, 'trial', {}, ...
                'probe', {}, 't', {}, 'x', {}, 'y', {}, 'arena', {}, 'origin_record', {});
nOut = 0; nExcl = 0; exclText = {}; nSamplesTot = 0; nMissingTot = 0; nTrajMissing = 0;
nInside = 0; nXY = 0; maxRad = 0; dts = []; offs = []; nOffsetTrials = 0; nOffMismatch = 0; nDurMismatch = 0;
nAllMissing = 0; maxT = 0;
for i = 1:N
    q = info(i); r = R{i};
    where = sprintf('%s', q.rel);

    % identidad: lo que dice el archivo debe coincidir con la carpeta
    if ~strcmpi(r.id, q.animal) || r.day ~= q.day || r.trial ~= q.trial
        error('import_cd2:identity', ['Inconsistencia en %s: la carpeta dice %s dia %d ensayo %d, pero el encabezado dice %s dia %g ensayo %g.\n' ...
                                       'No se guarda nada.'], where, q.animal, q.day, q.trial, r.id, r.day, r.trial);
    end
    row = find(strcmp(cfg.strainTable(:, 1), q.folder), 1);
    if isempty(row)
        error('import_cd2:strain', 'Carpeta de cepa desconocida "%s" en %s.\nAgregala a cfg.strainTable indicando si es WT u OTHER.', q.folder, where);
    end
    strainCode = cfg.strainTable{row, 2}; group = cfg.strainTable{row, 3};

    n = numel(r.t);
    if n < cfg.minSamples
        nExcl = nExcl + 1;
        exclText{end+1} = sprintf('%s dia %d ensayo %d (%d muestras)', q.animal, q.day, q.trial, n); %#ok<AGROW>
        continue
    end
    if any(diff(r.t) <= 0) || r.t(1) < 0
        error('import_cd2:time', 'El tiempo no es estrictamente creciente en %s.', where);
    end
    if any(isnan(r.x) ~= isnan(r.y))
        error('import_cd2:missing', 'Hay muestras con solo una coordenada faltante en %s.', where);
    end
    miss = isnan(r.x);
    g = si(i);

    % armado del registro con formato estandar
    rec = struct();
    rec.id            = sprintf(sch.id_format, cfg.datasetCode, strainCode, q.mouse, q.day, q.trial);
    rec.dataset       = cfg.datasetCode;
    rec.strain        = strainCode;
    rec.group         = group;
    rec.mouse         = q.mouse;
    rec.day           = q.day;
    rec.trial         = q.trial;
    rec.probe         = false;
    rec.t             = r.t(:);
    rec.x             = r.x(:);
    rec.y             = r.y(:);
    rec.arena         = struct('cx', cfg.arenaCenterCm(1), 'cy', cfg.arenaCenterCm(2), 'r', cfg.arenaDiameterCm / 2, ...
                               'goal_x', platXY(g, 1), 'goal_y', platXY(g, 2), 'goal_r', cfg.platformDiameterCm / 2);
    rec.origin_record = sprintf('%s | %s | %s | inicio %s | Target %s | salida %s | grabacion empezo a los %.3f s del ensayo', ...
                                q.rel, r.trialName, r.arenaSettings, r.startTime, r.target, r.drop, r.recAfter);
    if ~isempty(r.comment), rec.origin_record = [rec.origin_record ' | comentario: ' r.comment]; end
    nOut = nOut + 1; trials(nOut) = rec; %#ok<AGROW>

    nSamplesTot  = nSamplesTot + n;
    nMissingTot  = nMissingTot + nnz(miss);
    nTrajMissing = nTrajMissing + double(any(miss));
    nAllMissing  = nAllMissing + double(all(miss));
    rr = hypot(r.x(~miss) - cfg.arenaCenterCm(1), r.y(~miss) - cfg.arenaCenterCm(2));
    nInside = nInside + nnz(rr <= cfg.arenaDiameterCm / 2); nXY = nXY + numel(rr);
    if ~isempty(rr), maxRad = max(maxRad, max(rr)); end
    dts = [dts; diff(r.t)]; %#ok<AGROW>
    maxT = max(maxT, r.t(end));
    off = r.trialTime(1) - r.recTime(1);
    offs(end+1) = off; %#ok<AGROW>
    if off > 0.5, nOffsetTrials = nOffsetTrials + 1; end
    if isfinite(r.recAfter) && abs(off - r.recAfter) > 0.1, nOffMismatch = nOffMismatch + 1; end
    if isfinite(r.duration) && r.trialTime(end) > r.duration + 0.1, nDurMismatch = nDurMismatch + 1; end
end
if nOut == 0, error('import_cd2:empty', 'No quedo ninguna trayectoria para escribir.'); end
fprintf('Trayectorias a escribir: %d (excluidas por tener < %d muestras: %d)\n', nOut, cfg.minSamples, nExcl);

% notas del dataset (salen de los datos)
folders = {info.folder};
nWTmice = numel(unique([info(strcmp(folders, 'WT')).mouse]));
nKOmice = numel(unique([info(strcmp(folders, 'KO')).mouse]));
days = unique([info.day]); maxTrial = max([info.trial]);
notes = {};
notes{end+1} = 'Fuente: "EEG and Morris water maze data for Cyclin D2 KO mice and wildtype mice" (Data Descriptor, Scientific Data), carpeta Raw_MWM_Data: un XLSX de EthoVision XT 7 por animal, dia y ensayo. Los datos de EEG/sueno del repositorio NO son trayectorias y no se importan.';
notes{end+1} = sprintf('Cepas segun la carpeta: WT = hermanos Cyclin D2+/+ (codigo B6, grupo WT; fondo C57BL/6J), %d ratones; KO = Cyclin D2-/- (codigo %s, grupo OTHER), %d ratones. Solo machos, de 9 a 12 semanas (segun el articulo). La etiqueta GK-XXXX se convirtio al numero XXXX (GK-0985 -> 985).', nWTmice, cfg.strainTable{2, 2}, nKOmice);
notes{end+1} = sprintf('Protocolo (segun el articulo): ensayos de hasta 120 s, 6 por dia durante 3 dias, soltados desde uno de 3 puntos de salida (cada dia uno distinto, fijo dentro del dia). Aqui: dias %s, ensayos 1 a %d por dia, tomados de los nombres de carpeta Day_N y Trial_M (verificados contra los campos Day y Trial del encabezado de cada archivo). No hay ensayos de sondeo: probe = false.', strtrim(sprintf('%d ', days)), maxTrial);
notes{end+1} = 'El punto de salida (Drop position), la meta (Target), el nombre de ensayo de EthoVision, la configuracion de arena y la hora de inicio se conservan en registro_en_original.';
notes{end+1} = sprintf('Coordenadas en cm, tal como vienen (X center, Y center): no se convirtieron. Muestreo de EthoVision: intervalo de %.3f a %.3f s (mediana %.3f s). Valores crudos, sin interpolar ni suavizar.', min(dts), max(dts), median(dts));
notes{end+1} = sprintf(['t = columna "%s" de EthoVision (segundos desde que empezo el seguimiento del raton; la primera muestra es t = 0). Ojo: la columna "Trial time" cuenta desde que se inicio el ensayo en el programa ' ...
                        'y en %d de %d ensayos empieza mas de 0.5 s despues de 0 (hasta %.1f s): ahi el raton ya estaba en el punto de salida cuando empezo la grabacion, asi que "%s" es el tiempo de nado. Duracion maxima registrada: %.1f s.'], ...
                        cfg.timeColumn, nOffsetTrials, nOut, max(offs), cfg.timeColumn, maxT);
notes{end+1} = sprintf('Verificaciones de coherencia con el encabezado: diferencia Trial time - Recording time distinta de "Recording after" en %d ensayos; Trial time final mayor que "Trial Duration" en %d ensayos.', nOffMismatch, nDurMismatch);
notes{end+1} = sprintf('Muestras sin posicion en la fuente ("-"): %d de %d (en %d de %d trayectorias; %d sin ninguna posicion). Se guardan como NaN en x e y; t conserva su instante.', nMissingTot, nSamplesTot, nTrajMissing, nOut, nAllMissing);
notes{end+1} = sprintf(['Alberca de %g cm de diametro (segun el articulo): arena.r = %g cm. El centro NO viene en los archivos: se supuso el origen de coordenadas (%g, %g) cm. ' ...
                        'Con ese centro el %.2f %% de las muestras queda dentro del radio de la alberca y la mas lejana esta a %.1f cm.'], ...
                        cfg.arenaDiameterCm, cfg.arenaDiameterCm / 2, cfg.arenaCenterCm(1), cfg.arenaCenterCm(2), 100 * nInside / nXY, maxRad);
notes{end+1} = sprintf('Plataforma: el articulo no da su tamano; se uso un diametro de %g cm segun el usuario (tabla de datasets del 27 nov 2026): arena.goal_r = %g cm.', cfg.platformDiameterCm, cfg.platformDiameterCm / 2);
for g = 1:numel(us)
    if platPooled(g), srcTxt = 'ensayos de la misma configuracion de arena (la calibracion tenia pocos datos)'; else, srcTxt = 'ensayos de esa calibracion'; end
    notes{end+1} = sprintf(['Posicion de la plataforma, configuracion "%s": (%.1f, %.1f) cm [ESTIMADA: centro de la caja que encierra las %d muestras de la zona "%s" de EthoVision, ' ...
                            'de %d ensayos (%s); radio aproximado de esa zona %.1f cm. Zonas candidatas: %s]. Se supone que esa zona es la plataforma; confirmar con Matlab_Strategy_Analyzer.m.'], ...
                            us{g}, platXY(g, 1), platXY(g, 2), platN(g), platLabel{g}, platTr(g), srcTxt, platHalf(g), platCand{g}); %#ok<AGROW>
end
if nExcl > 0
    notes{end+1} = sprintf('NO se convirtieron %d ensayos con menos de %d muestras: %s.', nExcl, cfg.minSamples, strjoin(exclText, '; '));
end
if ~isempty(skipped)
    notes{end+1} = sprintf('Se ignoraron %d archivos .xlsx que no siguen la estructura WT|KO/GK-XXXX/Day_N/Trial_M.xlsx.', numel(skipped));
end

% write_standard_dataset crea las carpetas y los .mat, los verifica y escribe metadatos e indices
ds = struct();
ds.code             = cfg.datasetCode;
ds.name             = cfg.datasetName;
ds.source_rel       = [sch.dir_original '/' cfg.datasetName '/**/Trial_*.xlsx'];   % ruta relativa a DATA
ds.importer         = importerName;
ds.strain_table     = cfg.strainTable;
ds.n_source_records = N;
ds.notes            = notes;

fprintf('\n');
res = write_standard_dataset(trials, ds, cfg.dataDir);

% archivo concatenado: todas las trayectorias del dataset en un solo .mat (DATA/All_RAW_BY_DATASET/<dataset>/); se escribe solo si lo anterior salio bien
resCat = write_concat_dataset_v1(trials, ds, cfg.dataDir);

% resumen
fprintf('\n--- RESUMEN ---\n');
fprintf('Ensayos en los originales: %d | convertidos y verificados: %d  (WT: %d, OTHER: %d) | excluidos: %d\n', N, res.n_trials, res.n_wt, res.n_other, nExcl);
fprintf('Muestras totales: %d | sin posicion (NaN): %d | dentro del radio de la alberca: %.2f %%\n', nSamplesTot, nMissingTot, 100 * nInside / nXY);
fprintf('Trayectorias: %s\n', fullfile(cfg.dataDir, sch.dir_raw, ['DATA_' cfg.datasetName]));
fprintf('Todas juntas: %s\n', fullfile(cfg.dataDir, sch.dir_all));
fprintf('Concatenado : %s\n', resCat.file);
fprintf('Metadatos   : %s\n', fullfile(cfg.dataDir, sch.dir_meta, ['Metadatos_' cfg.datasetName]));
fprintf('=== listo ===\n\n');
end

% funciones de apoyo

% lee un xlsx de EthoVision (hay dos variantes de encabezado: la linea de nombres de columna es la que empieza
% con "Trial time" y los datos empiezan justo despues del encabezado)
function r = read_trial(file, rel, timeCol, zonePrefix)
first = readcell(file, 'Range', 'A1:B1');
nH = NaN;
if size(first, 2) >= 2 && ischar(first{1, 1}) && ~isempty(strfind(lower(first{1, 1}), 'header lines'))
    nH = to_number(first{1, 2});
end
if ~isfinite(nH) || nH < 3 || nH > 200
    error('import_cd2:format', '%s: la celda A1 no dice "Header Lines:" / "Number of header lines:" con un numero (no parece una exportacion de EthoVision).', rel);
end
H = readcell(file, 'Range', sprintf('A1:AD%d', nH));
if size(H, 1) < nH, error('import_cd2:format', '%s: el encabezado es mas corto de lo indicado (%d lineas).', rel, nH); end

% linea de nombres de columna y pares nombre/valor
nameRow = NaN;
for k = 1:nH
    if ischar(H{k, 1}) && strcmp(norm_name(H{k, 1}), 'trialtime'), nameRow = k; break; end
end
if isnan(nameRow), error('import_cd2:format', '%s: no se encuentra la linea de nombres de columna ("Trial time") dentro del encabezado.', rel); end
keys = cell(nH, 1); vals = cell(nH, 1);
for k = 2:nameRow-1
    if ischar(H{k, 1}), keys{k} = norm_name(H{k, 1}); vals{k} = H{k, 2}; else, keys{k} = ''; end
end
r.id           = to_text(kv(keys, vals, 'id', rel));
r.day          = to_number(kv(keys, vals, 'day', rel));
r.trial        = to_number(kv(keys, vals, 'trial', rel));
r.target       = to_text(kv_opt(keys, vals, 'target'));
r.drop         = to_text(kv_opt(keys, vals, 'dropposition'));
r.trialName    = to_text(kv_opt(keys, vals, 'trialname'));
r.arenaSettings = to_text(kv_opt(keys, vals, 'arenasettings'));
r.detection    = to_text(kv_opt(keys, vals, 'detectionsettings'));
r.startTime    = to_text(kv_opt(keys, vals, 'starttime'));
r.comment      = to_text(kv_opt(keys, vals, 'comment'));
r.recAfter     = parse_hms(kv_opt(keys, vals, 'recordingafter'));
r.duration     = parse_hms(kv_opt(keys, vals, 'trialduration'));

names = cell(1, size(H, 2)); raw = cell(1, size(H, 2));
for c = 1:size(H, 2)
    if ischar(H{nameRow, c}), names{c} = norm_name(H{nameRow, c}); raw{c} = H{nameRow, c}; else, names{c} = ''; raw{c} = ''; end
end
cTT = colidx(names, 'Trial time', rel); cRT = colidx(names, 'Recording time', rel);
cT  = colidx(names, timeCol, rel);
cX = colidx(names, 'X center', rel);    cY = colidx(names, 'Y center', rel);
zc = find(strncmp(names, norm_name(zonePrefix), numel(norm_name(zonePrefix))) & ~cellfun(@isempty, names));
% evita confundir In zone 3 con In zone 30
keep = false(size(zc));
for q = 1:numel(zc)
    rest = raw{zc(q)}(min(numel(zonePrefix) + 1, numel(raw{zc(q)}) + 1):end);
    keep(q) = isempty(strtrim(rest)) || rest(1) == '(' || (numel(rest) > 0 && strtrim(rest(1)) == '(');
end
zc = zc(keep);

% muestras (el "-" pasa a NaN)
M = readmatrix(file, 'Range', sprintf('A%d', nH + 1), 'OutputType', 'double');
if size(M, 2) < max([cTT cRT cT cX cY]), error('import_cd2:format', '%s: la tabla de datos tiene menos columnas que el encabezado.', rel); end
M = M(~all(isnan(M), 2), :);                         % quita filas totalmente vacias
if isempty(M), error('import_cd2:format', '%s: no hay muestras despues del encabezado.', rel); end
if any(isnan(M(:, cRT))) || any(isnan(M(:, cTT)))
    error('import_cd2:time', '%s: hay muestras sin tiempo.', rel);
end
r.trialTime = M(:, cTT); r.recTime = M(:, cRT);
r.t = M(:, cT);          % columna elegida en cfg.timeColumn
r.x = M(:, cX); r.y = M(:, cY);
zc = zc(zc <= size(M, 2));
r.zoneLabels = raw(zc);
r.zones = M(:, zc); r.zones(isnan(r.zones)) = 0;
end

function c = colidx(names, nm, rel)
c = find(strcmp(names, norm_name(nm)), 1);
if isempty(c), error('import_cd2:format', '%s: falta la columna "%s".', rel, nm); end
end

function v = kv(keys, vals, name, rel)
i = find(strcmp(keys, name), 1);
if isempty(i), error('import_cd2:format', '%s: falta el campo "%s" en el encabezado.', rel, name); end
v = vals{i};
end

function v = kv_opt(keys, vals, name)
i = find(strcmp(keys, name), 1);
if isempty(i), v = ''; else, v = vals{i}; end
end

function s = norm_name(s)
s = lower(regexprep(s, '[^a-zA-Z0-9]', ''));
end

function s = to_text(v)
if ischar(v), s = strtrim(v);
elseif isstring(v) && isscalar(v), s = char(strtrim(v));
elseif isnumeric(v) && isscalar(v), s = num2str(v);
elseif isdatetime(v) && isscalar(v), s = char(v);
else, s = ''; end
end

function n = to_number(v)
if isnumeric(v) && isscalar(v), n = double(v);
elseif ischar(v), n = str2double(v);
else, n = NaN; end
end

% pasa "+ 0:01:04.7" a segundos (NaN si no se entiende)
function s = parse_hms(v)
s = NaN;
if ~ischar(v), return; end
tk = regexp(v, '(\d+):(\d+):(\d+(?:\.\d+)?)', 'tokens', 'once');
if ~isempty(tk), s = 3600 * str2double(tk{1}) + 60 * str2double(tk{2}) + str2double(tk{3}); end
end

% elige la columna de zona con mas muestras; devuelve el centro de la caja que las encierra,
% su radio aproximado y cuantas muestras y ensayos son
function [xy, half, nS, nTr, label, cand] = estimate_platform(Rsub, minSamples)
xy = [NaN NaN]; half = NaN; nS = 0; nTr = 0; label = ''; cand = '';
labs = {};
for i = 1:numel(Rsub), labs = [labs, Rsub{i}.zoneLabels]; end %#ok<AGROW>
labs = unique(labs);
best = 0; info = cell(1, numel(labs));
for l = 1:numel(labs)
    px = []; py = []; ntr = 0;
    for i = 1:numel(Rsub)
        j = find(strcmp(Rsub{i}.zoneLabels, labs{l}), 1);
        if isempty(j), continue; end
        z = Rsub{i}.zones(:, j) > 0 & isfinite(Rsub{i}.x) & isfinite(Rsub{i}.y);
        if any(z), ntr = ntr + 1; px = [px; Rsub{i}.x(z)]; py = [py; Rsub{i}.y(z)]; end %#ok<AGROW>
    end
    info{l} = sprintf('"%s": %d muestras en %d ensayos', labs{l}, numel(px), ntr);
    if numel(px) >= minSamples && numel(px) > best
        best = numel(px);
        xy = [(min(px) + max(px)) / 2, (min(py) + max(py)) / 2];
        half = ((max(px) - min(px)) + (max(py) - min(py))) / 4;
        nS = numel(px); nTr = ntr; label = labs{l};
    end
end
cand = strjoin(info, '; ');
end
