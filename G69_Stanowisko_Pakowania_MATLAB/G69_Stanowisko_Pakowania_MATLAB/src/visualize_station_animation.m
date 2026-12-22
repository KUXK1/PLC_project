function visualize_station_animation(res, speedFactor)
% VISUALIZE_STATION_ANIMATION Interaktywna wizualizacja 2D stanowiska pakowania (HMI/SCADA).
%
% Odtwarza zarejestrowany przebieg zdarzeniowy (res.trace) w oknie graficznym:
%   - Schemat technologiczny: naplyw -> bufor B1 -> maszyna M1 (+ M2 / B2) -> wyjscie
%   - Dynamiczne kolorowanie bufora (zielony/zolty/czerwony) i maszyn (IDLE/BUSY/FAULT/BLOCKED)
%   - Animowane bloczki produktow w buforze
%   - Panel KPI aktualizowany w czasie rzeczywistym
%   - Zsynchronizowany wykres trendu zapelnienia bufora
%   - Kontrolki Pauza/Wznow oraz suwak predkosci odtwarzania
%
% Uzycie:
%   res = simulate_packing_station(cfg);
%   visualize_station_animation(res, 40);  % predkosc 40x

    if nargin < 2 || isempty(speedFactor)
        speedFactor = 40;
    end
    if ~isfield(res, 'trace') || ~isfield(res.trace, 't') || isempty(res.trace.t)
        error('visualize_station_animation:NoTrace', ...
              'Brak danych trace. Ustaw cfg.recordTrace = true przed symulacja.');
    end

    tr = res.trace;
    topo = res.topology;
    bufCap1 = max(res.cfg.bufCap1, 1);
    bufCap2 = max(res.cfg.bufCap2, 1);

    % --- Okno glowne ---
    fig = figure('Name', sprintf('HMI/SCADA - Stanowisko pakowania (%s)', topo), ...
        'Color', [0.96, 0.97, 0.98], 'Position', [90, 70, 1180, 720], ...
        'NumberTitle', 'off');

    % Stan kontrolek zapisywany w UserData okna
    uiState = struct('paused', false, 'speed', speedFactor, 'stopReq', false);
    set(fig, 'UserData', uiState);

    % --- Panel gorny: schemat technologiczny 2D ---
    axScheme = axes('Parent', fig, 'Position', [0.04, 0.43, 0.92, 0.50]);
    axis(axScheme, [0, 100, 0, 50]);
    axis(axScheme, 'off');
    hold(axScheme, 'on');

    % Tlo hali
    rectangle(axScheme, 'Position', [0.5, 1, 99, 48], 'Curvature', 0.03, ...
        'FaceColor', [1, 1, 1], 'EdgeColor', [0.78, 0.82, 0.86], 'LineWidth', 1.4);

    % Naglowek schematu
    text(axScheme, 2, 46.2, sprintf('STANOWISKO PAKOWANIA | Topologia: %s | Konfiguracja: %s', ...
        topo, strrep(res.cfg.name, '_', ' ')), 'FontSize', 11, 'FontWeight', 'bold', ...
        'Color', [0.12, 0.22, 0.35]);

    % Strefa wejscia (Zrodlo produktow)
    rectangle(axScheme, 'Position', [3, 21, 12, 12], 'Curvature', 0.1, ...
        'FaceColor', [0.88, 0.93, 0.98], 'EdgeColor', [0.20, 0.45, 0.75], 'LineWidth', 1.5);
    text(axScheme, 9, 28.5, 'NAPLYW', 'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 9);
    hArrTxt = text(axScheme, 9, 24.5, '0 szt.', 'HorizontalAlignment', 'center', 'FontSize', 9);

    % Strzalka: Naplyw -> Bufor B1
    plot(axScheme, [15, 21], [27, 27], 'Color', [0.3, 0.3, 0.3], 'LineWidth', 2.2);

    % Strefa Odrzucen (ponizej naplywu)
    hRejBox = rectangle(axScheme, 'Position', [3, 5, 15, 10], 'Curvature', 0.1, ...
        'FaceColor', [0.99, 0.92, 0.92], 'EdgeColor', [0.80, 0.20, 0.20], 'LineWidth', 1.4);
    text(axScheme, 10.5, 11.8, 'ODRZUCONE', 'HorizontalAlignment', 'center', ...
        'FontWeight', 'bold', 'FontSize', 8.5, 'Color', [0.70, 0.10, 0.10]);
    hRejTxt = text(axScheme, 10.5, 7.8, '0 szt. (0.0%)', 'HorizontalAlignment', 'center', 'FontSize', 8.5);
    plot(axScheme, [10.5, 10.5], [21, 15], '--', 'Color', [0.80, 0.20, 0.20], 'LineWidth', 1.2);

    % Bufor B1 (ramka + pasek zapelnienia)
    rectangle(axScheme, 'Position', [21, 18, 22, 18], 'Curvature', 0.05, ...
        'FaceColor', [0.95, 0.96, 0.97], 'EdgeColor', [0.25, 0.35, 0.45], 'LineWidth', 1.6);
    text(axScheme, 32, 38.2, sprintf('BUFOR B1 (max %d)', res.cfg.bufCap1), ...
        'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 9.5);
    hBuf1Bar = rectangle(axScheme, 'Position', [22, 19, 0.1, 16], ...
        'FaceColor', [0.25, 0.72, 0.40], 'EdgeColor', 'none');
    hBuf1Txt = text(axScheme, 32, 27, '0 / 0 (0%)', 'HorizontalAlignment', 'center', ...
        'FontWeight', 'bold', 'FontSize', 10, 'Color', [0.1, 0.1, 0.1]);

    % Elementy zaleznie od topologii
    hM2Box = [];
    hM2Txt = [];
    hBuf2Bar = [];
    hBuf2Txt = [];

    if strcmp(topo, '1M_1B')
        plot(axScheme, [43, 52], [27, 27], 'Color', [0.3, 0.3, 0.3], 'LineWidth', 2.2);
        hM1Box = rectangle(axScheme, 'Position', [52, 19, 20, 16], 'Curvature', 0.12, ...
            'FaceColor', [0.82, 0.84, 0.86], 'EdgeColor', [0.2, 0.2, 0.2], 'LineWidth', 1.8);
        text(axScheme, 62, 30.5, 'MASZYNA M1', 'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 10);
        hM1Txt = text(axScheme, 62, 24.5, 'IDLE', 'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 10);
        plot(axScheme, [72, 82], [27, 27], 'Color', [0.3, 0.3, 0.3], 'LineWidth', 2.2);
    elseif strcmp(topo, '2M_1B')
        plot(axScheme, [43, 52], [30, 35], 'Color', [0.3, 0.3, 0.3], 'LineWidth', 2.0);
        plot(axScheme, [43, 52], [24, 17], 'Color', [0.3, 0.3, 0.3], 'LineWidth', 2.0);
        hM1Box = rectangle(axScheme, 'Position', [52, 29, 20, 12], 'Curvature', 0.12, ...
            'FaceColor', [0.82, 0.84, 0.86], 'EdgeColor', [0.2, 0.2, 0.2], 'LineWidth', 1.6);
        text(axScheme, 62, 37.5, 'MASZYNA M1', 'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 9.5);
        hM1Txt = text(axScheme, 62, 33.0, 'IDLE', 'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 9.5);

        hM2Box = rectangle(axScheme, 'Position', [52, 11, 20, 12], 'Curvature', 0.12, ...
            'FaceColor', [0.82, 0.84, 0.86], 'EdgeColor', [0.2, 0.2, 0.2], 'LineWidth', 1.6);
        text(axScheme, 62, 19.5, 'MASZYNA M2', 'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 9.5);
        hM2Txt = text(axScheme, 62, 15.0, 'IDLE', 'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 9.5);

        plot(axScheme, [72, 82], [35, 29], 'Color', [0.3, 0.3, 0.3], 'LineWidth', 2.0);
        plot(axScheme, [72, 82], [17, 25], 'Color', [0.3, 0.3, 0.3], 'LineWidth', 2.0);
    else
        % '2M_2B' szeregowo: B1 -> M1 -> B2 -> M2 -> Wyjscie
        plot(axScheme, [43, 47], [27, 27], 'Color', [0.3, 0.3, 0.3], 'LineWidth', 2.0);
        hM1Box = rectangle(axScheme, 'Position', [47, 20, 12, 14], 'Curvature', 0.12, ...
            'FaceColor', [0.82, 0.84, 0.86], 'EdgeColor', [0.2, 0.2, 0.2], 'LineWidth', 1.6);
        text(axScheme, 53, 29.5, 'M1 (Pak.)', 'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 8.5);
        hM1Txt = text(axScheme, 53, 24.5, 'IDLE', 'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 8.5);

        plot(axScheme, [59, 62], [27, 27], 'Color', [0.3, 0.3, 0.3], 'LineWidth', 2.0);
        rectangle(axScheme, 'Position', [62, 20, 10, 14], 'Curvature', 0.05, ...
            'FaceColor', [0.95, 0.96, 0.97], 'EdgeColor', [0.25, 0.35, 0.45], 'LineWidth', 1.5);
        text(axScheme, 67, 36.2, sprintf('B2 (%d)', res.cfg.bufCap2), ...
            'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 8.5);
        hBuf2Bar = rectangle(axScheme, 'Position', [62.6, 20.6, 0.1, 12.8], ...
            'FaceColor', [0.25, 0.72, 0.40], 'EdgeColor', 'none');
        hBuf2Txt = text(axScheme, 67, 27, '0', 'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 9);

        plot(axScheme, [72, 75], [27, 27], 'Color', [0.3, 0.3, 0.3], 'LineWidth', 2.0);
        hM2Box = rectangle(axScheme, 'Position', [75, 20, 11, 14], 'Curvature', 0.12, ...
            'FaceColor', [0.82, 0.84, 0.86], 'EdgeColor', [0.2, 0.2, 0.2], 'LineWidth', 1.6);
        text(axScheme, 80.5, 29.5, 'M2 (Etyk.)', 'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 8.5);
        hM2Txt = text(axScheme, 80.5, 24.5, 'IDLE', 'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 8.5);
    end

    % Strefa Wyjscia (Gotowe produkty)
    outX = 82;
    if strcmp(topo, '2M_2B')
        plot(axScheme, [86, 88], [27, 27], 'Color', [0.3, 0.3, 0.3], 'LineWidth', 2.0);
        outX = 88;
        outW = 10;
    else
        outW = 14;
    end
    rectangle(axScheme, 'Position', [outX, 20, outW, 14], 'Curvature', 0.1, ...
        'FaceColor', [0.88, 0.97, 0.90], 'EdgeColor', [0.15, 0.58, 0.28], 'LineWidth', 1.6);
    text(axScheme, outX + outW/2, 29.5, 'SPAKOWANE', 'HorizontalAlignment', 'center', ...
        'FontWeight', 'bold', 'FontSize', 8.5, 'Color', [0.10, 0.45, 0.20]);
    hPackTxt = text(axScheme, outX + outW/2, 24.5, '0 szt.', 'HorizontalAlignment', 'center', ...
        'FontWeight', 'bold', 'FontSize', 9);

    % Pasek KPI u dolu schematu
    hKpiTxt = text(axScheme, 21, 6.5, '', 'FontSize', 10, 'FontWeight', 'bold', ...
        'Color', [0.15, 0.18, 0.22], 'BackgroundColor', [0.93, 0.95, 0.97], 'Margin', 5);

    % Legenda kolorow maszyn
    text(axScheme, 67, 46.2, 'Stany:  [Szary=IDLE]  [Zielony=BUSY]  [Czerwony=FAULT]  [Pomar.=BLOCKED]', ...
        'FontSize', 8.5, 'Color', [0.3, 0.3, 0.3], 'HorizontalAlignment', 'center');

    % --- Panel dolny: trend zapelnienia bufora na zywo ---
    axTrend = axes('Parent', fig, 'Position', [0.06, 0.12, 0.89, 0.26]);
    grid(axTrend, 'on');
    hold(axTrend, 'on');
    xlabel(axTrend, 'Czas symulacji [min]');
    ylabel(axTrend, 'Kolejka B1 [szt.]');
    title(axTrend, 'Trend zapelnienia bufora B1 w czasie rzeczywistym');
    xlim(axTrend, [0, max(res.simTime / 60.0, 1)]);
    ylim(axTrend, [-0.5, res.cfg.bufCap1 + 2]);
    plot(axTrend, [0, res.simTime / 60.0], [res.cfg.bufCap1, res.cfg.bufCap1], ...
        '--r', 'LineWidth', 1.1);
    hTrendLine = plot(axTrend, 0, 0, 'Color', [0.10, 0.45, 0.78], 'LineWidth', 1.6);

    % --- Kontrolki UI (Pauza, Predkosc, Stop) ---
    uicontrol('Parent', fig, 'Style', 'pushbutton', 'String', 'Pauza / Wznow', ...
        'Units', 'normalized', 'Position', [0.06, 0.02, 0.13, 0.045], ...
        'FontWeight', 'bold', 'Callback', @(~, ~) toggle_pause(fig));

    uicontrol('Parent', fig, 'Style', 'text', 'String', 'Predkosc (x):', ...
        'Units', 'normalized', 'Position', [0.22, 0.022, 0.09, 0.035], ...
        'BackgroundColor', [0.96, 0.97, 0.98], 'HorizontalAlignment', 'right');

    hSpeedLbl = uicontrol('Parent', fig, 'Style', 'text', ...
        'String', sprintf('%dx', round(speedFactor)), ...
        'Units', 'normalized', 'Position', [0.50, 0.022, 0.06, 0.035], ...
        'BackgroundColor', [0.96, 0.97, 0.98], 'FontWeight', 'bold');

    uicontrol('Parent', fig, 'Style', 'slider', 'Min', 5, 'Max', 200, ...
        'Value', min(max(speedFactor, 5), 200), ...
        'Units', 'normalized', 'Position', [0.32, 0.025, 0.17, 0.035], ...
        'Callback', @(src, ~) change_speed(fig, src, hSpeedLbl));

    uicontrol('Parent', fig, 'Style', 'pushbutton', 'String', 'Zakoncz podglad', ...
        'Units', 'normalized', 'Position', [0.82, 0.02, 0.13, 0.045], ...
        'Callback', @(~, ~) request_stop(fig));

    % --- Petla odtwarzania animacji ze stalym krokiem ramki ---
    frameDtReal = 0.04; % ~25 FPS
    tSim = 0.0;
    idx = 1;
    nTr = numel(tr.t);

    while ishandle(fig)
        st = get(fig, 'UserData');
        if st.stopReq
            break;
        end
        if st.paused
            pause(0.08);
            continue;
        end

        tSim = min(tSim + frameDtReal * st.speed, res.simTime);
        while idx < nTr && tr.t(idx + 1) <= tSim
            idx = idx + 1;
        end

        % Aktualizacja bufora B1
        q1 = tr.q1(idx);
        fillRatio1 = min(q1 / bufCap1, 1.0);
        set(hBuf1Bar, 'Position', [22, 19, max(0.05, 20.0 * fillRatio1), 16], ...
            'FaceColor', buffer_color(fillRatio1));
        set(hBuf1Txt, 'String', sprintf('%d / %d (%.0f%%)', q1, res.cfg.bufCap1, 100 * fillRatio1));

        % Aktualizacja bufora B2 (jesli 2M_2B)
        if ~isempty(hBuf2Bar)
            q2 = tr.q2(idx);
            fillRatio2 = min(q2 / bufCap2, 1.0);
            set(hBuf2Bar, 'Position', [62.6, 20.6, max(0.05, 8.8 * fillRatio2), 12.8], ...
                'FaceColor', buffer_color(fillRatio2));
            set(hBuf2Txt, 'String', sprintf('%d/%d', q2, res.cfg.bufCap2));
        end

        % Aktualizacja maszyn
        [col1, txt1] = machine_style(tr.m1State(idx));
        set(hM1Box, 'FaceColor', col1);
        set(hM1Txt, 'String', txt1);

        if ~isempty(hM2Box)
            [col2, txt2] = machine_style(tr.m2State(idx));
            set(hM2Box, 'FaceColor', col2);
            set(hM2Txt, 'String', txt2);
        end

        % Aktualizacja licznikow
        arrNow = tr.arrivedCum(idx);
        packNow = tr.packedCum(idx);
        rejNow = tr.rejectedCum(idx);
        rejPctNow = 100.0 * rejNow / max(arrNow, 1);
        thrNow = packNow / max(tSim / 60.0, 1e-3);

        set(hArrTxt, 'String', sprintf('%d szt.', arrNow));
        set(hPackTxt, 'String', sprintf('%d szt.', packNow));
        set(hRejTxt, 'String', sprintf('%d szt. (%.1f%%)', rejNow, rejPctNow));
        if rejNow > 0
            set(hRejBox, 'FaceColor', [0.99, 0.80, 0.80]);
        end

        alarmStr = 'OK';
        if tr.m1State(idx) == 2 || (res.nMachines >= 2 && tr.m2State(idx) == 2)
            alarmStr = 'ALARM: AWARIA MASZYNY!';
        elseif fillRatio1 >= 0.90
            alarmStr = 'OSTRZEZENIE: PELNY BUFOR B1';
        end

        set(hKpiTxt, 'String', sprintf('Czas: %5.1f / %.0f min  |  Przepustowosc: %5.2f szt./min  |  Status: %s', ...
            tSim / 60.0, res.simTime / 60.0, thrNow, alarmStr));

        % Aktualizacja trendu
        set(hTrendLine, 'XData', tr.t(1:idx) / 60.0, 'YData', tr.q1(1:idx));

        drawnow limitrate;
        pause(frameDtReal);

        if tSim >= res.simTime
            break;
        end
    end
end

function col = buffer_color(ratio)
    if ratio < 0.60
        col = [0.30, 0.75, 0.45]; % Zielony
    elseif ratio < 0.85
        col = [0.95, 0.78, 0.22]; % Zolty
    else
        col = [0.90, 0.28, 0.25]; % Czerwony
    end
end

function [col, lbl] = machine_style(stateVal)
    switch stateVal
        case 0
            col = [0.85, 0.87, 0.89];
            lbl = 'IDLE';
        case 1
            col = [0.40, 0.82, 0.50];
            lbl = 'BUSY';
        case 2
            col = [0.92, 0.30, 0.30];
            lbl = 'FAULT!';
        case 3
            col = [0.95, 0.65, 0.22];
            lbl = 'BLOCKED';
        otherwise
            col = [0.85, 0.87, 0.89];
            lbl = 'N/A';
    end
end

function toggle_pause(fig)
    if ~ishandle(fig), return; end
    st = get(fig, 'UserData');
    st.paused = ~st.paused;
    set(fig, 'UserData', st);
end

function change_speed(fig, sliderObj, lblObj)
    if ~ishandle(fig), return; end
    val = round(get(sliderObj, 'Value'));
    st = get(fig, 'UserData');
    st.speed = val;
    set(fig, 'UserData', st);
    set(lblObj, 'String', sprintf('%dx', val));
end

function request_stop(fig)
    if ~ishandle(fig), return; end
    st = get(fig, 'UserData');
    st.stopReq = true;
    set(fig, 'UserData', st);
end
