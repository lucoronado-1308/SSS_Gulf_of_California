%% =========================================================
% ZCIT vs SSS EN LA ENTRADA DEL GOLFO DE CALIFORNIA
% SIN SUAVIZADO
% Fig. 1: ZCIT vs SSS absoluta
% Fig. 2: ZCIT vs anomalía de SSS
% Entrada del Golfo: 22–24.5°N, -110 a -106°W
% =========================================================

clear; clc; close all

%% 1) ARCHIVOS

sss_file    = 'Salinidad_Golfo_2011_2021.csv';
precip_file = 'precip.mon.mean.nc';

fecha_ini = datetime(2014,1,1);
fecha_fin = datetime(2019,12,31);

%% 2) CARGAR SALINIDAD SATELITAL

S = readtable(sss_file);

S.Fecha = datetime(S.Tiempo,'InputFormat','dd-MMM-yyyy');

%% 3) DEFINIR ENTRADA DEL GOLFO

lat_min = 22.0;
lat_max = 24.5;
lon_min = -110.0;
lon_max = -106.0;

idx_entrada = ...
    S.Latitud  >= lat_min & S.Latitud  <= lat_max & ...
    S.Longitud >= lon_min & S.Longitud <= lon_max;

S_ent = S(idx_entrada,:);

fprintf('\nDatos satelitales en entrada del Golfo: %d\n', height(S_ent))
disp([min(S_ent.Fecha) max(S_ent.Fecha)])

if height(S_ent) == 0
    error('No hay datos en la entrada del Golfo.')
end

%% 4) PROMEDIO MENSUAL DE SSS

tt_sss = timetable(S_ent.Fecha, S_ent.Salinidad, ...
    'VariableNames', {'SSS'});

tt_sss.Properties.DimensionNames{1} = 'Time';
tt_sss = sortrows(tt_sss);

tt_sss = retime(tt_sss,'monthly','mean');
tt_sss = tt_sss(timerange(fecha_ini,fecha_fin,'closed'),:);

%% 5) CALCULAR ZCIT DESDE PRECIPITACIÓN

lat_p = ncread(precip_file,'lat');
lon_p = ncread(precip_file,'lon');
time_p = ncread(precip_file,'time');
precip = ncread(precip_file,'precip');

refDate = datetime(1800,1,1);
fecha_p = refDate + days(time_p);

lon_corr = lon_p;
lon_corr(lon_corr > 180) = lon_corr(lon_corr > 180) - 360;

idx_lat_zcit = find(lat_p >= 0 & lat_p <= 20);
idx_lon_zcit = find(lon_corr >= -115 & lon_corr <= -105);

lat_subset = lat_p(idx_lat_zcit);

ZCIT_lat = NaN(length(fecha_p),1);

for i = 1:length(fecha_p)

    P = squeeze(mean(precip(idx_lon_zcit, idx_lat_zcit, i), 1, 'omitnan'));

    if all(isnan(P)) || sum(P,'omitnan') == 0
        ZCIT_lat(i) = NaN;
    else
        ZCIT_lat(i) = sum(P(:).*lat_subset(:),'omitnan') ./ sum(P(:),'omitnan');
    end
end

tt_zcit = timetable(fecha_p(:), ZCIT_lat(:), ...
    'VariableNames', {'ZCIT'});

tt_zcit.Properties.DimensionNames{1} = 'Time';
tt_zcit = sortrows(tt_zcit);
tt_zcit = retime(tt_zcit,'monthly','mean');
tt_zcit = tt_zcit(timerange(fecha_ini,fecha_fin,'closed'),:);

%% 6) SINCRONIZAR

TT = synchronize(tt_sss, tt_zcit, 'intersection');

fecha = TT.Time;
SSS_abs = TT.SSS;
ZCIT = TT.ZCIT;

valid = ~isnan(SSS_abs) & ~isnan(ZCIT);

fecha = fecha(valid);
SSS_abs = SSS_abs(valid);
ZCIT = ZCIT(valid);

%% 7) ANOMALÍA DE SSS

SSS_anom = SSS_abs - mean(SSS_abs,'omitnan');

fprintf('\nDatos finales sincronizados: %d meses\n', length(fecha))
fprintf('Rango SSS entrada: %.3f - %.3f\n', min(SSS_abs), max(SSS_abs))
fprintf('Rango anomalía SSS: %.3f - %.3f\n', min(SSS_anom), max(SSS_anom))
fprintf('Rango ZCIT: %.3f - %.3f\n', min(ZCIT), max(ZCIT))

%% FIGURA 1: ZCIT vs SSS ABSOLUTA

figure('Color','w','Position',[100 100 1100 380])

yyaxis left
plot(fecha, ZCIT, '-o', ...
    'Color',[0 0.25 1], ...
    'MarkerFaceColor',[0 0.25 1], ...
    'LineWidth',1.8, ...
    'MarkerSize',5)

ylabel('ITCZ latitude (°N)', 'FontSize',16,'FontWeight','bold')
ylim([3 14])

yyaxis right
plot(fecha, SSS_abs, '-s', ...
    'Color',[1 0 0], ...
    'MarkerFaceColor',[1 0 0], ...
    'LineWidth',1.8, ...
    'MarkerSize',5)

ylabel('Sea surface salinity', 'FontSize',16,'FontWeight','bold')
xlabel('Time', 'FontSize',16,'FontWeight','bold')

grid on
box on
set(gca,'FontSize',14,'FontWeight','bold')

exportgraphics(gcf,'Figure_ITCZ_SSS_Entrance_absolute.png','Resolution',600)

%% FIGURA 2: ZCIT vs ANOMALÍA DE SSS

figure('Color','w','Position',[100 100 1100 380])

yyaxis left
plot(fecha, ZCIT, '-o', ...
    'Color',[0 0.25 1], ...
    'MarkerFaceColor',[0 0.25 1], ...
    'LineWidth',1.8, ...
    'MarkerSize',5)

ylabel('ITCZ latitude (°N)', 'FontSize',16,'FontWeight','bold')
ylim([3 14])

yyaxis right
plot(fecha, SSS_anom, '-s', ...
    'Color',[1 0 0], ...
    'MarkerFaceColor',[1 0 0], ...
    'LineWidth',1.8, ...
    'MarkerSize',5)

yline(0,'--k','LineWidth',1)

ylabel('Sea surface salinity anomaly', 'FontSize',16,'FontWeight','bold')
xlabel('Time', 'FontSize',16,'FontWeight','bold')

grid on
box on
set(gca,'FontSize',14,'FontWeight','bold')

exportgraphics(gcf,'Figure_ITCZ_SSS_Entrance_anomaly.png','Resolution',600)