function sch = standard_schema()
% STANDARD_SCHEMA  Define el formato estandar (version 2.0).
%
%   Es la UNICA definicion del formato: todas las demas funciones de common/
%   la usan, asi todos los datasets terminan con exactamente la misma estructura.
%   NO MODIFICAR salvo que se decida cambiar el formato para TODOS los datasets
%   (en ese caso, subir la version y volver a generar todo).

sch.version = '2.0';

% Grupos de cepa
sch.groups = {'WT', 'OTHER'};

% Cada archivo de trayectoria (.mat) contiene SOLO estas variables:
sch.trial_vars = {'id', 'probe', 't', 'x', 'y', 'arena'};

% Campos de la variable 'arena' (geometria del laberinto en ESE ensayo),
% en las mismas unidades que x e y:
sch.arena = {'cx', 'cy', 'r', 'goal_x', 'goal_y', 'goal_r'};

% Identificador:  DATASET-CEPA-RATON-DIA-ENSAYO   (ej. RT-B6-09-01-01)
sch.id_format      = '%s-%s-%02d-%02d-%02d';
sch.id_pattern     = '^[A-Z0-9]+-[A-Z0-9]+-[0-9]{2,}-[0-9]{2,}-[0-9]{2,}$';
sch.mouse_format   = '%s-%s-%02d';          % carpeta de raton, ej. RT-B6-09
sch.day_format     = '%s-%s-%02d-%02d';     % carpeta de dia,   ej. RT-B6-09-01
sch.name_pattern   = '^[A-Za-z0-9]+$';      % nombre del dataset (para carpetas/archivos)
sch.code_pattern   = '^[A-Z0-9]+$';         % codigo del dataset y de cepa en el ID

% Carpetas (dentro de DATA). Los NOMBRES de carpeta se definen SOLO aqui: ningun otro
% archivo debe escribirlos a mano (cambiarlos aqui no cambia el formato 2.0 de los .mat).
sch.dir_original = 'ORIGINAL_RAW_DATA';          % datos originales tal como se descargaron; los importadores LEEN de aqui (<dataset>/...)
sch.dir_raw      = 'DATASET_ADAPTED_RAW_DATA';   % datos adaptados al formato estandar, ordenados por dataset
sch.dir_all      = 'ALL_ADAPTED_RAW_DATA';       % los mismos adaptados, todos juntos (WT / OTHER) + indices
sch.dir_meta     = 'METADATA_DATASETS';          % tablas de metadatos y LEEME de cada dataset
sch.dir_index    = 'INDICE';
sch.dir_index_ds = 'INDICE_POR_DATASET';

end
