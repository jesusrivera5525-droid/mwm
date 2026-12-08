function T = PF_ipe(archivo, perfil)
%PF_IPE  IPE (Ideal Path Error).
%
%   QUE MIDE
%     Compara al raton con un nado IDEAL en linea recta desde el inicio hasta la plataforma a la MISMA velocidad media del raton.
%     IPE = (suma de distancias a la plataforma del raton - suma de distancias a la plataforma del nado ideal) x tiempo entre muestras; minimo 0.
%     0 = nado ideal; crece cuanto mas tiempo pasa el raton lejos de la plataforma.
%
%   USO
%     T = PF_ipe('RT-B6-06-01-01.mat')          archivo .mat (si esta en la carpeta actual o en el path basta el nombre)
%     T = PF_ipe(archivo, 'PF')                 fuerza la arena de Pathfinder (PF_estandarizar_arena)
%     T = PF_ipe(archivo, 'RT')                 fuerza la arena de las pruebas (RT_estandarizar_arena)
%     Sin segundo argumento ('auto'): si el id del archivo empieza con 'RT' usa la arena RT; si no, la de Pathfinder.
%   DEVUELVE  una tabla de 1 fila con las columnas  id  y  IPE.
%   USADA EN LA CASCADA DE PATHFINDER (valores por defecto del codigo de Pathfinder)
%     Direct Path (<= 125), Directed Search (<= 1500), Indirect Search (< 300).

    if nargin < 2, perfil = 'auto'; end

    % Paso 1: leer el ensayo y dejarlo en cm con el centro de la alberca en (0,0)
    D = PF_estandarizar_arena(archivo, perfil);

    if D.n == 0                                           % ensayo sin ninguna muestra con posicion
        T = table({D.id}, NaN, 'VariableNames', {'id', 'IPE'});
        return
    end

    % Paso 2: velocidad media del raton = distancia recorrida / duracion
    if D.n < 2, dist = 0; else, dist = sum(hypot(diff(D.X), diff(D.Y))); end
    dur = D.T(end) - D.T(1);
    if dur ~= 0, vel = dist / dur; else, vel = 0; end

    % Paso 3: tiempo entre muestras (si hay un solo punto, 1)
    if D.n < 2, sr = 1; else, sr = dur / (D.n - 1); end

    % Paso 4: simular el nado ideal. Parte a la distancia recta inicio->plataforma y en cada muestra se acerca
    %         (vel * sr) cm; se van sumando sus distancias a la plataforma mientras siga a mas de "tope" cm.
    ideal = hypot(D.A.goal(1) - D.X(1), D.A.goal(2) - D.Y(1));
    tope  = ceil(D.A.goal_diam / 2);                      % radio de la plataforma redondeado hacia arriba
    acum  = 0;                                            % suma de las distancias del nado ideal
    while ideal > tope
        acum  = acum + ideal;
        ideal = ideal - vel * sr;                         % un paso hacia la plataforma
        if acum > 1000000, break; end                     % seguro contra bucle infinito (velocidad 0)
    end

    % Paso 5: suma de las distancias reales del raton a la plataforma
    sumaReal = sum(hypot(D.X - D.A.goal(1), D.Y - D.A.goal(2)));

    % Paso 6: IPE = (real - ideal) x tiempo entre muestras; nunca negativo
    v = (sumaReal - acum) * sr;
    if v < 0, v = 0; end

    % Paso final: entregar el resultado en una tabla de una fila
    T = table({D.id}, v, 'VariableNames', {'id', 'IPE'});
end
