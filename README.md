# PEACE – interactive app

**P**opulation **E**stimates of **A**ttributable Fraction for **C**ongenital Conditions **E**verywhere.

PEACE estimates how many cases of adverse pregnancy, perinatal, child and congenital-anomaly outcomes in a population are attributable to maternal smoking, pre-gestational diabetes and obesity (BMI ≥ 30). It also estimates how many could be prevented by reducing those exposures. This repository turns the PEACE Excel workbook (Mastroiacovo & Botto, ICBD) into a single-file web app.

## Use it

**Live app:** https://ldbotto.github.io/peace-tool/

Or open `peace_app.html` in any browser by double-clicking it. It needs no install and no internet connection, and can be emailed or shared as a single file.

- **Population inputs:** region, births, risk-factor prevalence with an optional 95% range and a bias factor (real ÷ reported), and outcome prevalence per 10,000. Edits are kept in the browser and can be saved to or loaded from a JSON file. Invalid entries are flagged next to the field and left out (results keep the last valid value), with a banner on every tab until they are fixed. A list of all values changed from the defaults links to each field. Each outcome shows which risk factors use it and can be filtered by risk factor; each default has an ⓘ showing its source. Outcome prevalences can be pasted from a spreadsheet or uploaded from a CSV template, with a preview before they are applied.
- **Results by risk factor:** PAF and attributable cases with 95% uncertainty intervals, and a prevention-scenario slider showing the cases prevented. Congenital anomalies and other outcomes are shown separately. Results can be exported to CSV or printed.
- **Shareable link:** "Copy link" (inputs and results tabs) puts the values that differ from the defaults into the page address after `#peace=`. Opening the link restores them; nothing is sent to a server, and notes are not included. If the browser already has its own edits, PEACE asks before replacing them and offers Undo. Invalid values in a link are skipped. The one-page report prints the link.
- **Country list:** choosing a country fills in its name, projected births and, where available, the smoking (Lange 2018) and obesity (WHO) estimates with their ranges. Figures typed by the user are kept, and changing country replaces only what was filled in or still at its default. Diabetes has no country estimates and stays as it was. The United States keeps the defaults, which are US birth-certificate figures for pregnant women.
- **Reset after an update:** inputs saved in a browser before the 21 December 2026 update are set aside once, so returning users start from the current defaults. A notice offers to restore or discard them. Saved files and shared links are not affected. To reset everyone again after a later update, change `RESET_ID` in `src/template.html`.
- **Whose results these are:** the results and comparison tabs open with the place name and the source of each input (births, exposure, outcome prevalence). Values still at their defaults are marked, and each item links to its field. The results tab then states the main finding in one sentence, with its uncertainty interval.
- **One-page report:** on the results tab, prints (or saves as PDF) a one-page summary for the selected risk factor. It includes the inputs and any changes from the defaults; for every outcome, ranked within its group, the odds ratio, attributable fraction and attributable cases with 95% uncertainty intervals and a small interval chart; cases prevented when a reduction is set; lettered flags (CI including 1, wide interval, common outcome, fraction only, odds ratio outside its CI or edited); short method and interpretation notes; and the citation with the access date. It is scaled to fit one US Letter or A4 page.
- **Compare risk factors:** attributable cases and PAF side by side. Opens with the outcomes that have estimates for two or more risk factors; a button shows all of them, and printing always includes all.
- **Explore the formulas:** a sandbox for seeing how exposure prevalence, relative risk and outcome frequency drive the attributable fraction. It compares Levin's formula, Levin's formula with the odds ratio converted to a relative risk (Zhang–Yu), Miettinen's case-based formula and the potential impact fraction, with the working shown step by step. It has an icon array of 100 cases, a PAF-by-prevalence chart, a clickable PAF map, worked example scenarios, and an illustration of why PAFs for several risk factors cannot be added. It does not change the population inputs.
- **Odds ratios & sources:** odds ratios and 95% CIs are editable, and the meta-analysis references are listed. Values that are not positive, a lower limit above the upper limit, and point estimates outside their own CI are flagged.

The Start tab has a 5 min 15 s introduction video, narrated and captioned, with a transcript. Its files are in `media/`, and the sources and rebuild steps are in [`video/`](video/README.md).

## Method

Levin's formula, using population exposure prevalence *p* and the relative risk RR:

    PAF = p(RR − 1) / [1 + p(RR − 1)]
    attributable cases = PAF × prevalence × births / 10,000
    PIF                = (p − p′)(RR − 1) / [1 + p(RR − 1)],  p′ = p × (1 − reduction)
    cases prevented    = PIF × expected cases

**Odds ratios converted to relative risks.** Most sources report odds ratios, which overstate the relative risk when the outcome is common. By default each odds ratio is converted with the Zhang–Yu method, RR = OR / (1 − P₀ + P₀·OR). The risk among the unexposed, P₀, is solved exactly from the inputs: (1 − p)·P₀ + p·P₁ = P, with P₁ = OR·P₀ / (1 + (OR − 1)·P₀) and P the outcome prevalence. This is a quadratic in P₀, solved in closed form. The conversion is applied to the odds ratio, its CI limits and each Monte Carlo draw, and is used for the PAF and the PIF. It changes common outcomes (for example obesity → child overweight or obesity, PAF 37.4% → 28.5% at the defaults) and leaves rare outcomes practically unchanged (under 2% relative change below 1% prevalence). Estimates whose sources report relative risks are not converted: smoking → heart defects (Lee 2013) and clefts (Little 2004), diabetes → pre-eclampsia (Duckitt 2005) and congenital anomalies (Zhang TN 2022), obesity → pre-eclampsia (Wang 2013) (`rrSources` in `data/updates.json`). The conversion is exact for unadjusted odds ratios and approximate for adjusted ones, and can give intervals that are too narrow (McNutt et al. 2003). It can be switched off on the results tab, which reproduces the workbook; the setting is saved, carried in share links, and recorded in the report and the CSV (`effect_measure_reported`, `or_to_rr_conversion`, `rr_used`, `rr_used_lo`, `rr_used_hi`).

**Uncertainty intervals.** The 95% uncertainty intervals come from a Monte Carlo simulation with 10,000 draws and a fixed seed, so the same inputs always give the same interval. In each draw:

- log(OR) ~ Normal(log OR, SE), with SE = [log(upper) − log(lower)] / (2 × 1.96) from the published 95% CI;
- if a 95% range is entered for exposure prevalence, logit(adjusted prevalence) ~ Normal, with SD derived from the range in the same way; the same prevalence draws are shared by all outcomes.

The interval is the 2.5th to 97.5th percentile of the PAF draws. Attributable cases (PAF × expected cases) and the potential impact fraction (reduction × PAF, for a proportional cut in exposure) use the same percentiles. Without a prevalence range, the interval reflects the odds ratio only and is close to the earlier method of putting the odds-ratio limits into the formula. Uncertainty in outcome prevalence and births, bias in the odds ratios and doubts about causality are not included. The CSV records the prevalence range used and the interval method for each row.

With the conversion switched off, attributable fractions and attributable cases match the workbook's formulas exactly for all 64 risk factor × outcome pairs (checked before the corrections below). Cases prevented do not: see the corrections.

## Accessibility

The app is checked with axe-core (WCAG 2.1 AA rules) on every tab, at desktop size in light and dark mode and on a phone-sized screen, with no violations. It includes:

- labels for every control, with spoken values for the sliders;
- keyboard tabs: arrow keys, Home and End;
- a skip link to the main content;
- keyboard-focusable scroll areas for tables and charts;
- colour contrast of at least 4.5:1 for text;
- touch targets of at least 24 px, or 32 px on touch screens;
- no horizontal scrolling at 390 px width;
- reduced motion when the system asks for it.

## Repository layout

| Path | What it is |
|---|---|
| `peace_app.html` | The built app (template + data). This is the file to share. |
| `index.html` | Copy of the built app, served by GitHub Pages. |
| `src/template.html` | App code and layout, with `/*__DATA__*/` and `/*__UPDATES__*/` placeholders. |
| `data/peace_data.json` | Defaults extracted from the updated workbook (`peace_tool_2026_updated.xlsx`): outcome prevalence, risk-factor prevalence, odds ratios and CIs, references, FAQ. |
| `data/updates.json` | Corrections applied on top of the workbook data (see below). |
| `data/births.json` | Projected live births by country, 2026, for the country picker (UN World Population Prospects 2024, medium scenario, with the January 2026 update for Togo; CC BY 3.0 IGO; obtained through Our World in Data). To update, replace the values and `year`. |
| `scripts/build.sh` | Rebuilds the app, optionally re-extracting the data from a workbook first. |
| `scripts/dump.R`, `scripts/extract.R` | Read the .xlsx (values and formulas) and write `peace_data.json`. |
| `scripts/update_workbook.py`, `scripts/recalc_workbook.py` | Write the corrections in `data/updates.json` back into the Excel workbook. |

## Rebuilding

After editing `src/template.html` or anything in `data/`:

    bash scripts/build.sh

After updating the Excel workbook (same sheet layout):

    bash scripts/build.sh path/to/peace_tool_YYYY.xlsx

Re-extracting needs R with `xml2` and `jsonlite`.

## Updating the Excel workbook

To bring the original workbook in line with the app:

    perl scripts/update_workbook.pl peace_tool_2026_open.xlsx peace_tool_2026_updated.xlsx

This writes the corrections below into the workbook: the eleven updated odds ratios with their references, the new default exposure prevalences and their references, the potential impact fraction for cases prevented (column AB of each risk-factor sheet), a blank region, a 0% default reduction, the renamed child outcomes, the corrected child overweight or obesity prevalence, notes on the outcomes the app leaves out or shows as a fraction only (in column H beside their references, so the reference text the app matches on is unchanged), and the text and contact-address fixes. The FAQ wording rewritten for the web app is not copied, because it refers to the app's tabs. The workbook's XML is edited directly, so formatting, images and comments are kept. Every formula's cached value is recomputed, Excel recalculates on opening, and a new "Corrections 2026" sheet lists each changed cell with its old and new value. A "Country estimates" sheet lists the births and exposure prevalences by country or region that the app offers, with their sources. The workbook uses odds ratios directly as relative risks; with the conversion switched off, the app gives the same attributable fractions and cases. On the "US example" sheet, the unsourced relative risks (1.31, 1.49) are replaced by links to the Smoking sheet's odds ratios for cleft lip with or without palate and cleft palate, and the empty cleft columns now compute attributable cases for each state and a total. A note on the sheet explains that its exposure data is smoking among women of childbearing age, so the counts are illustrative and overstate the cases attributable to smoking in pregnancy. Needs Perl (included in Git for Windows) and `unzip`. The earlier Python version (`scripts/update_workbook.py`, with `lxml`) does not include the child overweight or obesity prevalence or the "Country estimates" sheet.

The app's data is extracted from the updated workbook (`bash scripts/build.sh peace_tool_2026_updated.xlsx`). `data/updates.json` still holds every correction, and each odds-ratio update records the value it replaced (`from`), so the app still marks those rows as updated and still moves older saved inputs from superseded values to the corrected ones. Built from the updated workbook or from the original, the app shows the same data, text and results.

## Corrections to the workbook

`data/updates.json` holds changes made after extraction, so a rebuild from the workbook never undoes them. The app applies them when it loads:

- **Cases prevented:** the workbook computed cases prevented as expected cases × [PAF(p) − PAF(p′)]. That understates the cases avoided by a factor of 1 / [1 + p′(RR − 1)]: little for weak or rare exposures, more for strong common ones. The app now uses the potential impact fraction above, so a proportional reduction in exposure prevents the same proportion of attributable cases.
- **Diabetes odds ratios:** three values were the inverse of the effect of pre-pregnancy care among women who already had diabetes (Wahabi et al. 2010, 2012), not a comparison of women with and without diabetes, so they did not fit Levin's formula. Replaced with: all major congenital anomalies RR 1.99 (1.82–2.17), Zhang TN et al. *PLoS Med* 2022;19(2):e1003900, doi:10.1371/journal.pmed.1003900; preterm birth OR 3.46 (3.06–3.91) and perinatal death OR 2.94 (2.18–3.98), Gazis D et al. *J Clin Med* 2025;14(13):4789, doi:10.3390/jcm14134789.
- **Diabetes, neural tube defects and hydrocephaly (added):** the workbook had no estimates for these outcomes. Added from the same meta-analysis (Zhang TN et al. 2022, Table 3; relative risk, pre-gestational diabetes vs none): anencephaly 2.72 (2.16–3.44; 3 studies, I² 0%), spina bifida 1.89 (1.15–3.09; 8 studies, I² 71%), neural tube defects 2.74 (1.46–5.14; 6 studies, I² 76%), hydrocephaly 3.46 (1.62–7.42; 5 studies, I² 85%). Most included studies counted live births only, which may bias the neural tube defect estimates because many affected pregnancies end in termination or stillbirth. Neural tube defects include anencephaly and spina bifida, so these rows are not additive. The rows are inserted on the "Diabetes PG" sheet after all major congenital anomalies and linked to the results dashboard; files saved before the change keep their edited odds ratios.
- **Default exposure prevalence:** now from United States birth-certificate data. Smoking at any time during pregnancy 4.6% (2021; NCHS Data Brief 458), replacing 27.2%, which measured smoking before pregnancy. Pre-gestational diabetes 0.9% (2016; Deputy et al. *MMWR* 2018;67:1201–7), replacing 2.7%, which described all women aged 18–44. Obesity before pregnancy 29.0% (2019; NCHS Data Brief 392), replacing 21.3% (2009).
- **Smoking by country and region (added):** an optional menu fills the smoking prevalence and its 95% range with an estimate from Lange et al., *Lancet Glob Health* 2018;6(7):e769–e776, doi:10.1016/S2214-109X(18)30223-7 (CC BY-NC-ND 4.0): seven regional or global figures and 174 countries from appendix table A4 (`exposurePresets`). Modelled countries are marked; Iceland and Russia have no asterisk in table A4 but are among the 43 pooled countries in table A5, so they are not. Where the published lower limit is 0 only the prevalence is filled, because the intervals are computed on the log-odds scale. The studies were published 1985–2016, and the app says that the figures may overstate current smoking. The default stays 4.6%.
- **Pre-gestational diabetes by region (added):** an optional menu with pooled estimates from Chivese et al., *Diabetes Res Clin Pract* 2022;183:109049, doi:10.1016/j.diabres.2021.109049 (figure 3). Africa and Asia are left out because they rest on one or two countries. Country estimates (supplementary table 3) are not used because their intervals ignore the differences between studies. The Middle East and North Africa interval is 1.8–3.1 (text and figure 3), not 1.5–3.1 (abstract). The default stays 0.9%.
- **Child overweight or obesity (default prevalence):** 3,180 per 10,000, replacing 1,959. It is the same measure as child overweight, which includes obesity, and now has the same source (Ogden et al. *JAMA* 2014;311:806–14). The old value came from meta-analysis controls and was lower than child overweight alone. Held in `outcomeDefaults`; not yet written back to the Excel workbook.
- **Obesity by country (added):** an optional menu offers the WHO crude estimate of obesity (BMI ≥ 30) among all women aged 18+, 2024, for 199 countries (Global Health Observatory, NCD_BMI_30C, CC BY 4.0). It is never filled in automatically, because it does not describe pregnant women and may overstate obesity before pregnancy; the app, report and CSV say so or name the source. The default stays 29.0%.
- **Country picker (added):** an optional menu of 237 countries and areas fills in the name and the projected live births for 2026. Both stay editable, and any other area name and number of births can be entered. The report and CSV state when the UN figure is used.
- **Outcome rates by country (added):** choosing a country also fills in stillbirth (UN IGME, 2023, 200 countries), infant death (UN IGME, 2024, 200 countries) and preterm birth (Ohuma et al. *Lancet* 2023;402:1261–71, 2020, 103 countries), from the WHO Global Health Observatory (WHOSIS_000014, MDG_0000000001, PRETERMBIRTH_RATE; CC BY 4.0), converted to per 10,000 births and rounded to 3 significant figures (`outcomePresets` in `data/updates.json`). Values typed by the user are kept. Perinatal death has no country estimate and stays at the default, with a note. When a place is named, results that rest on a default outcome rate say so. The intervals do not include uncertainty in these rates. Perinatal deaths include stillbirths, so while the perinatal rate is the PEACE default and is not above the stillbirth rate in use, only the attributable fraction is shown (results, comparison, report and CSV).
- **Adjustment for confounding (checked December 2026):** of the 65 default estimates, 30 are unadjusted, 16 pool adjusted results where available and unadjusted results otherwise, 3 are adjusted, and 16 are not confirmed (no access to the methods, or not stated in the abstract). *Unadjusted:* Duckitt 2005, Gazis 2025 (pooled from raw counts), Simeone 2015, Torloni 2009, Molyneaux 2014, Yu 2013 (pooled from 2×2 tables), Stothard 2009, Cai 2014 (full text: "we used only crude estimates"), Little 2004 (full text: unadjusted, except three studies with only adjusted relative risks). *Mixed:* Hackshaw 2011, Zhang L 2015, Marufu 2015, Shah 2000, Zhou 2014, Zhang TN 2022, Zwink 2011. *Adjusted:* Riedel 2014 (mutually adjusted for paternal or household smoking), Wang 2013 (2.93, cohorts that adjusted for pre-eclampsia risk factors). *Not confirmed:* Castles 1999, Shobeiri 2017, Ananth 1999, Lee 2013, Zhang K 2013, Silvestri 2015, Antonopoulos 2011, Flenady 2011, Meehan 2014, Blanco 2015, Forno 2014. The one-page report and the Interpreting the estimates tab previously contradicted each other on this point.
- **Obesity and pre-eclampsia:** relative risk changed from 2.68 (2.39–3.01; cohorts that did not adjust) to 2.93 (2.58–3.33; cohorts that adjusted for pre-eclampsia risk factors), both from Wang 2013. With an adjusted relative risk Levin's formula is approximate (see Interpreting the estimates, section 2).
- **Comparison group for obesity (note added):** normal or recommended weight is the reference in Torloni 2009, Wang 2013, Molyneaux 2014, Yu 2013, Stothard 2009, Cai 2014, Blanco 2015 and Forno 2014 (22 of 25 estimates); not confirmed for Flenady 2011, Meehan 2014 and Zwink 2011. Levin's formula with two groups then overstates the PAF. The example in the app uses PAF = p₂(RR₂ − 1) / [1 + p₁(RR₁ − 1) + p₂(RR₂ − 1)], with p₂ = 29% obesity, p₁ = 25% overweight (illustrative), and the overweight odds ratios of the same papers: gestational diabetes 1.97 (Torloni 2009), converted to a relative risk, and neural tube defects 1.20 (Stothard 2009).
- **Default rates (December 2026):** once a place is chosen, the summary sentence and the "Most cases" boxes quote numbers only for outcomes with a country estimate or an entered rate. Default rates are marked in the results table, the chart of case numbers, the comparison table, the report (†) and the folic acid page. A coverage of 100% on the folic acid page is labelled a theoretical maximum.
- **Totals and parts (December 2026):** the estimates for a total and for its parts can come from different studies. Where a total would have fewer attributable cases than an outcome it includes (by default: diabetes, all major malformations below cardiovascular defects; smoking, child overweight below child obesity), only its attributable fraction is shown (`PARTS` in the template; CSV column `count_not_shown_reason`). Entered rates that put a total below its parts give a warning.
- **Text on the method (December 2026):** Explore the formulas now states that odds ratios are converted first, and loads relative risks as such. The limitations section states that the attributable fraction depends on the outcome prevalence for common outcomes. The prevention scenario is described separately for each risk factor.
- **Upload of outcome rates:** quoted cells are now read correctly with any separator. In semicolon-separated files, a default could previously replace the user's value for outcomes used by two risk factors. Rows with more columns than the header are refused.
- **Outcomes:** infertility and spontaneous abortion are left out, because they mostly occur without a birth. Ectopic pregnancy shows the attributable fraction only. The child outcomes of smoking and obesity are renamed "Child overweight", "Child obesity" and "Child overweight or obesity".
- **Diabetes → stillbirth (updated):** the workbook gave 2.90 (2.05–4.09) with no source. Replaced by Gazis D et al., J Clin Med 2025;14(13):4789 (Table 1): 2.87 (2.27–3.63), 17 studies, 207,142 pregnancies with pre-gestational diabetes, I² 90%. The reference is added to the "Diabetes PG" sheet.
- **Odds-ratio audit (December 2026):** every value not checked before was compared with its source through PubMed (abstract, or full text where open). 33 of 44 matched. Changes:
  - **Smoking → clubfoot:** 1.26 → 1.28 (1.10–1.47), and **craniosynostosis:** lower limit 1.09 → 1.03 (1.33, 1.03–1.73), both as reported by Hackshaw et al. 2011 (Hum Reprod Update 17:589–604). 1.26 was its limb-reduction estimate.
  - **Smoking → acute lymphoblastic leukaemia:** 1.10 (1.02–1.19) from Yan et al. 2015 is replaced by 0.99 (0.93–1.06), Zhou et al. PLoS One 2014;9(10):e110466. Yan's authors published a correction (Pediatr Blood Cancer 2016;63:953–4) stating that their conclusions were not reliable because studies had been counted more than once; Chunxia et al. 2019 (Medicine 98:e16454) also found no association (1.00, 0.95–1.06). Smoking now accounts for essentially no cases of this outcome; values that round to zero are shown without a minus sign.
  - **Smoking → placenta previa:** 1.58 (1.04–2.12) was attributed to Faiz & Ananth 2003, whose abstract gives no smoking estimate; 1.58 is the estimate of Castles et al. 1999. Replaced by Shobeiri & Jenabi, J Matern Fetal Neonatal Med 2017;30:2985–90: 1.42 (1.30–1.54).
  - **Obesity → maternal depression:** values unchanged (1.43 and 1.30); the reference now cites the full paper (Molyneaux et al. Obstet Gynecol 2014;123:857–67) instead of a conference abstract.
  - **Smoking → wheezing and asthma (Silvestri et al. 2015):** the reference now gives the age groups: wheezing under 6 years, wheezing or asthma at 6 years or older.
  - **Not yet verified (full text needed):** smoking → ectopic pregnancy confidence interval (Castles 1999); smoking → atrial septal, atrioventricular septal defects and patent ductus arteriosus (Lee & Lupo 2013); obesity → gestational diabetes 3.76 (Torloni 2009), stillbirth 1.63 (Flenady 2011) and anencephaly 1.39 (Stothard 2009).
- **Obesity → birth weight (Yu et al. 2013, rechecked):** macrosomia > 4,000 g held 2.08 (1.95–2.23), which is Yu's estimate for large for gestational age; it is now Yu's estimate for birth weight > 4,000 g, 2.00 (1.84–2.18) (Figure S2). Large for gestational age held 2.11 (1.97–2.27), the random-effects figure from Yu's sensitivity table (Table 1); it is now the paper's main pooled estimate, 2.08 (1.95–2.23) (abstract, Figure 4). Macrosomia ≥ 4,500 g (3.23) and child overweight or obesity (3.06) match the paper. The reference text also corrects the DOI (10.1371/journal.pone.0061627). Yu PLoS One 2013;8(4):e61627.
- **Obesity → asthma or wheezing (source confirmed):** 1.49 (1.22–1.83) is Forno et al. 2014 (Pediatrics 134:e535–46), obese vs normal-weight mothers, asthma or wheeze ever (Results, Figure 2). The abstract's 1.31 (1.16–1.49) combines overweight and obese mothers.
- **Obesity → heart-defect types (source confirmed):** the odds ratios for atrial septal defect, tetralogy of Fallot, hypoplastic left heart, coarctation of the aorta, outflow tract and conotruncal defects had no source in the workbook. All six match Cai GJ et al., Am J Obstet Gynecol 2014;211:91–117, Table 3 ("Obese", BMI ≥ 30 vs 18.5–24.9, fixed effects), the same paper as the all-heart-defects row, so the values are unchanged and the reference now says so. Salmeri et al. 2024 (Ultrasound Obstet Gynecol 64:294–307) was considered: its BMI ≥ 30 estimates for these defects are either identical to Cai (hypoplastic left heart, coarctation) or very heterogeneous (I² 88–98%, GRADE very or extremely low). Tetralogy of Fallot is the least robust estimate (no excess with moderate obesity in Cai, none with obesity class I in Persson et al. 2019).
- **Display:** estimated case counts are rounded to 2 significant figures (the CSV keeps full precision), and each odds ratio shows its source (first author, year). Every odds ratio now has a named source (see the two entries below).
- **Contact address:** `centre@icbdsr.org` replaces the workbook's old address in the FAQ and footer.
- **Smoking → sudden infant death:** the odds ratio is now 2.25 (95% CI 2.03–2.50), from Zhang K, Wang X. Maternal smoking and increased risk of sudden infant death syndrome: a meta-analysis. *Leg Med (Tokyo).* 2013;15(3):115–121. doi:10.1016/j.legalmed.2012.10.007. The workbook value (3.39, CI 3.78–4.08) lay outside its own CI. The row is marked "updated" in the odds-ratio tab.
- **Obesity exposure note:** the source text said "prevalence of smoking" where it meant obesity.
- **Spelling:** "Weezing" is corrected to "Wheezing", along with a few typos in the FAQ.
- **FAQ and page wording:** answers that described the Excel workbook now describe the web app. The FAQ (`faqRewrite` in `data/updates.json`), the Start here tab and the results labels are rewritten in neutral, academic language: "attributable to" rather than "caused by" or "due to", and no promotional or conversational phrasing.
- **Defaults:** the region starts blank (the workbook used a fictional "Republic of Loa"), and the prevention scenario starts at a 0% reduction for every risk factor.

Inputs saved before these changes that still hold the old default odds ratios, exposure prevalences or outcome prevalence pick up the new defaults automatically. Edited odds ratios in older saved files still load, matched to the right outcomes.

## Credits

PEACE · International Center on Birth Defects (ICBD), ICBDSR ([www.icbdsr.org](https://www.icbdsr.org)) · Lorenzo Botto, MD and Pierpaolo Mastroiacovo, MD, ICBD and University of Utah Pediatrics. Questions: centre@icbdsr.org.

## How to cite

Botto LD, Mastroiacovo P. PEACE: Population Estimates of Attributable Fraction for Congenital Conditions Everywhere [web application]. International Center on Birth Defects (ICBD), ICBDSR; 2027. Available at: https://ldbotto.github.io/peace-tool/. Accessed *date*.

https://ldbotto.github.io/peace-tool/ is the official version of PEACE. Copies hosted elsewhere may have been changed.
