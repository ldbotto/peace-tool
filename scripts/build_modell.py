#!/usr/bin/env python3
"""Write the Modell database (MGDb) estimates in data/modell/ in formats PEACE can use.

Input: data/modell/modell_source.csv, transcribed from the paper (rates per 1,000 births).
Output: modell_peace_upload.csv  one column per country, for "Paste or upload values" (rates per 10,000)
        modell_outcomePresets.json  same shape as outcomePresets in data/updates.json
"""
import csv, json, pathlib
D = pathlib.Path(__file__).resolve().parent.parent / "data" / "modell"
rows = list(csv.DictReader(open(D / "modell_source.csv", encoding="utf-8")))
use = [r for r in rows if r["peace_row"]]
x10 = lambda v: float(f"{float(v) * 10:.4g}")
places = list(dict.fromkeys(r["place"] for r in use))
outcomes = list(dict.fromkeys(r["peace_outcome"] for r in use))
val = {(r["peace_outcome"], r["place"]): x10(r["per_1000"]) for r in use}
with open(D / "modell_peace_upload.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["outcome"] + places)
    for o in outcomes:
        w.writerow([o] + [f'{val[o, p]:g}' if (o, p) in val else "" for p in places])
note = ("Non-syndromic congenital malformations (chromosomal, genetic and teratogenic syndromes excluded), "
        "live births, fetal deaths and terminations, per 10,000 births, EUROCAT registries 2000-2009. "
        "Source: Moorthie S, Blencowe H, Darlison MW, et al. J Community Genet 2018;9:387-396, Table 1. "
        "doi:10.1007/s12687-018-0384-2 (CC BY 4.0).")
json.dump({"25": {"name": "All major congenital malformations", "short": "Modell (MGDb), non-syndromic",
                  "year": "2000-2009", "note": note,
                  "values": {r["iso3"]: [x10(r["per_1000"]), x10(r["lo"]), x10(r["hi"])]
                             for r in use if r["iso3"] and r["peace_row"] == "25"}}},
          open(D / "modell_outcomePresets.json", "w", encoding="utf-8"), indent=1, ensure_ascii=False)
