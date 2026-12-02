# pdf and latex toolchain

two report paths live on this station: html → pdf through **libreoffice headless**, and formal
documents through **xelatex + latexmk**. the shared rule for both: a clean exit code proves nothing
about the artefact — verify by measuring the rendered pdf, never by name, mtime or size.

## html → pdf (libreoffice headless)

no pandoc, weasyprint or wkhtmltopdf is installed here; libreoffice is the working converter. use an
**isolated profile** so a conversion never clashes with an open gui session (`.~lock.*` files):

```bash
libreoffice --headless -env:UserInstallation=file:///tmp/lo-report-profile \
  --convert-to pdf --outdir . report.html
```

- cjk renders cleanly with `font-family: "AR PL UMing CN", serif`; check what is installed with
  `fc-list :lang=zh` (this station has the AR PL UMing/UKai families, no Noto CJK).
- conversion goes through the `writer_web_pdf_Export` filter. success evidence is exit 0 **plus**
  the output file existing **plus** reading the pdf back to confirm no tofu boxes.

## latex packaging — what pulls what

`latexmk` is a separate distribution unit in **both** packaging worlds; a "standard texlive install"
does not guarantee it:

| world | where latexmk lives | trap |
| --- | --- | --- |
| debian/ubuntu apt | own package `latexmk` (`universe/tex`) | nothing depends on it — `texlive-latex-base/-recommended/-extra` and `texlive-xetex` do **not** pull it; a main-only server needs `add-apt-repository universe` |
| upstream tex live | `collection-binextra` only | `scheme-basic` ⇒ no latexmk; `scheme-medium`/`-full` have it; fix with `tlmgr install latexmk` |

related packaging fact: the `gbt7714` bibliography style ships in **`texlive-bibtex-extra`**, not
`texlive-lang-chinese`.

self-check the *command* separately from macro packages before building:

```bash
command -v latexmk          # build driver
kpsewhich ctex.sty          # macro tree is real
```

install lines in any build script/readme must name `latexmk` explicitly alongside the texlive
packages. for scheme-basic images provide a raw-engine fallback (≥2 engine passes for
cross-reference-heavy documents).

## latexmk staleness — three ways a build lies

1. **optional inputs never invalidate.** the `.fls` dependency table records only files the last
   successful build actually opened, so creating *or deleting* a file read via `\InputIfFileExists`
   leaves latexmk printing `All targets are up-to-date` and handing back the previous pdf — a config
   change looks silently ignored. before building, compare each optional input against the `.fls`
   in **both** directions (exists-but-not-in-fls, in-fls-but-deleted) and add `-g` on either hit.
   do not list files the build script *itself writes* in that check — they can never be `INPUT`
   entries, so every build would force `-g` and incremental builds die.
2. **exit 12 can be replayed state.** latexmk persists run state inside the build directory; a
   copied tree carries the old verdict. `gave an error in previous invocation` + `all targets
   up-to-date` is a **cache signal**, not evidence about the current source. `rm -rf build dist`
   (or `-g`/`-gg`) and rebuild before believing any error; exclude `build/` when staging scratch
   copies. piping the build into `grep`/`tail` hides this entirely — the pipeline reports the last
   stage's status.
3. **a correctly named artefact can be the wrong flavour.** when one flag switches a document
   between full and blank/handout flavours, an incremental build may re-emit the previous pdf under
   the new name (measured: the pair differed by ~1 kb — invisible by name/size/mtime). gate on three
   content metrics: white text-span count **strictly greater** in the blank set (use `>`, not "full
   must be 0" — templates may legitimately contain white elements); `pdftotext` digest **identical**
   across flavours (a colour-only mode changes no text); page count **equal**. the digest pair is
   what proves both were built from the same source.

## table and float craft

all of these compile with exit 0 and zero warnings while rendering wrong:

- **tabularx vertical centring needs two things**: `m{…}` columns from `array` *and*
  `\renewcommand{\tabularxcolumn}[1]{m{#1}}` so the `X` column is m-type too. every cell shares one
  baseline — the first line of the tallest cell — and `m{}` centres on that baseline, not the row's
  geometric middle. measured: `m{}` alone left a −10.1 mm deviation; with the renewal, ±0.2 mm.
  dropping tabularx for hand-computed `p{}` widths does not fix it.
- **`\multicolumn`'s format argument replaces the column spec including its rules** — the preamble's
  `|` is not inherited. `{c|}` on a first cell deletes the table's left border for that row. write
  back exactly the rules the cell must carry: `{|c|}` first, `{c|}` middle.
- **`>{\centering}` needs `\arraybackslash`**; a bare `\centering` inside a `p{}` cell leaks into
  the following `\hline` → `! Misplaced \noalign`. use `>{\centering\arraybackslash}` in the
  preamble, never `\centering` in the cell.
- **`\color{white}` is void inside a `table` float** — latex wraps float material in
  `\color@begingroup…\color@endgroup`, restoring the surrounding colour, so white-out answer keys
  still print black. the working pattern: wrap only the fill-in values in a `\blankval{…}` macro
  that is the identity in the normal build and `\textcolor{white}{…}` in the blank build, with the
  mode selected by a generated fragment pulled in via `\InputIfFileExists` (which interacts with
  staleness trap 1 — the build script must force the pass).
- **caption colour**: `\captionsetup{font+={\color{black}}}` dies with `! Missing \endcsname` —
  `font` keys expand inside `\csname`. use `\DeclareCaptionFont{keepblack}{\color{black}}` then
  `font+=keepblack`.
- **`\arrayrulecolor` needs `\usepackage[table]{xcolor}`** (colortbl), loaded before any package
  that pulls xcolor without the option, or you get an option clash.
- **`\topsep` set inside `\begin{center}` or a list environment is a no-op** — the glue is issued
  when the environment opens. assign it before `\begin{…}`.
- **custom reference wrappers don't check namespaces.** `\figref`/`\tabref`-style macros are
  ordinary `\newcommand`s wrapping `\ref`, so `\figref{tab:x}` compiles clean and prints the wrong
  word *and* number. after any batch reference rewrite, audit prefix-vs-namespace:

```python
labels = {m.group(1)+':'+m.group(2) for m in re.finditer(r'\\label\{(fig|tab):([^}]*)\}', src)}
for m in re.finditer(r'\\(fig|tab)ref\{(fig|tab):([^}]*)\}', src):
    if m.group(1) != m.group(2): ...        # wrong command for the label's namespace
    elif m.group(2)+':'+m.group(3) not in labels: ...   # dangling
```

  then grep the **rendered pdf text** for the caption words — not just the latex log.

## bibliography edition is the .bst filename

in `gbt7714` (bibtex implementation of GB/T 7714) the edition is decided by the **style filename**,
not by `\usepackage{gbt7714}`. the unqualified `gbt7714-numeric` tracks the package default: 2015
rules through v2.x, **2025 rules from v3.0.0** — a routine tex live upgrade silently changes what a
document renders. the year-qualified files (`gbt7714-2015-numeric`, `gbt7714-2025-numeric`, …) are
reproducible and exist from v2.2.0. any document with an edition requirement must use the
year-qualified name.

auditing a compliance claim: read `\bibliographystyle{…}`, find the installed package version
(`\ProvidesExplPackage` in `kpsewhich gbt7714.sty`), compile, and **read the generated `.bbl`
bytes** — never infer the edition from a comment, the package description (it is year-free), or a
clean exit.

## verify by measuring the rendered pdf

recipe (pymupdf; `MM = 72/25.4`):

- **column boundaries**: vertical rules are thin tall rects —
  `sorted({round(r['rect'].x0/MM,1) for r in page.get_drawings() if r['rect'].width<3 and r['rect'].height>25})`;
  consecutive pairs are column intervals, centre = `(a+b)/2`.
- **text centre from spans, not blocks**: `get_text('dict')` → blocks → lines → spans, then
  `(sp['bbox'][0]+sp['bbox'][2])/2/MM`. `get_text('blocks')` merges a whole table row into one
  block, so a single cell's text "goes missing".
- **rule integrity**: group thin tall rects by row `y0`; a row whose x-set is smaller than the full
  boundary list has lost rules (this catches `\multicolumn` regressions).
- **vertical fit**: `max(b[3] for b in page.get_text('blocks'))/MM` against the type-area bottom.
- **visual confirmation**: `pdftoppm -png -r 110 -f 1 -l 1 out.pdf ./.page1`, read the png, then
  delete it — a stray render inside a source tree gets shipped in the deliverable.

measurement caveats:

- reported font sizes run ~0.4% below requested (36 pt reads 35.87) with some cjk otfs — compare
  with a tolerance (±0.35 pt), never `==`.
- an xetex pdf gives **one block per line**, so grouping line `y0`s by block number to measure line
  pitch yields zero gaps and silently passes. filter by exact font + expected size, and treat
  **0 samples as a failure**.
- a word-count gate over `pdftotext` **also counts text baked into `\includegraphics` figures** —
  an included svg→pdf carries its labels into the same text layer (measured: 567 of 3240 counted
  cjk chars were diagram annotations). read each figure's own pdf, subtract its count, print
  **net / deducted / gross** and gate on net. two extractors disagree slightly on the *same* pdf
  (pdftotext 3240 vs pymupdf 3237) — pin one extraction library per measurement.
- a docx's render is not one authoritative geometry: libreoffice resolves `w:firstLineChars`
  against the *docDefaults* size, word against the paragraph run's size. when they disagree, take
  the absolute `w:firstLine` twips value. (`w:sz` is half-points; `docGrid linePitch=312` twips =
  15.6 pt is word's single-line height for 12 pt — the 1.3 ratio behind "1.25× line spacing".)

## inspect versions and paths

```bash
libreoffice --version
command -v latexmk && latexmk --version | head -1
kpsewhich ctex.sty gbt7714.sty
fc-list :lang=zh | head -5
python3 -c 'import fitz; print(fitz.__doc__)'
```
