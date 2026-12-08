function [ok, problems] = validate_trial_mat(file, ref, verbose)
% VALIDATE_TRIAL_MAT  Comprueba que un archivo de trayectoria cumple el formato 2.0.
%
%   ok = validate_trial_mat('RT-B6-09-01-01.mat')
%   [ok, problems] = validate_trial_mat(file, ref, false)
%
%   ref (opcional): struct con id, probe, t, x, y, arena; si se da, ademas se
%   comprueba que el archivo contiene EXACTAMENTE esos valores (comparacion
%   exacta, contando los NaN en la misma posicion). verbose=false no imprime.
%   No modifica nada.

if nargin < 2, ref = []; end
if nargin < 3, verbose = true; end
sch = standard_schema();

[~, nm] = fileparts(file);
S = load(file);
problems = check_trial_struct(S, nm);

if isempty(problems) && ~isempty(ref)
    if ~strcmp(S.id, ref.id), problems{end+1} = 'id distinto al esperado.'; end
    if S.probe ~= ref.probe, problems{end+1} = 'probe distinto al esperado.'; end
    if ~same_nan(S.t, ref.t), problems{end+1} = 't distinto al esperado.'; end
    if ~same_nan(S.x, ref.x), problems{end+1} = 'x distinto al esperado.'; end
    if ~same_nan(S.y, ref.y), problems{end+1} = 'y distinto al esperado.'; end
    for k = 1:numel(sch.arena)
        if ~same_nan(S.arena.(sch.arena{k}), ref.arena.(sch.arena{k}))
            problems{end+1} = sprintf('arena.%s distinto al esperado.', sch.arena{k}); %#ok<AGROW>
        end
    end
end

ok = isempty(problems);
if verbose
    if ok
        fprintf('  VALIDACION OK: %s\n', nm);
    else
        fprintf('  VALIDACION FALLO: %s\n', nm);
        for k = 1:numel(problems), fprintf('    - %s\n', problems{k}); end
    end
end
end

function tf = same_nan(a, b)
% igualdad exacta tratando NaN == NaN
tf = isequal(size(a), size(b)) && isequal(isnan(a), isnan(b)) && all(a(~isnan(a)) == b(~isnan(b)));
end
