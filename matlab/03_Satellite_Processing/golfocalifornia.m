%% EXTRAER SOLO EL GOLFO, MAPA PROMEDIO Y PROMEDIOS POR LATITUD
clearvars
clc
close all

%% --- RUTAS (ajusta si es necesario) ---
% addpath('/ruta/a/m_map'); % descomenta si usas m_map

%% --- PARÁMETROS ---
% Rango temporal que quieres usar (ajusta si lo deseas)
year_min = 2011;
year_max = 2021;

% Límites del Golfo de California (ajusta si quieres extender)
golfo_lat_min = 22;
golfo_lat_max = 32;
golfo_lon_min = -115;
golfo_lon_max = -106;

% Límites para la gráfica de salinidad vs latitud
yLimits = [34.2 36];

% Umbral de tolerancia si quieres agrupar latitudes por filas (no usado aquí)
tol = 0.25;

%% --- CARGAR DATOS ---
% Deben existir en workspace: sal_all (m×n×t), time_all (datetime), LATsss, LONsss
load('salinidad_concatenada.mat');   % -> sal_all, time_all (ajusta si el .mat tiene otros nombres)
load('parametrosSSS.mat');           % -> LATsss, LONsss

% Renombrar a variables estándar
LAT = LATsss;
LON = LONsss;
clear LATsss LONsss

% Dimensiones originales
[m,n,t_total] = size(sal_all);

%% --- FILTRAR RANGO TEMPORAL (2011-2021) ---
if ~exist('time_all','var')
    error('No existe la variable time_all. Verifica el archivo salinidad_concatenada.mat');
end
time_dt = time_all;
year_all = year(time_dt);
timeMask = year_all >= year_min & year_all <= year_max;

if ~any(timeMask)
    error('No se encontraron datos en el rango %d-%d. Revisar time_all.', year_min, year_max);
end

sal_all = sal_all(:,:,timeMask);
time_dt = time_dt(timeMask);
nt = size(sal_all,3);

%% --- CREAR MÁSCARA DEL GOLFO (EN LA GRILLA COMPLETA) ---
mask_goc = LAT >= golfo_lat_min & LAT <= golfo_lat_max & ...
           LON >= golfo_lon_min & LON <= golfo_lon_max;

if ~any(mask_goc(:))
    error('La máscara del Golfo quedó vacía: verifica los límites de lat/lon.');
end

%% --- RECORTAR LA GRILLA AL BOUNDING BOX DEL GOLFO (para trabajar sólo con esa submatriz) ---
rows = any(mask_goc,2);   % filas que contienen al menos un píxel del Golfo
cols = any(mask_goc,1);   % columnas que contienen al menos un píxel del Golfo

rmin = find(rows,1,'first'); rmax = find(rows,1,'last');
cmin = find(cols,1,'first'); cmax = find(cols,1,'last');

LAT_sub  = LAT(rmin:rmax, cmin:cmax);
c  = LON(rmin:rmax, cmin:cmax);
mask_sub = mask_goc(rmin:rmax, cmin:cmax);
sal_sub  = sal_all(rmin:rmax, cmin:cmax, :);  % m_sub x n_sub x nt
clear LAT LON mask_goc sal_all

%% --- PROMEDIO TEMPORAL DEL GOLFO (mapa) ---
sal_mean_gulf = mean(sal_sub, 3, 'omitnan');   % promedio temporal por píxel
% Asegurarnos de que fuera del Golfo quede NaN para no considerarlo en el mapa
sal_mean_gulf(~mask_sub) = NaN;

%% --- FIGURA 1: MAPA PROMEDIO DEL GOLFO ---
figure('Units','normalized','Position',[0.1 0.1 0.6 0.6]);
if exist('m_proj','file') == 2
    % Usando m_map
    try
        m_proj('mercator','lon',[min(LON_sub(:)) max(LON_sub(:))],'lat',[min(LAT_sub(:)) max(LAT_sub(:))]);
        hold on
        m_pcolor(LON_sub, LAT_sub, double(sal_mean_gulf));
        shading flat
        colorbar
        caxis([34 36])  % ajusta según necesites
        % contorno del Golfo
        m_contour(LON_sub, LAT_sub, double(mask_sub), [1 1], 'k', 'LineWidth', 1.2);
        m_coast('patch',[0.7 0.7 0.7]);
        m_grid('box','fancy','tickdir','out');
        title(sprintf('Salinidad promedio %d-%d (solo Golfo de California)', year_min, year_max));
    catch ME
        warning('Error usando m_map: %s\nSe usará pcolor en su lugar.', ME.message);
        axesMapFallback = true;
    end
else
    axesMapFallback = true;
end

if exist('axesMapFallback','var') && axesMapFallback
    % Fallback sin m_map
    p = pcolor(LON_sub, LAT_sub, double(sal_mean_gulf));
    set(p,'EdgeColor','none');
    axis equal tight
    colorbar
    caxis([34 36])
    hold on
    contour(LON_sub, LAT_sub, double(mask_sub), [1 1], 'k', 'LineWidth', 1.2); % borde del Golfo
    xlabel('Lon'); ylabel('Lat');
    title(sprintf('Salinidad promedio %d-%d (solo Golfo de California) - fallback', year_min, year_max));
end

%% --- CÁLCULO DE PROMEDIOS POR LATITUD (usar SOLO píxeles dentro del Golfo) ---
% Vamos a recorrer cada fila (cada latitud de la subgrilla), promediar en lon solo donde mask_sub es true.
nrows_sub = size(LAT_sub,1);

lat_vals = []; mean_lat = []; std_lat = []; min_lat = []; max_lat = [];

for r = 1:nrows_sub
    cols_idx = find(mask_sub(r,:));  % columnas (longitudes) válidas en esta latitud dentro del Golfo
    if isempty(cols_idx)
        continue
    end

    % Extraer serie temporal de cada píxel (cols_idx) en la fila r
    npix = numel(cols_idx);
    tmp = nan(npix, nt);
    for k = 1:npix
        % squeeze devuelve [nt x 1] -> trasponer para [1 x nt]
        vec = squeeze(sal_sub(r, cols_idx(k), :));
        tmp(k, :) = vec(:)';  % fila por píxel
    end

    % Serie temporal promedio espacial en esa latitud (solo píxeles del Golfo)
    vals_time = mean(tmp, 1, 'omitnan');  % 1 x nt

    % Opcional: filtrar valores extremos (igual que en tu código)
    vals_time(vals_time <= 34.2 | vals_time >= 36) = NaN;

    if ~all(isnan(vals_time))
        lat_here = mean(LAT_sub(r, cols_idx), 'omitnan'); % latitud representativa para esa fila
        lat_vals(end+1) = lat_here;
        mean_lat(end+1) = mean(vals_time, 'omitnan');
        std_lat(end+1)  = std(vals_time, 0, 'omitnan');
        min_lat(end+1)  = min(vals_time, [], 'omitnan');
        max_lat(end+1)  = max(vals_time, [], 'omitnan');
    end
end
%% --- FIGURA 2: SALINIDAD (PROMEDIO) VS LATITUD ---

figure('Units','normalized','Position',[0.15 0.15 0.5 0.4]);
hold on; box on;
if isempty(lat_vals)
    warning('No se obtuvieron promedios por latitud (lat_vals vacío). Revisa la máscara y los límites.');
else
    errorbar(lat_vals, mean_lat, std_lat, '-ok', 'MarkerFaceColor','k', 'LineWidth', 1.5);
    plot(lat_vals, min_lat, '-ob', 'LineWidth', 1.2, 'MarkerFaceColor','b');
    plot(lat_vals, max_lat, '-or', 'LineWidth', 1.2, 'MarkerFaceColor','r');
    xlabel('Latitud (°N)');
    ylabel('Salinidad');
    title(sprintf('Salinidad promedio por latitud (Golfo) %d-%d', year_min, year_max));
    ylim(yLimits);
    legend('Media ± std','Mín','Máx','Location','best');
    grid on;
end

%% %% --- CÁLCULO DE PROMEDIOS POR LATITUD ENTERA (22 a 32) ---
lat_targets = 22:32;  % latitudes enteras de interés
tol = 0.15;           % tolerancia alrededor de cada latitud

lat_vals = []; mean_lat = []; std_lat = []; min_lat = []; max_lat = [];

for j = 1:length(lat_targets)
    % Máscara para esa latitud (dentro del Golfo y cerca de lat_target)
    idx_lat = abs(LAT_sub - lat_targets(j)) <= tol;
    idx = idx_lat & mask_sub;

    if any(idx(:))
        % Expandir máscara a 3D
        mask3D = repmat(idx, 1, 1, nt);

        % Extraer valores de salinidad
        vals_all = sal_sub(mask3D);

        % Reorganizar a [pixeles × tiempo]
        npix = sum(idx(:));
        vals_mat = reshape(vals_all, npix, nt);

        % Promedio espacial para cada tiempo
        vals_time = mean(vals_mat, 1, 'omitnan');

        % Filtrar extremos opcionales
        vals_time(vals_time <= 34.2 | vals_time >= 36) = NaN;

        % Guardar estadísticas si hay datos válidos
        if ~all(isnan(vals_time))
            lat_vals(end+1) = lat_targets(j);
            mean_lat(end+1) = mean(vals_time, 'omitnan');
            std_lat(end+1)  = std(vals_time, 0, 'omitnan');
            min_lat(end+1)  = min(vals_time, [], 'omitnan');
            max_lat(end+1)  = max(vals_time, [], 'omitnan');
        end
    else
        fprintf('No hay datos en la latitud %d°N dentro del Golfo.\n', lat_targets(j));
    end
end

%% --- FIGURA 3: SALINIDAD (PROMEDIO) VS LATITUD ---
figure('Units','normalized','Position',[0.15 0.15 0.5 0.4]);
hold on; box on;
errorbar(lat_vals, mean_lat, std_lat, '-ok', 'MarkerFaceColor','k', 'LineWidth', 1.5);
plot(lat_vals, min_lat, '-ob', 'LineWidth', 1.2, 'MarkerFaceColor','b');
plot(lat_vals, max_lat, '-or', 'LineWidth', 1.2, 'MarkerFaceColor','r');
xlabel('Latitud (°N)');
ylabel('Salinidad');
title(sprintf('Salinidad promedio por latitud (Golfo) %d-%d', year_min, year_max));
ylim(yLimits);
legend('Media ± std','Mín','Máx','Location','best');
grid on;
%% --- FIGURA 1: MAPA PROMEDIO DEL GOLFO + LÍNEAS DE LATITUD ---
figure('Units','normalized','Position',[0.1 0.1 0.6 0.6]);

if exist('m_proj','file') == 2
    % Usando m_map
    m_proj('mercator','lon',[min(LON_sub(:)) max(LON_sub(:))],'lat',[min(LAT_sub(:)) max(LAT_sub(:))]);
    hold on
    m_pcolor(LON_sub, LAT_sub, double(sal_mean_gulf));
    shading flat
    colorbar
    caxis([34 36])  
    m_contour(LON_sub, LAT_sub, double(mask_sub), [1 1], 'k', 'LineWidth', 1.2);
    m_coast('patch',[0.7 0.7 0.7]);
    m_grid('box','fancy','tickdir','out');
    title(sprintf('Salinidad promedio %d-%d (solo Golfo de California)', year_min, year_max));

    % Añadir líneas horizontales en las latitudes 22–32°N
    for lat_line = 22:32
        m_line([golfo_lon_min golfo_lon_max], [lat_line lat_line], 'Color','r','LineStyle','--','LineWidth',1);
    end

else
    % Fallback sin m_map
    p = pcolor(LON_sub, LAT_sub, double(sal_mean_gulf));
    set(p,'EdgeColor','none');
    axis equal tight
    colorbar
    caxis([34 36])
    hold on
    contour(LON_sub, LAT_sub, double(mask_sub), [1 1], 'k', 'LineWidth', 1.2);
    xlabel('Longitud'); ylabel('Latitud');
    title(sprintf('Salinidad promedio %d-%d (solo Golfo de California)', year_min, year_max));

    % Líneas horizontales
    for lat_line = 22:32
        plot([golfo_lon_min golfo_lon_max], [lat_line lat_line], 'r--','LineWidth',1);
    end
end
