function nombre = dataset_name_v1(codigo)
% codigo del dataset (el prefijo del id: PF, RT, ...) -> nombre que se usa en carpetas y archivos
% para agregar un dataset nuevo basta una fila en esta tabla (si no esta, se devuelve el mismo texto)

tabla = { 'PF', 'Pathfinder'; ...
          'RT', 'Rtrack'; ...
          'VC', 'ValueComplexity'; ...
          'CD', 'CyclinD2'; ...
          'RD', 'RODA' };

nombre = char(codigo);
fila = find(strcmp(tabla(:, 1), upper(nombre)), 1);
if ~isempty(fila), nombre = tabla{fila, 2}; end
end
