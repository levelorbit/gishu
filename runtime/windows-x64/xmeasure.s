	.section	.text$000,"xr"
	.globl	g_os_arena_start
	.p2align	4
g_os_arena_start:
	.seh_proc	g_os_arena_start
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	xorl	%eax, %eax
	cmpl	$0, pool.3(%rip)
	jne	.LBB0_5
	cmpq	$0, pool.2(%rip)
	jne	.LBB0_5
	movb	$1, %al
	cmpq	$0, pool.0(%rip)
	jne	.LBB0_4
	movl	$1048576, %ecx
	callq	malloc
	movq	%rax, pool.0(%rip)
	testq	%rax, %rax
	setne	%al
.LBB0_4:
	movzbl	%al, %eax
	movl	%eax, pool.3(%rip)
.LBB0_5:
	addq	$40, %rsp
	retq
	.seh_endproc

	.section	.text$001,"xr"
	.globl	g_os_arena_stop
	.p2align	4
g_os_arena_stop:
	xorl	%eax, %eax
	testq	%rcx, %rcx
	je	.LBB1_3
	cmpl	$0, pool.3(%rip)
	je	.LBB1_3
	movl	$0, pool.3(%rip)
	xorl	%eax, %eax
	cmpq	$0, pool.2(%rip)
	sete	%al
.LBB1_3:
	retq

	.section	.text$002,"xr"
	.globl	g_os_arena_release
	.p2align	4
g_os_arena_release:
	.seh_proc	g_os_arena_release
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	xorl	%eax, %eax
	cmpl	$0, pool.3(%rip)
	jne	.LBB2_3
	cmpq	$0, pool.2(%rip)
	jne	.LBB2_3
	movq	pool.0(%rip), %rcx
	callq	free
	movq	$0, pool.0(%rip)
	movl	$1, %eax
.LBB2_3:
	addq	$40, %rsp
	retq
	.seh_endproc

	.section	.text$003,"xr"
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

	.section	.text$004,"xr"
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

	.section	.text$005,"xr"
	.globl	g_os_meter_bytes
	.p2align	4
g_os_meter_bytes:
	movq	meter.1(%rip), %rax
	retq

	.section	.text$006,"xr"
	.globl	g_os_meter_heap
	.p2align	4
g_os_meter_heap:
	movq	meter.2(%rip), %rax
	retq

	.section	.text$007,"xr"
	.globl	g_os_meter_heap_bytes
	.p2align	4
g_os_meter_heap_bytes:
	movq	meter.3(%rip), %rax
	retq

	.section	.text$008,"xr"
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
	movq	%rax, gi_allocator(%rip)
	retq

	.section	.text$009,"xr"
	.p2align	4
arena_alloc:
	leaq	-1(%rcx), %rax
	cmpq	$1048575, %rax
	ja	.LBB9_7
	cmpl	$0, pool.3(%rip)
	je	.LBB9_7
	leal	15(%rcx), %edx
	andl	$4194288, %edx
	addq	$16, %rdx
	movq	pool.1(%rip), %r8
	movl	$1048576, %eax
	subq	%r8, %rax
	cmpq	%rax, %rdx
	jbe	.LBB9_3
.LBB9_7:
	cmpb	$1, meter.4(%rip)
	jne	malloc
	movabsq	$9223372036854775807, %r8
	movq	meter.0(%rip), %rax
	cmpq	%r8, %rax
	je	.LBB9_10
	movq	meter.1(%rip), %rdx
	subq	%rdx, %r8
	cmpq	%r8, %rcx
	jbe	.LBB9_11
.LBB9_10:
	movb	$0, meter.4(%rip)
	jmp	malloc
.LBB9_3:
	movq	pool.0(%rip), %r9
	leaq	(%r9,%r8), %rax
	addq	$16, %rax
	movq	%rcx, 8(%r9,%r8)
	incq	pool.2(%rip)
	addq	%r8, %rdx
	movq	%rdx, pool.1(%rip)
	cmpb	$1, meter.4(%rip)
	jne	.LBB9_14
	movabsq	$9223372036854775807, %r9
	movq	meter.0(%rip), %rdx
	cmpq	%r9, %rdx
	je	.LBB9_6
	movq	meter.1(%rip), %r8
	subq	%r8, %r9
	cmpq	%r9, %rcx
	jbe	.LBB9_13
.LBB9_6:
	movb	$0, meter.4(%rip)
	retq
.LBB9_11:
	incq	%rax
	movq	%rax, meter.0(%rip)
	addq	%rcx, %rdx
	incq	meter.2(%rip)
	movq	%rdx, meter.1(%rip)
	addq	%rcx, meter.3(%rip)
	jmp	malloc
.LBB9_13:
	incq	%rdx
	movq	%rdx, meter.0(%rip)
	addq	%rcx, %r8
	movq	%r8, meter.1(%rip)
.LBB9_14:
	retq

	.section	.text$010,"xr"
	.p2align	4
arena_zero:
	.seh_proc	arena_zero
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%rdx, %rsi
	testq	%rdx, %rdx
	je	.LBB10_3
	movq	%rsi, %rax
	mulq	%rcx
	jo	.LBB10_5
.LBB10_3:
	imulq	%rcx, %rsi
	movq	%rsi, %rcx
	callq	arena_alloc
	testq	%rax, %rax
	je	.LBB10_5
	movq	%rax, %rcx
	xorl	%edx, %edx
	movq	%rsi, %r8
	movq	%rax, %rsi
	callq	memset
	movq	%rsi, %rax
	jmp	.LBB10_6
.LBB10_5:
	xorl	%eax, %eax
.LBB10_6:
	addq	$32, %rsp
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$011,"xr"
	.p2align	4
arena_resize:
	.seh_proc	arena_resize
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	testq	%rcx, %rcx
	je	.LBB11_26
	movq	pool.0(%rip), %r8
	testq	%r8, %r8
	setne	%r9b
	movq	%rcx, %rax
	subq	%r8, %rax
	cmpq	$1048576, %rax
	setb	%r8b
	testb	%r8b, %r9b
	jne	.LBB11_8
	cmpb	$1, meter.4(%rip)
	jne	.LBB11_7
	movabsq	$9223372036854775807, %r9
	movq	meter.0(%rip), %rax
	cmpq	%r9, %rax
	je	.LBB11_5
	movq	meter.1(%rip), %r8
	subq	%r8, %r9
	cmpq	%r9, %rdx
	jbe	.LBB11_6
.LBB11_5:
	movb	$0, meter.4(%rip)
	jmp	.LBB11_7
.LBB11_26:
	movq	%rdx, %rcx
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	jmp	arena_alloc
.LBB11_8:
	movq	-8(%rcx), %rsi
	leaq	15(%rsi), %r8
	andq	$-16, %r8
	addq	%rax, %r8
	movq	pool.1(%rip), %r9
	cmpq	%rsi, %rdx
	jbe	.LBB11_11
	movl	$1048576, %r10d
	subq	%rax, %r10
	cmpq	%r10, %rdx
	ja	.LBB11_18
	cmpq	%r9, %r8
	jne	.LBB11_18
.LBB11_11:
	cmpq	%r9, %r8
	jne	.LBB11_13
	leaq	15(%rdx), %r8
	andq	$-16, %r8
	addq	%r8, %rax
	movq	%rax, pool.1(%rip)
.LBB11_13:
	movq	%rdx, -8(%rcx)
	cmpb	$1, meter.4(%rip)
	jne	.LBB11_25
	movabsq	$9223372036854775807, %r9
	movq	meter.0(%rip), %rax
	cmpq	%r9, %rax
	je	.LBB11_16
	movq	meter.1(%rip), %r8
	subq	%r8, %r9
	cmpq	%r9, %rdx
	jbe	.LBB11_17
.LBB11_16:
	movb	$0, meter.4(%rip)
	jmp	.LBB11_25
.LBB11_18:
	movq	%rcx, %rbx
	movq	%rdx, %rcx
	callq	arena_alloc
	testq	%rax, %rax
	je	.LBB11_19
	movq	%rax, %rdi
	movq	%rax, %rcx
	movq	%rbx, %rdx
	movq	%rsi, %r8
	callq	memcpy
	movq	pool.0(%rip), %rax
	testq	%rax, %rax
	sete	%dl
	movq	%rbx, %r8
	subq	%rax, %r8
	cmpq	$1048576, %r8
	setae	%al
	orb	%dl, %al
	je	.LBB11_21
	movq	%rbx, %rcx
	callq	free
	jmp	.LBB11_24
.LBB11_6:
	incq	%rax
	movq	%rax, meter.0(%rip)
	addq	%rdx, %r8
	incq	meter.2(%rip)
	movq	%r8, meter.1(%rip)
	addq	%rdx, meter.3(%rip)
.LBB11_7:
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	jmp	realloc
.LBB11_19:
	xorl	%ecx, %ecx
	jmp	.LBB11_25
.LBB11_17:
	incq	%rax
	movq	%rax, meter.0(%rip)
	addq	%rdx, %r8
	movq	%r8, meter.1(%rip)
	jmp	.LBB11_25
.LBB11_21:
	decq	pool.2(%rip)
	jne	.LBB11_24
	movq	$0, pool.1(%rip)
.LBB11_24:
	movq	%rdi, %rcx
.LBB11_25:
	movq	%rcx, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$012,"xr"
	.p2align	4
arena_free:
	movq	pool.0(%rip), %rax
	testq	%rax, %rax
	sete	%dl
	movq	%rcx, %r8
	subq	%rax, %r8
	cmpq	$1048576, %r8
	setae	%al
	orb	%dl, %al
	jne	free
	decq	pool.2(%rip)
	je	.LBB12_2
	retq
.LBB12_2:
	movq	$0, pool.1(%rip)
	retq

	.section	.text$013,"xr"
	.globl	gi_count_start
	.p2align	4
gi_count_start:
	.seh_proc	gi_count_start
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	leaq	arena_alloc(%rip), %rax
	movq	%rax, gi_meter_hooks.hooks(%rip)
	leaq	gi_meter_hooks.hooks(%rip), %rax
	leaq	arena_zero(%rip), %rcx
	movq	%rcx, gi_meter_hooks.hooks+8(%rip)
	leaq	arena_resize(%rip), %rcx
	movq	%rcx, gi_meter_hooks.hooks+16(%rip)
	leaq	arena_free(%rip), %rcx
	movq	%rcx, gi_meter_hooks.hooks+24(%rip)
	movq	%rax, gi_allocator(%rip)
	cmpb	$1, meter.4(%rip)
	je	.LBB13_2
	movq	$0, meter.3(%rip)
	movq	$0, meter.2(%rip)
	movq	$0, meter.1(%rip)
	movq	$0, meter.0(%rip)
	movb	$1, meter.4(%rip)
	addq	$40, %rsp
	retq
.LBB13_2:
	leaq	.Lconst0(%rip), %rcx
	movl	$52, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$014,"xr"
	.globl	gi_count_stop
	.p2align	4
gi_count_stop:
	.seh_proc	gi_count_stop
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	cmpb	$1, meter.4(%rip)
	jne	.LBB14_2
	movb	$0, meter.4(%rip)
	movq	meter.0(%rip), %rcx
	testq	%rcx, %rcx
	js	.LBB14_2
	callq	gi_print_int
	movq	meter.1(%rip), %rcx
	callq	gi_print_int
	movq	meter.2(%rip), %rcx
	callq	gi_print_int
	movq	meter.3(%rip), %rcx
	addq	$40, %rsp
	jmp	gi_print_int
.LBB14_2:
	leaq	.Lconst1(%rip), %rcx
	movl	$47, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$015,"xr"
	.globl	gi_trial_begin
	.p2align	4
gi_trial_begin:
	.seh_proc	gi_trial_begin
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%rcx, pointer_result(%rip)
	movq	$-20, index_sample(%rip)
	movq	$1, batch(%rip)
	movq	$1, remaining(%rip)
	movl	$4000, %edi
	movl	$64, %ebx
	callq	g_os_now
	movq	%rax, %rsi
	.p2align	4
.LBB15_1:
	callq	g_os_now
	movq	%rax, %rcx
	subq	%rsi, %rcx
	jl	.LBB15_4
	cmpq	%rdi, %rcx
	cmovgeq	%rdi, %rcx
	cmpq	%rsi, %rax
	cmovgq	%rcx, %rdi
	movq	%rax, %rsi
	decl	%ebx
	jne	.LBB15_1
	cmpq	$126, %rdi
	movl	$125, %eax
	cmovgeq	%rdi, %rax
	shlq	$4, %rax
	movq	%rax, threshold(%rip)
	callq	g_os_now
	movq	%rax, start(%rip)
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB15_4:
	leaq	.Lconst2(%rip), %rcx
	movl	$42, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$016,"xr"
	.globl	gi_trial_step
	.p2align	4
gi_trial_step:
	.seh_proc	gi_trial_step
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	cmpq	$-20, index_sample(%rip)
	jne	.LBB16_2
	movq	%rcx, expected(%rip)
	jmp	.LBB16_6
.LBB16_2:
	cmpq	$0, pointer_result(%rip)
	movq	expected(%rip), %rdx
	je	.LBB16_5
	movq	%rcx, %rsi
	callq	gi_equal
	testq	%rax, %rax
	je	.LBB16_31
	movq	%rsi, %rcx
	callq	gi_drop
	jmp	.LBB16_6
.LBB16_5:
	cmpq	%rdx, %rcx
	jne	.LBB16_31
.LBB16_6:
	decq	remaining(%rip)
	jne	.LBB16_10
	movq	index_sample(%rip), %rax
	testq	%rax, %rax
	js	.LBB16_8
	callq	g_os_now
	subq	start(%rip), %rax
	jle	.LBB16_33
	movq	index_sample(%rip), %rcx
	leaq	1(%rcx), %rdx
	movq	%rdx, index_sample(%rip)
	leaq	samples(%rip), %rdi
	movq	%rax, (%rdi,%rcx,8)
	cmpq	$1000, %rdx
	je	.LBB16_25
.LBB16_20:
	cmpq	$0, index_sample(%rip)
	movl	$1, %eax
	js	.LBB16_22
	movq	batch(%rip), %rax
.LBB16_22:
	movq	%rax, remaining(%rip)
	callq	g_os_now
	movq	%rax, start(%rip)
	jmp	.LBB16_10
.LBB16_8:
	incq	%rax
	movq	%rax, index_sample(%rip)
	testb	$3, %al
	je	.LBB16_11
	movq	$1, remaining(%rip)
.LBB16_10:
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	retq
.LBB16_11:
	callq	g_os_now
	movq	start(%rip), %rdx
	movq	%rax, %r9
	subq	%rdx, %r9
	js	.LBB16_32
	cmpq	threshold(%rip), %r9
	jge	.LBB16_20
	movq	%rax, %rcx
	movl	$4096, %r8d
	movl	$4096, %eax
	cmpq	%rdx, %rcx
	je	.LBB16_18
	cmpq	$64000, %r9
	ja	.LBB16_15
	movl	$64000, %eax
	xorl	%edx, %edx
	divl	%r9d
	jmp	.LBB16_17
.LBB16_15:
	xorl	%eax, %eax
.LBB16_17:
	incq	%rax
.LBB16_18:
	cmpq	$4096, %rax
	cmovbq	%rax, %r8
	cmpq	%r8, batch(%rip)
	jge	.LBB16_20
	movq	%r8, batch(%rip)
	jmp	.LBB16_20
.LBB16_31:
	leaq	.Lconst3(%rip), %rcx
	movl	$49, %edx
	callq	gi_fault_line
.LBB16_33:
	leaq	.Lconst4(%rip), %rcx
	movl	$40, %edx
	callq	gi_fault_line
.LBB16_25:
	cmpq	$0, pointer_result(%rip)
	je	.LBB16_27
	movq	expected(%rip), %rcx
	callq	gi_drop
.LBB16_27:
	callq	g_os_peak
	movq	%rax, %rsi
	movabsq	$-9223372036854775807, %rax
	leaq	(%rsi,%rax), %rcx
	incq	%rax
	cmpq	%rax, %rcx
	jae	.LBB16_28
	leaq	.Lconst5(%rip), %rcx
	movl	$36, %edx
	callq	gi_fault_line
.LBB16_28:
	movq	batch(%rip), %rcx
	callq	gi_print_int
	movq	%rsi, %rcx
	callq	gi_print_int
	xorl	%esi, %esi
.LBB16_29:
	movq	(%rsi,%rdi), %rcx
	callq	gi_print_int
	addq	$8, %rsi
	cmpq	$8000, %rsi
	jne	.LBB16_29
	xorl	%ecx, %ecx
	callq	exit
.LBB16_32:
	leaq	.Lconst2(%rip), %rcx
	movl	$42, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.bss$017,"bw"
	.p2align	3
pool.0:
	.quad	0

	.section	.bss$018,"bw"
	.p2align	3
pool.1:
	.quad	0

	.section	.bss$019,"bw"
	.p2align	3
pool.2:
	.quad	0

	.section	.bss$020,"bw"
	.p2align	3
pool.3:
	.long	0

	.section	.bss$021,"bw"
	.p2align	3
meter.0:
	.quad	0

	.section	.bss$022,"bw"
	.p2align	3
meter.1:
	.quad	0

	.section	.bss$023,"bw"
	.p2align	3
meter.2:
	.quad	0

	.section	.bss$024,"bw"
	.p2align	3
meter.3:
	.quad	0

	.section	.bss$025,"bw"
	.p2align	3
meter.4:
	.byte	0

	.section	.bss$026,"bw"
	.p2align	3
gi_meter_hooks.hooks:
	.zero	32

	.section	.rdata$027,"dr"
.Lconst0:
	.asciz	"MeasurementError  Cannot start allocation counting.\n"

	.section	.rdata$028,"dr"
.Lconst1:
	.asciz	"MeasurementError  Allocation counter overflow.\n"

	.section	.bss$029,"bw"
	.p2align	3
pointer_result:
	.quad	0

	.section	.bss$030,"bw"
	.p2align	3
index_sample:
	.quad	0

	.section	.bss$031,"bw"
	.p2align	3
batch:
	.quad	0

	.section	.bss$032,"bw"
	.p2align	3
remaining:
	.quad	0

	.section	.rdata$033,"dr"
.Lconst2:
	.asciz	"ClockError  Monotonic time went backwards\n"

	.section	.bss$034,"bw"
	.p2align	3
threshold:
	.quad	0

	.section	.bss$035,"bw"
	.p2align	3
start:
	.quad	0

	.section	.bss$036,"bw"
	.p2align	3
expected:
	.quad	0

	.section	.rdata$037,"dr"
.Lconst3:
	.asciz	"ClockMismatch  Result changed during measurement\n"

	.section	.rdata$038,"dr"
.Lconst4:
	.asciz	"ClockError  Nonpositive sample duration\n"

	.section	.bss$039,"bw"
	.p2align	4
samples:
	.zero	8000

	.section	.rdata$040,"dr"
.Lconst5:
	.asciz	"ClockError  Peak memory unavailable\n"
