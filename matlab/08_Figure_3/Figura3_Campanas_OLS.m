%% FIGURA 3 — SMOS-BEC versus campañas, y regresión de residuales
% Reproduce los dos paneles con 178 perfiles originales (NO sintetiza puntos).
% Requiere R1C3_02_perfiles_independientes.csv, generado por:
% R1C3_VALIDACION_COMPLETA_FINAL_V3.m
% MATLAB R2025b. No requiere toolboxes para la regresion OLS.
% Mantiene escala de latitud identica, ejes alineados y fuentes uniformes.

clear; clc; close all;

%% 1. Seleccionar tabla real de perfiles independientes
[archivo, carpeta] = uigetfile('*.csv', ...
    'Selecciona R1C3_02_perfiles_independientes.csv');
if isequal(archivo, 0)
    error('No se selecciono ningun archivo.');
end
entrada = fullfile(carpeta, archivo);
T = readtable(entrada, 'VariableNamingRule','preserve');
requeridas = {'Latitud','SSS_InSitu','SSS_Satelite'};
if ~all(ismember(requeridas, T.Properties.VariableNames))
    error('El CSV debe contener: %s. Encontradas: %s', ...
        strjoin(requeridas, ', '), strjoin(T.Properties.VariableNames, ', '));
end
lat = double(T.Latitud(:));
insitu = double(T.SSS_InSitu(:));
sat = double(T.SSS_Satelite(:));
valido = isfinite(lat) & isfinite(insitu) & isfinite(sat);
if any(~valido)
    error('La tabla contiene %d perfiles con datos faltantes; verificar origen.',sum(~valido));
end
n = numel(lat);
if n ~= 178
    error('Se esperaban 178 perfiles independientes y se encontraron %d.',n);
end

%% 2. Residuales OLS: satelite menos in situ (opuesto al bias de Tabla 1)
y = sat - insitu;
X = [ones(n,1), lat];
beta = X \ y;
yhat = X * beta;
resid = y - yhat;
s2 = sum(resid.^2) / (n - 2);
C = s2 * inv(X' * X);
se_slope = sqrt(C(2,2));
R2 = 1 - sum(resid.^2)/sum((y-mean(y)).^2);
% t-critico bilateral usando betaincinv (MATLAB base)
% Para mayor compatibilidad, se usa normal inversa con erfcinv
% y un ajuste numerico t via betaincinv.
df = n-2;
prob = 0.975;
tcrit = sqrt(df*(1/betaincinv(2*(1-prob),df/2,0.5)-1));
ci_slope = beta(2) + [-1,1]*tcrit*se_slope;
tval = abs(beta(2)/se_slope);
pnom = betainc(df/(df+tval^2),df/2,0.5);

fprintf('\nFIGURA 3: AUDITORIA DE REGRESION\n');
fprintf('Perfiles independientes: %d\n',n);
fprintf('Pendiente: %.4f salinity units / grado N\n',beta(2));
fprintf('IC95 pendiente: [%.4f, %.4f]\n',ci_slope(1),ci_slope(2));
fprintf('p nominal: %.6g\n',pnom);
fprintf('R2: %.4f\n',R2);

% No presentar una figura como la del manuscrito si no corresponde al
% analisis documentado en la respuesta R2.
if abs(beta(2) - (-0.1160)) > 0.005 || abs(R2 - 0.1433) > 0.01
    error(['Los datos no reproducen la regresion R2 esperada: ' ...
        'slope=-0.1160, R2=0.1433. Revisar fuente/version del CSV.']);
end

%% 3. Prediccion de media e IC95 (NO intervalo de prediccion individual)
xgrid = linspace(22,28,301)';
Xg = [ones(numel(xgrid),1), xgrid];
ymedia = Xg * beta;
se_media = sqrt(sum((Xg*C).*Xg,2));
lo = ymedia - tcrit*se_media;
hi = ymedia + tcrit*se_media;

%% 4. Crear ejes identicos: misma posicion y rango X de 22 a 28
fig = figure('Color','w','Units','inches','Position',[1 1 7.4 9.5]);
ax1 = axes('Parent',fig,'Units','normalized','Position',[0.15 0.56 0.81 0.37]);
hold(ax1,'on');
scatter(ax1,lat,insitu,18,[0.06 0.40 0.73],'filled',...
    'MarkerFaceAlpha',0.85,'DisplayName','In situ');
scatter(ax1,lat,sat,18,[0.88 0.33 0.09],'filled',...
    'MarkerFaceAlpha',0.85,'DisplayName','SMOS-BEC');
ylim(ax1,[33 36.5]); ylabel(ax1,'SSS (salinity units)');
title(ax1,'(a) Oceanographic campaign profiles','FontWeight','bold');
text(ax1,22.12,36.27,{'N = 923 matchups','n = 178 independent profiles'},...
    'FontSize',9,'VerticalAlignment','top');
legend(ax1,'Location','northeast','Box','off');

ax2 = axes('Parent',fig,'Units','normalized','Position',[0.15 0.12 0.81 0.37]);
hold(ax2,'on');
fill(ax2,[xgrid;flipud(xgrid)],[lo;flipud(hi)],...
    [0.96 0.75 0.59],'EdgeColor','none','FaceAlpha',0.50,'HandleVisibility','off');
plot(ax2,[22 28],[0 0],'-','Color',[0.35 0.35 0.35],...
    'LineWidth',0.9,'HandleVisibility','off');
scatter(ax2,lat,y,22,[0.06 0.40 0.73],'filled',...
    'MarkerFaceAlpha',0.66,'HandleVisibility','off');
plot(ax2,xgrid,ymedia,'-','Color',[0.02 0.38 0.70],...
    'LineWidth',1.6,'HandleVisibility','off');
ylim(ax2,[-1.8 0.9]);
ylabel(ax2,'SMOS-BEC - in situ SSS (salinity units)');
xlabel(ax2,'Latitude (\circN)');
title(ax2,sprintf('(b) Campaign residuals (n = %d)',n),'FontWeight','bold');

for ax = [ax1 ax2]
    ax.XLim=[22 28]; ax.XTick=22:28;
    ax.FontName='Arial'; ax.FontSize=10;
    ax.LineWidth=0.85; ax.Box='on';
    ax.XGrid='on'; ax.YGrid='on';
    ax.GridAlpha=0.14;
    ax.Layer='top';
end
% Mismo borde izquierdo/derecho de regiones graficadas, garantizado.
assert(isequal(ax1.Position([1,3]),ax2.Position([1,3])));

%% 5. Exportar a 300 dpi (PNG y TIFF vectorial PDF opcional)
destino = fullfile(carpeta,'Figura3_reproducida');
if ~isfolder(destino), mkdir(destino); end
exportgraphics(fig,fullfile(destino,'Fig_3_Campaigns_OLS.png'),'Resolution',300);
exportgraphics(fig,fullfile(destino,'Fig_3_Campaigns_OLS.tif'),'Resolution',300);
exportgraphics(fig,fullfile(destino,'Fig_3_Campaigns_OLS.pdf'),'ContentType','vector');

% Dejar auditoria numerica junto con la figura
R=table(n,beta(2),ci_slope(1),ci_slope(2),pnom,R2,...
    'VariableNames',{'n_profiles','OLS_slope','CI95_low','CI95_high','p_nominal','R_squared'});
writetable(R,fullfile(destino,'auditoria_regresion_Fig3.csv'));

fprintf('\nExportacion finalizada en:\n%s\n',destino);
