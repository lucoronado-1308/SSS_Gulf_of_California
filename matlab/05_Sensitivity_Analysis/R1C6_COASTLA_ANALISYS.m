% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% ========================================================================
% REVIEWER 1 - COMMENT 6
%
% QUANTITATIVE COASTAL LIMITATIONS OF SMOS-BEC
%
% VERSION AUTOCONTENIDA
% BASADA EN EL CODIGO VALIDADO DE REVIEWER 1 - COMMENT 4
%
% NO UTILIZA:
%   - WOA18
%   - shaperead
%   - readgeotable
%   - funciones auxiliares/locales
%   - filtros basados en Delta SSS
%
% ========================================================================
%
% OBJETIVOS
% -------------------------------------------------------------------------
%
% 1. Reproducir EXACTAMENTE la validacion directa utilizada previamente:
%
%       Periodo              = 2011-2019
%       Unidad independiente = fecha + posicion
%       Distancia SMOS       <= 50 km
%       Ventana temporal     = +/-3 dias
%       Pixel SMOS           = nearest grid point
%
% 2. Verificar ANTES del analisis costero:
%
%       N collocations = 923
%       n perfiles     = 178
%
%    Si estos valores NO se reproducen, el programa se detiene.
%
% 3. Calcular la distancia de cada perfil independiente a la costa usando:
%
%       Natural Earth 1:10m coastline
%
% 4. Comparar:
%
%       Coastal  <= 50 km
%       Offshore >  50 km
%
% 5. Calcular:
%
%       n perfiles
%       N collocations
%       Bias
%       MAE
%       RMSE
%       SD(error)
%       Pearson r
%       p
%       porcentaje dentro de +/-0.3
%
% 6. Calcular IC95% mediante bootstrap a nivel de perfil:
%
%       10,000 replicas
%
% 7. Comparar directamente:
%
%       Coastal - Offshore
%
%    para Bias, MAE, RMSE y porcentaje +/-0.3.
%
% 8. Realizar sensibilidad excluyendo progresivamente observaciones:
%
%       todas
%       >25 km
%       >50 km
%       >75 km
%       >100 km
%
% 9. Evaluar relacion continua:
%
%       |Error| vs distancia a costa
%       Error   vs distancia a costa
%
%
% DEFINICION DEL ERROR
% -------------------------------------------------------------------------
%
%       Error = SSS_in_situ - SSS_SMOS
%
% Positivo:
%       SMOS es relativamente mas fresco.
%
% Negativo:
%       SMOS es relativamente mas salino.
%
%
% IMPORTANTE
% -------------------------------------------------------------------------
%
% +/-0.3 se utiliza UNICAMENTE como diagnostico de acuerdo.
%
% NUNCA se utiliza para eliminar observaciones.
%
% ========================================================================


clear;
clc;
close all;

rng(20261001,'twister');


fprintf('\n');
fprintf('=============================================================\n');
fprintf(' REVIEWER 1 - COMMENT 6\n');
fprintf(' QUANTITATIVE COASTAL LIMITATIONS OF SMOS-BEC\n');
fprintf('=============================================================\n\n');



%% ========================================================================
% 1. PARAMETROS
% ========================================================================

radio_max_km = 50;

ventana_dias = 3;

umbral_acuerdo = 0.3;

umbral_costero = 50;

umbrales_sensibilidad = [0 25 50 75 100];

SSS_min_fisica = 0;

SSS_max_fisica = 42;

R_tierra = 6371.0088;

n_bootstrap = 10000;


fprintf('PARAMETROS\n');
fprintf('---------------------------------------------\n');

fprintf('Periodo                       : 2011-2019\n');

fprintf('Radio espacial                : <= %.1f km\n', ...
    radio_max_km);

fprintf('Ventana temporal              : +/- %d dias\n', ...
    ventana_dias);

fprintf('Pixel SMOS                    : nearest grid point\n');

fprintf('Definicion coastal            : <= %.1f km\n', ...
    umbral_costero);

fprintf('Metrica de acuerdo            : +/- %.1f\n', ...
    umbral_acuerdo);

fprintf('Bootstrap                     : %d replicas\n\n', ...
    n_bootstrap);



%% ========================================================================
% 2. RUTAS
% ========================================================================

ROOT = ...
getenv('SSS_GOC_DATA_ROOT');


archivo_combinado = ...
    fullfile( ...
    ROOT, ...
    'Salinidad_GolfoCalifornia_insitu_satelital.csv');


carpeta_salida = ...
    fullfile( ...
    ROOT, ...
    'Reviewer1_Comment6');


archivo_costa = ...
    fullfile( ...
    carpeta_salida, ...
    'NaturalEarth', ...
    'ne_10m_coastline.shp');


if ~isfile(archivo_combinado)

    error( ...
        'No existe el archivo combinado:\n%s', ...
        archivo_combinado);

end


if ~isfile(archivo_costa)

    error([ ...
        'No existe el archivo Natural Earth:' ...
        newline ...
        archivo_costa ...
        newline ...
        'No se descargara nuevamente.']);

end


if ~isfolder(carpeta_salida)

    mkdir(carpeta_salida);

end


fprintf('ARCHIVO COMBINADO\n');
fprintf('---------------------------------------------\n');
fprintf('%s\n\n',archivo_combinado);


fprintf('COASTLINE\n');
fprintf('---------------------------------------------\n');
fprintf('%s\n\n',archivo_costa);



%% ========================================================================
% 3. LEER ARCHIVO COMBINADO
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
% 4. PROCESAR FECHAS
%
% ESTA SECCION REPRODUCE LA LOGICA DEL COMMENT 4.
%
% El archivo contiene fechas del tipo:
%
%       dd-MMM-yy
%
% Por eso NO utilizamos deteccion automatica generica.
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



% ------------------------------------------------------------------------
% Corregir anos de dos digitos que eventualmente hayan sido
% interpretados como 00xx.
% ------------------------------------------------------------------------

idx_ano_corto = ...
    ~isnat(Fecha) & ...
    year(Fecha) < 100;


if any(idx_ano_corto)

    Fecha(idx_ano_corto) = ...
        Fecha(idx_ano_corto) + ...
        calyears(2000);

end


T.FechaDT = ...
    Fecha;


anos_validos = ...
    year( ...
    T.FechaDT( ...
    ~isnat(T.FechaDT)));


if any( ...
        anos_validos < 1900 | ...
        anos_validos > 2100)

    error('Error en conversion de fechas.');

end


fprintf('Fecha minima: %s\n', ...
    datestr(min(T.FechaDT)));

fprintf('Fecha maxima: %s\n\n', ...
    datestr(max(T.FechaDT)));



%% ========================================================================
% 5. ASEGURAR VARIABLES NUMERICAS
% ========================================================================

if ~isnumeric(T.Latitud)

    T.Latitud = ...
        str2double( ...
        strrep( ...
        string(T.Latitud), ...
        ',', ...
        '.'));

end


if ~isnumeric(T.Longitud)

    T.Longitud = ...
        str2double( ...
        strrep( ...
        string(T.Longitud), ...
        ',', ...
        '.'));

end


if ~isnumeric(T.Salinidad)

    T.Salinidad = ...
        str2double( ...
        strrep( ...
        string(T.Salinidad), ...
        ',', ...
        '.'));

end


if ~isnumeric(T.Tipo)

    T.Tipo = ...
        str2double( ...
        string(T.Tipo));

end



%% ========================================================================
% 6. ELIMINAR FILAS NO VALIDAS
% ========================================================================

validos = ...
    ~isnat(T.FechaDT) & ...
    isfinite(T.Latitud) & ...
    isfinite(T.Longitud) & ...
    isfinite(T.Salinidad) & ...
    isfinite(T.Tipo);


T = ...
    T(validos,:);


fprintf('REGISTROS VALIDOS\n');
fprintf('---------------------------------------------\n');

fprintf('Total    : %d\n',height(T));

fprintf('In situ  : %d\n',sum(T.Tipo==1));

fprintf('Satelite : %d\n\n',sum(T.Tipo==2));



%% ========================================================================
% 7. SEPARAR IN SITU Y SATELITE
% ========================================================================

INS = ...
    T(T.Tipo==1,:);


SAT = ...
    T(T.Tipo==2,:);



%% ========================================================================
% 8. ELIMINAR REPETICIONES EXACTAS
%
% Igual que Comment 4:
%
% solamente se utilizan las variables analiticas.
% ========================================================================

INS_base = ...
    INS(:,{ ...
    'FechaDT', ...
    'Latitud', ...
    'Longitud', ...
    'Salinidad'});


SAT_base = ...
    SAT(:,{ ...
    'FechaDT', ...
    'Latitud', ...
    'Longitud', ...
    'Salinidad'});


n_INS_original = ...
    height(INS_base);


n_SAT_original = ...
    height(SAT_base);


INS_base = ...
    unique( ...
    INS_base, ...
    'rows', ...
    'stable');


SAT_base = ...
    unique( ...
    SAT_base, ...
    'rows', ...
    'stable');


fprintf('CONTROL DE REPETICIONES EXACTAS\n');
fprintf('---------------------------------------------\n');

fprintf('In situ originales           : %d\n', ...
    n_INS_original);

fprintf('In situ eliminadas           : %d\n', ...
    n_INS_original-height(INS_base));

fprintf('In situ unicas               : %d\n', ...
    height(INS_base));

fprintf('Satelite eliminadas          : %d\n\n', ...
    n_SAT_original-height(SAT_base));



%% ========================================================================
% 9. RESTRINGIR IN SITU A 2011-2019
% ========================================================================

INS_base = ...
    INS_base( ...
    year(INS_base.FechaDT)>=2011 & ...
    year(INS_base.FechaDT)<=2019, ...
    :);


fprintf('Registros in situ dentro de 2011-2019: %d\n\n', ...
    height(INS_base));



%% ========================================================================
% 10. UNIDADES INDEPENDIENTES
%
% Unidad:
%
%       fecha + posicion
%
% Posicion redondeada a cuatro decimales.
%
% ESTA LOGICA ES LA MISMA DE COMMENT 4.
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
% 11. QC PRIMARIO INDEPENDIENTE
%
% WOA18 NO participa.
%
% SMOS NO participa.
%
% DeltaSSS NO participa.
% ========================================================================

PERFILES.QC_independiente = ...
    isfinite(PERFILES.SSS_InSitu) & ...
    isfinite(PERFILES.Latitud) & ...
    isfinite(PERFILES.Longitud) & ...
    PERFILES.Latitud>=-90 & ...
    PERFILES.Latitud<=90 & ...
    PERFILES.Longitud>=-180 & ...
    PERFILES.Longitud<=180 & ...
    PERFILES.SSS_InSitu>=SSS_min_fisica & ...
    PERFILES.SSS_InSitu<=SSS_max_fisica;


fprintf('QC INDEPENDIENTE\n');
fprintf('---------------------------------------------\n');

fprintf('Perfiles aceptados: %d / %d\n\n', ...
    sum(PERFILES.QC_independiente), ...
    height(PERFILES));



%% ========================================================================
% 12. COLOCALIZACION SMOS
%
% ESTA SECCION REPRODUCE COMMENT 4.
%
% Para cada perfil:
%
%   1. Se buscan fechas SMOS dentro de +/-3 dias.
%   2. Para cada fecha se calcula la distancia a todos los pixeles.
%   3. Se selecciona el pixel espacialmente mas cercano.
%   4. Se acepta si la distancia <=50 km.
%
% Cada observacion temporal aceptada es una collocation.
% ========================================================================

ProfileID = [];

Fecha_InSitu = NaT(0,1);

Fecha_Satelite = NaT(0,1);

SSS_InSitu = [];

SSS_Satelite = [];

Distancia_km = [];


fechas_satelite = ...
    unique(SAT_base.FechaDT);


fprintf('=============================================================\n');
fprintf(' COLOCALIZACION SMOS\n');
fprintf('=============================================================\n\n');


for i = 1:height(PERFILES)

    %
    % Solo perfiles que pasan QC independiente.
    %

    if ~PERFILES.QC_independiente(i)

        continue

    end


    diferencia_temporal = ...
        abs( ...
        days( ...
        fechas_satelite - ...
        PERFILES.Fecha(i)));


    fechas_validas = ...
        fechas_satelite( ...
        diferencia_temporal<=ventana_dias);


    for j = 1:numel(fechas_validas)

        idx_fecha = ...
            SAT_base.FechaDT==fechas_validas(j);


        S = ...
            SAT_base(idx_fecha,:);


        if isempty(S)

            continue

        end


        % ---------------------------------------------------------------
        % HAVERSINE DIRECTO
        % ---------------------------------------------------------------

        lat1 = ...
            deg2rad(PERFILES.Latitud(i));


        lon1 = ...
            deg2rad(PERFILES.Longitud(i));


        lat2 = ...
            deg2rad(S.Latitud);


        lon2 = ...
            deg2rad(S.Longitud);


        delta_lat = ...
            lat2-lat1;


        delta_lon = ...
            lon2-lon1;


        a = ...
            sin(delta_lat./2).^2 + ...
            cos(lat1).* ...
            cos(lat2).* ...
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


        if dist_min>radio_max_km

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


fprintf('Collocations encontradas: %d\n\n', ...
    height(COLLOCATIONS));


if isempty(COLLOCATIONS)

    error('No se encontraron collocations SMOS-in situ.');

end



%% ========================================================================
% 13. AGREGAR A NIVEL DE PERFIL
%
% Cada perfil independiente debe aportar UNA pareja final:
%
%       SSS in situ
%       promedio de las observaciones SMOS asociadas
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
% 14. RECUPERAR COORDENADAS DE LOS PERFILES
% ========================================================================

VALIDACION.Fecha = ...
    NaT(height(VALIDACION),1);


VALIDACION.Latitud = ...
    nan(height(VALIDACION),1);


VALIDACION.Longitud = ...
    nan(height(VALIDACION),1);


for i = 1:height(VALIDACION)

    pos = ...
        find( ...
        PERFILES.ProfileID==VALIDACION.ProfileID(i), ...
        1);


    VALIDACION.Fecha(i) = ...
        PERFILES.Fecha(pos);


    VALIDACION.Latitud(i) = ...
        PERFILES.Latitud(pos);


    VALIDACION.Longitud(i) = ...
        PERFILES.Longitud(pos);

end



%% ========================================================================
% 15. DEFINIR ERROR
% ========================================================================

VALIDACION.Error = ...
    VALIDACION.SSS_InSitu - ...
    VALIDACION.SSS_SMOS;


VALIDACION.AbsError = ...
    abs(VALIDACION.Error);



%% ========================================================================
% 16. COMPROBACION CRITICA CONTRA COMMENT 3/4
%
% EL ANALISIS SE DETIENE SI NO REPRODUCIMOS LA MUESTRA VALIDADA.
% ========================================================================

N_total = ...
    height(COLLOCATIONS);


n_total = ...
    height(VALIDACION);


fprintf('=============================================================\n');
fprintf(' CONSISTENCY CHECK BEFORE COASTAL ANALYSIS\n');
fprintf('=============================================================\n\n');


fprintf('N collocations obtenidas = %d\n', ...
    N_total);


fprintf('n perfiles obtenidos     = %d\n\n', ...
    n_total);


if N_total~=923 || n_total~=178

    error([ ...
        'STOP: no se reprodujo la muestra validada.' ...
        newline ...
        'Esperado: N=923, n=178.' ...
        newline ...
        'Obtenido: N=%d, n=%d.' ...
        newline ...
        'NO se calcularan estadisticas costeras.'], ...
        N_total, ...
        n_total);

end


fprintf('*** CONSISTENCY CHECK PASSED ***\n');

fprintf('N = 923 collocations\n');

fprintf('n = 178 independent profiles\n\n');



%% ========================================================================
% 17. ESTADISTICAS GLOBALES DE CONTROL
%
% Deben ser consistentes con Comment 4.
% ========================================================================

error_global = ...
    VALIDACION.Error;


Bias_global = ...
    mean(error_global,'omitnan');


MAE_global = ...
    mean(abs(error_global),'omitnan');


RMSE_global = ...
    sqrt( ...
    mean(error_global.^2,'omitnan'));


SD_global = ...
    std(error_global,'omitnan');


[r_global,p_global] = ...
    corr( ...
    VALIDACION.SSS_InSitu, ...
    VALIDACION.SSS_SMOS, ...
    'Rows','complete', ...
    'Type','Pearson');


P03_global = ...
    100 .* ...
    mean( ...
    abs(error_global)<=umbral_acuerdo);


fprintf('GLOBAL VALIDATION CONTROL\n');
fprintf('---------------------------------------------\n');

fprintf('Bias          = %.6f\n',Bias_global);

fprintf('MAE           = %.6f\n',MAE_global);

fprintf('RMSE          = %.6f\n',RMSE_global);

fprintf('SD error      = %.6f\n',SD_global);

fprintf('Pearson r     = %.6f\n',r_global);

fprintf('Pearson p     = %.8f\n',p_global);

fprintf('Dentro +/-0.3 = %.4f %%\n\n',P03_global);



%% ========================================================================
% 18. LEER NATURAL EARTH SHAPEFILE DIRECTAMENTE
%
% NO Mapping Toolbox.
%
% NO shaperead.
%
% NO readgeotable.
%
% Natural Earth coastline es un ESRI PolyLine shapefile.
% ========================================================================

fprintf('=============================================================\n');
fprintf(' READING NATURAL EARTH COASTLINE\n');
fprintf(' NO MAPPING TOOLBOX REQUIRED\n');
fprintf('=============================================================\n\n');


fid = ...
    fopen( ...
    archivo_costa, ...
    'r', ...
    'ieee-be');


if fid==-1

    error('No se pudo abrir el shapefile de Natural Earth.');

end


header = ...
    fread( ...
    fid, ...
    100, ...
    'uint8=>uint8');


if numel(header)~=100

    fclose(fid);

    error('Shapefile incompleto o invalido.');

end


coast_lon = [];

coast_lat = [];


n_records = 0;

n_polyline_records = 0;


% ------------------------------------------------------------------------
% Ventana espacial ampliada alrededor del Golfo de California.
% ------------------------------------------------------------------------

LAT_MIN = 20;

LAT_MAX = 34;

LON_MIN = -117;

LON_MAX = -104;



while ~feof(fid)

    rec_num = ...
        fread( ...
        fid, ...
        1, ...
        'int32', ...
        'ieee-be');


    if isempty(rec_num)

        break

    end


    content_length_words = ...
        fread( ...
        fid, ...
        1, ...
        'int32', ...
        'ieee-be');


    if isempty(content_length_words)

        break

    end


    content_bytes = ...
        double(content_length_words)*2;


    record_start = ...
        ftell(fid);


    n_records = ...
        n_records+1;


    shape_type = ...
        fread( ...
        fid, ...
        1, ...
        'int32', ...
        'ieee-le');


    if isempty(shape_type)

        break

    end


    if shape_type==0

        fseek( ...
            fid, ...
            record_start+content_bytes, ...
            'bof');

        continue

    end


    % PolyLine, PolyLineZ o PolyLineM.

    if ~ismember(shape_type,[3 13 23])

        fseek( ...
            fid, ...
            record_start+content_bytes, ...
            'bof');

        continue

    end


    n_polyline_records = ...
        n_polyline_records+1;


    bbox = ...
        fread( ...
        fid, ...
        4, ...
        'double', ...
        'ieee-le');


    if numel(bbox)<4

        break

    end


    xmin = bbox(1);

    ymin = bbox(2);

    xmax = bbox(3);

    ymax = bbox(4);


    intersects_Gulf = ~( ...
        xmax<LON_MIN || ...
        xmin>LON_MAX || ...
        ymax<LAT_MIN || ...
        ymin>LAT_MAX);


    if ~intersects_Gulf

        fseek( ...
            fid, ...
            record_start+content_bytes, ...
            'bof');

        continue

    end


    numParts = ...
        fread( ...
        fid, ...
        1, ...
        'int32', ...
        'ieee-le');


    numPoints = ...
        fread( ...
        fid, ...
        1, ...
        'int32', ...
        'ieee-le');


    if isempty(numParts) || isempty(numPoints)

        break

    end


    % Leer indices de las partes para avanzar correctamente.

    fread( ...
        fid, ...
        double(numParts), ...
        'int32', ...
        'ieee-le');


    % Coordenadas X,Y.

    pts = ...
        fread( ...
        fid, ...
        [2 double(numPoints)], ...
        'double', ...
        'ieee-le');


    if size(pts,2)~=double(numPoints)

        fclose(fid);

        error('Registro incompleto en shapefile.');

    end


    lon_tmp = ...
        pts(1,:)';


    lat_tmp = ...
        pts(2,:)';


    keep = ...
        isfinite(lat_tmp) & ...
        isfinite(lon_tmp) & ...
        lat_tmp>=LAT_MIN & ...
        lat_tmp<=LAT_MAX & ...
        lon_tmp>=LON_MIN & ...
        lon_tmp<=LON_MAX;


    if any(keep)

        coast_lon = [ ...
            coast_lon; ...
            lon_tmp(keep)];


        coast_lat = [ ...
            coast_lat; ...
            lat_tmp(keep)];

    end


    fseek( ...
        fid, ...
        record_start+content_bytes, ...
        'bof');

end


fclose(fid);


fprintf('Shapefile records read       = %d\n', ...
    n_records);

fprintf('Polyline records encountered = %d\n', ...
    n_polyline_records);

fprintf('Coastline vertices retained  = %d\n\n', ...
    numel(coast_lon));


if isempty(coast_lon)

    error('No se recuperaron vertices de costa.');

end


fprintf('Coastline coordinate audit\n');
fprintf('---------------------------------------------\n');

fprintf('Latitude : %.4f to %.4f\n', ...
    min(coast_lat), ...
    max(coast_lat));

fprintf('Longitude: %.4f to %.4f\n\n', ...
    min(coast_lon), ...
    max(coast_lon));



%% ========================================================================
% 19. CALCULAR DISTANCIA DE CADA PERFIL A COSTA
%
% Distancia geodesica minima mediante Haversine.
%
% Se utiliza la posicion del perfil independiente.
% ========================================================================

fprintf('=============================================================\n');
fprintf(' DISTANCE TO COAST\n');
fprintf('=============================================================\n\n');


coast_lat_rad = ...
    deg2rad(coast_lat);


coast_lon_rad = ...
    deg2rad(coast_lon);


VALIDACION.Distance_coast_km = ...
    nan(height(VALIDACION),1);



for i = 1:height(VALIDACION)

    lat1 = ...
        deg2rad( ...
        VALIDACION.Latitud(i));


    lon1 = ...
        deg2rad( ...
        VALIDACION.Longitud(i));


    delta_lat = ...
        coast_lat_rad-lat1;


    delta_lon = ...
        coast_lon_rad-lon1;


    a = ...
        sin(delta_lat./2).^2 + ...
        cos(lat1).* ...
        cos(coast_lat_rad).* ...
        sin(delta_lon./2).^2;


    a = ...
        min(max(a,0),1);


    distancia = ...
        2 .* ...
        R_tierra .* ...
        atan2( ...
        sqrt(a), ...
        sqrt(1-a));


    VALIDACION.Distance_coast_km(i) = ...
        min(distancia);

end



fprintf('DISTANCE DISTRIBUTION\n');
fprintf('---------------------------------------------\n');

fprintf('Minimum = %.3f km\n', ...
    min(VALIDACION.Distance_coast_km));

fprintf('Median  = %.3f km\n', ...
    median(VALIDACION.Distance_coast_km));

fprintf('Mean    = %.3f km\n', ...
    mean(VALIDACION.Distance_coast_km));

fprintf('Maximum = %.3f km\n\n', ...
    max(VALIDACION.Distance_coast_km));



%% ========================================================================
% 20. CLASIFICACION COASTAL / OFFSHORE
% ========================================================================

VALIDACION.Region = ...
    strings(height(VALIDACION),1);


idx_costero = ...
    VALIDACION.Distance_coast_km<=umbral_costero;


idx_offshore = ...
    VALIDACION.Distance_coast_km>umbral_costero;


VALIDACION.Region(idx_costero) = ...
    "Coastal";


VALIDACION.Region(idx_offshore) = ...
    "Offshore";


fprintf('COASTAL/OFFSHORE CLASSIFICATION\n');
fprintf('---------------------------------------------\n');

fprintf('Coastal <=50 km = %d profiles\n', ...
    sum(idx_costero));

fprintf('Offshore >50 km = %d profiles\n\n', ...
    sum(idx_offshore));


if sum(idx_costero)<3 || sum(idx_offshore)<3

    error([ ...
        'Una de las categorias tiene menos de tres perfiles. ' ...
        'No se puede realizar una comparacion robusta.']);

end



%% ========================================================================
% 21. PREPARAR TABLA COASTAL / OFFSHORE
% ========================================================================

Region = [ ...
    "Coastal <=50 km"; ...
    "Offshore >50 km"];


n_profiles = nan(2,1);

N_collocations = nan(2,1);

Bias = nan(2,1);

Bias_CI_low = nan(2,1);

Bias_CI_high = nan(2,1);

MAE = nan(2,1);

MAE_CI_low = nan(2,1);

MAE_CI_high = nan(2,1);

RMSE = nan(2,1);

RMSE_CI_low = nan(2,1);

RMSE_CI_high = nan(2,1);

SD_error = nan(2,1);

Pearson_r = nan(2,1);

Pearson_p = nan(2,1);

Pearson_r_CI_low = nan(2,1);

Pearson_r_CI_high = nan(2,1);

Pct_within_03 = nan(2,1);

Pct03_CI_low = nan(2,1);

Pct03_CI_high = nan(2,1);



%% ========================================================================
% 22. ANALISIS COASTAL
% ========================================================================

for grupo = 1:2

    if grupo==1

        idx = idx_costero;

    else

        idx = idx_offshore;

    end


    x = ...
        VALIDACION.SSS_InSitu(idx);


    y = ...
        VALIDACION.SSS_SMOS(idx);


    e = ...
        x-y;


    nk = ...
        numel(e);


    n_profiles(grupo) = ...
        nk;


    N_collocations(grupo) = ...
        sum( ...
        VALIDACION.N_collocations(idx));


    Bias(grupo) = ...
        mean(e,'omitnan');


    MAE(grupo) = ...
        mean(abs(e),'omitnan');


    RMSE(grupo) = ...
        sqrt( ...
        mean(e.^2,'omitnan'));


    SD_error(grupo) = ...
        std(e,'omitnan');


    [Pearson_r(grupo),Pearson_p(grupo)] = ...
        corr( ...
        x, ...
        y, ...
        'Rows','complete', ...
        'Type','Pearson');


    Pct_within_03(grupo) = ...
        100 .* ...
        mean( ...
        abs(e)<=umbral_acuerdo);



    %% --------------------------------------------------------------------
    % BOOTSTRAP A NIVEL DE PERFIL
    % ---------------------------------------------------------------------

    boot_Bias = ...
        nan(n_bootstrap,1);


    boot_MAE = ...
        nan(n_bootstrap,1);


    boot_RMSE = ...
        nan(n_bootstrap,1);


    boot_r = ...
        nan(n_bootstrap,1);


    boot_P03 = ...
        nan(n_bootstrap,1);



    for b = 1:n_bootstrap

        posiciones = ...
            randi( ...
            nk, ...
            nk, ...
            1);


        xb = ...
            x(posiciones);


        yb = ...
            y(posiciones);


        eb = ...
            xb-yb;


        boot_Bias(b) = ...
            mean(eb,'omitnan');


        boot_MAE(b) = ...
            mean(abs(eb),'omitnan');


        boot_RMSE(b) = ...
            sqrt( ...
            mean(eb.^2,'omitnan'));


        boot_P03(b) = ...
            100 .* ...
            mean( ...
            abs(eb)<=umbral_acuerdo);


        if std(xb)>0 && std(yb)>0

            boot_r(b) = ...
                corr( ...
                xb, ...
                yb, ...
                'Rows','complete', ...
                'Type','Pearson');

        end

    end



    %% --------------------------------------------------------------------
    % IC95% PERCENTIL
    % ---------------------------------------------------------------------

    Bias_CI_low(grupo) = ...
        prctile(boot_Bias,2.5);


    Bias_CI_high(grupo) = ...
        prctile(boot_Bias,97.5);


    MAE_CI_low(grupo) = ...
        prctile(boot_MAE,2.5);


    MAE_CI_high(grupo) = ...
        prctile(boot_MAE,97.5);


    RMSE_CI_low(grupo) = ...
        prctile(boot_RMSE,2.5);


    RMSE_CI_high(grupo) = ...
        prctile(boot_RMSE,97.5);


    boot_r_valido = ...
        boot_r(isfinite(boot_r));


    Pearson_r_CI_low(grupo) = ...
        prctile( ...
        boot_r_valido, ...
        2.5);


    Pearson_r_CI_high(grupo) = ...
        prctile( ...
        boot_r_valido, ...
        97.5);


    Pct03_CI_low(grupo) = ...
        prctile( ...
        boot_P03, ...
        2.5);


    Pct03_CI_high(grupo) = ...
        prctile( ...
        boot_P03, ...
        97.5);

end



COASTAL_OFFSHORE = table( ...
    Region, ...
    n_profiles, ...
    N_collocations, ...
    Bias, ...
    Bias_CI_low, ...
    Bias_CI_high, ...
    MAE, ...
    MAE_CI_low, ...
    MAE_CI_high, ...
    RMSE, ...
    RMSE_CI_low, ...
    RMSE_CI_high, ...
    SD_error, ...
    Pearson_r, ...
    Pearson_p, ...
    Pearson_r_CI_low, ...
    Pearson_r_CI_high, ...
    Pct_within_03, ...
    Pct03_CI_low, ...
    Pct03_CI_high);


fprintf('=============================================================\n');
fprintf(' COASTAL vs OFFSHORE\n');
fprintf('=============================================================\n\n');


disp(COASTAL_OFFSHORE);



%% ========================================================================
% 23. BOOTSTRAP DE LA DIFERENCIA COASTAL - OFFSHORE
%
% Esto responde directamente:
%
% ¿Los errores son realmente mayores cerca de la costa?
%
% Si IC95% de Delta MAE o Delta RMSE NO incluye cero:
%
% existe evidencia bootstrap de diferencia.
% ========================================================================

eC = ...
    VALIDACION.Error(idx_costero);


eO = ...
    VALIDACION.Error(idx_offshore);


nC = ...
    numel(eC);


nO = ...
    numel(eO);


boot_delta_Bias = ...
    nan(n_bootstrap,1);


boot_delta_MAE = ...
    nan(n_bootstrap,1);


boot_delta_RMSE = ...
    nan(n_bootstrap,1);


boot_delta_P03 = ...
    nan(n_bootstrap,1);



for b = 1:n_bootstrap

    posC = ...
        randi( ...
        nC, ...
        nC, ...
        1);


    posO = ...
        randi( ...
        nO, ...
        nO, ...
        1);


    ec = ...
        eC(posC);


    eo = ...
        eO(posO);


    boot_delta_Bias(b) = ...
        mean(ec)- ...
        mean(eo);


    boot_delta_MAE(b) = ...
        mean(abs(ec))- ...
        mean(abs(eo));


    boot_delta_RMSE(b) = ...
        sqrt(mean(ec.^2))- ...
        sqrt(mean(eo.^2));


    boot_delta_P03(b) = ...
        100*mean(abs(ec)<=umbral_acuerdo) - ...
        100*mean(abs(eo)<=umbral_acuerdo);

end



Delta_Bias = ...
    mean(eC)-mean(eO);


Delta_MAE = ...
    mean(abs(eC))- ...
    mean(abs(eO));


Delta_RMSE = ...
    sqrt(mean(eC.^2))- ...
    sqrt(mean(eO.^2));


Delta_P03 = ...
    100*mean(abs(eC)<=umbral_acuerdo) - ...
    100*mean(abs(eO)<=umbral_acuerdo);



Metric = [ ...
    "Bias"; ...
    "MAE"; ...
    "RMSE"; ...
    "Pct_within_03"];


Difference_Coastal_minus_Offshore = [ ...
    Delta_Bias; ...
    Delta_MAE; ...
    Delta_RMSE; ...
    Delta_P03];


CI_low = [ ...
    prctile(boot_delta_Bias,2.5); ...
    prctile(boot_delta_MAE,2.5); ...
    prctile(boot_delta_RMSE,2.5); ...
    prctile(boot_delta_P03,2.5)];


CI_high = [ ...
    prctile(boot_delta_Bias,97.5); ...
    prctile(boot_delta_MAE,97.5); ...
    prctile(boot_delta_RMSE,97.5); ...
    prctile(boot_delta_P03,97.5)];


BOOTSTRAP_DIFFERENCE = table( ...
    Metric, ...
    Difference_Coastal_minus_Offshore, ...
    CI_low, ...
    CI_high);


fprintf('\n');
fprintf('=============================================================\n');
fprintf(' BOOTSTRAP DIFFERENCE: COASTAL - OFFSHORE\n');
fprintf('=============================================================\n\n');


disp(BOOTSTRAP_DIFFERENCE);



%% ========================================================================
% 24. SENSITIVITY ANALYSIS
%
% Se excluyen progresivamente observaciones cercanas a costa.
%
% Threshold = 0:
%       se conserva toda la muestra.
%
% Threshold = 25:
%       solamente distancia >25 km.
%
% etc.
% ========================================================================

Threshold_km = ...
    umbrales_sensibilidad(:);


ns = ...
    numel(Threshold_km);


Sens_n_profiles = ...
    nan(ns,1);


Sens_N_collocations = ...
    nan(ns,1);


Sens_Bias = ...
    nan(ns,1);


Sens_Bias_CI_low = ...
    nan(ns,1);


Sens_Bias_CI_high = ...
    nan(ns,1);


Sens_MAE = ...
    nan(ns,1);


Sens_MAE_CI_low = ...
    nan(ns,1);


Sens_MAE_CI_high = ...
    nan(ns,1);


Sens_RMSE = ...
    nan(ns,1);


Sens_RMSE_CI_low = ...
    nan(ns,1);


Sens_RMSE_CI_high = ...
    nan(ns,1);


Sens_SD = ...
    nan(ns,1);


Sens_r = ...
    nan(ns,1);


Sens_p = ...
    nan(ns,1);


Sens_P03 = ...
    nan(ns,1);


Sens_P03_CI_low = ...
    nan(ns,1);


Sens_P03_CI_high = ...
    nan(ns,1);



for q = 1:ns

    threshold = ...
        Threshold_km(q);


    if threshold==0

        idx = ...
            true(height(VALIDACION),1);

    else

        idx = ...
            VALIDACION.Distance_coast_km>threshold;

    end


    x = ...
        VALIDACION.SSS_InSitu(idx);


    y = ...
        VALIDACION.SSS_SMOS(idx);


    e = ...
        x-y;


    nq = ...
        numel(e);


    Sens_n_profiles(q) = ...
        nq;


    Sens_N_collocations(q) = ...
        sum( ...
        VALIDACION.N_collocations(idx));


    Sens_Bias(q) = ...
        mean(e,'omitnan');


    Sens_MAE(q) = ...
        mean(abs(e),'omitnan');


    Sens_RMSE(q) = ...
        sqrt( ...
        mean(e.^2,'omitnan'));


    Sens_SD(q) = ...
        std(e,'omitnan');


    if nq>=3 && std(x)>0 && std(y)>0

        [Sens_r(q),Sens_p(q)] = ...
            corr( ...
            x, ...
            y, ...
            'Rows','complete', ...
            'Type','Pearson');

    end


    Sens_P03(q) = ...
        100 .* ...
        mean( ...
        abs(e)<=umbral_acuerdo);



    % --------------------------------------------------------------------
    % Bootstrap
    % ---------------------------------------------------------------------

    bootBias = ...
        nan(n_bootstrap,1);


    bootMAE = ...
        nan(n_bootstrap,1);


    bootRMSE = ...
        nan(n_bootstrap,1);


    bootP03 = ...
        nan(n_bootstrap,1);



    for b = 1:n_bootstrap

        posiciones = ...
            randi( ...
            nq, ...
            nq, ...
            1);


        eb = ...
            e(posiciones);


        bootBias(b) = ...
            mean(eb,'omitnan');


        bootMAE(b) = ...
            mean(abs(eb),'omitnan');


        bootRMSE(b) = ...
            sqrt( ...
            mean(eb.^2,'omitnan'));


        bootP03(b) = ...
            100 .* ...
            mean( ...
            abs(eb)<=umbral_acuerdo);

    end


    Sens_Bias_CI_low(q) = ...
        prctile(bootBias,2.5);


    Sens_Bias_CI_high(q) = ...
        prctile(bootBias,97.5);


    Sens_MAE_CI_low(q) = ...
        prctile(bootMAE,2.5);


    Sens_MAE_CI_high(q) = ...
        prctile(bootMAE,97.5);


    Sens_RMSE_CI_low(q) = ...
        prctile(bootRMSE,2.5);


    Sens_RMSE_CI_high(q) = ...
        prctile(bootRMSE,97.5);


    Sens_P03_CI_low(q) = ...
        prctile(bootP03,2.5);


    Sens_P03_CI_high(q) = ...
        prctile(bootP03,97.5);

end



SENSITIVITY = table( ...
    Threshold_km, ...
    Sens_n_profiles, ...
    Sens_N_collocations, ...
    Sens_Bias, ...
    Sens_Bias_CI_low, ...
    Sens_Bias_CI_high, ...
    Sens_MAE, ...
    Sens_MAE_CI_low, ...
    Sens_MAE_CI_high, ...
    Sens_RMSE, ...
    Sens_RMSE_CI_low, ...
    Sens_RMSE_CI_high, ...
    Sens_SD, ...
    Sens_r, ...
    Sens_p, ...
    Sens_P03, ...
    Sens_P03_CI_low, ...
    Sens_P03_CI_high, ...
    'VariableNames',{ ...
    'Minimum_distance_from_coast_km', ...
    'n_profiles', ...
    'N_collocations', ...
    'Bias', ...
    'Bias_CI_low', ...
    'Bias_CI_high', ...
    'MAE', ...
    'MAE_CI_low', ...
    'MAE_CI_high', ...
    'RMSE', ...
    'RMSE_CI_low', ...
    'RMSE_CI_high', ...
    'SD_error', ...
    'Pearson_r', ...
    'Pearson_p', ...
    'Pct_within_03', ...
    'Pct03_CI_low', ...
    'Pct03_CI_high'});


fprintf('\n');
fprintf('=============================================================\n');
fprintf(' COASTAL-EXCLUSION SENSITIVITY\n');
fprintf('=============================================================\n\n');


disp(SENSITIVITY);



%% ========================================================================
% 25. RELACION CONTINUA:
%
% |ERROR| vs DISTANCIA A COSTA
%
% Se calcula:
%
%       Pearson
%       Spearman
%       regresion lineal
%       pendiente
%       intercepto
%       R2
%
% fitlm NO se utiliza.
% ========================================================================

D = ...
    VALIDACION.Distance_coast_km;


AE = ...
    VALIDACION.AbsError;


SE = ...
    VALIDACION.Error;



%% ------------------------------------------------------------------------
% 25A. PEARSON |ERROR| vs DISTANCE
% -------------------------------------------------------------------------

[r_abs_pearson,p_abs_pearson] = ...
    corr( ...
    D, ...
    AE, ...
    'Rows','complete', ...
    'Type','Pearson');



%% ------------------------------------------------------------------------
% 25B. SPEARMAN |ERROR| vs DISTANCE
% -------------------------------------------------------------------------

[rho_abs,p_abs_spearman] = ...
    corr( ...
    D, ...
    AE, ...
    'Rows','complete', ...
    'Type','Spearman');



%% ------------------------------------------------------------------------
% 25C. REGRESION LINEAL |ERROR| vs DISTANCE
%
% y = beta0 + beta1*x
% -------------------------------------------------------------------------

X = [ ...
    ones(numel(D),1), ...
    D];


beta_abs = ...
    X\AE;


pred_abs = ...
    X*beta_abs;


res_abs = ...
    AE-pred_abs;


SSE_abs = ...
    sum(res_abs.^2);


SST_abs = ...
    sum( ...
    (AE-mean(AE)).^2);


R2_abs = ...
    1 - ...
    SSE_abs/SST_abs;


nreg = ...
    numel(AE);


pnum = ...
    size(X,2);


MSE_abs = ...
    SSE_abs/(nreg-pnum);


Cov_beta_abs = ...
    MSE_abs .* ...
    inv(X'*X);


SE_beta_abs = ...
    sqrt( ...
    diag(Cov_beta_abs));


t_slope_abs = ...
    beta_abs(2)/ ...
    SE_beta_abs(2);


df_abs = ...
    nreg-pnum;


p_slope_abs = ...
    betainc( ...
    df_abs/(df_abs+t_slope_abs^2), ...
    df_abs/2, ...
    0.5);



%% ========================================================================
% 26. RELACION CONTINUA:
%
% ERROR FIRMADO vs DISTANCIA A COSTA
% ========================================================================

[r_signed_pearson,p_signed_pearson] = ...
    corr( ...
    D, ...
    SE, ...
    'Rows','complete', ...
    'Type','Pearson');


[rho_signed,p_signed_spearman] = ...
    corr( ...
    D, ...
    SE, ...
    'Rows','complete', ...
    'Type','Spearman');



X2 = [ ...
    ones(numel(D),1), ...
    D];


beta_signed = ...
    X2\SE;


pred_signed = ...
    X2*beta_signed;


res_signed = ...
    SE-pred_signed;


SSE_signed = ...
    sum(res_signed.^2);


SST_signed = ...
    sum( ...
    (SE-mean(SE)).^2);


R2_signed = ...
    1 - ...
    SSE_signed/SST_signed;


MSE_signed = ...
    SSE_signed/(nreg-pnum);


Cov_beta_signed = ...
    MSE_signed .* ...
    inv(X2'*X2);


SE_beta_signed = ...
    sqrt( ...
    diag(Cov_beta_signed));


t_slope_signed = ...
    beta_signed(2)/ ...
    SE_beta_signed(2);


df_signed = ...
    nreg-pnum;


p_slope_signed = ...
    betainc( ...
    df_signed/( ...
    df_signed+t_slope_signed^2), ...
    df_signed/2, ...
    0.5);



%% ========================================================================
% 27. TABLA DE RELACIONES CONTINUAS
% ========================================================================

Analysis = [ ...
    "Absolute error vs distance - Pearson"; ...
    "Absolute error vs distance - Spearman"; ...
    "Absolute error vs distance - linear slope"; ...
    "Signed error vs distance - Pearson"; ...
    "Signed error vs distance - Spearman"; ...
    "Signed error vs distance - linear slope"];


Estimate = [ ...
    r_abs_pearson; ...
    rho_abs; ...
    beta_abs(2); ...
    r_signed_pearson; ...
    rho_signed; ...
    beta_signed(2)];


P_value = [ ...
    p_abs_pearson; ...
    p_abs_spearman; ...
    p_slope_abs; ...
    p_signed_pearson; ...
    p_signed_spearman; ...
    p_slope_signed];


R_squared = [ ...
    NaN; ...
    NaN; ...
    R2_abs; ...
    NaN; ...
    NaN; ...
    R2_signed];


CONTINUOUS = table( ...
    Analysis, ...
    Estimate, ...
    P_value, ...
    R_squared);


fprintf('\n');
fprintf('=============================================================\n');
fprintf(' CONTINUOUS DISTANCE-TO-COAST ANALYSIS\n');
fprintf('=============================================================\n\n');


disp(CONTINUOUS);


fprintf('\nABSOLUTE ERROR vs DISTANCE\n');
fprintf('---------------------------------------------\n');

fprintf('Pearson r      = %.6f\n', ...
    r_abs_pearson);

fprintf('Pearson p      = %.10g\n', ...
    p_abs_pearson);

fprintf('Spearman rho   = %.6f\n', ...
    rho_abs);

fprintf('Spearman p     = %.10g\n', ...
    p_abs_spearman);

fprintf('Linear slope   = %.8f salinity units/km\n', ...
    beta_abs(2));

fprintf('Slope p        = %.10g\n', ...
    p_slope_abs);

fprintf('R2             = %.6f\n\n', ...
    R2_abs);


fprintf('SIGNED ERROR vs DISTANCE\n');
fprintf('---------------------------------------------\n');

fprintf('Pearson r      = %.6f\n', ...
    r_signed_pearson);

fprintf('Pearson p      = %.10g\n', ...
    p_signed_pearson);

fprintf('Spearman rho   = %.6f\n', ...
    rho_signed);

fprintf('Spearman p     = %.10g\n', ...
    p_signed_spearman);

fprintf('Linear slope   = %.8f salinity units/km\n', ...
    beta_signed(2));

fprintf('Slope p        = %.10g\n', ...
    p_slope_signed);

fprintf('R2             = %.6f\n\n', ...
    R2_signed);



%% ========================================================================
% 28. EXPORTAR TABLAS
% ========================================================================

writetable( ...
    VALIDACION, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C6_01_independent_profiles_distance_coast.csv'));


writetable( ...
    COASTAL_OFFSHORE, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C6_02_coastal_offshore_statistics.csv'));


writetable( ...
    BOOTSTRAP_DIFFERENCE, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C6_03_coastal_offshore_bootstrap_difference.csv'));


writetable( ...
    SENSITIVITY, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C6_04_coastal_exclusion_sensitivity.csv'));


writetable( ...
    CONTINUOUS, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C6_05_continuous_distance_models.csv'));


writetable( ...
    COLLOCATIONS, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C6_06_collocations.csv'));



%% ========================================================================
% 29. FIGURA 1
%
% DISTRIBUCION ESPACIAL DE LOS 178 PERFILES
% ========================================================================

fig1 = figure( ...
    'Color','w', ...
    'Position',[100 100 900 700]);


plot( ...
    coast_lon, ...
    coast_lat, ...
    'k.', ...
    'MarkerSize',2);


hold on;


scatter( ...
    VALIDACION.Longitud, ...
    VALIDACION.Latitud, ...
    55, ...
    VALIDACION.Distance_coast_km, ...
    'filled');


xlabel('Longitude (^o)');

ylabel('Latitude (^oN)');


title( ...
    'Independent validation profiles and distance to coast');


cb = colorbar;

cb.Label.String = ...
    'Distance to coast (km)';


xlim([-116 -105]);

ylim([22 32]);


grid on;

box on;


exportgraphics( ...
    fig1, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C6_Fig1_profiles_distance_coast.png'), ...
    'Resolution',300);



%% ========================================================================
% 30. FIGURA 2
%
% ERROR FIRMADO vs DISTANCIA
% ========================================================================

fig2 = figure( ...
    'Color','w', ...
    'Position',[100 100 850 650]);


scatter( ...
    D, ...
    SE, ...
    45, ...
    'filled');


hold on;


xx = ...
    linspace( ...
    min(D), ...
    max(D), ...
    200)';


yy = ...
    beta_signed(1) + ...
    beta_signed(2).*xx;


plot( ...
    xx, ...
    yy, ...
    'LineWidth',2);


yline(0,'--');


xline( ...
    umbral_costero, ...
    '--', ...
    '50 km');


xlabel('Distance to coast (km)');

ylabel('SSS_{in situ} - SSS_{SMOS-BEC}');


title(sprintf( ...
    'Signed error vs distance to coast: slope = %.4g, R^2 = %.3f', ...
    beta_signed(2), ...
    R2_signed));


grid on;

box on;


exportgraphics( ...
    fig2, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C6_Fig2_signed_error_vs_distance.png'), ...
    'Resolution',300);



%% ========================================================================
% 31. FIGURA 3
%
% ERROR ABSOLUTO vs DISTANCIA
% ========================================================================

fig3 = figure( ...
    'Color','w', ...
    'Position',[100 100 850 650]);


scatter( ...
    D, ...
    AE, ...
    45, ...
    'filled');


hold on;


yy_abs = ...
    beta_abs(1) + ...
    beta_abs(2).*xx;


plot( ...
    xx, ...
    yy_abs, ...
    'LineWidth',2);


xline( ...
    umbral_costero, ...
    '--', ...
    '50 km');


xlabel('Distance to coast (km)');

ylabel('|SSS_{in situ} - SSS_{SMOS-BEC}|');


title(sprintf( ...
    'Absolute error vs distance to coast: slope = %.4g, R^2 = %.3f', ...
    beta_abs(2), ...
    R2_abs));


grid on;

box on;


exportgraphics( ...
    fig3, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C6_Fig3_absolute_error_vs_distance.png'), ...
    'Resolution',300);



%% ========================================================================
% 32. FIGURA 4
%
% SENSIBILIDAD RMSE
% ========================================================================

fig4 = figure( ...
    'Color','w', ...
    'Position',[100 100 850 650]);


errorbar( ...
    SENSITIVITY.Minimum_distance_from_coast_km, ...
    SENSITIVITY.RMSE, ...
    SENSITIVITY.RMSE - ...
        SENSITIVITY.RMSE_CI_low, ...
    SENSITIVITY.RMSE_CI_high - ...
        SENSITIVITY.RMSE, ...
    'o-', ...
    'LineWidth',1.5, ...
    'MarkerSize',7);


xlabel('Minimum distance from coast retained (km)');

ylabel('RMSE');


title('Sensitivity of RMSE to progressive coastal exclusion');


grid on;

box on;


exportgraphics( ...
    fig4, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C6_Fig4_sensitivity_RMSE.png'), ...
    'Resolution',300);



%% ========================================================================
% 33. FIGURA 5
%
% COASTAL vs OFFSHORE RMSE
% ========================================================================

fig5 = figure( ...
    'Color','w', ...
    'Position',[100 100 750 650]);


Y = ...
    COASTAL_OFFSHORE.RMSE;


err_low = ...
    Y - ...
    COASTAL_OFFSHORE.RMSE_CI_low;


err_high = ...
    COASTAL_OFFSHORE.RMSE_CI_high - ...
    Y;


bar( ...
    [1 2], ...
    Y);


hold on;


errorbar( ...
    [1 2], ...
    Y, ...
    err_low, ...
    err_high, ...
    'k.', ...
    'LineWidth',1.5);


set( ...
    gca, ...
    'XTick',[1 2], ...
    'XTickLabel',{ ...
    'Coastal <=50 km', ...
    'Offshore >50 km'});


ylabel('RMSE');


title('Coastal and offshore SMOS-BEC validation');


grid on;

box on;


exportgraphics( ...
    fig5, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C6_Fig5_coastal_offshore_RMSE.png'), ...
    'Resolution',300);



%% ========================================================================
% 34. GUARDAR MAT
% ========================================================================

save( ...
    fullfile( ...
    carpeta_salida, ...
    'R1C6_complete_analysis.mat'));



%% ========================================================================
% 35. RESUMEN FINAL PARA COPIAR A CHATGPT
% ========================================================================

fprintf('\n');
fprintf('\n');
fprintf('=============================================================\n');
fprintf(' REVIEWER 1 COMMENT 6 - FINAL AUDIT\n');
fprintf('=============================================================\n\n');


fprintf('VALIDATION SAMPLE\n');
fprintf('---------------------------------------------\n');

fprintf('Independent profiles       = %d\n', ...
    n_total);

fprintf('Satellite collocations     = %d\n', ...
    N_total);

fprintf('Error definition           = in situ - SMOS\n');

fprintf('+/-0.3 used as filter?     = NO\n');

fprintf('WOA18 used?                = NO\n\n');



fprintf('GLOBAL CONTROL\n');
fprintf('---------------------------------------------\n');

fprintf('Bias           = %+.6f\n',Bias_global);

fprintf('MAE            = %.6f\n',MAE_global);

fprintf('RMSE           = %.6f\n',RMSE_global);

fprintf('SD error       = %.6f\n',SD_global);

fprintf('Pearson r      = %.6f\n',r_global);

fprintf('Pearson p      = %.10g\n',p_global);

fprintf('Within +/-0.3  = %.4f %%\n\n',P03_global);



fprintf('DISTANCE TO COAST\n');
fprintf('---------------------------------------------\n');

fprintf('Coastline = Natural Earth 1:10m\n');

fprintf('Minimum = %.3f km\n', ...
    min(VALIDACION.Distance_coast_km));

fprintf('Median  = %.3f km\n', ...
    median(VALIDACION.Distance_coast_km));

fprintf('Mean    = %.3f km\n', ...
    mean(VALIDACION.Distance_coast_km));

fprintf('Maximum = %.3f km\n\n', ...
    max(VALIDACION.Distance_coast_km));



fprintf('COASTAL <=50 km\n');
fprintf('---------------------------------------------\n');

fprintf('n profiles     = %d\n', ...
    n_profiles(1));

fprintf('N collocations = %d\n', ...
    N_collocations(1));

fprintf('Bias            = %+.6f [%.6f, %.6f]\n', ...
    Bias(1), ...
    Bias_CI_low(1), ...
    Bias_CI_high(1));

fprintf('MAE             = %.6f [%.6f, %.6f]\n', ...
    MAE(1), ...
    MAE_CI_low(1), ...
    MAE_CI_high(1));

fprintf('RMSE            = %.6f [%.6f, %.6f]\n', ...
    RMSE(1), ...
    RMSE_CI_low(1), ...
    RMSE_CI_high(1));

fprintf('SD error        = %.6f\n', ...
    SD_error(1));

fprintf('Pearson r       = %.6f [%.6f, %.6f]\n', ...
    Pearson_r(1), ...
    Pearson_r_CI_low(1), ...
    Pearson_r_CI_high(1));

fprintf('Pearson p       = %.10g\n', ...
    Pearson_p(1));

fprintf('Within +/-0.3   = %.3f %% [%.3f, %.3f]\n\n', ...
    Pct_within_03(1), ...
    Pct03_CI_low(1), ...
    Pct03_CI_high(1));



fprintf('OFFSHORE >50 km\n');
fprintf('---------------------------------------------\n');

fprintf('n profiles     = %d\n', ...
    n_profiles(2));

fprintf('N collocations = %d\n', ...
    N_collocations(2));

fprintf('Bias            = %+.6f [%.6f, %.6f]\n', ...
    Bias(2), ...
    Bias_CI_low(2), ...
    Bias_CI_high(2));

fprintf('MAE             = %.6f [%.6f, %.6f]\n', ...
    MAE(2), ...
    MAE_CI_low(2), ...
    MAE_CI_high(2));

fprintf('RMSE            = %.6f [%.6f, %.6f]\n', ...
    RMSE(2), ...
    RMSE_CI_low(2), ...
    RMSE_CI_high(2));

fprintf('SD error        = %.6f\n', ...
    SD_error(2));

fprintf('Pearson r       = %.6f [%.6f, %.6f]\n', ...
    Pearson_r(2), ...
    Pearson_r_CI_low(2), ...
    Pearson_r_CI_high(2));

fprintf('Pearson p       = %.10g\n', ...
    Pearson_p(2));

fprintf('Within +/-0.3   = %.3f %% [%.3f, %.3f]\n\n', ...
    Pct_within_03(2), ...
    Pct03_CI_low(2), ...
    Pct03_CI_high(2));



fprintf('COASTAL - OFFSHORE DIFFERENCE\n');
fprintf('---------------------------------------------\n');

fprintf('Delta Bias = %+.6f [%.6f, %.6f]\n', ...
    Delta_Bias, ...
    CI_low(1), ...
    CI_high(1));

fprintf('Delta MAE  = %+.6f [%.6f, %.6f]\n', ...
    Delta_MAE, ...
    CI_low(2), ...
    CI_high(2));

fprintf('Delta RMSE = %+.6f [%.6f, %.6f]\n', ...
    Delta_RMSE, ...
    CI_low(3), ...
    CI_high(3));

fprintf('Delta %% +/-0.3 = %+.3f [%.3f, %.3f]\n\n', ...
    Delta_P03, ...
    CI_low(4), ...
    CI_high(4));



fprintf('COASTAL-EXCLUSION SENSITIVITY\n');
fprintf('---------------------------------------------\n');


for q = 1:ns

    if Threshold_km(q)==0

        fprintf( ...
            ['ALL: n=%d N=%d Bias=%+.4f MAE=%.4f ' ...
             'RMSE=%.4f r=%.4f +/-0.3=%.2f%%\n'], ...
            Sens_n_profiles(q), ...
            Sens_N_collocations(q), ...
            Sens_Bias(q), ...
            Sens_MAE(q), ...
            Sens_RMSE(q), ...
            Sens_r(q), ...
            Sens_P03(q));

    else

        fprintf( ...
            ['>%g km: n=%d N=%d Bias=%+.4f MAE=%.4f ' ...
             'RMSE=%.4f r=%.4f +/-0.3=%.2f%%\n'], ...
            Threshold_km(q), ...
            Sens_n_profiles(q), ...
            Sens_N_collocations(q), ...
            Sens_Bias(q), ...
            Sens_MAE(q), ...
            Sens_RMSE(q), ...
            Sens_r(q), ...
            Sens_P03(q));

    end

end



fprintf('\n');
fprintf('CONTINUOUS COASTAL DEPENDENCE\n');
fprintf('---------------------------------------------\n');


fprintf('|Error| vs distance:\n');

fprintf('Pearson r    = %.6f\n', ...
    r_abs_pearson);

fprintf('Pearson p    = %.10g\n', ...
    p_abs_pearson);

fprintf('Spearman rho = %.6f\n', ...
    rho_abs);

fprintf('Spearman p   = %.10g\n', ...
    p_abs_spearman);

fprintf('Slope        = %.8f units/km\n', ...
    beta_abs(2));

fprintf('Slope p      = %.10g\n', ...
    p_slope_abs);

fprintf('R2           = %.6f\n\n', ...
    R2_abs);



fprintf('Signed error vs distance:\n');

fprintf('Pearson r    = %.6f\n', ...
    r_signed_pearson);

fprintf('Pearson p    = %.10g\n', ...
    p_signed_pearson);

fprintf('Spearman rho = %.6f\n', ...
    rho_signed);

fprintf('Spearman p   = %.10g\n', ...
    p_signed_spearman);

fprintf('Slope        = %.8f units/km\n', ...
    beta_signed(2));

fprintf('Slope p      = %.10g\n', ...
    p_slope_signed);

fprintf('R2           = %.6f\n\n', ...
    R2_signed);



fprintf('FILES SAVED IN\n');
fprintf('---------------------------------------------\n');

fprintf('%s\n\n', ...
    carpeta_salida);


fprintf('=============================================================\n');
fprintf(' ANALYSIS COMPLETED SUCCESSFULLY\n');
fprintf('=============================================================\n');