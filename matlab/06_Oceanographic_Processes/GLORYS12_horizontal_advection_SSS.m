% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% ========================================================================
% GLORYS12 HORIZONTAL SALINITY ADVECTION AND SMOS-BEC SSS
% Gulf of California entrance
%
% ========================================================================
%
% SCIENTIFIC OBJECTIVE
% -------------------------------------------------------------------------
% Evaluate whether resolved horizontal surface salinity advection can
% contribute to explaining the 2014-2016 SSS freshening observed by
% SMOS-BEC at the entrance of the Gulf of California.
%
% GLORYS12 variables:
%
%   uo = eastward sea-water velocity [m s^-1]
%   vo = northward sea-water velocity [m s^-1]
%   so = sea-water salinity
%
% We calculate:
%
%   Ax = -u dS/dx       zonal salinity advection
%
%   Ay = -v dS/dy       meridional salinity advection
%
%   Ah = Ax + Ay        total resolved horizontal salinity advection
%
%
% SIGN INTERPRETATION
% -------------------------------------------------------------------------
%
% Ax, Ay or Ah < 0
%       -> advective tendency toward LOWER salinity
%       -> "freshening tendency"
%
% Ax, Ay or Ah > 0
%       -> advective tendency toward HIGHER salinity
%       -> "salinifying tendency"
%
%
% IMPORTANT CAUTION
% -------------------------------------------------------------------------
% GLORYS12 fields used here are MONTHLY MEANS.
%
% Therefore this calculation represents:
%
%       RESOLVED MONTHLY-MEAN HORIZONTAL SALINITY ADVECTION
%
% It is NOT a complete salinity budget.
%
% It does not explicitly resolve:
%   - submonthly eddy covariance
%   - vertical advection
%   - vertical mixing
%   - entrainment
%   - river runoff
%   - unresolved diffusion
%   - atmospheric freshwater flux
%
% Consequently:
%
% Significant/negative advection = physically compatible with freshening.
%
% It DOES NOT by itself demonstrate that horizontal advection caused the
% observed SSS anomaly.
%
%
% ANALYSIS REGION
% -------------------------------------------------------------------------
% GLORYS12 downloaded domain:
%
%       20-26 deg N
%       112-105 deg W
%
% Main regional mean:
%
%       Gulf entrance:
%       22-24.5 deg N
%       110-106 deg W
%
%
% PERIOD
% -------------------------------------------------------------------------
% January 2011 - May 2021
%
% Expected common record with SMOS:
%
%       N = 125 months
%
% ========================================================================

clear
clc
close all

rng(12345,'twister');


%% ========================================================================
% 1. PATHS
% ========================================================================

baseDir = getenv('SSS_GOC_DATA_ROOT');

glorysFile = fullfile(...
    baseDir,...
    'GLORYS12_surface_UV_SSS_2011_2021.nc');

sssFile = fullfile(...
    baseDir,...
    'Salinidad_Golfo_2011_2021.csv');


%% ========================================================================
% 2. PARAMETERS
% ========================================================================

% Main Gulf entrance region
latMin = 22.0;
latMax = 24.5;

lonMin = -110;
lonMax = -106;


% Temporal lag analysis
maxLag = 6;


% Moving-block bootstrap
nBoot = 10000;

blockLength = 6;


% Seconds per nominal 30-day month.
%
% IMPORTANT:
% The fundamental advection calculation is performed in salinity units
% per second.
%
% This conversion is ONLY used to express values on an intuitive monthly
% tendency scale.

secondsPerMonth = 30 * 24 * 3600;


%% ========================================================================
% 3. INSPECT NETCDF
% ========================================================================

fprintf('\n=========================================================\n')
fprintf('GLORYS12 FILE INFORMATION\n')
fprintf('=========================================================\n')

ncdisp(glorysFile);


%% ========================================================================
% 4. READ COORDINATES
% ========================================================================

lon = double(ncread(glorysFile,'longitude'));

lat = double(ncread(glorysFile,'latitude'));

depth = double(ncread(glorysFile,'depth'));

timeRaw = double(ncread(glorysFile,'time'));


fprintf('\nLongitude range: %.3f to %.3f\n',...
    min(lon),max(lon));

fprintf('Latitude range: %.3f to %.3f\n',...
    min(lat),max(lat));

fprintf('Depth selected: %.4f m\n',...
    depth(1));


%% ========================================================================
% 5. READ TIME UNITS AUTOMATICALLY
% ========================================================================
%
% We do NOT assume the time units.
%
% Read them directly from NetCDF metadata.

timeUnits = ncreadatt(...
    glorysFile,...
    'time',...
    'units');

fprintf('\nTime units in NetCDF:\n%s\n',timeUnits);


% Extract reference date from strings such as:
%
% "seconds since 1970-01-01 00:00:00"
% "hours since ..."
% "days since ..."

token = regexp(...
    timeUnits,...
    'since\s+(\d{4}-\d{2}-\d{2})',...
    'tokens',...
    'once');


if isempty(token)

    error('Could not identify reference date from NetCDF time units.')

end


referenceDate = datetime(...
    token{1},...
    'InputFormat','yyyy-MM-dd');


if contains(lower(timeUnits),'seconds since')

    timeGL = referenceDate + seconds(timeRaw);

elseif contains(lower(timeUnits),'hours since')

    timeGL = referenceDate + hours(timeRaw);

elseif contains(lower(timeUnits),'days since')

    timeGL = referenceDate + days(timeRaw);

else

    error('Unsupported GLORYS time units.')

end


timeGL = dateshift(...
    timeGL,...
    'start',...
    'month');


fprintf('\nGLORYS12 period:\n')

fprintf('%s to %s\n',...
    datestr(timeGL(1)),...
    datestr(timeGL(end)));

fprintf('N months = %d\n',...
    length(timeGL));


%% ========================================================================
% 6. READ u, v AND SALINITY
% ========================================================================

uRaw = double(ncread(glorysFile,'uo'));

vRaw = double(ncread(glorysFile,'vo'));

sRaw = double(ncread(glorysFile,'so'));


fprintf('\nRaw dimensions:\n')

fprintf('uo: ')
disp(size(uRaw))

fprintf('vo: ')
disp(size(vRaw))

fprintf('so: ')
disp(size(sRaw))


%% ========================================================================
% 7. REMOVE SINGLETON DEPTH DIMENSION
% ========================================================================
%
% Only the uppermost GLORYS12 level was downloaded (~0.494 m).
%
% squeeze removes that singleton depth dimension.

uRaw = squeeze(uRaw);

vRaw = squeeze(vRaw);

sRaw = squeeze(sRaw);


%% ========================================================================
% 8. ENSURE ARRAY ORDER = longitude x latitude x time
% ========================================================================
%
% We determine the dimensions using coordinate lengths rather than blindly
% assuming MATLAB's NetCDF dimension order.

nLon = length(lon);

nLat = length(lat);

nTime = length(timeGL);


sz = size(uRaw);


dimLon = find(sz == nLon,1);

dimLat = find(sz == nLat,1);

dimTime = find(sz == nTime,1);


if isempty(dimLon) || isempty(dimLat) || isempty(dimTime)

    error('Could not identify GLORYS array dimensions automatically.')

end


if length(unique([dimLon dimLat dimTime])) ~= 3

    error('Ambiguous GLORYS dimensions. Inspect size manually.')

end


u = permute(...
    uRaw,...
    [dimLon dimLat dimTime]);


v = permute(...
    vRaw,...
    [dimLon dimLat dimTime]);


S = permute(...
    sRaw,...
    [dimLon dimLat dimTime]);


clear uRaw vRaw sRaw


fprintf('\nReordered dimensions [lon lat time]:\n')
disp(size(S))


%% ========================================================================
% 9. CONVERT LONGITUDE IF NECESSARY
% ========================================================================

if any(lon > 180)

    lon(lon > 180) = ...
        lon(lon > 180) - 360;

    [lon,orderLon] = sort(lon);

    u = u(orderLon,:,:);
    v = v(orderLon,:,:);
    S = S(orderLon,:,:);

end


%% ========================================================================
% 10. GRID GEOMETRY
% ========================================================================
%
% Salinity gradients must be calculated with PHYSICAL distances in meters.
%
% A degree of longitude is not the same physical distance as a degree of
% latitude.
%
% Approximation:
%
% dy = R dphi
%
% dx = R cos(phi) dlambda

R = 6371000;   % Earth radius [m]


% Grid spacing in radians

dLonRad = deg2rad(mean(diff(lon)));

dLatRad = deg2rad(mean(diff(lat)));


% Meridional grid spacing [m]

dy = R * abs(dLatRad);


% Zonal spacing varies with latitude

dx = ...
    R * cosd(lat(:)) * abs(dLonRad);


fprintf('\nApproximate grid spacing:\n')

fprintf('dy = %.2f km\n',...
    dy/1000);

fprintf('dx range = %.2f - %.2f km\n',...
    min(dx)/1000,...
    max(dx)/1000);


%% ========================================================================
% 11. CALCULATE SALINITY GRADIENTS
% ========================================================================
%
% We calculate:
%
%       dS/dx [salinity units m^-1]
%       dS/dy [salinity units m^-1]
%
% Central differences are used for interior cells.
%
% Forward/backward differences are used at the boundaries.
%
% IMPORTANT:
% NaNs over land naturally propagate into the gradient calculations.

dSdx = NaN(size(S));

dSdy = NaN(size(S));


for t = 1:nTime


    St = S(:,:,t);


    % ================================================================
    % ZONAL GRADIENT dS/dx
    % ================================================================

    for j = 1:nLat


        dxj = dx(j);


        % Interior points: central difference

        dSdx(2:end-1,j,t) = ...
            (St(3:end,j) - St(1:end-2,j)) ./ ...
            (2*dxj);


        % Western boundary: forward difference

        dSdx(1,j,t) = ...
            (St(2,j) - St(1,j)) ./ dxj;


        % Eastern boundary: backward difference

        dSdx(end,j,t) = ...
            (St(end,j) - St(end-1,j)) ./ dxj;

    end


    % ================================================================
    % MERIDIONAL GRADIENT dS/dy
    % ================================================================

    dSdy(:,2:end-1,t) = ...
        (St(:,3:end) - St(:,1:end-2)) ./ ...
        (2*dy);


    dSdy(:,1,t) = ...
        (St(:,2) - St(:,1)) ./ dy;


    dSdy(:,end,t) = ...
        (St(:,end) - St(:,end-1)) ./ dy;

end


%% ========================================================================
% 12. HORIZONTAL SALINITY ADVECTION
% ========================================================================
%
% Salinity conservation contains:
%
%       -u dS/dx - v dS/dy
%
%
% Define:
%
% Ax = zonal component
%
% Ay = meridional component
%
% Ah = total horizontal component
%
%
% Units:
%
% velocity        = m s^-1
% salinity grad.  = salinity m^-1
%
% Therefore:
%
% advection       = salinity s^-1

Ax_sec = ...
    -u .* dSdx;


Ay_sec = ...
    -v .* dSdy;


Ah_sec = ...
    Ax_sec + Ay_sec;


%% ========================================================================
% 13. CONVERT TO APPROXIMATE SALINITY UNITS PER MONTH
% ========================================================================
%
% This conversion is useful for interpretation and plotting.
%
% Fundamental calculations above remain salinity s^-1.

Ax = ...
    Ax_sec * secondsPerMonth;


Ay = ...
    Ay_sec * secondsPerMonth;


Ah = ...
    Ah_sec * secondsPerMonth;


%% ========================================================================
% 14. SELECT MAIN ENTRANCE REGION
% ========================================================================

iLon = ...
    lon >= lonMin & ...
    lon <= lonMax;


iLat = ...
    lat >= latMin & ...
    lat <= latMax;


lonR = lon(iLon);

latR = lat(iLat);


AxR = Ax(iLon,iLat,:);

AyR = Ay(iLon,iLat,:);

AhR = Ah(iLon,iLat,:);


uR = u(iLon,iLat,:);

vR = v(iLon,iLat,:);

SR = S(iLon,iLat,:);

dSdxR = dSdx(iLon,iLat,:);

dSdyR = dSdy(iLon,iLat,:);


%% ========================================================================
% 15. AREA WEIGHTS
% ========================================================================

wLat = cosd(latR(:));


W = repmat(...
    wLat',...
    length(lonR),...
    1);


%% ========================================================================
% 16. REGIONAL MONTHLY MEANS
% ========================================================================

Ax_mean = NaN(nTime,1);

Ay_mean = NaN(nTime,1);

Ah_mean = NaN(nTime,1);

u_mean = NaN(nTime,1);

v_mean = NaN(nTime,1);

S_mean = NaN(nTime,1);

dSdx_mean = NaN(nTime,1);

dSdy_mean = NaN(nTime,1);


for t = 1:nTime


    % ---------------- AX ----------------

    tmp = AxR(:,:,t);

    valid = isfinite(tmp);

    Ax_mean(t) = ...
        sum(tmp(valid).*W(valid),'omitnan') / ...
        sum(W(valid),'omitnan');


    % ---------------- AY ----------------

    tmp = AyR(:,:,t);

    valid = isfinite(tmp);

    Ay_mean(t) = ...
        sum(tmp(valid).*W(valid),'omitnan') / ...
        sum(W(valid),'omitnan');


    % ---------------- AH ----------------

    tmp = AhR(:,:,t);

    valid = isfinite(tmp);

    Ah_mean(t) = ...
        sum(tmp(valid).*W(valid),'omitnan') / ...
        sum(W(valid),'omitnan');


    % ---------------- U ----------------

    tmp = uR(:,:,t);

    valid = isfinite(tmp);

    u_mean(t) = ...
        sum(tmp(valid).*W(valid),'omitnan') / ...
        sum(W(valid),'omitnan');


    % ---------------- V ----------------

    tmp = vR(:,:,t);

    valid = isfinite(tmp);

    v_mean(t) = ...
        sum(tmp(valid).*W(valid),'omitnan') / ...
        sum(W(valid),'omitnan');


    % ---------------- SALINITY ----------------

    tmp = SR(:,:,t);

    valid = isfinite(tmp);

    S_mean(t) = ...
        sum(tmp(valid).*W(valid),'omitnan') / ...
        sum(W(valid),'omitnan');


    % ---------------- dS/dx ----------------

    tmp = dSdxR(:,:,t);

    valid = isfinite(tmp);

    dSdx_mean(t) = ...
        sum(tmp(valid).*W(valid),'omitnan') / ...
        sum(W(valid),'omitnan');


    % ---------------- dS/dy ----------------

    tmp = dSdyR(:,:,t);

    valid = isfinite(tmp);

    dSdy_mean(t) = ...
        sum(tmp(valid).*W(valid),'omitnan') / ...
        sum(W(valid),'omitnan');

end


%% ========================================================================
% 17. CALCULATE MONTHLY CLIMATOLOGIES AND ANOMALIES
% ========================================================================
%
% WHY REMOVE THE SEASONAL CYCLE?
%
% Circulation and salinity gradients both have strong seasonality.
%
% We want to know whether 2014-2016 differed from what is NORMAL for the
% corresponding calendar month.
%
%
% anomaly =
%
% observed monthly value
% -
% climatological value for that calendar month

monthID = month(timeGL);


Ax_anom = NaN(size(Ax));

Ay_anom = NaN(size(Ay));

Ah_anom = NaN(size(Ah));


u_anom = NaN(size(u));

v_anom = NaN(size(v));

S_anom_GL = NaN(size(S));


dSdx_anom = NaN(size(dSdx));

dSdy_anom = NaN(size(dSdy));


for m = 1:12


    idx = monthID == m;


    % Climatological spatial fields

    Ax_clim = mean(...
        Ax(:,:,idx),...
        3,...
        'omitnan');


    Ay_clim = mean(...
        Ay(:,:,idx),...
        3,...
        'omitnan');


    Ah_clim = mean(...
        Ah(:,:,idx),...
        3,...
        'omitnan');


    u_clim = mean(...
        u(:,:,idx),...
        3,...
        'omitnan');


    v_clim = mean(...
        v(:,:,idx),...
        3,...
        'omitnan');


    S_clim = mean(...
        S(:,:,idx),...
        3,...
        'omitnan');


    dSdx_clim = mean(...
        dSdx(:,:,idx),...
        3,...
        'omitnan');


    dSdy_clim = mean(...
        dSdy(:,:,idx),...
        3,...
        'omitnan');


    % Subtract climatology from each corresponding month

    indices = find(idx);


    for k = 1:length(indices)


        t = indices(k);


        Ax_anom(:,:,t) = ...
            Ax(:,:,t) - Ax_clim;


        Ay_anom(:,:,t) = ...
            Ay(:,:,t) - Ay_clim;


        Ah_anom(:,:,t) = ...
            Ah(:,:,t) - Ah_clim;


        u_anom(:,:,t) = ...
            u(:,:,t) - u_clim;


        v_anom(:,:,t) = ...
            v(:,:,t) - v_clim;


        S_anom_GL(:,:,t) = ...
            S(:,:,t) - S_clim;


        dSdx_anom(:,:,t) = ...
            dSdx(:,:,t) - dSdx_clim;


        dSdy_anom(:,:,t) = ...
            dSdy(:,:,t) - dSdy_clim;

    end

end


%% ========================================================================
% 18. REGIONAL MONTHLY ANOMALIES
% ========================================================================

AxR_anom = Ax_anom(iLon,iLat,:);

AyR_anom = Ay_anom(iLon,iLat,:);

AhR_anom = Ah_anom(iLon,iLat,:);


uR_anom = u_anom(iLon,iLat,:);

vR_anom = v_anom(iLon,iLat,:);


dSdxR_anom = dSdx_anom(iLon,iLat,:);

dSdyR_anom = dSdy_anom(iLon,iLat,:);


Ax_reg_anom = NaN(nTime,1);

Ay_reg_anom = NaN(nTime,1);

Ah_reg_anom = NaN(nTime,1);


u_reg_anom = NaN(nTime,1);

v_reg_anom = NaN(nTime,1);


dSdx_reg_anom = NaN(nTime,1);

dSdy_reg_anom = NaN(nTime,1);


for t = 1:nTime


    VARIABLES = {...
        AxR_anom(:,:,t),...
        AyR_anom(:,:,t),...
        AhR_anom(:,:,t),...
        uR_anom(:,:,t),...
        vR_anom(:,:,t),...
        dSdxR_anom(:,:,t),...
        dSdyR_anom(:,:,t)};


    outputs = NaN(7,1);


    for q = 1:7


        tmp = VARIABLES{q};

        valid = isfinite(tmp);


        outputs(q) = ...
            sum(tmp(valid).*W(valid),'omitnan') / ...
            sum(W(valid),'omitnan');

    end


    Ax_reg_anom(t) = outputs(1);

    Ay_reg_anom(t) = outputs(2);

    Ah_reg_anom(t) = outputs(3);

    u_reg_anom(t) = outputs(4);

    v_reg_anom(t) = outputs(5);

    dSdx_reg_anom(t) = outputs(6);

    dSdy_reg_anom(t) = outputs(7);

end


%% ========================================================================
% 19. DEFINE 2014-2016 EVENT
% ========================================================================

event = ...
    timeGL >= datetime(2014,1,1) & ...
    timeGL <= datetime(2016,12,31);


%% ========================================================================
% 20. 2014-2016 SPATIAL MEAN ANOMALY MAPS
% ========================================================================
%
% These maps answer:
%
% WHERE did advection favor freshening?
%
% A negative value means an anomalous advective tendency toward lower
% salinity.

Ax_event = ...
    mean(...
    Ax_anom(:,:,event),...
    3,...
    'omitnan');


Ay_event = ...
    mean(...
    Ay_anom(:,:,event),...
    3,...
    'omitnan');


Ah_event = ...
    mean(...
    Ah_anom(:,:,event),...
    3,...
    'omitnan');


v_event = ...
    mean(...
    v_anom(:,:,event),...
    3,...
    'omitnan');


u_event = ...
    mean(...
    u_anom(:,:,event),...
    3,...
    'omitnan');


dSdy_event = ...
    mean(...
    dSdy(:,:,event),...
    3,...
    'omitnan');


dSdyAnom_event = ...
    mean(...
    dSdy_anom(:,:,event),...
    3,...
    'omitnan');


S_event_anom = ...
    mean(...
    S_anom_GL(:,:,event),...
    3,...
    'omitnan');


%% ========================================================================
% 21. REGIONAL 2014-2016 MEANS
% ========================================================================

eventAx = ...
    mean(Ax_reg_anom(event),'omitnan');


eventAy = ...
    mean(Ay_reg_anom(event),'omitnan');


eventAh = ...
    mean(Ah_reg_anom(event),'omitnan');


fprintf('\n=========================================================\n')
fprintf('2014-2016 REGIONAL ADVECTION ANOMALIES\n')
fprintf('=========================================================\n')


fprintf('Zonal advection anomaly Ax = %.6f salinity/month\n',...
    eventAx);


fprintf('Meridional advection anomaly Ay = %.6f salinity/month\n',...
    eventAy);


fprintf('Total horizontal anomaly Ah = %.6f salinity/month\n',...
    eventAh);


fprintf('\nINTERPRETATION:\n')


if eventAy < 0

    fprintf(['The meridional component produced an anomalous tendency ' ...
        'toward LOWER salinity during 2014-2016.\n']);

else

    fprintf(['The meridional component did not produce a regional ' ...
        'freshening tendency during 2014-2016.\n']);

end


if eventAx > 0 && eventAy < 0

    fprintf(['Zonal and meridional advection acted in opposite ' ...
        'directions, indicating compensation between components.\n']);

end


%% ========================================================================
% 22. YEAR-BY-YEAR: 2014, 2015, 2016
% ========================================================================

yearsEvent = (2014:2016)';


annualAx = NaN(3,1);

annualAy = NaN(3,1);

annualAh = NaN(3,1);

annualU = NaN(3,1);

annualV = NaN(3,1);

annualGradY = NaN(3,1);


for i = 1:3


    yy = yearsEvent(i);


    idx = year(timeGL) == yy;


    annualAx(i) = ...
        mean(Ax_reg_anom(idx),'omitnan');


    annualAy(i) = ...
        mean(Ay_reg_anom(idx),'omitnan');


    annualAh(i) = ...
        mean(Ah_reg_anom(idx),'omitnan');


    annualU(i) = ...
        mean(u_reg_anom(idx),'omitnan');


    annualV(i) = ...
        mean(v_reg_anom(idx),'omitnan');


    annualGradY(i) = ...
        mean(dSdy_reg_anom(idx),'omitnan');

end


AnnualTable = table(...
    yearsEvent,...
    annualAx,...
    annualAy,...
    annualAh,...
    annualU,...
    annualV,...
    annualGradY);


AnnualTable.Properties.VariableNames = {...
    'Year',...
    'Ax_anomaly',...
    'Ay_anomaly',...
    'Ah_anomaly',...
    'u_anomaly',...
    'v_anomaly',...
    'dSdy_anomaly'};


fprintf('\n=========================================================\n')
fprintf('ANNUAL ADVECTION: 2014-2016\n')
fprintf('=========================================================\n')

disp(AnnualTable)


%% ========================================================================
% 23. FRACTION OF OCEAN CELLS WITH NEGATIVE MERIDIONAL ADVECTION
% ========================================================================
%
% This asks whether the negative regional Ay value comes from:
%
% A) a spatially widespread signal
%
% or
%
% B) only a few extreme grid cells.

AyEventRegion = ...
    Ay_event(iLon,iLat);


validOcean = ...
    isfinite(AyEventRegion);


negativeOcean = ...
    AyEventRegion < 0 & ...
    validOcean;


fractionNegative = ...
    sum(negativeOcean(:)) / ...
    sum(validOcean(:));


fprintf('\n=========================================================\n')
fprintf('SPATIAL EXTENT OF MERIDIONAL FRESHENING TENDENCY\n')
fprintf('=========================================================\n')


fprintf(['Fraction of valid ocean cells with Ay anomaly < 0 = ' ...
    '%.2f %%\n'],...
    fractionNegative*100);


%% ========================================================================
% 24. LONGITUDINAL SECTORS
% ========================================================================
%
% Determine where the meridional freshening tendency is strongest.
%
% Sectors:
%
%       110-109 W
%       109-108 W
%       108-107 W
%       107-106 W

lonEdges = ...
    [-110 -109 -108 -107 -106];


nLonBands = ...
    length(lonEdges)-1;


Ay_lonBand = ...
    NaN(nLonBands,1);


for b = 1:nLonBands


    if b < nLonBands

        idxLonBand = ...
            lonR >= lonEdges(b) & ...
            lonR < lonEdges(b+1);

    else

        idxLonBand = ...
            lonR >= lonEdges(b) & ...
            lonR <= lonEdges(b+1);

    end


    tmp = ...
        AyEventRegion(idxLonBand,:);


    Wtmp = ...
        W(idxLonBand,:);


    valid = ...
        isfinite(tmp);


    Ay_lonBand(b) = ...
        sum(tmp(valid).*Wtmp(valid),'omitnan') / ...
        sum(Wtmp(valid),'omitnan');

end


LonBandTable = table(...
    lonEdges(1:end-1)',...
    lonEdges(2:end)',...
    Ay_lonBand);


LonBandTable.Properties.VariableNames = {...
    'LonWest',...
    'LonEast',...
    'Ay_anomaly'};


fprintf('\n=========================================================\n')
fprintf('MERIDIONAL ADVECTION BY LONGITUDE BAND\n')
fprintf('=========================================================\n')

disp(LonBandTable)


%% ========================================================================
% 25. LATITUDINAL SECTORS
% ========================================================================

latEdges = ...
    [22 22.5 23 23.5 24 24.5];


nLatBands = ...
    length(latEdges)-1;


Ay_latBand = ...
    NaN(nLatBands,1);


for b = 1:nLatBands


    if b < nLatBands

        idxLatBand = ...
            latR >= latEdges(b) & ...
            latR < latEdges(b+1);

    else

        idxLatBand = ...
            latR >= latEdges(b) & ...
            latR <= latEdges(b+1);

    end


    tmp = ...
        AyEventRegion(:,idxLatBand);


    Wtmp = ...
        W(:,idxLatBand);


    valid = ...
        isfinite(tmp);


    Ay_latBand(b) = ...
        sum(tmp(valid).*Wtmp(valid),'omitnan') / ...
        sum(Wtmp(valid),'omitnan');

end


LatBandTable = table(...
    latEdges(1:end-1)',...
    latEdges(2:end)',...
    Ay_latBand);


LatBandTable.Properties.VariableNames = {...
    'LatSouth',...
    'LatNorth',...
    'Ay_anomaly'};


fprintf('\n=========================================================\n')
fprintf('MERIDIONAL ADVECTION BY LATITUDE BAND\n')
fprintf('=========================================================\n')

disp(LatBandTable)


%% ========================================================================
% 26. CENTER OF NEGATIVE MERIDIONAL CONTRIBUTIONS
% ========================================================================
%
% This is NOT a geographical "center of the current".
%
% It is simply the weighted spatial centroid of grid cells where the
% 2014-2016 Ay anomaly is negative.
%
% The magnitude |Ay| is used as the weight.
%
% This helps locate the spatial core of the negative contribution.

[LONR,LATR] = ...
    ndgrid(lonR,latR);


negativeMask = ...
    isfinite(AyEventRegion) & ...
    AyEventRegion < 0;


negativeWeight = ...
    abs(AyEventRegion);


negativeWeight(~negativeMask) = NaN;


centroidLon = ...
    sum(...
    LONR(negativeMask).*negativeWeight(negativeMask),...
    'omitnan') / ...
    sum(negativeWeight(negativeMask),'omitnan');


centroidLat = ...
    sum(...
    LATR(negativeMask).*negativeWeight(negativeMask),...
    'omitnan') / ...
    sum(negativeWeight(negativeMask),'omitnan');


fprintf('\n=========================================================\n')
fprintf('CENTER OF NEGATIVE Ay CONTRIBUTIONS\n')
fprintf('=========================================================\n')


fprintf('Longitude = %.3f deg\n',...
    centroidLon);


fprintf('Latitude = %.3f deg\n',...
    centroidLat);


fprintf(['NOTE: This is a weighted centroid of negative Ay anomalies, ' ...
    'not a current trajectory or water-mass origin.\n']);


%% ========================================================================
% 27. DIAGNOSE WHY Ay IS NEGATIVE
% ========================================================================
%
% Ay = -v dS/dy
%
% Therefore a negative Ay can arise from different combinations.
%
%
% CASE 1:
%
% v > 0        northward flow
% dS/dy > 0    salinity increases northward
%
% -v*dSdy < 0
%
% -> northward flow transports relatively fresher southern water
%    toward saltier northern water.
%
%
% CASE 2:
%
% v < 0        southward flow
% dS/dy < 0    salinity decreases northward
%
% -v*dSdy < 0
%
% -> also gives negative Ay, but the physical interpretation differs.
%
%
% Therefore we MUST inspect v and dS/dy separately before claiming
% "northward transport of fresher water".

vEventRegion = ...
    mean(...
    vR(:,:,event),...
    3,...
    'omitnan');


dSdyEventRegion = ...
    mean(...
    dSdyR(:,:,event),...
    3,...
    'omitnan');


% Focus specifically on cells where Ay anomaly is negative

maskAyNegative = ...
    isfinite(AyEventRegion) & ...
    AyEventRegion < 0 & ...
    isfinite(vEventRegion) & ...
    isfinite(dSdyEventRegion);


northwardPositiveGradient = ...
    maskAyNegative & ...
    vEventRegion > 0 & ...
    dSdyEventRegion > 0;


southwardNegativeGradient = ...
    maskAyNegative & ...
    vEventRegion < 0 & ...
    dSdyEventRegion < 0;


Nnegative = ...
    sum(maskAyNegative(:));


fractionNorthward = ...
    sum(northwardPositiveGradient(:)) / ...
    Nnegative;


fractionSouthward = ...
    sum(southwardNegativeGradient(:)) / ...
    Nnegative;


fprintf('\n=========================================================\n')
fprintf('PHYSICAL SIGN DIAGNOSIS OF NEGATIVE Ay CELLS\n')
fprintf('=========================================================\n')


fprintf(['Negative Ay cells with v>0 and dS/dy>0: ' ...
    '%.2f %%\n'],...
    fractionNorthward*100);


fprintf(['Negative Ay cells with v<0 and dS/dy<0: ' ...
    '%.2f %%\n'],...
    fractionSouthward*100);


fprintf('\nINTERPRETATION:\n')


if fractionNorthward > fractionSouthward

    fprintf(['The dominant sign combination is consistent with ' ...
        'northward flow acting on a salinity field that becomes saltier ' ...
        'toward the north. This is physically compatible with northward ' ...
        'advection of relatively fresher water.\n']);

else

    fprintf(['The dominant sign combination is NOT simple northward ' ...
        'transport across a positive meridional salinity gradient. ' ...
        'Avoid describing the mechanism as northward transport of ' ...
        'fresher water without further examination.\n']);

end


%% ========================================================================
% 28. READ SMOS-BEC
% ========================================================================

T = readtable(sssFile);


latSSS = double(T.Latitud);

lonSSS = double(T.Longitud);

sssSMOS = double(T.Salinidad);


if isdatetime(T.Tiempo)

    timeSMOSraw = T.Tiempo;

else

    try

        timeSMOSraw = datetime(...
            T.Tiempo,...
            'InputFormat','dd-MMM-yyyy',...
            'Locale','en_US');

    catch

        timeSMOSraw = datetime(T.Tiempo);

    end

end


timeSMOSraw = ...
    dateshift(...
    timeSMOSraw,...
    'start',...
    'month');


%% ========================================================================
% 29. MONTHLY REGIONAL SMOS SSS
% ========================================================================

idxSMOSregion = ...
    latSSS >= latMin & ...
    latSSS <= latMax & ...
    lonSSS >= lonMin & ...
    lonSSS <= lonMax & ...
    isfinite(sssSMOS);


monthsSMOS = ...
    unique(timeSMOSraw(idxSMOSregion));


SMOSmonthly = ...
    NaN(length(monthsSMOS),1);


for i = 1:length(monthsSMOS)


    idx = ...
        idxSMOSregion & ...
        timeSMOSraw == monthsSMOS(i);


    values = ...
        sssSMOS(idx);


    lats = ...
        latSSS(idx);


    valid = ...
        isfinite(values) & ...
        isfinite(lats);


    values = values(valid);

    lats = lats(valid);


    weights = ...
        cosd(lats);


    SMOSmonthly(i) = ...
        sum(values.*weights,'omitnan') / ...
        sum(weights,'omitnan');

end


%% ========================================================================
% 30. SYNCHRONIZE SMOS AND GLORYS
% ========================================================================

[commonTime,idxGL,idxSMOS] = ...
    intersect(...
    timeGL,...
    monthsSMOS);


SMOScommon = ...
    SMOSmonthly(idxSMOS);


AhCommon = ...
    Ah_reg_anom(idxGL);


AxCommon = ...
    Ax_reg_anom(idxGL);


AyCommon = ...
    Ay_reg_anom(idxGL);


fprintf('\n=========================================================\n')
fprintf('COMMON GLORYS-SMOS PERIOD\n')
fprintf('=========================================================\n')


fprintf('%s to %s\n',...
    datestr(commonTime(1)),...
    datestr(commonTime(end)));


fprintf('N months = %d\n',...
    length(commonTime));


%% ========================================================================
% 31. SMOS MONTHLY ANOMALIES
% ========================================================================

SMOSanom = ...
    NaN(size(SMOScommon));


for m = 1:12


    idx = ...
        month(commonTime) == m;


    SMOSanom(idx) = ...
        SMOScommon(idx) - ...
        mean(SMOScommon(idx),'omitnan');

end


%% ========================================================================
% 32. LAG CORRELATION: TOTAL ADVECTION vs SMOS SSS
% ========================================================================
%
% Positive lag means:
%
% advection(t) compared with SSS(t+lag)
%
% Therefore atmospheric/oceanic forcing LEADS SSS.

lags = ...
    (0:maxLag)';


nLag = ...
    length(lags);


Npairs = NaN(nLag,1);

rLag = NaN(nLag,1);

pRaw = NaN(nLag,1);

Neff = NaN(nLag,1);

pEff = NaN(nLag,1);

CI_low = NaN(nLag,1);

CI_high = NaN(nLag,1);


for L = 0:maxLag


    if L == 0

        x = AhCommon;

        y = SMOSanom;

    else

        x = AhCommon(1:end-L);

        y = SMOSanom(1+L:end);

    end


    valid = ...
        isfinite(x) & ...
        isfinite(y);


    x = x(valid);

    y = y(valid);


    N = length(x);


    Npairs(L+1) = N;


    %% Pearson correlation

    [rr,pp] = ...
        corr(...
        x,...
        y,...
        'Type','Pearson',...
        'Rows','complete');


    rLag(L+1) = rr;

    pRaw(L+1) = pp;


    %% Lag-1 autocorrelation

    rhoX = ...
        corr(...
        x(1:end-1),...
        x(2:end),...
        'Rows','complete');


    rhoY = ...
        corr(...
        y(1:end-1),...
        y(2:end),...
        'Rows','complete');


    nEffective = ...
        N * ...
        (1-rhoX*rhoY) / ...
        (1+rhoX*rhoY);


    nEffective = ...
        min(N,max(3,nEffective));


    Neff(L+1) = ...
        nEffective;


    %% p value corrected approximately for autocorrelation

    tStatistic = ...
        rr * ...
        sqrt(...
        (nEffective-2) / ...
        (1-rr^2));


    pEff(L+1) = ...
        2 * tcdf(...
        -abs(tStatistic),...
        nEffective-2);


    %% ================================================================
    % CIRCULAR MOVING-BLOCK BOOTSTRAP
    % ================================================================
    %
    % Unlike ordinary bootstrap, consecutive observations remain together.
    %
    % Circular blocks allow a block beginning near the end of the series
    % to continue from the beginning.
    %
    % This preserves short-term temporal dependence better than resampling
    % individual months.

    bootR = ...
        NaN(nBoot,1);


    nBlocks = ...
        ceil(N/blockLength);


    for b = 1:nBoot


        bootIndex = ...
            zeros(nBlocks*blockLength,1);


        position = 1;


        starts = ...
            randi(N,nBlocks,1);


        for bb = 1:nBlocks


            block = ...
                mod(...
                (starts(bb)-1) + ...
                (0:blockLength-1),...
                N) + 1;


            bootIndex(...
                position:position+blockLength-1) = ...
                block;


            position = ...
                position + blockLength;

        end


        bootIndex = ...
            bootIndex(1:N);


        bootR(b) = ...
            corr(...
            x(bootIndex),...
            y(bootIndex),...
            'Rows','complete');

    end


    CI_low(L+1) = ...
        prctile(bootR,2.5);


    CI_high(L+1) = ...
        prctile(bootR,97.5);

end


%% ========================================================================
% 33. BENJAMINI-HOCHBERG FDR WITHOUT EXTERNAL FUNCTION
% ========================================================================
%
% This is written directly into the script so there is NO bh_fdr
% dependency.

p = pEff;


mTests = ...
    length(p);


[pSorted,sortIndex] = ...
    sort(p);


pAdjustedSorted = ...
    pSorted .* ...
    mTests ./ ...
    (1:mTests)';


for j = mTests-1:-1:1

    pAdjustedSorted(j) = ...
        min(...
        pAdjustedSorted(j),...
        pAdjustedSorted(j+1));

end


pAdjustedSorted(...
    pAdjustedSorted > 1) = 1;


pFDR = ...
    NaN(mTests,1);


pFDR(sortIndex) = ...
    pAdjustedSorted;


%% ========================================================================
% 34. LAG RESULTS TABLE
% ========================================================================

LagResults = table(...
    lags,...
    Npairs,...
    rLag,...
    pRaw,...
    Neff,...
    pEff,...
    pFDR,...
    CI_low,...
    CI_high);


LagResults.Properties.VariableNames = {...
    'Lag_months',...
    'N',...
    'r',...
    'p_raw',...
    'N_effective',...
    'p_autocorrelation',...
    'p_FDR',...
    'Bootstrap_CI_low',...
    'Bootstrap_CI_high'};


fprintf('\n=========================================================\n')
fprintf('TOTAL HORIZONTAL ADVECTION vs SMOS SSS\n')
fprintf('=========================================================\n')

disp(LagResults)


fprintf('\nINTERPRETATION:\n')


if any(pFDR < 0.05)

    fprintf(['At least one lag remains significant after FDR correction. ' ...
        'The temporal association deserves physical examination.\n']);

else

    fprintf(['No lag remains significant after FDR correction. Therefore ' ...
        'there is no robust record-wide statistical relationship between ' ...
        'regional monthly-mean total horizontal advection anomalies and ' ...
        'SMOS SSS anomalies at the tested 0-6 month lags.\n']);

end


%% ========================================================================
% 35. FIGURE 1: ZONAL ADVECTION MAP
% ========================================================================

figure(...
    'Color','w',...
    'Position',[100 100 850 650])


imagesc(...
    lon,...
    lat,...
    Ax_event')


set(gca,'YDir','normal')


colorbar


xlabel('Longitude')

ylabel('Latitude')


title({...
    '2014-2016 zonal salinity-advection anomaly',...
    '-u \partialS/\partialx'})


hold on


rectangle(...
    'Position',...
    [lonMin latMin lonMax-lonMin latMax-latMin],...
    'EdgeColor','k',...
    'LineWidth',2)


plot(...
    centroidLon,...
    centroidLat,...
    'kp',...
    'MarkerSize',13,...
    'MarkerFaceColor','w')


grid on


%% ========================================================================
% 36. FIGURE 2: MERIDIONAL ADVECTION MAP
% ========================================================================

figure(...
    'Color','w',...
    'Position',[100 100 850 650])


imagesc(...
    lon,...
    lat,...
    Ay_event')


set(gca,'YDir','normal')


colorbar


xlabel('Longitude')

ylabel('Latitude')


title({...
    '2014-2016 meridional salinity-advection anomaly',...
    '-v \partialS/\partialy'})


hold on


rectangle(...
    'Position',...
    [lonMin latMin lonMax-lonMin latMax-latMin],...
    'EdgeColor','k',...
    'LineWidth',2)


plot(...
    centroidLon,...
    centroidLat,...
    'kp',...
    'MarkerSize',13,...
    'MarkerFaceColor','w')


grid on


%% ========================================================================
% 37. FIGURE 3: TOTAL HORIZONTAL ADVECTION
% ========================================================================

figure(...
    'Color','w',...
    'Position',[100 100 850 650])


imagesc(...
    lon,...
    lat,...
    Ah_event')


set(gca,'YDir','normal')


colorbar


xlabel('Longitude')

ylabel('Latitude')


title({...
    '2014-2016 total horizontal salinity-advection anomaly',...
    '-u \partialS/\partialx - v \partialS/\partialy'})


hold on


rectangle(...
    'Position',...
    [lonMin latMin lonMax-lonMin latMax-latMin],...
    'EdgeColor','k',...
    'LineWidth',2)


grid on


%% ========================================================================
% 38. FIGURE 4: MERIDIONAL CURRENT ANOMALY
% ========================================================================
%
% Positive = anomalously northward.
%
% Negative = anomalously southward.

figure(...
    'Color','w',...
    'Position',[100 100 850 650])


imagesc(...
    lon,...
    lat,...
    v_event')


set(gca,'YDir','normal')


colorbar


xlabel('Longitude')

ylabel('Latitude')


title(...
    '2014-2016 meridional velocity anomaly')


hold on


rectangle(...
    'Position',...
    [lonMin latMin lonMax-lonMin latMax-latMin],...
    'EdgeColor','k',...
    'LineWidth',2)


grid on


%% ========================================================================
% 39. FIGURE 5: MEAN MERIDIONAL SALINITY GRADIENT
% ========================================================================
%
% Positive dS/dy:
%
% salinity increases toward the north.
%
%
% Negative dS/dy:
%
% salinity decreases toward the north.

figure(...
    'Color','w',...
    'Position',[100 100 850 650])


imagesc(...
    lon,...
    lat,...
    dSdy_event')


set(gca,'YDir','normal')


colorbar


xlabel('Longitude')

ylabel('Latitude')


title(...
    '2014-2016 mean meridional salinity gradient, \partialS/\partialy')


hold on


rectangle(...
    'Position',...
    [lonMin latMin lonMax-lonMin latMax-latMin],...
    'EdgeColor','k',...
    'LineWidth',2)


grid on


%% ========================================================================
% 40. FIGURE 6: GLORYS SALINITY ANOMALY + CURRENT ANOMALY VECTORS
% ========================================================================
%
% THIS IS ONE OF THE MOST IMPORTANT PHYSICAL FIGURES.
%
% Background:
%       mean GLORYS salinity anomaly during 2014-2016
%
% Vectors:
%       anomalous u and v currents
%
% This allows us to visually evaluate whether anomalous circulation is
% directed across the regional salinity anomaly field.

figure(...
    'Color','w',...
    'Position',[100 100 900 700])


imagesc(...
    lon,...
    lat,...
    S_event_anom')


set(gca,'YDir','normal')


colorbar


hold on


[LON,LAT] = ...
    ndgrid(lon,lat);


% Reduce vector density for readability

skip = 4;


quiver(...
    LON(1:skip:end,1:skip:end)',...
    LAT(1:skip:end,1:skip:end)',...
    u_event(1:skip:end,1:skip:end)',...
    v_event(1:skip:end,1:skip:end)',...
    'k')


rectangle(...
    'Position',...
    [lonMin latMin lonMax-lonMin latMax-latMin],...
    'EdgeColor','k',...
    'LineWidth',2)


xlabel('Longitude')

ylabel('Latitude')


title({...
    '2014-2016 GLORYS12 salinity anomalies',...
    'and anomalous surface circulation'})


grid on


%% ========================================================================
% 41. FIGURE 7: MONTHLY REGIONAL ADVECTION ANOMALIES
% ========================================================================

figure(...
    'Color','w',...
    'Position',[100 100 1100 600])


plot(...
    timeGL,...
    Ax_reg_anom,...
    'LineWidth',1.2)


hold on


plot(...
    timeGL,...
    Ay_reg_anom,...
    'LineWidth',1.2)


plot(...
    timeGL,...
    Ah_reg_anom,...
    'LineWidth',1.5)


yline(0,'--')


xline(datetime(2014,1,1),':')

xline(datetime(2016,12,31),':')


legend(...
    'Zonal: -u dS/dx',...
    'Meridional: -v dS/dy',...
    'Total',...
    'Location','best')


xlabel('Time')

ylabel('Salinity tendency per month')


title(...
    'Regional resolved horizontal salinity-advection anomalies')


grid on


%% ========================================================================
% 42. FIGURE 8: ANNUAL 2014-2016 COMPONENTS
% ========================================================================

figure(...
    'Color','w',...
    'Position',[150 150 800 550])


bar(...
    yearsEvent,...
    [annualAx annualAy annualAh],...
    'grouped')


yline(0,'--')


xlabel('Year')

ylabel('Salinity tendency per month')


legend(...
    'Zonal',...
    'Meridional',...
    'Total',...
    'Location','best')


title(...
    'Annual horizontal salinity-advection anomalies')


grid on


%% ========================================================================
% 43. FIGURE 9: LAGGED ADVECTION-SSS CORRELATIONS
% ========================================================================

figure(...
    'Color','w',...
    'Position',[150 150 750 500])


plot(...
    lags,...
    rLag,...
    '-o',...
    'LineWidth',1.5,...
    'MarkerSize',7)


yline(0,'--')


xlabel('Horizontal advection lead (months)')

ylabel('Pearson correlation coefficient (r)')


title(...
    'Total horizontal advection vs SMOS-BEC SSS anomalies')


grid on


%% ========================================================================
% 44. SAVE NUMERICAL RESULTS
% ========================================================================

writetable(...
    AnnualTable,...
    fullfile(...
    baseDir,...
    'GLORYS12_annual_advection_2014_2016.csv'));


writetable(...
    LonBandTable,...
    fullfile(...
    baseDir,...
    'GLORYS12_Ay_longitude_bands.csv'));


writetable(...
    LatBandTable,...
    fullfile(...
    baseDir,...
    'GLORYS12_Ay_latitude_bands.csv'));


writetable(...
    LagResults,...
    fullfile(...
    baseDir,...
    'GLORYS12_advection_SSS_lag_results.csv'));


%% ========================================================================
% 45. SAVE COMPLETE MATLAB WORKSPACE
% ========================================================================

save(...
    fullfile(...
    baseDir,...
    'GLORYS12_horizontal_advection_COMPLETE.mat'),...
    'lon',...
    'lat',...
    'timeGL',...
    'Ax',...
    'Ay',...
    'Ah',...
    'Ax_anom',...
    'Ay_anom',...
    'Ah_anom',...
    'Ax_event',...
    'Ay_event',...
    'Ah_event',...
    'u_event',...
    'v_event',...
    'S_event_anom',...
    'dSdy_event',...
    'AnnualTable',...
    'LonBandTable',...
    'LatBandTable',...
    'LagResults',...
    'centroidLon',...
    'centroidLat',...
    'fractionNegative',...
    'fractionNorthward',...
    'fractionSouthward',...
    '-v7.3');


%% ========================================================================
% 46. FINAL AUTOMATIC SCIENTIFIC SUMMARY
% ========================================================================

fprintf('\n')
fprintf('=========================================================\n')
fprintf('SCIENTIFIC SUMMARY\n')
fprintf('=========================================================\n')


fprintf('\n2014-2016 regional mean anomalies:\n')

fprintf('Ax = %.4f salinity/month\n',eventAx)

fprintf('Ay = %.4f salinity/month\n',eventAy)

fprintf('Ah = %.4f salinity/month\n',eventAh)


fprintf('\nNegative Ay coverage = %.1f %%\n',...
    fractionNegative*100);


fprintf('\nNegative Ay centroid:\n')

fprintf('%.3f deg N, %.3f deg E\n',...
    centroidLat,...
    centroidLon);


fprintf('\n---------------------------------------------------------\n')
fprintf('HOW TO INTERPRET THE RESULT\n')
fprintf('---------------------------------------------------------\n')


if eventAy < 0 && eventAx > 0

    fprintf(['1. Meridional advection favored lower salinity, whereas ' ...
        'zonal advection favored higher salinity.\n'])

    fprintf(['2. Therefore the weak total regional advection anomaly ' ...
        'results partly from compensation between components.\n'])

else

    fprintf(['1. The zonal/meridional decomposition does not show the ' ...
        'expected opposing contributions.\n'])

end


if fractionNorthward > 0.5

    fprintf(['3. Most negative Ay cells are physically consistent with ' ...
        'northward flow across a positive meridional salinity gradient.\n'])

    fprintf(['   This supports interpretation as northward advection of ' ...
        'relatively fresher water, but does not alone prove water-mass ' ...
        'origin.\n'])

else

    fprintf(['3. Negative Ay cannot predominantly be attributed to simple ' ...
        'northward flow across a positive salinity gradient.\n'])

    fprintf(['   Do NOT describe the mechanism as northward transport of ' ...
        'fresher water without additional evidence.\n'])

end


if any(pFDR < 0.05)

    fprintf(['4. Total horizontal advection has at least one robust ' ...
        'lagged statistical relationship with SMOS SSS.\n'])

else

    fprintf(['4. Total horizontal advection does not show a robust ' ...
        'record-wide lagged relationship with SMOS SSS after FDR.\n'])

end


fprintf(['5. Even if the meridional component locally favors freshening, ' ...
    'this analysis does not constitute a complete salinity budget.\n'])


fprintf('\n=========================================================\n')
fprintf('ANALYSIS COMPLETED SUCCESSFULLY\n')
fprintf('=========================================================\n')

%% ========================================================================
% PUBLICATION-QUALITY FIGURES
%
% Replace Sections 35-43 of the original script with this block.
%
% IMPORTANT:
% All calculations remain unchanged.
% This section ONLY improves graphical presentation.
%
% Ax, Ay, Ah:
%   negative = advective freshening tendency
%   positive = advective salinifying tendency
%
% Figures are exported as PNG (600 dpi) and vector PDF.
% ========================================================================


%% ------------------------------------------------------------------------
% GRAPHICAL SETTINGS
% -------------------------------------------------------------------------

figDir = fullfile(baseDir,'Figures_GLORYS12');

if ~exist(figDir,'dir')
    mkdir(figDir)
end


fontName = 'Arial';
fontSize = 11;
lineWidth = 1.1;


% -------------------------------------------------------------------------
% Diverging colormap: blue -> white -> red
%
% We construct it directly so no external package is required.
% -------------------------------------------------------------------------

nColor = 256;

blue = [0.10 0.30 0.80];
white = [1 1 1];
red = [0.80 0.15 0.10];

nHalf = nColor/2;

cmap1 = [...
    linspace(blue(1),white(1),nHalf)',...
    linspace(blue(2),white(2),nHalf)',...
    linspace(blue(3),white(3),nHalf)'];

cmap2 = [...
    linspace(white(1),red(1),nHalf)',...
    linspace(white(2),red(2),nHalf)',...
    linspace(white(3),red(3),nHalf)'];

cmapDiv = [cmap1;cmap2];


% -------------------------------------------------------------------------
% Common symmetric scale for Ax, Ay and Ah.
%
% WHY?
% Using a different color scale for each component can visually exaggerate
% or suppress differences between them.
%
% We use the same absolute limit for all three fields.
% -------------------------------------------------------------------------

allAdv = [...
    Ax_event(:);
    Ay_event(:);
    Ah_event(:)];

advLimit = max(abs(allAdv),[],'omitnan');

fprintf('\nCommon advection color limit = +/- %.3f salinity month^-1\n',...
    advLimit);


%% ========================================================================
% FIGURE S1
% 2014-2016 ZONAL, MERIDIONAL AND TOTAL HORIZONTAL ADVECTION
% ========================================================================

F1 = figure(...
    'Color','w',...
    'Units','centimeters',...
    'Position',[2 2 19 20]);


TL = tiledlayout(...
    3,1,...
    'TileSpacing','compact',...
    'Padding','compact');


% =========================
% (a) ZONAL
% =========================

ax1 = nexttile;

imagesc(lon,lat,Ax_event')

set(gca,'YDir','normal')

axis tight

hold on


% Land/NaN values appear with axes background color
set(gca,'Color',[0.82 0.82 0.82])


colormap(ax1,cmapDiv)

clim([-advLimit advLimit])


cb = colorbar;

cb.Label.String = 'Salinity tendency (month^{-1})';


rectangle(...
    'Position',...
    [lonMin latMin lonMax-lonMin latMax-latMin],...
    'EdgeColor','k',...
    'LineWidth',1.3)


text(...
    0.015,0.95,'(a)',...
    'Units','normalized',...
    'FontWeight','bold',...
    'FontSize',12,...
    'Color','k')


title(...
    'Zonal advection: -u\partialS/\partialx',...
    'FontWeight','normal')


ylabel('Latitude (°N)')


set(gca,...
    'FontName',fontName,...
    'FontSize',fontSize,...
    'LineWidth',lineWidth,...
    'Layer','top',...
    'Box','on')


% =========================
% (b) MERIDIONAL
% =========================

ax2 = nexttile;

imagesc(lon,lat,Ay_event')

set(gca,'YDir','normal')

axis tight

hold on

set(gca,'Color',[0.82 0.82 0.82])

colormap(ax2,cmapDiv)

clim([-advLimit advLimit])


cb = colorbar;

cb.Label.String = 'Salinity tendency (month^{-1})';


rectangle(...
    'Position',...
    [lonMin latMin lonMax-lonMin latMax-latMin],...
    'EdgeColor','k',...
    'LineWidth',1.3)


plot(...
    centroidLon,...
    centroidLat,...
    'kp',...
    'MarkerSize',10,...
    'MarkerFaceColor','w',...
    'LineWidth',1)


text(...
    0.015,0.95,'(b)',...
    'Units','normalized',...
    'FontWeight','bold',...
    'FontSize',12,...
    'Color','k')


title(...
    'Meridional advection: -v\partialS/\partialy',...
    'FontWeight','normal')


ylabel('Latitude (°N)')


set(gca,...
    'FontName',fontName,...
    'FontSize',fontSize,...
    'LineWidth',lineWidth,...
    'Layer','top',...
    'Box','on')


% =========================
% (c) TOTAL
% =========================

ax3 = nexttile;

imagesc(lon,lat,Ah_event')

set(gca,'YDir','normal')

axis tight

hold on

set(gca,'Color',[0.82 0.82 0.82])

colormap(ax3,cmapDiv)

clim([-advLimit advLimit])


cb = colorbar;

cb.Label.String = 'Salinity tendency (month^{-1})';


rectangle(...
    'Position',...
    [lonMin latMin lonMax-lonMin latMax-latMin],...
    'EdgeColor','k',...
    'LineWidth',1.3)


text(...
    0.015,0.95,'(c)',...
    'Units','normalized',...
    'FontWeight','bold',...
    'FontSize',12,...
    'Color','k')


title(...
    'Total horizontal advection',...
    'FontWeight','normal')


xlabel('Longitude (°W)')

ylabel('Latitude (°N)')


set(gca,...
    'FontName',fontName,...
    'FontSize',fontSize,...
    'LineWidth',lineWidth,...
    'Layer','top',...
    'Box','on')


sgtitle(...
    '2014–2016 resolved horizontal salinity-advection anomalies',...
    'FontWeight','bold')


% -------------------------------------------------------------------------
% Export
% -------------------------------------------------------------------------

exportgraphics(...
    F1,...
    fullfile(figDir,'Figure_S1_horizontal_advection.png'),...
    'Resolution',600)


exportgraphics(...
    F1,...
    fullfile(figDir,'Figure_S1_horizontal_advection.pdf'),...
    'ContentType','vector')


%% ========================================================================
% FIGURE S2
% PHYSICAL DIAGNOSIS OF THE MERIDIONAL COMPONENT
% ========================================================================

F2 = figure(...
    'Color','w',...
    'Units','centimeters',...
    'Position',[2 2 19 16]);


TL = tiledlayout(...
    2,2,...
    'TileSpacing','compact',...
    'Padding','compact');


% -------------------------------------------------------------------------
% Determine symmetric limits separately for physically different variables
% -------------------------------------------------------------------------

vLimit = max(abs(v_event(:)),[],'omitnan');

gradLimit = max(abs(dSdy_event(:)),[],'omitnan');

sLimit = max(abs(S_event_anom(:)),[],'omitnan');


% =========================
% (a) v anomaly
% =========================

ax = nexttile;

imagesc(lon,lat,v_event')

set(gca,'YDir','normal')

set(gca,'Color',[0.82 0.82 0.82])

colormap(ax,cmapDiv)

clim([-vLimit vLimit])

hold on


rectangle(...
    'Position',...
    [lonMin latMin lonMax-lonMin latMax-latMin],...
    'EdgeColor','k',...
    'LineWidth',1.2)


cb = colorbar;

cb.Label.String = 'v anomaly (m s^{-1})';


title('(a) Meridional velocity anomaly',...
    'FontWeight','normal')

ylabel('Latitude (°N)')


% =========================
% (b) dS/dy
% =========================

ax = nexttile;

imagesc(lon,lat,dSdy_event')

set(gca,'YDir','normal')

set(gca,'Color',[0.82 0.82 0.82])

colormap(ax,cmapDiv)

clim([-gradLimit gradLimit])

hold on


rectangle(...
    'Position',...
    [lonMin latMin lonMax-lonMin latMax-latMin],...
    'EdgeColor','k',...
    'LineWidth',1.2)


cb = colorbar;

cb.Label.String = '\partialS/\partialy (m^{-1})';


title('(b) Mean meridional salinity gradient',...
    'FontWeight','normal')


% =========================
% (c) Salinity anomaly + anomalous currents
% =========================

ax = nexttile;

imagesc(lon,lat,S_event_anom')

set(gca,'YDir','normal')

set(gca,'Color',[0.82 0.82 0.82])

colormap(ax,cmapDiv)

clim([-sLimit sLimit])

hold on


% -------------------------------------------------------------------------
% Current vectors
%
% AutoScale is kept on for map readability.
% A reference vector is added separately below.
% -------------------------------------------------------------------------

skip = 5;

[LON,LAT] = ndgrid(lon,lat);


quiver(...
    LON(1:skip:end,1:skip:end)',...
    LAT(1:skip:end,1:skip:end)',...
    u_event(1:skip:end,1:skip:end)',...
    v_event(1:skip:end,1:skip:end)',...
    1.2,...
    'k',...
    'LineWidth',0.7)


rectangle(...
    'Position',...
    [lonMin latMin lonMax-lonMin latMax-latMin],...
    'EdgeColor','k',...
    'LineWidth',1.2)


cb = colorbar;

cb.Label.String = 'Salinity anomaly';


title('(c) Salinity and current anomalies',...
    'FontWeight','normal')

xlabel('Longitude (°W)')

ylabel('Latitude (°N)')


% =========================
% (d) Ay
% =========================

ax = nexttile;

imagesc(lon,lat,Ay_event')

set(gca,'YDir','normal')

set(gca,'Color',[0.82 0.82 0.82])

colormap(ax,cmapDiv)

clim([-advLimit advLimit])

hold on


rectangle(...
    'Position',...
    [lonMin latMin lonMax-lonMin latMax-latMin],...
    'EdgeColor','k',...
    'LineWidth',1.2)


plot(...
    centroidLon,...
    centroidLat,...
    'kp',...
    'MarkerSize',9,...
    'MarkerFaceColor','w')


cb = colorbar;

cb.Label.String = 'Salinity tendency (month^{-1})';


title('(d) Meridional advection anomaly',...
    'FontWeight','normal')

xlabel('Longitude (°W)')


% Same formatting for all axes

axs = findall(F2,'Type','axes');

set(axs,...
    'FontName',fontName,...
    'FontSize',10,...
    'LineWidth',1,...
    'Layer','top',...
    'Box','on')


sgtitle(...
    'Physical decomposition of meridional salinity advection, 2014–2016',...
    'FontWeight','bold')


exportgraphics(...
    F2,...
    fullfile(figDir,'Figure_S2_meridional_mechanism.png'),...
    'Resolution',600)


exportgraphics(...
    F2,...
    fullfile(figDir,'Figure_S2_meridional_mechanism.pdf'),...
    'ContentType','vector')


%% ========================================================================
% FIGURE S3
% TEMPORAL EVOLUTION AND ANNUAL DECOMPOSITION
% ========================================================================

F3 = figure(...
    'Color','w',...
    'Units','centimeters',...
    'Position',[2 2 19 15]);


TL = tiledlayout(...
    2,1,...
    'TileSpacing','compact',...
    'Padding','compact');


% =========================
% (a) Monthly anomalies
% =========================

nexttile


plot(...
    timeGL,...
    Ax_reg_anom,...
    'LineWidth',1.0)

hold on


plot(...
    timeGL,...
    Ay_reg_anom,...
    'LineWidth',1.0)


plot(...
    timeGL,...
    Ah_reg_anom,...
    'k',...
    'LineWidth',1.4)


yline(0,'--k','LineWidth',0.8)


% Mark event boundaries

xline(...
    datetime(2014,1,1),...
    ':k',...
    'LineWidth',1)


xline(...
    datetime(2017,1,1),...
    ':k',...
    'LineWidth',1)


ylabel('Salinity tendency (month^{-1})')


title('(a) Monthly regional anomalies',...
    'FontWeight','normal')


legend(...
    'Zonal',...
    'Meridional',...
    'Total',...
    'Location','best',...
    'Box','off')


grid on


% =========================
% (b) Annual means
% =========================

nexttile


bar(...
    yearsEvent,...
    [annualAx annualAy annualAh],...
    'grouped')


hold on

yline(0,'--k')


xlabel('Year')

ylabel('Salinity tendency (month^{-1})')


title('(b) Annual mean anomalies during 2014–2016',...
    'FontWeight','normal')


legend(...
    'Zonal',...
    'Meridional',...
    'Total',...
    'Location','best',...
    'Box','off')


grid on


axs = findall(F3,'Type','axes');

set(axs,...
    'FontName',fontName,...
    'FontSize',fontSize,...
    'LineWidth',1,...
    'Box','on')


exportgraphics(...
    F3,...
    fullfile(figDir,'Figure_S3_advection_timeseries.png'),...
    'Resolution',600)


exportgraphics(...
    F3,...
    fullfile(figDir,'Figure_S3_advection_timeseries.pdf'),...
    'ContentType','vector')


%% ========================================================================
% FIGURE S4
% LAGGED RELATIONSHIP WITH SMOS-BEC
% ========================================================================

F4 = figure(...
    'Color','w',...
    'Units','centimeters',...
    'Position',[2 2 14 10]);


% Bootstrap CI as error bars around r

lowerError = ...
    rLag - CI_low;

upperError = ...
    CI_high - rLag;


errorbar(...
    lags,...
    rLag,...
    lowerError,...
    upperError,...
    'o-',...
    'LineWidth',1.3,...
    'MarkerSize',6,...
    'CapSize',7)


hold on

yline(0,'--k')


xlabel('Advection lead (months)')

ylabel('Pearson r')


title(...
    'Horizontal advection versus SMOS-BEC SSS anomalies',...
    'FontWeight','normal')


grid on


set(gca,...
    'FontName',fontName,...
    'FontSize',fontSize,...
    'LineWidth',1,...
    'Box','on')


% Add FDR q values above/below each point

for i = 1:length(lags)

    text(...
        lags(i),...
        CI_high(i)+0.025,...
        sprintf('q=%.3f',pFDR(i)),...
        'HorizontalAlignment','center',...
        'FontSize',8)

end


exportgraphics(...
    F4,...
    fullfile(figDir,'Figure_S4_advection_SSS_lags.png'),...
    'Resolution',600)


exportgraphics(...
    F4,...
    fullfile(figDir,'Figure_S4_advection_SSS_lags.pdf'),...
    'ContentType','vector')


fprintf('\n=========================================================\n')
fprintf('PUBLICATION FIGURES EXPORTED\n')
fprintf('=========================================================\n')

fprintf('Folder:\n%s\n',figDir)

fprintf('\nS1 = horizontal advection maps\n')
fprintf('S2 = physical meridional-advection diagnosis\n')
fprintf('S3 = temporal and annual decomposition\n')
fprintf('S4 = lag analysis with bootstrap CI and FDR\n')