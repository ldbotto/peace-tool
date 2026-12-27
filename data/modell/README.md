# Modell (MGDb) estimates for PEACE

Birth prevalence of congenital malformations from the Modell Global Database of Congenital Disorders (MGDb), in formats PEACE can use.

| File | Use |
|---|---|
| `modell_peace_upload.csv` | Load in PEACE: Population inputs → Paste or upload values → Upload CSV, then choose the country in the column menu. Rates per 10,000 births. |
| `modell_outcomePresets.json` | The all-malformations rates with 95% CIs, in the shape of `outcomePresets` in `data/updates.json`. Not built into the app. |
| `modell_source.csv` | The published figures (per 1,000), with notes and sources, including the rows PEACE cannot use. |

Rebuild with `python3 scripts/build_modell.py` after editing `modell_source.csv`.

## Read before use

- **Coverage:** 17 European countries and a European average. The 193-country table (March of Dimes 2006, Appendix B) and the country outputs in the UCL report (Modell et al. 2016, https://discovery.ucl.ac.uk/id/eprint/1532179/) are not included yet.
- **Only one outcome varies by country:** all malformations. Neural tube defects, heart defects and eye defects are given for the European average only.
- **Definition:** non-syndromic malformations. Chromosomal, genetic and teratogenic syndromes are excluded, so the rates are lower than the PEACE default for all major anomalies (300 per 10,000). Live births, fetal deaths from 20 weeks and terminations are included.
- **Period:** births in 2000–2009, EUROCAT full-member registries, which may cover only part of a country.
- **Under-ascertainment:** the authors suspect it in Croatia, Italy, Spain and Portugal.
- **Differences between countries** mostly reflect ascertainment, according to the authors. Do not read them as differences in risk.

## Source

Moorthie S, Blencowe H, Darlison MW, et al. Estimating the birth prevalence and pregnancy outcomes of congenital malformations worldwide. J Community Genet 2018;9:387–396. doi:10.1007/s12687-018-0384-2 (CC BY 4.0). Rates converted from per 1,000 to per 10,000.

South Africa row: Malherbe HL, et al. J Community Genet 2021;12:357–376. doi:10.1007/s12687-021-00513-8.
