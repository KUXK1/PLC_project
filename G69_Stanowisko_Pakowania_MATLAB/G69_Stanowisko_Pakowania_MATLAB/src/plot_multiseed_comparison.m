function fig = plot_multiseed_comparison(summaries, titleStr, savePath)
% PLOT_MULTISEED_COMPARISON Porownuje architektury / konfiguracje z eksperymentu
% wieloziarnowego (slupki srednich z wasami 95% przedzialu ufnosci).

    if nargin < 2 || isempty(titleStr)
        titleStr = 'Porownanie wieloziarnowe konfiguracji (srednia +/- 95% CI)';
    end
    if nargin < 3
        savePath = '';
    end

    n = numel(summaries);
    labels = cell(1, n);
    thrM = zeros(1, n); thrCI = zeros(1, n);
    q1M  = zeros(1, n); q1CI  = zeros(1, n);
    rejM = zeros(1, n); rejCI = zeros(1, n);
    cycM = zeros(1, n); cycCI = zeros(1, n);

    for i = 1:n
        labels{i} = strrep(summaries(i).name, '_', ' ');
        thrM(i)  = summaries(i).throughput.mean; thrCI(i) = summaries(i).throughput.ci95;
        q1M(i)   = summaries(i).avgQueue1.mean;  q1CI(i)  = summaries(i).avgQueue1.ci95;
        rejM(i)  = summaries(i).rejPct.mean;     rejCI(i) = summaries(i).rejPct.ci95;
        cycM(i)  = summaries(i).cycleTime.mean;  cycCI(i) = summaries(i).cycleTime.ci95;
    end

    x = 1:n;
    fig = figure('Name', titleStr, 'Color', 'w', 'Position', [100, 80, 1120, 700]);

    subplot(2, 2, 1);
    draw_bar_ci(x, thrM, thrCI, labels, [0.15, 0.55, 0.80]);
    ylabel('Przepustowosc [szt./min]');
    title('Przepustowosc stanowiska');

    subplot(2, 2, 2);
    draw_bar_ci(x, q1M, q1CI, labels, [0.90, 0.55, 0.15]);
    ylabel('Srednia kolejka B1 [szt.]');
    title('Srednia liczba oczekujacych w buforze B1');

    subplot(2, 2, 3);
    draw_bar_ci(x, rejM, rejCI, labels, [0.82, 0.25, 0.25]);
    ylabel('Odrzucenia [%]');
    title('Odsetek odrzuconych produktow');

    subplot(2, 2, 4);
    draw_bar_ci(x, cycM, cycCI, labels, [0.25, 0.65, 0.40]);
    ylabel('Czas cyklu [s]');
    title('Sredni czas pobytu produktu w systemie');

    try
        sgtitle(titleStr, 'FontWeight', 'bold', 'FontSize', 12);
    catch
    end

    if ~isempty(savePath)
        try
            exportgraphics(fig, savePath, 'Resolution', 150);
        catch
            saveas(fig, savePath);
        end
    end
end

function draw_bar_ci(x, vals, ci, labels, barCol)
    bar(x, vals, 0.55, 'FaceColor', barCol, 'EdgeColor', 'none');
    hold on;
    errorbar(x, vals, ci, 'k', 'LineStyle', 'none', 'LineWidth', 1.4, 'CapSize', 8);
    grid on;
    xticks(x);
    xticklabels(labels);
    xtickangle(12);
    for k = 1:numel(vals)
        text(x(k), vals(k) + ci(k) + 0.03 * max(max(vals + ci), 1), ...
            sprintf('%.2f', vals(k)), 'HorizontalAlignment', 'center', ...
            'FontWeight', 'bold', 'FontSize', 9);
    end
    ylim([0, max(max(vals + ci) * 1.18, 1)]);
end
