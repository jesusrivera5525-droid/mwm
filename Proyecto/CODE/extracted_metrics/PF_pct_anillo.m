function T = PF_pct_anillo(archivo, perfil)
%PF_PCT_ANILLO  Fraccion de puntos dentro del anillo de chaining.
%
%   QUE MIDE
%     Anillo centrado en el centro de la alberca: radio = distancia centro-plataforma, ancho = chaining_radius.
%     Resultado: FRACCION de 0 a 1 (no porcentaje).
%
%   USO
%     T = PF_pct_anillo('RT-B6-06-01-01.mat')          archivo .mat (si esta en la carpeta actual o en el path basta el nombre)
%     T = PF_pct_anillo(archivo, 'PF')                 fuerza la arena de Pathfinder (PF_estandarizar_arena)
%     T = PF_pct_anillo(archivo, 'RT')                 fuerza la arena de las pruebas (RT_estandarizar_arena)
%     Sin segundo argumento ('auto'): si el id del archivo empieza con 'RT' usa la arena RT; si no, la de Pathfinder.
%   DEVUELVE  una tabla de 1 fila con las columnas  id  y  Percent_in_annulus_zone.
%   USADA EN LA CASCADA DE PATHFINDER (valor por defecto del codigo de Pathfinder)
%     Chaining (> 90 %).

    if nargin < 2, perfil = 'auto'; end

    % Paso 1: leer el ensayo y dejarlo en cm con el centro de la alberca en (0,0)
    D = PF_estandarizar_arena(archivo, perfil);

    if D.n == 0                                           % ensayo sin ninguna muestra con posicion
        T = table({D.id}, NaN, 'VariableNames', {'id', 'Percent_in_annulus_zone'});
        return
    end

    % Paso 2: distancia de cada punto al centro y distancia del centro a la plataforma (= radio del anillo)
    dc  = hypot(D.X - D.A.centre(1), D.Y - D.A.centre(2));
    dgc = hypot(D.A.centre(1) - D.A.goal(1), D.A.centre(2) - D.A.goal(2));

    % Paso 3: un punto esta dentro si su distancia al centro cae entre (radio - ancho/2) y (radio + ancho/2)
    dentro = dc >= (dgc - D.A.chaining_radius/2) & dc <= (dgc + D.A.chaining_radius/2);

    % Paso 4: fraccion = puntos dentro / puntos totales
    v = sum(dentro) / D.n;

    % Paso final: entregar el resultado en una tabla de una fila
    T = table({D.id}, v, 'VariableNames', {'id', 'Percent_in_annulus_zone'});
end
