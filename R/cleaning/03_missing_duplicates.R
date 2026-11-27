# =============================================================================
# 03_missing_duplicates.R – BRAKI DANYCH I POTENCJALNE DUPLIKATY
# =============================================================================
#
# Właściciel:  Ihor (data wrangling / cleansing)
#
# CO ROBI?
#   handle_missing():
#     - reviews_per_month: NA -> 0, ale TYLKO gdy oferta ma 0 recenzji
#       (to nie jest brak danych, tylko "zero recenzji na miesiąc").
#       Jeśli NA pojawi się przy ofercie Z recenzjami – kod zatrzyma się,
#       bo wtedy byłby to prawdziwy brak, wymagający innej decyzji.
#     - last_review: zostaje NA (brak recenzji = brak daty) + flaga has_reviews.
#     - price: NIE imputujemy (to główna zmienna analiz; wymyślanie cen
#       zafałszowałoby wyniki) – dodajemy flagę price_missing.
#       Analityk sam decyduje: filter(!price_missing).
#
#   flag_duplicates():
#     - sprawdza, że id jest unikalne (jeśli nie – błąd),
#     - oznacza oferty identyczne we WSZYSTKICH kolumnach poza id
#       (flaga possible_duplicate). NIE usuwa ich: gospodarz może mieć
#       kilka identycznych lokali (np. pokoje w motelu).
#
# CZEGO NIE ROBI?
#   Nie usuwa wierszy.
#
# WEJŚCIE:  tibble z clean_names_types() (17 kolumn)
# WYJŚCIE:  te same wiersze + 3 nowe kolumny logiczne (20 kolumn):
#           has_reviews, price_missing, possible_duplicate
# =============================================================================

#' Obsłuż braki strukturalne i oflaguj braki ceny
#'
#' @param df tibble z clean_names_types()
#' @return tibble z kolumnami has_reviews, price_missing;
#'   reviews_per_month bez NA
#' @examples
#' s3 <- handle_missing(s2)
handle_missing <- function(df) {
  
  # Założenie: NA w reviews_per_month występuje TYLKO przy 0 recenzji
  stopifnot(
    "reviews_per_month = NA przy ofercie z recenzjami – nowy typ braku!" =
      all(df$number_of_reviews[is.na(df$reviews_per_month)] == 0)
  )
  
  na_rpm_przed <- sum(is.na(df$reviews_per_month))
  
  wynik <- df %>%
    dplyr::mutate(
      has_reviews       = number_of_reviews > 0,
      reviews_per_month = dplyr::if_else(is.na(reviews_per_month),
                                         0, reviews_per_month),
      price_missing     = is.na(price)
    )
  
  message("  reviews_per_month: NA -> 0 w ", na_rpm_przed, " wierszach")
  message("  has_reviews = FALSE: ", sum(!wynik$has_reviews), " ofert")
  message("  price_missing = TRUE: ", sum(wynik$price_missing),
          " ofert (", round(100 * mean(wynik$price_missing), 1), "%) – bez imputacji")
  
  wynik
}

#' Oflaguj potencjalne duplikaty (identyczne we wszystkim poza id)
#'
#' @param df tibble
#' @return tibble z kolumną possible_duplicate; wiersze nie są usuwane
#' @examples
#' s3 <- flag_duplicates(s3)
flag_duplicates <- function(df) {
  
  stopifnot("Zduplikowane wartości id!" = !anyDuplicated(df$id))
  
  wynik <- df %>%
    dplyr::group_by(dplyr::across(-id)) %>%
    dplyr::mutate(possible_duplicate = dplyr::n() > 1) %>%
    dplyr::ungroup()
  
  message("  possible_duplicate = TRUE: ", sum(wynik$possible_duplicate),
          " wierszy (nie usunięto)")
  
  wynik
}