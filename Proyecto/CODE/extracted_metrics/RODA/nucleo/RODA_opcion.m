function v = RODA_opcion(op, nombre, defecto)
%RODA_OPCION  Devuelve op.(nombre) si existe y no esta vacio; si no, DEFECTO.
    if isstruct(op) && isfield(op, nombre) && ~isempty(op.(nombre))
        v = op.(nombre);
    else
        v = defecto;
    end
end
