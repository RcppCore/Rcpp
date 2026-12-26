\name{compileAttributes}
\alias{compileAttributes}
\title{
Compile Rcpp Attributes for a Package
}
\description{
Scan the source files within a package for attributes and generate code as required. Generates the bindings required to call C++ functions from R for functions adorned with the \code{Rcpp::export} attribute.
}
\usage{
compileAttributes(pkgdir = ".", verbose = getOption("verbose"),
                  forceSymbols = getOption("rcpp.forceSymbols", NA))
}
%- maybe also 'usage' for other objects documented here.
\arguments{
  \item{pkgdir}{
    Directory containing the package to compile attributes for (defaults to the current working directory).
}
  \item{verbose}{
    \code{TRUE} to print detailed information about generated code to the console.
}
  \item{forceSymbols}{
    Whether the generated package initialization function calls \code{R_forceSymbols(dll, TRUE)}, see \sQuote{Native Symbols} below. The default of \code{NA} does so unless this is found to break the package, \code{TRUE} skips that test, and \code{FALSE} never adds the call.
}
}
\details{
    The source files in the package directory given by \code{pkgdir} are scanned for attributes and code is generated as required based on the attributes. 
    
    For C++ functions adorned with the \code{Rcpp::export} attribute, the C++ and R source code required to bind to the function from R is generated and added (respectively) to \code{src/RcppExports.cpp} or \code{R/RcppExports.R}. Both of these files are automatically generated from \emph{scratch} each time \code{compiledAttributes} is run.
    
    In order to access the declarations for custom \code{Rcpp::as} and \code{Rcpp::wrap} handlers the \code{compileAttributes} function will also call any \link[inline:plugins]{inline plugins} available for packages listed in the \code{LinkingTo} field of the \code{DESCRIPTION} file.
}
\section{Native Symbols}{
    The initialization function generated in \code{src/RcppExports.cpp} registers the native routines of the package. It also calls \code{R_useDynamicSymbols(dll, FALSE)} and \code{R_forceSymbols(dll, TRUE)} as recommended in the section \sQuote{Registering native routines} of \emph{Writing R Extensions}, and checked for by \code{R CMD check} in recent versions of \R. With the second call a native routine can only be used via its symbol object, as in \code{.Call(routine, x)}, and no longer by name, as in \code{.Call("routine", x, PACKAGE = "pkg")}.

    As this would break packages relying on calls by name, \code{R_forceSymbols} is by default not called, and a message says why, if
    \itemize{
      \item the \R code of the package has calls such as \code{.Call("routine", x)}: remove the quotes to call the routine via its symbol object;
      \item the package has \link[=Module]{Rcpp modules} but does not depend on, or import, \code{Rcpp (>= 1.1.3)}, the first version able to load a module from such a package.
    }
    It is also never called, but without a message, if the \code{NAMESPACE} file does not have \code{useDynLib(pkg, .registration = TRUE)}, as this is what creates the symbol objects.

    Other uses by name are not detected. These include names computed at run time, \code{\link{getNativeSymbolInfo}} and \code{\link{is.loaded}} with the name of the package, and calls from other packages. To opt out, set \code{forceSymbols = FALSE}, or \code{options(rcpp.forceSymbols = FALSE)} if \code{compileAttributes} is called by another tool. To opt out for a package no matter who runs \code{compileAttributes}, add a function with the \code{Rcpp::init} attribute which calls \code{R_forceSymbols(dll, FALSE)}, as such functions are called last.
}
\value{
    Returns (invisibly) a character vector with the paths to any files that were updated as a result of the call.
}

\note{
	The \code{compileAttributes} function deals only with exporting C++ functions to R. If you want the functions to additionally be publicly available from your package's namespace another step may be required. Specifically, if your package \code{NAMESPACE} file does not use a pattern to export functions then you should add an explicit entry to \code{NAMESPACE} for each R function you want publicly available.

    In addition to exporting R bindings for C++ functions, the \code{compileAttributes} function can also generate a direct C++ interface to the functions using the \code{\link[=interfacesAttribute]{Rcpp::interfaces}} attribute.
}

\seealso{
\code{\link[=exportAttribute]{Rcpp::export}}, \code{\link[=interfacesAttribute]{Rcpp::interfaces}}
}


\examples{
\dontrun{

# Compile attributes for package in the current working dir
compileAttributes()
}
}

