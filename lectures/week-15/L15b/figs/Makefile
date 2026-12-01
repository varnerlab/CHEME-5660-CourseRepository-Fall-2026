# Build the L15b figures to PDF (for slides), SVG (for the notebook), and PNG (preview).
# The two schematics share schematic-style.tex, a copy of the L15a style (week-12 schematics), and get the dark
# screen palette from theme_svg.py. The laundering-patterns figure is a copy of what-could-be/figs, built with
# pdflatex and its own palette, without the dark palette, as in the money-laundering example.

SCHEMATICS := Fig-L15b-Paper-Day Fig-L15b-Merton
LAUNDERING := Fig-L15b-Laundering-Patterns

XELATEX ?= xelatex
PDFLATEX ?= pdflatex
PDF2SVG ?= pdf2svg
PDFTOPPM ?= pdftoppm
PYTHON ?= python3
LATEX_FLAGS ?= -interaction=nonstopmode -halt-on-error
STYLE := schematic-style.tex

.PHONY: all clean
.DEFAULT_GOAL := all

all: $(foreach f,$(SCHEMATICS) $(LAUNDERING),$(f).pdf $(f).svg $(f).png)

# The made-up asset paths and density of the Merton schematic come from merton_paths.py (a fixed-seed draw).
Fig-L15b-Merton-paths.tex: merton_paths.py
	$(PYTHON) merton_paths.py

Fig-L15b-Merton.pdf: Fig-L15b-Merton-paths.tex

$(addsuffix .pdf,$(SCHEMATICS)): %.pdf: %.tex $(STYLE)
	$(XELATEX) $(LATEX_FLAGS) $<

# PDF conversion traces glyphs to paths, so the notebook SVG needs no fonts.
# theme_svg.py then adds the dark screen palette; the PDF keeps the light palette.
$(addsuffix .svg,$(SCHEMATICS)): %.svg: %.pdf theme_svg.py
	$(PDF2SVG) $< $@
	$(PYTHON) theme_svg.py $@

$(LAUNDERING).pdf: $(LAUNDERING).tex
	$(PDFLATEX) $(LATEX_FLAGS) $<

$(LAUNDERING).svg: $(LAUNDERING).pdf
	$(PDF2SVG) $< $@

%.png: %.pdf
	$(PDFTOPPM) -png -scale-to 2200 -singlefile $< $(@:.png=)

clean:
	$(RM) *.aux *.log *.xdv *.fls *.fdb_latexmk *.out

.PRECIOUS: %.pdf
.DELETE_ON_ERROR:
