function [pts, info] = RODA_preprocesar(pts, varargin)
%RODA_PREPROCESAR  Preprocesado que RODA aplica a cada CSV antes de medir.
%   [PTS, INFO] = RODA_PREPROCESAR(PTS, 'Opcion', valor, ...)
%   PTS = Nx3 [T X Y] crudos de EthoVision. Pasos, en el orden de
%   import/noldus/load_trajectories.m:
%     1) calibracion (solo si 'Set' > 0 y se da 'ArchivoCalibracion')
%     2) centrado: X = X + DeltaX, Y = Y + DeltaY  (defecto -100, -100)
%     3) inversion opcional de ejes
%     4) recorte de los puntos FINALES a <= 1.5*PLATFORM_R de la plataforma
%        (el animal ya esta subiendo; se elimina del analisis)
%   Opciones: 'Set','ArchivoCalibracion','DeltaX','DeltaY','InvertirX',
%   'InvertirY','Recortar','Config'.
    op = struct('Set', 0, 'ArchivoCalibracion', '', 'DeltaX', [], 'DeltaY', [], ...
                'InvertirX', false, 'InvertirY', false, 'Recortar', true, 'Config', []);
    if mod(numel(varargin), 2) ~= 0
        error('RODA:opciones', 'Las opciones deben ir en pares Nombre, Valor.');
    end
    for k = 1:2:numel(varargin)
        op.(varargin{k}) = varargin{k + 1};
    end
    if isempty(op.Config)
        cfg = RODA_config();
    else
        cfg = op.Config;
    end
    if isempty(op.DeltaX), op.DeltaX = cfg.DELTA_X; end
    if isempty(op.DeltaY), op.DeltaY = cfg.DELTA_Y; end
    info.n_original = size(pts, 1);
    info.calibrado = false;
    if op.Set > 0
        archivo = op.ArchivoCalibracion;
        if isempty(archivo)
            archivo = cfg.ARCHIVO_CALIBRACION;
        end
        pts = RODA_calibrar(pts, op.Set, archivo);
        info.calibrado = true;
    end
    pts(:, 2) = pts(:, 2) + op.DeltaX;
    pts(:, 3) = pts(:, 3) + op.DeltaY;
    if op.InvertirX
        pts(:, 2) = -pts(:, 2);
    end
    if op.InvertirY
        pts(:, 3) = -pts(:, 3);
    end
    if op.Recortar
        npts = size(pts, 1);
        cuti = npts;
        for k = 0:(npts - 1)
            if sqrt((pts(npts - k, 2) - cfg.PLATFORM_X) ^ 2 + (pts(npts - k, 3) - cfg.PLATFORM_Y) ^ 2) > cfg.CHOP_FACTOR * cfg.PLATFORM_R
                break;
            end
            cuti = npts - k - 1;
        end
        pts = pts(1:cuti, :);
    end
    info.n_final = size(pts, 1);
    info.n_recortados = info.n_original - info.n_final;
end
