## The stack's harness: a counter and four assertions, no framework.

import std/[syncio, assertions, strutils]

{.feature: "assumeSync".}

export assertions

var checks* = 0

proc check*(cond: bool; what: string) =
  inc checks
  if not cond:
    raiseAssert("FAIL: " & what)

proc eqStr*(got, want: string; what: string) =
  inc checks
  if got != want:
    raiseAssert("FAIL: " & what & " (got '" & got & "', want '" & want & "')")

proc eqInt*(got, want: int; what: string) =
  inc checks
  if got != want:
    raiseAssert("FAIL: " & what & " (got " & $got & ", want " & $want & ")")

proc eqBool*(got, want: bool; what: string) =
  inc checks
  if got != want:
    raiseAssert("FAIL: " & what & " (got " & $got & ", want " & $want & ")")

proc finish*() =
  echo "ok: " & $checks & " checks"