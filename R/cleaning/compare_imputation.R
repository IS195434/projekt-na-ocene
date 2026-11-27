# =============================================================================
# compare_imputation.R – TEST METOD IMPUTACJI CENY NA ZAMASKOWANYCH DANYCH
# =============================================================================
#
# Właściciel:  Ihor (data wrangling / cleansing)
#
# CO ROBI?
#   1. Bierze oferty, które MAJĄ cenę.
#   2. Losowo ukrywa część cen (domyślnie 10%) – "maskowanie".
#   3. Uzupełnia ukryte ceny 5 metodami z zajęć (pakiet simputation).
#   4. Porównuje wynik z prawdziwą ceną -> tabela błędów.
#   Metoda z najmniejszym błędem trafia do 05_impute_price.R.
#
# WAŻNE ZAŁOŻENIA
#   - Imputujemy log(ceny): ceny są silnie skośne (średnia 412, mediana 293),
#     logarytm ogranicza wpływ outlierów na modele.
#   - set.seed() -> każdy, kto uruchomi test, dostanie te same liczby.
#   - Test ukrywa ceny LOSOWO (MCAR). Prawdziwe braki to głównie nieaktywne
#     oferty (MNAR). Test mówi, która metoda najlepiej "zgaduje" cenę,
#     a NIE że uzupełnione ceny są prawdziwe.
#   - Plik NIE jest częścią potoku run_cleaning.R – to analiza uzasadniająca
#     wybór metody (uruchamiana ręcznie lub w raporcie).
#
# WEJŚCIE:  tibble z kolumnami price, room_type, neighbourhood_group,
#           latitude, longitude, availability_365, number_of_reviews,
#           reviews_per_month, calculated_host_listings_count
# WYJŚCIE:  tibble: metoda, błędy, liczba nieuzupełnionych, czas
# =============================================================================

#' Porównaj metody imputacji ceny na zamaskowanych danych
#'
#' @param df tibble z danymi ofert (np. s4 albo listings)
#' @param frac odsetek znanych cen do ukrycia (domyślnie 0.1 = 10%)
#' @param seed ziarno losowania (powtarzalność)
#' @param n_sample liczba ofert w losowej próbie (NULL = wszystkie)
#' @return tibble z wynikami, posortowany od najlepszej metody
#' @examples
#' wyniki <- compare_imputation(s4)
compare_imputation <- function(df, frac = 0.1, seed = 2026, n_sample = 10000) {
  
  set.seed(seed)
  
  # --- 1. Tylko oferty ze znaną ceną + losowa próba (szybkość) ---------------
  #     kNN i las losowy na pełnych ~47 tys. ofert liczą bardzo długo;
  #     do PORÓWNANIA metod wystarczy losowa próba (domyślnie 10 000).
  znane <- df %>% dplyr::filter(!is.na(price))
  if (!is.null(n_sample) && n_sample < nrow(znane)) {
    znane <- dplyr::slice_sample(znane, n = n_sample)
  }
  znane <- znane %>%
    dplyr::mutate(
      reviews_per_month = dplyr::coalesce(reviews_per_month, 0),
      log_price = log(price),
      .row      = dplyr::row_number()   # numer wiersza do kontroli kolejności
    )
  
  # --- 2. Maskowanie: ukrywamy losowe 10% cen --------------------------------
  test  <- sample(nrow(znane), round(frac * nrow(znane)))
  # simputation wymaga data.frame (z tibble impute_cart/impute_knn zgłaszają błędy)
  maska <- znane %>%
    dplyr::mutate(log_price = replace(log_price, test, NA)) %>%
    as.data.frame()
  message("Ukryto ", length(test), " z ", nrow(znane), " znanych cen.")
  
  # --- 3. Metody z zajęć (simputation) ---------------------------------------
  metody <- list(
    # mediana w grupach typ lokalu × region; awaryjnie mediana typu lokalu
    mediana_grupy = function(d) d %>%
      simputation::impute_median(log_price ~ room_type + neighbourhood_group) %>%
      simputation::impute_median(log_price ~ room_type),
    
    # regresja liniowa
    regresja_lm = function(d)
      simputation::impute_lm(d, log_price ~ room_type + neighbourhood_group),
    
    # drzewo decyzyjne (RPART); cp = 0.001 -> drzewo bardziej szczegółowe
    drzewo_rpart = function(d)
      simputation::impute_cart(d, log_price ~ room_type + neighbourhood_group +
                                 latitude + longitude + number_of_reviews +
                                 reviews_per_month + calculated_host_listings_count, cp = 0.001),
    
    # k najbliższych sąsiadów (lokalizacja + typ lokalu)
    knn_10 = function(d)
      simputation::impute_knn(d, log_price ~ room_type + latitude + longitude,
                              k = 10),
    
    # las losowy (bez neighbourhood_group: randomForest nie przyjmuje
    # factorów z > 53 poziomami; lokalizację opisują lat/lon)
    las_losowy = function(d)
      simputation::impute_rf(d, log_price ~ room_type + latitude + longitude + number_of_reviews + reviews_per_month +
                               calculated_host_listings_count, ntree = 100)
  )
  
  # --- 4. Uruchom każdą metodę i policz błąd na ukrytych cenach --------------
  prawda <- znane$price[test]
  
  wyniki <- lapply(names(metody), function(m) {
    start <- Sys.time()
    imp <- tryCatch(metody[[m]](maska), error = function(e) {
      message("  ", m, ": BŁĄD – ", conditionMessage(e)); NULL
    })
    czas <- as.numeric(difftime(Sys.time(), start, units = "secs"))
    if (is.null(imp)) return(tibble::tibble(metoda = m))
    
    imp  <- dplyr::arrange(imp, .row)          # przywróć kolejność wierszy
    pred <- exp(imp$log_price[test])           # z powrotem na NZD
    message("  ", m, ": gotowe (", round(czas), " s)")
    
    tibble::tibble(
      metoda             = m,
      mediana_bledu_proc = round(100 * stats::median(abs(pred - prawda) / prawda,
                                                     na.rm = TRUE), 1),
      sredni_blad_nzd    = round(mean(abs(pred - prawda), na.rm = TRUE)),
      nieuzupelnione     = sum(is.na(pred)),
      czas_s             = round(czas, 1)
    )
  })
  
  dplyr::bind_rows(wyniki) %>% dplyr::arrange(mediana_bledu_proc)
}
