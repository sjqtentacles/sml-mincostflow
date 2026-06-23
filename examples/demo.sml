(* demo.sml

   A tour of `sml-mincostflow`: build a small flow network where every edge has
   a capacity AND a per-unit cost, then compute the minimum-cost maximum flow,
   the cheapest way to send a smaller target, and the resulting per-edge flows.

   This is the COST-aware companion to the vendored `sml-graph`'s plain
   `Graph.maxFlow` (which has no cost dimension); the demo prints both the
   max-flow VALUE and its minimum total COST so the distinction is visible.
   Output is byte-identical across MLton and Poly/ML (integer-only,
   deterministic ordering).

   Build and run with `make example`. *)

structure M = MinCostFlow

fun line s = print (s ^ "\n")

(* A small distribution network (source = 0, sink = 5): two stages of links,
   each with a capacity and a per-unit shipping cost. *)
val net =
  let
    val g = M.make 6
    val g = M.addEdge g {from = 0, to = 1, cap = 4, cost = 1}
    val g = M.addEdge g {from = 0, to = 2, cap = 2, cost = 2}
    val g = M.addEdge g {from = 1, to = 3, cap = 2, cost = 1}
    val g = M.addEdge g {from = 1, to = 4, cap = 2, cost = 3}
    val g = M.addEdge g {from = 2, to = 4, cap = 3, cost = 1}
    val g = M.addEdge g {from = 3, to = 5, cap = 3, cost = 2}
    val g = M.addEdge g {from = 4, to = 5, cap = 4, cost = 1}
  in g end

val source = 0 and sink = 5

val () = line "=== sml-mincostflow demo ======================================"
val () = line ""
val () = line ("Network on " ^ Int.toString (M.numNodes net)
               ^ " nodes (source = " ^ Int.toString source
               ^ ", sink = " ^ Int.toString sink ^ ").")
val () = line "Each edge has a capacity AND a per-unit cost -- the cost-aware"
val () = line "extension of sml-graph's plain max-flow."
val () = line ""

val mcmf = M.minCostMaxFlow net {source = source, sink = sink}
val () = line "Minimum-cost maximum flow:"
val () = line ("  max flow value   = " ^ Int.toString (#flow mcmf) ^ " units")
val () = line ("  minimum total cost = " ^ Int.toString (#cost mcmf))
val () = line ""

val () = line "Cheapest way to send a smaller target (minCostFlow):"
val () =
  List.app
    (fn k =>
       case M.minCostFlow net {source = source, sink = sink, target = k} of
         SOME {flow, cost} =>
           line ("  target " ^ Int.toString k ^ " units -> cost "
                 ^ Int.toString cost)
       | NONE =>
           line ("  target " ^ Int.toString k ^ " units -> infeasible"))
    [1, 2, 3, 4, 5, 99]
val () = line ""

val () = line "Per-edge flows of the min-cost max flow (from -> to: flow/cap, cost):"
val () =
  List.app
    (fn (e : M.edgeFlow) =>
       line ("  " ^ Int.toString (#from e) ^ " -> " ^ Int.toString (#to e)
             ^ ":  " ^ Int.toString (#flow e) ^ "/" ^ Int.toString (#cap e)
             ^ "  @ cost " ^ Int.toString (#cost e)))
    (M.edgeFlows net {source = source, sink = sink})
val () = line ""

val () = line "==============================================================="
