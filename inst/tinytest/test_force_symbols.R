##  Copyright (C) 2026  Dirk Eddelbuettel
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

library(Rcpp)

## compileAttributes() has the generated R_init function call R_forceSymbols()
## unless that breaks the package or the user opts out (#1539)

oldOptions <- options(rcpp.forceSymbols = NULL)
root <- tempfile()
dir.create(root)

useRegistration <- "useDynLib(symPkg, .registration = TRUE)"
exported <- c("#include <Rcpp.h>", "// [[Rcpp::export]]", "int one() { return 1; }")
module <- c("int two() { return 2; }", "RCPP_MODULE(symMod) { Rcpp::function(\"two\", &two); }")

makePackage <- function(cpp = exported, r = character(), imports = "Rcpp", namespace = useRegistration) {
    pkg <- file.path(root, "symPkg")
    unlink(pkg, recursive = TRUE)
    dir.create(file.path(pkg, "R"), recursive = TRUE)
    dir.create(file.path(pkg, "src"))
    writeLines(c("Package: symPkg", "Version: 1.0", "Title: Test", "Description: Test.",
                 "License: GPL-2", "Author: Test", "Maintainer: Test <test@example.com>",
                 paste("Imports:", imports), "LinkingTo: Rcpp"),
               file.path(pkg, "DESCRIPTION"))
    writeLines(c(namespace, "import(Rcpp)"), file.path(pkg, "NAMESPACE"))
    writeLines(cpp, file.path(pkg, "src", "code.cpp"))
    writeLines(r, file.path(pkg, "R", "code.R"))
    pkg
}

## the calls made by the generated R_init function, and any message
compile <- function(pkg, ...) {
    msg <- character()
    withCallingHandlers(compileAttributes(pkg, ...), message = function(m) {
        msg <<- c(msg, conditionMessage(m))
        invokeRestart("muffleMessage")
    })
    code <- readLines(file.path(pkg, "src", "RcppExports.cpp"))
    init <- code[seq(grep("R_init_symPkg", code), length(code))]
    list(calls = sub("^\\s+(\\w+)\\(.*$", "\\1", grep("^\\s+\\w+\\(", init, value = TRUE)),
         forced = "    R_forceSymbols(dll, TRUE);" %in% init,
         message = paste(gsub("\\s+", " ", msg), collapse = " "))
}

## R_registerRoutines() resets both settings, and an init function can change them
res <- compile(makePackage(c(exported, "// [[Rcpp::init]]", "void setup(DllInfo* dll) { }")))
expect_equal(res$calls, c("R_registerRoutines", "R_useDynamicSymbols", "R_forceSymbols", "setup"),
             info = "order of calls in R_init")
expect_equal(res$message, "", info = "no message if symbols are forced")

## opting out, by argument and by option
expect_false(compile(makePackage(), forceSymbols = FALSE)$forced, info = "opt out by argument")
options(rcpp.forceSymbols = FALSE)
expect_false(compile(makePackage())$forced, info = "opt out by option")
expect_true(compile(makePackage(), forceSymbols = TRUE)$forced, info = "argument overrides option")
options(rcpp.forceSymbols = NULL)

## without registration the generated R code itself calls by name
plain <- "useDynLib(symPkg)"
expect_false(compile(makePackage(namespace = plain))$forced, info = "not without registration")
expect_warning(res <- compile(makePackage(namespace = plain), forceSymbols = TRUE), "registration")
expect_false(res$forced, info = "not even on request")

## calls by name in the R code of the package
byName <- 'f <- function() .Call("_symPkg_one", PACKAGE = "symPkg")'
res <- compile(makePackage(r = byName))
expect_false(res$forced, info = "not if a routine is called by name")
expect_true(grepl('"_symPkg_one"', res$message, fixed = TRUE), info = "message has the routine")
res <- compile(makePackage(r = byName), forceSymbols = FALSE)
expect_equal(res$message, "", info = "no message after opting out")
expect_true(compile(makePackage(r = byName), forceSymbols = TRUE)$forced, info = "forced on request")
expect_true(compile(makePackage(r = "f <- function() .Call(`_symPkg_one`)"))$forced,
            info = "calls by symbol are fine")
expect_true(compile(makePackage(r = 'f <- function() .Call("g", PACKAGE = "other")'))$forced,
            info = "calls into other packages are fine")

## modules need a version of Rcpp whose Module() does not look them up by name
withModule <- c(exported, module)
forModule <- function(imports) compile(makePackage(withModule, imports = imports))$forced
res <- compile(makePackage(withModule))
expect_false(res$forced, info = "not for modules with any version of Rcpp")
expect_true(grepl("Rcpp (>= 1.1.3)", res$message, fixed = TRUE), info = "message has the version")
res <- compile(makePackage(withModule, byName))
expect_equal(lengths(regmatches(res$message, gregexpr("* ", res$message, fixed = TRUE))), 2L,
             info = "message lists all reasons")
expect_false(forModule("Rcpp (>= 1.1.2)"), info = "not for modules with an old version of Rcpp")
expect_false(forModule("RcppFoo (>= 2.0.0), Rcpp"), info = "not misled by another package")
expect_true(forModule("methods,\n    Rcpp (>= 1.1.3)"), info = "modules with a recent version of Rcpp")
expect_true(forModule("Rcpp(>=1.10.0)"), info = "versions are not compared as strings")

## all ways to get at compiled code work in a package with these settings
installed <- c("// [[Rcpp::interfaces(r, cpp)]]", withModule)
pkg <- makePackage(installed, 'loadModule("symMod", TRUE)')
expect_true(compile(pkg, forceSymbols = TRUE)$forced)
lib <- file.path(root, "lib")
dir.create(lib)
install.packages(pkg, lib, repos = NULL, type = "source", quiet = TRUE)
ns <- loadNamespace("symPkg", lib.loc = lib)
dll <- getLoadedDLLs()[["symPkg"]]
expect_false(dll[["dynamicLookup"]], info = "no dynamic lookup in client package")
if ("forceSymbols" %in% names(dll))
    expect_true(dll[["forceSymbols"]], info = "native symbols are forced in client package")
expect_error(.Call("_symPkg_one", PACKAGE = "symPkg"), info = "no lookup by name in client package")
expect_equal(ns$one(), 1L, info = "exported function")
expect_equal(ns$two(), 2L, info = "function from module")
expect_equal(Module("symMod", PACKAGE = "symPkg", mustStart = TRUE)$two(), 2L, info = "module by package name")
cppFunction("int viaInterface() {
    typedef SEXP (*Fun)();
    Fun fun = (Fun) R_GetCCallable(\"symPkg\", \"_symPkg_one\");
    return Rcpp::as<int>(fun());
}")
expect_equal(viaInterface(), 1L, info = "C++ interface")

unloadNamespace("symPkg")
unlink(root, recursive = TRUE)
options(oldOptions)
