function D = RODA_leer_ethovision(archivo)
%RODA_LEER_ETHOVISION  Lee un CSV nativo de EthoVision como lo hace RODA.
%   D = RODA_LEER_ETHOVISION(ARCHIVO) devuelve una estructura con:
%     D.T, D.X, D.Y   vectores columna (s, cm crudos sin calibrar ni centrar)
%     D.animal        ID del animal (linea 'rat' o 'id' de la cabecera)
%     D.ensayo        numero de ensayo de la cabecera (linea 'trial')
%     D.dia, D.track  tomados del nombre de archivo dayD_NNNN_00.csv (si aplica)
%
%   Igual que import/noldus/calibration/read_ethovision.m + read_trajectory.m:
%   la cabecera termina en la linea que empieza con 'Sample no.'; las columnas
%   de datos son 2 = Time, 3 = X, 4 = Y; las muestras perdidas ('-') se descartan.
    if exist(archivo, 'file') ~= 2
        error('RODA:archivoNoExiste', 'No existe el archivo: %s', archivo);
    end
    fid = fopen(archivo, 'r');
    if fid < 0
        error('RODA:abrir', 'No pude abrir %s', archivo);
    end
    cerrar = onCleanup(@() fclose(fid)); %#ok<NASGU>
    rat = [];
    idn = [];
    ensayo = [];
    encontrada = false;
    T = [];
    X = [];
    Y = [];
    while true
        linea = fgetl(fid);
        if ~ischar(linea)
            break;
        end
        campos = strsplit(linea, ',', 'CollapseDelimiters', false);
        clave = strtrim(campos{1});
        if ~encontrada
            if strncmp(clave, 'Sample no.', 10)
                encontrada = true;
            elseif numel(campos) >= 2
                valor = sscanf(strtrim(campos{2}), '%d');
                if strncmp(clave, 'rat', 3) && isempty(rat) && ~isempty(valor)
                    rat = valor(1);
                elseif strncmp(clave, 'id', 2) && isempty(idn) && ~isempty(valor)
                    idn = valor(1);
                elseif strncmp(clave, 'trial', 5) && isempty(ensayo) && ~isempty(valor)
                    ensayo = valor(1);
                end
            end
        else
            if numel(campos) >= 4
                t = str2double(campos{2});
                x = str2double(campos{3});
                y = str2double(campos{4});
                if ~isnan(t) && ~isnan(x) && ~isnan(y)
                    T(end + 1, 1) = t; %#ok<AGROW>
                    X(end + 1, 1) = x; %#ok<AGROW>
                    Y(end + 1, 1) = y; %#ok<AGROW>
                end
            end
        end
    end
    if ~encontrada
        error('RODA:formatoCSV', 'El archivo %s no parece un CSV de EthoVision (falta ''Sample no.'').', archivo);
    end
    if ~isempty(rat)
        animal = rat;
    else
        animal = idn;
    end
    [~, nombre] = fileparts(archivo);
    tok = regexp(nombre, '^day(\d+)_(\d+)', 'tokens', 'once');
    dia = [];
    track = [];
    if ~isempty(tok)
        dia = str2double(tok{1});
        track = str2double(tok{2});
    end
    D = struct('T', T, 'X', X, 'Y', Y, 'animal', animal, 'ensayo', ensayo, ...
               'dia', dia, 'track', track, 'archivo', archivo);
end
