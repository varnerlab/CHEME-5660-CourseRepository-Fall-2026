TEXFILE := CHEME-5660-L15b-Slides-Fall-2026.tex
PDF := $(TEXFILE:.tex=.pdf)
STEM := $(basename $(TEXFILE))

# The key results deck: one slide for each key result of the course.
KEYTEX := CHEME-5660-L15b-Key-Results-Slides-Fall-2026.tex
KEYPDF := $(KEYTEX:.tex=.pdf)
KEYSTEM := $(basename $(KEYTEX))

LATEXMK ?= latexmk
LATEX_FLAGS ?= -interaction=nonstopmode -halt-on-error

STYLE := ../../../templates/vnslides.sty

.DEFAULT_GOAL := slides

.PHONY: slides clean distclean

slides: $(PDF) $(KEYPDF)

$(PDF): $(TEXFILE) vnslides.sty $(STYLE)
	$(LATEXMK) -xelatex $(LATEX_FLAGS) $(TEXFILE)

$(KEYPDF): $(KEYTEX) vnslides.sty $(STYLE)
	$(LATEXMK) -xelatex $(LATEX_FLAGS) $(KEYTEX)

clean:
	$(LATEXMK) -c $(TEXFILE) $(KEYTEX)
	$(RM) $(STEM).nav $(STEM).snm $(STEM).vrb $(KEYSTEM).nav $(KEYSTEM).snm $(KEYSTEM).vrb $(KEYSTEM).toc

distclean: clean
	$(RM) $(PDF) $(KEYPDF)
