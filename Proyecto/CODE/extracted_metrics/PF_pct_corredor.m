function T = PF_pct_corredor(archivo, perfil)
%PF_PCT_CORREDOR  Fraccion de puntos dentro del corredor angular.
%
%   QUE MIDE
%     Corredor = pasillo que parte del punto inicial, apunta a la plataforma y abre +/- (corridor_width/2) grados.
%     Un punto cuenta si el angulo atand((y-y0)/(x-x0)) desde el inicio cae dentro del pasillo.
%     Heredado de Pathfinder: usa atand (no atan2) y solo evalua puntos con x previa distinta de 0, x distinta de la previa y de la inicial.
%     Resultado: FRACCION de 0 a 1.
%
%   USO
%     T = PF_pct_corredor('RT-B6-06-01-01.mat')          archivo .mat (si esta en la carpeta actual o en el path basta el nombre)
%     T = PF_pct_corredor(archivo, 'PF')                 fuerza la arena de Pathfinder (PF_estandarizar_arena)
%     T = PF_pct_corredor(archivo, 'RT')                 fuerza la arena de las pruebas (RT_estandarizar_arena)
%     Sin segundo argumento ('auto'): si el id del archivo empieza con 'RT' usa la arena RT; si no, la de Pathfinder.
%   DEVUELVE  una tabla de 1 fila con las columnas  id  y  Percent_in_angular_corridor.
%   USADA EN LA CASCADA DE PATHFINDER (valor por defecto del codigo de Pathfinder)
%     Directed Search (>= 70 %).

    if nargin < 2, perfil = 'auto'; end

    % Paso 1: leer el ensayo y dejarlo en cm con el centro de la alberca en (0,0)
    D = PF_estandarizar_arena(archivo, perfil);

    if D.n == 0                                           % ensayo sin ninguna muestra con posicion
        T = table({D.id}, NaN, 'VariableNames', {'id', 'Percent_in_angular_corridor'});
        return
    end

    % Paso 2: coordenadas de la plataforma (meta) y del punto inicial
    gx = D.A.goal(1); gy = D.A.goal(2);
    sx = D.X(1);      sy = D.Y(1);

    % Paso 3: angulo de la recta inicio -> plataforma (0 si caen en la misma x, para no dividir entre cero)
    if (gx - sx) ~= 0
        arco = atand((gy - sy) / (gx - sx));
    else
        arco = 0;
    end

    % Paso 4: limites del pasillo = ese angulo +/- la mitad del ancho del corredor
    lim_sup = arco + D.A.corridor_width / 2;
    lim_inf = arco - D.A.corridor_width / 2;

    % Paso 5: recorrer los puntos de uno en uno y contar los que caen dentro del pasillo
    cuenta = 0; ox = 0;                                   % ox = x del punto anterior (0 al inicio)
    for k = 1:D.n
        ax = D.X(k); ay = D.Y(k);
        if ox ~= 0 && (ax - ox) ~= 0 && (ax - sx) ~= 0    % condicion heredada de Pathfinder
            dentro = atand((ay - sy) / (ax - sx));        % angulo desde el inicio hasta este punto
            if lim_inf <= dentro && dentro <= lim_sup
                cuenta = cuenta + 1;
            end
        end
        ox = ax;                                          % este punto sera el "anterior" del siguiente
    end

    % Paso 6: fraccion = puntos dentro / puntos totales (el primer punto nunca se evalua pero si cuenta en el total)
    v = cuenta / D.n;

    % Paso final: entregar el resultado en una tabla de una fila
    T = table({D.id}, v, 'VariableNames', {'id', 'Percent_in_angular_corridor'});
end
