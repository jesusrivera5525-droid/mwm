function cfg = RODA_config()
%RODA_CONFIG  Constantes de RODA (mwm_trajectories) para el MWM del articulo.
%   CFG = RODA_CONFIG() devuelve una estructura con las constantes que usan
%   las metricas. Si cambias de arena/plataforma, edita ESTE archivo (o pasa
%   una estructura propia con la opcion 'Config').
%
%   Origen: config/morris_water_maze/config_mwm.m y constantes escritas
%   directamente en features/*.m e import/noldus/load_trajectories.m.
    % --- arena (piscina de 2 m de diametro), cm
    cfg.ARENA_R  = 100;
    cfg.CENTRE_X = 0;
    cfg.CENTRE_Y = 0;
    % --- plataforma (12 cm de diametro), cm
    cfg.PLATFORM_X = -50;
    cfg.PLATFORM_Y = 10;
    cfg.PLATFORM_R = 6;
    % --- parametros de las metricas
    cfg.PROXIMITY_FACTOR       = 6;    % P_plat: radio del circulo = 6 * PLATFORM_R (registro de config_mwm.m)
    cfg.LONGEST_LOOP_EXTENSION = 40;   % cm, extension maxima para cerrar un bucle (L_max)
    cfg.LOOP_SIMPLIFICATION    = 4;    % cm, trajectory_longest_loop usa traj.simplify(4)
    cfg.MIN_STEP_AVG_SPEED     = 1;    % cm, 'MinLength' de trajectory_average_speed
    cfg.MIN_STEP_SPEED_PROFILE = 3;    % cm, umbral de trajectory_speed_impl
    cfg.ELLIPSE_TOL            = 1e-2; % tolerancia de min_enclosing_ellipsoid (trajectory_boundaries)
    % --- preprocesado (load_trajectories.m)
    cfg.DELTA_X     = -100;            % load_trajectories(..., 'DeltaX', -100, 'DeltaY', -100)
    cfg.DELTA_Y     = -100;
    cfg.CHOP_FACTOR = 1.5;             % se recortan los puntos finales a <= 1.5*PLATFORM_R de la plataforma
    % Calibracion de camara (results/generated/calibration_data_123.mat del repositorio original).
    % Se incluye una copia en datos_ejemplo/. Si AUTO_CALIBRAR = true, los CSV que esten dentro de una
    % carpeta set1/, set2/ o set3/ se calibran automaticamente con ese set (como hace RODA).
    % Para desactivarlo en una llamada: 'Set', 0.
    raiz = fileparts(fileparts(mfilename('fullpath')));
    cfg.ARCHIVO_CALIBRACION = fullfile(raiz, 'datos_ejemplo', 'calibration_data_123.mat');
    cfg.AUTO_CALIBRAR = true;
    % --- orden de las 8 metricas del clustering (DEFAULT_FEATURE_SET)
    cfg.ORDEN_CLUSTERING = {'r_12', 'r_iqr', 'f', 'D_ctr', 'Ri_CV', 'P_plat', 'ecc', 'L_max'};
end
