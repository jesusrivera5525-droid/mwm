function T = PF_error_rumbo_promedio(archivo, perfil)
%PF_ERROR_RUMBO_PROMEDIO  Error de rumbo promedio (grados).
%
%   QUE MIDE
%     En cada punto: angulo entre la direccion del ultimo paso y la direccion hacia la plataforma (0 = directo; 180 = de espaldas).
%     Resultado: promedio de esos angulos sobre todos los puntos.
%     Heredado de Pathfinder: el angulo solo se actualiza si la x previa es distinta de 0, x distinta de la previa y de la inicial; si no, se arrastra el valor anterior (el primero vale 0).
%
%   USO
%     T = PF_error_rumbo_promedio('RT-B6-06-01-01.mat')          archivo .mat (si esta en la carpeta actual o en el path basta el nombre)
%     T = PF_error_rumbo_promedio(archivo, 'PF')                 fuerza la arena de Pathfinder (PF_estandarizar_arena)
%     T = PF_error_rumbo_promedio(archivo, 'RT')                 fuerza la arena de las pruebas (RT_estandarizar_arena)
%     Sin segundo argumento ('auto'): si el id del archivo empieza con 'RT' usa la arena RT; si no, la de Pathfinder.
%   DEVUELVE  una tabla de 1 fila con las columnas  id  y  Average_heading_error.
%   USADA EN LA CASCADA DE PATHFINDER (valores por defecto del codigo de Pathfinder)
%     Direct Path (<= 40 grados), Indirect Search (< 70 grados).

    if nargin < 2, perfil = 'auto'; end

    % Paso 1: leer el ensayo y dejarlo en cm con el centro de la alberca en (0,0)
    D = PF_estandarizar_arena(archivo, perfil);

    if D.n == 0                                           % ensayo sin ninguna muestra con posicion
        T = table({D.id}, NaN, 'VariableNames', {'id', 'Average_heading_error'});
        return
    end

    % Paso 2: datos que usa el bucle
    gx = D.A.goal(1); gy = D.A.goal(2);                   % plataforma
    sx = D.X(1);                                          % x del punto inicial
    serie = zeros(D.n, 1);                                % aqui se guarda un angulo por punto
    actual = 0; ox = 0; oy = 0;                           % error vigente y punto anterior (al inicio no existe)

    % Paso 3: recorrer los puntos y calcular el angulo en cada uno
    for k = 1:D.n
        ax = D.X(k); ay = D.Y(k);
        if ox ~= 0 && (ax - ox) ~= 0 && (ax - sx) ~= 0    % condicion heredada de Pathfinder
            % angulo entre la flecha hacia la plataforma y la flecha del ultimo paso
            actual = abs(angulo_entre([gx - ax, gy - ay], [ax - ox, ay - oy]));
        end
        serie(k) = actual;                                % si la condicion no se cumplio, se arrastra el valor anterior
        ox = ax; oy = ay;                                 % este punto sera el "anterior" del siguiente
    end

    % Paso 4: promedio de los angulos
    v = sum(serie) / D.n;

    % Paso final: entregar el resultado en una tabla de una fila
    T = table({D.id}, v, 'VariableNames', {'id', 'Average_heading_error'});
end

function a = angulo_entre(v1, v2)
% Angulo en grados entre dos flechas: acos del producto punto de las flechas llevadas a largo 1.
    a = acosd(min(max(dot(unitario(v1), unitario(v2)), -1), 1));
end

function u = unitario(v)
% La flecha v con largo 1 (si v mide 0 devuelve [0 0] para no dividir entre cero).
    n = norm(v);
    if n == 0, u = [0 0]; else, u = v / n; end
end
