function Prueba_Sintetica_Tabulador_Agrupador_v3()
%PRUEBA_SINTETICA_TABULADOR_AGRUPADOR_V3  Prueba de punta a punta con trayectorias inventadas (4 conductas x 2 datasets).
%
%   Crea .mat con el MISMO formato que tus archivos (id, probe, t, x, y, arena) en una carpeta temporal, corre el
%   Tabulador (v4) y el Agrupador (v3), y compara los subgrupos encontrados con la conducta que se uso para generar cada ensayo.
%   Conductas (se codifican en el ultimo numero del id: ...-01-0b):
%     1 directa   2 thigmotaxis (circulando en la pared)   3 focal (alrededor de la plataforma)   4 exploracion amplia
%   Si el cruce final muestra que cada conducta cae casi toda en un subgrupo, el flujo completo funciona.
%   NO toca tu carpeta RESULTADOS: todo se escribe en la carpeta temporal del sistema (se muestra al final).
%   Requiere la carpeta CODE/extracted_metrics con las PF_* (los Tabulador/Agrupador la agregan al path solos)
%   y la Statistics and Machine Learning Toolbox.
%
%   CAMBIOS DE LA v3 RESPECTO A LA v2: llama a Tabulador_Metricas_Trayectorias_v4 (antes v3). Nada mas.

    rng(7);
    carpeta = fullfile(tempdir, 'prueba_trayectorias');
    salida  = fullfile(tempdir, 'prueba_salida');
    if isfolder(carpeta), rmdir(carpeta, 's'); end
    if isfolder(salida),  rmdir(salida, 's'); end
    mkdir(carpeta);  mkdir(salida);

    ds = {'PF', 50, 4.5; 'RT', 150, 5.5};          % codigo, radio de la alberca (unidades del archivo), radio de plataforma
    raton = 0;
    for d = 1:size(ds, 1)
        for b = 1:4
            for rep = 1:10
                raton = raton + 1;
                Rr = ds{d, 2};
                [x, y, gx, gy] = generar(b, Rr);
                t = (0:numel(x) - 1)' * 0.2;
                arena = struct('cx', Rr, 'cy', Rr, 'r', Rr, 'goal_x', Rr + gx, 'goal_y', Rr + gy, 'goal_r', ds{d, 3}); %#ok<NASGU>
                x = x + Rr;  y = y + Rr;                                                                              %#ok<NASGU>
                id = sprintf('%s-B6-%02d-01-%02d', ds{d, 1}, raton, b);                                               %#ok<NASGU>
                probe = false;                                                                                        %#ok<NASGU>
                save(fullfile(carpeta, [id '.mat']), 'id', 'probe', 't', 'x', 'y', 'arena');
            end
        end
    end

    [T, E] = Tabulador_Metricas_Trayectorias_v4(carpeta, 'CarpetaSalida', salida, 'NombreSalida', 'Tabla_Metricas_prueba', 'Segmentos', true);
    fprintf('Columnas de la tabla: %d (12 de Pathfinder + 22 de RODA + contexto)\n', width(T));
    if ~isempty(E)
        fprintf('Fallos anotados en Errores (primeros 8; las metricas de RODA pueden fallar en trayectorias degeneradas):\n');
        disp(E(1:min(8, height(E)), :));
    end
    R = Agrupador_Trayectorias_v3(T, 'ForzarThigmo', false, 'Criterio', 'silhouette', 'UmbralEstab', 0.6, 'KRango', 3:6, 'CarpetaSalida', salida, 'NombreSalida', 'Agrupacion_prueba', 'NTray', 4);

    disp('Cruce: filas = conducta usada para generar (Ensayo 1-4), columnas = subgrupo encontrado');
    disp(crosstab(R.Tabla.Ensayo, R.Tabla.Subgrupo));
    fprintf('Resultados de la prueba en: %s\n', salida);
end

function [x, y, gx, gy] = generar(b, Rr)
% Trayectoria sintetica centrada en (0,0), en unidades de la arena de radio Rr.
    n = 200;
    ga = 2 * pi * rand;
    gx = 0.5 * Rr * cos(ga);  gy = 0.5 * Rr * sin(ga);
    sa = ga + pi + 0.5 * randn;
    sx = 0.85 * Rr * cos(sa); sy = 0.85 * Rr * sin(sa);
    switch b
        case 1      % directa: recta inicio -> plataforma, se queda
            u = min((0:n - 1)' / 60, 1);
            x = sx + (gx - sx) * u + 0.02 * Rr * randn(n, 1);
            y = sy + (gy - sy) * u + 0.02 * Rr * randn(n, 1);
        case 2      % thigmotaxis: da vueltas pegado a la pared
            th = sa + cumsum(0.06 + 0.01 * randn(n, 1));
            rr = 0.9 * Rr + 0.03 * Rr * randn(n, 1);
            x = rr .* cos(th);  y = rr .* sin(th);
        case 3      % focal: llega y se queda dando vueltas alrededor de la plataforma
            u = min((0:n - 1)' / 30, 1);
            x = sx + (gx - sx) * u;  y = sy + (gy - sy) * u;
            ruido = movmean(0.08 * Rr * randn(n, 2), 5);
            x = x + ruido(:, 1) .* (u >= 1);  y = y + ruido(:, 2) .* (u >= 1);
        case 4      % exploracion amplia por el interior
            P = movmean(0.4 * Rr * randn(n, 2), 15);
            x = P(:, 1);  y = P(:, 2);
    end
    r = hypot(x, y);
    f = min(1, 0.95 * Rr ./ max(r, eps));          % que no se salga de la alberca
    x = x .* f;  y = y .* f;
end
