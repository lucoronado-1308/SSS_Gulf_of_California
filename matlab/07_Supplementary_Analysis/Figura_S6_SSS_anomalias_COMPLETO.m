% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% FIGURA SUPLEMENTARIA S6: ANOMALIAS MENSUALES DE SSS (2011-2021)
% Reviewer 2, Comment 19. MATLAB R2025b. Script lineal, sin funciones locales.
% Cada archivo SSSYYYYMM.mat contiene sss [lat x lon x observaciones].
% Se promedia primero dentro de cada mes; despues por banda latitudinal.
clearvars; close all; clc;

%% 1. Rutas exactas
root = getenv('SSS_GOC_DATA_ROOT');
inputDir = fullfile(root,'Datos_paper_Salinidad','datos satelite','Sal_diario');
outputDir = fullfile(root,'Figura_S6_anomalias_SSS');
if ~isfolder(inputDir), error('No existe la carpeta: %s',inputDir); end
if ~isfolder(outputDir), mkdir(outputDir); end

%% 2. Coordenadas (busqueda automatica del archivo de parametros)
coordFile = fullfile(root,'parametrosSSS.mat');
if ~isfile(coordFile), coordFile = fullfile(inputDir,'parametrosSSS.mat'); end
if ~isfile(coordFile)
    candidates = dir(fullfile(root,'**','parametrosSSS.mat'));
    if isempty(candidates), error('No se encontro parametrosSSS.mat bajo %s',root); end
    coordFile = fullfile(candidates(1).folder,candidates(1).name);
end
C = load(coordFile,'LATsss','LONsss');
LAT = double(C.LATsss); LON = double(C.LONsss);
assert(isequal(size(LAT),size(LON)),'LAT y LON tienen tamanos diferentes.');

%% 3. Serie mensual completa: 125 meses enero 2011-mayo 2021
monthDates = (datetime(2011,1,1):calmonths(1):datetime(2021,5,1))';
nt = numel(monthDates);
latEdges = 22:0.25:32;  % bandas de 0.25 grados
latCenters = (latEdges(1:end-1)+latEdges(2:end))/2;
nLat = numel(latCenters);
monthlyLat = nan(nLat,nt);
monthlyGrid = nan([size(LAT),nt]);
missingFiles = strings(0,1);
regionMask = LAT>=22 & LAT<=32 & LON>=-115 & LON<=-105;
assert(any(regionMask(:)),'No hay pixeles en el dominio seleccionado.');

for k=1:nt
    fn = sprintf('SSS%04d%02d.mat',year(monthDates(k)),month(monthDates(k)));
    fp = fullfile(inputDir,fn);
    if ~isfile(fp)
        missingFiles(end+1,1)=string(fn);
        warning('Archivo faltante: %s',fp);
        continue
    end
    D=load(fp,'sss');
    if ~isfield(D,'sss'), error('%s no contiene la variable sss.',fp); end
    S=double(D.sss);
    if size(S,1)~=size(LAT,1) || size(S,2)~=size(LAT,2)
        error('Dimensiones incompatibles en %s: sss=%s, LAT=%s',fn,mat2str(size(S)),mat2str(size(LAT)));
    end
    % No filtrar por valor de salinidad; solamente datos no finitos.
    S(~isfinite(S))=NaN;
    monthly = mean(S,3,'omitnan');
    monthly(~regionMask)=NaN;
    monthlyGrid(:,:,k)=monthly;
    for j=1:nLat
        if j<nLat
            band = regionMask & LAT>=latEdges(j) & LAT<latEdges(j+1);
        else
            band = regionMask & LAT>=latEdges(j) & LAT<=latEdges(j+1);
        end
        values=monthly(band);
        if any(isfinite(values)), monthlyLat(j,k)=mean(values,'omitnan'); end
    end
end

%% 4. Climatologia mensual por banda de latitud
% Se utilizan todos los anos disponibles dentro de enero 2011-mayo 2021.
climLat=nan(nLat,12);
for mm=1:12
    idx=month(monthDates)==mm;
    climLat(:,mm)=mean(monthlyLat(:,idx),2,'omitnan');
end
anomLat=nan(size(monthlyLat));
for k=1:nt
    anomLat(:,k)=monthlyLat(:,k)-climLat(:,month(monthDates(k)));
end

%% 5. Controles de calidad metodologicos
validMonths=sum(any(isfinite(monthlyLat),1));
fprintf('Meses previstos: %d; meses con datos: %d; archivos faltantes: %d\n',nt,validMonths,numel(missingFiles));
if validMonths<nt
    warning('Serie incompleta. No afirmar que hay 125 meses observados.');
end
for mm=1:12
    x=anomLat(:,month(monthDates)==mm);
    v=mean(x,2,'omitnan');
    if any(abs(v(isfinite(v)))>1e-10)
        warning('La climatologia del mes %d no esta centrada exactamente en cero.',mm);
    end
end

%% 6. Hovmoller: escala simetrica y centrada en cero
validAnom=abs(anomLat(isfinite(anomLat)));
if isempty(validAnom), error('No se encontraron anomalías validas.'); end
limit=max(0.1,ceil(prctile(validAnom,98)*10)/10);
fig=figure('Color','w','Units','pixels','Position',[100 100 1350 590]);
ax=axes(fig,'Position',[.085 .17 .79 .72]);
imagesc(ax,datenum(monthDates),latCenters,anomLat);
set(ax,'YDir','normal','FontName','Arial','FontSize',12,'Box','on','Layer','top');
colormap(ax,interp1([0 .5 1],[0.13 .32 .72;1 1 1;.72 .17 .13],linspace(0,1,256)));
clim(ax,[-limit limit]);
cb=colorbar(ax,'eastoutside'); cb.Label.String='SSS anomaly'; cb.FontSize=11;
hold(ax,'on');
xline(ax,datenum(datetime(2014,1,1)),'k--','LineWidth',1.2);
xline(ax,datenum(datetime(2017,1,1)),'k--','LineWidth',1.2);
ylim(ax,[22 32]); xlim(ax,[datenum(datetime(2011,1,1)) datenum(datetime(2021,5,1))]);
xticks(ax,datenum(datetime(2011:2021,1,1)));
datetick(ax,'x','yyyy','keepticks','keeplimits');
xlabel(ax,'Year'); ylabel(ax,'Latitude (°N)');
title(ax,'Monthly sea surface salinity anomalies (2011–2021)','FontWeight','bold');

%% 7. Exportar datos y figuras
save(fullfile(outputDir,'Figure_S6_SSS_anomalies_data.mat'), ...
    'monthDates','latEdges','latCenters','monthlyLat','climLat','anomLat', ...
    'monthlyGrid','missingFiles','regionMask','-v7.3');
exportgraphics(fig,fullfile(outputDir,'Figure_S6_SSS_anomalies.png'),'Resolution',600);
exportgraphics(fig,fullfile(outputDir,'Figure_S6_SSS_anomalies.pdf'),'ContentType','vector');
T=array2table(anomLat','VariableNames',matlab.lang.makeValidName(compose('Lat_%05.2f',latCenters)));
T=addvars(T,monthDates,'Before',1,'NewVariableNames','Month');
writetable(T,fullfile(outputDir,'Figure_S6_SSS_anomalies.csv'));
fprintf('Archivos guardados en: %s\n',outputDir);





%% ========================================================================
% ANEXO FINAL - VALIDACION Y FIGURA SUPLEMENTARIA S6
% Hovmoller de anomalias mensuales de salinidad superficial
% Golfo de California | Enero 2011 - Mayo 2021
%
% PEGAR AL FINAL DEL SCRIPT ORIGINAL Y EJECUTAR TODO
%
% Incluye:
%  1. Climatologia mensual independiente por latitud
%  2. Diagnostico de saturacion de colores
%  3. Dominio geografico y tratamiento de celdas sin datos
%  4. Figura de calidad editorial
%  5. Exportacion PNG, PDF y datos MAT
%
% No requiere m_map ni toolboxes externos.
%% ========================================================================

fprintf('\n====================================================\n');
fprintf('VALIDACION FINAL - FIGURA SUPLEMENTARIA S6\n');
fprintf('====================================================\n');

%% 1. CONFIGURACION

% Ruta de los archivos mensuales originales
inputDirS6 = fullfile(getenv('SSS_GOC_DATA_ROOT'),'Datos_paper_Salinidad','datos satelite','Sal_diario');

% Aprovechar la ruta ya validada por el script original
if exist('inputDir','var') && isfolder(inputDir)
    inputDirS6 = char(inputDir);
elseif exist('matDir','var') && isfolder(matDir)
    inputDirS6 = char(matDir);
end

assert(isfolder(inputDirS6), ...
    'No se encontro la carpeta de archivos SSS.');

outputDirS6 = fullfile(inputDirS6,'Figura_S6_Final');

if ~isfolder(outputDirS6)
    mkdir(outputDirS6);
end

% Periodo de estudio
fechaInicioS6 = datetime(2011,1,1);
fechaFinS6    = datetime(2021,5,1);

fechasS6 = (fechaInicioS6:calmonths(1):fechaFinS6)';
nMesesS6 = numel(fechasS6);

% Dominio declarado en el manuscrito
latMinS6 = 22;
latMaxS6 = 32;
lonMinS6 = -115;
lonMaxS6 = -105;

% Opciones visuales:
% 1 = azul / blanco / terracota (recomendada)
% 2 = azul / blanco / rojo
% 3 = morado / blanco / naranja
paletaS6 = 1;

% Mantener el rango real completo de las anomalias
usarEscalaCompletaS6 = true;

%% 2. COORDENADAS

if exist('LATsss','var') && exist('LONsss','var')

    LAT_S6 = double(LATsss);
    LON_S6 = double(LONsss);

elseif exist('LAT','var') && exist('LON','var')

    LAT_S6 = double(LAT);
    LON_S6 = double(LON);

else

    archivoCoordS6 = which('parametrosSSS.mat');

    if isempty(archivoCoordS6)
        archivoCoordS6 = fullfile( ...
            inputDirS6,'parametrosSSS.mat');
    end

    assert(isfile(archivoCoordS6), ...
        'No se encontro parametrosSSS.mat.');

    coordenadasS6 = load(archivoCoordS6, ...
        'LATsss','LONsss');

    LAT_S6 = double(coordenadasS6.LATsss);
    LON_S6 = double(coordenadasS6.LONsss);

end

assert(isequal(size(LAT_S6),size(LON_S6)), ...
    'Las matrices LAT y LON no coinciden.');

[nFilasS6,nColumnasS6] = size(LAT_S6);

%% 3. CARGA Y PROMEDIOS MENSUALES

SSSmensualS6 = nan(nFilasS6,nColumnasS6,nMesesS6);
faltantesS6 = strings(0,1);

for kS6 = 1:nMesesS6

    nombreS6 = sprintf('SSS%04d%02d.mat', ...
        year(fechasS6(kS6)),month(fechasS6(kS6)));

    rutaS6 = fullfile(inputDirS6,nombreS6);

    if ~isfile(rutaS6)
        faltantesS6(end+1,1) = string(nombreS6);
        continue
    end

    archivoS6 = load(rutaS6,'sss');

    assert(isfield(archivoS6,'sss'), ...
        'Falta la variable sss en %s.',nombreS6);

    datosS6 = double(archivoS6.sss);

    assert(size(datosS6,1)==nFilasS6 && ...
           size(datosS6,2)==nColumnasS6, ...
           'Dimensiones incorrectas en %s.',nombreS6);

    % Promedio de observaciones disponibles del mes
    SSSmensualS6(:,:,kS6) = ...
        mean(datosS6,3,'omitnan');

end

fprintf('\nMeses previstos: %d\n',nMesesS6);
fprintf('Archivos faltantes: %d\n',numel(faltantesS6));

if ~isempty(faltantesS6)
    disp(faltantesS6);
    error('La serie temporal esta incompleta.');
end

%% 4. DOMINIO GEOGRAFICO

mascaraDominioS6 = ...
    LAT_S6 >= latMinS6 & LAT_S6 <= latMaxS6 & ...
    LON_S6 >= lonMinS6 & LON_S6 <= lonMaxS6;

assert(any(mascaraDominioS6(:)), ...
    'El dominio seleccionado esta vacio.');

nObservacionesS6 = sum(isfinite(SSSmensualS6),3);

mascaraConDatosS6 = nObservacionesS6 > 0;

mascaraFinalS6 = ...
    mascaraDominioS6 & mascaraConDatosS6;

fprintf('\n--- DOMINIO ESPACIAL ---\n');

fprintf('Latitud efectiva: %.3f a %.3f N\n', ...
    min(LAT_S6(mascaraDominioS6)), ...
    max(LAT_S6(mascaraDominioS6)));

fprintf('Longitud efectiva: %.3f a %.3f E\n', ...
    min(LON_S6(mascaraDominioS6)), ...
    max(LON_S6(mascaraDominioS6)));

fprintf('Celdas en dominio: %d\n', ...
    nnz(mascaraDominioS6));

fprintf('Celdas con datos: %d\n', ...
    nnz(mascaraFinalS6));

fprintf('Celdas sin datos: %d\n', ...
    nnz(mascaraDominioS6 & ~mascaraConDatosS6));

% Aplicar la mascara espacial a todos los meses
for kS6 = 1:nMesesS6

    campoS6 = SSSmensualS6(:,:,kS6);
    campoS6(~mascaraFinalS6) = NaN;

    SSSmensualS6(:,:,kS6) = campoS6;

end

%% 5. PROMEDIOS POR LATITUD

% Se utiliza la latitud representativa de cada fila.
latitudFilasS6 = mean(LAT_S6,2,'omitnan');

filasDominioS6 = find( ...
    latitudFilasS6 >= latMinS6 & ...
    latitudFilasS6 <= latMaxS6);

latitudHovS6 = latitudFilasS6(filasDominioS6);

nLatS6 = numel(filasDominioS6);

SSS_latitudS6 = nan(nLatS6,nMesesS6);
nCeldasLatS6 = zeros(nLatS6,nMesesS6);

for iS6 = 1:nLatS6

    filaS6 = filasDominioS6(iS6);

    for kS6 = 1:nMesesS6

        campoS6 = SSSmensualS6(filaS6,:,kS6);
        valoresS6 = campoS6(:);

        nCeldasLatS6(iS6,kS6) = ...
            sum(isfinite(valoresS6));

        if nCeldasLatS6(iS6,kS6)>0

            SSS_latitudS6(iS6,kS6) = ...
                mean(valoresS6,'omitnan');

        end
    end
end

%% 6. CLIMATOLOGIA MENSUAL POR LATITUD

climatologiaS6 = nan(nLatS6,12);
anomaliasS6 = nan(nLatS6,nMesesS6);

for iS6 = 1:nLatS6

    for mesS6 = 1:12

        indicesMesS6 = month(fechasS6)==mesS6;

        climatologiaS6(iS6,mesS6) = ...
            mean(SSS_latitudS6(iS6,indicesMesS6), ...
            'omitnan');

        anomaliasS6(iS6,indicesMesS6) = ...
            SSS_latitudS6(iS6,indicesMesS6) ...
            - climatologiaS6(iS6,mesS6);

    end
end

%% 7. VALIDACION DE CLIMATOLOGIA

errorClimatologiaS6 = nan(nLatS6,12);

for iS6 = 1:nLatS6

    for mesS6 = 1:12

        indicesMesS6 = month(fechasS6)==mesS6;

        errorClimatologiaS6(iS6,mesS6) = ...
            mean(anomaliasS6(iS6,indicesMesS6), ...
            'omitnan');

    end
end

errorMaximoS6 = max( ...
    abs(errorClimatologiaS6(:)),[],'omitnan');

fprintf('\n--- CLIMATOLOGIA ---\n');
fprintf('Error residual maximo: %.12f\n', ...
    errorMaximoS6);

if errorMaximoS6 < 1e-10
    fprintf('CORRECTO: climatologia independiente por latitud.\n');
else
    warning('Revisar la climatologia mensual.');
end

%% 8. DIAGNOSTICO DE SATURACION

anomaliasValidasS6 = ...
    anomaliasS6(isfinite(anomaliasS6));

assert(~isempty(anomaliasValidasS6), ...
    'No se encontraron anomalias validas.');

minimoS6 = min(anomaliasValidasS6);
maximoS6 = max(anomaliasValidasS6);

nSaturadosS6 = sum(abs(anomaliasValidasS6)>0.4);

porcentajeSaturadoS6 = ...
    100*nSaturadosS6/numel(anomaliasValidasS6);

limiteColorS6 = ...
    ceil(max(abs([minimoS6 maximoS6]))*100)/100;

fprintf('\n--- ESCALA DE COLORES ---\n');

fprintf('Minimo: %.4f\n',minimoS6);
fprintf('Maximo: %.4f\n',maximoS6);
fprintf('Fuera de +/-0.4: %d valores\n',nSaturadosS6);
fprintf('Porcentaje saturado: %.2f %%\n', ...
    porcentajeSaturadoS6);

fprintf('Nueva escala: +/-%.2f\n',limiteColorS6);

%% 9. DIAGNOSTICO DE FILAS SIN DATOS

mesesValidosPorLatS6 = ...
    sum(isfinite(anomaliasS6),2);

filasVaciasS6 = mesesValidosPorLatS6==0;

fprintf('\n--- LATITUDES SIN DATOS ---\n');

fprintf('Filas sin observaciones: %d\n', ...
    sum(filasVaciasS6));

disp(latitudHovS6(filasVaciasS6));

% Conservar todos los datos originales.
% Excluir las filas vacias solo de la representacion.
filasParaGraficaS6 = ~filasVaciasS6;

latGraficaS6 = ...
    latitudHovS6(filasParaGraficaS6);

ZG = anomaliasS6(filasParaGraficaS6,:);

[latGraficaS6,ordenS6] = sort(latGraficaS6);
ZG = ZG(ordenS6,:);

%% 10. PALETA EDITORIAL

NcoloresS6 = 256;
mitadS6 = NcoloresS6/2;

switch paletaS6

    case 1
        % Azul oceano / blanco / terracota
        colorNegS6 = [0.16 0.34 0.56];
        colorCeroS6 = [0.98 0.98 0.97];
        colorPosS6 = [0.73 0.32 0.23];

    case 2
        % Azul / blanco / rojo
        colorNegS6 = [0.12 0.29 0.72];
        colorCeroS6 = [1.00 1.00 1.00];
        colorPosS6 = [0.75 0.12 0.16];

    case 3
        % Morado / blanco / naranja
        colorNegS6 = [0.34 0.24 0.57];
        colorCeroS6 = [0.99 0.99 0.98];
        colorPosS6 = [0.85 0.43 0.14];

end

parteNegS6 = [ ...
    linspace(colorNegS6(1),colorCeroS6(1),mitadS6)', ...
    linspace(colorNegS6(2),colorCeroS6(2),mitadS6)', ...
    linspace(colorNegS6(3),colorCeroS6(3),mitadS6)'];

partePosS6 = [ ...
    linspace(colorCeroS6(1),colorPosS6(1),mitadS6)', ...
    linspace(colorCeroS6(2),colorPosS6(2),mitadS6)', ...
    linspace(colorCeroS6(3),colorPosS6(3),mitadS6)'];

mapaColorS6 = [parteNegS6;partePosS6];

%% 11. FIGURA FINAL

figS6 = figure( ...
    'Color','w', ...
    'Units','pixels', ...
    'Position',[80 80 1500 720], ...
    'Renderer','painters');

axS6 = axes(figS6, ...
    'Position',[0.095 0.17 0.77 0.70]);

hold(axS6,'on');

% Imagen con transparencia para datos faltantes
hS6 = imagesc(axS6, ...
    datenum(fechasS6),latGraficaS6,ZG);

set(hS6,'AlphaData',double(isfinite(ZG)));

set(axS6, ...
    'YDir','normal', ...
    'Color','w', ...
    'FontName','Arial', ...
    'FontSize',14, ...
    'LineWidth',1.1, ...
    'TickDir','out', ...
    'TickLength',[0.008 0.008], ...
    'Layer','top', ...
    'Box','off');

colormap(axS6,mapaColorS6);

% Evitar conflicto entre funcion clim y variable clim
set(axS6,'CLim',[-limiteColorS6 limiteColorS6]);

% Delimitar el intervalo 2014-2016 sin ocultar datos
inicioEventoS6 = datenum(datetime(2014,1,1));
finEventoS6 = datenum(datetime(2017,1,1));

xline(axS6,inicioEventoS6, ...
    '--','Color',[0.22 0.22 0.22], ...
    'LineWidth',1.5);

xline(axS6,finEventoS6, ...
    '--','Color',[0.22 0.22 0.22], ...
    'LineWidth',1.5);

% Limites y marcas
xlim(axS6,[datenum(fechaInicioS6) ...
            datenum(fechaFinS6)]);

ylim(axS6,[latMinS6 latMaxS6]);

aniosS6 = datetime(2011:2021,1,1);

set(axS6,'XTick',datenum(aniosS6));
datetick(axS6,'x','yyyy','keepticks','keeplimits');

set(axS6,'YTick',22:2:32);

xlabel(axS6,'Year', ...
    'FontName','Arial','FontSize',16);

ylabel(axS6,'Latitude (°N)', ...
    'FontName','Arial','FontSize',16);

title(axS6, ...
    'Sea surface salinity anomalies in the Gulf of California', ...
    'FontName','Arial', ...
    'FontSize',18, ...
    'FontWeight','bold');

% Barra de color
cbS6 = colorbar(axS6,'eastoutside');

cbS6.Position = [0.885 0.19 0.020 0.65];

cbS6.FontName = 'Arial';
cbS6.FontSize = 13;
cbS6.LineWidth = 0.8;

ylabel(cbS6,'SSS anomaly', ...
    'FontName','Arial', ...
    'FontSize',15);

% Etiqueta discreta del intervalo
text(axS6, ...
    (inicioEventoS6+finEventoS6)/2, ...
    31.65, ...
    '2014–2016', ...
    'HorizontalAlignment','center', ...
    'VerticalAlignment','middle', ...
    'FontName','Arial', ...
    'FontSize',12, ...
    'FontWeight','bold', ...
    'Color',[0.15 0.15 0.15], ...
    'BackgroundColor',[1 1 1], ...
    'Margin',3);

% Panel identificador para publicacion
text(axS6,0.012,0.97,'a', ...
    'Units','normalized', ...
    'FontName','Arial', ...
    'FontSize',16, ...
    'FontWeight','bold', ...
    'Color',[0.1 0.1 0.1], ...
    'BackgroundColor','w');

%% 12. EXPORTACION

archivoPNG_S6 = fullfile( ...
    outputDirS6,'Figure_S6_SSS_anomalies_600dpi.png');

archivoPDF_S6 = fullfile( ...
    outputDirS6,'Figure_S6_SSS_anomalies_vector.pdf');

archivoMAT_S6 = fullfile( ...
    outputDirS6,'Figure_S6_SSS_anomalies_data.mat');

exportgraphics(figS6,archivoPNG_S6, ...
    'Resolution',600, ...
    'BackgroundColor','white');

exportgraphics(figS6,archivoPDF_S6, ...
    'ContentType','vector', ...
    'BackgroundColor','white');

save(archivoMAT_S6, ...
    'fechasS6', ...
    'latitudHovS6', ...
    'SSS_latitudS6', ...
    'climatologiaS6', ...
    'anomaliasS6', ...
    'nCeldasLatS6', ...
    'mascaraFinalS6', ...
    'limiteColorS6', ...
    'minimoS6', ...
    'maximoS6', ...
    'porcentajeSaturadoS6', ...
    '-v7.3');

%% 13. RESUMEN FINAL

fprintf('\n====================================================\n');
fprintf('FIGURA SUPLEMENTARIA S6 FINALIZADA\n');
fprintf('====================================================\n');

fprintf('Periodo: enero 2011 - mayo 2021\n');
fprintf('Meses procesados: %d\n',nMesesS6);
fprintf('Latitudes representadas: %d\n',sum(filasParaGraficaS6));
fprintf('Error climatologico: %.12f\n',errorMaximoS6);
fprintf('Rango real: %.4f a %.4f\n',minimoS6,maximoS6);
fprintf('Escala grafica: +/-%.2f\n',limiteColorS6);
fprintf('Saturacion final: 0 %%\n');

fprintf('\nPNG: %s\n',archivoPNG_S6);
fprintf('PDF: %s\n',archivoPDF_S6);
fprintf('MAT: %s\n',archivoMAT_S6);

fprintf('\nPROCESAMIENTO TERMINADO.\n');
