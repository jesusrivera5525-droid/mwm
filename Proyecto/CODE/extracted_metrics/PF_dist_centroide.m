function T = PF_dist_centroide(archivo, perfil)
%PF_DIST_CENTROIDE  Distancia al centroide del camino (dispersion).
%
%   QUE MIDE
%     Promedio de la distancia de cada punto al centroide (media de X, media de Y) de la trayectoria. Unidad: cm.
%     Pequena = nado concentrado en una zona.
%
%   USO
%     T = PF_dist_centroide('RT-B6-06-01-01.mat')          archivo .mat (si esta en la carpeta actual o en el path basta el nombre)
%     T = PF_dist_centroide(archivo, 'PF')                 fuerza la arena de Pathfinder (PF_estandarizar_arena)
%     T = PF_dist_centroide(archivo, 'RT')                 fuerza la arena de las pruebas (RT_estandarizar_arena)
%     Sin segundo argumento ('auto'): si el id del archivo empieza con 'RT' usa la arena RT; si no, la de Pathfinder.
%   DEVUELVE  una tabla de 1 fila con las columnas  id  y  Distance_to_swim_path_centroid.
%   USADA EN LA CASCADA DE PATHFINDER
%     Focal Search (< 30 % del radio de la alberca).

    if nargin < 2, perfil = 'auto'; end

    % Paso 1: leer el ensayo y dejarlo en cm con el centro de la alberca en (0,0)
    D = PF_estandarizar_arena(archivo, perfil);

    if D.n == 0                                           % ensayo sin ninguna muestra con posicion
        T = table({D.id}, NaN, 'VariableNames', {'id', 'Distance_to_swim_path_centroid'});
        return
    end

    % Paso 2: centroide = promedio de X y promedio de Y; luego distancia de cada punto a el y promedio
    v = mean(hypot(D.X - mean(D.X), D.Y - mean(D.Y)));

    % Paso final: entregar el resultado en una tabla de una fila
    T = table({D.id}, v, 'VariableNames', {'id', 'Distance_to_swim_path_centroid'});
end
