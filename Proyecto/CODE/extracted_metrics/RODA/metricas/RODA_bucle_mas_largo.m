function max_loop = RODA_bucle_mas_largo(varargin)
%RODA_BUCLE_MAS_LARGO  Longitud del bucle mas largo (L_max, "Longest loop"), en cm (0 si no hay).
%   MAX_LOOP = RODA_BUCLE_MAS_LARGO(ENTRADA, ...)
%   1) simplifica la trayectoria (quita puntos a < 4 cm del ultimo conservado);
%   2) revisa cada par de pasos (i, j >= i+2) buscando interseccion (producto cruz);
%   3) si se cruzan, longitud del bucle = pasos intermedios + partes de los dos pasos hasta el cruce;
%   4) el primer y el ultimo paso pueden prolongarse hasta 'Extension' cm para cerrar bucles casi completos.
%   Opciones: 'Extension' (cm, defecto 40), 'Simplificacion' (cm, defecto 4).
%   Origen: features/trajectory_longest_loop.m
%   Depende de: RODA_simplificar.
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    ext = RODA_opcion(op, 'Extension', cfg.LONGEST_LOOP_EXTENSION);
    tol = RODA_opcion(op, 'Simplificacion', cfg.LOOP_SIMPLIFICATION);
    pts = RODA_simplificar(pts, 'Preprocesar', false, 'Config', cfg, 'Tolerancia', tol);
    d = zeros(size(pts, 1) - 1, 2);
    for i = 2:size(pts, 1)
        d(i - 1, :) = pts(i, 2:3) - pts(i - 1, 2:3);
    end
    max_loop = 0;
    i = 1;
    while i < length(d)
        for j = (i + 2):length(d)
            rs = cruz2(d(i, :), d(j, :));
            if rs ~= 0
                pq = pts(j, 2:3) - pts(i, 2:3);
                t = cruz2(pq, d(j, :)) / rs;
                u = cruz2(pq, d(i, :)) / rs;
                intersecta = 0;
                if t >= 0 && t <= 1 && u >= 0 && u <= 1
                    intersecta = 1;
                elseif (i == 1 && u >= 0 && u <= 1)
                    e = norm(d(i, :)) * abs(t) + norm(d(j, :)) * u;
                    if t < 0 && e <= ext
                        intersecta = 1;
                    end
                elseif (j == size(d, 1) && t >= 0 && t <= 1)
                    e = norm(d(i, :)) * (1 - t) + norm(d(j, :)) * abs(u);
                    if u > 0 && e < ext
                        intersecta = 1;
                    end
                end
                if intersecta
                    l = sum(sqrt(d((i + 1):(j - 1), 1) .^ 2 + d((i + 1):(j - 1), 2) .^ 2));
                    l = l + norm(d(i, :)) * (1 - t) + norm(d(j, :)) * u;
                    max_loop = max(l, max_loop);
                    i = j;
                    break;
                end
            end
        end
        i = i + 1;
    end
end

function v = cruz2(x, y)
    v = x(1) * y(2) - x(2) * y(1);
end
