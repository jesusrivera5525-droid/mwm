function import_pathfinder_csv_v3(inputDir, dataDir)
% v3: ademas de lo anterior, crea DATA/All_RAW_BY_DATASET/Pathfinder/PF_ALL_TRAJECTORIES.mat con TODAS las trayectorias del dataset concatenadas
%     (common/write_concat_dataset_v1; formato en el LEEME que se escribe junto al archivo). Lo demas es igual que en la version anterior.
%     Ademas se corrige el texto de v2: la corrida real reordeno 0 de 1890 ensayos, asi que el CSV ya venia en orden cronologico; el orden por hora
%     se conserva por robustez, pero NO explica los 28 ensayos con numero distinto al original (causa aun sin confirmar).
% convierte los csv de pathfinder (por ensayo van 3 columnas: x, y, t)
%
% v2: el NUMERO DE ENSAYO dentro del dia se asigna por la HORA del encabezado de cada ensayo (cronologico) y ya no por su
%     posicion en el CSV. Motivo supuesto (NO confirmado): 28 ensayos con numero distinto al del dataset original; la corrida real
%     reordeno 0 de 1890, asi que no era por el orden del CSV. Todo lo demas (dias, raton, plataforma, escritura) es igual que antes.

here    = fileparts(mfilename('fullpath'));
rootDir = fileparts(fileparts(here));

% los nombres de las carpetas los define standard_schema (common/)
addpath(fullfile(fileparts(here), 'common'));
sch = standard_schema();

cfg.dataDir     = fullfile(rootDir, 'DATA');
% los csv originales se leen de DATA/ORIGINAL_RAW_DATA/Pathfinder/
cfg.inputDir    = fullfile(cfg.dataDir, sch.dir_original, 'Pathfinder');
cfg.datasetCode = 'PF';
cfg.datasetName = 'Pathfinder';

% los csv no dicen la cepa, todos B6 según el artículo
cfg.strainCode  = 'B6';
cfg.strainGroup = 'WT';

% para definir un nuevo nombre ya que los originales usaban guiones
cfg.mouseFactor = 10;

% Define cuales días fueron prueba y las fases de los otros días
cfg.probeDays   = [9 14];
cfg.phaseDays   = {1:10, 11:14, 15};

cfg.arenaDiameterCm   = 100;
cfg.platformDiameterCm = 9;

% estimado del centro de la alberca
cfg.arenaCenterCm     = [53.80 54.00];

% ensayos con al menos 1 dato y el tiempo máximo es 58 segundos
cfg.minSamples        = 1;
cfg.platformMaxSec    = 58;

% seteado para que se diriga directo a donde están los cvs y lea todos
if nargin >= 1 && ~isempty(inputDir), cfg.inputDir = inputDir; end
if nargin >= 2 && ~isempty(dataDir)
    cfg.dataDir = dataDir;
    % si no se indico la carpeta de csv, se busca dentro del DATA indicado
    if nargin < 1 || isempty(inputDir)
        cfg.inputDir = fullfile(cfg.dataDir, sch.dir_original, 'Pathfinder');
    end
end

importerName = 'import_pathfinder_csv_v3 v3.0';

% ya vienen en cm
scale = 1;

%Prints dummy para comprobar que si encontró los .cvs y que cada parte se leyó correctamente
fprintf('\n=== %s ===\n', importerName);
fprintf('Entrada: %s\n', cfg.inputDir);
fprintf('DATA   : %s\n', cfg.dataDir);
if ~exist(cfg.inputDir, 'dir')
    error('import_pathfinder_csv_v3:nodir', 'No existe la carpeta de entrada:\n  %s\nRevisa cfg.inputDir.', cfg.inputDir);
end
L = dir(fullfile(cfg.inputDir, '*.csv'));
if isempty(L)
    error('import_pathfinder_csv_v3:nofiles', 'No hay archivos .csv en:\n  %s', cfg.inputDir);
end
[~, ord] = sort({L.name}); L = L(ord);
fprintf('Archivos .csv: %d\n', numel(L));

T = struct('file', {}, 'animalLabel', {}, 'rawLabel', {}, 'star', {}, 'fixed', {}, 'cage', {}, 'animal', {}, ...
           'date', {}, 'time', {}, 'dn', {}, 't', {}, 'x', {}, 'y', {});
for f = 1:numel(L)
    fprintf('  leyendo %s ...\n', L(f).name);
    A = read_csv_trials(fullfile(cfg.inputDir, L(f).name), L(f).name);
    if f == 1, T = A; else, T = [T, A]; end %#ok<AGROW>
end
nTotal = numel(T);
fprintf('Ensayos leidos en total: %d\n', nTotal);

% separar los animales por su etiqueta
labs = {T.animalLabel};
animalList = {};
for k = 1:nTotal
    if k == 1 || ~strcmp(labs{k}, labs{k-1})
        if any(strcmp(animalList, labs{k}))
            error('import_pathfinder_csv_v3:order', ...
                  'El animal %s aparece en dos bloques separados (ensayo %d). No se puede separar sin ambiguedad.', labs{k}, k);
        end
        animalList{end+1} = labs{k}; %#ok<AGROW>
    end
end
% dia = cambio de fecha (en el orden del archivo); ensayo = orden por la hora del encabezado dentro del dia
tf = NaN(1, nTotal);
for k = 1:nTotal, tf(k) = time_frac(T(k).time, T(k).file, T(k).animalLabel); end
dayOf = zeros(1, nTotal); trialOf = zeros(1, nTotal); filePos = zeros(1, nTotal);
nTies = 0;
for a = 1:numel(animalList)
    idx = find(strcmp(labs, animalList{a}));
    if any(diff(idx) ~= 1), error('import_pathfinder_csv_v3:order', 'Ensayos de %s no son consecutivos.', animalList{a}); end

    % dia = cambio de fecha
    day = 0; lastDate = ''; lastDn = -Inf;
    for q = idx
        if ~strcmp(T(q).date, lastDate)
            if T(q).dn < lastDn
                error('import_pathfinder_csv_v3:date', 'Las fechas de %s retroceden (%s despues de %s).', animalList{a}, T(q).date, lastDate);
            end
            day = day + 1; lastDate = T(q).date; lastDn = T(q).dn;
        end
        dayOf(q) = day;
    end

    % ensayo = orden por hora dentro de cada dia (sort es estable: si dos horas empatan, manda la posicion en el archivo)
    for dd = 1:day
        qs = idx(dayOf(idx) == dd);
        filePos(qs) = 1:numel(qs);
        [ts, ord] = sort(tf(qs));
        nTies = nTies + nnz(diff(ts) == 0);
        trialOf(qs(ord)) = 1:numel(qs);
    end
end
nReord = nnz(trialOf ~= filePos);
for pd = cfg.probeDays
    cnt = zeros(1, numel(animalList));
    for a = 1:numel(animalList), cnt(a) = nnz(strcmp(labs, animalList{a}) & dayOf == pd); end
    if any(cnt ~= 1)
        warning('import_pathfinder_csv_v3:probe', 'El dia %d no tiene exactamente 1 ensayo en todos los animales.', pd);
    end
end
fprintf('Animales: %d\n', numel(animalList));
fprintf('Ensayos cuyo numero (orden por hora) difiere de su posicion en el CSV: %d de %d (empates de hora: %d)\n', nReord, nTotal, nTies);

% la plataforma no viene en los csv: mediana de donde terminan los ensayos
% que la encontraron para estimar donde está colocada
platCm = zeros(numel(cfg.phaseDays), 2); platN = zeros(numel(cfg.phaseDays), 1); platNear = zeros(numel(cfg.phaseDays), 1);
for p = 1:numel(cfg.phaseDays)
    fx = []; fy = [];
    for k = 1:nTotal
        if ismember(dayOf(k), cfg.phaseDays{p}) && ~ismember(dayOf(k), cfg.probeDays) ...
           && numel(T(k).t) >= 5 && T(k).t(end) < cfg.platformMaxSec && isfinite(T(k).x(end)) && isfinite(T(k).y(end))
            fx(end+1) = T(k).x(end); fy(end+1) = T(k).y(end); %#ok<AGROW>
        end
    end
    if numel(fx) < 20
        error('import_pathfinder_csv_v3:platform', 'No hay suficientes ensayos para estimar la plataforma de la fase %d.', p);
    end
    platCm(p, :) = [median(fx) median(fy)]; platN(p) = numel(fx);
    platNear(p) = 100 * mean(hypot(fx - platCm(p, 1), fy - platCm(p, 2)) <= 10);
end
% define la fase del experimento
phaseOfDay = zeros(1, 40);
for p = 1:numel(cfg.phaseDays), phaseOfDay(cfg.phaseDays{p}) = p; end

% contador de los trials
nExcl = 0; exclText = {}; nStar = 0; nProbe = 0; nanIds = {};
trials = struct('id', {}, 'dataset', {}, 'strain', {}, 'group', {}, 'mouse', {}, 'day', {}, 'trial', {}, 'probe', {}, ...
                't', {}, 'x', {}, 'y', {}, 'arena', {}, 'origin_record', {}, 'star', {}, 'nanmark', {});
nOut = 0; dts = []; nIn = 0; nAllS = 0;

%%% Bucle de conversión por ensayo
for k = 1:nTotal
    tr = T(k);
    % raton = caja*10 + animal
    mouse = tr.cage * cfg.mouseFactor + tr.animal;
    if tr.animal < 1 || tr.animal >= cfg.mouseFactor
        error('import_pathfinder_csv_v3:animal', 'Numero de animal fuera de rango (%d) en %s.', tr.animal, tr.rawLabel);
    end
    if numel(tr.t) < cfg.minSamples
        nExcl = nExcl + 1;
        exclText{end+1} = sprintf('%s dia %d ensayo %d (%d muestra)', tr.animalLabel, dayOf(k), trialOf(k), numel(tr.t)); %#ok<AGROW>
        continue
    end
    if any(diff(tr.t) <= 0) || tr.t(1) < 0
        error('import_pathfinder_csv_v3:time', 'El tiempo no es estrictamente creciente en %s dia %d ensayo %d.', tr.animalLabel, dayOf(k), trialOf(k));
    end
    p = phaseOfDay(dayOf(k));
    if p == 0, error('import_pathfinder_csv_v3:phase', 'El dia %d no pertenece a ninguna fase de plataforma (cfg.phaseDays).', dayOf(k)); end
   
    % Construye el registro con el formato estándar para raw data adaptada
    rec = struct();
    rec.id            = sprintf(sch.id_format, cfg.datasetCode, cfg.strainCode, mouse, dayOf(k), trialOf(k));
    rec.dataset       = cfg.datasetCode;
    rec.strain        = cfg.strainCode;
    rec.group         = cfg.strainGroup;
    rec.mouse         = mouse;
    rec.day           = dayOf(k);
    rec.trial         = trialOf(k);
    rec.probe         = ismember(dayOf(k), cfg.probeDays);
    rec.t             = tr.t(:);
    rec.x             = tr.x(:) * scale;
    rec.y             = tr.y(:) * scale;
    rec.arena         = struct('cx', cfg.arenaCenterCm(1) * scale, 'cy', cfg.arenaCenterCm(2) * scale, ...
                               'r', cfg.arenaDiameterCm / 2, ...
                               'goal_x', platCm(p, 1) * scale, 'goal_y', platCm(p, 2) * scale, ...
                               'goal_r', (cfg.platformDiameterCm / 2) * scale);
    rec.origin_record = sprintf('%s: %s | %s %s | posicion %d del dia en el CSV', tr.file, tr.rawLabel, tr.date, tr.time, filePos(k));
    rec.star          = tr.star;
    rec.nanmark       = any(~isfinite(tr.x) | ~isfinite(tr.y));
    nOut = nOut + 1; trials(nOut) = rec; %#ok<AGROW>
    okp = isfinite(tr.x) & isfinite(tr.y);
    nIn = nIn + nnz(hypot(tr.x(okp) - cfg.arenaCenterCm(1), tr.y(okp) - cfg.arenaCenterCm(2)) <= cfg.arenaDiameterCm / 2);
    nAllS = nAllS + nnz(okp);
    if rec.nanmark, nanIds{end+1} = rec.id; end %#ok<AGROW>
    nStar = nStar + double(tr.star); nProbe = nProbe + double(rec.probe);
    dts = [dts; diff(tr.t)]; %#ok<AGROW>
end
fprintf('Trayectorias a escribir: %d (excluidas por tener < %d muestras: %d)\n', nOut, cfg.minSamples, nExcl);

cages = unique([T.cage]);
cs = sprintf('%d, ', cages); cs = cs(1:end-2);
nFixed = nnz([T.fixed]);

% Resumen si todas las trayectorias se leyeron bien y sin problemas
notes = {};
notes{end+1} = 'Los archivos NO indican la cepa: todos los animales se asignaron a C57BL/6 (codigo B6, grupo WT) por indicacion del usuario.';
notes{end+1} = sprintf('%d animales (cajas %s) en %d archivos .csv; el archivo con varios animales se separo por la etiqueta caja-animal.', numel(animalList), cs, numel(L));
notes{end+1} = sprintf('Etiqueta original caja-animal (p. ej. 30-2). En el ID el raton es caja*10 + animal: 302 = caja 30, animal 2. (El * no puede ir en nombres de archivo de Windows.)');
if nFixed > 0
    notes{end+1} = sprintf('%d ensayos tenian la etiqueta alterada por Excel como fecha (p. ej. 21-Jan = 21-1, 21-Feb = 21-2, 21-Mar = 21-3, 21-Apr = 21-4); se corrigieron. La etiqueta tal como estaba se conserva en registro_en_original.', nFixed);
end
notes{end+1} = sprintf('Dia = orden de las fechas de cada animal (la fecha mas antigua es el dia 1); ensayo = orden por la HORA del encabezado dentro del dia (%d de %d ensayos cambiaron de numero respecto a su posicion en el archivo, 0 = el CSV ya estaba en orden cronologico; %d empates de hora se resolvieron por posicion). La posicion en el CSV queda en registro_en_original.', nReord, nTotal, nTies);
notes{end+1} = sprintf('%d ensayos llevan un asterisco pegado a la etiqueta del animal en el original. Se conserva en la columna registro_en_original y como * junto al ID en INDICE_%s.txt. Su significado NO esta confirmado: no se interpreto como probe y sus datos no se modificaron.', nStar, cfg.datasetName);
pd = sprintf('%d, ', cfg.probeDays); pd = pd(1:end-2);
notes{end+1} = sprintf('Dias de sondeo (indicados por el usuario): %s. Un ensayo de 60 s por animal; probe = true y "(sondeo)" junto al ID en el INDICE.', pd);
notes{end+1} = 'Coordenadas en cm, tal como vienen en los CSV (segun el usuario): no se convirtieron. t en segundos, sin modificar.';
notes{end+1} = sprintf('Alberca de %g cm de diametro y plataforma de %g cm (segun el usuario): arena r = %g cm y goal_r = %g cm.', ...
                       cfg.arenaDiameterCm, cfg.platformDiameterCm, cfg.arenaDiameterCm / 2, cfg.platformDiameterCm / 2);
notes{end+1} = sprintf('El centro de la alberca NO viene en los archivos: se estimo en (%.2f, %.2f) cm a partir de las trayectorias (circulo de radio %g cm que contiene la mayoria de las muestras; incertidumbre del orden de 1 cm). Con ese centro, el %.1f %% de las muestras queda dentro del radio de la alberca.', cfg.arenaCenterCm(1), cfg.arenaCenterCm(2), cfg.arenaDiameterCm / 2, 100 * nIn / nAllS);
for p = 1:numel(cfg.phaseDays)
    dd = cfg.phaseDays{p};
    if numel(dd) == 1, dtxt = sprintf('dia %d', dd); else, dtxt = sprintf('dias %d a %d', min(dd), max(dd)); end
    notes{end+1} = sprintf('Plataforma, %s: (%.1f, %.1f) cm [estimada: mediana de las posiciones finales de %d ensayos que terminan antes de %g s; el %.0f %% de ellas queda a menos de 10 cm de esta estimacion].', ...
                           dtxt, platCm(p, 1), platCm(p, 2), platN(p), cfg.platformMaxSec, platNear(p)); %#ok<AGROW>
end
notes{end+1} = 'En los sondeos la plataforma no estaba; arena.goal_* guarda la posicion de la fase a la que pertenece ese dia (dia 9: fase 1; dia 14: fase 2), apoyado en el tiempo que los animales pasan cerca de esa posicion.';
if nExcl > 0
    notes{end+1} = sprintf('NO se convirtieron %d ensayos con menos de %d muestras: %s.', nExcl, cfg.minSamples, strjoin(exclText, '; '));
end
if ~isempty(nanIds)
    notes{end+1} = sprintf('%d ensayos traen una sola muestra y su posicion es NaN (x e y): %s. Se guardan tal cual (1 muestra con NaN) y llevan (NaN) junto al ID en el INDICE.', numel(nanIds), strjoin(nanIds, ', '));
end
notes{end+1} = sprintf('Muestreo irregular: intervalo entre muestras de %.2f a %.2f s (mediana %.2f s). Valores crudos, sin interpolar ni suavizar.', min(dts), max(dts), median(dts));


% Arma la estructura donde irán los datos
ds = struct();
ds.code             = cfg.datasetCode;
ds.name             = cfg.datasetName;
ds.source_rel       = [sch.dir_original '/' cfg.datasetName '/*.csv'];   % ruta relativa a DATA
ds.importer         = importerName;
ds.strain_table     = {'no indicada en los archivos', cfg.strainCode, cfg.strainGroup};
ds.n_source_records = nTotal;
ds.notes            = notes;

fprintf('\n');

% toma todo lo anterior y los escribe
res = write_standard_dataset(trials, ds, cfg.dataDir);

% archivo concatenado: todas las trayectorias del dataset en un solo .mat (DATA/All_RAW_BY_DATASET/<dataset>/); se escribe solo si lo anterior salio bien
resCat = write_concat_dataset_v1(trials, ds, cfg.dataDir);

% crea el indice
annotate_index(cfg, trials);

% resumen final
fprintf('\n--- RESUMEN ---\n');
fprintf('Ensayos en los originales: %d | convertidos y verificados: %d  (WT: %d, OTHER: %d) | excluidos: %d\n', nTotal, res.n_trials, res.n_wt, res.n_other, nExcl);
fprintf('Con asterisco en el original: %d | de sondeo (dias %s): %d\n', nStar, pd, nProbe);
fprintf('Ensayos con posicion NaN (marcados (NaN) en el indice): %d | coordenadas en cm, sin conversion\n', numel(nanIds));
fprintf('Trayectorias: %s\n', fullfile(cfg.dataDir, sch.dir_raw, ['DATA_' cfg.datasetName]));
fprintf('Todas juntas: %s\n', fullfile(cfg.dataDir, sch.dir_all));
fprintf('Concatenado : %s\n', resCat.file);
fprintf('Metadatos   : %s\n', fullfile(cfg.dataDir, sch.dir_meta, ['Metadatos_' cfg.datasetName]));
fprintf('=== listo ===\n\n');
end


%%% Funciones auxiliares

function A = read_csv_trials(file, fname)
txt = fileread(file);
txt = strrep(txt, char(13), '');
if numel(txt) >= 3 && double(txt(1)) == 239 && double(txt(2)) == 187 && double(txt(3)) == 191, txt = txt(4:end); end
lines = strsplit(txt, char(10), 'CollapseDelimiters', false);
while ~isempty(lines) && isempty(strtrim(lines{end})), lines(end) = []; end
if numel(lines) < 3, error('import_pathfinder_csv_v3:format', '%s: el archivo tiene menos de 3 lineas.', fname); end
header = strsplit(lines{1}, ',', 'CollapseDelimiters', false);
subh   = strsplit(lines{2}, ',', 'CollapseDelimiters', false);
nRows = numel(lines) - 2;
nCol = max([numel(header), numel(subh)]);
rowTok = cell(nRows, 1);
for r = 1:nRows
    rowTok{r} = strsplit(lines{r + 2}, ',', 'CollapseDelimiters', false);
    nCol = max(nCol, numel(rowTok{r}));
end
header(end+1:nCol) = {''}; subh(end+1:nCol) = {''};
Mnum = NaN(nRows, nCol); Mfull = false(nRows, nCol);
for r = 1:nRows
    tk = rowTok{r};
    nz = find(~cellfun(@isempty, tk));
    if isempty(nz), continue; end
    v = str2double(tk(nz));
    bad = isnan(v) & ~strcmpi(strtrim(tk(nz)), 'nan');
    if any(bad)
        error('import_pathfinder_csv_v3:parse', '%s: valor no numerico ("%s") en la linea %d.', fname, tk{nz(find(bad, 1))}, r + 2);
    end
    Mfull(r, nz) = true; Mnum(r, nz) = v;
end
nTri = floor(nCol / 3);
if any(~cellfun(@isempty, header(nTri*3+1:end))) || any(~cellfun(@isempty, subh(nTri*3+1:end))) || any(any(Mfull(:, nTri*3+1:end)))
    error('import_pathfinder_csv_v3:format', '%s: hay contenido fuera de los bloques de 3 columnas.', fname);
end
A = struct('file', {}, 'animalLabel', {}, 'rawLabel', {}, 'star', {}, 'fixed', {}, 'cage', {}, 'animal', {}, ...
           'date', {}, 'time', {}, 'dn', {}, 't', {}, 'x', {}, 'y', {});
[~, base] = fileparts(fname);
n = 0;
for k = 1:nTri
    c = (k - 1) * 3 + 1;
    lab = strtrim(header{c}); dat = strtrim(header{c+1}); tim = strtrim(header{c+2});
    if isempty(lab) && isempty(dat) && isempty(tim)
        if any(any(Mfull(:, c:c+2))), error('import_pathfinder_csv_v3:format', '%s: datos sin encabezado en las columnas %d-%d.', fname, c, c+2); end
        continue
    end
    if isempty(lab) || isempty(dat), error('import_pathfinder_csv_v3:format', '%s: encabezado incompleto en la columna %d.', fname, c); end
    if ~(strcmpi(strtrim(subh{c}), 'x') && strcmpi(strtrim(subh{c+1}), 'y') && strcmpi(strtrim(subh{c+2}), 't'))
        error('import_pathfinder_csv_v3:format', '%s: la segunda fila no dice x, y, t en la columna %d.', fname, c);
    end
    idx = find(Mfull(:, c+2));
    if isempty(idx) || idx(1) ~= 1 || any(diff(idx) ~= 1)
        error('import_pathfinder_csv_v3:format', '%s: la columna de tiempo del ensayo %d no es continua desde la primera fila.', fname, k);
    end
    if nnz(Mfull(:, c)) ~= numel(idx) || nnz(Mfull(:, c+1)) ~= numel(idx)
        error('import_pathfinder_csv_v3:format', '%s: x, y y t no tienen el mismo numero de filas en el ensayo %d.', fname, k);
    end
    x = Mnum(idx, c); y = Mnum(idx, c+1); t = Mnum(idx, c+2);
    if any(isnan(t)), error('import_pathfinder_csv_v3:format', '%s: el tiempo tiene NaN en el ensayo %d.', fname, k); end
    if any(isnan(x) ~= isnan(y)), error('import_pathfinder_csv_v3:missing', '%s: x o y falta sola en el ensayo %d.', fname, k); end
    [labNorm, star, fixed, cage, animal] = norm_label(lab, fname);
    dv = sscanf(dat, '%d/%d/%d');
    if numel(dv) ~= 3, error('import_pathfinder_csv_v3:date', '%s: fecha no valida ("%s") en el ensayo %d (se espera m/d/aaaa).', fname, dat, k); end
    n = n + 1;
    A(n).file = fname; A(n).animalLabel = labNorm; A(n).rawLabel = lab; A(n).star = star; A(n).fixed = fixed;
    A(n).cage = cage; A(n).animal = animal; A(n).date = dat; A(n).time = tim; A(n).dn = datenum(dv(3), dv(1), dv(2));
    A(n).t = t; A(n).x = x; A(n).y = y;
end
if n == 0, error('import_pathfinder_csv_v3:format', '%s: no se encontro ningun ensayo.', fname); end
labs = unique({A.animalLabel});
if numel(labs) == 1 && ~strcmp(labs{1}, base) && ~isempty(regexp(base, '^[0-9]+-[0-9]+$', 'once'))
    error('import_pathfinder_csv_v3:label', '%s: la etiqueta de los ensayos (%s) no coincide con el nombre del archivo.', fname, labs{1});
end
end

% hora del encabezado ("1:01 AM", "13:05" o fraccion de dia) -> fraccion de dia 0-1
function f = time_frac(str, fname, label)
u = upper(strtrim(str));
isPM = ~isempty(regexp(u, 'PM$', 'once'));
isAM = ~isempty(regexp(u, 'AM$', 'once'));
core = strtrim(regexprep(u, '(AM|PM)$', ''));
tok = regexp(core, '^(\d{1,2}):(\d{2}):(\d{2})$', 'tokens', 'once');
if isempty(tok)
    tok = regexp(core, '^(\d{1,2}):(\d{2})$', 'tokens', 'once');
    if ~isempty(tok), tok{3} = '0'; end
end
if isempty(tok)
    v = str2double(core);
    if ~isempty(core) && isfinite(v) && v >= 0 && v < 1 && ~isPM && ~isAM
        f = v;
        return
    end
    error('import_pathfinder_csv_v3:time', '%s: hora no reconocida ("%s") en el animal %s (se espera h:mm AM/PM, hh:mm o una fraccion de dia).', fname, str, label);
end
h = str2double(tok{1}); m = str2double(tok{2}); sec = str2double(tok{3});
if isPM || isAM
    if h < 1 || h > 12, error('import_pathfinder_csv_v3:time', '%s: hora fuera de rango ("%s") en el animal %s.', fname, str, label); end
    h = mod(h, 12);
    if isPM, h = h + 12; end
end
if h > 23 || m > 59 || sec > 59, error('import_pathfinder_csv_v3:time', '%s: hora fuera de rango ("%s") en el animal %s.', fname, str, label); end
f = (h * 3600 + m * 60 + sec) / 86400;
end

% excel convirtio "21-1" en "21-Jan", aqui se arregla
function [lab, star, fixed, cage, animal] = norm_label(raw, fname)
s = strtrim(raw); star = false;
if ~isempty(s) && s(end) == '*'
    star = true; s = strtrim(s(1:end-1));
end
fixed = false;
tok = regexp(s, '^([0-9]+)-([0-9]+)$', 'tokens', 'once');
if isempty(tok)
    tok = regexp(s, '^([0-9]+)-([A-Za-z]{3})$', 'tokens', 'once');
    if isempty(tok), error('import_pathfinder_csv_v3:label', '%s: etiqueta de animal no reconocida ("%s"); se esperaba caja-animal (p. ej. 30-2).', fname, raw); end
    mon = find(strcmpi(tok{2}, {'Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'}));
    if isempty(mon), error('import_pathfinder_csv_v3:label', '%s: etiqueta con mes desconocido ("%s").', fname, raw); end
    tok{2} = sprintf('%d', mon); fixed = true;
end
cage = str2double(tok{1}); animal = str2double(tok{2});
lab = sprintf('%d-%d', cage, animal);
end

% pone las marcas (*, sondeo, NaN) en el indice
function annotate_index(cfg, trials)
sch = standard_schema();
f = fullfile(cfg.dataDir, sch.dir_all, sch.dir_index, sch.dir_index_ds, ['INDICE_' cfg.datasetName '.txt']);
if ~exist(f, 'file'), error('import_pathfinder_csv_v3:index', 'No se encontro el indice: %s', f); end
txt = strrep(fileread(f), char(13), '');
lines = strsplit(txt, char(10), 'CollapseDelimiters', false);
if ~isempty(lines) && isempty(lines{end}), lines(end) = []; end
ids = {trials.id}; marks = cell(size(ids));
for k = 1:numel(ids)
    m = '';
    if trials(k).star, m = [m '*']; end %#ok<AGROW>
    if ismember(trials(k).day, cfg.probeDays), m = [m ' (sondeo)']; end %#ok<AGROW>
    if trials(k).nanmark, m = [m ' (NaN)']; end %#ok<AGROW>
    marks{k} = m;
end
[tf, loc] = ismember(lines, ids);
for q = find(tf)
    lines{q} = [lines{q} marks{loc(q)}];
end
first = find(strncmp(lines, '=== ', 4), 1);
legend = {'Marcas de este dataset:  *  = la etiqueta del animal lleva asterisco en el original (significado sin confirmar);', ...
          '                         (sondeo) = dia de sondeo indicado por el usuario (probe = true);', ...
          '                         (NaN) = ensayo de una sola muestra cuya posicion es NaN (el original vino asi).', ...
          'Las marcas son solo de esta lista: los nombres de archivo no las llevan.'};
lines = [lines(1:first-1), {''}, legend, lines(first:end)];
fid = fopen(f, 'w');
if fid < 0, error('import_pathfinder_csv_v3:open', 'No se pudo escribir %s', f); end
for k = 1:numel(lines), fprintf(fid, '%s\n', lines{k}); end
fclose(fid);
fprintf('  Marcas (* y sondeo) agregadas a %s\n', f);
end
