(* test_conservation.sml -- the per-edge flows reported by `edgeFlows` must form
   a valid flow: every edge's flow is within [0, cap], flow is conserved at
   every node other than the source and sink (in = out), the net flow leaving
   the source equals the reported flow value and the net flow into the sink
   equals it too, and the sum of flow*cost over edges equals the reported
   total cost. All exact integer checks. *)

structure ConservationTests =
struct
  structure M = MinCostFlow
  open Support

  val netB =
    let
      val g = M.make 4
      val g = M.addEdge g {from = 0, to = 1, cap = 1, cost = 1}
      val g = M.addEdge g {from = 0, to = 2, cap = 1, cost = 5}
      val g = M.addEdge g {from = 1, to = 2, cap = 1, cost = 1}
      val g = M.addEdge g {from = 1, to = 3, cap = 1, cost = 5}
      val g = M.addEdge g {from = 2, to = 3, cap = 2, cost = 1}
    in g end

  fun run () =
    let
      val source = 0 and sink = 3
      val r = M.minCostMaxFlow netB {source = source, sink = sink}
      val es = M.edgeFlows netB {source = source, sink = sink}

      val () = Harness.section "conservation: edge flows are within capacity"
      val capsOk =
        List.all (fn (e : M.edgeFlow) => #flow e >= 0 andalso #flow e <= #cap e) es
      val () = Harness.check "0 <= flow_e <= cap_e for every edge" capsOk

      val () = Harness.section "conservation: balance at interior nodes"
      val () = Harness.checkInt "net flow at node 1 = 0" (0, netFlow es 1)
      val () = Harness.checkInt "net flow at node 2 = 0" (0, netFlow es 2)

      val () = Harness.section "conservation: source / sink carry the flow value"
      val () = Harness.checkInt "net flow out of source = flow value"
                 (#flow r, netFlow es source)
      val () = Harness.checkInt "net flow into sink = flow value"
                 (#flow r, ~(netFlow es sink))

      val () = Harness.section "conservation: costs reconcile"
      val summedCost =
        List.foldl (fn (e : M.edgeFlow, acc) => acc + #flow e * #cost e) 0 es
      val () = Harness.checkInt "sum of flow*cost = reported total cost"
                 (#cost r, summedCost)

      (* edgeFlows is reported in deterministic (from, to) order. *)
      val () = Harness.section "conservation: edge list is sorted ascending"
      fun keyOf (e : M.edgeFlow) = (#from e, #to e)
      fun nondecreasing [] = true
        | nondecreasing [_] = true
        | nondecreasing (a :: b :: rest) =
            let val (fa, ta) = keyOf a and (fb, tb) = keyOf b
            in (fa < fb orelse (fa = fb andalso ta <= tb))
               andalso nondecreasing (b :: rest) end
      val () = Harness.check "edgeFlows sorted by (from, to)" (nondecreasing es)
    in
      ()
    end
end
