# Builds the five research-project decks: every CHEME-5660-L15b-Projects-*.tex in this folder. The figures come
# from ../figs (make there first). LaTeX runs in this folder, so the shared style is three folders up.
TEXFILES := $(wildcard CHEME-5660-L15b-Projects-*.tex)
PDFS := $(TEXFILES:.tex=.pdf)

LATEXMK ?= latexmk
LATEX_FLAGS ?= -interaction=nonstopmode -halt-on-error

STYLE := ../../../templates/vnslides.sty

.DEFAULT_GOAL := slides

.PHONY: slides clean distclean

slides: $(PDFS)

$(PDFS): %.pdf: %.tex vnslides.sty $(STYLE) $(wildcard ../figs/Fig-L15b-*.pdf)
	$(LATEXMK) -xelatex $(LATEX_FLAGS) $<

clean:
	for f in $(TEXFILES); do $(LATEXMK) -c $$f; done
	$(RM) *.nav *.snm *.vrb *.xdv

distclean: clean
	$(RM) $(PDFS)
