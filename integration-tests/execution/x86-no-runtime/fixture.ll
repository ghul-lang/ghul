; The runtime of the x86-no-runtime test: where the program starts, and the
; runtime functions it calls. Memory comes from a fixed block and is never
; given back. Nothing throws, and there is one thread.
;
; Built by build/llvm-test-objects.sh, which the llvm test runs need first.

target triple = "x86_64-unknown-linux-musl"

; The program is loaded above 2 GB, where only the large code model reaches a
; variable from code that isn't position independent.
@memory = internal global [1048576 x i8] zeroinitializer, code_model "large", align 16
@used = internal global i64 0, code_model "large"
@mutex = internal global i64 0, code_model "large"
@__ehdr_start = external hidden constant i8, code_model "large"

@"$ghul_abi_4" = constant i32 4
@"$ghul_threads_started" = global i8 0

declare i32 @"$ghul_entry"()

define void @_start() naked noreturn nounwind {
  call void asm sideeffect "xorl %ebp, %ebp; andq $$-16, %rsp; call ${0:P}; movl %eax, %edi; movl $$60, %eax; syscall", "X"(ptr @"$ghul_entry")
  unreachable
}

define i64 @fx_load_address() {
  %address = ptrtoint ptr @__ehdr_start to i64
  ret i64 %address
}

define ptr @"$ghul_alloc"(i64 %size) {
  %more = add i64 %size, 31
  %rounded = and i64 %more, -16
  %start = load i64, ptr @used
  %end = add i64 %start, %rounded
  store i64 %end, ptr @used
  %fits = icmp ule i64 %end, 1048576
  br i1 %fits, label %taken, label %full

taken:
  %address = getelementptr i8, ptr @memory, i64 %start
  ret ptr %address

full:
  call void @llvm.trap()
  unreachable
}

define ptr @"$ghul_alloc_atomic"(i64 %size) {
  %address = call ptr @"$ghul_alloc"(i64 %size)
  ret ptr %address
}

define void @"$ghul_static_init"(ptr %flag, ptr %initialise) {
  %state = load i32, ptr %flag
  %is_new = icmp eq i32 %state, 0
  br i1 %is_new, label %run, label %done

run:
  store i32 5, ptr %flag
  call void %initialise()
  store i32 2, ptr %flag
  br label %done

done:
  ret void
}

; Writes characters below 128 to the standard output, one at a time.
define void @"$ghul_host_write"(ptr %chars, i32 %length, i32 %stream) {
  %byte = alloca i8
  br label %next

next:
  %i = phi i32 [ 0, %0 ], [ %after, %write ]
  %is_more = icmp slt i32 %i, %length
  br i1 %is_more, label %write, label %done

write:
  %from = getelementptr i16, ptr %chars, i32 %i
  %char = load i16, ptr %from
  %narrow = trunc i16 %char to i8
  store i8 %narrow, ptr %byte
  %written = call i64 asm sideeffect "syscall", "={rax},{rax},{rdi},{rsi},{rdx},~{rcx},~{r11},~{memory}"(i64 1, i64 1, ptr %byte, i64 1)
  %after = add i32 %i, 1
  br label %next

done:
  ret void
}

define i64 @"$ghul_host_thread_id"() {
  ret i64 1
}

define ptr @"$ghul_host_mutex_new"() {
  ret ptr @mutex
}

define zeroext i1 @"$ghul_host_mutex_lock"(ptr %mutex) {
  ret i1 true
}

define zeroext i1 @"$ghul_host_mutex_unlock"(ptr %mutex) {
  ret i1 true
}

define void @"$ghul_throw"(ptr %exception) noreturn {
  call void @llvm.trap()
  unreachable
}

define void @"$ghul_throw_null_reference"() noreturn {
  call void @llvm.trap()
  unreachable
}

define i32 @"$ghul_personality"() {
  call void @llvm.trap()
  unreachable
}

define ptr @"$ghul_caught"(ptr %exception) {
  call void @llvm.trap()
  unreachable
}

define ptr @memcpy(ptr %to, ptr %from, i64 %size) {
  call { ptr, ptr, i64 } asm sideeffect "rep movsb", "={rdi},={rsi},={rcx},0,1,2,~{memory}"(ptr %to, ptr %from, i64 %size)
  ret ptr %to
}

define ptr @memset(ptr %to, i32 %value, i64 %size) {
  %byte = trunc i32 %value to i8
  call { ptr, i64 } asm sideeffect "rep stosb", "={rdi},={rcx},0,1,{al},~{memory}"(ptr %to, i64 %size, i8 %byte)
  ret ptr %to
}

declare void @llvm.trap()

; Around each call to a function the program declares.
define i32 @"$ghul_foreign_call_begin"(ptr %registers) {
  ret i32 0
}

define void @"$ghul_foreign_call_end"(i32 %entered) {
  ret void
}
