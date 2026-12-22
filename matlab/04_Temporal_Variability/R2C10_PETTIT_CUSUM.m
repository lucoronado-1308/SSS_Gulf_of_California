% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% ========================================================================
% REVIEWER 2 - COMMENT 10
% CHANGE-POINT ANALYSIS OF SMOS-BEC SSS
%
% Gulf of California, 2011-2021
%
% Analyses:
%   1. Monthly basin-mean SSS
%   2. Monthly climatology and deseasonalized SSS anomalies
%   3. Temporal autocorrelation (ACF and lag-1)
%   4. Effective sample size
%   5. Pettitt change-point test
%   6. Pettitt significance using moving-block bootstrap
%   7. CUSUM
%   8. Rodionov-type RSI: cutoff length = 12, alpha = 0.05
%   9. AR(1) prewhitening sensitivity analysis
%  10. Export of results and figures
%
% IMPORTANT:
% The term "regime" is used only in relation to the Regime Shift Index.
% The hydrographic interpretation should be "hydrographic transition" or
% "multi-year low-salinity state", not persistent climatic regime shift.
%
% ========================================================================

clear;
clc;
close all;

rng(12345);   % reproducibility of bootstrap

%% ========================================================================
% 0. DIRECTORIES
% ========================================================================

rootdir = getenv('SSS_GOC_DATA_ROOT');

cd(rootdir);

sss_file = fullfile(rootdir,'Salinidad_Golfo_2011_2021.csv');

outdir = fullfile(rootdir,'Reviewer2_Comment10');

if ~exist(outdir,'dir')
    mkdir(outdir);
end

fprintf('\n============================================================\n');
fprintf('REVIEWER 2 - COMMENT 10\n');
fprintf('Change-point analysis and temporal autocorrelation\n');
fprintf('============================================================\n');

fprintf('\nInput file:\n%s\n',sss_file);
fprintf('\nOutput directory:\n%s\n',outdir);

if ~isfile(sss_file)
    error('File not found: %s',sss_file);
end


%% ========================================================================
% 1. READ SMOS-BEC DATA
% ========================================================================

T = readtable(sss_file);

fprintf('\n------------------------------------------------------------\n');
fprintf('ORIGINAL DATASET\n');
fprintf('------------------------------------------------------------\n');

fprintf('Rows in file: %d\n',height(T));

disp('Variables:');
disp(T.Properties.VariableNames');


%% ========================================================================
% 2. IDENTIFY VARIABLES
% ========================================================================

% Expected variables:
% Tiempo
% Latitud
% Longitud
% Salinidad

required = {'Tiempo','Latitud','Longitud','Salinidad'};

for k = 1:length(required)

    if ~ismember(required{k},T.Properties.VariableNames)
        error('Required variable "%s" not found.',required{k});
    end

end


%% ========================================================================
% 3. DATE CONVERSION
% ========================================================================

if isdatetime(T.Tiempo)

    fecha = T.Tiempo;

else

    try
        fecha = datetime(T.Tiempo,'InputFormat','dd-MMM-yyyy');

    catch

        try
            fecha = datetime(T.Tiempo,'InputFormat','dd-MMM-yy');

        catch
            fecha = datetime(T.Tiempo);
        end

    end

end


%% ========================================================================
% 4. BASIC QUALITY CONTROL
% ========================================================================

lat = double(T.Latitud);
lon = double(T.Longitud);
sss = double(T.Salinidad);

valid = ...
    ~isnat(fecha) & ...
    isfinite(lat) & ...
    isfinite(lon) & ...
    isfinite(sss);

fecha = fecha(valid);
lat   = lat(valid);
lon   = lon(valid);
sss   = sss(valid);

fprintf('\nFinite observations: %d\n',length(sss));


%% ========================================================================
% 5. GULF OF CALIFORNIA DOMAIN
%
% Same broad domain used in our regional analyses:
% 22-32 deg N
%
% Longitude bounds are included to prevent points outside the Gulf region.
% ========================================================================

lat_min = 22;
lat_max = 32;

lon_min = -115;
lon_max = -105;

idx = ...
    lat >= lat_min & lat <= lat_max & ...
    lon >= lon_min & lon <= lon_max;

fecha = fecha(idx);
lat   = lat(idx);
lon   = lon(idx);
sss   = sss(idx);

fprintf('\nObservations inside Gulf domain: %d\n',length(sss));

fprintf('Latitude range: %.3f to %.3f\n',min(lat),max(lat));
fprintf('Longitude range: %.3f to %.3f\n',min(lon),max(lon));
fprintf('SSS range: %.4f to %.4f\n',min(sss),max(sss));


%% ========================================================================
% 6. TEMPORAL PERIOD
% ========================================================================

fecha_ini = datetime(2011,1,1);
fecha_fin = datetime(2021,12,31);

idx = fecha >= fecha_ini & fecha <= fecha_fin;

fecha = fecha(idx);
lat   = lat(idx);
lon   = lon(idx);
sss   = sss(idx);

fprintf('\nStudy period:\n');
fprintf('%s to %s\n', ...
    datestr(min(fecha),'dd-mmm-yyyy'), ...
    datestr(max(fecha),'dd-mmm-yyyy'));


%% ========================================================================
% 7. MONTHLY BASIN-MEAN SSS
% ========================================================================

TTraw = timetable(fecha(:),sss(:), ...
    'VariableNames',{'SSS'});

TTraw.Properties.DimensionNames{1} = 'Time';

TTraw = sortrows(TTraw);

% Monthly mean of all valid satellite observations in Gulf domain
TTmonthly = retime(TTraw,'monthly','mean');

% Remove months without data
TTmonthly = rmmissing(TTmonthly);

dates_monthly = TTmonthly.Time;
SSS_monthly   = TTmonthly.SSS;

n_months = length(SSS_monthly);

fprintf('\n------------------------------------------------------------\n');
fprintf('MONTHLY BASIN-MEAN SERIES\n');
fprintf('------------------------------------------------------------\n');

fprintf('Number of months: %d\n',n_months);
fprintf('First month: %s\n',datestr(dates_monthly(1),'mmm-yyyy'));
fprintf('Last month : %s\n',datestr(dates_monthly(end),'mmm-yyyy'));

fprintf('Mean SSS   : %.5f\n',mean(SSS_monthly,'omitnan'));
fprintf('SD SSS     : %.5f\n',std(SSS_monthly,'omitnan'));


%% ========================================================================
% 8. MONTHLY CLIMATOLOGY
%
% Remove seasonal cycle before change-point/autocorrelation analysis.
%
% anomaly(t) = SSS(t) - climatological mean for calendar month
% ========================================================================

month_number = month(dates_monthly);

monthly_climatology = NaN(12,1);

for m = 1:12

    monthly_climatology(m) = ...
        mean(SSS_monthly(month_number == m),'omitnan');

end

SSS_anom = NaN(size(SSS_monthly));

for i = 1:n_months

    SSS_anom(i) = ...
        SSS_monthly(i) - monthly_climatology(month_number(i));

end

fprintf('\n------------------------------------------------------------\n');
fprintf('DESEASONALIZED MONTHLY ANOMALIES\n');
fprintf('------------------------------------------------------------\n');

fprintf('Mean anomaly: %.8f\n',mean(SSS_anom,'omitnan'));
fprintf('SD anomaly  : %.5f\n',std(SSS_anom,'omitnan'));
fprintf('Minimum     : %.5f\n',min(SSS_anom));
fprintf('Maximum     : %.5f\n',max(SSS_anom));


%% ========================================================================
% 9. CHECK TEMPORAL CONTINUITY
% ========================================================================

month_step = calmonths(between( ...
    dates_monthly(1:end-1), ...
    dates_monthly(2:end), ...
    'Months'));

month_step = double(month_step);

missing_intervals = find(month_step ~= 1);

fprintf('\n------------------------------------------------------------\n');
fprintf('TEMPORAL CONTINUITY\n');
fprintf('------------------------------------------------------------\n');

fprintf('Non-consecutive monthly intervals: %d\n', ...
    length(missing_intervals));

if ~isempty(missing_intervals)

    fprintf('\nWARNING: missing monthly intervals detected.\n');

    for k = 1:length(missing_intervals)

        ii = missing_intervals(k);

        fprintf('%s -> %s\n', ...
            datestr(dates_monthly(ii),'mmm-yyyy'), ...
            datestr(dates_monthly(ii+1),'mmm-yyyy'));

    end

end


%% ========================================================================
% 10. TEMPORAL AUTOCORRELATION
% ========================================================================

fprintf('\n============================================================\n');
fprintf('TEMPORAL AUTOCORRELATION\n');
fprintf('============================================================\n');

x = SSS_anom(:);

n = length(x);

% Lag-1 autocorrelation calculated explicitly
r_lag1 = corr(x(1:end-1),x(2:end), ...
    'Rows','complete','Type','Pearson');

% Approximate 95% white-noise bounds
acf_limit = 1.96/sqrt(n);

fprintf('Lag-1 autocorrelation = %.6f\n',r_lag1);
fprintf('Approx. 95%% white-noise bound = +/- %.6f\n',acf_limit);

if abs(r_lag1) > acf_limit
    fprintf('Lag-1 autocorrelation exceeds approximate 95%% bound.\n');
else
    fprintf('Lag-1 autocorrelation does NOT exceed approximate 95%% bound.\n');
end


%% ========================================================================
% 11. FULL ACF (LAGS 0-24)
% ========================================================================

maxLag = min(24,n-1);

acf_values = NaN(maxLag+1,1);
acf_lags   = (0:maxLag)';

acf_values(1) = 1;

for lag = 1:maxLag

    acf_values(lag+1) = corr( ...
        x(1:end-lag), ...
        x(1+lag:end), ...
        'Rows','complete');

end

Tacf = table(acf_lags,acf_values, ...
    'VariableNames',{'Lag_months','ACF'});

writetable(Tacf, ...
    fullfile(outdir,'ACF_SSS_anomalies.csv'));


%% ========================================================================
% 12. EFFECTIVE SAMPLE SIZE
%
% AR(1) approximation:
%
% Neff = n * (1-r1)/(1+r1)
% ========================================================================

Neff = n * (1-r_lag1)/(1+r_lag1);

Neff = min(n,max(2,Neff));

fprintf('\nNominal sample size n = %d months\n',n);
fprintf('Approximate AR(1) effective sample size = %.2f\n',Neff);


%% ========================================================================
% 13. PETTITT TEST - ORIGINAL SERIES
%
% U_t = sum_i<=t sum_j>t sign(x_i - x_j)
%
% K = max |U_t|
%
% Approximate p:
% p = 2 exp[-6 K^2 / (n^3+n^2)]
% ========================================================================

fprintf('\n============================================================\n');
fprintf('PETTITT TEST - DESEASONALIZED ANOMALIES\n');
fprintf('============================================================\n');

U = zeros(n,1);

for tt = 1:n

    for i = 1:tt

        for j = tt+1:n

            U(tt) = U(tt) + sign(x(i)-x(j));

        end

    end

end

[K_pettitt,tau] = max(abs(U));

p_pettitt = 2*exp((-6*K_pettitt^2)/(n^3+n^2));

p_pettitt = min(p_pettitt,1);

change_date = dates_monthly(tau);

fprintf('Pettitt change point: %s\n', ...
    datestr(change_date,'dd-mmm-yyyy'));

fprintf('K statistic: %.6f\n',K_pettitt);
fprintf('Conventional Pettitt p-value: %.8f\n',p_pettitt);

alpha = 0.05;

if p_pettitt < alpha
    fprintf('Result significant at alpha = %.2f\n',alpha);
else
    fprintf('Result NOT significant at alpha = %.2f\n',alpha);
end


%% ========================================================================
% 14. MEANS BEFORE AND AFTER PETTITT BREAKPOINT
% ========================================================================

before = x(1:tau);
after  = x(tau+1:end);

mean_before = mean(before,'omitnan');
mean_after  = mean(after,'omitnan');

delta_mean = mean_after - mean_before;

fprintf('\nMean anomaly before breakpoint = %.5f\n',mean_before);
fprintf('Mean anomaly after breakpoint  = %.5f\n',mean_after);
fprintf('Difference after - before      = %.5f\n',delta_mean);


%% ========================================================================
% 15. MOVING-BLOCK BOOTSTRAP FOR PETTITT
%
% This provides a sensitivity analysis that preserves short-term temporal
% dependence instead of assuming that every month is independent.
%
% Block length = 12 months.
% B = 10000 replicates.
% ========================================================================

fprintf('\n============================================================\n');
fprintf('PETTITT MOVING-BLOCK BOOTSTRAP\n');
fprintf('============================================================\n');

B = 10000;
blockLength = 12;

fprintf('Bootstrap replicates = %d\n',B);
fprintf('Block length = %d months\n',blockLength);

% Center anomalies under null
x0 = x - mean(x,'omitnan');

K_boot = NaN(B,1);

nBlocks = ceil(n/blockLength);

for b = 1:B

    xb = [];

    for bb = 1:nBlocks

        startMax = n-blockLength+1;

        startIdx = randi(startMax);

        block = x0(startIdx:startIdx+blockLength-1);

        xb = [xb; block]; %#ok<AGROW>

    end

    xb = xb(1:n);

    Ub = zeros(n,1);

    for tt = 1:n

        for i = 1:tt

            for j = tt+1:n

                Ub(tt) = Ub(tt) + sign(xb(i)-xb(j));

            end

        end

    end

    K_boot(b) = max(abs(Ub));

end

p_pettitt_block = ...
    (sum(K_boot >= K_pettitt)+1)/(B+1);

fprintf('Block-bootstrap Pettitt p-value = %.8f\n', ...
    p_pettitt_block);

if p_pettitt_block < alpha

    fprintf(['Change point remains significant after accounting ' ...
             'for temporal dependence.\n']);

else

    fprintf(['Change point is NOT significant after accounting ' ...
             'for temporal dependence.\n']);

end


%% ========================================================================
% 16. CUSUM
%
% C_0 = 0
% C_t = sum_{i=1}^{t} (x_i - xbar)
%
% x is already an anomaly series, but mean is explicitly removed.
% ========================================================================

fprintf('\n============================================================\n');
fprintf('CUSUM\n');
fprintf('============================================================\n');

x_centered = x - mean(x,'omitnan');

CUSUM = cumsum(x_centered);

[CUSUM_max,idx_cmax] = max(CUSUM);
[CUSUM_min,idx_cmin] = min(CUSUM);

fprintf('CUSUM maximum = %.5f at %s\n', ...
    CUSUM_max, ...
    datestr(dates_monthly(idx_cmax),'mmm-yyyy'));

fprintf('CUSUM minimum = %.5f at %s\n', ...
    CUSUM_min, ...
    datestr(dates_monthly(idx_cmin),'mmm-yyyy'));


%% ========================================================================
% 17. RSI - ORIGINAL ANOMALY SERIES
%
% Historical parameters recovered from original code:
%
% cutoff length l = 12 observations (months)
% alpha = 0.05
%
% This reproduces the operational RSI-type implementation used previously.
% ========================================================================

fprintf('\n============================================================\n');
fprintf('RSI - ORIGINAL ANOMALY SERIES\n');
fprintf('============================================================\n');

l = 12;
p_RSI = 0.05;

RSI = zeros(n,1);

df = 2*l-2;

tcrit = tinv(1-p_RSI,df);

for i = l+1:n-l

    x1 = x(i-l:i-1);
    x2 = x(i:i+l-1);

    denom = sqrt((var(x1)+var(x2))/l);

    if denom > 0

        t_stat = abs(mean(x2)-mean(x1))/denom;

        if t_stat > tcrit
            RSI(i) = mean(x2)-mean(x1);
        end

    end

end

fprintf('Cut-off length = %d months\n',l);
fprintf('Significance level alpha = %.3f\n',p_RSI);
fprintf('Critical t value = %.5f\n',tcrit);
fprintf('Number of non-zero RSI detections = %d\n',sum(RSI~=0));


%% ========================================================================
% 18. AR(1) PREWHITENING
%
% x'_t = x_t - r1*x_(t-1)
%
% This is used as a sensitivity analysis, not silently substituted for
% the original series.
% ========================================================================

fprintf('\n============================================================\n');
fprintf('AR(1) PREWHITENING SENSITIVITY ANALYSIS\n');
fprintf('============================================================\n');

phi = r_lag1;

x_pw = x(2:end) - phi*x(1:end-1);

dates_pw = dates_monthly(2:end);

x_pw = x_pw - mean(x_pw,'omitnan');

n_pw = length(x_pw);

r_lag1_pw = corr( ...
    x_pw(1:end-1), ...
    x_pw(2:end), ...
    'Rows','complete');

fprintf('Original lag-1 r = %.6f\n',r_lag1);
fprintf('Prewhitened lag-1 r = %.6f\n',r_lag1_pw);


%% ========================================================================
% 19. PETTITT AFTER PREWHITENING
% ========================================================================

U_pw = zeros(n_pw,1);

for tt = 1:n_pw

    for i = 1:tt

        for j = tt+1:n_pw

            U_pw(tt) = U_pw(tt) + ...
                sign(x_pw(i)-x_pw(j));

        end

    end

end

[K_pw,tau_pw] = max(abs(U_pw));

p_pw = 2*exp((-6*K_pw^2)/(n_pw^3+n_pw^2));

p_pw = min(p_pw,1);

change_date_pw = dates_pw(tau_pw);

fprintf('\nPettitt after prewhitening:\n');
fprintf('Change point = %s\n', ...
    datestr(change_date_pw,'dd-mmm-yyyy'));
fprintf('K = %.5f\n',K_pw);
fprintf('p = %.8f\n',p_pw);


%% ========================================================================
% 20. RSI AFTER PREWHITENING
% ========================================================================

RSI_pw = zeros(n_pw,1);

for i = l+1:n_pw-l

    x1 = x_pw(i-l:i-1);
    x2 = x_pw(i:i+l-1);

    denom = sqrt((var(x1)+var(x2))/l);

    if denom > 0

        t_stat = abs(mean(x2)-mean(x1))/denom;

        if t_stat > tcrit
            RSI_pw(i) = mean(x2)-mean(x1);
        end

    end

end

fprintf('Non-zero RSI detections after prewhitening = %d\n', ...
    sum(RSI_pw~=0));


%% ========================================================================
% 21. FIGURE - MONTHLY SSS AND ANOMALIES
% ========================================================================

figure('Color','w','Position',[100 100 1100 700]);

subplot(2,1,1)

plot(dates_monthly,SSS_monthly,'k-', ...
    'LineWidth',1.5);

ylabel('SSS');
title('Monthly basin-mean SMOS-BEC SSS');
grid on;
box on;

subplot(2,1,2)

plot(dates_monthly,x,'k-', ...
    'LineWidth',1.5);

hold on;

yline(0,'--');

ylabel('SSS anomaly');
xlabel('Time');
title('Deseasonalized monthly SSS anomalies');
grid on;
box on;

exportgraphics(gcf, ...
    fullfile(outdir,'Figure_C10_monthly_SSS_anomalies.png'), ...
    'Resolution',600);


%% ========================================================================
% 22. FIGURE - AUTOCORRELATION
% ========================================================================

figure('Color','w','Position',[100 100 850 500]);

stem(acf_lags,acf_values,'filled');
hold on;

yline(acf_limit,'--');
yline(-acf_limit,'--');

xlabel('Lag (months)');
ylabel('Autocorrelation');
title('ACF of deseasonalized monthly SSS anomalies');

grid on;
box on;

exportgraphics(gcf, ...
    fullfile(outdir,'Figure_C10_ACF.png'), ...
    'Resolution',600);


%% ========================================================================
% 23. FIGURE - PETTITT
% ========================================================================

figure('Color','w','Position',[100 100 1100 450]);

plot(dates_monthly,x,'k-', ...
    'LineWidth',1.5);

hold on;

xline(change_date,'r--','LineWidth',2);
yline(0,'--');

ylabel('SSS anomaly');
xlabel('Time');

title(sprintf( ...
    'Pettitt change point: %s, p = %.4g', ...
    datestr(change_date,'mmm-yyyy'), ...
    p_pettitt));

grid on;
box on;

exportgraphics(gcf, ...
    fullfile(outdir,'Figure_C10_Pettitt.png'), ...
    'Resolution',600);


%% ========================================================================
% 24. FIGURE - CUSUM
% ========================================================================

figure('Color','w','Position',[100 100 1100 450]);

plot(dates_monthly,CUSUM,'k-', ...
    'LineWidth',2);

hold on;

yline(0,'--');

xlabel('Time');
ylabel('Cumulative sum');
title('CUSUM of deseasonalized monthly SSS anomalies');

grid on;
box on;

exportgraphics(gcf, ...
    fullfile(outdir,'Figure_C10_CUSUM.png'), ...
    'Resolution',600);


%% ========================================================================
% 25. FIGURE - RSI
% ========================================================================

figure('Color','w','Position',[100 100 1100 700]);

subplot(2,1,1)

plot(dates_monthly,x,'k-', ...
    'LineWidth',1.5);

hold on;
yline(0,'--');

ylabel('SSS anomaly');
title('Deseasonalized SSS anomalies');
grid on;
box on;

subplot(2,1,2)

plot(dates_monthly,RSI,'r-', ...
    'LineWidth',1.5);

hold on;
yline(0,'--');

ylabel('RSI');
xlabel('Time');

title(sprintf( ...
    'RSI-type analysis: cutoff = %d months, alpha = %.2f', ...
    l,p_RSI));

grid on;
box on;

exportgraphics(gcf, ...
    fullfile(outdir,'Figure_C10_RSI.png'), ...
    'Resolution',600);


%% ========================================================================
% 26. EXPORT MONTHLY SERIES
% ========================================================================

Tout = table( ...
    dates_monthly, ...
    SSS_monthly, ...
    x, ...
    CUSUM, ...
    RSI, ...
    'VariableNames', ...
    {'Date','SSS_monthly','SSS_anomaly','CUSUM','RSI'});

writetable(Tout, ...
    fullfile(outdir,'C10_monthly_SSS_change_point_series.csv'));


%% ========================================================================
% 27. EXPORT SUMMARY
% ========================================================================

Metric = {
    'Number_months'
    'Lag1_autocorrelation'
    'Approx_ACF_95_limit'
    'Effective_sample_size_AR1'
    'Pettitt_K'
    'Pettitt_p_conventional'
    'Pettitt_p_block_bootstrap'
    'Mean_anomaly_before_Pettitt'
    'Mean_anomaly_after_Pettitt'
    'Delta_after_minus_before'
    'RSI_cutoff_months'
    'RSI_alpha'
    'Lag1_after_prewhitening'
    'Pettitt_K_prewhitened'
    'Pettitt_p_prewhitened'
    };

Value = [
    n
    r_lag1
    acf_limit
    Neff
    K_pettitt
    p_pettitt
    p_pettitt_block
    mean_before
    mean_after
    delta_mean
    l
    p_RSI
    r_lag1_pw
    K_pw
    p_pw
    ];

Tsummary = table(Metric,Value);

writetable(Tsummary, ...
    fullfile(outdir,'C10_statistical_summary.csv'));


%% ========================================================================
% 28. EXPORT CHANGE-POINT DATES
% ========================================================================

Method = {
    'Pettitt_original'
    'Pettitt_AR1_prewhitened'
    };

ChangePoint = [
    change_date
    change_date_pw
    ];

Tdates = table(Method,ChangePoint);

writetable(Tdates, ...
    fullfile(outdir,'C10_change_point_dates.csv'));


%% ========================================================================
% 29. FINAL SCREEN SUMMARY
% ========================================================================

fprintf('\n\n============================================================\n');
fprintf('FINAL SUMMARY - REVIEWER 2 COMMENT 10\n');
fprintf('============================================================\n');

fprintf('\nMonthly observations: %d\n',n);

fprintf('\nAUTOCORRELATION\n');
fprintf('Lag-1 r = %.6f\n',r_lag1);
fprintf('Approximate effective n = %.2f\n',Neff);

fprintf('\nPETTITT - ORIGINAL ANOMALIES\n');
fprintf('Change point = %s\n', ...
    datestr(change_date,'mmm-yyyy'));
fprintf('K = %.5f\n',K_pettitt);
fprintf('Conventional p = %.8f\n',p_pettitt);
fprintf('Block-bootstrap p = %.8f\n',p_pettitt_block);

fprintf('\nCUSUM\n');
fprintf('Maximum = %.5f (%s)\n', ...
    CUSUM_max, ...
    datestr(dates_monthly(idx_cmax),'mmm-yyyy'));

fprintf('Minimum = %.5f (%s)\n', ...
    CUSUM_min, ...
    datestr(dates_monthly(idx_cmin),'mmm-yyyy'));

fprintf('\nRSI\n');
fprintf('Cutoff length = %d months\n',l);
fprintf('Alpha = %.3f\n',p_RSI);
fprintf('Non-zero detections = %d\n',sum(RSI~=0));

fprintf('\nPREWHITENING SENSITIVITY\n');
fprintf('Lag-1 before = %.6f\n',r_lag1);
fprintf('Lag-1 after  = %.6f\n',r_lag1_pw);

fprintf('Pettitt after prewhitening = %s\n', ...
    datestr(change_date_pw,'mmm-yyyy'));

fprintf('p after prewhitening = %.8f\n',p_pw);

fprintf('\nFiles saved in:\n%s\n',outdir);

fprintf('\n============================================================\n');
fprintf('END\n');
fprintf('============================================================\n');


%% ========================================================================
% 30. PUBLICATION-QUALITY SUPPLEMENTARY FIGURES
% Reviewer 2 - Comment 10
%
% IMPORTANT:
% This section DOES NOT recalculate any statistical analysis.
% It only uses variables already generated above.
%
% Outputs:
%   Supplementary_Figure_Sx_ChangePoint_Diagnostics.png
%   Supplementary_Figure_Sx_ChangePoint_Diagnostics.pdf
%   Supplementary_Figure_Sy_Prewhitening_Sensitivity.png
%   Supplementary_Figure_Sy_Prewhitening_Sensitivity.pdf
% ========================================================================

fprintf('\n============================================================\n');
fprintf('CREATING PUBLICATION-QUALITY SUPPLEMENTARY FIGURES\n');
fprintf('============================================================\n');

% -------------------------------------------------------------------------
% GENERAL GRAPHICAL SETTINGS
% -------------------------------------------------------------------------

fontName = 'Arial';
fontSize = 11;
fontSizePanel = 13;
lineWidth = 1.6;
axisWidth = 0.9;

% Useful dates
date_cusum_max = dates_monthly(idx_cmax);

% Colors
col_black = [0.10 0.10 0.10];
col_red   = [0.80 0.15 0.15];
col_blue  = [0.10 0.35 0.65];
col_gray  = [0.45 0.45 0.45];
col_light = [0.75 0.75 0.75];

%% ========================================================================
% SUPPLEMENTARY FIGURE Sx
%
% A = ACF
% B = Pettitt conventional + block-bootstrap result
% C = CUSUM
% D = RSI
% ========================================================================

figSx = figure( ...
    'Color','w', ...
    'Units','centimeters', ...
    'Position',[2 2 18 20]);

tl = tiledlayout(figSx,2,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');


% ========================================================================
% PANEL A - ACF
% ========================================================================

ax1 = nexttile(tl,1);

stem(acf_lags,acf_values, ...
    'filled', ...
    'Color',col_black, ...
    'MarkerFaceColor',col_black, ...
    'MarkerSize',3.5, ...
    'LineWidth',1.1);

hold on;

yline(acf_limit,'--', ...
    'Color',col_red, ...
    'LineWidth',1.2);

yline(-acf_limit,'--', ...
    'Color',col_red, ...
    'LineWidth',1.2);

yline(0,'-', ...
    'Color',col_gray, ...
    'LineWidth',0.7);

xlabel('Lag (months)');
ylabel('Autocorrelation');

xlim([-0.5 max(acf_lags)+0.5]);
ylim([-0.4 1.05]);

xticks(0:3:max(acf_lags));

grid on;
box on;

set(ax1, ...
    'FontName',fontName, ...
    'FontSize',fontSize, ...
    'LineWidth',axisWidth, ...
    'TickDir','out', ...
    'Layer','top');

% Panel letter
text(ax1,0.02,0.96,'A', ...
    'Units','normalized', ...
    'FontName',fontName, ...
    'FontSize',fontSizePanel, ...
    'FontWeight','bold', ...
    'VerticalAlignment','top');

% Statistical annotation
text(ax1,0.98,0.96, ...
    sprintf('r_1 = %.3f\n95%% bounds = \\pm%.3f', ...
    r_lag1,acf_limit), ...
    'Units','normalized', ...
    'HorizontalAlignment','right', ...
    'VerticalAlignment','top', ...
    'FontName',fontName, ...
    'FontSize',9, ...
    'BackgroundColor','w', ...
    'Margin',4);


% ========================================================================
% PANEL B - PETTITT
% ========================================================================

ax2 = nexttile(tl,2);

plot(dates_monthly,x, ...
    '-', ...
    'Color',col_black, ...
    'LineWidth',lineWidth);

hold on;

yline(0,'--', ...
    'Color',col_gray, ...
    'LineWidth',0.9);

xline(change_date,'--', ...
    'Color',col_red, ...
    'LineWidth',1.8);

ylabel('SSS anomaly');

xlim([dates_monthly(1) dates_monthly(end)]);
ylim([-0.25 0.25]);

grid on;
box on;

set(ax2, ...
    'FontName',fontName, ...
    'FontSize',fontSize, ...
    'LineWidth',axisWidth, ...
    'TickDir','out', ...
    'Layer','top');

text(ax2,0.02,0.96,'B', ...
    'Units','normalized', ...
    'FontName',fontName, ...
    'FontSize',fontSizePanel, ...
    'FontWeight','bold', ...
    'VerticalAlignment','top');

% Breakpoint label
yl = ylim(ax2);

text(ax2,change_date,yl(2)-0.03, ...
    sprintf('  %s',datestr(change_date,'mmm yyyy')), ...
    'Color',col_red, ...
    'FontName',fontName, ...
    'FontSize',9, ...
    'FontWeight','bold', ...
    'HorizontalAlignment','left', ...
    'VerticalAlignment','top');

% Requested statistical information
text(ax2,0.98,0.04, ...
    sprintf(['K = %.0f\n' ...
             'conventional p = %.5f\n' ...
             '12-month block-bootstrap p = %.3f'], ...
             K_pettitt,p_pettitt,p_pettitt_block), ...
    'Units','normalized', ...
    'HorizontalAlignment','right', ...
    'VerticalAlignment','bottom', ...
    'FontName',fontName, ...
    'FontSize',9, ...
    'BackgroundColor','w', ...
    'Margin',4);


% ========================================================================
% PANEL C - CUSUM
% ========================================================================

ax3 = nexttile(tl,3);

plot(dates_monthly,CUSUM, ...
    '-', ...
    'Color',col_black, ...
    'LineWidth',lineWidth);

hold on;

yline(0,'--', ...
    'Color',col_gray, ...
    'LineWidth',0.9);

% Mark maximum
plot(date_cusum_max,CUSUM_max, ...
    'o', ...
    'MarkerSize',6, ...
    'MarkerFaceColor',col_red, ...
    'MarkerEdgeColor',col_red);

xline(date_cusum_max,':', ...
    'Color',col_red, ...
    'LineWidth',1.2);

ylabel('Cumulative sum');
xlabel('Time');

xlim([dates_monthly(1) dates_monthly(end)]);

grid on;
box on;

set(ax3, ...
    'FontName',fontName, ...
    'FontSize',fontSize, ...
    'LineWidth',axisWidth, ...
    'TickDir','out', ...
    'Layer','top');

text(ax3,0.02,0.96,'C', ...
    'Units','normalized', ...
    'FontName',fontName, ...
    'FontSize',fontSizePanel, ...
    'FontWeight','bold', ...
    'VerticalAlignment','top');

text(ax3,0.98,0.96, ...
    sprintf('Maximum = %.3f\n%s', ...
    CUSUM_max,datestr(date_cusum_max,'mmm yyyy')), ...
    'Units','normalized', ...
    'HorizontalAlignment','right', ...
    'VerticalAlignment','top', ...
    'FontName',fontName, ...
    'FontSize',9, ...
    'BackgroundColor','w', ...
    'Margin',4);


% ========================================================================
% PANEL D - RSI
% ========================================================================

ax4 = nexttile(tl,4);

plot(dates_monthly,RSI, ...
    '-', ...
    'Color',col_blue, ...
    'LineWidth',1.5);

hold on;

yline(0,'-', ...
    'Color',col_gray, ...
    'LineWidth',0.8);

ylabel('RSI');
xlabel('Time');

xlim([dates_monthly(1) dates_monthly(end)]);

% Symmetric Y limits make positive/negative changes easier to interpret
rsiMax = max(abs(RSI));

if rsiMax > 0
    ylim([-1.15*rsiMax 1.15*rsiMax]);
end

grid on;
box on;

set(ax4, ...
    'FontName',fontName, ...
    'FontSize',fontSize, ...
    'LineWidth',axisWidth, ...
    'TickDir','out', ...
    'Layer','top');

text(ax4,0.02,0.96,'D', ...
    'Units','normalized', ...
    'FontName',fontName, ...
    'FontSize',fontSizePanel, ...
    'FontWeight','bold', ...
    'VerticalAlignment','top');

text(ax4,0.98,0.96, ...
    sprintf('cut-off = %d months\n\\alpha = %.2f', ...
    l,p_RSI), ...
    'Units','normalized', ...
    'HorizontalAlignment','right', ...
    'VerticalAlignment','top', ...
    'FontName',fontName, ...
    'FontSize',9, ...
    'BackgroundColor','w', ...
    'Margin',4);


% -------------------------------------------------------------------------
% GLOBAL FORMATTING
% -------------------------------------------------------------------------

% Same temporal ticks for panels B-D
temporalAxes = [ax2 ax3 ax4];

for aa = temporalAxes
    aa.XTick = datetime(2011:2021,1,1);
    aa.XTickLabel = string(2011:2021);
end

% Export high-resolution raster
exportgraphics(figSx, ...
    fullfile(outdir, ...
    'Supplementary_Figure_Sx_ChangePoint_Diagnostics.png'), ...
    'Resolution',600);

% Export vector PDF
exportgraphics(figSx, ...
    fullfile(outdir, ...
    'Supplementary_Figure_Sx_ChangePoint_Diagnostics.pdf'), ...
    'ContentType','vector');


%% ========================================================================
% SUPPLEMENTARY FIGURE Sy
%
% Sensitivity to AR(1) prewhitening
%
% A = ACF before and after prewhitening
% B = Prewhitened series + Pettitt candidate
% ========================================================================

% -------------------------------------------------------------------------
% Calculate complete ACF of prewhitened series for plotting only
% -------------------------------------------------------------------------

maxLag_pw = min(24,n_pw-1);

acf_pw = NaN(maxLag_pw+1,1);
acf_lags_pw = (0:maxLag_pw)';

acf_pw(1) = 1;

for lag = 1:maxLag_pw

    acf_pw(lag+1) = corr( ...
        x_pw(1:end-lag), ...
        x_pw(1+lag:end), ...
        'Rows','complete');

end

% Approximate white-noise bounds for prewhitened series
acf_limit_pw = 1.96/sqrt(n_pw);


% -------------------------------------------------------------------------
% CREATE FIGURE
% -------------------------------------------------------------------------

figSy = figure( ...
    'Color','w', ...
    'Units','centimeters', ...
    'Position',[2 2 18 16]);

tl2 = tiledlayout(figSy,2,1, ...
    'TileSpacing','compact', ...
    'Padding','compact');


% ========================================================================
% PANEL A - ACF BEFORE AND AFTER PREWHITENING
% ========================================================================

ax5 = nexttile(tl2,1);

hold on;

% Original ACF
plot(acf_lags,acf_values, ...
    '-o', ...
    'Color',col_black, ...
    'MarkerFaceColor',col_black, ...
    'MarkerSize',3.5, ...
    'LineWidth',1.4);

% Prewhitened ACF
plot(acf_lags_pw,acf_pw, ...
    '-o', ...
    'Color',col_blue, ...
    'MarkerFaceColor','w', ...
    'MarkerSize',3.5, ...
    'LineWidth',1.4);

% Confidence limits
yline(acf_limit,'--', ...
    'Color',col_red, ...
    'LineWidth',1);

yline(-acf_limit,'--', ...
    'Color',col_red, ...
    'LineWidth',1);

yline(0,'-', ...
    'Color',col_gray, ...
    'LineWidth',0.7);

xlabel('Lag (months)');
ylabel('Autocorrelation');

xlim([-0.5 24.5]);
ylim([-0.4 1.05]);

xticks(0:3:24);

legend( ...
    {'Original anomalies', ...
     'AR(1)-prewhitened anomalies', ...
     'Approx. 95% bounds'}, ...
    'Location','northeast', ...
    'Box','off', ...
    'FontSize',9);

grid on;
box on;

set(ax5, ...
    'FontName',fontName, ...
    'FontSize',fontSize, ...
    'LineWidth',axisWidth, ...
    'TickDir','out', ...
    'Layer','top');

text(ax5,0.02,0.96,'A', ...
    'Units','normalized', ...
    'FontName',fontName, ...
    'FontSize',fontSizePanel, ...
    'FontWeight','bold', ...
    'VerticalAlignment','top');

text(ax5,0.02,0.08, ...
    sprintf('lag-1: %.3f \\rightarrow %.3f', ...
    r_lag1,r_lag1_pw), ...
    'Units','normalized', ...
    'FontName',fontName, ...
    'FontSize',9, ...
    'BackgroundColor','w', ...
    'Margin',4);


% ========================================================================
% PANEL B - PETTITT AFTER PREWHITENING
% ========================================================================

ax6 = nexttile(tl2,2);

plot(dates_pw,x_pw, ...
    '-', ...
    'Color',col_black, ...
    'LineWidth',lineWidth);

hold on;

yline(0,'--', ...
    'Color',col_gray, ...
    'LineWidth',0.9);

xline(change_date_pw,'--', ...
    'Color',col_red, ...
    'LineWidth',1.8);

ylabel('Prewhitened SSS anomaly');
xlabel('Time');

xlim([dates_pw(1) dates_pw(end)]);

grid on;
box on;

set(ax6, ...
    'FontName',fontName, ...
    'FontSize',fontSize, ...
    'LineWidth',axisWidth, ...
    'TickDir','out', ...
    'Layer','top');

ax6.XTick = datetime(2011:2021,1,1);
ax6.XTickLabel = string(2011:2021);

text(ax6,0.02,0.96,'B', ...
    'Units','normalized', ...
    'FontName',fontName, ...
    'FontSize',fontSizePanel, ...
    'FontWeight','bold', ...
    'VerticalAlignment','top');

yl = ylim(ax6);

text(ax6,change_date_pw,yl(2)-0.05*range(yl), ...
    sprintf('  %s',datestr(change_date_pw,'mmm yyyy')), ...
    'Color',col_red, ...
    'FontName',fontName, ...
    'FontSize',9, ...
    'FontWeight','bold', ...
    'HorizontalAlignment','left', ...
    'VerticalAlignment','top');

text(ax6,0.98,0.05, ...
    sprintf(['candidate breakpoint = %s\n' ...
             'K = %.0f; p = %.3f'], ...
             datestr(change_date_pw,'mmm yyyy'), ...
             K_pw,p_pw), ...
    'Units','normalized', ...
    'HorizontalAlignment','right', ...
    'VerticalAlignment','bottom', ...
    'FontName',fontName, ...
    'FontSize',9, ...
    'BackgroundColor','w', ...
    'Margin',4);


% -------------------------------------------------------------------------
% EXPORT
% -------------------------------------------------------------------------

exportgraphics(figSy, ...
    fullfile(outdir, ...
    'Supplementary_Figure_Sy_Prewhitening_Sensitivity.png'), ...
    'Resolution',600);

exportgraphics(figSy, ...
    fullfile(outdir, ...
    'Supplementary_Figure_Sy_Prewhitening_Sensitivity.pdf'), ...
    'ContentType','vector');


%% ========================================================================
% FINAL MESSAGE
% ========================================================================

fprintf('\nPublication-quality figures saved:\n');

fprintf('%s\n',fullfile(outdir, ...
    'Supplementary_Figure_Sx_ChangePoint_Diagnostics.png'));

fprintf('%s\n',fullfile(outdir, ...
    'Supplementary_Figure_Sx_ChangePoint_Diagnostics.pdf'));

fprintf('%s\n',fullfile(outdir, ...
    'Supplementary_Figure_Sy_Prewhitening_Sensitivity.png'));

fprintf('%s\n',fullfile(outdir, ...
    'Supplementary_Figure_Sy_Prewhitening_Sensitivity.pdf'));

fprintf('\nDONE.\n');




%% ========================================================================
% FIGURE 8 - MAIN MANUSCRIPT
%
% Temporal organization of the 2011-2021 SMOS-BEC SSS record
%
% Panel A = Centered CUSUM of deseasonalized monthly SSS anomalies
% Panel B = RSI-type diagnostic (cutoff = 12 months, alpha = 0.05)
%
% IMPORTANT:
% This section DOES NOT recalculate any statistical analysis.
% It uses variables already calculated above:
% dates_monthly, CUSUM, RSI, l, p_RSI
%
% Outputs:
%   Figure_8_CUSUM_RSI.png   (600 dpi)
%   Figure_8_CUSUM_RSI.pdf   (vector)
% ========================================================================

fprintf('\n============================================================\n');
fprintf('CREATING FIGURE 8 - MAIN MANUSCRIPT\n');
fprintf('CUSUM + RSI-type diagnostic\n');
fprintf('============================================================\n');

%% ------------------------------------------------------------------------
% GRAPHICAL SETTINGS
% -------------------------------------------------------------------------

fontName      = 'Arial';
fontSize      = 11;
fontSizePanel = 13;

col_black = [0.10 0.10 0.10];
col_red   = [0.80 0.15 0.15];
col_gray  = [0.45 0.45 0.45];

%% ------------------------------------------------------------------------
% CREATE FIGURE
% -------------------------------------------------------------------------

fig8 = figure( ...
    'Color','w', ...
    'Units','centimeters', ...
    'Position',[2 2 18 15]);

tl8 = tiledlayout(fig8,2,1, ...
    'TileSpacing','compact', ...
    'Padding','compact');


%% ========================================================================
% PANEL A - CUSUM
% ========================================================================

ax8a = nexttile(tl8,1);

plot(dates_monthly,CUSUM, ...
    '-', ...
    'Color',col_black, ...
    'LineWidth',1.8);

hold on;

% Zero reference
yline(0,'--', ...
    'Color',col_gray, ...
    'LineWidth',0.9);

% Axis labels
ylabel('Cumulative sum');

% Temporal limits
xlim([dates_monthly(1) dates_monthly(end)]);

% Same yearly ticks across both panels
ax8a.XTick = datetime(2011:2021,1,1);
ax8a.XTickLabel = string(2011:2021);

grid on;
box on;

set(ax8a, ...
    'FontName',fontName, ...
    'FontSize',fontSize, ...
    'LineWidth',0.9, ...
    'TickDir','out', ...
    'Layer','top');

% Panel label
text(ax8a,0.015,0.94,'A', ...
    'Units','normalized', ...
    'FontName',fontName, ...
    'FontSize',fontSizePanel, ...
    'FontWeight','bold', ...
    'VerticalAlignment','top');


%% ========================================================================
% PANEL B - RSI-TYPE DIAGNOSTIC
% ========================================================================

ax8b = nexttile(tl8,2);

plot(dates_monthly,RSI, ...
    '-', ...
    'Color',col_red, ...
    'LineWidth',1.8);

hold on;

% Zero reference
yline(0,'-', ...
    'Color',col_gray, ...
    'LineWidth',0.8);

ylabel('RSI');
xlabel('Time');

xlim([dates_monthly(1) dates_monthly(end)]);

ax8b.XTick = datetime(2011:2021,1,1);
ax8b.XTickLabel = string(2011:2021);

% Symmetrical y-axis around zero
rsiMax = max(abs(RSI),[],'omitnan');

if rsiMax > 0
    ylim([-1.15*rsiMax 1.15*rsiMax]);
end

grid on;
box on;

set(ax8b, ...
    'FontName',fontName, ...
    'FontSize',fontSize, ...
    'LineWidth',0.9, ...
    'TickDir','out', ...
    'Layer','top');

% Panel label
text(ax8b,0.015,0.94,'B', ...
    'Units','normalized', ...
    'FontName',fontName, ...
    'FontSize',fontSizePanel, ...
    'FontWeight','bold', ...
    'VerticalAlignment','top');

% RSI parameters
text(ax8b,0.985,0.94, ...
    sprintf('cut-off = %d months; \\alpha = %.2f',l,p_RSI), ...
    'Units','normalized', ...
    'HorizontalAlignment','right', ...
    'VerticalAlignment','top', ...
    'FontName',fontName, ...
    'FontSize',9, ...
    'BackgroundColor','w', ...
    'Margin',3);


%% ------------------------------------------------------------------------
% LINK X AXES
% -------------------------------------------------------------------------

linkaxes([ax8a ax8b],'x');


%% ------------------------------------------------------------------------
% EXPORT
% -------------------------------------------------------------------------

pngFile = fullfile(outdir,'Figure_8_CUSUM_RSI.png');
pdfFile = fullfile(outdir,'Figure_8_CUSUM_RSI.pdf');

exportgraphics(fig8, ...
    pngFile, ...
    'Resolution',600);

exportgraphics(fig8, ...
    pdfFile, ...
    'ContentType','vector');


%% ------------------------------------------------------------------------
% FINAL MESSAGE
% -------------------------------------------------------------------------

fprintf('\nFIGURE 8 CREATED SUCCESSFULLY\n');
fprintf('PNG: %s\n',pngFile);
fprintf('PDF: %s\n',pdfFile);

fprintf('\nFigure structure:\n');
fprintf('A = centered CUSUM of deseasonalized monthly SSS anomalies\n');
fprintf('B = RSI-type diagnostic (cutoff = %d months, alpha = %.2f)\n', ...
    l,p_RSI);

fprintf('============================================================\n');