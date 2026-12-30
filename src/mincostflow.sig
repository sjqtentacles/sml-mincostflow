(* mincostflow.sig

   Minimum-cost maximum-flow (min-cost max-flow) over an integer-vertex flow
   network: each directed edge carries a non-negative integer `cap`acity AND a
   per-unit integer `cost`. The task is to find a maximum-value flow from a
   source to a sink and, among all maximum flows, one of minimum total cost
   (cost = sum over edges of flow_e * cost_e).

   Relationship to sml-graph
   -------------------------
   This library is the COST-aware extension of the plain maximum-flow already
   provided by the vendored `sml-graph` (`Graph.maxFlow`, Edmonds-Karp on
   `real` capacities, no cost dimension). sml-mincostflow does NOT reimplement
   that: it adds the second, cost coordinate to every edge and solves the
   harder min-cost objective with successive shortest augmenting paths. It is
   built on top of `sml-graph` (vendored, with `sml-pqueue` nested under it) and
   reuses that library's integer-vertex / deterministic-tie-break conventions;
   the network is held in this library's own integer residual representation
   because `Graph` edges are `real`-weighted and single-valued.

   Representation and conventions
   ------------------------------
   A network has a fixed vertex set `{0, 1, ..., n-1}` (the order `n` is fixed
   by `make`). Edges are directed; parallel edges between the same ordered pair
   are permitted and retained (their capacities add, exactly like
   `Graph.maxFlow`). Both endpoints must be in range. Capacities and costs must
   be non-negative (costs are per unit; the solver assumes non-negative input
   costs so that the residual network has no negative cycle).

   Determinism: augmenting paths are chosen by a shortest-cost search with the
   ascending-vertex-id tie-break inherited from sml-graph, and `edgeFlows`
   reports edges in ascending `(from, to)` order, so every result that fits
   `int` is identical across runs, machines, and compilers.

   Portability: all arithmetic is integer. Any capacities and costs that fit
   `int` are accepted; sums are kept in `IntInf`. The flow value and the total
   cost that are returned must each fit `int`, which is 32-bit under MLton and
   wider under Poly/ML.

   Errors: `make` raises `MinCostFlow` on a negative vertex count; `addEdge`
   raises it on an out-of-range endpoint or a negative capacity/cost; the
   solver routines raise it on an out-of-range source/sink, and `minCostMaxFlow`
   and `minCostFlow` raise `MinCostFlow "integer overflow"` when the flow value
   or the total cost does not fit `int` (`Overflow` is never raised). *)

signature MIN_COST_FLOW =
sig
  type t

  exception MinCostFlow of string

  (* A reported per-edge flow: the original edge (`from`, `to`, `cap`, `cost`)
     together with the integer `flow` assigned to it (0 <= flow <= cap). Edges
     are listed in ascending (from, to) order, parallel edges grouped. *)
  type edgeFlow = { from : int, to : int, cap : int, cost : int, flow : int }

  (* `make n` is the network on vertices 0..n-1 with no edges. Raises
     `MinCostFlow` if n < 0. *)
  val make     : int -> t

  (* Number of vertices. *)
  val numNodes : t -> int

  (* Add a directed edge `from -> to` with the given capacity and per-unit
     cost. Raises `MinCostFlow` on an out-of-range endpoint, a negative
     capacity, or a negative cost. Parallel edges accumulate. *)
  val addEdge  : t -> {from : int, to : int, cap : int, cost : int} -> t

  (* Maximum flow from `source` to `sink` together with the minimum total cost
     achieving that maximum flow value. `{flow = 0, cost = 0}` when source =
     sink or the sink is unreachable. Raises `MinCostFlow` if an endpoint is
     out of range. *)
  val minCostMaxFlow : t -> {source : int, sink : int} -> {flow : int, cost : int}

  (* Send up to `target` units from `source` to `sink` at minimum cost.
     Returns `SOME {flow, cost}` with `flow = target` and the cheapest cost of
     routing exactly that many units when the network can carry at least
     `target` units; returns `NONE` when `target` exceeds the max flow value
     (the request is infeasible). `target = 0` yields `SOME {flow = 0, cost =
     0}`; a negative `target` raises `MinCostFlow`. Raises `MinCostFlow` if an
     endpoint is out of range. *)
  val minCostFlow : t -> {source : int, sink : int, target : int}
                    -> {flow : int, cost : int} option

  (* The per-edge flows of a minimum-cost maximum flow from `source` to `sink`,
     in ascending (from, to) order. The flows are conserved at every node other
     than the source and sink and reproduce `minCostMaxFlow`'s value/cost.
     Raises `MinCostFlow` if an endpoint is out of range. *)
  val edgeFlows : t -> {source : int, sink : int} -> edgeFlow list
end
