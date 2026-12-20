; The C side of the export-throws test: a main whose second call throws.
;
; Built by build/llvm-test-objects.sh, which the llvm test runs need first.

declare i32 @risky(i32)

define i32 @main() {
  %first = call i32 @risky(i32 1)
  %second = call i32 @risky(i32 2)
  ret i32 0
}
