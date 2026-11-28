# =============================================================================
# 06_validate.R – WALIDACJA KOŃCOWA (KONTRAKT WYJŚCIOWY)
# =============================================================================
#
# Właściciel:  Ihor (data wrangling / cleansing)
#
# CO ROBI?
#   Sprawdza, czy czyste dane spełniają wszystkie reguły, na których
#   polega zespół. Każda reguła ma nazwę i opis. Jeśli KTÓRAKOLWIEK
#   nie przejdzie – kod zatrzymuje się z listą złamanych reguł.
#   Dzięki temu zespół nigdy nie dostanie po cichu zepsutych danych.
#
# KIEDY REGUŁA NIE PRZECHODZI?
#   Najczęściej po podmianie pliku listings.csv na nowszą wersję.
#   Nie wyłączaj reguły – sprawdź, co się zmieniło w danych,
#   i zgłoś to właścicielowi modułu.
#
# WEJŚCIE:  tibble po impute_price() (25 kolumn)
# WYJŚCIE:  ten sam tibble (niewidocznie) albo błąd
# =============================================================================

#' Walidacja końcowa czystych danych
#'
#' @param df tibble po impute_price()
#' @return df (niewidocznie), jeśli wszystkie reguły przeszły; w przeciwnym
#'   razie błąd z listą złamanych reguł
#' @examples
#' validate_listings(s5)
validate_listings <- function(df) {
  
  # isTRUE(all(...)) – NA w regule traktujemy jako niezaliczenie
  ok <- function(x) isTRUE(all(x))
  
  reguly <- c(
    # --- identyfikatory ---
    "id jest unikalne"                       = !anyDuplicated(df$id),
    "id i host_id są tekstem (nie liczbą)"   = is.character(df$id) &&
      is.character(df$host_id),
    # --- lokalizacja: Nowa Zelandia + Wyspy Chatham (za antypołudnikiem) ---
    "latitude w granicach NZ"                = ok(dplyr::between(df$latitude, -48, -34)),
    "longitude w granicach NZ (z Chatham)"   = ok(dplyr::between(df$longitude, 166, 179) |
                                                    dplyr::between(df$longitude, -177, -175)),
    # --- kategorie i teksty ---
    "room_type bez braków (znane kategorie)" = !anyNA(df$room_type),
    "neighbourhood bez spacji na końcu"      = !any(grepl("\\s$", df$neighbourhood)),
    # --- ceny ---
    "price > 0 (gdy znana)"                  = ok(df$price[!is.na(df$price)] > 0),
    "price_missing zgodne z is.na(price)"    = identical(df$price_missing, is.na(df$price)),
    "price_imputed bez braków i > 0"         = !anyNA(df$price_imputed) &&
      ok(df$price_imputed > 0),
    "price_is_imputed zgodne z is.na(price)" = identical(df$price_is_imputed, is.na(df$price)),
    "znane ceny nie zmienione przez imputację" =
      isTRUE(all.equal(df$price[!is.na(df$price)],
                       df$price_imputed[!is.na(df$price)])),
    # --- noce i dostępność ---
    "minimum_nights w zakresie 1-365 (lub NA)" =
      ok(dplyr::between(df$minimum_nights[!is.na(df$minimum_nights)], 1, 365)),
    "availability_365 w zakresie 0-365"      = ok(dplyr::between(df$availability_365, 0, 365)),
    # --- recenzje ---
    "recenzje z 12 mies. <= wszystkie"       = ok(df$number_of_reviews_ltm <= df$number_of_reviews),
    "reviews_per_month bez braków"           = !anyNA(df$reviews_per_month),
    "last_review = NA <=> brak recenzji"     = identical(is.na(df$last_review), !df$has_reviews),
    "last_review nie z przyszłości"          = ok(df$last_review[!is.na(df$last_review)] <= Sys.Date())
  )
  
  # Raport w konsoli: każda reguła z wynikiem
  for (r in names(reguly)) {
    message(sprintf("  [%s] %s", if (reguly[[r]]) "OK" else "BŁĄD", r))
  }
  
  if (!all(reguly)) {
    stop("Walidacja NIE przeszła: ",
         paste(names(reguly)[!reguly], collapse = "; "), call. = FALSE)
  }
  
  message("Walidacja OK: wszystkie ", length(reguly), " reguł spełnione.")
  invisible(df)
}