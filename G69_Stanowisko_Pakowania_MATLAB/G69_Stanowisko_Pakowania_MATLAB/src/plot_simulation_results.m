function fig = plot_simulation_results(res, titleStr, savePath)
% PLOT_SIMULATION_RESULTS Generuje 4-panelowy wykres inzynierski przebiegu symulacji.
%
% Panele:
%   1. Zapelnienie bufora(ow) w czasie (stairs) + pojemnosc maksymalna
%   2. Stan maszyn(y) w czasie (IDLE / BUSY / FAULT / BLOCKED)
%   3. Bilans skumulowany produktow (naplyw, spakowane, odrzucone)
%   4. Histogram czasu oczekiwania w buforze 1

    if nargin < 2 || isempty(titleStr)
        titleStr = sprintf('Symulacja stanowiska pakowania (%s, %s)', ...
            strrep(res.cfg.name, '_', ' '), strrep(res.topology, '_', '\_'));
    end
    if nargin < 3
        savePath = '';
    end

    tr = res.trace;
    tMin = tr.t / 60.0; % Os czasu w minutach

    fig = figure('Name', titleStr, 'Color', 'w', 'Position', [80, 60, 1180, 760]);

    % --- Panel 1: Zapelnienie bufora ---
    subplot(2, 2, 1);
    stairs(tMin, tr.q1, 'Color', [0.10, 0.45, 0.78], 'LineWidth', 1.4);
    hold on;
    yline_safe(res.cfg.bufCap1, '--', [0.85, 0.20, 0.20], 'Pojemnosc B1');
    if strcmp(res.topology, '2M_2B')
        stairs(tMin, tr.q2, 'Color', [0.90, 0.50, 0.10], 'LineWidth', 1.3);
        yline_safe(res.cfg.bufCap2, ':', [0.75, 0.40, 0.05], 'Pojemnosc B2');
        legend('Bufor B1', 'Limit B1', 'Bufor B2', 'Limit B2', 'Location', 'northwest');
    else
        legend('Bufor B1', 'Limit B1', 'Location', 'northwest');
    end
    grid on;
    xlabel('Czas [min]');
    ylabel('Liczba produktow [szt.]');
    title(sprintf('Zapelnienie bufora (sr. B1 = %.2f szt. / %.1f%%, max = %d)', ...
        res.avgQueue1, res.avgBufferFillPct1, res.maxQueue1));
    ylim([-0.5, max(res.cfg.bufCap1, res.cfg.bufCap2) + 2]);

    % --- Panel 2: Stan maszyn ---
    subplot(2, 2, 2);
    stairs(tMin, tr.m1State, 'Color', [0.15, 0.60, 0.25], 'LineWidth', 1.3);
    hold on;
    if res.nMachines >= 2
        stairs(tMin, tr.m2State + 0.08, 'Color', [0.55, 0.20, 0.70], 'LineWidth', 1.1);
        legend('Maszyna M1', 'Maszyna M2', 'Location', 'northeast');
        utilStr = sprintf('U1=%.1f%%, U2=%.1f%%', res.utilizationPct(1), res.utilizationPct(2));
    else
        legend('Maszyna M1', 'Location', 'northeast');
        utilStr = sprintf('U1=%.1f%%', res.utilizationPct(1));
    end
    grid on;
    xlabel('Czas [min]');
    ylabel('Stan maszyny');
    yticks([0, 1, 2, 3]);
    yticklabels({'IDLE (0)', 'BUSY (1)', 'FAULT (2)', 'BLOCKED (3)'});
    ylim([-0.3, 3.5]);
    title(sprintf('Stany pracy maszyn (%s)', utilStr));

    % --- Panel 3: Bilans skumulowany ---
    subplot(2, 2, 3);
    plot(tMin, tr.arrivedCum, 'Color', [0.35, 0.35, 0.35], 'LineWidth', 1.5);
    hold on;
    plot(tMin, tr.packedCum, 'Color', [0.10, 0.60, 0.30], 'LineWidth', 1.6);
    plot(tMin, tr.rejectedCum, 'Color', [0.85, 0.15, 0.15], 'LineWidth', 1.5);
    grid on;
    xlabel('Czas [min]');
    ylabel('Liczba produktow [szt.]');
    legend('Naplyw', 'Spakowane', 'Odrzucone (pelny bufor)', 'Location', 'northwest');
    title(sprintf('Przepustowosc = %.2f szt./min | Odrzucone = %d (%.1f%%)', ...
        res.throughputPerMin, res.totalRejected, res.rejectionRatePct));

    % --- Panel 4: Histogram czasow oczekiwania ---
    subplot(2, 2, 4);
    if ~isempty(res.waitTimes1)
        histogram(res.waitTimes1, 25, 'FaceColor', [0.25, 0.55, 0.80], 'EdgeColor', 'w');
        hold on;
        yl = ylim();
        plot([res.avgWaitTime1, res.avgWaitTime1], yl, '--r', 'LineWidth', 1.6);
        legend('Rozklad czasu oczekiwania', sprintf('Srednia = %.2f s', res.avgWaitTime1), ...
               'Location', 'northeast');
    else
        text(0.5, 0.5, 'Brak danych oczekiwania', 'HorizontalAlignment', 'center');
    end
    grid on;
    xlabel('Czas oczekiwania w buforze B1 [s]');
    ylabel('Liczba produktow');
    title(sprintf('Czas oczekiwania (sr. = %.2f s, max = %.2f s)', ...
        res.avgWaitTime1, res.maxWaitTime1));

    try
        sgtitle(titleStr, 'FontWeight', 'bold', 'FontSize', 12);
    catch
        % Zgodnosc ze starszymi wersjami MATLAB
    end

    if ~isempty(savePath)
        save_figure_safe(fig, savePath);
    end
end

function yline_safe(yVal, lineStyle, col, dispName)
    xl = xlim();
    if xl(2) <= xl(1)
        xl = [0, 60];
    end
    plot(xl, [yVal, yVal], 'LineStyle', lineStyle, 'Color', col, ...
        'LineWidth', 1.2, 'DisplayName', dispName);
end

function save_figure_safe(fig, savePath)
    try
        exportgraphics(fig, savePath, 'Resolution', 150);
    catch
        saveas(fig, savePath);
    end
end
