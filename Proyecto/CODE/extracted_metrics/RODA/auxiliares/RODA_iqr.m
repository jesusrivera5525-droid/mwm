function v = RODA_iqr(x)
%RODA_IQR  Rango intercuartil igual al iqr() de MATLAB (Q3 - Q1).
%   Usa iqr() si esta disponible (Statistics Toolbox); si no, replica su
%   definicion (percentiles de prctile: posiciones (p/100)*n + 0.5, interpolacion lineal).
    x = x(:);
    try
        v = iqr(x);
    catch
        v = percentil_matlab(x, 75) - percentil_matlab(x, 25);
    end
end

function q = percentil_matlab(x, p)
    x = sort(x(~isnan(x)));
    n = numel(x);
    if n == 0
        q = NaN;
        return;
    end
    pos = p / 100 * n + 0.5;
    if pos <= 1
        q = x(1);
    elseif pos >= n
        q = x(n);
    else
        lo = floor(pos);
        fr = pos - lo;
        q = x(lo) + fr * (x(lo + 1) - x(lo));
    end
end
