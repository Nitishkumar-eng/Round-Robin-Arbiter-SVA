VERILATOR ?= python3 -m verilator
PORTS ?= 1 2 3 4 5 8
SEEDS ?= 51f15ead 1badb002 deadbeef 9e3779b9 c001d00d
.DEFAULT_GOAL := check
export PORTS
.PHONY: check test synth clean validate-ports parameters
validate-ports:
	@set -f; bash scripts/ports.sh rtl $$PORTS

parameters:
	@bash tb/parameters.sh

check: test synth negative formal parameters

test:
	@set -f; bash scripts/ports.sh sim $$PORTS
	@python3 -c 'import re,sys; s=sys.argv[1:]; sys.exit(0 if s and len(s)==len(set(s)) and all(re.fullmatch("[0-9a-f]{8}",x) and int(x,16) for x in s) else "SEEDS requires distinct nonzero 8-digit lowercase hex values")' $(SEEDS)
	@mkdir -p build
	@: >build/runs.log
	@set -e; for n in $$PORTS; do \
	  $(VERILATOR) --binary --assert --trace -j 3 -GN=$$n --top tb \
	    --Mdir build/n$$n rtl/rr_arbiter.sv tb/rr_sva.sv tb/tb.sv >build/compile$$n.log; \
	  trace=+trace; \
	  for seed in $(SEEDS); do \
	    log=build/test$$n-$$seed.log; \
	    echo "Running N=$$n seed=$$seed"; \
	    build/n$$n/Vtb +seed=$$seed $$trace >$$log 2>&1 || { cat $$log; exit 1; }; \
	    grep "^PASS N=$$n seed=$$seed " $$log >>build/runs.log; \
	    tail -1 build/runs.log; \
	    trace=; \
	  done; \
	done

synth: validate-ports
	@mkdir -p build
	@: >build/cells.log
	@set -e; for n in $$PORTS; do \
	  yosys -ql build/synth$$n.log -p "read_verilog -sv rtl/rr_arbiter.sv; chparam -set N $$n rr_arbiter; synth -noabc -top rr_arbiter; check -assert; stat"; \
	  echo "N=$$n $$(grep 'Number of cells:' build/synth$$n.log | tail -1)" | tee -a build/cells.log; \
	done

clean:
	rm -rf build

.PHONY: negative
negative:
	@mkdir -p build
	@: >build/detections.log
	@$(VERILATOR) --binary --assert -j 3 --top negative --Mdir build/bad tb/rr_sva.sv tb/negative.sv >build/negative.log
	@set -e; ulimit -c 0; for p in exclusive hold fair; do \
	  if build/bad/Vnegative +$$p >build/$$p.log 2>&1; then echo "Missed $$p"; exit 1; fi; \
	  grep -q "a_$$p" build/$$p.log || { cat build/$$p.log; exit 1; }; echo "PASS detected a_$$p" | tee -a build/detections.log; \
	done

.PHONY: formal
formal: validate-ports
	@mkdir -p build
	@bash -fo pipefail -c 'bash formal/prove.sh $$PORTS | tee build/proofs.log'

.PHONY: timing
timing:
	@bash timing/sweep.sh

.PHONY: check-archive
check-archive: check
	@cat build/runs.log build/cells.log build/detections.log >build/results.log
	diff -ub reports/results.txt build/results.log
	diff -u reports/formal.txt build/proofs.log
