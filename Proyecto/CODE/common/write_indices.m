function write_indices(T, ds, dataDir)
% WRITE_INDICES  Escribe en DATA/ALL_ADAPTED_RAW_DATA/INDICE/:
%     INDICE_POR_DATASET/INDICE_<nombre>.txt   lista de IDs convertidos y verificados
%     INDICE_MASTER.txt                        como leer los IDs + datasets registrados
%   El INDICE_MASTER se vuelve a generar completo cada vez, leyendo los indices
%   de todos los datasets que existan.

sch  = standard_schema();
idir = fullfile(dataDir, sch.dir_all, sch.dir_index);
ddir = fullfile(idir, sch.dir_index_ds);
for d = {idir, ddir}
    if ~exist(d{1}, 'dir')
        [ok, msg] = mkdir(d{1});
        if ~ok, error('write_indices:mkdir', 'No se pudo crear %s: %s', d{1}, msg); end
    end
end

%% ---- INDICE_<nombre>.txt ------------------------------------------------------------------------------
nWT = nnz(strcmp({T.group}, 'WT'));
nOT = nnz(strcmp({T.group}, 'OTHER'));
f = fullfile(ddir, ['INDICE_' ds.name '.txt']);
fid = fopen(f, 'w');
if fid < 0, error('write_indices:open', 'No se pudo abrir %s', f); end
fprintf(fid, 'INDICE DEL DATASET %s\n', ds.name);
fprintf(fid, 'CODIGO: %s\n', ds.code);
fprintf(fid, 'NOMBRE: %s\n', ds.name);
fprintf(fid, 'FUENTE: %s\n', ds.source_rel);
fprintf(fid, 'GENERADO: %s\n', datestr(now, 31));
fprintf(fid, 'REGISTROS_EN_ORIGINAL: %d\n', ds.n_source_records);
fprintf(fid, 'TRAYECTORIAS_CONVERTIDAS: %d\n', numel(T));
fprintf(fid, 'WT: %d\n', nWT);
fprintf(fid, 'OTHER: %d\n', nOT);
fprintf(fid, '\n');
fprintf(fid, 'Cada linea es un ID (DATASET-CEPA-RATON-DIA-ENSAYO; ver INDICE_MASTER.txt).\n');
fprintf(fid, 'Solo aparecen trayectorias cuyo archivo se escribio, se volvio a leer y coincide\n');
fprintf(fid, 'exactamente con lo convertido (en %s y en %s).\n', sch.dir_raw, sch.dir_all);
for g = 1:numel(sch.groups)
    grp = sch.groups{g};
    ids = {T(strcmp({T.group}, grp)).id};
    fprintf(fid, '\n=== %s (%d) ===\n', grp, numel(ids));
    if isempty(ids), fprintf(fid, '(ninguna)\n'); end
    for k = 1:numel(ids), fprintf(fid, '%s\n', ids{k}); end
end
fclose(fid);

%% ---- INDICE_MASTER.txt ------------------------------------------------------------------------------------
rows = {};
L = dir(fullfile(ddir, 'INDICE_*.txt'));
for k = 1:numel(L)
    ff = fullfile(ddir, L(k).name);
    rows(end+1, :) = {read_kv(ff, 'CODIGO'), read_kv(ff, 'NOMBRE'), read_kv(ff, 'WT'), ...
                      read_kv(ff, 'OTHER'), read_kv(ff, 'TRAYECTORIAS_CONVERTIDAS'), L(k).name}; %#ok<AGROW>
end

M = {};
M{end+1} = 'INDICE_MASTER - COMO LEER LOS IDENTIFICADORES Y LOS ARCHIVOS';
M{end+1} = repmat('=', 1, 60);
M{end+1} = sprintf('Actualizado: %s   |   Formato estandar %s', datestr(now, 31), sch.version);
M{end+1} = '';
M{end+1} = '1. EL IDENTIFICADOR (ID)';
M{end+1} = '   Formato: DATASET-CEPA-RATON-DIA-ENSAYO';
M{end+1} = '';
M{end+1} = '   RT-B6-09-01-01';
M{end+1} = '   |  |  |  |  +-- ensayo (trial) dentro del dia';
M{end+1} = '   |  |  |  +----- dia';
M{end+1} = '   |  |  +-------- numero de raton, tal como lo numera el dataset original';
M{end+1} = '   |  +------------ cepa (B6 = C57BL/6, D2 = DBA/2, ...)';
M{end+1} = '   +--------------- codigo del dataset (RT = Rtrack, PF = Pathfinder, ...)';
M{end+1} = '';
M{end+1} = '   Cada ID es unico y es tambien el nombre del archivo: RT-B6-09-01-01.mat';
M{end+1} = '   El numero de raton puede repetirse entre cepas (B6-09 y D2-09 son animales distintos).';
M{end+1} = '';
M{end+1} = '2. DONDE ESTAN LOS ARCHIVOS (carpeta DATA)';
M{end+1} = sprintf('   %s/<dataset>/', sch.dir_original);
M{end+1} = '        Datos ORIGINALES tal como se descargaron (sin modificar); de aqui leen los importadores.';
M{end+1} = sprintf('   %s/<WT|OTHER>/<id>.mat', sch.dir_all);
M{end+1} = '        TODAS las trayectorias de todos los datasets, ya homogeneizadas (formato identico).';
M{end+1} = '        WT = ratones C57BL/6;  OTHER = cualquier otra cepa.';
M{end+1} = sprintf('   %s/DATA_<dataset>/<WT|OTHER>/<raton>/<dia>/<id>.mat', sch.dir_raw);
M{end+1} = '        Las mismas trayectorias, ordenadas por dataset > grupo > raton > dia.';
M{end+1} = sprintf('   %s/Metadatos_<dataset>/', sch.dir_meta);
M{end+1} = '        Tablas (.csv) y LEEME de cada dataset: rutas, archivo original, cepas, ratones.';
M{end+1} = sprintf('   %s/%s/INDICE_<dataset>.txt', sch.dir_all, [sch.dir_index '/' sch.dir_index_ds]);
M{end+1} = '        Lista de IDs convertidos de cada dataset.';
M{end+1} = '';
M{end+1} = '3. QUE CONTIENE CADA ARCHIVO .mat (igual en todos los datasets)';
M{end+1} = '   load(''RT-B6-09-01-01.mat'') crea:';
M{end+1} = '     id     texto, igual al nombre del archivo sin .mat';
M{end+1} = '     probe  true/false (ensayo probe segun el dataset original)';
M{end+1} = '     t      tiempo en segundos desde el inicio del ensayo (columna)';
M{end+1} = '     x, y   posicion, en las unidades del dataset original (columnas)';
M{end+1} = '     arena  cx, cy, r (arena) y goal_x, goal_y, goal_r (plataforma)';
M{end+1} = '   t(k), x(k) y y(k) son siempre la misma muestra. Muestra sin posicion = NaN en x e y.';
M{end+1} = '   Las unidades de x, y pueden cambiar entre datasets: estan en el LEEME de cada dataset.';
M{end+1} = '';
M{end+1} = '4. DATASETS REGISTRADOS (se actualiza solo en cada importacion)';
if isempty(rows)
    M{end+1} = '   (ninguno)';
else
    M{end+1} = sprintf('   %-8s %-16s %6s %7s %7s   %s', 'CODIGO', 'NOMBRE', 'WT', 'OTHER', 'TOTAL', 'INDICE');
    for k = 1:size(rows, 1)
        M{end+1} = sprintf('   %-8s %-16s %6s %7s %7s   %s/%s', rows{k, 1}, rows{k, 2}, rows{k, 3}, rows{k, 4}, rows{k, 5}, ...
                           sch.dir_index_ds, rows{k, 6}); %#ok<AGROW>
    end
end

f = fullfile(idir, 'INDICE_MASTER.txt');
fid = fopen(f, 'w');
if fid < 0, error('write_indices:open', 'No se pudo abrir %s', f); end
for k = 1:numel(M), fprintf(fid, '%s\n', M{k}); end
fclose(fid);
fprintf('  Indices escritos en %s\n', idir);
end

function v = read_kv(file, key)
% lee "CLAVE: valor" del encabezado (hasta la primera linea vacia)
v = '?';
fid = fopen(file, 'r');
if fid < 0, return; end
while true
    ln = fgetl(fid);
    if ~ischar(ln) || isempty(strtrim(ln)), break; end
    tok = regexp(ln, ['^' key ': (.*)$'], 'tokens', 'once');
    if ~isempty(tok), v = strtrim(tok{1}); break; end
end
fclose(fid);
end
