# Engineering Report of the proof of concept

LaTeX sources of the Engineering Report (Spanish and English). The compiled PDFs are in [`../docs/engineering-report/`](../docs/engineering-report/).

```bash
cd report
latexmk -pdf main_en.tex                 # or main_es.tex
python3 -I evidence/check_numbers.py     # recompute every figure of the report from the evidence
```

`make report-check` at the root of the repository runs the same check, and continuous integration runs it on every push.

## Evidence

Every figure of the report traces to a file of [`evidence/`](evidence/) (index in [`evidence/README.md`](evidence/README.md)), and `check_numbers.py` recomputes them. The raw captures with the real location of the field tests are not published.

The evidence index names commits such as `0b19c71` and `6370364`. They refer to the history of the original repository, [DR-VF-01](https://github.com/JavierAndresMunozAriza/Proyecto-DR-VF-01); this repository starts from a snapshot of its firmware. The report measured the firmware of commit `0b19c71`; the benchmark and cold-start builds of this snapshot were added after that commit.
