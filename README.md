# PEACE – interactive app

**P**opulation **E**stimates of **A**ttributable Fraction for **C**ongenital Conditions **E**verywhere.

PEACE estimates how many cases of adverse pregnancy, perinatal, child and congenital-anomaly outcomes in a population are attributable to maternal smoking, pre-gestational diabetes and obesity (BMI ≥ 30). It also estimates how many could be prevented by reducing those exposures. This repository turns the PEACE Excel workbook (Mastroiacovo & Botto, ICBD) into a single-file web app.

## Use it

Open `peace_app.html` in any browser by double-clicking it. It needs no install and no internet connection, and can be emailed or shared as a single file.

- **Population inputs:** region, births, risk-factor prevalence with bias factor (real ÷ reported), and outcome prevalence per 10,000. Edits are kept in the browser and can be saved to or loaded from a JSON file.
- **Results by risk factor:** PAF and attributable cases with 95% CIs, and a prevention-scenario slider showing the cases prevented. Congenital anomalies and other outcomes are shown separately. Results can be exported to CSV or printed.
- **Compare risk factors:** attributable cases and PAF side by side.
- **Odds ratios & sources:** odds ratios and 95% CIs are editable, and the meta-analysis references are listed.

## Method

Levin's formula, using population exposure prevalence *p* and the odds ratio as an approximation of relative risk:

    PAF = p(RR − 1) / [1 + p(RR − 1)]
    attributable cases = PAF × prevalence × births / 10,000
    cases prevented    = expected cases × [PAF(p) − PAF(p × (1 − reduction))]

The 95% limits apply the same formula to the odds-ratio confidence limits. The app's results match the workbook's formulas exactly for all 64 risk factor × outcome pairs.

## Repository layout

| Path | What it is |
|---|---|
| `peace_app.html` | The built app (template + data). This is the file to share. |
| `src/template.html` | App code and layout, with a `/*__DATA__*/` placeholder. |
| `data/peace_data.json` | Defaults extracted from the workbook: outcome prevalence, risk-factor prevalence, odds ratios and CIs, references, FAQ. |
| `scripts/build.sh` | Rebuilds the app, optionally re-extracting the data from a workbook first. |
| `scripts/dump.R`, `scripts/extract.R` | Read the .xlsx (values and formulas) and write `peace_data.json`. |

## Rebuilding

After editing `src/template.html` or `data/peace_data.json`:

    bash scripts/build.sh

After updating the Excel workbook (same sheet layout):

    bash scripts/build.sh path/to/peace_tool_YYYY.xlsx

Re-extracting needs R with `xml2` and `jsonlite`.

## Known data issues

- Smoking → sudden infant death: the odds ratio (3.39) lies outside its own 95% CI (3.78–4.08) in the workbook. The app flags it as "check OR" and has not changed the values.

## Credits

PEACE was developed by Pierpaolo Mastroiacovo, MD (International Center on Birth Defects, Rome) and Lorenzo Botto, MD (University of Utah). Questions: icbd@icbd.org.
