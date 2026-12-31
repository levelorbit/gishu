	.section	.text$000,"xr"
	.globl	gi_overflow
gi_overflow:
	.seh_proc	gi_overflow
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$001,"xr"
	.globl	gi_fault_line
	.p2align	4
gi_fault_line:
	.seh_proc	gi_fault_line
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movq	%rdx, %r8
	movq	%rcx, %rdx
	movl	$2, %ecx
	callq	gi_write
	movl	$1, %ecx
	callq	exit
	int3
	.seh_endproc

	.section	.text$002,"xr"
	.globl	gi_add
	.p2align	4
gi_add:
	.seh_proc	gi_add
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	addq	%rdx, %rcx
	jo	.LBB2_2
	movq	%rcx, %rax
	addq	$40, %rsp
	retq
.LBB2_2:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$003,"xr"
	.globl	gi_sub
	.p2align	4
gi_sub:
	.seh_proc	gi_sub
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	subq	%rdx, %rcx
	jo	.LBB3_2
	movq	%rcx, %rax
	addq	$40, %rsp
	retq
.LBB3_2:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$004,"xr"
	.globl	gi_mul
	.p2align	4
gi_mul:
	.seh_proc	gi_mul
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	imulq	%rdx, %rcx
	jo	.LBB4_2
	movq	%rcx, %rax
	addq	$40, %rsp
	retq
.LBB4_2:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$005,"xr"
	.globl	gi_div
	.p2align	4
gi_div:
	.seh_proc	gi_div
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	testq	%rdx, %rdx
	je	.LBB5_6
	movq	%rdx, %r8
	movq	%rdx, %rax
	notq	%rax
	movabsq	$-9223372036854775808, %rdx
	xorq	%rcx, %rdx
	orq	%rax, %rdx
	je	.LBB5_7
	movq	%rcx, %rax
	orq	%r8, %rax
	shrq	$32, %rax
	je	.LBB5_5
	movq	%rcx, %rax
	cqto
	idivq	%r8
	addq	$40, %rsp
	retq
.LBB5_5:
	movl	%ecx, %eax
	xorl	%edx, %edx
	divl	%r8d
	addq	$40, %rsp
	retq
.LBB5_6:
	leaq	.Lconst1(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
.LBB5_7:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$006,"xr"
	.globl	gi_mod
	.p2align	4
gi_mod:
	.seh_proc	gi_mod
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	testq	%rdx, %rdx
	je	.LBB6_6
	movq	%rdx, %r8
	movq	%rdx, %rax
	notq	%rax
	movabsq	$-9223372036854775808, %rdx
	xorq	%rcx, %rdx
	orq	%rax, %rdx
	je	.LBB6_7
	movq	%rcx, %rax
	orq	%r8, %rax
	shrq	$32, %rax
	je	.LBB6_4
	movq	%rcx, %rax
	cqto
	idivq	%r8
	movq	%rdx, %rax
	addq	$40, %rsp
	retq
.LBB6_4:
	movl	%ecx, %eax
	xorl	%edx, %edx
	divl	%r8d
	movl	%edx, %eax
	addq	$40, %rsp
	retq
.LBB6_6:
	leaq	.Lconst1(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
.LBB6_7:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$007,"xr"
	.globl	gi_sequence
	.p2align	4
gi_sequence:
	testq	%rdx, %rdx
	sete	%al
	testq	%rcx, %rcx
	setns	%r8b
	testb	%al, %r8b
	jne	.LBB7_1
	movq	%rdx, %r8
	jmp	gi_alloc
.LBB7_1:
	shlq	$5, %rcx
	leaq	gi_sequence.empty(%rip), %rax
	addq	%rcx, %rax
	retq

	.section	.text$008,"xr"
	.p2align	4
gi_alloc:
	.seh_proc	gi_alloc
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%rcx, %rbx
	cmpq	$1, %rcx
	movabsq	$576460752303423485, %rax
	movabsq	$1152921504606846971, %rcx
	cmoveq	%rax, %rcx
	testq	%rbx, %rbx
	movabsq	$9223372036854775775, %rax
	cmovneq	%rcx, %rax
	cmpq	%rax, %r8
	ja	.LBB8_6
	movq	%r8, %rsi
	movq	%rdx, %rdi
	cmpq	$1, %rbx
	sete	%al
	addb	$3, %al
	xorl	%edx, %edx
	testq	%rbx, %rbx
	movzbl	%al, %ecx
	cmovel	%edx, %ecx
	movq	%r8, %rax
	shlq	%cl, %rax
	addq	$32, %rax
	movq	gi_allocator(%rip), %rdx
	movq	%rax, %rcx
	testq	%rdx, %rdx
	je	.LBB8_3
	callq	*(%rdx)
	testq	%rax, %rax
	je	.LBB8_7
.LBB8_5:
	movq	$1, (%rax)
	movq	%rbx, 8(%rax)
	movq	%rdi, 16(%rax)
	movq	%rsi, 24(%rax)
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB8_3:
	callq	malloc
	testq	%rax, %rax
	jne	.LBB8_5
.LBB8_7:
	leaq	.Lconst2(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB8_6:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$009,"xr"
	.globl	gi_empty
	.p2align	4
gi_empty:
	leaq	gi_sequence.empty+32(%rip), %rax
	retq

	.section	.text$010,"xr"
	.globl	gi_retain
	.p2align	4
gi_retain:
	.seh_proc	gi_retain
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	testq	%rcx, %rcx
	je	.LBB10_4
	movq	(%rcx), %rax
	cmpq	$-1, %rax
	je	.LBB10_4
	incq	%rax
	jo	.LBB10_5
	movq	%rax, (%rcx)
.LBB10_4:
	movq	%rcx, %rax
	addq	$40, %rsp
	retq
.LBB10_5:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$011,"xr"
	.globl	gi_drop
	.p2align	4
gi_drop:
	.seh_proc	gi_drop
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	testq	%rcx, %rcx
	je	.LBB11_3
	movq	(%rcx), %rax
	cmpq	$-1, %rax
	je	.LBB11_3
	decq	%rax
	movq	%rax, (%rcx)
	je	.LBB11_7
.LBB11_3:
	xorl	%eax, %eax
	addq	$32, %rsp
	popq	%rsi
	retq
	.p2align	4
.LBB11_4:
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB11_25
	callq	*24(%rax)
.LBB11_6:
	movq	%rsi, %rcx
	testq	%rsi, %rsi
	je	.LBB11_3
.LBB11_7:
	movq	(%rcx), %rsi
	movq	8(%rcx), %rax
	testq	%rax, %rax
	js	.LBB11_26
	cmpq	$3, %rax
	je	.LBB11_11
	cmpq	$1, %rax
	jne	.LBB11_4
	movq	24(%rcx), %rax
	testq	%rax, %rax
	js	.LBB11_33
.LBB11_11:
	cmpq	$0, 16(%rcx)
	jle	.LBB11_4
	leaq	32(%rcx), %rax
	movq	%rax, %rdx
	xorl	%r8d, %r8d
	jmp	.LBB11_15
.LBB11_13:
	btq	%r8, %r9
	jae	.LBB11_16
	.p2align	4
.LBB11_14:
	incq	%r8
	addq	$16, %rdx
	cmpq	16(%rcx), %r8
	jge	.LBB11_4
.LBB11_15:
	movq	8(%rcx), %r9
	cmpq	$3, %r9
	jne	.LBB11_21
.LBB11_16:
	leaq	(%rax,%r8,8), %r9
.LBB11_17:
	movq	(%r9), %r9
	testq	%r9, %r9
	je	.LBB11_14
	movq	(%r9), %r10
	cmpq	$-1, %r10
	je	.LBB11_14
	decq	%r10
	movq	%r10, (%r9)
	jne	.LBB11_14
	movq	%rsi, (%r9)
	movq	%r9, %rsi
	jmp	.LBB11_14
	.p2align	4
.LBB11_21:
	testq	%r9, %r9
	js	.LBB11_13
	cmpq	$1, %r9
	jne	.LBB11_14
	cmpq	$0, 8(%rdx)
	movq	%rdx, %r9
	jne	.LBB11_17
	jmp	.LBB11_14
	.p2align	4
.LBB11_25:
	callq	free
	jmp	.LBB11_6
	.p2align	4
.LBB11_26:
	notq	%rax
	testq	%rax, %rax
	je	.LBB11_4
.LBB11_27:
	leaq	32(%rcx), %rdx
	jmp	.LBB11_29
	.p2align	4
.LBB11_28:
	leaq	-1(%rax), %r8
	andq	%r8, %rax
	je	.LBB11_4
.LBB11_29:
	rep	bsfq %rax, %r8
	leal	(,%r8,8), %r9d
	shll	$4, %r8d
	cmpq	$0, 8(%rcx)
	cmovsq	%r9, %r8
	movq	(%rdx,%r8), %r8
	testq	%r8, %r8
	je	.LBB11_28
	movq	(%r8), %r9
	cmpq	$-1, %r9
	je	.LBB11_28
	decq	%r9
	movq	%r9, (%r8)
	jne	.LBB11_28
	movq	%rsi, (%r8)
	movq	%r8, %rsi
	jmp	.LBB11_28
.LBB11_33:
	movq	8(%rax,%rcx), %rax
	testq	%rax, %rax
	jne	.LBB11_27
	jmp	.LBB11_4
	.seh_endproc

	.section	.text$012,"xr"
	.globl	gi_at
	.p2align	4
gi_at:
	.seh_proc	gi_at
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	cmpq	16(%rcx), %rdx
	jae	.LBB12_2
	movq	%rcx, %rax
	xorl	%ecx, %ecx
	cmpq	$1, 8(%rax)
	sete	%cl
	addl	$3, %ecx
	shlq	%cl, %rdx
	movq	32(%rax,%rdx), %rax
	addq	$40, %rsp
	retq
.LBB12_2:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$013,"xr"
	.globl	gi_count
	.p2align	4
gi_count:
	movq	16(%rcx), %rax
	retq

	.section	.text$014,"xr"
	.globl	gi_get
	.p2align	4
gi_get:
	.seh_proc	gi_get
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movq	8(%rcx), %r8
	testq	%r8, %r8
	je	.LBB14_3
	movq	%rcx, %rax
	cmpq	16(%rcx), %rdx
	jae	.LBB14_4
	xorl	%ecx, %ecx
	cmpq	$1, %r8
	sete	%cl
	addl	$3, %ecx
	shlq	%cl, %rdx
	movq	32(%rax,%rdx), %rax
	addq	$40, %rsp
	retq
.LBB14_3:
	leaq	.Lconst4(%rip), %rcx
	movl	$19, %edx
	callq	gi_fault_line
.LBB14_4:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$015,"xr"
	.globl	gi_utf8
	.p2align	4
gi_utf8:
	.seh_proc	gi_utf8
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	cmpq	$0, 8(%rcx)
	jne	.LBB15_2
	addq	$32, %rcx
	movq	%rcx, %rax
	addq	$40, %rsp
	retq
.LBB15_2:
	leaq	.Lconst5(%rip), %rcx
	movl	$14, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$016,"xr"
	.globl	gi_reserve
	.p2align	4
gi_reserve:
	.seh_proc	gi_reserve
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	testq	%rdx, %rdx
	js	.LBB16_3
	cmpq	24(%rcx), %rdx
	jle	.LBB16_2
	addq	$40, %rsp
	jmp	gi_unique
.LBB16_2:
	movq	%rcx, %rax
	addq	$40, %rsp
	retq
.LBB16_3:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$017,"xr"
	.p2align	4
gi_unique:
	.seh_proc	gi_unique
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movq	%rcx, %rsi
	movq	(%rcx), %rax
	movq	16(%rcx), %rbx
	cmpq	%rbx, %rdx
	movq	%rbx, %r14
	cmovgq	%rdx, %r14
	cmpq	$1, %rax
	jne	.LBB17_2
	cmpq	24(%rsi), %r14
	jle	.LBB17_26
.LBB17_2:
	cmpq	%rbx, %rdx
	setle	%cl
	movabsq	$4611686018427387903, %rdx
	cmpq	%rdx, %rbx
	setg	%dl
	orb	%cl, %dl
	jne	.LBB17_4
	cmpq	$5, %rbx
	movl	$4, %ecx
	cmovgeq	%rbx, %rcx
	addq	%rcx, %rcx
	cmpq	%r14, %rcx
	cmovgq	%rcx, %r14
.LBB17_4:
	cmpq	$1, %rax
	jne	.LBB17_9
	cmpq	$0, 24(%rsi)
	js	.LBB17_9
	movq	gi_allocator(%rip), %rax
	movq	8(%rsi), %rcx
	cmpq	$1, %rcx
	movabsq	$576460752303423485, %rdx
	movabsq	$1152921504606846971, %r8
	cmoveq	%rdx, %r8
	testq	%rcx, %rcx
	movabsq	$9223372036854775775, %rdx
	cmovneq	%r8, %rdx
	testq	%rax, %rax
	je	.LBB17_29
	cmpq	%rdx, %r14
	ja	.LBB17_41
	cmpq	$1, %rcx
	sete	%dl
	addb	$3, %dl
	xorl	%r8d, %r8d
	testq	%rcx, %rcx
	movzbl	%dl, %ecx
	cmovel	%r8d, %ecx
	movq	%r14, %rdx
	shlq	%cl, %rdx
	addq	$32, %rdx
	movq	%rsi, %rcx
	callq	*16(%rax)
	jmp	.LBB17_31
.LBB17_9:
	movq	8(%rsi), %rcx
	movq	%rbx, %rdx
	movq	%r14, %r8
	callq	gi_alloc
	movq	%rax, %rdi
	testq	%rbx, %rbx
	je	.LBB17_11
	movq	8(%rsi), %rax
	cmpq	$1, %rax
	sete	%cl
	addb	$3, %cl
	xorl	%edx, %edx
	testq	%rax, %rax
	movzbl	%cl, %ecx
	cmovel	%edx, %ecx
	movq	%rbx, %r8
	shlq	%cl, %r8
	leaq	32(%rsi), %rdx
	leaq	32(%rdi), %rcx
	callq	memcpy
.LBB17_11:
	movq	8(%rsi), %rax
	movq	%rax, %rcx
	orq	$2, %rcx
	cmpq	$3, %rcx
	jne	.LBB17_27
	testq	%rbx, %rbx
	jle	.LBB17_28
	movq	%rdi, %rax
	addq	$32, %rax
	xorl	%ecx, %ecx
	movq	%rax, %rdx
	jmp	.LBB17_16
.LBB17_14:
	btq	%rcx, %r8
	jae	.LBB17_17
	.p2align	4
.LBB17_15:
	incq	%rcx
	addq	$16, %rdx
	cmpq	%rcx, %rbx
	je	.LBB17_28
.LBB17_16:
	movq	8(%rdi), %r8
	cmpq	$3, %r8
	jne	.LBB17_22
.LBB17_17:
	leaq	(%rax,%rcx,8), %r8
.LBB17_18:
	movq	(%r8), %r8
	testq	%r8, %r8
	je	.LBB17_15
	movq	(%r8), %r9
	cmpq	$-1, %r9
	je	.LBB17_15
	incq	%r9
	jo	.LBB17_40
	movq	%r9, (%r8)
	jmp	.LBB17_15
	.p2align	4
.LBB17_22:
	testq	%r8, %r8
	js	.LBB17_14
	cmpq	$1, %r8
	jne	.LBB17_15
	cmpq	$0, 8(%rdx)
	movq	%rdx, %r8
	jne	.LBB17_18
	jmp	.LBB17_15
.LBB17_26:
	movq	%rsi, %rdi
	jmp	.LBB17_33
.LBB17_27:
	cmpq	$-2, %rax
	jle	.LBB17_34
.LBB17_28:
	movq	%rsi, %rcx
	callq	gi_drop
	jmp	.LBB17_33
.LBB17_29:
	cmpq	%rdx, %r14
	ja	.LBB17_41
	cmpq	$1, %rcx
	sete	%al
	addb	$3, %al
	xorl	%edx, %edx
	testq	%rcx, %rcx
	movzbl	%al, %ecx
	cmovel	%edx, %ecx
	movq	%r14, %rdx
	shlq	%cl, %rdx
	addq	$32, %rdx
	movq	%rsi, %rcx
	callq	realloc
.LBB17_31:
	movq	%rax, %rdi
	testq	%rax, %rax
	je	.LBB17_42
	movq	%r14, 24(%rdi)
.LBB17_33:
	movq	%rdi, %rax
	addq	$40, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
.LBB17_34:
	notq	%rax
	jmp	.LBB17_37
	.p2align	4
.LBB17_35:
	movq	%rdx, (%rcx)
.LBB17_36:
	leaq	-1(%rax), %rcx
	andq	%rcx, %rax
	je	.LBB17_28
.LBB17_37:
	rep	bsfq %rax, %rcx
	movq	32(%rdi,%rcx,8), %rcx
	testq	%rcx, %rcx
	je	.LBB17_36
	movq	(%rcx), %rdx
	cmpq	$-1, %rdx
	je	.LBB17_36
	incq	%rdx
	jno	.LBB17_35
.LBB17_40:
	callq	gi_overflow
.LBB17_41:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB17_42:
	leaq	.Lconst2(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$018,"xr"
	.globl	gi_put
	.p2align	4
gi_put:
	cmpq	$1, (%rcx)
	jne	gi_put_general
	cmpq	$2, 8(%rcx)
	jne	gi_put_general
	cmpq	16(%rcx), %rdx
	jae	gi_put_general
	movq	%r8, 32(%rcx,%rdx,8)
	movq	%rcx, %rax
	retq

	.section	.text$019,"xr"
	.p2align	4
gi_put_general:
	.seh_proc	gi_put_general
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%rdx, %rdi
	movq	16(%rcx), %rdx
	cmpq	%rdx, %rdi
	jae	.LBB19_16
	movq	%r9, %rsi
	movq	%r8, %rbx
	callq	gi_unique
	movq	%rax, %r15
	movq	%rax, %r14
	movq	8(%rax), %rax
	cmpq	$3, %rax
	jne	.LBB19_3
.LBB19_2:
	movq	32(%r14,%rdi,8), %rcx
	jmp	.LBB19_12
.LBB19_3:
	testq	%rax, %rax
	js	.LBB19_7
	cmpq	$1, %rax
	jne	.LBB19_11
	movq	%rdi, %rax
	shlq	$4, %rax
	cmpq	$0, 40(%r14,%rax)
	je	.LBB19_11
	leaq	32(%r15), %rcx
	movq	(%rcx,%rax), %rcx
	jmp	.LBB19_12
.LBB19_7:
	btq	%rdi, %rax
	jae	.LBB19_2
.LBB19_11:
	xorl	%ecx, %ecx
.LBB19_12:
	callq	gi_drop
	addq	$32, %r15
	cmpq	$1, 8(%r14)
	jne	.LBB19_14
	shlq	$4, %rdi
	movq	%rbx, (%r15,%rdi)
	movq	%rsi, 8(%r15,%rdi)
	jmp	.LBB19_15
.LBB19_14:
	movq	%rbx, (%r15,%rdi,8)
.LBB19_15:
	movq	%r14, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	popq	%r15
	retq
.LBB19_16:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$020,"xr"
	.globl	gi_append
	.p2align	4
gi_append:
	movq	16(%rcx), %rax
	testq	%rax, %rax
	je	gi_append_general
	cmpq	$1, 8(%rcx)
	je	gi_append_general
	cmpq	$1, (%rcx)
	jne	gi_append_general
	cmpq	24(%rcx), %rax
	jge	gi_append_general
	leaq	1(%rax), %r8
	movq	%r8, 16(%rcx)
	movq	%rdx, 32(%rcx,%rax,8)
	movq	%rcx, %rax
	retq

	.section	.text$021,"xr"
	.p2align	4
gi_append_general:
	.seh_proc	gi_append_general
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movq	16(%rcx), %r14
	movq	%r14, %rsi
	incq	%rsi
	jo	.LBB21_11
	movq	%r8, %rdi
	movq	%rdx, %rbx
	cmpq	$1, (%rcx)
	jne	.LBB21_3
	cmpq	24(%rcx), %r14
	jl	.LBB21_4
.LBB21_3:
	movq	%rsi, %rdx
	callq	gi_unique
	movq	%rax, %rcx
.LBB21_4:
	testq	%r14, %r14
	jne	.LBB21_7
	cmpq	$1, 8(%rcx)
	je	.LBB21_7
	cmpq	$1, %rdi
	movl	$3, %eax
	sbbq	$0, %rax
	movq	%rax, 8(%rcx)
.LBB21_7:
	leaq	32(%rcx), %rax
	cmpq	$1, 8(%rcx)
	jne	.LBB21_9
	shlq	$4, %r14
	movq	%rbx, (%rax,%r14)
	movq	%rdi, 8(%rax,%r14)
	jmp	.LBB21_10
.LBB21_9:
	movq	%rbx, (%rax,%r14,8)
.LBB21_10:
	movq	%rsi, 16(%rcx)
	movq	%rcx, %rax
	addq	$40, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
.LBB21_11:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$022,"xr"
	.globl	gi_text_equal
	.p2align	4
gi_text_equal:
	.seh_proc	gi_text_equal
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movl	$1, %eax
	cmpq	%rdx, %rcx
	je	.LBB22_3
	movq	16(%rcx), %r8
	cmpq	16(%rdx), %r8
	jne	.LBB22_4
	addq	$32, %rdx
	addq	$32, %rcx
	callq	memcmp
	movl	%eax, %ecx
	xorl	%eax, %eax
	testl	%ecx, %ecx
	sete	%al
.LBB22_3:
	addq	$40, %rsp
	retq
.LBB22_4:
	xorl	%eax, %eax
	addq	$40, %rsp
	retq
	.seh_endproc

	.section	.text$023,"xr"
	.globl	gi_equal
	.p2align	4
gi_equal:
	.seh_proc	gi_equal
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%r13
	.seh_pushreg	%r13
	pushq	%r12
	.seh_pushreg	%r12
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbp
	.seh_pushreg	%rbp
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$264, %rsp
	.seh_stackalloc	264
	.seh_endprologue
	movq	%rdx, %r8
	movl	$1, %eax
	cmpq	%rdx, %rcx
	je	.LBB23_40
	movq	%rcx, %rdx
	xorps	%xmm0, %xmm0
	movaps	%xmm0, 240(%rsp)
	movaps	%xmm0, 224(%rsp)
	movaps	%xmm0, 208(%rsp)
	movaps	%xmm0, 192(%rsp)
	movaps	%xmm0, 176(%rsp)
	movaps	%xmm0, 160(%rsp)
	movaps	%xmm0, 144(%rsp)
	movaps	%xmm0, 128(%rsp)
	movaps	%xmm0, 112(%rsp)
	movaps	%xmm0, 96(%rsp)
	movaps	%xmm0, 80(%rsp)
	movaps	%xmm0, 64(%rsp)
	leaq	64(%rsp), %rbx
	movq	%rbx, 40(%rsp)
	movq	$0, 48(%rsp)
	movq	$8, 56(%rsp)
	leaq	40(%rsp), %rcx
	callq	gi_pair
	movl	%eax, %edi
	testl	%eax, %eax
	je	.LBB23_35
	cmpq	$0, 48(%rsp)
	je	.LBB23_35
	xorl	%r14d, %r14d
	leaq	40(%rsp), %rsi
.LBB23_4:
	movq	40(%rsp), %rax
	leaq	(%r14,%r14,2), %rcx
	movq	(%rax,%rcx,8), %rdi
	movq	8(%rax,%rcx,8), %r15
	xorl	%r12d, %r12d
	xorl	%r13d, %r13d
	xorl	%ebp, %ebp
	jmp	.LBB23_7
	.p2align	4
.LBB23_5:
	movq	%rsi, %rcx
	callq	gi_pair
	testl	%eax, %eax
	sete	%al
.LBB23_6:
	incq	%rbp
	addq	$8, %r13
	addq	$16, %r12
	testb	%al, %al
	jne	.LBB23_34
.LBB23_7:
	cmpq	16(%rdi), %rbp
	jge	.LBB23_33
	movq	8(%rdi), %rax
	cmpq	$3, %rax
	jne	.LBB23_10
.LBB23_9:
	movq	32(%rdi,%r13), %rdx
	jmp	.LBB23_19
	.p2align	4
.LBB23_10:
	testq	%rax, %rax
	js	.LBB23_14
	cmpq	$1, %rax
	jne	.LBB23_18
	cmpq	$0, 40(%rdi,%r13,2)
	je	.LBB23_18
	movq	32(%rdi,%r13,2), %rdx
	jmp	.LBB23_19
.LBB23_14:
	btq	%rbp, %rax
	jae	.LBB23_9
.LBB23_18:
	xorl	%edx, %edx
.LBB23_19:
	movq	8(%r15), %rcx
	cmpq	$3, %rcx
	jne	.LBB23_21
.LBB23_20:
	movq	32(%r15,%r13), %r8
	jmp	.LBB23_30
	.p2align	4
.LBB23_21:
	testq	%rcx, %rcx
	js	.LBB23_25
	cmpq	$1, %rcx
	jne	.LBB23_29
	cmpq	$0, 40(%r15,%r13,2)
	je	.LBB23_29
	movq	32(%r15,%r13,2), %r8
	jmp	.LBB23_30
.LBB23_25:
	btq	%rbp, %rcx
	jae	.LBB23_20
.LBB23_29:
	xorl	%r8d, %r8d
.LBB23_30:
	movq	%rdx, %r9
	orq	%r8, %r9
	jne	.LBB23_5
	cmpq	16(%r15), %rbp
	jae	.LBB23_41
	cmpq	$1, %rax
	movq	%r13, %rax
	cmoveq	%r12, %rax
	cmpq	$1, %rcx
	movq	%r13, %rcx
	cmoveq	%r12, %rcx
	movq	32(%rdi,%rax), %rax
	cmpq	32(%r15,%rcx), %rax
	setne	%al
	jmp	.LBB23_6
	.p2align	4
.LBB23_33:
	incq	%r14
	movl	$1, %edi
	cmpq	48(%rsp), %r14
	jb	.LBB23_4
	jmp	.LBB23_35
.LBB23_34:
	xorl	%edi, %edi
.LBB23_35:
	movq	40(%rsp), %rcx
	cmpq	%rbx, %rcx
	je	.LBB23_39
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB23_38
	callq	*24(%rax)
	jmp	.LBB23_39
.LBB23_38:
	callq	free
.LBB23_39:
	movl	%edi, %eax
.LBB23_40:
	addq	$264, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB23_41:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$024,"xr"
	.p2align	4
gi_pair:
	.seh_proc	gi_pair
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%r13
	.seh_pushreg	%r13
	pushq	%r12
	.seh_pushreg	%r12
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbp
	.seh_pushreg	%rbp
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$56, %rsp
	.seh_stackalloc	56
	.seh_endprologue
	movb	$1, %dil
	cmpq	%r8, %rdx
	je	.LBB24_8
	testq	%rdx, %rdx
	sete	%al
	testq	%r8, %r8
	sete	%r9b
	orb	%al, %r9b
	jne	.LBB24_7
	movq	8(%rdx), %r9
	movq	8(%r8), %r10
	testq	%r9, %r9
	je	.LBB24_9
	testq	%r10, %r10
	je	.LBB24_7
	movq	16(%rdx), %rax
	cmpq	16(%r8), %rax
	jne	.LBB24_7
	xorq	$2, %r9
	xorq	$2, %r10
	orq	%r9, %r10
	jne	.LBB24_15
	shlq	$3, %rax
	jmp	.LBB24_11
.LBB24_9:
	cmpq	%r10, %r9
	jne	.LBB24_7
	movq	16(%rdx), %rax
	cmpq	16(%r8), %rax
	jne	.LBB24_7
.LBB24_11:
	addq	$32, %r8
	addq	$32, %rdx
	movq	%rdx, %rcx
	movq	%r8, %rdx
	movq	%rax, %r8
	callq	memcmp
	testl	%eax, %eax
	sete	%dil
	jmp	.LBB24_8
.LBB24_7:
	xorl	%edi, %edi
.LBB24_8:
	movzbl	%dil, %eax
	addq	$56, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB24_15:
	movl	$2654435761, %ebx
	movq	16(%rcx), %r13
	movq	%r13, %rax
	shrq	%rax
	cmpq	%rax, 8(%rcx)
	jne	.LBB24_35
	movabsq	$384307168202282326, %rax
	cmpq	%rax, %r13
	jae	.LBB24_41
	movq	%rdx, 48(%rsp)
	movq	%r8, 40(%rsp)
	movq	(%rcx), %rsi
	leaq	(,%r13,2), %rax
	movq	%rcx, %r12
	movq	%rax, 16(%rcx)
	movq	gi_allocator(%rip), %r8
	movl	$24, %edx
	movq	%rax, %rcx
	testq	%r8, %r8
	je	.LBB24_20
	callq	*8(%r8)
	jmp	.LBB24_21
.LBB24_20:
	callq	calloc
.LBB24_21:
	movq	%rax, (%r12)
	testq	%rax, %rax
	movq	40(%rsp), %r8
	movq	48(%rsp), %rdx
	je	.LBB24_42
	movq	%r12, %rcx
	cmpq	$0, 8(%r12)
	je	.LBB24_30
	xorl	%eax, %eax
	jmp	.LBB24_25
	.p2align	4
.LBB24_24:
	incq	%rax
	leaq	(%r11,%r11,2), %r10
	movq	%rax, 16(%r9,%r10,8)
	cmpq	8(%rcx), %rax
	jae	.LBB24_30
.LBB24_25:
	leaq	(,%rax,8), %r9
	leaq	(%r9,%r9,2), %r11
	movq	(%rsi,%r11), %r9
	movq	(%rcx), %r10
	movq	%r9, (%r10,%r11)
	movq	8(%rsi,%r11), %r10
	movq	(%rcx), %r9
	movq	%r10, 8(%r9,%r11)
	movq	(%rcx), %r9
	movq	16(%rcx), %rbp
	movq	(%rsi,%r11), %r14
	movq	%r14, %r11
	shrq	$3, %r11
	movq	%r10, %r15
	shrq	$3, %r15
	imulq	%rbx, %r15
	addq	%r11, %r15
	movq	%r15, %r11
	shrq	$19, %r11
	xorq	%r15, %r11
	decq	%rbp
	jmp	.LBB24_27
	.p2align	4
.LBB24_26:
	incq	%r11
.LBB24_27:
	andq	%rbp, %r11
	leaq	(%r11,%r11,2), %r15
	movq	16(%r9,%r15,8), %r15
	testq	%r15, %r15
	je	.LBB24_24
	leaq	(%r15,%r15,2), %r15
	cmpq	%r14, -24(%r9,%r15,8)
	jne	.LBB24_26
	leaq	(%r9,%r15,8), %r15
	cmpq	%r10, -16(%r15)
	jne	.LBB24_26
	jmp	.LBB24_24
.LBB24_30:
	cmpq	$8, %r13
	jbe	.LBB24_35
	movq	gi_allocator(%rip), %rax
	movq	%rsi, %rcx
	testq	%rax, %rax
	je	.LBB24_33
	callq	*24(%rax)
	jmp	.LBB24_34
.LBB24_33:
	callq	free
.LBB24_34:
	movq	40(%rsp), %r8
	movq	48(%rsp), %rdx
	movq	%r12, %rcx
.LBB24_35:
	movq	%rdx, %rax
	shrq	$3, %rax
	movq	%r8, %r9
	shrq	$3, %r9
	imulq	%rbx, %r9
	addq	%rax, %r9
	movq	%r9, %rax
	shrq	$19, %rax
	xorq	%r9, %rax
	movq	(%rcx), %r9
	movq	16(%rcx), %r10
	decq	%r10
	jmp	.LBB24_37
	.p2align	4
.LBB24_36:
	incq	%rax
.LBB24_37:
	andq	%r10, %rax
	leaq	(%rax,%rax,2), %r11
	movq	16(%r9,%r11,8), %r11
	testq	%r11, %r11
	je	.LBB24_40
	leaq	(%r11,%r11,2), %r11
	cmpq	%rdx, -24(%r9,%r11,8)
	jne	.LBB24_36
	leaq	(%r9,%r11,8), %r11
	cmpq	%r8, -16(%r11)
	jne	.LBB24_36
	jmp	.LBB24_8
.LBB24_40:
	movq	8(%rcx), %r10
	leaq	(%r10,%r10,2), %r10
	movq	%rdx, (%r9,%r10,8)
	movq	(%rcx), %rdx
	movq	8(%rcx), %r9
	leaq	(%r9,%r9,2), %r9
	movq	%r8, 8(%rdx,%r9,8)
	movq	(%rcx), %rdx
	movq	8(%rcx), %r8
	incq	%r8
	movq	%r8, 8(%rcx)
	leaq	(%rax,%rax,2), %rax
	movq	%r8, 16(%rdx,%rax,8)
	jmp	.LBB24_8
.LBB24_41:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB24_42:
	leaq	.Lconst2(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$025,"xr"
	.globl	gi_valid_utf8
	.p2align	4
gi_valid_utf8:
	.seh_proc	gi_valid_utf8
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	.seh_endprologue
	testq	%rdx, %rdx
	je	.LBB25_15
	movq	%rcx, %r8
	xorl	%r9d, %r9d
	movl	$2, %r10d
	jmp	.LBB25_3
	.p2align	4
.LBB25_2:
	addq	%rcx, %r9
	cmpq	%rdx, %r9
	jae	.LBB25_15
.LBB25_3:
	movzbl	(%r8,%r9), %r11d
	movl	$1, %ecx
	testb	%r11b, %r11b
	jns	.LBB25_2
	cmpb	$-16, %r11b
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %r11b
	cmovbl	%r10d, %ecx
	leal	11(%r11), %esi
	xorl	%eax, %eax
	cmpb	$-51, %sil
	jb	.LBB25_16
	movq	%rdx, %rsi
	subq	%r9, %rsi
	cmpq	%rcx, %rsi
	jb	.LBB25_16
	movl	$127, %ebx
	shrl	%cl, %ebx
	leaq	(%r8,%r9), %r14
	andl	%r11d, %ebx
	movl	$1, %r15d
	.p2align	4
.LBB25_7:
	movl	%ebx, %esi
	movzbl	(%r14,%r15), %ebx
	cmpb	$-65, %bl
	jg	.LBB25_16
	movl	%esi, %edi
	shll	$6, %edi
	andl	$63, %ebx
	orl	%edi, %ebx
	incq	%r15
	cmpq	%r15, %rcx
	jne	.LBB25_7
	andb	$-16, %r11b
	cmpb	$-32, %r11b
	jne	.LBB25_11
	cmpl	$2048, %edi
	jb	.LBB25_16
.LBB25_11:
	cmpl	$4, %ecx
	jne	.LBB25_13
	cmpl	$65536, %edi
	jb	.LBB25_16
.LBB25_13:
	cmpl	$1114111, %edi
	ja	.LBB25_16
	andl	$67108832, %esi
	cmpl	$864, %esi
	jne	.LBB25_2
	jmp	.LBB25_16
.LBB25_15:
	movl	$1, %eax
.LBB25_16:
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	popq	%r15
	retq
	.seh_endproc

	.section	.text$026,"xr"
	.globl	gi_string
	.p2align	4
gi_string:
	.seh_proc	gi_string
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	testq	%rdx, %rdx
	je	.LBB26_1
	movq	%rcx, %rsi
	xorl	%eax, %eax
	movl	$2, %r8d
	jmp	.LBB26_3
	.p2align	4
.LBB26_4:
	addq	%rcx, %rax
	cmpq	%rdx, %rax
	jae	.LBB26_5
.LBB26_3:
	movzbl	(%rsi,%rax), %r9d
	movl	$1, %ecx
	testb	%r9b, %r9b
	jns	.LBB26_4
	cmpb	$-16, %r9b
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %r9b
	cmovbl	%r8d, %ecx
	leal	11(%r9), %r10d
	cmpb	$-51, %r10b
	jb	.LBB26_18
	movq	%rdx, %r10
	subq	%rax, %r10
	cmpq	%rcx, %r10
	jb	.LBB26_18
	movl	$127, %edi
	shrl	%cl, %edi
	leaq	(%rsi,%rax), %rbx
	andl	%r9d, %edi
	movl	$1, %r14d
	.p2align	4
.LBB26_10:
	movl	%edi, %r10d
	movzbl	(%rbx,%r14), %edi
	cmpb	$-65, %dil
	jg	.LBB26_18
	movl	%r10d, %r11d
	shll	$6, %r11d
	andl	$63, %edi
	orl	%r11d, %edi
	incq	%r14
	cmpq	%r14, %rcx
	jne	.LBB26_10
	andb	$-16, %r9b
	cmpb	$-32, %r9b
	jne	.LBB26_14
	cmpl	$2048, %r11d
	jb	.LBB26_18
.LBB26_14:
	cmpl	$4, %ecx
	jne	.LBB26_16
	cmpl	$65536, %r11d
	jb	.LBB26_18
.LBB26_16:
	cmpl	$1114111, %r11d
	ja	.LBB26_18
	andl	$67108832, %r10d
	cmpl	$864, %r10d
	jne	.LBB26_4
.LBB26_18:
	leaq	.Lconst6(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB26_5:
	testq	%rdx, %rdx
	js	.LBB26_6
	xorl	%ecx, %ecx
	movq	%rdx, %rbx
	movq	%rdx, %r8
	callq	gi_alloc
	movq	%rax, %rdi
	leaq	32(%rax), %rcx
	movq	%rsi, %rdx
	movq	%rbx, %r8
	callq	memcpy
	jmp	.LBB26_20
.LBB26_1:
	leaq	gi_sequence.empty(%rip), %rdi
.LBB26_20:
	movq	%rdi, %rax
	addq	$40, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
.LBB26_6:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.rdata$027,"dr"
	.p2align	4
.Lconst7:
	.byte	191
	.byte	191
	.byte	191
	.byte	191
	.zero	1
	.zero	1
	.zero	1
	.zero	1
	.zero	1
	.zero	1
	.zero	1
	.zero	1
	.zero	1
	.zero	1
	.zero	1
	.zero	1

	.section	.rdata$028,"dr"
	.p2align	4
.Lconst8:
	.quad	1
	.quad	1

	.section	.text$029,"xr"
	.globl	gi_len
	.p2align	4
gi_len:
	.seh_proc	gi_len
	subq	$56, %rsp
	.seh_stackalloc	56
	movdqa	%xmm8, 32(%rsp)
	.seh_savexmm	%xmm8, 32
	movdqa	%xmm7, 16(%rsp)
	.seh_savexmm	%xmm7, 16
	movdqa	%xmm6, (%rsp)
	.seh_savexmm	%xmm6, 0
	.seh_endprologue
	movq	16(%rcx), %rdx
	testq	%rdx, %rdx
	jle	.LBB27_1
	cmpq	$8, %rdx
	jae	.LBB27_5
	xorl	%r8d, %r8d
	xorl	%eax, %eax
	jmp	.LBB27_4
.LBB27_1:
	xorl	%eax, %eax
	jmp	.LBB27_9
.LBB27_5:
	movabsq	$9223372036854775800, %r8
	andq	%rdx, %r8
	pxor	%xmm0, %xmm0
	xorl	%eax, %eax
	movdqa	.Lconst7(%rip), %xmm4
	movdqa	.Lconst8(%rip), %xmm5
	pxor	%xmm3, %xmm3
	pxor	%xmm2, %xmm2
	pxor	%xmm1, %xmm1
	.p2align	4
.LBB27_6:
	movd	32(%rcx,%rax), %xmm6
	movd	36(%rcx,%rax), %xmm7
	pcmpgtb	%xmm4, %xmm6
	punpcklbw	%xmm6, %xmm6
	punpcklwd	%xmm6, %xmm6
	pshufd	$212, %xmm6, %xmm8
	pand	%xmm5, %xmm8
	paddq	%xmm8, %xmm0
	pshufd	$246, %xmm6, %xmm6
	pand	%xmm5, %xmm6
	paddq	%xmm6, %xmm3
	pcmpgtb	%xmm4, %xmm7
	punpcklbw	%xmm7, %xmm7
	punpcklwd	%xmm7, %xmm7
	pshufd	$212, %xmm7, %xmm6
	pand	%xmm5, %xmm6
	paddq	%xmm6, %xmm2
	pshufd	$246, %xmm7, %xmm6
	pand	%xmm5, %xmm6
	paddq	%xmm6, %xmm1
	addq	$8, %rax
	cmpq	%rax, %r8
	jne	.LBB27_6
	paddq	%xmm0, %xmm2
	paddq	%xmm3, %xmm1
	paddq	%xmm2, %xmm1
	pshufd	$238, %xmm1, %xmm0
	paddq	%xmm1, %xmm0
	movq	%xmm0, %rax
	jmp	.LBB27_8
.LBB27_4:
	xorl	%r9d, %r9d
	cmpb	$-64, 32(%rcx,%r8)
	setge	%r9b
	addq	%r9, %rax
	incq	%r8
.LBB27_8:
	cmpq	%r8, %rdx
	jne	.LBB27_4
.LBB27_9:
	movaps	(%rsp), %xmm6
	movaps	16(%rsp), %xmm7
	movaps	32(%rsp), %xmm8
	addq	$56, %rsp
	retq
	.seh_endproc

	.section	.text$030,"xr"
	.globl	gi_byte_at
	.p2align	4
gi_byte_at:
	.seh_proc	gi_byte_at
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	cmpq	16(%rcx), %rdx
	jae	.LBB28_2
	movzbl	32(%rcx,%rdx), %eax
	addq	$40, %rsp
	retq
.LBB28_2:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$031,"xr"
	.globl	gi_slice
	.p2align	4
gi_slice:
	.seh_proc	gi_slice
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%r8, %rdi
	movq	%rdx, %rbx
	movq	%rcx, %rsi
	callq	gi_check_slice
	testq	%rbx, %rbx
	jne	.LBB29_7
	cmpq	16(%rsi), %rdi
	jne	.LBB29_7
	testq	%rsi, %rsi
	je	.LBB29_3
	movq	(%rsi), %rax
	cmpq	$-1, %rax
	je	.LBB29_11
	incq	%rax
	jo	.LBB29_12
	movq	%rax, (%rsi)
	jmp	.LBB29_11
.LBB29_7:
	subq	%rbx, %rdi
	js	.LBB29_13
	jne	.LBB29_10
	leaq	gi_sequence.empty(%rip), %rsi
	jmp	.LBB29_11
.LBB29_10:
	addq	%rsi, %rbx
	addq	$32, %rbx
	xorl	%ecx, %ecx
	movq	%rdi, %rdx
	movq	%rdi, %r8
	callq	gi_alloc
	movq	%rax, %rsi
	leaq	32(%rax), %rcx
	movq	%rbx, %rdx
	movq	%rdi, %r8
	callq	memcpy
.LBB29_11:
	movq	%rsi, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB29_3:
	xorl	%esi, %esi
	jmp	.LBB29_11
.LBB29_13:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB29_12:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$032,"xr"
	.p2align	4
gi_check_slice:
	.seh_proc	gi_check_slice
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	testq	%rdx, %rdx
	js	.LBB30_10
	cmpq	%r8, %rdx
	jg	.LBB30_10
	movq	16(%rcx), %rax
	cmpq	%rax, %r8
	jg	.LBB30_10
	cmpq	%rax, %rdx
	ja	.LBB30_10
	jge	.LBB30_6
	cmpb	$-65, 32(%rcx,%rdx)
	jle	.LBB30_11
.LBB30_6:
	cmpq	%rax, %r8
	ja	.LBB30_10
	jge	.LBB30_9
	cmpb	$-65, 32(%rcx,%r8)
	jle	.LBB30_11
.LBB30_9:
	addq	$40, %rsp
	retq
.LBB30_10:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB30_11:
	leaq	.Lconst9(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$033,"xr"
	.globl	gi_concat
	.p2align	4
gi_concat:
	.seh_proc	gi_concat
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%r12
	.seh_pushreg	%r12
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movq	16(%rdx), %rdi
	testq	%rdi, %rdi
	je	.LBB31_1
	movq	%rdx, %rsi
	movq	16(%rcx), %r12
	testq	%r12, %r12
	je	.LBB31_3
	movq	%r12, %rbx
	addq	%rdi, %rbx
	jo	.LBB31_11
	movq	%rcx, %r14
	movq	%rbx, %rdx
	callq	gi_unique
	movq	%rax, %r15
	cmpq	%rsi, %r14
	cmoveq	%rax, %rsi
	addq	$32, %rsi
	leaq	(%rax,%r12), %rcx
	addq	$32, %rcx
	movq	%rsi, %rdx
	movq	%rdi, %r8
	callq	memcpy
	movq	%rbx, 16(%r15)
	movq	%r15, %rsi
	jmp	.LBB31_10
.LBB31_1:
	movq	%rcx, %rsi
	jmp	.LBB31_10
.LBB31_3:
	testq	%rsi, %rsi
	je	.LBB31_7
	movq	(%rsi), %rax
	cmpq	$-1, %rax
	je	.LBB31_7
	incq	%rax
	jo	.LBB31_11
	movq	%rax, (%rsi)
.LBB31_7:
	callq	gi_drop
.LBB31_10:
	movq	%rsi, %rax
	addq	$40, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB31_11:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$034,"xr"
	.globl	gi_add_slice
	.p2align	4
gi_add_slice:
	.seh_proc	gi_add_slice
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%r13
	.seh_pushreg	%r13
	pushq	%r12
	.seh_pushreg	%r12
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%r9, %r15
	movq	%r8, %rbx
	movq	%rdx, %rdi
	movq	%rcx, %rsi
	movq	%rdx, %rcx
	movq	%r8, %rdx
	movq	%r9, %r8
	callq	gi_check_slice
	movq	%r15, %r14
	subq	%rbx, %r14
	je	.LBB32_7
	testq	%rbx, %rbx
	jne	.LBB32_3
	cmpq	16(%rdi), %r15
	jne	.LBB32_3
	movq	%rsi, %rcx
	movq	%rdi, %rdx
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	jmp	gi_concat
.LBB32_3:
	movq	16(%rsi), %r13
	movq	%r13, %r12
	addq	%r14, %r12
	jo	.LBB32_9
	movq	%r12, %rdx
	cmpq	24(%rsi), %r12
	jle	.LBB32_6
	movq	16(%rdi), %rax
	cmpq	$96, %rax
	movl	$96, %edx
	cmovlq	%rax, %rdx
	cmpq	%r12, %rdx
	cmovleq	%r12, %rdx
.LBB32_6:
	movq	%rsi, %rcx
	callq	gi_unique
	movq	%rax, %r15
	cmpq	%rsi, %rdi
	cmoveq	%rax, %rdi
	leaq	(%rdi,%rbx), %rdx
	addq	$32, %rdx
	leaq	(%rax,%r13), %rcx
	addq	$32, %rcx
	movq	%r14, %r8
	callq	memcpy
	movq	%r12, 16(%r15)
	movq	%r15, %rsi
.LBB32_7:
	movq	%rsi, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB32_9:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$035,"xr"
	.globl	gi_text_int
	.p2align	4
gi_text_int:
	.seh_proc	gi_text_int
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$64, %rsp
	.seh_stackalloc	64
	.seh_endprologue
	movq	%rcx, %r8
	negq	%r8
	cmovsq	%rcx, %r8
	movl	$23, %r9d
	movabsq	$-3689348814741910323, %r10
	.p2align	4
.LBB33_1:
	movq	%r8, %rax
	mulq	%r10
	shrq	$3, %rdx
	leal	(%rdx,%rdx), %eax
	leal	(%rax,%rax,4), %eax
	movl	%r8d, %r11d
	subl	%eax, %r11d
	orb	$48, %r11b
	movb	%r11b, 32(%rsp,%r9)
	decq	%r9
	cmpq	$9, %r8
	movq	%rdx, %r8
	ja	.LBB33_1
	testq	%rcx, %rcx
	js	.LBB33_4
	incq	%r9
	cmpq	$25, %r9
	jge	.LBB33_10
.LBB33_6:
	cmpq	$24, %r9
	jne	.LBB33_8
	leaq	gi_sequence.empty(%rip), %rax
	jmp	.LBB33_9
.LBB33_8:
	movl	$24, %esi
	subq	%r9, %rsi
	leaq	(%rsp,%r9), %rdi
	addq	$32, %rdi
	xorl	%ecx, %ecx
	movq	%rsi, %rdx
	movq	%rsi, %r8
	callq	gi_alloc
	movq	%rax, %rbx
	leaq	32(%rax), %rcx
	movq	%rdi, %rdx
	movq	%rsi, %r8
	callq	memcpy
	movq	%rbx, %rax
.LBB33_9:
	addq	$64, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB33_4:
	movb	$45, 32(%rsp,%r9)
	cmpq	$25, %r9
	jl	.LBB33_6
.LBB33_10:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$036,"xr"
	.globl	gi_add_int
	.p2align	4
gi_add_int:
	.seh_proc	gi_add_int
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$64, %rsp
	.seh_stackalloc	64
	.seh_endprologue
	movq	%rdx, %r8
	leaq	56(%rsp), %rsi
	movq	%rdx, %r9
	negq	%r9
	cmovsq	%rdx, %r9
	leaq	55(%rsp), %r10
	movabsq	$-3689348814741910323, %r11
	.p2align	4
.LBB34_1:
	movq	%r9, %rax
	mulq	%r11
	shrq	$3, %rdx
	leal	(%rdx,%rdx), %eax
	leal	(%rax,%rax,4), %eax
	movl	%r9d, %edi
	subl	%eax, %edi
	orb	$48, %dil
	movb	%dil, (%r10)
	decq	%r10
	cmpq	$9, %r9
	movq	%rdx, %r9
	ja	.LBB34_1
	testq	%r8, %r8
	js	.LBB34_4
	incq	%r10
	jmp	.LBB34_5
.LBB34_4:
	movb	$45, (%r10)
.LBB34_5:
	movq	%rsi, %rdi
	subq	%r10, %rdi
	movq	16(%rcx), %r15
	movq	%r15, %rbx
	addq	%rdi, %rbx
	jo	.LBB34_7
	movq	%rbx, %rdx
	callq	gi_unique
	movq	%rax, %r14
	subq	%rdi, %rsi
	leaq	(%rax,%r15), %rcx
	addq	$32, %rcx
	movq	%rsi, %rdx
	movq	%rdi, %r8
	callq	memcpy
	movq	%rbx, 16(%r14)
	movq	%r14, %rax
	addq	$64, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	popq	%r15
	retq
.LBB34_7:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$037,"xr"
	.globl	gi_text_bool
	.p2align	4
gi_text_bool:
	xorl	%eax, %eax
	testq	%rcx, %rcx
	setne	%al
	leaq	(%rax,%rax,4), %rax
	leaq	gi_text_bool.literals(%rip), %rcx
	leaq	(%rcx,%rax,8), %rax
	retq

	.section	.text$038,"xr"
	.globl	gi_text_repeat
	.p2align	4
gi_text_repeat:
	.seh_proc	gi_text_repeat
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	testq	%rdx, %rdx
	js	.LBB36_15
	movq	%rdx, %rsi
	movq	16(%rcx), %rdi
	cmpq	$1, %rdx
	setne	%al
	testq	%rdi, %rdi
	setne	%dl
	testb	%dl, %al
	je	.LBB36_2
	imulq	%rdi, %rsi
	jo	.LBB36_16
	testq	%rsi, %rsi
	je	.LBB36_9
	movq	%rcx, %r15
	xorl	%ecx, %ecx
	movq	%rsi, %rdx
	movq	%rsi, %r8
	callq	gi_alloc
	movq	%rax, %rbx
	movq	%rax, %r14
	addq	$32, %r14
	addq	$32, %r15
	movq	%r14, %rcx
	movq	%r15, %rdx
	movq	%rdi, %r8
	callq	memcpy
	cmpq	%rsi, %rdi
	jge	.LBB36_13
	.p2align	4
.LBB36_11:
	movq	%rsi, %r15
	subq	%rdi, %r15
	cmpq	%r15, %rdi
	cmovlq	%rdi, %r15
	leaq	(%r14,%rdi), %rcx
	movq	%r14, %rdx
	movq	%r15, %r8
	callq	memcpy
	addq	%r15, %rdi
	cmpq	%rsi, %rdi
	jl	.LBB36_11
.LBB36_13:
	movq	%rbx, %rcx
	jmp	.LBB36_14
.LBB36_2:
	testq	%rcx, %rcx
	je	.LBB36_3
	movq	(%rcx), %rax
	cmpq	$-1, %rax
	je	.LBB36_14
	incq	%rax
	jo	.LBB36_16
	movq	%rax, (%rcx)
	jmp	.LBB36_14
.LBB36_3:
	xorl	%ecx, %ecx
	jmp	.LBB36_14
.LBB36_9:
	leaq	gi_sequence.empty(%rip), %rcx
.LBB36_14:
	movq	%rcx, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	popq	%r15
	retq
.LBB36_15:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB36_16:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$039,"xr"
	.globl	gi_text_join
	.p2align	4
gi_text_join:
	.seh_proc	gi_text_join
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%r13
	.seh_pushreg	%r13
	pushq	%r12
	.seh_pushreg	%r12
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbp
	.seh_pushreg	%rbp
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$56, %rsp
	.seh_stackalloc	56
	.seh_endprologue
	movq	%rdx, 40(%rsp)
	movq	16(%rcx), %r13
	testq	%r13, %r13
	je	.LBB37_6
	movq	%rcx, %rsi
	cmpq	$1, %r13
	jne	.LBB37_7
	movq	32(%rsi), %rax
	testq	%rax, %rax
	je	.LBB37_14
	movq	%rax, %rcx
	movq	(%rax), %rax
	cmpq	$-1, %rax
	je	.LBB37_29
	incq	%rax
	jo	.LBB37_31
	movq	%rax, (%rcx)
.LBB37_29:
	movq	%rcx, %rax
	jmp	.LBB37_30
.LBB37_6:
	leaq	gi_sequence.empty(%rip), %rax
	jmp	.LBB37_30
.LBB37_7:
	movq	40(%rsp), %rax
	movq	16(%rax), %rbx
	leaq	-1(%r13), %rdx
	imulq	%rbx, %rdx
	jo	.LBB37_31
	testq	%r13, %r13
	jle	.LBB37_12
	movq	8(%rsi), %rax
	leaq	32(%rsi), %rcx
	movq	%rcx, %r8
	movq	%r13, %r9
	.p2align	4
.LBB37_10:
	cmpq	$1, %rax
	movq	%rcx, %r10
	cmoveq	%r8, %r10
	movq	(%r10), %r10
	addq	16(%r10), %rdx
	jo	.LBB37_31
	addq	$16, %r8
	addq	$8, %rcx
	decq	%r9
	jne	.LBB37_10
.LBB37_12:
	testq	%rdx, %rdx
	je	.LBB37_15
	xorl	%ecx, %ecx
	movq	%rdx, %r8
	callq	gi_alloc
	testq	%r13, %r13
	jg	.LBB37_16
	jmp	.LBB37_30
.LBB37_14:
	xorl	%eax, %eax
	jmp	.LBB37_30
.LBB37_15:
	leaq	gi_sequence.empty(%rip), %rax
	testq	%r13, %r13
	jle	.LBB37_30
.LBB37_16:
	movq	%rax, 48(%rsp)
	cmpq	$0, 16(%rsi)
	je	.LBB37_32
	movq	48(%rsp), %rax
	movq	%rax, %rdi
	leaq	32(%rax), %r15
	leaq	32(%rsi), %rbp
	movq	(%rbp), %rdx
	movq	16(%rdx), %r12
	testq	%r12, %r12
	je	.LBB37_19
	addq	$32, %rdx
	movq	%r15, %rcx
	movq	%r12, %r8
	callq	memcpy
	addq	%r12, %r15
.LBB37_19:
	cmpq	$1, %r13
	jne	.LBB37_21
	movq	%rdi, %rax
	jmp	.LBB37_30
.LBB37_21:
	addq	$32, 40(%rsp)
	leaq	16(%rbp), %r14
	addq	$8, %rbp
	movl	$1, %edi
	jmp	.LBB37_23
	.p2align	4
.LBB37_22:
	incq	%rdi
	addq	$16, %r14
	addq	$8, %rbp
	cmpq	%rdi, %r13
	je	.LBB37_28
.LBB37_23:
	testq	%rbx, %rbx
	je	.LBB37_25
	movq	%r15, %rcx
	movq	40(%rsp), %rdx
	movq	%rbx, %r8
	callq	memcpy
	addq	%rbx, %r15
.LBB37_25:
	cmpq	16(%rsi), %rdi
	jae	.LBB37_32
	cmpq	$1, 8(%rsi)
	movq	%rbp, %rax
	cmoveq	%r14, %rax
	movq	(%rax), %rdx
	movq	16(%rdx), %r12
	testq	%r12, %r12
	je	.LBB37_22
	addq	$32, %rdx
	movq	%r15, %rcx
	movq	%r12, %r8
	callq	memcpy
	addq	%r12, %r15
	jmp	.LBB37_22
.LBB37_28:
	movq	48(%rsp), %rax
.LBB37_30:
	addq	$56, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB37_31:
	callq	gi_overflow
.LBB37_32:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$040,"xr"
	.globl	gi_text_trim
	.p2align	4
gi_text_trim:
	.seh_proc	gi_text_trim
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%r12
	.seh_pushreg	%r12
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbp
	.seh_pushreg	%rbp
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%rcx, %rax
	movq	16(%rcx), %r8
	testq	%r8, %r8
	je	.LBB38_1
	leaq	32(%rax), %r9
	xorl	%edx, %edx
	movabsq	$4294983168, %r10
	movl	$2, %r11d
	jmp	.LBB38_3
	.p2align	4
.LBB38_27:
	addq	%rcx, %rdx
	cmpq	%r8, %rdx
	jae	.LBB38_28
.LBB38_3:
	movzbl	(%r9,%rdx), %edi
	movl	$1, %ecx
	testb	%dil, %dil
	js	.LBB38_5
	movl	%edi, %esi
	jmp	.LBB38_16
	.p2align	4
.LBB38_5:
	cmpb	$-16, %dil
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %dil
	cmovbl	%r11d, %ecx
	leal	11(%rdi), %esi
	cmpb	$-51, %sil
	jb	.LBB38_57
	movq	%r8, %rsi
	subq	%rdx, %rsi
	cmpq	%rcx, %rsi
	jb	.LBB38_57
	movl	$127, %esi
	shrl	%cl, %esi
	leaq	(%r9,%rdx), %r14
	andl	%edi, %esi
	movl	$1, %r15d
	.p2align	4
.LBB38_8:
	movl	%esi, %ebx
	movzbl	(%r14,%r15), %esi
	cmpb	$-65, %sil
	jg	.LBB38_57
	movl	%ebx, %ebp
	shll	$6, %ebp
	andl	$63, %esi
	orl	%ebp, %esi
	incq	%r15
	cmpq	%r15, %rcx
	jne	.LBB38_8
	andb	$-16, %dil
	cmpb	$-32, %dil
	jne	.LBB38_12
	cmpl	$2048, %ebp
	jb	.LBB38_57
.LBB38_12:
	cmpl	$4, %ecx
	jne	.LBB38_14
	cmpl	$65536, %ebp
	jb	.LBB38_57
.LBB38_14:
	cmpl	$1114111, %ebp
	ja	.LBB38_57
	andl	$67108832, %ebx
	cmpl	$864, %ebx
	je	.LBB38_57
.LBB38_16:
	cmpl	$132, %esi
	jg	.LBB38_19
	cmpl	$32, %esi
	ja	.LBB38_22
	movl	%esi, %edi
	btq	%rdi, %r10
	jb	.LBB38_27
	jmp	.LBB38_22
	.p2align	4
.LBB38_19:
	cmpl	$133, %esi
	je	.LBB38_27
	cmpl	$160, %esi
	je	.LBB38_27
	cmpl	$5760, %esi
	je	.LBB38_27
.LBB38_22:
	cmpl	$12288, %esi
	je	.LBB38_27
	cmpl	$8287, %esi
	je	.LBB38_27
	cmpl	$8239, %esi
	je	.LBB38_27
	leal	-8192(%rsi), %edi
	cmpl	$11, %edi
	jb	.LBB38_27
	andl	$2097150, %esi
	cmpl	$8232, %esi
	je	.LBB38_27
.LBB38_28:
	cmpq	%rdx, %r8
	jbe	.LBB38_56
	movl	$2, %r11d
	jmp	.LBB38_30
.LBB38_54:
	leal	-8203(%rdi), %ecx
	cmpl	$-11, %ecx
	setb	%cl
	movl	%edi, %ebx
	andl	$2097150, %ebx
	cmpl	$8232, %ebx
	setne	%bl
	cmpl	$8239, %edi
	setne	%bpl
	andb	%bl, %bpl
	cmpl	$8287, %edi
	setne	%bl
	andb	%cl, %bl
	andb	%bpl, %bl
	cmpl	$12288, %edi
	setne	%cl
	testb	%cl, %bl
	jne	.LBB38_55
	.p2align	4
.LBB38_50:
	cmpq	%rdx, %r8
	jbe	.LBB38_56
.LBB38_30:
	movq	%r8, %rsi
	leaq	-1(%r8), %rcx
	cmpq	%rcx, %rdx
	movq	%rcx, %r8
	cmovbq	%rdx, %r8
	jae	.LBB38_33
	.p2align	4
.LBB38_31:
	movzbl	(%r9,%rcx), %ebx
	cmpb	$-64, %bl
	jge	.LBB38_34
	decq	%rcx
	cmpq	%rdx, %rcx
	ja	.LBB38_31
.LBB38_33:
	movzbl	(%r9,%r8), %ebx
	jmp	.LBB38_35
	.p2align	4
.LBB38_34:
	movq	%rcx, %r8
.LBB38_35:
	movzbl	%bl, %edi
	testb	%dil, %dil
	jns	.LBB38_47
	cmpb	$-16, %bl
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %bl
	cmovbl	%r11d, %ecx
	leal	11(%rbx), %ebp
	cmpb	$-51, %bpl
	jb	.LBB38_57
	movq	%rsi, %r14
	subq	%r8, %r14
	cmpq	%rcx, %r14
	jb	.LBB38_57
	movl	$127, %ebp
	shrl	%cl, %ebp
	leaq	(%r9,%r8), %r15
	andl	%edi, %ebp
	movl	$1, %r12d
	movl	%ebp, %edi
	.p2align	4
.LBB38_39:
	movl	%edi, %ebp
	movzbl	(%r15,%r12), %edi
	cmpb	$-65, %dil
	jg	.LBB38_57
	movl	%ebp, %r14d
	shll	$6, %r14d
	andl	$63, %edi
	orl	%r14d, %edi
	incq	%r12
	cmpq	%r12, %rcx
	jne	.LBB38_39
	andb	$-16, %bl
	cmpb	$-32, %bl
	jne	.LBB38_43
	cmpl	$2048, %r14d
	jb	.LBB38_57
.LBB38_43:
	cmpl	$4, %ecx
	jne	.LBB38_45
	cmpl	$65536, %r14d
	jb	.LBB38_57
.LBB38_45:
	cmpl	$1114111, %r14d
	ja	.LBB38_57
	andl	$67108832, %ebp
	cmpl	$864, %ebp
	je	.LBB38_57
.LBB38_47:
	cmpl	$132, %edi
	jg	.LBB38_51
	cmpl	$32, %edi
	ja	.LBB38_54
	movl	%edi, %ecx
	btq	%rcx, %r10
	jb	.LBB38_50
	jmp	.LBB38_54
	.p2align	4
.LBB38_51:
	cmpl	$133, %edi
	je	.LBB38_50
	cmpl	$160, %edi
	je	.LBB38_50
	cmpl	$5760, %edi
	je	.LBB38_50
	jmp	.LBB38_54
.LBB38_1:
	xorl	%edx, %edx
	xorl	%r8d, %r8d
.LBB38_56:
	movq	%rax, %rcx
	addq	$32, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r14
	popq	%r15
	jmp	gi_slice
.LBB38_55:
	movq	%rsi, %r8
	jmp	.LBB38_56
.LBB38_57:
	leaq	.Lconst6(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$041,"xr"
	.globl	gi_scan
	.p2align	4
gi_scan:
	.seh_proc	gi_scan
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	testq	%rdx, %rdx
	js	.LBB39_6
	movq	16(%rcx), %rsi
	movq	%rsi, %rax
	subq	%rdx, %rax
	jle	.LBB39_5
	cmpq	$255, %r8
	jbe	.LBB39_4
	movq	%rsi, %rdx
	jmp	.LBB39_5
.LBB39_4:
	addq	%rcx, %rdx
	addq	$32, %rdx
	addq	$32, %rcx
	movq	%rcx, %rdi
	movq	%rdx, %rcx
	movl	%r8d, %edx
	movq	%rax, %r8
	callq	memchr
	movq	%rax, %rdx
	subq	%rdi, %rdx
	testq	%rax, %rax
	cmoveq	%rsi, %rdx
.LBB39_5:
	movq	%rdx, %rax
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	retq
.LBB39_6:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$042,"xr"
	.globl	gi_text_find_from
	.p2align	4
gi_text_find_from:
	.seh_proc	gi_text_find_from
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%r8, %rsi
	cmpq	16(%rcx), %r8
	ja	.LBB40_4
	movq	%rdx, %r8
	jge	.LBB40_3
	cmpb	$-65, 32(%rcx,%rsi)
	jle	.LBB40_5
.LBB40_3:
	movq	16(%r8), %r9
	addq	$32, %r8
	movq	%rsi, %rdx
	callq	gi_find_text
	addq	%rax, %rsi
	testq	%rax, %rax
	movq	$-1, %rax
	cmovnsq	%rsi, %rax
	addq	$32, %rsp
	popq	%rsi
	retq
.LBB40_4:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB40_5:
	leaq	.Lconst9(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$043,"xr"
	.p2align	4
gi_find_text:
	.seh_proc	gi_find_text
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%r13
	.seh_pushreg	%r13
	pushq	%r12
	.seh_pushreg	%r12
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbp
	.seh_pushreg	%rbp
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$88, %rsp
	.seh_stackalloc	88
	movdqa	%xmm7, 64(%rsp)
	.seh_savexmm	%xmm7, 64
	movdqa	%xmm6, 48(%rsp)
	.seh_savexmm	%xmm6, 48
	.seh_endprologue
	testq	%r9, %r9
	je	.LBB41_1
	movq	%r9, %rsi
	movq	16(%rcx), %r12
	subq	%rdx, %r12
	subq	%r9, %r12
	jae	.LBB41_3
.LBB41_50:
	movq	$-1, %r14
	jmp	.LBB41_51
.LBB41_1:
	xorl	%r14d, %r14d
.LBB41_51:
	movq	%r14, %rax
	movaps	48(%rsp), %xmm6
	movaps	64(%rsp), %xmm7
	addq	$88, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB41_3:
	movq	%r8, %rdi
	leaq	(%rcx,%rdx), %r15
	addq	$32, %r15
	cmpq	$33, %rsi
	jb	.LBB41_34
	cmpq	$65, %r12
	jb	.LBB41_34
	movl	$1, %r10d
	xorl	%ecx, %ecx
	xorl	%eax, %eax
	movl	$1, %r8d
	movl	$1, %r13d
	xorl	%edx, %edx
	jmp	.LBB41_6
	.p2align	4
.LBB41_7:
	incq	%rdx
	cmpq	%r13, %rdx
	cmoveq	%rcx, %rdx
	movl	$0, %r9d
	cmoveq	%r13, %r9
	addq	%r8, %r9
.LBB41_11:
	leaq	(%r9,%rdx), %r10
	movq	%r9, %r8
	cmpq	%rsi, %r10
	jae	.LBB41_12
.LBB41_6:
	leaq	(%rdi,%rax), %r9
	movzbl	(%rdx,%r9), %r11d
	movzbl	(%rdi,%r10), %r10d
	cmpb	%r10b, %r11b
	je	.LBB41_7
	leaq	1(%r8), %r9
	cmpb	%r10b, %r11b
	jbe	.LBB41_9
	addq	%rdx, %r9
	movq	%r9, %r13
	subq	%rax, %r13
	xorl	%edx, %edx
	jmp	.LBB41_11
	.p2align	4
.LBB41_9:
	movl	$1, %r13d
	xorl	%edx, %edx
	movq	%r8, %rax
	jmp	.LBB41_11
.LBB41_34:
	movzbl	(%rdi), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm6
	movzbl	-1(%rdi,%rsi), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm7
	leaq	-15(%r12), %rcx
	cmpq	$-17, %rcx
	ja	.LBB41_45
	movdqu	(%r15), %xmm0
	movdqu	-1(%r15,%rsi), %xmm1
	pcmpeqb	%xmm7, %xmm1
	pcmpeqb	%xmm6, %xmm0
	pand	%xmm1, %xmm0
	pmovmskb	%xmm0, %r13d
	cmpq	$2, %rsi
	ja	.LBB41_38
	testw	%r13w, %r13w
	je	.LBB41_38
	xorl	%r12d, %r12d
.LBB41_44:
	rep	bsfl %r13d, %r14d
	addq	%r12, %r14
	jmp	.LBB41_51
.LBB41_12:
	movl	$1, %r11d
	xorl	%ecx, %ecx
	xorl	%ebx, %ebx
	movl	$1, %r9d
	movl	$1, %edx
	xorl	%r8d, %r8d
	jmp	.LBB41_13
	.p2align	4
.LBB41_14:
	incq	%r8
	cmpq	%rdx, %r8
	cmoveq	%rcx, %r8
	movl	$0, %r10d
	cmoveq	%rdx, %r10
	addq	%r9, %r10
.LBB41_18:
	leaq	(%r10,%r8), %r11
	movq	%r10, %r9
	cmpq	%rsi, %r11
	jae	.LBB41_19
.LBB41_13:
	leaq	(%rdi,%rbx), %r10
	movzbl	(%r8,%r10), %ebp
	movzbl	(%rdi,%r11), %r11d
	cmpb	%r11b, %bpl
	je	.LBB41_14
	leaq	1(%r9), %r10
	cmpb	%r11b, %bpl
	jae	.LBB41_16
	addq	%r8, %r10
	movq	%r10, %rdx
	subq	%rbx, %rdx
	xorl	%r8d, %r8d
	jmp	.LBB41_18
	.p2align	4
.LBB41_16:
	movl	$1, %edx
	xorl	%r8d, %r8d
	movq	%r9, %rbx
	jmp	.LBB41_18
.LBB41_19:
	cmpq	%rbx, %rax
	cmovbq	%rdx, %r13
	cmovaq	%rax, %rbx
	movq	%rsi, %rbp
	subq	%r13, %rbp
	cmpq	%rbp, %rbx
	ja	.LBB41_21
	leaq	(%rdi,%r13), %rdx
	movq	%rdi, %rcx
	movq	%rbx, %r8
	callq	memcmp
	testl	%eax, %eax
	je	.LBB41_22
.LBB41_21:
	movq	%rsi, %rax
	subq	%rbx, %rax
	leaq	1(%rax), %r13
	cmpq	%rax, %rbx
	cmovaq	%rbx, %r13
	xorl	%ebp, %ebp
.LBB41_22:
	leaq	-1(%r15), %rax
	movl	$1, %ecx
	subq	%rbx, %rcx
	xorl	%edx, %edx
	xorl	%r14d, %r14d
.LBB41_23:
	cmpq	%rdx, %rbx
	movq	%rdx, %r8
	cmovaq	%rbx, %r8
	cmpq	%rsi, %r8
	jae	.LBB41_27
	leaq	(%r15,%r14), %r9
	.p2align	4
.LBB41_25:
	movzbl	(%r9,%r8), %r10d
	cmpb	(%rdi,%r8), %r10b
	jne	.LBB41_29
	incq	%r8
	cmpq	%r8, %rsi
	jne	.LBB41_25
.LBB41_27:
	cmpq	%rdx, %rbx
	jbe	.LBB41_51
	leaq	(%rax,%r14), %r8
	movq	%rbx, %r9
	.p2align	4
.LBB41_31:
	movzbl	(%r8,%r9), %r10d
	cmpb	-1(%rdi,%r9), %r10b
	jne	.LBB41_32
	decq	%r9
	cmpq	%rdx, %r9
	ja	.LBB41_31
	jmp	.LBB41_51
.LBB41_32:
	movq	%r13, %r8
	movq	%rbp, %rdx
	jmp	.LBB41_33
.LBB41_29:
	addq	%rcx, %r8
	xorl	%edx, %edx
.LBB41_33:
	addq	%r8, %r14
	cmpq	%r12, %r14
	jbe	.LBB41_23
	jmp	.LBB41_50
.LBB41_45:
	movl	$15, %ecx
	subq	%r12, %rcx
	movq	%r15, %rax
	subq	%rcx, %rax
	movdqu	-1(%rax,%rsi), %xmm0
	pcmpeqb	%xmm7, %xmm0
	movdqu	(%rax), %xmm1
	pcmpeqb	%xmm6, %xmm1
	pand	%xmm0, %xmm1
	pmovmskb	%xmm1, %r12d
	shrl	%cl, %r12d
	testl	%r12d, %r12d
	je	.LBB41_50
	leaq	-2(%rsi), %rbx
	incq	%rdi
	incq	%r15
	.p2align	4
.LBB41_47:
	rep	bsfl %r12d, %r14d
	cmpq	$3, %rsi
	jb	.LBB41_51
	leaq	(%r15,%r14), %rcx
	movq	%rdi, %rdx
	movq	%rbx, %r8
	callq	memcmp
	testl	%eax, %eax
	je	.LBB41_51
	leal	-1(%r12), %eax
	andl	%r12d, %eax
	movl	%eax, %r12d
	jne	.LBB41_47
	jmp	.LBB41_50
.LBB41_38:
	leaq	1(%r15), %rbp
	leaq	-2(%rsi), %rbx
	incq	%rdi
	xorl	%r12d, %r12d
	movq	%rcx, 40(%rsp)
	.p2align	4
.LBB41_39:
	testl	%r13d, %r13d
	je	.LBB41_41
	rep	bsfl %r13d, %r14d
	addq	%r12, %r14
	leaq	(%r14,%rbp), %rcx
	movq	%rdi, %rdx
	movq	%rbx, %r8
	callq	memcmp
	leal	-1(%r13), %ecx
	andl	%r13d, %ecx
	movl	%ecx, %r13d
	testl	%eax, %eax
	jne	.LBB41_39
	jmp	.LBB41_51
.LBB41_41:
	movq	40(%rsp), %rcx
	cmpq	%rcx, %r12
	je	.LBB41_50
	addq	$16, %r12
	cmpq	%rcx, %r12
	cmovaeq	%rcx, %r12
	leaq	(%r15,%r12), %rax
	movdqu	(%r15,%r12), %xmm0
	movdqu	-1(%rsi,%rax), %xmm1
	pcmpeqb	%xmm7, %xmm1
	pcmpeqb	%xmm6, %xmm0
	pand	%xmm1, %xmm0
	pmovmskb	%xmm0, %r13d
	cmpq	$2, %rsi
	ja	.LBB41_39
	testw	%r13w, %r13w
	je	.LBB41_39
	jmp	.LBB41_44
	.seh_endproc

	.section	.text$044,"xr"
	.globl	gi_text_matches_at
	.p2align	4
gi_text_matches_at:
	.seh_proc	gi_text_matches_at
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movq	16(%rcx), %r9
	movq	16(%rdx), %rax
	testq	%r8, %r8
	sets	%r10b
	subq	%r8, %r9
	setl	%r11b
	orb	%r10b, %r11b
	cmpq	%r9, %rax
	setg	%r9b
	orb	%r11b, %r9b
	je	.LBB42_2
	xorl	%eax, %eax
	addq	$40, %rsp
	retq
.LBB42_2:
	addq	$32, %rdx
	addq	%r8, %rcx
	addq	$32, %rcx
	movq	%rax, %r8
	callq	memcmp
	movl	%eax, %ecx
	xorl	%eax, %eax
	testl	%ecx, %ecx
	sete	%al
	addq	$40, %rsp
	retq
	.seh_endproc

	.section	.text$045,"xr"
	.globl	gi_contains
	.p2align	4
gi_contains:
	.seh_proc	gi_contains
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movq	16(%rdx), %r9
	leaq	32(%rdx), %r8
	xorl	%edx, %edx
	callq	gi_find_text
	notq	%rax
	shrq	$63, %rax
	addq	$40, %rsp
	retq
	.seh_endproc

	.section	.text$046,"xr"
	.globl	gi_fill
	.p2align	4
gi_fill:
	.seh_proc	gi_fill
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	testq	%rcx, %rcx
	jle	.LBB44_1
	movq	%rdx, %rsi
	movq	%rcx, %rdi
	movl	$2, %ecx
	movq	%rdi, %rdx
	movq	%rdi, %r8
	callq	gi_alloc
	cmpq	$4, %rdi
	jae	.LBB44_5
	xorl	%ecx, %ecx
	jmp	.LBB44_4
.LBB44_1:
	leaq	gi_sequence.empty+64(%rip), %rax
	jmp	.LBB44_8
.LBB44_5:
	movabsq	$9223372036854775804, %rcx
	andq	%rdi, %rcx
	movq	%rsi, %xmm0
	pshufd	$68, %xmm0, %xmm0
	xorl	%edx, %edx
	.p2align	4
.LBB44_6:
	movdqu	%xmm0, 32(%rax,%rdx,8)
	movdqu	%xmm0, 48(%rax,%rdx,8)
	addq	$4, %rdx
	cmpq	%rdx, %rcx
	jne	.LBB44_6
	jmp	.LBB44_7
.LBB44_4:
	movq	%rsi, 32(%rax,%rcx,8)
	incq	%rcx
.LBB44_7:
	cmpq	%rcx, %rdi
	jne	.LBB44_4
.LBB44_8:
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	retq
	.seh_endproc

	.section	.rdata$047,"dr"
	.p2align	4
.Lconst10:
	.byte	0
	.byte	0
	.byte	0
	.byte	0
	.byte	0
	.byte	0
	.byte	0
	.byte	0
	.byte	1
	.byte	0
	.byte	0
	.byte	0
	.byte	0
	.byte	0
	.byte	0
	.byte	0

	.section	.rdata$048,"dr"
	.p2align	4
.Lconst11:
	.quad	2
	.quad	2

	.section	.rdata$049,"dr"
	.p2align	4
.Lconst12:
	.quad	4
	.quad	4

	.section	.text$050,"xr"
	.globl	gi_range
	.p2align	4
gi_range:
	.seh_proc	gi_range
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	testq	%rcx, %rcx
	jle	.LBB45_1
	movq	%rcx, %rsi
	movl	$2, %ecx
	movq	%rsi, %rdx
	movq	%rsi, %r8
	callq	gi_alloc
	cmpq	$4, %rsi
	jae	.LBB45_5
	xorl	%ecx, %ecx
	jmp	.LBB45_4
.LBB45_1:
	leaq	gi_sequence.empty+64(%rip), %rax
	jmp	.LBB45_8
.LBB45_5:
	movabsq	$9223372036854775804, %rcx
	andq	%rsi, %rcx
	movdqa	.Lconst10(%rip), %xmm0
	xorl	%edx, %edx
	movdqa	.Lconst11(%rip), %xmm1
	movdqa	.Lconst12(%rip), %xmm2
	.p2align	4
.LBB45_6:
	movdqa	%xmm0, %xmm3
	paddq	%xmm1, %xmm3
	movdqu	%xmm0, 32(%rax,%rdx,8)
	movdqu	%xmm3, 48(%rax,%rdx,8)
	addq	$4, %rdx
	paddq	%xmm2, %xmm0
	cmpq	%rdx, %rcx
	jne	.LBB45_6
	jmp	.LBB45_7
.LBB45_4:
	movq	%rcx, 32(%rax,%rcx,8)
	incq	%rcx
.LBB45_7:
	cmpq	%rcx, %rsi
	jne	.LBB45_4
.LBB45_8:
	addq	$32, %rsp
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$051,"xr"
	.globl	gi_text_filter
	.p2align	4
gi_text_filter:
	jmp	gi_filter_rows

	.section	.text$052,"xr"
	.p2align	4
gi_filter_rows:
	.seh_proc	gi_filter_rows
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%r13
	.seh_pushreg	%r13
	pushq	%r12
	.seh_pushreg	%r12
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbp
	.seh_pushreg	%rbp
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$1128, %rsp
	.seh_stackalloc	1128
	movdqa	%xmm7, 1104(%rsp)
	.seh_savexmm	%xmm7, 1104
	movdqa	%xmm6, 1088(%rsp)
	.seh_savexmm	%xmm6, 1088
	.seh_endprologue
	movq	%rdx, %rbx
	movq	16(%rcx), %rsi
	movq	16(%rdx), %r15
	testq	%r15, %r15
	je	.LBB47_1
	leaq	gi_sequence.empty+64(%rip), %rdi
	testq	%rsi, %rsi
	jle	.LBB47_52
	movq	%rcx, %rdx
	addq	$32, %rbx
	movzbl	(%rbx), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm6
	movzbl	-1(%rbx,%r15), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm7
	leaq	32(%rcx), %r12
	cmpq	$3, 8(%rcx)
	setne	%al
	testq	%r12, %r12
	sete	%r9b
	orb	%al, %r9b
	leaq	-2(%r15), %r13
	cmpq	$256, %rsi
	movl	$256, %eax
	cmovbq	%rsi, %rax
	movq	%rax, 56(%rsp)
	xorl	%r14d, %r14d
	xorl	%ebp, %ebp
	xorl	%edi, %edi
	movb	%r9b, 47(%rsp)
	movq	%rcx, 48(%rsp)
	jmp	.LBB47_11
.LBB47_37:
	movq	%rbp, 64(%rsp,%r14,8)
.LBB47_46:
	incq	%r14
.LBB47_47:
	movq	48(%rsp), %rdx
	movzbl	47(%rsp), %r9d
.LBB47_48:
	incq	%rbp
	cmpq	%rsi, %rbp
	je	.LBB47_49
.LBB47_11:
	testb	%r9b, %r9b
	je	.LBB47_12
	cmpq	16(%rdx), %rbp
	jae	.LBB47_53
	xorl	%ecx, %ecx
	cmpq	$1, 8(%rdx)
	sete	%cl
	addl	$3, %ecx
	movq	%rbp, %rax
	shlq	%cl, %rax
	addq	%r12, %rax
	jmp	.LBB47_15
	.p2align	4
.LBB47_12:
	leaq	(%r12,%rbp,8), %rax
.LBB47_15:
	movq	(%rax), %rcx
	movq	16(%rcx), %rax
	subq	%r15, %rax
	jb	.LBB47_48
	cmpq	$8, %r15
	ja	.LBB47_35
	cmpq	$15, %rax
	jb	.LBB47_35
	addq	$32, %rcx
	addq	$-15, %rax
	xorl	%r11d, %r11d
	jmp	.LBB47_19
	.p2align	4
.LBB47_34:
	movq	%rdx, %r11
.LBB47_19:
	leaq	16(%r11), %r8
	cmpq	%rax, %r8
	movq	%rax, %rdx
	cmovbq	%r8, %rdx
	leaq	(%rcx,%r11), %r10
	leaq	(%rcx,%rdx), %r9
	movdqu	(%rcx,%r11), %xmm0
	movdqu	(%rcx,%rdx), %xmm1
	cmpq	$1, %r15
	jne	.LBB47_21
	pcmpeqb	%xmm6, %xmm0
	pcmpeqb	%xmm6, %xmm1
	jmp	.LBB47_22
	.p2align	4
.LBB47_21:
	pcmpeqb	%xmm6, %xmm1
	pcmpeqb	%xmm6, %xmm0
	movdqu	-1(%r10,%r15), %xmm2
	pcmpeqb	%xmm7, %xmm2
	pand	%xmm2, %xmm0
	movdqu	-1(%r9,%r15), %xmm2
	pcmpeqb	%xmm7, %xmm2
	pand	%xmm2, %xmm1
.LBB47_22:
	movdqa	%xmm0, %xmm2
	por	%xmm1, %xmm2
	psllw	$7, %xmm2
	pmovmskb	%xmm2, %r11d
	testl	%r11d, %r11d
	je	.LBB47_31
	cmpq	$3, %r15
	jb	.LBB47_36
	movzbl	1(%rbx), %r11d
	movd	%r11d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	1(%r10), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	1(%r9), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$1, %r13
	je	.LBB47_30
	movzbl	2(%rbx), %r11d
	movd	%r11d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	2(%r10), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	2(%r9), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$2, %r13
	je	.LBB47_30
	movzbl	3(%rbx), %r11d
	movd	%r11d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	3(%r10), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	3(%r9), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$3, %r13
	je	.LBB47_30
	movzbl	4(%rbx), %r11d
	movd	%r11d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	4(%r10), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	4(%r9), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$4, %r13
	je	.LBB47_30
	movzbl	5(%rbx), %r11d
	movd	%r11d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	5(%r10), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	5(%r9), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$5, %r13
	je	.LBB47_30
	movzbl	6(%rbx), %r11d
	movd	%r11d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	6(%r10), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	6(%r9), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	.p2align	4
.LBB47_30:
	por	%xmm1, %xmm0
	psllw	$7, %xmm0
	pmovmskb	%xmm0, %r9d
	testl	%r9d, %r9d
	jne	.LBB47_36
.LBB47_31:
	cmpq	%r8, %rax
	jbe	.LBB47_47
	addq	$16, %rdx
	cmpq	%rax, %rdx
	jb	.LBB47_34
	movq	%rax, %rdx
	jmp	.LBB47_34
	.p2align	4
.LBB47_35:
	xorl	%edx, %edx
	movq	%rbx, %r8
	movq	%r15, %r9
	callq	gi_find_text
	testq	%rax, %rax
	js	.LBB47_47
.LBB47_36:
	cmpq	$127, %r14
	jle	.LBB47_37
	testq	%rdi, %rdi
	jne	.LBB47_40
	movl	$2, %ecx
	movl	$128, %edx
	movq	56(%rsp), %r8
	callq	gi_alloc
	movq	%rax, %rdi
	leaq	32(%rax), %rcx
	movl	$1024, %r8d
	leaq	64(%rsp), %rdx
	callq	memcpy
.LBB47_40:
	movq	16(%rdi), %rax
	testq	%rax, %rax
	je	.LBB47_45
	cmpq	$1, 8(%rdi)
	je	.LBB47_45
	cmpq	$1, (%rdi)
	jne	.LBB47_45
	cmpq	24(%rdi), %rax
	jge	.LBB47_45
	leaq	1(%rax), %rcx
	movq	%rcx, 16(%rdi)
	movq	%rbp, 32(%rdi,%rax,8)
	jmp	.LBB47_46
.LBB47_45:
	movq	%rdi, %rcx
	movq	%rbp, %rdx
	xorl	%r8d, %r8d
	callq	gi_append_general
	movq	%rax, %rdi
	jmp	.LBB47_46
.LBB47_49:
	testq	%rdi, %rdi
	jne	.LBB47_52
	leaq	gi_sequence.empty+64(%rip), %rdi
	testq	%r14, %r14
	je	.LBB47_52
	movl	$2, %ecx
	movq	%r14, %rdx
	movq	%r14, %r8
	callq	gi_alloc
	movq	%rax, %rdi
	shlq	$3, %r14
	leaq	32(%rax), %rcx
	leaq	64(%rsp), %rdx
	movq	%r14, %r8
	callq	memcpy
	jmp	.LBB47_52
.LBB47_1:
	testq	%rsi, %rsi
	jle	.LBB47_2
	movl	$2, %ecx
	movq	%rsi, %rdx
	movq	%rsi, %r8
	callq	gi_alloc
	movq	%rax, %rdi
	cmpq	$4, %rsi
	jae	.LBB47_5
	xorl	%eax, %eax
	jmp	.LBB47_8
.LBB47_2:
	leaq	gi_sequence.empty+64(%rip), %rdi
	jmp	.LBB47_52
.LBB47_5:
	movabsq	$9223372036854775804, %rax
	andq	%rsi, %rax
	movdqa	.Lconst10(%rip), %xmm0
	xorl	%ecx, %ecx
	movdqa	.Lconst11(%rip), %xmm1
	movdqa	.Lconst12(%rip), %xmm2
	.p2align	4
.LBB47_6:
	movdqa	%xmm0, %xmm3
	paddq	%xmm1, %xmm3
	movdqu	%xmm0, 32(%rdi,%rcx,8)
	movdqu	%xmm3, 48(%rdi,%rcx,8)
	addq	$4, %rcx
	paddq	%xmm2, %xmm0
	cmpq	%rcx, %rax
	jne	.LBB47_6
	jmp	.LBB47_7
.LBB47_53:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB47_7:
	cmpq	%rax, %rsi
	je	.LBB47_52
.LBB47_8:
	movq	%rax, 32(%rdi,%rax,8)
	incq	%rax
	jmp	.LBB47_7
.LBB47_52:
	movq	%rdi, %rax
	movaps	1088(%rsp), %xmm6
	movaps	1104(%rsp), %xmm7
	addq	$1128, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
	.seh_endproc

	.section	.text$053,"xr"
	.globl	gi_text_upper
	.p2align	4
gi_text_upper:
	movl	$1, %edx
	jmp	gi_case

	.section	.rdata$054,"dr"
	.p2align	4
.Lconst13:
	.long	2147483648
	.long	2147483648
	.long	2147483648
	.long	2147483648

	.section	.rdata$055,"dr"
	.p2align	4
.Lconst14:
	.long	2147483674
	.long	2147483674
	.long	2147483674
	.long	2147483674

	.section	.rdata$056,"dr"
	.p2align	4
.Lconst15:
	.zero	16,32

	.section	.rdata$057,"dr"
	.p2align	4
.Lconst16:
	.long	2147483673
	.long	2147483673
	.long	2147483673
	.long	2147483673

	.section	.rdata$058,"dr"
	.p2align	4
.Lconst17:
	.short	8224
	.short	8224
	.zero	2
	.zero	2
	.zero	2
	.zero	2
	.zero	2
	.zero	2

	.section	.text$059,"xr"
	.p2align	4
gi_case:
	.seh_proc	gi_case
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%r13
	.seh_pushreg	%r13
	pushq	%r12
	.seh_pushreg	%r12
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbp
	.seh_pushreg	%rbp
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$184, %rsp
	.seh_stackalloc	184
	movdqa	%xmm11, 160(%rsp)
	.seh_savexmm	%xmm11, 160
	movdqa	%xmm10, 144(%rsp)
	.seh_savexmm	%xmm10, 144
	movdqa	%xmm9, 128(%rsp)
	.seh_savexmm	%xmm9, 128
	movdqa	%xmm8, 112(%rsp)
	.seh_savexmm	%xmm8, 112
	movdqa	%xmm7, 96(%rsp)
	.seh_savexmm	%xmm7, 96
	movdqa	%xmm6, 80(%rsp)
	.seh_savexmm	%xmm6, 80
	.seh_endprologue
	movq	%rcx, %r14
	movq	16(%rcx), %rsi
	testq	%rsi, %rsi
	jle	.LBB49_43
	movl	%edx, %ebx
	leaq	32(%r14), %rdi
	xorl	%ebp, %ebp
	cmpl	$1, %edx
	sete	%bpl
	shll	$5, %ebp
	orl	$65, %ebp
	xorl	%eax, %eax
	xorl	%ecx, %ecx
	.p2align	4
.LBB49_2:
	movsbl	(%rdi,%rax), %edx
	testl	%edx, %edx
	js	.LBB49_3
	subl	%ebp, %edx
	xorl	%r8d, %r8d
	cmpl	$26, %edx
	setb	%r8b
	orl	%r8d, %ecx
	incq	%rax
	cmpq	%rax, %rsi
	jne	.LBB49_2
	testl	%ecx, %ecx
	je	.LBB49_43
	xorl	%ebx, %ebx
	xorl	%ecx, %ecx
	movq	%rsi, %rdx
	movq	%rsi, %r8
	callq	gi_alloc
	cmpq	$4, %rsi
	setb	%cl
	movq	%rax, %rdx
	subq	%r14, %rdx
	cmpq	$16, %rdx
	setb	%dl
	orb	%cl, %dl
	jne	.LBB49_58
	movabsq	$9223372036854775792, %rcx
	movd	%ebp, %xmm0
	cmpq	$16, %rsi
	jae	.LBB49_51
	xorl	%ebx, %ebx
	jmp	.LBB49_55
.LBB49_43:
	testq	%r14, %r14
	je	.LBB49_44
	movq	(%r14), %rax
	cmpq	$-1, %rax
	je	.LBB49_63
	incq	%rax
	jo	.LBB49_68
	movq	%rax, (%r14)
	jmp	.LBB49_63
.LBB49_3:
	movl	$2147483648, %eax
	cmpq	%rax, %rsi
	jge	.LBB49_64
	leaq	gi_icu_once(%rip), %rcx
	leaq	gi_load_icu(%rip), %rdx
	xorl	%r8d, %r8d
	xorl	%r9d, %r9d
	callq	InitOnceExecuteOnce
	testl	%eax, %eax
	je	.LBB49_19
	movq	gi_map_open(%rip), %rax
	movq	gi_map_close(%rip), %xmm0
	movq	%rax, %xmm1
	punpcklqdq	%xmm0, %xmm1
	movq	gi_map_upper(%rip), %xmm0
	movq	gi_map_lower(%rip), %xmm2
	punpcklqdq	%xmm0, %xmm2
	pxor	%xmm0, %xmm0
	pcmpeqd	%xmm0, %xmm2
	pcmpeqd	%xmm0, %xmm1
	movdqa	%xmm1, %xmm0
	shufps	$221, %xmm2, %xmm0
	shufps	$136, %xmm2, %xmm1
	andps	%xmm0, %xmm1
	movmskps	%xmm1, %ecx
	testb	%cl, %cl
	jne	.LBB49_19
	cmpl	$2, %ebx
	jne	.LBB49_8
	cmpq	$0, gi_map_fold(%rip)
	je	.LBB49_65
.LBB49_8:
	movl	$0, 76(%rsp)
	leaq	.Lconst18(%rip), %rcx
	leaq	76(%rsp), %r8
	xorl	%edx, %edx
	callq	*%rax
	testq	%rax, %rax
	je	.LBB49_65
	cmpl	$0, 76(%rsp)
	jg	.LBB49_65
	movq	%rax, %r15
	leaq	gi_map_fold(%rip), %r12
	movl	%esi, %ebp
	.p2align	4
.LBB49_11:
	leaq	gi_sequence.empty(%rip), %r14
	testl	%ebp, %ebp
	je	.LBB49_13
	movslq	%ebp, %rdx
	xorl	%ecx, %ecx
	movq	%rdx, %r8
	callq	gi_alloc
	movq	%rax, %r14
.LBB49_13:
	testl	%ebx, %ebx
	leaq	gi_map_upper(%rip), %rax
	leaq	gi_map_lower(%rip), %rcx
	cmoveq	%rcx, %rax
	cmpl	$2, %ebx
	movl	$0, 76(%rsp)
	cmoveq	%r12, %rax
	leaq	32(%r14), %rdx
	leaq	76(%rsp), %rcx
	movq	%rcx, 40(%rsp)
	movl	%esi, 32(%rsp)
	movq	%r15, %rcx
	movl	%ebp, %r8d
	movq	%rdi, %r9
	callq	*(%rax)
	testl	%eax, %eax
	js	.LBB49_64
	movl	%eax, %r13d
	movl	76(%rsp), %eax
	cmpl	%ebp, %r13d
	jle	.LBB49_16
	cmpl	$15, %eax
	jne	.LBB49_16
	movq	%r14, %rcx
	callq	gi_drop
	movl	%r13d, %ebp
	jmp	.LBB49_11
.LBB49_44:
	xorl	%r14d, %r14d
	jmp	.LBB49_63
.LBB49_19:
	cmpl	$2, %ebx
	je	.LBB49_65
	movl	$0, 40(%rsp)
	movq	$0, 32(%rsp)
	movl	$65001, %ecx
	movl	$8, %edx
	movq	%rdi, %r8
	movl	%esi, %r9d
	callq	MultiByteToWideChar
	testl	%eax, %eax
	je	.LBB49_66
	movl	%eax, %ebp
	movslq	%eax, %rcx
	addq	%rcx, %rcx
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB49_23
	callq	*(%rax)
	jmp	.LBB49_24
.LBB49_16:
	cmpl	%ebp, %r13d
	jg	.LBB49_65
	testl	%eax, %eax
	jg	.LBB49_65
	movl	%r13d, %eax
	movq	%rax, 16(%r14)
	movq	%r15, %rcx
	callq	*gi_map_close(%rip)
	jmp	.LBB49_63
.LBB49_23:
	callq	malloc
.LBB49_24:
	movq	%rax, %r14
	testq	%rax, %rax
	je	.LBB49_67
	movl	%ebp, 40(%rsp)
	movq	%r14, 32(%rsp)
	movl	$65001, %ecx
	movl	$8, %edx
	movq	%rdi, %r8
	movl	%esi, %r9d
	callq	MultiByteToWideChar
	testl	%eax, %eax
	je	.LBB49_66
	xorl	%r15d, %r15d
	testl	%ebx, %ebx
	setne	%r15b
	shll	$8, %r15d
	addl	$256, %r15d
	xorps	%xmm0, %xmm0
	movups	%xmm0, 48(%rsp)
	movq	$0, 64(%rsp)
	movl	$0, 40(%rsp)
	movq	$0, 32(%rsp)
	leaq	.Lconst19(%rip), %rcx
	movl	%r15d, %edx
	movq	%r14, %r8
	movl	%ebp, %r9d
	callq	LCMapStringEx
	testl	%eax, %eax
	je	.LBB49_65
	movl	%eax, %esi
	movslq	%eax, %rcx
	addq	%rcx, %rcx
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB49_29
	callq	*(%rax)
	jmp	.LBB49_30
.LBB49_29:
	callq	malloc
.LBB49_30:
	movq	%rax, %rdi
	testq	%rax, %rax
	je	.LBB49_67
	xorps	%xmm0, %xmm0
	movups	%xmm0, 48(%rsp)
	movl	%esi, 40(%rsp)
	movq	%rdi, 32(%rsp)
	movq	$0, 64(%rsp)
	leaq	.Lconst19(%rip), %rcx
	movl	%r15d, %edx
	movq	%r14, %r8
	movl	%ebp, %r9d
	callq	LCMapStringEx
	testl	%eax, %eax
	je	.LBB49_65
	movq	gi_allocator(%rip), %rax
	movq	%r14, %rcx
	testq	%rax, %rax
	je	.LBB49_34
	callq	*24(%rax)
	jmp	.LBB49_35
.LBB49_34:
	callq	free
.LBB49_35:
	pxor	%xmm6, %xmm6
	movdqu	%xmm6, 48(%rsp)
	movl	$0, 40(%rsp)
	movq	$0, 32(%rsp)
	movl	$65001, %ecx
	movl	$128, %edx
	movq	%rdi, %r8
	movl	%esi, %r9d
	callq	WideCharToMultiByte
	testl	%eax, %eax
	je	.LBB49_65
	movl	%eax, %ebx
	movslq	%eax, %rdx
	xorl	%ecx, %ecx
	movq	%rdx, %r8
	callq	gi_alloc
	movq	%rax, %r14
	addq	$32, %rax
	movdqu	%xmm6, 48(%rsp)
	movl	%ebx, 40(%rsp)
	movq	%rax, 32(%rsp)
	movl	$65001, %ecx
	movl	$128, %edx
	movq	%rdi, %r8
	movl	%esi, %r9d
	callq	WideCharToMultiByte
	testl	%eax, %eax
	je	.LBB49_65
	movq	gi_allocator(%rip), %rax
	movq	%rdi, %rcx
	testq	%rax, %rax
	je	.LBB49_39
	callq	*24(%rax)
	jmp	.LBB49_63
.LBB49_39:
	callq	free
	jmp	.LBB49_63
.LBB49_51:
	movq	%rsi, %rbx
	andq	%rcx, %rbx
	pshufd	$0, %xmm0, %xmm1
	xorl	%edx, %edx
	pxor	%xmm2, %xmm2
	movdqa	.Lconst13(%rip), %xmm3
	movdqa	.Lconst14(%rip), %xmm4
	movdqa	.Lconst15(%rip), %xmm5
	.p2align	4
.LBB49_52:
	movdqu	(%rdi,%rdx), %xmm6
	movdqa	%xmm6, %xmm7
	punpckhbw	%xmm2, %xmm7
	movdqa	%xmm7, %xmm8
	punpckhwd	%xmm2, %xmm8
	punpcklwd	%xmm2, %xmm7
	movdqa	%xmm6, %xmm9
	punpcklbw	%xmm2, %xmm9
	movdqa	%xmm9, %xmm10
	punpckhwd	%xmm2, %xmm10
	punpcklwd	%xmm2, %xmm9
	psubd	%xmm1, %xmm9
	psubd	%xmm1, %xmm10
	psubd	%xmm1, %xmm7
	psubd	%xmm1, %xmm8
	pxor	%xmm3, %xmm8
	movdqa	%xmm4, %xmm11
	pcmpgtd	%xmm8, %xmm11
	pxor	%xmm3, %xmm7
	movdqa	%xmm4, %xmm8
	pcmpgtd	%xmm7, %xmm8
	packssdw	%xmm11, %xmm8
	pxor	%xmm3, %xmm10
	movdqa	%xmm4, %xmm7
	pcmpgtd	%xmm10, %xmm7
	pxor	%xmm3, %xmm9
	movdqa	%xmm4, %xmm10
	pcmpgtd	%xmm9, %xmm10
	packssdw	%xmm7, %xmm10
	packsswb	%xmm8, %xmm10
	psllw	$5, %xmm10
	pand	%xmm5, %xmm10
	pxor	%xmm6, %xmm10
	movdqu	%xmm10, 32(%rax,%rdx)
	addq	$16, %rdx
	cmpq	%rdx, %rbx
	jne	.LBB49_52
	cmpq	%rbx, %rsi
	je	.LBB49_62
	testb	$12, %sil
	je	.LBB49_58
.LBB49_55:
	movq	%rbx, %rdx
	addq	$12, %rcx
	movq	%rcx, %rbx
	andq	%rsi, %rbx
	pshufd	$0, %xmm0, %xmm0
	pxor	%xmm1, %xmm1
	movdqa	.Lconst13(%rip), %xmm2
	movdqa	.Lconst16(%rip), %xmm3
	pcmpeqd	%xmm4, %xmm4
	movdqa	.Lconst17(%rip), %xmm5
	.p2align	4
.LBB49_56:
	movd	(%rdi,%rdx), %xmm6
	movdqa	%xmm6, %xmm7
	punpcklbw	%xmm1, %xmm7
	punpcklwd	%xmm1, %xmm7
	psubd	%xmm0, %xmm7
	pxor	%xmm2, %xmm7
	pcmpgtd	%xmm3, %xmm7
	packssdw	%xmm7, %xmm7
	pxor	%xmm4, %xmm7
	packsswb	%xmm7, %xmm7
	psllw	$5, %xmm7
	pand	%xmm5, %xmm7
	pxor	%xmm6, %xmm7
	movd	%xmm7, 32(%rax,%rdx)
	addq	$4, %rdx
	cmpq	%rdx, %rbx
	jne	.LBB49_56
	cmpq	%rbx, %rsi
	je	.LBB49_62
.LBB49_58:
	movq	%rbx, %rcx
	orq	$1, %rcx
	testb	$1, %sil
	je	.LBB49_60
	movzbl	(%rdi,%rbx), %edx
	movl	%edx, %r8d
	subl	%ebp, %r8d
	cmpl	$26, %r8d
	setb	%r8b
	shlb	$5, %r8b
	xorb	%dl, %r8b
	movb	%r8b, 32(%rax,%rbx)
	movq	%rcx, %rbx
.LBB49_60:
	cmpq	%rcx, %rsi
	je	.LBB49_62
	.p2align	4
.LBB49_61:
	movzbl	(%rdi,%rbx), %ecx
	movl	%ecx, %edx
	subl	%ebp, %edx
	cmpl	$26, %edx
	setb	%dl
	shlb	$5, %dl
	xorb	%cl, %dl
	movb	%dl, 32(%rax,%rbx)
	movzbl	1(%rdi,%rbx), %ecx
	movl	%ecx, %edx
	subl	%ebp, %edx
	cmpl	$26, %edx
	setb	%dl
	shlb	$5, %dl
	xorb	%cl, %dl
	movb	%dl, 33(%rax,%rbx)
	addq	$2, %rbx
	cmpq	%rbx, %rsi
	jne	.LBB49_61
.LBB49_62:
	movq	%rax, %r14
.LBB49_63:
	movq	%r14, %rax
	movaps	80(%rsp), %xmm6
	movaps	96(%rsp), %xmm7
	movaps	112(%rsp), %xmm8
	movaps	128(%rsp), %xmm9
	movaps	144(%rsp), %xmm10
	movaps	160(%rsp), %xmm11
	addq	$184, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB49_64:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB49_65:
	leaq	.Lconst20(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
.LBB49_66:
	leaq	.Lconst6(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB49_67:
	leaq	.Lconst2(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB49_68:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$060,"xr"
	.globl	gi_text_lower
	.p2align	4
gi_text_lower:
	xorl	%edx, %edx
	jmp	gi_case

	.section	.text$061,"xr"
	.globl	gi_text_fold
	.p2align	4
gi_text_fold:
	movl	$2, %edx
	jmp	gi_case

	.section	.text$062,"xr"
	.globl	gi_text_nfc
	.p2align	4
gi_text_nfc:
	xorl	%edx, %edx
	jmp	gi_normalize

	.section	.text$063,"xr"
	.p2align	4
gi_normalize:
	.seh_proc	gi_normalize
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%r12
	.seh_pushreg	%r12
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbp
	.seh_pushreg	%rbp
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$64, %rsp
	.seh_stackalloc	64
	.seh_endprologue
	movq	%rcx, %r14
	movq	16(%rcx), %rsi
	leaq	32(%rcx), %rbx
	xorl	%eax, %eax
	testq	%rsi, %rsi
	jle	.LBB53_1
	.p2align	4
.LBB53_4:
	cmpb	$0, (%rbx,%rax)
	js	.LBB53_1
	incq	%rax
	cmpq	%rax, %rsi
	jne	.LBB53_4
	jmp	.LBB53_6
.LBB53_1:
	cmpq	%rsi, %rax
	jne	.LBB53_2
.LBB53_6:
	testq	%r14, %r14
	je	.LBB53_7
	movq	(%r14), %rax
	cmpq	$-1, %rax
	je	.LBB53_48
	incq	%rax
	jo	.LBB53_49
	movq	%rax, (%r14)
	jmp	.LBB53_48
.LBB53_2:
	movl	$2147483648, %eax
	cmpq	%rax, %rsi
	jge	.LBB53_3
	movl	%edx, %edi
	leaq	gi_normal_once(%rip), %rcx
	leaq	gi_load_normalize(%rip), %rdx
	xorl	%r8d, %r8d
	xorl	%r9d, %r9d
	callq	InitOnceExecuteOnce
	testl	%eax, %eax
	je	.LBB53_50
	movl	%edi, %eax
	leaq	gi_forms(%rip), %rcx
	movq	(%rcx,%rax,8), %rax
	movq	%rax, %xmm0
	movq	gi_transform(%rip), %xmm1
	punpcklqdq	%xmm1, %xmm0
	movq	gi_to_utf8(%rip), %xmm1
	movq	gi_from_utf8(%rip), %xmm2
	punpcklqdq	%xmm1, %xmm2
	pxor	%xmm1, %xmm1
	pcmpeqd	%xmm1, %xmm2
	pcmpeqd	%xmm1, %xmm0
	movdqa	%xmm0, %xmm1
	shufps	$221, %xmm2, %xmm1
	shufps	$136, %xmm2, %xmm0
	andps	%xmm1, %xmm0
	movmskps	%xmm0, %ecx
	testl	%ecx, %ecx
	jne	.LBB53_50
	movl	$0, 52(%rsp)
	leaq	52(%rsp), %rdi
	movq	%rdi, %rcx
	callq	*%rax
	cmpl	$0, 52(%rsp)
	jg	.LBB53_50
	movq	%rax, %r14
	testq	%rax, %rax
	je	.LBB53_50
	movl	$0, 60(%rsp)
	movl	$0, 56(%rsp)
	movslq	%esi, %rcx
	addq	%rcx, %rcx
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB53_17
	callq	*(%rax)
	jmp	.LBB53_18
.LBB53_7:
	xorl	%r14d, %r14d
	jmp	.LBB53_48
.LBB53_17:
	callq	malloc
.LBB53_18:
	movq	%rax, %r15
	testq	%rax, %rax
	je	.LBB53_51
	movq	%rdi, 40(%rsp)
	movl	%esi, 32(%rsp)
	leaq	60(%rsp), %r8
	movq	%r15, %rcx
	movl	%esi, %edx
	movq	%rbx, %r9
	callq	*gi_from_utf8(%rip)
	cmpl	$0, 52(%rsp)
	jg	.LBB53_50
	movl	60(%rsp), %r12d
	jmp	.LBB53_21
	.p2align	4
.LBB53_29:
	callq	*24(%rax)
	movl	%ebp, %r12d
.LBB53_21:
	movslq	%r12d, %rcx
	addq	%rcx, %rcx
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB53_23
	callq	*(%rax)
	jmp	.LBB53_24
	.p2align	4
.LBB53_23:
	callq	malloc
.LBB53_24:
	movq	%rax, %rbx
	testq	%rax, %rax
	je	.LBB53_51
	movl	$0, 52(%rsp)
	movl	60(%rsp), %r8d
	movq	%rdi, 40(%rsp)
	movl	%r12d, 32(%rsp)
	movq	%r14, %rcx
	movq	%r15, %rdx
	movq	%rbx, %r9
	callq	*gi_transform(%rip)
	testl	%eax, %eax
	js	.LBB53_3
	movl	%eax, %ebp
	movq	gi_allocator(%rip), %rax
	cmpl	%r12d, %ebp
	jle	.LBB53_31
	cmpl	$15, 52(%rsp)
	jne	.LBB53_31
	movq	%rbx, %rcx
	testq	%rax, %rax
	jne	.LBB53_29
	callq	free
	movl	%ebp, %r12d
	jmp	.LBB53_21
.LBB53_31:
	movq	%r15, %rcx
	testq	%rax, %rax
	je	.LBB53_33
	callq	*24(%rax)
	cmpl	%r12d, %ebp
	jle	.LBB53_35
	jmp	.LBB53_50
.LBB53_33:
	callq	free
	cmpl	%r12d, %ebp
	jg	.LBB53_50
.LBB53_35:
	cmpl	$0, 52(%rsp)
	jg	.LBB53_50
	leaq	gi_sequence.empty(%rip), %r12
	leaq	56(%rsp), %r15
	.p2align	4
.LBB53_37:
	movl	$0, 52(%rsp)
	movq	%r12, %r14
	testl	%esi, %esi
	je	.LBB53_39
	movslq	%esi, %rdx
	xorl	%ecx, %ecx
	movq	%rdx, %r8
	callq	gi_alloc
	movq	%rax, %r14
.LBB53_39:
	leaq	32(%r14), %rcx
	movq	%rdi, 40(%rsp)
	movl	%ebp, 32(%rsp)
	movl	%esi, %edx
	movq	%r15, %r8
	movq	%rbx, %r9
	callq	*gi_to_utf8(%rip)
	movl	56(%rsp), %eax
	testl	%eax, %eax
	js	.LBB53_3
	cmpl	%esi, %eax
	jle	.LBB53_42
	cmpl	$15, 52(%rsp)
	jne	.LBB53_42
	movq	%r14, %rcx
	callq	gi_drop
	movl	56(%rsp), %esi
	jmp	.LBB53_37
.LBB53_42:
	movq	gi_allocator(%rip), %rax
	movq	%rbx, %rcx
	testq	%rax, %rax
	je	.LBB53_44
	callq	*24(%rax)
	cmpl	$0, 52(%rsp)
	jle	.LBB53_46
	jmp	.LBB53_50
.LBB53_44:
	callq	free
	cmpl	$0, 52(%rsp)
	jg	.LBB53_50
.LBB53_46:
	movslq	56(%rsp), %rax
	cmpl	%esi, %eax
	jg	.LBB53_50
	movq	%rax, 16(%r14)
.LBB53_48:
	movq	%r14, %rax
	addq	$64, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB53_3:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB53_51:
	leaq	.Lconst2(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB53_50:
	leaq	.Lconst20(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
.LBB53_49:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$064,"xr"
	.globl	gi_text_nfd
	.p2align	4
gi_text_nfd:
	movl	$1, %edx
	jmp	gi_normalize

	.section	.text$065,"xr"
	.globl	gi_text_nfkc
	.p2align	4
gi_text_nfkc:
	movl	$2, %edx
	jmp	gi_normalize

	.section	.text$066,"xr"
	.globl	gi_text_nfkd
	.p2align	4
gi_text_nfkd:
	movl	$3, %edx
	jmp	gi_normalize

	.section	.text$067,"xr"
	.globl	gi_arg_int
	.p2align	4
gi_arg_int:
	.seh_proc	gi_arg_int
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movabsq	$-9223372036854775808, %r8
	movzbl	(%rcx), %r9d
	leaq	-1(%r8), %r10
	xorl	%edx, %edx
	cmpb	$45, %r9b
	sete	%dl
	cmoveq	%r8, %r10
	movzbl	(%rcx,%rdx), %eax
	testb	%al, %al
	je	.LBB57_6
	leaq	(%rdx,%rcx), %r11
	incq	%r11
	xorl	%ecx, %ecx
	movabsq	$-3689348814741910323, %rsi
	.p2align	4
.LBB57_2:
	movzbl	%al, %eax
	addl	$-48, %eax
	cmpl	$9, %eax
	ja	.LBB57_6
	movl	%eax, %edi
	movq	%r10, %rax
	subq	%rdi, %rax
	mulq	%rsi
	shrq	$3, %rdx
	cmpq	%rdx, %rcx
	ja	.LBB57_6
	leaq	(%rcx,%rcx,4), %rax
	leaq	(%rdi,%rax,2), %rcx
	movzbl	(%r11), %eax
	incq	%r11
	testb	%al, %al
	jne	.LBB57_2
	movq	%rcx, %rax
	negq	%rax
	cmpb	$45, %r9b
	cmovneq	%rcx, %rax
	testq	%rcx, %rcx
	cmovsq	%r8, %rax
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	retq
.LBB57_6:
	leaq	.Lconst21(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$068,"xr"
	.globl	gi_arg_bool
	.p2align	4
gi_arg_bool:
	.seh_proc	gi_arg_bool
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%rcx, %rsi
	leaq	.Lconst22(%rip), %rdx
	callq	strcmp
	testl	%eax, %eax
	je	.LBB58_1
	leaq	.Lconst23(%rip), %rdx
	movq	%rsi, %rcx
	callq	strcmp
	testl	%eax, %eax
	jne	.LBB58_5
	xorl	%eax, %eax
	jmp	.LBB58_4
.LBB58_1:
	movl	$1, %eax
.LBB58_4:
	addq	$32, %rsp
	popq	%rsi
	retq
.LBB58_5:
	leaq	.Lconst24(%rip), %rcx
	movl	$14, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$069,"xr"
	.globl	gi_print_int
	.p2align	4
gi_print_int:
	.seh_proc	gi_print_int
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$64, %rsp
	.seh_stackalloc	64
	.seh_endprologue
	leaq	56(%rsp), %r8
	movq	%rcx, %r10
	negq	%r10
	cmovsq	%rcx, %r10
	leaq	55(%rsp), %r9
	movabsq	$-3689348814741910323, %r11
	.p2align	4
.LBB59_1:
	movq	%r10, %rax
	mulq	%r11
	shrq	$3, %rdx
	leal	(%rdx,%rdx), %eax
	leal	(%rax,%rax,4), %eax
	movl	%r10d, %esi
	subl	%eax, %esi
	orb	$48, %sil
	movb	%sil, (%r9)
	decq	%r9
	cmpq	$9, %r10
	movq	%rdx, %r10
	ja	.LBB59_1
	testq	%rcx, %rcx
	js	.LBB59_4
	incq	%r9
	jmp	.LBB59_5
.LBB59_4:
	movb	$45, (%r9)
.LBB59_5:
	subq	%r9, %r8
	movl	$1, %ecx
	movq	%r9, %rdx
	callq	gi_write
	testq	%rax, %rax
	je	.LBB59_8
	leaq	.Lconst25(%rip), %rdx
	movl	$1, %r8d
	movl	$1, %ecx
	callq	gi_write
	testq	%rax, %rax
	je	.LBB59_8
	xorl	%eax, %eax
	addq	$64, %rsp
	popq	%rsi
	retq
.LBB59_8:
	leaq	.Lconst26(%rip), %rcx
	movl	$11, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$070,"xr"
	.globl	gi_print_text
	.p2align	4
gi_print_text:
	.seh_proc	gi_print_text
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%rcx, %rsi
	movq	16(%rcx), %r8
	leaq	32(%rcx), %rdx
	movl	$1, %ecx
	callq	gi_write
	testq	%rax, %rax
	je	.LBB60_3
	leaq	.Lconst25(%rip), %rdx
	movl	$1, %r8d
	movl	$1, %ecx
	callq	gi_write
	testq	%rax, %rax
	je	.LBB60_3
	movq	%rsi, %rcx
	callq	gi_drop
	xorl	%eax, %eax
	addq	$32, %rsp
	popq	%rsi
	retq
.LBB60_3:
	leaq	.Lconst26(%rip), %rcx
	movl	$11, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$071,"xr"
	.globl	gi_print_bool
	.p2align	4
gi_print_bool:
	.seh_proc	gi_print_bool
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	xorl	%eax, %eax
	testq	%rcx, %rcx
	setne	%al
	leaq	(%rax,%rax,4), %rsi
	leaq	gi_text_bool.literals(%rip), %rdi
	movq	16(%rdi,%rsi,8), %r8
	leaq	(%rdi,%rsi,8), %rdx
	addq	$32, %rdx
	movl	$1, %ecx
	callq	gi_write
	testq	%rax, %rax
	je	.LBB61_3
	leaq	.Lconst25(%rip), %rdx
	movl	$1, %r8d
	movl	$1, %ecx
	callq	gi_write
	testq	%rax, %rax
	je	.LBB61_3
	leaq	(%rdi,%rsi,8), %rcx
	callq	gi_drop
	xorl	%eax, %eax
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	retq
.LBB61_3:
	leaq	.Lconst26(%rip), %rcx
	movl	$11, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$072,"xr"
	.globl	gi_write
	.p2align	4
gi_write:
	.seh_proc	gi_write
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%r13
	.seh_pushreg	%r13
	pushq	%r12
	.seh_pushreg	%r12
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbp
	.seh_pushreg	%rbp
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$2120, %rsp
	.seh_stackalloc	2120
	.seh_endprologue
	movq	%r8, %rsi
	movq	%rdx, %rdi
	movl	$-10, %eax
	subl	%ecx, %eax
	movl	%eax, %ecx
	callq	GetStdHandle
	movq	%rax, %r14
	leaq	60(%rsp), %rdx
	movq	%rax, %rcx
	callq	GetConsoleMode
	movl	%eax, %ebp
	movl	$1, %eax
	testq	%rsi, %rsi
	je	.LBB62_20
	leaq	52(%rsp), %r15
	leaq	64(%rsp), %rbx
	movl	%ebp, 56(%rsp)
.LBB62_2:
	testl	%ebp, %ebp
	je	.LBB62_7
	cmpq	$1024, %rsi
	movl	$1024, %eax
	cmovbq	%rsi, %rax
	jbe	.LBB62_10
	.p2align	4
.LBB62_4:
	cmpb	$-65, (%rdi,%rax)
	jg	.LBB62_10
	leaq	-1(%rax), %r12
	cmpq	%rsi, %r12
	jae	.LBB62_11
	cmpq	$1, %rax
	movq	%r12, %rax
	jne	.LBB62_4
	jmp	.LBB62_11
	.p2align	4
.LBB62_10:
	movq	%rax, %r12
.LBB62_11:
	movq	%rbx, %rbp
	movq	%rbx, 32(%rsp)
	movl	$1024, 40(%rsp)
	movl	$65001, %ecx
	movl	$8, %edx
	movq	%rdi, %r8
	movl	%r12d, %r9d
	callq	MultiByteToWideChar
	testl	%eax, %eax
	je	.LBB62_19
	movl	%eax, %r13d
	xorl	%ebx, %ebx
	.p2align	4
.LBB62_13:
	movl	%r13d, %r8d
	subl	%ebx, %r8d
	movl	%ebx, %eax
	leaq	(%rsp,%rax,2), %rdx
	addq	$64, %rdx
	movq	$0, 32(%rsp)
	movq	%r14, %rcx
	movq	%r15, %r9
	callq	WriteConsoleW
	testl	%eax, %eax
	je	.LBB62_19
	movl	52(%rsp), %eax
	testl	%eax, %eax
	je	.LBB62_19
	addl	%eax, %ebx
	cmpl	%r13d, %ebx
	jb	.LBB62_13
	movq	%rbp, %rbx
	movl	56(%rsp), %ebp
	jmp	.LBB62_17
	.p2align	4
.LBB62_7:
	cmpq	$2147483647, %rsi
	movl	$2147483647, %r8d
	cmovbq	%rsi, %r8
	movq	$0, 32(%rsp)
	movq	%r14, %rcx
	movq	%rdi, %rdx
	movq	%r15, %r9
	callq	WriteFile
	testl	%eax, %eax
	je	.LBB62_19
	movl	52(%rsp), %r12d
	testl	%r12d, %r12d
	je	.LBB62_19
.LBB62_17:
	movl	%r12d, %eax
	addq	%rax, %rdi
	subq	%rax, %rsi
	jne	.LBB62_2
	movl	$1, %eax
	jmp	.LBB62_20
.LBB62_19:
	xorl	%eax, %eax
.LBB62_20:
	addq	$2120, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
	.seh_endproc

	.section	.text$073,"xr"
	.globl	gi_fail
	.p2align	4
gi_fail:
	.seh_proc	gi_fail
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movq	%rcx, %rdx
	movq	gi_error_handler(%rip), %rax
	testq	%rax, %rax
	jne	.LBB63_1
	movq	16(%rdx), %r8
	addq	$32, %rdx
	movl	$2, %ecx
	callq	gi_write
	leaq	.Lconst25(%rip), %rcx
	movl	$1, %edx
	callq	gi_fault_line
.LBB63_1:
	movq	$0, gi_error_handler(%rip)
	movq	%rdx, %rcx
	callq	*%rax
	movl	%eax, %ecx
	callq	exit
	int3
	.seh_endproc

	.section	.text$074,"xr"
	.globl	gi_arity
	.p2align	4
gi_arity:
	.seh_proc	gi_arity
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	leaq	.Lconst27(%rip), %rcx
	movl	$33, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$075,"xr"
	.globl	gi_bounds
	.p2align	4
gi_bounds:
	.seh_proc	gi_bounds
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$076,"xr"
	.globl	gi_stack
	.p2align	4
gi_stack:
	.seh_proc	gi_stack
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	leaq	.Lconst28(%rip), %rcx
	movl	$11, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$077,"xr"
	.globl	gi_enter
	.p2align	4
gi_enter:
	.seh_proc	gi_enter
	subq	$56, %rsp
	.seh_stackalloc	56
	.seh_endprologue
	movq	gi_floor(%rip), %rax
	testq	%rax, %rax
	jne	.LBB67_2
	leaq	gi_floor(%rip), %rcx
	leaq	48(%rsp), %rdx
	callq	GetCurrentThreadStackLimits
	movl	$65536, %eax
	addq	gi_floor(%rip), %rax
	movq	%rax, gi_floor(%rip)
.LBB67_2:
	movl	gi_depth(%rip), %ecx
	incl	%ecx
	movl	%ecx, gi_depth(%rip)
	cmpl	$32769, %ecx
	setb	%cl
	leaq	47(%rsp), %rdx
	cmpq	%rdx, %rax
	setb	%al
	andb	%cl, %al
	movzbl	%al, %eax
	addq	$56, %rsp
	retq
	.seh_endproc

	.section	.text$078,"xr"
	.globl	gi_leave
	.p2align	4
gi_leave:
	decl	gi_depth(%rip)
	retq

	.section	.text$079,"xr"
	.globl	gi_read_stdin
	.p2align	4
gi_read_stdin:
	.seh_proc	gi_read_stdin
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$1120, %rsp
	.seh_stackalloc	1120
	.seh_endprologue
	testq	%rdx, %rdx
	je	.LBB69_1
	movq	%rdx, %rdi
	movq	%rcx, %rsi
	movl	$-10, %ecx
	callq	GetStdHandle
	movq	%rax, %rbx
	leaq	76(%rsp), %rdx
	movq	%rax, %rcx
	callq	GetConsoleMode
	testl	%eax, %eax
	je	.LBB69_15
	movq	gi_read_stdin.first(%rip), %rax
	movq	gi_read_stdin.end(%rip), %r8
	cmpq	%r8, %rax
	jne	.LBB69_14
	movq	$0, 32(%rsp)
	leaq	80(%rsp), %rdx
	leaq	68(%rsp), %r9
	movq	%rbx, %rcx
	movl	$512, %r8d
	callq	ReadConsoleW
	movl	%eax, %ecx
	movq	$-1, %rax
	testl	%ecx, %ecx
	je	.LBB69_18
	movl	68(%rsp), %r9d
	xorl	%eax, %eax
	testq	%r9, %r9
	je	.LBB69_18
	cmpw	$26, 80(%rsp)
	je	.LBB69_18
	leal	-1(%r9), %eax
	movzwl	80(%rsp,%rax,2), %eax
	andl	$64512, %eax
	cmpl	$55296, %eax
	jne	.LBB69_11
	leaq	(%rsp,%r9,2), %rdx
	addq	$80, %rdx
	movq	$0, 32(%rsp)
	leaq	72(%rsp), %r9
	movq	%rbx, %rcx
	movl	$1, %r8d
	callq	ReadConsoleW
	testl	%eax, %eax
	je	.LBB69_12
	cmpl	$0, 72(%rsp)
	je	.LBB69_12
	movl	68(%rsp), %r9d
	incl	%r9d
	movl	%r9d, 68(%rsp)
.LBB69_11:
	movq	$0, gi_read_stdin.first(%rip)
	xorps	%xmm0, %xmm0
	movups	%xmm0, 48(%rsp)
	leaq	gi_read_stdin.pending(%rip), %rax
	movq	%rax, 32(%rsp)
	movl	$1539, 40(%rsp)
	leaq	80(%rsp), %r8
	movl	$65001, %ecx
	movl	$128, %edx
	callq	WideCharToMultiByte
	movslq	%eax, %r8
	movq	%r8, gi_read_stdin.end(%rip)
	testl	%r8d, %r8d
	je	.LBB69_12
	movq	gi_read_stdin.first(%rip), %rax
.LBB69_14:
	subq	%rax, %r8
	cmpq	%r8, %rdi
	cmovbq	%rdi, %r8
	leaq	gi_read_stdin.pending(%rip), %rdx
	addq	%rax, %rdx
	movq	%rsi, %rcx
	movq	%r8, %rsi
	callq	memcpy
	movq	%rsi, %rax
	addq	%rsi, gi_read_stdin.first(%rip)
	jmp	.LBB69_18
.LBB69_1:
	xorl	%eax, %eax
	jmp	.LBB69_18
.LBB69_15:
	cmpq	$2147483647, %rdi
	movl	$2147483647, %r8d
	cmovbq	%rdi, %r8
	movq	$0, 32(%rsp)
	leaq	68(%rsp), %r9
	movq	%rbx, %rcx
	movq	%rsi, %rdx
	callq	ReadFile
	testl	%eax, %eax
	je	.LBB69_17
	movl	68(%rsp), %eax
	jmp	.LBB69_18
.LBB69_17:
	callq	GetLastError
	cmpl	$109, %eax
	setne	%cl
	cmpl	$38, %eax
	setne	%al
	andb	%cl, %al
	movzbl	%al, %eax
	negq	%rax
	jmp	.LBB69_18
.LBB69_12:
	movq	$-1, %rax
.LBB69_18:
	addq	$1120, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$080,"xr"
	.globl	gi_arg_text
	.p2align	4
gi_arg_text:
	.seh_proc	gi_arg_text
	pushq	%r15
	.seh_pushreg	%r15
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$48, %rsp
	.seh_stackalloc	48
	.seh_endprologue
	movq	%rcx, %rsi
	leaq	.Lconst29(%rip), %rdx
	callq	strcmp
	testl	%eax, %eax
	je	.LBB70_1
	movq	%rsi, %rcx
	callq	strlen
	movq	%rsi, %rcx
	movq	%rax, %rdx
	addq	$48, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	popq	%r15
	jmp	gi_string
.LBB70_1:
	leaq	gi_sequence.empty(%rip), %rsi
	xorl	%ebx, %ebx
	leaq	47(%rsp), %rdi
	.p2align	4
.LBB70_2:
	movq	24(%rsi), %rdx
	cmpq	%rdx, %rbx
	jne	.LBB70_3
	movl	$1, %edx
	movq	%rdi, %rcx
	callq	gi_read_stdin
	testq	%rax, %rax
	js	.LBB70_35
	je	.LBB70_16
	testq	%rbx, %rbx
	je	.LBB70_7
	movq	%rbx, %rdx
	incq	%rdx
	jo	.LBB70_36
	js	.LBB70_37
	cmpq	24(%rsi), %rdx
	jle	.LBB70_12
.LBB70_11:
	movq	%rsi, %rcx
	callq	gi_unique
	movq	%rax, %rsi
.LBB70_12:
	movzbl	47(%rsp), %eax
	leaq	32(%rsi), %r14
	movb	%al, 32(%rsi,%rbx)
	incq	%rbx
	movq	%rbx, 16(%rsi)
	movq	24(%rsi), %rdx
	jmp	.LBB70_13
	.p2align	4
.LBB70_3:
	leaq	32(%rsi), %r14
.LBB70_13:
	subq	%rbx, %rdx
	leaq	(%r14,%rbx), %rcx
	callq	gi_read_stdin
	testq	%rax, %rax
	js	.LBB70_35
	je	.LBB70_17
	addq	%rax, %rbx
	movq	%rbx, 16(%rsi)
	jmp	.LBB70_2
.LBB70_7:
	movl	$16384, %edx
	cmpq	24(%rsi), %rdx
	jg	.LBB70_11
	jmp	.LBB70_12
.LBB70_16:
	leaq	32(%rsi), %r14
.LBB70_17:
	testq	%rbx, %rbx
	je	.LBB70_21
	xorl	%eax, %eax
	movl	$2, %edx
	jmp	.LBB70_19
	.p2align	4
.LBB70_20:
	addq	%rcx, %rax
	cmpq	%rbx, %rax
	jae	.LBB70_21
.LBB70_19:
	movzbl	(%r14,%rax), %r8d
	movl	$1, %ecx
	testb	%r8b, %r8b
	jns	.LBB70_20
	cmpb	$-16, %r8b
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %r8b
	cmovbl	%edx, %ecx
	leal	11(%r8), %r9d
	cmpb	$-51, %r9b
	jb	.LBB70_33
	movq	%rbx, %r9
	subq	%rax, %r9
	cmpq	%rcx, %r9
	jb	.LBB70_33
	movl	$127, %r11d
	shrl	%cl, %r11d
	leaq	(%r14,%rax), %rdi
	andl	%r8d, %r11d
	movl	$1, %r15d
	.p2align	4
.LBB70_25:
	movl	%r11d, %r9d
	movzbl	(%rdi,%r15), %r11d
	cmpb	$-65, %r11b
	jg	.LBB70_33
	movl	%r9d, %r10d
	shll	$6, %r10d
	andl	$63, %r11d
	orl	%r10d, %r11d
	incq	%r15
	cmpq	%r15, %rcx
	jne	.LBB70_25
	andb	$-16, %r8b
	cmpb	$-32, %r8b
	jne	.LBB70_29
	cmpl	$2048, %r10d
	jb	.LBB70_33
.LBB70_29:
	cmpl	$4, %ecx
	jne	.LBB70_31
	cmpl	$65536, %r10d
	jb	.LBB70_33
.LBB70_31:
	cmpl	$1114111, %r10d
	ja	.LBB70_33
	andl	$67108832, %r9d
	cmpl	$864, %r9d
	jne	.LBB70_20
.LBB70_33:
	leaq	.Lconst6(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB70_21:
	movq	%rsi, %rax
	addq	$48, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	popq	%r15
	retq
.LBB70_35:
	leaq	.Lconst30(%rip), %rcx
	movl	$10, %edx
	callq	gi_fault_line
.LBB70_37:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB70_36:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$081,"xr"
	.globl	gi_start
	.p2align	4
gi_start:
	.seh_proc	gi_start
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	subq	$56, %rsp
	.seh_stackalloc	56
	.seh_endprologue
	leaq	40(%rsp), %rsi
	movq	%rsi, %rcx
	callq	gi_cli
	movl	40(%rsp), %ecx
	movl	%ecx, gi_argc(%rip)
	movq	48(%rsp), %rdx
	movq	%rdx, gi_argv(%rip)
	callq	main
	movl	%eax, %edi
	movq	$0, gi_allocator(%rip)
	movq	%rsi, %rcx
	callq	gi_cli_done
	movl	%edi, %ecx
	callq	exit
	int3
	.seh_endproc

	.section	.text$082,"xr"
	.p2align	4
gi_cli:
	.seh_proc	gi_cli
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbp
	.seh_pushreg	%rbp
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$96, %rsp
	.seh_stackalloc	96
	movaps	%xmm6, 80(%rsp)
	.seh_savexmm	%xmm6, 80
	.seh_endprologue
	movq	%rcx, %rsi
	movl	$0, 76(%rsp)
	callq	GetCommandLineW
	leaq	76(%rsp), %rdx
	movq	%rax, %rcx
	callq	CommandLineToArgvW
	testq	%rax, %rax
	je	.LBB72_15
	movq	%rax, %rdi
	movslq	76(%rsp), %rax
	leaq	8(,%rax,8), %rcx
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB72_3
	callq	*(%rax)
	jmp	.LBB72_4
.LBB72_3:
	callq	malloc
.LBB72_4:
	movq	%rax, %rbx
	testq	%rax, %rax
	je	.LBB72_17
	cmpl	$0, 76(%rsp)
	jle	.LBB72_16
	xorl	%r14d, %r14d
	xorps	%xmm6, %xmm6
	.p2align	4
.LBB72_8:
	movq	(%rdi,%r14,8), %r8
	movups	%xmm6, 48(%rsp)
	movl	$0, 40(%rsp)
	movq	$0, 32(%rsp)
	movl	$65001, %ecx
	movl	$128, %edx
	movl	$-1, %r9d
	callq	WideCharToMultiByte
	testl	%eax, %eax
	je	.LBB72_14
	movl	%eax, %ebp
	movslq	%eax, %rcx
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB72_11
	callq	*(%rax)
	testq	%rax, %rax
	jne	.LBB72_13
	jmp	.LBB72_17
	.p2align	4
.LBB72_11:
	callq	malloc
	testq	%rax, %rax
	je	.LBB72_17
.LBB72_13:
	movq	%rax, (%rbx,%r14,8)
	movq	(%rdi,%r14,8), %r8
	movups	%xmm6, 48(%rsp)
	movl	%ebp, 40(%rsp)
	movq	%rax, 32(%rsp)
	movl	$65001, %ecx
	movl	$128, %edx
	movl	$-1, %r9d
	callq	WideCharToMultiByte
	testl	%eax, %eax
	je	.LBB72_14
	incq	%r14
	movslq	76(%rsp), %rax
	cmpq	%rax, %r14
	jl	.LBB72_8
.LBB72_16:
	movq	%rdi, %rcx
	callq	LocalFree
	movslq	76(%rsp), %rax
	movq	$0, (%rbx,%rax,8)
	movl	%eax, (%rsi)
	movl	$0, 4(%rsi)
	movq	%rbx, 8(%rsi)
	movq	%rsi, %rax
	movaps	80(%rsp), %xmm6
	addq	$96, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
.LBB72_14:
	leaq	.Lconst6(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB72_17:
	leaq	.Lconst2(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB72_15:
	leaq	.Lconst30(%rip), %rcx
	movl	$10, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$083,"xr"
	.p2align	4
gi_cli_done:
	.seh_proc	gi_cli_done
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movq	%rcx, %rsi
	cmpl	$0, (%rcx)
	jle	.LBB73_6
	xorl	%edi, %edi
	jmp	.LBB73_2
	.p2align	4
.LBB73_4:
	movq	8(%rsi), %rax
	movq	(%rax,%rdi,8), %rcx
	callq	free
.LBB73_5:
	incq	%rdi
	movslq	(%rsi), %rax
	cmpq	%rax, %rdi
	jge	.LBB73_6
.LBB73_2:
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB73_4
	movq	8(%rsi), %rcx
	movq	(%rcx,%rdi,8), %rcx
	callq	*24(%rax)
	jmp	.LBB73_5
.LBB73_6:
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB73_8
	movq	8(%rsi), %rcx
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	rex64	jmpq *24(%rax)
.LBB73_8:
	movq	8(%rsi), %rcx
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	jmp	free
	.seh_endproc

	.section	.text$084,"xr"
	.p2align	4
gi_load_icu:
	.seh_proc	gi_load_icu
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$48, %rsp
	.seh_stackalloc	48
	.seh_endprologue
	leaq	.Lconst31(%rip), %rcx
	xorl	%edx, %edx
	movl	$2048, %r8d
	callq	LoadLibraryExW
	testq	%rax, %rax
	je	.LBB74_2
	movq	%rax, %rsi
	leaq	.Lconst32(%rip), %rdx
	movq	%rax, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_map_open(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst33(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_map_close(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst34(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_map_lower(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst35(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_map_upper(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst36(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_map_fold(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
.LBB74_2:
	movl	$1, %eax
	addq	$48, %rsp
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$085,"xr"
	.p2align	4
gi_load_normalize:
	.seh_proc	gi_load_normalize
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$48, %rsp
	.seh_stackalloc	48
	.seh_endprologue
	leaq	.Lconst31(%rip), %rcx
	xorl	%edx, %edx
	movl	$2048, %r8d
	callq	LoadLibraryExW
	testq	%rax, %rax
	je	.LBB75_2
	movq	%rax, %rsi
	leaq	.Lconst37(%rip), %rdx
	movq	%rax, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_forms(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst38(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_forms+8(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst39(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_forms+16(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst40(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_forms+24(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst41(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_transform(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst42(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_from_utf8(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst43(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_to_utf8(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
.LBB75_2:
	movl	$1, %eax
	addq	$48, %rsp
	popq	%rsi
	retq
	.seh_endproc

	.section	.rdata$086,"dr"
.Lconst0:
	.asciz	"Overflow\n"

	.section	.rdata$087,"dr"
	.p2align	4
gi_sequence.empty:
	.quad	-1
	.quad	0
	.quad	0
	.quad	0
	.quad	-1
	.quad	1
	.quad	0
	.quad	0
	.quad	-1
	.quad	2
	.quad	0
	.quad	0
	.quad	-1
	.quad	3
	.quad	0
	.quad	0

	.section	.bss$088,"bw"
	.globl	gi_allocator
	.p2align	3
gi_allocator:
	.quad	0

	.section	.rdata$089,"dr"
.Lconst4:
	.asciz	"Expected aggregate\n"

	.section	.rdata$090,"dr"
.Lconst5:
	.asciz	"Expected Text\n"

	.section	.rdata$091,"dr"
.Lconst3:
	.asciz	"Bounds\n"

	.section	.rdata$092,"dr"
	.p2align	4
gi_text_bool.literals:
	.quad	-1
	.quad	0
	.quad	5
	.quad	5
	.asciz	"false"
	.zero	2
	.quad	-1
	.quad	0
	.quad	4
	.quad	4
	.asciz	"true\000"
	.zero	2

	.section	.rdata$093,"dr"
.Lconst21:
	.asciz	"Expected Int\n"

	.section	.rdata$094,"dr"
.Lconst22:
	.asciz	"true"

	.section	.rdata$095,"dr"
.Lconst23:
	.asciz	"false"

	.section	.rdata$096,"dr"
.Lconst24:
	.asciz	"Expected Bool\n"

	.section	.bss$097,"bw"
	.globl	gi_error_handler
	.p2align	3
gi_error_handler:
	.quad	0

	.section	.rdata$098,"dr"
.Lconst25:
	.asciz	"\n"

	.section	.rdata$099,"dr"
.Lconst27:
	.asciz	"Arity: wrong number of arguments\n"

	.section	.rdata$100,"dr"
.Lconst28:
	.asciz	"StackLimit\n"

	.section	.bss$101,"bw"
	.p2align	3
gi_floor:
	.quad	0

	.section	.bss$102,"bw"
	.p2align	2
gi_depth:
	.long	0

	.section	.bss$103,"bw"
	.p2align	4
gi_read_stdin.pending:
	.zero	1539

	.section	.bss$104,"bw"
	.p2align	3
gi_read_stdin.first:
	.quad	0

	.section	.bss$105,"bw"
	.p2align	3
gi_read_stdin.end:
	.quad	0

	.section	.rdata$106,"dr"
.Lconst29:
	.asciz	"-"

	.section	.rdata$107,"dr"
.Lconst30:
	.asciz	"ReadError\n"

	.section	.bss$108,"bw"
	.globl	gi_argc
	.p2align	2
gi_argc:
	.long	0

	.section	.bss$109,"bw"
	.globl	gi_argv
	.p2align	3
gi_argv:
	.quad	0

	.section	.rdata$110,"dr"
.Lconst1:
	.asciz	"DivideByZero\n"

	.section	.rdata$111,"dr"
.Lconst2:
	.asciz	"OutOfMemory\n"

	.section	.rdata$112,"dr"
.Lconst6:
	.asciz	"InvalidUtf8\n"

	.section	.rdata$113,"dr"
.Lconst9:
	.asciz	"Utf8Boundary\n"

	.section	.bss$114,"bw"
	.p2align	3
gi_icu_once:
	.quad	0

	.section	.bss$115,"bw"
	.p2align	3
gi_map_open:
	.quad	0

	.section	.bss$116,"bw"
	.p2align	3
gi_map_close:
	.quad	0

	.section	.bss$117,"bw"
	.p2align	3
gi_map_lower:
	.quad	0

	.section	.bss$118,"bw"
	.p2align	3
gi_map_upper:
	.quad	0

	.section	.bss$119,"bw"
	.p2align	3
gi_map_fold:
	.quad	0

	.section	.rdata$120,"dr"
.Lconst20:
	.asciz	"UnicodeError\n"

	.section	.rdata$121,"dr"
.Lconst18:
	.zero	1

	.section	.rdata$122,"dr"
.Lconst32:
	.asciz	"ucasemap_open"

	.section	.rdata$123,"dr"
.Lconst33:
	.asciz	"ucasemap_close"

	.section	.rdata$124,"dr"
.Lconst34:
	.asciz	"ucasemap_utf8ToLower"

	.section	.rdata$125,"dr"
.Lconst35:
	.asciz	"ucasemap_utf8ToUpper"

	.section	.rdata$126,"dr"
.Lconst36:
	.asciz	"ucasemap_utf8FoldCase"

	.section	.rdata$127,"dr"
	.p2align	1
.Lconst31:
	.short	105
	.short	99
	.short	117
	.short	46
	.short	100
	.short	108
	.short	108
	.short	0

	.section	.rdata$128,"dr"
	.p2align	1
.Lconst19:
	.zero	2

	.section	.bss$129,"bw"
	.p2align	3
gi_normal_once:
	.quad	0

	.section	.bss$130,"bw"
	.p2align	4
gi_forms:
	.zero	32

	.section	.bss$131,"bw"
	.p2align	3
gi_transform:
	.quad	0

	.section	.bss$132,"bw"
	.p2align	3
gi_from_utf8:
	.quad	0

	.section	.bss$133,"bw"
	.p2align	3
gi_to_utf8:
	.quad	0

	.section	.rdata$134,"dr"
.Lconst37:
	.asciz	"unorm2_getNFCInstance"

	.section	.rdata$135,"dr"
.Lconst38:
	.asciz	"unorm2_getNFDInstance"

	.section	.rdata$136,"dr"
.Lconst39:
	.asciz	"unorm2_getNFKCInstance"

	.section	.rdata$137,"dr"
.Lconst40:
	.asciz	"unorm2_getNFKDInstance"

	.section	.rdata$138,"dr"
.Lconst41:
	.asciz	"unorm2_normalize"

	.section	.rdata$139,"dr"
.Lconst42:
	.asciz	"u_strFromUTF8"

	.section	.rdata$140,"dr"
.Lconst43:
	.asciz	"u_strToUTF8"

	.section	.rdata$141,"dr"
.Lconst26:
	.asciz	"WriteError\n"
