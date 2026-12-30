(* test_large.sml -- capacities and costs near the top of `int`. Results that fit
   `int` are exact; a flow value or total cost that does not fit raises
   `MinCostFlow`, never a bare `Overflow`. *)

structure LargeTests =
struct
  structure M = MinCostFlow

  fun net n es =
    List.foldl (fn ((from, to, cap, cost), g) =>
                  M.addEdge g {from = from, to = to, cap = cap, cost = cost})
               (M.make n) es

  fun checkMax name (flow, cost) (n, es, source, sink) =
    Support.checkResultOpt name
      (SOME {flow = flow, cost = cost},
       SOME (M.minCostMaxFlow (net n es) {source = source, sink = sink})
         handle Overflow => NONE | M.MinCostFlow _ => NONE)

  fun overflows name f =
    Harness.check name
      ((ignore (f ()); false)
       handle M.MinCostFlow "integer overflow" => true | _ => false)

  val maxInt = valOf Int.maxInt

  fun run () =
    let
      val () = Harness.section "large: capacities"
      val () = checkMax "one edge of capacity Int.maxInt" (maxInt, 0)
                 (2, [(0, 1, maxInt, 0)], 0, 1)
      val wide = [(0, 1, 5, 1), (1, 2, 1000000000, 0),
                  (1, 2, 1000000000, 0), (1, 2, 1000000000, 0)]
      val () = checkMax "capacities that sum past 2^31" (5, 5) (3, wide, 0, 2)
      val () = Harness.checkIntList "edgeFlows on the same network" ([5, 5, 0, 0],
                 List.map #flow (M.edgeFlows (net 3 wide) {source = 0, sink = 2})
                 handle Overflow => [])
      val () = checkMax "path capacity above 1e9" (2000000000, 0)
                 (3, [(0, 1, 2000000000, 0), (1, 2, 2000000000, 0)], 0, 2)

      val () = Harness.section "large: costs"
      val () = checkMax "edge cost 999999999" (1, 999999999)
                 (2, [(0, 1, 1, 999999999)], 0, 1)
      val () = checkMax "edge cost 1000000000" (1, 1000000000)
                 (2, [(0, 1, 1, 1000000000)], 0, 1)
      val dear = [(0, 1, 1, 600000000), (1, 2, 1, 600000000)]
      val () = checkMax "path cost 1200000000" (1, 1200000000) (3, dear, 0, 2)
      val () = Support.checkResultOpt "minCostFlow, path cost 1200000000"
                 (SOME {flow = 1, cost = 1200000000},
                  M.minCostFlow (net 3 dear) {source = 0, sink = 2, target = 1})
      (* the first path to vertex 2 that is tried costs more than an int holds *)
      val () = checkMax "a too dear path that is not used" (1, 7)
                 (6, [(0, 1, 1, maxInt), (1, 2, 1, maxInt), (0, 3, 1, 1),
                      (3, 4, 1, 1), (4, 2, 1, 5), (2, 5, 1, 0)], 0, 5)

      val () = Harness.section "large: results that do not fit"
      val two = net 2 [(0, 1, maxInt, 0), (0, 1, maxInt, 0)]
      val () = overflows "flow value 2 * Int.maxInt"
                 (fn () => M.minCostMaxFlow two {source = 0, sink = 1})
      val () = Harness.check "its edgeFlows still fit"
                 (List.map #flow (M.edgeFlows two {source = 0, sink = 1})
                    = [maxInt, maxInt] handle Overflow => false)
      val () = Support.checkResultOpt "a target that fits" (SOME {flow = maxInt, cost = 0},
                 M.minCostFlow two {source = 0, sink = 1, target = maxInt})
      val cost2 = net 2 [(0, 1, 2, maxInt)]
      val () = overflows "minCostMaxFlow, total cost 2 * Int.maxInt"
                 (fn () => M.minCostMaxFlow cost2 {source = 0, sink = 1})
      val () = overflows "minCostFlow, total cost 2 * Int.maxInt"
                 (fn () => M.minCostFlow cost2 {source = 0, sink = 1, target = 2})
    in
      ()
    end
end
