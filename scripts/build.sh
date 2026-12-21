#!/usr/bin/env bash
# Rebuild peace_app.html from the PEACE Excel workbook.
#
#   scripts/build.sh path/to/peace_tool_2026_open.xlsx   # re-extract data, then build
#   scripts/build.sh                                      # build from existing data/peace_data.json
#
# Needs: bash, unzip, and R with the xml2 and jsonlite packages (only when a workbook is given).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if [ $# -ge 1 ]; then
  XLSX="$1"
  RSCRIPT="${RSCRIPT:-$(command -v Rscript || ls -d "/c/Program Files/R"/R-*/bin/Rscript.exe 2>/dev/null | tail -1)}"
  [ -n "$RSCRIPT" ] || { echo "Rscript not found; set RSCRIPT=/path/to/Rscript" >&2; exit 1; }
  TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
  unzip -q -o "$XLSX" -d "$TMP/xlsx"
  "$RSCRIPT" "$ROOT/scripts/dump.R" "$TMP/xlsx" "$TMP/dump"
  "$RSCRIPT" "$ROOT/scripts/extract.R" "$TMP/dump" "$ROOT/data/peace_data.json"
  # record which workbook the defaults came from
  NAME="$(basename "$XLSX")"
  sed -i "s/\"source\": \"[^\"]*\"/\"source\": \"$NAME\"/" "$ROOT/data/peace_data.json"
fi

# Inject the workbook data and the post-workbook corrections (data/updates.json, never overwritten
# by extraction) and the births by country (data/births.json) into the template. index.html is the copy served by GitHub Pages.
awk 'FILENAME==ARGV[1]{d=d $0 "\n"; next}
     FILENAME==ARGV[2]{u=u $0 "\n"; next}
     FILENAME==ARGV[3]{b=b $0 "\n"; next}
     /\/\*__BIRTHS__\*\//{printf "const BIRTHS = %s;\n", b; next}
     /\/\*__DATA__\*\//{printf "const DATA = %s;\n", d; next}
     /\/\*__UPDATES__\*\//{printf "const UPDATES = %s;\n", u; next} 1' \
  "$ROOT/data/peace_data.json" "$ROOT/data/updates.json" "$ROOT/data/births.json" "$ROOT/src/template.html" > "$ROOT/peace_app.html"
cp "$ROOT/peace_app.html" "$ROOT/index.html"
echo "Built $ROOT/peace_app.html and index.html"
