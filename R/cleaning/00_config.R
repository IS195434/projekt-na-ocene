# =============================================================================
# 00_config.R – KONFIGURACJA MODUŁU CZYSZCZENIA DANYCH (listings.csv)
# =============================================================================
#
# Właściciel:  Ihor (data wrangling / cleansing)
# Plik należy do modułu R/cleaning/. Zmiany w nim zgłaszaj właścicielowi,
# nie edytuj go samodzielnie.
#
# CO TO JEST?
#   Jedno miejsce ze wszystkimi ustawieniami czyszczenia: ścieżkami do plików
#   i progami decyzyjnymi. Pozostałe pliki modułu korzystają z obiektu
#   `cleaning_config`, dzięki czemu żadna ścieżka ani próg nie jest
#   "zaszyty" w kodzie w kilku miejscach.
#
# JAK TEGO UŻYWAĆ?
#   Ten plik wczytuje się automatycznie przez R/cleaning/run_cleaning.R.
#   Nie musisz go uruchamiać ręcznie. Aby pobrać czyste dane, użyj:
#     listings <- source(here::here("R", "cleaning", "run_cleaning.R"))$value
#
# ŚCIEŻKI
#   Wszystkie ścieżki są względne (here::here()), więc działają na każdym
#   komputerze, o ile projekt jest otwarty jako projekt RStudio (.Rproj).
#   Nie używamy setwd() ani ścieżek typu "C:/Users/...".
# =============================================================================

cleaning_config <- list(
  
  # ---------------------------------------------------------------------------
  # 1. PLIKI WEJŚCIOWE I WYJŚCIOWE
  # ---------------------------------------------------------------------------
  
  # Surowe dane (Inside Airbnb, Nowa Zelandia, ~52 tys. ofert, 18 kolumn).
  # Plik NIGDY nie jest modyfikowany przez kod; nie trafia na GitHuba.
  # Każda osoba w zespole wkleja go ręcznie do folderu data/raw/.
  raw_path = here::here("data", "raw", "listings.csv"),
  
  # Wynik czyszczenia: czysta tabela gotowa do analizy.
  # Format .rds (a nie .csv), bo zachowuje typy kolumn – szczególnie ważne
  # dla `id` i `host_id`, które muszą zostać tekstem (patrz 01_import.R).
  # Plik jest tworzony automatycznie; nie trafia na GitHuba.
  out_path = here::here("data", "processed", "listings_clean.rds"),
  
  # Raport zmian: dla każdego kroku czyszczenia liczba wierszy, kolumn
  # i braków (NA) przed i po, plus opis podjętej decyzji.
  # Zajrzyj tu, jeśli chcesz wiedzieć, co się stało z danymi.
  log_path = here::here("data", "processed", "cleaning_log.csv"),
  
  # ---------------------------------------------------------------------------
  # 2. PROGI DECYZYJNE (wpływają na wyniki analiz całego zespołu!)
  #    Zmiana wartości = zmiana flag w danych. Przed zmianą uzgodnij z zespołem
  #    i zapisz uzasadnienie w docs/cleaning_decisions.md.
  # ---------------------------------------------------------------------------
  
  # Cena powyżej tego kwantyla jest oznaczana jako odstająca
  # (kolumna `price_outlier` = TRUE). 0.99 = najdroższy 1% ofert (~2 000+).
  # UWAGA: wiersze NIE są usuwane – to analityk decyduje, czy je odfiltrować.
  # Dodatkowo powstaje kolumna `price_capped` z ceną przyciętą do tego progu.
  price_cap_quantile = 0.99,
  
  # Maksymalna wiarygodna wartość `minimum_nights` (minimalna liczba nocy).
  # Wartości powyżej (np. 639) są zamieniane na NA i oznaczane flagą
  # `min_nights_invalid` = TRUE. 365 = nie da się zarezerwować więcej niż rok.
  max_minimum_nights = 365,
  # Imputacja ceny lasem losowym (wybór metody: test w compare_imputation.R).
  # seed -> powtarzalne wyniki; ntree -> liczba drzew (więcej = wolniej).
  impute_seed  = 2026,
  impute_ntree = 100,
  # Ile ofert losuje każde drzewo lasu (jak w teście: 10 tys.).
  # Pełne dane (47 tys.) = ponad 8 min; 10 tys. = ok. 30 s, ta sama dokładność.
  impute_sampsize = 10000,
  
  # ---------------------------------------------------------------------------
  # 3. OCZEKIWANA STRUKTURA DANYCH WEJŚCIOWYCH
  #    Używana do kontroli przy imporcie: jeśli plik listings.csv będzie miał
  #    inne kolumny (np. nowa wersja danych), kod zatrzyma się z błędem
  #    zamiast po cichu przetworzyć coś innego.
  # ---------------------------------------------------------------------------
  
  # Dokładna lista i kolejność 18 kolumn w surowym pliku.
  expected_cols = c(
    "id",                             # ID oferty (tekst! liczby > 2^53)
    "name",                           # nazwa oferty
    "host_id",                        # ID gospodarza (tekst!)
    "host_name",                      # imię gospodarza
    "neighbourhood_group",            # region / dystrykt (67 wartości)
    "neighbourhood",                  # dzielnica / okręg (211 wartości)
    "latitude",                       # szerokość geograficzna
    "longitude",                      # długość geogr. (ujemna = Wyspy Chatham, OK)
    "room_type",                      # typ lokalu (4 kategorie, patrz niżej)
    "price",                          # cena za noc (NZD); ~11% braków
    "minimum_nights",                 # minimalna liczba nocy
    "number_of_reviews",              # liczba recenzji ogółem
    "last_review",                    # data ostatniej recenzji (NA = brak recenzji)
    "reviews_per_month",              # średnia liczba recenzji / miesiąc
    "calculated_host_listings_count", # ile ofert ma ten gospodarz
    "availability_365",               # dni dostępne w ciągu roku (0–365)
    "number_of_reviews_ltm",          # recenzje z ostatnich 12 miesięcy
    "license"                         # licencja – w 100% pusta, usuwana
  ),
  
  # Dozwolone typy lokali, w ustalonej kolejności (od najczęstszego).
  # Kolumna `room_type` staje się factorem z tymi poziomami – wykresy
  # i tabele zawsze pokażą kategorie w tej samej kolejności.
  # Wartość spoza listy = błąd walidacji.
  room_types = c(
    "Entire home/apt",  # cały dom / mieszkanie (~83%)
    "Private room",     # pokój prywatny (~17%)
    "Hotel room",       # pokój hotelowy (rzadkie)
    "Shared room"       # pokój współdzielony (rzadkie)
  )
)