function out = RODA_calibrar(pts, nset, archivo)
%RODA_CALIBRAR  Corrige la distorsion de la camara como lo hace RODA.
%   OUT = RODA_CALIBRAR(PTS, NSET, ARCHIVO) aplica la calibracion del set NSET
%   (1, 2 o 3) a PTS (Nx3 [T X Y] crudos de EthoVision).
%   ARCHIVO = results/generated/calibration_data_123.mat del repositorio
%   (variable cal_data = {Nx4, Nx4, Nx4} con columnas [x y dx dy]).
%
%   Igual que import/noldus/calibration/calibrate_trajectory.m:
%   x = x + Fx(x,y),  y = y + Fy(x,y)  con scatteredInterpolant lineal.
    if nargin < 3 || isempty(archivo)
        error('RODA:calibracion', 'Falta el archivo de calibracion (calibration_data_123.mat).');
    end
    if exist(archivo, 'file') ~= 2
        error('RODA:calibracion', 'No existe el archivo de calibracion: %s', archivo);
    end
    S = load(archivo);
    if ~isfield(S, 'cal_data')
        error('RODA:calibracion', 'El archivo no contiene la variable cal_data.');
    end
    cal = S.cal_data{nset};
    warning('off', 'MATLAB:scatteredInterpolant:DupPtsAvValuesWarnId');
    Fx = scatteredInterpolant(cal(:, 1), cal(:, 2), cal(:, 3), 'linear', 'linear');
    Fy = scatteredInterpolant(cal(:, 1), cal(:, 2), cal(:, 4), 'linear', 'linear');
    x = pts(:, 2) + Fx(pts(:, 2), pts(:, 3));
    y = pts(:, 3) + Fy(pts(:, 2), pts(:, 3));
    warning('on', 'MATLAB:scatteredInterpolant:DupPtsAvValuesWarnId');
    out = [pts(:, 1), x, y];
end
