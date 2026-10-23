PY ?= python3

.PHONY: install test smoke reproduce-batch reproduce-dom reproduce-groundtruth reproduce-tx reproduce all

install:            ## pip install -e . plus test dependencies
	$(PY) -m pip install -e . -r requirements.txt

test:               ## unit + regression tests (~10 s)
	$(PY) -m pytest -q

smoke:              ## 30-second demo on the synthetic examples
	$(PY) -m ercaudit batch analyze examples/batch/compliant.sol || true
	$(PY) -m ercaudit batch analyze examples/batch/vuln_missing_access_control.sol || true
	$(PY) -m ercaudit batch analyze examples/batch --jobs 4
	$(PY) -m ercaudit dom analyze examples/domain --output-json /tmp/dom.json --output-summary /tmp/dom_summary.json

reproduce-batch:    ## Tables IV/V analogues + agreement with stored results + runtime (~1.5 min)
	$(PY) scripts/reproduce_batchaudit.py --jobs 8 --timing

reproduce-groundtruth:  ## confusion matrix on the 941 labelled contracts
	$(PY) -m ercaudit batch evaluate --ground-truth data/ground_truth/batchaudit/ground_truth.json \
	      --sources data/ground_truth/batchaudit/sources

reproduce-tx:       ## transaction validator vs the stored analysis of 1,094 transactions
	$(PY) scripts/reproduce_txaudit.py

reproduce-dom:      ## Table II rebuild + DomAudit on the shipped samples
	$(PY) scripts/reproduce_domaudit.py

reproduce: reproduce-batch reproduce-groundtruth reproduce-tx reproduce-dom

all: install test smoke reproduce
