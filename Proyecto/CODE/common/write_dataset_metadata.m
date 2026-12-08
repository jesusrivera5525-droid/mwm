function write_dataset_metadata(T, ds, dataDir)
% WRITE_DATASET_METADATA  Escribe, en DATA/METADATA_DATASETS/Metadatos_<nombre>/:
%     metadatos_<nombre>.csv   una fila por trayectoria: nombre del archivo, rutas, original
%     resumen_<nombre>.csv     una fila por raton: cepa, raton, dias, ensayos, carpeta
%     LEEME_<nombre>.txt       como leer los IDs, cepas, rutas, contenido y notas
%   Las rutas son RELATIVAS a la carpeta DATA y usan "/".
%   T debe venir ordenado (grupo, cepa, raton, dia, ensayo).

sch  = standard_schema();
mdir = fullfile(dataDir, sch.dir_meta, ['Metadatos_' ds.name]);
if ~exist(mdir, 'dir')
    [ok, msg] = mkdir(mdir);
    if ~ok, error('write_dataset_metadata:mkdir', 'No se pudo crear %s: %s', mdir, msg); end
end
N = numel(T);

%% ---- metadatos_<nombre>.csv (una fila por trayectoria) --------------------------------------
f = fullfile(mdir, ['metadatos_' ds.name '.csv']);
fid = open_w(f);
fprintf(fid, 'archivo,probe,ruta_%s,ruta_%s,archivo_raw_original,registro_en_original\n', sch.dir_raw, sch.dir_all);
for k = 1:N
    tr = T(k);
    r1 = [sch.dir_raw '/DATA_' ds.name '/' tr.group '/' ...
          sprintf(sch.mouse_format, tr.dataset, tr.strain, tr.mouse) '/' ...
          sprintf(sch.day_format, tr.dataset, tr.strain, tr.mouse, tr.day) '/' tr.id '.mat'];
    r2 = [sch.dir_all '/' tr.group '/' tr.id '.mat'];
    fprintf(fid, '%s.mat,%d,%s,%s,%s,%s\n', tr.id, double(tr.probe), r1, r2, ds.source_rel, tr.origin_record);
end
fclose(fid);

%% ---- resumen_<nombre>.csv (una fila por raton) ---------------------------------------------------
mice = struct('group', {}, 'strain', {}, 'mouse', {}, 'days', {}, 'n', {});
for k = 1:N
    tr = T(k);
    if isempty(mice) || ~(strcmp(mice(end).group, tr.group) && strcmp(mice(end).strain, tr.strain) && mice(end).mouse == tr.mouse)
        mice(end+1) = struct('group', tr.group, 'strain', tr.strain, 'mouse', tr.mouse, 'days', tr.day, 'n', 1); %#ok<AGROW>
    else
        mice(end).days = [mice(end).days tr.day];
        mice(end).n = mice(end).n + 1;
    end
end
f = fullfile(mdir, ['resumen_' ds.name '.csv']);
fid = open_w(f);
fprintf(fid, 'cepa,raton,n_dias,n_trials,ruta_carpeta\n');
for k = 1:numel(mice)
    m = mice(k);
    fprintf(fid, '%s,%d,%d,%d,%s\n', m.strain, m.mouse, numel(unique(m.days)), m.n, ...
            [sch.dir_raw '/DATA_' ds.name '/' m.group '/' sprintf(sch.mouse_format, ds.code, m.strain, m.mouse)]);
end
fclose(fid);

%% ---- LEEME_<nombre>.txt ---------------------------------------------------------------------------------
L = {};
L{end+1} = sprintf('LEEME - DATASET %s (codigo %s)', ds.name, ds.code);
L{end+1} = repmat('=', 1, 60);
L{end+1} = sprintf('Generado: %s   |   Importador: %s   |   Formato estandar %s', datestr(now, 31), ds.importer, sch.version);
L{end+1} = '';
L{end+1} = '1. ORIGEN';
L{end+1} = sprintf('   Archivo original (raw data): %s', ds.source_rel);
L{end+1} = '   (ruta relativa a la carpeta DATA)';
L{end+1} = sprintf('   Registros leidos del original: %d', ds.n_source_records);
L{end+1} = sprintf('   Trayectorias convertidas y verificadas: %d  (WT: %d, OTHER: %d)', N, nnz(strcmp({T.group}, 'WT')), nnz(strcmp({T.group}, 'OTHER')));
L{end+1} = '';
L{end+1} = '2. COMO LEER EL IDENTIFICADOR';
L{end+1} = '   Formato: DATASET-CEPA-RATON-DIA-ENSAYO';
L{end+1} = '';
L{end+1} = sprintf('   %s', T(1).id);
L{end+1} = '   |  |  |  |  +-- ensayo (trial) dentro del dia';
L{end+1} = '   |  |  |  +----- dia';
L{end+1} = '   |  |  +-------- numero de raton (el mismo numero que trae el dataset original)';
L{end+1} = '   |  +------------ cepa (codigo)';
L{end+1} = sprintf('   +--------------- dataset (%s = %s)', ds.code, ds.name);
L{end+1} = '   El numero de raton se repite entre cepas: B6-09 y D2-09 son animales distintos.';
L{end+1} = '';
L{end+1} = '3. CEPAS, RATONES Y ENSAYOS';
for s = 1:size(ds.strain_table, 1)
    code = ds.strain_table{s, 2};
    sel = strcmp({T.strain}, code);
    if ~any(sel), continue; end
    mm = unique([T(sel).mouse]);
    ms = sprintf('%d, ', mm); ms = ms(1:end-2);
    L{end+1} = sprintf('   Cepa %s (en el original: "%s") -> grupo %s: %d ratones (%s), %d trayectorias.', ...
                       code, ds.strain_table{s, 1}, ds.strain_table{s, 3}, numel(mm), ms, nnz(sel)); %#ok<AGROW>
end
L{end+1} = '   Ensayos por raton: ver resumen_' ;
L{end} = [L{end} ds.name '.csv'];
L{end+1} = '';
L{end+1} = '4. DONDE ESTA CADA COSA (rutas relativas a la carpeta DATA)';
L{end+1} = sprintf('   %s/DATA_%s/<WT|OTHER>/<raton>/<dia>/<id>.mat', sch.dir_raw, ds.name);
L{end+1} = sprintf('        ejemplo: %s/DATA_%s/%s/%s/%s/%s.mat', sch.dir_raw, ds.name, T(1).group, ...
                   sprintf(sch.mouse_format, T(1).dataset, T(1).strain, T(1).mouse), ...
                   sprintf(sch.day_format, T(1).dataset, T(1).strain, T(1).mouse, T(1).day), T(1).id);
L{end+1} = sprintf('   %s/<WT|OTHER>/<id>.mat   (copia identica de todas, todas juntas)', sch.dir_all);
L{end+1} = sprintf('   %s/%s/%s/INDICE_%s.txt   (lista de IDs convertidos)', sch.dir_all, sch.dir_index, sch.dir_index_ds, ds.name);
L{end+1} = sprintf('   %s/Metadatos_%s/   (esta carpeta)', sch.dir_meta, ds.name);
L{end+1} = '';
L{end+1} = '5. QUE CONTIENE CADA ARCHIVO DE TRAYECTORIA (.mat)';
L{end+1} = '   load(''archivo.mat'') crea estas variables:';
L{end+1} = '     id     texto, igual al nombre del archivo sin .mat';
L{end+1} = '     probe  true/false: ensayo marcado como probe por el dataset original';
L{end+1} = '     t      tiempo en segundos desde el inicio del ensayo (columna)';
L{end+1} = '     x, y   posicion (columnas); t(k), x(k), y(k) son la misma muestra';
L{end+1} = '     arena  geometria en ese ensayo: cx, cy, r (centro y radio de la arena);';
L{end+1} = '            goal_x, goal_y, goal_r (centro y radio de la plataforma)';
L{end+1} = '   Cepa, raton, dia y ensayo no se repiten dentro del archivo: se leen del id.';
L{end+1} = '';
L{end+1} = '6. TABLAS DE ESTA CARPETA';
L{end+1} = sprintf('   metadatos_%s.csv : una fila por trayectoria', ds.name);
L{end+1} = sprintf('        archivo, probe, ruta_%s, ruta_%s,', sch.dir_raw, sch.dir_all);
L{end+1} = '        archivo_raw_original (el original de donde sale), registro_en_original (cual registro)';
L{end+1} = sprintf('   resumen_%s.csv   : una fila por raton', ds.name);
L{end+1} = '        cepa, raton, n_dias, n_trials, ruta_carpeta';
L{end+1} = '';
L{end+1} = '7. NOTAS DE ESTE DATASET';
for k = 1:numel(ds.notes)
    L{end+1} = ['   - ' ds.notes{k}]; %#ok<AGROW>
end

f = fullfile(mdir, ['LEEME_' ds.name '.txt']);
fid = open_w(f);
for k = 1:numel(L), fprintf(fid, '%s\n', L{k}); end
fclose(fid);
fprintf('  Metadatos escritos en %s\n', mdir);
end

function fid = open_w(f)
fid = fopen(f, 'w');
if fid < 0, error('write_dataset_metadata:open', 'No se pudo abrir para escribir: %s', f); end
end
