function metricas_globales = analisis_trayectoria_v8(ensayos)
% ANALISIS_TRAYECTORIA_V8  Grafica y compara UNO o VARIOS ensayos del formato estandar.
%
% Sucesora de analisis_trayectoria_v2 ... v6. (v7/v8: las 6 graficas salen en 6 figuras separadas, no en una de 6 paneles.) Lee los ensayos directamente de los archivos .mat
% que generan los importadores (un .mat por trayectoria: ALL_ADAPTED_RAW_DATA/WT/<ID>.mat), asi que
% ya NO necesita el CSV ni una tabla larga. La alberca y la plataforma de cada ensayo vienen
% dentro del propio archivo (variable "arena"): no hay nada que hardcodear aqui.
%
% Uso:   analisis_trayectoria_v8                         % usa la lista de la seccion de abajo
%        analisis_trayectoria_v8({'PF-B6-311-01-01'})    % un solo ensayo
%        T = analisis_trayectoria_v8({'PF-B6-311-01-01','PF-B6-311-09-01'});   % devuelve la tabla
%
% Dibuja 6 FIGURAS independientes (una ventana por grafica, cada una con su leyenda): (1) trayectorias en la alberca, (2) distancia a la plataforma vs tiempo,
% (3) velocidad instantanea vs tiempo, (4) % de distancia vs % de tiempo, (5) posicion radial
% (0 = centro, 1 = pared) vs tiempo y (6) eficiencia de cada ensayo. Imprime en la ventana de
% comandos la tabla de metricas globales (una fila por ensayo).
%
% Requiere: MATLAB R2021a o posterior. Usa pdist2 (Statistics and Machine Learning Toolbox)
% si esta disponible, y la compara con la formula manual; si no, usa solo la formula manual.



% =========================================================================
% ==========  ENSAYOS A ANALIZAR  (modifica SOLO esta seccion)  ===========
% =========================================================================

% Lista de IDs. Un ID es DATASET-CEPA-RATON-DIA-ENSAYO (p. ej. PF-B6-311-01-01).
% Pon 1 ensayo, 2, 3... los que quieras.
ensayos_a_analizar = {'PF-B6-311-01-01', 'PF-B6-311-01-04'};

% Carpeta donde estan los ensayos (WT y OTHER). Si moviste el proyecto, cambia SOLO esta linea.
% Por defecto: CODE/analysis/../../DATA/ALL_ADAPTED_RAW_DATA
% Los nombres de las carpetas de DATA salen de CODE/common/standard_schema.m (aqui: sch.dir_all = ALL_ADAPTED_RAW_DATA).
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'common'));
sch = standard_schema();
carpeta_datos = fullfile(fileparts(mfilename('fullpath')), '..', '..', 'DATA', sch.dir_all);

% Ventana (en segundos) del promedio movil que suaviza la velocidad SOLO al dibujarla (panel 3).
% Se convierte a muestras con el intervalo de muestreo de cada ensayo (1 s = 5 muestras en Pathfinder).
ventana_vel_s = 1;

% =========================================================================



if nargin >= 1 && ~isempty(ensayos), ensayos_a_analizar = ensayos; end
ids = cellstr(ensayos_a_analizar);
n = numel(ids);

% ----- Paleta de colores (hardcodeada): un color distinto por ensayo -----
paleta = [ ...
    0.89 0.10 0.11;     % rojo
    0.22 0.49 0.72;     % azul
    0.30 0.69 0.29;     % verde
    0.60 0.31 0.64;     % morado
    1.00 0.50 0.00;     % naranja
    0.09 0.75 0.81;     % turquesa
    0.65 0.34 0.16;     % cafe
    0.97 0.51 0.75];    % rosa

% ----- Cargar y calcular cada ensayo -----
E = cell(n, 1);
for k = 1:n
    E{k} = cargar_ensayo(ids{k}, carpeta_datos);
end

% ----- Tabla de metricas globales (una fila por ensayo) -----
M.Ensayo      = (1:n)';
M.ID          = ids(:);
M.Fase        = cellfun(@(e) e.fase, E, 'UniformOutput', false);
M.n_muestras  = cellfun(@(e) numel(e.x), E);
M.n_NaN       = cellfun(@(e) e.n_NaN, E);
M.latencia    = cellfun(@(e) e.latencia, E);
M.H_total     = cellfun(@(e) e.H_total, E);
M.H_ideal     = cellfun(@(e) e.H_ideal, E);
M.Indice      = cellfun(@(e) e.Indice, E);
M.Eficiencia  = cellfun(@(e) e.Eficiencia, E);
M.vel_media   = cellfun(@(e) e.vel_media, E);
M.vel_max     = cellfun(@(e) e.vel_max, E);
metricas_globales = struct2table(M);
metricas_globales.Properties.VariableUnits = {'', '', '', '', '', 's', 'cm', 'cm', '', '', 'cm/s', 'cm/s'};

fprintf('\n=== analisis_trayectoria_v8: %d ensayo(s) ===\n', n);
for k = 1:n
    e = E{k};
    fprintf('Ensayo %d: %s (%s)%s | dia %d, ensayo %d del dia\n', k, ids{k}, e.fase, ternario(e.probe, ' [probe]', ''), e.dia, e.ensayo_dia);
    fprintf('   Alberca de %g cm de diametro (radio %g cm) | plataforma de %g cm\n', 2 * e.arena.r, e.arena.r, 2 * e.arena.goal_r);
    if e.n_NaN > 0
        fprintf('   Aviso: %d muestra(s) sin posicion (NaN) se descartaron renglon completo (como en la v2).\n', e.n_NaN);
    end
    if ~isnan(e.error_pdist2)
        fprintf('   Comprobacion pdist2 vs formula manual: error maximo = %.2g cm\n', e.error_pdist2);
    end
end
disp(metricas_globales)

% ----- Figuras (6 ventanas independientes) -----
lw = 2;
tam = [100 100 900 650];
nombres = cell(n, 1);
for k = 1:n, nombres{k} = sprintf('%s (%s)', ids{k}, E{k}.fase); end

% (1) Trayectorias dentro de la alberca
nueva_figura('1 Trayectorias en la alberca', tam); hold on
dibujar_alberca(E);
for k = 1:n
    e = E{k}; c = paleta(mod(k-1, size(paleta, 1)) + 1, :);
    if isempty(e.x), continue, end
    plot(e.x, e.y, 'Color', c, 'LineWidth', lw, 'DisplayName', nombres{k});
    plot(e.x(1),   e.y(1),   'o', 'MarkerSize', 9, 'MarkerFaceColor', [0.2 0.7 0.2], 'MarkerEdgeColor', c, 'LineWidth', 2, 'HandleVisibility', 'off');
    plot(e.x(end), e.y(end), 's', 'MarkerSize', 9, 'MarkerFaceColor', 'k',           'MarkerEdgeColor', c, 'LineWidth', 2, 'HandleVisibility', 'off');
end
plot(NaN, NaN, 'o', 'MarkerFaceColor', [0.2 0.7 0.2], 'MarkerEdgeColor', 'k', 'DisplayName', 'inicio');
plot(NaN, NaN, 's', 'MarkerFaceColor', 'k',           'MarkerEdgeColor', 'k', 'DisplayName', 'final');
xlabel('x (cm)'); ylabel('y (cm)'); title('Trayectorias en la alberca');
poner_leyenda();

% (2) Distancia a la plataforma vs tiempo
nueva_figura('2 Distancia a la plataforma', tam); hold on
for k = 1:n
    e = E{k}; if isempty(e.x), continue, end
    c = paleta(mod(k-1, size(paleta, 1)) + 1, :);
    plot(e.t - e.t(1), e.d_plat, 'Color', c, 'LineWidth', lw, 'DisplayName', nombres{k});
end
xlabel('tiempo (s)'); ylabel('distancia al centro de la plataforma (cm)');
title('Cuanto se acerca a la plataforma'); box on; grid on
poner_leyenda();

% (3) Velocidad instantanea vs tiempo (suavizada)
nueva_figura('3 Velocidad', tam); hold on
for k = 1:n
    e = E{k}; if isempty(e.x), continue, end
    c = paleta(mod(k-1, size(paleta, 1)) + 1, :);
    nv = max(1, round(ventana_vel_s / median(diff(e.t))));      % ventana en muestras
    plot(e.t - e.t(1), media_movil(e.v, nv), 'Color', c, 'LineWidth', lw, 'DisplayName', nombres{k});
end
xlabel('tiempo (s)'); ylabel('velocidad (cm/s)');
title(sprintf('Velocidad instantanea (promedio movil de %g s)', ventana_vel_s)); box on; grid on
poner_leyenda();

% (4) % de distancia vs % de tiempo
nueva_figura('4 Avance distancia vs tiempo', tam); hold on
for k = 1:n
    e = E{k}; if isempty(e.x), continue, end
    c = paleta(mod(k-1, size(paleta, 1)) + 1, :);
    plot(e.t_pct, e.H_acum_pct, 'Color', c, 'LineWidth', lw, 'DisplayName', nombres{k});
end
plot([0 100], [0 100], 'k--', 'DisplayName', 'velocidad constante');
xlabel('% del tiempo del ensayo'); ylabel('% de la distancia total nadada');
title('Avance: distancia vs tiempo'); axis square; box on; grid on
poner_leyenda();

% (5) Posicion radial vs tiempo (0 = centro de la alberca, 1 = pared)
nueva_figura('5 Posicion radial', tam); hold on
for k = 1:n
    e = E{k}; if isempty(e.x), continue, end
    c = paleta(mod(k-1, size(paleta, 1)) + 1, :);
    plot(e.t - e.t(1), e.r_norm, 'Color', c, 'LineWidth', lw, 'DisplayName', nombres{k});
end
plot(xlim, [1 1], 'k-', 'DisplayName', 'pared');
xlabel('tiempo (s)'); ylabel('posicion radial  (0 = centro, 1 = pared)');
title('Cuanto se pega a la pared'); ylim([0 1.1]); box on; grid on
poner_leyenda();

% (6) Eficiencia de cada ensayo
nueva_figura('6 Eficiencia', tam); hold on
for k = 1:n
    c = paleta(mod(k-1, size(paleta, 1)) + 1, :);
    bar(k, M.Eficiencia(k), 0.6, 'FaceColor', c);
    if ~isnan(M.Eficiencia(k)), text(k, M.Eficiencia(k), sprintf(' %.2f', M.Eficiencia(k)), 'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom'); end
end
set(gca, 'XTick', 1:n, 'XTickLabel', nombres, 'TickLabelInterpreter', 'none');
try, xtickangle(25); catch, end
ylabel('eficiencia = H ideal / H total');
title('Eficiencia (1 = linea recta)'); ylim([0 1.1]); box on; grid on
end



% =========================================================================
% ==========  FUNCIONES AUXILIARES (solo las usa este archivo)  ===========
% =========================================================================

function E = cargar_ensayo(id, carpeta_datos)
% Carga un ensayo (un .mat) y calcula distancias, velocidad y metricas globales.
% Las muestras con NaN se descartan renglon completo (igual que hacia la v2).

id = char(id);
archivo = '';
for grupo = {'WT', 'OTHER'}
    f = fullfile(carpeta_datos, grupo{1}, [id '.mat']);
    if exist(f, 'file'), archivo = f; break, end
end
if isempty(archivo)
    error('analisis_trayectoria_v8:noensayo', ...
          'No se encuentra el ensayo %s en %s (carpetas WT y OTHER). Revisa el ID o carpeta_datos.', id, carpeta_datos);
end
S = load(archivo);
faltan = setdiff({'id', 'probe', 't', 'x', 'y', 'arena'}, fieldnames(S));
if ~isempty(faltan)
    error('analisis_trayectoria_v8:formato', '%s no tiene las variables del formato estandar (faltan: %s).', archivo, strjoin(faltan, ', '));
end

partes = strsplit(id, '-');                 % {dataset, cepa, raton, dia, ensayo}
E.id = id;  E.codigo = partes{1};  E.raton = partes{3};
E.dia = str2double(partes{4});  E.ensayo_dia = str2double(partes{5});
E.probe = logical(S.probe);
E.fase = fase_experimento_v2(E.codigo, E.dia, E.probe);      % common/fase_experimento_v2.m
E.arena = S.arena;

x = S.x(:);  y = S.y(:);  t = S.t(:);
ok = ~isnan(x) & ~isnan(y) & ~isnan(t);
E.n_NaN = numel(x) - nnz(ok);
x = x(ok);  y = y(ok);  t = t(ok);
E.x = x;  E.y = y;  E.t = t;

N = numel(x);
E.error_pdist2 = NaN;
if N < 2
    % Un ensayo de 0 o 1 muestra (p. ej. los marcados (NaN) en el indice) no tiene trayectoria.
    E.h = zeros(N, 1);  E.H_acum = zeros(N, 1);  E.v = NaN(N, 1);
    E.t_pct = NaN(N, 1);  E.H_acum_pct = NaN(N, 1);  E.d_plat = NaN(N, 1);  E.r_norm = NaN(N, 1);
    E.latencia = NaN;  E.H_total = NaN;  E.H_ideal = NaN;  E.Indice = NaN;  E.Eficiencia = NaN;  E.vel_media = NaN;  E.vel_max = NaN;
    E.x = zeros(0, 1);  E.y = zeros(0, 1);  E.t = zeros(0, 1);
    warning('analisis_trayectoria_v8:pocasmuestras', 'El ensayo %s tiene %d muestra(s) con posicion: no hay trayectoria que analizar.', id, N);
    return
end

% ----- distancias: formula manual y (si hay toolbox) pdist2 -----
h_manual = [0; hypot(diff(x), diff(y))];
if exist('pdist2', 'file')
    P = [x y];
    D = pdist2(P, P);                       % NxN: distancia entre TODOS los pares de puntos
    h = [0; diag(D, 1)];                    % paso entre muestras consecutivas = 1a superdiagonal
    E.error_pdist2 = max(abs(h - h_manual));   % debe ser ~1e-14
else
    h = h_manual;
end
E.h = h;
E.H_acum = cumsum(h);

% ----- metricas globales -----
E.latencia   = t(end) - t(1);
E.H_total    = E.H_acum(end);
E.H_ideal    = hypot(x(end) - x(1), y(end) - y(1));       % linea recta inicio -> fin
E.Indice     = ternario(E.H_ideal > 0, E.H_total / E.H_ideal, NaN);     % 1 = linea recta perfecta
E.Eficiencia = ternario(E.H_total > 0, E.H_ideal / E.H_total, NaN);     % inverso, en [0,1]
E.vel_media  = E.H_total / E.latencia;

% ----- velocidad instantanea y % de avance -----
dt = [NaN; diff(t)];
dt(dt <= 0) = NaN;                          % evita dividir entre 0 si hay tiempos repetidos
E.v = h ./ dt;                              % 1er valor = NaN (no hay muestra previa)
E.vel_max = max(E.v);
if E.latencia > 0, E.t_pct = 100 * (t - t(1)) / E.latencia; else, E.t_pct = NaN(N, 1); end
if E.H_total > 0,  E.H_acum_pct = 100 * E.H_acum / E.H_total; else, E.H_acum_pct = NaN(N, 1); end

% ----- distancia a la plataforma y posicion radial (con la geometria que trae el archivo) -----
a = S.arena;
E.d_plat = hypot(x - a.goal_x, y - a.goal_y);
E.r_norm = hypot(x - a.cx, y - a.cy) / a.r;
end


function dibujar_alberca(E)
% Dibuja la alberca CIRCULAR, su centro y la plataforma de cada ensayo (con la geometria de los
% propios archivos). Se llama ANTES de dibujar las trayectorias para que el agua quede de fondo.
% Plataforma: circulo relleno; si el ensayo es un probe, circulo punteado (plataforma retirada).

a = E{1}.arena;
for k = 2:numel(E)
    b = E{k}.arena;
    if abs(b.cx - a.cx) > 1e-9 || abs(b.cy - a.cy) > 1e-9 || abs(b.r - a.r) > 1e-9
        warning('analisis_trayectoria_v8:albercas', 'Los ensayos no comparten la misma alberca: se dibuja la del primero.');
        break
    end
end
th = linspace(0, 2*pi, 361);
fill(a.cx + a.r * cos(th), a.cy + a.r * sin(th), [0.95 0.97 1.00], 'EdgeColor', [0.30 0.30 0.30], 'LineWidth', 2, 'DisplayName', sprintf('alberca (%g cm de diametro)', 2 * a.r));

dibujadas = zeros(0, 3);
for k = 1:numel(E)
    b = E{k}.arena;
    clave = [b.goal_x, b.goal_y, E{k}.probe];
    if any(isnan(clave(1:2))) || (~isempty(dibujadas) && ismember(clave, dibujadas, 'rows')), continue, end
    dibujadas(end+1, :) = clave; %#ok<AGROW>
    if E{k}.probe
        plot(b.goal_x + b.goal_r * cos(th), b.goal_y + b.goal_r * sin(th), '--', 'Color', [0.75 0.45 0.05], 'LineWidth', 1.5, ...
             'DisplayName', sprintf('plataforma retirada (%g cm)', 2 * b.goal_r));
    else
        fill(b.goal_x + b.goal_r * cos(th), b.goal_y + b.goal_r * sin(th), [0.99 0.80 0.45], 'EdgeColor', [0.75 0.45 0.05], 'LineWidth', 1.5, ...
             'DisplayName', sprintf('plataforma (%g cm)', 2 * b.goal_r));
    end
end
plot(a.cx, a.cy, 'k.', 'MarkerSize', 18, 'DisplayName', 'centro de la alberca');
axis equal
margen = 1;                                                 % [cm] aire entre la pared y el borde del grafico
xlim([a.cx - a.r - margen, a.cx + a.r + margen]);
ylim([a.cy - a.r - margen, a.cy + a.r + margen]);
box on
end


function w = media_movil(v, ventana)
% Promedio movil centrado que ignora los NaN (sin toolbox).
n = numel(v);  w = NaN(size(v));  m = floor(ventana / 2);
for i = 1:n
    s = v(max(1, i - m):min(n, i + m));
    s = s(~isnan(s));
    if ~isempty(s), w(i) = mean(s); end
end
end


function r = ternario(cond, a, b)
% Equivalente a "si cond entonces a, si no b" (MATLAB no tiene operador ?: ).
if cond, r = a; else, r = b; end
end


function nueva_figura(nombre, tam)
% Abre una figura nueva y limpia, con nombre propio.
figure('Name', ['analisis_trayectoria_v8 - ' nombre], 'NumberTitle', 'off', 'Color', 'w', 'Position', tam);
end

function poner_leyenda()
% Leyenda a la derecha, fuera de los ejes, sin interpretar guiones bajos como subindices.
lg = legend('Location', 'eastoutside');
try, set(lg, 'Interpreter', 'none'); catch, end
end
