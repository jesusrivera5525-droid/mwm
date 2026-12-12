function T = PF_pct_corredor_mejorado(archivo, perfil)
%PF_PCT_CORREDOR_MEJORADO  Fraccion de puntos dentro del corredor angular MEJORADO (triangulo inicio -> plataforma).
%
%   QUE MIDE
%     El corredor de Pathfinder (PF_pct_corredor) usa atand((y-y0)/(x-x0)): ese angulo no distingue una direccion de su opuesta, asi que el
%     pasillo tambien cuenta lo que queda DETRAS del punto de inicio y mas ALLA de la plataforma. Esta version usa atan2:
%       - Angulo de cada punto respecto a la recta inicio -> plataforma, con signo, envuelto a [-180, 180] grados.
%       - Un punto cuenta si ese angulo esta dentro de +/- (corridor_width/2) grados (40 grados en total por defecto de Pathfinder)
%         Y su proyeccion sobre el eje inicio -> plataforma es <= la distancia inicio -> plataforma.
%     La region valida es un TRIANGULO con el vertice en el inicio, el eje apuntando a la plataforma y el lado opuesto
%     perpendicular al eje, a la altura del CENTRO de la plataforma. Lo de atras del inicio y lo de despues de la meta no cuenta.
%     Reglas de conteo: cuentan todos los puntos EXCEPTO los que coinciden con el inicio (angulo indefinido); el total es el numero de puntos
%     (igual que en PF_pct_corredor). Resultado: FRACCION de 0 a 1.
%     No es una metrica de Pathfinder: es nuestra, y NO esta en el Tabulador.
%
%   USO
%     T = PF_pct_corredor_mejorado('PF-B6-311-01-01.mat')       archivo .mat (si esta en la carpeta actual o en el path basta el nombre)
%     T = PF_pct_corredor_mejorado(archivo, 'PF')               fuerza la arena de Pathfinder (PF_estandarizar_arena)
%     Sin segundo argumento ('auto'): la arena se elige por el prefijo del id, como en las demas PF_*.
%   DEVUELVE  una tabla de 1 fila con las columnas  id  y  Percent_in_angular_corridor_mejorado.

    if nargin < 2, perfil = 'auto'; end

    % Paso 1: leer el ensayo y dejarlo en cm con el centro de la alberca en (0,0)
    D = PF_estandarizar_arena(archivo, perfil);

    if D.n == 0                                           % ensayo sin ninguna muestra con posicion
        T = table({D.id}, NaN, 'VariableNames', {'id', 'Percent_in_angular_corridor_mejorado'});
        return
    end

    % Paso 2: plataforma (meta), punto inicial, distancia y direccion inicio -> meta
    gx = D.A.goal(1); gy = D.A.goal(2);
    sx = D.X(1);      sy = D.Y(1);
    d0 = hypot(gx - sx, gy - sy);
    if ~isfinite(d0) || d0 == 0                           % sin plataforma conocida, o el inicio esta sobre su centro
        T = table({D.id}, NaN, 'VariableNames', {'id', 'Percent_in_angular_corridor_mejorado'});
        return
    end
    a_meta = atan2(gy - sy, gx - sx);                     % radianes
    mitad  = (D.A.corridor_width / 2) * pi / 180;         % semiangulo del corredor en radianes

    % Paso 3: recorrer los puntos y contar los que estan dentro del triangulo
    cuenta = 0;
    for k = 1:D.n
        vx = D.X(k) - sx; vy = D.Y(k) - sy;
        if vx == 0 && vy == 0, continue; end              % el propio inicio: angulo indefinido
        dif  = atan2(vy, vx) - a_meta;
        dif  = atan2(sin(dif), cos(dif));                 % envuelve la diferencia a [-pi, pi]
        proy = vx * cos(a_meta) + vy * sin(a_meta);       % cuanto avanzo sobre el eje inicio -> meta
        if abs(dif) <= mitad && proy <= d0
            cuenta = cuenta + 1;
        end
    end

    % Paso 4: fraccion = puntos dentro / puntos totales
    v = cuenta / D.n;

    % Paso final: entregar el resultado en una tabla de una fila
    T = table({D.id}, v, 'VariableNames', {'id', 'Percent_in_angular_corridor_mejorado'});
end
