# =============================================================================
# 01_import.R – IMPORT SUROWYCH DANYCH (listings.csv)
# =============================================================================
#
# Właściciel:  Ihor (data wrangling / cleansing)
#
# CO ROBI?
#   Wczytuje surowy plik listings.csv z JAWNIE określonymi typami kolumn
#   i sprawdza, czy plik ma oczekiwaną strukturę. Niczego nie czyści –
#   to robią kolejne kroki (02_, 03_, ...).
#
# DLACZEGO JAWNE TYPY?
#   Kolumny `id` i `host_id` zawierają liczby większe niż 2^53
#   (np. 1374311116821805265). Gdyby R wczytał je jako liczby, po cichu
#   zaokrągliłby ostatnie cyfry: różne oferty dostałyby to samo ID,
#   a łączenie tabel (join) dawałoby błędne wyniki. Dlatego ID = tekst.
#
# WEJŚCIE:  ścieżka do listings.csv + wektor oczekiwanych nazw kolumn
# WYJŚCIE:  tibble 52 655 × 18 (dla obecnej wersji danych)
# =============================================================================

#' Wczytaj surowe listings.csv z jawnymi typami kolumn
#'
#' @param path ścieżka do pliku CSV (zwykle cleaning_config$raw_path)
#' @param expected_cols wektor oczekiwanych nazw kolumn
#'   (zwykle cleaning_config$expected_cols)
#' @return tibble z surowymi danymi; id i host_id jako character
#' @examples
#' raw <- import_listings(cleaning_config$raw_path, cleaning_config$expected_cols)
import_listings <- function(path, expected_cols) {
  
  # 1. Czy plik w ogóle istnieje? (najczęstszy błąd: brak pliku w data/raw/)
  stopifnot("Brak pliku listings.csv w data/raw/" = file.exists(path))
  
  # 2. Wczytanie z jawnymi typami
  #    "c" = tekst, "d" = liczba z przecinkiem, "i" = liczba całkowita
  raw <- readr::read_csv(
    path,
    col_types = readr::cols(
      id                             = "c",  # tekst! (patrz nagłówek)
      name                           = "c",
      host_id                        = "c",  # tekst! (patrz nagłówek)
      host_name                      = "c",
      neighbourhood_group            = "c",
      neighbourhood                  = "c",
      latitude                       = "d",
      longitude                      = "d",
      room_type                      = "c",
      price                          = "d",
      minimum_nights                 = "i",
      number_of_reviews              = "i",
      last_review                    = readr::col_date("%Y-%m-%d"),
      reviews_per_month              = "d",
      calculated_host_listings_count = "i",
      availability_365               = "i",
      number_of_reviews_ltm          = "i",
      license                        = "c"
    ),
    locale = readr::locale(encoding = "UTF-8"),  # maoryskie znaki, emoji itd.
    na     = c("", "NA")                          # co traktujemy jako brak
  )
  
  # 3. Kontrole jakości importu – zatrzymaj, jeśli coś jest nie tak
  stopifnot(
    "Kolumny w pliku różnią się od oczekiwanych (00_config.R)" =
      identical(names(raw), expected_cols),
    "Błędy parsowania – sprawdź readr::problems(raw)" =
      nrow(readr::problems(raw)) == 0
  )
  
  # 4. Krótki raport w konsoli
  message("Import OK: ", nrow(raw), " wierszy, ", ncol(raw), " kolumn.")
  
  raw
}