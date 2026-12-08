function graficar_segmentos_distancia_v7(ensayo_in, d_seg_in)
% GRAFICAR_SEGMENTOS_DISTANCIA_V7  Trayectoria de UN ensayo coloreada por segmentos de DISTANCIA NADADA.
%
% Es el criterio de los papers (Gehring 2015, Vouros 2018): el segmento se define por la
% longitud de trayectoria nadada, no por tiempo. Lee el ensayo del formato estandar (un .mat por
% trayectoria); la alberca y la plataforma se dibujan con la geometria que trae el propio archivo.
% Esta funcion NO guarda archivos de resultados (solo dibuja la figura y escribe en la ventana de comandos); por eso no tiene carpeta de salida.
%
% Uso:   graficar_segmentos_distancia_v7                        % ensayo y d_seg de la seccion de abajo
%        graficar_segmentos_distancia_v7('PF-B6-311-01-04')     % otro ensayo
%        graficar_segmentos_distancia_v7('PF-B6-311-01-04', 100)% otro ensayo y segmentos de 100 cm
%
% d_seg vacio ([]) = 1 radio de la alberca de ese ensayo (50 cm en Pathfinder, 100 cm en CyclinD2).
% Cada segmento mide d_seg cm de camino recorrido y se llama S_1, S_2, ... en orden: S_1 es el PRIMERO.
% Para distinguir segmentos vecinos, cada uno alterna el TIPO de linea (continua, puntos
% chicos, rayas chicas) y usa un color muy distinto al de los dos segmentos adyacentes.
%
% CAMBIOS DE LA v7 RESPECTO A LA v6: solo rotulado (encabezado, nombre, identificadores de aviso y error: v7). La logica es identica.



% =========================================================================
% ==========  ENSAYO Y PARAMETROS  (modifica SOLO esta seccion)  ==========
% =========================================================================

ensayo = 'PF-B6-311-01-01';     % ID del ensayo  <-- CAMBIA AQUI (DATASET-CEPA-RATON-DIA-ENSAYO)
d_seg = [];                     % [cm] longitud de trayectoria de cada segmento; [] = 1 radio de la alberca del ensayo  <-- CAMBIA AQUI

% Carpeta donde estan los ensayos (WT y OTHER). Si moviste el proyecto, cambia SOLO esta linea.
% Los nombres de las carpetas de DATA salen de CODE/common/standard_schema.m (aqui: sch.dir_all = ALL_ADAPTED_RAW_DATA).
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'common'));
sch = standard_schema();
carpeta_datos = fullfile(fileparts(mfilename('fullpath')), '..', '..', 'DATA', sch.dir_all);

% =========================================================================



% Si llamas a la funcion con argumentos, estos mandan sobre los valores de la seccion de arriba.
if nargin >= 1 && ~isempty(ensayo_in),  ensayo = ensayo_in;  end
if nargin >= 2 && ~isempty(d_seg_in),   d_seg = d_seg_in;   end

ensayo = char(ensayo);       % acepta tambien texto entre comillas dobles ("...")

% ----- Paleta (hardcodeada): colores MUY distintos entre vecinos, no una gradacion -----
paleta = [ ...
    0.89 0.10 0.11;     % rojo
    0.22 0.49 0.72;     % azul
    0.30 0.69 0.29;     % verde
    0.60 0.31 0.64;     % morado
    1.00 0.50 0.00;     % naranja
    0.09 0.75 0.81;     % turquesa
    0.65 0.34 0.16;     % cafe
    0.97 0.51 0.75];    % rosa

% ----- Tipos de linea (hardcodeados): continua, puntos chicos, rayas chicas, y se repite -----
tipos_linea = {'-', ':', '--'};

% ----- Cargar el ensayo -----
E = cargar_ensayo(ensayo, carpeta_datos);
x = E.x;  y = E.y;  t = E.t;
if numel(x) < 2
    warning('graficar_segmentos_distancia_v7:pocasmuestras', 'El ensayo %s tiene %d muestra(s) con posicion: no se puede segmentar.', ensayo, numel(x));
    return
end

H_acum = cumsum(E.h);                                % distancia acumulada nadada (cm)
R_alberca = E.arena.r;
if isempty(d_seg), d_seg = R_alberca; end            % por defecto: 1 radio (asi el segmento escala con el tamano de la alberca)
% Referencia: los papers usan segmentos de 2R a 3R (R = radio de la alberca); aqui se compara con el tuyo.
fprintf('\nAlberca de %g cm de diametro (radio %g cm). Segmentos de los papers: 2R-3R = %g-%g cm. d_seg actual = %g cm (%.2f R).\n', 2*R_alberca, R_alberca, 2*R_alberca, 3*R_alberca, d_seg, d_seg/R_alberca);
% Los papers ademas traslapan los segmentos (70-90 %); aqui NO hay traslape para poder colorear sin ambiguedad.

id_seg = max(ceil(H_acum ./ d_seg), 1);              % S_1 = (0, d_seg] cm, S_2 = (d_seg, 2*d_seg] ...
n_seg = max(id_seg);
if n_seg == 1
    warning('graficar_segmentos_distancia_v7:unsegmento', 'El ensayo %s recorre %.1f cm (< d_seg = %g cm): se dibuja en un solo color. Baja d_seg si quieres partirlo.', ensayo, H_acum(end), d_seg);
end

% ----- Texto COMPLETO en la ventana de comandos (con distancias y tiempos de cada segmento) -----
fprintf('\n=== graficar_segmentos_distancia_v7: %s (%s) ===\n', ensayo, E.fase);
fprintf('Distancia nadada: %.1f cm | duracion: %.2f s | %d segmento(s) de %g cm\n', H_acum(end), t(end) - t(1), n_seg, d_seg);
for s = 1:n_seg
    idx = find(id_seg == s);
    if isempty(idx), continue, end
    fprintf('  S_%d: distancia %g-%.1f cm | tiempo %.2f-%.2f s | %d muestras | linea %s\n', s, (s-1)*d_seg, min(s*d_seg, H_acum(end)), t(idx(1)) - t(1), t(idx(end)) - t(1), numel(idx), nombre_linea(tipos_linea{mod(s-1, 3) + 1}));
end

% ----- Figura -----
lw = 3;
figure('Color', 'w');
hold on
dibujar_alberca(E);                                  % primero la alberca (queda de fondo)
for s = 1:n_seg
    idx = find(id_seg == s);
    if isempty(idx), continue, end                   % segmento sin muestras
    if s > 1, idx = [idx(1)-1; idx]; end             % repite la muestra previa para que no queden huecos entre segmentos
    plot(x(idx), y(idx), tipos_linea{mod(s-1, 3) + 1}, 'Color', paleta(mod(s-1, size(paleta, 1)) + 1, :), 'LineWidth', lw, ...
         'DisplayName', sprintf('S_%d', s));
end
plot(x(1),   y(1),   'o', 'MarkerSize', 9, 'MarkerFaceColor', [0.2 0.7 0.2], 'MarkerEdgeColor', 'k', 'DisplayName', 'inicio');
plot(x(end), y(end), 's', 'MarkerSize', 9, 'MarkerFaceColor', 'k',           'MarkerEdgeColor', 'k', 'DisplayName', 'final');
xlabel('x (cm)'); ylabel('y (cm)')
title(sprintf('%s - %s - segmentos de %g cm nadados', ensayo, E.fase, d_seg), 'Interpreter', 'none')
lg = legend('Location', 'eastoutside');
try, set(lg, 'Interpreter', 'none'); catch, end      % 'none' para que S_1 no se lea como subindice
try, set(lg, 'NumColumns', ceil(n_seg / 14)); catch, end
end



% =========================================================================
% ==========  FUNCIONES AUXILIARES (solo las usa este archivo)  ===========
% =========================================================================

function E = cargar_ensayo(id, carpeta_datos)
% Carga un ensayo (un .mat del formato estandar) y calcula la distancia de cada paso.
% Las muestras con NaN se descartan renglon completo (igual que hacia la v2).

archivo = '';
for grupo = {'WT', 'OTHER'}
    f = fullfile(carpeta_datos, grupo{1}, [id '.mat']);
    if exist(f, 'file'), archivo = f; break, end
end
if isempty(archivo)
    error('graficar_segmentos_distancia_v7:noensayo', 'No se encuentra el ensayo %s en %s (carpetas WT y OTHER). Revisa el ID o carpeta_datos.', id, carpeta_datos);
end
S = load(archivo);
faltan = setdiff({'id', 'probe', 't', 'x', 'y', 'arena'}, fieldnames(S));
if ~isempty(faltan)
    error('graficar_segmentos_distancia_v7:formato', '%s no tiene las variables del formato estandar (faltan: %s).', archivo, strjoin(faltan, ', '));
end
partes = strsplit(id, '-');
E.probe = logical(S.probe);
E.fase = fase_experimento_v2(partes{1}, str2double(partes{4}), E.probe);   % common/fase_experimento_v2.m
E.arena = S.arena;
x = S.x(:);  y = S.y(:);  t = S.t(:);
ok = ~isnan(x) & ~isnan(y) & ~isnan(t);
E.x = x(ok);  E.y = y(ok);  E.t = t(ok);
if numel(E.x) >= 2
    E.h = [0; hypot(diff(E.x), diff(E.y))];          % distancia de cada paso (el 1er valor es 0)
else
    E.h = zeros(numel(E.x), 1);
end
E.H_total = sum(E.h);
end


function dibujar_alberca(E)
% Dibuja la alberca CIRCULAR, su centro y la plataforma con la geometria del propio archivo.
% Plataforma: circulo relleno; si el ensayo es un probe, circulo punteado (plataforma retirada).
a = E.arena;
th = linspace(0, 2*pi, 361);
fill(a.cx + a.r * cos(th), a.cy + a.r * sin(th), [0.95 0.97 1.00], 'EdgeColor', [0.30 0.30 0.30], 'LineWidth', 2, 'DisplayName', sprintf('alberca (%g cm de diametro)', 2 * a.r));
if E.probe
    plot(a.goal_x + a.goal_r * cos(th), a.goal_y + a.goal_r * sin(th), '--', 'Color', [0.75 0.45 0.05], 'LineWidth', 1.5, ...
         'DisplayName', sprintf('plataforma retirada (%g cm)', 2 * a.goal_r));
else
    fill(a.goal_x + a.goal_r * cos(th), a.goal_y + a.goal_r * sin(th), [0.99 0.80 0.45], 'EdgeColor', [0.75 0.45 0.05], 'LineWidth', 1.5, ...
         'DisplayName', sprintf('plataforma (%g cm)', 2 * a.goal_r));
end
plot(a.cx, a.cy, 'k.', 'MarkerSize', 18, 'DisplayName', 'centro de la alberca');
axis equal
margen = 1;                                          % [cm] aire entre la pared y el borde del grafico
xlim([a.cx - a.r - margen, a.cx + a.r + margen]);
ylim([a.cy - a.r - margen, a.cy + a.r + margen]);
box on
end


function nombre = nombre_linea(tipo)
% Nombre en palabras del tipo de linea (solo para el texto de la ventana de comandos).
switch tipo
    case '-',  nombre = 'continua';
    case ':',  nombre = 'puntos chicos';
    case '--', nombre = 'rayas chicas';
    otherwise, nombre = tipo;
end
end
