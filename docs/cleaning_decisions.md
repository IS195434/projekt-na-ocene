# Decyzje czyszczenia danych – listings.csv

Właściciel: Ihor (data wrangling / cleansing)
Kod: `R/cleaning/` | Wejście dla zespołu: `listings <- source(here::here("R", "cleaning", "run_cleaning.R"))$value`

## Dane

- Źródło: Inside Airbnb, Nowa Zelandia, 52 655 ofert × 18 kolumn, UTF-8.
- Surowy plik `data/raw/listings.csv` nie jest modyfikowany i nie trafia na GitHuba.
- Wynik: `data/processed/listings_clean.rds` (52 655 × 25), raport zmian: `data/processed/cleaning_log.csv`.
- **Żaden wiersz nie jest usuwany.** Problemy oznaczamy flagami, filtruje analityk.

## Decyzje

| # | Problem | Skala | Decyzja | Uzasadnienie |
|---|---|---|---|---|
| 1 | `id`, `host_id` > 2^53 | 36 519 ID | import jako tekst, zapis do `.rds` | jako liczby R zaokrągla ostatnie cyfry, co psuje duplikaty i joiny |
| 2 | `license` pusta | 100% | usunięta | brak informacji; asercja zatrzyma kod, jeśli w nowych danych pojawią się wartości |
| 3 | zbędne spacje (m.in. twarda spacja w `neighbourhood`) | 363 dzielnice, ~1 600 nazw | `str_squish()` + normalizacja Unicode NFC | inaczej filtry i grupowania gubią wiersze |
| 4 | `room_type`, `neighbourhood_group` jako tekst | – | factor (stała kolejność `room_type`) | spójne tabele i wykresy |
| 5 | `reviews_per_month` = NA | 5 781 | NA → 0 | wszystkie te oferty mają 0 recenzji: to nie brak, tylko zero |
| 6 | `last_review` = NA | 5 781 | zostaje NA + flaga `has_reviews` | oferta bez recenzji nie ma daty recenzji |
| 7 | brak ceny | 5 638 (10,7%) | `price` bez zmian + flaga `price_missing` | cena to główna zmienna; braki głównie u nieaktywnych ofert (MNAR) |
| 8 | imputacja ceny | 5 638 | nowa kolumna `price_imputed` (las losowy) + flaga `price_is_imputed` | najlepsza metoda w teście na zamaskowanych danych (31,7% vs 36,5% dla mediany) |
| 9 | `availability_365` w modelu imputacji | 3 741 ofert bez ceny ma 0 | wykluczona z predyktorów | żadna oferta z ceną nie ma 0, więc model ekstrapolował i zawyżał ceny (mediana 412 → 375) |
| 10 | ceny skrajne | 471 (> 99. percentyl ≈ 2 021 NZD) | flaga `price_outlier` + `price_capped` | mogą być prawdziwe (luksusowe oferty); decyzja zależy od pytania badawczego |
| 11 | `minimum_nights` > 365 | 1 (639 nocy) | NA + flaga `min_nights_invalid` | wartość niewiarygodna |
| 12 | oferty identyczne poza `id` | 5 | flaga `possible_duplicate` | ten sam gospodarz z kilkoma identycznymi lokalami |
| 13 | `longitude` < 0 | 6 | bez zmian | Wyspy Chatham (za antypołudnikiem), dane poprawne; uwaga przy mapach |

## Zasady dla zespołu

- Wnioski o cenach: `filter(!price_missing)` na kolumnie `price`.
- `price_imputed` tylko tam, gdzie brak wartości przeszkadza (np. wykresy całego zbioru).
- Ceny skrajne: `filter(!price_outlier)` albo `price_capped`, zależnie od pytania.
- Nie modyfikujemy obiektu `listings`. Tworzymy własne obiekty z prefiksem imienia.
- Zmiana progów (`R/cleaning/00_config.R`) wymaga uzgodnienia z zespołem i wpisu w tym pliku.

## Reprodukowalność

- Ścieżki względne przez `here::here()`.
- Losowość (las losowy, test imputacji) z `set.seed(2026)`.
- Walidacja końcowa: 17 reguł (`06_validate.R`); przy złamaniu reguły kod się zatrzymuje.
- Cache: pełne przeliczenie tylko po zmianie danych lub kodu modułu; wymuszenie: `options(cleaning_force = TRUE)`.