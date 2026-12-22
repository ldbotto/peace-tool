# Encodes video/frames + video/voice (timed by timeline.json) into media/, using Chrome's own encoders.  Rscript video/encode.R [output folder]
suppressMessages({library(chromote); library(httpuv)})
D <- normalizePath(Sys.getenv("PEACE_VIDEO", "C:/Users/u0453687/peace_tool/video"), "/"); O <- commandArgs(TRUE)[1]; if (is.na(O)) O <- file.path(dirname(D), "media")
ok <- c("peace_intro_1080.mp4","peace_intro_720.mp4","peace_intro_poster.jpg"); port <- randomPort()
s <- startServer("127.0.0.1", port, list(staticPaths=list("/"=staticPath(D), "/save"=excludeStaticPath()), call=function(req) { n <- basename(req$PATH_INFO)
  if (req$REQUEST_METHOD == "POST" && n %in% ok) { writeBin(req$rook.input$read(), file.path(O, n)); list(status=200L, headers=list(), body="ok") } else list(status=404L, headers=list(), body="") }))
b <- ChromoteSession$new(); b$Page$navigate(sprintf("http://127.0.0.1:%d/encode.html", port)); for (i in 1:40) later::run_now(.05)
res <- NULL; b$Runtime$evaluate("run().catch(e=>'FAILED '+(e.stack||e))", awaitPromise=TRUE, wait_=FALSE, timeout_=900, callback_=function(m) res <<- m$result$value)
while (is.null(res)) later::run_now(.05); cat(res, "\n"); b$close(); s$stop()
