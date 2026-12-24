; The C side of the reached-library-bodies-keep-exports test: fx_through_c
; returns fx_next(fx_twice(n)), both of which the library exports.
;
; Built by build/llvm-test-objects.sh, which the llvm test runs need first.

declare i32 @fx_twice(i32)
declare i32 @fx_next(i32)

define i32 @fx_through_c(i32 %n) {
  %twice = call i32 @fx_twice(i32 %n)
  %next = call i32 @fx_next(i32 %twice)
  ret i32 %next
}
