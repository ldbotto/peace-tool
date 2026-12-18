# PEACE – interactive app

**P**opulation **E**stimates of **A**ttributable Fraction for **C**ongenital Conditions **E**verywhere.

PEACE estimates how many cases of adverse pregnancy, perinatal, child and congenital-anomaly outcomes in a population are attributable to maternal smoking, pre-gestational diabetes and obesity (BMI ≥ 30). It also estimates how many could be prevented by reducing those exposures. This repository turns the PEACE Excel workbook (Mastroiacovo & Botto, ICBD) into a single-file web app.

## Use it

**Live app:** https://ldbotto.github.io/peace-tool/

Or open `peace_app.html` in any browser by double-clicking it. It needs no install and no internet connection, and can be emailed or shared as a single file.

- **Population inputs:** region, births, risk-factor prevalence with bias factor (real ÷ reported), and outcome prevalence per 10,000. Edits are kept in the browser and can be saved to or loaded from a JSON file.
- **Results by risk factor:** PAF and attributable cases with 95% CIs, and a prevention-scenario slider showing the cases prevented. Congenital anomalies and other outcomes are shown separately. Results can be exported to CSV or printed.
- **Compare risk factors:** attributable cases and PAF side by side.
- **Odds ratios & sources:** odds ratios and 95% CIs are editable, and the meta-analysis references are listed.

## Method

Levin's formula, using population exposure prevalence *p* and the odds ratio as an approximation of relative risk:

    PAF = p(RR − 1) / [1 + p(RR − 1)]
    attributable cases = PAF × prevalence × births / 10,000
    cases prevented    = expected cases × [PAF(p) − PAF(p × (1 − reduction))]

The 95% limits apply the same formula to the odds-ratio confidence limits. The app's results match the workbook's formulas exactly for all 64 risk factor × outcome pairs (checked before the corrections below).

## Repository layout

| Path | What it is |
|---|---|
| `peace_app.html` | The built app (template + data). This is the file to share. |
| `index.html` | Copy of the built app, served by GitHub Pages. |
| `src/template.html` | App code and layout, with `/*__DATA__*/` and `/*__UPDATES__*/` placeholders. |
| `data/peace_data.json` | Defaults extracted from the workbook: outcome prevalence, risk-factor prevalence, odds ratios and CIs, references, FAQ. |
| `data/updates.json` | Corrections applied on top of the workbook data (see below). |
| `scripts/build.sh` | Rebuilds the app, optionally re-extracting the data from a workbook first. |
| `scripts/dump.R`, `scripts/extract.R` | Read the .xlsx (values and formulas) and write `peace_data.json`. |

## Rebuilding

After editing `src/template.html` or anything in `data/`:

    bash scripts/build.sh

After updating the Excel workbook (same sheet layout):

    bash scripts/build.sh path/to/peace_tool_YYYY.xlsx

Re-extracting needs R with `xml2` and `jsonlite`.

## Corrections to the workbook

`data/updates.json` holds changes made after extraction, so a rebuild from the workbook never undoes them. The app applies them when it loads:

- **Contact address:** `centre@icbdsr.org` replaces the workbook's old address in the FAQ and footer.
- **Smoking → sudden infant death:** the odds ratio is now 2.25 (95% CI 2.03–2.50), from Zhang K, Wang X. Maternal smoking and increased risk of sudden infant death syndrome: a meta-analysis. *Leg Med (Tokyo).* 2013;15(3):115–121. doi:10.1016/j.legalmed.2012.10.007. The workbook value (3.39, CI 3.78–4.08) lay outside its own CI. The row is marked "updated" in the odds-ratio tab.
- **Obesity exposure note:** the source text said "prevalence of smoking" where it meant obesity.
- **Spelling:** "Weezing" is corrected to "Wheezing", along with a few typos in the FAQ.
- **FAQ:** answers that described the Excel workbook (worksheets, dashboards, cell comments) now describe the web app.
- **Defaults:** the region starts blank (the workbook used a fictional "Republic of Loa"), and the prevention scenario starts at a 0% reduction for every risk factor.

Inputs saved before this change that still hold the old sudden-infant-death values pick up the new defaults automatically.

## Credits

PEACE · International Center on Birth Defects (ICBD), ICBDSR ([www.icbdsr.org](https://www.icbdsr.org)) · Lorenzo Botto, MD and Pierpaolo Mastroiacovo, MD, ICBD and University of Utah Pediatrics. Questions: centre@icbdsr.org.

## How to cite

Botto LD, Mastroiacovo P. PEACE: Population Estimates of Attributable Fraction for Congenital Conditions Everywhere [web application]. International Center on Birth Defects (ICBD), ICBDSR; 2027. Available at: https://ldbotto.github.io/peace-tool/. Accessed *date*.

https://ldbotto.github.io/peace-tool/ is the official version of PEACE. Copies hosted elsewhere may have been changed.
