args <- commandArgs(TRUE); d <- args[1]; out <- args[2]
suppressMessages(library(xml2))
ss <- read_xml(file.path(d,"xl/sharedStrings.xml")); ns <- xml_ns(ss)
si <- xml_find_all(ss, "d1:si", ns)
strs <- vapply(si, function(n) paste(xml_text(xml_find_all(n, ".//d1:t", ns)), collapse=""), "")
wb <- read_xml(file.path(d,"xl/workbook.xml"))
sh <- xml_find_all(wb, ".//d1:sheet", xml_ns(wb)); nm <- xml_attr(sh,"name")
rels <- read_xml(file.path(d,"xl/_rels/workbook.xml.rels"))
rr <- xml_find_all(rels, ".//d1:Relationship", xml_ns(rels))
tgt <- setNames(xml_attr(rr,"Target"), xml_attr(rr,"Id"))
rid <- sub(".*r:id=\"([^\"]+)\".*","\\1", as.character(sh))
dir.create(out, showWarnings=FALSE)
for (i in seq_along(nm)) {
  f <- file.path(d,"xl", sub("^/xl/","",tgt[[rid[i]]]))
  x <- read_xml(f); n2 <- xml_ns(x)
  cs <- xml_find_all(x, ".//d1:sheetData/d1:row/d1:c", n2)
  lines <- character(0)
  for (c in cs) {
    r <- xml_attr(c,"r"); t <- xml_attr(c,"t")
    fn <- xml_find_first(c,"d1:f",n2); vn <- xml_find_first(c,"d1:v",n2)
    v <- if (inherits(vn,"xml_missing")) NA else xml_text(vn)
    if (!is.na(t) && t=="s" && !is.na(v)) v <- strs[as.integer(v)+1]
    if (!is.na(t) && t=="inlineStr") v <- xml_text(xml_find_first(c,".//d1:t",n2))
    fo <- if (inherits(fn,"xml_missing")) "" else {
      ft <- xml_text(fn); st <- xml_attr(fn,"t"); si2 <- xml_attr(fn,"si")
      paste0(" F[", ifelse(is.na(st),"",paste0(st,si2,":")), ft, "]") }
    if (is.na(v) && fo=="") next
    lines <- c(lines, paste0(r, " = ", gsub("\n"," | ",v), fo))
  }
  writeLines(lines, file.path(out, sprintf("%02d_%s.txt", i, gsub("[^A-Za-z0-9]+","_",nm[i]))), useBytes=TRUE)
  cat(nm[i], ":", length(lines), "cells,", sum(grepl(" F\\[",lines)), "formulas\n")
}
