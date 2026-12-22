# G69 – Symulacja przepustowości stanowiska pakowania (MATLAB DES)

Kompletny projekt realizujący **zadanie podstawowe oraz dodatkowe** tematu **G69** z katalogu miniprojektów przedmiotu *Narzędzia i oprogramowanie przemysłowych systemów sterowania*.

## Wymagania
- **MATLAB** (dowolna wersja od R2019b do R2026b+, bez żadnych płatnych toolboxów – projekt nie wymaga SimEvents ani Statistics Toolbox).
- **Sprzęt:** brak fizycznego PLC i brak lokalnego SoftPLC.

## Struktura projektu
```text
G69_Stanowisko_Pakowania_MATLAB/
├── README.md                          # Szybki start i opis struktury
├── run_all.m                          # Główny skrypt: testy + 4 scenariusze + wykresy + CSV
├── run_animation_demo.m               # Interaktywna wizualizacja 2D (HMI/SCADA)
├── docs/
│   └── Dokumentacja_G69.md            # Pełna dokumentacja (architektura, sygnały, testy)
├── src/
│   ├── default_config.m               # Domyślne parametry i definicje topologii
│   ├── sample_lognormal.m             # Własny generator rozkładu lognormalnego
│   ├── simulate_packing_station.m     # Silnik symulacji zdarzeniowej (DES)
│   ├── run_multiseed_experiment.m     # Eksperymenty wieloziarnowe (Monte Carlo + 95% CI)
│   ├── plot_simulation_results.m      # 4-panelowe wykresy przebiegów czasowych
│   ├── plot_multiseed_comparison.m    # Wykresy porównawcze z wąsami błędów 95% CI
│   ├── visualize_station_animation.m  # Animowany panel 2D stanowiska (Pauza, Prędkość)
│   └── export_results_csv.m           # Eksport wyników do plików CSV
├── scenarios/
│   └── run_scenarios.m                # Scenariusze 1–4 (nominalny, graniczny, awaria, MC)
├── tests/
│   └── test_simulation_engine.m       # 6 automatycznych testów weryfikacyjnych
└── results/                           # Folder docelowy na wygenerowane wykresy PNG i CSV
```

## Instrukcja uruchomienia (krok po kroku)
1. Rozpakuj archiwum i otwórz katalog `G69_Stanowisko_Pakowania_MATLAB` w programie MATLAB.
2. W oknie *Command Window* wpisz:
   ```matlab
   run_all
   ```
   Skrypt automatycznie wykona testy weryfikacyjne, uruchomi wszystkie 4 scenariusze, wypisze tabele wynikowe oraz zapisze wykresy PNG i tabele CSV w folderze `results/`.
3. Aby uruchomić **interaktywną animację 2D stanowiska pakowania**, wpisz:
   ```matlab
   run_animation_demo
   ```
   (W pliku `run_animation_demo.m` można zmienić `demoChoice = 1..5`, aby obejrzeć różne tryby pracy i awarie).
