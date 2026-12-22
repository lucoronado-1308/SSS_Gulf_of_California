% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% ===============================================================
%% Script completo: Salinidad promedio por latitud (22°–32°N)
% incluye analisis estaditicos de Bias, MAE, STD, RMSE y R, 
% intervalos de confianza al 95% para MAE y RMSE usando bootstrap.
%% ===============================================================
clearvars
clc
close all

addpath(fullfile(getenv('SSS_GOC_DATA_ROOT'),'toolboxes','m_map'));

%% --- RUTAS ---
folderWOA    = fullfile(getenv('SSS_GOC_DATA_ROOT'),'inputs','woa');
folderINSITU = fullfile(getenv('SSS_GOC_DATA_ROOT'),'inputs','in_situ');
folderSAT    = fullfile(getenv('SSS_GOC_DATA_ROOT'),'inputs','in_situ'); 
outputFolder = fullfile(getenv('SSS_GOC_DATA_ROOT'),'outputs');
if ~exist(outputFolder, 'dir'), mkdir(outputFolder); end

%% --- PARÁMETROS ---
lat_targets = 22:32; % latitudes enteras
tol_WOA_INS = 0.15;  % tolerancia para WOA e in situ
tol_SAT     = 0.25;  % tolerancia para satélite
yLimits     = [34 36];   % límites eje Y para todos los gráficos
minThreshold_WOA = 34.61; % filtrar WOA por valores mínimos
sal_min = 34.2; 
sal_max = 35.9;   

%% ===================== DATOS WOA =====================
fileWOA = fullfile(folderWOA, 'WOA_estacional.csv');
dataWOA = readtable(fileWOA);

LAT_WOA   = dataWOA.latitude2;
depth_WOA = dataWOA.depth;
Sal_WOA   = dataWOA.Salinity;
Sal_WOA(Sal_WOA < minThreshold_WOA) = NaN;

lat_WOA_sub = [];
mean_WOA = [];
std_WOA  = [];
min_WOA  = [];
max_WOA  = [];

for j = 1:length(lat_targets)
    idx = abs(LAT_WOA - lat_targets(j)) <= tol_WOA_INS;
    if any(idx)
        vals = Sal_WOA(idx);
        lat_WOA_sub(end+1) = lat_targets(j);
        mean_WOA(end+1) = mean(vals,'omitnan');
        std_WOA(end+1)  = std(vals,'omitnan');
        min_WOA(end+1)  = min(vals,[],'omitnan');
        max_WOA(end+1)  = max(vals,[],'omitnan');
    end
end

%% ===================== DATOS IN SITU =====================
fileINS = fullfile(folderINSITU, 'Base_GC_comp_insitu_02-19.csv');
dataINS = readtable(fileINS);

LAT_INS = dataINS.latitude;
Sal_INS = dataINS.Salinity;

lat_INS_sub = [];
mean_INS = [];
std_INS  = [];
min_INS  = [];
max_INS  = [];

for j = 1:length(lat_targets)
    idx = abs(LAT_INS - lat_targets(j)) <= tol_WOA_INS;
    if any(idx)
        vals = Sal_INS(idx);
        lat_INS_sub(end+1) = lat_targets(j);
        mean_INS(end+1) = mean(vals,'omitnan');
        std_INS(end+1)  = std(vals,'omitnan');
        min_INS(end+1)  = min(vals,[],'omitnan');
        max_INS(end+1)  = max(vals,[],'omitnan');
    end
end

%% ===================== DATOS SATELITAL =====================
fileSAT = fullfile(folderSAT, 'Salinidad_Golfo_2011-2021_v3.csv');
dataSAT = readtable(fileSAT);

LAT_data = dataSAT.Latitude;
Sal_data = dataSAT.Salinidad;

LAT_out  = [];
mean_sat = [];
std_sat  = [];
min_sat  = [];
max_sat  = [];

for j = 1:length(lat_targets)
    idx = abs(LAT_data - lat_targets(j)) <= tol_SAT;
    if any(idx)
        vals = Sal_data(idx);
        vals(vals < sal_min | vals > sal_max) = NaN;
        if any(~isnan(vals))
            LAT_out(end+1)  = lat_targets(j);
            mean_sat(end+1) = mean(vals,'omitnan');
            std_sat(end+1)  = std(vals,'omitnan');
            min_sat(end+1)  = min(vals,[],'omitnan');
            max_sat(end+1)  = max(vals,[],'omitnan');
        end
    end
end

%% ===================== GRAFICOS VERTICALES =====================
figure('Position',[100 100 800 1200]);
t = tiledlayout(4,1,'Padding','compact','TileSpacing','compact');

%  WOA
nexttile; hold on; box on;
errorbar(lat_WOA_sub, mean_WOA, std_WOA,'-ok','MarkerFaceColor','k','LineWidth',1.5);
plot(lat_WOA_sub, min_WOA,'-ob','LineWidth',1.2,'MarkerFaceColor','b');
plot(lat_WOA_sub, max_WOA,'-or','LineWidth',1.2,'MarkerFaceColor','r');
ylabel('Salinidad'); title('WOA'); ylim(yLimits); legend('Media ± std','Mín','Máx','Location','best');
set(gca,'XTickLabel',[]);

%  In situ
nexttile; hold on; box on;
errorbar(lat_INS_sub, mean_INS, std_INS,'-ok','MarkerFaceColor','k','LineWidth',1.5);
plot(lat_INS_sub, min_INS,'-ob','LineWidth',1.2,'MarkerFaceColor','b');
plot(lat_INS_sub, max_INS,'-or','LineWidth',1.2,'MarkerFaceColor','r');
ylabel('Salinidad'); title('In situ'); ylim(yLimits); legend('Media ± std','Mín','Máx','Location','best');
set(gca,'XTickLabel',[]);

%  Satélite
nexttile; hold on; box on;
errorbar(LAT_out, mean_sat, std_sat,'-ok','MarkerFaceColor','k','LineWidth',1.5);
plot(LAT_out, min_sat,'-ob','LineWidth',1.2,'MarkerFaceColor','b');
plot(LAT_out, max_sat,'-or','LineWidth',1.2,'MarkerFaceColor','r');
ylabel('Salinidad'); title('Satélite'); ylim(yLimits); legend('Media ± std','Mín','Máx','Location','best');
set(gca,'XTickLabel',[]);

%  Comparación
nexttile; hold on; box on;
errorbar(lat_WOA_sub, mean_WOA,std_WOA,'ok','MarkerFaceColor','k','LineWidth',1.5);
errorbar(lat_INS_sub, mean_INS,std_INS,'or','MarkerFaceColor','r','LineWidth',1.5);
errorbar(LAT_out, mean_sat,std_sat,'ob','MarkerFaceColor','b','LineWidth',1.5);
xlabel('Latitud (°N)'); ylabel('Salinidad'); title('Comparación WOA / In situ / Satélite'); ylim(yLimits);
legend({'WOA','In situ','Satélite'},'Location','best');

%% ===================== DIFERENCIAS ENTRE SERIES =====================
figure('Position',[100 100 900 500]); hold on; box on; grid on;

common_lat = intersect(intersect(lat_WOA_sub, lat_INS_sub), LAT_out);
mean_WOA_common = interp1(lat_WOA_sub, mean_WOA, common_lat);
mean_INS_common = interp1(lat_INS_sub, mean_INS, common_lat);
mean_sat_common = interp1(LAT_out, mean_sat, common_lat);

diff_WOA_INS = mean_WOA_common - mean_INS_common;
diff_WOA_SAT = mean_WOA_common - mean_sat_common;
diff_INS_SAT = mean_INS_common - mean_sat_common;

std_WOA_common = interp1(lat_WOA_sub, std_WOA, common_lat);
std_INS_common = interp1(lat_INS_sub, std_INS, common_lat);
std_sat_common = interp1(LAT_out, std_sat, common_lat);

errorbar(common_lat, diff_WOA_INS, std_WOA_common, 'ok','MarkerFaceColor','k');
errorbar(common_lat, diff_WOA_SAT, std_WOA_common, 'or','MarkerFaceColor','r');
errorbar(common_lat, diff_INS_SAT, std_INS_common, 'ob','MarkerFaceColor','b');

xlabel('Latitud (°N)'); ylabel('Δ Salinidad (psu)');
title('Diferencias entre series (WOA-In situ, WOA-Sat, In situ-Sat)');
legend({'WOA-In situ','WOA-Sat','In situ-Sat'},'Location','best');
grid on;

ymin = min([diff_WOA_INS, diff_WOA_SAT, diff_INS_SAT], [], 'omitnan') - 0.1;
ymax = max([diff_WOA_INS, diff_WOA_SAT, diff_INS_SAT], [], 'omitnan') + 0.1;
ylim([ymin ymax]);

%% ===================== CÁLCULO DE ESTADÍSTICOS ENTRE SERIES =====================
N_WOA = sum(~isnan(Sal_WOA));
N_INS = sum(~isnan(Sal_INS));

Sal_data_filt = Sal_data;
Sal_data_filt(Sal_data_filt < sal_min | Sal_data_filt > sal_max) = NaN;
N_SAT = sum(~isnan(Sal_data_filt));

common_lat = intersect(intersect(lat_WOA_sub, lat_INS_sub), LAT_out);
mean_WOA_common = interp1(lat_WOA_sub, mean_WOA, common_lat);
mean_INS_common = interp1(lat_INS_sub, mean_INS, common_lat);
mean_SAT_common = interp1(LAT_out, mean_sat, common_lat);

nboot = 1000;

%% ---------- 1. WOA vs In situ ----------
valid_idx = ~isnan(mean_WOA_common) & ~isnan(mean_INS_common);
woa_valid = mean_WOA_common(valid_idx);
ins_valid = mean_INS_common(valid_idx);
diff_WOA_INS = woa_valid - ins_valid;

N_pair_WOA_INS   = numel(diff_WOA_INS);
N_total_WOA_INS  = N_WOA + N_INS;

Bias_WOA_INS = mean(diff_WOA_INS);
MAE_WOA_INS  = mean(abs(diff_WOA_INS));
STD_WOA_INS  = std(diff_WOA_INS);
RMSE_WOA_INS = sqrt(mean(diff_WOA_INS.^2));
R_WOA_INS    = corr(woa_valid', ins_valid', 'Rows','complete');

Pct_within_03_WOA_INS = 100 * sum(abs(diff_WOA_INS) <= 0.3) / N_pair_WOA_INS;
Pct_out_03_WOA_INS    = 100 - Pct_within_03_WOA_INS;

e = diff_WOA_INS;
mae_boot = zeros(nboot,1);
rmse_boot = zeros(nboot,1);
Nboot = length(e);

for i = 1:nboot
    idx = randi(Nboot, Nboot, 1);
    sample = e(idx);
    mae_boot(i) = mean(abs(sample));
    rmse_boot(i) = sqrt(mean(sample.^2));
end

IC_mae_WOA_INS  = prctile(mae_boot,[2.5 97.5]);
IC_rmse_WOA_INS = prctile(rmse_boot,[2.5 97.5]);

%% ---------- 2. WOA vs Satélite ----------
valid_idx = ~isnan(mean_WOA_common) & ~isnan(mean_SAT_common);
woa_valid = mean_WOA_common(valid_idx);
sat_valid = mean_SAT_common(valid_idx);
diff_WOA_SAT = woa_valid - sat_valid;

N_pair_WOA_SAT   = numel(diff_WOA_SAT);
N_total_WOA_SAT  = N_WOA + N_SAT;

Bias_WOA_SAT = mean(diff_WOA_SAT);
MAE_WOA_SAT  = mean(abs(diff_WOA_SAT));
STD_WOA_SAT  = std(diff_WOA_SAT);
RMSE_WOA_SAT = sqrt(mean(diff_WOA_SAT.^2));
R_WOA_SAT    = corr(woa_valid', sat_valid', 'Rows','complete');

Pct_within_03_WOA_SAT = 100 * sum(abs(diff_WOA_SAT) <= 0.3) / N_pair_WOA_SAT;
Pct_out_03_WOA_SAT    = 100 - Pct_within_03_WOA_SAT;

e = diff_WOA_SAT;
mae_boot = zeros(nboot,1);
rmse_boot = zeros(nboot,1);
Nboot = length(e);

for i = 1:nboot
    idx = randi(Nboot, Nboot, 1);
    sample = e(idx);
    mae_boot(i) = mean(abs(sample));
    rmse_boot(i) = sqrt(mean(sample.^2));
end

IC_mae_WOA_SAT  = prctile(mae_boot,[2.5 97.5]);
IC_rmse_WOA_SAT = prctile(rmse_boot,[2.5 97.5]);

%% ---------- 3. In situ vs Satélite ----------
valid_idx = ~isnan(mean_INS_common) & ~isnan(mean_SAT_common);
ins_valid = mean_INS_common(valid_idx);
sat_valid = mean_SAT_common(valid_idx);
diff_INS_SAT = ins_valid - sat_valid;

N_pair_INS_SAT   = numel(diff_INS_SAT);
N_total_INS_SAT  = N_INS + N_SAT;

Bias_INS_SAT = mean(diff_INS_SAT);
MAE_INS_SAT  = mean(abs(diff_INS_SAT));
STD_INS_SAT  = std(diff_INS_SAT);
RMSE_INS_SAT = sqrt(mean(diff_INS_SAT.^2));
R_INS_SAT    = corr(ins_valid', sat_valid', 'Rows','complete');

Pct_within_03_INS_SAT = 100 * sum(abs(diff_INS_SAT) <= 0.3) / N_pair_INS_SAT;
Pct_out_03_INS_SAT    = 100 - Pct_within_03_INS_SAT;

e = diff_INS_SAT;
mae_boot = zeros(nboot,1);
rmse_boot = zeros(nboot,1);
Nboot = length(e);

for i = 1:nboot
    idx = randi(Nboot, Nboot, 1);
    sample = e(idx);
    mae_boot(i) = mean(abs(sample));
    rmse_boot(i) = sqrt(mean(sample.^2));
end

IC_mae_INS_SAT  = prctile(mae_boot,[2.5 97.5]);
IC_rmse_INS_SAT = prctile(rmse_boot,[2.5 97.5]);

%% ===================== MOSTRAR RESULTADOS  =====================
fprintf('\n=== ESTADÍSTICAS GLOBALES POR COMPARACIÓN ===\n');
fprintf('-------------------------------------------------------------------------------------------------------------\n');
fprintf('Comparación         N_pair  N_total    Bias      MAE        IC95%% MAE           STD      RMSE       IC95%% RMSE         R\n');
fprintf('-------------------------------------------------------------------------------------------------------------\n');
fprintf('WOA vs In situ      %5d   %6d   %7.4f   %7.4f   [%6.4f, %6.4f]   %7.4f   %7.4f   [%6.4f, %6.4f]   %6.3f\n', ...
    N_pair_WOA_INS, N_total_WOA_INS, Bias_WOA_INS, MAE_WOA_INS, IC_mae_WOA_INS(1), IC_mae_WOA_INS(2), ...
    STD_WOA_INS, RMSE_WOA_INS, IC_rmse_WOA_INS(1), IC_rmse_WOA_INS(2), R_WOA_INS);

fprintf('WOA vs Satélite     %5d   %6d   %7.4f   %7.4f   [%6.4f, %6.4f]   %7.4f   %7.4f   [%6.4f, %6.4f]   %6.3f\n', ...
    N_pair_WOA_SAT, N_total_WOA_SAT, Bias_WOA_SAT, MAE_WOA_SAT, IC_mae_WOA_SAT(1), IC_mae_WOA_SAT(2), ...
    STD_WOA_SAT, RMSE_WOA_SAT, IC_rmse_WOA_SAT(1), IC_rmse_WOA_SAT(2), R_WOA_SAT);

fprintf('In situ vs Satélite %5d   %6d   %7.4f   %7.4f   [%6.4f, %6.4f]   %7.4f   %7.4f   [%6.4f, %6.4f]   %6.3f\n', ...
    N_pair_INS_SAT, N_total_INS_SAT, Bias_INS_SAT, MAE_INS_SAT, IC_mae_INS_SAT(1), IC_mae_INS_SAT(2), ...
    STD_INS_SAT, RMSE_INS_SAT, IC_rmse_INS_SAT(1), IC_rmse_INS_SAT(2), R_INS_SAT);
fprintf('-------------------------------------------------------------------------------------------------------------\n');

fprintf('\n%% Dentro ±0.3 PSU:\n');
fprintf('WOA–In situ      = %.2f%%   | Fuera = %.2f%%\n', Pct_within_03_WOA_INS, Pct_out_03_WOA_INS);
fprintf('WOA–Satélite     = %.2f%%   | Fuera = %.2f%%\n', Pct_within_03_WOA_SAT, Pct_out_03_WOA_SAT);
fprintf('In situ–Satélite = %.2f%%   | Fuera = %.2f%%\n', Pct_within_03_INS_SAT, Pct_out_03_INS_SAT);
fprintf('-------------------------------------------------------------------------------------------------------------\n');