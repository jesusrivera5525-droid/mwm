function T = RODA_simplificar(varargin)
%RODA_SIMPLIFICAR  Quita puntos a menos de TOL cm del ultimo punto conservado.
%   T = RODA_SIMPLIFICAR(ENTRADA, 'Tolerancia', tol)  (defecto 0 = no quita nada)
%   Devuelve la matriz Nx3 [T X Y] simplificada.
%   Origen: trajectory_simplify_impl.m (traj.simplify)
%   B2 (05/12/2026): la matriz de salida se preasigna (antes crecia con T = [T; pt] dentro del bucle). Mismo resultado.
    [pts, ~, op] = RODA_cargar_datos(varargin{:});
    lmin = RODA_opcion(op, 'Tolerancia', 0);
    if isempty(pts)
        T = pts;
        return;
    end
    n = size(pts, 1);
    T = zeros(n, size(pts, 2));
    T(1, :) = pts(1, :);
    k = 1;
    prev = pts(1, :);
    for i = 2:n
        pt = pts(i, :);
        if norm(prev(:, 2:3) - pt(:, 2:3)) >= lmin
            k = k + 1;
            T(k, :) = pt;
            prev = pt;
        end
    end
    T = T(1:k, :);
end
