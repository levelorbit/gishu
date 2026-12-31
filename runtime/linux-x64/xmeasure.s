	.section	.text.000,"ax"
	.globl	g_os_arena_start
	.p2align	4
g_os_arena_start:
	xorl	%eax, %eax
	cmpl	$0, pool.3(%rip)
	jne	.LBB0_5
	cmpq	$0, pool.2(%rip)
	jne	.LBB0_5
	movb	$1, %al
	cmpq	$0, pool.0(%rip)
	jne	.LBB0_4
	pushq	%rax
	movl	$1048576, %edi
	callq	malloc@PLT
	movq	%rax, pool.0(%rip)
	testq	%rax, %rax
	setne	%al
	addq	$8, %rsp
.LBB0_4:
	movzbl	%al, %eax
	movl	%eax, pool.3(%rip)
.LBB0_5:
	retq

	.section	.text.001,"ax"
	.globl	g_os_arena_stop
	.p2align	4
g_os_arena_stop:
	xorl	%eax, %eax
	testq	%rdi, %rdi
	je	.LBB1_3
	cmpl	$0, pool.3(%rip)
	je	.LBB1_3
	movl	$0, pool.3(%rip)
	xorl	%eax, %eax
	cmpq	$0, pool.2(%rip)
	sete	%al
.LBB1_3:
	retq

	.section	.text.002,"ax"
	.globl	g_os_arena_release
	.p2align	4
g_os_arena_release:
	xorl	%eax, %eax
	cmpl	$0, pool.3(%rip)
	jne	.LBB2_3
	cmpq	$0, pool.2(%rip)
	jne	.LBB2_3
	pushq	%rax
	movq	pool.0(%rip), %rdi
	callq	free@PLT
	movq	$0, pool.0(%rip)
	movl	$1, %eax
	addq	$8, %rsp
.LBB2_3:
	retq

	.section	.text.003,"ax"
	.globl	g_os_meter_start
	.p2align	4
g_os_meter_start:
	cmpb	$0, meter.4(%rip)
	je	.LBB3_2
	xorl	%eax, %eax
	retq
.LBB3_2:
	movq	$0, meter.3(%rip)
	movq	$0, meter.2(%rip)
	movq	$0, meter.1(%rip)
	movq	$0, meter.0(%rip)
	movb	$1, meter.4(%rip)
	movl	$1, %eax
	retq

	.section	.text.004,"ax"
	.globl	g_os_meter_stop
	.p2align	4
g_os_meter_stop:
	movq	$-1, %rax
	cmpb	$1, meter.4(%rip)
	jne	.LBB4_2
	movb	$0, meter.4(%rip)
	movq	meter.0(%rip), %rax
.LBB4_2:
	retq

	.section	.text.005,"ax"
	.globl	g_os_meter_bytes
	.p2align	4
g_os_meter_bytes:
	movq	meter.1(%rip), %rax
	retq

	.section	.text.006,"ax"
	.globl	g_os_meter_heap
	.p2align	4
g_os_meter_heap:
	movq	meter.2(%rip), %rax
	retq

	.section	.text.007,"ax"
	.globl	g_os_meter_heap_bytes
	.p2align	4
g_os_meter_heap_bytes:
	movq	meter.3(%rip), %rax
	retq

	.section	.text.008,"ax"
	.globl	gi_meter_hooks
	.p2align	4
gi_meter_hooks:
	leaq	arena_alloc(%rip), %rax
	movq	%rax, gi_meter_hooks.hooks(%rip)
	leaq	gi_meter_hooks.hooks(%rip), %rax
	leaq	arena_zero(%rip), %rcx
	movq	%rcx, gi_meter_hooks.hooks+8(%rip)
	leaq	arena_resize(%rip), %rcx
	movq	%rcx, gi_meter_hooks.hooks+16(%rip)
	leaq	arena_free(%rip), %rcx
	movq	%rcx, gi_meter_hooks.hooks+24(%rip)
	movq	gi_allocator@GOTPCREL(%rip), %rcx
	movq	%rax, (%rcx)
	retq

	.section	.text.009,"ax"
	.p2align	4
arena_alloc:
	leaq	-1(%rdi), %rax
	cmpq	$1048575, %rax
	ja	.LBB9_7
	cmpl	$0, pool.3(%rip)
	je	.LBB9_7
	leal	15(%rdi), %ecx
	andl	$4194288, %ecx
	addq	$16, %rcx
	movq	pool.1(%rip), %rdx
	movl	$1048576, %eax
	subq	%rdx, %rax
	cmpq	%rax, %rcx
	jbe	.LBB9_3
.LBB9_7:
	cmpb	$1, meter.4(%rip)
	jne	malloc@PLT
	movabsq	$9223372036854775807, %rdx
	movq	meter.0(%rip), %rax
	cmpq	%rdx, %rax
	je	.LBB9_10
	movq	meter.1(%rip), %rcx
	subq	%rcx, %rdx
	cmpq	%rdx, %rdi
	jbe	.LBB9_11
.LBB9_10:
	movb	$0, meter.4(%rip)
	jmp	malloc@PLT
.LBB9_3:
	movq	pool.0(%rip), %rsi
	leaq	(%rsi,%rdx), %rax
	addq	$16, %rax
	movq	%rdi, 8(%rsi,%rdx)
	incq	pool.2(%rip)
	addq	%rdx, %rcx
	movq	%rcx, pool.1(%rip)
	cmpb	$1, meter.4(%rip)
	jne	.LBB9_14
	movabsq	$9223372036854775807, %rsi
	movq	meter.0(%rip), %rcx
	cmpq	%rsi, %rcx
	je	.LBB9_6
	movq	meter.1(%rip), %rdx
	subq	%rdx, %rsi
	cmpq	%rsi, %rdi
	jbe	.LBB9_13
.LBB9_6:
	movb	$0, meter.4(%rip)
	retq
.LBB9_11:
	incq	%rax
	movq	%rax, meter.0(%rip)
	addq	%rdi, %rcx
	incq	meter.2(%rip)
	movq	%rcx, meter.1(%rip)
	addq	%rdi, meter.3(%rip)
	jmp	malloc@PLT
.LBB9_13:
	incq	%rcx
	movq	%rcx, meter.0(%rip)
	addq	%rdi, %rdx
	movq	%rdx, meter.1(%rip)
.LBB9_14:
	retq

	.section	.text.010,"ax"
	.p2align	4
arena_zero:
	pushq	%rbx
	movq	%rsi, %rbx
	testq	%rsi, %rsi
	je	.LBB10_3
	movq	%rbx, %rax
	mulq	%rdi
	jo	.LBB10_2
.LBB10_3:
	imulq	%rdi, %rbx
	movq	%rbx, %rdi
	callq	arena_alloc
	testq	%rax, %rax
	je	.LBB10_2
	movq	%rax, %rdi
	xorl	%esi, %esi
	movq	%rbx, %rdx
	movq	%rax, %rbx
	callq	memset@PLT
	movq	%rbx, %rax
	popq	%rbx
	retq
.LBB10_2:
	xorl	%eax, %eax
	popq	%rbx
	retq

	.section	.text.011,"ax"
	.p2align	4
arena_resize:
	testq	%rdi, %rdi
	je	.LBB11_26
	movq	pool.0(%rip), %rcx
	testq	%rcx, %rcx
	setne	%dl
	movq	%rdi, %rax
	subq	%rcx, %rax
	cmpq	$1048576, %rax
	setb	%cl
	testb	%cl, %dl
	jne	.LBB11_8
	cmpb	$1, meter.4(%rip)
	jne	realloc@PLT
	movabsq	$9223372036854775807, %rdx
	movq	meter.0(%rip), %rax
	cmpq	%rdx, %rax
	je	.LBB11_5
	movq	meter.1(%rip), %rcx
	subq	%rcx, %rdx
	cmpq	%rdx, %rsi
	jbe	.LBB11_6
.LBB11_5:
	movb	$0, meter.4(%rip)
	jmp	realloc@PLT
.LBB11_26:
	movq	%rsi, %rdi
	jmp	arena_alloc
.LBB11_8:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	movq	-8(%rdi), %rbx
	leaq	15(%rbx), %rcx
	andq	$-16, %rcx
	addq	%rax, %rcx
	movq	pool.1(%rip), %rdx
	cmpq	%rbx, %rsi
	jbe	.LBB11_11
	movl	$1048576, %r8d
	subq	%rax, %r8
	cmpq	%r8, %rsi
	ja	.LBB11_18
	cmpq	%rdx, %rcx
	jne	.LBB11_18
.LBB11_11:
	cmpq	%rdx, %rcx
	jne	.LBB11_13
	leaq	15(%rsi), %rcx
	andq	$-16, %rcx
	addq	%rcx, %rax
	movq	%rax, pool.1(%rip)
.LBB11_13:
	movq	%rsi, -8(%rdi)
	cmpb	$1, meter.4(%rip)
	jne	.LBB11_25
	movabsq	$9223372036854775807, %rdx
	movq	meter.0(%rip), %rax
	cmpq	%rdx, %rax
	je	.LBB11_16
	movq	meter.1(%rip), %rcx
	subq	%rcx, %rdx
	cmpq	%rdx, %rsi
	jbe	.LBB11_17
.LBB11_16:
	movb	$0, meter.4(%rip)
	jmp	.LBB11_25
.LBB11_18:
	movq	%rdi, %r15
	movq	%rsi, %rdi
	callq	arena_alloc
	testq	%rax, %rax
	je	.LBB11_19
	movq	%rax, %r14
	movq	%rax, %rdi
	movq	%r15, %rsi
	movq	%rbx, %rdx
	callq	memcpy@PLT
	movq	pool.0(%rip), %rax
	testq	%rax, %rax
	sete	%cl
	movq	%r15, %rdx
	subq	%rax, %rdx
	cmpq	$1048576, %rdx
	setae	%al
	orb	%cl, %al
	je	.LBB11_21
	movq	%r15, %rdi
	callq	free@PLT
	jmp	.LBB11_24
.LBB11_6:
	incq	%rax
	movq	%rax, meter.0(%rip)
	addq	%rsi, %rcx
	incq	meter.2(%rip)
	movq	%rcx, meter.1(%rip)
	addq	%rsi, meter.3(%rip)
	jmp	realloc@PLT
.LBB11_19:
	xorl	%edi, %edi
	jmp	.LBB11_25
.LBB11_17:
	incq	%rax
	movq	%rax, meter.0(%rip)
	addq	%rsi, %rcx
	movq	%rcx, meter.1(%rip)
	jmp	.LBB11_25
.LBB11_21:
	decq	pool.2(%rip)
	jne	.LBB11_24
	movq	$0, pool.1(%rip)
.LBB11_24:
	movq	%r14, %rdi
.LBB11_25:
	movq	%rdi, %rax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq

	.section	.text.012,"ax"
	.p2align	4
arena_free:
	movq	pool.0(%rip), %rax
	testq	%rax, %rax
	sete	%cl
	movq	%rdi, %rdx
	subq	%rax, %rdx
	cmpq	$1048576, %rdx
	setae	%al
	orb	%cl, %al
	jne	free@PLT
	decq	pool.2(%rip)
	je	.LBB12_2
	retq
.LBB12_2:
	movq	$0, pool.1(%rip)
	retq

	.section	.text.013,"ax"
	.globl	gi_count_start
	.p2align	4
gi_count_start:
	leaq	arena_alloc(%rip), %rax
	movq	%rax, gi_meter_hooks.hooks(%rip)
	leaq	gi_meter_hooks.hooks(%rip), %rax
	leaq	arena_zero(%rip), %rcx
	movq	%rcx, gi_meter_hooks.hooks+8(%rip)
	leaq	arena_resize(%rip), %rcx
	movq	%rcx, gi_meter_hooks.hooks+16(%rip)
	leaq	arena_free(%rip), %rcx
	movq	%rcx, gi_meter_hooks.hooks+24(%rip)
	movq	gi_allocator@GOTPCREL(%rip), %rcx
	movq	%rax, (%rcx)
	cmpb	$1, meter.4(%rip)
	je	.LBB13_2
	movq	$0, meter.3(%rip)
	movq	$0, meter.2(%rip)
	movq	$0, meter.1(%rip)
	movq	$0, meter.0(%rip)
	movb	$1, meter.4(%rip)
	retq
.LBB13_2:
	pushq	%rax
	leaq	.L.str(%rip), %rdi
	movl	$52, %esi
	callq	gi_fault_line@PLT

	.section	.text.014,"ax"
	.globl	gi_count_stop
	.p2align	4
gi_count_stop:
	pushq	%rax
	cmpb	$1, meter.4(%rip)
	jne	.LBB14_2
	movb	$0, meter.4(%rip)
	movq	meter.0(%rip), %rdi
	testq	%rdi, %rdi
	js	.LBB14_2
	callq	gi_print_int@PLT
	movq	meter.1(%rip), %rdi
	callq	gi_print_int@PLT
	movq	meter.2(%rip), %rdi
	callq	gi_print_int@PLT
	movq	meter.3(%rip), %rdi
	popq	%rax
	jmp	gi_print_int@PLT
.LBB14_2:
	leaq	.L.str.1(%rip), %rdi
	movl	$47, %esi
	callq	gi_fault_line@PLT

	.section	.text.015,"ax"
	.globl	gi_trial_begin
	.p2align	4
gi_trial_begin:
	pushq	%rbp
	pushq	%r14
	pushq	%rbx
	movq	%rdi, pointer_result(%rip)
	movq	$-20, index_sample(%rip)
	movq	$1, batch(%rip)
	movq	$1, remaining(%rip)
	movl	$4000, %r14d
	movl	$64, %ebp
	callq	g_os_now@PLT
	movq	%rax, %rbx
	.p2align	4
.LBB15_1:
	callq	g_os_now@PLT
	movq	%rax, %rcx
	subq	%rbx, %rcx
	jl	.LBB15_4
	cmpq	%r14, %rcx
	cmovgeq	%r14, %rcx
	cmpq	%rbx, %rax
	cmovgq	%rcx, %r14
	movq	%rax, %rbx
	decl	%ebp
	jne	.LBB15_1
	cmpq	$126, %r14
	movl	$125, %eax
	cmovgeq	%r14, %rax
	shlq	$4, %rax
	movq	%rax, threshold(%rip)
	callq	g_os_now@PLT
	movq	%rax, start(%rip)
	popq	%rbx
	popq	%r14
	popq	%rbp
	retq
.LBB15_4:
	leaq	.L.str.2(%rip), %rdi
	movl	$42, %esi
	callq	gi_fault_line@PLT

	.section	.text.016,"ax"
	.globl	gi_trial_step
	.p2align	4
gi_trial_step:
	pushq	%r14
	pushq	%rbx
	pushq	%rax
	cmpq	$-20, index_sample(%rip)
	jne	.LBB16_2
	movq	%rdi, expected(%rip)
	jmp	.LBB16_6
.LBB16_2:
	cmpq	$0, pointer_result(%rip)
	movq	expected(%rip), %rsi
	je	.LBB16_5
	movq	%rdi, %rbx
	callq	gi_equal@PLT
	testq	%rax, %rax
	je	.LBB16_31
	movq	%rbx, %rdi
	callq	gi_drop@PLT
	jmp	.LBB16_6
.LBB16_5:
	cmpq	%rsi, %rdi
	jne	.LBB16_31
.LBB16_6:
	decq	remaining(%rip)
	jne	.LBB16_10
	movq	index_sample(%rip), %rax
	testq	%rax, %rax
	js	.LBB16_8
	callq	g_os_now@PLT
	subq	start(%rip), %rax
	jle	.LBB16_33
	movq	index_sample(%rip), %rcx
	leaq	1(%rcx), %rdx
	movq	%rdx, index_sample(%rip)
	leaq	samples(%rip), %r14
	movq	%rax, (%r14,%rcx,8)
	cmpq	$1000, %rdx
	je	.LBB16_25
.LBB16_20:
	cmpq	$0, index_sample(%rip)
	movl	$1, %eax
	js	.LBB16_22
	movq	batch(%rip), %rax
.LBB16_22:
	movq	%rax, remaining(%rip)
	callq	g_os_now@PLT
	movq	%rax, start(%rip)
	jmp	.LBB16_10
.LBB16_8:
	incq	%rax
	movq	%rax, index_sample(%rip)
	testb	$3, %al
	je	.LBB16_11
	movq	$1, remaining(%rip)
.LBB16_10:
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	retq
.LBB16_11:
	callq	g_os_now@PLT
	movq	start(%rip), %rdx
	movq	%rax, %rdi
	subq	%rdx, %rdi
	js	.LBB16_32
	cmpq	threshold(%rip), %rdi
	jge	.LBB16_20
	movq	%rax, %rcx
	movl	$4096, %esi
	movl	$4096, %eax
	cmpq	%rdx, %rcx
	je	.LBB16_18
	cmpq	$64000, %rdi
	ja	.LBB16_15
	movl	$64000, %eax
	xorl	%edx, %edx
	divl	%edi
	jmp	.LBB16_17
.LBB16_15:
	xorl	%eax, %eax
.LBB16_17:
	incq	%rax
.LBB16_18:
	cmpq	$4096, %rax
	cmovbq	%rax, %rsi
	cmpq	%rsi, batch(%rip)
	jge	.LBB16_20
	movq	%rsi, batch(%rip)
	jmp	.LBB16_20
.LBB16_31:
	leaq	.L.str.3(%rip), %rdi
	movl	$49, %esi
	callq	gi_fault_line@PLT
.LBB16_33:
	leaq	.L.str.4(%rip), %rdi
	movl	$40, %esi
	callq	gi_fault_line@PLT
.LBB16_25:
	cmpq	$0, pointer_result(%rip)
	je	.LBB16_27
	movq	expected(%rip), %rdi
	callq	gi_drop@PLT
.LBB16_27:
	callq	g_os_peak@PLT
	movq	%rax, %rbx
	movabsq	$-9223372036854775807, %rax
	leaq	(%rbx,%rax), %rcx
	incq	%rax
	cmpq	%rax, %rcx
	jae	.LBB16_28
	leaq	.L.str.5(%rip), %rdi
	movl	$36, %esi
	callq	gi_fault_line@PLT
.LBB16_28:
	movq	batch(%rip), %rdi
	callq	gi_print_int@PLT
	movq	%rbx, %rdi
	callq	gi_print_int@PLT
	xorl	%ebx, %ebx
.LBB16_29:
	movq	(%rbx,%r14), %rdi
	callq	gi_print_int@PLT
	addq	$8, %rbx
	cmpq	$8000, %rbx
	jne	.LBB16_29
	xorl	%edi, %edi
	callq	exit@PLT
.LBB16_32:
	leaq	.L.str.2(%rip), %rdi
	movl	$42, %esi
	callq	gi_fault_line@PLT

	.section	.bss.017,"aw",@nobits
	.p2align	3
pool.0:
	.quad	0

	.section	.bss.018,"aw",@nobits
	.p2align	3
pool.1:
	.quad	0

	.section	.bss.019,"aw",@nobits
	.p2align	3
pool.2:
	.quad	0

	.section	.bss.020,"aw",@nobits
	.p2align	3
pool.3:
	.long	0

	.section	.bss.021,"aw",@nobits
	.p2align	3
meter.0:
	.quad	0

	.section	.bss.022,"aw",@nobits
	.p2align	3
meter.1:
	.quad	0

	.section	.bss.023,"aw",@nobits
	.p2align	3
meter.2:
	.quad	0

	.section	.bss.024,"aw",@nobits
	.p2align	3
meter.3:
	.quad	0

	.section	.bss.025,"aw",@nobits
	.p2align	3
meter.4:
	.byte	0

	.section	.bss.026,"aw",@nobits
	.p2align	3
gi_meter_hooks.hooks:
	.zero	32

	.section	.rodata.027,"a"
.L.str:
	.asciz	"MeasurementError  Cannot start allocation counting.\n"
.L.str.1:
	.asciz	"MeasurementError  Allocation counter overflow.\n"

	.section	.bss.028,"aw",@nobits
	.p2align	3
pointer_result:
	.quad	0

	.section	.bss.029,"aw",@nobits
	.p2align	3
index_sample:
	.quad	0

	.section	.bss.030,"aw",@nobits
	.p2align	3
batch:
	.quad	0

	.section	.bss.031,"aw",@nobits
	.p2align	3
remaining:
	.quad	0

	.section	.rodata.032,"a"
.L.str.2:
	.asciz	"ClockError  Monotonic time went backwards\n"

	.section	.bss.033,"aw",@nobits
	.p2align	3
threshold:
	.quad	0

	.section	.bss.034,"aw",@nobits
	.p2align	3
start:
	.quad	0

	.section	.bss.035,"aw",@nobits
	.p2align	3
expected:
	.quad	0

	.section	.rodata.036,"a"
.L.str.3:
	.asciz	"ClockMismatch  Result changed during measurement\n"
.L.str.4:
	.asciz	"ClockError  Nonpositive sample duration\n"

	.section	.bss.037,"aw",@nobits
	.p2align	4
samples:
	.zero	8000

	.section	.rodata.038,"a"
.L.str.5:
	.asciz	"ClockError  Peak memory unavailable\n"
