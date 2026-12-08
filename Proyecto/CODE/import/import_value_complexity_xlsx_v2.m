function import_value_complexity_xlsx_v2(inputFile, dataDir)
% v2: ademas de lo anterior, crea DATA/All_RAW_BY_DATASET/ValueComplexity/VC_ALL_TRAJECTORIES.mat con TODAS las trayectorias del dataset concatenadas
%     (common/write_concat_dataset_v1; formato en el LEEME que se escribe junto al archivo). Lo demas es igual que en la version anterior.
% pasa el excel de Amir et al. 2020 (value-complexity tradeoff) a un .mat para cada trayectoria (formato estandar, solo ratones WT)
% hoja Datos_crudos: una fila por muestra; hoja Ensayos: resumen, solo para verificar
% t, x, y son los valores crudos (ya estan en cm); el centro de la alberca no es el origen, se recupera de la columna de distancia al centro

% las rutas se deducen de donde esta este archivo (CODE/import)
here    = fileparts(mfilename('fullpath'));
rootDir = fileparts(fileparts(here));

% los nombres de las carpetas los define standard_schema (common/)
addpath(fullfile(fileparts(here), 'common'));
sch = standard_schema();

cfg.dataDir     = fullfile(rootDir, 'DATA');
% el original se lee de DATA/ORIGINAL_RAW_DATA/ValueComplexity/
cfg.inputFile   = fullfile(cfg.dataDir, sch.dir_original, 'ValueComplexity', 'MWM_ratones_WT_datos_crudos.xlsx');
cfg.sheetData   = 'Datos_crudos';
cfg.sheetTrials = 'Ensayos';

cfg.datasetCode = 'VC';
cfg.datasetName = 'ValueComplexity';

% el excel solo trae genotipo (WT); el articulo dice que todos son C57BL/6, por eso WT -> B6
% etiqueta en el excel, codigo para el id, grupo
cfg.strainTable = { 'WT', 'B6', 'WT' };

% alberca de 120 cm de diametro (Fig. 1 del articulo); plataforma de 10 cm de diametro segun el usuario (tabla de datasets, 27 nov 2026); el articulo no da su tamano
cfg.arenaDiameterCm    = 120;
cfg.platformDiameterCm = 10;

% tolerancia (cm) para dar el centro por exacto, muestras minimas para estimar la plataforma,
% intervalo de muestreo (s) y verificacion contra la hoja Ensayos
cfg.centerTolCm   = 1e-3;
cfg.minPlatSamples = 100;
cfg.dtNominal     = 0.2;
cfg.crossCheck    = true;

if nargin >= 1 && ~isempty(inputFile), cfg.inputFile = inputFile; end
if nargin >= 2 && ~isempty(dataDir)
    cfg.dataDir = dataDir;
    % si no se indico el archivo, se busca el original dentro del DATA indicado
    if nargin < 1 || isempty(inputFile)
        cfg.inputFile = fullfile(cfg.dataDir, sch.dir_original, 'ValueComplexity', 'MWM_ratones_WT_datos_crudos.xlsx');
    end
end

importerName = 'import_value_complexity_xlsx_v2 v2.0';

% prints para comprobar que encontro el archivo y que cada parte se leyo bien
fprintf('\n=== %s ===\n', importerName);
fprintf('Entrada: %s\n', cfg.inputFile);
fprintf('DATA   : %s\n', cfg.dataDir);
if ~exist(cfg.inputFile, 'file')
    error('import_vc:nofile', 'No se encuentra el archivo de entrada:\n  %s\nRevisa cfg.inputFile.', cfg.inputFile);
end

% ruta del original relativa a DATA (para los metadatos)
prefix = [cfg.dataDir filesep];
if strncmp(cfg.inputFile, prefix, numel(prefix))
    sourceRel = strrep(cfg.inputFile(numel(prefix)+1:end), filesep, '/');
else
    sourceRel = strrep(cfg.inputFile, filesep, '/');   % fuera de DATA: ruta completa
end

% lectura de las hojas del excel (tarda un poco)
fprintf('Leyendo hoja %s (puede tardar un poco) ...\n', cfg.sheetData);
ws = warning('off', 'all');            % se apagan los avisos por los nombres de columna con espacios
cleanupObj = onCleanup(@() warning(ws)); %#ok<NASGU>
T = readtable(cfg.inputFile, 'Sheet', cfg.sheetData);
if cfg.crossCheck
    E = readtable(cfg.inputFile, 'Sheet', cfg.sheetTrials);
end
warning(ws);

cId    = to_num(tcol(T, 'ID_raton'));
cDay   = to_num(tcol(T, 'dia'));
cTrial = to_num(tcol(T, 'trial_num'));
cBatch = to_num(tcol(T, 'batch'));
cCage  = to_num(tcol(T, 'jaula'));
cSex   = to_cellstr(tcol(T, 'sexo'));
cGeno  = to_cellstr(tcol(T, 'genotipo'));
cEar   = to_cellstr(tcol(T, 'marca_oreja'));
cQuad  = to_cellstr(tcol(T, 'cuadrante_salida'));
cStart = to_cellstr(tcol(T, 'hora_inicio_ensayo'));
cFile  = to_cellstr(tcol(T, 'archivo_origen'));
cT     = to_num(tcol(T, 't_ensayo_s'));
cX     = to_num(tcol(T, 'X_cm'));
cY     = to_num(tcol(T, 'Y_cm'));
cDc    = to_num(tcol(T, 'Distance to point(Arena (Center))'));   % distancia al centro de la alberca
cDz    = to_num(tcol(T, 'Distance to zone'));                    % distancia a la plataforma (0 = dentro)
nRows  = numel(cT);
fprintf('Filas de muestras: %d\n', nRows);
if any(isnan(cId) | isnan(cDay) | isnan(cTrial) | isnan(cT))
    error('import_vc:missing', 'Hay filas sin ID_raton, dia, trial_num o t_ensayo_s.');
end

% separa los ensayos (un ensayo = ID_raton + dia + trial_num)
[keys, ~, gi] = unique([cId(:), cDay(:), cTrial(:)], 'rows');
N = size(keys, 1);
fprintf('Ensayos encontrados: %d\n', N);
rowsOf = cell(N, 1);
for k = 1:N, rowsOf{k} = find(gi == k); end

% orden del ensayo dentro del dia segun trial_num (crece con la hora)
trialInDay = zeros(N, 1);
mice = unique(keys(:, 1));
for m = 1:numel(mice)
    for dd = unique(keys(keys(:, 1) == mice(m), 2))'
        sel = find(keys(:, 1) == mice(m) & keys(:, 2) == dd);
        [~, o] = sort(keys(sel, 3));
        trialInDay(sel(o)) = 1:numel(sel);
    end
end

% centro de la alberca de cada ensayo, recuperado de la columna de distancia al centro
ctr = NaN(N, 2); ctrRms = NaN(N, 1); batchOf = zeros(N, 1);
for k = 1:N
    r = rowsOf{k};
    batchOf(k) = cBatch(r(1));
    ok = isfinite(cX(r)) & isfinite(cY(r)) & isfinite(cDc(r));
    [c, e] = fit_center(cX(r(ok)), cY(r(ok)), cDc(r(ok)));
    ctr(k, :) = c; ctrRms(k) = e;
end
exact = isfinite(ctrRms) & ctrRms < cfg.centerTolCm;
if nnz(exact) < 0.5 * N
    error('import_vc:center', 'Solo %d de %d ensayos permiten recuperar el centro de la alberca: revisa la columna de distancia al centro.', nnz(exact), N);
end
% si un ensayo no tiene centro exacto se le da el mas frecuente de su batch y dia
fixedCenter = find(~exact)';
for k = fixedCenter
    cand = exact & batchOf == batchOf(k) & keys(:, 2) == keys(k, 2);
    if ~any(cand), cand = exact & batchOf == batchOf(k); end
    if ~any(cand), cand = exact; end
    ctr(k, :) = mode_row(round(ctr(cand, :) * 100) / 100);
end
ctrKey = round(ctr * 10) / 10;       % calibracion = centro redondeado a 1 mm

% plataforma por calibracion (batch + centro), estimada con la columna Distance to zone
[ug, ~, ugi] = unique([batchOf, ctrKey], 'rows');
nG = size(ug, 1);
platAbs = NaN(nG, 2); platR = NaN(nG, 1); platRms = NaN(nG, 1); platN = zeros(nG, 1);
trialsOfG = cell(nG, 1);
for g = 1:nG
    trialsOfG{g} = find(ugi == g)';
    [px, py, dz] = plat_points(rowsOf(trialsOfG{g}), cX, cY, cDz);
    [platAbs(g, :), platR(g), platRms(g)] = fit_platform(px, py, dz);
    platN(g) = numel(px);
end
for g = find(platN' < cfg.minPlatSamples)       % grupo con pocos datos: se usa todo su batch
    tb = find(batchOf == ug(g, 1))';
    [px, py, dz] = plat_points(rowsOf(tb), cX, cY, cDz);
    if numel(px) < cfg.minPlatSamples
        error('import_vc:platform', 'No hay datos suficientes para estimar la plataforma del batch %d.', ug(g, 1));
    end
    [platAbs(g, :), platR(g), platRms(g)] = fit_platform(px, py, dz);
    platN(g) = -numel(px);                       % negativo = se uso todo el batch
end
if any(~isfinite(platAbs(:)))
    error('import_vc:platform', 'No se pudo estimar la posicion de la plataforma.');
end

% conversion de cada ensayo (todo en memoria, aun no se escribe nada)
nSamplesTot = 0; nMissingTot = 0; nTrajMissing = 0; nOutside = 0;
maxRadius = 0; dts = []; t0s = zeros(N, 1);
crossBad = {}; maxDurDev = 0; maxPctDev = 0;
trials = struct('id', {}, 'dataset', {}, 'strain', {}, 'group', {}, 'mouse', {}, 'day', {}, 'trial', {}, ...
                'probe', {}, 't', {}, 'x', {}, 'y', {}, 'arena', {}, 'origin_record', {});
sexOfMouse = struct();
for k = 1:N
    r = rowsOf{k};
    where = sprintf('raton %d dia %d trial_num %d', keys(k, 1), keys(k, 2), keys(k, 3));

    % cepa del raton
    geno = unique(cGeno(r));
    if numel(geno) ~= 1, error('import_vc:strain', 'Genotipos distintos dentro de un ensayo (%s).', where); end
    row = find(strcmp(cfg.strainTable(:, 1), geno{1}), 1);
    if isempty(row)
        error('import_vc:strain', 'Genotipo desconocido "%s" en %s.\nAgregalo a cfg.strainTable indicando si es WT u OTHER.', geno{1}, where);
    end
    strainCode = cfg.strainTable{row, 2};
    group      = cfg.strainTable{row, 3};

    % coordenadas crudas y sus validaciones
    t = cT(r); x = cX(r); y = cY(r);
    if any(diff(t) <= 0) || t(1) < 0
        error('import_vc:time', 't_ensayo_s no es estrictamente creciente (o es negativo) en %s.', where);
    end
    if any(isnan(x) ~= isnan(y))
        error('import_vc:missing', 'Hay muestras con solo una coordenada faltante en %s.', where);
    end
    miss = isnan(x);

    day = keys(k, 2); mouse = keys(k, 1); trial = trialInDay(k);
    g = ugi(k);

    % armado del registro con formato estandar
    rec = struct();
    rec.id            = sprintf(sch.id_format, cfg.datasetCode, strainCode, mouse, day, trial);
    rec.dataset       = cfg.datasetCode;
    rec.strain        = strainCode;
    rec.group         = group;
    rec.mouse         = mouse;
    rec.day           = day;
    rec.trial         = trial;
    rec.probe         = false;
    rec.t             = t(:);
    rec.x             = x(:);
    rec.y             = y(:);
    rec.arena         = struct('cx', ctr(k, 1), 'cy', ctr(k, 2), 'r', cfg.arenaDiameterCm / 2, ...
                               'goal_x', platAbs(g, 1), 'goal_y', platAbs(g, 2), 'goal_r', cfg.platformDiameterCm / 2);
    rec.origin_record = sprintf('%s | %s | %s %s | raton %d (%s, batch %d, jaula %d, oreja %s) | salida %s | trial_num %d', ...
                                cfg.sheetData, cFile{r(1)}, 'inicio', cStart{r(1)}, mouse, cSex{r(1)}, cBatch(r(1)), cCage(r(1)), cEar{r(1)}, cQuad{r(1)}, keys(k, 3));
    trials(k) = rec; %#ok<AGROW>

    nSamplesTot  = nSamplesTot + numel(t);
    nMissingTot  = nMissingTot + nnz(miss);
    nTrajMissing = nTrajMissing + double(any(miss));
    rr = hypot(x(~miss) - ctr(k, 1), y(~miss) - ctr(k, 2));
    nOutside = nOutside + nnz(rr > cfg.arenaDiameterCm / 2);
    if ~isempty(rr), maxRadius = max(maxRadius, max(rr)); end
    dts = [dts; diff(t)]; %#ok<AGROW>
    t0s(k) = t(1);
    sexOfMouse.(sprintf('m%d', mouse)) = cSex{r(1)};

    % compara con la hoja Ensayos
    if cfg.crossCheck
        e = find(to_num(tcol(E, 'ID_raton')) == mouse & to_num(tcol(E, 'dia')) == day & to_num(tcol(E, 'trial_num')) == keys(k, 3));
        if numel(e) ~= 1
            crossBad{end+1} = sprintf('%s: no esta (o esta repetido) en la hoja Ensayos', where); %#ok<AGROW>
            continue
        end
        nE = to_num(tcol(E, 'n_muestras')); dE = to_num(tcol(E, 'duracion_ensayo_s')); pE = to_num(tcol(E, 'pct_muestras_sin_XY'));
        fE = to_cellstr(tcol(E, 'archivo_origen'));
        durDev = abs(t(end) - dE(e)); pctDev = abs(100 * nnz(miss) / numel(t) - pE(e));
        maxDurDev = max(maxDurDev, durDev); maxPctDev = max(maxPctDev, pctDev);
        if nE(e) ~= numel(t) || durDev > 1 || pctDev > 0.01 || ~strcmp(fE{e}, cFile{r(1)})
            crossBad{end+1} = sprintf('%s: n=%d vs %d, duracion %.1f vs %g, %%sinXY %.3f vs %.3f', where, numel(t), nE(e), t(end), dE(e), 100 * nnz(miss) / numel(t), pE(e)); %#ok<AGROW>
        end
    end
end
if ~isempty(crossBad)
    error('import_vc:crosscheck', 'Los datos de Datos_crudos no concuerdan con la hoja Ensayos (%d ensayos). Primer caso:\n  %s\nNo se guarda nada.', numel(crossBad), crossBad{1});
end
% dia y ensayo deben ser validos
if any(keys(:, 2) < 1) || any(trialInDay < 1)
    error('import_vc:order', 'Dia o ensayo invalido.');
end
fprintf('Ensayos convertidos: %d (muestras: %d)\n', N, nSamplesTot);

% notas del dataset (salen de los datos)
nF = nnz(strcmp(struct2cell(sexOfMouse), 'F')); nM = nnz(strcmp(struct2cell(sexOfMouse), 'M'));
nMice = numel(mice); nBatch = numel(unique(batchOf));
notes = {};
notes{end+1} = 'Fuente: Amir N, Suliman-Lavie R, Tal M, Shifman S, Tishby N, Nelken I (2020) Value-complexity tradeoff explains mouse navigational learning. PLoS Comput Biol 16(12): e1008497. Excel preparado a partir de los datos del articulo (EthoVision); este importador solo lee los ratones WT.';
notes{end+1} = sprintf('El Excel solo trae genotipo (WT); el articulo indica que todos los ratones tienen fondo genetico C57BL/6, por lo que se asignaron a codigo B6, grupo WT. %d ratones (%d hembras, %d machos) en %d batches. Los ratones heterocigotos Pogz+/- del articulo NO estan en este Excel.', nMice, nF, nM, nBatch);
notes{end+1} = 'Diseno: 4 dias de entrenamiento x 4 ensayos al dia (uno por cada punto de salida), orden aleatorizado. Dia = columna dia del Excel (1 a 4, dentro de su batch; las fechas reales difieren entre batches). Ensayo = posicion dentro del dia segun el numero de archivo original (crece con la hora); el trial_num original, el punto de salida, sexo, batch, jaula y marca de oreja se conservan en registro_en_original.';
notes{end+1} = 'Puntos de salida segun el Excel: N, E, SE y NW. El articulo los llama E, S, NE y SW; no se reconcilio la diferencia: se conserva la etiqueta del Excel.';
notes{end+1} = 'Ensayos con 60 s maximo: el ensayo termina cuando el raton llega a la plataforma. Si no la encuentra en 60 s el experimentador lo coloca en ella 30 s; ese tramo no esta en los datos. No hay ensayos de sondeo (probe = false en todos).';
notes{end+1} = sprintf('Coordenadas en cm, tal como vienen (X_cm, Y_cm): no se convirtieron ni se movio el origen. t = t_ensayo_s sin modificar (segundos desde el inicio del ensayo, como lo exporta EthoVision): la primera muestra cae en %.1f a %.1f s (los primeros ~2 s del ensayo no se registraron, como menciona el articulo).', min(t0s), max(t0s));
notes{end+1} = sprintf('Muestreo: %g s segun el articulo; intervalo observado de %.3f a %.3f s (valores crudos, sin interpolar ni suavizar).', cfg.dtNominal, min(dts), max(dts));
notes{end+1} = sprintf('Muestras sin posicion en la fuente: %d de %d (en %d de %d trayectorias). Se guardan como NaN en x e y; t conserva su instante.', nMissingTot, nSamplesTot, nTrajMissing, N);
cmin = min(ctr, [], 1); cmax = max(ctr, [], 1);
notes{end+1} = sprintf(['El origen de X_cm, Y_cm NO es el centro de la alberca (la hoja Leyenda dice lo contrario). El centro se recupero ensayo por ensayo ajustando la ' ...
                        'columna "Distance to point(Arena (Center))": en %d de %d ensayos el ajuste es exacto (error < %g cm). Se guarda en arena.cx, arena.cy; varia con el batch/calibracion: x de %.2f a %.2f cm, y de %.2f a %.2f cm.'], ...
                        nnz(exact), N, cfg.centerTolCm, cmin(1), cmax(1), cmin(2), cmax(2));
if ~isempty(fixedCenter)
    fl = cell(1, numel(fixedCenter));
    for q = 1:numel(fixedCenter), kk = fixedCenter(q); fl{q} = sprintf('raton %d dia %d trial_num %d', keys(kk, 1), keys(kk, 2), keys(kk, 3)); end
    notes{end+1} = sprintf('%d ensayos no permiten recuperar el centro de forma exacta (la columna de distancia no es consistente): %s. Se les asigno el centro mas frecuente de su batch y dia.', numel(fixedCenter), strjoin(fl, '; '));
end
notes{end+1} = sprintf('Alberca de %g cm de diametro (radio %g cm: Fig. 1 del articulo): arena.r = %g cm. Con el centro recuperado, la muestra mas lejana esta a %.2f cm del centro; muestras fuera del radio: %d.', cfg.arenaDiameterCm, cfg.arenaDiameterCm / 2, cfg.arenaDiameterCm / 2, maxRadius, nOutside);
notes{end+1} = sprintf('Plataforma: el articulo no da su tamano; se uso un diametro de %g cm segun el usuario (tabla de datasets del 27 nov 2026; el radio ajustado a la columna "Distance to zone" sale de %.1f a %.1f cm): arena.goal_r = %g cm.', cfg.platformDiameterCm, min(platR), max(platR), cfg.platformDiameterCm / 2);
notes{end+1} = 'Posicion de la plataforma ESTIMADA ajustando un circulo a la columna "Distance to zone" (distancia a la zona de la plataforma) por configuracion de calibracion (batch + centro de alberca). Esta en el cuadrante NW, como indica el articulo.';
for g = 1:nG
    if platN(g) < 0, srcTxt = sprintf('todo el batch, %d muestras', -platN(g)); else, srcTxt = sprintf('%d muestras', platN(g)); end
    notes{end+1} = sprintf('Plataforma, batch %d, centro de alberca (%.1f, %.1f): (%.2f, %.2f) cm [%d ensayos; %s; error del ajuste %.2f cm].', ...
                           ug(g, 1), ug(g, 2), ug(g, 3), platAbs(g, 1), platAbs(g, 2), numel(trialsOfG{g}), srcTxt, platRms(g)); %#ok<AGROW>
end
if cfg.crossCheck
    notes{end+1} = sprintf('Verificacion cruzada con la hoja Ensayos del mismo Excel: OK en los %d ensayos (n_muestras y archivo de origen iguales; %% sin posicion igual, desviacion maxima %.2g; duracion = t(end) con diferencia maxima %.2f s).', N, maxPctDev, maxDurDev);
end

% write_standard_dataset crea las carpetas y los .mat, los verifica y escribe metadatos e indices
ds = struct();
ds.code             = cfg.datasetCode;
ds.name             = cfg.datasetName;
ds.source_rel       = sourceRel;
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
fprintf('Ensayos en el original: %d | convertidos y verificados: %d  (WT: %d, OTHER: %d)\n', N, res.n_trials, res.n_wt, res.n_other);
fprintf('Muestras totales: %d | sin posicion (NaN): %d | fuera del radio de la alberca: %d\n', nSamplesTot, nMissingTot, nOutside);
fprintf('Ensayos con centro de alberca no exacto (centro asignado): %d\n', numel(fixedCenter));
fprintf('Trayectorias: %s\n', fullfile(cfg.dataDir, sch.dir_raw, ['DATA_' cfg.datasetName]));
fprintf('Todas juntas: %s\n', fullfile(cfg.dataDir, sch.dir_all));
fprintf('Concatenado : %s\n', resCat.file);
fprintf('Metadatos   : %s\n', fullfile(cfg.dataDir, sch.dir_meta, ['Metadatos_' cfg.datasetName]));
fprintf('=== listo ===\n\n');
end

% funciones de apoyo

% busca una columna aunque matlab cambie espacios o parentesis por _
function v = tcol(T, name)
key = norm_name(name);
fn = T.Properties.VariableNames;
for k = 1:numel(fn)
    if strcmp(norm_name(fn{k}), key)
        v = T.(fn{k});
        return
    end
end
error('import_vc:missingField', 'Falta la columna "%s" en el Excel.', name);
end

function s = norm_name(s)
s = lower(regexprep(s, '[^a-zA-Z0-9]', ''));
end

function v = to_num(c)
if isnumeric(c) || islogical(c)
    v = double(c(:));
elseif iscell(c) || isstring(c) || iscategorical(c)
    v = str2double(cellstr(c(:)));
else
    error('import_vc:type', 'Se esperaba una columna numerica.');
end
end

function c = to_cellstr(v)
if iscell(v)
    c = cellfun(@to_char, v(:), 'UniformOutput', false);
elseif isnumeric(v) || islogical(v)
    c = arrayfun(@(a) num2str(a), v(:), 'UniformOutput', false);
elseif isdatetime(v) || isduration(v)
    c = cellstr(char(v(:)));
else
    c = cellstr(v(:));
end
end

function s = to_char(a)
if ischar(a), s = a; elseif isnumeric(a) && isscalar(a), s = num2str(a); else, s = ''; end
end

% centro c con |p - c| = d (minimos cuadrados lineales); devuelve tambien el error rms
function [c, rmsErr] = fit_center(x, y, d)
c = [NaN NaN]; rmsErr = NaN;
if numel(x) < 3, return; end
A = [2 * x(:), 2 * y(:), -ones(numel(x), 1)];
b = x(:).^2 + y(:).^2 - d(:).^2;
if rank(A) < 3, return; end
q = A \ b;
c = q(1:2).';
rmsErr = sqrt(mean((hypot(x(:) - c(1), y(:) - c(2)) - d(:)).^2));
end

% muestras con posicion y distancia a la plataforma > 0 (las de 0 estan dentro de la zona)
function [px, py, dz] = plat_points(rowList, cX, cY, cDz)
px = []; py = []; dz = [];
for q = 1:numel(rowList)
    r = rowList{q};
    ok = isfinite(cX(r)) & isfinite(cY(r)) & isfinite(cDz(r)) & cDz(r) > 0;
    px = [px; cX(r(ok))]; py = [py; cY(r(ok))]; dz = [dz; cDz(r(ok))]; %#ok<AGROW>
end
end

% circulo (centro g, radio R) con |p - g| = R + distancia a la zona
function [g, R, rmsErr] = fit_platform(px, py, dz)
g = [NaN NaN]; R = NaN; rmsErr = NaN;
if numel(px) < 10, return; end
[~, o] = sort(dz); o = o(1:min(20, numel(o)));
q0 = [mean(px(o)), mean(py(o)), 5];
f = @(q) sum((hypot(px - q(1), py - q(2)) - q(3) - dz).^2);
opts = optimset('TolX', 1e-5, 'TolFun', 1e-10, 'MaxIter', 4000, 'MaxFunEvals', 8000, 'Display', 'off');
q = fminsearch(f, q0, opts);
q = fminsearch(f, q, opts);      % reinicio para asegurar convergencia
g = q(1:2); R = q(3);
rmsErr = sqrt(f(q) / numel(px));
end

% fila mas frecuente de una matriz
function m = mode_row(M)
[u, ~, i] = unique(M, 'rows');
[~, j] = max(accumarray(i, 1));
m = u(j, :);
end
