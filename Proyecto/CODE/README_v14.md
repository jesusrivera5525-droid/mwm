# README — Herramienta de análisis de trayectorias del Morris Water Maze (importadores + métricas + análisis)

Versión del formato de datos: 2.0 · Versión de este README: v14 (05/12/2026)

> Todo el código del proyecto se maneja en MATLAB. La guía rectora es el *Protocolo de Tesis* (9/nov/2026); el control de lo que falta para cumplirlo está en `TODO_Protocolo_20261205.txt`.
> Estado de verificación general: la mayor parte del código se revisó de forma estática; **lo entregado el 05/12/2026 no se ha ejecutado en MATLAB** (ver sección 28).

## 1. Qué hace

Para cada dataset hay **un importador** (`CODE/import/import_<dataset>.m`) que:

1. Lee los datos originales **sin modificar ninguna coordenada ni tiempo**.
2. Separa **WT (C57BL/6)** de las demás cepas (**OTHER**).
3. Guarda **un archivo `.mat` por trayectoria** (un ensayo de un ratón en un día), con el mismo formato en todos los datasets.
4. Vuelve a leer cada archivo escrito y lo compara con lo convertido.
5. Escribe tablas de metadatos e índices.

Sobre esas trayectorias, `CODE/analysis` calcula métricas, las tabula, las agrupa sin etiquetas, las compara con Pathfinder original y explora combinaciones de métricas.

## 2. Estructura de carpetas

```
Proyecto/
├── CODE/
│   ├── README_v14.md                  (este archivo)
│   ├── common/                        piezas compartidas por todos los importadores (no tocar)
│   │   ├── standard_schema.m              define el formato Y los nombres de las carpetas
│   │   ├── dataset_name_v1.m                 código de dataset (PF, RT, VC, CD, RD) -> nombre; una fila por dataset nuevo
│   │   ├── fase_experimento_v2.m             fase del experimento según dataset y día (PF, RT, RD; probe en los demás)
│   │   ├── check_trial_struct.m           revisa el contenido de una trayectoria
│   │   ├── validate_trial_mat.m           revisa un archivo .mat de trayectoria
│   │   ├── write_standard_dataset.m       escribe carpetas, archivos y verifica
│   │   ├── write_concat_dataset_v1.m      escribe el .mat con todas las trayectorias de un dataset concatenadas (sección 26)
│   │   ├── write_dataset_metadata.m       escribe tablas de metadatos
│   │   └── write_indices.m                escribe los índices
│   ├── import/
│   │   ├── import_rtrack_json_v1.m        importador de Rtrack (v1: además escribe el archivo concatenado; sección 26)
│   │   ├── import_pathfinder_csv_v3.m     importador de Pathfinder (v2: ensayo ordenado por hora, sección 23; v3: archivo concatenado, sección 26)
│   │   ├── import_value_complexity_xlsx_v2.m importador de Value-complexity (Amir et al. 2020, código VC)
│   │   ├── import_cyclinD2_mwm_xlsx_v2.m  importador de Cyclin D2 (código CD)
│   │   └── import_RODA_xlsx_v4.m          importador de RODA (código RD); usa write_standard_dataset como los demás
│   ├── extracted_metrics/             funciones de métricas (PF_*, RT_*, RD_*, GEN_*, RODA/); el Tabulador y el Agrupador la agregan al path solos
│   └── analysis/                      funciones de análisis (leen los .mat estándar)
│       ├── Tabulador_Metricas_Trayectorias_v4.m     (sección 28: opción 'Paralelo')
│       ├── Agrupador_Trayectorias_v3.m
│       ├── Cascada_Pathfinder_v3.m
│       ├── Reducir_Metricas_v1.m          agrupa métricas redundantes y conserva una por grupo (sección 27)
│       ├── Explorador_Combinaciones_v4.m  busca combinaciones de métricas que separen grupos (sección 27)
│       ├── Prueba_metricas_PF_v1.m        dibuja cada métrica de PF sobre la trayectoria de UN ensayo (una figura por métrica)
│       ├── Comparar_Pathfinder_Original_v3.m   compara nuestra versión de PF con los resultados del software original (sección 24)
│       ├── Prueba_Sintetica_Tabulador_Agrupador_v3.m
│       ├── analisis_trayectoria_v8.m
│       ├── graficar_segmentos_tiempo_v7.m
│       ├── graficar_segmentos_distancia_v7.m
│       └── metricas_globales_v7.m
├── DATA/
│   ├── ORIGINAL_RAW_DATA/             datos ORIGINALES (puestos a mano, sin modificar); los importadores LEEN de aquí
│   │   ├── Rtrack/Raw_Data_Rtrack.json
│   │   ├── Pathfinder/*.csv   (los 16 CSV de trayectorias) y Pathfinder/ORIGINAL_OUTPUT_DATA/ (15 CSV de RESULTADOS del software original)
│   │   ├── ValueComplexity/MWM_ratones_WT_datos_crudos.xlsx
│   │   ├── CyclinD2/  (contiene Raw_MWM_Data: WT|KO/GK-XXXX/Day_N/Trial_M.xlsx)
│   │   └── RODA/raw data RODA/  (set1, set2, set3; set3 trae day4_probe, day4_reversal y problem) y calibration_data.mat en RODA/
│   ├── METADATA_DATASETS/
│   │   └── Metadatos_Rtrack/
│   │       ├── metadatos_Rtrack.csv       una fila por trayectoria
│   │       ├── resumen_Rtrack.csv         una fila por ratón
│   │       └── LEEME_Rtrack.txt           cómo leer IDs, cepas, rutas, notas del dataset
│   ├── DATASET_ADAPTED_RAW_DATA/      datos adaptados al formato estándar, ordenados por dataset
│   │   └── DATA_Rtrack/
│   │       ├── WT/RT-B6-09/RT-B6-09-01/RT-B6-09-01-01.mat ...
│   │       └── OTHER/RT-D2-09/RT-D2-09-01/RT-D2-09-01-01.mat ...
│   ├── All_RAW_BY_DATASET/            un .mat por dataset con TODAS sus trayectorias concatenadas (sección 26)
│   │   └── Rtrack/RT_ALL_TRAJECTORIES.mat (+ LEEME_RT_ALL_TRAJECTORIES.txt)
│   └── ALL_ADAPTED_RAW_DATA/          los mismos datos adaptados, todos los datasets juntos
│       ├── WT/RT-B6-09-01-01.mat ...      todas las trayectorias WT de todos los datasets, juntas
│       ├── OTHER/RT-D2-09-01-01.mat ...   todas las demás cepas, juntas
│       └── INDICE/
│           ├── INDICE_MASTER.txt          cómo leer los IDs + datasets registrados
│           └── INDICE_POR_DATASET/INDICE_Rtrack.txt
└── RESULTADOS/                        TODO lo que producen las funciones de análisis (sección 29)
    └── Análisis_Métricas_PF/
        ├── Pathfinder/ Rtrack/ RODA/ ...   tablas del Tabulador de cada dataset + subcarpetas de cada corrida
        │   └── Metadatos_Globales/         salida de metricas_globales_v7 (subcarpeta a propósito, ver sección 29)
        └── ALL_RESULTADOS/                 copia de todo lo analizado en cada corrida del Tabulador
```

**Qué es cada carpeta de `DATA`** (los nombres se definen una sola vez, en `common/standard_schema.m`):

| Carpeta | Qué contiene | Quién la escribe |
|---|---|---|
| `ORIGINAL_RAW_DATA` | Datos originales tal como se descargaron, una subcarpeta por dataset | Tú, a mano (los importadores solo la leen) |
| `DATASET_ADAPTED_RAW_DATA` | Los mismos datos ya convertidos al formato estándar, ordenados por dataset > grupo > ratón > día | Los importadores |
| `ALL_ADAPTED_RAW_DATA` | Copia idéntica de los adaptados, todos los datasets juntos (`WT` / `OTHER`), más los índices | Los importadores |
| `METADATA_DATASETS` | Tablas y `LEEME` de cada dataset | Los importadores |
| `All_RAW_BY_DATASET` | Un `.mat` por dataset con todas las trayectorias concatenadas | Los importadores |

Los archivos de `ALL_ADAPTED_RAW_DATA` son **copias idénticas** de los de `DATASET_ADAPTED_RAW_DATA` (misma trayectoria, dos lugares). `ALL_ADAPTED_RAW_DATA` separa `WT` y `OTHER` para que las B6 nunca queden mezcladas con otras cepas.

## 3. Cómo correrlo

Requisito: MATLAB R2016b o posterior para los importadores (las funciones de análisis piden R2021a o posterior).

1. Deja `Raw_Data_Rtrack.json` en `DATA/ORIGINAL_RAW_DATA/Rtrack/`.
2. En MATLAB, en **Current Folder** entra a `CODE/import`.
3. Abre `import_rtrack_json_v1.m` y pulsa **Run** (o escribe `import_rtrack_json_v1` en la Command Window).
4. Al final debe decir `Verificacion OK: 300 archivos en cada carpeta` y `=== listo ===`.

**Qué modificar:** nada, si las carpetas están como en la sección 2. Si no, edita solo el bloque `CONFIGURACION` del importador (`cfg.dataDir` y `cfg.inputFile`), o usa `import_rtrack_json_v1('C:\ruta\al.json', 'C:\ruta\DATA')`.

Si corres el importador otra vez, sobrescribe los mismos archivos con el mismo contenido. No borra nada.

**Los `RT_WT.mat` y `RT_OTHER.mat` de la versión 1.0 ya no sirven:** puedes borrarlos.

## 4. Cómo leer el ID

Formato: **`DATASET-CEPA-RATON-DIA-ENSAYO`**

```
RT-B6-09-01-01
|  |  |  |  +-- ensayo (trial) dentro del día
|  |  |  +----- día
|  |  +-------- número de ratón (el que trae el dataset original)
|  +------------ cepa (B6 = C57BL/6, D2 = DBA/2)
+--------------- dataset (RT = Rtrack, PF = Pathfinder, ...)
```

El ID es también el nombre del archivo (`RT-B6-09-01-01.mat`) y el nombre de las carpetas: `RT-B6-09` es el ratón y `RT-B6-09-01` es su día 1. El número de ratón se repite entre cepas (B6-09 y D2-09 son animales distintos); por eso el ID lleva la cepa.

## 5. Qué contiene cada archivo `.mat` (igual en todos los datasets)

```matlab
load('RT-B6-09-01-01.mat')
```
crea estas variables, y solo estas:

| Variable | Contenido |
|---|---|
| `id` | texto, igual al nombre del archivo sin `.mat` |
| `probe` | `true`/`false`: ensayo marcado como *probe* por el dataset original |
| `t` | tiempo en **segundos** desde el inicio del ensayo (columna) |
| `x`, `y` | posición en las unidades del dataset original (columnas) |
| `arena` | `cx`, `cy`, `r` (centro y radio de la arena) y `goal_x`, `goal_y`, `goal_r` (centro y radio de la plataforma) |

**`t(k)`, `x(k)` y `y(k)` son siempre la misma muestra.** Una muestra sin posición aparece como `NaN` en `x` e `y`, y `t` conserva su instante.

Cepa, ratón, día y ensayo **no** se repiten dentro del archivo: se leen del `id`. Constantes del dataset (unidades, duración nominal) están en su `LEEME`, no en cada archivo.

Ejemplos:

```matlab
load('RT-B6-09-01-01.mat')
th = linspace(0, 2*pi, 200);
figure; hold on; axis equal
plot(x, y, '-')
plot(arena.cx + arena.r*cos(th),         arena.cy + arena.r*sin(th),         'k')   % arena
plot(arena.goal_x + arena.goal_r*cos(th), arena.goal_y + arena.goal_r*sin(th), 'r')   % plataforma

ok = ~isnan(x);  plot(t(ok), x(ok))     % solo muestras con posición
validate_trial_mat('RT-B6-09-01-01.mat') % comprobar que cumple el formato
```

Para abrir todos los ensayos de un día:

```matlab
files = dir('ALL_ADAPTED_RAW_DATA/WT/RT-B6-09-01-*.mat');
for k = 1:numel(files)
    S = load(fullfile(files(k).folder, files(k).name));
    % S.t, S.x, S.y, S.arena, S.id, S.probe
end
```

## 6. Tablas de metadatos (`DATA/METADATA_DATASETS/Metadatos_Rtrack/`)

Todas las rutas son **relativas a la carpeta `DATA`** y usan `/`.

- **`metadatos_Rtrack.csv`**, una fila por trayectoria: `archivo`, `probe`, `ruta_DATASET_ADAPTED_RAW_DATA`, `ruta_ALL_ADAPTED_RAW_DATA`, `archivo_raw_original` (el JSON de donde sale) y `registro_en_original` (qué registro del JSON, p. ej. `Track_4`).
- **`resumen_Rtrack.csv`**, una fila por ratón: `cepa`, `raton`, `n_dias`, `n_trials`, `ruta_carpeta`. Con esto se ve cuántas cepas, cuántos ratones y cuántos ensayos por ratón hay.
- **`LEEME_Rtrack.txt`**: cómo leer los IDs, cepas, rutas, contenido de los archivos y notas propias del dataset.

Se abren con Excel o con `readtable('metadatos_Rtrack.csv')`.

## 7. Índices (`DATA/ALL_ADAPTED_RAW_DATA/INDICE/`)

- **`INDICE_MASTER.txt`**: explica cómo leer los IDs y lista los datasets registrados (se actualiza solo con cada importación).
- **`INDICE_POR_DATASET/INDICE_Rtrack.txt`**: encabezado con totales (registros en el original, convertidos, WT, OTHER) y la lista de IDs. **Solo aparecen trayectorias cuyo archivo se escribió, se volvió a leer y coincide exactamente** con lo convertido.

## 8. Garantías sobre los datos

- `t`, `x`, `y` son los valores **crudos** del original (`raw.t`, `raw.x`, `raw.y`): sin interpolar, suavizar ni recortar. **Único cambio: x e y de Rtrack se pasan a cm** (× 150/95, porque la arena de Rtrack mide 300 cm de diámetro).
- Las muestras vacías del original **no se eliminan**: quedan como `NaN` y `t` conserva su instante.
- Todas las revisiones de los datos ocurren **antes** de escribir: ante un error, el importador se detiene sin crear ninguna carpeta ni archivo (probado con un JSON alterado y con una cepa desconocida).
- Verificación cruzada contra las coordenadas normalizadas que Rtrack guarda aparte en el mismo JSON.
- Después de escribir, cada archivo se lee de nuevo y se compara con lo convertido (comparación exacta, `NaN` incluidos).
- Verificación hecha para los archivos incluidos: las **221 016 muestras** de las 300 trayectorias se compararon contra el JSON con una herramienta independiente (Python): **0 diferencias**; los 600 archivos están, las copias de `ALL_ADAPTED_RAW_DATA` son idénticas byte a byte, y cada trayectoria aparece una sola vez.

## 9. Particularidades del dataset Rtrack

Están también en `LEEME_Rtrack.txt`, generadas desde los datos:

- 300 trayectorias: 10 ratones (números 6 a 10 en cada cepa) × 5 días × 6 ensayos. **150 B6 (WT)** y **150 D2 (OTHER)**.
- **La plataforma cambia de lugar:** días 1–3 (`Arena_SW`) en x=121.893, y=154.683; días 4–5 (`Arena_NE`) en x=140.427, y=51.3235. Usa siempre `arena.goal_*` del ensayo.
- Ensayos *probe* (según la fuente): día 3 y día 5, ensayo 6.
- **366 muestras sin posición** en 80 trayectorias (`NaN`).
- **1 219 muestras** fuera del radio de la arena (hasta 1.07 veces el radio); se conservan tal cual.
- Las unidades originales (arena de radio 95) no están declaradas en el JSON; con la arena de **300 cm** de diámetro y la plataforma de **11 cm** (indicados por el usuario) los archivos quedan en **cm**: `arena.r = 150`, `arena.goal_r = 5.5`.

## 10. Nota de verificación

El código de los importadores se ejecutó y verificó en GNU Octave 8.4 (compatible con MATLAB) y parte del Tabulador se corrió en MATLAB (sección 20). Todo lo posterior y lo entregado el 05/12/2026 está pendiente de correrse en MATLAB. Si aparece cualquier `error:`, copia el mensaje completo.

Los textos generados no llevan acentos a propósito, para evitar problemas de codificación entre sistemas.

## 11. Agregar un dataset nuevo

Cada dataset nuevo necesita **solo un importador nuevo** en `CODE/import/` que lea su formato (sus originales van en `DATA/ORIGINAL_RAW_DATA/<Dataset>/`, y el importador arma esa ruta con `sch.dir_original`, sin escribir nombres de carpeta a mano) y arme las trayectorias; las carpetas, los archivos `.mat`, la verificación, los metadatos y los índices los hace `common/`, así todos quedan idénticos. Además, una fila en `common/dataset_name_v1.m`.

---

## 12. Importador de Pathfinder — `import_pathfinder_csv_v3.m` (código `PF`)

**Qué lee:** los 16 archivos `.csv` del dataset de Pathfinder (exportación tipo WaterMaze), que deben estar en `DATA/ORIGINAL_RAW_DATA/Pathfinder/`: 15 con un animal cada uno (`31-1.csv` … `37-3.csv`) y uno con 20 animales (`water-maze_search_data_animals_21-30.csv`), que se **separa por animal** usando la etiqueta de cada ensayo. En cada CSV hay 3 columnas por ensayo (x, y, t) y, arriba, la etiqueta del animal, la fecha y la hora.

**Cómo correrlo:** en MATLAB, Current Folder en `CODE/import` y `import_pathfinder_csv_v3` (o botón Run). Tarda menos de un par de minutos. Los resultados van a las mismas carpetas (`DATASET_ADAPTED_RAW_DATA/DATA_Pathfinder`, `ALL_ADAPTED_RAW_DATA`, `METADATA_DATASETS/Metadatos_Pathfinder`, índices), con el formato 2.0 **idéntico** al de Rtrack.

**Convenciones de este dataset**

| Tema | Cómo quedó |
|---|---|
| Cepa | Los archivos no la dicen: todos se asignaron a C57BL/6 (`B6`, grupo WT) por indicación del usuario. No hay archivo `OTHER`. |
| ID | `PF-B6-RRR-DD-EE`. Las etiquetas originales son `caja-animal` (p. ej. `30-2`); el `*` no puede ir en nombres de archivo de Windows, así que el ratón se escribe **caja×10 + animal**: `30-2` → `302`, `21-4` → `214`. La etiqueta original se conserva en la columna `registro_en_original` de la tabla de metadatos. |
| Día y ensayo | Día = orden de las fechas de cada animal (25/mayo/2007 = día 1; 15 días); ensayo = orden por la hora del encabezado dentro del día (sección 23). |
| Asterisco | 197 ensayos tienen `*` pegado a la etiqueta del animal. Se conserva en `registro_en_original` y como `*` junto al ID en `INDICE_Pathfinder.txt`. No se interpretó como probe (ver LEEME). |
| Sondeos | Días 9 y 14 (indicados por el usuario): `probe = true` y `(sondeo)` junto al ID en el índice (70 ensayos). |
| Unidades | Los CSV están en cm y **se dejan en cm** (sin conversión). El tiempo no se modifica. |
| Arena y plataforma | Alberca de **100 cm** y plataforma de 9 cm (indicados por el usuario; el diámetro de 100 cm se confirmó con los ensayos 1 y 2). El **centro** de la alberca y las **tres posiciones de plataforma** (días 1–10, 11–14 y 15) **no vienen en los archivos**: se estimaron de los datos y quedan escritas en el LEEME. |
| Ensayos `(NaN)` | 2 ensayos traen una sola muestra con posición NaN: `31-1` día 8 ensayo 4 (`PF-B6-311-08-04`) y `26-1` día 10 ensayo 2 (`PF-B6-261-10-02`). **Se guardan** con su ID normal y llevan `(NaN)` junto al ID en el índice. |
| Etiquetas de Excel | En el CSV grande Excel convirtió `21-1` en `21-Jan`, `21-2` en `21-Feb`…: se corrigieron (931 ensayos) y la etiqueta tal como estaba queda en `registro_en_original`. |

**Qué modificar (bloque de configuración del importador):** `cfg.inputDir`, `cfg.arenaDiameterCm`, `cfg.platformDiameterCm`, `cfg.arenaCenterCm`, `cfg.probeDays`, `cfg.phaseDays` y `cfg.strainCode`/`cfg.strainGroup`.

**Salida esperada en pantalla:** `Ensayos leidos en total: 1890`, `Animales: 35`, `Verificacion OK: 1890 archivos en cada carpeta`, `convertidos y verificados: 1890 (WT: 1890, OTHER: 0) | excluidos: 0`.

**Verificación realizada:** las 1 890 trayectorias se compararon contra los CSV con una herramienta independiente (t, x e y idénticos; mismos IDs; copias idénticas): 0 diferencias.

---

## 13. Funciones de análisis de trayectorias individuales (`CODE/analysis/`)

Leen **directamente** los `.mat` estándar de `DATA/ALL_ADAPTED_RAW_DATA` (un archivo por trayectoria); la alberca y la plataforma de cada ensayo vienen dentro del archivo (`arena`), así que no hay nada hardcodeado. Cada función empieza con una **sección editable** entre banners `=====`.

| Función | Para qué | Qué editar | Dónde guarda |
|---|---|---|---|
| `analisis_trayectoria_v8` | Grafica y compara 1 o varios ensayos (6 figuras separadas) y devuelve la tabla de métricas | lista `ensayos_a_analizar` (IDs) | nada (devuelve la tabla) |
| `graficar_segmentos_tiempo_v7` | Un ensayo coloreado por segmentos de tiempo | `ensayo` y `dt_seg` | nada (figura + consola) |
| `graficar_segmentos_distancia_v7` | Un ensayo coloreado por segmentos de distancia nadada | `ensayo` y `d_seg` | nada (figura + consola) |
| `metricas_globales_v7` | Tabla de métricas (una fila por ensayo) de un ratón o de todo un dataset | `dataset_codigo` y `raton` | `RESULTADOS/Análisis_Métricas_PF/<Dataset>/Metadatos_Globales/Metadatos_Globales_<Dataset>_<ratón>_v7.xlsx/.mat` |

Ejemplos: `analisis_trayectoria_v8({'PF-B6-311-01-01','PF-B6-311-09-01'})`, `graficar_segmentos_distancia_v7('PF-B6-311-01-04', 100)`, `metricas_globales_v7('31-1')`.

Los segmentos usan 8 colores muy distintos entre vecinos y alternan tipo de línea (continua, puntos chicos, rayas chicas); en la leyenda se llaman `S_1`, `S_2`…, y la ventana de comandos imprime cada segmento con su distancia y su tiempo. Los NaN se descartan renglón completo antes de calcular. Requiere MATLAB R2021a o posterior (`pdist2` es opcional).

---

## 14. Cambio de nombres de carpetas

Se reorganizaron los nombres para que quede claro qué hay en cada sitio. El formato de los `.mat` y el de los IDs **no cambiaron**.

| Antes | Ahora |
|---|---|
| `DATA/Rtrack/`, `DATA/Pathfinder/` (originales) | `DATA/ORIGINAL_RAW_DATA/Rtrack/`, `DATA/ORIGINAL_RAW_DATA/Pathfinder/` |
| `RAW_DATA_DATASETS` | `DATASET_ADAPTED_RAW_DATA` |
| `ALL_RAW_DATA` | `ALL_ADAPTED_RAW_DATA` |
| `Metadatos_Datasets` | `METADATA_DATASETS` |
| `CODE/métricas_extraídas` | `CODE/extracted_metrics` |

Cambios que arrastran:

- Las columnas de `metadatos_<dataset>.csv` pasaron de `ruta_RAW_DATA_DATASETS` / `ruta_ALL_RAW_DATA` a `ruta_DATASET_ADAPTED_RAW_DATA` / `ruta_ALL_ADAPTED_RAW_DATA`.
- La columna `archivo_raw_original` y el campo `FUENTE` de los índices ahora incluyen `ORIGINAL_RAW_DATA/`.
- `INDICE_MASTER.txt` lista también la carpeta `ORIGINAL_RAW_DATA`.
- El Tabulador y el Agrupador buscan la carpeta de métricas por su nombre exacto `extracted_metrics`; si la renombras, hay que cambiar esa línea en ambas.
- Los nombres de subcarpeta por dataset (`DATA_<dataset>`, `Metadatos_<dataset>`) no cambiaron.

## 15. Correcciones tras correr los importadores (VC y CD)

- **Perfil de arena:** `PF_estandarizar_arena` mandaba a cualquier dataset que no fuera RT o RD al perfil de Pathfinder (alberca de 100 cm), así que CD (200 cm) y VC (120 cm) se reescalaban. Ahora hay un perfil `GEN` (`GEN_estandarizar_arena.m`): usa la alberca y la plataforma que trae el propio `.mat` (escala 1). El Tabulador lo elige solo para cualquier dataset que no sea PF, RT ni RD.
- **Alberca en las figuras:** las funciones de figuras dibujan siempre la geometría del archivo (CD: radio 100 cm = 200 cm de diámetro).
- **Segmentos por distancia:** `d_seg` vacío = 1 radio de la alberca de cada ensayo (50 cm en Pathfinder, 100 cm en CyclinD2); un valor en cm sigue funcionando.
- **Velocidad suavizada:** la ventana del panel 3 de `analisis_trayectoria` es de 1 s.
- **`metricas_globales`:** acepta un ID de cualquier dataset (`'CD-B6-985-01-01'` o `'CD-B6-985'`) o `metricas_globales_v7(985, 'CD')`. También filtra por cepa.
- **Fases del experimento:** una sola `fase_experimento` en `common`.
- **Nombres de dataset:** `dataset_name_v1.m` reemplaza las tablas que tenían escritas varias funciones. Para un dataset nuevo basta una fila ahí.

## 16. Versiones de los archivos (histórico)

Siempre se conserva solo la versión vigente y la anterior (en el histórico); las más viejas se eliminan.

| Función | Vigente (05/12/2026) | Anterior (histórico) |
|---|---|---|
| `Tabulador_Metricas_Trayectorias` | **v4** | v3 |
| `Agrupador_Trayectorias` | v3 | v2 |
| `Cascada_Pathfinder` | v3 | v2 |
| `Explorador_Combinaciones` | **v4** | v3 |
| `Reducir_Metricas` | v1 | — |
| `Comparar_Pathfinder_Original` | **v3** | v2 |
| `Prueba_Sintetica_Tabulador_Agrupador` | **v3** | v2 |
| `Prueba_metricas_PF` | v1 | — |
| `analisis_trayectoria` | v8 | v7 |
| `metricas_globales` | **v7** | v6 |
| `graficar_segmentos_tiempo` / `_distancia` | **v7** | v6 |
| `fase_experimento` | v2 | v1 |
| `dataset_name` | v1 | — |
| `write_concat_dataset` | v1 | — |
| `import_rtrack_json` | v1 | — |
| `import_pathfinder_csv` | v3 | v2 |
| `import_cyclinD2_mwm_xlsx` | v2 | v1 |
| `import_value_complexity_xlsx` | v2 | v1 |
| `import_RODA_xlsx` | v4 | v3 |
| `README` | **v14** | v13 |

Archivos **sin sufijo de versión** (los llaman otras funciones por su nombre): `PF_*`, `RT_/RD_/GEN_/PF_estandarizar_arena`, `RODA_*`, `standard_schema`, `check_trial_struct`, `validate_trial_mat`, `write_standard_dataset`, `write_dataset_metadata`, `write_indices`. Los cambios del 05/12/2026 a `PF_*` (solo comentarios) y a cuatro `RODA_*` (rendimiento) se hicieron **en el sitio**; las versiones anteriores de los cuatro `RODA_*` van al histórico con sufijo `_v1` (sección 28). Un `.txt` de diferencias acompaña a cada cambio.

La carpeta `extracted_metrics` conserva su nombre (el Tabulador y el Agrupador la buscan por ese nombre exacto).

## 17. Importador de RODA adaptado a la estructura nueva — código `RD`

`import_RODA_xlsx` sigue el mismo patrón que los demás importadores: nombres de carpeta de `standard_schema`, nombre del dataset de `dataset_name_v1` y escritura con `write_standard_dataset` (revisa todo en memoria, escribe, relee y compara, y genera metadatos e índices). La lectura de los CSV de EthoVision, la calibración de cámara y la regla del ratón (`set*1000 + id original`) no cambiaron.

**Qué lee y dónde escribe**

| | Ruta |
|---|---|
| Entrada | `DATA/ORIGINAL_RAW_DATA/RODA/` (debe contener `raw data RODA` u `original_data_1` con `set1`, `set2`, `set3`, y `calibration_data.mat`) |
| Trayectorias | `DATA/DATASET_ADAPTED_RAW_DATA/DATA_RODA/OTHER/RD-RA-<raton>/RD-RA-<raton>-<dia>/<id>.mat` y copia en `DATA/ALL_ADAPTED_RAW_DATA/OTHER/` |
| Metadatos | `DATA/METADATA_DATASETS/Metadatos_RODA/`: `metadatos_RODA.csv`, `resumen_RODA.csv`, `LEEME_RODA.txt` (formato estándar) |
| Índices | `INDICE_RODA.txt` e `INDICE_MASTER.txt` los escribe `write_indices` |

**Qué conviene saber**

- Con `'Calibrar', true` (por defecto) x e y cambian más allá de la escala (corrección de cámara, como hace RODA al cargar). Está declarado en el LEEME. Con `false` se guardan tal como vienen.
- La calibración usa `scatteredInterpolant` (MATLAB); GNU Octave no la tiene, así que en Octave solo corre con `'Calibrar', false`.
- Alberca (200 cm) y plataforma (12 cm) coinciden con la tabla del usuario; el centro (100,100) y la plataforma (50,110) vienen del importador anterior, que los atribuye a `new_properties.mat` del repositorio (no verificados contra ese archivo).
- Si algún archivo falla, el importador se detiene **sin escribir nada** y lista los archivos con problema.
- Ver también la sección 19 (día 4) y la 21.

## 18. Alberca y plataforma: tabla de datasets reconciliada (27 nov 2026)

| Dataset | Alberca / plataforma (tabla) | Importador | Perfil de arena | Trayectorias (tabla) |
|---|---|---|---|---|
| Pathfinder (PF) | 100 cm / 9 cm | 100 / 9 | `PF_` 100 / 9 | 1890 (35 ratones × 54) |
| Rtrack (RT) | 300 cm / 11 cm | 300 / 11 | `RT_` 300 / 11 | 150 por cepa (5 ratones × 30); 300 con B6 y D2 |
| CyclinD2 (CD) | 200 cm / 10 cm | 200 / 10 | `GEN_` (la del `.mat`) | 180 WT (10 ratones × 18) |
| ValueComplexity (VC) | 120 cm / 10 cm | 120 / 10 | `GEN_` (la del `.mat`) | 384 (24 ratones × 16) |
| RODA (RD) | 200 cm / 12 cm | 200 / 12 | `RD_` 200 / 12 | 924 (77 ratas × 12), ahora 1084 con el día 4 (sección 19) |
| Overall VisualMWM | 200 cm / 20 cm | no importado todavía | — | 64 (16 ratones × 4) |

El **diámetro de plataforma** de CD y VC viene de la tabla del usuario (27 nov 2026); la **posición** de la plataforma en CD y VC y el **centro y las tres posiciones** de PF son estimaciones a partir de los datos y se marcan así.

## 19. RODA con el día 4 de set3

La carpeta **`raw data RODA`** trae lo mismo que `original_data_1` más, solo en set3, tres subcarpetas:

| Subcarpeta | Qué es | Qué hace el importador |
|---|---|---|
| `set3/day4_probe` | 40 archivos, uno por animal; sin línea `trial` | Se importan: día 4, ensayo 1, `probe = true` |
| `set3/day4_reversal` | 120 archivos, 3 por animal (`trial` 1 a 3); la plataforma está en otro lugar | Se importan: día 4, ensayos 2 a 4 |
| `set3/problem` | 12 archivos del animal 83 (días 1 a 3) | **No se importan**: repiten ensayos que ya están en set3. Se comparan y se informa |

Total: **1084 trayectorias** (924 de los días 1 a 3 + 40 probe + 120 reversal). Con `'IncluirDia4', false` salen 924; con `'SoloArticulo', true`, 684.

- **Número de ensayo (cambia IDs de set3):** el ensayo es la posición dentro del día (1 a 4); antes salían IDs como `RD-RA-3050-02-05`, ahora `RD-RA-3050-02-01`. Afecta 320 trayectorias; el número original queda en `extra_RODA_trayectorias.csv` (`trial_cabecera`).
- **Plataforma del reversal (ESTIMADA):** mediana de las posiciones finales de los ensayos que terminan antes de 90 s; el importador **se detiene sin escribir nada** si no hay al menos 20 ensayos o si menos del 80 % queda a menos de 10 cm de ese punto. Como control hace la misma estimación con los ensayos de adquisición y deja la diferencia en el LEEME.
- Con los datos crudos, los ensayos de adquisición de set3 terminan cerca de (57, 101), no de (50, 110); la calibración puede explicarlo. Si la diferencia sigue siendo grande, hay que revisar la plataforma configurada.

## 20. Fase del experimento en RODA y Tabulador

**`common/fase_experimento_v2.m`** agrega el caso `RD`:

| Dataset | Día | Fase |
|---|---|---|
| RD | 1 a 3 | `Adquisicion` |
| RD | 4 | `Reversal` |
| RD | cualquiera, ensayo con `probe = true` | `Probe` |

El **Tabulador** agrega la columna **`Fase`** justo después de `Probe` (también en la tabla de tramos). Nada se excluye: la columna sirve para filtrar. Agrupador y Cascada incluyen `Fase` en sus tablas de salida. Para agrupar una sola fase: `Agrupador_Trayectorias_v3(Tabla, 'Filtro', @(T) T.Fase == "Adquisicion")`.

**Verificación:** el Tabulador (versión de entonces) se corrió en MATLAB con `CD-B6-985-01-01` (perfil GEN) y `RD-RA-1087-01-01` (perfil RD): 1 fila OK cada una y sin problemas.

## 21. `analisis_trayectoria_v8`: seis figuras separadas

Los cálculos y la tabla son los mismos; las 6 gráficas (trayectorias en la alberca, distancia a la plataforma, velocidad, avance distancia vs tiempo, posición radial, eficiencia) salen en **6 ventanas independientes**, cada una con su leyenda. En la figura de eficiencia las barras llevan el ID del ensayo en el eje x.

## 22. Comparación con los resultados originales de Pathfinder (origen de la función)

**Qué son los archivos.** El zip "Resultados originales de Pathfinder" trae 15 `.csv` con lo que el software original produjo sobre su propio dataset: 1888 ensayos, 35 animales. Van en `DATA/ORIGINAL_RAW_DATA/Pathfinder/ORIGINAL_OUTPUT_DATA/` (**subcarpeta**: `import_pathfinder_csv` lee todos los `.csv` sueltos de `Pathfinder/` como trayectorias).

| Archivo | Contenido | Uso |
|---|---|---|
| `COMPILED OUTPUT METADATA A ANALIZAR.csv` | maestro: métricas, estrategia de Pathfinder, puntaje y 2 clasificaciones manuales | sí |
| `Platform NW raw`, `Platform SE raw`, `Visible platform day raw` | los mismos ensayos con las métricas contra cada plataforma | no (el maestro ya los combina) |
| `Classifier 1`, `Classifier 2` | clasificaciones manuales; idénticas a las columnas Brittany y Matthew del maestro | no |
| `Acq probe 10/20/30s NW`, `rev probe 10/20/30s SE` | probes de los días 9 y 14 truncados, **sin encabezado** | sí, aparte |
| `truncated acq with heading for indirect` | ensayos de adquisición truncados | no |

**Hechos sobre los datos (verificados con Python sobre los archivos reales).** La columna `Animal` viene dañada por Excel; solo `Trial Code` (`21-1 1 2` = caja 21, animal 1, día 1, ensayo 2) es confiable. Ratón = caja × 10 + animal. Los ensayos con asterisco aparecen **al final** del día en el maestro. El original **no** exporta distancia al centroide, % en anillo, cuadrantes, distancia al centro ni zonas de thigmotaxis. **Etiquetas manuales (Brittany, Matthew):** solo comparación externa; no se usan para entrenar, ajustar umbrales ni elegir nada.

**Emparejamiento.** No se confía en el número de ensayo: dentro de cada (ratón, día) se prueban todos los emparejamientos y se elige el que mejor coincide en latencia y distancia (descontando el desfase mediano).

### Resultados de la primera comparación (28 nov 2026, tabla `Tabla_Metricas_Pathfinder_20261128_002524`)
Interpretaciones = hipótesis, no probadas.
- Cobertura: 1888 emparejados; "solo en tu tabla": `PF-B6-261-10-04` y `PF-B6-311-08-04` (1 muestra NaN). 28 ensayos con número distinto al del original; 5 parejas con latencia distinta (4 casi empates).
- Duración r = 1.000: confirma el emparejamiento.
- Distancia recorrida: el original es 31–123 cm MAYOR (mediana 78); según el usuario es un error del software original (suma el tramo desde (0,0) hasta el primer punto): **se descarta; nuestras métricas NO lo incluyen**.
- Cobertura de alberca: el original solo toma múltiplos de 1/144 (12 × 12 celdas); nuestro `PF_pct_alberca_recorrida` usa 11 × 11.
- Rangos de las métricas originales por estrategia (no coinciden con el perfil `articulo`): Direct IPE ≤ 124.7 y error de rumbo ≤ 39.9; Directed corredor ≥ 0.70; Indirect IPE ≤ 295.9; Scanning cobertura ≥ 20.1 SIN tope superior (hasta 84). Es lo que describe `'ScanningV116', true` con los umbrales del perfil `codigo`.
- Acuerdo de estrategias con Pathfinder original: Cascada `codigo` 59.5 % (kappa 0.52), `articulo` 63.0 % (0.56); Brittany 49.0 %, Matthew 55.9 %; Brittany–Matthew 64.6 %.

## 23. `import_pathfinder_csv_v2` — qué cambió y por qué

El número de ensayo dentro del día se asigna por la **hora del encabezado** (orden cronológico), no por su posición en el CSV. Al comparar con el original salieron 28 ensayos con número distinto; en el dataset original, en los 525 grupos (animal, día), el número coincide siempre con el orden de la hora, sin empates. **Corrección posterior (sección 26):** la corrida real reordenó 0 de 1890 ensayos, así que ese motivo era erróneo; el orden por hora se conserva por robustez y los 28 desajustes siguen sin explicar. La consola imprime cuántos ensayos cambiaron de número y cuántos empates de hora hubo. Si la hora de algún encabezado no se reconoce, el importador se detiene.

**Decisión sobre la distancia:** el original suma el tramo (0,0) → primer punto; no se reproduce. `SesgoDistanciaCm` de la Cascada se queda en 0.

## 24. `Comparar_Pathfinder_Original_v3` — figuras y tolerancia

- Matrices de confusión y mapa de acuerdo **a color**: el color es el **% de cada fila** y el número escrito es la cantidad de ensayos; la diagonal va enmarcada.
- Figura `*_confusion_pares.png` (200 dpi): **5 matrices de confusión en una sola figura** (`cfg.pares`): Código PF vs PF Matlab; Código PF vs Experto 1 y vs Experto 2; PF Matlab vs Experto 1 y vs Experto 2. Cada una indica N, acuerdo (%) y kappa. *(La versión de este README anterior decía 7 pares e incluía el perfil `articulo`; eso era erróneo: el perfil `articulo` ya no aparece en esta figura.)*
- `R.Pares` y, en el Excel, las hojas `Pares_resumen` y `Par1`… `Par5`.
- "Código PF" = estrategia del software original (columna `Search Strategy`); "PF Matlab" = nuestra Cascada con el perfil `codigo`; "Experto 1" = Matthew, "Experto 2" = Brittany.
- **Tolerancia (v3):** la opción `'Tolerancia'` (segundos, 0.011 por defecto) controla el emparejamiento, el desfase de distancia, `Latencia_ok` y las parejas sospechosas. Se cambia por llamada (`Comparar_Pathfinder_Original_v3('Tolerancia', 0.05)`) o editando el valor por defecto; la cabecera de la función lo explica.
- Uso: `R = Comparar_Pathfinder_Original_v3;`. Guarda `.mat`, `.xlsx` y figuras PNG en `RESULTADOS/Análisis_Métricas_PF/Pathfinder/Comparacion_Original_<fecha>/`. Requiere MATLAB R2021a o posterior.

## 25. `Prueba_metricas_PF_v1` — ver cada métrica de PF sobre la trayectoria

Con un ID (o uno al azar) genera **una figura por métrica** (12) que reproduce el cálculo sobre la trayectoria, con el valor en el título. Uso: `Prueba_metricas_PF_v1` · `Prueba_metricas_PF_v1('PF-B6-311-01-01')` · opciones `'Metricas'`, `'Guardar'`, `'Tabla'`, `'Perfil'`, `'RaizProyecto'`.

| Métrica | Qué se dibuja |
|---|---|
| Distancia recorrida | camino coloreado por distancia acumulada; el tramo (0,0)→inicio se marca en rojo y **no se suma** |
| IPE | nado ideal recto + distancias reales; a la derecha, distancia a la plataforma vs tiempo (IPE = área naranja − área azul) |
| Error de rumbo | flechas (último paso vs dirección a la plataforma), serie de ángulos y promedio |
| Dist. media a la plataforma / al centro / al centroide | distancia de cada muestra al punto, anillo punteado con radio = promedio |
| Corredor angular | región sombreada = la regla exacta de PF, muestras dentro/fuera/sin evaluar |
| Anillo, zona de pared chica y completa | la corona correspondiente y las muestras dentro/fuera |
| Cuadrantes visitados | los 4 cuadrantes (verde = visitado, rojo = no) |
| Cobertura | rejilla 11 × 11 con las celdas únicas visitadas |

**Cómo se comprueba:** cada figura recalcula la métrica por su cuenta y después se compara con la función `PF_*` (y con la tabla del Tabulador si se encuentra); si difieren, avisa (`Prueba_metricas_PF_v1:difiere`). Verifica **nuestro** código; no puede ver el interior del PF original.

## 26. Archivo concatenado por dataset — `write_concat_dataset_v1` y los importadores

Cada importador crea además `DATA/All_RAW_BY_DATASET/<dataset>/<CÓDIGO>_ALL_TRAJECTORIES.mat` y un `LEEME_<CÓDIGO>_ALL_TRAJECTORIES.txt`. Los `.mat` por trayectoria siguen siendo la fuente de verdad.

**Contenido del `.mat`** (la trayectoria k ocupa las columnas 3k−2, 3k−1, 3k):
- `data`: matriz numérica; columnas = x, y, t de cada trayectoria; filas posteriores al final = NaN (el largo real está en `n_muestras`).
- `header`: celdas de 2 × 3N. Fila 1: id | probe | arena `[cx cy r goal_x goal_y goal_r]`. Fila 2: n.º de muestras | `[ratón día ensayo]` | registro en el original.
- La misma información en vectores (`ids`, `group`, `strain`, `probe`, `mouse`, `day`, `trial`, `n_muestras`, `arena`, `origin_record`) e `info`.
- Orden: grupo (WT primero), cepa, ratón, día, ensayo.
- Ejemplo: `S = load('PF_ALL_TRAJECTORIES.mat'); k = 5; c = 3*(k-1)+(1:3); XYT = S.data(1:S.n_muestras(k), c);`

**Verificación:** se escribe con nombre temporal, se vuelve a leer y se compara con lo que había en memoria; solo si coincide se renombra. Si el archivo ya existía, se reemplaza. El nombre de la carpeta y del archivo se definen en el bloque CONFIGURACIÓN de `write_concat_dataset_v1`, no en `standard_schema.m`.

Hay que volver a correr cada importador para generar los archivos nuevos.

---

## 27. Reducción de métricas y Explorador de combinaciones (nuevo en este README)

**`Reducir_Metricas_v1`** agrupa las métricas que miden casi lo mismo (|ρ de Spearman| ≥ umbral entre **todos** los pares del grupo, enlace completo) y conserva **una** por grupo (la de mayor |ρ| medio con las demás). Excluye por defecto `RODA_N_puntos`, `RODA_Boundary_centre_x/y`, `RODA_Boundary_inclination` y `RODA_Mean_angle` (dependen de dónde está la plataforma y de la orientación de la arena, no de la estrategia).

**`Explorador_Combinaciones_v4`** busca combinaciones de métricas (12 de PF + las `RODA_`) que separen grupos de trayectorias de forma estable, en tres etapas:
1. *Rápida:* todas las combinaciones (o, si hay demasiadas, búsqueda por pasos con haz) sobre una submuestra, con datos nulos.
2. *Completa:* las mejores combinaciones con todos los ensayos, nulo por cópula gaussiana (misma distribución y correlación por rangos que los datos reales, sin más estructura), remuestreo por ratón y todos los K.
3. *Detalle:* las mejores filas aceptables (una por K): asignación, perfil, composición por fase, cruce con la Cascada y trayectorias representativas.

Una fila es **Aceptable** si estabilidad ≥ 0.85, gap ≥ 0.08, silhouette del peor grupo ≥ 0.25 y grupo más chico ≥ 3 %. Solo acepta Pathfinder (filtra `Dataset == "PF"`). La Cascada se usa **solo para comparar**, nunca para agrupar ni elegir.

- **v3** alineó las llamadas con las versiones vigentes (Cascada v3, `fase_experimento_v2`, Tabulador v3).
- **v4:** el detalle usa la **misma partición** evaluada en la etapa 2 (columna nueva `Id_finalista` en `Etapa2`); las trayectorias excluidas por métricas no finitas se reportan con la métrica culpable (`R.Excluidas`, hoja `Excluidas`); `Probe = NaN` ya no falla.
- Prueba rápida: `Explorador_Combinaciones_v4(Tabla, 'KRango',2:5, 'NSubmuestra',400, 'TamMax',6, 'NFinalistas',8, 'NNulo',5, 'NSub',10)`.
- **Nunca se ha ejecutado en MATLAB.** Pendiente: prueba sintética con estructura conocida (recordatorio acordado con el usuario, ver `TODO_Protocolo_20261205.txt`).

## 28. Cambios del 05/12/2026 (auditoría)

Detalle de cada cambio en su `.txt` de diferencias (uno por función). Nada de esto se ha ejecutado en MATLAB.

**A — correcciones de formato y rutas**
- `Comparar_Pathfinder_Original_v3`: la tolerancia de latencia se aplica en toda la función y está documentada en la cabecera.
- `write_standard_dataset`: se deja como está (decisión del usuario; la validación de IDs se detiene tras el primer problema, el importador igual aborta).
- `metricas_globales_v7`: la salida pasa a `RESULTADOS/` (subcarpeta `Metadatos_Globales`) y el encabezado dice v7. `graficar_segmentos_tiempo_v7` y `_distancia_v7`: encabezado v7; no guardan archivos, así que no había rutas que mover.
- `PF_ipe`, `PF_error_rumbo_promedio`, `PF_pct_corredor`, `PF_pct_anillo`, `PF_pct_alberca_recorrida`, `PF_pct_thigmo_chica`, `PF_estandarizar_arena`: los encabezados citan solo valores por defecto del **código** de Pathfinder (p. ej. Indirect < 300, Direct ≤ 40°, Directed ≥ 70 %, Chaining > 90 %, Scanning 5 a 20), no del artículo. El código ejecutable no cambió.

**B — rendimiento y explicación**
- `RODA_elipsoide_minimo` (en el sitio, anterior → histórico `_v1`): sin matrices de N × N por iteración; mismo resultado, ~100× más rápido con 2250 puntos (medido en numpy; MATLAB no medido). **Validar** contra los valores de referencia de `METADATOS_METRICAS_RODA.csv` antes de confiar.
- `RODA_simplificar`, `RODA_velocidad_media`, `RODA_segmentar` (en el sitio, anteriores → histórico `_v1`): arreglos preasignados; mismo resultado.
- `Tabulador_Metricas_Trayectorias_v4`: opción `'Paralelo'` (parfor); cuerpo por ensayo en `procesar_ensayo`; mismo resultado que la v3. `Prueba_Sintetica_Tabulador_Agrupador_v3` llama a la v4.
- `Explicacion_Metricas_PF_RODA.txt`: explica cada métrica (12 de PF y 20 + 2 de RODA), con unidades, lectura y uso.

**C**
- C1 (prueba sintética del Explorador): pendiente; se le recordará al usuario después de probar todo lo anterior.
- C2: este README.

**D**
- `TODO_Protocolo_20261205.txt`: lista de lo que falta para cumplir el protocolo (D1 a D8 + tareas derivadas).

## 29. Dónde queda cada resultado (`RESULTADOS/`)

Todo lo que producen las funciones de análisis va a `RESULTADOS/Análisis_Métricas_PF/` (la carpeta se escribe con acentos):

| Función | Salida |
|---|---|
| `Tabulador_Metricas_Trayectorias_v4` | `<Dataset>/Tabla_Metricas_<Dataset>_<fecha>.mat/.xlsx` y copia en `ALL_RESULTADOS/` |
| `Agrupador_Trayectorias_v3` | `<Dataset>/Agrupacion_<fecha>/` |
| `Cascada_Pathfinder_v3` | `<Dataset>/Cascada_<fecha>/` |
| `Explorador_Combinaciones_v4` | `Pathfinder/Explorador_<fecha>/` |
| `Comparar_Pathfinder_Original_v3` | `Pathfinder/Comparacion_Original_<fecha>/` |
| `Prueba_metricas_PF_v1` | `<Dataset>/Prueba_metricas/<ID>/` |
| `metricas_globales_v7` | `<Dataset>/Metadatos_Globales/` |

**Importante:** `Agrupador`, `Cascada` y `Explorador` (y `Comparar`, con el patrón `Tabla_Metricas_*`) toman por defecto **el `.mat` más reciente de la carpeta del dataset** como si fuera la tabla del Tabulador. Por eso las demás funciones guardan en **subcarpetas** y no sueltan `.mat` directamente en esa carpeta.
