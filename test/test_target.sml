(* test_target.sml -- minCostFlow sends up to a requested `target` number of
   units at minimum cost, returning NONE when the network cannot carry that
   many units (target above the max flow value).

   Reusing Network A from the basic suite:

     cheap path : 0 ->(cap 2, cost 1) 1 ->(cap 2, cost 1) 3   (2 / unit)
     dear path  : 0 ->(cap 2, cost 3) 2 ->(cap 2, cost 3) 3   (6 / unit)

   so the cheapest way to send k units is to fill the cheap path first:

     k = 0 -> cost 0
     k = 1 -> cost 2
     k = 2 -> cost 4          (cheap path saturated)
     k = 3 -> cost 4 + 6 = 10
     k = 4 -> cost 16         (= minCostMaxFlow)
     k = 5 -> infeasible      (max flow is only 4) -> NONE *)

structure TargetTests =
struct
  structure M = MinCostFlow

  val netA =
    let
      val g = M.make 4
      val g = M.addEdge g {from = 0, to = 1, cap = 2, cost = 1}
      val g = M.addEdge g {from = 1, to = 3, cap = 2, cost = 1}
      val g = M.addEdge g {from = 0, to = 2, cap = 2, cost = 3}
      val g = M.addEdge g {from = 2, to = 3, cap = 2, cost = 3}
    in g end

  fun mcf k = M.minCostFlow netA {source = 0, sink = 3, target = k}

  fun run () =
    let
      val () = Harness.section "target: send exactly k units at min cost"
      val () = Support.checkResultOpt "target 0 -> SOME (0, 0)"
                 (SOME {flow = 0, cost = 0}, mcf 0)
      val () = Support.checkResultOpt "target 1 -> SOME (1, 2)"
                 (SOME {flow = 1, cost = 2}, mcf 1)
      val () = Support.checkResultOpt "target 2 -> SOME (2, 4)"
                 (SOME {flow = 2, cost = 4}, mcf 2)
      val () = Support.checkResultOpt "target 3 -> SOME (3, 10) (one dear unit)"
                 (SOME {flow = 3, cost = 10}, mcf 3)
      val () = Support.checkResultOpt "target 4 -> SOME (4, 16) (= minCostMaxFlow)"
                 (SOME {flow = 4, cost = 16}, mcf 4)

      val () = Harness.section "target: infeasible request returns NONE"
      val () = Support.checkResultOpt "target 5 -> NONE (exceeds max flow)"
                 (NONE, mcf 5)
      val () = Support.checkResultOpt "target 99 -> NONE" (NONE, mcf 99)

      (* target 4 must agree with minCostMaxFlow on this network. *)
      val () = Harness.section "target: full target matches minCostMaxFlow"
      val full = M.minCostMaxFlow netA {source = 0, sink = 3}
      val () = Support.checkResultOpt "minCostFlow target=maxflow = minCostMaxFlow"
                 (SOME full, mcf 4)
    in
      ()
    end
end
