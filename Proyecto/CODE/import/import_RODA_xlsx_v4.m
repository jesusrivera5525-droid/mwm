function R = import_RODA_xlsx_v4(varargin)
% v4: ademas de lo anterior, crea DATA/All_RAW_BY_DATASET/RODA/RD_ALL_TRAJECTORIES.mat con TODAS las trayectorias del dataset concatenadas
%     (common/write_concat_dataset_v1; formato en el LEEME que se escribe junto al archivo). Lo demas es igual que en la version anterior.
% pasa los CSV de EthoVision del dataset RODA (carpeta "raw data RODA" u original_data_1: set1, set2, set3) a un .mat por trayectoria (formato estandar 2.0)
% lee de DATA/ORIGINAL_RAW_DATA/RODA/ y escribe con common/write_standard_dataset (igual que los demas importadores)
% (el nombre dice _xlsx por analogia con los otros importadores, pero los datos de RODA son CSV)
%
% DATASET: Gehring et al. 2015 (Sci Rep 5:14562) y Vouros et al. 2018 (Sci Rep 8:15089); repositorio mwm-ml-gen.
%   Muy probablemente RATAS (las cabeceras dicen "Rat Navigation Data"); ningun archivo declara la cepa. Todo va al grupo OTHER
%   con codigo de cepa provisional RA. set1 = 20 animales, set2 = 17, set3 = 40 (77 en total).
%   Dias 1 a 3: 4 ensayos por dia (924 ensayos). Solo en set3 hay ademas el DIA 4 (40 animales): 1 ensayo probe
%   (carpeta set3/day4_probe) y 3 ensayos de reversal con la plataforma en otro lugar (carpeta set3/day4_reversal) = 160 ensayos mas.
%   La carpeta set3/problem repite los 12 ensayos del animal 83 (dias 1 a 3): NO se importa, se compara con set3 y se informa.
%   Hay ratas con y sin tratamiento (animal_groups.csv): grupo 1 = control y grupo 2 = estres peripuberal son una DEDUCCION
%   (tamanos 27 y 30 como en el articulo); los grupos 3 y 4 (solo set3) no entran al articulo.
%   'SoloArticulo' = true importa solo los grupos 1 y 2 y solo los dias 1 a 3 (57 animales, 684 ensayos: los del articulo).
%
% USO
%   R = import_RODA_xlsx_v4();                          lee DATA/ORIGINAL_RAW_DATA/RODA/ (dentro, la carpeta "raw data RODA" u original_data_1)
%   R = import_RODA_xlsx_v4('SoloArticulo', true);      solo las 57 ratas del articulo (684 ensayos)
%   R = import_RODA_xlsx_v4('IncluirDia4', false);      sin el dia 4 de set3 (924 ensayos)
%   R = import_RODA_xlsx_v4('Calibrar', false);         sin correccion de camara (coordenadas tal como vienen)
%   R = import_RODA_xlsx_v4('Entrada', 'D:\ruta\RODA\raw data RODA', 'DataDir', 'D:\ruta\DATA');
%
% OPCIONES (pares nombre-valor)
%   'Entrada'       ''       carpeta que contiene set1, set2, set3 (o la carpeta RODA que la contiene); vacio = DATA/ORIGINAL_RAW_DATA/RODA.
%                            Si dentro hay varias carpetas con sets, se usa "raw data RODA" y se avisa de las demas
%   'DataDir'       ''       carpeta DATA; vacio = se deduce de donde esta este archivo (Proyecto/CODE/import)
%   'Sets'          [1 2 3]  sets a importar
%   'SoloArticulo'  false    true = solo grupos 1 y 2 y solo dias 1 a 3
%   'IncluirDia4'   true     false = no importa day4_probe ni day4_reversal
%   'Calibrar'      true     corrige la distorsion de camara de cada set (calibration_data.mat), como hace RODA al cargar.
%                            OJO: esto cambia x e y mas alla de la escala; con false se guardan tal como vienen
%   'Cepa'          'RA'     codigo de cepa en el id (provisional)
%   'RatonModo'     'set'    'set' = raton = set*1000 + id original (3050 = set 3, animal 50), porque los numeros de animal
%                            se repiten entre sets; 'id' = id original (se detiene si hay ids repetidos)
%   'Arena'         struct   cx, cy, r, goal_x, goal_y, goal_r en cm (marco de EthoVision): centro (100,100), r 100, plataforma (50,110) r 6
%                            (plataforma de adquisicion y del probe; la del reversal se estima de los datos, ver LEEME)
%   'Mostrar'       true
%
% ENSAYO: es la posicion dentro del dia (1 a 4). En set3 la cabecera numera los ensayos de corrido (dia 2 = 5 a 8, dia 3 = 9 a 12):
% se pasan a 1 a 4. Dia 4: probe = ensayo 1; reversal = ensayos 2 a 4 (la cabecera los numera 1 a 3; se comprueba con la fecha que
% el probe fue antes que los reversal). El numero original de la cabecera queda en extra_RODA_trayectorias.csv.
%
% Si algun archivo falla, el importador se detiene SIN escribir nada y lista los archivos con problema.
% Ademas de los metadatos estandar (metadatos_RODA.csv, resumen_RODA.csv, LEEME_RODA.txt) escribe dos tablas extra con los
% datos propios de RODA: extra_RODA_trayectorias.csv y extra_RODA_ratones.csv (set, grupo, condicion, calibrada...).
% Devuelve un struct R con: N, n_wt, n_other, Calibrada, Carpetas.
% Compatibilidad: MATLAB R2016b+. La calibracion usa scatteredInterpolant (MATLAB; GNU Octave no la tiene: usar 'Calibrar', false).

% las rutas se deducen de donde esta este archivo (CODE/import)
here    = fileparts(mfilename('fullpath'));
rootDir = fileparts(fileparts(here));

% los nombres de las carpetas los define standard_schema y el nombre del dataset dataset_name_v1 (common/)
addpath(fullfile(fileparts(here), 'common'));
sch = standard_schema();

p = inputParser;
p.FunctionName = 'import_RODA_xlsx_v4';
addParameter(p, 'Entrada', '');
addParameter(p, 'DataDir', '');
addParameter(p, 'Sets', [1 2 3]);
addParameter(p, 'SoloArticulo', false);
addParameter(p, 'IncluirDia4', true);
addParameter(p, 'Calibrar', true);
addParameter(p, 'Cepa', 'RA');
addParameter(p, 'RatonModo', 'set');
addParameter(p, 'Arena', struct('cx', 100, 'cy', 100, 'r', 100, 'goal_x', 50, 'goal_y', 110, 'goal_r', 6));
addParameter(p, 'Mostrar', true);
parse(p, varargin{:});
o = p.Results;

cfg.datasetCode = 'RD';
cfg.datasetName = dataset_name_v1(cfg.datasetCode);
cfg.dataDir     = fullfile(rootDir, 'DATA');
if ~isempty(o.DataDir), cfg.dataDir = char(o.DataDir); end
cfg.inputDir    = fullfile(cfg.dataDir, sch.dir_original, cfg.datasetName);
if ~isempty(o.Entrada), cfg.inputDir = char(o.Entrada); end

% RATAS de cepa desconocida: grupo OTHER con codigo de cepa provisional
cfg.strainCode  = upper(char(o.Cepa));
cfg.strainTable = { 'no declarada (ratas)', cfg.strainCode, 'OTHER' };
% geometria en cm, en el orden que exige el formato (valores heredados del importador anterior, que los atribuye a new_properties.mat)
a = o.Arena;
cfg.arena = struct('cx', a.cx, 'cy', a.cy, 'r', a.r, 'goal_x', a.goal_x, 'goal_y', a.goal_y, 'goal_r', a.goal_r);
% cifras esperadas segun el usuario (solo para contrastar; si no coinciden se avisa)
cfg.expected = NaN;
if isequal(sort(o.Sets(:))', [1 2 3])
    cfg.expected = 1084;                                  % 924 de los dias 1 a 3 + 160 del dia 4 de set3 (40 probe + 120 reversal)
    if ~o.IncluirDia4, cfg.expected = 924; end
    if o.SoloArticulo, cfg.expected = 684; end
end
% duracion maxima de ensayo en s (tabla del usuario: 90 s); un ensayo que termina antes llego a la plataforma
cfg.tMax = 90;

if isempty(regexp(cfg.strainCode, sch.code_pattern, 'once'))
    error('import_RODA_xlsx_v4:strain', 'La cepa "%s" debe ser MAYUSCULAS/numeros (p. ej. RA).', cfg.strainCode);
end
if ~any(strcmpi(o.RatonModo, {'set', 'id'}))
    error('import_RODA_xlsx_v4:modo', '''RatonModo'' debe ser ''set'' o ''id''.');
end

importerName = 'import_RODA_xlsx_v4 v4.0';
fprintf('\n=== %s ===\n', importerName);
fprintf('DATA   : %s\n', cfg.dataDir);

% ---- 1) localiza la carpeta con set1, set2, set3, la tabla de grupos y la calibracion ----
[base, otras] = localizar_original(cfg.inputDir);
fprintf('Entrada: %s\n', base);
if ~isempty(otras)
    fprintf('  (tambien hay otras carpetas con sets que NO se leen: %s)\n', strjoin(otras, ', '));
end
[G, fuenteGrupos] = leer_grupos(base);

calib = cell(1, 3);
if o.Calibrar
    fcal = buscar_calibracion(base);
    if isempty(fcal)
        error('import_RODA_xlsx_v4:calibracion', ['No encuentro calibration_data.mat. Ponlo dentro de %s o en la carpeta RODA ' ...
              '(o importa con ''Calibrar'', false).'], base);
    end
    fprintf('Calibracion: %s\n', fcal);
    S = load(fcal);
    if isfield(S, 'calibration_data'), cal = S.calibration_data;
    elseif isfield(S, 'cal_data'), cal = S.cal_data;
    else, error('import_RODA_xlsx_v4:calibracion', 'calibration_data.mat no tiene la variable calibration_data.'); end
    ws = warning('off', 'MATLAB:scatteredInterpolant:DupPtsAvValuesWarnId');
    for s = o.Sets(:)'
        M = double(cal{s});
        calib{s} = struct('Fx', scatteredInterpolant(M(:, 1), M(:, 2), M(:, 3), 'linear', 'linear'), ...
                          'Fy', scatteredInterpolant(M(:, 1), M(:, 2), M(:, 4), 'linear', 'linear'));
    end
    warning(ws);
end

% ---- 2) lista de archivos: los de cada set, mas las subcarpetas day4_probe y day4_reversal (set3) ----
W = struct('set', {}, 'file', {}, 'name', {}, 'rel', {}, 'kind', {}, 'dia', {});
nOmitidos = 0; infoProblem = {}; subIgnoradas = {};
for s = o.Sets(:)'
    carpetaSet = fullfile(base, sprintf('set%d', s));
    if ~exist(carpetaSet, 'dir'), error('import_RODA_xlsx_v4:set', 'No existe la carpeta %s', carpetaSet); end
    L = dir(fullfile(carpetaSet, '*.csv'));
    L = L(~strncmp({L.name}, '~', 1));
    for k = 1:numel(L)
        W(end+1) = struct('set', s, 'file', fullfile(carpetaSet, L(k).name), 'name', L(k).name, 'rel', L(k).name, 'kind', 'normal', 'dia', NaN); %#ok<AGROW>
    end
    D = dir(carpetaSet);
    for q = 1:numel(D)
        sub = D(q).name;
        if ~D(q).isdir || strcmp(sub, '.') || strcmp(sub, '..'), continue; end
        tk = regexp(sub, '^day(\d+)_(probe|reversal)$', 'tokens', 'once', 'ignorecase');
        Ls = dir(fullfile(carpetaSet, sub, '*.csv'));
        Ls = Ls(~strncmp({Ls.name}, '~', 1));
        if strcmpi(sub, 'problem')
            [nIg, difieren] = comparar_problem(carpetaSet, Ls);
            infoProblem{end+1} = struct('set', s, 'n', numel(Ls), 'iguales', nIg, 'difieren', {difieren}); %#ok<AGROW>
        elseif ~isempty(tk)
            if ~o.IncluirDia4 || o.SoloArticulo
                nOmitidos = nOmitidos + numel(Ls);
            else
                for k = 1:numel(Ls)
                    W(end+1) = struct('set', s, 'file', fullfile(carpetaSet, sub, Ls(k).name), 'name', Ls(k).name, ...
                                      'rel', [sub '/' Ls(k).name], 'kind', lower(tk{2}), 'dia', str2double(tk{1})); %#ok<AGROW>
                end
            end
        else
            subIgnoradas{end+1} = sprintf('set%d/%s', s, sub); %#ok<AGROW>
        end
    end
    if o.Mostrar, fprintf('set%d: %d archivos en la carpeta del set\n', s, numel(L)); end
end
if ~isempty(subIgnoradas)
    warning('import_RODA_xlsx_v4:subcarpetas', 'Subcarpetas que NO se leen (no son day4_probe, day4_reversal ni problem): %s', strjoin(subIgnoradas, ', '));
end
for q = 1:numel(infoProblem)
    ip = infoProblem{q};
    fprintf('set%d/problem: %d archivos NO importados (%d identicos a los de set%d%s)\n', ip.set, ip.n, ip.iguales, ip.set, ...
            ternario(isempty(ip.difieren), '', [', distintos: ' strjoin(ip.difieren, ', ')]));
end
nArchivos = numel(W) + nOmitidos;

% ---- 3) lee y convierte cada CSV en memoria (todavia no se escribe nada) ----
recs = {}; extra = {}; info = struct('kind', {}, 'fecha', {}, 'set', {}, 'animal', {}, 'trialCab', {}, 'ensayo', {});
errores = {}; vistos = containers.Map('KeyType', 'char', 'ValueType', 'char');
nExcl = 0;
nSamplesTot = 0; nMissingTot = 0; nTrajMissing = 0; nOutside = 0; nSinTiempo = 0; nEnsayoInferido = 0;
dtRango = [Inf -Inf]; durRango = [Inf -Inf];
for k = 1:numel(W)
    w = W(k); s = w.set; nomArch = w.name;
    try
        if strcmp(w.kind, 'normal')
            tk = regexp(nomArch, '^day(\d+)_(\d+)_(\d+)\.csv$', 'tokens', 'once', 'ignorecase');
            if isempty(tk), error('El nombre no es del tipo dayD_NNNN_00.csv'); end
            dia = str2double(tk{1}); track = str2double(tk{2});
            if dia < 1 || dia > 3, error('Dia %d fuera de 1 a 3 (el dia 4 va en day4_probe y day4_reversal).', dia); end
        else
            tk = regexp(nomArch, '^day(\d+)_(probe|reversal)_(\d+)_(\d+)\.csv$', 'tokens', 'once', 'ignorecase');
            if isempty(tk) || ~strcmpi(tk{2}, w.kind) || str2double(tk{1}) ~= w.dia
                error('El nombre no es del tipo dayD_%s_NNNN_00.csv o no coincide con su carpeta.', w.kind);
            end
            dia = w.dia; track = str2double(tk{3});
        end
        E = leer_ethovision(w.file);
        if isnan(E.animal), error('La cabecera no trae el id del animal.'); end

        % ensayo = posicion dentro del dia (1 a 4); el numero de la cabecera se guarda en extra_RODA_trayectorias.csv
        trialCab = E.ensayo; inferido = false; probe = false;
        switch w.kind
            case 'normal'
                if isnan(trialCab)
                    ensayo = mod(track - 1, 4) + 1; inferido = true;
                else
                    if ~((trialCab >= 1 && trialCab <= 4) || (trialCab >= 4 * (dia - 1) + 1 && trialCab <= 4 * dia))
                        error('El ensayo de la cabecera (%d) no cabe en el dia %d (se esperaba 1 a 4 o %d a %d).', trialCab, dia, 4 * (dia - 1) + 1, 4 * dia);
                    end
                    ensayo = mod(trialCab - 1, 4) + 1;
                end
                tipo = 'adquisicion';
            case 'probe'
                if ~isnan(trialCab), error('Un archivo probe no deberia traer la linea trial (trae %d).', trialCab); end
                ensayo = 1; tipo = 'probe'; probe = true;
            case 'reversal'
                if ~ismember(trialCab, [1 2 3]), error('Un archivo reversal debe traer trial 1 a 3 en la cabecera.'); end
                ensayo = trialCab + 1; tipo = 'reversal';
        end
        if strcmpi(o.RatonModo, 'set'), raton = s * 1000 + E.animal; else, raton = E.animal; end

        % grupo del animal (animal_groups.csv): 1 = control, 2 = estres, 3 y 4 = no descritos
        gor = NaN;
        j = find(G.Session == s & G.ID == E.animal, 1);
        if ~isempty(j), gor = G.Group(j); end
        if o.SoloArticulo && ~ismember(gor, [1 2]), nExcl = nExcl + 1; continue; end
        if gor == 1, condicion = 'control';
        elseif gor == 2, condicion = 'estres';
        elseif isnan(gor), condicion = 'sin_dato';
        else, condicion = 'no_descrita'; end

        t = E.t; x = E.x; y = E.y;
        if o.Calibrar
            v = isfinite(x) & isfinite(y);
            dx = zeros(size(x)); dy = zeros(size(y));
            dx(v) = calib{s}.Fx(x(v), y(v));
            dy(v) = calib{s}.Fy(x(v), y(v));
            x(v) = x(v) + dx(v); y(v) = y(v) + dy(v);
        end
        perdida = ~(isfinite(x) & isfinite(y));
        x(perdida) = NaN; y(perdida) = NaN;

        id = sprintf(sch.id_format, cfg.datasetCode, cfg.strainCode, raton, dia, ensayo);
        if isKey(vistos, id)
            error('Id repetido (%s): ya lo produjo %s. Usa ''RatonModo'', ''set''.', id, vistos(id));
        end
        vistos(id) = sprintf('set%d/%s', s, w.rel);

        rec = struct();
        rec.id            = id;
        rec.dataset       = cfg.datasetCode;
        rec.strain        = cfg.strainCode;
        rec.group         = 'OTHER';
        rec.mouse         = raton;
        rec.day           = dia;
        rec.trial         = ensayo;
        rec.probe         = probe;
        rec.t             = t(:);
        rec.x             = x(:);
        rec.y             = y(:);
        rec.arena         = cfg.arena;           % la plataforma del reversal se corrige despues (se estima de los datos)
        rec.origin_record = sprintf('set%d/%s', s, w.rel);
        recs{end+1} = rec; %#ok<AGROW>
        info(end+1) = struct('kind', w.kind, 'fecha', E.fecha, 'set', s, 'animal', E.animal, 'trialCab', trialCab, 'ensayo', ensayo); %#ok<AGROW>

        validos = find(~perdida);
        dur = NaN;
        if ~isempty(validos), dur = t(validos(end)) - t(validos(1)); end
        extra(end+1, :) = {id, s, E.animal, gor, condicion, double(ismember(gor, [1 2])), E.trat, E.jaula, ...
                           double(logical(o.Calibrar)), numel(t), nnz(perdida), dur, rec.origin_record, tipo, trialCab}; %#ok<AGROW>

        nSamplesTot  = nSamplesTot + numel(t);
        nMissingTot  = nMissingTot + nnz(perdida);
        nTrajMissing = nTrajMissing + double(any(perdida));
        nOutside     = nOutside + nnz(hypot(x(~perdida) - cfg.arena.cx, y(~perdida) - cfg.arena.cy) > cfg.arena.r);
        nSinTiempo   = nSinTiempo + E.n_sin_tiempo;
        nEnsayoInferido = nEnsayoInferido + double(inferido);
        if numel(t) > 1, d = diff(t); dtRango = [min(dtRango(1), min(d)) max(dtRango(2), max(d))]; end
        if ~isnan(dur), durRango = [min(durRango(1), dur) max(durRango(2), dur)]; end
    catch ME
        errores(end+1, :) = {sprintf('set%d', s), w.rel, ME.message}; %#ok<AGROW>
    end
    if o.Mostrar && mod(k, 100) == 0, fprintf('  %d / %d archivos\n', k, numel(W)); end
end

% dia 4: el probe se hizo antes que los reversal del mismo animal, y los reversal en el orden de su numero (fecha de la cabecera)
nFechaOK = 0;
for q = find(strcmp({info.kind}, 'probe'))
    rv = find(strcmp({info.kind}, 'reversal') & [info.set] == info(q).set & [info.animal] == info(q).animal);
    if isempty(rv), continue; end
    [~, oo] = sort([info(rv).trialCab]);
    fq = info(q).fecha; fr = [info(rv(oo)).fecha];
    if isnan(fq) || any(isnan(fr))
        errores(end+1, :) = {sprintf('set%d', info(q).set), sprintf('animal %d (dia 4)', info(q).animal), 'Falta la fecha en la cabecera: no se puede comprobar el orden probe/reversal.'}; %#ok<AGROW>
    elseif any(fr <= fq) || any(diff(fr) <= 0)
        errores(end+1, :) = {sprintf('set%d', info(q).set), sprintf('animal %d (dia 4)', info(q).animal), 'Por la fecha, el probe no fue antes que los 3 reversal, o los reversal no van en el orden de su numero.'}; %#ok<AGROW>
    else
        nFechaOK = nFechaOK + 1;
    end
end

% ante cualquier problema se detiene sin escribir nada
if ~isempty(errores)
    n = min(10, size(errores, 1));
    txt = '';
    for k = 1:n, txt = [txt sprintf('\n  %s/%s: %s', errores{k, 1}, errores{k, 2}, errores{k, 3})]; end %#ok<AGROW>
    error('import_RODA_xlsx_v4:archivos', ['%d archivos con problemas (se muestran %d). Se detiene SIN escribir nada. ' ...
          'Corrige el archivo o avisame con este mensaje:%s'], size(errores, 1), n, txt);
end
if isempty(recs)
    error('import_RODA_xlsx_v4:vacio', 'No se convirtio ningun archivo. Revisa la carpeta de entrada: %s', base);
end

% plataforma del reversal: no viene en los archivos; se estima con la posicion final de los ensayos que terminan antes de tMax
% (misma idea que Pathfinder). Como control se hace la misma estimacion con los ensayos de adquisicion de esos sets,
% donde la plataforma configurada si se conoce.
iRev = find(strcmp({info.kind}, 'reversal'));
estRev = []; estCtl = [];
if ~isempty(iRev)
    estRev = estimar_plataforma(recs(iRev), cfg.tMax);
    if ~estRev.ok
        error('import_RODA_xlsx_v4:plataforma', ['No se pudo estimar la plataforma del reversal con confianza: terminan antes de %g s %d de %d ensayos, ' ...
              'y solo el %.0f %% de sus posiciones finales queda a menos de 10 cm de su mediana (se piden al menos 20 ensayos y 80 %%). ' ...
              'Se detiene SIN escribir nada: no invento la posicion.'], cfg.tMax, estRev.nEarly, estRev.nTotal, 100 * estRev.frac10);
    end
    for q = iRev(:)'
        recs{q}.arena.goal_x = estRev.xy(1);
        recs{q}.arena.goal_y = estRev.xy(2);
    end
    iCtl = find(strcmp({info.kind}, 'normal') & ismember([info.set], unique([info(iRev).set])));
    estCtl = estimar_plataforma(recs(iCtl), cfg.tMax);
    fprintf('Plataforma del reversal (ESTIMADA): (%.1f, %.1f) cm con %d ensayos; control con adquisicion: (%.1f, %.1f), configurada (%g, %g)\n', ...
            estRev.xy(1), estRev.xy(2), estRev.nEarly, estCtl.xy(1), estCtl.xy(2), cfg.arena.goal_x, cfg.arena.goal_y);
end

trials = [recs{:}];
N = numel(trials);
fprintf('CSV encontrados: %d | convertidos: %d | excluidos: %d (por opciones: %d)\n', nArchivos, N, nArchivos - N, nExcl + nOmitidos);
if ~isnan(cfg.expected) && N ~= cfg.expected
    warning('import_RODA_xlsx_v4:esperado', 'Se esperaban %d trayectorias (segun el usuario) y salieron %d. Revisa antes de seguir.', cfg.expected, N);
end

% ---- 3) notas del dataset (se generan desde los datos) ----
A = cell2mat(extra(:, [2 3 4])); A(isnan(A)) = -1;     % animales: set, id original, grupo (-1 = sin dato, para que unique los junte)
A = unique(A, 'rows'); A(A == -1) = NaN;
notes = {};
notes{end+1} = ['Muy probablemente RATAS (cabeceras "Rat Navigation Data"); ningun archivo declara la cepa. Todo va al grupo OTHER y el codigo de cepa del id (' ...
                cfg.strainCode ') es provisional.'];
notes{end+1} = sprintf('Fuente: Gehring et al. 2015 (Sci Rep 5:14562) y Vouros et al. 2018 (Sci Rep 8:15089), repositorio mwm-ml-gen; CSV de EthoVision, uno por ensayo (dayD_NNNN_00.csv). Carpeta leida: %s', base);
for s = o.Sets(:)'
    ia = A(:, 1) == s; ie = cell2mat(extra(:, 2)) == s;
    if any(ia), notes{end+1} = sprintf('set%d: %d animales, %d trayectorias.', s, nnz(ia), nnz(ie)); end %#ok<AGROW>
end
gv = cell2mat(extra(:, 4));
notes{end+1} = sprintf('Grupo original del animal (animal_groups.csv): grupo 1 = %d animales, grupo 2 = %d, grupo 3 = %d, grupo 4 = %d, sin dato = %d.', ...
                       nnz(A(:, 3) == 1), nnz(A(:, 3) == 2), nnz(A(:, 3) == 3), nnz(A(:, 3) == 4), nnz(isnan(A(:, 3))));
notes{end+1} = sprintf('Trayectorias de los grupos 1 y 2 (las del articulo): %d de %d. Tabla de grupos: %s.', nnz(ismember(gv, [1 2])), N, fuenteGrupos);
notes{end+1} = 'OJO: grupo 1 = control y grupo 2 = estres peripuberal es una DEDUCCION (los tamanos 27 y 30 coinciden con el articulo y las figuras usan blanco = control, negro = estres); ningun archivo lo escribe de forma explicita. Los grupos 3 y 4 (solo set3) no entran al articulo y su tratamiento no esta descrito.';
if o.SoloArticulo
    notes{end+1} = 'Importado con SoloArticulo = true: solo los grupos 1 y 2 y solo los dias 1 a 3 (los del articulo); los demas animales y el dia 4 NO estan en este dataset.';
end
if strcmpi(o.RatonModo, 'set')
    notes{end+1} = 'Raton = set*1000 + id original del animal (3050 = set 3, animal 50). Los numeros de animal se repiten entre sets y no hay forma de saber si son el mismo animal. extra_RODA_ratones.csv trae el set y el id original.';
else
    notes{end+1} = 'Raton = id original del animal (RatonModo = id).';
end
tipos = extra(:, 14);                                  % info, extra y recs van en el mismo orden
trCab = [info.trialCab]'; ens = [info.ensayo]';
nRenum = nnz(strcmp(tipos, 'adquisicion') & trCab ~= ens & ~isnan(trCab));
notes{end+1} = sprintf(['Dia sale del nombre del archivo. Ensayo = posicion dentro del dia (1 a 4). En set3 la cabecera numera los ensayos de corrido (dia 2 = 5 a 8, dia 3 = 9 a 12): ' ...
                        'se paso a 1 a 4 en %d trayectorias (dia 2 y 3 de set3); el numero original esta en extra_RODA_trayectorias.csv (trial_cabecera). ' ...
                        'Ensayo inferido del numero de archivo (sin linea trial): %d.'], nRenum, nEnsayoInferido);
nP = nnz(strcmp(tipos, 'probe')); nR = nnz(strcmp(tipos, 'reversal'));
if nP + nR > 0
    notes{end+1} = sprintf(['Dia 4 (solo set3, carpetas day4_probe y day4_reversal): %d ensayos probe (probe = true, ensayo 1; el CSV no trae linea trial) y %d de reversal ' ...
                            '(ensayos 2 a 4: la cabecera los numera 1 a 3, se sumo 1 porque el probe se hizo antes; comprobado con la fecha de la cabecera en %d animales). ' ...
                            'Que el dia 4 sea probe + reversal sale de los nombres de las carpetas; ningun archivo lo declara de otra forma.'], nP, nR, nFechaOK);
end
notes{end+1} = sprintf('Unidades: x, y en cm, en el marco de EthoVision (no centrado). arena: cx=%g, cy=%g, r=%g (alberca de %g cm de diametro); plataforma goal_x=%g, goal_y=%g, goal_r=%g (%g cm de diametro).', ...
                       cfg.arena.cx, cfg.arena.cy, cfg.arena.r, 2 * cfg.arena.r, cfg.arena.goal_x, cfg.arena.goal_y, cfg.arena.goal_r, 2 * cfg.arena.goal_r);
notes{end+1} = 'Geometria heredada del importador anterior, que la atribuye a new_properties.mat del repositorio (no se verifico contra ese archivo); coincide con la tabla del usuario (alberca 200 cm, plataforma 12 cm). Vale para adquisicion (dias 1 a 3) y para el probe (la plataforma de adquisicion es la zona objetivo del probe).';
if ~isempty(estRev)
    notes{end+1} = sprintf(['Plataforma del REVERSAL (la plataforma se cambio de lugar; la posicion no viene en los archivos): (%.2f, %.2f) cm, ESTIMADA como la mediana de las posiciones finales ' ...
                            'de %d de los %d ensayos de reversal que terminan antes de %g s (el %.0f %% queda a menos de 10 cm de ese punto). Radio %g cm igual que en adquisicion (supuesto).'], ...
                            estRev.xy(1), estRev.xy(2), estRev.nEarly, estRev.nTotal, cfg.tMax, 100 * estRev.frac10, cfg.arena.goal_r);
    if estCtl.nEarly > 0
        notes{end+1} = sprintf(['Control de esa estimacion: la misma regla aplicada a %d ensayos de adquisicion da (%.2f, %.2f) cm, a %.1f cm de la plataforma configurada (%g, %g). ' ...
                                'Esa diferencia es el orden de error esperable de la estimacion del reversal (la ultima muestra queda en el borde de la plataforma, no en su centro).'], ...
                                estCtl.nEarly, estCtl.xy(1), estCtl.xy(2), hypot(estCtl.xy(1) - cfg.arena.goal_x, estCtl.xy(2) - cfg.arena.goal_y), cfg.arena.goal_x, cfg.arena.goal_y);
    end
end
if o.Calibrar
    notes{end+1} = 'Las coordenadas YA ESTAN CALIBRADAS: se corrigio la distorsion de la camara con calibration_data.mat (una calibracion por set), x = x + Fx(x,y), y = y + Fy(x,y), interpolacion lineal, como calibrate_trajectory.m de RODA. Esto cambia x e y mas alla de la escala; para obtener las coordenadas tal como vienen, importar con Calibrar = false.';
else
    notes{end+1} = 'Las coordenadas NO estan calibradas (Calibrar = false): son las del CSV tal como vienen. RODA las calibra al cargar; sin eso algunas quedan fuera de la alberca.';
end
notes{end+1} = sprintf('t en segundos desde el inicio de cada ensayo, tal como viene (sin interpolar ni recortar). Intervalo entre muestras: %.3g a %.3g s. Duracion registrada (primera a ultima muestra con posicion): %.3g a %.3g s.', ...
                       dtRango(1), dtRango(2), durRango(1), durRango(2));
notes{end+1} = sprintf('Muestras sin posicion en la fuente (marcadas "-"): %d de %d (en %d de %d trayectorias). Se guardan como NaN en x e y; t conserva su instante.', ...
                       nMissingTot, nSamplesTot, nTrajMissing, N);
notes{end+1} = sprintf('Muestras con posicion fuera del radio de la arena: %d (se conservan tal cual).', nOutside);
notes{end+1} = sprintf('Filas del CSV sin tiempo numerico (no se guardan): %d.', nSinTiempo);
if nP > 0
    notes{end+1} = sprintf('Ensayos probe: %d (dia 4, carpeta day4_probe), probe = true; en los demas probe = false.', nP);
else
    notes{end+1} = 'Ensayos probe: ninguno en lo importado (probe = false en todos).';
end
for q = 1:numel(infoProblem)
    ip = infoProblem{q};
    if isempty(ip.difieren), dtxt = 'todos identicos a los de set'; else, dtxt = sprintf('distintos: %s', strjoin(ip.difieren, ', ')); end
    notes{end+1} = sprintf(['Carpeta set%d/problem: %d archivos (animal 83, dias 1 a 3), NO importada (repite ensayos que ya estan en set%d); %d identicos a los de set%d; %s. ' ...
                            'Se usan los archivos de set%d. Revisar a mano si el distinto importa.'], ip.set, ip.n, ip.set, ip.iguales, ip.set, dtxt, ip.set); %#ok<AGROW>
end
notes{end+1} = 'No hay verificacion cruzada contra una version procesada (el original no trae una); la verificacion es la relectura de cada .mat contra lo convertido.';
notes{end+1} = 'Tablas extra de RODA (ademas de metadatos_ y resumen_): extra_RODA_trayectorias.csv (set, animal original, grupo, condicion, tipo de ensayo, trial de la cabecera, calibrada, muestras, duracion) y extra_RODA_ratones.csv (una fila por animal).';
notes{end+1} = 'Perfil de arena para las metricas: RD_estandarizar_arena (alberca de 200 cm, plataforma de 12 cm); el Tabulador lo elige solo por el prefijo RD del id y toma la posicion de la plataforma de arena.goal_x/goal_y de cada .mat (distinta en el reversal).';
notes{end+1} = 'OJO: las zonas de Pathfinder (pared, anillo) estan en cm fijos; en una alberca de 200 cm pesan menos que en una de 100 cm. No mezclar este dataset con PF en un mismo agrupamiento sin tenerlo en cuenta.';

% ---- 4) escribe con la funcion comun (revisa, escribe, relee, compara, metadatos e indices) ----
prefix = [cfg.dataDir filesep];
if strncmp(base, prefix, numel(prefix))
    sourceRel = strrep(base(numel(prefix)+1:end), filesep, '/');
else
    sourceRel = strrep(base, filesep, '/');
end
ds = struct();
ds.code             = cfg.datasetCode;
ds.name             = cfg.datasetName;
ds.source_rel       = [sourceRel '/set*/**/day*.csv'];
ds.importer         = importerName;
ds.strain_table     = cfg.strainTable;
ds.n_source_records = nArchivos;
ds.notes            = notes;

fprintf('\n');
res = write_standard_dataset(trials, ds, cfg.dataDir);

% archivo concatenado: todas las trayectorias del dataset en un solo .mat (DATA/All_RAW_BY_DATASET/<dataset>/); se escribe solo si lo anterior salio bien
resCat = write_concat_dataset_v1(trials, ds, cfg.dataDir);

% ---- 5) tablas extra propias de RODA (se escriben solo si lo anterior salio bien) ----
mdir = fullfile(cfg.dataDir, sch.dir_meta, ['Metadatos_' cfg.datasetName]);
escribir_extras(mdir, cfg.datasetName, trials, extra);

fprintf('\n--- RESUMEN ---\n');
fprintf('CSV encontrados: %d | convertidos y verificados: %d  (WT: %d, OTHER: %d) | excluidos: %d\n', nArchivos, res.n_trials, res.n_wt, res.n_other, nArchivos - N);
if ~isnan(cfg.expected), fprintf('Esperado segun el usuario: %d | obtenido: %d\n', cfg.expected, N); end
fprintf('Animales: %d | muestras totales: %d | sin posicion (NaN): %d | fuera del radio de la arena: %d\n', size(A, 1), nSamplesTot, nMissingTot, nOutside);
if o.Calibrar, fprintf('Coordenadas CALIBRADAS (ver LEEME).\n'); else, fprintf('Coordenadas SIN calibrar.\n'); end
fprintf('Trayectorias: %s\n', fullfile(cfg.dataDir, sch.dir_raw, ['DATA_' cfg.datasetName]));
fprintf('Todas juntas: %s\n', fullfile(cfg.dataDir, sch.dir_all));
fprintf('Concatenado : %s\n', resCat.file);
fprintf('Metadatos   : %s\n', mdir);
fprintf('Siguiente paso: Tabulador_Metricas_Trayectorias_v3 con Dataset = ''%s''\n', cfg.datasetCode);
fprintf('=== listo ===\n\n');

R = struct('N', res.n_trials, 'n_wt', res.n_wt, 'n_other', res.n_other, 'Calibrada', logical(o.Calibrar), ...
           'Carpetas', struct('adaptados', fullfile(cfg.dataDir, sch.dir_raw, ['DATA_' cfg.datasetName]), ...
                              'todos', fullfile(cfg.dataDir, sch.dir_all), 'metadatos', mdir, 'concatenado', resCat.file));
end

% =====================================================================================================
function E = leer_ethovision(archivo)
% lee un CSV nativo de EthoVision conservando TODAS las muestras (las perdidas, con "-", quedan como NaN)
fid = fopen(archivo, 'r');
if fid < 0, error('No pude abrir %s', archivo); end
cerrar = onCleanup(@() fclose(fid)); %#ok<NASGU>
animal = NaN; ensayo = NaN; trat = NaN; jaula = NaN; fecha = NaN; encontrada = false;
while true
    linea = fgetl(fid);
    if ~ischar(linea), break; end
    campos = strsplit(linea, ',', 'CollapseDelimiters', false);
    clave = strtrim(campos{1});
    if strncmp(clave, 'Sample no.', 10), encontrada = true; break; end
    if numel(campos) >= 2 && isnan(fecha) && strcmp(clave, 'date')
        fecha = fecha_cabecera(campos{2});
    end
    if numel(campos) >= 2
        v = sscanf(strtrim(campos{2}), '%d');
        if ~isempty(v)
            if isnan(animal) && (strcmp(clave, 'id') || strcmp(clave, 'rat')), animal = v(1);
            elseif isnan(ensayo) && strcmp(clave, 'trial'), ensayo = v(1);
            elseif isnan(trat) && strcmp(clave, 'treatment'), trat = v(1);
            elseif isnan(jaula) && strcmp(clave, 'cage'), jaula = v(1); end
        end
    end
end
if ~encontrada, error('No encontre la linea de datos (Sample no.) en %s', archivo); end
C = textscan(fid, '%*s %s %s %s %*[^\n]', 'Delimiter', ',');
t = str2double(C{1}); x = str2double(C{2}); y = str2double(C{3});
ok = ~isnan(t);
if ~any(ok), error('El archivo no tiene muestras.'); end
E = struct('animal', animal, 'ensayo', ensayo, 'trat', trat, 'jaula', jaula, ...
           'fecha', fecha, 't', t(ok), 'x', x(ok), 'y', y(ok), 'n_sin_tiempo', nnz(~ok));
end

function tf = es_base(d)
% true si la carpeta d contiene set1, set2 o set3
tf = false;
for k = 1:3
    if exist(fullfile(d, sprintf('set%d', k)), 'dir') == 7, tf = true; return; end
end
end

function [base, otras] = localizar_original(entrada)
% devuelve la carpeta que contiene set1, set2, set3, buscando solo dentro de la carpeta de entrada (la propia carpeta o una subcarpeta);
% si hay varias, usa "raw data RODA" y devuelve en "otras" los nombres de las demas (que no se leen)
otras = {};
if exist(entrada, 'dir') ~= 7
    error('import_RODA_xlsx_v4:entrada', ['No existe la carpeta de entrada:\n  %s\nPon ahi la carpeta "raw data RODA" (con set1, set2, set3) ' ...
          'o indica la ruta con ''Entrada''.'], entrada);
end
if es_base(entrada), base = entrada; return; end
cand = {};
L = dir(entrada);
for k = 1:numel(L)
    if L(k).isdir && ~strcmp(L(k).name, '.') && ~strcmp(L(k).name, '..') && es_base(fullfile(entrada, L(k).name))
        cand{end+1} = L(k).name; %#ok<AGROW>
    end
end
if isempty(cand)
    error('import_RODA_xlsx_v4:entrada', 'En "%s" no encontre carpetas set1/set2/set3 (ni dentro de una subcarpeta como "raw data RODA").', entrada);
end
norm = cellfun(@(c) lower(regexprep(c, '[^A-Za-z0-9]', '')), cand, 'UniformOutput', false);
i = find(strcmp(norm, 'rawdataroda'), 1);
if isempty(i)
    if numel(cand) > 1
        error('import_RODA_xlsx_v4:entrada', ['En "%s" hay varias carpetas con sets (%s) y ninguna se llama "raw data RODA". ' ...
              'Indica cual con ''Entrada''.'], entrada, strjoin(cand, ', '));
    end
    i = 1;
end
base = fullfile(entrada, cand{i});
otras = cand([1:i-1, i+1:numel(cand)]);
end

function f = buscar_calibracion(base)
% calibration_data.mat: en la carpeta de los sets, en la carpeta RODA (la de arriba) o en original_data_1 junto a ella; '' si no esta
f = '';
while ~isempty(base) && (base(end) == filesep), base = base(1:end-1); end
padre = fileparts(base);
cand = {fullfile(base, 'calibration_data.mat'), fullfile(padre, 'calibration_data.mat'), ...
        fullfile(padre, 'original_data_1', 'calibration_data.mat')};
for k = 1:numel(cand)
    if exist(cand{k}, 'file') == 2, f = cand{k}; return; end
end
end

function [nIguales, difieren] = comparar_problem(carpetaSet, Ls)
% compara cada archivo de set/problem con el del mismo nombre en set/; devuelve cuantos son identicos y los nombres de los que no
nIguales = 0; difieren = {};
for k = 1:numel(Ls)
    f1 = fullfile(carpetaSet, 'problem', Ls(k).name);
    f2 = fullfile(carpetaSet, Ls(k).name);
    if exist(f2, 'file') == 2 && strcmp(fileread(f1), fileread(f2))
        nIguales = nIguales + 1;
    else
        difieren{end+1} = Ls(k).name; %#ok<AGROW>
    end
end
end

function e = estimar_plataforma(R, tMax)
% posicion de la plataforma = mediana de la ultima posicion de los ensayos que terminan antes de tMax (llegaron a la plataforma)
P = zeros(0, 2);
for k = 1:numel(R)
    v = find(isfinite(R{k}.x) & isfinite(R{k}.y));
    if ~isempty(v) && R{k}.t(v(end)) < 0.98 * tMax
        P(end+1, :) = [R{k}.x(v(end)) R{k}.y(v(end))]; %#ok<AGROW>
    end
end
e = struct('nTotal', numel(R), 'nEarly', size(P, 1), 'xy', [NaN NaN], 'frac10', NaN, 'ok', false);
if e.nEarly > 0
    e.xy = median(P, 1);
    e.frac10 = mean(hypot(P(:, 1) - e.xy(1), P(:, 2) - e.xy(2)) < 10);
    e.ok = e.nEarly >= 20 && e.frac10 >= 0.8;
end
end

function f = fecha_cabecera(txt)
% "2009-07-29 09:01:19.000" -> numero de fecha (datenum); NaN si no se entiende
f = NaN;
txt = strtrim(txt);
if numel(txt) >= 19
    try
        f = datenum(txt(1:19), 'yyyy-mm-dd HH:MM:SS');
    catch
        f = NaN;
    end
end
end

function r = ternario(cond, a, b)
if cond, r = a; else, r = b; end
end

function [G, fuente] = leer_grupos(base)
% animal_groups.csv (Session, ID, Group) del repositorio original si esta cerca; si no, la copia incluida en este archivo
while ~isempty(base) && (base(end) == filesep), base = base(1:end-1); end
padre = fileparts(base);
cand = {fullfile(padre, 'original_data_1_settings', 'animal_groups.csv'), fullfile(base, 'animal_groups.csv'), ...
        fullfile(padre, 'animal_groups.csv')};
for k = 1:numel(cand)
    if exist(cand{k}, 'file') == 2
        G = leer_csv_grupos(cand{k});
        if ~isempty(G), fuente = ['leida de ' cand{k}]; return; end
    end
end
G = grupos_embebidos();
fuente = 'copia de animal_groups.csv incluida en el importador (el archivo no estaba junto a los datos)';
end

function G = leer_csv_grupos(f)
% lee Session, ID, Group de animal_groups.csv; devuelve [] si el archivo no tiene ese formato
G = [];
lineas = regexp(fileread(f), '\r?\n', 'split');
if isempty(lineas), return; end
h = cellfun(@(c) lower(regexprep(c, '[^A-Za-z]', '')), strsplit(lineas{1}, ','), 'UniformOutput', false);
iS = find(strcmp(h, 'session'), 1); iI = find(strcmp(h, 'id'), 1); iG = find(strcmp(h, 'group'), 1);
if isempty(iS) || isempty(iI) || isempty(iG), return; end
M = zeros(0, 3);
for k = 2:numel(lineas)
    if isempty(strtrim(lineas{k})), continue; end
    c = strsplit(lineas{k}, ',');
    if numel(c) < max([iS iI iG]), return; end
    v = [str2double(c{iS}) str2double(c{iI}) str2double(c{iG})];
    if any(isnan(v)), return; end
    M(end+1, :) = v; %#ok<AGROW>
end
if isempty(M), return; end
G = struct('Session', M(:, 1), 'ID', M(:, 2), 'Group', M(:, 3));
end

function G = grupos_embebidos()
% copia de animal_groups.csv del repositorio original: [ID Grupo] por set
S1 = [87 1; 88 2; 90 2; 91 1; 93 1; 95 1; 98 2; 99 1; 100 2; 101 1; 103 1; 104 2; 106 2; 108 2; 113 2; 114 1; 115 1; 118 2; 121 1; 122 2];
S2 = [43 1; 44 2; 49 1; 50 2; 52 1; 53 2; 57 1; 58 2; 59 1; 60 2; 65 1; 67 2; 71 2; 76 2; 78 2; 82 1; 83 2];
S3 = [50 1; 51 3; 52 2; 53 4; 55 3; 56 3; 57 2; 58 4; 61 1; 62 3; 63 2; 64 4; 67 1; 68 3; 69 2; 71 1; 72 4; 73 2; 74 3; 75 1; 76 4; 81 2; 82 3; 83 1; 84 4; 90 1; 91 3; 92 2; 94 1; 95 3; 96 2; 97 4; 100 1; 102 2; 103 4; 106 3; 107 2; 108 4; 111 1; 113 4];
G = struct('Session', [ones(size(S1, 1), 1); 2 * ones(size(S2, 1), 1); 3 * ones(size(S3, 1), 1)], ...
           'ID', [S1(:, 1); S2(:, 1); S3(:, 1)], ...
           'Group', [S1(:, 2); S2(:, 2); S3(:, 2)]);
end

function escribir_extras(mdir, nombre, trials, extra)
% tablas extra de RODA en la carpeta de metadatos (la crea write_standard_dataset); NaN se escribe como casilla vacia
[~, ord] = sortrows([[trials.mouse]', [trials.day]', [trials.trial]']);
f = fullfile(mdir, ['extra_' nombre '_trayectorias.csv']);
fid = fopen(f, 'w');
if fid < 0, error('import_RODA_xlsx_v4:open', 'No se pudo abrir para escribir: %s', f); end
fprintf(fid, 'id,set_original,animal_id_original,grupo_original,condicion,en_articulo,tratamiento_cabecera,jaula_cabecera,calibrada,n_muestras,n_muestras_perdidas,duracion_s,archivo_original,tipo_ensayo,trial_cabecera\n');
for q = 1:numel(ord)
    e = extra(ord(q), :);
    fprintf(fid, '%s\n', strjoin({e{1}, num(e{2}), num(e{3}), num(e{4}), e{5}, num(e{6}), num(e{7}), num(e{8}), ...
                                  num(e{9}), num(e{10}), num(e{11}), num(e{12}), e{13}, e{14}, num(e{15})}, ','));
end
fclose(fid);

% una fila por animal (raton del id)
f = fullfile(mdir, ['extra_' nombre '_ratones.csv']);
fid = fopen(f, 'w');
if fid < 0, error('import_RODA_xlsx_v4:open', 'No se pudo abrir para escribir: %s', f); end
fprintf(fid, 'cepa,raton,set_original,animal_id_original,grupo_original,condicion,en_articulo,tratamiento_cabecera,jaula_cabecera,n_trayectorias,n_dias\n');
mice = unique([trials.mouse]);
for m = mice(:)'
    sel = find([trials.mouse] == m);
    e = extra(sel(1), :);
    fprintf(fid, '%s\n', strjoin({trials(sel(1)).strain, num(m), num(e{2}), num(e{3}), num(e{4}), e{5}, num(e{6}), num(e{7}), num(e{8}), ...
                                  num(numel(sel)), num(numel(unique([trials(sel).day])))}, ','));
end
fclose(fid);
end

function s = num(v)
% numero como texto; NaN = casilla vacia
if isnan(v), s = ''; else, s = sprintf('%.10g', v); end
end
