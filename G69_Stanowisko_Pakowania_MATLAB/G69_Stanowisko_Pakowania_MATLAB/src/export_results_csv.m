function export_results_csv(singleResults, multiSummaries, outDir)
% EXPORT_RESULTS_CSV Eksportuje tabele wynikowe do plikow CSV (bez zaleznosci od wersji).

    if ~exist(outDir, 'dir')
        mkdir(outDir);
    end

    % --- 1. Wyniki pojedynczych scenariuszy ---
    if ~isempty(singleResults)
        fPath = fullfile(outDir, 'wyniki_scenariuszy.csv');
        fid = fopen(fPath, 'w');
        if fid == -1
            error('export_results_csv:FileOpen', 'Nie mozna utworzyc pliku: %s', fPath);
        end
        fprintf(fid, ['Scenariusz,Topologia,Seed,Naplyw_szt,Spakowane_szt,Odrzucone_szt,' ...
                      'Odrzucenia_pct,Przepustowosc_szt_min,SrKolejkaB1_szt,MaxKolejkaB1_szt,' ...
                      'SrZapelnienieB1_pct,SrCzasOczekiwaniaB1_s,SrCzasCyklu_s,' ...
                      'WykorzystanieM1_pct,WykorzystanieM2_pct,BilansOK\n']);
        for i = 1:numel(singleResults)
            r = singleResults{i};
            u1 = r.utilizationPct(1);
            if numel(r.utilizationPct) >= 2
                u2 = r.utilizationPct(2);
            else
                u2 = NaN;
            end
            fprintf(fid, '%s,%s,%d,%d,%d,%d,%.2f,%.3f,%.3f,%d,%.2f,%.3f,%.3f,%.2f,%.2f,%d\n', ...
                r.cfg.name, r.topology, r.cfg.seed, r.totalArrived, r.totalPacked, ...
                r.totalRejected, r.rejectionRatePct, r.throughputPerMin, ...
                r.avgQueue1, r.maxQueue1, r.avgBufferFillPct1, ...
                r.avgWaitTime1, r.avgCycleTime, u1, u2, double(r.balanceOk));
        end
        fclose(fid);
    end

    % --- 2. Wyniki wieloziarnowe (Monte Carlo) ---
    if ~isempty(multiSummaries)
        fPath2 = fullfile(outDir, 'wyniki_wieloziarnowe.csv');
        fid = fopen(fPath2, 'w');
        if fid == -1
            error('export_results_csv:FileOpen', 'Nie mozna utworzyc pliku: %s', fPath2);
        end
        fprintf(fid, ['Konfiguracja,Topologia,LiczbaZiaren,' ...
                      'Przepustowosc_sr,Przepustowosc_std,Przepustowosc_CI95,' ...
                      'SrKolejkaB1_sr,SrKolejkaB1_std,SrKolejkaB1_CI95,' ...
                      'OdrzuceniaPct_sr,OdrzuceniaPct_std,OdrzuceniaPct_CI95,' ...
                      'CzasCyklu_sr,CzasCyklu_std,CzasCyklu_CI95,' ...
                      'WykorzystanieM1_sr,WykorzystanieM2_sr\n']);
        for i = 1:numel(multiSummaries)
            s = multiSummaries(i);
            fprintf(fid, '%s,%s,%d,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.2f,%.2f\n', ...
                s.name, s.topology, s.nSeeds, ...
                s.throughput.mean, s.throughput.std, s.throughput.ci95, ...
                s.avgQueue1.mean, s.avgQueue1.std, s.avgQueue1.ci95, ...
                s.rejPct.mean, s.rejPct.std, s.rejPct.ci95, ...
                s.cycleTime.mean, s.cycleTime.std, s.cycleTime.ci95, ...
                s.util1.mean, s.util2.mean);
        end
        fclose(fid);
    end
end
