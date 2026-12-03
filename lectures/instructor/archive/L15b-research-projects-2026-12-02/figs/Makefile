# Build the L15b figures to PDF (for slides), SVG (for the notebook), and PNG (preview).
# The schematics share schematic-style.tex, a copy of the L15a style (week-12 schematics), and get the dark
# screen palette from theme_svg.py. The laundering-patterns figure is a copy of what-could-be/figs, built with
# pdflatex and its own palette, without the dark palette, as in the money-laundering example.

SCHEMATICS := Fig-L15b-Paper-Day Fig-L15b-Merton Fig-L15b-Beyond-GBM Fig-L15b-Fed-Lattice Fig-L15b-Bracket \
              Fig-L15b-Order-Book Fig-L15b-Hidden-Attention Fig-L15b-Simulate-Event Fig-L15b-Earnings \
              Fig-L15b-Forward-Volatility Fig-L15b-Wash-Trading Fig-L15b-Capacity Fig-L15b-Bond-ETF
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

# SPY's growth rates and the paths of the beyond-GBM figure come from beyond_gbm_series.jl, which repeats the beyond-GBM
# example (run by hand: julia --startup-file=no beyond_gbm_series.jl). The 2025 Final Four of the bracket figure comes from bracket_probs.py, which reads the ratings that bracket_fit.py fits
# to Ken Massey's score files (run by hand: python3 bracket_fit.py GAMES_FILE TEAMS_FILE). The Super Bowl LX runs of
# the event-simulation figure come from nfl_game.py, which reads nflverse's play-by-play and games files (run by hand:
# python3 nfl_game.py PLAY_BY_PLAY_2025.parquet GAMES.csv).
Fig-L15b-Beyond-GBM.pdf: Fig-L15b-Beyond-GBM-series.tex

Fig-L15b-Bracket-probs.tex: bracket_probs.py Fig-L15b-Bracket-ratings.csv
	$(PYTHON) bracket_probs.py

Fig-L15b-Bracket.pdf: Fig-L15b-Bracket-probs.tex

# The rates and chances of the Fed-lattice figure come from fed_lattice.py (real prices of Dec 2, 2026), and the made-up book of the
# order-book schematic comes from order_book_walk.py. Each script checks its numbers before it writes them.
Fig-L15b-Fed-Lattice-values.tex: fed_lattice.py
	$(PYTHON) fed_lattice.py

Fig-L15b-Fed-Lattice.pdf: Fig-L15b-Fed-Lattice-values.tex

Fig-L15b-Order-Book-book.tex: order_book_walk.py
	$(PYTHON) order_book_walk.py

Fig-L15b-Order-Book.pdf: Fig-L15b-Order-Book-book.tex

# Nvidia's data center revenue and the model of its next report come from earnings_nvda.py, which reads the real
# reports in Fig-L15b-Earnings-nvda.csv. The NVDA calendar spread of the forward-volatility figure comes from
# forward_vol_nvda.py, which reads the real quotes in Fig-L15b-Forward-Volatility-quotes.csv. Each script checks
# its numbers.
Fig-L15b-Earnings-nvda.tex: earnings_nvda.py Fig-L15b-Earnings-nvda.csv
	$(PYTHON) earnings_nvda.py

Fig-L15b-Earnings.pdf: Fig-L15b-Earnings-nvda.tex

Fig-L15b-Forward-Volatility-nvda.tex: forward_vol_nvda.py Fig-L15b-Forward-Volatility-quotes.csv
	$(PYTHON) forward_vol_nvda.py

Fig-L15b-Forward-Volatility.pdf: Fig-L15b-Forward-Volatility-nvda.tex

# LQD's real closes and NAVs of March and April 2020 come from Fig-L15b-Bond-ETF-lqd.csv (sources inside).
Fig-L15b-Bond-ETF-lqd.tex: bond_etf_lqd.py Fig-L15b-Bond-ETF-lqd.csv
	$(PYTHON) bond_etf_lqd.py

Fig-L15b-Bond-ETF.pdf: Fig-L15b-Bond-ETF-lqd.tex

# The capacity figure's backtests come from capacity_sweep.jl, which runs the L15a engine (about two minutes, run by
# hand: julia --startup-file=no capacity_sweep.jl) and writes Fig-L15b-Capacity-sweep.csv.
Fig-L15b-Capacity-plot.tex: capacity_plot.py Fig-L15b-Capacity-sweep.csv
	$(PYTHON) capacity_plot.py

Fig-L15b-Capacity.pdf: Fig-L15b-Capacity-plot.tex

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
