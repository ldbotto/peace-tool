# Records the walkthrough of the live app in Chrome, paced by the narration.  Rscript video/record.R
# Needs R with chromote and jsonlite, Chrome, and the narration audio from voice.ps1.  PEACE_URL records another copy.
suppressMessages({library(chromote); library(jsonlite)})
D <- normalizePath(Sys.getenv("PEACE_VIDEO", "C:/Users/u0453687/peace_tool/video"), "/"); URL <- Sys.getenv("PEACE_URL", "https://ldbotto.github.io/peace-tool/")
wav <- function(f) { r <- readBin(f, "raw", file.size(f)); i <- 13; repeat { id <- rawToChar(r[i:(i+3)]); n <- readBin(r[(i+4):(i+7)], "integer", 1, 4, endian="little")
  if (id == "fmt ") { ch <- readBin(r[(i+10):(i+11)], "integer", 1, 2, endian="little"); sr <- readBin(r[(i+12):(i+15)], "integer", 1, 4, endian="little") }
  if (id == "data") { n <- min(n, length(r)-i-7); x <- readBin(r[(i+8):(i+7+n)], "integer", n/2, 2, endian="little"); break }; i <- i+8+n+n%%2 }
  if (ch > 1) x <- x[seq(1, length(x), ch)]; on <- which(abs(x) > 250); list(t0=max(0, on[1]/sr-.04), dur=(on[length(on)]-on[1])/sr+.12) }
N <- fromJSON(file.path(D, "narration.json"), simplifyVector=FALSE)
say <- lapply(N, function(l) c(list(cap=l[[2]]), wav(file.path(D, "voice", paste0(l[[1]], ".wav"))))); names(say) <- vapply(N, `[[`, "", 1)
F <- file.path(D, "frames"); unlink(F, recursive=TRUE); dir.create(F)
b <- ChromoteSession$new(width=1920, height=1080); quiet <- function(...) invisible(list(...))
go <- function() { quiet(b$Page$navigate(URL)); Sys.sleep(2.5) }
quiet(b$Emulation$setDeviceMetricsOverride(width=1920, height=1080, deviceScaleFactor=1, mobile=FALSE))
go(); b$Runtime$evaluate("localStorage.clear()"); go()
b$Emulation$setEmulatedMedia(features=list(list(name="prefers-color-scheme", value="light")))
st <- new.env(); st$k <- 0L; st$ts <- numeric(20000); st$out <- NULL
b$Runtime$addBinding(name="__peaceRec")
b$Runtime$bindingCalled(callback_=function(m) { p <- m$payload
  if (p == "start") b$Page$startScreencast(format="jpeg", quality=92, maxWidth=1920, maxHeight=1080, everyNthFrame=1, wait_=FALSE)
  else if (p %in% c("print","screen")) b$Emulation$setEmulatedMedia(media=p, features=list(list(name="prefers-color-scheme", value="light")), wait_=FALSE)
  else st$out <- fromJSON(p, simplifyVector=FALSE) })
b$Page$screencastFrame(callback_=function(m) { b$Page$screencastFrameAck(sessionId=m$sessionId, wait_=FALSE)
  writeBin(base64_dec(m$data), file.path(F, sprintf("f%05d.jpg", st$k))); st$k <- st$k+1L; st$ts[st$k] <- m$metadata$timestamp })
b$Runtime$evaluate(paste0("window.__errs=[];addEventListener('error',e=>__errs.push(e.message));document.body.style.zoom='1.5';navigator.clipboard.writeText=()=>Promise.resolve();window.__say=", toJSON(say, auto_unbox=TRUE, digits=4)))
r <- b$Runtime$evaluate(paste(readLines(file.path(D, "scenario.js"), encoding="UTF-8", warn=FALSE), collapse="\n"), awaitPromise=FALSE); if (!is.null(r$exceptionDetails)) stop(toJSON(r$exceptionDetails, auto_unbox=TRUE))
t0 <- Sys.time(); while (is.null(st$out) && difftime(Sys.time(), t0, units="secs") < 600) later::run_now(0.02)
b$Page$stopScreencast(); b$close(); if (is.null(st$out$end)) stop("recording failed: ", toJSON(st$out, auto_unbox=TRUE))
ts <- st$ts[seq_len(st$k)]; z <- ts[1]
au <- lapply(st$out$log, function(l) list(id=l[[1]], at=l[[2]]-z, t0=say[[l[[1]]]]$t0, dur=say[[l[[1]]]]$dur))
write_json(list(frames=ts-z, end=st$out$end-z, audio=au), file.path(D, "timeline.json"), auto_unbox=TRUE, digits=4)
f <- function(s) sprintf("%02d:%02d:%06.3f", s%/%3600, (s%%3600)%/%60, s%%60); srt <- character()
for (i in seq_along(au)) { a <- au[[i]]; nx <- if (i < length(au)) au[[i+1]]$at else Inf; srt <- c(srt, i, paste(sub("\\.", ",", f(a$at)), "-->", sub("\\.", ",", f(min(a$at+a$dur+.4, nx)))), gsub("<[^>]+>", "", say[[a$id]]$cap), "") }
writeLines(enc2utf8(srt), file.path(D, "peace_intro.srt"), useBytes=TRUE)
cat(st$k, "frames,", round(st$out$end-z, 1), "s; page errors:", length(st$out$errors), "\n")
