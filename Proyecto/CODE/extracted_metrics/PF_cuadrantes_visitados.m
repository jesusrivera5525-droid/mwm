function T = PF_cuadrantes_visitados(archivo, perfil)
%PF_CUADRANTES_VISITADOS  Cuadrantes visitados.
%
%   QUE MIDE
%     Cuantos de los 4 cuadrantes (definidos desde el CENTRO de la alberca) tuvieron al menos un punto. Resultado: 0 a 4.
%
%   USO
%     T = PF_cuadrantes_visitados('RT-B6-06-01-01.mat')          archivo .mat (si esta en la carpeta actual o en el path basta el nombre)
%     T = PF_cuadrantes_visitados(archivo, 'PF')                 fuerza la arena de Pathfinder (PF_estandarizar_arena)
%     T = PF_cuadrantes_visitados(archivo, 'RT')                 fuerza la arena de las pruebas (RT_estandarizar_arena)
%     Sin segundo argumento ('auto'): si el id del archivo empieza con 'RT' usa la arena RT; si no, la de Pathfinder.
%   DEVUELVE  una tabla de 1 fila con las columnas  id  y  Quadrants_visited.
%   USADA EN LA CASCADA DE PATHFINDER
%     Chaining (los 4 cuadrantes).

    if nargin < 2, perfil = 'auto'; end

    % Paso 1: leer el ensayo y dejarlo en cm con el centro de la alberca en (0,0)
    D = PF_estandarizar_arena(archivo, perfil);

    if D.n == 0                                           % ensayo sin ninguna muestra con posicion
        T = table({D.id}, NaN, 'VariableNames', {'id', 'Quadrants_visited'});
        return
    end

    % Paso 2: para cada cuadrante, hay al menos un punto (any)
    cx = D.A.centre(1); cy = D.A.centre(2);
    q1 = any(D.X >= cx & D.Y >= cy);                      % arriba-derecha
    q2 = any(D.X <  cx & D.Y >= cy);                      % arriba-izquierda
    q3 = any(D.X >= cx & D.Y <  cy);                      % abajo-derecha
    q4 = any(D.X <  cx & D.Y <  cy);                      % abajo-izquierda

    % Paso 3: contar cuantos cuadrantes tuvieron puntos (double convierte verdadero/falso en 1/0)
    v = double(q1) + double(q2) + double(q3) + double(q4);

    % Paso final: entregar el resultado en una tabla de una fila
    T = table({D.id}, v, 'VariableNames', {'id', 'Quadrants_visited'});
end
