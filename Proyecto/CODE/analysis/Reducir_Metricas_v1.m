function Rd = Reducir_Metricas_v1(T, varargin)
%REDUCIR_METRICAS_V1  Agrupa las metricas que miden casi lo mismo y conserva UNA por grupo.
%
%   Mide la similitud entre metricas con |correlacion de Spearman| (por rangos: no depende de las unidades, ni de colas largas, ni de valores
%   centinela como el 999995.5 de RODA_Min_distance_to_platform). Agrupa con enlace COMPLETO: dentro de un grupo, TODO par de metricas tiene
%   |rho| >= Umbral. De cada grupo se queda la metrica mas representativa (la de mayor |rho| medio con las demas del grupo, el medoide);
%   asi se pierde la menor informacion posible. Cuantas metricas descarta lo decide el Umbral, no un numero fijado de antemano.
%
%   USO
%     Rd = Reducir_Metricas_v1(Tabla)                           12 de PF + las columnas RODA_ de la tabla (menos las excluidas)
%     Rd = Reducir_Metricas_v1(Tabla, 'Umbral', 0.80)           mas agresivo: agrupa mas metricas
%     Rd = Reducir_Metricas_v1(Tabla, 'Preferir', 'PF')         si un grupo mezcla PF y RODA, elige solo entre las PF (o 'RODA')
%     Rd = Reducir_Metricas_v1(Tabla, 'Metricas', {'IPE','RODA_Path_length', ...}, 'Excluir', {})
%
%   OPCIONES
%     'Metricas'  'auto'   'auto' = las 12 de Pathfinder + todas las columnas que empiezan con RODA_; o una lista (cellstr)
%     'Excluir'   {RODA_N_puntos, RODA_Boundary_centre_x, RODA_Boundary_centre_y, RODA_Boundary_inclination, RODA_Mean_angle}
%                 N_puntos es un conteo de contabilidad; las otras cuatro dependen de DONDE esta la plataforma y de la orientacion de la arena,
%                 no de como nada el raton: agruparian ensayos por el diseno del experimento (fase o posicion de la meta), no por estrategia.
%                 Pon 'Excluir', {} para incluirlas.
%     'Umbral'    0.85     |rho| minimo entre TODOS los pares de un grupo
%     'Preferir'  'ninguno'  'ninguno' | 'PF' | 'RODA'
%     'Mostrar'   true
%
%   DEVUELVE  struct Rd con: Seleccion (cellstr con las metricas que se conservan, en el orden de la lista de entrada), Grupos (tabla con la
%             conservada y las descartadas de cada grupo), Correlacion (matriz |rho| con nombres), Descartadas, Parametros.
%   REQUIERE  Statistics and Machine Learning Toolbox (linkage, cluster, squareform).
%
%   LIMITE: elige por representatividad, NO por "cual separa mejor": una metrica sola no se puede juzgar sin sesgo (las discretas o muy
%   asimetricas parecen "mas agrupadas" que las demas). Quien juzga si una metrica ayuda a separar es el Explorador, con su dato nulo.

    p = inputParser;
    p.FunctionName = 'Reducir_Metricas_v1';
    addParameter(p, 'Metricas', 'auto');
    addParameter(p, 'Excluir', {'RODA_N_puntos', 'RODA_Boundary_centre_x', 'RODA_Boundary_centre_y', 'RODA_Boundary_inclination', 'RODA_Mean_angle'});
    addParameter(p, 'Umbral', 0.85);
    addParameter(p, 'Preferir', 'ninguno');
    addParameter(p, 'Mostrar', true);
    parse(p, varargin{:});
    o = p.Results;
    if ~istable(T), error('Reducir:tabla', 'El primer argumento debe ser la tabla de metricas.'); end
    if ~ismember(lower(char(o.Preferir)), {'ninguno', 'pf', 'roda'}), error('Reducir:preferir', 'Preferir debe ser ''ninguno'', ''PF'' o ''RODA''.'); end

    mets = nombres_metricas(T, o.Metricas, o.Excluir);
    faltan = setdiff(mets, T.Properties.VariableNames);
    if ~isempty(faltan), error('Reducir:columnas', 'Faltan columnas en la tabla: %s', strjoin(faltan, ', ')); end
    d = numel(mets);
    if d < 2, error('Reducir:pocas', 'Se necesitan al menos 2 metricas.'); end

    % rangos por columna (los NaN se quedan NaN); columnas constantes o casi vacias se descartan antes
    n = height(T);
    Rk = NaN(n, d);
    usable = true(1, d);
    for j = 1:d
        v = double(T.(mets{j}));
        ok = isfinite(v);
        if sum(ok) < 20 || numel(unique(v(ok))) < 2
            usable(j) = false;
            continue
        end
        Rk(ok, j) = rangos_medios_nan(v(ok));
    end
    if any(~usable)
        fprintf('Se omiten por constantes o casi vacias: %s\n', strjoin(mets(~usable), ', '));
    end
    mets = mets(usable);
    Rk = Rk(:, usable);
    d = numel(mets);

    C = abs(corrcoef(Rk, 'Rows', 'pairwise'));
    C(~isfinite(C)) = 0;
    C = (C + C') / 2;
    Dm = 1 - C;
    Dm(1:d + 1:end) = 0;
    Dm = max(Dm, 0);
    Zl = linkage(squareform(Dm, 'tovector'), 'complete');
    g = cluster(Zl, 'cutoff', 1 - o.Umbral, 'Criterion', 'distance');

    esPF = ~strncmp(mets, 'RODA_', 5);
    ng = max(g);
    cons = false(1, d);
    filas = cell(ng, 5);
    for u = 1:ng
        m = find(g == u);
        cand = m;
        switch lower(char(o.Preferir))
            case 'pf',   if any(esPF(m)),  cand = m(esPF(m));  end
            case 'roda', if any(~esPF(m)), cand = m(~esPF(m)); end
        end
        if numel(m) == 1
            rep = m;  rmed = 1;
        else
            sub = C(cand, m);                                   % cada candidata contra todos los miembros del grupo
            prom = (sum(sub, 2) - 1) / (numel(m) - 1);
            [rmed, ir] = max(prom);
            rep = cand(ir);
        end
        cons(rep) = true;
        desc = mets(setdiff(m, rep));
        filas(u, :) = {u, numel(m), mets{rep}, strjoin(desc, ', '), rmed};
    end
    Grupos = cell2table(filas, 'VariableNames', {'Grupo', 'N_metricas', 'Conservada', 'Descartadas', 'Rho_medio_con_conservada'});
    Grupos = sortrows(Grupos, 'N_metricas', 'descend');

    Rd = struct();
    Rd.Seleccion = mets(cons);
    Rd.Descartadas = mets(~cons);
    Rd.Grupos = Grupos;
    Rd.Correlacion = array2table(C, 'VariableNames', matlab.lang.makeValidName(mets), 'RowNames', mets);
    Rd.Parametros = o;

    if o.Mostrar
        fprintf('Reduccion por redundancia (|rho| >= %.2f entre todos los pares del grupo): %d metricas -> %d.\n', o.Umbral, d, nnz(cons));
        for u = 1:height(Grupos)
            if Grupos.N_metricas(u) > 1
                fprintf('   se queda %-40s  descarta: %s\n', Grupos.Conservada{u}, Grupos.Descartadas{u});
            end
        end
        solas = Grupos.Conservada(Grupos.N_metricas == 1);
        if ~isempty(solas), fprintf('   sin pareja (se quedan): %s\n', strjoin(solas', ', ')); end
    end
end

function mets = nombres_metricas(T, metricas, excluir)
% Lista de metricas: las 12 de Pathfinder + columnas RODA_ de la tabla, o la lista dada; menos las excluidas.
    defPF = {'IPE', 'Average_heading_error', 'Distance_to_swim_path_centroid', 'Average_distance_to_goal', 'Distance_covered', ...
             'Percent_in_angular_corridor', 'Percent_in_annulus_zone', 'Quadrants_visited', 'Percent_of_maze_traversed', ...
             'Average_distance_to_centre_of_maze', 'Percent_in_smaller_thigmotaxis_zone', 'Percent_in_full_thigmotaxis_zone'};
    if (ischar(metricas) || isstring(metricas)) && strcmpi(char(metricas), 'auto')
        vn = T.Properties.VariableNames;
        mets = [defPF(ismember(defPF, vn)), vn(strncmp(vn, 'RODA_', 5))];
    else
        mets = cellstr(string(metricas));
    end
    mets = mets(:)';
    excluir = cellstr(string(excluir));
    mets = mets(~ismember(mets, excluir));
end

function r = rangos_medios_nan(v)
% Rangos de un vector (empates con rango medio).
    n = numel(v);
    [s, o] = sort(v(:));
    id = cumsum([true; diff(s) ~= 0]);
    i1 = accumarray(id, (1:n)', [], @min);
    i2 = accumarray(id, (1:n)', [], @max);
    r = zeros(n, 1);
    r(o) = (i1(id) + i2(id)) / 2;
end
