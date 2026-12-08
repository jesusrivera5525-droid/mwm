function res = write_standard_dataset(trials, ds, dataDir)
% WRITE_STANDARD_DATASET  Guarda un dataset ya convertido en el formato estandar 2.0.
%
%   res = write_standard_dataset(trials, ds, dataDir)
%
%   trials  : vector de structs (una trayectoria cada uno) con los campos
%             id, dataset, strain, group, mouse, day, trial, probe, t, x, y, arena,
%             origin_record
%   ds      : struct con code, name, source_rel, importer, strain_table,
%             n_source_records, notes
%   dataDir : carpeta DATA
%
%   Que hace (en este orden):
%     1. Revisa TODAS las trayectorias en memoria. Si algo falla, se detiene
%        sin crear ninguna carpeta ni archivo.
%     2. Escribe un archivo .mat por trayectoria en
%        DATA/DATASET_ADAPTED_RAW_DATA/DATA_<nombre>/<WT|OTHER>/<raton>/<dia>/<id>.mat
%        y una copia identica en DATA/ALL_ADAPTED_RAW_DATA/<WT|OTHER>/<id>.mat
%        (los nombres de carpeta salen de standard_schema: sch.dir_raw y sch.dir_all)
%     3. Vuelve a leer cada archivo escrito y lo compara con lo que habia en memoria.
%     4. Escribe las tablas de metadatos y los indices (solo si el paso 3 salio bien).

sch = standard_schema();

%% ---- 1. Revision previa (nada se escribe todavia) --------------------------------
need = {'id', 'dataset', 'strain', 'group', 'mouse', 'day', 'trial', 'probe', ...
        't', 'x', 'y', 'arena', 'origin_record'};
if isempty(trials)
    error('write_standard_dataset:empty', 'No hay trayectorias para guardar.');
end
miss = setdiff(need, fieldnames(trials));
if ~isempty(miss)
    error('write_standard_dataset:fields', 'Faltan campos en las trayectorias: %s', strjoin(miss, ', '));
end
if isempty(regexp(ds.code, sch.code_pattern, 'once')) || isempty(regexp(ds.name, sch.name_pattern, 'once'))
    error('write_standard_dataset:name', ...
          'ds.code debe ser MAYUSCULAS/numeros (p. ej. RT) y ds.name solo letras/numeros (p. ej. Rtrack).');
end

N = numel(trials);
problems = {};
for k = 1:N
    tr = trials(k);
    tag = sprintf('trayectoria %d (%s)', k, tr.id);
    for f = {'mouse', 'day', 'trial'}
        v = tr.(f{1});
        if ~(isnumeric(v) && isscalar(v) && isfinite(v) && v >= 0 && v == round(v))
            problems{end+1} = sprintf('%s: %s debe ser un entero >= 0.', tag, f{1}); %#ok<AGROW>
        end
    end
    if isempty(problems)
        expected = sprintf(sch.id_format, tr.dataset, tr.strain, tr.mouse, tr.day, tr.trial);
        if ~strcmp(tr.id, expected)
            problems{end+1} = sprintf('%s: el id no corresponde a dataset/cepa/raton/dia/ensayo (esperado %s).', tag, expected); %#ok<AGROW>
        end
    end
    if ~strcmp(tr.dataset, ds.code)
        problems{end+1} = sprintf('%s: dataset distinto de %s.', tag, ds.code); %#ok<AGROW>
    end
    if ~ismember(tr.group, sch.groups)
        problems{end+1} = sprintf('%s: group debe ser WT u OTHER.', tag); %#ok<AGROW>
    end
    if isempty(regexp(tr.strain, sch.code_pattern, 'once'))
        problems{end+1} = sprintf('%s: el codigo de cepa debe ser MAYUSCULAS/numeros.', tag); %#ok<AGROW>
    end
    m = struct('id', tr.id, 'probe', tr.probe, 't', tr.t, 'x', tr.x, 'y', tr.y, 'arena', tr.arena);
    p = check_trial_struct(m, tr.id);
    for j = 1:numel(p), problems{end+1} = sprintf('%s: %s', tag, p{j}); end %#ok<AGROW>
end
allIds = {trials.id};
if numel(unique(allIds)) ~= N
    problems{end+1} = 'Hay IDs repetidos.';
end
if ~isempty(problems)
    msg = strjoin(problems(1:min(10, numel(problems))), sprintf('\n  '));
    error('write_standard_dataset:invalid', 'Se detiene SIN escribir nada. Problemas:\n  %s', msg);
end

%% ---- Orden: grupo (WT primero), cepa, raton, dia, ensayo ------------------------------
[~, gIdx] = ismember({trials.group}, sch.groups);
[~, ~, sIdx] = unique({trials.strain});
[~, ord] = sortrows([gIdx(:), sIdx(:), [trials.mouse]', [trials.day]', [trials.trial]']);
T = trials(ord);
allIds = {T.id};

%% ---- Aviso por archivos de corridas anteriores (no se borra nada) -------------------------
nStale = 0;
for g = 1:numel(sch.groups)
    d = fullfile(dataDir, sch.dir_all, sch.groups{g});
    if exist(d, 'dir')
        L = dir(fullfile(d, [ds.code '-*.mat']));
        for q = 1:numel(L)
            [~, nm] = fileparts(L(q).name);
            if ~ismember(nm, allIds), nStale = nStale + 1; end
        end
    end
end
if nStale > 0
    warning('write_standard_dataset:stale', ...
        ['En %s hay %d archivos %s-*.mat que NO pertenecen a esta corrida (no se borraron ni entran en el indice). ' ...
         'Revisalos o borralos a mano.'], sch.dir_all, nStale, ds.code);
end

%% ---- 2. Escritura -----------------------------------------------------------------------------
fprintf('Escribiendo %d archivos de trayectoria (x2: %s y %s)...\n', N, sch.dir_raw, sch.dir_all);
nWritten = 0;
for k = 1:N
    tr = T(k);
    dirTree = fullfile(dataDir, sch.dir_raw, ['DATA_' ds.name], tr.group, ...
                       sprintf(sch.mouse_format, tr.dataset, tr.strain, tr.mouse), ...
                       sprintf(sch.day_format,   tr.dataset, tr.strain, tr.mouse, tr.day));
    dirAll  = fullfile(dataDir, sch.dir_all, tr.group);
    make_dir(dirTree);
    make_dir(dirAll);

    % Variables del archivo (nombres fijados por el formato)
    id = tr.id; probe = tr.probe; t = tr.t; x = tr.x; y = tr.y; arena = tr.arena; %#ok<NASGU>
    f1 = fullfile(dirTree, [tr.id '.mat']);
    f2 = fullfile(dirAll,  [tr.id '.mat']);
    save(f1, 'id', 'probe', 't', 'x', 'y', 'arena', '-v7');
    [st, msg] = copyfile(f1, f2);
    if ~st, error('write_standard_dataset:copy', 'No se pudo copiar a %s: %s', f2, msg); end
    nWritten = nWritten + 1;
    if mod(k, 50) == 0 || k == N
        fprintf('  %d / %d\n', k, N);
    end
end

%% ---- 3. Relectura y comparacion con lo que habia en memoria ---------------------------------------
fprintf('Verificando cada archivo escrito...\n');
bad = {};
for k = 1:N
    tr = T(k);
    ref = struct('id', tr.id, 'probe', tr.probe, 't', tr.t, 'x', tr.x, 'y', tr.y, 'arena', tr.arena);
    f1 = fullfile(dataDir, sch.dir_raw, ['DATA_' ds.name], tr.group, ...
                  sprintf(sch.mouse_format, tr.dataset, tr.strain, tr.mouse), ...
                  sprintf(sch.day_format, tr.dataset, tr.strain, tr.mouse, tr.day), [tr.id '.mat']);
    f2 = fullfile(dataDir, sch.dir_all, tr.group, [tr.id '.mat']);
    if ~validate_trial_mat(f1, ref, false) || ~validate_trial_mat(f2, ref, false)
        bad{end+1} = tr.id; %#ok<AGROW>
    end
end
if ~isempty(bad)
    error('write_standard_dataset:verify', ...
          'Fallo la verificacion de %d archivos (primero: %s). No uses esta corrida; no se escribieron indices ni metadatos.', ...
          numel(bad), bad{1});
end
fprintf('  Verificacion OK: %d archivos en cada carpeta.\n', N);

%% ---- 4. Metadatos e indices -------------------------------------------------------------------------
write_dataset_metadata(T, ds, dataDir);
write_indices(T, ds, dataDir);

res.n_trials = N;
res.n_wt     = nnz(strcmp({T.group}, 'WT'));
res.n_other  = nnz(strcmp({T.group}, 'OTHER'));
res.dataDir  = dataDir;
end

function make_dir(d)
if ~exist(d, 'dir')
    [ok, msg] = mkdir(d);
    if ~ok, error('write_standard_dataset:mkdir', 'No se pudo crear la carpeta %s: %s', d, msg); end
end
end
