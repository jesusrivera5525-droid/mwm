function [A, C] = RODA_elipsoide_minimo(P, tol)
%RODA_ELIPSOIDE_MINIMO  Elipse de area minima que envuelve N puntos 2-D (Khachiyan).
%   [A, C] = RODA_ELIPSOIDE_MINIMO(P, TOL)  con P = matriz 2xN de puntos.
%   A = matriz de la elipse ((x-C)' * A * (x-C) <= 1), C = centro.
%   Basado en Moshtagh, "Minimum volume enclosing ellipsoids".
%   Origen: features/min_enclosing_ellipsoid.m (misma formula; se agrega un
%   tope de 1e5 iteraciones solo para evitar bucles infinitos con datos degenerados).
%
%   VERSION RAPIDA (B1, 05/12/2026): el calculo es el mismo, pero ya no se arman matrices de N x N en cada iteracion.
%     Antes:  X = Q*diag(u)*Q'                 M = diag(Q'*inv(X)*Q)
%     Ahora:  X = (Q.*u')*Q'   (matriz 3x3)    M = sum(Q.*(X\Q), 1)'   (un numero por punto)
%   Matematicamente identico; en una prueba con 2250 puntos dio las mismas iteraciones y una diferencia maxima de 1e-16 en los pesos,
%   unas 100 veces mas rapido. La version anterior queda en el historico como RODA_elipsoide_minimo_v1.
    d = size(P, 1);
    N = size(P, 2);
    Q = [P; ones(1, N)];
    err = 1;
    u = (1 / N) * ones(N, 1);
    it = 0;
    while err > tol && it < 1e5
        X = (Q .* u') * Q';
        M = sum(Q .* (X \ Q), 1)';
        [maximo, j] = max(M);
        step_size = (maximo - d - 1) / ((d + 1) * (maximo - 1));
        new_u = (1 - step_size) * u;
        new_u(j) = new_u(j) + step_size;
        err = norm(new_u - u);
        u = new_u;
        it = it + 1;
    end
    A = (1 / d) * inv((P .* u') * P' - (P * u) * (P * u)');
    C = P * u;
end
