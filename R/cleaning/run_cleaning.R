# =============================================================================
# run_cleaning.R – PLIK-WEJŚCIE MODUŁU CZYSZCZENIA (JEDNA LINIA DLA ZESPOŁU)
# =============================================================================
#
# Właściciel:  Ihor (data wrangling / cleansing)
#
# JAK UŻYWAĆ (w swoim skrypcie lub pliku .Rmd):
#   listings <- source(here::here("R", "cleaning", "run_cleaning.R"))$value
#
# CO ROBI?
#   1. Ładuje dplyr i funkcje z plików 00–06 w ukrytym środowisku
#      (nie zaśmieca Twojego Environment, nie nadpisze Twoich obiektów).
#   2. CACHE: jeśli data/processed/listings_clean.rds jest nowszy niż surowe
#      dane i wszystkie pliki modułu – wczytuje go (ok. 1 s).
#      W przeciwnym razie uruchamia cały potok (ok. 30 s) i zapisuje wynik.
#   3. Zapisuje raport zmian: data/processed/cleaning_log.csv.
#
# WYMUSZENIE PEŁNEGO PRZELICZENIA:
#   options(cleaning_force = TRUE)   # przed source(...)
#   (albo usuń plik data/processed/listings_clean.rds)
#
# CO DOSTAJESZ? Tibble 52 655 × 25. Najważniejsze kolumny dodane przez moduł:
#   price_missing, price_imputed, price_is_imputed – cena (patrz 05_impute_price.R)
#   price_outlier, price_capped                    – ceny skrajne (04_outliers_flags.R)
#   has_reviews, possible_duplicate, min_nights_invalid – flagi jakości
# ZASADA: wnioski o cenach licz na `price` (filter(!price_missing)).
# =============================================================================

local({
  library(dplyr)
  
  # --- 1. Wczytanie funkcji modułu (w tym ukrytym środowisku) ----------------
  pliki   <- c("00_config.R", "01_import.R", "02_clean_names_types.R",
               "03_missing_duplicates.R", "04_outliers_flags.R",
               "05_impute_price.R", "06_validate.R")
  sciezki <- here::here("R", "cleaning", pliki)
  for (p in sciezki) source(p, local = TRUE, encoding = "UTF-8")
  
  cfg <- cleaning_config
  
  # --- 2. Czy cache jest aktualny? -------------------------------------------
  zrodla <- c(cfg$raw_path, sciezki,
              here::here("R", "cleaning", "run_cleaning.R"))
  cache_aktualny <- file.exists(cfg$out_path) &&
    all(file.mtime(cfg$out_path) > file.mtime(zrodla)) &&
    !isTRUE(getOption("cleaning_force"))
  
  if (cache_aktualny) {
    # --- 3a. Szybka ścieżka: gotowy plik -----------------------------------
    message("Czyste dane z cache (", basename(cfg$out_path), ", zapisane ",
            format(file.mtime(cfg$out_path), "%Y-%m-%d %H:%M"), ").")
    wynik <- readRDS(cfg$out_path)
    
  } else {
    # --- 3b. Pełne czyszczenie + raport zmian ------------------------------
    message("Uruchamiam pełne czyszczenie danych (ok. 30 s)...")
    
    # Jeden wiersz raportu: wymiary i liczba braków przed/po kroku
    krok <- function(log, nazwa, przed, po, opis) {
      dplyr::bind_rows(log, tibble::tibble(
        krok          = nazwa,
        wiersze_przed = nrow(przed), wiersze_po = nrow(po),
        kolumny_przed = ncol(przed), kolumny_po = ncol(po),
        na_przed      = sum(is.na(przed)), na_po = sum(is.na(po)),
        opis          = opis
      ))
    }
    log <- tibble::tibble()
    
    raw <- import_listings(cfg$raw_path, cfg$expected_cols)
    
    s2 <- clean_names_types(raw, cfg$room_types)
    log <- krok(log, "02_teksty_typy", raw, s2,
                "trim+NFC tekstów; factor room_type i neighbourhood_group; usunięta license (100% NA)")
    
    s3 <- handle_missing(s2)
    log <- krok(log, "03_braki", s2, s3,
                "reviews_per_month NA->0 przy 0 recenzji; flagi has_reviews, price_missing")
    
    s3d <- flag_duplicates(s3)
    log <- krok(log, "03_duplikaty", s3, s3d,
                paste("possible_duplicate:", sum(s3d$possible_duplicate), "(nie usunięto)"))
    
    s4 <- flag_outliers(s3d, cfg$price_cap_quantile, cfg$max_minimum_nights)
    log <- krok(log, "04_outliery", s3d, s4,
                paste("price_outlier:", sum(s4$price_outlier),
                      "| min_nights_invalid:", sum(s4$min_nights_invalid, na.rm = TRUE)))
    
    s5 <- impute_price(s4, cfg$impute_seed, cfg$impute_ntree, cfg$impute_sampsize)
    log <- krok(log, "05_imputacja", s4, s5,
                paste("price_imputed (las losowy):", sum(s5$price_is_imputed),
                      "ofert; price bez zmian"))
    
    wynik <- validate_listings(s5)
    
    # Zapis wyniku i raportu (folder data/processed/ jest poza Gitem)
    dir.create(dirname(cfg$out_path), recursive = TRUE, showWarnings = FALSE)
    saveRDS(wynik, cfg$out_path)
    readr::write_csv(log, cfg$log_path)
    message("Zapisano: ", cfg$out_path)
    print(log)
  }
  
  wynik   # ostatnia wartość = to, co zwraca source(...)$value
})