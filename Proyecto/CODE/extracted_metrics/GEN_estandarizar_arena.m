function D = GEN_estandarizar_arena(archivo)
%GEN_ESTANDARIZAR_ARENA  Arena GENERICA: usa la alberca y la plataforma que trae el propio archivo (para datasets sin perfil propio: VC, CD...).
%
%   D = GEN_estandarizar_arena('CD-B6-985-01-01.mat')
%
%   QUE HACE, PASO POR PASO
%     1) Abre el .mat y toma las variables x, y, t, id y el struct 'arena' (cx, cy, r, goal_x, goal_y).
%     2) Calcula la escala para pasar de las unidades del archivo a centimetros:
%            escala = 1  (el archivo ya esta en cm)
%        (en este perfil el diametro estandar es el propio 2 * arena.r, asi que la escala es siempre 1; se ve en D.escala)
%     3) Convierte la trayectoria a cm con el centro de la alberca en (0,0):
%            X = (x - arena.cx) * escala          Y = (y - arena.cy) * escala
%     4) Coloca la plataforma en ((goal_x - cx)*escala, (goal_y - cy)*escala).
%     5) Le pone a la arena los PARAMETROS ESTANDAR de este perfil (bloque de abajo).
%   Los tiempos t se dejan tal cual (segundos). Se descartan los puntos con datos faltantes (NaN).
%   NOTA: aqui NO se reescala nada: maze_diam = 2 * arena.r y goal_diam = 2 * arena.goal_r salen del archivo, asi que la escala sale 1
%   (si la alberca o la plataforma estan mal, se corrigen en el importador, no aqui). Corredor, anillo de chaining y zona de thigmotaxis
%   usan los valores por defecto de Pathfinder, igual que los perfiles RT y RD.
%   DEVUELVE  D con los campos:
%     D.id       texto con el id del ensayo          D.X, D.Y, D.T   columnas (cm, cm, s)
%     D.n        numero de puntos                    D.escala        cm por unidad del archivo
%     D.A        arena: goal [x y], centre [0 0], maze_diam, goal_diam, corridor_width, chaining_radius, thigmo_zone

    % ============================ PARAMETROS (edita aqui) ============================
    P.corridor_width  = 40;    % ancho TOTAL del corredor angular en grados (por defecto de Pathfinder: 40)
    P.chaining_radius = 25;    % ancho del anillo de chaining en cm (por defecto de Pathfinder: 25)
    P.thigmo_zone     = 15;    % ancho de la zona de thigmotaxis desde la pared en cm (por defecto de Pathfinder: 15)
    % =================================================================================

    % Paso 1 y 2: leer el archivo; la alberca y la plataforma salen del propio archivo (escala 1)
    S = leer_archivo(archivo);
    if ~(isfield(S.arena, 'goal_r') && isfinite(S.arena.goal_r) && S.arena.goal_r > 0)
        error('GEN_estandarizar_arena:plataforma', 'El ensayo %s no trae el radio de la plataforma (arena.goal_r), y las metricas lo necesitan.', S.id);
    end
    P.maze_diam = 2 * S.arena.r;
    P.goal_diam = 2 * S.arena.goal_r;
    escala = 1;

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
            error('GEN_estandarizar_arena:archivo', 'No encuentro el archivo "%s". Ponlo en la carpeta actual o agrega su carpeta al path.', archivo);
        end
        R = load(archivo);
    end
    requeridas = {'x', 'y', 't', 'arena'};
    for k = 1:numel(requeridas)
        if ~isfield(R, requeridas{k})
            error('GEN_estandarizar_arena:campo', 'Al archivo le falta la variable "%s".', requeridas{k});
        end
    end
    campos = {'cx', 'cy', 'r', 'goal_x', 'goal_y'};
    for k = 1:numel(campos)
        if ~isfield(R.arena, campos{k})
            error('GEN_estandarizar_arena:arena', 'El struct arena no tiene el campo "%s".', campos{k});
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
        warning('GEN_estandarizar_arena:vacio', 'El ensayo "%s" no tiene muestras con posicion: sus metricas daran NaN.', S.id);
    end
end
