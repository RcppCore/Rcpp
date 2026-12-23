
##  Copyright (C) 2016 - 2025  Dirk Eddelbuettel
##
##  This file is part of Rcpp.
##
##  Rcpp is free software: you can redistribute it and/or modify it
##  under the terms of the GNU General Public License as published by
##  the Free Software Foundation, either version 2 of the License, or
##  (at your option) any later version.
##
##  Rcpp is distributed in the hope that it will be useful, but
##  WITHOUT ANY WARRANTY; without even the implied warranty of
##  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
##  GNU General Public License for more details.
##
##  You should have received a copy of the GNU General Public License
##  along with Rcpp.  If not, see <http://www.gnu.org/licenses/>.

if (Sys.getenv("RunAllRcppTests") != "yes") exit_file("Set 'RunAllRcppTests' to 'yes' to run.")

#    test.Rcpp.system.file <- function() {
inc_rcpp <- Rcpp:::Rcpp.system.file("include")
inc_sys <- tools::file_path_as_absolute( base::system.file("include", package = "Rcpp"))
expect_equal(inc_rcpp, inc_sys, info = "Rcpp.system.file")

#    test.RcppLd <- function() {
expect_true(suppressMessages(Rcpp:::RcppLdPath()) == "", info = "RcppLdPath")
expect_true(suppressMessages(Rcpp:::RcppLdFlags()) == "", info = "RcppLdFlags")
expect_equal(suppressMessages(Rcpp:::LdFlags()), NULL, info = "LdFlags")

#    test.RcppCxx <- function() {
expect_true(Rcpp:::canUseCXX0X(), info = "canUseCXX0X")
expect_true(Rcpp:::RcppCxxFlags() != "", info = "RcppCxxFlags()")
# -- side effect of print expect_null(Rcpp:::CxxFlags(), info = "CxxFlags()")

expect_true(length(Rcpp:::RcppCapabilities()) >= 13, info = "RcppCapabilities()")

## Rcpp's own native routines can only be reached through the symbol objects
## that registration creates in the namespace (#1539)
dll <- getLoadedDLLs()[["Rcpp"]]
expect_false(dll[["dynamicLookup"]], info = "no dynamic symbol lookup in Rcpp")
## older versions of R do not report this setting, the error below covers them
if ("forceSymbols" %in% names(dll))
    expect_true(dll[["forceSymbols"]], info = "native symbols are forced in Rcpp")
expect_error(.Call("getRcppVersionStrings", PACKAGE = "Rcpp"), info = "no lookup by name")
expect_true(getRcppVersion(devel = TRUE) >= getRcppVersion(), info = "lookup by symbol")

## a routine registered under the name of an existing R object gets no symbol
ns <- asNamespace("Rcpp")
routines <- unlist(lapply(getDLLRegisteredRoutines(dll), names), use.names = FALSE)
isBound <- vapply(routines, function(name) {
    inherits(get0(name, envir = ns, inherits = FALSE), "NativeSymbolInfo")
}, NA)
expect_equal(routines[!isBound], character(), info = "registered routines are bound in the namespace")

## a call naming its routine by string fails only once it is reached at run time
stringNativeCalls <- function(e) {
    if (is.function(e))
        e <- body(e)
    if (!is.call(e))
        return(character())

    fn <- e[[1L]]
    isNative <- is.symbol(fn) && as.character(fn) %in% c(".Call", ".External", ".C", ".Fortran")
    found <- if (isNative && length(e) > 1L && is.character(e[[2L]]))
        deparse(e, nlines = 1L)

    for (i in seq_along(e)) {
        el <- e[[i]]
        if (!missing(el))
            found <- c(found, stringNativeCalls(el))
    }
    as.character(found)
}
objects <- mget(ls(ns, all.names = TRUE), envir = ns)
expect_equal(unlist(lapply(objects, stringNativeCalls), use.names = FALSE), character(),
             info = "no native routine is called by name")
