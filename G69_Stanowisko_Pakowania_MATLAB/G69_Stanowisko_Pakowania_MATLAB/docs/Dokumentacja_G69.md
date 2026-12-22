# Dokumentacja projektu G69: Symulacja przepustowości stanowiska pakowania

## 1. Zakres realizacji
Projekt realizuje w pełni wymagania katalogu miniprojektów (temat **G69**):
- **Zadanie podstawowe:** symulacja dyskretna zdarzeniowa (DES) napływu produktów, bufora o skończonej pojemności oraz jednej maszyny pakującej o losowym czasie obsługi; wyznaczenie przepustowości, zapełnienia bufora i liczby oczekujących produktów dla dwóch konfiguracji.
- **Zadanie dodatkowe:** rozszerzenie architektury o **drugą maszynę równoległą (`2M_1B`)** oraz **drugi bufor z drugą maszyną w układzie szeregowym (`2M_2B`)**, a także moduł powtarzalnych eksperymentów wieloziarnowych (20 ziaren RNG) z porównaniem statystyk (średnia, odchylenie standardowe, 95% przedział ufności).
- **Wymogi ogólne przedmiotu:** opis architektury i sygnałów, instrukcja uruchomienia, programowe wymuszanie awarii, weryfikacja w 4 scenariuszach testowych (praca nominalna, przypadek graniczny, awaria, analiza statystyczna) oraz automatyczne testy jednostkowe.

---

## 2. Architektura systemu

Silnik symulacji (`src/simulate_packing_station.m`) pracuje w paradygmacie **Discrete-Event Simulation (DES)** – czas skacze dokładnie między kolejnymi zdarzeniami (`ARRIVAL`, `FINISH`, `FAULT_START`, `FAULT_END`), co eliminuje błędy dyskretyzacji stałokrokowej i zapewnia dokładne całkowanie wielkości kolejkowych ważone czasem.

```text
                       [Wariant 1M_1B – podstawowy]
  Napływ (Poisson) ──► [ Bufor B1 (FIFO, K1) ] ──► [ Maszyna M1 ] ──► Spakowane
        │ (gdy B1 pełny)
        └──► Odrzucone

                     [Wariant 2M_1B – dwie maszyny równoległe]
                                                 ┌──► [ Maszyna M1 ] ──┐
  Napływ (Poisson) ──► [ Bufor B1 (FIFO, K1) ] ──┤                     ├──► Spakowane
                                                 └──► [ Maszyna M2 ] ──┘

                   [Wariant 2M_2B – linia szeregowa, 2 bufory]
  Napływ ──► [ B1 (K1) ] ──► [ M1: Pakowanie ] ──► [ B2 (K2) ] ──► [ M2: Etykiet. ] ──► Spakowane
                                 (blokada M1 gdy B2 pełny)
```

### Moduły oprogramowania
1. **Warstwa modelu (`src/default_config.m`, `src/sample_lognormal.m`, `src/simulate_packing_station.m`):**
   - Dwa niezależne strumienie liczb losowych `RandStream('mt19937ar')` (technika *Common Random Numbers* – CRN): napływ produktów jest identyczny przy porównywaniu konfiguracji dla tego samego ziarna.
   - Rozkład czasów między przybyciami: wykładniczy $	ext{Exp}(\lambda)$ (proces Poissona).
   - Rozkład czasu obsługi: lognormalny (zawsze dodatni, realistyczna prawostronna skośność).
   - Stany maszyny: `0 = IDLE`, `1 = BUSY`, `2 = FAULT`, `3 = BLOCKED`.
   - Kontrola integralności: sprawdzanie bilansu masy oraz tożsamości całkowej prawa Little'a.
2. **Warstwa eksperymentów i testów (`src/run_multiseed_experiment.m`, `scenarios/run_scenarios.m`, `tests/test_simulation_engine.m`):**
   - Automatyzacja serii wieloziarnowych i wyznaczanie 95% przedziałów ufności (rozkład $t$-Studenta).
   - 6 testów jednostkowych weryfikujących determinizm, bilans, pojemności buforów, dokładność całkowania oraz obsługę awarii.
3. **Warstwa wizualizacji i raportowania (`src/plot_simulation_results.m`, `src/plot_multiseed_comparison.m`, `src/visualize_station_animation.m`, `src/export_results_csv.m`):**
   - 4-panelowe wykresy przebiegów czasowych.
   - Wykresy słupkowe z wąsami błędów 95% CI.
   - Interaktywna animacja 2D stanowiska (panel HMI/SCADA z pauzą, suwakiem prędkości i trendem na żywo).
   - Eksport raportów CSV.

---

## 3. Tabela sygnałów i parametrów

### Parametry wejściowe (struktura `cfg`)
| Nazwa sygnału | Typ | Jednostka | Opis |
| :--- | :--- | :--- | :--- |
| `topology` | `char` | – | Architektura stanowiska: `'1M_1B'`, `'2M_1B'` lub `'2M_2B'` |
| `simTime` | `double` | s | Horyzont symulacji (domyślnie `3600` s = 1 h) |
| `lambda` | `double` | szt./s | Intensywność napływu produktów (np. `0.25` = 15 szt./min) |
| `bufCap1`, `bufCap2` | `double` | szt. | Skończone pojemności buforów wejściowego i międzyoperacyjnego |
| `procMean1`, `procStd1` | `double` | s | Średnia i odchylenie std. losowego czasu obsługi M1 |
| `procMean2`, `procStd2` | `double` | s | Średnia i odchylenie std. losowego czasu obsługi M2 (dla `2M_2B`) |
| `faultEnable` | `logical` | – | Włączenie programowego wymuszenia awarii |
| `faultStart`, `faultDuration` | `double` | s | Chwila rozpoczęcia i czas trwania awarii |
| `faultMachineIdx` | `double` | – | Indeks maszyny ulegającej awarii (`1` lub `2`) |
| `seed` | `double` | – | Ziarno generatora RNG zapewniające powtarzalność |

### Sygnały wyjściowe i przebiegi (struktura `res` i `res.trace`)
| Nazwa sygnału | Jednostka | Opis |
| :--- | :--- | :--- |
| `throughputPerMin` | szt./min | Przepustowość efektywna stanowiska |
| `totalArrived`, `totalPacked`, `totalRejected` | szt. | Bilans produktów napływających, spakowanych i odrzuconych |
| `rejectionRatePct` | % | Procent produktów odrzuconych wskutek przepełnienia bufora B1 |
| `avgQueue1`, `maxQueue1`, `avgBufferFillPct1` | szt. / % | Średnie (ważone czasem) i maksymalne zapełnienie bufora B1 |
| `avgWaitTime1`, `avgCycleTime` | s | Średni czas oczekiwania w B1 i całkowity czas pobytu w systemie |
| `utilizationPct` | % | Stopień wykorzystania każdej z maszyn |
| `trace.t`, `trace.q1`, `trace.q2` | s / szt. | Przebiegi czasowe liczby produktów oczekujących w buforach |
| `trace.m1State`, `trace.m2State` | `0..3` | Przebiegi stanów pracy maszyn (`IDLE`, `BUSY`, `FAULT`, `BLOCKED`) |
| `balanceOk`, `littleErrorQ1` | bool / s | Flaga bilansu masy i błąd tożsamości całkowej prawa Little'a |

---

## 4. Scenariusze testowe i analiza wyników

### Scenariusz 1: Praca nominalna (porównanie 2 konfiguracji – zadanie podstawowe)
- **Konfiguracja 1A (bazowa):** `1M_1B`, $\lambda = 0.25	ext{ szt./s}$ (15 szt./min), bufor $K_1 = 15$, maszyna $T_1 = 3.5 \pm 0.7	ext{ s}$ ($ho = 0.875$).
- **Konfiguracja 1B (ulepszona):** `1M_1B`, $\lambda = 0.25	ext{ szt./s}$, bufor $K_1 = 25$, szybsza maszyna $T_1 = 2.8 \pm 0.5	ext{ s}$ ($ho = 0.700$).
- **Obserwacje:** Obie konfiguracje osiągają pełną przepustowość napływu (~15.3–15.4 szt./min) bez odrzuceń (`0%`), lecz Konfiguracja 1B redukuje średnie zapełnienie bufora blisko 3-krotnie (z ok. 2.8 szt. do < 1.0 szt.) i utrzymuje bezpieczny zapas wykorzystania maszyny (~72% wobec ~89%).

### Scenariusz 2: Przypadek graniczny (przeciążenie $ho > 1$)
- **Parametry:** `1M_1B`, $\lambda = 0.35	ext{ szt./s}$ (21 szt./min), mały bufor $K_1 = 10$, maszyna $T_1 = 3.5 \pm 0.7	ext{ s}$ ($ho = 1.225 > 1$).
- **Obserwacje:** Przepustowość nasyca się na teoretycznej granicy wydajności maszyny ($60 / 3.5 pprox 17.1	ext{ szt./min}$), wykorzystanie sięga ~99.6%, bufor ulega nasyceniu (średnio ~7.8/10 szt., max 10), a ok. 23–24% produktów zostaje odrzuconych.

### Scenariusz 3: Zakłócenie / awaria maszyny M1 (wymuszenie programowe)
- **Parametry:** praca nominalna ($\lambda = 0.25	ext{ szt./s}$, $K_1 = 15$), programowa awaria M1 w $t \in [1200, 1500]	ext{ s}$ (5 min przestoju). Porównanie `1M_1B` z układem redundantnym `2M_1B`.
- **Obserwacje:**
  - W układzie `1M_1B` awaria zatrzymuje linię – bufor szybko się przepełnia (15/15 szt.), powodując odrzucenie ok. 8–9% produktów i spadek przepustowości do ~14.3 szt./min.
  - W układzie `2M_1B` sprawna maszyna M2 przejmuje strumień podczas awarii M1 – odrzucenia spadają do **0%**, a kolejka nie przekracza 5–6 szt.

### Scenariusz 4: Eksperyment wieloziarnowy (20 ziaren RNG, $\lambda = 0.32	ext{ szt./s}$)
- **Porównywane architektury:** `1M_1B` (1 bufor, 1 maszyna), `2M_1B` (1 bufor, 2 maszyny równoległe), `2M_2B` (2 bufory, 2 maszyny szeregowo: pakowanie + etykietowanie).
- **Wnioski statystyczne:**
  - Dołożenie drugiej maszyny równoległej (`2M_1B`) całkowicie eliminuje wąskie gardło: przepustowość wzrasta z ~17.0 do ~19.2 szt./min (100% napływu), odrzucenia spadają z ~10.6% do **0.0%**, a średni czas cyklu skraca się blisko 10-krotnie (z ~41 s do ~4.4 s) przy bardzo wąskim 95% przedziale ufności.
  - Układ szeregowy `2M_2B` (z drugim buforem $K_2=6$ i etapem etykietowania $T_2=3.0	ext{ s}$) pozwala analizować propagację wahań między etapami i występowanie stanu blokowania `BLOCKED`, zachowując przepustowość ograniczoną przez wolniejszą stację (M1).

---

## 5. Koncepcja wizualizacji
Zastosowano trójwarstwową wizualizację w czystym MATLAB-ie:
1. **Wykresy inżynierskie (`plot_simulation_results.m`):** przebiegi schodkowe (`stairs`) kolejki i stanów maszyn, bilans skumulowany oraz histogram czasu oczekiwania.
2. **Animowany panel HMI/SCADA 2D (`visualize_station_animation.m`):** dynamiczny schemat technologiczny z kolorowymi wskaźnikami zapełnienia bufora (zielony < 60%, żółty 60–85%, czerwony > 85%), sygnalizacją stanów maszyn (`IDLE`/`BUSY`/`FAULT`/`BLOCKED`), paskiem alarmów, trendem w czasie rzeczywistym oraz kontrolkami Pauza/Prędkość.
3. **Wykresy statystyczne Monte Carlo (`plot_multiseed_comparison.m`):** słupki średnich z wąsami 95% przedziału ufności dla obiektywnego porównania konfiguracji.

---

## 6. Instrukcja uruchomienia
1. Uruchom MATLAB i ustaw katalog roboczy na `G69_Stanowisko_Pakowania_MATLAB`.
2. Wykonaj pełny pakiet (testy + 4 scenariusze + wykresy + eksport CSV):
   ```matlab
   run_all
   ```
3. Uruchom interaktywną animację 2D wybranego scenariusza:
   ```matlab
   run_animation_demo
   ```
