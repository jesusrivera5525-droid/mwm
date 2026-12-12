function R = Prueba_Segmentacion_v1(codigo, varargin)
%PRUEBA_SEGMENTACION_V1  A) efecto de la flotacion  B) cambio de regimen dentro del ensayo.
%   Prueba_Segmentacion_v1('autoprueba')   % PRIMERO: calibra la prueba B con datos sinteticos
%   R = Prueba_Segmentacion_v1('PF')
%   R = Prueba_Segmentacion_v1('PF', 'Umbral', 3)
    if nargin < 1, codigo = 'PF'; end
    p = inputParser;
    addParameter(p, 'Umbral', 5);            % cm/s
    addParameter(p, 'Barrido', [2 3 5]);     % cm/s, solo prevalencia
    addParameter(p, 'DurMin', 1);            % s por episodio
    addParameter(p, 'Ventana', 1);           % s, suavizado de velocidad
    addParameter(p, 'NNulo', 20);
    addParameter(p, 'B', 999);
    addParameter(p, 'MinSeg', 5);            % bins de 1 s
    addParameter(p, 'Semilla', 1);
    parse(p, varargin{:});  o = p.Results;
    rng(o.Semilla);
    if strcmpi(codigo, 'autoprueba'), R = autoprueba(o); return; end

    aqui = fileparts(mfilename('fullpath'));  raiz = fileparts(fileparts(aqui));
    addpath(aqui, fullfile(raiz, 'CODE', 'common'));
    addpath(genpath(fullfile(raiz, 'CODE', 'extracted_metrics')));
    sch = standard_schema();
    L = [];
    for g = 1:numel(sch.groups)
        L = [L; dir(fullfile(raiz, 'DATA', sch.dir_all, sch.groups{g}, [upper(codigo) '-*.mat']))]; %#ok<AGROW>
    end
    n = numel(L);  assert(n > 0, 'No hay ensayos %s.', codigo);

    F = {'PF_ipe','PF_error_rumbo_promedio','PF_dist_centroide','PF_dist_media_meta','PF_distancia_recorrida', ...
         'PF_pct_corredor','PF_pct_anillo','PF_cuadrantes_visitados','PF_pct_alberca_recorrida', ...
         'PF_dist_media_centro','PF_pct_thigmo_chica','PF_pct_thigmo_completa'};
    cols = {'IPE','Average_heading_error','Distance_to_swim_path_centroid','Average_distance_to_goal','Distance_covered', ...
            'Percent_in_angular_corridor','Percent_in_annulus_zone','Quadrants_visited','Percent_of_maze_traversed', ...
            'Average_distance_to_centre_of_maze','Percent_in_smaller_thigmotaxis_zone','Percent_in_full_thigmotaxis_zone'};
    M0 = NaN(n,12);  M1 = M0;  Mz = NaN(n,12,o.NNulo);
    frac = NaN(n, numel(o.Barrido));  fracRef = NaN(n,1);
    pval = NaN(n,1);  tau = NaN(n,1);  rad = NaN(n,1);  camino = NaN(n,1);
    id = strings(n,1);

    for i = 1:n
        if mod(i, 100) == 0, fprintf('  %d / %d\n', i, n); end
        ruta = fullfile(L(i).folder, L(i).name);
        id(i) = string(erase(L(i).name, '.mat'));
        S = load(ruta, 'probe');
        D = PF_estandarizar_arena(ruta);
        if D.n < 5, continue; end
        rad(i) = D.A.maze_diam / 2;
        camino(i) = sum(hypot(diff(D.X), diff(D.Y)));
        dt = diff(D.T);  v = velocidad(D, o.Ventana);

        % --- A: flotacion
        for u = 1:numel(o.Barrido)
            f = flotacion(D, v, o.Barrido(u), o.DurMin, S.probe);
            frac(i,u) = sum(dt(f)) / sum(dt);
        end
        fl = flotacion(D, v, o.Umbral, o.DurMin, S.probe);
        fracRef(i) = sum(dt(fl)) / sum(dt);
        M0(i,:) = metricas(D, F);
        if any(fl)
            M1(i,:) = metricas(quitar(D, fl), F);
            for r = 1:o.NNulo
                Mz(i,:,r) = metricas(quitar(D, al_azar(fl)), F);
            end
        else
            M1(i,:) = M0(i,:);
            Mz(i,:,:) = repmat(M0(i,:), 1, 1, o.NNulo);
        end

        % --- B: punto de cambio
        Sr = series(D);
        pval(i) = prueba_cambio(Sr, o.MinSeg, o.B);
        tau(i) = t_autocorr(Sr(:,1));
    end

    % --- resumen A
    c = fracRef > 0;
    de = std(M0, 0, 1, 'omitnan');  de(de == 0) = NaN;
    dF = median(abs(M1(c,:) - M0(c,:)), 1, 'omitnan') ./ de;
    dA = median(mean(abs(Mz(c,:,:) - M0(c,:)), 3), 1, 'omitnan') ./ de;
    R.Metricas = table(string(cols'), dF', dA', (dF - dA)', ...
        'VariableNames', {'Metrica','Cambio_flotacion_DE','Cambio_azar_DE','Exceso_DE'});
    ok = isfinite(fracRef);
    R.Prevalencia = table(o.Barrido(:), 100*mean(frac(ok,:) >= 0.10, 1)', ...
        'VariableNames', {'Umbral_cm_s','Pct_ensayos_con_10pct_flotando'});
    R.CambioEstrategia = [NaN NaN];          % [flotacion, azar] en %
    if strcmpi(codigo, 'PF') && any(c)
        E0 = cascada(M0, rad, cols);  E1 = cascada(M1, rad, cols);
        ez = zeros(o.NNulo,1);
        for r = 1:o.NNulo
            Ez = cascada(Mz(:,:,r), rad, cols);
            ez(r) = mean(Ez(c) ~= E0(c));
        end
        R.CambioEstrategia = 100 * [mean(E1(c) ~= E0(c)), mean(ez)];
    end

    % --- resumen B
    ev = isfinite(pval);
    sig = false(n,1);  sig(ev) = fdr_bh(pval(ev), 0.05);
    R.Cambio = struct('evaluables', sum(ev), 'no_evaluables', sum(~ev), ...
        'pct_p05', 100*mean(pval(ev) < 0.05), 'pct_fdr', 100*mean(sig(ev)), ...
        'tau_mediana_s', median(tau, 'omitnan'));
    R.PctSegmentableRODA = 100*mean(camino(ok) > 2.5*rad(ok));
    R.PorEnsayo = table(id, fracRef, camino, pval, sig, tau, ...
        'VariableNames', {'ID','Frac_flotando','Camino_cm','p_cambio','Significativo_FDR','Tau_s'});

    disp(R.Prevalencia);  disp(R.Metricas);
    fprintf('Cambio de estrategia: flotacion %.1f %% | azar %.1f %%\n', R.CambioEstrategia);
    disp(R.Cambio);
    fprintf('Ensayos con camino > 2.5 radios: %.1f %%\n', R.PctSegmentableRODA);

    sal = fullfile(raiz, 'RESULTADOS', ['An' char(225) 'lisis_M' char(233) 'tricas_PF'], ...
                   dataset_name_v1(codigo), ['Segmentacion_' datestr(now, 'yyyymmdd_HHMMSS')]);
    mkdir(sal);
    save(fullfile(sal, 'Segmentacion.mat'), 'R', 'o');
    writetable(R.PorEnsayo, fullfile(sal, 'por_ensayo.csv'));
    fprintf('Guardado en: %s\n', sal);
end

function m = metricas(D, F)
    m = NaN(1, numel(F));
    for k = 1:numel(F)
        T = feval(F{k}, D);  m(k) = T{1,2};
    end
end

function E = cascada(M, rad, cols)
    T = array2table(M, 'VariableNames', cols);  T.Arena_radio_cm = rad;
    C = Cascada_Pathfinder_v3(T, 'Mostrar', false, 'Graficar', false, 'Guardar', false);
    E = C.Tabla.Estrategia;
end

function v = velocidad(D, win)
    dt = diff(D.T);  paso = hypot(diff(D.X), diff(D.Y));
    tm = D.T(1:end-1) + dt/2;  v = zeros(size(dt));
    for k = 1:numel(dt)
        m = abs(tm - tm(k)) <= win/2;
        v(k) = sum(paso(m)) / sum(dt(m));
    end
end

function f = flotacion(D, v, umbral, durMin, esProbe)
    f = v < umbral;  dt = diff(D.T);
    if ~esProbe      % estar quieto sobre la plataforma al final no es flotar
        dentro = hypot(D.X - D.A.goal(1), D.Y - D.A.goal(2)) <= 1.5*D.A.goal_diam/2;
        ult = find(~dentro, 1, 'last');
        if isempty(ult), ult = 1; end
        if ult < D.n, f(ult:end) = false; end
    end
    [ini, fin] = rachas(f);
    for k = 1:numel(ini)
        if sum(dt(ini(k):fin(k))) < durMin, f(ini(k):fin(k)) = false; end
    end
end

function [ini, fin] = rachas(f)
    d = diff([false; f(:); false]);
    ini = find(d == 1);  fin = find(d == -1) - 1;
end

function D2 = quitar(D, f)
% Quita intervalos y cierra el hueco de tiempo (PF_ipe usa la duracion total).
    dt = diff(D.T);  k = [1; find(~f) + 1];
    D2 = D;  D2.X = D.X(k);  D2.Y = D.Y(k);
    D2.T = D.T(1) + [0; cumsum(dt(~f))];  D2.n = numel(k);
end

function g = al_azar(f)
% Mismos episodios (numero y largo), en posiciones aleatorias sin encimarse.
    [ini, fin] = rachas(f);
    len = fin - ini + 1;  len = len(randperm(numel(len)));
    cortes = sort(randi([0, numel(f) - sum(len)], numel(len), 1));
    g = false(size(f));  previo = 0;
    for k = 1:numel(len)
        s = cortes(k) + previo + 1;
        g(s:s+len(k)-1) = true;
        previo = previo + len(k);
    end
end

function S = series(D)
% Por bin de 1 s: [radio relativo, velocidad, giro medio]
    dt = diff(D.T);  dx = diff(D.X);  dy = diff(D.Y);  paso = hypot(dx, dy);
    giro = [0; abs(mod(diff(atan2(dy, dx)) + pi, 2*pi) - pi)];
    r = hypot(D.X(2:end), D.Y(2:end)) / (D.A.maze_diam/2);
    [~, ~, b] = unique(floor(D.T(2:end) - D.T(1)));
    S = [accumarray(b, r, [], @mean), accumarray(b, paso) ./ accumarray(b, dt), accumarray(b, giro, [], @mean)];
end

function p = prueba_cambio(S, minSeg, B)
% Nula: cada serie es AR(1) sin cambio (phi con correccion de sesgo). Conservadora y de baja potencia.
    n = size(S,1);  p = NaN;
    if n < max(20, 2*minSeg), return; end
    obs = estadistico(tipificar(S), minSeg);
    E = S - mean(S,1);
    phi = sum(E(2:n,:).*E(1:n-1,:), 1) ./ sum(E.^2, 1);
    phi(~isfinite(phi)) = 0;
    phi = min(max(phi + (1 + 3*phi)/n, 0), 0.95);
    res = E(2:n,:) - E(1:n-1,:).*phi;  res = res - mean(res,1);
    mayores = 0;  x = zeros(n+100, size(S,2));
    for b = 1:B
        e = res(randi(n-1, n+100, 1), :);
        for j = 1:size(S,2), x(:,j) = filter(1, [1 -phi(j)], e(:,j)); end
        mayores = mayores + (estadistico(tipificar(x(101:end,:)), minSeg) >= obs);
    end
    p = (1 + mayores) / (1 + B);
end

function Z = tipificar(S)
    de = std(S, 0, 1);  de(de == 0) = 1;
    Z = (S - mean(S,1)) ./ de;
end

function s = estadistico(Z, minSeg)
    n = size(Z,1);  C = cumsum(Z, 1);  k = (minSeg:n-minSeg)';
    dif = C(k,:)./k - (C(end,:) - C(k,:))./(n - k);
    s = max(sum(dif.^2, 2) .* k .* (n - k) / n);
end

function t = t_autocorr(x)
    x = x - mean(x);  n = numel(x);  t = NaN;
    if n < 10 || all(x == 0), return; end
    for k = 1:n-1
        if sum(x(1:n-k).*x(1+k:n)) / sum(x.^2) < exp(-1), t = k; return; end
    end
end

function s = fdr_bh(p, q)
    ps = sort(p(:));  m = numel(ps);
    k = find(ps <= (1:m)'/m*q, 1, 'last');
    if isempty(k), s = false(size(p)); else, s = p <= ps(k); end
end

function R = autoprueba(o)
% Falsos positivos (sin cambio) y potencia (salto de 1.5 DE a la mitad), 60 y 90 s.
    [tt, nn] = ndgrid([1 3 6], [60 90]);  nRep = 200;  res = zeros(numel(tt), 2);
    for i = 1:numel(tt)
        phi = exp(-1/tt(i));
        for h = 0:1
            pv = zeros(nRep,1);
            for r = 1:nRep
                S = filter(sqrt(1-phi^2), [1 -phi], randn(200+nn(i), 3));
                S = S(201:end,:);
                S(nn(i)/2+1:end,1) = S(nn(i)/2+1:end,1) + 1.5*h;
                pv(r) = prueba_cambio(S, o.MinSeg, 199);
            end
            res(i,h+1) = 100*mean(pv < 0.05);
        end
    end
    R = table(tt(:), nn(:), res(:,1), res(:,2), 'VariableNames', {'Tau_s','Duracion_s','Falsos_positivos_pct','Potencia_pct'});
    disp(R);
end
