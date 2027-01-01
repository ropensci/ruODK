# Deterministic nested submission generator for parser tests. Field names come
# from a small pool that collides after janitor::clean_names() and across
# nested groups, so the parser must keep every value under a unique column.
colliding_field_names <- c(
  "a b",
  "a_b",
  "A-B",
  "a.b",
  "group one",
  "group_one"
)

random_colliding_shape <- function(seed, depth = 2L) {
  set.seed(seed)
  build <- function(level) {
    n_keys <- sample(2:3, 1L)
    keys <- sample(colliding_field_names, n_keys)
    out <- vector("list", n_keys)
    names(out) <- keys
    for (i in seq_len(n_keys)) {
      if (level < depth && sample(c(TRUE, FALSE), 1L)) {
        out[[i]] <- build(level + 1L)
      } else {
        out[[i]] <- "leaf"
      }
    }
    out
  }
  build(1L)
}

random_colliding_rows <- function(seed, n_rows = 3L, depth = 2L) {
  shape <- random_colliding_shape(seed, depth = depth)
  lapply(seq_len(n_rows), function(row) {
    fill_colliding_shape(shape, row)
  })
}

fill_colliding_shape <- function(
  shape,
  row,
  path = character(),
  counter = new.env(parent = emptyenv())
) {
  if (is.null(counter$i)) {
    counter$i <- 0L
  }
  for (nm in names(shape)) {
    next_path <- c(path, nm)
    if (is.list(shape[[nm]])) {
      shape[[nm]] <- fill_colliding_shape(
        shape[[nm]],
        row,
        next_path,
        counter
      )
    } else {
      counter$i <- counter$i + 1L
      shape[[nm]] <- paste0(
        "v",
        row,
        "_",
        counter$i,
        "_",
        paste(next_path, collapse = "/")
      )
    }
  }
  shape
}

colliding_leaf_values <- function(x) {
  if (is.list(x)) {
    unlist(lapply(x, colliding_leaf_values), use.names = FALSE)
  } else {
    x
  }
}
