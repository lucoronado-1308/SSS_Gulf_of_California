% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% ========================================
% SERIE TEMPORAL DE SALINIDAD EN EL GOLFO DE CALIFORNIA
% Fechas y región definidas por el usuario
%% ========================================

clearvars
clc
close all

%% --- 1. RUTAS Y CARGA DE DATOS ---
addpath(fullfile(getenv('SSS_GOC_DATA_ROOT'),'toolboxes','m_map'))
addpath(fullfile(getenv('SSS_GOC_DATA_ROOT'),'inputs','daily_salinity'))

load('salinidad_concatenada.mat')  % contiene: sal_all (m x n x t), LAT, LON, time_all

%% --- 2. AJUSTAR VECTOR DE TIEMPO ---
[m,n,t] = size(sal_all);

if numel(time_all) ~= t
    warning('⚠️ Ajustando time_all para que coincida con la tercera dimensión de sal_all.')
    if numel(time_all) > t
        time_all = time_all(1:t);
    else
        % Suponiendo datos diarios consecutivos
        dt = mode(diff(time_all));   
        time_all = time_all(1):dt:time_all(1)+(t-1)*dt;
        time_all = time_all(:);
    end
end

%% --- 3. DEFINIR PERIODO DE INTERÉS ---
fecha_inicio = datetime(2017,11,1);  % Inicio
fecha_fin    = datetime(2019,5,31);   % Fin

idx_time = (time_all >= fecha_inicio & time_all <= fecha_fin);

time_golfo = time_all(idx_time);
sal_golfo  = sal_all(:,:,idx_time);   % m x n x t_sub

%% --- 4. FILTRAR REGIÓN (GOLFO DE CALIFORNIA) ---
mask = LAT >= 22 & LAT <= 32 & LON >= -114.125 & LON <= -106.125;

for k = 1:length(time_golfo)
    tmp = sal_golfo(:,:,k);
    tmp(~mask) = NaN;  % fuera del Golfo → NaN
    sal_golfo(:,:,k) = tmp;
end

%% --- 5. PROMEDIO ESPACIAL DIARIO ---
sal_promedio = squeeze(nanmean(nanmean(sal_golfo,1),2));  % promedio sobre m x n
sal_promedio = sal_promedio(:);  % vector columna

%% --- 6. FILTRAR SOLO VALORES > 34 (opcional) ---
sal_filtrada = sal_promedio;
sal_filtrada(sal_filtrada <= 34) = NaN;

%% --- 7. GRAFICAR SERIE TEMPORAL ---
figure;
hold on; box on; grid on;

plot(time_golfo, sal_promedio, '-k', 'LineWidth', 1, 'DisplayName','Promedio diario (Golfo)');
plot(time_golfo, sal_filtrada, '-ob', 'MarkerFaceColor','b', ...
    'MarkerSize',4, 'LineWidth',1.2, 'DisplayName','Promedio > 34');

xlabel('Fecha','FontSize',12)
ylabel('Salinidad (psu)','FontSize',12)

% Título automático con fechas
titulo = sprintf('Serie temporal de salinidad (Golfo de California: %s – %s)', ...
    datestr(min(time_golfo),'dd-mmm-yyyy'), datestr(max(time_golfo),'dd-mmm-yyyy'));
title(titulo,'FontSize',14)

legend('Location','best')
xtickformat('yyyy-MM-dd')
