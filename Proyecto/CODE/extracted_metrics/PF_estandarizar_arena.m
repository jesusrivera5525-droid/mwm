function D = PF_estandarizar_arena(archivo, perfil)
%PF_ESTANDARIZAR_ARENA  Lleva un ensayo del formato .mat homogeneizado a la ARENA ESTANDAR DE PATHFINDER.
%
%   D = PF_estandarizar_arena('RT-B6-06-01-01.mat')
%
%   QUE HACE, PASO POR PASO
%     1) Abre el .mat y toma las variables x, y, t, id y el struct 'arena' (cx, cy, r, goal_x, goal_y).
%     2) Calcula la escala para pasar de las unidades del archivo a centimetros:
%            escala = diametro_estandar / (2 * arena.r)
%        (tus archivos PF y RT ya vienen en cm y con su arena.r real: la escala debe salir 1; se ve en D.escala)
%     3) Convierte la trayectoria a cm con el centro de la alberca en (0,0):
%            X = (x - arena.cx) * escala          Y = (y - arena.cy) * escala
%     4) Coloca la plataforma en ((goal_x - cx)*escala, (goal_y - cy)*escala).
%     5) Le pone a la arena los PARAMETROS ESTANDAR de este perfil (bloque de abajo).
%   Los tiempos t se dejan tal cual (segundos). Se descartan los puntos con datos faltantes (NaN).
%   Los parametros de la arena de Pathfinder estan en el bloque PARAMETROS de abajo: ahi se editan.
%   Alberca: 100 cm, la de los archivos PF (arena.r = 50 cm). Con otro diametro la escala dejaria de ser 1 y los datos se estirarian.
%   DEVUELVE  D con los campos:
%     D.id       texto con el id del ensayo          D.X, D.Y, D.T   columnas (cm, cm, s)
%     D.n        numero de puntos                    D.escala        cm por unidad del archivo
%     D.A        arena: goal [x y], centre [0 0], maze_diam, goal_diam, corridor_width, chaining_radius, thigmo_zone
%
%   PERFIL (segundo argumento, opcional)
%     'auto'  (por defecto)  si el id empieza con 'RT' se usa RT_estandarizar_arena; si empieza con 'RD' (RODA), RD_estandarizar_arena;
%                            si empieza con 'PF' o no hay id, esta funcion; con cualquier otro prefijo (VC, CD...), GEN_estandarizar_arena.
%     'PF'                   fuerza la arena de Pathfinder.
%     'RT'                   fuerza RT_estandarizar_arena (alberca de 300 cm, plataforma de 11 cm).
%     'RD'                   fuerza RD_estandarizar_arena (RODA: alberca de 200 cm, plataforma de 12 cm).
%     'GEN'                  fuerza GEN_estandarizar_arena (usa la alberca y la plataforma del propio archivo, sin reescalar).
    if nargin < 2 || isempty(perfil), perfil = 'auto'; end

    % Paso 0: si lo que llega YA es un ensayo estandarizado (D), se devuelve tal cual. Asi, al correr varias metricas sobre
    %         el mismo archivo, se puede leer una sola vez:  D = PF_estandarizar_arena(ruta);  PF_ipe(D);  PF_pct_anillo(D); ...
    if isstruct(archivo) && all(isfield(archivo, {'X', 'Y', 'T', 'A', 'id'}))
        D = archivo;
        return
    end
    modo = lower(char(perfil));
    if ~any(strcmp(modo, {'auto', 'pf', 'rt', 'rd', 'gen'}))
        error('PF_estandarizar_arena:perfil', 'Perfil desconocido. Usa ''auto'', ''PF'', ''RT'', ''RD'' o ''GEN''.');
    end
    if ~strcmp(modo, 'pf')
        if strcmp(modo, 'auto'), idArchivo = leer_id(archivo); else, idArchivo = ''; end
        if strcmp(modo, 'rt') || strncmpi(idArchivo, 'RT', 2)
            D = RT_estandarizar_arena(archivo);
            return
        end
        if strcmp(modo, 'rd') || strncmpi(idArchivo, 'RD', 2)
            D = RD_estandarizar_arena(archivo);
            return
        end
        if strcmp(modo, 'gen') || (~isempty(idArchivo) && ~strncmpi(idArchivo, 'PF', 2))
            D = GEN_estandarizar_arena(archivo);          % dataset sin perfil propio: se usa la geometria del archivo
            return
        end
    end

    % ============================ PARAMETROS (edita aqui) ============================
    P.maze_diam       = 100;   % diametro de la alberca en cm: la de tus archivos PF (arena.r = 50 cm); con otro valor los datos se reescalarian
    P.goal_diam       = 9;     % diametro de la plataforma en cm (tabla de datasets del proyecto: 9)
    P.corridor_width  = 40;    % ancho TOTAL del corredor angular en grados (valor por defecto de Pathfinder: 40, o sea +/- 20)
    P.chaining_radius = 25;    % ancho del anillo de chaining en cm (por defecto de Pathfinder: 25)
    P.thigmo_zone     = 15;    % ancho de la zona de thigmotaxis desde la pared en cm (por defecto de Pathfinder: 15);
                               % la zona de pared "chica" es la mitad de este valor
    % =================================================================================

    % Paso 1 y 2: leer el archivo y calcular la escala (cm por unidad del archivo)
    S = leer_archivo(archivo);
    escala = P.maze_diam / (2 * S.arena.r);

    % Paso 3: trayectoria en cm con el centro de la alberca en (0,0)
    D.id     = S.id;
    D.X      = (S.x - S.arena.cx) * escala;
    D.Y      = (S.y - S.arena.cy) * escala;
    D.T      = S.t;
    D.n      = numel(D.X);
    D.escala = escala;

    % Paso 4 y 5: plataforma y parametros estandar de la arena
    D.A = struct('goal', [(S.arena.goal_x - S.arena.cx) * escala, (S.arena.goal_y - S.arena.cy) * escala], ...
                 'centre', [0 0], ...
                 'maze_diam', P.maze_diam, 'goal_diam', P.goal_diam, ...
                 'corridor_width', P.corridor_width, 'chaining_radius', P.chaining_radius, 'thigmo_zone', P.thigmo_zone);
end

function S = leer_archivo(archivo)
% Lee el .mat (o acepta un struct ya leido) y valida que tenga lo necesario.
    if isstruct(archivo)
        R = archivo;
    else
        archivo = char(archivo);
        if ~exist(archivo, 'file') && exist([archivo '.mat'], 'file')
            archivo = [archivo '.mat'];                   % permite escribir el nombre sin extension
        end
        if ~exist(archivo, 'file')
            error('PF_estandarizar_arena:archivo', 'No encuentro el archivo "%s". Ponlo en la carpeta actual o agrega su carpeta al path.', archivo);
        end
        R = load(archivo);
    end
    requeridas = {'x', 'y', 't', 'arena'};
    for k = 1:numel(requeridas)
        if ~isfield(R, requeridas{k})
            error('PF_estandarizar_arena:campo', 'Al archivo le falta la variable "%s".', requeridas{k});
        end
    end
    campos = {'cx', 'cy', 'r', 'goal_x', 'goal_y'};
    for k = 1:numel(campos)
        if ~isfield(R.arena, campos{k})
            error('PF_estandarizar_arena:arena', 'El struct arena no tiene el campo "%s".', campos{k});
        end
    end
    x = double(R.x(:)); y = double(R.y(:)); t = double(R.t(:));
    ok = ~(isnan(x) | isnan(y) | isnan(t));              % descartar puntos perdidos
    S.x = x(ok); S.y = y(ok); S.t = t(ok);
    S.arena = R.arena;
    if isfield(R, 'id')
        S.id = char(R.id);
        S.id = S.id(:).';
    else
        S.id = '';
    end
    if isempty(S.x)
        warning('PF_estandarizar_arena:vacio', 'El ensayo "%s" no tiene muestras con posicion: sus metricas daran NaN.', S.id);
    end
end

function id = leer_id(archivo)
% Devuelve solo el id del ensayo (texto) para decidir el perfil en modo 'auto'.
    if isstruct(archivo)
        R = archivo;
    else
        archivo = char(archivo);
        if ~exist(archivo, 'file') && exist([archivo '.mat'], 'file')
            archivo = [archivo '.mat'];
        end
        if ~exist(archivo, 'file')
            error('PF_estandarizar_arena:archivo', 'No encuentro el archivo "%s". Ponlo en la carpeta actual o agrega su carpeta al path.', archivo);
        end
        R = load(archivo, 'id');
    end
    if isfield(R, 'id'), id = char(R.id); id = id(:).'; else, id = ''; end
end
