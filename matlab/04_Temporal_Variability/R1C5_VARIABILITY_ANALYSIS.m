% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% ========================================================================
% REVIEWER 1 - COMMENT 5
% REPRODUCIBLE ANALYSIS - AUTOMATIC FILE PATHS
%
% Objetivo:
% Evaluar si la concordancia WOA18-SMOS-BEC persiste mas alla del
% gradiente climatologico norte-sur.
%
% Analisis:
%   A. Estadisticos estacionales
%   B. Residuales vs latitud
%   C. Correlacion detrended por latitud
%   D. Correlacion detrended por estacion
%   E. Anomalias estacionales
%   F. Cambio Spring-Summer en 25-27 N
%
% NO solicita archivos manualmente.
% NO utiliza uigetfile.
% ========================================================================

clear;
clc;
close all;

rng(20261001,'twister');

fprintf('\n');
fprintf('=============================================================\n');
fprintf(' REVIEWER 1 - COMMENT 5\n');
fprintf(' VARIABILITY BEYOND THE LATITUDINAL SSS GRADIENT\n');
fprintf('=============================================================\n\n');


%% ========================================================================
% 1. RUTAS AUTOMATICAS
% ========================================================================

ROOT = ...
getenv('SSS_GOC_DATA_ROOT');


archivo_WOA = fullfile( ...
    ROOT, ...
    'Datos_paper_Salinidad', ...
    'WOA', ...
    'WOA_estacional.csv');


archivo_SAT = fullfile( ...
    ROOT, ...
    'Salinidad_Golfo_2011_2021.csv');


carpeta_salida = fullfile( ...
    ROOT, ...
    'Reviewer1_Comment5');


if ~exist(carpeta_salida,'dir')
    mkdir(carpeta_salida);
end


%% ========================================================================
% 2. VERIFICAR ARCHIVOS
% ========================================================================

if ~isfile(archivo_WOA)
    error('NO EXISTE WOA18:\n%s',archivo_WOA);
end

if ~isfile(archivo_SAT)
    error('NO EXISTE SMOS:\n%s',archivo_SAT);
end


fprintf('ARCHIVOS UTILIZADOS\n');
fprintf('---------------------------------------------\n');

fprintf('WOA18:\n%s\n\n',archivo_WOA);

fprintf('SMOS-BEC:\n%s\n\n',archivo_SAT);


%% ========================================================================
% 3. PARAMETROS
% ========================================================================

lat_min = 22;
lat_max = 32;

lat_central_min = 25;
lat_central_max = 27;

umbral_acuerdo = 0.3;

R_tierra = 6371.0088;


fprintf('PARAMETROS\n');
fprintf('---------------------------------------------\n');

fprintf('Dominio latitudinal : %.1f - %.1f N\n', ...
    lat_min,lat_max);

fprintf('Central Gulf        : %.1f - %.1f N\n', ...
    lat_central_min,lat_central_max);

fprintf('Agreement threshold : +/- %.1f\n\n', ...
    umbral_acuerdo);


%% ========================================================================
% 4. LEER ARCHIVOS
% ========================================================================

WOA = readtable( ...
    archivo_WOA, ...
    'VariableNamingRule','preserve');


SAT = readtable( ...
    archivo_SAT, ...
    'VariableNamingRule','preserve');


fprintf('LECTURA DE ARCHIVOS\n');
fprintf('---------------------------------------------\n');

fprintf('WOA18 = %d filas\n',height(WOA));
fprintf('SMOS  = %d filas\n\n',height(SAT));


fprintf('Variables WOA18:\n');
disp(WOA.Properties.VariableNames');


fprintf('Variables SMOS:\n');
disp(SAT.Properties.VariableNames');


%% ========================================================================
% 5. VERIFICACION AUTOMATICA DE IDENTIDAD
% ========================================================================

varsWOA = WOA.Properties.VariableNames;
varsSAT = SAT.Properties.VariableNames;


if ~ismember('Salinity',varsWOA)

    error(['El archivo asignado como WOA18 no contiene Salinity. ' ...
           'Revisa la ruta.']);

end


if ~ismember('Salinidad',varsSAT)

    error(['El archivo asignado como SMOS no contiene Salinidad. ' ...
           'Revisa la ruta.']);

end


if ~ismember('Tiempo',varsSAT)

    error(['El archivo SMOS no contiene la variable Tiempo esperada.']);

end


fprintf('\nIDENTIDAD DE ARCHIVOS VERIFICADA CORRECTAMENTE.\n\n');


%% ========================================================================
% 6. EXTRAER WOA18
% ========================================================================

if ismember('latitude',varsWOA)
    WOA_lat = WOA.latitude;
elseif ismember('latitude2',varsWOA)
    WOA_lat = WOA.latitude2;
else
    error('WOA18 no contiene latitude/latitude2.');
end


if ismember('longitude',varsWOA)
    WOA_lon = WOA.longitude;
else
    error('WOA18 no contiene longitude.');
end


WOA_sss = WOA.Salinity;


if ismember('depth',varsWOA)
    WOA_depth = WOA.depth;
else
    error('WOA18 no contiene depth.');
end


if ismember('Cruise',varsWOA)
    WOA_season_raw = string(WOA.Cruise);
else
    error('WOA18 no contiene Cruise.');
end


%% ========================================================================
% 7. CONVERSION NUMERICA WOA
% ========================================================================

if ~isnumeric(WOA_lat)
    WOA_lat = str2double(strrep(string(WOA_lat),',','.'));
end

if ~isnumeric(WOA_lon)
    WOA_lon = str2double(strrep(string(WOA_lon),',','.'));
end

if ~isnumeric(WOA_sss)
    WOA_sss = str2double(strrep(string(WOA_sss),',','.'));
end

if ~isnumeric(WOA_depth)
    WOA_depth = str2double(strrep(string(WOA_depth),',','.'));
end


%% ========================================================================
% 8. ESTACIONES WOA
% ========================================================================

WOA_season = strings(height(WOA),1);


for i = 1:height(WOA)

    s = lower(strtrim(WOA_season_raw(i)));

    if contains(s,'winter')

        WOA_season(i) = "Winter";

    elseif contains(s,'spring')

        WOA_season(i) = "Spring";

    elseif contains(s,'summer')

        WOA_season(i) = "Summer";

    elseif contains(s,'autumn') || contains(s,'fall')

        WOA_season(i) = "Autumn";

    end

end


%% ========================================================================
% 9. WOA18 SUPERFICIAL
% ========================================================================

idxWOA = ...
    WOA_depth == 0 & ...
    isfinite(WOA_lat) & ...
    isfinite(WOA_lon) & ...
    isfinite(WOA_sss) & ...
    WOA_lat >= lat_min & ...
    WOA_lat <= lat_max & ...
    WOA_season ~= "";


WOA2 = table;

WOA2.Latitude  = WOA_lat(idxWOA);
WOA2.Longitude = WOA_lon(idxWOA);
WOA2.SSS       = WOA_sss(idxWOA);
WOA2.Season    = WOA_season(idxWOA);


fprintf('WOA18 SUPERFICIAL\n');
fprintf('---------------------------------------------\n');

fprintf('Total = %d\n',height(WOA2));

fprintf('Winter = %d\n',sum(WOA2.Season=="Winter"));
fprintf('Spring = %d\n',sum(WOA2.Season=="Spring"));
fprintf('Summer = %d\n',sum(WOA2.Season=="Summer"));
fprintf('Autumn = %d\n\n',sum(WOA2.Season=="Autumn"));


%% ========================================================================
% 10. EXTRAER SMOS
% ========================================================================

SAT_lat  = SAT.Latitud;
SAT_lon  = SAT.Longitud;
SAT_sss  = SAT.Salinidad;
SAT_time = SAT.Tiempo;


if ~isnumeric(SAT_lat)
    SAT_lat = str2double(strrep(string(SAT_lat),',','.'));
end

if ~isnumeric(SAT_lon)
    SAT_lon = str2double(strrep(string(SAT_lon),',','.'));
end

if ~isnumeric(SAT_sss)
    SAT_sss = str2double(strrep(string(SAT_sss),',','.'));
end


%% ========================================================================
% 11. INTERPRETAR TIEMPO SMOS
% ========================================================================

fprintf('TIEMPO SMOS\n');
fprintf('---------------------------------------------\n');

fprintf('Clase original: %s\n',class(SAT_time));


if isdatetime(SAT_time)

    fechaSAT = SAT_time;


elseif isnumeric(SAT_time)

    tiempo_num = double(SAT_time);

    vv = tiempo_num(isfinite(tiempo_num));

    if isempty(vv)
        error('Tiempo no contiene valores validos.');
    end


    fprintf('Min = %.10g\n',min(vv));
    fprintf('Max = %.10g\n',max(vv));


    med_t = median(vv);


    if med_t > 5e5 && med_t < 1e6

        fechaSAT = datetime( ...
            tiempo_num, ...
            'ConvertFrom','datenum');


    elseif med_t > 1e7 && med_t < 3e7

        fechaSAT = datetime( ...
            string(round(tiempo_num)), ...
            'InputFormat','yyyyMMdd');


    elseif med_t > 2e4 && med_t < 1e5

        fechaSAT = datetime( ...
            tiempo_num, ...
            'ConvertFrom','excel');


    elseif med_t >= 1900 && med_t <= 2100

        fechaSAT = NaT(size(tiempo_num));

        for ii = 1:numel(tiempo_num)

            if isfinite(tiempo_num(ii))

                yy = floor(tiempo_num(ii));

                ff = tiempo_num(ii)-yy;

                d0 = datetime(yy,1,1);
                d1 = datetime(yy+1,1,1);

                fechaSAT(ii) = ...
                    d0 + days(ff*days(d1-d0));

            end

        end


    elseif min(vv)>=1 && ...
           max(vv)<=500 && ...
           all(abs(vv-round(vv))<1e-8)

        fechaSAT = ...
            datetime(2011,1,1) + ...
            calmonths(round(tiempo_num)-1);


    else

        error('Formato numerico de Tiempo no reconocido.');

    end


else

    tiempo_txt = strtrim(string(SAT_time));

    convertido = false;

    fechaSAT = NaT(size(tiempo_txt));


    formatos = { ...
        'yyyy-MM-dd', ...
        'dd-MMM-yyyy', ...
        'yyyy-MM', ...
        'MM/yyyy'};


    for ff = 1:numel(formatos)

        try

            tmp = datetime( ...
                tiempo_txt, ...
                'InputFormat',formatos{ff}, ...
                'Locale','en_US');

            if any(~isnat(tmp))

                fechaSAT = tmp;
                convertido = true;
                break

            end

        catch
        end

    end


    if ~convertido

        try

            fechaSAT = datetime(tiempo_txt);
            convertido = any(~isnat(fechaSAT));

        catch
        end

    end


    if ~convertido
        error('No fue posible convertir Tiempo.');
    end

end


%% ========================================================================
% 12. AUDITORIA TEMPORAL
% ========================================================================

valid_date = ~isnat(fechaSAT);


fprintf('\nFECHAS SMOS INTERPRETADAS\n');
fprintf('---------------------------------------------\n');

fprintf('Validas = %d / %d\n', ...
    sum(valid_date),numel(fechaSAT));

fprintf('Minima  = %s\n', ...
    datestr(min(fechaSAT(valid_date))));

fprintf('Maxima  = %s\n', ...
    datestr(max(fechaSAT(valid_date))));

fprintf('Fechas unicas = %d\n\n', ...
    numel(unique(fechaSAT(valid_date))));


%% ========================================================================
% 13. FILTRAR SMOS
% ========================================================================

idxSAT = ...
    isfinite(SAT_lat) & ...
    isfinite(SAT_lon) & ...
    isfinite(SAT_sss) & ...
    valid_date & ...
    SAT_lat >= lat_min & ...
    SAT_lat <= lat_max;


SAT2 = table;

SAT2.Latitude  = SAT_lat(idxSAT);
SAT2.Longitude = SAT_lon(idxSAT);
SAT2.SSS       = SAT_sss(idxSAT);
SAT2.Date      = fechaSAT(idxSAT);


fprintf('SMOS validos en dominio = %d\n\n',height(SAT2));


%% ========================================================================
% 14. ESTACIONES SMOS
% ========================================================================

mesSAT = month(SAT2.Date);

SAT2.Season = strings(height(SAT2),1);


SAT2.Season(ismember(mesSAT,[1 2 3])) = "Winter";

SAT2.Season(ismember(mesSAT,[4 5 6])) = "Spring";

SAT2.Season(ismember(mesSAT,[7 8 9])) = "Summer";

SAT2.Season(ismember(mesSAT,[10 11 12])) = "Autumn";


fprintf('REGISTROS SMOS POR ESTACION\n');
fprintf('---------------------------------------------\n');

fprintf('Winter = %d\n',sum(SAT2.Season=="Winter"));
fprintf('Spring = %d\n',sum(SAT2.Season=="Spring"));
fprintf('Summer = %d\n',sum(SAT2.Season=="Summer"));
fprintf('Autumn = %d\n\n',sum(SAT2.Season=="Autumn"));


%% ========================================================================
% 15. CLIMATOLOGIA ESTACIONAL SMOS POR GRID POINT
% ========================================================================

lat_round = round(SAT2.Latitude,4);
lon_round = round(SAT2.Longitude,4);


Gsat = findgroups( ...
    lat_round, ...
    lon_round, ...
    SAT2.Season);


ng = max(Gsat);


clim_lat = nan(ng,1);
clim_lon = nan(ng,1);
clim_sss = nan(ng,1);
clim_N = nan(ng,1);

clim_season = strings(ng,1);


for g = 1:ng

    idx = Gsat==g;

    clim_lat(g) = ...
        mean(SAT2.Latitude(idx),'omitnan');

    clim_lon(g) = ...
        mean(SAT2.Longitude(idx),'omitnan');

    clim_sss(g) = ...
        mean(SAT2.SSS(idx),'omitnan');

    clim_N(g) = ...
        sum(isfinite(SAT2.SSS(idx)));

    first = find(idx,1,'first');

    clim_season(g) = SAT2.Season(first);

end


SATCLIM = table;

SATCLIM.Latitude = clim_lat;
SATCLIM.Longitude = clim_lon;
SATCLIM.Season = clim_season;
SATCLIM.SSS_SMOS = clim_sss;
SATCLIM.Nmonths = clim_N;


SATCLIM = SATCLIM( ...
    isfinite(SATCLIM.SSS_SMOS),:);


fprintf('CLIMATOLOGIA SMOS\n');
fprintf('---------------------------------------------\n');

fprintf('Grid-season combinations = %d\n\n', ...
    height(SATCLIM));


%% ========================================================================
% 16. COLOCALIZAR WOA18 CON SMOS
% ========================================================================

WOA_ID = [];
Season = strings(0,1);

Latitude = [];
Longitude = [];

SMOS_Latitude = [];
SMOS_Longitude = [];

SSS_WOA = [];
SSS_SMOS = [];

Distance_km = [];


for i = 1:height(WOA2)

    idx = ...
        SATCLIM.Season == WOA2.Season(i);


    S = SATCLIM(idx,:);


    if isempty(S)
        continue
    end


    lat1 = deg2rad(WOA2.Latitude(i));
    lon1 = deg2rad(WOA2.Longitude(i));

    lat2 = deg2rad(S.Latitude);
    lon2 = deg2rad(S.Longitude);


    dlat = lat2-lat1;
    dlon = lon2-lon1;


    a = ...
        sin(dlat./2).^2 + ...
        cos(lat1).*cos(lat2).* ...
        sin(dlon./2).^2;


    a = min(max(a,0),1);


    d = ...
        2*R_tierra.* ...
        atan2(sqrt(a),sqrt(1-a));


    [dmin,j] = min(d);


    WOA_ID(end+1,1) = i;

    Season(end+1,1) = WOA2.Season(i);

    Latitude(end+1,1) = WOA2.Latitude(i);
    Longitude(end+1,1) = WOA2.Longitude(i);

    SMOS_Latitude(end+1,1) = S.Latitude(j);
    SMOS_Longitude(end+1,1) = S.Longitude(j);

    SSS_WOA(end+1,1) = WOA2.SSS(i);
    SSS_SMOS(end+1,1) = S.SSS_SMOS(j);

    Distance_km(end+1,1) = dmin;

end


PAIRS = table( ...
    WOA_ID, ...
    Season, ...
    Latitude, ...
    Longitude, ...
    SMOS_Latitude, ...
    SMOS_Longitude, ...
    SSS_WOA, ...
    SSS_SMOS, ...
    Distance_km);


PAIRS = PAIRS( ...
    isfinite(PAIRS.SSS_WOA) & ...
    isfinite(PAIRS.SSS_SMOS),:);


PAIRS.Error = ...
    PAIRS.SSS_WOA - PAIRS.SSS_SMOS;


fprintf('MATCHING WOA18-SMOS\n');
fprintf('---------------------------------------------\n');

fprintf('Pares = %d\n',height(PAIRS));

fprintf('Distancia media = %.4f km\n', ...
    mean(PAIRS.Distance_km));

fprintf('Distancia maxima = %.4f km\n\n', ...
    max(PAIRS.Distance_km));


%% ========================================================================
% 17. ESTADISTICOS ESTACIONALES
% ========================================================================

estaciones = [ ...
    "Winter"; ...
    "Spring"; ...
    "Summer"; ...
    "Autumn"];


n = nan(4,1);
Bias = nan(4,1);
MAE = nan(4,1);
RMSE = nan(4,1);
SD_error = nan(4,1);
Pearson_r = nan(4,1);
Pearson_p = nan(4,1);
Pct_dentro_03 = nan(4,1);


for k = 1:4

    idx = PAIRS.Season==estaciones(k);

    x = PAIRS.SSS_WOA(idx);
    y = PAIRS.SSS_SMOS(idx);

    valid = isfinite(x) & isfinite(y);

    x = x(valid);
    y = y(valid);

    e = x-y;


    n(k) = numel(e);

    Bias(k) = mean(e);
    MAE(k) = mean(abs(e));
    RMSE(k) = sqrt(mean(e.^2));
    SD_error(k) = std(e);

    Pct_dentro_03(k) = ...
        100*mean(abs(e)<=umbral_acuerdo);


    [Rtmp,Ptmp] = corrcoef(x,y);

    Pearson_r(k) = Rtmp(1,2);
    Pearson_p(k) = Ptmp(1,2);

end


SEASONAL_STATS = table( ...
    estaciones, ...
    n, ...
    Bias, ...
    MAE, ...
    RMSE, ...
    SD_error, ...
    Pearson_r, ...
    Pearson_p, ...
    Pct_dentro_03, ...
    'VariableNames',{ ...
    'Season', ...
    'n', ...
    'Bias_WOA_minus_SMOS', ...
    'MAE', ...
    'RMSE', ...
    'SD_error', ...
    'Pearson_r', ...
    'Pearson_p', ...
    'Pct_within_03'});


fprintf('\n');
fprintf('=============================================================\n');
fprintf(' A. SEASONAL VALIDATION STATISTICS\n');
fprintf('=============================================================\n\n');

disp(SEASONAL_STATS);


%% ========================================================================
% 18. GLOBAL
% ========================================================================

x = PAIRS.SSS_WOA;
y = PAIRS.SSS_SMOS;
e = x-y;


Bias_global = mean(e);
MAE_global = mean(abs(e));
RMSE_global = sqrt(mean(e.^2));
SD_global = std(e);


[R,P] = corrcoef(x,y);

r_global = R(1,2);
p_global = P(1,2);


Pct03_global = ...
    100*mean(abs(e)<=umbral_acuerdo);


fprintf('GLOBAL WOA18-SMOS\n');
fprintf('---------------------------------------------\n');

fprintf('n             = %d\n',numel(e));
fprintf('Bias          = %.6f\n',Bias_global);
fprintf('MAE           = %.6f\n',MAE_global);
fprintf('RMSE          = %.6f\n',RMSE_global);
fprintf('SD error      = %.6f\n',SD_global);
fprintf('Pearson r     = %.6f\n',r_global);
fprintf('Pearson p     = %.10g\n',p_global);
fprintf('Within +/-0.3 = %.4f %%\n\n',Pct03_global);


%% ========================================================================
% 19. RESIDUAL VS LATITUDE
% ========================================================================

mdl_error_lat = ...
    fitlm(PAIRS.Latitude,PAIRS.Error);


beta0 = ...
    mdl_error_lat.Coefficients.Estimate(1);

beta_lat = ...
    mdl_error_lat.Coefficients.Estimate(2);

p_beta_lat = ...
    mdl_error_lat.Coefficients.pValue(2);

R2_error_lat = ...
    mdl_error_lat.Rsquared.Ordinary;


fprintf('=============================================================\n');
fprintf(' B. RESIDUAL VS LATITUDE\n');
fprintf('=============================================================\n\n');

fprintf('Intercept      = %.6f\n',beta0);

fprintf('Latitude slope = %.6f salinity units/degree\n', ...
    beta_lat);

fprintf('p latitude     = %.10g\n',p_beta_lat);

fprintf('R2             = %.6f\n\n',R2_error_lat);


%% ========================================================================
% 20. DETREND GLOBAL
% ========================================================================

mdl_WOA = ...
    fitlm(PAIRS.Latitude,PAIRS.SSS_WOA);

mdl_SMOS = ...
    fitlm(PAIRS.Latitude,PAIRS.SSS_SMOS);


PAIRS.WOA_detrended = ...
    mdl_WOA.Residuals.Raw;

PAIRS.SMOS_detrended = ...
    mdl_SMOS.Residuals.Raw;


[Rdet,Pdet] = corrcoef( ...
    PAIRS.WOA_detrended, ...
    PAIRS.SMOS_detrended);


r_detrended = Rdet(1,2);
p_detrended = Pdet(1,2);


fprintf('=============================================================\n');
fprintf(' C. LATITUDE-DETRENDED CORRELATION\n');
fprintf('=============================================================\n\n');

fprintf('Raw r       = %.6f\n',r_global);
fprintf('Raw p       = %.10g\n\n',p_global);

fprintf('Detrended r = %.6f\n',r_detrended);
fprintf('Detrended p = %.10g\n\n',p_detrended);


%% ========================================================================
% 21. DETREND POR ESTACION
% ========================================================================

n_det = nan(4,1);
r_det = nan(4,1);
p_det = nan(4,1);


for k = 1:4

    idx = PAIRS.Season==estaciones(k);

    lat = PAIRS.Latitude(idx);
    woa = PAIRS.SSS_WOA(idx);
    sat = PAIRS.SSS_SMOS(idx);


    n_det(k) = numel(woa);


    m1 = fitlm(lat,woa);
    m2 = fitlm(lat,sat);


    woa_res = m1.Residuals.Raw;
    sat_res = m2.Residuals.Raw;


    [RR,PP] = corrcoef(woa_res,sat_res);

    r_det(k) = RR(1,2);
    p_det(k) = PP(1,2);

end


DETRENDED_SEASONAL = table( ...
    estaciones, ...
    n_det, ...
    r_det, ...
    p_det, ...
    'VariableNames',{ ...
    'Season', ...
    'n', ...
    'Detrended_r', ...
    'p_value'});


fprintf('DETRENDED BY SEASON\n');
fprintf('---------------------------------------------\n');

disp(DETRENDED_SEASONAL);


%% ========================================================================
% 22. ANOMALIAS
%
% Se elimina la media local de cada posicion.
% ========================================================================

lat_key = round(PAIRS.Latitude,4);
lon_key = round(PAIRS.Longitude,4);


Gloc = findgroups( ...
    lat_key, ...
    lon_key);


ngloc = max(Gloc);


meanWOA = nan(ngloc,1);
meanSMOS = nan(ngloc,1);


for g = 1:ngloc

    idx = Gloc==g;

    meanWOA(g) = ...
        mean(PAIRS.SSS_WOA(idx),'omitnan');

    meanSMOS(g) = ...
        mean(PAIRS.SSS_SMOS(idx),'omitnan');

end


PAIRS.WOA_local_mean = meanWOA(Gloc);
PAIRS.SMOS_local_mean = meanSMOS(Gloc);


PAIRS.WOA_anomaly = ...
    PAIRS.SSS_WOA - PAIRS.WOA_local_mean;


PAIRS.SMOS_anomaly = ...
    PAIRS.SSS_SMOS - PAIRS.SMOS_local_mean;


xanom = PAIRS.WOA_anomaly;
yanom = PAIRS.SMOS_anomaly;


[Ranom,Panom] = corrcoef(xanom,yanom);

r_anom = Ranom(1,2);
p_anom = Panom(1,2);


eanom = xanom-yanom;


Bias_anom = mean(eanom);
MAE_anom = mean(abs(eanom));
RMSE_anom = sqrt(mean(eanom.^2));

Pct03_anom = ...
    100*mean(abs(eanom)<=umbral_acuerdo);


fprintf('=============================================================\n');
fprintf(' D. SEASONAL ANOMALY ANALYSIS\n');
fprintf('=============================================================\n\n');

fprintf('n anomalies   = %d\n',numel(eanom));
fprintf('Bias anomaly  = %.6f\n',Bias_anom);
fprintf('MAE anomaly   = %.6f\n',MAE_anom);
fprintf('RMSE anomaly  = %.6f\n',RMSE_anom);
fprintf('r anomaly     = %.6f\n',r_anom);
fprintf('p anomaly     = %.10g\n',p_anom);
fprintf('Within +/-0.3 = %.4f %%\n\n',Pct03_anom);


%% ========================================================================
% 23. SPRING-SUMMER 25-27 N
% ========================================================================

CENTRAL = PAIRS( ...
    PAIRS.Latitude>=lat_central_min & ...
    PAIRS.Latitude<=lat_central_max,:);


Gcentral = findgroups( ...
    round(CENTRAL.Latitude,4), ...
    round(CENTRAL.Longitude,4));


nloc = max(Gcentral);


spring_WOA = nan(nloc,1);
summer_WOA = nan(nloc,1);

spring_SMOS = nan(nloc,1);
summer_SMOS = nan(nloc,1);


for g = 1:nloc

    tmp = CENTRAL(Gcentral==g,:);


    isSpring = tmp.Season=="Spring";
    isSummer = tmp.Season=="Summer";


    if any(isSpring)

        spring_WOA(g) = ...
            mean(tmp.SSS_WOA(isSpring),'omitnan');

        spring_SMOS(g) = ...
            mean(tmp.SSS_SMOS(isSpring),'omitnan');

    end


    if any(isSummer)

        summer_WOA(g) = ...
            mean(tmp.SSS_WOA(isSummer),'omitnan');

        summer_SMOS(g) = ...
            mean(tmp.SSS_SMOS(isSummer),'omitnan');

    end

end


validW = ...
    isfinite(spring_WOA) & ...
    isfinite(summer_WOA);


validS = ...
    isfinite(spring_SMOS) & ...
    isfinite(summer_SMOS);


deltaWOA = ...
    spring_WOA(validW)-summer_WOA(validW);


deltaSMOS = ...
    spring_SMOS(validS)-summer_SMOS(validS);


[~,pWOA,ciWOA,statsWOA] = ...
    ttest( ...
    spring_WOA(validW), ...
    summer_WOA(validW));


[~,pSMOS,ciSMOS,statsSMOS] = ...
    ttest( ...
    spring_SMOS(validS), ...
    summer_SMOS(validS));


fprintf('=============================================================\n');
fprintf(' E. SPRING-SUMMER CHANGE: 25-27 N\n');
fprintf('=============================================================\n\n');


fprintf('WOA18\n');
fprintf('---------------------------------------------\n');

fprintf('Paired locations = %d\n',sum(validW));

fprintf('Spring mean      = %.6f\n', ...
    mean(spring_WOA(validW)));

fprintf('Summer mean      = %.6f\n', ...
    mean(summer_WOA(validW)));

fprintf('Spring-Summer    = %.6f\n', ...
    mean(deltaWOA));

fprintf('95%% CI           = [%.6f %.6f]\n', ...
    ciWOA(1),ciWOA(2));

fprintf('t                 = %.6f\n', ...
    statsWOA.tstat);

fprintf('df                = %d\n', ...
    statsWOA.df);

fprintf('p                 = %.10g\n\n', ...
    pWOA);


fprintf('SMOS-BEC\n');
fprintf('---------------------------------------------\n');

fprintf('Paired locations = %d\n',sum(validS));

fprintf('Spring mean      = %.6f\n', ...
    mean(spring_SMOS(validS)));

fprintf('Summer mean      = %.6f\n', ...
    mean(summer_SMOS(validS)));

fprintf('Spring-Summer    = %.6f\n', ...
    mean(deltaSMOS));

fprintf('95%% CI           = [%.6f %.6f]\n', ...
    ciSMOS(1),ciSMOS(2));

fprintf('t                 = %.6f\n', ...
    statsSMOS.tstat);

fprintf('df                = %d\n', ...
    statsSMOS.df);

fprintf('p                 = %.10g\n\n', ...
    pSMOS);


%% ========================================================================
% 24. TABLAS DE SALIDA
% ========================================================================

Dataset = ["WOA18";"SMOS-BEC"];


N_paired = [ ...
    sum(validW); ...
    sum(validS)];


Spring_mean = [ ...
    mean(spring_WOA(validW)); ...
    mean(spring_SMOS(validS))];


Summer_mean = [ ...
    mean(summer_WOA(validW)); ...
    mean(summer_SMOS(validS))];


Spring_minus_Summer = [ ...
    mean(deltaWOA); ...
    mean(deltaSMOS)];


CI_low = [ ...
    ciWOA(1); ...
    ciSMOS(1)];


CI_high = [ ...
    ciWOA(2); ...
    ciSMOS(2)];


p_value = [ ...
    pWOA; ...
    pSMOS];


SPRING_SUMMER = table( ...
    Dataset, ...
    N_paired, ...
    Spring_mean, ...
    Summer_mean, ...
    Spring_minus_Summer, ...
    CI_low, ...
    CI_high, ...
    p_value);


Metric = [ ...
    "Raw correlation"; ...
    "Detrended correlation"; ...
    "Residual latitude slope"; ...
    "Residual latitude R2"; ...
    "Anomaly correlation"; ...
    "Anomaly Bias"; ...
    "Anomaly MAE"; ...
    "Anomaly RMSE"; ...
    "Anomaly within +/-0.3"];


Value = [ ...
    r_global; ...
    r_detrended; ...
    beta_lat; ...
    R2_error_lat; ...
    r_anom; ...
    Bias_anom; ...
    MAE_anom; ...
    RMSE_anom; ...
    Pct03_anom];


P_value = [ ...
    p_global; ...
    p_detrended; ...
    p_beta_lat; ...
    NaN; ...
    p_anom; ...
    NaN; ...
    NaN; ...
    NaN; ...
    NaN];


SUMMARY = table( ...
    Metric, ...
    Value, ...
    P_value);


%% ========================================================================
% 25. EXPORTAR CSV
% ========================================================================

writetable( ...
    PAIRS, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C5_01_WOA_SMOS_pairs.csv'));


writetable( ...
    SEASONAL_STATS, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C5_02_seasonal_statistics.csv'));


writetable( ...
    DETRENDED_SEASONAL, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C5_03_detrended_correlations.csv'));


writetable( ...
    SPRING_SUMMER, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C5_04_spring_summer_25_27N.csv'));


writetable( ...
    SUMMARY, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C5_05_summary.csv'));


%% ========================================================================
% 26. FIGURA: RESIDUAL VS LATITUDE
% ========================================================================

f1 = figure('Color','w');

scatter( ...
    PAIRS.Latitude, ...
    PAIRS.Error, ...
    35, ...
    'filled');

hold on;


xx = linspace( ...
    min(PAIRS.Latitude), ...
    max(PAIRS.Latitude),100)';


yy = predict(mdl_error_lat,xx);


plot(xx,yy,'LineWidth',2);

yline(0,'--');


xlabel('Latitude (^oN)');
ylabel('WOA18 - SMOS-BEC SSS');

title(sprintf( ...
    'Residual vs latitude: slope = %.4f, R^2 = %.3f', ...
    beta_lat,R2_error_lat));

grid on;
box on;


exportgraphics( ...
    f1, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C5_Fig1_residual_vs_latitude.png'), ...
    'Resolution',300);


%% ========================================================================
% 27. FIGURA: DETRENDED
% ========================================================================

f2 = figure('Color','w');

scatter( ...
    PAIRS.WOA_detrended, ...
    PAIRS.SMOS_detrended, ...
    35, ...
    'filled');


xlabel('WOA18 latitude-detrended SSS');
ylabel('SMOS-BEC latitude-detrended SSS');


title(sprintf( ...
    'Latitude-detrended correlation: r = %.3f, p = %.3g', ...
    r_detrended,p_detrended));

grid on;
box on;


exportgraphics( ...
    f2, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C5_Fig2_detrended_correlation.png'), ...
    'Resolution',300);


%% ========================================================================
% 28. FIGURA: ANOMALIAS
% ========================================================================

f3 = figure('Color','w');

scatter( ...
    xanom, ...
    yanom, ...
    35, ...
    'filled');


xlabel('WOA18 seasonal anomaly');
ylabel('SMOS-BEC seasonal anomaly');


title(sprintf( ...
    'Seasonal anomalies: r = %.3f, p = %.3g', ...
    r_anom,p_anom));

grid on;
box on;


exportgraphics( ...
    f3, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C5_Fig3_anomaly_correlation.png'), ...
    'Resolution',300);


%% ========================================================================
% 29. FIGURA: RMSE ESTACIONAL
% ========================================================================

f4 = figure('Color','w');

bar( ...
    categorical(SEASONAL_STATS.Season), ...
    SEASONAL_STATS.RMSE);


xlabel('Season');
ylabel('RMSE');

title('Season-specific WOA18-SMOS-BEC RMSE');

grid on;
box on;


exportgraphics( ...
    f4, ...
    fullfile( ...
    carpeta_salida, ...
    'R1C5_Fig4_seasonal_RMSE.png'), ...
    'Resolution',300);


%% ========================================================================
% 30. GUARDAR WORKSPACE
% ========================================================================

save( ...
    fullfile( ...
    carpeta_salida, ...
    'R1C5_complete_workspace.mat'));


%% ========================================================================
% 31. RESUMEN FINAL
% ========================================================================

fprintf('\n');
fprintf('=============================================================\n');
fprintf(' REVIEWER 1 COMMENT 5 - FINAL SUMMARY\n');
fprintf('=============================================================\n');


fprintf('\nSEASONAL VALIDATION\n');
fprintf('---------------------------------------------\n');


for k = 1:4

    fprintf( ...
        '%-8s n=%3d  Bias=%+.4f  MAE=%.4f  RMSE=%.4f  r=%.4f  p=%.4g  +/-0.3=%.2f%%\n', ...
        char(estaciones(k)), ...
        n(k), ...
        Bias(k), ...
        MAE(k), ...
        RMSE(k), ...
        Pearson_r(k), ...
        Pearson_p(k), ...
        Pct_dentro_03(k));

end


fprintf('\nGLOBAL\n');
fprintf('---------------------------------------------\n');

fprintf('n             = %d\n',height(PAIRS));
fprintf('Bias          = %.6f\n',Bias_global);
fprintf('MAE           = %.6f\n',MAE_global);
fprintf('RMSE          = %.6f\n',RMSE_global);
fprintf('Raw r         = %.6f\n',r_global);
fprintf('Raw p         = %.10g\n',p_global);
fprintf('Within +/-0.3 = %.4f %%\n',Pct03_global);


fprintf('\nRESIDUAL VS LATITUDE\n');
fprintf('---------------------------------------------\n');

fprintf('Slope = %.6f units/degree\n',beta_lat);
fprintf('p     = %.10g\n',p_beta_lat);
fprintf('R2    = %.6f\n',R2_error_lat);


fprintf('\nDETRENDED GLOBAL\n');
fprintf('---------------------------------------------\n');

fprintf('r = %.6f\n',r_detrended);
fprintf('p = %.10g\n',p_detrended);


fprintf('\nDETRENDED BY SEASON\n');
fprintf('---------------------------------------------\n');

for k = 1:4

    fprintf( ...
        '%-8s n=%3d  r=%.6f  p=%.10g\n', ...
        char(estaciones(k)), ...
        n_det(k), ...
        r_det(k), ...
        p_det(k));

end


fprintf('\nANOMALIES\n');
fprintf('---------------------------------------------\n');

fprintf('n             = %d\n',numel(eanom));
fprintf('Bias          = %.6f\n',Bias_anom);
fprintf('MAE           = %.6f\n',MAE_anom);
fprintf('RMSE          = %.6f\n',RMSE_anom);
fprintf('r             = %.6f\n',r_anom);
fprintf('p             = %.10g\n',p_anom);
fprintf('Within +/-0.3 = %.4f %%\n',Pct03_anom);


fprintf('\nSPRING-SUMMER 25-27 N\n');
fprintf('---------------------------------------------\n');

fprintf('WOA18: n=%d  delta=%.6f  p=%.10g\n', ...
    sum(validW),mean(deltaWOA),pWOA);

fprintf('SMOS : n=%d  delta=%.6f  p=%.10g\n', ...
    sum(validS),mean(deltaSMOS),pSMOS);


fprintf('\nOUTPUT DIRECTORY\n');
fprintf('---------------------------------------------\n');

fprintf('%s\n',carpeta_salida);


fprintf('\n');
fprintf('=============================================================\n');
fprintf(' ANALISIS TERMINADO CORRECTAMENTE\n');
fprintf('=============================================================\n');