(* test_routing.sml -- when the max-flow value can be carried by more than one
   set of paths, minCostMaxFlow must pick the cheapest routing (not just any
   maximum flow).

   Network B (source = 0, sink = 3):

     0 ->(cap 1, cost 1) 1
     0 ->(cap 1, cost 5) 2
     1 ->(cap 1, cost 1) 2
     1 ->(cap 1, cost 5) 3
     2 ->(cap 2, cost 1) 3

   The min cut {0} has capacity 1 + 1 = 2, so the max flow value is 2.
   Two ways to carry those 2 units:

     naive : 0->1->3 (cost 6) and 0->2->3 (cost 6)              total 12
     cheap : 0->1->2->3 (cost 3) and 0->2->3 (cost 6)           total  9

   (both leave the cap-2 edge 2->3 carrying 2 units). A correct successive-
   shortest-path solver returns the cheap routing, cost 9. *)

structure RoutingTests =
struct
  structure M = MinCostFlow

  val netB =
    let
      val g = M.make 4
      val g = M.addEdge g {from = 0, to = 1, cap = 1, cost = 1}
      val g = M.addEdge g {from = 0, to = 2, cap = 1, cost = 5}
      val g = M.addEdge g {from = 1, to = 2, cap = 1, cost = 1}
      val g = M.addEdge g {from = 1, to = 3, cap = 1, cost = 5}
      val g = M.addEdge g {from = 2, to = 3, cap = 2, cost = 1}
    in
      g
    end

  fun run () =
    let
      val () = Harness.section "routing: cheaper of two equal-flow routings"
      val r = M.minCostMaxFlow netB {source = 0, sink = 3}
      val () = Harness.checkInt "max flow value = 2" (2, #flow r)
      val () = Harness.checkInt "min total cost = 9 (not the naive 12)" (9, #cost r)

      (* Parallel arcs between the same pair: capacities add, and a cheap thin
         arc should be preferred to a dear fat one up to its capacity. *)
      val () = Harness.section "routing: parallel arcs, cheapest used first"
      val par =
        let
          val g = M.make 2
          val g = M.addEdge g {from = 0, to = 1, cap = 1, cost = 1}
          val g = M.addEdge g {from = 0, to = 1, cap = 3, cost = 10}
        in g end
      (* max flow = 4 (1 + 3). Min cost = 1*1 + 3*10 = 31. *)
      val rPar = M.minCostMaxFlow par {source = 0, sink = 1}
      val () = Harness.checkInt "parallel max flow = 4" (4, #flow rPar)
      val () = Harness.checkInt "parallel min cost = 31" (31, #cost rPar)
    in
      ()
    end
end
