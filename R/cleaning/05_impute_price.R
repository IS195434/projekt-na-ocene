# =============================================================================
# 05_impute_price.R – IMPUTACJA BRAKUJĄCYCH CEN (LAS LOSOWY)
# =============================================================================
#
# Właściciel:  Ihor (data wrangling / cleansing)
#
# CO ROBI?
#   Tworzy NOWĄ kolumnę price_imputed:
#     - oferty z ceną: price_imputed = price (bez zmian),
#     - oferty bez ceny (~10,7%): cena przewidziana lasem losowym
#       (simputation::impute_rf) na podstawie typu lokalu, lokalizacji,
#       dostępności i recenzji.
#   Flaga price_is_imputed = TRUE oznacza uzupełnioną cenę.
#   Oryginalna kolumna `price` NIE jest zmieniana (zostaje z NA).
#
# DLACZEGO LAS LOSOWY?
#   Test na zamaskowanych danych (compare_imputation.R, seed 2026, próba 10 tys.):
#     las losowy 31,7% | rpart 35,4% | lm 36,2% | mediana grup 36,5% | kNN 45%
#   (mediana względnego błędu – im mniej, tym lepiej).
#
# OSTRZEŻENIE DLA ANALITYKÓW
#   Braki ceny to w dużej mierze nieaktywne oferty (availability_365 = 0).
#   Uzupełniona cena to "cena, jaką oferta prawdopodobnie by miała",
#   a nie prawdziwa cena. Wnioski o cenach licz na `price`;
#   `price_imputed` używaj tam, gdzie brak wartości przeszkadza.
#
# SZCZEGÓŁY TECHNICZNE
#   - Model działa na log(ceny) – ceny są skośne, log ogranicza wpływ outlierów.
#   - Bez neighbourhood_group: randomForest nie przyjmuje factorów > 53 poziomów
#     (lokalizację opisują latitude/longitude).
#   - simputation wymaga data.frame (z tibble zgłasza błędy).
#   - Awaryjnie: jeśli las nie uzupełni wartości -> mediana dla typu lokalu.
#   - BEZ availability_365: żadna oferta z ceną nie ma availability_365 = 0,
#     a 3 741 ofert bez ceny – tak. Model ekstrapolowałby poza dane
#     treningowe i zawyżał ceny (mediana 412 zamiast ~368). Dokładność
#     w teście prawie bez zmian (28,6% -> 28,9%).
#   - sampsize = 10 000: każde drzewo uczy się na losowych 10 tys. ofert
#     (jak w teście). Na pełnych danych imputacja trwała 507 s.
#
# WEJŚCIE:  tibble po 04_outliers_flags.R (23 kolumny)
# WYJŚCIE:  te same wiersze + 2 kolumny (25): price_imputed, price_is_imputed
# =============================================================================

#' Uzupełnij brakujące ceny lasem losowym (w nowej kolumnie)
#'
#' @param df tibble po flag_outliers()
#' @param seed ziarno losowania (zwykle cleaning_config$impute_seed)
#' @param ntree liczba drzew (zwykle cleaning_config$impute_ntree)
#' @param sampsize liczba ofert losowanych do każdego drzewa
#'   (zwykle cleaning_config$impute_sampsize)
#' @return tibble z price_imputed i price_is_imputed; `price` bez zmian
#' @examples
#' s5 <- impute_price(s4, 2026, 100)
impute_price <- function(df, seed, ntree, sampsize = 10000) {
  
  set.seed(seed)
  start <- Sys.time()
  
  d <- df %>%
    dplyr::mutate(
      log_price_imp = log(price),
      .row          = dplyr::row_number()
    ) %>%
    as.data.frame()
  
  # Las losowy na log(ceny)
  d <- simputation::impute_rf(
    d,
    log_price_imp ~ room_type + latitude + longitude +
      number_of_reviews + reviews_per_month + calculated_host_listings_count,
    ntree = ntree, sampsize = sampsize
  )
  
  # Wariant awaryjny: mediana typu lokalu (gdyby coś zostało puste)
  d <- simputation::impute_median(d, log_price_imp ~ room_type)
  
  wynik <- d %>%
    dplyr::arrange(.row) %>%
    tibble::as_tibble() %>%
    dplyr::mutate(
      price_is_imputed = is.na(price),
      # znane ceny przepisujemy 1:1 (bez zaokrągleń exp/log),
      # uzupełnione zaokrąglamy do pełnych NZD
      price_imputed    = dplyr::if_else(price_is_imputed,
                                        round(exp(log_price_imp)), price)
    ) %>%
    dplyr::select(-log_price_imp, -.row)
  
  stopifnot(
    "Imputacja zostawiła braki w price_imputed" = !anyNA(wynik$price_imputed),
    "Imputacja zmieniła znane ceny!" =
      isTRUE(all.equal(wynik$price[!wynik$price_is_imputed],
                       wynik$price_imputed[!wynik$price_is_imputed]))
  )
  
  czas <- round(as.numeric(difftime(Sys.time(), start, units = "secs")))
  message("  price_is_imputed = TRUE: ", sum(wynik$price_is_imputed),
          " ofert (las losowy, ", ntree, " drzew, ", czas, " s)")
  
  wynik
}
