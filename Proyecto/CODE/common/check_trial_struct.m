function problems = check_trial_struct(s, expectedName)
% CHECK_TRIAL_STRUCT  Revisa el CONTENIDO de una trayectoria (struct con los
% campos id, probe, t, x, y, arena). Devuelve una lista (cell) de problemas;
% vacia = todo correcto. expectedName (opcional): el id debe ser igual a este texto
% (el nombre del archivo sin .mat).

sch = standard_schema();
problems = {};

fn = fieldnames(s);
if ~isequal(sort(fn(:)), sort(sch.trial_vars(:)))
    problems{end+1} = 'Las variables no son exactamente: id, probe, t, x, y, arena.';
    return
end

% id
if ~ischar(s.id) || isempty(s.id) || ~isrow(s.id) || isempty(regexp(s.id, sch.id_pattern, 'once'))
    problems{end+1} = 'id no tiene el formato DATASET-CEPA-RR-DD-EE.';
elseif nargin >= 2 && ~strcmp(s.id, expectedName)
    problems{end+1} = sprintf('el id (%s) no coincide con el nombre del archivo (%s).', s.id, expectedName);
end

% probe
if ~(islogical(s.probe) && isscalar(s.probe))
    problems{end+1} = 'probe debe ser logical escalar (true/false).';
end

% t, x, y
t = s.t; x = s.x; y = s.y;
if ~(isa(t, 'double') && isa(x, 'double') && isa(y, 'double') && ...
     iscolumn(t) && iscolumn(x) && iscolumn(y) && ...
     numel(t) >= 1 && numel(x) == numel(t) && numel(y) == numel(t))
    problems{end+1} = 't, x, y deben ser vectores columna double de igual longitud (>= 1).';
else
    if any(~isfinite(t)) || any(diff(t) <= 0) || t(1) < 0
        problems{end+1} = 't debe ser finito, >= 0 y estrictamente creciente.';
    end
    if any(isinf(x)) || any(isinf(y))
        problems{end+1} = 'x o y contienen Inf.';
    end
    if any(isnan(x) ~= isnan(y))
        problems{end+1} = 'hay muestras con solo una coordenada faltante (x e y deben faltar juntas).';
    end
end

% arena
a = s.arena;
if ~isstruct(a) || ~isequal(fieldnames(a), sch.arena(:))
    problems{end+1} = 'arena no tiene los campos cx, cy, r, goal_x, goal_y, goal_r (en ese orden).';
else
    for k = 1:numel(sch.arena)
        v = a.(sch.arena{k});
        if ~(isnumeric(v) && isscalar(v) && ~isinf(v))
            problems{end+1} = sprintf('arena.%s debe ser un numero escalar (NaN si no se conoce).', sch.arena{k}); %#ok<AGROW>
        end
    end
    if isnumeric(a.cx) && isnumeric(a.cy) && isnumeric(a.r) && isscalar(a.cx) && isscalar(a.cy) && isscalar(a.r)
        if ~(isfinite(a.cx) && isfinite(a.cy) && isfinite(a.r) && a.r > 0)
            problems{end+1} = 'arena.cx, cy y r deben ser finitos y r > 0.';
        end
    end
end
end
