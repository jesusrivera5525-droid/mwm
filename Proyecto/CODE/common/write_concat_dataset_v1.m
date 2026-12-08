function res = write_concat_dataset_v1(trials, ds, dataDir)
% WRITE_CONCAT_DATASET_V1  Guarda TODAS las trayectorias de un dataset concatenadas en UN solo .mat.
%
%   res = write_concat_dataset_v1(trials, ds, dataDir)
%
%   Se llama justo despues de write_standard_dataset con los mismos argumentos:
%     trials  : vector de structs (una trayectoria cada uno) con los campos
%               id, dataset, strain, group, mouse, day, trial, probe, t, x, y, arena, origin_record
%     ds      : struct con code, name (y, si existe, importer)
%     dataDir : carpeta DATA
%
%   DONDE QUEDA
%     DATA/All_RAW_BY_DATASET/<nombre del dataset>/<CODIGO>_ALL_TRAJECTORIES.mat
%     (+ un LEEME_<CODIGO>_ALL_TRAJECTORIES.txt con la descripcion del contenido)
%     El nombre de la carpeta y del archivo se definen SOLO en el bloque CONFIGURACION de esta funcion.
%
%   QUE CONTIENE EL .mat  (la trayectoria k ocupa las columnas 3k-2, 3k-1 y 3k)
%     data     matriz de numeros, una fila por muestra y 3 columnas por trayectoria: x, y, t. Las filas posteriores al final de
%              una trayectoria (las trayectorias tienen distinto largo) se rellenan con NaN; el largo real esta en n_muestras.
%     header   celdas de 2 filas x 3N columnas con la informacion de cada trayectoria. Para la trayectoria k (columnas c1, c2, c3):
%                fila 1:  c1 = id (p. ej. PF-B6-311-01-01) | c2 = probe (true/false) | c3 = arena [cx cy r goal_x goal_y goal_r]
%                fila 2:  c1 = numero de muestras | c2 = [raton dia ensayo] | c3 = registro en el original (de donde salio)
%              (Conceptualmente la matriz completa es [header; data]; se guardan por separado porque las celdas de texto y los
%              numeros no caben en una misma matriz numerica sin gastar muchisima memoria.)
%     ids, group, strain, probe, mouse, day, trial, n_muestras, arena (N x 6), origin_record   la misma informacion por trayectoria
%              en vectores columna, para buscar sin recorrer el header.
%     info     struct con dataset, importador, fecha, formato y descripcion.
%   Orden de las trayectorias: grupo (WT primero), cepa, raton, dia, ensayo (el mismo orden que write_standard_dataset).
%
%   Que hace (en este orden): 1) revisa en memoria que todo sea consistente y se detiene sin escribir si no; 2) arma y guarda el
%   .mat con un nombre temporal; 3) lo vuelve a leer y lo compara con las trayectorias en memoria, muestra por muestra; 4) solo
%   si coincide, lo renombra al nombre final. Si el archivo final ya existia (corrida anterior), se reemplaza.
%
%   Los .mat por trayectoria (ALL_ADAPTED_RAW_DATA, DATASET_ADAPTED_RAW_DATA) siguen siendo la fuente de verdad; este archivo es una
%   copia concatenada para cargar un dataset completo de golpe.

    % =====================================================================================
    % ============================  CONFIGURACION (editar solo aqui)  =====================
    % =====================================================================================
    cfg.dir_concat = 'All_RAW_BY_DATASET';                    % carpeta (dentro de DATA) con una subcarpeta por dataset
    cfg.archivo    = '%s_ALL_TRAJECTORIES.mat';               % %s = codigo del dataset
    cfg.leeme      = 'LEEME_%s_ALL_TRAJECTORIES.txt';
    cfg.version    = '1.0';                                   % version de este formato concatenado
    cfg.max_bytes  = 1.8e9;                                   % por encima de esto se guarda con -v7.3 (los .mat -v7 no pasan de 2 GB)
    % =====================================================================================

    sch = standard_schema();

    %% ---- 1. Revision previa (nada se escribe todavia) ----------------------------------
    need = {'id', 'dataset', 'strain', 'group', 'mouse', 'day', 'trial', 'probe', 't', 'x', 'y', 'arena', 'origin_record'};
    if isempty(trials)
        error('write_concat_dataset_v1:empty', 'No hay trayectorias para concatenar.');
    end
    miss = setdiff(need, fieldnames(trials));
    if ~isempty(miss)
        error('write_concat_dataset_v1:fields', 'Faltan campos en las trayectorias: %s', strjoin(miss, ', '));
    end
    if ~isfield(ds, 'code') || ~isfield(ds, 'name') || isempty(regexp(ds.code, sch.code_pattern, 'once')) || isempty(regexp(ds.name, sch.name_pattern, 'once'))
        error('write_concat_dataset_v1:name', 'ds.code (MAYUSCULAS/numeros) y ds.name (letras/numeros) son obligatorios.');
    end
    N = numel(trials);

    % mismo orden que write_standard_dataset
    [~, gIdx] = ismember({trials.group}, sch.groups);
    [~, ~, sIdx] = unique({trials.strain});
    [~, ord] = sortrows([gIdx(:), sIdx(:), [trials.mouse]', [trials.day]', [trials.trial]']);
    T = trials(ord);

    ids = {T.id}';
    problems = {};
    if numel(unique(ids)) ~= N
        problems{end+1} = 'Hay IDs repetidos.';
    end
    nA = numel(sch.arena);
    n = zeros(N, 1);
    arenaM = NaN(N, nA);
    origen = cell(N, 1);
    for k = 1:N
        tr = T(k);
        nx = numel(tr.x); ny = numel(tr.y); nt = numel(tr.t);
        if ~(nx == ny && ny == nt && nt >= 1)
            problems{end+1} = sprintf('%s: x, y, t deben tener el mismo largo (>= 1); tienen %d, %d y %d.', tr.id, nx, ny, nt); %#ok<AGROW>
            continue
        end
        n(k) = nt;
        for q = 1:nA
            v = tr.arena.(sch.arena{q});
            if ~(isnumeric(v) && isscalar(v))
                problems{end+1} = sprintf('%s: arena.%s debe ser un numero escalar.', tr.id, sch.arena{q}); %#ok<AGROW>
            else
                arenaM(k, q) = double(v);
            end
        end
        origen{k} = a_texto(tr.origin_record);
    end
    if ~isempty(problems)
        error('write_concat_dataset_v1:invalid', 'Se detiene SIN escribir nada. Problemas:\n  %s', strjoin(problems(1:min(10, numel(problems))), sprintf('\n  ')));
    end

    %% ---- 2. Armado ----------------------------------------------------------------------
    maxLen = max(n);
    data = NaN(maxLen, 3 * N);
    header = cell(2, 3 * N);
    for k = 1:N
        tr = T(k);
        c = 3 * (k - 1) + (1:3);
        data(1:n(k), c(1)) = double(tr.x(:));
        data(1:n(k), c(2)) = double(tr.y(:));
        data(1:n(k), c(3)) = double(tr.t(:));
        header{1, c(1)} = tr.id;
        header{1, c(2)} = logical(tr.probe);
        header{1, c(3)} = arenaM(k, :);
        header{2, c(1)} = n(k);
        header{2, c(2)} = [tr.mouse tr.day tr.trial];
        header{2, c(3)} = origen{k};
    end
    descr = ['data = [x y t] de cada trayectoria, 3 columnas por trayectoria (la k ocupa 3k-2, 3k-1, 3k); filas despues de n_muestras = NaN (relleno). ' ...
             'header = 2 x 3N celdas: fila 1 = id | probe | arena [' strjoin(sch.arena, ' ') ']; fila 2 = n muestras | [raton dia ensayo] | registro en el original.'];
    info = struct('dataset_code', ds.code, 'dataset_name', ds.name, 'importer', '', 'formato_estandar', sch.version, ...
                  'formato_concatenado', cfg.version, 'creado', datestr(now, 'yyyy-mm-dd HH:MM:SS'), 'n_trayectorias', N, ... %#ok<TNOW1,DATST>
                  'orden', 'grupo (WT primero), cepa, raton, dia, ensayo', 'descripcion', descr);
    if isfield(ds, 'importer'), info.importer = a_texto(ds.importer); end

    S = struct();
    S.data = data;
    S.header = header;
    S.ids = ids;
    S.group = {T.group}';
    S.strain = {T.strain}';
    S.probe = logical([T.probe]');
    S.mouse = [T.mouse]';
    S.day = [T.day]';
    S.trial = [T.trial]';
    S.n_muestras = n;
    S.arena = arenaM;
    S.origin_record = origen;
    S.info = info;

    outDir = fullfile(dataDir, cfg.dir_concat, ds.name);
    if ~exist(outDir, 'dir')
        [ok, msg] = mkdir(outDir);
        if ~ok, error('write_concat_dataset_v1:mkdir', 'No se pudo crear la carpeta %s: %s', outDir, msg); end
    end
    fileFinal = fullfile(outDir, sprintf(cfg.archivo, ds.code));
    fileTmp   = fullfile(outDir, ['TMP_' sprintf(cfg.archivo, ds.code)]);
    existia = exist(fileFinal, 'file') == 2;
    bytes = numel(data) * 8;
    if bytes > cfg.max_bytes, fmt = '-v7.3'; else, fmt = '-v7'; end

    %% ---- 3. Escritura (temporal) y relectura ------------------------------------------------
    fprintf('Escribiendo el archivo concatenado (%d trayectorias, %d filas x %d columnas, %.1f MB)...\n', N, maxLen, 3 * N, bytes / 1e6);
    save(fileTmp, '-struct', 'S', fmt);
    V = load(fileTmp);
    bad = '';
    if ~isequal(size(V.data), size(data)) || ~isequal(size(V.header), size(header))
        bad = 'las dimensiones de data o header no coinciden';
    elseif ~isequal(V.ids, ids) || ~isequal(V.n_muestras, n)
        bad = 'ids o n_muestras no coinciden';
    else
        for k = 1:N
            tr = T(k);
            c = 3 * (k - 1) + (1:3);
            blk = V.data(1:n(k), c);
            ref = [double(tr.x(:)), double(tr.y(:)), double(tr.t(:))];
            if ~same_nan(blk, ref)
                bad = sprintf('%s: x, y o t distintos a los de memoria', tr.id); break
            end
            if n(k) < maxLen && any(any(~isnan(V.data(n(k) + 1:end, c))))
                bad = sprintf('%s: el relleno posterior no es NaN', tr.id); break
            end
            if ~strcmp(V.header{1, c(1)}, tr.id) || V.header{1, c(2)} ~= logical(tr.probe) || ~same_nan(V.header{1, c(3)}, arenaM(k, :)) ...
                    || V.header{2, c(1)} ~= n(k) || ~isequal(V.header{2, c(2)}, [tr.mouse tr.day tr.trial]) || ~strcmp(V.header{2, c(3)}, origen{k})
                bad = sprintf('%s: el header no coincide', tr.id); break
            end
        end
    end
    if ~isempty(bad)
        delete(fileTmp);
        error('write_concat_dataset_v1:verify', 'Fallo la verificacion del archivo concatenado (%s). Se borro el temporal; no se toco ningun archivo anterior.', bad);
    end
    [st, msg] = movefile(fileTmp, fileFinal, 'f');
    if ~st, error('write_concat_dataset_v1:move', 'No se pudo renombrar a %s: %s', fileFinal, msg); end
    fprintf('  Verificacion OK: %d trayectorias; %s%s\n', N, fileFinal, ternario(existia, ' (reemplazo el de una corrida anterior)', ''));

    %% ---- 4. LEEME ---------------------------------------------------------------------------
    fileTxt = fullfile(outDir, sprintf(cfg.leeme, ds.code));
    fid = fopen(fileTxt, 'w');
    if fid < 0
        warning('write_concat_dataset_v1:leeme', 'No pude escribir %s (el .mat si quedo bien).', fileTxt);
    else
        fprintf(fid, 'ARCHIVO CONCATENADO DEL DATASET %s (%s)\n\n', ds.name, ds.code);
        fprintf(fid, 'Archivo : %s\nCreado  : %s\nImportador: %s\nTrayectorias: %d | filas: %d | columnas: %d\nOrden   : %s\n\n', ...
            sprintf(cfg.archivo, ds.code), info.creado, info.importer, N, maxLen, 3 * N, info.orden);
        fprintf(fid, 'Se carga con:  S = load(''%s'');\n\n', sprintf(cfg.archivo, ds.code));
        fprintf(fid, 'S.data    : matriz numerica; la trayectoria k ocupa las columnas 3k-2, 3k-1, 3k = x, y, t.\n');
        fprintf(fid, '            Despues de la ultima muestra de cada trayectoria hay NaN de relleno; el largo real es S.n_muestras(k).\n');
        fprintf(fid, '            Ejemplo (trayectoria k):  c = 3*(k-1)+(1:3);  XYT = S.data(1:S.n_muestras(k), c);\n');
        fprintf(fid, 'S.header  : celdas de 2 x 3N. Para la trayectoria k (columnas c1, c2, c3 = 3k-2, 3k-1, 3k):\n');
        fprintf(fid, '              fila 1: c1 = id | c2 = probe (true/false) | c3 = arena [%s]\n', strjoin(sch.arena, ' '));
        fprintf(fid, '              fila 2: c1 = numero de muestras | c2 = [raton dia ensayo] | c3 = registro en el original\n');
        fprintf(fid, 'Tambien en vectores: S.ids, S.group, S.strain, S.probe, S.mouse, S.day, S.trial, S.n_muestras, S.arena (N x %d), S.origin_record.\n', nA);
        fprintf(fid, 'x, y, t estan en las mismas unidades que los .mat por trayectoria (x, y en las unidades del dataset estandar, t en segundos).\n');
        fprintf(fid, 'La fuente de verdad son los .mat por trayectoria; este archivo es una copia concatenada.\n');
        fclose(fid);
    end

    res.file = fileFinal;
    res.n_trials = N;
    res.n_rows = maxLen;
    res.n_cols = 3 * N;
    res.bytes = bytes;
end

function s = a_texto(v)
% convierte lo que venga (char, string, cell) en un texto de una linea
    if iscell(v), v = strjoin(cellfun(@a_texto, v(:)', 'UniformOutput', false), '; '); end
    if isstring(v), v = strjoin(cellstr(v(:)'), '; '); end
    if isnumeric(v) || islogical(v), v = num2str(v(:)'); end
    s = char(v);
    s = s(:)';
end

function tf = same_nan(a, b)
% igualdad exacta tratando NaN == NaN
    tf = isequal(size(a), size(b)) && isequal(isnan(a), isnan(b)) && all(a(~isnan(a)) == b(~isnan(b)));
end

function r = ternario(cond, a, b)
    if cond, r = a; else, r = b; end
end
