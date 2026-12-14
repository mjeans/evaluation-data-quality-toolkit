# Treat configuration errors separately from failures in the observed data.
validate_contract <- function(contract, require_dataset = FALSE) {
  invalid <- function(...) {
    stop(errorCondition(paste0("Invalid contract: ", ...),
                        class = "invalid_contract"))
  }
  text_value <- function(x) {
    is.character(x) && length(x) == 1L && !is.na(x) && nzchar(trimws(x))
  }
  check_mapping <- function(x, label, allowed = NULL) {
    if (!is.list(x) || !length(x) || is.null(names(x)) ||
        anyNA(names(x)) || any(!nzchar(trimws(names(x)))) || anyDuplicated(names(x))) {
      invalid(label, " must have unique, nonblank names")
    }
    extra <- setdiff(names(x), allowed)
    if (!is.null(allowed) && length(extra)) {
      invalid(label, ": unknown attribute ", extra[1])
    }
  }

  check_mapping(contract, "contract",
                c("dataset", "description", "primary_key", "columns", "rules"))
  if ((require_dataset || "dataset" %in% names(contract)) &&
      !text_value(contract$dataset)) invalid("missing or invalid dataset")
  columns <- contract$columns
  check_mapping(columns, "columns")
  if ("primary_key" %in% names(contract) &&
      (!text_value(contract$primary_key) || !contract$primary_key %in% names(columns))) {
    invalid("primary_key must name a declared column")
  }
  for (field in names(columns)) {
    spec <- columns[[field]]
    check_mapping(spec, field, c("type", "format", "required", "nullable",
                                 "unique", "allowed", "min", "max"))
    if (!text_value(spec$type) ||
        !spec$type %in% c("date", "integer", "numeric", "logical", "character")) {
      invalid(field, ": missing or unsupported type")
    }
    for (key in intersect(c("required", "nullable", "unique"), names(spec))) {
      if (!isTRUE(spec[[key]]) && !isFALSE(spec[[key]])) {
        invalid(field, ": ", key, " must be true or false")
      }
    }
    if ("format" %in% names(spec) &&
        (spec$type != "date" || !text_value(spec$format))) {
      invalid(field, ": format requires a date and a nonblank date format")
    }
    for (key in intersect(c("min", "max"), names(spec))) {
      bound <- spec[[key]]
      if (!spec$type %in% c("numeric", "integer") || !is.numeric(bound) ||
          length(bound) != 1L || !is.finite(bound)) invalid(field, ": invalid ", key)
    }
    if (!is.null(spec$min) && !is.null(spec$max) && spec$min > spec$max) {
      invalid(field, ": min exceeds max")
    }
    if ("allowed" %in% names(spec) &&
        (!is.atomic(spec$allowed) || !length(spec$allowed) || anyNA(spec$allowed))) {
      invalid(field, ": allowed must be a nonempty vector without missing values")
    }
  }

  rules <- contract$rules
  if ("rules" %in% names(contract) && !is.list(rules)) invalid("rules must be a list")
  seen <- character()
  for (i in seq_along(rules)) {
    rule <- rules[[i]]
    label <- paste("rule", i)
    keys <- c("name", "type", "earlier", "later")
    check_mapping(rule, label, keys)
    for (key in keys) {
      if (!text_value(rule[[key]])) invalid(label, ": missing or invalid ", key)
    }
    if (rule$name %in% seen) invalid("duplicate rule name: ", rule$name)
    seen <- c(seen, rule$name)
    if (rule$type != "date_order") invalid(label, ": unsupported rule type ", rule$type)
    if (rule$earlier == rule$later) invalid(label, ": expected two different dates")
    for (field in c(rule$earlier, rule$later)) {
      if (!field %in% names(columns)) invalid(label, ": unknown column ", field)
      if (columns[[field]]$type != "date") invalid(label, ": not a date: ", field)
    }
  }
  invisible(contract)
}

read_data_contract <- function(path) {
  if (!file.exists(path)) {
    stop("Contract file not found: ", path)
  }
  if (!requireNamespace("yaml", quietly = TRUE)) {
    stop("Install the 'yaml' package before reading a contract.")
  }

  contract <- yaml::read_yaml(path)
  validate_contract(contract, require_dataset = TRUE)
  contract
}

contract_summary <- function(contract) {
  data.frame(
    column = names(contract$columns),
    type = vapply(
      contract$columns,
      function(x) x$type %||% NA_character_,
      character(1)
    ),
    required = vapply(
      contract$columns,
      function(x) isTRUE(x$required),
      logical(1)
    ),
    nullable = vapply(
      contract$columns,
      function(x) isTRUE(x$nullable),
      logical(1)
    ),
    stringsAsFactors = FALSE
  )
}

`%||%` <- function(x, y) {
  if (is.null(x)) y else x
}
