(* support.sml -- shared helpers for the sml-mincostflow tests.

   Min-cost flow is an all-integer computation: capacities, costs, flow values,
   and total costs are exact `int`s, so every assertion compares them exactly
   (`Harness.checkInt` / structural equality) -- there is no floating point and
   no tolerance anywhere in the suite. These helpers just spell a couple of
   recurring patterns. *)

structure Support =
struct
  structure M = MinCostFlow

  (* Compare two {flow, cost} records exactly. *)
  fun checkResult name (expected : {flow : int, cost : int}, actual : {flow : int, cost : int}) =
    Harness.check name (#flow expected = #flow actual andalso #cost expected = #cost actual)

  (* Compare an option of {flow, cost} exactly. *)
  fun eqResultOpt (NONE, NONE) = true
    | eqResultOpt (SOME (a : {flow : int, cost : int}), SOME (b : {flow : int, cost : int})) =
        #flow a = #flow b andalso #cost a = #cost b
    | eqResultOpt _ = false

  fun checkResultOpt name (expected, actual) =
    Harness.check name (eqResultOpt (expected, actual))

  (* net flow out of node v across the reported per-edge flows: sum of flow on
     edges leaving v minus sum of flow on edges entering v. *)
  fun netFlow (edges : M.edgeFlow list) v =
    List.foldl
      (fn (e : M.edgeFlow, acc) =>
         if #from e = v then acc + #flow e
         else if #to e = v then acc - #flow e
         else acc)
      0 edges
end
