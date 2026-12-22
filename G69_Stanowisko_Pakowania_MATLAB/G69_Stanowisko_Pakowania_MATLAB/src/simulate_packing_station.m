function res = simulate_packing_station(cfg)
% SIMULATE_PACKING_STATION Silnik symulacji zdarzeniowej (DES) stanowiska pakowania.
%
% Realizuje symulacje naplywu produktow (proces Poissona), skonczonego bufora
% FIFO oraz jednej lub dwoch maszyn o losowym czasie obslugi (lognormalnym),
% wraz z programowym wymuszaniem awarii oraz kontrola spojnosci (bilans masy
% i tozsamosc prawa Little'a).
%
% Topologie (cfg.topology):
%   '1M_1B' - 1 bufor wejsciowy, 1 maszyna pakujaca
%   '2M_1B' - 1 wspolny bufor wejsciowy, 2 maszyny rownolegle (rownowazenie obciazenia)
%   '2M_2B' - 2 bufory, 2 maszyny szeregowo (M1 -> B2 -> M2, obsluga blokowania M1)
%
% Wyjscie:
%   res - struktura z metrykami wydajnosci, bilansu oraz przebiegami czasowymi (trace).

    % --- Walidacja konfiguracji ---
    validate_config(cfg);

    topo = cfg.topology;
    simTime = cfg.simTime;
    lambda = cfg.lambda;
    bufCap1 = cfg.bufCap1;
    bufCap2 = cfg.bufCap2;

    if strcmp(topo, '1M_1B')
        nMachines = 1;
    else
        nMachines = 2;
    end

    % Osobne strumienie RNG (technika Common Random Numbers - CRN)
    % Dzieki rozdzieleniu naplywu od czasow obslugi rozne konfiguracje
    % dla tego samego ziarna otrzymuja identyczny strumien wejsciowy produktow.
    seedVal = double(cfg.seed);
    arrStream = RandStream('mt19937ar', 'Seed', seedVal);
    srvStream = RandStream('mt19937ar', 'Seed', seedVal + 100000);

    % --- Zmienne stanu systemu ---
    t = 0.0;
    nextArrival = -log(max(rand(arrStream, 1, 1), realmin)) / lambda;

    buf1Arr = [];     % Czasy przybycia produktow czekajacych w buforze 1
    buf2Arr = [];     % Oryginalne czasy przybycia produktow w buforze 2
    buf2Enter = [];   % Czasy wejscia produktow do bufora 2

    % Stany maszyn: 0 = IDLE, 1 = BUSY, 2 = FAULT, 3 = BLOCKED
    mState = zeros(1, nMachines);
    nextFinish = inf(1, nMachines);
    mProdArr = zeros(1, nMachines);
    mRemTime = zeros(1, nMachines);
    mBlockedWait = false(1, nMachines);
    mHasIntProd  = false(1, nMachines);

    % Planowanie programowej awarii
    nextFaultStart = inf(1, nMachines);
    nextFaultEnd = inf(1, nMachines);
    if cfg.faultEnable
        fIdx = cfg.faultMachineIdx;
        if fIdx >= 1 && fIdx <= nMachines && cfg.faultStart < simTime && cfg.faultDuration > 0
            nextFaultStart(fIdx) = cfg.faultStart;
        end
    end

    % --- Akumulatory statystyk (calowanie wazone czasem) ---
    areaQ1 = 0.0;
    areaQ2 = 0.0;
    maxQ1 = 0;
    maxQ2 = 0;
    busyTime = zeros(1, nMachines);
    faultTime = zeros(1, nMachines);
    blockedTime = zeros(1, nMachines);

    totalArrived = 0;
    totalPacked = 0;
    totalRejected = 0;

    % Prealokacja wektorow czasow oczekiwania i cyklu
    estEvents = max(256, ceil(lambda * simTime * 1.5));
    waitTimes1 = zeros(1, estEvents);
    w1Count = 0;
    waitTimes2 = zeros(1, estEvents);
    w2Count = 0;
    cycleTimes = zeros(1, estEvents);
    cCount = 0;

    % Prealokacja przebiegow czasowych (trace)
    recordTrace = true;
    if isfield(cfg, 'recordTrace')
        recordTrace = logical(cfg.recordTrace);
    end
    if recordTrace
        trCap = max(512, ceil(lambda * simTime * 4));
        trT = zeros(1, trCap);
        trQ1 = zeros(1, trCap);
        trQ2 = zeros(1, trCap);
        trM1 = zeros(1, trCap);
        trM2 = zeros(1, trCap);
        trArr = zeros(1, trCap);
        trPack = zeros(1, trCap);
        trRej = zeros(1, trCap);
        trN = 1;
        trT(1) = 0;
        if nMachines < 2
            trM2(1) = -1;
        end
    end

    % --- Glowna petla zdarzeniowa (DES) ---
    while true
        cand = [simTime, nextArrival, nextFinish, nextFaultStart, nextFaultEnd];
        tNext = min(cand);
        dt = tNext - t;

        if dt > 0
            areaQ1 = areaQ1 + numel(buf1Arr) * dt;
            areaQ2 = areaQ2 + numel(buf2Arr) * dt;
            for k = 1:nMachines
                if mState(k) == 1
                    busyTime(k) = busyTime(k) + dt;
                elseif mState(k) == 2
                    faultTime(k) = faultTime(k) + dt;
                elseif mState(k) == 3
                    blockedTime(k) = blockedTime(k) + dt;
                end
            end
        end

        t = tNext;
        if t >= simTime
            if recordTrace
                trN = trN + 1;
                if trN > trCap
                    [trT, trQ1, trQ2, trM1, trM2, trArr, trPack, trRej, trCap] = ...
                        grow_trace(trT, trQ1, trQ2, trM1, trM2, trArr, trPack, trRej, trCap);
                end
                trT(trN) = simTime;
                trQ1(trN) = numel(buf1Arr);
                trQ2(trN) = numel(buf2Arr);
                trM1(trN) = mState(1);
                if nMachines >= 2
                    trM2(trN) = mState(2);
                else
                    trM2(trN) = -1;
                end
                trArr(trN) = totalArrived;
                trPack(trN) = totalPacked;
                trRej(trN) = totalRejected;
            end
            break;
        end

        handled = false;

        % 1. Koniec awarii (FAULT_END)
        for k = 1:nMachines
            if t == nextFaultEnd(k)
                nextFaultEnd(k) = inf;
                if mHasIntProd(k)
                    mState(k) = 1;
                    nextFinish(k) = t + mRemTime(k);
                    mRemTime(k) = 0;
                    mHasIntProd(k) = false;
                elseif mBlockedWait(k)
                    mState(k) = 3;
                    % Sprobuj odblokowac M1
                    if strcmp(topo, '2M_2B') && k == 1
                        if mState(2) == 0 && isempty(buf2Arr)
                            mBlockedWait(1) = false;
                            [waitTimes2, w2Count] = push_val(waitTimes2, w2Count, 0.0);
                            mState(2) = 1;
                            mProdArr(2) = mProdArr(1);
                            nextFinish(2) = t + draw_service_time(2, topo, cfg, srvStream);
                            [buf1Arr, mState, mProdArr, nextFinish, waitTimes1, w1Count] = ...
                                take_from_buf1(1, t, buf1Arr, mState, mProdArr, nextFinish, ...
                                               waitTimes1, w1Count, topo, cfg, srvStream);
                        elseif numel(buf2Arr) < bufCap2
                            mBlockedWait(1) = false;
                            buf2Arr(end + 1) = mProdArr(1);
                            buf2Enter(end + 1) = t;
                            [buf1Arr, mState, mProdArr, nextFinish, waitTimes1, w1Count] = ...
                                take_from_buf1(1, t, buf1Arr, mState, mProdArr, nextFinish, ...
                                               waitTimes1, w1Count, topo, cfg, srvStream);
                        end
                    end
                else
                    if strcmp(topo, '2M_2B') && k == 2
                        if ~isempty(buf2Arr)
                            pArr = buf2Arr(1);
                            pEnt = buf2Enter(1);
                            buf2Arr(1) = [];
                            buf2Enter(1) = [];
                            [waitTimes2, w2Count] = push_val(waitTimes2, w2Count, t - pEnt);
                            mState(2) = 1;
                            mProdArr(2) = pArr;
                            nextFinish(2) = t + draw_service_time(2, topo, cfg, srvStream);
                            % Odblokowanie M1 jesli byla zablokowana
                            if mState(1) == 3 && mBlockedWait(1) && numel(buf2Arr) < bufCap2
                                mBlockedWait(1) = false;
                                buf2Arr(end + 1) = mProdArr(1);
                                buf2Enter(end + 1) = t;
                                [buf1Arr, mState, mProdArr, nextFinish, waitTimes1, w1Count] = ...
                                    take_from_buf1(1, t, buf1Arr, mState, mProdArr, nextFinish, ...
                                                   waitTimes1, w1Count, topo, cfg, srvStream);
                            end
                        else
                            mState(2) = 0;
                            if mState(1) == 3 && mBlockedWait(1)
                                mBlockedWait(1) = false;
                                [waitTimes2, w2Count] = push_val(waitTimes2, w2Count, 0.0);
                                mState(2) = 1;
                                mProdArr(2) = mProdArr(1);
                                nextFinish(2) = t + draw_service_time(2, topo, cfg, srvStream);
                                [buf1Arr, mState, mProdArr, nextFinish, waitTimes1, w1Count] = ...
                                    take_from_buf1(1, t, buf1Arr, mState, mProdArr, nextFinish, ...
                                                   waitTimes1, w1Count, topo, cfg, srvStream);
                            end
                        end
                    else
                        [buf1Arr, mState, mProdArr, nextFinish, waitTimes1, w1Count] = ...
                            take_from_buf1(k, t, buf1Arr, mState, mProdArr, nextFinish, ...
                                           waitTimes1, w1Count, topo, cfg, srvStream);
                    end
                end
                handled = true;
                break;
            end
        end

        % 2. Poczatek awarii (FAULT_START)
        if ~handled
            for k = 1:nMachines
                if t == nextFaultStart(k)
                    nextFaultStart(k) = inf;
                    if mState(k) == 1
                        mRemTime(k) = max(0.0, nextFinish(k) - t);
                        mHasIntProd(k) = true;
                        nextFinish(k) = inf;
                    end
                    mState(k) = 2;
                    nextFaultEnd(k) = t + cfg.faultDuration;
                    handled = true;
                    break;
                end
            end
        end

        % 3. Zakonczenie obslugi produktu (FINISH)
        if ~handled
            for k = 1:nMachines
                if t == nextFinish(k)
                    nextFinish(k) = inf;
                    if strcmp(topo, '1M_1B') || strcmp(topo, '2M_1B')
                        totalPacked = totalPacked + 1;
                        [cycleTimes, cCount] = push_val(cycleTimes, cCount, t - mProdArr(k));
                        [buf1Arr, mState, mProdArr, nextFinish, waitTimes1, w1Count] = ...
                            take_from_buf1(k, t, buf1Arr, mState, mProdArr, nextFinish, ...
                                           waitTimes1, w1Count, topo, cfg, srvStream);
                    else
                        % Topologia szeregowa '2M_2B'
                        if k == 1
                            if mState(2) == 0 && isempty(buf2Arr)
                                [waitTimes2, w2Count] = push_val(waitTimes2, w2Count, 0.0);
                                mState(2) = 1;
                                mProdArr(2) = mProdArr(1);
                                nextFinish(2) = t + draw_service_time(2, topo, cfg, srvStream);
                                [buf1Arr, mState, mProdArr, nextFinish, waitTimes1, w1Count] = ...
                                    take_from_buf1(1, t, buf1Arr, mState, mProdArr, nextFinish, ...
                                                   waitTimes1, w1Count, topo, cfg, srvStream);
                            elseif numel(buf2Arr) < bufCap2
                                buf2Arr(end + 1) = mProdArr(1);
                                buf2Enter(end + 1) = t;
                                [buf1Arr, mState, mProdArr, nextFinish, waitTimes1, w1Count] = ...
                                    take_from_buf1(1, t, buf1Arr, mState, mProdArr, nextFinish, ...
                                                   waitTimes1, w1Count, topo, cfg, srvStream);
                            else
                                mState(1) = 3;
                                mBlockedWait(1) = true;
                            end
                        else
                            totalPacked = totalPacked + 1;
                            [cycleTimes, cCount] = push_val(cycleTimes, cCount, t - mProdArr(2));
                            if ~isempty(buf2Arr)
                                pArr = buf2Arr(1);
                                pEnt = buf2Enter(1);
                                buf2Arr(1) = [];
                                buf2Enter(1) = [];
                                [waitTimes2, w2Count] = push_val(waitTimes2, w2Count, t - pEnt);
                                mState(2) = 1;
                                mProdArr(2) = pArr;
                                nextFinish(2) = t + draw_service_time(2, topo, cfg, srvStream);
                                if mState(1) == 3 && mBlockedWait(1) && numel(buf2Arr) < bufCap2
                                    mBlockedWait(1) = false;
                                    buf2Arr(end + 1) = mProdArr(1);
                                    buf2Enter(end + 1) = t;
                                    [buf1Arr, mState, mProdArr, nextFinish, waitTimes1, w1Count] = ...
                                        take_from_buf1(1, t, buf1Arr, mState, mProdArr, nextFinish, ...
                                                       waitTimes1, w1Count, topo, cfg, srvStream);
                                end
                            else
                                mState(2) = 0;
                                if mState(1) == 3 && mBlockedWait(1)
                                    mBlockedWait(1) = false;
                                    [waitTimes2, w2Count] = push_val(waitTimes2, w2Count, 0.0);
                                    mState(2) = 1;
                                    mProdArr(2) = mProdArr(1);
                                    nextFinish(2) = t + draw_service_time(2, topo, cfg, srvStream);
                                    [buf1Arr, mState, mProdArr, nextFinish, waitTimes1, w1Count] = ...
                                        take_from_buf1(1, t, buf1Arr, mState, mProdArr, nextFinish, ...
                                                       waitTimes1, w1Count, topo, cfg, srvStream);
                                end
                            end
                        end
                    end
                    handled = true;
                    break;
                end
            end
        end

        % 4. Naplyw nowego produktu (ARRIVAL)
        if ~handled && t == nextArrival
            totalArrived = totalArrived + 1;
            nextArrival = t - log(max(rand(arrStream, 1, 1), realmin)) / lambda;

            freeIdx = 0;
            if strcmp(topo, '1M_1B') || strcmp(topo, '2M_2B')
                if mState(1) == 0 && isempty(buf1Arr)
                    freeIdx = 1;
                end
            else
                % '2M_1B' - wybor wolnej maszyny o mniejszym dotychczasowym czasie pracy
                if isempty(buf1Arr)
                    freeList = find(mState == 0);
                    if ~isempty(freeList)
                        [~, pos] = min(busyTime(freeList));
                        freeIdx = freeList(pos);
                    end
                end
            end

            if freeIdx > 0
                [waitTimes1, w1Count] = push_val(waitTimes1, w1Count, 0.0);
                mState(freeIdx) = 1;
                mProdArr(freeIdx) = t;
                nextFinish(freeIdx) = t + draw_service_time(freeIdx, topo, cfg, srvStream);
            elseif numel(buf1Arr) < bufCap1
                buf1Arr(end + 1) = t;
            else
                totalRejected = totalRejected + 1;
            end
        end

        % Aktualizacja maksimow i rejestracja sladu
        curQ1 = numel(buf1Arr);
        curQ2 = numel(buf2Arr);
        if curQ1 > maxQ1
            maxQ1 = curQ1;
        end
        if curQ2 > maxQ2
            maxQ2 = curQ2;
        end

        if recordTrace
            trN = trN + 1;
            if trN > trCap
                [trT, trQ1, trQ2, trM1, trM2, trArr, trPack, trRej, trCap] = ...
                    grow_trace(trT, trQ1, trQ2, trM1, trM2, trArr, trPack, trRej, trCap);
            end
            trT(trN) = t;
            trQ1(trN) = curQ1;
            trQ2(trN) = curQ2;
            trM1(trN) = mState(1);
            if nMachines >= 2
                trM2(trN) = mState(2);
            else
                trM2(trN) = -1;
            end
            trArr(trN) = totalArrived;
            trPack(trN) = totalPacked;
            trRej(trN) = totalRejected;
        end
    end

    % --- Przyciecie tablic wynikowych ---
    waitTimes1 = waitTimes1(1:w1Count);
    waitTimes2 = waitTimes2(1:w2Count);
    cycleTimes = cycleTimes(1:cCount);

    % --- Kontrola spojnosci: bilans masy i tozsamosc Little'a ---
    inMachines = 0;
    for k = 1:nMachines
        if mState(k) == 1 || mState(k) == 3 || ...
           (mState(k) == 2 && (mHasIntProd(k) || mBlockedWait(k)))
            inMachines = inMachines + 1;
        end
    end
    inSystemEnd = numel(buf1Arr) + numel(buf2Arr) + inMachines;
    balanceOk = (totalArrived == (totalPacked + totalRejected + inSystemEnd));

    sumW1All = sum(waitTimes1) + sum(simTime - buf1Arr);
    littleErrorQ1 = abs(areaQ1 - sumW1All);

    % --- Budowa struktury wyjsciowej ---
    res = struct();
    res.cfg               = cfg;
    res.topology          = topo;
    res.nMachines         = nMachines;
    res.simTime           = simTime;
    res.totalArrived      = totalArrived;
    res.totalPacked       = totalPacked;
    res.totalRejected     = totalRejected;
    res.inSystemEnd       = inSystemEnd;
    res.throughputPerMin  = totalPacked / (simTime / 60.0);
    res.throughputPerHour = totalPacked / (simTime / 3600.0);
    res.rejectionRatePct  = 100.0 * totalRejected / max(totalArrived, 1);

    res.avgQueue1         = areaQ1 / simTime;
    res.maxQueue1         = maxQ1;
    res.finalQueue1       = numel(buf1Arr);
    res.avgBufferFillPct1 = 100.0 * res.avgQueue1 / max(bufCap1, 1);

    res.avgQueue2         = areaQ2 / simTime;
    res.maxQueue2         = maxQ2;
    res.finalQueue2       = numel(buf2Arr);
    if strcmp(topo, '2M_2B')
        res.avgBufferFillPct2 = 100.0 * res.avgQueue2 / max(bufCap2, 1);
    else
        res.avgBufferFillPct2 = 0.0;
    end

    res.utilizationPct    = 100.0 * busyTime / simTime;
    res.faultTimePct      = 100.0 * faultTime / simTime;
    res.blockedTimePct    = 100.0 * blockedTime / simTime;

    if ~isempty(waitTimes1)
        res.avgWaitTime1 = mean(waitTimes1);
        res.maxWaitTime1 = max(waitTimes1);
    else
        res.avgWaitTime1 = 0.0;
        res.maxWaitTime1 = 0.0;
    end

    if ~isempty(waitTimes2)
        res.avgWaitTime2 = mean(waitTimes2);
    else
        res.avgWaitTime2 = 0.0;
    end

    if ~isempty(cycleTimes)
        res.avgCycleTime = mean(cycleTimes);
        res.maxCycleTime = max(cycleTimes);
    else
        res.avgCycleTime = 0.0;
        res.maxCycleTime = 0.0;
    end

    res.waitTimes1        = waitTimes1;
    res.cycleTimes        = cycleTimes;
    res.balanceOk         = balanceOk;
    res.littleErrorQ1     = littleErrorQ1;

    if recordTrace
        res.trace = struct();
        res.trace.t          = trT(1:trN);
        res.trace.q1         = trQ1(1:trN);
        res.trace.q2         = trQ2(1:trN);
        res.trace.m1State    = trM1(1:trN);
        res.trace.m2State    = trM2(1:trN);
        res.trace.arrivedCum = trArr(1:trN);
        res.trace.packedCum  = trPack(1:trN);
        res.trace.rejectedCum = trRej(1:trN);
    else
        res.trace = struct();
    end
end

% =========================================================================
% Funkcje pomocnicze
% =========================================================================

function validate_config(cfg)
    validTopos = {'1M_1B', '2M_1B', '2M_2B'};
    if ~isfield(cfg, 'topology') || ~any(strcmp(cfg.topology, validTopos))
        error('simulate_packing_station:InvalidTopology', ...
              'Nieprawidlowa topologia. Dozwolone: ''1M_1B'', ''2M_1B'', ''2M_2B''.');
    end
    if cfg.simTime <= 0
        error('simulate_packing_station:InvalidSimTime', 'cfg.simTime musi byc > 0.');
    end
    if cfg.lambda <= 0
        error('simulate_packing_station:InvalidLambda', 'cfg.lambda musi byc > 0.');
    end
    if cfg.bufCap1 < 0 || cfg.bufCap2 < 0
        error('simulate_packing_station:InvalidBuffer', 'Pojemnosc bufora musi byc >= 0.');
    end
    if cfg.seed < 0
        error('simulate_packing_station:InvalidSeed', 'cfg.seed musi byc >= 0.');
    end
    if cfg.procMean1 <= 0 || cfg.procMean2 <= 0
        error('simulate_packing_station:InvalidProcTime', 'Sredni czas obslugi musi byc > 0.');
    end
end

function s = draw_service_time(machineIdx, topo, cfg, srvStream)
    if machineIdx == 1 || strcmp(topo, '2M_1B')
        s = sample_lognormal(cfg.procMean1, cfg.procStd1, srvStream);
    else
        s = sample_lognormal(cfg.procMean2, cfg.procStd2, srvStream);
    end
end

function [buf1Arr, mState, mProdArr, nextFinish, waitTimes1, w1Count] = ...
    take_from_buf1(k, t, buf1Arr, mState, mProdArr, nextFinish, ...
                   waitTimes1, w1Count, topo, cfg, srvStream)
    if ~isempty(buf1Arr)
        pArr = buf1Arr(1);
        buf1Arr(1) = [];
        [waitTimes1, w1Count] = push_val(waitTimes1, w1Count, t - pArr);
        mState(k) = 1;
        mProdArr(k) = pArr;
        nextFinish(k) = t + draw_service_time(k, topo, cfg, srvStream);
    else
        mState(k) = 0;
    end
end

function [arr, cnt] = push_val(arr, cnt, val)
    cnt = cnt + 1;
    if cnt > numel(arr)
        arr(end + max(256, numel(arr))) = 0;
    end
    arr(cnt) = val;
end

function [trT, trQ1, trQ2, trM1, trM2, trArr, trPack, trRej, newCap] = ...
    grow_trace(trT, trQ1, trQ2, trM1, trM2, trArr, trPack, trRej, oldCap)
    addN = max(512, oldCap);
    newCap = oldCap + addN;
    trT(newCap)    = 0;
    trQ1(newCap)   = 0;
    trQ2(newCap)   = 0;
    trM1(newCap)   = 0;
    trM2(newCap)   = 0;
    trArr(newCap)  = 0;
    trPack(newCap) = 0;
    trRej(newCap)  = 0;
end
