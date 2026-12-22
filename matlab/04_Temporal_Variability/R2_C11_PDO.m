% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% ========================================================================
% REVIEWER 2 - COMMENT 11
% SSS - ITCZ - PDO
% FINAL LINEAR VERSION - NO LOCAL FUNCTIONS
%
% INPUT FILES:
%   Salinidad_Golfo_2011_2021.csv
%   precip.mon.mean.nc
%
% PERIOD:
%   January 2014 - December 2019
%
% SSS DOMAIN:
%   22.0-24.5 N, 110-106 W
%
% ITCZ:
%   precipitation-weighted latitude centroid
%   0-20 N, 115-105 W
%
% IMPORTANT:
%   This version contains NO local functions.
%   It can therefore be run as a normal MATLAB script without dependency
%   on functions defined at the end of the file.
%
% MATLAB R2025b
% ========================================================================

clear;
clc;
close all;

%% ========================================================================
% 1. DIRECTORIES
% ========================================================================

rootdir = getenv('SSS_GOC_DATA_ROOT');

sss_file = fullfile(rootdir,'Salinidad_Golfo_2011_2021.csv');
precip_file = fullfile(rootdir,'precip.mon.mean.nc');

outdir = fullfile(rootdir,'Reviewer2_Comment11');

if ~exist(outdir,'dir')
    mkdir(outdir);
end

fprintf('\n============================================================\n');
fprintf('REVIEWER 2 - COMMENT 11\n');
fprintf('SSS - ITCZ - PDO REANALYSIS\n');
fprintf('============================================================\n');

fprintf('\nROOT:\n%s\n',rootdir);

%% ========================================================================
% 2. CHECK INPUT FILES
% ========================================================================

if ~isfile(sss_file)
    error('Missing SSS file: %s',sss_file);
end

if ~isfile(precip_file)
    error('Missing precipitation file: %s',precip_file);
end

fprintf('\nInput files found:\n');
fprintf('1. %s\n',sss_file);
fprintf('2. %s\n',precip_file);

%% ========================================================================
% 3. PARAMETERS
% ========================================================================

start_date = datetime(2014,1,1);
end_date   = datetime(2019,12,31);

% Gulf entrance
sss_lat_min = 22.0;
sss_lat_max = 24.5;
sss_lon_min = -110;
sss_lon_max = -106;

% ITCZ centroid domain
itcz_lat_min = 0;
itcz_lat_max = 20;
itcz_lon_min = -115;
itcz_lon_max = -105;

maxLag = 12;

%% ========================================================================
% 4. READ SMOS-BEC SSS
% ========================================================================

fprintf('\n------------------------------------------------------------\n');
fprintf('SMOS-BEC SSS\n');
fprintf('------------------------------------------------------------\n');

T = readtable(sss_file,'VariableNamingRule','preserve');

fprintf('Rows = %d\n',height(T));
disp(T.Properties.VariableNames');

% Exact known variables
lat = double(T.Latitud);
lon = double(T.Longitud);
sss = double(T.Salinidad);
date_raw = T.Tiempo;

%% ========================================================================
% 5. CONVERT SSS TIME
% ========================================================================

if isdatetime(date_raw)

    dates = date_raw;

elseif isnumeric(date_raw)

    dates = datetime(date_raw,'ConvertFrom','datenum');

else

    date_string = string(date_raw);

    try
        dates = datetime(date_string);
    catch
        error('Could not convert Tiempo to datetime.');
    end

end

fprintf('\nSSS date diagnostic:\n');

fprintf('Valid dates = %d/%d\n', ...
    sum(~isnat(dates)),numel(dates));

fprintf('First date = %s\n', ...
    datestr(min(dates),'dd-mmm-yyyy'));

fprintf('Last date  = %s\n', ...
    datestr(max(dates),'dd-mmm-yyyy'));

%% ========================================================================
% 6. NORMALIZE LONGITUDE
% ========================================================================

lon(lon > 180) = lon(lon > 180)-360;

fprintf('\nData ranges:\n');

fprintf('Latitude: %.3f to %.3f\n', ...
    min(lat,[],'omitnan'), ...
    max(lat,[],'omitnan'));

fprintf('Longitude: %.3f to %.3f\n', ...
    min(lon,[],'omitnan'), ...
    max(lon,[],'omitnan'));

fprintf('SSS: %.3f to %.3f\n', ...
    min(sss,[],'omitnan'), ...
    max(sss,[],'omitnan'));

%% ========================================================================
% 7. SELECT GULF ENTRANCE
% ========================================================================

idx_sss = ...
    lat >= sss_lat_min & ...
    lat <= sss_lat_max & ...
    lon >= sss_lon_min & ...
    lon <= sss_lon_max & ...
    dates >= start_date & ...
    dates <= end_date & ...
    isfinite(sss) & ...
    ~isnat(dates);

dates_sel = dates(idx_sss);
sss_sel = sss(idx_sss);

if isempty(sss_sel)
    error('No SSS observations found in selected domain.');
end

fprintf('\nGulf entrance selection:\n');

fprintf('Domain = %.1f-%.1f N, %.1f-%.1f W\n', ...
    sss_lat_min,sss_lat_max, ...
    abs(sss_lon_min),abs(sss_lon_max));

fprintf('Observations = %d\n',numel(sss_sel));

%% ========================================================================
% 8. MONTHLY SSS
% ========================================================================

month_dates = dateshift(dates_sel,'start','month');

TT0 = timetable( ...
    month_dates(:), ...
    sss_sel(:), ...
    'VariableNames',{'SSS'});

TT0.Properties.DimensionNames{1} = 'Time';

TT0 = sortrows(TT0);

TT_SSS = retime(TT0,'monthly','mean');

sss_times = TT_SSS.Properties.RowTimes;

keep = ...
    sss_times >= datetime(2014,1,1) & ...
    sss_times <= datetime(2019,12,1);

TT_SSS = TT_SSS(keep,:);

fprintf('Monthly SSS rows = %d\n',height(TT_SSS));
fprintf('Finite monthly SSS = %d\n',sum(isfinite(TT_SSS.SSS)));

%% ========================================================================
% 9. READ PRECIPITATION
% ========================================================================

fprintf('\n------------------------------------------------------------\n');
fprintf('PRECIPITATION / ITCZ\n');
fprintf('------------------------------------------------------------\n');

info = ncinfo(precip_file);

fprintf('NetCDF variables:\n');

for k = 1:numel(info.Variables)
    fprintf('  %s\n',info.Variables(k).Name);
end

lat_p  = double(ncread(precip_file,'lat'));
lon_p  = double(ncread(precip_file,'lon'));
time_p = double(ncread(precip_file,'time'));
P      = double(ncread(precip_file,'precip'));

%% ========================================================================
% 10. PRECIPITATION TIME
% ========================================================================

time_units = string(ncreadatt(precip_file,'time','units'));

fprintf('\nNetCDF time units = %s\n',time_units);

u = lower(time_units);

if contains(u,'days since 1800')

    dates_p = datetime(1800,1,1) + days(time_p);

elseif contains(u,'hours since 1800')

    dates_p = datetime(1800,1,1) + hours(time_p);

else

    error('Unexpected precipitation time units: %s',time_units);

end

fprintf('Precipitation dates: %s to %s\n', ...
    datestr(min(dates_p),'dd-mmm-yyyy'), ...
    datestr(max(dates_p),'dd-mmm-yyyy'));

%% ========================================================================
% 11. NORMALIZE PRECIPITATION LONGITUDE
% ========================================================================

lon_p180 = lon_p;

lon_p180(lon_p180 > 180) = lon_p180(lon_p180 > 180)-360;

ilat = find( ...
    lat_p >= itcz_lat_min & ...
    lat_p <= itcz_lat_max);

ilon = find( ...
    lon_p180 >= itcz_lon_min & ...
    lon_p180 <= itcz_lon_max);

if isempty(ilat) || isempty(ilon)
    error('Could not select ITCZ domain.');
end

fprintf('\nITCZ centroid domain:\n');

fprintf('Latitude = %.1f-%.1f N\n', ...
    itcz_lat_min,itcz_lat_max);

fprintf('Longitude = %.1f-%.1f W\n', ...
    abs(itcz_lon_min),abs(itcz_lon_max));

fprintf('Latitude grid cells = %d\n',numel(ilat));
fprintf('Longitude grid cells = %d\n',numel(ilon));

%% ========================================================================
% 12. PRECIPITATION ARRAY DIMENSIONS
% ========================================================================

sz = size(P);

nlon  = numel(lon_p);
nlat  = numel(lat_p);
ntime = numel(time_p);

fprintf('\nPrecipitation array size:\n');
disp(sz);

if isequal(sz,[nlon nlat ntime])

    % Correct orientation already

elseif isequal(sz,[nlat nlon ntime])

    P = permute(P,[2 1 3]);

elseif isequal(sz,[ntime nlat nlon])

    P = permute(P,[3 2 1]);

elseif isequal(sz,[ntime nlon nlat])

    P = permute(P,[2 3 1]);

else

    error('Unexpected precipitation dimensions.');

end

fprintf('Using array order: longitude x latitude x time\n');

%% ========================================================================
% 13. CALCULATE ITCZ PRECIPITATION CENTROID
%
% P(latitude,t) = zonal mean precipitation over 115-105 W
%
% ITCZ(t) =
% sum[P(latitude,t)*latitude] / sum[P(latitude,t)]
% ========================================================================

ITCZ_all = NaN(ntime,1);

lat_sub = lat_p(ilat);

for t = 1:ntime

    Psub = squeeze(P(ilon,ilat,t));

    Plat = mean(Psub,1,'omitnan')';

    validP = ...
        isfinite(Plat) & ...
        Plat >= 0 & ...
        isfinite(lat_sub);

    if any(validP)

        denominator = sum(Plat(validP));

        if denominator > 0

            ITCZ_all(t) = ...
                sum(Plat(validP).*lat_sub(validP)) / ...
                denominator;

        end

    end

end

%% ========================================================================
% 14. SELECT ITCZ 2014-2019
% ========================================================================

idx_itcz = ...
    dates_p >= start_date & ...
    dates_p <= end_date & ...
    isfinite(ITCZ_all);

itcz_dates = dateshift( ...
    dates_p(idx_itcz), ...
    'start','month');

itcz_values = ITCZ_all(idx_itcz);

TT_ITCZ0 = timetable( ...
    itcz_dates(:), ...
    itcz_values(:), ...
    'VariableNames',{'ITCZ'});

TT_ITCZ0.Properties.DimensionNames{1} = 'Time';

TT_ITCZ0 = sortrows(TT_ITCZ0);

TT_ITCZ = retime( ...
    TT_ITCZ0, ...
    'monthly','mean');

itcz_times = TT_ITCZ.Properties.RowTimes;

keep = ...
    itcz_times >= datetime(2014,1,1) & ...
    itcz_times <= datetime(2019,12,1);

TT_ITCZ = TT_ITCZ(keep,:);

fprintf('\nITCZ monthly rows = %d\n',height(TT_ITCZ));

fprintf('Finite ITCZ = %d\n', ...
    sum(isfinite(TT_ITCZ.ITCZ)));

fprintf('ITCZ range = %.3f to %.3f N\n', ...
    min(TT_ITCZ.ITCZ,[],'omitnan'), ...
    max(TT_ITCZ.ITCZ,[],'omitnan'));

%% ========================================================================
% 15. PDO MONTHLY SERIES
% EXACT ORIGINAL VALUES: JAN-2014 TO DEC-2019
% ========================================================================

fprintf('\n------------------------------------------------------------\n');
fprintf('PDO MONTHLY SERIES\n');
fprintf('------------------------------------------------------------\n');

pdo_matrix = [ ...
 -0.57 -0.42  0.30  0.36  1.27 -0.28  0.25  0.34  0.76  1.43  1.35  1.86;  % 2014
  1.51  1.52  1.33  0.90  0.32  0.82  1.41  0.98  0.97  0.84  0.17  0.29;  % 2015
  0.75  1.29  1.56  1.74  1.60  0.87  0.57 -0.63 -0.80 -0.43  0.96  0.61;  % 2016
 -0.06 -0.02  0.10  0.56  0.45  0.33 -0.45 -0.63 -0.20 -0.68 -0.60 -0.03;  % 2017
  0.38 -0.09 -0.72 -0.82 -0.45 -0.66 -0.01 -0.24 -0.35 -0.58 -0.70 -0.21;  % 2018
 -0.34 -0.72 -0.40  0.09  0.26 -0.07  0.52  0.00  0.12 -0.90 -0.51  0.00]; % 2019

pdo_values = reshape(pdo_matrix',[],1);

pdo_dates = ...
    (datetime(2014,1,1):calmonths(1):datetime(2019,12,1))';

if numel(pdo_values) ~= 72
    error('PDO vector does not contain 72 values.');
end

TT_PDO = timetable( ...
    pdo_dates, ...
    pdo_values, ...
    'VariableNames',{'PDO'});

TT_PDO.Properties.DimensionNames{1} = 'Time';

pdo_times = TT_PDO.Properties.RowTimes;

fprintf('PDO months = %d\n',height(TT_PDO));

fprintf('PDO period = %s to %s\n', ...
    datestr(pdo_times(1),'mmm-yyyy'), ...
    datestr(pdo_times(end),'mmm-yyyy'));

fprintf('PDO range = %.2f to %.2f\n', ...
    min(pdo_values),max(pdo_values));

%% ========================================================================
% 16. SYNCHRONIZATION
% ========================================================================

fprintf('\n============================================================\n');
fprintf('SYNCHRONIZATION\n');
fprintf('============================================================\n');

TT = synchronize( ...
    TT_SSS, ...
    TT_ITCZ, ...
    TT_PDO, ...
    'intersection');

valid_sync = ...
    isfinite(TT.SSS) & ...
    isfinite(TT.ITCZ) & ...
    isfinite(TT.PDO);

TT = TT(valid_sync,:);

fecha = TT.Properties.RowTimes;

SSS_raw  = TT.SSS;
ITCZ_raw = TT.ITCZ;
PDO_raw  = TT.PDO;

n = height(TT);

fprintf('Complete synchronized months = %d\n',n);

fprintf('Period = %s to %s\n', ...
    datestr(fecha(1),'mmm-yyyy'), ...
    datestr(fecha(end),'mmm-yyyy'));

expected_dates = ...
    (datetime(2014,1,1):calmonths(1):datetime(2019,12,1))';

missing_dates = setdiff(expected_dates,fecha);

fprintf('Missing synchronized months = %d\n', ...
    numel(missing_dates));

if n ~= 72
    error('Expected 72 synchronized months; obtained %d.',n);
end

if ~isempty(missing_dates)
    error('There are missing months in synchronized series.');
end

%% ========================================================================
% 17. DESEASONALIZATION
% ========================================================================

fprintf('\n============================================================\n');
fprintf('DESEASONALIZATION\n');
fprintf('============================================================\n');

month_number = month(fecha);

SSS_anom  = NaN(n,1);
ITCZ_anom = NaN(n,1);

SSS_clim  = NaN(12,1);
ITCZ_clim = NaN(12,1);

for m = 1:12

    ii = month_number == m;

    SSS_clim(m) = mean(SSS_raw(ii),'omitnan');
    ITCZ_clim(m) = mean(ITCZ_raw(ii),'omitnan');

    SSS_anom(ii) = ...
        SSS_raw(ii)-SSS_clim(m);

    ITCZ_anom(ii) = ...
        ITCZ_raw(ii)-ITCZ_clim(m);

end

% PDO is already an anomaly/index series
PDO_anom = PDO_raw;

fprintf('Mean SSS anomaly = %.10f\n', ...
    mean(SSS_anom,'omitnan'));

fprintf('Mean ITCZ anomaly = %.10f\n', ...
    mean(ITCZ_anom,'omitnan'));

%% ========================================================================
% 18. DETRENDED SERIES
% ========================================================================

SSS_dt  = detrend(SSS_anom);
ITCZ_dt = detrend(ITCZ_anom);
PDO_dt  = detrend(PDO_anom);

%% ========================================================================
% 19. LAG-1 AUTOCORRELATION
% NO LOCAL FUNCTIONS
% ========================================================================

fprintf('\n============================================================\n');
fprintf('LAG-1 AUTOCORRELATION\n');
fprintf('============================================================\n');

% SSS
x1 = SSS_anom(1:end-1);
x2 = SSS_anom(2:end);

good = isfinite(x1) & isfinite(x2);

r1_SSS = corr( ...
    x1(good), ...
    x2(good), ...
    'Type','Pearson');

% ITCZ
x1 = ITCZ_anom(1:end-1);
x2 = ITCZ_anom(2:end);

good = isfinite(x1) & isfinite(x2);

r1_ITCZ = corr( ...
    x1(good), ...
    x2(good), ...
    'Type','Pearson');

% PDO
x1 = PDO_anom(1:end-1);
x2 = PDO_anom(2:end);

good = isfinite(x1) & isfinite(x2);

r1_PDO = corr( ...
    x1(good), ...
    x2(good), ...
    'Type','Pearson');

fprintf('SSS  r1 = %.6f\n',r1_SSS);
fprintf('ITCZ r1 = %.6f\n',r1_ITCZ);
fprintf('PDO  r1 = %.6f\n',r1_PDO);

%% ========================================================================
% 20. EFFECTIVE SAMPLE SIZE
%
% n_eff = n * (1-r1x*r1y)/(1+r1x*r1y)
% ========================================================================

prod_SI = r1_SSS*r1_ITCZ;

neff_SI = ...
    n*(1-prod_SI)/(1+prod_SI);

neff_SI = max(3,min(n,neff_SI));

prod_SP = r1_SSS*r1_PDO;

neff_SP = ...
    n*(1-prod_SP)/(1+prod_SP);

neff_SP = max(3,min(n,neff_SP));

prod_IP = r1_ITCZ*r1_PDO;

neff_IP = ...
    n*(1-prod_IP)/(1+prod_IP);

neff_IP = max(3,min(n,neff_IP));

fprintf('\nNominal n = %d\n',n);

fprintf('Effective n SSS-ITCZ = %.2f\n',neff_SI);
fprintf('Effective n SSS-PDO  = %.2f\n',neff_SP);
fprintf('Effective n ITCZ-PDO = %.2f\n',neff_IP);

%% ========================================================================
% 21. RAW RELATIONSHIPS
% ========================================================================

fprintf('\n============================================================\n');
fprintf('RAW MONTHLY RELATIONSHIPS\n');
fprintf('============================================================\n');

% -------------------------------------------------------------------------
% RAW SSS vs ITCZ
% -------------------------------------------------------------------------

[r_RAW_SI,p_RAW_SI] = corr( ...
    SSS_raw, ...
    ITCZ_raw, ...
    'Type','Pearson');

x1 = SSS_raw(1:end-1);
x2 = SSS_raw(2:end);

r1_SSS_raw = corr(x1,x2,'Type','Pearson');

x1 = ITCZ_raw(1:end-1);
x2 = ITCZ_raw(2:end);

r1_ITCZ_raw = corr(x1,x2,'Type','Pearson');

neff_RAW_SI = ...
    n*(1-r1_SSS_raw*r1_ITCZ_raw) / ...
    (1+r1_SSS_raw*r1_ITCZ_raw);

neff_RAW_SI = max(3,min(n,neff_RAW_SI));

df = neff_RAW_SI-2;

tstat = ...
    r_RAW_SI*sqrt(df/(1-r_RAW_SI^2));

pEff_RAW_SI = ...
    2*tcdf(-abs(tstat),df);

coef_RAW_SI = polyfit(ITCZ_raw,SSS_raw,1);

fprintf('\nSSS vs ITCZ\n');
fprintf('N = %d\n',n);
fprintf('r = %.6f\n',r_RAW_SI);
fprintf('conventional p = %.8f\n',p_RAW_SI);
fprintf('effective n = %.2f\n',neff_RAW_SI);
fprintf('adjusted p = %.8f\n',pEff_RAW_SI);
fprintf('slope = %.8f\n',coef_RAW_SI(1));

% -------------------------------------------------------------------------
% RAW SSS vs PDO
% -------------------------------------------------------------------------

[r_RAW_SP,p_RAW_SP] = corr( ...
    SSS_raw, ...
    PDO_raw, ...
    'Type','Pearson');

x1 = PDO_raw(1:end-1);
x2 = PDO_raw(2:end);

r1_PDO_raw = corr(x1,x2,'Type','Pearson');

neff_RAW_SP = ...
    n*(1-r1_SSS_raw*r1_PDO_raw) / ...
    (1+r1_SSS_raw*r1_PDO_raw);

neff_RAW_SP = max(3,min(n,neff_RAW_SP));

df = neff_RAW_SP-2;

tstat = ...
    r_RAW_SP*sqrt(df/(1-r_RAW_SP^2));

pEff_RAW_SP = ...
    2*tcdf(-abs(tstat),df);

coef_RAW_SP = polyfit(PDO_raw,SSS_raw,1);

fprintf('\nSSS vs PDO\n');
fprintf('N = %d\n',n);
fprintf('r = %.6f\n',r_RAW_SP);
fprintf('conventional p = %.8f\n',p_RAW_SP);
fprintf('effective n = %.2f\n',neff_RAW_SP);
fprintf('adjusted p = %.8f\n',pEff_RAW_SP);
fprintf('slope = %.8f\n',coef_RAW_SP(1));

% -------------------------------------------------------------------------
% RAW ITCZ vs PDO
% -------------------------------------------------------------------------

[r_RAW_IP,p_RAW_IP] = corr( ...
    ITCZ_raw, ...
    PDO_raw, ...
    'Type','Pearson');

neff_RAW_IP = ...
    n*(1-r1_ITCZ_raw*r1_PDO_raw) / ...
    (1+r1_ITCZ_raw*r1_PDO_raw);

neff_RAW_IP = max(3,min(n,neff_RAW_IP));

df = neff_RAW_IP-2;

tstat = ...
    r_RAW_IP*sqrt(df/(1-r_RAW_IP^2));

pEff_RAW_IP = ...
    2*tcdf(-abs(tstat),df);

coef_RAW_IP = polyfit(PDO_raw,ITCZ_raw,1);

fprintf('\nITCZ vs PDO\n');
fprintf('N = %d\n',n);
fprintf('r = %.6f\n',r_RAW_IP);
fprintf('conventional p = %.8f\n',p_RAW_IP);
fprintf('effective n = %.2f\n',neff_RAW_IP);
fprintf('adjusted p = %.8f\n',pEff_RAW_IP);
fprintf('slope = %.8f\n',coef_RAW_IP(1));

%% ========================================================================
% 22. PRIMARY DESEASONALIZED RELATIONSHIPS
% ========================================================================

fprintf('\n============================================================\n');
fprintf('PRIMARY RESULTS - DESEASONALIZED SERIES\n');
fprintf('============================================================\n');

% -------------------------------------------------------------------------
% SSS vs ITCZ
% -------------------------------------------------------------------------

[r_SI,p_SI] = corr( ...
    SSS_anom, ...
    ITCZ_anom, ...
    'Type','Pearson');

df_SI = neff_SI-2;

t_SI = ...
    r_SI*sqrt(df_SI/(1-r_SI^2));

pEff_SI = ...
    2*tcdf(-abs(t_SI),df_SI);

coef_SI = polyfit(ITCZ_anom,SSS_anom,1);

fprintf('\nSSS vs ITCZ\n');
fprintf('N = %d\n',n);
fprintf('r = %.6f\n',r_SI);
fprintf('conventional p = %.8f\n',p_SI);
fprintf('effective n = %.2f\n',neff_SI);
fprintf('adjusted p = %.8f\n',pEff_SI);
fprintf('slope = %.8f\n',coef_SI(1));

% -------------------------------------------------------------------------
% SSS vs PDO
% -------------------------------------------------------------------------

[r_SP,p_SP] = corr( ...
    SSS_anom, ...
    PDO_anom, ...
    'Type','Pearson');

df_SP = neff_SP-2;

t_SP = ...
    r_SP*sqrt(df_SP/(1-r_SP^2));

pEff_SP = ...
    2*tcdf(-abs(t_SP),df_SP);

coef_SP = polyfit(PDO_anom,SSS_anom,1);

fprintf('\nSSS vs PDO\n');
fprintf('N = %d\n',n);
fprintf('r = %.6f\n',r_SP);
fprintf('conventional p = %.8f\n',p_SP);
fprintf('effective n = %.2f\n',neff_SP);
fprintf('adjusted p = %.8f\n',pEff_SP);
fprintf('slope = %.8f\n',coef_SP(1));

% -------------------------------------------------------------------------
% ITCZ vs PDO
% -------------------------------------------------------------------------

[r_IP,p_IP] = corr( ...
    ITCZ_anom, ...
    PDO_anom, ...
    'Type','Pearson');

df_IP = neff_IP-2;

t_IP = ...
    r_IP*sqrt(df_IP/(1-r_IP^2));

pEff_IP = ...
    2*tcdf(-abs(t_IP),df_IP);

coef_IP = polyfit(PDO_anom,ITCZ_anom,1);

fprintf('\nITCZ vs PDO\n');
fprintf('N = %d\n',n);
fprintf('r = %.6f\n',r_IP);
fprintf('conventional p = %.8f\n',p_IP);
fprintf('effective n = %.2f\n',neff_IP);
fprintf('adjusted p = %.8f\n',pEff_IP);
fprintf('slope = %.8f\n',coef_IP(1));

%% ========================================================================
% 23. DETRENDED SENSITIVITY
% ========================================================================

fprintf('\n============================================================\n');
fprintf('DETRENDED SENSITIVITY\n');
fprintf('============================================================\n');

% -------------------------------------------------------------------------
% Calculate lag-1 correlations of detrended series
% -------------------------------------------------------------------------

a = SSS_dt(1:end-1);
b = SSS_dt(2:end);

r1_SSS_dt = corr(a,b,'Type','Pearson');

a = ITCZ_dt(1:end-1);
b = ITCZ_dt(2:end);

r1_ITCZ_dt = corr(a,b,'Type','Pearson');

a = PDO_dt(1:end-1);
b = PDO_dt(2:end);

r1_PDO_dt = corr(a,b,'Type','Pearson');

% -------------------------------------------------------------------------
% SSS vs ITCZ
% -------------------------------------------------------------------------

[r_SI_dt,p_SI_dt] = corr( ...
    SSS_dt,ITCZ_dt, ...
    'Type','Pearson');

neff_SI_dt = ...
    n*(1-r1_SSS_dt*r1_ITCZ_dt) / ...
    (1+r1_SSS_dt*r1_ITCZ_dt);

neff_SI_dt = max(3,min(n,neff_SI_dt));

df = neff_SI_dt-2;

tstat = ...
    r_SI_dt*sqrt(df/(1-r_SI_dt^2));

pEff_SI_dt = ...
    2*tcdf(-abs(tstat),df);

fprintf('\nSSS vs ITCZ\n');
fprintf('r = %.6f\n',r_SI_dt);
fprintf('conventional p = %.8f\n',p_SI_dt);
fprintf('effective n = %.2f\n',neff_SI_dt);
fprintf('adjusted p = %.8f\n',pEff_SI_dt);

% -------------------------------------------------------------------------
% SSS vs PDO
% -------------------------------------------------------------------------

[r_SP_dt,p_SP_dt] = corr( ...
    SSS_dt,PDO_dt, ...
    'Type','Pearson');

neff_SP_dt = ...
    n*(1-r1_SSS_dt*r1_PDO_dt) / ...
    (1+r1_SSS_dt*r1_PDO_dt);

neff_SP_dt = max(3,min(n,neff_SP_dt));

df = neff_SP_dt-2;

tstat = ...
    r_SP_dt*sqrt(df/(1-r_SP_dt^2));

pEff_SP_dt = ...
    2*tcdf(-abs(tstat),df);

fprintf('\nSSS vs PDO\n');
fprintf('r = %.6f\n',r_SP_dt);
fprintf('conventional p = %.8f\n',p_SP_dt);
fprintf('effective n = %.2f\n',neff_SP_dt);
fprintf('adjusted p = %.8f\n',pEff_SP_dt);

% -------------------------------------------------------------------------
% ITCZ vs PDO
% -------------------------------------------------------------------------

[r_IP_dt,p_IP_dt] = corr( ...
    ITCZ_dt,PDO_dt, ...
    'Type','Pearson');

neff_IP_dt = ...
    n*(1-r1_ITCZ_dt*r1_PDO_dt) / ...
    (1+r1_ITCZ_dt*r1_PDO_dt);

neff_IP_dt = max(3,min(n,neff_IP_dt));

df = neff_IP_dt-2;

tstat = ...
    r_IP_dt*sqrt(df/(1-r_IP_dt^2));

pEff_IP_dt = ...
    2*tcdf(-abs(tstat),df);

fprintf('\nITCZ vs PDO\n');
fprintf('r = %.6f\n',r_IP_dt);
fprintf('conventional p = %.8f\n',p_IP_dt);
fprintf('effective n = %.2f\n',neff_IP_dt);
fprintf('adjusted p = %.8f\n',pEff_IP_dt);

%% ========================================================================
% 24. AUTOCORRELATION FUNCTIONS
% NO LOCAL FUNCTIONS
% ========================================================================

acfMaxLag = min(24,n-1);

acf_lags = (0:acfMaxLag)';

acf_SSS = NaN(acfMaxLag+1,1);
acf_ITCZ = NaN(acfMaxLag+1,1);
acf_PDO = NaN(acfMaxLag+1,1);

acf_SSS(1) = 1;
acf_ITCZ(1) = 1;
acf_PDO(1) = 1;

for L = 1:acfMaxLag

    % SSS
    a = SSS_anom(1:end-L);
    b = SSS_anom(1+L:end);

    good = isfinite(a) & isfinite(b);

    acf_SSS(L+1) = ...
        corr(a(good),b(good),'Type','Pearson');

    % ITCZ
    a = ITCZ_anom(1:end-L);
    b = ITCZ_anom(1+L:end);

    good = isfinite(a) & isfinite(b);

    acf_ITCZ(L+1) = ...
        corr(a(good),b(good),'Type','Pearson');

    % PDO
    a = PDO_anom(1:end-L);
    b = PDO_anom(1+L:end);

    good = isfinite(a) & isfinite(b);

    acf_PDO(L+1) = ...
        corr(a(good),b(good),'Type','Pearson');

end

acf_limit = 1.96/sqrt(n);

fprintf('\nApproximate 95%% white-noise ACF bound = +/- %.4f\n', ...
    acf_limit);

%% ========================================================================
% 25. LAGGED SENSITIVITY
%
% lag > 0:
% climate variable leads SSS.
%
% lag < 0:
% SSS leads climate variable.
%
% NO LOCAL FUNCTIONS.
% ========================================================================

fprintf('\n============================================================\n');
fprintf('LAGGED SENSITIVITY: -12 TO +12 MONTHS\n');
fprintf('============================================================\n');

lags = (-maxLag:maxLag)';
nl = numel(lags);

N_ITCZ_SSS = NaN(nl,1);
R_ITCZ_SSS = NaN(nl,1);
P_ITCZ_SSS = NaN(nl,1);
NEFF_ITCZ_SSS = NaN(nl,1);
PEFF_ITCZ_SSS = NaN(nl,1);

N_PDO_SSS = NaN(nl,1);
R_PDO_SSS = NaN(nl,1);
P_PDO_SSS = NaN(nl,1);
NEFF_PDO_SSS = NaN(nl,1);
PEFF_PDO_SSS = NaN(nl,1);

for k = 1:nl

    L = lags(k);

    % =====================================================================
    % ITCZ vs SSS
    % =====================================================================

    if L > 0

        x = ITCZ_anom(1:end-L);
        y = SSS_anom(1+L:end);

    elseif L < 0

        LL = abs(L);

        x = ITCZ_anom(1+LL:end);
        y = SSS_anom(1:end-LL);

    else

        x = ITCZ_anom;
        y = SSS_anom;

    end

    good = isfinite(x) & isfinite(y);

    x = x(good);
    y = y(good);

    nn = numel(x);

    if nn >= 6

        [rr,pp] = corr(x,y,'Type','Pearson');

        xa = x(1:end-1);
        xb = x(2:end);

        r1x = corr(xa,xb,'Type','Pearson');

        ya = y(1:end-1);
        yb = y(2:end);

        r1y = corr(ya,yb,'Type','Pearson');

        ne = ...
            nn*(1-r1x*r1y) / ...
            (1+r1x*r1y);

        ne = max(3,min(nn,ne));

        df = ne-2;

        tt = rr*sqrt(df/(1-rr^2));

        pe = 2*tcdf(-abs(tt),df);

        N_ITCZ_SSS(k) = nn;
        R_ITCZ_SSS(k) = rr;
        P_ITCZ_SSS(k) = pp;
        NEFF_ITCZ_SSS(k) = ne;
        PEFF_ITCZ_SSS(k) = pe;

    end

    % =====================================================================
    % PDO vs SSS
    % =====================================================================

    if L > 0

        x = PDO_anom(1:end-L);
        y = SSS_anom(1+L:end);

    elseif L < 0

        LL = abs(L);

        x = PDO_anom(1+LL:end);
        y = SSS_anom(1:end-LL);

    else

        x = PDO_anom;
        y = SSS_anom;

    end

    good = isfinite(x) & isfinite(y);

    x = x(good);
    y = y(good);

    nn = numel(x);

    if nn >= 6

        [rr,pp] = corr(x,y,'Type','Pearson');

        xa = x(1:end-1);
        xb = x(2:end);

        r1x = corr(xa,xb,'Type','Pearson');

        ya = y(1:end-1);
        yb = y(2:end);

        r1y = corr(ya,yb,'Type','Pearson');

        ne = ...
            nn*(1-r1x*r1y) / ...
            (1+r1x*r1y);

        ne = max(3,min(nn,ne));

        df = ne-2;

        tt = rr*sqrt(df/(1-rr^2));

        pe = 2*tcdf(-abs(tt),df);

        N_PDO_SSS(k) = nn;
        R_PDO_SSS(k) = rr;
        P_PDO_SSS(k) = pp;
        NEFF_PDO_SSS(k) = ne;
        PEFF_PDO_SSS(k) = pe;

    end

end

%% ========================================================================
% 26. STRONGEST EXPLORATORY LAGS
% ========================================================================

[~,i_ITCZ] = max(abs(R_ITCZ_SSS));

[~,i_PDO] = max(abs(R_PDO_SSS));

fprintf('\nStrongest exploratory lagged relationships:\n');

fprintf(['ITCZ-SSS: lag = %+d months; r = %.4f; ' ...
    'n_eff = %.2f; p_eff = %.6f\n'], ...
    lags(i_ITCZ), ...
    R_ITCZ_SSS(i_ITCZ), ...
    NEFF_ITCZ_SSS(i_ITCZ), ...
    PEFF_ITCZ_SSS(i_ITCZ));

fprintf(['PDO-SSS: lag = %+d months; r = %.4f; ' ...
    'n_eff = %.2f; p_eff = %.6f\n'], ...
    lags(i_PDO), ...
    R_PDO_SSS(i_PDO), ...
    NEFF_PDO_SSS(i_PDO), ...
    PEFF_PDO_SSS(i_PDO));

%% ========================================================================
% 27. EXPORT LAG TABLE
% ========================================================================

LagTable = table( ...
    lags, ...
    N_ITCZ_SSS, ...
    R_ITCZ_SSS, ...
    P_ITCZ_SSS, ...
    NEFF_ITCZ_SSS, ...
    PEFF_ITCZ_SSS, ...
    N_PDO_SSS, ...
    R_PDO_SSS, ...
    P_PDO_SSS, ...
    NEFF_PDO_SSS, ...
    PEFF_PDO_SSS, ...
    'VariableNames',{ ...
    'Lag_months', ...
    'N_ITCZ_SSS', ...
    'r_ITCZ_SSS', ...
    'p_ITCZ_SSS', ...
    'neff_ITCZ_SSS', ...
    'pEff_ITCZ_SSS', ...
    'N_PDO_SSS', ...
    'r_PDO_SSS', ...
    'p_PDO_SSS', ...
    'neff_PDO_SSS', ...
    'pEff_PDO_SSS'});

writetable( ...
    LagTable, ...
    fullfile(outdir,'R2C11_lagged_sensitivity.csv'));

%% ========================================================================
% 28. EXPORT MONTHLY SERIES
% ========================================================================

MonthlySeries = table( ...
    fecha, ...
    SSS_raw, ...
    ITCZ_raw, ...
    PDO_raw, ...
    SSS_anom, ...
    ITCZ_anom, ...
    PDO_anom, ...
    SSS_dt, ...
    ITCZ_dt, ...
    PDO_dt, ...
    'VariableNames',{ ...
    'Date', ...
    'SSS', ...
    'ITCZ_latitude', ...
    'PDO', ...
    'SSS_anomaly', ...
    'ITCZ_anomaly', ...
    'PDO_anomaly', ...
    'SSS_detrended', ...
    'ITCZ_detrended', ...
    'PDO_detrended'});

writetable( ...
    MonthlySeries, ...
    fullfile(outdir,'R2C11_monthly_series.csv'));

%% ========================================================================
% 29. EXPORT MONTHLY CLIMATOLOGIES
% ========================================================================

Month = (1:12)';

MonthlyClimatology = table( ...
    Month, ...
    SSS_clim, ...
    ITCZ_clim);

writetable( ...
    MonthlyClimatology, ...
    fullfile(outdir,'R2C11_monthly_climatologies.csv'));

%% ========================================================================
% 30. EXPORT SUMMARY TABLE
% ========================================================================

Analysis = [ ...
    "Raw SSS-ITCZ"
    "Raw SSS-PDO"
    "Raw ITCZ-PDO"
    "Deseasonalized SSS-ITCZ"
    "Deseasonalized SSS-PDO"
    "Deseasonalized ITCZ-PDO"
    "Detrended SSS-ITCZ"
    "Detrended SSS-PDO"
    "Detrended ITCZ-PDO"];

N_summary = [ ...
    n
    n
    n
    n
    n
    n
    n
    n
    n];

R_summary = [ ...
    r_RAW_SI
    r_RAW_SP
    r_RAW_IP
    r_SI
    r_SP
    r_IP
    r_SI_dt
    r_SP_dt
    r_IP_dt];

P_summary = [ ...
    p_RAW_SI
    p_RAW_SP
    p_RAW_IP
    p_SI
    p_SP
    p_IP
    p_SI_dt
    p_SP_dt
    p_IP_dt];

NEff_summary = [ ...
    neff_RAW_SI
    neff_RAW_SP
    neff_RAW_IP
    neff_SI
    neff_SP
    neff_IP
    neff_SI_dt
    neff_SP_dt
    neff_IP_dt];

PEff_summary = [ ...
    pEff_RAW_SI
    pEff_RAW_SP
    pEff_RAW_IP
    pEff_SI
    pEff_SP
    pEff_IP
    pEff_SI_dt
    pEff_SP_dt
    pEff_IP_dt];

SummaryTable = table( ...
    Analysis, ...
    N_summary, ...
    R_summary, ...
    P_summary, ...
    NEff_summary, ...
    PEff_summary, ...
    'VariableNames',{ ...
    'Analysis', ...
    'N', ...
    'r', ...
    'p_conventional', ...
    'N_effective', ...
    'p_effective'});

writetable( ...
    SummaryTable, ...
    fullfile(outdir,'R2C11_summary_statistics.csv'));

fprintf('\n============================================================\n');
fprintf('SUMMARY TABLE\n');
fprintf('============================================================\n');

disp(SummaryTable);

%% ========================================================================
% 31. FIGURE 1 - TIME SERIES
% ========================================================================

fig1 = figure( ...
    'Color','w', ...
    'Units','centimeters', ...
    'Position',[2 2 18 18]);

tiledlayout( ...
    3,1, ...
    'TileSpacing','compact', ...
    'Padding','compact');

ax1 = nexttile;

plot(fecha,SSS_anom,'k-','LineWidth',1.3);
hold on;
yline(0,'--');

ylabel('SSS anomaly');
grid on;
box on;

text(0.01,0.90,'A', ...
    'Units','normalized', ...
    'FontWeight','bold');

ax2 = nexttile;

plot(fecha,ITCZ_anom,'k-','LineWidth',1.3);
hold on;
yline(0,'--');

ylabel('ITCZ anomaly (°)');
grid on;
box on;

text(0.01,0.90,'B', ...
    'Units','normalized', ...
    'FontWeight','bold');

ax3 = nexttile;

plot(fecha,PDO_anom,'k-','LineWidth',1.3);
hold on;
yline(0,'--');

ylabel('PDO index');
xlabel('Time');

grid on;
box on;

text(0.01,0.90,'C', ...
    'Units','normalized', ...
    'FontWeight','bold');

linkaxes([ax1 ax2 ax3],'x');

set([ax1 ax2 ax3], ...
    'FontName','Arial', ...
    'FontSize',10, ...
    'TickDir','out');

exportgraphics( ...
    fig1, ...
    fullfile(outdir,'R2C11_Figure1_TimeSeries.png'), ...
    'Resolution',600);

exportgraphics( ...
    fig1, ...
    fullfile(outdir,'R2C11_Figure1_TimeSeries.pdf'), ...
    'ContentType','vector');

%% ========================================================================
% 32. FIGURE 2 - PRIMARY RELATIONSHIPS
% ========================================================================

fig2 = figure( ...
    'Color','w', ...
    'Units','centimeters', ...
    'Position',[2 2 18 7]);

tiledlayout( ...
    1,3, ...
    'TileSpacing','compact', ...
    'Padding','compact');

% -------------------------------------------------------------------------
% A. ITCZ vs SSS
% -------------------------------------------------------------------------

nexttile;

scatter(ITCZ_anom,SSS_anom,25,'filled');
hold on;

xx = linspace(min(ITCZ_anom),max(ITCZ_anom),100);

yy = coef_SI(2) + coef_SI(1)*xx;

plot(xx,yy,'k-','LineWidth',1.3);

xlabel('ITCZ anomaly (°)');
ylabel('SSS anomaly');

title(sprintf( ...
    'r = %.2f, p_{eff} = %.3f', ...
    r_SI,pEff_SI));

grid on;
box on;

text(0.03,0.93,'A', ...
    'Units','normalized', ...
    'FontWeight','bold');

% -------------------------------------------------------------------------
% B. PDO vs SSS
% -------------------------------------------------------------------------

nexttile;

scatter(PDO_anom,SSS_anom,25,'filled');
hold on;

xx = linspace(min(PDO_anom),max(PDO_anom),100);

yy = coef_SP(2) + coef_SP(1)*xx;

plot(xx,yy,'k-','LineWidth',1.3);

xlabel('PDO index');
ylabel('SSS anomaly');

title(sprintf( ...
    'r = %.2f, p_{eff} = %.3f', ...
    r_SP,pEff_SP));

grid on;
box on;

text(0.03,0.93,'B', ...
    'Units','normalized', ...
    'FontWeight','bold');

% -------------------------------------------------------------------------
% C. PDO vs ITCZ
% -------------------------------------------------------------------------

nexttile;

scatter(PDO_anom,ITCZ_anom,25,'filled');
hold on;

xx = linspace(min(PDO_anom),max(PDO_anom),100);

yy = coef_IP(2) + coef_IP(1)*xx;

plot(xx,yy,'k-','LineWidth',1.3);

xlabel('PDO index');
ylabel('ITCZ anomaly (°)');

title(sprintf( ...
    'r = %.2f, p_{eff} = %.3f', ...
    r_IP,pEff_IP));

grid on;
box on;

text(0.03,0.93,'C', ...
    'Units','normalized', ...
    'FontWeight','bold');

set(findall(fig2,'Type','axes'), ...
    'FontName','Arial', ...
    'FontSize',9, ...
    'TickDir','out');

exportgraphics( ...
    fig2, ...
    fullfile(outdir,'R2C11_Figure2_PrimaryRelationships.png'), ...
    'Resolution',600);

exportgraphics( ...
    fig2, ...
    fullfile(outdir,'R2C11_Figure2_PrimaryRelationships.pdf'), ...
    'ContentType','vector');

%% ========================================================================
% 33. FIGURE 3 - AUTOCORRELATION
% ========================================================================

fig3 = figure( ...
    'Color','w', ...
    'Units','centimeters', ...
    'Position',[2 2 18 7]);

tiledlayout( ...
    1,3, ...
    'TileSpacing','compact', ...
    'Padding','compact');

% SSS
nexttile;

stem(acf_lags,acf_SSS,'filled','LineWidth',1);

hold on;

yline(acf_limit,'--');
yline(-acf_limit,'--');
yline(0,'-');

xlabel('Lag (months)');
ylabel('Autocorrelation');
title('SSS');

xlim([-0.5 acfMaxLag+0.5]);
ylim([-0.6 1.05]);

grid on;
box on;

text(0.03,0.93,'A', ...
    'Units','normalized', ...
    'FontWeight','bold');

% ITCZ
nexttile;

stem(acf_lags,acf_ITCZ,'filled','LineWidth',1);

hold on;

yline(acf_limit,'--');
yline(-acf_limit,'--');
yline(0,'-');

xlabel('Lag (months)');
ylabel('Autocorrelation');
title('ITCZ');

xlim([-0.5 acfMaxLag+0.5]);
ylim([-0.6 1.05]);

grid on;
box on;

text(0.03,0.93,'B', ...
    'Units','normalized', ...
    'FontWeight','bold');

% PDO
nexttile;

stem(acf_lags,acf_PDO,'filled','LineWidth',1);

hold on;

yline(acf_limit,'--');
yline(-acf_limit,'--');
yline(0,'-');

xlabel('Lag (months)');
ylabel('Autocorrelation');
title('PDO');

xlim([-0.5 acfMaxLag+0.5]);
ylim([-0.6 1.05]);

grid on;
box on;

text(0.03,0.93,'C', ...
    'Units','normalized', ...
    'FontWeight','bold');

set(findall(fig3,'Type','axes'), ...
    'FontName','Arial', ...
    'FontSize',9, ...
    'TickDir','out');

exportgraphics( ...
    fig3, ...
    fullfile(outdir,'R2C11_Figure3_ACF.png'), ...
    'Resolution',600);

exportgraphics( ...
    fig3, ...
    fullfile(outdir,'R2C11_Figure3_ACF.pdf'), ...
    'ContentType','vector');

%% ========================================================================
% 34. FIGURE 4 - LAGGED SENSITIVITY
% ========================================================================

fig4 = figure( ...
    'Color','w', ...
    'Units','centimeters', ...
    'Position',[2 2 18 8]);

tiledlayout( ...
    1,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

nexttile;

plot( ...
    lags, ...
    R_ITCZ_SSS, ...
    '-o', ...
    'LineWidth',1.3, ...
    'MarkerSize',4);

hold on;

xline(0,'--');
yline(0,'-');

xlabel('Lag (months)');
ylabel('Pearson r');
title('ITCZ vs SSS');

grid on;
box on;

text(0.03,0.93,'A', ...
    'Units','normalized', ...
    'FontWeight','bold');

nexttile;

plot( ...
    lags, ...
    R_PDO_SSS, ...
    '-o', ...
    'LineWidth',1.3, ...
    'MarkerSize',4);

hold on;

xline(0,'--');
yline(0,'-');

xlabel('Lag (months)');
ylabel('Pearson r');
title('PDO vs SSS');

grid on;
box on;

text(0.03,0.93,'B', ...
    'Units','normalized', ...
    'FontWeight','bold');

set(findall(fig4,'Type','axes'), ...
    'FontName','Arial', ...
    'FontSize',10, ...
    'TickDir','out');

exportgraphics( ...
    fig4, ...
    fullfile(outdir,'R2C11_Figure4_LagSensitivity.png'), ...
    'Resolution',600);

exportgraphics( ...
    fig4, ...
    fullfile(outdir,'R2C11_Figure4_LagSensitivity.pdf'), ...
    'ContentType','vector');

%% ========================================================================
% 35. SAVE WORKSPACE
% ========================================================================

save( ...
    fullfile(outdir,'R2C11_complete_analysis.mat'));

%% ========================================================================
% 36. FINAL SUMMARY
% ========================================================================

fprintf('\n============================================================\n');
fprintf('FINAL SUMMARY\n');
fprintf('============================================================\n');

fprintf('\nPeriod = %s to %s\n', ...
    datestr(fecha(1),'mmm-yyyy'), ...
    datestr(fecha(end),'mmm-yyyy'));

fprintf('Nominal n = %d months\n',n);

fprintf('\nLAG-1 AUTOCORRELATION\n');

fprintf('SSS  = %.4f\n',r1_SSS);
fprintf('ITCZ = %.4f\n',r1_ITCZ);
fprintf('PDO  = %.4f\n',r1_PDO);

fprintf('\nPRIMARY DESEASONALIZED RESULTS\n');

fprintf(['SSS-ITCZ: r = %.4f; conventional p = %.6f; ' ...
    'n_eff = %.2f; adjusted p = %.6f\n'], ...
    r_SI,p_SI,neff_SI,pEff_SI);

fprintf(['SSS-PDO : r = %.4f; conventional p = %.6f; ' ...
    'n_eff = %.2f; adjusted p = %.6f\n'], ...
    r_SP,p_SP,neff_SP,pEff_SP);

fprintf(['ITCZ-PDO: r = %.4f; conventional p = %.6f; ' ...
    'n_eff = %.2f; adjusted p = %.6f\n'], ...
    r_IP,p_IP,neff_IP,pEff_IP);

fprintf('\nDETRENDED SENSITIVITY\n');

fprintf(['SSS-ITCZ: r = %.4f; n_eff = %.2f; ' ...
    'adjusted p = %.6f\n'], ...
    r_SI_dt,neff_SI_dt,pEff_SI_dt);

fprintf(['SSS-PDO : r = %.4f; n_eff = %.2f; ' ...
    'adjusted p = %.6f\n'], ...
    r_SP_dt,neff_SP_dt,pEff_SP_dt);

fprintf(['ITCZ-PDO: r = %.4f; n_eff = %.2f; ' ...
    'adjusted p = %.6f\n'], ...
    r_IP_dt,neff_IP_dt,pEff_IP_dt);

fprintf('\nSTRONGEST EXPLORATORY LAGS\n');

fprintf(['ITCZ-SSS: lag %+d months; r = %.4f; ' ...
    'n_eff = %.2f; p_eff = %.6f\n'], ...
    lags(i_ITCZ), ...
    R_ITCZ_SSS(i_ITCZ), ...
    NEFF_ITCZ_SSS(i_ITCZ), ...
    PEFF_ITCZ_SSS(i_ITCZ));

fprintf(['PDO-SSS: lag %+d months; r = %.4f; ' ...
    'n_eff = %.2f; p_eff = %.6f\n'], ...
    lags(i_PDO), ...
    R_PDO_SSS(i_PDO), ...
    NEFF_PDO_SSS(i_PDO), ...
    PEFF_PDO_SSS(i_PDO));

fprintf('\nOUTPUT DIRECTORY:\n%s\n',outdir);

fprintf('\nCreated files:\n');
fprintf('R2C11_monthly_series.csv\n');
fprintf('R2C11_monthly_climatologies.csv\n');
fprintf('R2C11_summary_statistics.csv\n');
fprintf('R2C11_lagged_sensitivity.csv\n');
fprintf('R2C11_Figure1_TimeSeries.png/pdf\n');
fprintf('R2C11_Figure2_PrimaryRelationships.png/pdf\n');
fprintf('R2C11_Figure3_ACF.png/pdf\n');
fprintf('R2C11_Figure4_LagSensitivity.png/pdf\n');
fprintf('R2C11_complete_analysis.mat\n');

fprintf('\n============================================================\n');
fprintf('ANALYSIS COMPLETED SUCCESSFULLY\n');
fprintf('============================================================\n');

%% ========================================================================
% REVIEWER 2 - COMMENT 11
% ADDITIONAL SUPPLEMENTARY FIGURES
%
% Run AFTER the completed R2_C11 analysis.
%
% Uses variables already calculated:
% fecha
% SSS_raw, ITCZ_raw, PDO_raw
% SSS_anom, ITCZ_anom, PDO_anom
% r_SI, r_SP, r_IP
% neff_SI, neff_SP, neff_IP
% pEff_SI, pEff_SP, pEff_IP
% coef_SI, coef_SP, coef_IP
% acf_lags, acf_SSS, acf_ITCZ, acf_PDO
% acf_limit
% outdir
% ========================================================================

fprintf('\n============================================================\n');
fprintf('CREATING SUPPLEMENTARY FIGURES\n');
fprintf('============================================================\n');

%% ========================================================================
% SUPPLEMENTARY FIGURE S1
%
% A-C = original monthly series
% D-F = relationships after removal of seasonal cycle
% ========================================================================

figS1 = figure( ...
    'Color','w', ...
    'Units','centimeters', ...
    'Position',[2 2 19 23]);

tl = tiledlayout( ...
    3,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

%% ------------------------------------------------------------------------
% A. MONTHLY SSS
% -------------------------------------------------------------------------

ax1 = nexttile;

plot( ...
    fecha, ...
    SSS_raw, ...
    'k-', ...
    'LineWidth',1.4);

ylabel('SSS');
title('Gulf-entrance SSS');

grid on;
box on;

text( ...
    0.02,0.92,'A', ...
    'Units','normalized', ...
    'FontWeight','bold', ...
    'FontSize',12);

%% ------------------------------------------------------------------------
% B. MONTHLY ITCZ LATITUDE
% -------------------------------------------------------------------------

ax2 = nexttile;

plot( ...
    fecha, ...
    ITCZ_raw, ...
    'k-', ...
    'LineWidth',1.4);

ylabel('ITCZ latitude (°N)');
title('ITCZ precipitation centroid');

grid on;
box on;

text( ...
    0.02,0.92,'B', ...
    'Units','normalized', ...
    'FontWeight','bold', ...
    'FontSize',12);

%% ------------------------------------------------------------------------
% C. MONTHLY PDO
% -------------------------------------------------------------------------

ax3 = nexttile;

plot( ...
    fecha, ...
    PDO_raw, ...
    'k-', ...
    'LineWidth',1.4);

hold on;

yline(0,'--');

ylabel('PDO index');
title('Pacific Decadal Oscillation');

grid on;
box on;

text( ...
    0.02,0.92,'C', ...
    'Units','normalized', ...
    'FontWeight','bold', ...
    'FontSize',12);

%% ------------------------------------------------------------------------
% D. DESEASONALIZED ITCZ vs SSS
% -------------------------------------------------------------------------

ax4 = nexttile;

scatter( ...
    ITCZ_anom, ...
    SSS_anom, ...
    28, ...
    'filled');

hold on;

xx = linspace( ...
    min(ITCZ_anom), ...
    max(ITCZ_anom), ...
    100);

yy = coef_SI(2) + coef_SI(1)*xx;

plot( ...
    xx,yy, ...
    'k-', ...
    'LineWidth',1.4);

xlabel('ITCZ anomaly (°)');
ylabel('SSS anomaly');

title(sprintf( ...
    'r = %.2f; n_{eff} = %.1f; p_{eff} = %.3f', ...
    r_SI,neff_SI,pEff_SI));

grid on;
box on;

text( ...
    0.02,0.92,'D', ...
    'Units','normalized', ...
    'FontWeight','bold', ...
    'FontSize',12);

%% ------------------------------------------------------------------------
% E. PDO vs DESEASONALIZED SSS
% -------------------------------------------------------------------------

ax5 = nexttile;

scatter( ...
    PDO_anom, ...
    SSS_anom, ...
    28, ...
    'filled');

hold on;

xx = linspace( ...
    min(PDO_anom), ...
    max(PDO_anom), ...
    100);

yy = coef_SP(2) + coef_SP(1)*xx;

plot( ...
    xx,yy, ...
    'k-', ...
    'LineWidth',1.4);

xlabel('PDO index');
ylabel('SSS anomaly');

title(sprintf( ...
    'r = %.2f; n_{eff} = %.1f; p_{eff} = %.3f', ...
    r_SP,neff_SP,pEff_SP));

grid on;
box on;

text( ...
    0.02,0.92,'E', ...
    'Units','normalized', ...
    'FontWeight','bold', ...
    'FontSize',12);

%% ------------------------------------------------------------------------
% F. PDO vs DESEASONALIZED ITCZ
% -------------------------------------------------------------------------

ax6 = nexttile;

scatter( ...
    PDO_anom, ...
    ITCZ_anom, ...
    28, ...
    'filled');

hold on;

xx = linspace( ...
    min(PDO_anom), ...
    max(PDO_anom), ...
    100);

yy = coef_IP(2) + coef_IP(1)*xx;

plot( ...
    xx,yy, ...
    'k-', ...
    'LineWidth',1.4);

xlabel('PDO index');
ylabel('ITCZ anomaly (°)');

title(sprintf( ...
    'r = %.2f; n_{eff} = %.1f; p_{eff} = %.3f', ...
    r_IP,neff_IP,pEff_IP));

grid on;
box on;

text( ...
    0.02,0.92,'F', ...
    'Units','normalized', ...
    'FontWeight','bold', ...
    'FontSize',12);

%% ------------------------------------------------------------------------
% FORMATTING
% -------------------------------------------------------------------------

set( ...
    [ax1 ax2 ax3 ax4 ax5 ax6], ...
    'FontName','Arial', ...
    'FontSize',9, ...
    'TickDir','out', ...
    'LineWidth',0.8);

% Same temporal limits for panels A-C
linkaxes([ax1 ax2 ax3],'x');

xlim(ax1,[fecha(1) fecha(end)]);
xlim(ax2,[fecha(1) fecha(end)]);
xlim(ax3,[fecha(1) fecha(end)]);

title(tl, ...
    'Hydroclimatic variability and contemporaneous relationships, 2014–2019', ...
    'FontName','Arial', ...
    'FontSize',11, ...
    'FontWeight','bold');

%% ------------------------------------------------------------------------
% EXPORT S1
% -------------------------------------------------------------------------

exportgraphics( ...
    figS1, ...
    fullfile( ...
        outdir, ...
        'Supplementary_Figure_S1_SSS_ITCZ_PDO.png'), ...
    'Resolution',600);

exportgraphics( ...
    figS1, ...
    fullfile( ...
        outdir, ...
        'Supplementary_Figure_S1_SSS_ITCZ_PDO.pdf'), ...
    'ContentType','vector');

fprintf('\nSupplementary Figure S1 created.\n');

%% ========================================================================
% SUPPLEMENTARY FIGURE S2
% AUTOCORRELATION DIAGNOSTICS
% ========================================================================

figS2 = figure( ...
    'Color','w', ...
    'Units','centimeters', ...
    'Position',[2 2 19 7]);

tl2 = tiledlayout( ...
    1,3, ...
    'TileSpacing','compact', ...
    'Padding','compact');

%% ------------------------------------------------------------------------
% A. SSS
% -------------------------------------------------------------------------

nexttile;

stem( ...
    acf_lags, ...
    acf_SSS, ...
    'filled', ...
    'LineWidth',1);

hold on;

yline(acf_limit,'--');
yline(-acf_limit,'--');
yline(0,'-');

xlabel('Lag (months)');
ylabel('Autocorrelation');
title('SSS');

xlim([-0.5 max(acf_lags)+0.5]);
ylim([-0.6 1.05]);

grid on;
box on;

text( ...
    0.03,0.92,'A', ...
    'Units','normalized', ...
    'FontWeight','bold', ...
    'FontSize',12);

%% ------------------------------------------------------------------------
% B. ITCZ
% -------------------------------------------------------------------------

nexttile;

stem( ...
    acf_lags, ...
    acf_ITCZ, ...
    'filled', ...
    'LineWidth',1);

hold on;

yline(acf_limit,'--');
yline(-acf_limit,'--');
yline(0,'-');

xlabel('Lag (months)');
ylabel('Autocorrelation');
title('ITCZ');

xlim([-0.5 max(acf_lags)+0.5]);
ylim([-0.6 1.05]);

grid on;
box on;

text( ...
    0.03,0.92,'B', ...
    'Units','normalized', ...
    'FontWeight','bold', ...
    'FontSize',12);

%% ------------------------------------------------------------------------
% C. PDO
% -------------------------------------------------------------------------

nexttile;

stem( ...
    acf_lags, ...
    acf_PDO, ...
    'filled', ...
    'LineWidth',1);

hold on;

yline(acf_limit,'--');
yline(-acf_limit,'--');
yline(0,'-');

xlabel('Lag (months)');
ylabel('Autocorrelation');
title('PDO');

xlim([-0.5 max(acf_lags)+0.5]);
ylim([-0.6 1.05]);

grid on;
box on;

text( ...
    0.03,0.92,'C', ...
    'Units','normalized', ...
    'FontWeight','bold', ...
    'FontSize',12);

set( ...
    findall(figS2,'Type','axes'), ...
    'FontName','Arial', ...
    'FontSize',9, ...
    'TickDir','out', ...
    'LineWidth',0.8);

title(tl2, ...
    'Temporal autocorrelation diagnostics', ...
    'FontName','Arial', ...
    'FontSize',11, ...
    'FontWeight','bold');

%% ------------------------------------------------------------------------
% EXPORT S2
% -------------------------------------------------------------------------

exportgraphics( ...
    figS2, ...
    fullfile( ...
        outdir, ...
        'Supplementary_Figure_S2_Autocorrelation.png'), ...
    'Resolution',600);

exportgraphics( ...
    figS2, ...
    fullfile( ...
        outdir, ...
        'Supplementary_Figure_S2_Autocorrelation.pdf'), ...
    'ContentType','vector');

fprintf('Supplementary Figure S2 created.\n');

fprintf('\nFiles saved in:\n%s\n',outdir);

fprintf('\n============================================================\n');
fprintf('SUPPLEMENTARY FIGURES COMPLETED\n');
fprintf('============================================================\n');