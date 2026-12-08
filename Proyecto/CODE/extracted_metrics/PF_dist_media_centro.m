function T = PF_dist_media_centro(archivo, perfil)
%PF_DIST_MEDIA_CENTRO  Distancia media al centro de la alberca.
%
%   QUE MIDE
%     Promedio de la distancia de cada punto al centro de la alberca. Unidad: cm.
%
%   USO
%     T = PF_dist_media_centro('RT-B6-06-01-01.mat')          archivo .mat (si esta en la carpeta actual o en el path basta el nombre)
%     T = PF_dist_media_centro(archivo, 'PF')                 fuerza la arena de Pathfinder (PF_estandarizar_arena)
%     T = PF_dist_media_centro(archivo, 'RT')                 fuerza la arena de las pruebas (RT_estandarizar_arena)
%     Sin segundo argumento ('auto'): si el id del archivo empieza con 'RT' usa la arena RT; si no, la de Pathfinder.
%   DEVUELVE  una tabla de 1 fila con las columnas  id  y  Average_distance_to_centre_of_maze.
%   USADA EN LA CASCADA DE PATHFINDER
%     Scanning (<= 60 % del radio de la alberca).

    if nargin < 2, perfil = 'auto'; end

    % Paso 1: leer el ensayo y dejarlo en cm con el centro de la alberca en (0,0)
    D = PF_estandarizar_arena(archivo, perfil);

    if D.n == 0                                           % ensayo sin ninguna muestra con posicion
        T = table({D.id}, NaN, 'VariableNames', {'id', 'Average_distance_to_centre_of_maze'});
        return
    end

    % Paso 2: distancia de cada punto al centro (que en la arena estandar es (0,0)) y promedio
    v = mean(hypot(D.X - D.A.centre(1), D.Y - D.A.centre(2)));

    % Paso final: entregar el resultado en una tabla de una fila
    T = table({D.id}, v, 'VariableNames', {'id', 'Average_distance_to_centre_of_maze'});
end
