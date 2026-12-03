# Build the L15b figures to PDF (for slides), SVG (for the notebook), and PNG (preview).
# The schematics share schematic-style.tex, a copy of the L15a style (week-12 schematics), and get the dark
# screen palette from theme_svg.py.
#
# December 2, 2026: the research-project figures moved to
# lectures/instructor/archive/L15b-research-projects-2026-12-02/figs, with their scripts and data.

SCHEMATICS := Fig-L15b-Paper-Day

XELATEX ?= xelatex
PDF2SVG ?= pdf2svg
PDFTOPPM ?= pdftoppm
PYTHON ?= python3
LATEX_FLAGS ?= -interaction=nonstopmode -halt-on-error
STYLE := schematic-style.tex

.PHONY: all clean
.DEFAULT_GOAL := all

all: $(foreach f,$(SCHEMATICS),$(f).pdf $(f).svg $(f).png)

$(addsuffix .pdf,$(SCHEMATICS)): %.pdf: %.tex $(STYLE)
	$(XELATEX) $(LATEX_FLAGS) $<

# PDF conversion traces glyphs to paths, so the notebook SVG needs no fonts.
# theme_svg.py then adds the dark screen palette; the PDF keeps the light palette.
$(addsuffix .svg,$(SCHEMATICS)): %.svg: %.pdf theme_svg.py
	$(PDF2SVG) $< $@
	$(PYTHON) theme_svg.py $@

%.png: %.pdf
	$(PDFTOPPM) -png -scale-to 2200 -singlefile $< $(@:.png=)

clean:
	$(RM) *.aux *.log *.xdv *.fls *.fdb_latexmk *.out

.PRECIOUS: %.pdf
.DELETE_ON_ERROR:
