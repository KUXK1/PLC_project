function passed = test_simulation_engine()
% TEST_SIMULATION_ENGINE Automatyczne testy weryfikacyjne silnika DES (G69).
%
% Sprawdza:
%   1. Determinizm (identyczne wyniki dla tego samego ziarna RNG)
%   2. Bilans masy (naplyw == spakowane + odrzucone + w systemie) dla 1M_1B, 2M_1B, 2M_2B
%   3. Respektowanie ograniczenia pojemnosci buforow B1 i B2
%   4. Dokladnosc calkowania kolejki (tozsamosc Little'a < 1e-6)
%   5. Poprawnosc programowego wymuszenia awarii (czas awarii == faultDuration)
%   6. Przewage przepustowosci ukladu 2M_1B nad przeciazonym 1M_1B

    fprintf('\n--- URUCHAMIANIE TESTOW JEDNOSTKOWYCH SILNIKA DES ---\n');
    nPass = 0;
    nTotal = 6;

    % Test 1: Determinizm
    cfg = default_config();
    cfg.seed = 777;
    r1 = simulate_packing_station(cfg);
    r2 = simulate_packing_station(cfg);
    assert(r1.totalPacked == r2.totalPacked && abs(r1.avgQueue1 - r2.avgQueue1) < 1e-12, ...
        'Test 1 nieudany: brak determinizmu dla tego samego ziarna.');
    fprintf('[PASS] Test 1: Determinizm (identyczne wyniki dla seed=777)\n');
    nPass = nPass + 1;

    % Test 2: Bilans masy we wszystkich 3 topologiach (z awaria i bez)
    topos = {'1M_1B', '2M_1B', '2M_2B'};
    for i = 1:numel(topos)
        c = default_config();
        c.topology = topos{i};
        c.lambda = 0.35;
        c.bufCap1 = 8;
        c.bufCap2 = 4;
        c.faultEnable = true;
        c.faultStart = 600;
        c.faultDuration = 200;
        c.seed = 50 + i;
        r = simulate_packing_station(c);
        assert(r.balanceOk, sprintf('Test 2 nieudany: zly bilans masy dla %s.', topos{i}));
        assert(r.maxQueue1 <= c.bufCap1, sprintf('Test 3 nieudany: przekroczono B1 w %s.', topos{i}));
        if strcmp(topos{i}, '2M_2B')
            assert(r.maxQueue2 <= c.bufCap2, 'Test 3 nieudany: przekroczono B2 w 2M_2B.');
        end
    end
    fprintf('[PASS] Test 2: Bilans masy (1M_1B, 2M_1B, 2M_2B z awaria)\n');
    nPass = nPass + 1;
    fprintf('[PASS] Test 3: Ograniczenia pojemnosci buforow B1 i B2\n');
    nPass = nPass + 1;

    % Test 4: Dokladnosc calkowania kolejki (tozsamosc Little'a)
    c4 = default_config();
    c4.lambda = 0.28;
    c4.seed = 123;
    r4 = simulate_packing_station(c4);
    assert(r4.littleErrorQ1 < 1e-6, ...
        sprintf('Test 4 nieudany: blad calkowania kolejki = %.2e', r4.littleErrorQ1));
    fprintf('[PASS] Test 4: Dokladnosc calki bufora B1 (blad = %.2e)\n', r4.littleErrorQ1);
    nPass = nPass + 1;

    % Test 5: Programowe wymuszenie awarii
    c5 = default_config();
    c5.faultEnable = true;
    c5.faultStart = 1000;
    c5.faultDuration = 360; % Dokladnie 10% z 3600 s
    r5 = simulate_packing_station(c5);
    assert(abs(r5.faultTimePct(1) - 10.0) < 1e-6, ...
        sprintf('Test 5 nieudany: oczekiwano 10%% awarii, otrzymano %.4f%%', r5.faultTimePct(1)));
    fprintf('[PASS] Test 5: Czas trwania awarii = %.2f%% (oczekiwano 10.00%%)\n', r5.faultTimePct(1));
    nPass = nPass + 1;

    % Test 6: Sens fizyczny (2M_1B >= 1M_1B przy przeciazeniu)
    c6a = default_config();
    c6a.topology = '1M_1B';
    c6a.lambda = 0.35;
    c6a.seed = 99;
    c6b = c6a;
    c6b.topology = '2M_1B';
    r6a = simulate_packing_station(c6a);
    r6b = simulate_packing_station(c6b);
    assert(r6b.throughputPerMin > r6a.throughputPerMin && r6b.totalRejected <= r6a.totalRejected, ...
        'Test 6 nieudany: 2M_1B powinno poprawic przepustowosc przy przeciazeniu.');
    fprintf('[PASS] Test 6: Poprawnosc fizyczna (Thr 2M=%.2f > Thr 1M=%.2f szt./min)\n', ...
        r6b.throughputPerMin, r6a.throughputPerMin);
    nPass = nPass + 1;

    passed = (nPass == nTotal);
    fprintf('--- WYNIK TESTOW: %d / %d ZALICZONYCH ---\n', nPass, nTotal);
end
