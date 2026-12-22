function [singleResults, multiSummaries] = run_scenarios(outDir, savePlots)
% RUN_SCENARIOS Uruchamia 4 kompletne scenariusze testowe dla zadania G69:
%   Scenariusz 1: Praca nominalna - porownanie 2 konfiguracji (zadanie podstawowe)
%   Scenariusz 2: Przypadek graniczny - przeciazenie (rho > 1) i nasycenie bufora
%   Scenariusz 3: Zaklocenie / awaria maszyny M1 (porownanie 1M_1B vs 2M_1B)
%   Scenariusz 4: Eksperyment wieloziarnowy (20 ziaren RNG) dla 1M_1B, 2M_1B, 2M_2B

    if nargin < 1 || isempty(outDir)
        outDir = 'results';
    end
    if nargin < 2
        savePlots = true;
    end
    if savePlots && ~exist(outDir, 'dir')
        mkdir(outDir);
    end

    fprintf('\n====================================================================\n');
    fprintf('  G69: SYMULACJA PRZEPUSTOWOSCI STANOWISKA PAKOWANIA - SCENARIUSZE\n');
    fprintf('====================================================================\n');

    % --- SCENARIUSZ 1: Praca nominalna (2 konfiguracje - zadanie podstawowe) ---
    cfg1A = default_config();
    cfg1A.name      = 'Sc1A_Nominalna_Baza';
    cfg1A.topology  = '1M_1B';
    cfg1A.lambda    = 0.25;   % 15 szt./min
    cfg1A.bufCap1   = 15;
    cfg1A.procMean1 = 3.5;    % rho = 0.25 * 3.5 = 0.875
    cfg1A.procStd1  = 0.7;
    cfg1A.seed      = 42;

    cfg1B = default_config();
    cfg1B.name      = 'Sc1B_Nominalna_Szybsza';
    cfg1B.topology  = '1M_1B';
    cfg1B.lambda    = 0.25;   % 15 szt./min
    cfg1B.bufCap1   = 25;
    cfg1B.procMean1 = 2.8;    % rho = 0.25 * 2.8 = 0.700
    cfg1B.procStd1  = 0.5;
    cfg1B.seed      = 42;

    res1A = simulate_packing_station(cfg1A);
    res1B = simulate_packing_station(cfg1B);

    % --- SCENARIUSZ 2: Przypadek graniczny (przeciazenie rho > 1) ---
    cfg2 = default_config();
    cfg2.name      = 'Sc2_Graniczny_Przeciazenie';
    cfg2.topology  = '1M_1B';
    cfg2.lambda    = 0.35;    % 21 szt./min -> rho = 1.225 > 1
    cfg2.bufCap1   = 10;
    cfg2.procMean1 = 3.5;
    cfg2.procStd1  = 0.7;
    cfg2.seed      = 42;

    res2 = simulate_packing_station(cfg2);

    % --- SCENARIUSZ 3: Zaklocenie / awaria maszyny M1 (1M_1B vs 2M_1B) ---
    cfg3A = default_config();
    cfg3A.name            = 'Sc3A_Awaria_M1_1Maszyna';
    cfg3A.topology        = '1M_1B';
    cfg3A.lambda          = 0.25;
    cfg3A.bufCap1         = 15;
    cfg3A.procMean1       = 3.5;
    cfg3A.procStd1        = 0.7;
    cfg3A.faultEnable     = true;
    cfg3A.faultStart      = 1200; % Awaria od 20. minuty
    cfg3A.faultDuration   = 300;  % Trwa 5 minut
    cfg3A.faultMachineIdx = 1;
    cfg3A.seed            = 42;

    cfg3B = cfg3A;
    cfg3B.name            = 'Sc3B_Awaria_M1_2Maszyny';
    cfg3B.topology        = '2M_1B';

    res3A = simulate_packing_station(cfg3A);
    res3B = simulate_packing_station(cfg3B);

    singleResults = {res1A, res1B, res2, res3A, res3B};

    fprintf('\n--- PODSUMOWANIE SCENARIUSZY 1-3 (pojedynczy przebieg, seed=42) ---\n');
    fprintf('%-28s | %-6s | %9s | %7s | %8s | %8s | %7s\n', ...
        'Scenariusz', 'Topol.', 'Thr[/min]', 'Odrz[%]', 'SrB1[sz]', 'MaxB1', 'Util1%');
    fprintf('%s\n', repmat('-', 1, 90));
    for i = 1:numel(singleResults)
        r = singleResults{i};
        fprintf('%-28s | %-6s | %9.2f | %7.2f | %8.2f | %8d | %7.1f\n', ...
            r.cfg.name, r.topology, r.throughputPerMin, r.rejectionRatePct, ...
            r.avgQueue1, r.maxQueue1, r.utilizationPct(1));
    end

    % --- SCENARIUSZ 4: Eksperyment wieloziarnowy (zadanie dodatkowe) ---
    seeds = 101:120; % 20 powtarzalnych ziaren RNG

    cfgM1 = default_config();
    cfgM1.name      = '1M_1B_Baza';
    cfgM1.topology  = '1M_1B';
    cfgM1.lambda    = 0.32;  % Wysokie obciazenie (19.2 szt./min)
    cfgM1.bufCap1   = 15;
    cfgM1.procMean1 = 3.5;
    cfgM1.procStd1  = 0.7;

    cfgM2 = cfgM1;
    cfgM2.name      = '2M_1B_Rownolegle';
    cfgM2.topology  = '2M_1B';

    cfgM3 = cfgM1;
    cfgM3.name      = '2M_2B_Szeregowe';
    cfgM3.topology  = '2M_2B';
    cfgM3.bufCap2   = 6;
    cfgM3.procMean2 = 3.0;
    cfgM3.procStd2  = 0.5;

    sum1 = run_multiseed_experiment(cfgM1, seeds);
    sum2 = run_multiseed_experiment(cfgM2, seeds);
    sum3 = run_multiseed_experiment(cfgM3, seeds);
    multiSummaries = [sum1, sum2, sum3];

    fprintf('\n--- SCENARIUSZ 4: EKSPERYMENT WIELOZIARNOWY (%d ziaren, lambda=0.32/s) ---\n', numel(seeds));
    fprintf('%-18s | %15s | %14s | %14s | %14s\n', ...
        'Architektura', 'Thr [szt./min]', 'Sr B1 [szt.]', 'Odrzuc. [%]', 'Cykl [s]');
    fprintf('%s\n', repmat('-', 1, 86));
    for i = 1:numel(multiSummaries)
        s = multiSummaries(i);
        fprintf('%-18s | %6.2f +/- %4.2f | %5.2f +/- %4.2f | %5.2f +/- %4.2f | %5.2f +/- %4.2f\n', ...
            s.name, s.throughput.mean, s.throughput.ci95, ...
            s.avgQueue1.mean, s.avgQueue1.ci95, ...
            s.rejPct.mean, s.rejPct.ci95, ...
            s.cycleTime.mean, s.cycleTime.ci95);
    end

    % --- Zapis wynikow CSV i wykresow ---
    export_results_csv(singleResults, multiSummaries, outDir);

    if savePlots
        plot_simulation_results(res1A, 'Scenariusz 1A: Praca nominalna (Konfiguracja bazowa)', ...
            fullfile(outDir, 'sc1A_nominalna_baza.png'));
        plot_simulation_results(res1B, 'Scenariusz 1B: Praca nominalna (Konfiguracja ulepszona)', ...
            fullfile(outDir, 'sc1B_nominalna_ulepszona.png'));
        plot_simulation_results(res2, 'Scenariusz 2: Przypadek graniczny (Przeciazenie rho > 1)', ...
            fullfile(outDir, 'sc2_graniczny_przeciazenie.png'));
        plot_simulation_results(res3A, 'Scenariusz 3A: Awaria M1 w ukladzie 1-maszynowym (1M_1B)', ...
            fullfile(outDir, 'sc3A_awaria_1M.png'));
        plot_simulation_results(res3B, 'Scenariusz 3B: Awaria M1 w ukladzie 2-maszynowym (2M_1B)', ...
            fullfile(outDir, 'sc3B_awaria_2M.png'));
        plot_multiseed_comparison(multiSummaries, ...
            sprintf('Scenariusz 4: Porownanie architektur (%d ziaren RNG, 95%% CI)', numel(seeds)), ...
            fullfile(outDir, 'sc4_porownanie_wieloziarnowe.png'));
    end

    fprintf('\nWyniki CSV i wykresy PNG zapisano w katalogu: %s\n', outDir);
end
