# Report Build Notes

This folder contains two report versions:

- `main.tex`: LaTeX report for Overleaf.
- `report.md`: Markdown version for quick local review.

## Overleaf

Upload `main.tex` and the whole `figures/` directory to a new Overleaf
project. The report includes pre-rendered vector PDF figures from
`figures/operation_flow.pdf`, `figures/system_block.pdf`,
`figures/vga_horizontal.pdf`, and `figures/valid_wave_timing.pdf`.

Set compiler:

```text
XeLaTeX
```

The LaTeX source uses `ctexart`, `graphicx`, `booktabs`, `longtable`,
`listings`, and common packages available in Overleaf TeX Live.

Before final submission, fill in:

- Name
- Student ID
- Optional demo video URL

Then compile twice so the table of contents and cross references are updated.

## Figure Sources

Source files for generated figures are kept under `figures_src/`.

Regenerate Mermaid-based PDF figures on Windows:

```powershell
cd D:/ASIC/ASIC_PROJECT_2026
$env:PUPPETEER_SKIP_DOWNLOAD='1'
npm install --prefix report/figures_src
.\report\figures_src\node_modules\.bin\mmdc.cmd -i report\figures_src\operation_flow.mmd -o report\figures\operation_flow.pdf -c report\figures_src\mermaid_theme.json -p report\figures_src\puppeteer-config.json -b transparent --pdfFit
.\report\figures_src\node_modules\.bin\mmdc.cmd -i report\figures_src\system_block.mmd -o report\figures\system_block.pdf -c report\figures_src\mermaid_theme.json -p report\figures_src\puppeteer-config.json -b transparent --pdfFit
```

Regenerate Python-generated timing PDFs:

```powershell
cd D:/ASIC/ASIC_PROJECT_2026
python report/figures_src/generate_vga_timing_pdf.py
python report/figures_src/generate_valid_wave_pdf.py
```

Only upload `figures/*.pdf` to Overleaf. `figures_src/` is for local
maintenance and does not need to be in the Overleaf project.

## Notes

The technical numbers in the report come from:

- `vivado_reports/final_summary.txt`
- `vivado_reports/02_implementation/timing_summary_impl.rpt`
- `vivado_reports/02_implementation/utilization_impl.rpt`
- `vivado_reports/02_implementation/power_impl.rpt`
- `vivado_reports/02_implementation/route_status_impl.rpt`
- `tb/README.md`

The local machine used for this task did not expose `xelatex` on PATH, so PDF
rendering was not performed locally. Overleaf XeLaTeX is the intended build
path.

If `report.pdf` is present in this folder, treat it as a previously generated
artifact unless its timestamp is newer than `main.tex`. After editing the
report, regenerate the PDF from `main.tex` in Overleaf.
