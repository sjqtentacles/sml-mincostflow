# sml-mincostflow

Minimum-cost maximum-flow (min-cost max-flow) in pure Standard ML: a flow
network where every directed edge carries **both** an integer capacity **and** a
per-unit integer cost, solved by successive shortest augmenting paths. It
computes the maximum flow value from a source to a sink and, among all maximum
flows, one of **minimum total cost** — plus the cheapest way to route a smaller
target, and the resulting per-edge flows. Built on top of
[`sml-graph`](https://github.com/sjqtentacles/sml-graph) (vendored, with
[`sml-pqueue`](https://github.com/sjqtentacles/sml-pqueue) nested under it). No
FFI, no external dependencies at runtime, and **deterministic**, byte-identically
under both [MLton](http://mlton.org/) and [Poly/ML](https://www.polyml.org/).

[![CI](https://github.com/sjqtentacles/sml-mincostflow/actions/workflows/ci.yml/badge.svg)](https://github.com/sjqtentacles/sml-mincostflow/actions/workflows/ci.yml)

## The cost-aware extension of sml-graph's max-flow

The vendored `sml-graph` already provides **plain maximum flow**
(`Graph.maxFlow`, Edmonds-Karp over `real` capacities, no cost dimension).
`sml-mincostflow` does **not** reimplement or duplicate that. It adds the second,
**cost** coordinate to every edge: each edge has a capacity *and* a per-unit
cost, and the goal is the maximum flow of *minimum total cost*. The two libraries
solve different problems and share only the integer-vertex, ascending-id
tie-break conventions; the network is held in this library's own all-integer
residual representation because `Graph`'s edges are `real`-weighted and carry no
cost.

## Status

- 46 assertions, green on MLton and Poly/ML.
- Basis-library + vendored `sml-graph` (with `sml-pqueue` nested) only;
  deterministic across compilers, all-integer arithmetic.
- Vendors `sml-graph` (Layout B) under
  `lib/github.com/sjqtentacles/sml-graph/`, which itself vendors `sml-pqueue`
  under `lib/github.com/sjqtentacles/sml-pqueue/` — so the repo builds
  standalone, transitive dependency included.

## Purity

No FFI, no IO inside the library, no wall-clock, no ambient randomness, and no
threads. The result is a pure function of the network and the
`{source, sink}`/`target` arguments: the same edges always produce the same
`{flow, cost}` and the same per-edge flows across runs, machines, and compilers
— the test suite and the demo are byte-identical under MLton and Poly/ML.
Everything is exact `int` arithmetic (capacities, costs, flow values, total
costs), so every assertion compares integers exactly; there is no floating
point and no tolerance anywhere.

## Install

With [`smlpkg`](https://github.com/diku-dk/smlpkg):

```
smlpkg add github.com/sjqtentacles/sml-mincostflow
smlpkg sync
```

Include the MLB from your own (it pulls in the vendored `sml-graph`, which in
turn pulls in the nested `sml-pqueue`):

```
local
  $(SML_LIB)/basis/basis.mlb
  lib/github.com/sjqtentacles/sml-mincostflow/... (via smlpkg)
in
  ...
end
```

This brings `structure MinCostFlow` (and the vendored `Graph` / pairing-heap
`PQUEUE`) into scope.

## Quick start

```sml
(* two disjoint source->sink paths, a cheap one and a dear one *)
val net =
  let
    val g = MinCostFlow.make 4
    val g = MinCostFlow.addEdge g {from = 0, to = 1, cap = 2, cost = 1}
    val g = MinCostFlow.addEdge g {from = 1, to = 3, cap = 2, cost = 1}
    val g = MinCostFlow.addEdge g {from = 0, to = 2, cap = 2, cost = 3}
    val g = MinCostFlow.addEdge g {from = 2, to = 3, cap = 2, cost = 3}
  in g end

(* max flow value, and the cheapest cost achieving it *)
val {flow, cost} = MinCostFlow.minCostMaxFlow net {source = 0, sink = 3}
(* flow = 4, cost = 16  (2 units down each path) *)

(* cheapest way to send just 3 units: fill the cheap path first *)
val some = MinCostFlow.minCostFlow net {source = 0, sink = 3, target = 3}
(* SOME {flow = 3, cost = 10} *)

(* asking for more than the network can carry is infeasible *)
val none = MinCostFlow.minCostFlow net {source = 0, sink = 3, target = 5}
(* NONE *)
```

## API (`signature MIN_COST_FLOW`)

```sml
type t
exception MinCostFlow of string

type edgeFlow = { from : int, to : int, cap : int, cost : int, flow : int }

val make           : int -> t
val numNodes       : t -> int
val addEdge        : t -> {from : int, to : int, cap : int, cost : int} -> t
val minCostMaxFlow : t -> {source : int, sink : int} -> {flow : int, cost : int}
val minCostFlow    : t -> {source : int, sink : int, target : int}
                     -> {flow : int, cost : int} option
val edgeFlows      : t -> {source : int, sink : int} -> edgeFlow list
```

- **`make n`** is the network on vertices `0..n-1` with no edges (`n >= 0`).
- **`addEdge`** adds a directed edge with non-negative `cap` and `cost`;
  parallel edges between the same ordered pair are kept and their capacities
  add (exactly like `Graph.maxFlow`).
- **`minCostMaxFlow {source, sink}`** returns the maximum flow `value` together
  with the **minimum** total cost achieving that value. `{flow = 0, cost = 0}`
  when `source = sink` or the sink is unreachable.
- **`minCostFlow {source, sink, target}`** sends up to `target` units at minimum
  cost: `SOME {flow = target, cost}` when the network can carry at least
  `target` units, `NONE` when `target` exceeds the max flow value (infeasible).
  `target = 0` gives `SOME {flow = 0, cost = 0}`.
- **`edgeFlows {source, sink}`** returns the per-edge flows of a min-cost max
  flow, in ascending `(from, to)` order, with `0 <= flow <= cap` on each edge,
  conservation at every non-source/sink node, and `sum (flow * cost) = cost`.

Out-of-range vertices, negative capacities/costs, or a negative `target` raise
`MinCostFlow`. So does a flow value or total cost that does not fit `int`
(`MinCostFlow "integer overflow"`).

### Conventions & algorithm

- **Successive shortest paths.** Each phase finds a minimum-**cost** source→sink
  path in the residual graph and pushes its bottleneck capacity. Residual
  (backward) arcs carry negative cost, so the path search must admit negative
  edge costs: this uses **SPFA** (the queue-based Bellman-Ford relaxation),
  which needs no vertex potentials. Input costs are non-negative, so the
  residual graph never has a negative-cost cycle and the search returns true
  shortest paths; augmenting along them preserves the min-cost-at-current-value
  invariant, so when no augmenting path remains the flow is a min-cost max flow.
- **Determinism.** Augmenting paths break ties by the ascending-vertex-id rule
  inherited from `sml-graph`, and `edgeFlows` lists edges in ascending
  `(from, to)` order, so every result that fits `int` is identical across runs
  and compilers.
- **Portability.** All arithmetic is integer. Any capacities and costs that fit
  `int` are accepted; path costs, the flow value and the total cost are summed
  in `IntInf`. The returned flow value and total cost must each fit `int`, which
  is 32-bit under MLton and wider under Poly/ML. The code uses ASCII `-` for negation throughout and
  avoids `ListMergeSort`.

## Build & test

```
make test        # MLton
make test-poly   # Poly/ML
make all-tests   # both
make example     # build + run examples/demo.sml
make clean
```

Both compilers run the same strict-TDD suite (46 assertions), pinned to
hand-computed reference values on small hand-built networks:

- **known min-cost max flow** — on a two-path network the max-flow value is 4
  and its minimum cost is exactly 16; degenerate cases (`source = sink`,
  unreachable sink, single edge) check out;
- **cheapest of equal-flow routings** — a network whose max flow can be carried
  two ways picks the cheaper cost (9, not the naive 12), and parallel arcs use
  the cheap thin arc before the dear fat one;
- **target flow** — sending exactly `k` units returns the cheapest cost for
  every `k` up to the max flow, and a target above the max flow returns `NONE`;
- **flow conservation** — the reported per-edge flows stay within capacity, are
  conserved at every interior node, carry the flow value out of the source and
  into the sink, and reconcile with the reported total cost;
- **large values** — capacities and costs up to `Int.maxInt`, and the error for a
  flow value or total cost that does not fit `int`;
- **determinism** — repeated calls agree, the answer is independent of
  edge-insertion order, and `edgeFlows` is reproduced identically.

## Vendoring

This library depends on
[`sml-graph`](https://github.com/sjqtentacles/sml-graph), whose sources are
vendored verbatim under `lib/github.com/sjqtentacles/sml-graph/`
(`graph.sig`, `graph.sml`, `sml-graph.mlb`, `sources.mlb`). `sml-graph` itself
depends on [`sml-pqueue`](https://github.com/sjqtentacles/sml-pqueue), so that
**transitive** dependency is vendored too, nested under
`lib/github.com/sjqtentacles/sml-pqueue/` (`pqueue.sig`, `pqueue.sml`,
`sources.mlb`, `pqueue.mlb`). The vendored `sml-graph/sources.mlb` references
`../sml-pqueue/sources.mlb`, so the nested copy is found automatically — exactly
the internal path the standalone `sml-graph` uses.

Both build paths load the dependencies in strict order, **pqueue before graph
before our sources**:

- **MLton**: `src/mincostflow.mlb` pulls in
  `../lib/github.com/sjqtentacles/sml-graph/sources.mlb`, which itself pulls in
  `../sml-pqueue/sources.mlb` first, then `graph.sig`/`graph.sml`, then
  `mincostflow.sig`/`mincostflow.sml`.
- **Poly/ML** (no native `.mlb`): the `make test-poly` `use`-chain loads
  `pqueue.sig`, `pqueue.sml`, then `graph.sig`, `graph.sml`, then the
  mincostflow sources, then the test driver.

`sml.pkg` records `github.com/sjqtentacles/sml-graph` in its `require` block
(graph's own `require` of `sml-pqueue` is satisfied by the nested vendored copy)
so `smlpkg sync` can refresh it.

## Example

`make example` builds a small two-stage distribution network and prints the
min-cost max flow, the cheapest cost for several smaller targets, and the
per-edge flows (output is byte-identical under MLton and Poly/ML):

```
=== sml-mincostflow demo ======================================

Network on 6 nodes (source = 0, sink = 5).
Each edge has a capacity AND a per-unit cost -- the cost-aware
extension of sml-graph's plain max-flow.

Minimum-cost maximum flow:
  max flow value   = 6 units
  minimum total cost = 26

Cheapest way to send a smaller target (minCostFlow):
  target 1 units -> cost 4
  target 2 units -> cost 8
  target 3 units -> cost 12
  target 4 units -> cost 16
  target 5 units -> cost 21
  target 99 units -> infeasible

Per-edge flows of the min-cost max flow (from -> to: flow/cap, cost):
  0 -> 1:  4/4  @ cost 1
  0 -> 2:  2/2  @ cost 2
  1 -> 3:  2/2  @ cost 1
  1 -> 4:  2/2  @ cost 3
  2 -> 4:  2/3  @ cost 1
  3 -> 5:  2/3  @ cost 2
  4 -> 5:  4/4  @ cost 1

===============================================================
```

### Poly/ML note

CI builds Poly/ML 5.9.1 from source rather than using the Ubuntu package
(Poly/ML 5.7.1), whose X86 code generator crashes (`asGenReg raised while
compiling`) on some code. See `.github/workflows/ci.yml`.

## License

MIT — see [LICENSE](LICENSE).
