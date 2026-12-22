% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% ========================================================================
% REVIEWER 1 - COMMENT 4
% WOA18-INDEPENDENT QC + SENSITIVITY ANALYSIS
%
% VERSION AUTOCONTENIDA
% NO UTILIZA FUNCIONES AUXILIARES
%
% OBJETIVOS:
% 1. Tratar WOA18 como referencia climatologica.
% 2. Realizar validacion SMOS-BEC con QC independiente de WOA18.
% 3. Aplicar posteriormente WOA18 +/-1.5 como analisis de sensibilidad.
% 4. Comparar N, n, Bias, MAE, RMSE, r y porcentaje +/-0.3.
%
% CRITERIOS:
% - Periodo: 2011-2019
% - Distancia SMOS-in situ <= 50 km
% - Ventana temporal +/-3 dias
% - Pixel SMOS espacialmente mas cercano
% - Unidad independiente: fecha + posicion
% - WOA18 NO participa en el QC primario
% - +/-0.3 NO se utiliza para filtrar observaciones
%
%% ========================================================================

clear;
clc;
close all;

rng(20261001,'twister');


fprintf('\n');
fprintf('=============================================================\n');
fprintf(' REVIEWER 1 - COMMENT 4\n');
fprintf(' WOA18-INDEPENDENT QC + SENSITIVITY ANALYSIS\n');
fprintf('=============================================================\n\n');


%% ========================================================================
% 1. PARAMETROS
% ========================================================================

radio_max_km = 50;

ventana_dias = 3;

umbral_acuerdo = 0.3;

umbral_WOA = 1.5;

SSS_min_fisica = 0;

SSS_max_fisica = 42;

R_tierra = 6371.0088;


fprintf('PARAMETROS\n');
fprintf('---------------------------------------------\n');

fprintf('Radio espacial                 : <= %.1f km\n', ...
    radio_max_km);

fprintf('Ventana temporal               : +/- %d dias\n', ...
    ventana_dias);

fprintf('Pixel SMOS                     : nearest grid point\n');

fprintf('Metrica de acuerdo             : +/- %.1f\n', ...
    umbral_acuerdo);

fprintf('Sensibilidad WOA18             : +/- %.1f\n', ...
    umbral_WOA);

fprintf('Periodo de validacion directa  : 2011-2019\n\n');


%% ========================================================================
% 2. CARPETA INICIAL
% ========================================================================

carpeta_inicial = ...
getenv('SSS_GOC_DATA_ROOT');


%% ========================================================================
% 3. SELECCIONAR ARCHIVO COMBINADO
% ========================================================================

if isfolder(carpeta_inicial)

    [file1,path1] = uigetfile( ...
        fullfile( ...
        carpeta_inicial, ...
        'Salinidad_GolfoCalifornia_insitu_satelital.csv'), ...
        'Selecciona Salinidad_GolfoCalifornia_insitu_satelital.csv');

else

    [file1,path1] = uigetfile( ...
        '*.csv', ...
        'Selecciona Salinidad_GolfoCalifornia_insitu_satelital.csv');

end


if isequal(file1,0)

    error('No se selecciono el archivo combinado.');

end


archivo_combinado = ...
    fullfile(path1,file1);


fprintf('Archivo combinado:\n%s\n\n', ...
    archivo_combinado);


%% ========================================================================
% 4. SELECCIONAR WOA18
% ========================================================================

[file2,path2] = uigetfile( ...
    '*.csv', ...
    'Selecciona WOA_estacional.csv', ...
    carpeta_inicial);


if isequal(file2,0)

    error('No se selecciono WOA_estacional.csv.');

end


archivo_WOA = ...
    fullfile(path2,file2);


fprintf('Archivo WOA18:\n%s\n\n', ...
    archivo_WOA);


%% ========================================================================
% 5. LEER ARCHIVO COMBINADO
% ========================================================================

T = readtable( ...
    archivo_combinado, ...
    'VariableNamingRule','preserve');


variables_necesarias = { ...
    'Latitud', ...
    'Longitud', ...
    'Fecha', ...
    'Salinidad', ...
    'Tipo'};


for k = 1:numel(variables_necesarias)

    if ~ismember( ...
            variables_necesarias{k}, ...
            T.Properties.VariableNames)

        error( ...
            'Falta la variable "%s".', ...
            variables_necesarias{k});

    end

end


fprintf('Archivo combinado leido correctamente.\n');

fprintf('Filas originales: %d\n\n', ...
    height(T));


%% ========================================================================
% 6. PROCESAR FECHAS
% ========================================================================

fprintf('Procesando fechas...\n');


if ~isdatetime(T.Fecha)

    fecha_string = ...
        string(T.Fecha);


    try

        Fecha = datetime( ...
            fecha_string, ...
            'InputFormat','dd-MMM-yy', ...
            'Locale','en_US');

    catch

        Fecha = datetime( ...
            fecha_string, ...
            'Locale','en_US');

    end

else

    Fecha = ...
        T.Fecha;

end


% Corregir anos de dos digitos interpretados como 00xx

idx_ano_corto = ...
    ~isnat(Fecha) & ...
    year(Fecha) < 100;


if any(idx_ano_corto)

    Fecha(idx_ano_corto) = ...
        Fecha(idx_ano_corto) + calyears(2000);

end


T.FechaDT = ...
    Fecha;


anos_validos = ...
    year(T.FechaDT(~isnat(T.FechaDT)));


if any(anos_validos < 1900 | anos_validos > 2100)

    error('Error en conversion de fechas.');

end


fprintf('Fecha minima: %s\n', ...
    datestr(min(T.FechaDT)));


fprintf('Fecha maxima: %s\n\n', ...
    datestr(max(T.FechaDT)));


%% ========================================================================
% 7. ASEGURAR VARIABLES NUMERICAS
% ========================================================================

if ~isnumeric(T.Latitud)

    T.Latitud = ...
        str2double( ...
        strrep(string(T.Latitud),',','.'));

end


if ~isnumeric(T.Longitud)

    T.Longitud = ...
        str2double( ...
        strrep(string(T.Longitud),',','.'));

end


if ~isnumeric(T.Salinidad)

    T.Salinidad = ...
        str2double( ...
        strrep(string(T.Salinidad),',','.'));

end


if ~isnumeric(T.Tipo)

    T.Tipo = ...
        str2double(string(T.Tipo));

end


%% ========================================================================
% 8. ELIMINAR FILAS NO VALIDAS
% ========================================================================

validos = ...
    ~isnat(T.FechaDT) & ...
    isfinite(T.Latitud) & ...
    isfinite(T.Longitud) & ...
    isfinite(T.Salinidad) & ...
    isfinite(T.Tipo);


T = ...
    T(validos,:);


%% ========================================================================
% 9. SEPARAR IN SITU Y SATELITE
% ========================================================================

INS = ...
    T(T.Tipo == 1,:);


SAT = ...
    T(T.Tipo == 2,:);


fprintf('REGISTROS VALIDOS\n');
fprintf('---------------------------------------------\n');

fprintf('In situ : %d\n', ...
    height(INS));

fprintf('Satelite: %d\n\n', ...
    height(SAT));


%% ========================================================================
% 10. REPETICIONES EXACTAS
% ========================================================================
%
% Se identifican usando solamente las variables analiticas.
%
% Esto evita que columnas auxiliares puedan impedir reconocer
% repeticiones exactas.
%
% ========================================================================

INS_base = ...
    INS(:,{'FechaDT','Latitud','Longitud','Salinidad'});


SAT_base = ...
    SAT(:,{'FechaDT','Latitud','Longitud','Salinidad'});


n_INS_original = ...
    height(INS_base);


n_SAT_original = ...
    height(SAT_base);


INS_base = ...
    unique(INS_base,'rows','stable');


SAT_base = ...
    unique(SAT_base,'rows','stable');


fprintf('CONTROL DE REPETICIONES EXACTAS\n');
fprintf('---------------------------------------------\n');

fprintf('In situ eliminadas : %d\n', ...
    n_INS_original - height(INS_base));

fprintf('Satelite eliminadas: %d\n\n', ...
    n_SAT_original - height(SAT_base));


%% ========================================================================
% 11. RESTRINGIR IN SITU A 2011-2019
% ========================================================================

INS_base = ...
    INS_base( ...
    year(INS_base.FechaDT) >= 2011 & ...
    year(INS_base.FechaDT) <= 2019, ...
    :);


fprintf('Registros in situ dentro de 2011-2019: %d\n\n', ...
    height(INS_base));


%% ========================================================================
% 12. UNIDADES INDEPENDIENTES
% ========================================================================
%
% Unidad:
%
%       fecha + posicion
%
% ========================================================================

lat4 = ...
    round(INS_base.Latitud,4);


lon4 = ...
    round(INS_base.Longitud,4);


[G,fecha_perfil] = ...
    findgroups( ...
    INS_base.FechaDT, ...
    lat4, ...
    lon4);


lat_perfil = ...
    splitapply( ...
    @mean, ...
    INS_base.Latitud, ...
    G);


lon_perfil = ...
    splitapply( ...
    @mean, ...
    INS_base.Longitud, ...
    G);


sss_perfil = ...
    splitapply( ...
    @mean, ...
    INS_base.Salinidad, ...
    G);


PERFILES = table;


PERFILES.ProfileID = ...
    (1:numel(fecha_perfil))';


PERFILES.Fecha = ...
    fecha_perfil;


PERFILES.Latitud = ...
    lat_perfil;


PERFILES.Longitud = ...
    lon_perfil;


PERFILES.SSS_InSitu = ...
    sss_perfil;


fprintf('UNIDADES INDEPENDIENTES\n');
fprintf('---------------------------------------------\n');

fprintf('Perfiles fecha-posicion 2011-2019: %d\n\n', ...
    height(PERFILES));


%% ========================================================================
% 13. QC PRIMARIO INDEPENDIENTE DE WOA18
% ========================================================================
%
% WOA18 NO participa.
% SMOS NO participa.
% DeltaSSS NO participa.
%
% ========================================================================

PERFILES.QC_independiente = ...
    isfinite(PERFILES.SSS_InSitu) & ...
    isfinite(PERFILES.Latitud) & ...
    isfinite(PERFILES.Longitud) & ...
    PERFILES.Latitud >= -90 & ...
    PERFILES.Latitud <= 90 & ...
    PERFILES.Longitud >= -180 & ...
    PERFILES.Longitud <= 180 & ...
    PERFILES.SSS_InSitu >= SSS_min_fisica & ...
    PERFILES.SSS_InSitu <= SSS_max_fisica;


fprintf('QC INDEPENDIENTE DE WOA18\n');
fprintf('---------------------------------------------\n');

fprintf('Perfiles aceptados: %d / %d\n\n', ...
    sum(PERFILES.QC_independiente), ...
    height(PERFILES));


%% ========================================================================
% 14. LEER WOA18
% ========================================================================

WOA = readtable( ...
    archivo_WOA, ...
    'VariableNamingRule','preserve');


variables_WOA = { ...
    'Cruise', ...
    'latitude', ...
    'longitude', ...
    'depth', ...
    'Salinity'};


for k = 1:numel(variables_WOA)

    if ~ismember( ...
            variables_WOA{k}, ...
            WOA.Properties.VariableNames)

        error( ...
            'WOA18: falta variable "%s".', ...
            variables_WOA{k});

    end

end


%% ========================================================================
% 15. ASEGURAR VARIABLES WOA NUMERICAS
% ========================================================================

if ~isnumeric(WOA.latitude)

    WOA.latitude = ...
        str2double( ...
        strrep(string(WOA.latitude),',','.'));

end


if ~isnumeric(WOA.longitude)

    WOA.longitude = ...
        str2double( ...
        strrep(string(WOA.longitude),',','.'));

end


if ~isnumeric(WOA.depth)

    WOA.depth = ...
        str2double( ...
        strrep(string(WOA.depth),',','.'));

end


if ~isnumeric(WOA.Salinity)

    WOA.Salinity = ...
        str2double( ...
        strrep(string(WOA.Salinity),',','.'));

end


%% ========================================================================
% 16. WOA18 SUPERFICIAL
% ========================================================================

WOA = ...
    WOA( ...
    WOA.depth == 0 & ...
    isfinite(WOA.Salinity) & ...
    isfinite(WOA.latitude) & ...
    isfinite(WOA.longitude), ...
    :);


fprintf('WOA18 superficial disponible: %d registros\n\n', ...
    height(WOA));


%% ========================================================================
% 17. ASIGNAR REFERENCIA WOA18
%
% ESTA VERSION NO USA haversine_km().
% EL CALCULO HAVERSINE ESTA ESCRITO DIRECTAMENTE EN EL BUCLE.
% ========================================================================

PERFILES.WOA18_SSS = ...
    nan(height(PERFILES),1);


PERFILES.Distancia_WOA_km = ...
    nan(height(PERFILES),1);


fprintf('Asignando referencia climatologica WOA18...\n');


for i = 1:height(PERFILES)


    mes_actual = ...
        month(PERFILES.Fecha(i));


    if ismember(mes_actual,[1 2 3])

        estacion = "winter";

    elseif ismember(mes_actual,[4 5 6])

        estacion = "spring";

    elseif ismember(mes_actual,[7 8 9])

        estacion = "summer";

    else

        estacion = "autumn";

    end


    idx_estacion = ...
        strcmpi( ...
        string(WOA.Cruise), ...
        estacion);


    W = ...
        WOA(idx_estacion,:);


    if isempty(W)

        continue

    end


    % --------------------------------------------------------------------
    % HAVERSINE DIRECTO
    % --------------------------------------------------------------------

    lat1 = ...
        deg2rad(PERFILES.Latitud(i));


    lon1 = ...
        deg2rad(PERFILES.Longitud(i));


    lat2 = ...
        deg2rad(W.latitude);


    lon2 = ...
        deg2rad(W.longitude);


    delta_lat = ...
        lat2 - lat1;


    delta_lon = ...
        lon2 - lon1;


    a = ...
        sin(delta_lat./2).^2 + ...
        cos(lat1) .* ...
        cos(lat2) .* ...
        sin(delta_lon./2).^2;


    a = ...
        min(max(a,0),1);


    distancia = ...
        2 .* ...
        R_tierra .* ...
        atan2( ...
        sqrt(a), ...
        sqrt(1-a));


    [dist_min,j] = ...
        min(distancia);


    PERFILES.WOA18_SSS(i) = ...
        W.Salinity(j);


    PERFILES.Distancia_WOA_km(i) = ...
        dist_min;

end


fprintf('Asignacion WOA18 terminada.\n\n');


%% ========================================================================
% 18. DIFERENCIA IN SITU - WOA18
% ========================================================================

PERFILES.Delta_InSitu_WOA18 = ...
    PERFILES.SSS_InSitu - ...
    PERFILES.WOA18_SSS;


tiene_WOA = ...
    isfinite(PERFILES.WOA18_SSS);


%% ========================================================================
% 19. SENSIBILIDAD WOA18 +/-1.5
% ========================================================================
%
% Si WOA18 no esta disponible:
%
%       el filtro no es aplicable
%
% y NO se considera que la observacion haya sido rechazada.
%
% ========================================================================

PERFILES.QC_WOA15 = ...
    PERFILES.QC_independiente & ...
    ( ...
      ~tiene_WOA | ...
      abs(PERFILES.Delta_InSitu_WOA18) <= umbral_WOA ...
    );


%% ========================================================================
% 20. AUDITORIA WOA18
% ========================================================================

n_total_perfiles = ...
    height(PERFILES);


n_WOA_disponible = ...
    sum(tiene_WOA);


n_excede_WOA = ...
    sum( ...
    tiene_WOA & ...
    abs(PERFILES.Delta_InSitu_WOA18) > umbral_WOA);


n_sin_WOA = ...
    sum(~tiene_WOA);


if any(tiene_WOA)

    max_delta_WOA = ...
        max( ...
        abs( ...
        PERFILES.Delta_InSitu_WOA18(tiene_WOA)));

else

    max_delta_WOA = ...
        NaN;

end


fprintf('\n');
fprintf('=============================================================\n');
fprintf(' AUDITORIA WOA18\n');
fprintf('=============================================================\n');


fprintf('Perfiles independientes 2011-2019      : %d\n', ...
    n_total_perfiles);


fprintf('Perfiles con referencia WOA18 finita   : %d\n', ...
    n_WOA_disponible);


fprintf('Perfiles con |in situ-WOA18| > 1.5     : %d\n', ...
    n_excede_WOA);


fprintf('Perfiles sin WOA18                     : %d\n', ...
    n_sin_WOA);


fprintf('Maximo |in situ-WOA18|                 : %.5f\n', ...
    max_delta_WOA);


%% ========================================================================
% 21. COLOCALIZACION SMOS
%
% TAMPOCO USA FUNCIONES AUXILIARES.
% ========================================================================

ProfileID = [];

Fecha_InSitu = NaT(0,1);

Fecha_Satelite = NaT(0,1);

SSS_InSitu = [];

SSS_Satelite = [];

Distancia_km = [];


fechas_satelite = ...
    unique(SAT_base.FechaDT);


fprintf('\n');
fprintf('Realizando colocalizacion SMOS...\n');


for i = 1:height(PERFILES)


    diferencia_temporal = ...
        abs( ...
        days( ...
        fechas_satelite - ...
        PERFILES.Fecha(i)));


    fechas_validas = ...
        fechas_satelite( ...
        diferencia_temporal <= ventana_dias);


    for j = 1:numel(fechas_validas)


        idx_fecha = ...
            SAT_base.FechaDT == fechas_validas(j);


        S = ...
            SAT_base(idx_fecha,:);


        if isempty(S)

            continue

        end


        % ----------------------------------------------------------------
        % HAVERSINE DIRECTO
        % ----------------------------------------------------------------

        lat1 = ...
            deg2rad(PERFILES.Latitud(i));


        lon1 = ...
            deg2rad(PERFILES.Longitud(i));


        lat2 = ...
            deg2rad(S.Latitud);


        lon2 = ...
            deg2rad(S.Longitud);


        delta_lat = ...
            lat2 - lat1;


        delta_lon = ...
            lon2 - lon1;


        a = ...
            sin(delta_lat./2).^2 + ...
            cos(lat1) .* ...
            cos(lat2) .* ...
            sin(delta_lon./2).^2;


        a = ...
            min(max(a,0),1);


        distancia = ...
            2 .* ...
            R_tierra .* ...
            atan2( ...
            sqrt(a), ...
            sqrt(1-a));


        [dist_min,pos_min] = ...
            min(distancia);


        if dist_min > radio_max_km

            continue

        end


        ProfileID(end+1,1) = ...
            PERFILES.ProfileID(i);


        Fecha_InSitu(end+1,1) = ...
            PERFILES.Fecha(i);


        Fecha_Satelite(end+1,1) = ...
            fechas_validas(j);


        SSS_InSitu(end+1,1) = ...
            PERFILES.SSS_InSitu(i);


        SSS_Satelite(end+1,1) = ...
            S.Salinidad(pos_min);


        Distancia_km(end+1,1) = ...
            dist_min;

    end

end


COLLOCATIONS = table( ...
    ProfileID, ...
    Fecha_InSitu, ...
    Fecha_Satelite, ...
    SSS_InSitu, ...
    SSS_Satelite, ...
    Distancia_km);


fprintf('Collocations encontradas: %d\n', ...
    height(COLLOCATIONS));


if isempty(COLLOCATIONS)

    error('No se encontraron collocations SMOS-in situ.');

end


%% ========================================================================
% 22. AGREGAR A NIVEL DE PERFIL
% ========================================================================

[G2,id_perfil] = ...
    findgroups( ...
    COLLOCATIONS.ProfileID);


sss_in_final = ...
    splitapply( ...
    @(x)x(1), ...
    COLLOCATIONS.SSS_InSitu, ...
    G2);


sss_sat_final = ...
    splitapply( ...
    @mean, ...
    COLLOCATIONS.SSS_Satelite, ...
    G2);


n_matchups_perfil = ...
    splitapply( ...
    @numel, ...
    COLLOCATIONS.SSS_Satelite, ...
    G2);


VALIDACION = table( ...
    id_perfil, ...
    sss_in_final, ...
    sss_sat_final, ...
    n_matchups_perfil, ...
    'VariableNames',{ ...
    'ProfileID', ...
    'SSS_InSitu', ...
    'SSS_SMOS', ...
    'N_collocations'});


%% ========================================================================
% 23. RAMA A
% QC INDEPENDIENTE DE WOA18
% ========================================================================

ids_A = ...
    PERFILES.ProfileID( ...
    PERFILES.QC_independiente);


A = ...
    VALIDACION( ...
    ismember( ...
    VALIDACION.ProfileID, ...
    ids_A), ...
    :);


%% ========================================================================
% 24. RAMA B
% QC INDEPENDIENTE + WOA18 +/-1.5
% ========================================================================

ids_B = ...
    PERFILES.ProfileID( ...
    PERFILES.QC_WOA15);


B = ...
    VALIDACION( ...
    ismember( ...
    VALIDACION.ProfileID, ...
    ids_B), ...
    :);


%% ========================================================================
% 25. ESTADISTICOS RAMA A
% ========================================================================

error_A = ...
    A.SSS_InSitu - ...
    A.SSS_SMOS;


N_A = ...
    sum( ...
    ismember( ...
    COLLOCATIONS.ProfileID, ...
    A.ProfileID));


n_A = ...
    height(A);


Bias_A = ...
    mean(error_A,'omitnan');


MAE_A = ...
    mean(abs(error_A),'omitnan');


RMSE_A = ...
    sqrt( ...
    mean(error_A.^2,'omitnan'));


SD_A = ...
    std(error_A,'omitnan');


[r_A,p_A] = ...
    corr( ...
    A.SSS_InSitu, ...
    A.SSS_SMOS, ...
    'Rows','complete', ...
    'Type','Pearson');


P03_A = ...
    100 .* ...
    mean( ...
    abs(error_A) <= umbral_acuerdo);


%% ========================================================================
% 26. ESTADISTICOS RAMA B
% ========================================================================

error_B = ...
    B.SSS_InSitu - ...
    B.SSS_SMOS;


N_B = ...
    sum( ...
    ismember( ...
    COLLOCATIONS.ProfileID, ...
    B.ProfileID));


n_B = ...
    height(B);


Bias_B = ...
    mean(error_B,'omitnan');


MAE_B = ...
    mean(abs(error_B),'omitnan');


RMSE_B = ...
    sqrt( ...
    mean(error_B.^2,'omitnan'));


SD_B = ...
    std(error_B,'omitnan');


[r_B,p_B] = ...
    corr( ...
    B.SSS_InSitu, ...
    B.SSS_SMOS, ...
    'Rows','complete', ...
    'Type','Pearson');


P03_B = ...
    100 .* ...
    mean( ...
    abs(error_B) <= umbral_acuerdo);


%% ========================================================================
% 27. TABLA COMPARATIVA
% ========================================================================

Escenario = [ ...
    "QC independiente de WOA18"; ...
    "QC independiente + WOA18 +/-1.5"];


N_collocations = [ ...
    N_A; ...
    N_B];


n_perfiles = [ ...
    n_A; ...
    n_B];


Bias = [ ...
    Bias_A; ...
    Bias_B];


MAE = [ ...
    MAE_A; ...
    MAE_B];


RMSE = [ ...
    RMSE_A; ...
    RMSE_B];


SD_error = [ ...
    SD_A; ...
    SD_B];


Pearson_r = [ ...
    r_A; ...
    r_B];


Pearson_p = [ ...
    p_A; ...
    p_B];


Pct_dentro_03 = [ ...
    P03_A; ...
    P03_B];


RESULTADOS = table( ...
    Escenario, ...
    N_collocations, ...
    n_perfiles, ...
    Bias, ...
    MAE, ...
    RMSE, ...
    SD_error, ...
    Pearson_r, ...
    Pearson_p, ...
    Pct_dentro_03);


%% ========================================================================
% 28. RESULTADOS EN PANTALLA
% ========================================================================

fprintf('\n');
fprintf('=============================================================\n');
fprintf(' RESULTADOS SENSITIVITY ANALYSIS\n');
fprintf('=============================================================\n\n');


disp(RESULTADOS);


fprintf('\nQC INDEPENDIENTE DE WOA18\n');
fprintf('---------------------------------------------\n');

fprintf('N collocations = %d\n',N_A);

fprintf('n perfiles     = %d\n',n_A);

fprintf('Bias           = %.6f\n',Bias_A);

fprintf('MAE            = %.6f\n',MAE_A);

fprintf('RMSE           = %.6f\n',RMSE_A);

fprintf('SD error       = %.6f\n',SD_A);

fprintf('Pearson r      = %.6f\n',r_A);

fprintf('Pearson p      = %.8f\n',p_A);

fprintf('Dentro +/-0.3  = %.4f %%\n',P03_A);


fprintf('\nQC + WOA18 +/-1.5\n');
fprintf('---------------------------------------------\n');

fprintf('N collocations = %d\n',N_B);

fprintf('n perfiles     = %d\n',n_B);

fprintf('Bias           = %.6f\n',Bias_B);

fprintf('MAE            = %.6f\n',MAE_B);

fprintf('RMSE           = %.6f\n',RMSE_B);

fprintf('SD error       = %.6f\n',SD_B);

fprintf('Pearson r      = %.6f\n',r_B);

fprintf('Pearson p      = %.8f\n',p_B);

fprintf('Dentro +/-0.3  = %.4f %%\n',P03_B);


%% ========================================================================
% 29. DIFERENCIAS
% ========================================================================

fprintf('\n');
fprintf('DIFERENCIA: WOA18 QC - QC INDEPENDIENTE\n');
fprintf('---------------------------------------------\n');


fprintf('Delta N          = %d\n', ...
    N_B - N_A);


fprintf('Delta n          = %d\n', ...
    n_B - n_A);


fprintf('Delta Bias       = %.10f\n', ...
    Bias_B - Bias_A);


fprintf('Delta MAE        = %.10f\n', ...
    MAE_B - MAE_A);


fprintf('Delta RMSE       = %.10f\n', ...
    RMSE_B - RMSE_A);


fprintf('Delta r          = %.10f\n', ...
    r_B - r_A);


fprintf('Delta %% +/-0.3   = %.10f\n', ...
    P03_B - P03_A);


%% ========================================================================
% 30. COMPROBACION AUTOMATICA
% ========================================================================

resultados_identicos = ...
    N_A == N_B && ...
    n_A == n_B && ...
    abs(Bias_A-Bias_B) < 1e-12 && ...
    abs(MAE_A-MAE_B) < 1e-12 && ...
    abs(RMSE_A-RMSE_B) < 1e-12 && ...
    abs(r_A-r_B) < 1e-12 && ...
    abs(P03_A-P03_B) < 1e-12;


fprintf('\n');
fprintf('=============================================================\n');


if resultados_identicos

    fprintf(' RESULTADO PRINCIPAL\n');
    fprintf('=============================================================\n');

    fprintf(['El criterio WOA18 +/-1.5 NO modifica la muestra ' ...
             'ni los estadisticos de validacion.\n']);

else

    fprintf(' ATENCION\n');
    fprintf('=============================================================\n');

    fprintf(['El criterio WOA18 +/-1.5 modifica al menos un ' ...
             'resultado. Revisar las diferencias anteriores.\n']);

end


%% ========================================================================
% 31. GUARDAR RESULTADOS
% ========================================================================

carpeta_salida = ...
    fullfile( ...
    path1, ...
    'Reviewer1_Comment4');


if ~isfolder(carpeta_salida)

    mkdir(carpeta_salida);

end


writetable( ...
    PERFILES, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C4_01_QC_audit_profiles.csv'));


writetable( ...
    RESULTADOS, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C4_02_sensitivity_statistics.csv'));


writetable( ...
    COLLOCATIONS, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C4_03_collocations.csv'));


writetable( ...
    VALIDACION, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C4_04_independent_profiles.csv'));


%% ========================================================================
% 32. RESUMEN QC
% ========================================================================

Variable = [ ...
    "Perfiles independientes 2011-2019"; ...
    "Perfiles con WOA18 disponible"; ...
    "Perfiles que exceden +/-1.5"; ...
    "Perfiles sin WOA18"; ...
    "Maximo absoluto in situ-WOA18"];


Valor = [ ...
    n_total_perfiles; ...
    n_WOA_disponible; ...
    n_excede_WOA; ...
    n_sin_WOA; ...
    max_delta_WOA];


RESUMEN_QC = table( ...
    Variable, ...
    Valor);


writetable( ...
    RESUMEN_QC, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C4_05_QC_summary.csv'));


%% ========================================================================
% 33. GUARDAR MAT
% ========================================================================

save( ...
    fullfile( ...
    carpeta_salida, ...
    'R1C4_06_complete_analysis.mat'));


%% ========================================================================
% 34. RESUMEN FINAL
% ========================================================================

fprintf('\n');
fprintf('=============================================================\n');
fprintf(' ANALISIS TERMINADO CORRECTAMENTE\n');
fprintf('=============================================================\n');


fprintf('\nAUDITORIA WOA18\n');
fprintf('---------------------------------------------\n');

fprintf('Perfiles 2011-2019        = %d\n', ...
    n_total_perfiles);

fprintf('Con WOA18                 = %d\n', ...
    n_WOA_disponible);

fprintf('Exceden +/-1.5            = %d\n', ...
    n_excede_WOA);

fprintf('Sin WOA18                 = %d\n', ...
    n_sin_WOA);

fprintf('Max |in situ-WOA18|       = %.5f\n', ...
    max_delta_WOA);


fprintf('\nSENSITIVITY ANALYSIS\n');
fprintf('---------------------------------------------\n');

fprintf('QC independiente: N=%d, n=%d\n', ...
    N_A,n_A);

fprintf('QC + WOA18      : N=%d, n=%d\n', ...
    N_B,n_B);


fprintf('\nArchivos guardados en:\n%s\n', ...
    carpeta_salida);


fprintf('\n');
fprintf('=============================================================\n');