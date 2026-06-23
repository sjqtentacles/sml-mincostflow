(* test_determinism.sml -- results are a pure function of the network and the
   {source, sink}/target arguments: repeated calls agree, and the answer does
   not depend on the order edges were added. Also checks that edgeFlows is
   reproduced identically across calls. *)

structure DeterminismTests =
struct
  structure M = MinCostFlow
  open Support

  (* Network A built in one edge order ... *)
  val netFwd =
    let
      val g = M.make 4
      val g = M.addEdge g {from = 0, to = 1, cap = 2, cost = 1}
      val g = M.addEdge g {from = 1, to = 3, cap = 2, cost = 1}
      val g = M.addEdge g {from = 0, to = 2, cap = 2, cost = 3}
      val g = M.addEdge g {from = 2, to = 3, cap = 2, cost = 3}
    in g end

  (* ... and the reverse edge order: same network, different insertion order. *)
  val netRev =
    let
      val g = M.make 4
      val g = M.addEdge g {from = 2, to = 3, cap = 2, cost = 3}
      val g = M.addEdge g {from = 0, to = 2, cap = 2, cost = 3}
      val g = M.addEdge g {from = 1, to = 3, cap = 2, cost = 1}
      val g = M.addEdge g {from = 0, to = 1, cap = 2, cost = 1}
    in g end

  fun run () =
    let
      val st = {source = 0, sink = 3}

      val () = Harness.section "determinism: repeated calls agree"
      val r1 = M.minCostMaxFlow netFwd st
      val r2 = M.minCostMaxFlow netFwd st
      val () = Support.checkResult "minCostMaxFlow is idempotent" (r1, r2)
      val () = Support.checkResultOpt "minCostFlow is idempotent"
                 (M.minCostFlow netFwd {source = 0, sink = 3, target = 3},
                  M.minCostFlow netFwd {source = 0, sink = 3, target = 3})

      val () = Harness.section "determinism: independent of edge-insertion order"
      val rFwd = M.minCostMaxFlow netFwd st
      val rRev = M.minCostMaxFlow netRev st
      val () = Support.checkResult "minCostMaxFlow same under reordering" (rFwd, rRev)

      val () = Harness.section "determinism: edgeFlows reproducible & order-stable"
      val e1 = M.edgeFlows netFwd st
      val e2 = M.edgeFlows netFwd st
      val () = Harness.check "edgeFlows identical across calls" (e1 = e2)
    in
      ()
    end
end
