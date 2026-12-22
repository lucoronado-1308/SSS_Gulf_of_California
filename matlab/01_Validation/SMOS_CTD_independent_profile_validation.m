% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% ========================================================================
% SMOS-BEC vs CTD CAMPAIGN VALIDATION
% INDEPENDENT PROFILE-LEVEL ANALYSIS
%
% Reviewer 1 - Comment 3: statistical independence / pseudoreplication
%
% IMPORTANT:
% This analysis uses MONTHLY SMOS-BEC fields.
% Therefore, it is NOT presented as a reconstruction of the original
% +/-3-day collocation procedure.
%
% Statistical unit = independent CTD profile.
% Multiple satellite grid cells around one CTD profile DO NOT increase n.
%
% Outputs:
%   - independent CTD profile table
%   - independent SMOS-CTD profile pairs
%   - validation statistics
%   - 10,000-profile bootstrap CIs
%   - matchup diagnostics
%   - publication-quality validation figure
%
% October 2026
%% ========================================================================

clearvars;
clc;
close all;

rng(20261001,'twister');

%% ========================================================================
% 1. PATHS
% ========================================================================

ROOT = getenv('SSS_GOC_DATA_ROOT');

fSAT = fullfile(ROOT,'Salinidad_Golfo_2011_2021.csv');

fCTD = fullfile(ROOT,'Datos_paper_Salinidad', ...
                     'IN SITU DATA', ...
                     'Base_GC_comp_insitu_02-19.csv');

OUT = fullfile(ROOT,'Reviewer1_Comment3_ProfileValidation');

if ~exist(OUT,'dir')
    mkdir(OUT);
end

fprintf('\n============================================================\n');
fprintf(' SMOS-BEC vs CTD: INDEPENDENT PROFILE VALIDATION\n');
fprintf(' Reviewer 1 - Comment 3\n');
fprintf('============================================================\n\n');

assert(isfile(fSAT),'Satellite CSV not found:\n%s',fSAT);
assert(isfile(fCTD),'CTD CSV not found:\n%s',fCTD);

fprintf('Satellite file:\n%s\n\n',fSAT);
fprintf('CTD file:\n%s\n\n',fCTD);

%% ========================================================================
% 2. PARAMETERS
% ========================================================================

DATE0 = datetime(2011,1,1);
DATE1 = datetime(2019,12,31,23,59,59);

MAX_DEPTH_M = 5;

% Spatial collocation criterion retained from manuscript
RADIUS_KM = 50;

% Accuracy threshold used in manuscript
THRESHOLD = 0.3;

% Bootstrap
NBOOT = 10000;

% Earth radius
RE = 6371.0088; % km

%% ========================================================================
% 3. READ CTD DATABASE
% ========================================================================

fprintf('============================================================\n');
fprintf(' 1. CTD CAMPAIGN DATABASE\n');
fprintf('============================================================\n');

opts = detectImportOptions(fCTD,'VariableNamingRule','preserve');
T = readtable(fCTD,opts);

fprintf('Raw CTD rows = %d\n',height(T));

disp(T.Properties.VariableNames');

vn = lower(string(T.Properties.VariableNames));

iy = find(strcmp(vn,'year'),1);
im = find(strcmp(vn,'month'),1);
id = find(strcmp(vn,'day'),1);

ilat = find(contains(vn,'latitude'),1);
ilon = find(contains(vn,'longitude'),1);
idep = find(contains(vn,'depth'),1);

isal = find(strcmp(vn,'salinity'),1);

if isempty(isal)
    isal = find(contains(vn,'salin'),1);
end

assert(~isempty(iy) && ~isempty(im) && ~isempty(id), ...
    'Could not identify CTD date variables.');

assert(~isempty(ilat) && ~isempty(ilon) && ...
       ~isempty(idep) && ~isempty(isal), ...
    'Could not identify CTD position/depth/salinity variables.');

YY  = T{:,iy};
MM  = T{:,im};
DD  = T{:,id};

LAT = double(T{:,ilat});
LON = double(T{:,ilon});
DEP = double(T{:,idep});
SAL = double(T{:,isal});

DATE = datetime(YY,MM,DD);

%% ========================================================================
% 4. FILTER CTD DATA
% ========================================================================

valid = DATE >= DATE0 & DATE <= DATE1 & ...
        DEP >= 0 & DEP <= MAX_DEPTH_M & ...
        isfinite(LAT) & isfinite(LON) & isfinite(SAL);

CTD = table( ...
    DATE(valid), ...
    LAT(valid), ...
    LON(valid), ...
    DEP(valid), ...
    SAL(valid), ...
    'VariableNames', ...
    {'Date','Latitude','Longitude','Depth','Salinity'});

fprintf('\nCTD rows in 2011-2019 and 0-5 m = %d\n',height(CTD));

%% ========================================================================
% 5. DEFINE INDEPENDENT CTD PROFILES
%
% Profile identifier:
% sampling DATE + geographic position.
%
% Coordinate rounding prevents tiny floating-point differences from
% creating artificial profiles.
% ========================================================================

latKey = round(CTD.Latitude,4);
lonKey = round(CTD.Longitude,4);

dateKey = string(CTD.Date,'yyyy-MM-dd');

profileKey = ...
    dateKey + "_" + string(latKey) + "_" + string(lonKey);

[G,key] = findgroups(profileKey);

nProfiles = max(G);

ProfileDate = splitapply(@(x)x(1),CTD.Date,G);
ProfileLat  = splitapply(@mean,CTD.Latitude,G);
ProfileLon  = splitapply(@mean,CTD.Longitude,G);
ProfileSSS  = splitapply(@(x)mean(x,'omitnan'),CTD.Salinity,G);
ProfileNobs = splitapply(@numel,CTD.Salinity,G);
ProfileMinDepth = splitapply(@min,CTD.Depth,G);
ProfileMaxDepth = splitapply(@max,CTD.Depth,G);

Profiles = table( ...
    (1:nProfiles)', ...
    ProfileDate, ...
    ProfileLat, ...
    ProfileLon, ...
    ProfileSSS, ...
    ProfileNobs, ...
    ProfileMinDepth, ...
    ProfileMaxDepth, ...
    'VariableNames', ...
    {'ProfileID','Date','Latitude','Longitude', ...
     'SSS_CTD','N_CTD_measurements','MinDepth','MaxDepth'});

fprintf('Independent CTD profiles = %d\n',height(Profiles));

writetable(Profiles, ...
    fullfile(OUT,'01_independent_CTD_profiles.csv'));

%% ========================================================================
% 6. READ MONTHLY SMOS-BEC DATABASE
% ========================================================================

fprintf('\n============================================================\n');
fprintf(' 2. MONTHLY SMOS-BEC DATABASE\n');
fprintf('============================================================\n');

opts = detectImportOptions(fSAT,'VariableNamingRule','preserve');
S = readtable(fSAT,opts);

fprintf('Raw satellite rows = %d\n',height(S));

disp(S.Properties.VariableNames');

sv = lower(string(S.Properties.VariableNames));

ilatS = find(contains(sv,'lat'),1);
ilonS = find(contains(sv,'lon'),1);
itimeS = find(contains(sv,'tiempo') | ...
              contains(sv,'time') | ...
              contains(sv,'date'),1);

isalS = find(contains(sv,'salinidad') | ...
             contains(sv,'salinity') | ...
             strcmp(sv,'sss'),1);

assert(~isempty(ilatS) && ~isempty(ilonS) && ...
       ~isempty(itimeS) && ~isempty(isalS), ...
       'Could not identify satellite variables.');

SLAT = double(S{:,ilatS});
SLON = double(S{:,ilonS});
SSAL = double(S{:,isalS});

rawTime = S{:,itimeS};

%% ========================================================================
% 7. ROBUST SATELLITE DATE PARSING
% ========================================================================

if isdatetime(rawTime)

    STIME = rawTime;

elseif isnumeric(rawTime)

    % Try MATLAB serial dates first
    try
        STIME = datetime(rawTime,'ConvertFrom','datenum');
    catch
        error('Could not interpret numeric satellite time.');
    end

else

    rawTime = string(rawTime);

    formats = { ...
        'dd-MMM-yyyy', ...
        'yyyy-MM-dd', ...
        'dd/MM/yyyy', ...
        'MM/dd/yyyy'};

    STIME = NaT(size(rawTime));

    for ff = 1:numel(formats)

        try
            testTime = datetime(rawTime,'InputFormat',formats{ff});

            good = ~isnat(testTime);

            STIME(good) = testTime(good);

        catch
        end
    end

end

fprintf('Valid satellite dates = %d / %d\n', ...
    sum(~isnat(STIME)),numel(STIME));

fprintf('Satellite period = %s to %s\n', ...
    datestr(min(STIME)),datestr(max(STIME)));

uniqueSatDates = unique(STIME(~isnat(STIME)));

fprintf('Unique satellite dates = %d\n',numel(uniqueSatDates));

%% ========================================================================
% 8. DEFINE MONTH INDEX
%
% We intentionally match by YEAR-MONTH, not by +/-3 days.
% ========================================================================

satYear  = year(STIME);
satMonth = month(STIME);

ctdYear  = year(Profiles.Date);
ctdMonth = month(Profiles.Date);

%% ========================================================================
% 9. PROFILE-BY-PROFILE SPATIAL COLLOCATION
%
% For each independent CTD profile:
%   - select SMOS grid cells from same calendar month
%   - calculate great-circle distance
%   - retain cells <= 50 km
%   - average valid satellite salinity
%
% Result: ONE satellite value per independent CTD profile.
% ========================================================================

fprintf('\n============================================================\n');
fprintf(' 3. PROFILE-LEVEL COLLOCATION\n');
fprintf('============================================================\n');

np = height(Profiles);

SMOSmean = nan(np,1);
SMOSmedian = nan(np,1);
SMOSsd = nan(np,1);

Ncells = zeros(np,1);

MeanDist = nan(np,1);
MinDist = nan(np,1);
MaxDist = nan(np,1);

SatDateUsed = NaT(np,1);
TemporalOffsetDays = nan(np,1);

for p = 1:np

    yy = ctdYear(p);
    mm = ctdMonth(p);

    % Same calendar month
    qmonth = satYear == yy & satMonth == mm & ...
             isfinite(SLAT) & isfinite(SLON) & isfinite(SSAL);

    if ~any(qmonth)
        continue
    end

    lat2 = SLAT(qmonth);
    lon2 = SLON(qmonth);
    sal2 = SSAL(qmonth);
    tim2 = STIME(qmonth);

    lat1 = Profiles.Latitude(p);
    lon1 = Profiles.Longitude(p);

    % --------------------------------------------------------------
    % Haversine great-circle distance
    % --------------------------------------------------------------

    phi1 = deg2rad(lat1);
    phi2 = deg2rad(lat2);

    dphi = deg2rad(lat2-lat1);
    dlambda = deg2rad(lon2-lon1);

    aa = sin(dphi/2).^2 + ...
         cos(phi1).*cos(phi2).*sin(dlambda/2).^2;

    aa = min(max(aa,0),1);

    cc = 2*atan2(sqrt(aa),sqrt(1-aa));

    distance = RE*cc;

    qspace = distance <= RADIUS_KM;

    if ~any(qspace)
        continue
    end

    vals = sal2(qspace);
    dvals = distance(qspace);
    tvals = tim2(qspace);

    good = isfinite(vals);

    vals = vals(good);
    dvals = dvals(good);
    tvals = tvals(good);

    if isempty(vals)
        continue
    end

    SMOSmean(p) = mean(vals,'omitnan');
    SMOSmedian(p) = median(vals,'omitnan');
    SMOSsd(p) = std(vals,'omitnan');

    Ncells(p) = numel(vals);

    MeanDist(p) = mean(dvals,'omitnan');
    MinDist(p) = min(dvals);
    MaxDist(p) = max(dvals);

    % All grid cells in monthly file should have same monthly date.
    % Store first valid date.
    SatDateUsed(p) = tvals(1);

    TemporalOffsetDays(p) = ...
        days(Profiles.Date(p)-SatDateUsed(p));

end

%% ========================================================================
% 10. VALID INDEPENDENT PROFILE PAIRS
% ========================================================================

validPair = isfinite(Profiles.SSS_CTD) & ...
            isfinite(SMOSmean) & ...
            Ncells > 0;

Pairs = Profiles(validPair,:);

Pairs.SSS_SMOS = SMOSmean(validPair);
Pairs.SSS_SMOS_median = SMOSmedian(validPair);
Pairs.SMOS_spatial_SD = SMOSsd(validPair);

Pairs.N_satellite_cells = Ncells(validPair);

Pairs.Mean_distance_km = MeanDist(validPair);
Pairs.Min_distance_km = MinDist(validPair);
Pairs.Max_distance_km = MaxDist(validPair);

Pairs.Satellite_month_date = SatDateUsed(validPair);
Pairs.Temporal_offset_days = TemporalOffsetDays(validPair);

% Residual convention:
% satellite minus in situ
Pairs.DeltaSSS = Pairs.SSS_SMOS - Pairs.SSS_CTD;

nIndependent = height(Pairs);

fprintf('\nCTD profiles available             = %d\n',np);
fprintf('Independent profiles with SMOS     = %d\n',nIndependent);
fprintf('Profiles without valid SMOS         = %d\n',np-nIndependent);

fprintf('\nSatellite cells per profile:\n');
fprintf('Minimum = %d\n',min(Pairs.N_satellite_cells));
fprintf('Median  = %.1f\n',median(Pairs.N_satellite_cells));
fprintf('Mean    = %.2f\n',mean(Pairs.N_satellite_cells));
fprintf('Maximum = %d\n',max(Pairs.N_satellite_cells));

fprintf('\nSpatial distance:\n');
fprintf('Median minimum distance = %.2f km\n', ...
    median(Pairs.Min_distance_km));
fprintf('Median mean distance    = %.2f km\n', ...
    median(Pairs.Mean_distance_km));

fprintf('\nTemporal offset caused by monthly product:\n');
fprintf('Minimum = %.0f days\n',min(Pairs.Temporal_offset_days));
fprintf('Median  = %.0f days\n',median(Pairs.Temporal_offset_days));
fprintf('Maximum = %.0f days\n',max(Pairs.Temporal_offset_days));

writetable(Pairs, ...
    fullfile(OUT,'02_independent_SMOS_CTD_profile_pairs.csv'));

%% ========================================================================
% 11. PRIMARY VALIDATION STATISTICS
%
% Every CTD profile has exactly one statistical weight.
% ========================================================================

x = Pairs.SSS_CTD;
y = Pairs.SSS_SMOS;

d = y-x;

Bias = mean(d,'omitnan');

MAE = mean(abs(d),'omitnan');

RMSE = sqrt(mean(d.^2,'omitnan'));

SD = std(d,'omitnan');

R = corr(x,y,'Rows','complete');

% Pearson p-value
[~,P_R] = corr(x,y,'Rows','complete');

within03 = abs(d)<=THRESHOLD;

Pct03 = 100*mean(within03);

%% ========================================================================
% 12. 10,000-INDEPENDENT-PROFILE BOOTSTRAP
%
% Resampling unit = CTD profile.
% ========================================================================

fprintf('\n============================================================\n');
fprintf(' 4. PROFILE-LEVEL BOOTSTRAP (%d replicates)\n',NBOOT);
fprintf('============================================================\n');

bootBias = nan(NBOOT,1);
bootMAE  = nan(NBOOT,1);
bootRMSE = nan(NBOOT,1);
bootR    = nan(NBOOT,1);
bootPct  = nan(NBOOT,1);

n = nIndependent;

for b = 1:NBOOT

    ib = randi(n,n,1);

    xb = x(ib);
    yb = y(ib);

    db = yb-xb;

    bootBias(b) = mean(db);
    bootMAE(b)  = mean(abs(db));
    bootRMSE(b) = sqrt(mean(db.^2));
    bootPct(b)  = 100*mean(abs(db)<=THRESHOLD);

    if std(xb)>0 && std(yb)>0
        bootR(b) = corr(xb,yb,'Rows','complete');
    end

end

CI_Bias = prctile(bootBias,[2.5 97.5]);
CI_MAE  = prctile(bootMAE,[2.5 97.5]);
CI_RMSE = prctile(bootRMSE,[2.5 97.5]);
CI_R    = prctile(bootR,[2.5 97.5]);
CI_Pct  = prctile(bootPct,[2.5 97.5]);

%% ========================================================================
% 13. FISHER-z CI FOR PEARSON r
%
% This is provided as a secondary analytical CI.
% Main CI = profile-level bootstrap.
% ========================================================================

if n > 3 && abs(R)<1

    zR = atanh(R);

    SEz = 1/sqrt(n-3);

    zCI = zR + [-1 1]*1.95996398454005*SEz;

    CI_R_Fisher = tanh(zCI);

else

    CI_R_Fisher = [NaN NaN];

end

%% ========================================================================
% 14. ERROR QUANTILES
% ========================================================================

Qerror = prctile(d,[2.5 25 50 75 97.5]);

%% ========================================================================
% 15. PRINT PRIMARY RESULTS
% ========================================================================

fprintf('\n============================================================\n');
fprintf(' PRIMARY RESULTS: INDEPENDENT PROFILE LEVEL\n');
fprintf('============================================================\n\n');

fprintf('Independent profile pairs n = %d\n\n',n);

fprintf('Bias = %.4f\n',Bias);
fprintf('  bootstrap 95%% CI = [%.4f, %.4f]\n\n', ...
    CI_Bias(1),CI_Bias(2));

fprintf('MAE = %.4f\n',MAE);
fprintf('  bootstrap 95%% CI = [%.4f, %.4f]\n\n', ...
    CI_MAE(1),CI_MAE(2));

fprintf('RMSE = %.4f\n',RMSE);
fprintf('  bootstrap 95%% CI = [%.4f, %.4f]\n\n', ...
    CI_RMSE(1),CI_RMSE(2));

fprintf('SD of residuals = %.4f\n\n',SD);

fprintf('Pearson r = %.4f\n',R);
fprintf('p = %.6g\n',P_R);
fprintf('  bootstrap 95%% CI = [%.4f, %.4f]\n', ...
    CI_R(1),CI_R(2));
fprintf('  Fisher-z 95%% CI   = [%.4f, %.4f]\n\n', ...
    CI_R_Fisher(1),CI_R_Fisher(2));

fprintf('Within +/- %.1f = %.2f %%\n',THRESHOLD,Pct03);
fprintf('  bootstrap 95%% CI = [%.2f, %.2f] %%\n\n', ...
    CI_Pct(1),CI_Pct(2));

fprintf('Residual quantiles:\n');
fprintf('2.5%%   = %.4f\n',Qerror(1));
fprintf('25%%    = %.4f\n',Qerror(2));
fprintf('Median = %.4f\n',Qerror(3));
fprintf('75%%    = %.4f\n',Qerror(4));
fprintf('97.5%%  = %.4f\n',Qerror(5));

%% ========================================================================
% 16. TABLE OF FINAL STATISTICS
% ========================================================================

Stats = table( ...
    n, ...
    Bias,CI_Bias(1),CI_Bias(2), ...
    MAE,CI_MAE(1),CI_MAE(2), ...
    SD, ...
    RMSE,CI_RMSE(1),CI_RMSE(2), ...
    R,P_R,CI_R(1),CI_R(2), ...
    CI_R_Fisher(1),CI_R_Fisher(2), ...
    Pct03,CI_Pct(1),CI_Pct(2), ...
    'VariableNames',{ ...
    'n_independent_profiles', ...
    'Bias','Bias_CI_low','Bias_CI_high', ...
    'MAE','MAE_CI_low','MAE_CI_high', ...
    'Residual_SD', ...
    'RMSE','RMSE_CI_low','RMSE_CI_high', ...
    'Pearson_r','Pearson_p', ...
    'r_boot_CI_low','r_boot_CI_high', ...
    'r_Fisher_CI_low','r_Fisher_CI_high', ...
    'Pct_within_03','Pct_CI_low','Pct_CI_high'});

writetable(Stats, ...
    fullfile(OUT,'03_profile_level_validation_statistics.csv'));

%% ========================================================================
% 17. YEAR-BY-YEAR DIAGNOSTICS
%
% Not intended as separate hypothesis tests.
% Used to inspect whether one year dominates validation.
% ========================================================================

pairYear = year(Pairs.Date);

yearsAvailable = unique(pairYear);

YearStats = table();

for ii = 1:numel(yearsAvailable)

    yy = yearsAvailable(ii);

    q = pairYear==yy;

    xx = x(q);
    yySat = y(q);

    dd = yySat-xx;

    ny = numel(dd);

    by = mean(dd);
    my = mean(abs(dd));
    ry = sqrt(mean(dd.^2));

    if ny >= 3 && std(xx)>0 && std(yySat)>0
        cy = corr(xx,yySat);
    else
        cy = NaN;
    end

    py = 100*mean(abs(dd)<=THRESHOLD);

    tmp = table( ...
        yearsAvailable(ii),ny,by,my,ry,cy,py, ...
        'VariableNames',{ ...
        'Year','n_profiles','Bias','MAE','RMSE','r', ...
        'Pct_within_03'});

    YearStats = [YearStats;tmp]; %#ok<AGROW>

end

writetable(YearStats, ...
    fullfile(OUT,'04_validation_by_year_diagnostic.csv'));

%% ========================================================================
% 18. SENSITIVITY ANALYSIS:
% NEAREST SATELLITE GRID CELL ONLY
%
% This tests whether averaging all cells within 50 km changes the result.
% Statistical n remains number of CTD profiles.
% ========================================================================

fprintf('\n============================================================\n');
fprintf(' 5. SPATIAL COLLOCATION SENSITIVITY\n');
fprintf('============================================================\n');

SMOSnearest = nan(np,1);
NearestDist = nan(np,1);

for p = 1:np

    yy = ctdYear(p);
    mm = ctdMonth(p);

    qmonth = satYear==yy & satMonth==mm & ...
             isfinite(SLAT) & isfinite(SLON) & isfinite(SSAL);

    if ~any(qmonth)
        continue
    end

    lat2 = SLAT(qmonth);
    lon2 = SLON(qmonth);
    sal2 = SSAL(qmonth);

    lat1 = Profiles.Latitude(p);
    lon1 = Profiles.Longitude(p);

    phi1 = deg2rad(lat1);
    phi2 = deg2rad(lat2);

    dphi = deg2rad(lat2-lat1);
    dlambda = deg2rad(lon2-lon1);

    aa = sin(dphi/2).^2 + ...
         cos(phi1).*cos(phi2).*sin(dlambda/2).^2;

    aa = min(max(aa,0),1);

    cc = 2*atan2(sqrt(aa),sqrt(1-aa));

    dist = RE*cc;

    [dmin,j] = min(dist);

    if dmin <= RADIUS_KM

        SMOSnearest(p) = sal2(j);
        NearestDist(p) = dmin;

    end

end

nearestForPairs = SMOSnearest(validPair);

qNearest = isfinite(nearestForPairs);

xn = Pairs.SSS_CTD(qNearest);
yn = nearestForPairs(qNearest);

dn = yn-xn;

nNearest = numel(dn);

BiasNearest = mean(dn);
MAENearest = mean(abs(dn));
RMSENearest = sqrt(mean(dn.^2));

if nNearest>=3
    RNearest = corr(xn,yn,'Rows','complete');
else
    RNearest = NaN;
end

PctNearest = 100*mean(abs(dn)<=THRESHOLD);

fprintf('Nearest-cell independent profiles n = %d\n',nNearest);
fprintf('Bias  = %.4f\n',BiasNearest);
fprintf('MAE   = %.4f\n',MAENearest);
fprintf('RMSE  = %.4f\n',RMSENearest);
fprintf('r     = %.4f\n',RNearest);
fprintf('Within +/-0.3 = %.2f %%\n',PctNearest);

Sensitivity = table( ...
    nNearest,BiasNearest,MAENearest,RMSENearest,RNearest,PctNearest, ...
    'VariableNames',{ ...
    'n_profiles','Bias','MAE','RMSE','Pearson_r','Pct_within_03'});

writetable(Sensitivity, ...
    fullfile(OUT,'05_nearest_cell_sensitivity.csv'));

%% ========================================================================
% 19. PUBLICATION-QUALITY FIGURE
% ========================================================================

fprintf('\nCreating validation figure...\n');

fig = figure( ...
    'Color','w', ...
    'Units','pixels', ...
    'Position',[100 100 1250 520]);

tl = tiledlayout(1,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

% ------------------------------------------------------------------------
% A. Satellite vs CTD
% ------------------------------------------------------------------------

ax1 = nexttile;

scatter(x,y,42,'filled', ...
    'MarkerFaceAlpha',0.72);

hold on;

lims = [min([x;y]) max([x;y])];

pad = 0.03*range(lims);

lims = [lims(1)-pad lims(2)+pad];

plot(lims,lims,'k--','LineWidth',1.4);

xlim(lims);
ylim(lims);

axis square;

xlabel('CTD salinity');
ylabel('SMOS-BEC salinity');

title('(a) Independent CTD profiles');

text(0.04,0.96, ...
    sprintf(['n = %d\n' ...
             'r = %.3f\n' ...
             'Bias = %.3f\n' ...
             'RMSE = %.3f'], ...
             n,R,Bias,RMSE), ...
    'Units','normalized', ...
    'VerticalAlignment','top', ...
    'FontSize',10);

set(ax1,'FontSize',11, ...
    'LineWidth',1, ...
    'TickDir','out');

box on;

% ------------------------------------------------------------------------
% B. Residuals
% ------------------------------------------------------------------------

ax2 = nexttile;

scatter(x,d,42,'filled', ...
    'MarkerFaceAlpha',0.72);

hold on;

yline(0,'k-','LineWidth',1.3);
yline(THRESHOLD,'k--','LineWidth',1.1);
yline(-THRESHOLD,'k--','LineWidth',1.1);

xlabel('CTD salinity');
ylabel('\DeltaSSS = SMOS-BEC - CTD');

title('(b) Profile-level residuals');

text(0.04,0.96, ...
    sprintf(['MAE = %.3f\n' ...
             'Within \\pm0.3 = %.1f%%'], ...
             MAE,Pct03), ...
    'Units','normalized', ...
    'VerticalAlignment','top', ...
    'FontSize',10);

set(ax2,'FontSize',11, ...
    'LineWidth',1, ...
    'TickDir','out');

box on;

title(tl, ...
    'SMOS-BEC validation using statistically independent CTD profiles', ...
    'FontWeight','bold');

exportgraphics(fig, ...
    fullfile(OUT,'Fig_profile_level_validation.png'), ...
    'Resolution',600);

exportgraphics(fig, ...
    fullfile(OUT,'Fig_profile_level_validation.pdf'), ...
    'ContentType','vector');

%% ========================================================================
% 20. TEMPORAL OFFSET DIAGNOSTIC FIGURE
%
% Important because monthly SMOS fields are being used.
% ========================================================================

fig2 = figure( ...
    'Color','w', ...
    'Position',[100 100 720 470]);

histogram(Pairs.Temporal_offset_days);

xlabel('CTD date - monthly SMOS reference date (days)');
ylabel('Number of independent CTD profiles');

title('Temporal offset in monthly profile-level validation');

box on;

exportgraphics(fig2, ...
    fullfile(OUT,'Fig_temporal_offset_diagnostic.png'), ...
    'Resolution',600);

%% ========================================================================
% 21. SAVE COMPLETE WORKSPACE
% ========================================================================

save(fullfile(OUT,'SMOS_CTD_profile_validation_COMPLETE.mat'));

%% ========================================================================
% 22. FINAL SUMMARY
% ========================================================================

fprintf('\n============================================================\n');
fprintf(' ANALYSIS COMPLETE\n');
fprintf('============================================================\n\n');

fprintf('CTD observations are NOT being treated as satellite replicates.\n');
fprintf('Statistical unit = independent CTD profile.\n\n');

fprintf('Available independent CTD profiles = %d\n',np);
fprintf('Profiles successfully matched      = %d\n',n);

fprintf('\nPRIMARY PROFILE-LEVEL RESULTS\n');
fprintf('Bias        = %.4f [%.4f, %.4f]\n', ...
    Bias,CI_Bias(1),CI_Bias(2));

fprintf('MAE         = %.4f [%.4f, %.4f]\n', ...
    MAE,CI_MAE(1),CI_MAE(2));

fprintf('RMSE        = %.4f [%.4f, %.4f]\n', ...
    RMSE,CI_RMSE(1),CI_RMSE(2));

fprintf('Pearson r   = %.4f [%.4f, %.4f]\n', ...
    R,CI_R(1),CI_R(2));

fprintf('Pearson p   = %.6g\n',P_R);

fprintf('Within +/-0.3 = %.2f %% [%.2f, %.2f]\n', ...
    Pct03,CI_Pct(1),CI_Pct(2));

fprintf('\nOutputs:\n%s\n',OUT);

fprintf('\nIMPORTANT FOR THE MANUSCRIPT:\n');
fprintf(['This is a MONTHLY profile-level sensitivity/reanalysis.\n' ...
         'It must not be described as a reproduction of the original\n' ...
         '+/-3-day satellite-in situ collocation unless daily SMOS\n' ...
         'observations are subsequently recovered.\n']);

%% ========================================================================
% TEMPORAL-COLLOCATION SENSITIVITY
%
% IMPORTANT:
% The SMOS product used here contains one monthly field referenced to
% approximately the 15th day of each month.
%
% Therefore, this analysis DOES NOT reconstruct daily +/-N-day SMOS
% collocations. It tests how validation statistics change as CTD profiles
% are restricted according to their temporal distance from the monthly
% SMOS reference date.
%
% Statistical unit remains the independent CTD profile.
% ========================================================================

fprintf('\n============================================================\n');
fprintf(' TEMPORAL-COLLOCATION SENSITIVITY\n');
fprintf('============================================================\n');

windows = [1 3 5 7 10 15];

nw = numel(windows);

Ntemp    = nan(nw,1);
BiasTemp = nan(nw,1);
MAETemp  = nan(nw,1);
RMSETemp = nan(nw,1);
RTemp    = nan(nw,1);
PTemp    = nan(nw,1);
PctTemp  = nan(nw,1);

RloTemp    = nan(nw,1);
RhiTemp    = nan(nw,1);
RMSEloTemp = nan(nw,1);
RMSEhiTemp = nan(nw,1);
MAEloTemp  = nan(nw,1);
MAEhiTemp  = nan(nw,1);
BiasloTemp = nan(nw,1);
BiashiTemp = nan(nw,1);

for w = 1:nw

    W = windows(w);

    q = abs(Pairs.Temporal_offset_days) <= W;

    xx = Pairs.SSS_CTD(q);
    yy = Pairs.SSS_SMOS(q);

    dd = yy-xx;

    nn = numel(dd);

    Ntemp(w) = nn;

    if nn < 3
        continue
    end

    BiasTemp(w) = mean(dd);
    MAETemp(w)  = mean(abs(dd));
    RMSETemp(w) = sqrt(mean(dd.^2));

    [RTemp(w),PTemp(w)] = corr(xx,yy,'Rows','complete');

    PctTemp(w) = 100*mean(abs(dd)<=THRESHOLD);

    % --------------------------------------------------------------
    % Independent-profile bootstrap
    % --------------------------------------------------------------

    bBias = nan(NBOOT,1);
    bMAE  = nan(NBOOT,1);
    bRMSE = nan(NBOOT,1);
    bR    = nan(NBOOT,1);

    for b = 1:NBOOT

        ib = randi(nn,nn,1);

        xb = xx(ib);
        yb = yy(ib);

        db = yb-xb;

        bBias(b) = mean(db);
        bMAE(b)  = mean(abs(db));
        bRMSE(b) = sqrt(mean(db.^2));

        if std(xb)>0 && std(yb)>0
            bR(b) = corr(xb,yb,'Rows','complete');
        end
    end

    ci = prctile(bBias,[2.5 97.5]);
    BiasloTemp(w) = ci(1);
    BiashiTemp(w) = ci(2);

    ci = prctile(bMAE,[2.5 97.5]);
    MAEloTemp(w) = ci(1);
    MAEhiTemp(w) = ci(2);

    ci = prctile(bRMSE,[2.5 97.5]);
    RMSEloTemp(w) = ci(1);
    RMSEhiTemp(w) = ci(2);

    ci = prctile(bR,[2.5 97.5]);
    RloTemp(w) = ci(1);
    RhiTemp(w) = ci(2);

    fprintf(['|dt| <= %2d d : n=%3d | Bias=%+.4f | MAE=%.4f | ' ...
             'RMSE=%.4f | r=%.4f | p=%.3g | +/-0.3=%.1f%%\n'], ...
             W,nn,BiasTemp(w),MAETemp(w),RMSETemp(w), ...
             RTemp(w),PTemp(w),PctTemp(w));

end

TemporalSensitivity = table( ...
    windows',Ntemp, ...
    BiasTemp,BiasloTemp,BiashiTemp, ...
    MAETemp,MAEloTemp,MAEhiTemp, ...
    RMSETemp,RMSEloTemp,RMSEhiTemp, ...
    RTemp,RloTemp,RhiTemp,PTemp,PctTemp, ...
    'VariableNames',{ ...
    'Max_abs_temporal_offset_days','n_profiles', ...
    'Bias','Bias_CI_low','Bias_CI_high', ...
    'MAE','MAE_CI_low','MAE_CI_high', ...
    'RMSE','RMSE_CI_low','RMSE_CI_high', ...
    'Pearson_r','r_CI_low','r_CI_high', ...
    'Pearson_p','Pct_within_03'});

disp(TemporalSensitivity);

writetable(TemporalSensitivity, ...
    fullfile(OUT,'06_temporal_collocation_sensitivity.csv'));

%% ========================================================================
% SPECIFIC +/-3-DAY MONTHLY-REFERENCE SUBSET
% ========================================================================

q3 = abs(Pairs.Temporal_offset_days)<=3;

Pairs3 = Pairs(q3,:);

Pairs3.Absolute_temporal_offset_days = ...
    abs(Pairs3.Temporal_offset_days);

writetable(Pairs3, ...
    fullfile(OUT,'07_profiles_within_3days_monthly_reference.csv'));

fprintf('\nProfiles within +/-3 d of monthly reference date = %d\n', ...
    height(Pairs3));

%% ========================================================================
% IDENTIFY LARGE RESIDUALS
% ========================================================================

absResidual = abs(Pairs.DeltaSSS);

[~,ord] = sort(absResidual,'descend');

nShow = min(20,height(Pairs));

ExtremeProfiles = Pairs(ord(1:nShow),:);

fprintf('\n============================================================\n');
fprintf(' 20 LARGEST ABSOLUTE RESIDUALS\n');
fprintf('============================================================\n');

disp(ExtremeProfiles(:,{ ...
    'ProfileID','Date','Latitude','Longitude', ...
    'SSS_CTD','SSS_SMOS','DeltaSSS', ...
    'N_satellite_cells','Mean_distance_km', ...
    'Temporal_offset_days'}));

writetable(ExtremeProfiles, ...
    fullfile(OUT,'08_largest_absolute_residuals.csv'));

%% ========================================================================
% FIGURE: TEMPORAL SENSITIVITY
% ========================================================================

fig3 = figure( ...
    'Color','w', ...
    'Position',[100 100 1050 470]);

yyaxis left

plot(windows,RMSETemp,'-o', ...
    'LineWidth',1.6, ...
    'MarkerSize',7);

hold on;

plot(windows,MAETemp,'-s', ...
    'LineWidth',1.6, ...
    'MarkerSize',7);

ylabel('Salinity error');

yyaxis right

plot(windows,RTemp,'-d', ...
    'LineWidth',1.6, ...
    'MarkerSize',7);

ylabel('Pearson r');

xlabel('Maximum |CTD - monthly SMOS reference| (days)');

xticks(windows);

title('Sensitivity to temporal separation');

legend({'RMSE','MAE','r'}, ...
    'Location','best');

box on;

set(gca,'FontSize',11,'TickDir','out','LineWidth',1);

exportgraphics(fig3, ...
    fullfile(OUT,'Fig_temporal_collocation_sensitivity.png'), ...
    'Resolution',600);

exportgraphics(fig3, ...
    fullfile(OUT,'Fig_temporal_collocation_sensitivity.pdf'), ...
    'ContentType','vector');

%% ========================================================================
% AUDIT OF CTD PROFILE DEFINITION
% ========================================================================

fprintf('\n============================================================\n');
fprintf(' CTD PROFILE-ID AUDIT\n');
fprintf('============================================================\n');

% Go back to original CTD table T
vn0 = lower(string(T.Properties.VariableNames));

iStation = find(strcmp(vn0,'station'),1);
iFuente  = find(strcmp(vn0,'fuente'),1);

STATION = string(T{:,iStation});

if ~isempty(iFuente)
    FUENTE = string(T{:,iFuente});
else
    FUENTE = repmat("NA",height(T),1);
end

% Use exactly the same valid 2011-2019 / 0-5 m filter
stationF = STATION(valid);
fuenteF  = FUENTE(valid);

dateF = DATE(valid);
latF  = LAT(valid);
lonF  = LON(valid);

% Normalize strings
stationF = strtrim(stationF);
fuenteF  = strtrim(fuenteF);

% --------------------------------------------------------------
% Definition A: station only
% --------------------------------------------------------------

keyA = stationF;

% --------------------------------------------------------------
% Definition B: year + station
% --------------------------------------------------------------

keyB = string(year(dateF)) + "_" + stationF;

% --------------------------------------------------------------
% Definition C: date + station
% --------------------------------------------------------------

keyC = string(dateF,'yyyy-MM-dd') + "_" + stationF;

% --------------------------------------------------------------
% Definition D: fuente + year + station
% --------------------------------------------------------------

keyD = fuenteF + "_" + ...
       string(year(dateF)) + "_" + ...
       stationF;

% --------------------------------------------------------------
% Definition E: fuente + full date + station
% --------------------------------------------------------------

keyE = fuenteF + "_" + ...
       string(dateF,'yyyy-MM-dd') + "_" + ...
       stationF;

% --------------------------------------------------------------
% Definition F: date + position (current definition)
% --------------------------------------------------------------

keyF = string(dateF,'yyyy-MM-dd') + "_" + ...
       string(round(latF,4)) + "_" + ...
       string(round(lonF,4));

fprintf('Raw 0-5 m records                  = %d\n',numel(dateF));
fprintf('Unique station                     = %d\n',numel(unique(keyA)));
fprintf('Unique year + station              = %d\n',numel(unique(keyB)));
fprintf('Unique date + station              = %d\n',numel(unique(keyC)));
fprintf('Unique fuente + year + station     = %d\n',numel(unique(keyD)));
fprintf('Unique fuente + date + station     = %d\n',numel(unique(keyE)));
fprintf('Unique date + position             = %d\n',numel(unique(keyF)));

ProfileAudit = table( ...
    ["station"; ...
     "year_station"; ...
     "date_station"; ...
     "fuente_year_station"; ...
     "fuente_date_station"; ...
     "date_position"], ...
    [numel(unique(keyA)); ...
     numel(unique(keyB)); ...
     numel(unique(keyC)); ...
     numel(unique(keyD)); ...
     numel(unique(keyE)); ...
     numel(unique(keyF))], ...
    'VariableNames',{'Profile_definition','N_unique_units'});

disp(ProfileAudit);

writetable(ProfileAudit, ...
    fullfile(OUT,'09_CTD_profile_definition_audit.csv'));

%% ========================================================================
% SHOW FUENTE VALUES
% ========================================================================

fprintf('\nSources / cruises represented in filtered CTD data:\n');

[uFuente,~,gFuente] = unique(fuenteF);

nFuente = accumarray(gFuente,1);

FuenteTable = table(uFuente,nFuente, ...
    'VariableNames',{'Fuente','N_records'});

disp(FuenteTable);

writetable(FuenteTable, ...
    fullfile(OUT,'10_CTD_sources.csv'));