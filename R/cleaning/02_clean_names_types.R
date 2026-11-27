# =============================================================================
# 02_clean_names_types.R – PORZĄDKOWANIE TEKSTÓW I TYPÓW KOLUMN
# =============================================================================
#
# Właściciel:  Ihor (data wrangling / cleansing)
#
# CO ROBI?
#   1. Usuwa kolumnę `license` (w 100% pusta) – ale TYLKO jeśli faktycznie
#      jest pusta. Gdy w nowej wersji danych pojawią się licencje, kod
#      zatrzyma się z błędem, zamiast po cichu wyrzucić informacje.
#   2. Czyści kolumny tekstowe:
#      - normalizacja Unicode (NFC): litery z makronem, np. "ā" w nazwach
#        maoryskich, zawsze zapisane tak samo (inaczej "Ōtaki" mógłby nie
#        równać się "Ōtaki" mimo identycznego wyglądu),
#      - usunięcie spacji na początku/końcu i zamiana wielu spacji na jedną.
#   3. Zamienia kolumny kategorii na factor (room_type, neighbourhood_group).
#
# CZEGO NIE ROBI?
#   Nie usuwa wierszy, nie zmienia liczb ani dat.
#
# WEJŚCIE:  tibble z import_listings() (18 kolumn)
# WYJŚCIE:  tibble z tymi samymi wierszami, 17 kolumn (bez `license`)
# =============================================================================

#' Uporządkuj teksty i typy kolumn
#'
#' @param df tibble z import_listings()
#' @param room_types wektor dozwolonych typów lokali w ustalonej kolejności
#'   (zwykle cleaning_config$room_types)
#' @return tibble bez kolumny license; teksty oczyszczone; room_type
#'   i neighbourhood_group jako factor
#' @examples
#' s2 <- clean_names_types(raw, cleaning_config$room_types)
clean_names_types <- function(df, room_types) {
  
  # --- 1. Kolumna license: usuwamy tylko, jeśli jest całkowicie pusta --------
  stopifnot(
    "Kolumna `license` zawiera wartości – sprawdź decyzję o jej usunięciu!" =
      all(is.na(df$license))
  )
  
  # --- 2. Kontrola: czy w danych nie ma nieznanych typów lokali -------------
  nieznane <- setdiff(unique(df$room_type), room_types)
  if (length(nieznane) > 0) {
    stop("Nieznane wartości room_type: ", paste(nieznane, collapse = ", "),
         " – dopisz je w 00_config.R (room_types) albo wyjaśnij.",
         call. = FALSE)
  }
  
  # --- 3. Czyszczenie tekstów i zmiana typów --------------------------------
  kolumny_tekstowe <- c("name", "host_name", "neighbourhood_group", "neighbourhood")
  
  wynik <- df %>%
    dplyr::select(-license) %>%
    dplyr::mutate(
      # NFC + usunięcie zbędnych spacji w kolumnach tekstowych
      dplyr::across(
        dplyr::all_of(kolumny_tekstowe),
        ~ stringr::str_squish(stringi::stri_trans_nfc(.x))
      ),
      # Kategorie jako factor (kolejność poziomów z 00_config.R)
      room_type           = factor(room_type, levels = room_types),
      neighbourhood_group = factor(neighbourhood_group)
    )
  
  # --- 4. Krótki raport w konsoli: ile wartości zmieniło czyszczenie --------
  for (kol in kolumny_tekstowe) {
    zmienione <- sum(as.character(wynik[[kol]]) != df[[kol]], na.rm = TRUE)
    message(sprintf("  %-20s zmienione wartości: %d", kol, zmienione))
  }
  message("Typy OK: room_type = ", nlevels(wynik$room_type), " poziomy, ",
          "neighbourhood_group = ", nlevels(wynik$neighbourhood_group), " poziomów.")
  
  wynik
}