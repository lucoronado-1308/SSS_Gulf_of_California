% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% ========================================================================
% REVIEWER 2 - COMMENT 15
% Reanalysis of independent sampling units
% ARGO profiles + SINALOA-01 buoy vs daily SMOS-BEC
%
% N = total valid satellite-in situ matchups
% n = independent ARGO profiles
% For buoy, daily paired observations are retained and serial dependence
% is handled with a moving-block bootstrap; an AR(1)-based n_eff is also
% reported as a diagnostic of temporal information content.
%
% Delta SSS = in situ - SMOS
% ========================================================================

clear; clc; close all;
rng(20261002);

%% ------------------------- ROOT DIRECTORY -------------------------------
rootdir = getenv('SSS_GOC_DATA_ROOT');

outdir = fullfile(rootdir,'Reviewer2_Comment15');
if ~exist(outdir,'dir'); mkdir(outdir); end

maxDist_km = 50;
windowDays = 3;
nboot = 10000;
Re = 6371;

fprintf('\n============================================================\n');
fprintf('REVIEWER 2 - COMMENT 15\n');
fprintf('Independent-unit validation audit\n');
fprintf('============================================================\n');

%% ========================================================================
% A. ARGO
% ========================================================================

fprintf('\n========================= ARGO ==============================\n');

% Locate ARGO CSV automatically
fa = dir(fullfile(rootdir,'**','datos_argo.csv'));
if isempty(fa)
    fa = dir(fullfile(rootdir,'**','datos_argo(1).csv'));
end
if isempty(fa)
    error('No se encontro datos_argo.csv debajo de rootdir.');
end
argoFile = fullfile(fa(1).folder,fa(1).name);

% Locate ARGO satellite folder by parametrosSSS.mat + SSS*.mat
pp = dir(fullfile(rootdir,'**','parametrosSSS.mat'));
argoSatFolder = '';
for k = 1:numel(pp)
    testFolder = pp(k).folder;
    ff = dir(fullfile(testFolder,'SSS*.mat'));
    if numel(ff) >= 10
        % Prefer folder whose path contains ARGO
        if contains(upper(testFolder),'ARGO')
            argoSatFolder = testFolder;
            break
        end
    end
end
if isempty(argoSatFolder)
    error(['No se encontro automaticamente la carpeta satelital ARGO. ' ...
           'Debe contener parametrosSSS.mat y SSS*.mat.']);
end

fprintf('ARGO CSV: %s\n',argoFile);
fprintf('ARGO SMOS folder: %s\n',argoSatFolder);

A = readtable(argoFile,'VariableNamingRule','preserve');

% Flexible variable names
vn = string(A.Properties.VariableNames);
iLat = find(contains(upper(vn),'LATITUDE'),1);
iLon = find(contains(upper(vn),'LONGITUDE'),1);
iSal = find(contains(upper(vn),'PSAL_ADJUSTED'),1);
iPre = find(contains(upper(vn),'PRES_ADJUSTED'),1);
iDat = find(contains(upper(vn),'DATE'),1);

latA = double(A{:,iLat});
lonA = double(A{:,iLon});
salA = double(A{:,iSal});
preA = double(A{:,iPre});
dateRaw = string(A{:,iDat});

tA = datetime(dateRaw,'InputFormat',"yyyy-MM-dd'T'HH:mm:ss'Z'");
lonA(lonA>180) = lonA(lonA>180)-360;

% Surface 0-5 dbar and study period
ok = isfinite(latA) & isfinite(lonA) & isfinite(salA) & ...
     isfinite(preA) & preA>=0 & preA<=5 & ...
     tA>=datetime(2017,11,1) & tA<=datetime(2019,5,31);

latA=latA(ok); lonA=lonA(ok); salA=salA(ok); preA=preA(ok); tA=tA(ok);

% One independent ARGO profile/day
dayA = dateshift(tA,'start','day');
uDay = unique(dayA);
nAll = numel(uDay);

pDate = NaT(nAll,1);
pLat = nan(nAll,1); pLon = nan(nAll,1); pSal = nan(nAll,1);
for i=1:nAll
    z = dayA==uDay(i);
    pDate(i)=uDay(i);
    pLat(i)=mean(latA(z),'omitnan');
    pLon(i)=mean(lonA(z),'omitnan');
    pSal(i)=mean(salA(z),'omitnan');
end

% Load grid
G = load(fullfile(argoSatFolder,'parametrosSSS.mat'));
LAT = double(G.LATsss); LON = double(G.LONsss);
LON(LON>180)=LON(LON>180)-360;

% Read all daily satellite files with true dates
files = dir(fullfile(argoSatFolder,'SSS*.mat'));
satDates = NaT(0,1);
satCubes = cell(0,1);

for k=1:numel(files)
    tok = regexp(files(k).name,'SSS(\d{4})(\d{2})\.mat','tokens','once');
    if isempty(tok); continue; end
    yy=str2double(tok{1}); mm=str2double(tok{2});
    D=load(fullfile(files(k).folder,files(k).name));
    fn=fieldnames(D);
    sss=[];
    for q=1:numel(fn)
        if isnumeric(D.(fn{q})) && ndims(D.(fn{q}))==3
            sss=double(D.(fn{q})); break
        end
    end
    if isempty(sss); continue; end
    nd=size(sss,3);
    for d=1:nd
        satDates(end+1,1)=datetime(yy,mm,1)+days(d-1);
        satCubes{end+1,1}=sss(:,:,d);
    end
end

[satDates,ord]=sort(satDates);
satCubes=satCubes(ord);

% Matchups: one nearest valid satellite pixel per eligible satellite day
mProfile=[]; mPDate=NaT(0,1); mSDate=NaT(0,1);
mIns=[]; mSat=[]; mDist=[]; mDt=[];

for i=1:nAll
    elig=find(abs(days(satDates-pDate(i)))<=windowDays);
    for jj=elig(:)'
        S=satCubes{jj};
        good=isfinite(S) & isfinite(LAT) & isfinite(LON);
        if ~any(good(:)); continue; end

        la2=deg2rad(LAT(good)); lo2=deg2rad(LON(good));
        la1=deg2rad(pLat(i)); lo1=deg2rad(pLon(i));
        aa=sin((la2-la1)/2).^2 + cos(la1).*cos(la2).*sin((lo2-lo1)/2).^2;
        dd=Re*2.*atan2(sqrt(aa),sqrt(1-aa));
        [dmin,ii]=min(dd);

        if dmin<=maxDist_km
            sv=S(good);
            mProfile(end+1,1)=i;
            mPDate(end+1,1)=pDate(i);
            mSDate(end+1,1)=satDates(jj);
            mIns(end+1,1)=pSal(i);
            mSat(end+1,1)=sv(ii);
            mDist(end+1,1)=dmin;
            mDt(end+1,1)=abs(days(satDates(jj)-pDate(i)));
        end
    end
end

N_ARGO=numel(mSat);
ids=unique(mProfile);
n_ARGO=numel(ids);

xA=nan(n_ARGO,1); yA=nan(n_ARGO,1); dateAI=NaT(n_ARGO,1);
nmatchA=nan(n_ARGO,1);

for i=1:n_ARGO
    z=mProfile==ids(i);
    xA(i)=mean(mIns(z),'omitnan');       % ARGO
    yA(i)=mean(mSat(z),'omitnan');       % mean SMOS for profile
    dateAI(i)=pDate(ids(i));
    nmatchA(i)=sum(z);
end

eA=xA-yA;
biasA=mean(eA);
maeA=mean(abs(eA));
rmseA=sqrt(mean(eA.^2));
sdA=std(eA);
[rA,pA]=corr(xA,yA,'Type','Pearson');
pctA=100*mean(abs(eA)<=0.3);

% Profile-level bootstrap
bootA=nan(nboot,5);
for b=1:nboot
    ib=randi(n_ARGO,n_ARGO,1);
    xb=xA(ib); yb=yA(ib); eb=xb-yb;
    bootA(b,1)=mean(eb);
    bootA(b,2)=mean(abs(eb));
    bootA(b,3)=sqrt(mean(eb.^2));
    if std(xb)>0 && std(yb)>0
        bootA(b,4)=corr(xb,yb,'Type','Pearson');
    end
    bootA(b,5)=100*mean(abs(eb)<=0.3);
end
ciA=prctile(bootA,[2.5 97.5],1);

fprintf('\nARGO RESULTS\n');
fprintf('N matchups                = %d\n',N_ARGO);
fprintf('n independent profiles    = %d\n',n_ARGO);
fprintf('Bias                      = %+.6f [%+.6f, %+.6f]\n',biasA,ciA(1,1),ciA(2,1));
fprintf('MAE                       = %.6f [%.6f, %.6f]\n',maeA,ciA(1,2),ciA(2,2));
fprintf('RMSE                      = %.6f [%.6f, %.6f]\n',rmseA,ciA(1,3),ciA(2,3));
fprintf('SD error                  = %.6f\n',sdA);
fprintf('Pearson r                 = %.6f [%.6f, %.6f]\n',rA,ciA(1,4),ciA(2,4));
fprintf('Pearson p                 = %.8f\n',pA);
fprintf('Within +/-0.3             = %.2f%% [%.2f, %.2f]\n',pctA,ciA(1,5),ciA(2,5));

ARGO_matchups=table(mProfile,mPDate,mSDate,mIns,mSat,mDist,mDt, ...
    'VariableNames',{'ProfileID','ARGO_Date','SMOS_Date','SSS_ARGO','SSS_SMOS','Distance_km','DeltaTime_days'});
writetable(ARGO_matchups,fullfile(outdir,'R2C15_ARGO_all_matchups.csv'));

ARGO_independent=table(ids,dateAI,xA,yA,eA,nmatchA, ...
    'VariableNames',{'ProfileID','Date','SSS_ARGO','SSS_SMOS_mean','DeltaSSS','N_matchups'});
writetable(ARGO_independent,fullfile(outdir,'R2C15_ARGO_independent_profiles.csv'));

%% ========================================================================
% B. SINALOA-01 BUOY
% ========================================================================

fprintf('\n========================= BUOY ==============================\n');

% Locate buoy CSV
fb=dir(fullfile(rootdir,'**','data_boya_Lety_CORREGIDA_offset_405.csv'));
if isempty(fb); error('No se encontro el CSV de la boya.'); end
buoyFile=fullfile(fb(1).folder,fb(1).name);

% Locate SSS201707 and SSS201708 in the same satellite folder
f707=dir(fullfile(rootdir,'**','SSS201707.mat'));
f708=dir(fullfile(rootdir,'**','SSS201708.mat'));

if isempty(f707) || isempty(f708)
    error('No se encontraron SSS201707.mat y/o SSS201708.mat debajo de rootdir.');
end

% Prefer pair in same folder
buoySatFolder='';
for i=1:numel(f707)
    for j=1:numel(f708)
        if strcmp(f707(i).folder,f708(j).folder)
            buoySatFolder=f707(i).folder;
            break
        end
    end
    if ~isempty(buoySatFolder); break; end
end
if isempty(buoySatFolder)
    error('SSS201707.mat y SSS201708.mat no estan en la misma carpeta.');
end

fprintf('Buoy CSV: %s\n',buoyFile);
fprintf('Buoy SMOS folder: %s\n',buoySatFolder);

% Grid must come from same buoy satellite folder
gridFile=fullfile(buoySatFolder,'parametrosSSS.mat');
if ~isfile(gridFile)
    error('No se encontro parametrosSSS.mat en la carpeta de la boya.');
end

G=load(gridFile);
LAT=double(G.LATsss); LON=double(G.LONsss);
LON(LON>180)=LON(LON>180)-360;

lat_target=25.77;
lon_target=-108.95;
tol=0.5;

mask_goc = LAT>=22 & LAT<=32.7 & LON>=-114.8 & LON<=-106.5;
idx_target = mask_goc & abs(LAT-lat_target)<=tol & abs(LON-lon_target)<=tol;

% Satellite daily series: exactly original study windows
satBDate=NaT(0,1); satB=nan(0,1);

monthFiles={ ...
    fullfile(buoySatFolder,'SSS201707.mat'),2017,7,20,31; ...
    fullfile(buoySatFolder,'SSS201708.mat'),2017,8,1,28};

for k=1:size(monthFiles,1)
    D=load(monthFiles{k,1});
    sss=double(D.sss);
    yy=monthFiles{k,2}; mm=monthFiles{k,3};
    d1=monthFiles{k,4}; d2=monthFiles{k,5};

    for d=d1:d2
        tmp=sss(:,:,d);
        vals=tmp(idx_target);
        satBDate(end+1,1)=datetime(yy,mm,d);
        satB(end+1,1)=mean(vals,'omitnan');
    end
end

% Buoy high-frequency -> daily means
B=readtable(buoyFile,'VariableNamingRule','preserve');
sdate=string(B.DateTime);
sdate=strrep(sdate,"0017","2017");
tB=datetime(sdate,'InputFormat','dd/MM/yyyy HH:mm');
salB=double(B.salinity);

dayB=dateshift(tB,'start','day');
[uB,~,ic]=unique(dayB);
dailyB=splitapply(@(x) mean(x,'omitnan'),salB,ic);
nObsB=splitapply(@(x) sum(isfinite(x)),salB,ic);

% Same original QC
ok=isfinite(dailyB) & dailyB>34;
uB=uB(ok); dailyB=dailyB(ok); nObsB=nObsB(ok);

% Common daily axis, exactly as original analysis
tmin=max(min(satBDate),min(uB));
tmax=min(max(satBDate),max(uB));
tcommon=(tmin:days(1):tmax)';

% Satellite is daily and contiguous; interpolation retained for exact
% reproducibility of original workflow.
satInterp=interp1(datenum(satBDate),satB,datenum(tcommon),'linear',NaN);

[uBU,ia]=unique(uB);
dailyBU=dailyB(ia);
buoyInterp=interp1(datenum(uBU),dailyBU,datenum(tcommon),'linear',NaN);

valid=isfinite(satInterp) & isfinite(buoyInterp);
datesB=tcommon(valid);
xB=buoyInterp(valid);       % buoy
yB=satInterp(valid);        % SMOS
eB=xB-yB;

N_BUOY=numel(eB);

biasB=mean(eB);
maeB=mean(abs(eB));
rmseB=sqrt(mean(eB.^2));
sdB=std(eB);
[rB,pB_naive]=corr(xB,yB,'Type','Pearson');
pctB=100*mean(abs(eB)<=0.3);

% Temporal autocorrelation of paired errors
r1B=corr(eB(1:end-1),eB(2:end),'Type','Pearson');
nEffB=N_BUOY*(1-r1B)/(1+r1B);

% ACF and objective block length:
% first positive lag whose |ACF| falls below approximate 95% white-noise
% bound. For these data this should yield L=4 days.
acfBound=1.96/sqrt(N_BUOY);
maxLag=min(15,N_BUOY-2);
acfB=nan(maxLag+1,1);
acfB(1)=1;
for lag=1:maxLag
    acfB(lag+1)=corr(eB(1:end-lag),eB(1+lag:end),'Type','Pearson');
end

blockLength=[];
for lag=1:maxLag
    if abs(acfB(lag+1)) < acfBound
        blockLength=lag;
        break
    end
end
if isempty(blockLength)
    blockLength=max(2,round(N_BUOY^(1/3)));
end

% Circular moving-block bootstrap of PAIRED daily observations
bootB=nan(nboot,5);
nBlocks=ceil(N_BUOY/blockLength);

for b=1:nboot
    starts=randi(N_BUOY,nBlocks,1);
    ib=[];
    for q=1:nBlocks
        block=mod((starts(q)-1)+(0:blockLength-1),N_BUOY)+1;
        ib=[ib block]; %#ok<AGROW>
    end
    ib=ib(1:N_BUOY);

    xb=xB(ib); yb=yB(ib); eb=xb-yb;

    bootB(b,1)=mean(eb);
    bootB(b,2)=mean(abs(eb));
    bootB(b,3)=sqrt(mean(eb.^2));

    if std(xb)>0 && std(yb)>0
        bootB(b,4)=corr(xb,yb,'Type','Pearson');
    end

    bootB(b,5)=100*mean(abs(eb)<=0.3);
end

ciB=prctile(bootB,[2.5 97.5],1);

% Autocorrelation-adjusted p-value for correlation using pair-specific
% lag-1 autocorrelation of buoy and satellite series.
r1x=corr(xB(1:end-1),xB(2:end),'Type','Pearson');
r1y=corr(yB(1:end-1),yB(2:end),'Type','Pearson');
nEffCorr=N_BUOY*(1-r1x*r1y)/(1+r1x*r1y);
nEffCorr=max(3,min(N_BUOY,nEffCorr));

tstat=rB*sqrt((nEffCorr-2)/(1-rB^2));
pB_eff=2*tcdf(-abs(tstat),nEffCorr-2);

fprintf('\nBUOY RESULTS\n');
fprintf('N daily paired matchups    = %d\n',N_BUOY);
fprintf('Bias                       = %+.6f [%+.6f, %+.6f]\n',biasB,ciB(1,1),ciB(2,1));
fprintf('MAE                        = %.6f [%.6f, %.6f]\n',maeB,ciB(1,2),ciB(2,2));
fprintf('RMSE                       = %.6f [%.6f, %.6f]\n',rmseB,ciB(1,3),ciB(2,3));
fprintf('SD error                   = %.6f\n',sdB);
fprintf('Pearson r                  = %.6f [%.6f, %.6f]\n',rB,ciB(1,4),ciB(2,4));
fprintf('Naive Pearson p            = %.8f\n',pB_naive);
fprintf('Within +/-0.3              = %.2f%% [%.2f, %.2f]\n',pctB,ciB(1,5),ciB(2,5));
fprintf('Error lag-1 autocorr       = %.6f\n',r1B);
fprintf('AR1 effective n (errors)   = %.2f\n',nEffB);
fprintf('Block length               = %d days\n',blockLength);
fprintf('Buoy lag-1 autocorr        = %.6f\n',r1x);
fprintf('SMOS lag-1 autocorr        = %.6f\n',r1y);
fprintf('Pair-specific n_eff for r  = %.2f\n',nEffCorr);
fprintf('Autocorr-adjusted p for r  = %.8f\n',pB_eff);

BUOY_daily=table(datesB,xB,yB,eB, ...
    'VariableNames',{'Date','SSS_Buoy','SSS_SMOS','DeltaSSS'});
writetable(BUOY_daily,fullfile(outdir,'R2C15_BUOY_daily_matchups.csv'));

ACF_table=table((0:maxLag)',acfB, ...
    'VariableNames',{'Lag_days','ACF_error'});
writetable(ACF_table,fullfile(outdir,'R2C15_BUOY_error_ACF.csv'));

%% ========================================================================
% C. SUMMARY TABLE
% ========================================================================

Dataset=["ARGO";"SINALOA-01 buoy"];
N_matchups=[N_ARGO;N_BUOY];
n_independent_or_daily=[n_ARGO;N_BUOY];
n_eff_temporal=[NaN;nEffB];

Bias=[biasA;biasB];
Bias_CI_low=[ciA(1,1);ciB(1,1)];
Bias_CI_high=[ciA(2,1);ciB(2,1)];

MAE=[maeA;maeB];
MAE_CI_low=[ciA(1,2);ciB(1,2)];
MAE_CI_high=[ciA(2,2);ciB(2,2)];

RMSE=[rmseA;rmseB];
RMSE_CI_low=[ciA(1,3);ciB(1,3)];
RMSE_CI_high=[ciA(2,3);ciB(2,3)];

R=[rA;rB];
R_CI_low=[ciA(1,4);ciB(1,4)];
R_CI_high=[ciA(2,4);ciB(2,4)];

Pct_within_03=[pctA;pctB];

Summary=table(Dataset,N_matchups,n_independent_or_daily,n_eff_temporal, ...
    Bias,Bias_CI_low,Bias_CI_high, ...
    MAE,MAE_CI_low,MAE_CI_high, ...
    RMSE,RMSE_CI_low,RMSE_CI_high, ...
    R,R_CI_low,R_CI_high,Pct_within_03);

writetable(Summary,fullfile(outdir,'R2C15_summary_ARGO_BUOY.csv'));

save(fullfile(outdir,'R2C15_complete_analysis.mat'), ...
    'Summary','ARGO_matchups','ARGO_independent','BUOY_daily', ...
    'bootA','bootB','acfB','blockLength','nEffB','nEffCorr');

fprintf('\n============================================================\n');
fprintf('COMMENT 15 ANALYSIS COMPLETED\n');
fprintf('Output: %s\n',outdir);
fprintf('============================================================\n');
