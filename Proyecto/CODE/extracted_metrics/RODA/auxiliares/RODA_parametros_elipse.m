function [a, b, theta] = RODA_parametros_elipse(A)
%RODA_PARAMETROS_ELIPSE  Semiejes e inclinacion de la elipse de matriz A.
%   [a, b, theta] = RODA_PARAMETROS_ELIPSE(A):  a = semieje MENOR, b = semieje MAYOR
%   (a <= b por el orden de los valores singulares), theta = acos(V(1,1)) en rad.
%   Nota: el signo de V(1,1) depende de la implementacion del SVD; theta
%   puede salir como theta o pi - theta segun la version de MATLAB/LAPACK.
%   Origen: features/ellipse_parameters.m
    [~, d, v] = svd(A);
    a = 1 ./ sqrt(d(1, 1));
    b = 1 ./ sqrt(d(2, 2));
    theta = acos(v(1, 1));
end
