% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% ========================================================================
% REVIEWER 1 - COMMENT 3
% VALIDACION SMOS-BEC vs CAMPANAS OCEANOGRAFICAS
%
% VERSION DEFINITIVA PARA CONTROL DE PSEUDORREPLICACION
%
% METODOLOGIA:
%
%   1) Mantener los criterios originales del manuscrito:
%          Distancia espacial <= 50 km
%          Ventana temporal   <= +/- 3 dias
%          Pixel SMOS-BEC espacialmente mas cercano
%
%   2) Auditar duplicados exactos.
%
%   3) Identificar unidades in situ independientes mediante:
%          Fecha + posicion
%
%   4) Obtener como maximo UNA observacion SMOS por fecha satelital
%      para cada perfil: el pixel espacialmente mas cercano <=50 km.
%
%   5) Si existen varias fechas SMOS dentro de +/-3 dias para un perfil,
%      promediarlas para obtener UNA estimacion satelital por perfil.
%
%   6) Distinguir:
%          N = numero total de collocations perfil-fecha satelital
%          n = numero de perfiles independientes
%
%   7) Calcular todos los estadisticos sobre n perfiles independientes.
%
%   8) Bootstrap de 10,000 iteraciones remuestreando PERFILES.
%
% CONVENCION DEL MANUSCRITO:
%
%          DeltaSSS = SSS_in situ - SSS_satellite
%
% IMPORTANTE:
%   NO se eliminan observaciones por el valor de DeltaSSS.
%   El criterio +/-0.3 se utiliza SOLO como metrica de desempeño.
%
% ========================================================================

clear;
clc;
close all;

rng(20261001,'twister');


%% ========================================================================
% 1. PARAMETROS
% ========================================================================

radio_max_km = 50;

ventana_dias = 3;

umbral_error = 0.3;

nboot = 10000;

decimales_posicion = 4;


fprintf('\n');
fprintf('=============================================================\n');
fprintf(' REVIEWER 1 COMMENT 3\n');
fprintf(' VALIDACION A NIVEL DE PERFIL INDEPENDIENTE\n');
fprintf('=============================================================\n\n');


fprintf('PARAMETROS DEL ANALISIS\n');
fprintf('---------------------------------------------\n');
fprintf('Radio espacial       : <= %.1f km\n',radio_max_km);
fprintf('Ventana temporal     : +/- %d dias\n',ventana_dias);
fprintf('Seleccion espacial   : pixel SMOS mas cercano\n');
fprintf('Umbral diagnostico   : +/- %.1f\n',umbral_error);
fprintf('Bootstrap            : %d iteraciones\n',nboot);
fprintf('Unidad inferencial   : perfil independiente\n\n');


%% ========================================================================
% 2. SELECCIONAR ARCHIVO
% ========================================================================

carpeta_inicial = ...
getenv('SSS_GOC_DATA_ROOT');


if isfolder(carpeta_inicial)

    [file,path] = uigetfile( ...
        fullfile(carpeta_inicial, ...
        'Salinidad_GolfoCalifornia_insitu_satelital.csv'), ...
        'Selecciona Salinidad_GolfoCalifornia_insitu_satelital.csv');

else

    [file,path] = uigetfile( ...
        '*.csv', ...
        'Selecciona Salinidad_GolfoCalifornia_insitu_satelital.csv');

end


if isequal(file,0)

    error('No se selecciono ningun archivo.');

end


archivo = fullfile(path,file);


fprintf('Archivo seleccionado:\n%s\n\n',archivo);


if ~isfile(archivo)

    error('El archivo seleccionado no existe.');

end


%% ========================================================================
% 3. LEER ARCHIVO
% ========================================================================

T = readtable( ...
    archivo, ...
    'VariableNamingRule','preserve');


fprintf('ARCHIVO LEIDO CORRECTAMENTE\n');
fprintf('---------------------------------------------\n');

fprintf('Filas originales: %d\n\n',height(T));


fprintf('Variables encontradas:\n');

disp(T.Properties.VariableNames');


%% ========================================================================
% 4. VERIFICAR VARIABLES
% ========================================================================

variables_necesarias = { ...
    'Fecha', ...
    'Latitud', ...
    'Longitud', ...
    'Salinidad', ...
    'Tipo'};


for k = 1:numel(variables_necesarias)

    if ~ismember( ...
            variables_necesarias{k}, ...
            T.Properties.VariableNames)

        error( ...
            'No se encontro la variable "%s".', ...
            variables_necesarias{k});

    end

end


fprintf('\nVariables necesarias verificadas correctamente.\n');


%% ========================================================================
% 5. CONVERSION ROBUSTA DE FECHAS
% ========================================================================
%
% El archivo contiene anos abreviados (02, 15, 19, etc.).
%
% Algunas versiones de MATLAB pueden interpretarlos como:
%
%       0002
%       0015
%       0019
%
% En esta seccion se corrige explicitamente ese problema.
%
% ========================================================================

fprintf('\nPROCESANDO FECHAS...\n');


if ~isdatetime(T.Fecha)

    fecha_original = string(T.Fecha);


    % --------------------------------------------------------------------
    % Intentar formato dd-MMM-yy
    % --------------------------------------------------------------------

    try

        fecha_convertida = datetime( ...
            fecha_original, ...
            'InputFormat','dd-MMM-yy', ...
            'Locale','en_US');

    catch

        % ----------------------------------------------------------------
        % Conversion automatica como respaldo
        % ----------------------------------------------------------------

        fecha_convertida = datetime( ...
            fecha_original);

    end


    T.Fecha = fecha_convertida;

end


%% ========================================================================
% 6. CORREGIR ANOS DE DOS DIGITOS SI MATLAB LOS INTERPRETO COMO 0002 ETC.
% ========================================================================

anos = year(T.Fecha);


idx_ano_corto = ...
    ~isnat(T.Fecha) & ...
    anos < 100;


if any(idx_ano_corto)

    fprintf( ...
        'Corrigiendo %d fechas con anos de dos digitos...\n', ...
        sum(idx_ano_corto));


    T.Fecha(idx_ano_corto) = ...
        T.Fecha(idx_ano_corto) + calyears(2000);

end


fprintf('Fechas validas: %d\n', ...
    sum(~isnat(T.Fecha)));


fprintf('Fecha minima : %s\n', ...
    datestr(min(T.Fecha(~isnat(T.Fecha)))));


fprintf('Fecha maxima : %s\n', ...
    datestr(max(T.Fecha(~isnat(T.Fecha)))));


%% ========================================================================
% 7. CONTROL DE SEGURIDAD DE FECHAS
% ========================================================================
%
% Detener el programa si quedaron anos imposibles.
%
% ========================================================================

anos_validos = ...
    year(T.Fecha(~isnat(T.Fecha)));


if any(anos_validos < 1900 | anos_validos > 2100)

    error(['ERROR EN LAS FECHAS: existen anos fuera del rango ' ...
           '1900-2100. Revisar conversion.']);

end


fprintf('Control de anos: CORRECTO.\n');


%% ========================================================================
% 8. CONVERSION NUMERICA
% ========================================================================

if ~isnumeric(T.Latitud)

    T.Latitud = str2double( ...
        strrep(string(T.Latitud),',','.'));

end


if ~isnumeric(T.Longitud)

    T.Longitud = str2double( ...
        strrep(string(T.Longitud),',','.'));

end


if ~isnumeric(T.Salinidad)

    T.Salinidad = str2double( ...
        strrep(string(T.Salinidad),',','.'));

end


if ~isnumeric(T.Tipo)

    T.Tipo = str2double(string(T.Tipo));

end


%% ========================================================================
% 9. REGISTROS VALIDOS
% ========================================================================

validos = ...
    ~isnat(T.Fecha) & ...
    isfinite(T.Latitud) & ...
    isfinite(T.Longitud) & ...
    isfinite(T.Salinidad) & ...
    isfinite(T.Tipo);


fprintf('\nCONTROL DE DATOS\n');
fprintf('---------------------------------------------\n');

fprintf('Filas totales                 : %d\n', ...
    height(T));

fprintf('Filas completamente validas   : %d\n', ...
    sum(validos));

fprintf('Filas excluidas por NaN/fecha : %d\n', ...
    sum(~validos));


T = T(validos,:);


%% ========================================================================
% 10. SEPARAR IN SITU Y SATELITE
% ========================================================================

INS_original = T( ...
    T.Tipo == 1, ...
    {'Fecha','Latitud','Longitud','Salinidad'});


SAT_original = T( ...
    T.Tipo == 2, ...
    {'Fecha','Latitud','Longitud','Salinidad'});


fprintf('\nSEPARACION DE DATOS\n');
fprintf('---------------------------------------------\n');

fprintf('Registros in situ validos : %d\n', ...
    height(INS_original));

fprintf('Registros satelite validos: %d\n', ...
    height(SAT_original));


fprintf('\nCobertura temporal IN SITU:\n');

fprintf('%s  a  %s\n', ...
    datestr(min(INS_original.Fecha)), ...
    datestr(max(INS_original.Fecha)));


fprintf('\nCobertura temporal SATELITE:\n');

fprintf('%s  a  %s\n', ...
    datestr(min(SAT_original.Fecha)), ...
    datestr(max(SAT_original.Fecha)));


%% ========================================================================
% 11. AUDITORIA DE DUPLICADOS EXACTOS
% ========================================================================
%
% NO se eliminan silenciosamente.
%
% Primero:
%       se identifican
%       se cuentan
%       se guardan
%
% Posteriormente se colapsan para impedir que una fila almacenada
% varias veces aumente artificialmente la ponderacion.
%
% ========================================================================

[~,ia_INS,ic_INS] = ...
    unique(INS_original,'rows','stable');


conteo_INS = ...
    accumarray(ic_INS,1);


grupos_dup_INS = ...
    find(conteo_INS > 1);


es_dup_INS = ...
    ismember(ic_INS,grupos_dup_INS);


DUPLICADOS_INS = ...
    INS_original(es_dup_INS,:);


[~,ia_SAT,ic_SAT] = ...
    unique(SAT_original,'rows','stable');


conteo_SAT = ...
    accumarray(ic_SAT,1);


grupos_dup_SAT = ...
    find(conteo_SAT > 1);


es_dup_SAT = ...
    ismember(ic_SAT,grupos_dup_SAT);


DUPLICADOS_SAT = ...
    SAT_original(es_dup_SAT,:);


INS = ...
    INS_original(sort(ia_INS),:);


SAT = ...
    SAT_original(sort(ia_SAT),:);


duplicados_INS_eliminados = ...
    height(INS_original) - height(INS);


duplicados_SAT_eliminados = ...
    height(SAT_original) - height(SAT);


fprintf('\nAUDITORIA DE DUPLICADOS EXACTOS\n');
fprintf('---------------------------------------------\n');


fprintf('IN SITU:\n');

fprintf('  Filas originales             : %d\n', ...
    height(INS_original));

fprintf('  Filas unicas                 : %d\n', ...
    height(INS));

fprintf('  Repeticiones exactas extra   : %d\n', ...
    duplicados_INS_eliminados);

fprintf('  Filas pertenecientes a grupos duplicados: %d\n', ...
    height(DUPLICADOS_INS));


fprintf('\nSATELITE:\n');

fprintf('  Filas originales             : %d\n', ...
    height(SAT_original));

fprintf('  Filas unicas                 : %d\n', ...
    height(SAT));

fprintf('  Repeticiones exactas extra   : %d\n', ...
    duplicados_SAT_eliminados);


%% ========================================================================
% 12. IDENTIFICAR UNIDADES IN SITU INDEPENDIENTES
% ========================================================================
%
% Unidad independiente:
%
%       FECHA + POSICION
%
% El redondeo se usa SOLO para identificar registros del mismo evento.
%
% Las coordenadas originales se conservan para calcular distancias.
%
% ========================================================================

factor = ...
    10^decimales_posicion;


INS.LatKey = ...
    round(INS.Latitud * factor) / factor;


INS.LonKey = ...
    round(INS.Longitud * factor) / factor;


[G,fecha_grupo,lat_grupo,lon_grupo] = ...
    findgroups( ...
    INS.Fecha, ...
    INS.LatKey, ...
    INS.LonKey);


latitud_perfil = ...
    splitapply( ...
    @mean, ...
    INS.Latitud, ...
    G);


longitud_perfil = ...
    splitapply( ...
    @mean, ...
    INS.Longitud, ...
    G);


salinidad_perfil = ...
    splitapply( ...
    @mean, ...
    INS.Salinidad, ...
    G);


numero_registros_perfil = ...
    splitapply( ...
    @numel, ...
    INS.Salinidad, ...
    G);


PERFILES = table( ...
    fecha_grupo, ...
    lat_grupo, ...
    lon_grupo, ...
    latitud_perfil, ...
    longitud_perfil, ...
    salinidad_perfil, ...
    numero_registros_perfil, ...
    'VariableNames',{ ...
    'Fecha', ...
    'LatKey', ...
    'LonKey', ...
    'Latitud', ...
    'Longitud', ...
    'SSS_InSitu', ...
    'N_Registros_InSitu'});


PERFILES.ProfileID = ...
    (1:height(PERFILES))';


fprintf('\nUNIDADES IN SITU\n');
fprintf('---------------------------------------------\n');

fprintf('Registros in situ unicos     : %d\n', ...
    height(INS));

fprintf('Unidades fecha-posicion      : %d\n', ...
    height(PERFILES));


%% ========================================================================
% 13. VARIABLES PARA COLOCALIZACION
% ========================================================================

ProfileID = [];

Fecha_InSitu = NaT(0,1);

Fecha_Satelite = NaT(0,1);

Latitud_InSitu = [];

Longitud_InSitu = [];

SSS_InSitu = [];

Latitud_Satelite = [];

Longitud_Satelite = [];

SSS_Satelite = [];

Distancia_km = [];

DeltaDias = [];


fprintf('\n');
fprintf('=============================================================\n');
fprintf(' REALIZANDO COLOCALIZACION\n');
fprintf(' nearest grid point <= 50 km; +/- 3 dias\n');
fprintf('=============================================================\n');


%% ========================================================================
% 14. COLOCALIZACION
% ========================================================================

for i = 1:height(PERFILES)


    % --------------------------------------------------------------------
    % OBSERVACIONES SATELITALES DENTRO DE +/-3 DIAS
    % --------------------------------------------------------------------

    diferencia_temporal = ...
        abs(days( ...
        SAT.Fecha - PERFILES.Fecha(i)));


    idx_temporal = ...
        find( ...
        diferencia_temporal <= ventana_dias);


    if isempty(idx_temporal)

        continue

    end


    % --------------------------------------------------------------------
    % FECHAS SATELITALES UNICAS
    % --------------------------------------------------------------------

    fechas_validas = ...
        unique( ...
        SAT.Fecha(idx_temporal));


    for j = 1:numel(fechas_validas)


        idx_fecha = ...
            idx_temporal( ...
            SAT.Fecha(idx_temporal) == fechas_validas(j));


        % ================================================================
        % DISTANCIA HAVERSINE
        % ================================================================

        dlat = ...
            deg2rad( ...
            SAT.Latitud(idx_fecha) - ...
            PERFILES.Latitud(i));


        dlon = ...
            deg2rad( ...
            SAT.Longitud(idx_fecha) - ...
            PERFILES.Longitud(i));


        a = ...
            sin(dlat/2).^2 + ...
            cosd(PERFILES.Latitud(i)) .* ...
            cosd(SAT.Latitud(idx_fecha)) .* ...
            sin(dlon/2).^2;


        a = ...
            min(max(a,0),1);


        distancia = ...
            6371.0088 .* ...
            2 .* ...
            atan2( ...
            sqrt(a), ...
            sqrt(1-a));


        % ================================================================
        % PIXEL ESPACIALMENTE MAS CERCANO
        % ================================================================

        [dist_min,pos_min] = ...
            min(distancia);


        % ================================================================
        % SOLO ACEPTAR SI ESTA <=50 km
        % ================================================================

        if dist_min > radio_max_km

            continue

        end


        idx_sat = ...
            idx_fecha(pos_min);


        % ================================================================
        % GUARDAR UNA COLLOCATION PARA ESTA FECHA SATELITAL
        % ================================================================

        ProfileID(end+1,1) = ...
            PERFILES.ProfileID(i);


        Fecha_InSitu(end+1,1) = ...
            PERFILES.Fecha(i);


        Fecha_Satelite(end+1,1) = ...
            SAT.Fecha(idx_sat);


        Latitud_InSitu(end+1,1) = ...
            PERFILES.Latitud(i);


        Longitud_InSitu(end+1,1) = ...
            PERFILES.Longitud(i);


        SSS_InSitu(end+1,1) = ...
            PERFILES.SSS_InSitu(i);


        Latitud_Satelite(end+1,1) = ...
            SAT.Latitud(idx_sat);


        Longitud_Satelite(end+1,1) = ...
            SAT.Longitud(idx_sat);


        SSS_Satelite(end+1,1) = ...
            SAT.Salinidad(idx_sat);


        Distancia_km(end+1,1) = ...
            dist_min;


        DeltaDias(end+1,1) = ...
            days( ...
            SAT.Fecha(idx_sat) - ...
            PERFILES.Fecha(i));

    end

end


%% ========================================================================
% 15. TABLA DE COLLOCATIONS
% ========================================================================

MATCHUPS = table( ...
    ProfileID, ...
    Fecha_InSitu, ...
    Fecha_Satelite, ...
    Latitud_InSitu, ...
    Longitud_InSitu, ...
    SSS_InSitu, ...
    Latitud_Satelite, ...
    Longitud_Satelite, ...
    SSS_Satelite, ...
    Distancia_km, ...
    DeltaDias);


N_matchups = ...
    height(MATCHUPS);


if N_matchups == 0

    error('No se encontraron collocations.');

end


fprintf('\nCOLOCALIZACION TERMINADA\n');
fprintf('---------------------------------------------\n');

fprintf('N collocations = %d\n', ...
    N_matchups);


%% ========================================================================
% 16. AGREGAR A NIVEL DE PERFIL
% ========================================================================
%
% Un mismo perfil puede tener varias fechas SMOS validas.
%
% Esas fechas NO constituyen perfiles in situ independientes.
%
% Por tanto se promedian para producir:
%
%        UNA pareja final por perfil.
%
% ========================================================================

[Gperfil,id_perfil] = ...
    findgroups( ...
    MATCHUPS.ProfileID);


PERFIL_FINAL = table;


PERFIL_FINAL.ProfileID = ...
    id_perfil;


PERFIL_FINAL.Fecha = ...
    splitapply( ...
    @(x)x(1), ...
    MATCHUPS.Fecha_InSitu, ...
    Gperfil);


PERFIL_FINAL.Latitud = ...
    splitapply( ...
    @(x)x(1), ...
    MATCHUPS.Latitud_InSitu, ...
    Gperfil);


PERFIL_FINAL.Longitud = ...
    splitapply( ...
    @(x)x(1), ...
    MATCHUPS.Longitud_InSitu, ...
    Gperfil);


PERFIL_FINAL.SSS_InSitu = ...
    splitapply( ...
    @(x)x(1), ...
    MATCHUPS.SSS_InSitu, ...
    Gperfil);


PERFIL_FINAL.SSS_Satelite = ...
    splitapply( ...
    @mean, ...
    MATCHUPS.SSS_Satelite, ...
    Gperfil);


PERFIL_FINAL.N_Matchups = ...
    splitapply( ...
    @numel, ...
    MATCHUPS.SSS_Satelite, ...
    Gperfil);


PERFIL_FINAL.DistanciaMedia_km = ...
    splitapply( ...
    @mean, ...
    MATCHUPS.Distancia_km, ...
    Gperfil);


n_perfiles = ...
    height(PERFIL_FINAL);


%% ========================================================================
% 17. CONTROL DE INDEPENDENCIA
% ========================================================================

fprintf('\n');
fprintf('=============================================================\n');
fprintf(' CONTROL DE INDEPENDENCIA ESTADISTICA\n');
fprintf('=============================================================\n');


fprintf('\nN = collocations individuales : %d\n', ...
    N_matchups);


fprintf('n = perfiles independientes   : %d\n', ...
    n_perfiles);


fprintf('\nCOLLOCATIONS POR PERFIL\n');
fprintf('---------------------------------------------\n');


fprintf('Minimo  : %d\n', ...
    min(PERFIL_FINAL.N_Matchups));


fprintf('Mediana : %.1f\n', ...
    median(PERFIL_FINAL.N_Matchups));


fprintf('Media   : %.2f\n', ...
    mean(PERFIL_FINAL.N_Matchups));


fprintf('Maximo  : %d\n', ...
    max(PERFIL_FINAL.N_Matchups));


%% ========================================================================
% 18. ESTADISTICOS A NIVEL DE PERFIL
% ========================================================================

x = ...
    PERFIL_FINAL.SSS_InSitu;


y = ...
    PERFIL_FINAL.SSS_Satelite;


% ------------------------------------------------------------------------
% DeltaSSS segun el manuscrito
% ------------------------------------------------------------------------

deltaSSS = ...
    x - y;


PERFIL_FINAL.DeltaSSS = ...
    deltaSSS;


PERFIL_FINAL.Dentro_03 = ...
    abs(deltaSSS) <= umbral_error;


BIAS = ...
    mean(deltaSSS,'omitnan');


MAE = ...
    mean(abs(deltaSSS),'omitnan');


RMSE = ...
    sqrt( ...
    mean(deltaSSS.^2,'omitnan'));


SD_error = ...
    std(deltaSSS,'omitnan');


[r_pearson,p_pearson] = ...
    corr( ...
    x, ...
    y, ...
    'Rows','complete');


porcentaje_03 = ...
    100 * ...
    mean( ...
    abs(deltaSSS) <= umbral_error);


%% ========================================================================
% 19. BOOTSTRAP DE PERFILES
% ========================================================================

BOOT_BIAS = ...
    nan(nboot,1);


BOOT_MAE = ...
    nan(nboot,1);


BOOT_RMSE = ...
    nan(nboot,1);


BOOT_R = ...
    nan(nboot,1);


BOOT_P03 = ...
    nan(nboot,1);


fprintf('\nEjecutando bootstrap de %d iteraciones...\n', ...
    nboot);


for b = 1:nboot


    % --------------------------------------------------------------------
    % Remuestrear PERFILES completos
    % --------------------------------------------------------------------

    idx = ...
        randi( ...
        n_perfiles, ...
        n_perfiles, ...
        1);


    xb = ...
        x(idx);


    yb = ...
        y(idx);


    eb = ...
        xb - yb;


    BOOT_BIAS(b) = ...
        mean(eb,'omitnan');


    BOOT_MAE(b) = ...
        mean(abs(eb),'omitnan');


    BOOT_RMSE(b) = ...
        sqrt( ...
        mean(eb.^2,'omitnan'));


    if std(xb,'omitnan') > 0 && ...
       std(yb,'omitnan') > 0

        BOOT_R(b) = ...
            corr( ...
            xb, ...
            yb, ...
            'Rows','complete');

    end


    BOOT_P03(b) = ...
        100 * ...
        mean( ...
        abs(eb) <= umbral_error);

end


fprintf('Bootstrap terminado.\n');


%% ========================================================================
% 20. IC 95 %
% ========================================================================

CI_BIAS = ...
    prctile( ...
    BOOT_BIAS(~isnan(BOOT_BIAS)), ...
    [2.5 97.5]);


CI_MAE = ...
    prctile( ...
    BOOT_MAE(~isnan(BOOT_MAE)), ...
    [2.5 97.5]);


CI_RMSE = ...
    prctile( ...
    BOOT_RMSE(~isnan(BOOT_RMSE)), ...
    [2.5 97.5]);


CI_R = ...
    prctile( ...
    BOOT_R(~isnan(BOOT_R)), ...
    [2.5 97.5]);


CI_P03 = ...
    prctile( ...
    BOOT_P03(~isnan(BOOT_P03)), ...
    [2.5 97.5]);


%% ========================================================================
% 21. RESULTADOS FINALES
% ========================================================================

fprintf('\n\n');
fprintf('=============================================================\n');
fprintf(' RESULTADOS DEFINITIVOS - REVIEWER 1 COMMENT 3\n');
fprintf('=============================================================\n');


fprintf('\nTAMANOS MUESTRALES\n');
fprintf('---------------------------------------------\n');


fprintf('N collocations              = %d\n', ...
    N_matchups);


fprintf('n perfiles independientes   = %d\n', ...
    n_perfiles);


fprintf('\nESTADISTICOS - PERFIL INDEPENDIENTE\n');
fprintf('---------------------------------------------\n');


fprintf( ...
    'Bias = %.4f   IC95%% [%.4f, %.4f]\n', ...
    BIAS, ...
    CI_BIAS(1), ...
    CI_BIAS(2));


fprintf( ...
    'MAE  = %.4f   IC95%% [%.4f, %.4f]\n', ...
    MAE, ...
    CI_MAE(1), ...
    CI_MAE(2));


fprintf( ...
    'RMSE = %.4f   IC95%% [%.4f, %.4f]\n', ...
    RMSE, ...
    CI_RMSE(1), ...
    CI_RMSE(2));


fprintf( ...
    'SD error = %.4f\n', ...
    SD_error);


fprintf( ...
    'Pearson r = %.4f   IC95%% [%.4f, %.4f]\n', ...
    r_pearson, ...
    CI_R(1), ...
    CI_R(2));


fprintf( ...
    'Pearson p = %.8g\n', ...
    p_pearson);


fprintf( ...
    'Dentro de +/-%.1f = %.2f%%   IC95%% [%.2f, %.2f]\n', ...
    umbral_error, ...
    porcentaje_03, ...
    CI_P03(1), ...
    CI_P03(2));


fprintf('\nCOLLOCATIONS POR PERFIL\n');
fprintf('---------------------------------------------\n');


fprintf( ...
    'Min=%d | Mediana=%.1f | Media=%.2f | Max=%d\n', ...
    min(PERFIL_FINAL.N_Matchups), ...
    median(PERFIL_FINAL.N_Matchups), ...
    mean(PERFIL_FINAL.N_Matchups), ...
    max(PERFIL_FINAL.N_Matchups));


%% ========================================================================
% 22. TABLA DE ESTADISTICOS
% ========================================================================

RESULTADOS = table( ...
    N_matchups, ...
    n_perfiles, ...
    BIAS, ...
    CI_BIAS(1), ...
    CI_BIAS(2), ...
    MAE, ...
    CI_MAE(1), ...
    CI_MAE(2), ...
    RMSE, ...
    CI_RMSE(1), ...
    CI_RMSE(2), ...
    SD_error, ...
    r_pearson, ...
    p_pearson, ...
    CI_R(1), ...
    CI_R(2), ...
    porcentaje_03, ...
    CI_P03(1), ...
    CI_P03(2), ...
    'VariableNames',{ ...
    'N_matchups', ...
    'n_profiles', ...
    'Bias', ...
    'Bias_CI_low', ...
    'Bias_CI_high', ...
    'MAE', ...
    'MAE_CI_low', ...
    'MAE_CI_high', ...
    'RMSE', ...
    'RMSE_CI_low', ...
    'RMSE_CI_high', ...
    'Residual_SD', ...
    'Pearson_r', ...
    'Pearson_p', ...
    'r_CI_low', ...
    'r_CI_high', ...
    'Pct_within_03', ...
    'Pct_CI_low', ...
    'Pct_CI_high'});


%% ========================================================================
% 23. CARPETA DE SALIDA
% ========================================================================

carpeta_salida = ...
    fullfile( ...
    path, ...
    'Reviewer1_Comment3_DEFINITIVO');


if ~isfolder(carpeta_salida)

    mkdir(carpeta_salida);

end


%% ========================================================================
% 24. EXPORTAR AUDITORIA DE DUPLICADOS
% ========================================================================

writetable( ...
    DUPLICADOS_INS, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C3_00_duplicados_exactos_insitu.csv'));


writetable( ...
    DUPLICADOS_SAT, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C3_00_duplicados_exactos_satelite.csv'));


%% ========================================================================
% 25. EXPORTAR COLLOCATIONS
% ========================================================================

writetable( ...
    MATCHUPS, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C3_01_collocations_nearest_pixel.csv'));


%% ========================================================================
% 26. EXPORTAR PERFILES
% ========================================================================

writetable( ...
    PERFIL_FINAL, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C3_02_perfiles_independientes.csv'));


%% ========================================================================
% 27. EXPORTAR ESTADISTICOS
% ========================================================================

writetable( ...
    RESULTADOS, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C3_03_estadisticos_definitivos.csv'));


%% ========================================================================
% 28. FIGURA
% ========================================================================

fig = figure( ...
    'Color','w', ...
    'Position',[100 100 750 650]);


scatter( ...
    x, ...
    y, ...
    45, ...
    'filled');


hold on;


lim_min = ...
    min([x; y]);


lim_max = ...
    max([x; y]);


margen = ...
    0.05 * ...
    (lim_max-lim_min);


if margen == 0

    margen = 0.1;

end


lim_min = ...
    lim_min-margen;


lim_max = ...
    lim_max+margen;


plot( ...
    [lim_min lim_max], ...
    [lim_min lim_max], ...
    'k--', ...
    'LineWidth',1.5);


xlim([lim_min lim_max]);

ylim([lim_min lim_max]);


xlabel('In situ SSS');

ylabel('SMOS-BEC SSS');


title({ ...
    'SMOS-BEC validation at independent-profile level', ...
    sprintf( ...
    'N = %d collocations; n = %d independent profiles', ...
    N_matchups, ...
    n_perfiles)});


grid on;

box on;

axis square;


texto = sprintf([ ...
    'Bias = %.3f\n' ...
    'MAE = %.3f\n' ...
    'RMSE = %.3f\n' ...
    'r = %.3f\n' ...
    '|DeltaSSS| <= 0.3 = %.1f%%'], ...
    BIAS, ...
    MAE, ...
    RMSE, ...
    r_pearson, ...
    porcentaje_03);


text( ...
    0.05, ...
    0.95, ...
    texto, ...
    'Units','normalized', ...
    'VerticalAlignment','top', ...
    'BackgroundColor','w');


exportgraphics( ...
    fig, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C3_04_validacion_perfiles_nearest_pixel.png'), ...
    'Resolution',300);


%% ========================================================================
% 29. GUARDAR MAT
% ========================================================================

save( ...
    fullfile( ...
    carpeta_salida, ...
    'R1C3_05_analisis_definitivo.mat'), ...
    'MATCHUPS', ...
    'PERFIL_FINAL', ...
    'RESULTADOS', ...
    'PERFILES', ...
    'DUPLICADOS_INS', ...
    'DUPLICADOS_SAT', ...
    'BOOT_BIAS', ...
    'BOOT_MAE', ...
    'BOOT_RMSE', ...
    'BOOT_R', ...
    'BOOT_P03');


%% ========================================================================
% 30. RESUMEN
% ========================================================================

fprintf('\n');
fprintf('=============================================================\n');
fprintf(' ANALISIS TERMINADO CORRECTAMENTE\n');
fprintf('=============================================================\n');


fprintf('\nCarpeta de resultados:\n%s\n', ...
    carpeta_salida);


fprintf('\nPUNTOS CLAVE PARA REVIEWER 1:\n');
fprintf('---------------------------------------------\n');


fprintf('Criterio espacial    : <= %.0f km\n', ...
    radio_max_km);


fprintf('Criterio temporal    : +/- %d dias\n', ...
    ventana_dias);


fprintf('Seleccion SMOS       : nearest grid point\n');


fprintf('Duplicados exactos in situ removidos: %d\n', ...
    duplicados_INS_eliminados);


fprintf('N collocations       : %d\n', ...
    N_matchups);


fprintf('n perfiles           : %d\n', ...
    n_perfiles);


fprintf('Bootstrap             : %d, por perfil\n', ...
    nboot);


fprintf('\nIMPORTANTE:\n');

fprintf(['Ninguna observacion fue eliminada por el valor de ' ...
         'DeltaSSS o por el criterio +/-0.3.\n']);


fprintf(['El criterio +/-0.3 se utilizo exclusivamente como ' ...
         'metrica de desempeno.\n']);


fprintf(['Las observaciones satelitales repetidas asociadas al mismo ' ...
         'perfil NO se trataron como replicas independientes.\n']);


fprintf('=============================================================\n');