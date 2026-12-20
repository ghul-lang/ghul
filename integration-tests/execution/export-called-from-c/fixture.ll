; The C side of the export-called-from-c test, as a C compiler would write it:
; a program whose main calls the functions the ghūl program exports.
;
; Built by build/llvm-test-objects.sh, which the llvm test runs need first.

declare void @show(i64)
declare signext i16 @add_small(i8 signext, i16 zeroext)
declare double @halve(double)
declare i32 @tally_twice(i32)
declare i32 @fill(ptr, ptr)
declare ptr @next_int(ptr)
declare i64 @worker(i64)

declare i32 @pthread_create(ptr, ptr, ptr, ptr)
declare i32 @pthread_join(i64, ptr)

define i32 @main() {
entry:
  %small = call signext i16 @add_small(i8 signext -5, i16 zeroext 60000)
  %small.wide = sext i16 %small to i64
  call void @show(i64 %small.wide)

  %half = call double @halve(double 5.0)
  %half.tenths = fmul double %half, 10.0
  %half.wide = fptosi double %half.tenths to i64
  call void @show(i64 %half.wide)

  %twice = call i32 @tally_twice(i32 21)
  %twice.wide = sext i32 %twice to i64
  call void @show(i64 %twice.wide)

  %buffer = alloca [16 x i8]
  %length = alloca i64
  store i64 4, ptr %length
  %short = call i32 @fill(ptr %buffer, ptr %length)
  %short.wide = sext i32 %short to i64
  call void @show(i64 %short.wide)

  store i64 16, ptr %length
  %filled = call i32 @fill(ptr %buffer, ptr %length)
  %filled.length = load i64, ptr %length
  call void @show(i64 %filled.length)
  %last = getelementptr i8, ptr %buffer, i64 8
  %last.byte = load i8, ptr %last
  %last.wide = zext i8 %last.byte to i64
  call void @show(i64 %last.wide)

  %pair = alloca [2 x i32]
  %second = getelementptr i32, ptr %pair, i64 1
  store i32 99, ptr %second
  %found = call ptr @next_int(ptr %pair)
  %found.value = load i32, ptr %found
  %found.wide = sext i32 %found.value to i64
  call void @show(i64 %found.wide)

  %threads = alloca [8 x i64]
  br label %start

start:
  %i = phi i64 [ 0, %entry ], [ %i.next, %start ]
  %slot = getelementptr i64, ptr %threads, i64 %i
  %argument = inttoptr i64 %i to ptr
  %created = call i32 @pthread_create(ptr %slot, ptr null, ptr @worker, ptr %argument)
  %i.next = add i64 %i, 1
  %started = icmp eq i64 %i.next, 8
  br i1 %started, label %join, label %start

join:
  %j = phi i64 [ 0, %start ], [ %j.next, %join ]
  %result = alloca i64
  %joined.slot = getelementptr i64, ptr %threads, i64 %j
  %thread = load i64, ptr %joined.slot
  %joined = call i32 @pthread_join(i64 %thread, ptr %result)
  %answer = load i64, ptr %result
  %expected = call i64 @worker(i64 %j)
  %difference = sub i64 %answer, %expected
  call void @show(i64 %difference)
  %j.next = add i64 %j, 1
  %done = icmp eq i64 %j.next, 8
  br i1 %done, label %finish, label %join

finish:
  ret i32 7
}
