function summary = run_multiseed_experiment(baseCfg, seeds)
% RUN_MULTISEED_EXPERIMENT Uruchamia powtarzalna serie symulacji dla listy ziaren RNG.
%
% Zwraca statystyki agregowane: srednia, odchylenie standardowe, min, max
% oraz 95-procentowy przedzial ufnosci (t-Studenta, bez Statistics Toolbox).

    nSeeds = numel(seeds);
    if nSeeds < 1
        error('run_multiseed_experiment:EmptySeeds', 'Wektor ziaren nie moze byc pusty.');
    end

    thr    = zeros(1, nSeeds);
    avgQ1  = zeros(1, nSeeds);
    maxQ1  = zeros(1, nSeeds);
    fill1  = zeros(1, nSeeds);
    avgQ2  = zeros(1, nSeeds);
    rejPct = zeros(1, nSeeds);
    wait1  = zeros(1, nSeeds);
    cycleT = zeros(1, nSeeds);
    util1  = zeros(1, nSeeds);
    util2  = zeros(1, nSeeds);

    for i = 1:nSeeds
        cfg = baseCfg;
        cfg.seed = seeds(i);
        cfg.recordTrace = false;
        r = simulate_packing_station(cfg);

        thr(i)    = r.throughputPerMin;
        avgQ1(i)  = r.avgQueue1;
        maxQ1(i)  = r.maxQueue1;
        fill1(i)  = r.avgBufferFillPct1;
        avgQ2(i)  = r.avgQueue2;
        rejPct(i) = r.rejectionRatePct;
        wait1(i)  = r.avgWaitTime1;
        cycleT(i) = r.avgCycleTime;
        util1(i)  = r.utilizationPct(1);
        if numel(r.utilizationPct) >= 2
            util2(i) = r.utilizationPct(2);
        else
            util2(i) = NaN;
        end
    end

    tCrit = student_t_975(nSeeds - 1);

    summary = struct();
    summary.name      = baseCfg.name;
    summary.topology  = baseCfg.topology;
    summary.nSeeds    = nSeeds;
    summary.seeds     = seeds;
    summary.raw       = struct('throughputPerMin', thr, 'avgQueue1', avgQ1, ...
                               'maxQueue1', maxQ1, 'fillPct1', fill1, ...
                               'avgQueue2', avgQ2, 'rejectionRatePct', rejPct, ...
                               'avgWaitTime1', wait1, 'avgCycleTime', cycleT, ...
                               'util1Pct', util1, 'util2Pct', util2);

    summary.throughput = calc_stats(thr, tCrit);
    summary.avgQueue1  = calc_stats(avgQ1, tCrit);
    summary.maxQueue1  = calc_stats(maxQ1, tCrit);
    summary.fillPct1   = calc_stats(fill1, tCrit);
    summary.avgQueue2  = calc_stats(avgQ2, tCrit);
    summary.rejPct     = calc_stats(rejPct, tCrit);
    summary.waitTime1  = calc_stats(wait1, tCrit);
    summary.cycleTime  = calc_stats(cycleT, tCrit);
    summary.util1      = calc_stats(util1, tCrit);
    if all(~isnan(util2))
        summary.util2  = calc_stats(util2, tCrit);
    else
        summary.util2  = struct('mean', NaN, 'std', NaN, 'min', NaN, 'max', NaN, 'ci95', NaN);
    end
end

function st = calc_stats(x, tCrit)
    n = numel(x);
    st = struct();
    st.mean = mean(x);
    if n > 1
        st.std = std(x);
        st.ci95 = tCrit * st.std / sqrt(n);
    else
        st.std = 0.0;
        st.ci95 = 0.0;
    end
    st.min = min(x);
    st.max = max(x);
end

function tVal = student_t_975(df)
% Tablicowane kwantyle t_{0.975, df} rozkladu t-Studenta (95% CI dwustronny)
    tTable = [12.706, 4.303, 3.182, 2.776, 2.571, 2.447, 2.365, 2.306, 2.262, 2.228, ...
               2.201, 2.179, 2.160, 2.145, 2.131, 2.120, 2.110, 2.101, 2.093, 2.086, ...
               2.080, 2.074, 2.069, 2.064, 2.060, 2.056, 2.052, 2.048, 2.045, 2.042];
    if df < 1
        tVal = 0.0;
    elseif df <= numel(tTable)
        tVal = tTable(df);
    else
        tVal = 1.960;
    end
end
