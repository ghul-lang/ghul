; The C side of the export-called-by-a-library test: fx_sum_of adds what the
; program's fx_value returns for 0 up to its argument.
;
; Built by build/llvm-test-objects.sh, which the llvm test runs need first.

declare i32 @fx_value(i32)

define i32 @fx_sum_of(i32 %count) {
entry:
  br label %next

next:
  %i = phi i32 [ 0, %entry ], [ %i.next, %next ]
  %sum = phi i32 [ 0, %entry ], [ %sum.next, %next ]
  %value = call i32 @fx_value(i32 %i)
  %sum.next = add i32 %sum, %value
  %i.next = add i32 %i, 1
  %done = icmp sge i32 %i.next, %count
  br i1 %done, label %finish, label %next

finish:
  ret i32 %sum.next
}
