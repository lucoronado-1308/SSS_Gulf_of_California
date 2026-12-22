% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% EXTRAER SOLO EL GOLFO, MAPA PROMEDIO Y GUARDAR CSV
clearvars
clc
close all

%% --- RUTAS ---
outputFolder = fullfile(getenv('SSS_GOC_DATA_ROOT'),'outputs');
if ~exist(outputFolder,'dir'); mkdir(outputFolder); end

%% --- PARÁMETROS ---
year_min = 2011;
year_max = 2021;

golfo_lat_min = 22;
golfo_lat_max = 32;
golfo_lon_min = -115;
golfo_lon_max = -106;

%% --- CARGAR DATOS ---
load('salinidad_concatenada.mat');   % sal_all, time_all
load('parametrosSSS.mat');           % LATsss, LONsss

LAT = LATsss; LON = LONsss;
clear LATsss LONsss

[m,n,t_total] = size(sal_all);

%% --- FILTRAR RANGO TEMPORAL ---
if ~exist('time_all','var')
    error('No existe la variable time_all. Verifica el archivo salinidad_concatenada.mat');
end
time_dt = time_all;
year_all = year(time_dt);
timeMask = year_all >= year_min & year_all <= year_max;

if ~any(timeMask)
    error('No se encontraron datos en el rango %d-%d.', year_min, year_max);
end

sal_all = sal_all(:,:,timeMask);
time_dt = time_dt(timeMask);
nt = size(sal_all,3);

%% --- CREAR MÁSCARA DEL GOLFO ---
mask_goc = LAT >= golfo_lat_min & LAT <= golfo_lat_max & ...
           LON >= golfo_lon_min & LON <= golfo_lon_max;

rows = any(mask_goc,2);
cols = any(mask_goc,1);

rmin = find(rows,1,'first'); rmax = find(rows,1,'last');
cmin = find(cols,1,'first'); cmax = find(cols,1,'last');

LAT_sub  = LAT(rmin:rmax, cmin:cmax);
LON_sub  = LON(rmin:rmax, cmin:cmax);
mask_sub = mask_goc(rmin:rmax, cmin:cmax);
sal_sub  = sal_all(rmin:rmax, cmin:cmax, :);

%% --- MAPA DE SALINIDAD PROMEDIO EN EL GOLFO ---
sal_mean = mean(sal_sub,3,'omitnan');

figure;
imagesc(LON_sub(1,:), LAT_sub(:,1), sal_mean);
set(gca,'YDir','normal');
xlabel('Longitud (°E)'); ylabel('Latitud (°N)');
title(sprintf('Salinidad promedio en el Golfo %d-%d',year_min,year_max));
colorbar;
colormap(parula);
caxis([34 36]);

%% --- EXPORTAR A CSV ---
% Aplanar matrices
[m_sub,n_sub,nt] = size(sal_sub);
LAT_vec = repmat(LAT_sub(:), nt, 1);
LON_vec = repmat(LON_sub(:), nt, 1);
TIME_vec = repelem(time_dt(:), m_sub*n_sub, 1);
SAL_vec = reshape(sal_sub, m_sub*n_sub*nt, 1);

% Crear tabla
T = table(LAT_vec, LON_vec, TIME_vec, SAL_vec, ...
          'VariableNames',{'Latitud','Longitud','Tiempo','Salinidad'});

% Guardar CSV
outputFile = fullfile(outputFolder, sprintf('Salinidad_Golfo_%d-%d.csv',year_min,year_max));
writetable(T, outputFile);

fprintf('✅ Datos del Golfo guardados en: %s\n', outputFile);
