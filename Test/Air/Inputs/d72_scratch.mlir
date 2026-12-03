"builtin.module"() ({
  "air.channel"() <{channel_type = "npu_dma_stream", size = [2, 1], sym_name = "A"}> : () -> ()
  "air.channel"() <{channel_type = "npu_dma_stream", size = [2, 1], sym_name = "B"}> : () -> ()
  "func.func"() <{function_type = (memref<8xi32>, memref<8xi32>) -> (), sym_name = "per_core_tile"}> ({
  ^bb0(%arg60: memref<8xi32>, %arg61: memref<8xi32>):
    %38 = "arith.constant"() <{value = 1 : index}> : () -> index
    "air.launch"(%38, %arg60, %arg61) <{operandSegmentSizes = array<i32: 0, 1, 2>}> ({
    ^bb0(%arg62: index, %arg63: index, %arg64: memref<8xi32>, %arg65: memref<8xi32>):
      "air.segment"(%arg64, %arg65) <{operandSegmentSizes = array<i32: 0, 0, 2>, sym_name = "seg"}> ({
      ^bb0(%arg66: memref<8xi32>, %arg67: memref<8xi32>):
        %39 = "arith.constant"() <{value = 0 : index}> : () -> index
        %40 = "arith.constant"() <{value = 1 : index}> : () -> index
        %41 = "arith.constant"() <{value = 2 : index}> : () -> index
        %42 = "arith.constant"() <{value = 4 : index}> : () -> index
        "air.channel.put"(%39, %39, %arg66, %39, %42, %40) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 1, 1, 1, 0>, static_src_offsets = array<i64: -9223372036854775808>, static_src_sizes = array<i64: -9223372036854775808>, static_src_strides = array<i64: -9223372036854775808>}> : (index, index, memref<8xi32>, index, index, index) -> ()
        "air.channel.put"(%40, %39, %arg66, %42, %42, %40) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 1, 1, 1, 0>, static_src_offsets = array<i64: -9223372036854775808>, static_src_sizes = array<i64: -9223372036854775808>, static_src_strides = array<i64: -9223372036854775808>}> : (index, index, memref<8xi32>, index, index, index) -> ()
        %43 = "memref.alloc"() <{operandSegmentSizes = array<i32: 0, 0>}> : () -> memref<4xi32, 2>
        "air.herd"(%41, %40, %43, %arg67) <{operandSegmentSizes = array<i32: 0, 2, 2>, sym_name = "h"}> ({
        ^bb0(%arg68: index, %arg69: index, %arg70: index, %arg71: index, %arg72: memref<4xi32, 2>, %arg73: memref<8xi32>):
          %44 = "arith.constant"() <{value = 1 : index}> : () -> index
          %45 = "arith.constant"() <{value = 4 : index}> : () -> index
          "air.channel.get"(%arg68, %arg69, %arg72) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 0, 0, 0>, static_dst_offsets = array<i64>, static_dst_sizes = array<i64>, static_dst_strides = array<i64>}> : (index, index, memref<4xi32, 2>) -> ()
          %46 = "arith.muli"(%arg68, %45) <{overflowFlags = #arith.overflow<none>}> : (index, index) -> index
          "air.dma_memcpy_nd"(%arg73, %46, %45, %44, %arg72) <{operandSegmentSizes = array<i32: 0, 1, 1, 1, 1, 1, 0, 0, 0>, static_dst_offsets = array<i64: -9223372036854775808>, static_dst_sizes = array<i64: -9223372036854775808>, static_dst_strides = array<i64: -9223372036854775808>, static_src_offsets = array<i64>, static_src_sizes = array<i64>, static_src_strides = array<i64>}> : (memref<8xi32>, index, index, index, memref<4xi32, 2>) -> ()
          "air.herd_terminator"() : () -> ()
        }) : (index, index, memref<4xi32, 2>, memref<8xi32>) -> ()
        "memref.dealloc"(%43) : (memref<4xi32, 2>) -> ()
        "air.segment_terminator"() : () -> ()
      }) : (memref<8xi32>, memref<8xi32>) -> ()
      "air.launch_terminator"() : () -> ()
    }) : (index, memref<8xi32>, memref<8xi32>) -> ()
    "func.return"() : () -> ()
  }) : () -> ()
  "func.func"() <{function_type = (memref<8xi32>, memref<8xi32>) -> (), sym_name = "read_before_write"}> ({
  ^bb0(%arg46: memref<8xi32>, %arg47: memref<8xi32>):
    %29 = "arith.constant"() <{value = 1 : index}> : () -> index
    "air.launch"(%29, %arg46, %arg47) <{operandSegmentSizes = array<i32: 0, 1, 2>}> ({
    ^bb0(%arg48: index, %arg49: index, %arg50: memref<8xi32>, %arg51: memref<8xi32>):
      "air.segment"(%arg50, %arg51) <{operandSegmentSizes = array<i32: 0, 0, 2>, sym_name = "seg"}> ({
      ^bb0(%arg52: memref<8xi32>, %arg53: memref<8xi32>):
        %30 = "arith.constant"() <{value = 0 : index}> : () -> index
        %31 = "arith.constant"() <{value = 1 : index}> : () -> index
        %32 = "arith.constant"() <{value = 2 : index}> : () -> index
        %33 = "arith.constant"() <{value = 4 : index}> : () -> index
        "air.channel.put"(%30, %30, %arg52, %30, %33, %31) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 1, 1, 1, 0>, static_src_offsets = array<i64: -9223372036854775808>, static_src_sizes = array<i64: -9223372036854775808>, static_src_strides = array<i64: -9223372036854775808>}> : (index, index, memref<8xi32>, index, index, index) -> ()
        "air.channel.put"(%31, %30, %arg52, %33, %33, %31) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 1, 1, 1, 0>, static_src_offsets = array<i64: -9223372036854775808>, static_src_sizes = array<i64: -9223372036854775808>, static_src_strides = array<i64: -9223372036854775808>}> : (index, index, memref<8xi32>, index, index, index) -> ()
        %34 = "memref.alloc"() <{operandSegmentSizes = array<i32: 0, 0>}> : () -> memref<4xi32, 2>
        "air.herd"(%32, %31, %34, %arg53) <{operandSegmentSizes = array<i32: 0, 2, 2>, sym_name = "h"}> ({
        ^bb0(%arg54: index, %arg55: index, %arg56: index, %arg57: index, %arg58: memref<4xi32, 2>, %arg59: memref<8xi32>):
          %35 = "arith.constant"() <{value = 1 : index}> : () -> index
          %36 = "arith.constant"() <{value = 4 : index}> : () -> index
          %37 = "arith.muli"(%arg54, %36) <{overflowFlags = #arith.overflow<none>}> : (index, index) -> index
          "air.dma_memcpy_nd"(%arg59, %37, %36, %35, %arg58) <{operandSegmentSizes = array<i32: 0, 1, 1, 1, 1, 1, 0, 0, 0>, static_dst_offsets = array<i64: -9223372036854775808>, static_dst_sizes = array<i64: -9223372036854775808>, static_dst_strides = array<i64: -9223372036854775808>, static_src_offsets = array<i64>, static_src_sizes = array<i64>, static_src_strides = array<i64>}> : (memref<8xi32>, index, index, index, memref<4xi32, 2>) -> ()
          "air.channel.get"(%arg54, %arg55, %arg58) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 0, 0, 0>, static_dst_offsets = array<i64>, static_dst_sizes = array<i64>, static_dst_strides = array<i64>}> : (index, index, memref<4xi32, 2>) -> ()
          "air.herd_terminator"() : () -> ()
        }) : (index, index, memref<4xi32, 2>, memref<8xi32>) -> ()
        "memref.dealloc"(%34) : (memref<4xi32, 2>) -> ()
        "air.segment_terminator"() : () -> ()
      }) : (memref<8xi32>, memref<8xi32>) -> ()
      "air.launch_terminator"() : () -> ()
    }) : (index, memref<8xi32>, memref<8xi32>) -> ()
    "func.return"() : () -> ()
  }) : () -> ()
  "func.func"() <{function_type = (memref<8xi32>, memref<4xi32>) -> (), sym_name = "herd_to_herd"}> ({
  ^bb0(%arg27: memref<8xi32>, %arg28: memref<4xi32>):
    %17 = "arith.constant"() <{value = 1 : index}> : () -> index
    "air.launch"(%17, %arg27, %arg28) <{operandSegmentSizes = array<i32: 0, 1, 2>}> ({
    ^bb0(%arg29: index, %arg30: index, %arg31: memref<8xi32>, %arg32: memref<4xi32>):
      "air.segment"(%arg31, %arg32) <{operandSegmentSizes = array<i32: 0, 0, 2>, sym_name = "seg"}> ({
      ^bb0(%arg33: memref<8xi32>, %arg34: memref<4xi32>):
        %18 = "arith.constant"() <{value = 0 : index}> : () -> index
        %19 = "arith.constant"() <{value = 1 : index}> : () -> index
        %20 = "arith.constant"() <{value = 2 : index}> : () -> index
        %21 = "arith.constant"() <{value = 4 : index}> : () -> index
        "air.channel.put"(%18, %18, %arg33, %18, %20, %19) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 1, 1, 1, 0>, static_src_offsets = array<i64: -9223372036854775808>, static_src_sizes = array<i64: -9223372036854775808>, static_src_strides = array<i64: -9223372036854775808>}> : (index, index, memref<8xi32>, index, index, index) -> ()
        "air.channel.put"(%19, %18, %arg33, %21, %20, %19) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 1, 1, 1, 0>, static_src_offsets = array<i64: -9223372036854775808>, static_src_sizes = array<i64: -9223372036854775808>, static_src_strides = array<i64: -9223372036854775808>}> : (index, index, memref<8xi32>, index, index, index) -> ()
        %22 = "memref.alloc"() <{operandSegmentSizes = array<i32: 0, 0>}> : () -> memref<4xi32, 2>
        "air.herd"(%20, %19, %22) <{operandSegmentSizes = array<i32: 0, 2, 1>, sym_name = "w"}> ({
        ^bb0(%arg41: index, %arg42: index, %arg43: index, %arg44: index, %arg45: memref<4xi32, 2>):
          %26 = "arith.constant"() <{value = 1 : index}> : () -> index
          %27 = "arith.constant"() <{value = 2 : index}> : () -> index
          %28 = "arith.muli"(%arg41, %27) <{overflowFlags = #arith.overflow<none>}> : (index, index) -> index
          "air.channel.get"(%arg41, %arg42, %arg45, %28, %27, %26) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 1, 1, 1>, static_dst_offsets = array<i64: -9223372036854775808>, static_dst_sizes = array<i64: -9223372036854775808>, static_dst_strides = array<i64: -9223372036854775808>}> : (index, index, memref<4xi32, 2>, index, index, index) -> ()
          "air.herd_terminator"() : () -> ()
        }) : (index, index, memref<4xi32, 2>) -> ()
        "air.herd"(%20, %19, %22, %arg34) <{operandSegmentSizes = array<i32: 0, 2, 2>, sym_name = "r"}> ({
        ^bb0(%arg35: index, %arg36: index, %arg37: index, %arg38: index, %arg39: memref<4xi32, 2>, %arg40: memref<4xi32>):
          %23 = "arith.constant"() <{value = 1 : index}> : () -> index
          %24 = "arith.constant"() <{value = 2 : index}> : () -> index
          %25 = "arith.muli"(%arg35, %24) <{overflowFlags = #arith.overflow<none>}> : (index, index) -> index
          "air.dma_memcpy_nd"(%arg40, %25, %24, %23, %arg39, %25, %24, %23) <{operandSegmentSizes = array<i32: 0, 1, 1, 1, 1, 1, 1, 1, 1>, static_dst_offsets = array<i64: -9223372036854775808>, static_dst_sizes = array<i64: -9223372036854775808>, static_dst_strides = array<i64: -9223372036854775808>, static_src_offsets = array<i64: -9223372036854775808>, static_src_sizes = array<i64: -9223372036854775808>, static_src_strides = array<i64: -9223372036854775808>}> : (memref<4xi32>, index, index, index, memref<4xi32, 2>, index, index, index) -> ()
          "air.herd_terminator"() : () -> ()
        }) : (index, index, memref<4xi32, 2>, memref<4xi32>) -> ()
        "memref.dealloc"(%22) : (memref<4xi32, 2>) -> ()
        "air.segment_terminator"() : () -> ()
      }) : (memref<8xi32>, memref<4xi32>) -> ()
      "air.launch_terminator"() : () -> ()
    }) : (index, memref<8xi32>, memref<4xi32>) -> ()
    "func.return"() : () -> ()
  }) : () -> ()
  "func.func"() <{function_type = (memref<8xi32>, memref<8xi32>) -> (), sym_name = "cores_synchronise"}> ({
  ^bb0(%arg13: memref<8xi32>, %arg14: memref<8xi32>):
    %6 = "arith.constant"() <{value = 1 : index}> : () -> index
    "air.launch"(%6, %arg13, %arg14) <{operandSegmentSizes = array<i32: 0, 1, 2>}> ({
    ^bb0(%arg15: index, %arg16: index, %arg17: memref<8xi32>, %arg18: memref<8xi32>):
      "air.segment"(%arg17, %arg18) <{operandSegmentSizes = array<i32: 0, 0, 2>, sym_name = "seg"}> ({
      ^bb0(%arg19: memref<8xi32>, %arg20: memref<8xi32>):
        %7 = "arith.constant"() <{value = 0 : index}> : () -> index
        %8 = "arith.constant"() <{value = 1 : index}> : () -> index
        %9 = "arith.constant"() <{value = 2 : index}> : () -> index
        %10 = "arith.constant"() <{value = 4 : index}> : () -> index
        "air.channel.put"(%7, %7, %arg19, %7, %10, %8) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 1, 1, 1, 0>, static_src_offsets = array<i64: -9223372036854775808>, static_src_sizes = array<i64: -9223372036854775808>, static_src_strides = array<i64: -9223372036854775808>}> : (index, index, memref<8xi32>, index, index, index) -> ()
        "air.channel.put"(%8, %7, %arg19, %10, %10, %8) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 1, 1, 1, 0>, static_src_offsets = array<i64: -9223372036854775808>, static_src_sizes = array<i64: -9223372036854775808>, static_src_strides = array<i64: -9223372036854775808>}> : (index, index, memref<8xi32>, index, index, index) -> ()
        %11 = "memref.alloc"() <{operandSegmentSizes = array<i32: 0, 0>}> : () -> memref<4xi32, 2>
        "air.herd"(%9, %8, %11, %arg20) <{operandSegmentSizes = array<i32: 0, 2, 2>, sym_name = "h"}> ({
        ^bb0(%arg21: index, %arg22: index, %arg23: index, %arg24: index, %arg25: memref<4xi32, 2>, %arg26: memref<8xi32>):
          %12 = "arith.constant"() <{value = 1 : index}> : () -> index
          %13 = "arith.constant"() <{value = 4 : index}> : () -> index
          %14 = "memref.alloc"() <{operandSegmentSizes = array<i32: 0, 0>}> : () -> memref<4xi32, 2>
          "air.channel.get"(%arg21, %arg22, %arg25) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 0, 0, 0>, static_dst_offsets = array<i64>, static_dst_sizes = array<i64>, static_dst_strides = array<i64>}> : (index, index, memref<4xi32, 2>) -> ()
          %15 = "air.channel.put"(%arg21, %arg22, %arg25) <{chan_name = @B, operandSegmentSizes = array<i32: 0, 2, 1, 0, 0, 0, 0>, static_src_offsets = array<i64>, static_src_sizes = array<i64>, static_src_strides = array<i64>}> : (index, index, memref<4xi32, 2>) -> !air.async.token
          "air.channel.get"(%arg21, %arg22, %14) <{chan_name = @B, operandSegmentSizes = array<i32: 0, 2, 1, 0, 0, 0>, static_dst_offsets = array<i64>, static_dst_sizes = array<i64>, static_dst_strides = array<i64>}> : (index, index, memref<4xi32, 2>) -> ()
          "air.wait_all"(%15) : (!air.async.token) -> ()
          %16 = "arith.muli"(%arg21, %13) <{overflowFlags = #arith.overflow<none>}> : (index, index) -> index
          "air.dma_memcpy_nd"(%arg26, %16, %13, %12, %14) <{operandSegmentSizes = array<i32: 0, 1, 1, 1, 1, 1, 0, 0, 0>, static_dst_offsets = array<i64: -9223372036854775808>, static_dst_sizes = array<i64: -9223372036854775808>, static_dst_strides = array<i64: -9223372036854775808>, static_src_offsets = array<i64>, static_src_sizes = array<i64>, static_src_strides = array<i64>}> : (memref<8xi32>, index, index, index, memref<4xi32, 2>) -> ()
          "memref.dealloc"(%14) : (memref<4xi32, 2>) -> ()
          "air.herd_terminator"() : () -> ()
        }) : (index, index, memref<4xi32, 2>, memref<8xi32>) -> ()
        "memref.dealloc"(%11) : (memref<4xi32, 2>) -> ()
        "air.segment_terminator"() : () -> ()
      }) : (memref<8xi32>, memref<8xi32>) -> ()
      "air.launch_terminator"() : () -> ()
    }) : (index, memref<8xi32>, memref<8xi32>) -> ()
    "func.return"() : () -> ()
  }) : () -> ()
  "func.func"() <{function_type = (memref<8xi32>, memref<8xi32>) -> (), sym_name = "read_after_herd"}> ({
  ^bb0(%arg0: memref<8xi32>, %arg1: memref<8xi32>):
    %0 = "arith.constant"() <{value = 1 : index}> : () -> index
    "air.launch"(%0, %arg0, %arg1) <{operandSegmentSizes = array<i32: 0, 1, 2>}> ({
    ^bb0(%arg2: index, %arg3: index, %arg4: memref<8xi32>, %arg5: memref<8xi32>):
      "air.segment"(%arg4, %arg5) <{operandSegmentSizes = array<i32: 0, 0, 2>, sym_name = "seg"}> ({
      ^bb0(%arg6: memref<8xi32>, %arg7: memref<8xi32>):
        %1 = "arith.constant"() <{value = 0 : index}> : () -> index
        %2 = "arith.constant"() <{value = 1 : index}> : () -> index
        %3 = "arith.constant"() <{value = 2 : index}> : () -> index
        %4 = "arith.constant"() <{value = 4 : index}> : () -> index
        "air.channel.put"(%1, %1, %arg6, %1, %4, %2) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 1, 1, 1, 0>, static_src_offsets = array<i64: -9223372036854775808>, static_src_sizes = array<i64: -9223372036854775808>, static_src_strides = array<i64: -9223372036854775808>}> : (index, index, memref<8xi32>, index, index, index) -> ()
        "air.channel.put"(%2, %1, %arg6, %4, %4, %2) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 1, 1, 1, 0>, static_src_offsets = array<i64: -9223372036854775808>, static_src_sizes = array<i64: -9223372036854775808>, static_src_strides = array<i64: -9223372036854775808>}> : (index, index, memref<8xi32>, index, index, index) -> ()
        %5 = "memref.alloc"() <{operandSegmentSizes = array<i32: 0, 0>}> : () -> memref<4xi32, 2>
        "air.herd"(%3, %2, %5) <{operandSegmentSizes = array<i32: 0, 2, 1>, sym_name = "h"}> ({
        ^bb0(%arg8: index, %arg9: index, %arg10: index, %arg11: index, %arg12: memref<4xi32, 2>):
          "air.channel.get"(%arg8, %arg9, %arg12) <{chan_name = @A, operandSegmentSizes = array<i32: 0, 2, 1, 0, 0, 0>, static_dst_offsets = array<i64>, static_dst_sizes = array<i64>, static_dst_strides = array<i64>}> : (index, index, memref<4xi32, 2>) -> ()
          "air.herd_terminator"() : () -> ()
        }) : (index, index, memref<4xi32, 2>) -> ()
        "air.dma_memcpy_nd"(%arg7, %1, %4, %2, %5) <{operandSegmentSizes = array<i32: 0, 1, 1, 1, 1, 1, 0, 0, 0>, static_dst_offsets = array<i64: -9223372036854775808>, static_dst_sizes = array<i64: -9223372036854775808>, static_dst_strides = array<i64: -9223372036854775808>, static_src_offsets = array<i64>, static_src_sizes = array<i64>, static_src_strides = array<i64>}> : (memref<8xi32>, index, index, index, memref<4xi32, 2>) -> ()
        "memref.dealloc"(%5) : (memref<4xi32, 2>) -> ()
        "air.segment_terminator"() : () -> ()
      }) : (memref<8xi32>, memref<8xi32>) -> ()
      "air.launch_terminator"() : () -> ()
    }) : (index, memref<8xi32>, memref<8xi32>) -> ()
    "func.return"() : () -> ()
  }) : () -> ()
}) : () -> ()
