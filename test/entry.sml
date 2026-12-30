(* entry.sml -- runs every suite and exits with a status code. *)

fun runAllSuites () =
  ( Harness.reset ()
  ; BasicTests.run ()
  ; RoutingTests.run ()
  ; LargeTests.run ()
  ; TargetTests.run ()
  ; ConservationTests.run ()
  ; DeterminismTests.run ()
  ; Harness.run () )

fun main () =
  OS.Process.exit
    (if runAllSuites () then OS.Process.success else OS.Process.failure)
