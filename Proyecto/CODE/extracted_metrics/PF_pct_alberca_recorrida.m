function T = PF_pct_alberca_recorrida(archivo, perfil)
%PF_PCT_ALBERCA_RECORRIDA  Cobertura: celdas de la alberca recorridas.
%
%   QUE MIDE
%     Cuenta celdas UNICAS visitadas en una rejilla de 11 x 11 sobre el cuadrado que rodea la alberca (tope 100).
%     No es un porcentaje exacto del area circular: es un conteo de celdas (0 a 100).
%
%   USO
%     T = PF_pct_alberca_recorrida('RT-B6-06-01-01.mat')          archivo .mat (si esta en la carpeta actual o en el path basta el nombre)
%     T = PF_pct_alberca_recorrida(archivo, 'PF')                 fuerza la arena de Pathfinder (PF_estandarizar_arena)
%     T = PF_pct_alberca_recorrida(archivo, 'RT')                 fuerza la arena de las pruebas (RT_estandarizar_arena)
%     Sin segundo argumento ('auto'): si el id del archivo empieza con 'RT' usa la arena RT; si no, la de Pathfinder.
%   DEVUELVE  una tabla de 1 fila con las columnas  id  y  Percent_of_maze_traversed.
%   USADA EN LA CASCADA DE PATHFINDER (valores por defecto del codigo de Pathfinder)
%     Chaining (< 40), Scanning (5 a 20), Random Search (>= 10).

    if nargin < 2, perfil = 'auto'; end

    % Paso 1: leer el ensayo y dejarlo en cm con el centro de la alberca en (0,0)
    D = PF_estandarizar_arena(archivo, perfil);

    if D.n == 0                                           % ensayo sin ninguna muestra con posicion
        T = table({D.id}, NaN, 'VariableNames', {'id', 'Percent_of_maze_traversed'});
        return
    end

    % Paso 2: pasar cada coordenada a un numero de celda (cuadricula de 11 x 11 sobre el cuadrado de la alberca)
    R  = D.A.maze_diam / 2;
    cx = D.A.centre(1); cy = D.A.centre(2);
    spread = abs((cx + R) - (cx - R));                    % ancho del cuadrado = diametro
    nx = redondeo_py(((D.X - abs(cx - R)) / spread) * 10) * 10;
    ny = redondeo_py(((D.Y - abs(cy - R)) / spread) * 10) * 10;

    % Paso 3: contar los pares (columna, fila) distintos = celdas visitadas; tope 100
    v = size(unique([nx ny], 'rows'), 1);
    if v > 100, v = 100; end

    % Paso final: entregar el resultado en una tabla de una fila
    T = table({D.id}, v, 'VariableNames', {'id', 'Percent_of_maze_traversed'});
end

function r = redondeo_py(x)
% Redondea igual que Python 3 (los .5 exactos van al numero PAR mas cercano); el round de MATLAB los manda
% lejos de cero. Se imita a Python para coincidir con el calculo original de Pathfinder.
    r = round(x);
    empate = abs(x - fix(x)) == 0.5;
    r(empate) = 2 * round(x(empate) / 2);
end
