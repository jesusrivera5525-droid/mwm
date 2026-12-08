function fase = fase_experimento_v2(codigo_dataset, dia, probe)
% fase del experimento segun el dataset (prefijo del id) y el dia; probe = true si el ensayo esta marcado como probe
% para agregar un dataset nuevo, agrega aqui otro "case" con sus dias

if nargin < 3 || isempty(probe), probe = false; end
fase = 'sin fase definida';
switch upper(char(codigo_dataset))
    case 'PF'
        if dia >= 1 && dia <= 8,       fase = 'Adquisicion';
        elseif dia == 9,               fase = 'Probe';
        elseif dia == 10,              fase = 'Reentrenamiento';
        elseif dia >= 11 && dia <= 13, fase = 'Reversal';
        elseif dia == 14,              fase = 'Probe reversal';
        elseif dia == 15,              fase = 'Plataforma visible';
        end
    case 'RT'
        % la plataforma esta en un lugar los dias 1-3 y en otro los dias 4-5 (ver LEEME_Rtrack)
        if dia >= 1 && dia <= 3,       fase = 'Adquisicion';
        elseif dia >= 4 && dia <= 5,   fase = 'Plataforma movida';
        end
        if probe, fase = 'Probe'; end
    case 'RD'
        % RODA: dias 1 a 3 de entrenamiento; el dia 4 (solo set3) es un probe y 3 ensayos de reversal con la plataforma en otro lugar
        % (carpetas day4_probe y day4_reversal de los originales). El probe se marca con probe = true.
        if dia >= 1 && dia <= 3,       fase = 'Adquisicion';
        elseif dia == 4,               fase = 'Reversal';
        end
        if probe, fase = 'Probe'; end
    otherwise
        % VC, CD y demas: no hay fases definidas por dia, solo se distingue el probe
        if probe, fase = 'Probe'; end
end
end
