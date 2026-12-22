% PUBLIC RELEASE CONFIGURATION: Set SSS_GOC_DATA_ROOT to the directory containing the study input files.
% See README.md for folder layout; input data are not included.
%% ================================================================
% ERA5 FRESHWATER FORCING vs SMOS-BEC SSS
% Gulf of California - Entrance region
%
% PURPOSE
% -----------------------------------------------------------------
% Evaluate whether atmospheric freshwater forcing is statistically
% associated with sea-surface salinity (SSS) variability.
%
% Variables:
%   P     = total precipitation from ERA5
%   E     = evaporation magnitude from ERA5
%   P-E   = net atmospheric freshwater input
%   SSS   = SMOS-BEC sea-surface salinity
%
% IMPORTANT:
% The analysis uses MONTHLY ANOMALIES rather than raw monthly values.
% Therefore, the mean seasonal cycle is removed before calculating
% correlations. This prevents a common seasonal cycle from artificially
% inflating the correlations.
%
% Lag convention:
%   lag = 0 -> atmospheric forcing and SSS occur in same month
%   lag = 1 -> atmospheric forcing precedes SSS by 1 month
%   lag = 2 -> atmospheric forcing precedes SSS by 2 months
%
% Analysis period:
%   January 2011 - May 2021
% because this is the common period available for ERA5 and SMOS-BEC.
%
% Study region:
%   Gulf of California entrance:
%   22.0-24.5 deg N
%   110-106 deg W
%
% This region corresponds to the domain used for the previous
% ITCZ-SSS analysis.
%
% ================================================================



%% ========================================================================
% ERA5 ATMOSPHERIC FRESHWATER FORCING vs SMOS-BEC SSS
% Gulf of California entrance region
%
% PURPOSE
% -------------------------------------------------------------------------
% Quantify the relationship between atmospheric freshwater forcing and
% monthly sea-surface salinity (SSS) variability.
%
% Atmospheric variables:
%   P   = ERA5 total precipitation
%   E   = ERA5 evaporation expressed as a positive evaporation magnitude
%   P-E = net atmospheric freshwater balance
%
% Ocean variable:
%   SSS = SMOS-BEC sea-surface salinity
%
% STUDY REGION
% -------------------------------------------------------------------------
% Gulf of California entrance:
%       22.0-24.5 deg N
%       110-106 deg W
%
% PERIOD
% -------------------------------------------------------------------------
% Common ERA5/SMOS period:
%       January 2011 - May 2021
%
% ANALYSIS
% -------------------------------------------------------------------------
% 1. Area-weighted regional monthly means.
% 2. Monthly climatology removal (deseasonalization).
% 3. Monthly anomalies.
% 4. Lagged correlations from 0 to 6 months.
% 5. Effective sample size correction for temporal autocorrelation.
% 6. Benjamini-Hochberg FDR correction for multiple lag testing.
% 7. Moving-block bootstrap (10,000 iterations; 6-month blocks).
% 8. Specific characterization of the 2014-2016 freshening.
%
% LAG CONVENTION
% -------------------------------------------------------------------------
% lag = 0:
%       forcing(t) vs SSS(t)
%
% lag = 2:
%       forcing(t) vs SSS(t+2)
%
% Thus, a POSITIVE lag means that atmospheric forcing PRECEDES SSS.
%
% ========================================================================

%% ========================================================================
% ERA5 ATMOSPHERIC FRESHWATER FORCING vs SMOS-BEC SSS
% Gulf of California entrance
%
% Author analysis: atmospheric forcing contribution to SSS variability
%
% ========================================================================
%
% SCIENTIFIC QUESTION
% -------------------------------------------------------------------------
% Did anomalous atmospheric freshwater forcing contribute to the observed
% SSS variability and, specifically, to the 2014-2016 freshening?
%
% We examine:
%
%       P       = precipitation
%       E       = evaporation magnitude
%       P-E     = net atmospheric freshwater balance
%       SSS     = SMOS-BEC sea-surface salinity
%
%
% STUDY REGION
% -------------------------------------------------------------------------
% Gulf of California entrance:
%
%       22.0 - 24.5 deg N
%       110 - 106 deg W
%
%
% COMMON PERIOD
% -------------------------------------------------------------------------
% January 2011 - May 2021
%
% Expected:
%
%       N = 125 months
%
%
% WHY USE ANOMALIES?
% -------------------------------------------------------------------------
% P, E and SSS have strong seasonal cycles.
%
% If raw monthly values were correlated, an apparent relationship could
% simply reflect the fact that both variables vary seasonally.
%
% Therefore:
%
% anomaly(t) = observation(t) - climatological mean for that calendar month
%
% Example:
%
% P'(August 2015) =
%
% P(August 2015) - mean(all August precipitation values)
%
% Thus:
%
%       P' > 0   = wetter than normal for that month
%       P' < 0   = drier than normal
%
%       SSS' > 0 = saltier than normal
%       SSS' < 0 = fresher than normal
%
%
% WHAT IS A LAG?
% -------------------------------------------------------------------------
%
% lag = 0:
%
%       P'(t) versus SSS'(t)
%
% Same month.
%
%
% lag = 1:
%
%       P'(t) versus SSS'(t+1)
%
% Atmospheric forcing occurs ONE MONTH before the SSS response.
%
%
% lag = 2:
%
%       P'(t) versus SSS'(t+2)
%
% Atmospheric forcing occurs TWO MONTHS before the SSS response.
%
%
% Therefore, in this script:
%
% POSITIVE LAG = atmospheric forcing LEADS SSS.
%
%
% STATISTICAL ANALYSIS
% -------------------------------------------------------------------------
% 1. Pearson correlation.
%
% 2. Effective sample size:
%    corrects significance approximately for temporal autocorrelation.
%
% 3. Benjamini-Hochberg FDR:
%    corrects for testing several temporal lags.
%
% 4. Moving-block bootstrap:
%    obtains a confidence interval while retaining short-term temporal
%    structure.
%
%
% IMPORTANT INTERPRETATION
% -------------------------------------------------------------------------
% A significant correlation DOES NOT by itself demonstrate causality.
%
% The analysis determines whether atmospheric freshwater anomalies are
% statistically associated with subsequent SSS anomalies.
%
% ========================================================================

clear
clc
close all

%% Make bootstrap reproducible
% -------------------------------------------------------------------------
% Bootstrap contains random resampling.
%
% Setting the random seed means that running THIS script again should
% produce the same bootstrap results.

rng(12345,'twister');


%% ========================================================================
% 1. FILE PATHS
% ========================================================================

baseDir = getenv('SSS_GOC_DATA_ROOT');

eraFile = fullfile(baseDir,...
    'data_stream-moda_stepType-avgad.nc');

sssFile = fullfile(baseDir,...
    'Salinidad_Golfo_2011_2021.csv');


%% ========================================================================
% 2. ANALYSIS PARAMETERS
% ========================================================================

% Geographic limits
latMin = 22.0;
latMax = 24.5;

lonMin = -110;
lonMax = -106;


% Examine atmospheric forcing from 0 to 6 months before SSS
maxLag = 6;


% Moving-block bootstrap
nBoot = 10000;

% Six consecutive months per block
blockLength = 6;


%% ========================================================================
% 3. READ ERA5 COORDINATES
% ========================================================================

latERA = double(ncread(eraFile,'latitude'));
lonERA = double(ncread(eraFile,'longitude'));


%% ========================================================================
% 4. READ ERA5 VARIABLES
% ========================================================================

% Total precipitation
tp = double(ncread(eraFile,'tp'));

% Evaporation
e_raw = double(ncread(eraFile,'e'));

% Time
timeRaw = double(ncread(eraFile,'valid_time'));


%% ========================================================================
% 5. ERA5 TIME
% ========================================================================

% valid_time is expressed as seconds since 1970-01-01

timeERA = datetime(1970,1,1) + seconds(timeRaw);

% Place all observations at beginning of corresponding month
timeERA = dateshift(timeERA,'start','month');

fprintf('\n=======================================================\n')
fprintf('ERA5 DATA\n')
fprintf('=======================================================\n')

fprintf('ERA5 period: %s to %s\n',...
    datestr(timeERA(1)),...
    datestr(timeERA(end)));

fprintf('ERA5 months available = %d\n',...
    length(timeERA));


%% ========================================================================
% 6. EVAPORATION SIGN
% ========================================================================
%
% ERA5 evaporation normally follows the ECMWF convention in which upward
% evaporation is negative.
%
% We want E to represent POSITIVE evaporation magnitude.
%
% Therefore:
%
%       E = -e_raw
%
%
% This makes interpretation intuitive:
%
%       more evaporation -> larger positive E
%
%
% Then:
%
%       P-E > 0
%
% means net atmospheric freshwater input.
%
%
%       P-E < 0
%
% means evaporation exceeds precipitation.

fprintf('\nOriginal ERA5 evaporation:\n')

fprintf('Minimum e = %.6f\n',...
    min(e_raw(:),[],'omitnan'));

fprintf('Maximum e = %.6f\n',...
    max(e_raw(:),[],'omitnan'));


E = -e_raw;


%% ========================================================================
% 7. CONVERT P AND E TO mm/day
% ========================================================================
%
% For the ERA5 monthly averaged daily accumulation product used here,
% hydrological variables are expressed as m of water equivalent per day.
%
% Therefore:
%
%       1 m = 1000 mm

P = tp * 1000;

E = E * 1000;


%% ========================================================================
% 8. SELECT GULF ENTRANCE REGION IN ERA5
% ========================================================================

ilat = latERA >= latMin & latERA <= latMax;

ilon = lonERA >= lonMin & lonERA <= lonMax;


latSub = latERA(ilat);

lonSub = lonERA(ilon);


Psub = P(ilon,ilat,:);

Esub = E(ilon,ilat,:);


fprintf('\nERA5 regional grid:\n')

fprintf('Longitude cells = %d\n',...
    length(lonSub));

fprintf('Latitude cells = %d\n',...
    length(latSub));

fprintf('Total rectangular cells = %d\n',...
    length(lonSub)*length(latSub));


%% ========================================================================
% 9. AREA-WEIGHTED ERA5 REGIONAL MEANS
% ========================================================================
%
% Geographic grid cells do not have exactly the same area.
%
% Their east-west dimension decreases toward higher latitudes.
%
% Therefore we weight each grid cell approximately by:
%
%       cos(latitude)
%
% For our relatively small latitude range this correction is small,
% but it is methodologically preferable to an unweighted mean.

weightsLat = cosd(latSub);

W = repmat(weightsLat(:)',length(lonSub),1);


nERA = length(timeERA);


P_month = NaN(nERA,1);

E_month = NaN(nERA,1);


for t = 1:nERA

    % Extract one month
    ptmp = squeeze(Psub(:,:,t));

    etmp = squeeze(Esub(:,:,t));


    % ----- precipitation -----

    validP = isfinite(ptmp);

    P_month(t) = ...
        sum(ptmp(validP).*W(validP),'omitnan') / ...
        sum(W(validP),'omitnan');


    % ----- evaporation -----

    validE = isfinite(etmp);

    E_month(t) = ...
        sum(etmp(validE).*W(validE),'omitnan') / ...
        sum(W(validE),'omitnan');

end


%% ========================================================================
% 10. CALCULATE P-E
% ========================================================================
%
% Atmospheric freshwater balance:
%
%       P-E
%
% Interpretation:
%
% P-E > 0:
%       precipitation exceeds evaporation
%       -> atmospheric freshwater gain
%
% P-E < 0:
%       evaporation exceeds precipitation
%       -> atmospheric freshwater loss

PE_month = P_month - E_month;


%% ========================================================================
% 11. READ SMOS-BEC
% ========================================================================

T = readtable(sssFile);


fprintf('\n=======================================================\n')
fprintf('SMOS-BEC DATA\n')
fprintf('=======================================================\n')

disp('Variables found in CSV:')

disp(T.Properties.VariableNames)


% Actual variable names in your CSV

latSSS = double(T.Latitud);

lonSSS = double(T.Longitud);

sss = double(T.Salinidad);


%% ========================================================================
% 12. READ SMOS TIME
% ========================================================================

if isdatetime(T.Tiempo)

    dateSSS = T.Tiempo;

else

    % First attempt: format found in the SMOS file
    try

        dateSSS = datetime(...
            T.Tiempo,...
            'InputFormat','dd-MMM-yyyy',...
            'Locale','en_US');

    catch

        % Let MATLAB determine format if necessary
        dateSSS = datetime(T.Tiempo);

    end

end


dateSSS = dateshift(dateSSS,'start','month');


fprintf('SMOS period: %s to %s\n',...
    datestr(min(dateSSS)),...
    datestr(max(dateSSS)));


%% ========================================================================
% 13. SELECT GULF ENTRANCE IN SMOS
% ========================================================================

idxRegion = ...
    latSSS >= latMin & ...
    latSSS <= latMax & ...
    lonSSS >= lonMin & ...
    lonSSS <= lonMax & ...
    isfinite(sss);


latRegion = latSSS(idxRegion);

lonRegion = lonSSS(idxRegion);

sssRegion = sss(idxRegion);

dateRegion = dateSSS(idxRegion);


fprintf('SMOS observations inside regional box = %d\n',...
    length(sssRegion));


%% ========================================================================
% 14. CONSTRUCT MONTHLY SMOS SSS SERIES
% ========================================================================

monthsSSS = unique(dateRegion);


SSS_month = NaN(length(monthsSSS),1);

Npixels = NaN(length(monthsSSS),1);


for i = 1:length(monthsSSS)

    idx = dateRegion == monthsSSS(i);


    x = sssRegion(idx);

    lat = latRegion(idx);


    valid = isfinite(x) & isfinite(lat);


    x = x(valid);

    lat = lat(valid);


    % Area weighting
    w = cosd(lat);


    SSS_month(i) = ...
        sum(x.*w,'omitnan') / ...
        sum(w,'omitnan');


    Npixels(i) = length(x);

end


fprintf('SMOS monthly observations = %d\n',...
    length(monthsSSS));


%% ========================================================================
% 15. CREATE TIMETABLES
% ========================================================================

TT_ERA = timetable(...
    timeERA(:),...
    P_month,...
    E_month,...
    PE_month,...
    'VariableNames',{'P','E','PE'});


TT_SSS = timetable(...
    monthsSSS(:),...
    SSS_month,...
    Npixels,...
    'VariableNames',{'SSS','Npixels'});


%% ========================================================================
% 16. SYNCHRONIZE ERA5 AND SMOS
% ========================================================================
%
% Only months available in BOTH datasets are retained.

TT = synchronize(...
    TT_ERA,...
    TT_SSS,...
    'intersection');


% Remove missing months if any exist
valid = ...
    isfinite(TT.P) & ...
    isfinite(TT.E) & ...
    isfinite(TT.PE) & ...
    isfinite(TT.SSS);


TT = TT(valid,:);


fprintf('\n=======================================================\n')
fprintf('COMMON PERIOD\n')
fprintf('=======================================================\n')

fprintf('%s to %s\n',...
    datestr(TT.Time(1)),...
    datestr(TT.Time(end)));

fprintf('N months = %d\n',...
    height(TT));


%% ========================================================================
% 17. CALCULATE MONTHLY ANOMALIES
% ========================================================================
%
% THIS IS A CRITICAL STEP.
%
% We REMOVE the average seasonal cycle.
%
% For each calendar month:
%
%       anomaly =
%       observed value - mean value for that calendar month
%
%
% Example:
%
% SSS'(August 2015)
%
% =
%
% SSS(August 2015)
% -
% mean(all August SSS values)
%
%
% Therefore:
%
% SSS' < 0 = fresher than normal FOR THAT MONTH.
%
% P' > 0   = wetter than normal FOR THAT MONTH.
%
%
% This prevents ordinary seasonality from artificially producing a
% correlation between atmospheric forcing and SSS.

monthID = month(TT.Time);


P_anom   = NaN(height(TT),1);

E_anom   = NaN(height(TT),1);

PE_anom  = NaN(height(TT),1);

SSS_anom = NaN(height(TT),1);


for m = 1:12

    idx = monthID == m;


    P_anom(idx) = ...
        TT.P(idx) - ...
        mean(TT.P(idx),'omitnan');


    E_anom(idx) = ...
        TT.E(idx) - ...
        mean(TT.E(idx),'omitnan');


    PE_anom(idx) = ...
        TT.PE(idx) - ...
        mean(TT.PE(idx),'omitnan');


    SSS_anom(idx) = ...
        TT.SSS(idx) - ...
        mean(TT.SSS(idx),'omitnan');

end


TT.P_anom   = P_anom;

TT.E_anom   = E_anom;

TT.PE_anom  = PE_anom;

TT.SSS_anom = SSS_anom;


%% ========================================================================
% 18. PREPARE LAG ANALYSIS
% ========================================================================

lags = (0:maxLag)';

nLag = length(lags);


% Three atmospheric variables
%
% Column 1 = P
% Column 2 = E
% Column 3 = P-E

Xall = {...
    P_anom,...
    E_anom,...
    PE_anom};


variableNames = {...
    'P',...
    'E',...
    'PE'};


% Storage

Npairs = NaN(nLag,3);

r = NaN(nLag,3);

pRaw = NaN(nLag,3);

rhoX_all = NaN(nLag,3);

rhoY_all = NaN(nLag,3);

Neff = NaN(nLag,3);

pEff = NaN(nLag,3);

CI_low = NaN(nLag,3);

CI_high = NaN(nLag,3);


%% ========================================================================
% 19. CORRELATION + AUTOCORRELATION + BLOCK BOOTSTRAP
% ========================================================================

for v = 1:3


    Xoriginal = Xall{v};


    for L = 0:maxLag


        %% ---------------------------------------------------------------
        % CREATE THE LAG
        % ---------------------------------------------------------------
        %
        % L = 0:
        %
        % X(t) versus SSS(t)
        %
        %
        % L = 2:
        %
        % X(t) versus SSS(t+2)
        %
        %
        % Thus atmospheric forcing LEADS SSS.

        if L == 0

            x = Xoriginal;

            y = SSS_anom;

        else

            x = Xoriginal(1:end-L);

            y = SSS_anom(1+L:end);

        end


        validXY = isfinite(x) & isfinite(y);


        x = x(validXY);

        y = y(validXY);


        N = length(x);


        Npairs(L+1,v) = N;


        %% ---------------------------------------------------------------
        % PEARSON CORRELATION
        % ---------------------------------------------------------------

        [rr,pp] = corr(...
            x,...
            y,...
            'Type','Pearson',...
            'Rows','complete');


        r(L+1,v) = rr;

        pRaw(L+1,v) = pp;


        %% ---------------------------------------------------------------
        % LAG-1 AUTOCORRELATION
        % ---------------------------------------------------------------
        %
        % Oceanographic monthly observations are not fully independent.
        %
        % For example:
        %
        % SSS in February may depend partly on SSS in January.
        %
        % rhoX measures this temporal memory in atmospheric forcing.
        %
        % rhoY measures temporal memory in SSS.

        rhoX = corr(...
            x(1:end-1),...
            x(2:end),...
            'Rows','complete');


        rhoY = corr(...
            y(1:end-1),...
            y(2:end),...
            'Rows','complete');


        rhoX_all(L+1,v) = rhoX;

        rhoY_all(L+1,v) = rhoY;


        %% ---------------------------------------------------------------
        % EFFECTIVE SAMPLE SIZE
        % ---------------------------------------------------------------
        %
        % Nominal N may overestimate independent information.
        %
        % Approximate effective sample size:
        %
        % Neff =
        %
        % N * (1-rhoX*rhoY)/(1+rhoX*rhoY)

        nEffective = ...
            N * ...
            (1-rhoX*rhoY) / ...
            (1+rhoX*rhoY);


        % Never allow Neff > N or < 3

        nEffective = ...
            min(N,max(3,nEffective));


        Neff(L+1,v) = nEffective;


        %% ---------------------------------------------------------------
        % AUTOCORRELATION-ADJUSTED p VALUE
        % ---------------------------------------------------------------

        tStatistic = ...
            rr * ...
            sqrt(...
            (nEffective-2) / ...
            (1-rr^2));


        pCorrected = ...
            2 * tcdf(...
            -abs(tStatistic),...
            nEffective-2);


        pEff(L+1,v) = pCorrected;


        %% ---------------------------------------------------------------
        % MOVING-BLOCK BOOTSTRAP
        % ---------------------------------------------------------------
        %
        % WHAT IS BOOTSTRAP?
        %
        % Bootstrap repeatedly resamples the observed data to evaluate how
        % stable an estimated statistic is.
        %
        % Here the statistic is Pearson r.
        %
        %
        % WHY NOT RESAMPLE INDIVIDUAL MONTHS?
        %
        % Because that would destroy temporal dependence.
        %
        %
        % MOVING-BLOCK BOOTSTRAP:
        %
        % Instead, we resample consecutive blocks of 6 months.
        %
        % Example block:
        %
        % Jan-Feb-Mar-Apr-May-Jun
        %
        % remains together during resampling.
        %
        %
        % We repeat this 10,000 times.
        %
        % The 2.5th and 97.5th percentiles provide the bootstrap
        % 95% confidence interval.

        bootR = NaN(nBoot,1);


        numberBlocksNeeded = ...
            ceil(N/blockLength);


        maximumStart = ...
            N-blockLength+1;


        for b = 1:nBoot


            bootstrapIndices = zeros(...
                numberBlocksNeeded*blockLength,...
                1);


            position = 1;


            for bb = 1:numberBlocksNeeded


                randomStart = ...
                    randi(maximumStart);


                blockIndices = ...
                    randomStart:...
                    (randomStart+blockLength-1);


                bootstrapIndices(...
                    position:position+blockLength-1) = ...
                    blockIndices;


                position = ...
                    position + blockLength;

            end


            % Trim to exactly N observations

            bootstrapIndices = ...
                bootstrapIndices(1:N);


            xb = x(bootstrapIndices);

            yb = y(bootstrapIndices);


            bootR(b) = ...
                corr(...
                xb,...
                yb,...
                'Rows','complete');

        end


        CI_low(L+1,v) = ...
            prctile(bootR,2.5);


        CI_high(L+1,v) = ...
            prctile(bootR,97.5);


    end

end


%% ========================================================================
% 20. BENJAMINI-HOCHBERG FDR:
%     CORRECT EACH VARIABLE ACROSS ITS 7 LAGS
% ========================================================================
%
% IMPORTANT:
%
% We examined 7 lags.
%
% If we simply selected the smallest p value, we would increase the
% probability of obtaining a significant result by chance.
%
% Benjamini-Hochberg FDR controls the expected proportion of false
% discoveries among significant tests.
%
%
% IMPORTANT DIFFERENCE:
%
% pEff:
%       corrects approximately for TEMPORAL AUTOCORRELATION.
%
% pFDR7:
%       corrects for MULTIPLE TESTING across 7 lags.
%
%
% This version performs the calculation DIRECTLY.
%
% NO bh_fdr FUNCTION IS REQUIRED.

pFDR7 = NaN(size(pEff));


for v = 1:3


    p = pEff(:,v);


    mTests = length(p);


    % Sort p-values from smallest to largest

    [pSorted,sortIndex] = sort(p);


    % Benjamini-Hochberg adjustment

    pAdjustedSorted = ...
        pSorted .* ...
        mTests ./ ...
        (1:mTests)';


    % Enforce monotonicity.
    %
    % Work backwards:
    %
    % adjusted p(i) cannot exceed adjusted p(i+1)

    for j = mTests-1:-1:1

        pAdjustedSorted(j) = ...
            min(...
            pAdjustedSorted(j),...
            pAdjustedSorted(j+1));

    end


    % p-values cannot exceed 1

    pAdjustedSorted(...
        pAdjustedSorted > 1) = 1;


    % Return values to original lag order

    pAdjustedOriginal = ...
        NaN(mTests,1);


    pAdjustedOriginal(sortIndex) = ...
        pAdjustedSorted;


    pFDR7(:,v) = ...
        pAdjustedOriginal;

end


%% ========================================================================
% 21. CONSERVATIVE FDR ACROSS ALL 21 TESTS
% ========================================================================
%
% There are:
%
%       3 atmospheric variables
%
% multiplied by
%
%       7 lags
%
% =
%
%       21 statistical tests.
%
%
% This is more conservative than correcting each variable separately.

pVector = pEff(:);


mTests = length(pVector);


[pSorted,sortIndex] = sort(pVector);


pAdjustedSorted = ...
    pSorted .* ...
    mTests ./ ...
    (1:mTests)';


for j = mTests-1:-1:1

    pAdjustedSorted(j) = ...
        min(...
        pAdjustedSorted(j),...
        pAdjustedSorted(j+1));

end


pAdjustedSorted(...
    pAdjustedSorted > 1) = 1;


pAdjustedOriginal = ...
    NaN(mTests,1);


pAdjustedOriginal(sortIndex) = ...
    pAdjustedSorted;


pFDR21 = ...
    reshape(...
    pAdjustedOriginal,...
    size(pEff));


%% ========================================================================
% 22. CREATE COMPLETE RESULTS TABLE
% ========================================================================

Results = table;


for v = 1:3


    Variable = ...
        repmat(...
        string(variableNames{v}),...
        nLag,...
        1);


    tmp = table(...
        Variable,...
        lags,...
        Npairs(:,v),...
        r(:,v),...
        pRaw(:,v),...
        rhoX_all(:,v),...
        rhoY_all(:,v),...
        Neff(:,v),...
        pEff(:,v),...
        pFDR7(:,v),...
        pFDR21(:,v),...
        CI_low(:,v),...
        CI_high(:,v));


    tmp.Properties.VariableNames = {...
        'Variable',...
        'Lag_months',...
        'N',...
        'r',...
        'p_raw',...
        'rho1_forcing',...
        'rho1_SSS',...
        'N_effective',...
        'p_autocorrelation',...
        'p_FDR_7lags',...
        'p_FDR_21tests',...
        'Bootstrap_CI_low',...
        'Bootstrap_CI_high'};


    Results = ...
        [Results;tmp]; %#ok<AGROW>

end


fprintf('\n=======================================================\n')
fprintf('COMPLETE RESULTS\n')
fprintf('=======================================================\n')

disp(Results)


%% ========================================================================
% 23. PRINT PRECIPITATION RESULTS
% ========================================================================

fprintf('\n=======================================================\n')
fprintf('PRECIPITATION vs SSS\n')
fprintf('=======================================================\n')


for i = 1:nLag

    fprintf(['Lag %d months | N = %.0f | r = %.4f | ' ...
        'Neff = %.2f | pEff = %.6f | FDR7 = %.6f | ' ...
        'CI95 = [%.4f, %.4f]\n'],...
        lags(i),...
        Npairs(i,1),...
        r(i,1),...
        Neff(i,1),...
        pEff(i,1),...
        pFDR7(i,1),...
        CI_low(i,1),...
        CI_high(i,1));

end


%% ========================================================================
% 24. PRINT EVAPORATION RESULTS
% ========================================================================

fprintf('\n=======================================================\n')
fprintf('EVAPORATION vs SSS\n')
fprintf('=======================================================\n')


for i = 1:nLag

    fprintf(['Lag %d months | N = %.0f | r = %.4f | ' ...
        'Neff = %.2f | pEff = %.6f | FDR7 = %.6f | ' ...
        'CI95 = [%.4f, %.4f]\n'],...
        lags(i),...
        Npairs(i,2),...
        r(i,2),...
        Neff(i,2),...
        pEff(i,2),...
        pFDR7(i,2),...
        CI_low(i,2),...
        CI_high(i,2));

end


%% ========================================================================
% 25. PRINT P-E RESULTS
% ========================================================================

fprintf('\n=======================================================\n')
fprintf('P-E vs SSS\n')
fprintf('=======================================================\n')


for i = 1:nLag

    fprintf(['Lag %d months | N = %.0f | r = %.4f | ' ...
        'Neff = %.2f | pEff = %.6f | FDR7 = %.6f | ' ...
        'CI95 = [%.4f, %.4f]\n'],...
        lags(i),...
        Npairs(i,3),...
        r(i,3),...
        Neff(i,3),...
        pEff(i,3),...
        pFDR7(i,3),...
        CI_low(i,3),...
        CI_high(i,3));

end


%% ========================================================================
% 26. AUTOMATIC INTERPRETATION OF PRECIPITATION LAG 2
% ========================================================================
%
% We specifically inspect lag = 2 because the previous analysis identified
% this as the strongest precipitation-SSS relationship.
%
% IMPORTANT:
%
% We do NOT declare lag 2 significant merely because it is the strongest.
% Its significance has already been corrected for multiple lag testing.

idx2 = find(lags == 2);


fprintf('\n=======================================================\n')
fprintf('KEY RESULT: PRECIPITATION LEADING SSS BY 2 MONTHS\n')
fprintf('=======================================================\n')


fprintf('r = %.4f\n',...
    r(idx2,1));

fprintf('N = %.0f\n',...
    Npairs(idx2,1));

fprintf('Effective N = %.2f\n',...
    Neff(idx2,1));

fprintf('Raw p = %.8f\n',...
    pRaw(idx2,1));

fprintf('Autocorrelation-adjusted p = %.8f\n',...
    pEff(idx2,1));

fprintf('FDR-adjusted p (7 lags) = %.8f\n',...
    pFDR7(idx2,1));

fprintf('FDR-adjusted p (21 tests) = %.8f\n',...
    pFDR21(idx2,1));

fprintf('Bootstrap 95%% CI = [%.4f, %.4f]\n',...
    CI_low(idx2,1),...
    CI_high(idx2,1));


fprintf('\nINTERPRETATION:\n')


if r(idx2,1) < 0

    fprintf(['Positive precipitation anomalies are associated with ' ...
        'negative SSS anomalies approximately two months later.\n']);

else

    fprintf(['Positive precipitation anomalies are associated with ' ...
        'positive SSS anomalies approximately two months later.\n']);

end


if pFDR7(idx2,1) < 0.05

    fprintf(['The relationship remains statistically significant ' ...
        'after correction for the seven tested lags.\n']);

else

    fprintf(['The relationship does NOT remain statistically significant ' ...
        'after correction for the seven tested lags.\n']);

end


if CI_low(idx2,1) > 0 || CI_high(idx2,1) < 0

    fprintf(['The moving-block bootstrap confidence interval does not ' ...
        'include zero, indicating a stable association under block ' ...
        'resampling.\n']);

else

    fprintf(['The bootstrap confidence interval includes zero; therefore ' ...
        'the relationship is not robust under block resampling.\n']);

end


fprintf(['CAUTION: This is statistical evidence of temporal association, ' ...
    'not proof that precipitation alone caused the SSS change.\n']);


%% ========================================================================
% 27. 2014-2016 EVENT MEAN
% ========================================================================

event = ...
    TT.Time >= datetime(2014,1,1) & ...
    TT.Time <= datetime(2016,12,31);


eventSSS = ...
    mean(SSS_anom(event),'omitnan');

eventP = ...
    mean(P_anom(event),'omitnan');

eventE = ...
    mean(E_anom(event),'omitnan');

eventPE = ...
    mean(PE_anom(event),'omitnan');


fprintf('\n=======================================================\n')
fprintf('2014-2016 MEAN ANOMALIES\n')
fprintf('=======================================================\n')


fprintf('SSS anomaly = %.4f\n',...
    eventSSS);

fprintf('P anomaly   = %.4f mm/day\n',...
    eventP);

fprintf('E anomaly   = %.4f mm/day\n',...
    eventE);

fprintf('P-E anomaly = %.4f mm/day\n',...
    eventPE);


fprintf('\nINTERPRETATION OF 2014-2016 MEAN:\n')


if eventSSS < 0

    fprintf(['Mean SSS was lower than its calendar-month climatology ' ...
        'during 2014-2016.\n']);

else

    fprintf(['Mean SSS was not lower than its calendar-month climatology ' ...
        'during 2014-2016.\n']);

end


if eventP > 0

    fprintf(['Mean precipitation was higher than its calendar-month ' ...
        'climatology during 2014-2016.\n']);

else

    fprintf(['Mean precipitation was not higher than its calendar-month ' ...
        'climatology during 2014-2016.\n']);

end


%% ========================================================================
% 28. YEAR-BY-YEAR 2014-2016 ANALYSIS
% ========================================================================

yearsEvent = (2014:2016)';


annualSSS = NaN(3,1);

annualP = NaN(3,1);

annualE = NaN(3,1);

annualPE = NaN(3,1);


for i = 1:length(yearsEvent)


    yy = yearsEvent(i);


    idx = ...
        year(TT.Time) == yy;


    annualSSS(i) = ...
        mean(SSS_anom(idx),'omitnan');


    annualP(i) = ...
        mean(P_anom(idx),'omitnan');


    annualE(i) = ...
        mean(E_anom(idx),'omitnan');


    annualPE(i) = ...
        mean(PE_anom(idx),'omitnan');

end


EventTable = table(...
    yearsEvent,...
    annualSSS,...
    annualP,...
    annualE,...
    annualPE);


EventTable.Properties.VariableNames = {...
    'Year',...
    'SSS_anomaly',...
    'P_anomaly_mm_day',...
    'E_anomaly_mm_day',...
    'PE_anomaly_mm_day'};


fprintf('\n=======================================================\n')
fprintf('YEAR-BY-YEAR: 2014-2016\n')
fprintf('=======================================================\n')

disp(EventTable)


fprintf('\nPHYSICAL INTERPRETATION:\n')

fprintf(['If local atmospheric freshwater forcing were sufficient by ' ...
    'itself to explain the multi-year freshening, sustained negative ' ...
    'SSS anomalies would be expected to coincide consistently with ' ...
    'positive P-E anomalies.\n']);

fprintf(['If SSS remains anomalously low while P-E becomes neutral or ' ...
    'negative, local P-E alone cannot reproduce the persistence of ' ...
    'the freshening. This motivates examination of an additional ' ...
    'oceanic mechanism such as horizontal advection associated with ' ...
    'regional surface circulation.\n']);

fprintf(['This result does NOT by itself demonstrate horizontal advection; ' ...
    'circulation data are required to test that mechanism.\n']);


%% ========================================================================
% 29. FIGURE 1: MONTHLY ANOMALIES
% ========================================================================

figure(...
    'Color','w',...
    'Position',[100 100 1150 850]);


subplot(4,1,1)

plot(...
    TT.Time,...
    SSS_anom,...
    'LineWidth',1.3)

yline(0,'--')

xline(datetime(2014,1,1),':')

xline(datetime(2016,12,31),':')

ylabel('SSS''')

title('SMOS-BEC SSS anomalies')

grid on


subplot(4,1,2)

plot(...
    TT.Time,...
    P_anom,...
    'LineWidth',1.3)

yline(0,'--')

xline(datetime(2014,1,1),':')

xline(datetime(2016,12,31),':')

ylabel('P'' (mm d^{-1})')

title('ERA5 precipitation anomalies')

grid on


subplot(4,1,3)

plot(...
    TT.Time,...
    E_anom,...
    'LineWidth',1.3)

yline(0,'--')

xline(datetime(2014,1,1),':')

xline(datetime(2016,12,31),':')

ylabel('E'' (mm d^{-1})')

title('ERA5 evaporation anomalies')

grid on


subplot(4,1,4)

plot(...
    TT.Time,...
    PE_anom,...
    'LineWidth',1.3)

yline(0,'--')

xline(datetime(2014,1,1),':')

xline(datetime(2016,12,31),':')

ylabel('(P-E)'' (mm d^{-1})')

xlabel('Year')

title('ERA5 atmospheric freshwater-balance anomalies')

grid on


%% ========================================================================
% 30. FIGURE 2: LAGGED CORRELATIONS
% ========================================================================

figure(...
    'Color','w',...
    'Position',[150 150 850 550]);


plot(...
    lags,...
    r(:,1),...
    '-o',...
    'LineWidth',1.5,...
    'MarkerSize',7)

hold on


plot(...
    lags,...
    r(:,2),...
    '-s',...
    'LineWidth',1.5,...
    'MarkerSize',7)


plot(...
    lags,...
    r(:,3),...
    '-d',...
    'LineWidth',1.5,...
    'MarkerSize',7)


yline(0,'--')


xlabel('Atmospheric forcing lead (months)')

ylabel('Pearson correlation coefficient (r)')


legend(...
    'Precipitation',...
    'Evaporation',...
    'P-E',...
    'Location','best')


title(...
    'Lagged relationships with SMOS-BEC SSS anomalies')


grid on


%% ========================================================================
% 31. FIGURE 3: PRECIPITATION vs SSS AT LAG 2
% ========================================================================

L = 2;


x = ...
    P_anom(1:end-L);


y = ...
    SSS_anom(1+L:end);


validXY = ...
    isfinite(x) & ...
    isfinite(y);


x = x(validXY);

y = y(validXY);


figure(...
    'Color','w',...
    'Position',[200 150 650 550]);


scatter(...
    x,...
    y,...
    45,...
    'filled')


hold on


coefficients = ...
    polyfit(x,y,1);


xx = ...
    linspace(...
    min(x),...
    max(x),...
    100);


plot(...
    xx,...
    polyval(coefficients,xx),...
    'LineWidth',1.5)


xlabel(...
    'Precipitation anomaly (mm d^{-1})')


ylabel(...
    'SSS anomaly')


title(...
    sprintf(...
    ['Precipitation leads SSS by 2 months: ' ...
    'r = %.3f, p_{FDR} = %.4g'],...
    r(idx2,1),...
    pFDR7(idx2,1)))


grid on


%% ========================================================================
% 32. FIGURE 4: 2014-2016 ANNUAL ANOMALIES
% ========================================================================
%
% This figure helps visualize why P-E alone may not explain persistence
% of the freshening.

figure(...
    'Color','w',...
    'Position',[200 150 750 500]);


yyaxis left

plot(...
    yearsEvent,...
    annualSSS,...
    '-o',...
    'LineWidth',1.5,...
    'MarkerSize',8)

ylabel('Annual SSS anomaly')


yyaxis right

plot(...
    yearsEvent,...
    annualPE,...
    '-s',...
    'LineWidth',1.5,...
    'MarkerSize',8)

ylabel('Annual P-E anomaly (mm d^{-1})')


xlabel('Year')

xticks(yearsEvent)

xlim([2013.8 2016.2])

title(...
    'SSS and atmospheric freshwater-balance anomalies, 2014-2016')


grid on


%% ========================================================================
% 33. SAVE RESULTS
% ========================================================================

writetable(...
    Results,...
    fullfile(...
    baseDir,...
    'ERA5_SSS_COMPLETE_lagged_correlations.csv'));


writetable(...
    EventTable,...
    fullfile(...
    baseDir,...
    'ERA5_SSS_2014_2016_annual_anomalies.csv'));


writetimetable(...
    TT,...
    fullfile(...
    baseDir,...
    'ERA5_SSS_monthly_anomalies.csv'));


save(...
    fullfile(...
    baseDir,...
    'ERA5_SSS_COMPLETE_analysis.mat'),...
    'TT',...
    'Results',...
    'EventTable',...
    'P_anom',...
    'E_anom',...
    'PE_anom',...
    'SSS_anom',...
    'r',...
    'pRaw',...
    'Neff',...
    'pEff',...
    'pFDR7',...
    'pFDR21',...
    'CI_low',...
    'CI_high');


fprintf('\n=======================================================\n')
fprintf('FILES SAVED\n')
fprintf('=======================================================\n')

fprintf('1. ERA5_SSS_COMPLETE_lagged_correlations.csv\n')

fprintf('2. ERA5_SSS_2014_2016_annual_anomalies.csv\n')

fprintf('3. ERA5_SSS_monthly_anomalies.csv\n')

fprintf('4. ERA5_SSS_COMPLETE_analysis.mat\n')


fprintf('\n=======================================================\n')
fprintf('ANALYSIS FINISHED SUCCESSFULLY\n')
fprintf('=======================================================\n')