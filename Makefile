# sml-mincostflow build
#
#   make            build the test binary with MLton (default)
#   make test       build + run tests under MLton
#   make test-poly  run tests under Poly/ML (use-and-run; no link step)
#   make all-tests  run the suite under both compilers
#   make example    build + run examples/demo.sml
#   make clean      remove build artifacts
#
# Layout B (dependent): own sources live in src/; sml-graph is vendored under
# lib/ and loaded first. sml-graph itself vendors sml-pqueue, so BOTH are
# vendored here -- pqueue is the transitive dependency and must load before
# graph in every build path.

MLTON   ?= mlton
POLY    ?= poly
BIN     := bin
GRAPHDIR := lib/github.com/sjqtentacles/sml-graph
PQDIR    := lib/github.com/sjqtentacles/sml-pqueue
TEST_MLB := test/sources.mlb
SRCS    := $(wildcard $(PQDIR)/* $(GRAPHDIR)/* src/* test/*.sml) $(TEST_MLB)

.PHONY: all test poly test-poly all-tests example clean

all: $(BIN)/test-mlton

example: $(BIN)/demo
	./$(BIN)/demo

$(BIN)/demo: $(SRCS) examples/demo.sml examples/sources.mlb | $(BIN)
	$(MLTON) -output $@ examples/sources.mlb

$(BIN)/test-mlton: $(SRCS) | $(BIN)
	$(MLTON) -output $@ $(TEST_MLB)

test: $(BIN)/test-mlton
	$(BIN)/test-mlton

# Poly/ML has no native .mlb support; the suite runs at top level and exits on
# its own. Load the vendored sml-pqueue first, then sml-graph (which depends on
# pqueue), then the mincostflow sources, then the test driver -- strict
# dependency order (pqueue before graph before src before tests).
poly test-poly:
	printf 'use "$(PQDIR)/pqueue.sig";\nuse "$(PQDIR)/pqueue.sml";\nuse "$(GRAPHDIR)/graph.sig";\nuse "$(GRAPHDIR)/graph.sml";\nuse "src/mincostflow.sig";\nuse "src/mincostflow.sml";\nuse "test/harness.sml";\nuse "test/support.sml";\nuse "test/test_basic.sml";\nuse "test/test_routing.sml";\nuse "test/test_target.sml";\nuse "test/test_conservation.sml";\nuse "test/test_determinism.sml";\nuse "test/entry.sml";\nuse "test/main.sml";\n' | $(POLY) -q --error-exit

all-tests: test test-poly

$(BIN):
	mkdir -p $(BIN)

clean:
	rm -f $(BIN)/test-mlton $(BIN)/demo
