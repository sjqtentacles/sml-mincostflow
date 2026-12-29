(* mincostflow.sml

   Minimum-cost maximum-flow via successive shortest augmenting paths.

   The network is stored as the vertex count plus the list of edges in the
   order they were added (so every result is a deterministic function of the
   inputs). Solving turns that list into a residual graph held in flat arrays:
   for each original edge we materialise a forward arc (its capacity, +cost)
   and a paired backward arc (capacity 0, -cost). An arc and its pair are at
   indices 2k and 2k+1, so the residual of an arc's reverse is `i xor 1`.

   Each phase finds a minimum-COST source->sink path in the residual graph and
   pushes the bottleneck capacity along it. Because backward arcs carry
   negative cost, the search must admit negative edge costs: we use SPFA (the
   queue-based Bellman-Ford relaxation), which needs no vertex potentials and
   handles the negative residual costs directly. Input costs are non-negative,
   so the residual graph never has a negative-cost cycle and SPFA terminates
   with true shortest paths. Augmenting along a shortest path keeps the flow
   min-cost at its current value (the classic successive-shortest-path
   invariant), so when no augmenting path remains we have a min-cost max flow.

   This is the cost-aware companion to the vendored `sml-graph`'s plain
   `maxFlow` (Edmonds-Karp, real capacities, no costs); the two solve different
   problems and share only the integer-vertex / ascending-tie-break
   conventions. *)

structure MinCostFlow :> MIN_COST_FLOW =
struct
  exception MinCostFlow of string

  type edgeFlow = { from : int, to : int, cap : int, cost : int, flow : int }

  (* An original edge as added by the caller. *)
  type edge = { from : int, to : int, cap : int, cost : int }

  (* edges are stored newest-first; `make`/`addEdge` are persistent. *)
  type t = { n : int, edges : edge list }

  (* Distances, the flow value and the total cost are summed in IntInf, so only
     a final result that does not fit `int` is an error. *)
  fun toInt (i : IntInf.int) =
    IntInf.toInt i handle Overflow => raise MinCostFlow "integer overflow"

  fun make n =
    if n < 0 then raise MinCostFlow "negative vertex count"
    else { n = n, edges = [] }

  fun numNodes ({n, ...} : t) = n

  fun addEdge ({n, edges} : t) {from, to, cap, cost} =
    if from < 0 orelse from >= n then
      raise MinCostFlow ("edge endpoint out of range: " ^ Int.toString from)
    else if to < 0 orelse to >= n then
      raise MinCostFlow ("edge endpoint out of range: " ^ Int.toString to)
    else if cap < 0 then
      raise MinCostFlow "negative capacity"
    else if cost < 0 then
      raise MinCostFlow "negative cost"
    else
      { n = n, edges = {from = from, to = to, cap = cap, cost = cost} :: edges }

  fun checkV n v label =
    if v < 0 orelse v >= n then
      raise MinCostFlow (label ^ " out of range: " ^ Int.toString v)
    else ()

  (* ---- residual graph ----

     Built once per solve. `eTo`, `eCap`, `eCost`, `eRev` are parallel arrays
     indexed by arc id; `head` is an adjacency array of arc-id lists per vertex
     (ascending arc id within each list, i.e. ascending edge-add order, for a
     deterministic relaxation order). Returns the arrays plus the list of
     forward-arc ids in original (add) order for flow read-back. *)
  fun buildResidual (n, edgesOldestFirst) =
    let
      val m = List.length edgesOldestFirst
      val numArcs = 2 * m
      val eTo   = Array.array (numArcs, 0)
      val eCap  = Array.array (numArcs, 0)
      val eCost = Array.array (numArcs, 0)
      (* head adjacency: built ascending by appending in add order *)
      val headRev = Array.array (n, [] : int list)  (* newest-first while building *)
      (* forward arc id for each original edge, in add order *)
      val fwdIds = Array.array (m, 0)
      fun install (k, {from, to, cap, cost} : edge) =
        let
          val fwd = 2 * k
          val bwd = 2 * k + 1
        in
          Array.update (eTo, fwd, to);
          Array.update (eCap, fwd, cap);
          Array.update (eCost, fwd, cost);
          Array.update (eTo, bwd, from);
          Array.update (eCap, bwd, 0);
          Array.update (eCost, bwd, ~cost);
          Array.update (fwdIds, k, fwd);
          Array.update (headRev, from, fwd :: Array.sub (headRev, from));
          Array.update (headRev, to, bwd :: Array.sub (headRev, to))
        end
      val () =
        ignore (List.foldl (fn (e, k) => (install (k, e); k + 1)) 0 edgesOldestFirst)
      (* reverse each adjacency list so arc ids are ascending *)
      val head = Array.tabulate (n, fn v => List.rev (Array.sub (headRev, v)))
    in
      { eTo = eTo, eCap = eCap, eCost = eCost, head = head, fwdIds = fwdIds }
    end

  (* SPFA shortest path by cost from s in the residual graph, over arcs with
     residual capacity > 0. Returns SOME prevArc (arc id used to enter each
     vertex, ~1 if none) when t is reachable, NONE otherwise. A vertex is
     reached once it has a distance (SOME); no cost stands for "unreachable". *)
  fun spfa {eTo, eCap, eCost, head} (n, s, t) =
    let
      val dist = Array.array (n, NONE : IntInf.int option)
      val inQ  = Array.array (n, false)
      val prevArc = Array.array (n, ~1)
      val () = Array.update (dist, s, SOME 0)
      (* simple FIFO queue as two lists (front, back-reversed) *)
      fun push (v, (front, back)) =
        if Array.sub (inQ, v) then (front, back)
        else (Array.update (inQ, v, true); (front, v :: back))
      fun pop ([], []) = NONE
        | pop ([], back) = pop (List.rev back, [])
        | pop (v :: front, back) = SOME (v, (front, back))
      fun relaxFrom (u, du, q) =
        List.foldl
          (fn (arc, acc) =>
             if Array.sub (eCap, arc) <= 0 then acc
             else
               let
                 val v = Array.sub (eTo, arc)
                 val nd = du + IntInf.fromInt (Array.sub (eCost, arc))
                 val closer = case Array.sub (dist, v) of
                                  NONE => true
                                | SOME d => nd < d
               in
                 if closer then
                   ( Array.update (dist, v, SOME nd)
                   ; Array.update (prevArc, v, arc)
                   ; push (v, acc) )
                 else acc
               end)
          q (Array.sub (head, u))
      fun loop q =
        case pop q of
            NONE => ()
          | SOME (u, q') =>
              ( Array.update (inQ, u, false)
              ; loop (relaxFrom (u, valOf (Array.sub (dist, u)), q')) )
      val () = loop (push (s, ([], [])))
    in
      if isSome (Array.sub (dist, t)) then SOME prevArc else NONE
    end

  (* The tail (source endpoint) of an arc is the head of its paired reverse
     arc, which sits at `arc xor 1` (i.e. +1 for an even arc, -1 for an odd). *)
  fun arcTail (eTo, arc) =
    Array.sub (eTo, arc + (if arc mod 2 = 0 then 1 else ~1))

  (* Bottleneck residual capacity along the prevArc chain from s to t (s <> t). *)
  fun bottleneck (eCap, eTo, prevArc, s, t) =
    let
      fun go (v, acc) =
        if v = s then acc
        else
          let val arc = Array.sub (prevArc, v)
          in go (arcTail (eTo, arc), Int.min (acc, Array.sub (eCap, arc))) end
    in
      go (t, Array.sub (eCap, Array.sub (prevArc, t)))
    end

  (* Push `f` units along the prevArc chain from s to t, updating residuals. *)
  fun pushFlow (eCap, eTo, prevArc, s, t, f) =
    let
      fun go v =
        if v = s then ()
        else
          let
            val arc = Array.sub (prevArc, v)
            val rev = arc + (if arc mod 2 = 0 then 1 else ~1)
          in
            Array.update (eCap, arc, Array.sub (eCap, arc) - f);
            Array.update (eCap, rev, Array.sub (eCap, rev) + f);
            go (arcTail (eTo, arc))
          end
    in
      go t
    end

  (* Core driver: repeatedly find a min-cost augmenting path and push flow, up
     to `limit` total units (NONE for "max flow"). Returns the
     residual arrays (mutated in place) together with the achieved flow and
     cost. *)
  fun solve ({n, edges} : t, source, sink, limit) =
    let
      val () = checkV n source "source"
      val () = checkV n sink "sink"
      val edgesOldestFirst = List.rev edges
      val res as {eTo, eCap, eCost, head, fwdIds} =
        buildResidual (n, edgesOldestFirst)
      val pq = {eTo = eTo, eCap = eCap, eCost = eCost, head = head}
      (* path cost = sum of arc costs along the chain *)
      fun pathCost (prevArc, v, acc) =
        if v = source then acc
        else
          let val arc = Array.sub (prevArc, v)
          in pathCost (prevArc, arcTail (eTo, arc), 
                       acc + IntInf.fromInt (Array.sub (eCost, arc))) end
      fun atLimit flow =
        case limit of NONE => false | SOME l => flow >= IntInf.fromInt l
      fun loop (flow : IntInf.int, cost : IntInf.int) =
        if atLimit flow orelse source = sink then (flow, cost)
        else
          case spfa pq (n, source, sink) of
              NONE => (flow, cost)
            | SOME prevArc =>
                let
                  val cap = bottleneck (eCap, eTo, prevArc, source, sink)
                  (* flow < l here, so both conversions fit *)
                  val f = case limit of
                              NONE => cap
                            | SOME l => Int.min (cap, l - IntInf.toInt flow)
                  val pc = pathCost (prevArc, sink, 0)
                  val () = pushFlow (eCap, eTo, prevArc, source, sink, f)
                in
                  loop (flow + IntInf.fromInt f, cost + IntInf.fromInt f * pc)
                end
      val (flow, cost) = loop (0, 0)
    in
      { res = res, flow = flow, cost = cost,
        edgesOldestFirst = edgesOldestFirst }
    end

  fun minCostMaxFlow (g : t) {source, sink} =
    let
      val {flow, cost, ...} = solve (g, source, sink, NONE)
    in
      {flow = toInt flow, cost = toInt cost}
    end

  fun minCostFlow (g : t) {source, sink, target} =
    if target < 0 then raise MinCostFlow "negative target"
    else
      let
        val {flow, cost, ...} = solve (g, source, sink, SOME target)
      in
        if flow >= IntInf.fromInt target
        then SOME {flow = target, cost = toInt cost} else NONE
      end

  (* Solve for the min-cost max flow, then read each original edge's flow as
     (original cap - residual forward cap), and report in ascending (from, to)
     order with parallel edges grouped. *)
  fun edgeFlows (g : t) {source, sink} =
    let
      val {res = {eCap, ...}, edgesOldestFirst, ...} =
        solve (g, source, sink, NONE)
      val flows =
        #2 (List.foldl
              (fn ({from, to, cap, cost} : edge, (k, acc)) =>
                 ( k + 1
                 , { from = from, to = to, cap = cap, cost = cost,
                     flow = cap - Array.sub (eCap, 2 * k) } :: acc ))
              (0, []) edgesOldestFirst)
      (* stable insertion sort by (from, to); preserves add order among
         parallel edges (same from,to). *)
      fun leq (a : edgeFlow, b : edgeFlow) =
        (#from a < #from b)
        orelse (#from a = #from b andalso #to a <= #to b)
      fun ins (x, []) = [x]
        | ins (x, y :: ys) = if leq (x, y) then x :: y :: ys else y :: ins (x, ys)
    in
      (* flows is newest-first here; reverse to add order so the stable sort
         keeps parallel edges in the order they were added. *)
      List.foldr (fn (x, acc) => ins (x, acc)) [] (List.rev flows)
    end
end
