# =============================================================================
# 04_outliers_flags.R – WARTOŚCI ODSTAJĄCE I NIEWIARYGODNE
# =============================================================================
#
# Właściciel:  Ihor (data wrangling / cleansing)
#
# CO ROBI?
#   1. Cena: oferty powyżej progu (kwantyl z 00_config.R, domyślnie 99%)
#      dostają flagę price_outlier = TRUE. Dodatkowo powstaje kolumna
#      price_capped – cena przycięta do progu (tzw. capping / winsoryzacja,
#      metoda z zajęć: dlookr::imputate_outlier(method = "capping")).
#      Oryginalna kolumna `price` NIE jest zmieniana.
#   2. minimum_nights: wartości > 365 (np. 639) są niewiarygodne –
#      zamieniamy je na NA i oznaczamy flagą min_nights_invalid.
#
# DLACZEGO NIE USUWAMY OUTLIERÓW?
#   Drogie oferty mogą być prawdziwe (luksusowe wille, pakiety z helikopterem).
#   Decyzja, czy je wykluczyć, zależy od pytania badawczego – podejmuje ją
#   analityk: filter(!price_outlier) albo użycie price_capped.
#
# WEJŚCIE:  tibble po 03_missing_duplicates.R (20 kolumn)
# WYJŚCIE:  te same wiersze + 3 kolumny (23 kolumny):
#           price_outlier, price_capped, min_nights_invalid
# =============================================================================

#' Oflaguj wartości odstające i niewiarygodne
#'
#' @param df tibble po handle_missing() i flag_duplicates()
#' @param cap_q kwantyl progu ceny (zwykle cleaning_config$price_cap_quantile)
#' @param max_min_nights maks. wiarygodne minimum_nights
#'   (zwykle cleaning_config$max_minimum_nights)
#' @return tibble z price_outlier, price_capped, min_nights_invalid
#' @examples
#' s4 <- flag_outliers(s3, 0.99, 365)
flag_outliers <- function(df, cap_q, max_min_nights) {
  
  # Próg ceny liczony tylko z ofert, które mają cenę
  price_cap <- stats::quantile(df$price, cap_q, na.rm = TRUE, names = FALSE)
  
  wynik <- df %>%
    dplyr::mutate(
      price_outlier      = !is.na(price) & price > price_cap,
      price_capped       = pmin(price, price_cap),   # NA zostaje NA
      min_nights_invalid = minimum_nights > max_min_nights,
      minimum_nights     = dplyr::if_else(min_nights_invalid,
                                          NA_integer_, minimum_nights)
    )
  
  message(sprintf("  Próg ceny (kwantyl %.0f%%): %.2f", 100 * cap_q, price_cap))
  message("  price_outlier = TRUE: ", sum(wynik$price_outlier), " ofert (nie usunięto)")
  message("  min_nights_invalid = TRUE: ", sum(wynik$min_nights_invalid),
          " (minimum_nights -> NA)")
  
  wynik
}
