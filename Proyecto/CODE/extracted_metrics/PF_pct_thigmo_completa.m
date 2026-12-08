function T = PF_pct_thigmo_completa(archivo, perfil)
%PF_PCT_THIGMO_COMPLETA  Fraccion de puntos en la zona de pared COMPLETA.
%
%   QUE MIDE
%     Zona completa = ancho thigmo_zone (15 cm) pegado a la pared.
%     Resultado: FRACCION de 0 a 1.
%
%   USO
%     T = PF_pct_thigmo_completa('RT-B6-06-01-01.mat')          archivo .mat (si esta en la carpeta actual o en el path basta el nombre)
%     T = PF_pct_thigmo_completa(archivo, 'PF')                 fuerza la arena de Pathfinder (PF_estandarizar_arena)
%     T = PF_pct_thigmo_completa(archivo, 'RT')                 fuerza la arena de las pruebas (RT_estandarizar_arena)
%     Sin segundo argumento ('auto'): si el id del archivo empieza con 'RT' usa la arena RT; si no, la de Pathfinder.
%   DEVUELVE  una tabla de 1 fila con las columnas  id  y  Percent_in_full_thigmotaxis_zone.
%   USADA EN LA CASCADA DE PATHFINDER
%     Thigmotaxis (>= 65 %).

    if nargin < 2, perfil = 'auto'; end

    % Paso 1: leer el ensayo y dejarlo en cm con el centro de la alberca en (0,0)
    D = PF_estandarizar_arena(archivo, perfil);

    if D.n == 0                                           % ensayo sin ninguna muestra con posicion
        T = table({D.id}, NaN, 'VariableNames', {'id', 'Percent_in_full_thigmotaxis_zone'});
        return
    end

    % Paso 2: radio de la alberca y distancia de cada punto al centro
    R  = D.A.maze_diam / 2;
    dc = hypot(D.X - D.A.centre(1), D.Y - D.A.centre(2));

    % Paso 3: fraccion de puntos mas lejos del centro que (R - ancho), es decir, dentro de la banda completa
    v = sum(dc > (R - D.A.thigmo_zone)) / D.n;

    % Paso final: entregar el resultado en una tabla de una fila
    T = table({D.id}, v, 'VariableNames', {'id', 'Percent_in_full_thigmotaxis_zone'});
end
