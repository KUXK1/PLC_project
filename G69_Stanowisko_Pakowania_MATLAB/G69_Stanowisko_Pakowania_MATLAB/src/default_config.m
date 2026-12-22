function cfg = default_config()
% DEFAULT_CONFIG Zwraca domyslna konfiguracje stanowiska pakowania (G69).
%
% Obslugiwane topologie (cfg.topology):
%   '1M_1B' - 1 bufor wejsciowy, 1 maszyna pakujaca (zadanie podstawowe)
%   '2M_1B' - 1 wspolny bufor wejsciowy, 2 maszyny rownolegle (zad. dod.)
%   '2M_2B' - 2 bufory i 2 maszyny szeregowo: pakowanie -> etykietowanie (zad. dod.)

    cfg = struct();
    cfg.name            = 'Konfiguracja_Bazowa';
    cfg.topology        = '1M_1B';   % '1M_1B' | '2M_1B' | '2M_2B'
    cfg.simTime         = 3600;      % Horyzont symulacji [s] (1 godzina)
    cfg.lambda          = 0.25;      % Intensywnosc naplywu [szt./s] (15 szt./min)
    cfg.bufCap1         = 15;        % Pojemnosc bufora 1 [szt.]
    cfg.bufCap2         = 8;         % Pojemnosc bufora 2 [szt.] (dla '2M_2B')
    cfg.procMean1       = 3.5;       % Sredni czas obslugi maszyny 1 [s]
    cfg.procStd1        = 0.7;       % Odchylenie std czasu obslugi M1 [s]
    cfg.procMean2       = 3.2;       % Sredni czas obslugi maszyny 2 [s]
    cfg.procStd2        = 0.5;       % Odchylenie std czasu obslugi M2 [s]

    % Programowe wymuszenie awarii / zaklocenia
    cfg.faultEnable     = false;     % Czy aktywowac awarie
    cfg.faultStart      = 1200;      % Chwila wystapienia awarii [s]
    cfg.faultDuration   = 300;       % Czas trwania awarii [s]
    cfg.faultMachineIdx = 1;         % Numer maszyny ulegajacej awarii (1 lub 2)

    % Powtarzalnosc eksperymentow
    cfg.seed            = 42;        % Ziarno generatora liczb losowych
    cfg.recordTrace     = true;      % Czy zapisywac przebiegi czasowe
end
