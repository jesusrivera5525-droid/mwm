function T = PF_dist_media_meta(archivo, perfil)
%PF_DIST_MEDIA_META  Distancia media a la plataforma.
%
%   QUE MIDE
%     Promedio de la distancia de cada punto a la plataforma. Unidad: cm.
%
%   USO
%     T = PF_dist_media_meta('RT-B6-06-01-01.mat')          archivo .mat (si esta en la carpeta actual o en el path basta el nombre)
%     T = PF_dist_media_meta(archivo, 'PF')                 fuerza la arena de Pathfinder (PF_estandarizar_arena)
%     T = PF_dist_media_meta(archivo, 'RT')                 fuerza la arena de las pruebas (RT_estandarizar_arena)
%     Sin segundo argumento ('auto'): si el id del archivo empieza con 'RT' usa la arena RT; si no, la de Pathfinder.
%   DEVUELVE  una tabla de 1 fila con las columnas  id  y  Average_distance_to_goal.
%   USADA EN LA CASCADA DE PATHFINDER
%     Focal Search (< 30 % del radio de la alberca).

    if nargin < 2, perfil = 'auto'; end

    % Paso 1: leer el ensayo y dejarlo en cm con el centro de la alberca en (0,0)
    D = PF_estandarizar_arena(archivo, perfil);

    if D.n == 0                                           % ensayo sin ninguna muestra con posicion
        T = table({D.id}, NaN, 'VariableNames', {'id', 'Average_distance_to_goal'});
        return
    end

    % Paso 2: distancia de cada punto a la plataforma y promedio de todas
    v = mean(hypot(D.X - D.A.goal(1), D.Y - D.A.goal(2)));

    % Paso final: entregar el resultado en una tabla de una fila
    T = table({D.id}, v, 'VariableNames', {'id', 'Average_distance_to_goal'});
end
