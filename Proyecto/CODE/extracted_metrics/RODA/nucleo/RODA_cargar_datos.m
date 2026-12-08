function [pts, cfg, op, info] = RODA_cargar_datos(varargin)
%RODA_CARGAR_DATOS  Entrada comun de todas las funciones RODA_*.
%   [PTS, CFG, OP, INFO] = RODA_CARGAR_DATOS(ENTRADA, 'Opcion', valor, ...)
%
%   ENTRADA puede ser (cualquiera de estas formas):
%     * matriz Nx3 con columnas [T X Y]
%     * tres vectores:  T, X, Y
%     * estructura con campos T, X, Y (o t, x, y / Time) o una matriz Nx3
%       en un campo llamado datos/pts/puntos/points/trayectoria
%     * ruta a un archivo .mat con variables T, X, Y (o esos mismos nombres)
%     * ruta a un CSV nativo de EthoVision (como los de data/.../set*/)
%
%   OPCIONES COMUNES (todas las funciones RODA_* las aceptan):
%     'Preprocesar'        true (defecto): aplica lo que hace RODA al cargar:
%                          [calibracion opcional] -> centrar (+DeltaX/Y) -> recortar
%                          el final sobre la plataforma. false = usar los puntos tal cual.
%     'Set'                1, 2 o 3 = set experimental (aplica la calibracion de camara); 0 = sin calibrar.
%                          Por defecto ([]): si ENTRADA es un CSV dentro de una carpeta set1/set2/set3 y
%                          cfg.AUTO_CALIBRAR es true, se calibra con ese set; en cualquier otro caso, no.
%     'ArchivoCalibracion' ruta a calibration_data_123.mat (defecto: cfg.ARCHIVO_CALIBRACION)
%     'DeltaX','DeltaY'    desplazamientos para centrar (defecto: -100, -100 de config)
%     'InvertirX','InvertirY'  false (defecto)
%     'Recortar'           true (defecto): recorte final sobre la plataforma
%     'Config'             estructura de constantes (defecto RODA_config())
%
%   SALIDAS: PTS = matriz Nx3 [T X Y] ya preprocesada; CFG = constantes;
%   OP = todas las opciones recibidas (incluye las propias de cada metrica);
%   INFO = datos del archivo (animal, ensayo, ...) y del preprocesado.
%
%   Las filas con NaN/Inf se descartan (RODA descarta las muestras perdidas).
    if nargin == 0
        error('RODA:sinEntrada', ...
            'Falta la entrada: matriz Nx3 [T X Y], estructura, archivo .mat/.csv, o tres vectores T, X, Y.');
    end
    args = varargin;
    for k = 1:numel(args)
        if isa(args{k}, 'string')      % admite "texto" (R2016b+) como si fuera 'texto'
            args{k} = char(args{k});
        end
    end
    first = args{1};
    nused = 1;
    info = struct('set_inferido', 0);
    if ischar(first)
        [T, X, Y, info] = leer_archivo(first);
    elseif isstruct(first)
        [T, X, Y] = desde_struct(first);
    elseif isnumeric(first)
        if isvector(first) && numel(args) >= 3 && isnumeric(args{2}) && isnumeric(args{3}) ...
                && isvector(args{2}) && isvector(args{3})
            T = first(:);
            X = args{2}(:);
            Y = args{3}(:);
            nused = 3;
        elseif size(first, 2) == 3
            T = first(:, 1);
            X = first(:, 2);
            Y = first(:, 3);
        else
            error('RODA:formatoEntrada', 'La matriz de entrada debe ser Nx3 con columnas [T X Y].');
        end
    else
        error('RODA:formatoEntrada', 'Tipo de entrada no soportado (%s).', class(first));
    end
    if numel(T) ~= numel(X) || numel(T) ~= numel(Y)
        error('RODA:longitudes', 'T, X e Y deben tener la misma longitud.');
    end
    rest = args((nused + 1):end);
    if mod(numel(rest), 2) ~= 0
        error('RODA:opciones', 'Las opciones deben ir en pares Nombre, Valor.');
    end
    op = struct('Preprocesar', true, 'Set', [], 'ArchivoCalibracion', '', ...
                'DeltaX', [], 'DeltaY', [], 'InvertirX', false, 'InvertirY', false, ...
                'Recortar', true, 'Config', []);
    for k = 1:2:numel(rest)
        nombre = rest{k};
        if ~ischar(nombre) || ~isvarname(nombre)
            error('RODA:opciones', 'Nombre de opcion invalido (posicion %d).', k + nused);
        end
        op.(nombre) = rest{k + 1};
    end
    if isempty(op.Config)
        cfg = RODA_config();
    else
        cfg = op.Config;
    end
    op.Config = cfg;
    if isempty(op.Set)
        op.Set = 0;
        if isfield(cfg, 'AUTO_CALIBRAR') && cfg.AUTO_CALIBRAR && isfield(info, 'set_inferido') && info.set_inferido > 0 ...
                && ~isempty(cfg.ARCHIVO_CALIBRACION) && exist(cfg.ARCHIVO_CALIBRACION, 'file') == 2
            op.Set = info.set_inferido;
        end
    end
    pts = [T(:), X(:), Y(:)];
    info.n_leidos = size(pts, 1);
    pts = pts(all(isfinite(pts), 2), :);
    if op.Preprocesar
        [pts, pinfo] = RODA_preprocesar(pts, 'Set', op.Set, 'ArchivoCalibracion', op.ArchivoCalibracion, ...
            'DeltaX', op.DeltaX, 'DeltaY', op.DeltaY, 'InvertirX', op.InvertirX, ...
            'InvertirY', op.InvertirY, 'Recortar', op.Recortar, 'Config', cfg);
        info.preproceso = pinfo;
    end
end

function [T, X, Y, info] = leer_archivo(f)
    if exist(f, 'file') ~= 2
        error('RODA:archivoNoExiste', 'No existe el archivo: %s', f);
    end
    [~, ~, ext] = fileparts(f);
    info = struct('archivo', f, 'set_inferido', 0);
    tok = regexp(f, '[\\/]set([123])[\\/]', 'tokens', 'once', 'ignorecase');
    if ~isempty(tok)
        info.set_inferido = str2double(tok{1});
    end
    switch lower(ext)
        case '.mat'
            S = load(f);
            [T, X, Y] = desde_struct(S);
        case {'.csv', '.txt'}
            D = RODA_leer_ethovision(f);
            T = D.T;
            X = D.X;
            Y = D.Y;
            info.animal = D.animal;
            info.ensayo = D.ensayo;
            info.dia = D.dia;
            info.track = D.track;
        otherwise
            error('RODA:formatoArchivo', 'Extension no soportada (%s): usa .mat o .csv.', ext);
    end
end

function [T, X, Y] = desde_struct(S)
    nombres = fieldnames(S);
    bajos = lower(nombres);
    iT = find(ismember(bajos, {'t', 'time', 'tiempo'}), 1);
    iX = find(ismember(bajos, {'x'}), 1);
    iY = find(ismember(bajos, {'y'}), 1);
    if ~isempty(iT) && ~isempty(iX) && ~isempty(iY)
        T = S.(nombres{iT});
        X = S.(nombres{iX});
        Y = S.(nombres{iY});
        return;
    end
    iM = find(ismember(bajos, {'datos', 'pts', 'puntos', 'points', 'trayectoria'}), 1);
    if ~isempty(iM)
        M = S.(nombres{iM});
        if isnumeric(M) && size(M, 2) == 3
            T = M(:, 1);
            X = M(:, 2);
            Y = M(:, 3);
            return;
        end
    end
    error('RODA:variables', 'No encontre variables T, X, Y (ni una matriz Nx3 llamada datos/pts/puntos).');
end
