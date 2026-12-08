function E = RODA_elipse_minima(varargin)
%RODA_ELIPSE_MINIMA  Elipse de area minima que envuelve la trayectoria.
%   E = RODA_ELIPSE_MINIMA(ENTRADA, ...) devuelve una estructura con
%     E.x, E.y   centro de la elipse (cm)
%     E.a, E.b   semieje menor y mayor (cm)
%     E.inc      inclinacion (rad; ver nota de signo en RODA_parametros_elipse)
%     E.A        matriz de la elipse;  E.n_puntos  num. de puntos usados
%   Si la trayectoria tiene <= 3 puntos devuelve el centro de la arena y a = b = inc = 0
%   (igual que trajectory_boundaries). Opcion 'Elipse': estructura ya calculada
%   (se devuelve tal cual; sirve para no recalcular cuando varias metricas la usan).
%   Origen: features/trajectory_boundaries.m (+ min_enclosing_ellipsoid y ellipse_parameters)
%   Depende de: RODA_elipsoide_minimo, RODA_parametros_elipse.
    [pts, cfg, op] = RODA_cargar_datos(varargin{:});
    previa = RODA_opcion(op, 'Elipse', []);
    if ~isempty(previa)
        E = previa;
        return;
    end
    E.x = cfg.CENTRE_X;
    E.y = cfg.CENTRE_Y;
    E.a = 0;
    E.b = 0;
    E.inc = 0;
    E.A = [];
    E.n_puntos = size(pts, 1);
    if size(pts, 1) > 3
        [A, cntr] = RODA_elipsoide_minimo(pts(:, 2:3)', cfg.ELLIPSE_TOL);
        E.x = cntr(1);
        E.y = cntr(2);
        E.A = A;
        if (sum(isinf(A)) + sum(isnan(A))) == 0
            [E.a, E.b, E.inc] = RODA_parametros_elipse(A);
        end
    end
end
