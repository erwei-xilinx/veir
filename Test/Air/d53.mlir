// Decision D53: a broadcast meets every get at once (as the hardware does). Since D77 no transfer
// is buffered, its put written with `async` or not.

// RUN: air-veir races --allow-unregistered-dialect %S/Inputs/d53_broadcast.mlir 2>/dev/null | filecheck %s
// RUN: air-veir run --allow-unregistered-dialect %S/Inputs/d53_broadcast.mlir 2>/dev/null | filecheck %s --check-prefix=INTERP

// Tile 1's async get waits for tile 0's signal, written after tile 0's sync get. The signal
// touches nothing the get does, so it is not ordered after it (D77): no cycle.
// CHECK-LABEL: @mixed_signalled:
// CHECK-NEXT:  no deadlock (proven, Chan.checkH_true)
// CHECK-LABEL: @mixed_free:
// CHECK-NEXT:  no deadlock (proven, Chan.checkH_true)
// CHECK-LABEL: @sync_put_signalled:
// CHECK-NEXT:  no deadlock (proven, Chan.checkH_true)

// INTERP-LABEL: @mixed_signalled: %arg0 = [0 : i32, 1 : i32, 2 : i32, 3 : i32]
// INTERP-LABEL: @mixed_free: %arg0 = [0 : i32, 1 : i32, 2 : i32, 3 : i32]
// INTERP-NEXT:  race-free
// INTERP-LABEL: @sync_put_signalled: %arg0 = [0 : i32, 1 : i32, 2 : i32, 3 : i32]
// INTERP-NEXT:  race-free
