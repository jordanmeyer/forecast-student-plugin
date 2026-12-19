# After course R setup, run this script in the student's private course project.
# It obtains the small locked Python environment for data acquisition only.
args <- commandArgs(trailingOnly=TRUE)
script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value=TRUE)[1])
scripts <- dirname(normalizePath(script))
helper <- file.path(scripts, "fetch_beta.py")
if (!length(args)) stop("Specify --stock, --as-of and --out. Use --help for the options.")
compare <- "--compare" %in% args
.libPaths(c("../.course/library",.libPaths()))
if (!compare && !"--check" %in% args && file.exists("manifest.json")) {
    source(file.path(scripts,"course.R"))
    args <- c(args,"--verified-bills",published_file(verify_kit(),"tb4wk.csv"))
}
tool_dir <- file.path("..", ".course", "stocks")
dir.create(tool_dir, recursive=TRUE, showWarnings=FALSE)
tool_dir <- normalizePath(tool_dir)
platform <- Sys.info()[["sysname"]]
cpu <- tolower(Sys.info()[["machine"]])
arch <- if (cpu %in% c("aarch64","arm64")) "aarch64" else if (cpu %in% c("amd64","x86_64")) "x86_64" else stop("Unsupported beta runtime CPU: ", cpu)
win <- .Platform$OS.type == "windows"
target <- paste0(arch, switch(platform, Darwin="-apple-darwin", Windows="-pc-windows-msvc", stop("Unsupported beta runtime platform: ",platform)))
checksums <- c(
    "aarch64-apple-darwin"="90b1e69da3d04772565dd556ae8e72c86bdb7da85a8dfc2c6b50c400b0e6aa97",
    "x86_64-apple-darwin"="c887d2c4f629eee99b80a347880870f3bc77f7746db81923efe520f609f80857",
    "aarch64-pc-windows-msvc"="b28ae90188f00c6d9e6f32fe252ace25a3698eeca1458d435ac1ca55049607ff",
    "x86_64-pc-windows-msvc"="ba61d01b7470b282e09e7c82a053472723c2a737fb3d137bd0f111e420cc1d9f"
)
uv <- Sys.which("uv")
if (!nzchar(uv)) {
    exe <- if (win) "uv.exe" else "uv"
    folder <- file.path(tool_dir, paste0("uv-0.9.2-", target))
    uv <- file.path(folder, exe)
    if (!file.exists(uv)) {
        name <- paste0("uv-", target, if (win) ".zip" else ".tar.gz")
        archive <- tempfile()
        utils::download.file(paste0("https://github.com/astral-sh/uv/releases/download/0.9.2/", name), archive, mode="wb", quiet=TRUE)
        stopifnot(unname(tools::sha256sum(archive)) == checksums[[target]])
        scratch <- tempfile()
        dir.create(scratch)
        if (win) utils::unzip(archive, exdir=scratch) else utils::untar(archive, exdir=scratch)
        candidates <- list.files(scratch, pattern=if (win) "^uv[.]exe$" else "^uv$", recursive=TRUE, full.names=TRUE)
        stopifnot(length(candidates)==1L)
        dir.create(folder, showWarnings=FALSE)
        stopifnot(file.copy(candidates[[1]], uv, copy.mode=TRUE))
    }
}
Sys.setenv(UV_CACHE_DIR=file.path(tool_dir,"cache"), UV_PYTHON_INSTALL_DIR=file.path(tool_dir,"python"),
           UV_NO_CONFIG="1", UV_NO_PROGRESS="1")
command <- c("run", "--locked", "--no-project", "--script", shQuote(helper), vapply(args, shQuote, ""))
if (!compare) quit(status=system2(uv,command))
source(file.path(scripts,"beta-returns.R"))
result <- system2(uv,command,stdout=TRUE)
if (!is.null(attr(result,"status"))) stop("Could not check recent data. Keep the dated acquisition.")
show_beta_comparison(jsonlite::fromJSON(result))
