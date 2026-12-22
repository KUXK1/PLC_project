% RUN_ALL Glowny skrypt uruchomieniowy projektu G69 (Stanowisko pakowania).
%
% Dzialanie:
%   1. Dodaje sciezki projektu (src, scenarios, tests)
%   2. Uruchamia testy weryfikacyjne silnika DES
%   3. Uruchamia wszystkie 4 scenariusze (nominalny, graniczny, awaria, wieloziarnowy)
%   4. Zapisuje tabele CSV i wykresy PNG w folderze results/

clear; clc; close all;

rootDir = fileparts(mfilename('fullpath'));
addpath(fullfile(rootDir, 'src'));
addpath(fullfile(rootDir, 'scenarios'));
addpath(fullfile(rootDir, 'tests'));

% 1. Testy weryfikacyjne
ok = test_simulation_engine();
if ~ok
    error('run_all:TestsFailed', 'Testy weryfikacyjne nie przeszly pomyslnie.');
end

% 2. Scenariusze testowe i generacja wykresow + CSV
outDir = fullfile(rootDir, 'results');
[singleResults, multiSummaries] = run_scenarios(outDir, true);

fprintf('\n====================================================================\n');
fprintf('  ZAKONCZONO POMYSLNIE! Aby obejrzec animacje 2D stanowiska, wpisz:\n');
fprintf('  >> run_animation_demo\n');
fprintf('====================================================================\n');
