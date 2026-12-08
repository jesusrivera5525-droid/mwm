function T = PF_distancia_recorrida(archivo, perfil)
%PF_DISTANCIA_RECORRIDA  Distancia recorrida (longitud del camino).
%
%   QUE MIDE
%     Suma de las distancias entre puntos consecutivos. Unidad: cm.
%     Aqui NO se suma el tramo (0,0)->primer punto que si suma el Pathfinder original (error de los autores).
%
%   USO
%     T = PF_distancia_recorrida('RT-B6-06-01-01.mat')          archivo .mat (si esta en la carpeta actual o en el path basta el nombre)
%     T = PF_distancia_recorrida(archivo, 'PF')                 fuerza la arena de Pathfinder (PF_estandarizar_arena)
%     T = PF_distancia_recorrida(archivo, 'RT')                 fuerza la arena de las pruebas (RT_estandarizar_arena)
%     Sin segundo argumento ('auto'): si el id del archivo empieza con 'RT' usa la arena RT; si no, la de Pathfinder.
%   DEVUELVE  una tabla de 1 fila con las columnas  id  y  Distance_covered.
%   USADA EN LA CASCADA DE PATHFINDER
%     Focal Search (100 a 400 cm), Directed Search (< 400 cm), Thigmotaxis (> 400 cm).

    if nargin < 2, perfil = 'auto'; end

    % Paso 1: leer el ensayo y dejarlo en cm con el centro de la alberca en (0,0)
    D = PF_estandarizar_arena(archivo, perfil);

    if D.n == 0                                           % ensayo sin ninguna muestra con posicion
        T = table({D.id}, NaN, 'VariableNames', {'id', 'Distance_covered'});
        return
    end

    % Paso 2: sumar la longitud de cada paso (Pitagoras sobre la diferencia entre puntos vecinos)
    if D.n < 2
        v = 0;                                            % con un solo punto no hay pasos
    else
        v = sum(hypot(diff(D.X), diff(D.Y)));
    end

    % Paso final: entregar el resultado en una tabla de una fila
    T = table({D.id}, v, 'VariableNames', {'id', 'Distance_covered'});
end
