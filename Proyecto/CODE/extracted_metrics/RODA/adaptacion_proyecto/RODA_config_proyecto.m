function cfg = RODA_config_proyecto(D)
%RODA_CONFIG_PROYECTO  Constantes de RODA ajustadas a la arena de UN ensayo de tu proyecto.
%   CFG = RODA_CONFIG_PROYECTO(D)   con D = ensayo estandarizado (salida de PF_estandarizar_arena / RT_estandarizar_arena).
%
%   RODA esta escrito para una alberca de 2 m de diametro (radio 100 cm) con la plataforma en (-50, 10). Tus ensayos
%   traen su propia arena y plataforma (D.A), asi que aqui se parte de RODA_config() y se cambia lo siguiente:
%     * ARENA_R, CENTRE_X/Y, PLATFORM_X/Y y PLATFORM_R: los de la arena de ESTE ensayo (D.A).
%     * DELTA_X/Y = 0: tus coordenadas ya vienen centradas en (0,0); RODA las movia con (-100,-100) porque
%       EthoVision las entrega con el origen en una esquina.
%     * AUTO_CALIBRAR = false: la calibracion de camara es solo para los CSV de EthoVision.
%     * Los umbrales escritos en cm (extension y simplificacion de bucles, paso minimo de velocidad) se multiplican por
%       f = radio de tu alberca / 100, para que valgan lo mismo RELATIVO a la alberca (en una de 100 cm de diametro, f = 0.5).
%   NO se escalan: PROXIMITY_FACTOR (RODA lo define como 6 x radio de la plataforma) ni CHOP_FACTOR (1.5 x radio de la plataforma);
%   esos ya dependen de la plataforma de tu arena.
    cfg = RODA_config();
    R = D.A.maze_diam / 2;
    f = R / cfg.ARENA_R;
    cfg.ARENA_R    = R;
    cfg.CENTRE_X   = D.A.centre(1);
    cfg.CENTRE_Y   = D.A.centre(2);
    cfg.PLATFORM_X = D.A.goal(1);
    cfg.PLATFORM_Y = D.A.goal(2);
    cfg.PLATFORM_R = D.A.goal_diam / 2;
    cfg.LONGEST_LOOP_EXTENSION = cfg.LONGEST_LOOP_EXTENSION * f;
    cfg.LOOP_SIMPLIFICATION    = cfg.LOOP_SIMPLIFICATION * f;
    cfg.MIN_STEP_AVG_SPEED     = cfg.MIN_STEP_AVG_SPEED * f;
    cfg.MIN_STEP_SPEED_PROFILE = cfg.MIN_STEP_SPEED_PROFILE * f;
    cfg.DELTA_X = 0;
    cfg.DELTA_Y = 0;
    cfg.AUTO_CALIBRAR = false;
    cfg.ESCALA_ARENA = f;                      % (campo extra, informativo)
end
