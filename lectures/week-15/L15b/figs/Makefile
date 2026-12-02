# Build the L15b figures to PDF (for slides), SVG (for the notebook), and PNG (preview).
# The schematics share schematic-style.tex, a copy of the L15a style (week-12 schematics), and get the dark
# screen palette from theme_svg.py. The laundering-patterns figure is a copy of what-could-be/figs, built with
# pdflatex and its own palette, without the dark palette, as in the money-laundering example.

SCHEMATICS := Fig-L15b-Paper-Day Fig-L15b-Merton Fig-L15b-Beyond-GBM Fig-L15b-Fed-Lattice Fig-L15b-Bracket \
              Fig-L15b-Order-Book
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

# The made-up growth-rate series of the beyond-GBM schematic come from beyond_gbm_series.py (a fixed-seed draw), and
# the made-up win chances of the bracket schematic come from bracket_probs.py.
Fig-L15b-Beyond-GBM-series.tex: beyond_gbm_series.py
	$(PYTHON) beyond_gbm_series.py

Fig-L15b-Beyond-GBM.pdf: Fig-L15b-Beyond-GBM-series.tex

Fig-L15b-Bracket-probs.tex: bracket_probs.py
	$(PYTHON) bracket_probs.py

Fig-L15b-Bracket.pdf: Fig-L15b-Bracket-probs.tex

# The made-up rates and chances of the Fed-lattice schematic come from fed_lattice.py, and the made-up book of the
# order-book schematic comes from order_book_walk.py. Each script checks its numbers before it writes them.
Fig-L15b-Fed-Lattice-values.tex: fed_lattice.py
	$(PYTHON) fed_lattice.py

Fig-L15b-Fed-Lattice.pdf: Fig-L15b-Fed-Lattice-values.tex

Fig-L15b-Order-Book-book.tex: order_book_walk.py
	$(PYTHON) order_book_walk.py

Fig-L15b-Order-Book.pdf: Fig-L15b-Order-Book-book.tex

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
