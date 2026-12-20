args <- commandArgs(TRUE); dd <- args[1]; out <- args[2]
suppressMessages(library(jsonlite))
rd <- function(f) { l <- readLines(file.path(dd,f), encoding="UTF-8", warn=FALSE)
  m <- regmatches(l, regexec("^([A-Z]+)([0-9]+) = (.*?)( F\\[(.*)\\])?$", l))
  do.call(rbind, lapply(m, function(x) data.frame(col=x[2], row=as.integer(x[3]), v=x[4], f=x[6], stringsAsFactors=FALSE))) }
get <- function(d, c, r) { x <- d$v[d$col==c & d$row==r]; if (length(x)) trimws(x) else NA }
getf <- function(d, c, r) { x <- d$f[d$col==c & d$row==r]; if (length(x)) x else NA }
cl <- function(s) trimws(gsub("\\s*\\|\\s*", " ", s))
de <- rd("02_data_entry_DASHBOARD.txt")
outs <- lapply(8:59, function(r) list(row=r, name=cl(get(de,"A",r)), prev=as.numeric(get(de,"B",r))))
outNotes <- vapply(62:93, function(r) cl(get(de,"A",r)), "")
sheets <- list(
  list(id="smoking", file="04_Smoking.txt", deRow=8, label="Smoking"),
  list(id="diabetes", file="05_Diabetes_PG.txt", deRow=9, label="Pre-gestational diabetes (type 1 or 2)"),
  list(id="obesity", file="06_BMI_30.txt", deRow=10, label="Obesity (BMI \u2265 30)"))
rfs <- lapply(sheets, function(s) {
  d <- rd(s$file)
  # outcome rows: from row 9 while column B links to the data entry dashboard; references follow the
  # "Reference(s) for ..." heading
  r <- 9; while (!is.na(getf(d,"B",r)) && grepl("data entry DASHBOARD'!B", getf(d,"B",r))) r <- r + 1
  s$rows <- 9:(r-1)
  hd <- d$row[d$col=="A" & d$row>=r & grepl("^Reference", trimws(d$v))]
  s$refStart <- min(hd) + 1
  rows <- lapply(s$rows, function(r) {
    f <- getf(d,"B",r); der <- as.integer(sub(".*!B","",f))
    list(label=cl(get(d,"A",r)), deRow=der, or=as.numeric(get(d,"D",r)), lo=as.numeric(get(d,"F",r)), hi=as.numeric(get(d,"H",r)),
         xl_paf=as.numeric(get(d,"M",r)), xl_att=as.numeric(get(d,"T",r)), xl_prev=as.numeric(get(d,"AB",r))) })
  refs <- d[d$col=="A" & d$row>=s$refStart & d$row<=80, ]
  list(id=s$id, label=s$label, name=cl(get(de,"D",s$deRow)), prev=as.numeric(get(de,"E",s$deRow)), bias=as.numeric(get(de,"F",s$deRow)),
       reduction=as.numeric(get(d,"AA",6)), exposureRef=cl(get(de,"A",54+s$deRow)),
       rows=rows, refs=vapply(refs$v, cl, "", USE.NAMES=FALSE)) })
fq <- rd("01_Frequently_Asked_Questions.txt")
faq <- lapply(3:21, function(r) list(q=cl(get(fq,"A",r)), a=get(fq,"B",r)))
faq <- Filter(function(x) !is.na(x$q), faq)
res <- list(source="peace_tool_2026_open.xlsx", region=get(de,"B",4), births=as.numeric(get(de,"B",5)),
            outcomes=outs, outcomeRefs=outNotes, riskFactors=rfs, faq=faq)
writeLines(toJSON(res, auto_unbox=TRUE, digits=NA, pretty=TRUE), out, useBytes=TRUE)
for (s in rfs) cat(s$id, s$prev, s$reduction, length(s$rows), "rows,", length(s$refs), "refs; deRows:", paste(sapply(s$rows,`[[`,"deRow"),collapse=","), "\n")
