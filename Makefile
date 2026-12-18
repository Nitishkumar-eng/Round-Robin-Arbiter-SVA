VERILATOR ?= python3 -m verilator
PORTS ?= 1 2 3 4 5 8
.PHONY: check test synth clean
check: test synth negative

test:
	@mkdir -p build
	@set -e; for n in $(PORTS); do \
	  $(VERILATOR) --binary --assert --trace -j 3 -GN=$$n --top tb \
	    --Mdir build/n$$n rtl/rr_arbiter.sv tb/rr_sva.sv tb/tb.sv >build/compile$$n.log; \
	  build/n$$n/Vtb +trace >build/test$$n.log; grep '^PASS' build/test$$n.log; \
	done

synth:
	@mkdir -p build
	@set -e; for n in $(PORTS); do \
	  yosys -ql build/synth$$n.log -p "read_verilog -sv rtl/rr_arbiter.sv; chparam -set N $$n rr_arbiter; synth -noabc -top rr_arbiter; check -assert; stat"; \
	  echo "N=$$n $$(grep 'Number of cells:' build/synth$$n.log | tail -1)"; \
	done

clean:
	rm -rf build

.PHONY: negative
negative:
	@mkdir -p build
	@$(VERILATOR) --binary --assert -j 3 --top negative --Mdir build/bad tb/rr_sva.sv tb/negative.sv >build/negative.log
	@set -e; ulimit -c 0; for p in exclusive hold fair; do \
	  if build/bad/Vnegative +$$p >build/$$p.log 2>&1; then echo "Missed $$p"; exit 1; fi; \
	  grep -q "a_$$p" build/$$p.log || { cat build/$$p.log; exit 1; }; echo "PASS detected a_$$p"; \
	done
