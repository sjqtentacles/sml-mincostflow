(* test_basic.sml -- minCostMaxFlow on a hand-built network with a known
   answer, plus the all-integer/empty edge cases.

   Network A (source = 0, sink = 3), two disjoint source-to-sink paths:

     cheap path : 0 ->(cap 2, cost 1) 1 ->(cap 2, cost 1) 3   (cost 2 / unit)
     dear path  : 0 ->(cap 2, cost 3) 2 ->(cap 2, cost 3) 3   (cost 6 / unit)

   The max flow value is 4 (both paths saturate). Its minimum total cost
   routes 2 units down each path: 2*2 + 2*6 = 16. *)

structure BasicTests =
struct
  structure M = MinCostFlow

  val netA =
    let
      val g0 = M.make 4
      val g1 = M.addEdge g0 {from = 0, to = 1, cap = 2, cost = 1}
      val g2 = M.addEdge g1 {from = 1, to = 3, cap = 2, cost = 1}
      val g3 = M.addEdge g2 {from = 0, to = 2, cap = 2, cost = 3}
      val g4 = M.addEdge g3 {from = 2, to = 3, cap = 2, cost = 3}
    in
      g4
    end

  fun run () =
    let
      val () = Harness.section "basic: network shape"
      val () = Harness.checkInt "numNodes = 4" (4, M.numNodes netA)

      val () = Harness.section "basic: minCostMaxFlow on network A"
      val r = M.minCostMaxFlow netA {source = 0, sink = 3}
      val () = Harness.checkInt "max flow value = 4" (4, #flow r)
      val () = Harness.checkInt "min total cost = 16" (16, #cost r)

      val () = Harness.section "basic: trivial / degenerate networks"
      (* source = sink: nothing to push. *)
      val rSelf = M.minCostMaxFlow netA {source = 0, sink = 0}
      val () = Harness.checkInt "source = sink flow = 0" (0, #flow rSelf)
      val () = Harness.checkInt "source = sink cost = 0" (0, #cost rSelf)

      (* sink unreachable from source: zero flow, zero cost. *)
      val disc =
        let val g = M.make 3
        in M.addEdge g {from = 0, to = 1, cap = 5, cost = 1} end
      val rDisc = M.minCostMaxFlow disc {source = 0, sink = 2}
      val () = Harness.checkInt "unreachable sink flow = 0" (0, #flow rDisc)
      val () = Harness.checkInt "unreachable sink cost = 0" (0, #cost rDisc)

      (* a single edge carries its whole capacity at its cost. *)
      val single =
        let val g = M.make 2
        in M.addEdge g {from = 0, to = 1, cap = 7, cost = 4} end
      val rSingle = M.minCostMaxFlow single {source = 0, sink = 1}
      val () = Harness.checkInt "single edge flow = 7" (7, #flow rSingle)
      val () = Harness.checkInt "single edge cost = 28" (28, #cost rSingle)
    in
      ()
    end
end
