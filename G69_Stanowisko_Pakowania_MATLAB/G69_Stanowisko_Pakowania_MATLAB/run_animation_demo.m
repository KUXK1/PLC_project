% RUN_ANIMATION_DEMO Uruchamia interaktywna animacje 2D (HMI/SCADA) stanowiska pakowania.
%
% Zmien wartosc zmiennej demoChoice (1..5), aby obejrzec wybrany scenariusz:
%   1 - Praca nominalna (1M_1B)
%   2 - Przypadek graniczny - przeciazenie i odrzucenia (1M_1B)
%   3 - Awaria maszyny M1 w ukladzie 1-maszynowym (1M_1B)
%   4 - Awaria maszyny M1 w ukladzie 2-maszynowym rownoleglym (2M_1B)
%   5 - Linia dwuetapowa szeregowa z buforem miedzyoperacyjnym (2M_2B)

clear; clc; close all;

rootDir = fileparts(mfilename('fullpath'));
addpath(fullfile(rootDir, 'src'));

demoChoice = 3;   % <--- Wybierz scenariusz (1..5)
speedFactor = 60; % <--- Predkosc poczatkowa animacji (60x -> 1 min symulacji = 1 s)

cfg = default_config();
cfg.simTime = 1800; % 30 minut symulacji dla plynnego podgladu demo
cfg.seed = 42;

switch demoChoice
    case 1
        cfg.name = 'Demo1_Nominalna_1M_1B';
        cfg.topology = '1M_1B';
        cfg.lambda = 0.25;
        cfg.bufCap1 = 15;
        cfg.procMean1 = 3.5;
    case 2
        cfg.name = 'Demo2_Przeciazenie_1M_1B';
        cfg.topology = '1M_1B';
        cfg.lambda = 0.35;
        cfg.bufCap1 = 10;
        cfg.procMean1 = 3.5;
    case 3
        cfg.name = 'Demo3_Awaria_M1_1M_1B';
        cfg.topology = '1M_1B';
        cfg.lambda = 0.25;
        cfg.bufCap1 = 15;
        cfg.procMean1 = 3.5;
        cfg.faultEnable = true;
        cfg.faultStart = 600;
        cfg.faultDuration = 240;
    case 4
        cfg.name = 'Demo4_Awaria_M1_2M_1B';
        cfg.topology = '2M_1B';
        cfg.lambda = 0.25;
        cfg.bufCap1 = 15;
        cfg.procMean1 = 3.5;
        cfg.faultEnable = true;
        cfg.faultStart = 600;
        cfg.faultDuration = 240;
    case 5
        cfg.name = 'Demo5_Linia_Szeregowa_2M_2B';
        cfg.topology = '2M_2B';
        cfg.lambda = 0.28;
        cfg.bufCap1 = 12;
        cfg.bufCap2 = 5;
        cfg.procMean1 = 2.8;
        cfg.procMean2 = 3.4;
    otherwise
        error('demoChoice musi miec wartosc od 1 do 5.');
end

fprintf('Symulacja scenariusza: %s ...\n', cfg.name);
res = simulate_packing_station(cfg);
fprintf('Uruchamianie wizualizacji HMI/SCADA (predkosc %dx)...\n', speedFactor);
visualize_station_animation(res, speedFactor);
