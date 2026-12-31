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
	movq	%rdx, %r8
	leaq	1(%rdx), %rax
	cmpq	$1, %rax
	jbe	.LBB5_5
	movq	%rcx, %rax
	orq	%r8, %rax
	shrq	$32, %rax
	je	.LBB5_2
	movq	%rcx, %rax
	cqto
	idivq	%r8
	retq
.LBB5_2:
	movl	%ecx, %eax
	xorl	%edx, %edx
	divl	%r8d
	retq
.LBB5_5:
	movq	%r8, %rdx
	xorl	%r8d, %r8d
	jmp	gi_edge_divisor

	.section	.text$006,"xr"
gi_edge_divisor:
	.seh_proc	gi_edge_divisor
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	testq	%rdx, %rdx
	je	.LBB6_3
	negq	%rcx
	jo	.LBB6_4
	xorl	%eax, %eax
	testl	%r8d, %r8d
	cmoveq	%rcx, %rax
	addq	$40, %rsp
	retq
.LBB6_3:
	leaq	.Lconst1(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
.LBB6_4:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$007,"xr"
	.globl	gi_mod
	.p2align	4
gi_mod:
	movq	%rdx, %r8
	leaq	1(%rdx), %rax
	cmpq	$1, %rax
	jbe	.LBB7_5
	movq	%rcx, %rax
	orq	%r8, %rax
	shrq	$32, %rax
	je	.LBB7_2
	movq	%rcx, %rax
	cqto
	idivq	%r8
	movq	%rdx, %rax
	retq
.LBB7_2:
	movl	%ecx, %eax
	xorl	%edx, %edx
	divl	%r8d
	movl	%edx, %eax
	retq
.LBB7_5:
	movq	%r8, %rdx
	movl	$1, %r8d
	jmp	gi_edge_divisor

	.section	.text$008,"xr"
	.globl	gi_sequence
	.p2align	4
gi_sequence:
	testq	%rdx, %rdx
	sete	%al
	testq	%rcx, %rcx
	setns	%r8b
	testb	%al, %r8b
	jne	.LBB8_1
	movq	%rdx, %r8
	jmp	gi_alloc
.LBB8_1:
	shlq	$5, %rcx
	leaq	gi_sequence.empty(%rip), %rax
	addq	%rcx, %rax
	retq

	.section	.text$009,"xr"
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
	ja	.LBB9_6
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
	je	.LBB9_3
	callq	*(%rdx)
	testq	%rax, %rax
	je	.LBB9_7
.LBB9_5:
	movq	$1, (%rax)
	movq	%rbx, 8(%rax)
	movq	%rdi, 16(%rax)
	movq	%rsi, 24(%rax)
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB9_3:
	callq	malloc
	testq	%rax, %rax
	jne	.LBB9_5
.LBB9_7:
	leaq	.Lconst2(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB9_6:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$010,"xr"
	.globl	gi_empty
	.p2align	4
gi_empty:
	leaq	gi_sequence.empty+32(%rip), %rax
	retq

	.section	.text$011,"xr"
	.globl	gi_retain
	.p2align	4
gi_retain:
	.seh_proc	gi_retain
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	testq	%rcx, %rcx
	je	.LBB11_4
	movq	(%rcx), %rax
	cmpq	$-1, %rax
	je	.LBB11_4
	incq	%rax
	jo	.LBB11_5
	movq	%rax, (%rcx)
.LBB11_4:
	movq	%rcx, %rax
	addq	$40, %rsp
	retq
.LBB11_5:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$012,"xr"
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
	je	.LBB12_3
	movq	(%rcx), %rax
	cmpq	$-1, %rax
	je	.LBB12_3
	decq	%rax
	movq	%rax, (%rcx)
	je	.LBB12_7
.LBB12_3:
	xorl	%eax, %eax
	addq	$32, %rsp
	popq	%rsi
	retq
	.p2align	4
.LBB12_4:
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB12_25
	callq	*24(%rax)
.LBB12_6:
	movq	%rsi, %rcx
	testq	%rsi, %rsi
	je	.LBB12_3
.LBB12_7:
	movq	(%rcx), %rsi
	movq	8(%rcx), %rax
	testq	%rax, %rax
	js	.LBB12_26
	cmpq	$3, %rax
	je	.LBB12_11
	cmpq	$1, %rax
	jne	.LBB12_4
	movq	24(%rcx), %rax
	testq	%rax, %rax
	js	.LBB12_33
.LBB12_11:
	cmpq	$0, 16(%rcx)
	jle	.LBB12_4
	leaq	32(%rcx), %rax
	movq	%rax, %rdx
	xorl	%r8d, %r8d
	jmp	.LBB12_15
.LBB12_13:
	btq	%r8, %r9
	jae	.LBB12_16
	.p2align	4
.LBB12_14:
	incq	%r8
	addq	$16, %rdx
	cmpq	16(%rcx), %r8
	jge	.LBB12_4
.LBB12_15:
	movq	8(%rcx), %r9
	cmpq	$3, %r9
	jne	.LBB12_21
.LBB12_16:
	leaq	(%rax,%r8,8), %r9
.LBB12_17:
	movq	(%r9), %r9
	testq	%r9, %r9
	je	.LBB12_14
	movq	(%r9), %r10
	cmpq	$-1, %r10
	je	.LBB12_14
	decq	%r10
	movq	%r10, (%r9)
	jne	.LBB12_14
	movq	%rsi, (%r9)
	movq	%r9, %rsi
	jmp	.LBB12_14
	.p2align	4
.LBB12_21:
	testq	%r9, %r9
	js	.LBB12_13
	cmpq	$1, %r9
	jne	.LBB12_14
	cmpq	$0, 8(%rdx)
	movq	%rdx, %r9
	jne	.LBB12_17
	jmp	.LBB12_14
	.p2align	4
.LBB12_25:
	callq	free
	jmp	.LBB12_6
	.p2align	4
.LBB12_26:
	notq	%rax
	testq	%rax, %rax
	je	.LBB12_4
.LBB12_27:
	leaq	32(%rcx), %rdx
	jmp	.LBB12_29
	.p2align	4
.LBB12_28:
	leaq	-1(%rax), %r8
	andq	%r8, %rax
	je	.LBB12_4
.LBB12_29:
	rep	bsfq %rax, %r8
	leal	(,%r8,8), %r9d
	shll	$4, %r8d
	cmpq	$0, 8(%rcx)
	cmovsq	%r9, %r8
	movq	(%rdx,%r8), %r8
	testq	%r8, %r8
	je	.LBB12_28
	movq	(%r8), %r9
	cmpq	$-1, %r9
	je	.LBB12_28
	decq	%r9
	movq	%r9, (%r8)
	jne	.LBB12_28
	movq	%rsi, (%r8)
	movq	%r8, %rsi
	jmp	.LBB12_28
.LBB12_33:
	movq	8(%rax,%rcx), %rax
	testq	%rax, %rax
	jne	.LBB12_27
	jmp	.LBB12_4
	.seh_endproc

	.section	.text$013,"xr"
	.globl	gi_at
	.p2align	4
gi_at:
	.seh_proc	gi_at
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	cmpq	16(%rcx), %rdx
	jae	.LBB13_5
	leaq	32(%rcx), %rax
	cmpq	$1, 8(%rcx)
	je	.LBB13_2
	leaq	(%rax,%rdx,8), %rax
.LBB13_4:
	movq	(%rax), %rax
	addq	$40, %rsp
	retq
.LBB13_2:
	shlq	$4, %rdx
	addq	%rdx, %rax
	jmp	.LBB13_4
.LBB13_5:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$014,"xr"
	.globl	gi_count
	.p2align	4
gi_count:
	movq	16(%rcx), %rax
	retq

	.section	.text$015,"xr"
	.globl	gi_get
	.p2align	4
gi_get:
	.seh_proc	gi_get
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movq	8(%rcx), %rax
	testq	%rax, %rax
	je	.LBB15_6
	cmpq	16(%rcx), %rdx
	jae	.LBB15_7
	addq	$32, %rcx
	cmpq	$1, %rax
	je	.LBB15_3
	leaq	(%rcx,%rdx,8), %rcx
.LBB15_5:
	movq	(%rcx), %rax
	addq	$40, %rsp
	retq
.LBB15_3:
	shlq	$4, %rdx
	addq	%rdx, %rcx
	jmp	.LBB15_5
.LBB15_6:
	leaq	.Lconst4(%rip), %rcx
	movl	$19, %edx
	callq	gi_fault_line
.LBB15_7:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$016,"xr"
	.globl	gi_utf8
	.p2align	4
gi_utf8:
	.seh_proc	gi_utf8
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	cmpq	$0, 8(%rcx)
	jne	.LBB16_2
	addq	$32, %rcx
	movq	%rcx, %rax
	addq	$40, %rsp
	retq
.LBB16_2:
	leaq	.Lconst5(%rip), %rcx
	movl	$14, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$017,"xr"
	.globl	gi_reserve
	.p2align	4
gi_reserve:
	.seh_proc	gi_reserve
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	testq	%rdx, %rdx
	js	.LBB17_3
	cmpq	24(%rcx), %rdx
	jle	.LBB17_2
	addq	$40, %rsp
	jmp	gi_unique
.LBB17_2:
	movq	%rcx, %rax
	addq	$40, %rsp
	retq
.LBB17_3:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$018,"xr"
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
	jne	.LBB18_2
	cmpq	24(%rsi), %r14
	jle	.LBB18_26
.LBB18_2:
	cmpq	%rbx, %rdx
	setle	%cl
	movabsq	$4611686018427387903, %rdx
	cmpq	%rdx, %rbx
	setg	%dl
	orb	%cl, %dl
	jne	.LBB18_4
	cmpq	$5, %rbx
	movl	$4, %ecx
	cmovgeq	%rbx, %rcx
	addq	%rcx, %rcx
	cmpq	%r14, %rcx
	cmovgq	%rcx, %r14
.LBB18_4:
	cmpq	$1, %rax
	jne	.LBB18_9
	cmpq	$0, 24(%rsi)
	js	.LBB18_9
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
	je	.LBB18_29
	cmpq	%rdx, %r14
	ja	.LBB18_41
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
	jmp	.LBB18_31
.LBB18_9:
	movq	8(%rsi), %rcx
	movq	%rbx, %rdx
	movq	%r14, %r8
	callq	gi_alloc
	movq	%rax, %rdi
	testq	%rbx, %rbx
	je	.LBB18_11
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
.LBB18_11:
	movq	8(%rsi), %rax
	movq	%rax, %rcx
	orq	$2, %rcx
	cmpq	$3, %rcx
	jne	.LBB18_27
	testq	%rbx, %rbx
	jle	.LBB18_28
	movq	%rdi, %rax
	addq	$32, %rax
	xorl	%ecx, %ecx
	movq	%rax, %rdx
	jmp	.LBB18_16
.LBB18_14:
	btq	%rcx, %r8
	jae	.LBB18_17
	.p2align	4
.LBB18_15:
	incq	%rcx
	addq	$16, %rdx
	cmpq	%rcx, %rbx
	je	.LBB18_28
.LBB18_16:
	movq	8(%rdi), %r8
	cmpq	$3, %r8
	jne	.LBB18_22
.LBB18_17:
	leaq	(%rax,%rcx,8), %r8
.LBB18_18:
	movq	(%r8), %r8
	testq	%r8, %r8
	je	.LBB18_15
	movq	(%r8), %r9
	cmpq	$-1, %r9
	je	.LBB18_15
	incq	%r9
	jo	.LBB18_40
	movq	%r9, (%r8)
	jmp	.LBB18_15
	.p2align	4
.LBB18_22:
	testq	%r8, %r8
	js	.LBB18_14
	cmpq	$1, %r8
	jne	.LBB18_15
	cmpq	$0, 8(%rdx)
	movq	%rdx, %r8
	jne	.LBB18_18
	jmp	.LBB18_15
.LBB18_26:
	movq	%rsi, %rdi
	jmp	.LBB18_33
.LBB18_27:
	cmpq	$-2, %rax
	jle	.LBB18_34
.LBB18_28:
	movq	%rsi, %rcx
	callq	gi_drop
	jmp	.LBB18_33
.LBB18_29:
	cmpq	%rdx, %r14
	ja	.LBB18_41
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
.LBB18_31:
	movq	%rax, %rdi
	testq	%rax, %rax
	je	.LBB18_42
	movq	%r14, 24(%rdi)
.LBB18_33:
	movq	%rdi, %rax
	addq	$40, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
.LBB18_34:
	notq	%rax
	jmp	.LBB18_37
	.p2align	4
.LBB18_35:
	movq	%rdx, (%rcx)
.LBB18_36:
	leaq	-1(%rax), %rcx
	andq	%rcx, %rax
	je	.LBB18_28
.LBB18_37:
	rep	bsfq %rax, %rcx
	movq	32(%rdi,%rcx,8), %rcx
	testq	%rcx, %rcx
	je	.LBB18_36
	movq	(%rcx), %rdx
	cmpq	$-1, %rdx
	je	.LBB18_36
	incq	%rdx
	jno	.LBB18_35
.LBB18_40:
	callq	gi_overflow
.LBB18_41:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB18_42:
	leaq	.Lconst2(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$019,"xr"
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

	.section	.text$020,"xr"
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
	movq	%rdx, %rsi
	movq	16(%rcx), %rdx
	cmpq	%rdx, %rsi
	jae	.LBB20_22
	movq	%r8, %rdi
	movq	%rcx, %rbx
	movq	8(%rcx), %r14
	movq	%r14, %rax
	andq	$-2, %rax
	cmpq	$2, %rax
	jne	.LBB20_7
	cmpq	$1, (%rbx)
	je	.LBB20_4
	movq	%rbx, %rcx
	callq	gi_unique
	movq	%rax, %rbx
.LBB20_4:
	cmpq	$3, %r14
	jne	.LBB20_6
	movq	32(%rbx,%rsi,8), %rcx
	callq	gi_drop
.LBB20_6:
	movq	%rdi, 32(%rbx,%rsi,8)
	jmp	.LBB20_21
.LBB20_7:
	movq	%r9, %r15
	movq	%rbx, %rcx
	callq	gi_unique
	movq	%rax, %r14
	movq	%rax, %rbx
	movq	8(%rax), %rax
	cmpq	$3, %rax
	jne	.LBB20_9
.LBB20_8:
	movq	32(%rbx,%rsi,8), %rcx
	jmp	.LBB20_18
.LBB20_9:
	testq	%rax, %rax
	js	.LBB20_13
	cmpq	$1, %rax
	jne	.LBB20_17
	movq	%rsi, %rax
	shlq	$4, %rax
	cmpq	$0, 40(%rbx,%rax)
	je	.LBB20_17
	leaq	32(%r14), %rcx
	movq	(%rcx,%rax), %rcx
	jmp	.LBB20_18
.LBB20_13:
	btq	%rsi, %rax
	jae	.LBB20_8
.LBB20_17:
	xorl	%ecx, %ecx
.LBB20_18:
	callq	gi_drop
	addq	$32, %r14
	cmpq	$1, 8(%rbx)
	jne	.LBB20_20
	shlq	$4, %rsi
	movq	%rdi, (%r14,%rsi)
	movq	%r15, 8(%r14,%rsi)
	jmp	.LBB20_21
.LBB20_20:
	movq	%rdi, (%r14,%rsi,8)
.LBB20_21:
	movq	%rbx, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	popq	%r15
	retq
.LBB20_22:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$021,"xr"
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

	.section	.text$022,"xr"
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
	jo	.LBB22_11
	movq	%r8, %rdi
	movq	%rdx, %rbx
	cmpq	$1, (%rcx)
	jne	.LBB22_3
	cmpq	24(%rcx), %r14
	jl	.LBB22_4
.LBB22_3:
	movq	%rsi, %rdx
	callq	gi_unique
	movq	%rax, %rcx
.LBB22_4:
	testq	%r14, %r14
	jne	.LBB22_7
	cmpq	$1, 8(%rcx)
	je	.LBB22_7
	cmpq	$1, %rdi
	movl	$3, %eax
	sbbq	$0, %rax
	movq	%rax, 8(%rcx)
.LBB22_7:
	leaq	32(%rcx), %rax
	cmpq	$1, 8(%rcx)
	jne	.LBB22_9
	shlq	$4, %r14
	movq	%rbx, (%rax,%r14)
	movq	%rdi, 8(%rax,%r14)
	jmp	.LBB22_10
.LBB22_9:
	movq	%rbx, (%rax,%r14,8)
.LBB22_10:
	movq	%rsi, 16(%rcx)
	movq	%rcx, %rax
	addq	$40, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
.LBB22_11:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$023,"xr"
	.globl	gi_text_equal
	.p2align	4
gi_text_equal:
	.seh_proc	gi_text_equal
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movl	$1, %eax
	cmpq	%rdx, %rcx
	je	.LBB23_3
	movq	16(%rcx), %r8
	cmpq	16(%rdx), %r8
	jne	.LBB23_4
	addq	$32, %rdx
	addq	$32, %rcx
	callq	memcmp
	movl	%eax, %ecx
	xorl	%eax, %eax
	testl	%ecx, %ecx
	sete	%al
.LBB23_3:
	addq	$40, %rsp
	retq
.LBB23_4:
	xorl	%eax, %eax
	addq	$40, %rsp
	retq
	.seh_endproc

	.section	.text$024,"xr"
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
	je	.LBB24_45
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
	leaq	64(%rsp), %rsi
	movq	%rsi, 40(%rsp)
	movq	$0, 48(%rsp)
	movq	$8, 56(%rsp)
	leaq	40(%rsp), %rcx
	callq	gi_pair
	movl	%eax, %edi
	testl	%eax, %eax
	je	.LBB24_40
	cmpq	$0, 48(%rsp)
	je	.LBB24_40
	xorl	%r14d, %r14d
.LBB24_4:
	movq	40(%rsp), %rax
	leaq	(%r14,%r14,2), %rcx
	movq	(%rax,%rcx,8), %rdi
	movq	8(%rax,%rcx,8), %r15
	leaq	32(%rdi), %r12
	leaq	32(%r15), %r13
	movl	$1, %ebp
	xorl	%ebx, %ebx
	xorl	%esi, %esi
	jmp	.LBB24_7
	.p2align	4
.LBB24_5:
	leaq	40(%rsp), %rcx
	callq	gi_pair
	testl	%eax, %eax
	sete	%al
.LBB24_6:
	incq	%rsi
	addq	$2, %rbp
	addq	$8, %rbx
	testb	%al, %al
	jne	.LBB24_39
.LBB24_7:
	cmpq	16(%rdi), %rsi
	jge	.LBB24_38
	movq	8(%rdi), %rax
	cmpq	$3, %rax
	jne	.LBB24_10
.LBB24_9:
	movq	(%r12,%rsi,8), %rdx
	jmp	.LBB24_19
	.p2align	4
.LBB24_10:
	testq	%rax, %rax
	js	.LBB24_14
	cmpq	$1, %rax
	jne	.LBB24_18
	cmpq	$0, (%r12,%rbp,8)
	je	.LBB24_18
	movq	-8(%r12,%rbp,8), %rdx
	jmp	.LBB24_19
.LBB24_14:
	btq	%rsi, %rax
	jae	.LBB24_9
.LBB24_18:
	xorl	%edx, %edx
.LBB24_19:
	movq	8(%r15), %rcx
	cmpq	$3, %rcx
	jne	.LBB24_21
.LBB24_20:
	movq	(%r13,%rsi,8), %r8
	jmp	.LBB24_30
	.p2align	4
.LBB24_21:
	testq	%rcx, %rcx
	js	.LBB24_25
	cmpq	$1, %rcx
	jne	.LBB24_29
	cmpq	$0, (%r13,%rbp,8)
	je	.LBB24_29
	movq	-8(%r13,%rbp,8), %r8
	jmp	.LBB24_30
.LBB24_25:
	btq	%rsi, %rcx
	jae	.LBB24_20
.LBB24_29:
	xorl	%r8d, %r8d
.LBB24_30:
	movq	%rdx, %r9
	orq	%r8, %r9
	jne	.LBB24_5
	cmpq	$1, %rax
	je	.LBB24_36
	leaq	(%r12,%rbx), %rax
	cmpq	16(%r15), %rsi
	jae	.LBB24_46
.LBB24_33:
	cmpq	$1, %rcx
	je	.LBB24_37
	leaq	(%rbx,%r13), %rcx
.LBB24_35:
	movq	(%rax), %rax
	cmpq	(%rcx), %rax
	setne	%al
	jmp	.LBB24_6
.LBB24_36:
	movq	%rsi, %rax
	shlq	$4, %rax
	addq	%r12, %rax
	cmpq	16(%r15), %rsi
	jb	.LBB24_33
	jmp	.LBB24_46
.LBB24_37:
	movq	%rsi, %rcx
	shlq	$4, %rcx
	addq	%r13, %rcx
	jmp	.LBB24_35
	.p2align	4
.LBB24_38:
	incq	%r14
	movl	$1, %edi
	cmpq	48(%rsp), %r14
	leaq	64(%rsp), %rsi
	jb	.LBB24_4
	jmp	.LBB24_40
.LBB24_39:
	xorl	%edi, %edi
	leaq	64(%rsp), %rsi
.LBB24_40:
	movq	40(%rsp), %rcx
	cmpq	%rsi, %rcx
	je	.LBB24_44
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB24_43
	callq	*24(%rax)
	jmp	.LBB24_44
.LBB24_43:
	callq	free
.LBB24_44:
	movl	%edi, %eax
.LBB24_45:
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
.LBB24_46:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$025,"xr"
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
	je	.LBB25_8
	testq	%rdx, %rdx
	sete	%al
	testq	%r8, %r8
	sete	%r9b
	orb	%al, %r9b
	jne	.LBB25_7
	movq	8(%rdx), %r9
	movq	8(%r8), %r10
	testq	%r9, %r9
	je	.LBB25_9
	testq	%r10, %r10
	je	.LBB25_7
	movq	16(%rdx), %rax
	cmpq	16(%r8), %rax
	jne	.LBB25_7
	xorq	$2, %r9
	xorq	$2, %r10
	orq	%r9, %r10
	jne	.LBB25_15
	shlq	$3, %rax
	jmp	.LBB25_11
.LBB25_9:
	cmpq	%r10, %r9
	jne	.LBB25_7
	movq	16(%rdx), %rax
	cmpq	16(%r8), %rax
	jne	.LBB25_7
.LBB25_11:
	addq	$32, %r8
	addq	$32, %rdx
	movq	%rdx, %rcx
	movq	%r8, %rdx
	movq	%rax, %r8
	callq	memcmp
	testl	%eax, %eax
	sete	%dil
	jmp	.LBB25_8
.LBB25_7:
	xorl	%edi, %edi
.LBB25_8:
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
.LBB25_15:
	movl	$2654435761, %ebx
	movq	16(%rcx), %r13
	movq	%r13, %rax
	shrq	%rax
	cmpq	%rax, 8(%rcx)
	jne	.LBB25_35
	movabsq	$384307168202282326, %rax
	cmpq	%rax, %r13
	jae	.LBB25_41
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
	je	.LBB25_20
	callq	*8(%r8)
	jmp	.LBB25_21
.LBB25_20:
	callq	calloc
.LBB25_21:
	movq	%rax, (%r12)
	testq	%rax, %rax
	movq	40(%rsp), %r8
	movq	48(%rsp), %rdx
	je	.LBB25_42
	movq	%r12, %rcx
	cmpq	$0, 8(%r12)
	je	.LBB25_30
	xorl	%eax, %eax
	jmp	.LBB25_25
	.p2align	4
.LBB25_24:
	incq	%rax
	leaq	(%r11,%r11,2), %r10
	movq	%rax, 16(%r9,%r10,8)
	cmpq	8(%rcx), %rax
	jae	.LBB25_30
.LBB25_25:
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
	jmp	.LBB25_27
	.p2align	4
.LBB25_26:
	incq	%r11
.LBB25_27:
	andq	%rbp, %r11
	leaq	(%r11,%r11,2), %r15
	movq	16(%r9,%r15,8), %r15
	testq	%r15, %r15
	je	.LBB25_24
	leaq	(%r15,%r15,2), %r15
	cmpq	%r14, -24(%r9,%r15,8)
	jne	.LBB25_26
	leaq	(%r9,%r15,8), %r15
	cmpq	%r10, -16(%r15)
	jne	.LBB25_26
	jmp	.LBB25_24
.LBB25_30:
	cmpq	$8, %r13
	jbe	.LBB25_35
	movq	gi_allocator(%rip), %rax
	movq	%rsi, %rcx
	testq	%rax, %rax
	je	.LBB25_33
	callq	*24(%rax)
	jmp	.LBB25_34
.LBB25_33:
	callq	free
.LBB25_34:
	movq	40(%rsp), %r8
	movq	48(%rsp), %rdx
	movq	%r12, %rcx
.LBB25_35:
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
	jmp	.LBB25_37
	.p2align	4
.LBB25_36:
	incq	%rax
.LBB25_37:
	andq	%r10, %rax
	leaq	(%rax,%rax,2), %r11
	movq	16(%r9,%r11,8), %r11
	testq	%r11, %r11
	je	.LBB25_40
	leaq	(%r11,%r11,2), %r11
	cmpq	%rdx, -24(%r9,%r11,8)
	jne	.LBB25_36
	leaq	(%r9,%r11,8), %r11
	cmpq	%r8, -16(%r11)
	jne	.LBB25_36
	jmp	.LBB25_8
.LBB25_40:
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
	jmp	.LBB25_8
.LBB25_41:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB25_42:
	leaq	.Lconst2(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$026,"xr"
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
	je	.LBB26_15
	movq	%rcx, %r8
	xorl	%r9d, %r9d
	movl	$2, %r10d
	jmp	.LBB26_3
	.p2align	4
.LBB26_2:
	addq	%rcx, %r9
	cmpq	%rdx, %r9
	jae	.LBB26_15
.LBB26_3:
	movzbl	(%r8,%r9), %r11d
	movl	$1, %ecx
	testb	%r11b, %r11b
	jns	.LBB26_2
	cmpb	$-16, %r11b
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %r11b
	cmovbl	%r10d, %ecx
	leal	11(%r11), %esi
	xorl	%eax, %eax
	cmpb	$-51, %sil
	jb	.LBB26_16
	movq	%rdx, %rsi
	subq	%r9, %rsi
	cmpq	%rcx, %rsi
	jb	.LBB26_16
	movl	$127, %ebx
	shrl	%cl, %ebx
	leaq	(%r8,%r9), %r14
	andl	%r11d, %ebx
	movl	$1, %r15d
	.p2align	4
.LBB26_7:
	movl	%ebx, %esi
	movzbl	(%r14,%r15), %ebx
	cmpb	$-65, %bl
	jg	.LBB26_16
	movl	%esi, %edi
	shll	$6, %edi
	andl	$63, %ebx
	orl	%edi, %ebx
	incq	%r15
	cmpq	%r15, %rcx
	jne	.LBB26_7
	andb	$-16, %r11b
	cmpb	$-32, %r11b
	jne	.LBB26_11
	cmpl	$2048, %edi
	jb	.LBB26_16
.LBB26_11:
	cmpl	$4, %ecx
	jne	.LBB26_13
	cmpl	$65536, %edi
	jb	.LBB26_16
.LBB26_13:
	cmpl	$1114111, %edi
	ja	.LBB26_16
	andl	$67108832, %esi
	cmpl	$864, %esi
	jne	.LBB26_2
	jmp	.LBB26_16
.LBB26_15:
	movl	$1, %eax
.LBB26_16:
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	popq	%r15
	retq
	.seh_endproc

	.section	.text$027,"xr"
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
	je	.LBB27_1
	movq	%rcx, %rsi
	xorl	%eax, %eax
	movl	$2, %r8d
	jmp	.LBB27_3
	.p2align	4
.LBB27_4:
	addq	%rcx, %rax
	cmpq	%rdx, %rax
	jae	.LBB27_5
.LBB27_3:
	movzbl	(%rsi,%rax), %r9d
	movl	$1, %ecx
	testb	%r9b, %r9b
	jns	.LBB27_4
	cmpb	$-16, %r9b
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %r9b
	cmovbl	%r8d, %ecx
	leal	11(%r9), %r10d
	cmpb	$-51, %r10b
	jb	.LBB27_18
	movq	%rdx, %r10
	subq	%rax, %r10
	cmpq	%rcx, %r10
	jb	.LBB27_18
	movl	$127, %edi
	shrl	%cl, %edi
	leaq	(%rsi,%rax), %rbx
	andl	%r9d, %edi
	movl	$1, %r14d
	.p2align	4
.LBB27_10:
	movl	%edi, %r10d
	movzbl	(%rbx,%r14), %edi
	cmpb	$-65, %dil
	jg	.LBB27_18
	movl	%r10d, %r11d
	shll	$6, %r11d
	andl	$63, %edi
	orl	%r11d, %edi
	incq	%r14
	cmpq	%r14, %rcx
	jne	.LBB27_10
	andb	$-16, %r9b
	cmpb	$-32, %r9b
	jne	.LBB27_14
	cmpl	$2048, %r11d
	jb	.LBB27_18
.LBB27_14:
	cmpl	$4, %ecx
	jne	.LBB27_16
	cmpl	$65536, %r11d
	jb	.LBB27_18
.LBB27_16:
	cmpl	$1114111, %r11d
	ja	.LBB27_18
	andl	$67108832, %r10d
	cmpl	$864, %r10d
	jne	.LBB27_4
.LBB27_18:
	leaq	.Lconst6(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB27_5:
	testq	%rdx, %rdx
	js	.LBB27_6
	xorl	%ecx, %ecx
	movq	%rdx, %rbx
	movq	%rdx, %r8
	callq	gi_alloc
	movq	%rax, %rdi
	leaq	32(%rax), %rcx
	movq	%rsi, %rdx
	movq	%rbx, %r8
	callq	memcpy
	jmp	.LBB27_20
.LBB27_1:
	leaq	gi_sequence.empty(%rip), %rdi
.LBB27_20:
	movq	%rdi, %rax
	addq	$40, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
.LBB27_6:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.rdata$028,"dr"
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

	.section	.rdata$029,"dr"
	.p2align	4
.Lconst8:
	.quad	1
	.quad	1

	.section	.text$030,"xr"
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
	jle	.LBB28_1
	cmpq	$8, %rdx
	jae	.LBB28_5
	xorl	%r8d, %r8d
	xorl	%eax, %eax
	jmp	.LBB28_4
.LBB28_1:
	xorl	%eax, %eax
	jmp	.LBB28_9
.LBB28_5:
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
.LBB28_6:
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
	jne	.LBB28_6
	paddq	%xmm0, %xmm2
	paddq	%xmm3, %xmm1
	paddq	%xmm2, %xmm1
	pshufd	$238, %xmm1, %xmm0
	paddq	%xmm1, %xmm0
	movq	%xmm0, %rax
	jmp	.LBB28_8
.LBB28_4:
	xorl	%r9d, %r9d
	cmpb	$-64, 32(%rcx,%r8)
	setge	%r9b
	addq	%r9, %rax
	incq	%r8
.LBB28_8:
	cmpq	%r8, %rdx
	jne	.LBB28_4
.LBB28_9:
	movaps	(%rsp), %xmm6
	movaps	16(%rsp), %xmm7
	movaps	32(%rsp), %xmm8
	addq	$56, %rsp
	retq
	.seh_endproc

	.section	.text$031,"xr"
	.globl	gi_byte_at
	.p2align	4
gi_byte_at:
	.seh_proc	gi_byte_at
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	cmpq	16(%rcx), %rdx
	jae	.LBB29_2
	movzbl	32(%rcx,%rdx), %eax
	addq	$40, %rsp
	retq
.LBB29_2:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$032,"xr"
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
	jne	.LBB30_7
	cmpq	16(%rsi), %rdi
	jne	.LBB30_7
	testq	%rsi, %rsi
	je	.LBB30_3
	movq	(%rsi), %rax
	cmpq	$-1, %rax
	je	.LBB30_11
	incq	%rax
	jo	.LBB30_12
	movq	%rax, (%rsi)
	jmp	.LBB30_11
.LBB30_7:
	subq	%rbx, %rdi
	js	.LBB30_13
	jne	.LBB30_10
	leaq	gi_sequence.empty(%rip), %rsi
	jmp	.LBB30_11
.LBB30_10:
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
.LBB30_11:
	movq	%rsi, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB30_3:
	xorl	%esi, %esi
	jmp	.LBB30_11
.LBB30_13:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB30_12:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$033,"xr"
	.p2align	4
gi_check_slice:
	.seh_proc	gi_check_slice
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	testq	%rdx, %rdx
	js	.LBB31_10
	cmpq	%r8, %rdx
	jg	.LBB31_10
	movq	16(%rcx), %rax
	cmpq	%rax, %r8
	jg	.LBB31_10
	cmpq	%rax, %rdx
	ja	.LBB31_10
	jge	.LBB31_6
	cmpb	$-65, 32(%rcx,%rdx)
	jle	.LBB31_11
.LBB31_6:
	cmpq	%rax, %r8
	ja	.LBB31_10
	jge	.LBB31_9
	cmpb	$-65, 32(%rcx,%r8)
	jle	.LBB31_11
.LBB31_9:
	addq	$40, %rsp
	retq
.LBB31_10:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB31_11:
	leaq	.Lconst9(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$034,"xr"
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
	je	.LBB32_1
	movq	%rdx, %rsi
	movq	16(%rcx), %r12
	testq	%r12, %r12
	je	.LBB32_3
	movq	%r12, %rbx
	addq	%rdi, %rbx
	jo	.LBB32_11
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
	jmp	.LBB32_10
.LBB32_1:
	movq	%rcx, %rsi
	jmp	.LBB32_10
.LBB32_3:
	testq	%rsi, %rsi
	je	.LBB32_7
	movq	(%rsi), %rax
	cmpq	$-1, %rax
	je	.LBB32_7
	incq	%rax
	jo	.LBB32_11
	movq	%rax, (%rsi)
.LBB32_7:
	callq	gi_drop
.LBB32_10:
	movq	%rsi, %rax
	addq	$40, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB32_11:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$035,"xr"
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
	je	.LBB33_7
	testq	%rbx, %rbx
	jne	.LBB33_3
	cmpq	16(%rdi), %r15
	jne	.LBB33_3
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
.LBB33_3:
	movq	16(%rsi), %r13
	movq	%r13, %r12
	addq	%r14, %r12
	jo	.LBB33_9
	movq	%r12, %rdx
	cmpq	24(%rsi), %r12
	jle	.LBB33_6
	movq	16(%rdi), %rax
	cmpq	$96, %rax
	movl	$96, %edx
	cmovlq	%rax, %rdx
	cmpq	%r12, %rdx
	cmovleq	%r12, %rdx
.LBB33_6:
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
.LBB33_7:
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
.LBB33_9:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$036,"xr"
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
.LBB34_1:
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
	ja	.LBB34_1
	testq	%rcx, %rcx
	js	.LBB34_4
	incq	%r9
	cmpq	$25, %r9
	jge	.LBB34_10
.LBB34_6:
	cmpq	$24, %r9
	jne	.LBB34_8
	leaq	gi_sequence.empty(%rip), %rax
	jmp	.LBB34_9
.LBB34_8:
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
.LBB34_9:
	addq	$64, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB34_4:
	movb	$45, 32(%rsp,%r9)
	cmpq	$25, %r9
	jl	.LBB34_6
.LBB34_10:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$037,"xr"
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
.LBB35_1:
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
	ja	.LBB35_1
	testq	%r8, %r8
	js	.LBB35_4
	incq	%r10
	jmp	.LBB35_5
.LBB35_4:
	movb	$45, (%r10)
.LBB35_5:
	movq	%rsi, %rdi
	subq	%r10, %rdi
	movq	16(%rcx), %r15
	movq	%r15, %rbx
	addq	%rdi, %rbx
	jo	.LBB35_7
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
.LBB35_7:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$038,"xr"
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

	.section	.text$039,"xr"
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
	js	.LBB37_15
	movq	%rdx, %rsi
	movq	16(%rcx), %rdi
	cmpq	$1, %rdx
	setne	%al
	testq	%rdi, %rdi
	setne	%dl
	testb	%dl, %al
	je	.LBB37_2
	imulq	%rdi, %rsi
	jo	.LBB37_16
	testq	%rsi, %rsi
	je	.LBB37_9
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
	jge	.LBB37_13
	.p2align	4
.LBB37_11:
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
	jl	.LBB37_11
.LBB37_13:
	movq	%rbx, %rcx
	jmp	.LBB37_14
.LBB37_2:
	testq	%rcx, %rcx
	je	.LBB37_3
	movq	(%rcx), %rax
	cmpq	$-1, %rax
	je	.LBB37_14
	incq	%rax
	jo	.LBB37_16
	movq	%rax, (%rcx)
	jmp	.LBB37_14
.LBB37_3:
	xorl	%ecx, %ecx
	jmp	.LBB37_14
.LBB37_9:
	leaq	gi_sequence.empty(%rip), %rcx
.LBB37_14:
	movq	%rcx, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	popq	%r15
	retq
.LBB37_15:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB37_16:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$040,"xr"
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
	je	.LBB38_1
	movq	%rcx, %rsi
	cmpq	$1, %r13
	jne	.LBB38_8
	movq	32(%rsi), %r14
	testq	%r14, %r14
	je	.LBB38_4
	movq	(%r14), %rax
	cmpq	$-1, %rax
	je	.LBB38_32
	incq	%rax
	jo	.LBB38_33
	movq	%rax, (%r14)
	jmp	.LBB38_32
.LBB38_1:
	leaq	gi_sequence.empty(%rip), %r14
	jmp	.LBB38_32
.LBB38_8:
	movq	40(%rsp), %rax
	movq	16(%rax), %rbx
	leaq	-1(%r13), %rdx
	imulq	%rbx, %rdx
	jo	.LBB38_33
	testq	%r13, %r13
	jle	.LBB38_15
	movq	8(%rsi), %rax
	leaq	32(%rsi), %rcx
	xorl	%r8d, %r8d
	movq	%rcx, %r9
	movq	%r13, %r10
	.p2align	4
.LBB38_11:
	movq	%r9, %r11
	cmpq	$1, %rax
	je	.LBB38_12
.LBB38_13:
	movq	(%r11), %r11
	addq	16(%r11), %rdx
	jo	.LBB38_33
	incq	%r8
	addq	$8, %r9
	decq	%r10
	jne	.LBB38_11
	jmp	.LBB38_15
.LBB38_12:
	movq	%r8, %r11
	shlq	$4, %r11
	addq	%rcx, %r11
	jmp	.LBB38_13
.LBB38_15:
	testq	%rdx, %rdx
	je	.LBB38_16
	xorl	%ecx, %ecx
	movq	%rdx, %r8
	callq	gi_alloc
	movq	%rax, %r14
	testq	%r13, %r13
	jg	.LBB38_19
	jmp	.LBB38_32
.LBB38_4:
	xorl	%r14d, %r14d
	jmp	.LBB38_32
.LBB38_16:
	leaq	gi_sequence.empty(%rip), %r14
	testq	%r13, %r13
	jle	.LBB38_32
.LBB38_19:
	cmpq	$0, 16(%rsi)
	je	.LBB38_34
	leaq	32(%r14), %r15
	leaq	32(%rsi), %rdi
	movq	(%rdi), %rdx
	movq	16(%rdx), %r12
	testq	%r12, %r12
	je	.LBB38_22
	addq	$32, %rdx
	movq	%r15, %rcx
	movq	%r12, %r8
	callq	memcpy
	addq	%r12, %r15
.LBB38_22:
	cmpq	$1, %r13
	jne	.LBB38_23
.LBB38_32:
	movq	%r14, %rax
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
.LBB38_23:
	addq	$32, 40(%rsp)
	movq	%rdi, 48(%rsp)
	leaq	8(%rdi), %rbp
	movl	$1, %edi
	jmp	.LBB38_24
	.p2align	4
.LBB38_31:
	incq	%rdi
	addq	$8, %rbp
	cmpq	%rdi, %r13
	je	.LBB38_32
.LBB38_24:
	testq	%rbx, %rbx
	je	.LBB38_26
	movq	%r15, %rcx
	movq	40(%rsp), %rdx
	movq	%rbx, %r8
	callq	memcpy
	addq	%rbx, %r15
.LBB38_26:
	cmpq	16(%rsi), %rdi
	jae	.LBB38_34
	cmpq	$1, 8(%rsi)
	movq	%rbp, %rax
	je	.LBB38_28
.LBB38_29:
	movq	(%rax), %rdx
	movq	16(%rdx), %r12
	testq	%r12, %r12
	je	.LBB38_31
	addq	$32, %rdx
	movq	%r15, %rcx
	movq	%r12, %r8
	callq	memcpy
	addq	%r12, %r15
	jmp	.LBB38_31
.LBB38_28:
	movq	%rdi, %rax
	shlq	$4, %rax
	addq	48(%rsp), %rax
	jmp	.LBB38_29
.LBB38_33:
	callq	gi_overflow
.LBB38_34:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$041,"xr"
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
	je	.LBB39_1
	leaq	32(%rax), %r9
	xorl	%edx, %edx
	movabsq	$4294983168, %r10
	movl	$2, %r11d
	jmp	.LBB39_3
	.p2align	4
.LBB39_27:
	addq	%rcx, %rdx
	cmpq	%r8, %rdx
	jae	.LBB39_28
.LBB39_3:
	movzbl	(%r9,%rdx), %edi
	movl	$1, %ecx
	testb	%dil, %dil
	js	.LBB39_5
	movl	%edi, %esi
	jmp	.LBB39_16
	.p2align	4
.LBB39_5:
	cmpb	$-16, %dil
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %dil
	cmovbl	%r11d, %ecx
	leal	11(%rdi), %esi
	cmpb	$-51, %sil
	jb	.LBB39_57
	movq	%r8, %rsi
	subq	%rdx, %rsi
	cmpq	%rcx, %rsi
	jb	.LBB39_57
	movl	$127, %esi
	shrl	%cl, %esi
	leaq	(%r9,%rdx), %r14
	andl	%edi, %esi
	movl	$1, %r15d
	.p2align	4
.LBB39_8:
	movl	%esi, %ebx
	movzbl	(%r14,%r15), %esi
	cmpb	$-65, %sil
	jg	.LBB39_57
	movl	%ebx, %ebp
	shll	$6, %ebp
	andl	$63, %esi
	orl	%ebp, %esi
	incq	%r15
	cmpq	%r15, %rcx
	jne	.LBB39_8
	andb	$-16, %dil
	cmpb	$-32, %dil
	jne	.LBB39_12
	cmpl	$2048, %ebp
	jb	.LBB39_57
.LBB39_12:
	cmpl	$4, %ecx
	jne	.LBB39_14
	cmpl	$65536, %ebp
	jb	.LBB39_57
.LBB39_14:
	cmpl	$1114111, %ebp
	ja	.LBB39_57
	andl	$67108832, %ebx
	cmpl	$864, %ebx
	je	.LBB39_57
.LBB39_16:
	cmpl	$132, %esi
	jg	.LBB39_19
	cmpl	$32, %esi
	ja	.LBB39_22
	movl	%esi, %edi
	btq	%rdi, %r10
	jb	.LBB39_27
	jmp	.LBB39_22
	.p2align	4
.LBB39_19:
	cmpl	$133, %esi
	je	.LBB39_27
	cmpl	$160, %esi
	je	.LBB39_27
	cmpl	$5760, %esi
	je	.LBB39_27
.LBB39_22:
	cmpl	$12288, %esi
	je	.LBB39_27
	cmpl	$8287, %esi
	je	.LBB39_27
	cmpl	$8239, %esi
	je	.LBB39_27
	leal	-8192(%rsi), %edi
	cmpl	$11, %edi
	jb	.LBB39_27
	andl	$2097150, %esi
	cmpl	$8232, %esi
	je	.LBB39_27
.LBB39_28:
	cmpq	%rdx, %r8
	jbe	.LBB39_56
	movl	$2, %r11d
	jmp	.LBB39_30
.LBB39_54:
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
	jne	.LBB39_55
	.p2align	4
.LBB39_50:
	cmpq	%rdx, %r8
	jbe	.LBB39_56
.LBB39_30:
	movq	%r8, %rsi
	leaq	-1(%r8), %rcx
	cmpq	%rcx, %rdx
	movq	%rcx, %r8
	cmovbq	%rdx, %r8
	jae	.LBB39_33
	.p2align	4
.LBB39_31:
	movzbl	(%r9,%rcx), %ebx
	cmpb	$-64, %bl
	jge	.LBB39_34
	decq	%rcx
	cmpq	%rdx, %rcx
	ja	.LBB39_31
.LBB39_33:
	movzbl	(%r9,%r8), %ebx
	jmp	.LBB39_35
	.p2align	4
.LBB39_34:
	movq	%rcx, %r8
.LBB39_35:
	movzbl	%bl, %edi
	testb	%dil, %dil
	jns	.LBB39_47
	cmpb	$-16, %bl
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %bl
	cmovbl	%r11d, %ecx
	leal	11(%rbx), %ebp
	cmpb	$-51, %bpl
	jb	.LBB39_57
	movq	%rsi, %r14
	subq	%r8, %r14
	cmpq	%rcx, %r14
	jb	.LBB39_57
	movl	$127, %ebp
	shrl	%cl, %ebp
	leaq	(%r9,%r8), %r15
	andl	%edi, %ebp
	movl	$1, %r12d
	movl	%ebp, %edi
	.p2align	4
.LBB39_39:
	movl	%edi, %ebp
	movzbl	(%r15,%r12), %edi
	cmpb	$-65, %dil
	jg	.LBB39_57
	movl	%ebp, %r14d
	shll	$6, %r14d
	andl	$63, %edi
	orl	%r14d, %edi
	incq	%r12
	cmpq	%r12, %rcx
	jne	.LBB39_39
	andb	$-16, %bl
	cmpb	$-32, %bl
	jne	.LBB39_43
	cmpl	$2048, %r14d
	jb	.LBB39_57
.LBB39_43:
	cmpl	$4, %ecx
	jne	.LBB39_45
	cmpl	$65536, %r14d
	jb	.LBB39_57
.LBB39_45:
	cmpl	$1114111, %r14d
	ja	.LBB39_57
	andl	$67108832, %ebp
	cmpl	$864, %ebp
	je	.LBB39_57
.LBB39_47:
	cmpl	$132, %edi
	jg	.LBB39_51
	cmpl	$32, %edi
	ja	.LBB39_54
	movl	%edi, %ecx
	btq	%rcx, %r10
	jb	.LBB39_50
	jmp	.LBB39_54
	.p2align	4
.LBB39_51:
	cmpl	$133, %edi
	je	.LBB39_50
	cmpl	$160, %edi
	je	.LBB39_50
	cmpl	$5760, %edi
	je	.LBB39_50
	jmp	.LBB39_54
.LBB39_1:
	xorl	%edx, %edx
	xorl	%r8d, %r8d
.LBB39_56:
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
.LBB39_55:
	movq	%rsi, %r8
	jmp	.LBB39_56
.LBB39_57:
	leaq	.Lconst6(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$042,"xr"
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
	js	.LBB40_6
	movq	16(%rcx), %rsi
	movq	%rsi, %rax
	subq	%rdx, %rax
	jle	.LBB40_5
	cmpq	$255, %r8
	jbe	.LBB40_4
	movq	%rsi, %rdx
	jmp	.LBB40_5
.LBB40_4:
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
.LBB40_5:
	movq	%rdx, %rax
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	retq
.LBB40_6:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$043,"xr"
	.globl	gi_text_find_from
	.p2align	4
gi_text_find_from:
	.seh_proc	gi_text_find_from
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%rdx, %rax
	movq	16(%rcx), %rdx
	subq	%r8, %rdx
	jb	.LBB41_13
	jle	.LBB41_3
	cmpb	$-65, 32(%rcx,%r8)
	jle	.LBB41_14
.LBB41_3:
	movq	16(%rax), %r9
	cmpq	$1, %r9
	sete	%r10b
	cmpq	$16, %rdx
	setge	%r11b
	andb	%r10b, %r11b
	addq	$32, %rax
	cmpb	$1, %r11b
	jne	.LBB41_11
	movzbl	(%rax), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm0
	movdqu	32(%rcx,%r8), %xmm1
	pcmpeqb	%xmm0, %xmm1
	pmovmskb	%xmm1, %r9d
	testl	%r9d, %r9d
	je	.LBB41_6
	xorl	%eax, %eax
	jmp	.LBB41_10
.LBB41_11:
	movq	%r8, %rdx
	movq	%r8, %rsi
	movq	%rax, %r8
	callq	gi_find_text
	addq	%rax, %rsi
	testq	%rax, %rax
	movq	$-1, %rax
	cmovnsq	%rsi, %rax
	jmp	.LBB41_12
.LBB41_6:
	addq	%r8, %rcx
	addq	$32, %rcx
	addq	$-16, %rdx
	xorl	%eax, %eax
	.p2align	4
.LBB41_7:
	cmpq	%rdx, %rax
	je	.LBB41_8
	addq	$16, %rax
	cmpq	%rdx, %rax
	cmovaeq	%rdx, %rax
	movdqu	(%rcx,%rax), %xmm1
	pcmpeqb	%xmm0, %xmm1
	pmovmskb	%xmm1, %r9d
	testl	%r9d, %r9d
	je	.LBB41_7
.LBB41_10:
	rep	bsfl %r9d, %ecx
	movzwl	%cx, %ecx
	addq	%rax, %rcx
	addq	%rcx, %r8
	testq	%rcx, %rcx
	movq	$-1, %rax
	cmovnsq	%r8, %rax
.LBB41_12:
	addq	$32, %rsp
	popq	%rsi
	retq
.LBB41_8:
	movq	$-1, %rax
	jmp	.LBB41_12
.LBB41_13:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB41_14:
	leaq	.Lconst9(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$044,"xr"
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
	je	.LBB42_1
	movq	%r9, %rsi
	movq	16(%rcx), %r12
	subq	%rdx, %r12
	subq	%r9, %r12
	jae	.LBB42_3
.LBB42_50:
	movq	$-1, %r14
	jmp	.LBB42_51
.LBB42_1:
	xorl	%r14d, %r14d
.LBB42_51:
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
.LBB42_3:
	movq	%r8, %rdi
	leaq	(%rcx,%rdx), %r15
	addq	$32, %r15
	cmpq	$33, %rsi
	jb	.LBB42_34
	cmpq	$65, %r12
	jb	.LBB42_34
	movl	$1, %r10d
	xorl	%ecx, %ecx
	xorl	%eax, %eax
	movl	$1, %r8d
	movl	$1, %r13d
	xorl	%edx, %edx
	jmp	.LBB42_6
	.p2align	4
.LBB42_7:
	incq	%rdx
	cmpq	%r13, %rdx
	cmoveq	%rcx, %rdx
	movl	$0, %r9d
	cmoveq	%r13, %r9
	addq	%r8, %r9
.LBB42_11:
	leaq	(%r9,%rdx), %r10
	movq	%r9, %r8
	cmpq	%rsi, %r10
	jae	.LBB42_12
.LBB42_6:
	leaq	(%rdi,%rax), %r9
	movzbl	(%rdx,%r9), %r11d
	movzbl	(%rdi,%r10), %r10d
	cmpb	%r10b, %r11b
	je	.LBB42_7
	leaq	1(%r8), %r9
	cmpb	%r10b, %r11b
	jbe	.LBB42_9
	addq	%rdx, %r9
	movq	%r9, %r13
	subq	%rax, %r13
	xorl	%edx, %edx
	jmp	.LBB42_11
	.p2align	4
.LBB42_9:
	movl	$1, %r13d
	xorl	%edx, %edx
	movq	%r8, %rax
	jmp	.LBB42_11
.LBB42_34:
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
	ja	.LBB42_45
	movdqu	(%r15), %xmm0
	movdqu	-1(%r15,%rsi), %xmm1
	pcmpeqb	%xmm7, %xmm1
	pcmpeqb	%xmm6, %xmm0
	pand	%xmm1, %xmm0
	pmovmskb	%xmm0, %r13d
	cmpq	$2, %rsi
	ja	.LBB42_38
	testw	%r13w, %r13w
	je	.LBB42_38
	xorl	%r12d, %r12d
.LBB42_44:
	rep	bsfl %r13d, %r14d
	addq	%r12, %r14
	jmp	.LBB42_51
.LBB42_12:
	movl	$1, %r11d
	xorl	%ecx, %ecx
	xorl	%ebx, %ebx
	movl	$1, %r9d
	movl	$1, %edx
	xorl	%r8d, %r8d
	jmp	.LBB42_13
	.p2align	4
.LBB42_14:
	incq	%r8
	cmpq	%rdx, %r8
	cmoveq	%rcx, %r8
	movl	$0, %r10d
	cmoveq	%rdx, %r10
	addq	%r9, %r10
.LBB42_18:
	leaq	(%r10,%r8), %r11
	movq	%r10, %r9
	cmpq	%rsi, %r11
	jae	.LBB42_19
.LBB42_13:
	leaq	(%rdi,%rbx), %r10
	movzbl	(%r8,%r10), %ebp
	movzbl	(%rdi,%r11), %r11d
	cmpb	%r11b, %bpl
	je	.LBB42_14
	leaq	1(%r9), %r10
	cmpb	%r11b, %bpl
	jae	.LBB42_16
	addq	%r8, %r10
	movq	%r10, %rdx
	subq	%rbx, %rdx
	xorl	%r8d, %r8d
	jmp	.LBB42_18
	.p2align	4
.LBB42_16:
	movl	$1, %edx
	xorl	%r8d, %r8d
	movq	%r9, %rbx
	jmp	.LBB42_18
.LBB42_19:
	cmpq	%rbx, %rax
	cmovbq	%rdx, %r13
	cmovaq	%rax, %rbx
	movq	%rsi, %rbp
	subq	%r13, %rbp
	cmpq	%rbp, %rbx
	ja	.LBB42_21
	leaq	(%rdi,%r13), %rdx
	movq	%rdi, %rcx
	movq	%rbx, %r8
	callq	memcmp
	testl	%eax, %eax
	je	.LBB42_22
.LBB42_21:
	movq	%rsi, %rax
	subq	%rbx, %rax
	leaq	1(%rax), %r13
	cmpq	%rax, %rbx
	cmovaq	%rbx, %r13
	xorl	%ebp, %ebp
.LBB42_22:
	leaq	-1(%r15), %rax
	movl	$1, %ecx
	subq	%rbx, %rcx
	xorl	%edx, %edx
	xorl	%r14d, %r14d
.LBB42_23:
	cmpq	%rdx, %rbx
	movq	%rdx, %r8
	cmovaq	%rbx, %r8
	cmpq	%rsi, %r8
	jae	.LBB42_27
	leaq	(%r15,%r14), %r9
	.p2align	4
.LBB42_25:
	movzbl	(%r9,%r8), %r10d
	cmpb	(%rdi,%r8), %r10b
	jne	.LBB42_29
	incq	%r8
	cmpq	%r8, %rsi
	jne	.LBB42_25
.LBB42_27:
	cmpq	%rdx, %rbx
	jbe	.LBB42_51
	leaq	(%rax,%r14), %r8
	movq	%rbx, %r9
	.p2align	4
.LBB42_31:
	movzbl	(%r8,%r9), %r10d
	cmpb	-1(%rdi,%r9), %r10b
	jne	.LBB42_32
	decq	%r9
	cmpq	%rdx, %r9
	ja	.LBB42_31
	jmp	.LBB42_51
.LBB42_32:
	movq	%r13, %r8
	movq	%rbp, %rdx
	jmp	.LBB42_33
.LBB42_29:
	addq	%rcx, %r8
	xorl	%edx, %edx
.LBB42_33:
	addq	%r8, %r14
	cmpq	%r12, %r14
	jbe	.LBB42_23
	jmp	.LBB42_50
.LBB42_45:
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
	je	.LBB42_50
	leaq	-2(%rsi), %rbx
	incq	%rdi
	incq	%r15
	.p2align	4
.LBB42_47:
	rep	bsfl %r12d, %r14d
	cmpq	$3, %rsi
	jb	.LBB42_51
	leaq	(%r15,%r14), %rcx
	movq	%rdi, %rdx
	movq	%rbx, %r8
	callq	memcmp
	testl	%eax, %eax
	je	.LBB42_51
	leal	-1(%r12), %eax
	andl	%r12d, %eax
	movl	%eax, %r12d
	jne	.LBB42_47
	jmp	.LBB42_50
.LBB42_38:
	leaq	1(%r15), %rbp
	leaq	-2(%rsi), %rbx
	incq	%rdi
	xorl	%r12d, %r12d
	movq	%rcx, 40(%rsp)
	.p2align	4
.LBB42_39:
	testl	%r13d, %r13d
	je	.LBB42_41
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
	jne	.LBB42_39
	jmp	.LBB42_51
.LBB42_41:
	movq	40(%rsp), %rcx
	cmpq	%rcx, %r12
	je	.LBB42_50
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
	ja	.LBB42_39
	testw	%r13w, %r13w
	je	.LBB42_39
	jmp	.LBB42_44
	.seh_endproc

	.section	.text$045,"xr"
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
	je	.LBB43_2
	xorl	%eax, %eax
	addq	$40, %rsp
	retq
.LBB43_2:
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

	.section	.text$046,"xr"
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

	.section	.text$047,"xr"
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
	jle	.LBB45_1
	movq	%rdx, %rsi
	movq	%rcx, %rdi
	movl	$2, %ecx
	movq	%rdi, %rdx
	movq	%rdi, %r8
	callq	gi_alloc
	cmpq	$4, %rdi
	jae	.LBB45_5
	xorl	%ecx, %ecx
	jmp	.LBB45_4
.LBB45_1:
	leaq	gi_sequence.empty+64(%rip), %rax
	jmp	.LBB45_8
.LBB45_5:
	movabsq	$9223372036854775804, %rcx
	andq	%rdi, %rcx
	movq	%rsi, %xmm0
	pshufd	$68, %xmm0, %xmm0
	xorl	%edx, %edx
	.p2align	4
.LBB45_6:
	movdqu	%xmm0, 32(%rax,%rdx,8)
	movdqu	%xmm0, 48(%rax,%rdx,8)
	addq	$4, %rdx
	cmpq	%rdx, %rcx
	jne	.LBB45_6
	jmp	.LBB45_7
.LBB45_4:
	movq	%rsi, 32(%rax,%rcx,8)
	incq	%rcx
.LBB45_7:
	cmpq	%rcx, %rdi
	jne	.LBB45_4
.LBB45_8:
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	retq
	.seh_endproc

	.section	.rdata$048,"dr"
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

	.section	.rdata$049,"dr"
	.p2align	4
.Lconst11:
	.quad	2
	.quad	2

	.section	.rdata$050,"dr"
	.p2align	4
.Lconst12:
	.quad	4
	.quad	4

	.section	.text$051,"xr"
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
	jle	.LBB46_1
	movq	%rcx, %rsi
	movl	$2, %ecx
	movq	%rsi, %rdx
	movq	%rsi, %r8
	callq	gi_alloc
	cmpq	$4, %rsi
	jae	.LBB46_5
	xorl	%ecx, %ecx
	jmp	.LBB46_4
.LBB46_1:
	leaq	gi_sequence.empty+64(%rip), %rax
	jmp	.LBB46_8
.LBB46_5:
	movabsq	$9223372036854775804, %rcx
	andq	%rsi, %rcx
	movdqa	.Lconst10(%rip), %xmm0
	xorl	%edx, %edx
	movdqa	.Lconst11(%rip), %xmm1
	movdqa	.Lconst12(%rip), %xmm2
	.p2align	4
.LBB46_6:
	movdqa	%xmm0, %xmm3
	paddq	%xmm1, %xmm3
	movdqu	%xmm0, 32(%rax,%rdx,8)
	movdqu	%xmm3, 48(%rax,%rdx,8)
	addq	$4, %rdx
	paddq	%xmm2, %xmm0
	cmpq	%rdx, %rcx
	jne	.LBB46_6
	jmp	.LBB46_7
.LBB46_4:
	movq	%rcx, 32(%rax,%rcx,8)
	incq	%rcx
.LBB46_7:
	cmpq	%rcx, %rsi
	jne	.LBB46_4
.LBB46_8:
	addq	$32, %rsp
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$052,"xr"
	.globl	gi_filter_count
	.p2align	4
gi_filter_count:
	movl	$1, %r9d
	jmp	gi_filter_scan

	.section	.text$053,"xr"
	.p2align	4
gi_filter_scan:
	.seh_proc	gi_filter_scan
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
	subq	$1160, %rsp
	.seh_stackalloc	1160
	movdqa	%xmm7, 1136(%rsp)
	.seh_savexmm	%xmm7, 1136
	movdqa	%xmm6, 1120(%rsp)
	.seh_savexmm	%xmm6, 1120
	.seh_endprologue
	movq	%rdx, %r14
	testq	%r8, %r8
	movq	%rcx, %rax
	cmovneq	%r8, %rax
	movq	16(%rax), %rsi
	movq	16(%rdx), %r12
	movq	%r8, %rax
	orq	%r12, %rax
	je	.LBB48_4
	movq	%r8, %rbx
	movq	%rcx, %rdx
	addq	$32, %r14
	testq	%r12, %r12
	je	.LBB48_8
	movzbl	(%r14), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm6
	movzbl	-1(%r14,%r12), %eax
	testq	%rbx, %rbx
	jne	.LBB48_3
	jmp	.LBB48_9
.LBB48_4:
	testl	%r9d, %r9d
	jne	.LBB48_75
	testq	%rsi, %rsi
	jle	.LBB48_68
	movl	$2, %ecx
	movq	%rsi, %rdx
	movq	%rsi, %r8
	callq	gi_alloc
	cmpq	$4, %rsi
	jae	.LBB48_69
	xorl	%ecx, %ecx
	jmp	.LBB48_73
.LBB48_8:
	pxor	%xmm6, %xmm6
	xorl	%eax, %eax
	testq	%rbx, %rbx
	jne	.LBB48_3
.LBB48_9:
	cmpq	$3, 8(%rdx)
	jne	.LBB48_3
	leaq	32(%rdx), %rdi
	testq	%rsi, %rsi
	jg	.LBB48_13
.LBB48_11:
	xorl	%esi, %esi
	testl	%r9d, %r9d
	leaq	gi_sequence.empty+64(%rip), %rax
	cmoveq	%rax, %rsi
	jmp	.LBB48_75
.LBB48_3:
	xorl	%edi, %edi
	testq	%rsi, %rsi
	jle	.LBB48_11
.LBB48_13:
	movl	%r9d, 60(%rsp)
	movzbl	%al, %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm7
	leaq	32(%rbx), %rax
	movq	%rax, 72(%rsp)
	leaq	32(%rdx), %rax
	movq	%rax, 64(%rsp)
	leaq	-1(%r12), %rax
	movq	%rax, 88(%rsp)
	leaq	-2(%r12), %r13
	cmpq	$256, %rsi
	movl	$256, %eax
	cmovbq	%rsi, %rax
	movq	%rax, 80(%rsp)
	movq	$0, 32(%rsp)
	xorl	%ebp, %ebp
	xorl	%r8d, %r8d
	movq	%rdx, 40(%rsp)
.LBB48_14:
	movq	%r8, 48(%rsp)
	jmp	.LBB48_17
	.p2align	4
.LBB48_15:
	movq	40(%rsp), %rdx
	movq	48(%rsp), %r8
.LBB48_16:
	incq	%rbp
	cmpq	%rsi, %rbp
	je	.LBB48_64
.LBB48_17:
	movq	%rbp, %r15
	testq	%rbx, %rbx
	je	.LBB48_22
	cmpq	16(%rbx), %rbp
	jae	.LBB48_77
	cmpq	$1, 8(%rbx)
	je	.LBB48_50
	movq	72(%rsp), %rax
	leaq	(%rax,%rbp,8), %rax
.LBB48_21:
	movq	(%rax), %r15
.LBB48_22:
	testq	%rdi, %rdi
	je	.LBB48_24
	leaq	(%rdi,%rbp,8), %rax
	jmp	.LBB48_27
	.p2align	4
.LBB48_24:
	cmpq	16(%rdx), %r15
	jae	.LBB48_77
	cmpq	$1, 8(%rdx)
	je	.LBB48_51
	movq	64(%rsp), %rax
	leaq	(%rax,%r15,8), %rax
.LBB48_27:
	movq	(%rax), %rcx
	movq	16(%rcx), %rax
	subq	%r12, %rax
	jb	.LBB48_16
	cmpq	$7, 88(%rsp)
	ja	.LBB48_47
	cmpq	$15, %rax
	jb	.LBB48_47
	addq	$32, %rcx
	addq	$-15, %rax
	xorl	%r11d, %r11d
	jmp	.LBB48_32
	.p2align	4
.LBB48_31:
	movq	%rdx, %r11
.LBB48_32:
	leaq	16(%r11), %r8
	cmpq	%rax, %r8
	movq	%rax, %rdx
	cmovbq	%r8, %rdx
	leaq	(%rcx,%r11), %r10
	leaq	(%rcx,%rdx), %r9
	movdqu	(%rcx,%r11), %xmm0
	movdqu	(%rcx,%rdx), %xmm1
	cmpq	$2, %r12
	jb	.LBB48_34
	pcmpeqb	%xmm6, %xmm1
	pcmpeqb	%xmm6, %xmm0
	movdqu	-1(%r10,%r12), %xmm2
	pcmpeqb	%xmm7, %xmm2
	pand	%xmm2, %xmm0
	movdqu	-1(%r9,%r12), %xmm2
	pcmpeqb	%xmm7, %xmm2
	pand	%xmm2, %xmm1
	jmp	.LBB48_35
	.p2align	4
.LBB48_34:
	pcmpeqb	%xmm6, %xmm0
	pcmpeqb	%xmm6, %xmm1
.LBB48_35:
	movdqa	%xmm0, %xmm2
	por	%xmm1, %xmm2
	psllw	$7, %xmm2
	pmovmskb	%xmm2, %r11d
	testl	%r11d, %r11d
	je	.LBB48_44
	cmpq	$3, %r12
	jb	.LBB48_48
	movzbl	1(%r14), %r11d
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
	je	.LBB48_43
	movzbl	2(%r14), %r11d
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
	je	.LBB48_43
	movzbl	3(%r14), %r11d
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
	je	.LBB48_43
	movzbl	4(%r14), %r11d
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
	je	.LBB48_43
	movzbl	5(%r14), %r11d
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
	je	.LBB48_43
	movzbl	6(%r14), %r11d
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
.LBB48_43:
	por	%xmm1, %xmm0
	psllw	$7, %xmm0
	pmovmskb	%xmm0, %r9d
	testl	%r9d, %r9d
	jne	.LBB48_48
.LBB48_44:
	cmpq	%r8, %rax
	jbe	.LBB48_15
	addq	$16, %rdx
	cmpq	%rax, %rdx
	jb	.LBB48_31
	movq	%rax, %rdx
	jmp	.LBB48_31
	.p2align	4
.LBB48_47:
	xorl	%edx, %edx
	movq	%r14, %r8
	movq	%r12, %r9
	callq	gi_find_text
	testq	%rax, %rax
	js	.LBB48_15
.LBB48_48:
	cmpl	$0, 60(%rsp)
	je	.LBB48_52
	incq	32(%rsp)
	jmp	.LBB48_15
.LBB48_50:
	movq	%rbp, %rax
	shlq	$4, %rax
	addq	72(%rsp), %rax
	jmp	.LBB48_21
.LBB48_51:
	movq	%r15, %rax
	shlq	$4, %rax
	addq	64(%rsp), %rax
	jmp	.LBB48_27
.LBB48_52:
	movq	32(%rsp), %rax
	cmpq	$127, %rax
	movq	40(%rsp), %rdx
	movq	48(%rsp), %r8
	jg	.LBB48_54
	movq	%r15, 96(%rsp,%rax,8)
	jmp	.LBB48_63
.LBB48_54:
	testq	%r8, %r8
	jne	.LBB48_56
	movl	$2, %ecx
	movl	$128, %edx
	movq	80(%rsp), %r8
	callq	gi_alloc
	movq	%rax, 48(%rsp)
	leaq	32(%rax), %rcx
	movl	$1024, %r8d
	leaq	96(%rsp), %rdx
	callq	memcpy
	movq	48(%rsp), %r8
	movq	40(%rsp), %rdx
.LBB48_56:
	movq	16(%r8), %rax
	testq	%rax, %rax
	je	.LBB48_61
	cmpq	$1, 8(%r8)
	je	.LBB48_61
	cmpq	$1, (%r8)
	jne	.LBB48_61
	cmpq	24(%r8), %rax
	jge	.LBB48_61
	leaq	1(%rax), %rcx
	movq	%rcx, 16(%r8)
	movq	%r15, 32(%r8,%rax,8)
	jmp	.LBB48_62
.LBB48_61:
	movq	%r8, %rcx
	movq	%r15, %rdx
	xorl	%r8d, %r8d
	callq	gi_append_general
	movq	40(%rsp), %rdx
	movq	%rax, %r8
.LBB48_62:
	movq	32(%rsp), %rax
.LBB48_63:
	incq	%rax
	movq	%rax, 32(%rsp)
	incq	%rbp
	cmpq	%rsi, %rbp
	jne	.LBB48_14
	jmp	.LBB48_65
.LBB48_64:
	movq	32(%rsp), %rsi
	cmpl	$0, 60(%rsp)
	jne	.LBB48_75
.LBB48_65:
	movq	%r8, %rsi
	testq	%r8, %r8
	jne	.LBB48_75
	movq	32(%rsp), %rdi
	testq	%rdi, %rdi
	je	.LBB48_68
	movl	$2, %ecx
	movq	%rdi, %rdx
	movq	%rdi, %r8
	callq	gi_alloc
	movq	%rax, %rsi
	shlq	$3, %rdi
	leaq	32(%rax), %rcx
	leaq	96(%rsp), %rdx
	movq	%rdi, %r8
	callq	memcpy
	jmp	.LBB48_75
.LBB48_68:
	leaq	gi_sequence.empty+64(%rip), %rsi
	jmp	.LBB48_75
.LBB48_69:
	movabsq	$9223372036854775804, %rcx
	andq	%rsi, %rcx
	movdqa	.Lconst10(%rip), %xmm0
	xorl	%edx, %edx
	movdqa	.Lconst11(%rip), %xmm1
	movdqa	.Lconst12(%rip), %xmm2
	.p2align	4
.LBB48_70:
	movdqa	%xmm0, %xmm3
	paddq	%xmm1, %xmm3
	movdqu	%xmm0, 32(%rax,%rdx,8)
	movdqu	%xmm3, 48(%rax,%rdx,8)
	addq	$4, %rdx
	paddq	%xmm2, %xmm0
	cmpq	%rdx, %rcx
	jne	.LBB48_70
	cmpq	%rcx, %rsi
	je	.LBB48_74
	.p2align	4
.LBB48_73:
	movq	%rcx, 32(%rax,%rcx,8)
	incq	%rcx
	cmpq	%rcx, %rsi
	jne	.LBB48_73
.LBB48_74:
	movq	%rax, %rsi
.LBB48_75:
	movq	%rsi, %rax
	movaps	1120(%rsp), %xmm6
	movaps	1136(%rsp), %xmm7
	addq	$1160, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB48_77:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$054,"xr"
	.globl	gi_text_filter
	.p2align	4
gi_text_filter:
	jmp	gi_filter_rows

	.section	.text$055,"xr"
	.p2align	4
gi_filter_rows:
	xorl	%r8d, %r8d
	xorl	%r9d, %r9d
	jmp	gi_filter_scan

	.section	.text$056,"xr"
	.globl	gi_text_upper
	.p2align	4
gi_text_upper:
	movl	$1, %edx
	jmp	gi_case

	.section	.rdata$057,"dr"
	.p2align	4
.Lconst13:
	.long	2147483648
	.long	2147483648
	.long	2147483648
	.long	2147483648

	.section	.rdata$058,"dr"
	.p2align	4
.Lconst14:
	.long	2147483674
	.long	2147483674
	.long	2147483674
	.long	2147483674

	.section	.rdata$059,"dr"
	.p2align	4
.Lconst15:
	.zero	16,32

	.section	.rdata$060,"dr"
	.p2align	4
.Lconst16:
	.long	2147483673
	.long	2147483673
	.long	2147483673
	.long	2147483673

	.section	.rdata$061,"dr"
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

	.section	.text$062,"xr"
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
	jle	.LBB52_41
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
.LBB52_2:
	movsbl	(%rdi,%rax), %edx
	testl	%edx, %edx
	js	.LBB52_3
	subl	%ebp, %edx
	xorl	%r8d, %r8d
	cmpl	$26, %edx
	setb	%r8b
	orl	%r8d, %ecx
	incq	%rax
	cmpq	%rax, %rsi
	jne	.LBB52_2
	testl	%ecx, %ecx
	je	.LBB52_41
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
	jne	.LBB52_56
	movabsq	$9223372036854775792, %rcx
	movd	%ebp, %xmm0
	cmpq	$16, %rsi
	jae	.LBB52_49
	xorl	%ebx, %ebx
	jmp	.LBB52_53
.LBB52_41:
	testq	%r14, %r14
	je	.LBB52_42
	movq	(%r14), %rax
	cmpq	$-1, %rax
	je	.LBB52_61
	incq	%rax
	jo	.LBB52_66
	movq	%rax, (%r14)
	jmp	.LBB52_61
.LBB52_3:
	movl	$2147483648, %eax
	cmpq	%rax, %rsi
	jge	.LBB52_62
	leaq	gi_icu_once(%rip), %rcx
	leaq	gi_load_icu(%rip), %rdx
	xorl	%r8d, %r8d
	xorl	%r9d, %r9d
	callq	InitOnceExecuteOnce
	testl	%eax, %eax
	je	.LBB52_17
	movq	gi_map_close(%rip), %xmm0
	movq	gi_map_open(%rip), %xmm1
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
	movmskps	%xmm1, %eax
	testb	%al, %al
	jne	.LBB52_17
	cmpl	$2, %ebx
	jne	.LBB52_8
	cmpq	$0, gi_map_fold(%rip)
	je	.LBB52_63
.LBB52_8:
	movl	$0, 76(%rsp)
	movq	gi_case_context(%rip), %r15
	leaq	76(%rsp), %r13
	movl	%esi, %ebp
	.p2align	4
.LBB52_9:
	leaq	gi_sequence.empty(%rip), %r14
	testl	%ebp, %ebp
	je	.LBB52_11
	movslq	%ebp, %rdx
	xorl	%ecx, %ecx
	movq	%rdx, %r8
	callq	gi_alloc
	movq	%rax, %r14
.LBB52_11:
	testl	%ebx, %ebx
	leaq	gi_map_upper(%rip), %rax
	leaq	gi_map_lower(%rip), %rcx
	cmoveq	%rcx, %rax
	cmpl	$2, %ebx
	movl	$0, 76(%rsp)
	leaq	gi_map_fold(%rip), %rcx
	cmoveq	%rcx, %rax
	leaq	32(%r14), %rdx
	movq	%r13, 40(%rsp)
	movl	%esi, 32(%rsp)
	movq	%r15, %rcx
	movl	%ebp, %r8d
	movq	%rdi, %r9
	callq	*(%rax)
	testl	%eax, %eax
	js	.LBB52_62
	movl	%eax, %r12d
	movl	76(%rsp), %eax
	cmpl	%ebp, %r12d
	jle	.LBB52_14
	cmpl	$15, %eax
	jne	.LBB52_14
	movq	%r14, %rcx
	callq	gi_drop
	movl	%r12d, %ebp
	jmp	.LBB52_9
.LBB52_42:
	xorl	%r14d, %r14d
	jmp	.LBB52_61
.LBB52_17:
	cmpl	$2, %ebx
	je	.LBB52_63
	movl	$0, 40(%rsp)
	movq	$0, 32(%rsp)
	movl	$65001, %ecx
	movl	$8, %edx
	movq	%rdi, %r8
	movl	%esi, %r9d
	callq	MultiByteToWideChar
	testl	%eax, %eax
	je	.LBB52_64
	movl	%eax, %ebp
	movslq	%eax, %rcx
	addq	%rcx, %rcx
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB52_21
	callq	*(%rax)
	jmp	.LBB52_22
.LBB52_14:
	cmpl	%ebp, %r12d
	jg	.LBB52_63
	testl	%eax, %eax
	jg	.LBB52_63
	movl	%r12d, %eax
	movq	%rax, 16(%r14)
	jmp	.LBB52_61
.LBB52_21:
	callq	malloc
.LBB52_22:
	movq	%rax, %r14
	testq	%rax, %rax
	je	.LBB52_65
	movl	%ebp, 40(%rsp)
	movq	%r14, 32(%rsp)
	movl	$65001, %ecx
	movl	$8, %edx
	movq	%rdi, %r8
	movl	%esi, %r9d
	callq	MultiByteToWideChar
	testl	%eax, %eax
	je	.LBB52_64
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
	leaq	.Lconst18(%rip), %rcx
	movl	%r15d, %edx
	movq	%r14, %r8
	movl	%ebp, %r9d
	callq	LCMapStringEx
	testl	%eax, %eax
	je	.LBB52_63
	movl	%eax, %esi
	movslq	%eax, %rcx
	addq	%rcx, %rcx
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB52_27
	callq	*(%rax)
	jmp	.LBB52_28
.LBB52_27:
	callq	malloc
.LBB52_28:
	movq	%rax, %rdi
	testq	%rax, %rax
	je	.LBB52_65
	xorps	%xmm0, %xmm0
	movups	%xmm0, 48(%rsp)
	movl	%esi, 40(%rsp)
	movq	%rdi, 32(%rsp)
	movq	$0, 64(%rsp)
	leaq	.Lconst18(%rip), %rcx
	movl	%r15d, %edx
	movq	%r14, %r8
	movl	%ebp, %r9d
	callq	LCMapStringEx
	testl	%eax, %eax
	je	.LBB52_63
	movq	gi_allocator(%rip), %rax
	movq	%r14, %rcx
	testq	%rax, %rax
	je	.LBB52_32
	callq	*24(%rax)
	jmp	.LBB52_33
.LBB52_32:
	callq	free
.LBB52_33:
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
	je	.LBB52_63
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
	je	.LBB52_63
	movq	gi_allocator(%rip), %rax
	movq	%rdi, %rcx
	testq	%rax, %rax
	je	.LBB52_37
	callq	*24(%rax)
	jmp	.LBB52_61
.LBB52_37:
	callq	free
	jmp	.LBB52_61
.LBB52_49:
	movq	%rsi, %rbx
	andq	%rcx, %rbx
	pshufd	$0, %xmm0, %xmm1
	xorl	%edx, %edx
	pxor	%xmm2, %xmm2
	movdqa	.Lconst13(%rip), %xmm3
	movdqa	.Lconst14(%rip), %xmm4
	movdqa	.Lconst15(%rip), %xmm5
	.p2align	4
.LBB52_50:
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
	jne	.LBB52_50
	cmpq	%rbx, %rsi
	je	.LBB52_60
	testb	$12, %sil
	je	.LBB52_56
.LBB52_53:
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
.LBB52_54:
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
	jne	.LBB52_54
	cmpq	%rbx, %rsi
	je	.LBB52_60
.LBB52_56:
	movq	%rbx, %rcx
	orq	$1, %rcx
	testb	$1, %sil
	je	.LBB52_58
	movzbl	(%rdi,%rbx), %edx
	movl	%edx, %r8d
	subl	%ebp, %r8d
	cmpl	$26, %r8d
	setb	%r8b
	shlb	$5, %r8b
	xorb	%dl, %r8b
	movb	%r8b, 32(%rax,%rbx)
	movq	%rcx, %rbx
.LBB52_58:
	cmpq	%rcx, %rsi
	je	.LBB52_60
	.p2align	4
.LBB52_59:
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
	jne	.LBB52_59
.LBB52_60:
	movq	%rax, %r14
.LBB52_61:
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
.LBB52_62:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB52_63:
	leaq	.Lconst19(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
.LBB52_64:
	leaq	.Lconst6(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB52_65:
	leaq	.Lconst2(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB52_66:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$063,"xr"
	.globl	gi_text_lower
	.p2align	4
gi_text_lower:
	xorl	%edx, %edx
	jmp	gi_case

	.section	.text$064,"xr"
	.globl	gi_text_fold
	.p2align	4
gi_text_fold:
	movl	$2, %edx
	jmp	gi_case

	.section	.text$065,"xr"
	.globl	gi_text_nfc
	.p2align	4
gi_text_nfc:
	xorl	%edx, %edx
	jmp	gi_normalize

	.section	.text$066,"xr"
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
	jle	.LBB56_1
	.p2align	4
.LBB56_4:
	cmpb	$0, (%rbx,%rax)
	js	.LBB56_1
	incq	%rax
	cmpq	%rax, %rsi
	jne	.LBB56_4
	jmp	.LBB56_6
.LBB56_1:
	cmpq	%rsi, %rax
	jne	.LBB56_2
.LBB56_6:
	testq	%r14, %r14
	je	.LBB56_7
	movq	(%r14), %rax
	cmpq	$-1, %rax
	je	.LBB56_48
	incq	%rax
	jo	.LBB56_49
	movq	%rax, (%r14)
	jmp	.LBB56_48
.LBB56_2:
	movl	$2147483648, %eax
	cmpq	%rax, %rsi
	jge	.LBB56_3
	movl	%edx, %edi
	leaq	gi_normal_once(%rip), %rcx
	leaq	gi_load_normalize(%rip), %rdx
	xorl	%r8d, %r8d
	xorl	%r9d, %r9d
	callq	InitOnceExecuteOnce
	testl	%eax, %eax
	je	.LBB56_50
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
	jne	.LBB56_50
	movl	$0, 52(%rsp)
	leaq	52(%rsp), %rdi
	movq	%rdi, %rcx
	callq	*%rax
	cmpl	$0, 52(%rsp)
	jg	.LBB56_50
	movq	%rax, %r14
	testq	%rax, %rax
	je	.LBB56_50
	movl	$0, 60(%rsp)
	movl	$0, 56(%rsp)
	movslq	%esi, %rcx
	addq	%rcx, %rcx
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB56_17
	callq	*(%rax)
	jmp	.LBB56_18
.LBB56_7:
	xorl	%r14d, %r14d
	jmp	.LBB56_48
.LBB56_17:
	callq	malloc
.LBB56_18:
	movq	%rax, %r15
	testq	%rax, %rax
	je	.LBB56_51
	movq	%rdi, 40(%rsp)
	movl	%esi, 32(%rsp)
	leaq	60(%rsp), %r8
	movq	%r15, %rcx
	movl	%esi, %edx
	movq	%rbx, %r9
	callq	*gi_from_utf8(%rip)
	cmpl	$0, 52(%rsp)
	jg	.LBB56_50
	movl	60(%rsp), %r12d
	jmp	.LBB56_21
	.p2align	4
.LBB56_29:
	callq	*24(%rax)
	movl	%ebp, %r12d
.LBB56_21:
	movslq	%r12d, %rcx
	addq	%rcx, %rcx
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB56_23
	callq	*(%rax)
	jmp	.LBB56_24
	.p2align	4
.LBB56_23:
	callq	malloc
.LBB56_24:
	movq	%rax, %rbx
	testq	%rax, %rax
	je	.LBB56_51
	movl	$0, 52(%rsp)
	movl	60(%rsp), %r8d
	movq	%rdi, 40(%rsp)
	movl	%r12d, 32(%rsp)
	movq	%r14, %rcx
	movq	%r15, %rdx
	movq	%rbx, %r9
	callq	*gi_transform(%rip)
	testl	%eax, %eax
	js	.LBB56_3
	movl	%eax, %ebp
	movq	gi_allocator(%rip), %rax
	cmpl	%r12d, %ebp
	jle	.LBB56_31
	cmpl	$15, 52(%rsp)
	jne	.LBB56_31
	movq	%rbx, %rcx
	testq	%rax, %rax
	jne	.LBB56_29
	callq	free
	movl	%ebp, %r12d
	jmp	.LBB56_21
.LBB56_31:
	movq	%r15, %rcx
	testq	%rax, %rax
	je	.LBB56_33
	callq	*24(%rax)
	cmpl	%r12d, %ebp
	jle	.LBB56_35
	jmp	.LBB56_50
.LBB56_33:
	callq	free
	cmpl	%r12d, %ebp
	jg	.LBB56_50
.LBB56_35:
	cmpl	$0, 52(%rsp)
	jg	.LBB56_50
	leaq	gi_sequence.empty(%rip), %r12
	leaq	56(%rsp), %r15
	.p2align	4
.LBB56_37:
	movl	$0, 52(%rsp)
	movq	%r12, %r14
	testl	%esi, %esi
	je	.LBB56_39
	movslq	%esi, %rdx
	xorl	%ecx, %ecx
	movq	%rdx, %r8
	callq	gi_alloc
	movq	%rax, %r14
.LBB56_39:
	leaq	32(%r14), %rcx
	movq	%rdi, 40(%rsp)
	movl	%ebp, 32(%rsp)
	movl	%esi, %edx
	movq	%r15, %r8
	movq	%rbx, %r9
	callq	*gi_to_utf8(%rip)
	movl	56(%rsp), %eax
	testl	%eax, %eax
	js	.LBB56_3
	cmpl	%esi, %eax
	jle	.LBB56_42
	cmpl	$15, 52(%rsp)
	jne	.LBB56_42
	movq	%r14, %rcx
	callq	gi_drop
	movl	56(%rsp), %esi
	jmp	.LBB56_37
.LBB56_42:
	movq	gi_allocator(%rip), %rax
	movq	%rbx, %rcx
	testq	%rax, %rax
	je	.LBB56_44
	callq	*24(%rax)
	cmpl	$0, 52(%rsp)
	jle	.LBB56_46
	jmp	.LBB56_50
.LBB56_44:
	callq	free
	cmpl	$0, 52(%rsp)
	jg	.LBB56_50
.LBB56_46:
	movslq	56(%rsp), %rax
	cmpl	%esi, %eax
	jg	.LBB56_50
	movq	%rax, 16(%r14)
.LBB56_48:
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
.LBB56_3:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB56_51:
	leaq	.Lconst2(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB56_50:
	leaq	.Lconst19(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
.LBB56_49:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$067,"xr"
	.globl	gi_text_nfd
	.p2align	4
gi_text_nfd:
	movl	$1, %edx
	jmp	gi_normalize

	.section	.text$068,"xr"
	.globl	gi_text_nfkc
	.p2align	4
gi_text_nfkc:
	movl	$2, %edx
	jmp	gi_normalize

	.section	.text$069,"xr"
	.globl	gi_text_nfkd
	.p2align	4
gi_text_nfkd:
	movl	$3, %edx
	jmp	gi_normalize

	.section	.text$070,"xr"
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
	je	.LBB60_6
	leaq	(%rdx,%rcx), %r11
	incq	%r11
	xorl	%ecx, %ecx
	movabsq	$-3689348814741910323, %rsi
	.p2align	4
.LBB60_2:
	movzbl	%al, %eax
	addl	$-48, %eax
	cmpl	$9, %eax
	ja	.LBB60_6
	movl	%eax, %edi
	movq	%r10, %rax
	subq	%rdi, %rax
	mulq	%rsi
	shrq	$3, %rdx
	cmpq	%rdx, %rcx
	ja	.LBB60_6
	leaq	(%rcx,%rcx,4), %rax
	leaq	(%rdi,%rax,2), %rcx
	movzbl	(%r11), %eax
	incq	%r11
	testb	%al, %al
	jne	.LBB60_2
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
.LBB60_6:
	leaq	.Lconst20(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$071,"xr"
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
	leaq	.Lconst21(%rip), %rdx
	callq	strcmp
	testl	%eax, %eax
	je	.LBB61_1
	leaq	.Lconst22(%rip), %rdx
	movq	%rsi, %rcx
	callq	strcmp
	testl	%eax, %eax
	jne	.LBB61_5
	xorl	%eax, %eax
	jmp	.LBB61_4
.LBB61_1:
	movl	$1, %eax
.LBB61_4:
	addq	$32, %rsp
	popq	%rsi
	retq
.LBB61_5:
	leaq	.Lconst23(%rip), %rcx
	movl	$14, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$072,"xr"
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
.LBB62_1:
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
	ja	.LBB62_1
	testq	%rcx, %rcx
	js	.LBB62_4
	incq	%r9
	jmp	.LBB62_5
.LBB62_4:
	movb	$45, (%r9)
.LBB62_5:
	subq	%r9, %r8
	movl	$1, %ecx
	movq	%r9, %rdx
	callq	gi_write
	testq	%rax, %rax
	je	.LBB62_8
	leaq	.Lconst24(%rip), %rdx
	movl	$1, %r8d
	movl	$1, %ecx
	callq	gi_write
	testq	%rax, %rax
	je	.LBB62_8
	xorl	%eax, %eax
	addq	$64, %rsp
	popq	%rsi
	retq
.LBB62_8:
	leaq	.Lconst25(%rip), %rcx
	movl	$11, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$073,"xr"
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
	je	.LBB63_3
	leaq	.Lconst24(%rip), %rdx
	movl	$1, %r8d
	movl	$1, %ecx
	callq	gi_write
	testq	%rax, %rax
	je	.LBB63_3
	movq	%rsi, %rcx
	callq	gi_drop
	xorl	%eax, %eax
	addq	$32, %rsp
	popq	%rsi
	retq
.LBB63_3:
	leaq	.Lconst25(%rip), %rcx
	movl	$11, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$074,"xr"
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
	je	.LBB64_3
	leaq	.Lconst24(%rip), %rdx
	movl	$1, %r8d
	movl	$1, %ecx
	callq	gi_write
	testq	%rax, %rax
	je	.LBB64_3
	leaq	(%rdi,%rsi,8), %rcx
	callq	gi_drop
	xorl	%eax, %eax
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	retq
.LBB64_3:
	leaq	.Lconst25(%rip), %rcx
	movl	$11, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$075,"xr"
	.globl	gi_append_slice
	.p2align	4
gi_append_slice:
	.seh_proc	gi_append_slice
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
	subq	$72, %rsp
	.seh_stackalloc	72
	.seh_endprologue
	movq	%r9, %r15
	movq	%r8, %r12
	movq	%rdx, %rdi
	movq	%rcx, %rsi
	movq	%rdx, %rcx
	movq	%r8, %rdx
	movq	%r9, %r8
	callq	gi_check_slice
	movq	%r15, %rbx
	subq	%r12, %rbx
	cmpq	16(%rdi), %rbx
	jne	.LBB65_5
	testq	%rdi, %rdi
	je	.LBB65_9
	movq	(%rdi), %rax
	cmpq	$-1, %rax
	je	.LBB65_26
	incq	%rax
	jo	.LBB65_33
.LBB65_4:
	movq	%rax, (%rdi)
	jmp	.LBB65_26
.LBB65_5:
	leaq	(%rdi,%r12), %r14
	addq	$32, %r14
	movq	%rsi, 40(%rsp)
	movq	16(%rsi), %rax
	leaq	-1(%rbx), %r8
	cmpq	$32, %r8
	setb	%cl
	testq	%rax, %rax
	setne	%dl
	andb	%cl, %dl
	cmpb	$1, %dl
	jne	.LBB65_22
	movq	40(%rsp), %rsi
	cmpq	$3, 8(%rsi)
	jne	.LBB65_24
	leaq	32(%rsi), %rcx
	cmpq	$9, %rax
	jge	.LBB65_10
	movq	%rax, %rbp
	jmp	.LBB65_11
.LBB65_9:
	xorl	%edi, %edi
	jmp	.LBB65_26
.LBB65_10:
	movq	-8(%rcx,%rax,8), %rdx
	cmpq	$1, (%rdx)
	movl	$2, %edx
	movl	$8, %ebp
	cmoveq	%rdx, %rbp
.LBB65_11:
	leaq	-2(%rbx), %rdx
	movq	%rdx, 56(%rsp)
	leaq	1(%r14), %rdx
	movq	%rdx, 48(%rsp)
	negq	%rbp
	leaq	(%rcx,%rax,8), %rsi
	addq	$-8, %rsi
	xorl	%r13d, %r13d
	movq	%r15, 64(%rsp)
	jmp	.LBB65_13
	.p2align	4
.LBB65_12:
	decq	%r13
	cmpq	%r13, %rbp
	je	.LBB65_22
.LBB65_13:
	movq	(%rsi,%r13,8), %rdi
	cmpq	%rbx, 16(%rdi)
	jne	.LBB65_12
	movzbl	32(%rdi), %eax
	cmpb	(%r14), %al
	jne	.LBB65_12
	leaq	32(%rdi), %rcx
	movzbl	(%rcx,%r8), %eax
	cmpb	(%r14,%r8), %al
	jne	.LBB65_12
	cmpq	$3, %rbx
	jb	.LBB65_18
	incq	%rcx
	movq	48(%rsp), %rdx
	movq	%r14, %r15
	movq	%r8, %r14
	movq	56(%rsp), %r8
	callq	memcmp
	movq	%r14, %r8
	movq	%r15, %r14
	movq	64(%rsp), %r15
	testl	%eax, %eax
	jne	.LBB65_12
.LBB65_18:
	testq	%rdi, %rdi
	je	.LBB65_32
	movq	(%rdi), %rax
	cmpq	$-1, %rax
	movq	40(%rsp), %rsi
	je	.LBB65_26
	incq	%rax
	jno	.LBB65_4
.LBB65_33:
	callq	gi_overflow
.LBB65_22:
	cmpq	%r12, %r15
	movq	40(%rsp), %rsi
	jne	.LBB65_24
	leaq	gi_sequence.empty(%rip), %rdi
	jmp	.LBB65_25
.LBB65_24:
	xorl	%ecx, %ecx
	movq	%rbx, %rdx
	movq	%rbx, %r8
	callq	gi_alloc
	movq	%rax, %rdi
.LBB65_25:
	leaq	32(%rdi), %rcx
	movq	%r14, %rdx
	movq	%rbx, %r8
	callq	gi_copy_piece
.LBB65_26:
	movq	16(%rsi), %rax
	testq	%rax, %rax
	je	.LBB65_31
	cmpq	$1, 8(%rsi)
	je	.LBB65_31
	cmpq	$1, (%rsi)
	jne	.LBB65_31
	cmpq	24(%rsi), %rax
	jge	.LBB65_31
	leaq	1(%rax), %rcx
	movq	%rcx, 16(%rsi)
	movq	%rdi, 32(%rsi,%rax,8)
	movq	%rsi, %rax
	addq	$72, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB65_31:
	movl	$1, %r8d
	movq	%rsi, %rcx
	movq	%rdi, %rdx
	addq	$72, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	jmp	gi_append_general
.LBB65_32:
	xorl	%edi, %edi
	movq	40(%rsp), %rsi
	jmp	.LBB65_26
	.seh_endproc

	.section	.text$076,"xr"
	.globl	gi_concat_int
	.p2align	4
gi_concat_int:
	.seh_proc	gi_concat_int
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
	subq	$56, %rsp
	.seh_stackalloc	56
	.seh_endprologue
	movq	%r8, %rsi
	movq	%rdx, %r8
	movq	%rcx, %rbx
	leaq	56(%rsp), %rdi
	movq	%rdx, %rcx
	negq	%rcx
	cmovsq	%rdx, %rcx
	leaq	55(%rsp), %r9
	movabsq	$-3689348814741910323, %r10
	.p2align	4
.LBB66_1:
	movq	%rcx, %rax
	mulq	%r10
	shrq	$3, %rdx
	leal	(%rdx,%rdx), %eax
	leal	(%rax,%rax,4), %eax
	movl	%ecx, %r11d
	subl	%eax, %r11d
	orb	$48, %r11b
	movb	%r11b, (%r9)
	decq	%r9
	cmpq	$9, %rcx
	movq	%rdx, %rcx
	ja	.LBB66_1
	testq	%r8, %r8
	js	.LBB66_4
	incq	%r9
	jmp	.LBB66_5
.LBB66_4:
	movb	$45, (%r9)
.LBB66_5:
	movq	%rdi, %r14
	subq	%r9, %r14
	movq	16(%rbx), %r12
	movq	%r12, %rdx
	addq	%r14, %rdx
	jo	.LBB66_11
	movq	16(%rsi), %r15
	addq	%r15, %rdx
	jo	.LBB66_11
	je	.LBB66_8
	xorl	%ecx, %ecx
	movq	%rdx, %r8
	callq	gi_alloc
	jmp	.LBB66_10
.LBB66_8:
	leaq	gi_sequence.empty(%rip), %rax
.LBB66_10:
	leaq	32(%rax), %rcx
	addq	$32, %rbx
	movq	%rbx, %rdx
	movq	%r12, %r8
	movq	%rax, %rbx
	callq	gi_copy_piece
	subq	%r14, %rdi
	addq	%rbx, %r12
	addq	$32, %r12
	movq	%r12, %rcx
	movq	%rdi, %rdx
	movq	%r14, %r8
	callq	gi_copy_piece
	addq	$32, %rsi
	addq	%r14, %r12
	movq	%r12, %rcx
	movq	%rsi, %rdx
	movq	%r15, %r8
	callq	gi_copy_piece
	movq	%rbx, %rax
	addq	$56, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB66_11:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$077,"xr"
	.p2align	4
gi_copy_piece:
	testq	%r8, %r8
	je	.LBB67_7
	cmpq	$3, %r8
	ja	.LBB67_3
	movb	(%rdx), %al
	movb	%al, (%rcx)
	movq	%r8, %rax
	shrq	%rax
	movb	(%rdx,%rax), %r9b
	movb	%r9b, (%rcx,%rax)
	movb	-1(%rdx,%r8), %al
	movb	%al, -1(%rcx,%r8)
	retq
.LBB67_3:
	cmpq	$8, %r8
	ja	.LBB67_5
	movl	(%rdx), %eax
	movl	%eax, (%rcx)
	movl	-4(%rdx,%r8), %eax
	movl	%eax, -4(%rcx,%r8)
	retq
.LBB67_5:
	cmpq	$16, %r8
	ja	.LBB67_8
	movq	(%rdx), %rax
	movq	%rax, (%rcx)
	movq	-8(%rdx,%r8), %rax
	movq	%rax, -8(%rcx,%r8)
.LBB67_7:
	retq
.LBB67_8:
	cmpq	$32, %r8
	ja	memcpy
	movups	(%rdx), %xmm0
	movups	%xmm0, (%rcx)
	movups	-16(%rdx,%r8), %xmm0
	movups	%xmm0, -16(%rcx,%r8)
	retq

	.section	.text$078,"xr"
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
	je	.LBB68_20
	leaq	52(%rsp), %r15
	leaq	64(%rsp), %rbx
	movl	%ebp, 56(%rsp)
.LBB68_2:
	testl	%ebp, %ebp
	je	.LBB68_7
	cmpq	$1024, %rsi
	movl	$1024, %eax
	cmovbq	%rsi, %rax
	jbe	.LBB68_10
	.p2align	4
.LBB68_4:
	cmpb	$-65, (%rdi,%rax)
	jg	.LBB68_10
	leaq	-1(%rax), %r12
	cmpq	%rsi, %r12
	jae	.LBB68_11
	cmpq	$1, %rax
	movq	%r12, %rax
	jne	.LBB68_4
	jmp	.LBB68_11
	.p2align	4
.LBB68_10:
	movq	%rax, %r12
.LBB68_11:
	movq	%rbx, %rbp
	movq	%rbx, 32(%rsp)
	movl	$1024, 40(%rsp)
	movl	$65001, %ecx
	movl	$8, %edx
	movq	%rdi, %r8
	movl	%r12d, %r9d
	callq	MultiByteToWideChar
	testl	%eax, %eax
	je	.LBB68_19
	movl	%eax, %r13d
	xorl	%ebx, %ebx
	.p2align	4
.LBB68_13:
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
	je	.LBB68_19
	movl	52(%rsp), %eax
	testl	%eax, %eax
	je	.LBB68_19
	addl	%eax, %ebx
	cmpl	%r13d, %ebx
	jb	.LBB68_13
	movq	%rbp, %rbx
	movl	56(%rsp), %ebp
	jmp	.LBB68_17
	.p2align	4
.LBB68_7:
	cmpq	$2147483647, %rsi
	movl	$2147483647, %r8d
	cmovbq	%rsi, %r8
	movq	$0, 32(%rsp)
	movq	%r14, %rcx
	movq	%rdi, %rdx
	movq	%r15, %r9
	callq	WriteFile
	testl	%eax, %eax
	je	.LBB68_19
	movl	52(%rsp), %r12d
	testl	%r12d, %r12d
	je	.LBB68_19
.LBB68_17:
	movl	%r12d, %eax
	addq	%rax, %rdi
	subq	%rax, %rsi
	jne	.LBB68_2
	movl	$1, %eax
	jmp	.LBB68_20
.LBB68_19:
	xorl	%eax, %eax
.LBB68_20:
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

	.section	.text$079,"xr"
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
	jne	.LBB69_1
	movq	16(%rdx), %r8
	addq	$32, %rdx
	movl	$2, %ecx
	callq	gi_write
	leaq	.Lconst24(%rip), %rcx
	movl	$1, %edx
	callq	gi_fault_line
.LBB69_1:
	movq	$0, gi_error_handler(%rip)
	movq	%rdx, %rcx
	callq	*%rax
	movl	%eax, %ecx
	callq	exit
	int3
	.seh_endproc

	.section	.text$080,"xr"
	.globl	gi_arity
	.p2align	4
gi_arity:
	.seh_proc	gi_arity
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	leaq	.Lconst26(%rip), %rcx
	movl	$33, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$081,"xr"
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

	.section	.text$082,"xr"
	.globl	gi_stack
	.p2align	4
gi_stack:
	.seh_proc	gi_stack
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	leaq	.Lconst27(%rip), %rcx
	movl	$11, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$083,"xr"
	.globl	gi_enter
	.p2align	4
gi_enter:
	.seh_proc	gi_enter
	subq	$56, %rsp
	.seh_stackalloc	56
	.seh_endprologue
	movq	gi_floor(%rip), %rax
	testq	%rax, %rax
	jne	.LBB73_2
	leaq	gi_floor(%rip), %rcx
	leaq	48(%rsp), %rdx
	callq	GetCurrentThreadStackLimits
	movl	$65536, %eax
	addq	gi_floor(%rip), %rax
	movq	%rax, gi_floor(%rip)
.LBB73_2:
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

	.section	.text$084,"xr"
	.globl	gi_leave
	.p2align	4
gi_leave:
	decl	gi_depth(%rip)
	retq

	.section	.text$085,"xr"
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
	je	.LBB75_1
	movq	%rdx, %rdi
	movq	%rcx, %rsi
	movl	$-10, %ecx
	callq	GetStdHandle
	movq	%rax, %rbx
	leaq	76(%rsp), %rdx
	movq	%rax, %rcx
	callq	GetConsoleMode
	testl	%eax, %eax
	je	.LBB75_15
	movq	gi_read_stdin.first(%rip), %rax
	movq	gi_read_stdin.end(%rip), %r8
	cmpq	%r8, %rax
	jne	.LBB75_14
	movq	$0, 32(%rsp)
	leaq	80(%rsp), %rdx
	leaq	68(%rsp), %r9
	movq	%rbx, %rcx
	movl	$512, %r8d
	callq	ReadConsoleW
	movl	%eax, %ecx
	movq	$-1, %rax
	testl	%ecx, %ecx
	je	.LBB75_18
	movl	68(%rsp), %r9d
	xorl	%eax, %eax
	testq	%r9, %r9
	je	.LBB75_18
	cmpw	$26, 80(%rsp)
	je	.LBB75_18
	leal	-1(%r9), %eax
	movzwl	80(%rsp,%rax,2), %eax
	andl	$64512, %eax
	cmpl	$55296, %eax
	jne	.LBB75_11
	leaq	(%rsp,%r9,2), %rdx
	addq	$80, %rdx
	movq	$0, 32(%rsp)
	leaq	72(%rsp), %r9
	movq	%rbx, %rcx
	movl	$1, %r8d
	callq	ReadConsoleW
	testl	%eax, %eax
	je	.LBB75_12
	cmpl	$0, 72(%rsp)
	je	.LBB75_12
	movl	68(%rsp), %r9d
	incl	%r9d
	movl	%r9d, 68(%rsp)
.LBB75_11:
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
	je	.LBB75_12
	movq	gi_read_stdin.first(%rip), %rax
.LBB75_14:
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
	jmp	.LBB75_18
.LBB75_1:
	xorl	%eax, %eax
	jmp	.LBB75_18
.LBB75_15:
	cmpq	$2147483647, %rdi
	movl	$2147483647, %r8d
	cmovbq	%rdi, %r8
	movq	$0, 32(%rsp)
	leaq	68(%rsp), %r9
	movq	%rbx, %rcx
	movq	%rsi, %rdx
	callq	ReadFile
	testl	%eax, %eax
	je	.LBB75_17
	movl	68(%rsp), %eax
	jmp	.LBB75_18
.LBB75_17:
	callq	GetLastError
	cmpl	$109, %eax
	setne	%cl
	cmpl	$38, %eax
	setne	%al
	andb	%cl, %al
	movzbl	%al, %eax
	negq	%rax
	jmp	.LBB75_18
.LBB75_12:
	movq	$-1, %rax
.LBB75_18:
	addq	$1120, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$086,"xr"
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
	leaq	.Lconst28(%rip), %rdx
	callq	strcmp
	testl	%eax, %eax
	je	.LBB76_1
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
.LBB76_1:
	leaq	gi_sequence.empty(%rip), %rsi
	xorl	%ebx, %ebx
	leaq	47(%rsp), %rdi
	.p2align	4
.LBB76_2:
	movq	24(%rsi), %rdx
	cmpq	%rdx, %rbx
	jne	.LBB76_3
	movl	$1, %edx
	movq	%rdi, %rcx
	callq	gi_read_stdin
	testq	%rax, %rax
	js	.LBB76_35
	je	.LBB76_16
	testq	%rbx, %rbx
	je	.LBB76_7
	movq	%rbx, %rdx
	incq	%rdx
	jo	.LBB76_36
	js	.LBB76_37
	cmpq	24(%rsi), %rdx
	jle	.LBB76_12
.LBB76_11:
	movq	%rsi, %rcx
	callq	gi_unique
	movq	%rax, %rsi
.LBB76_12:
	movzbl	47(%rsp), %eax
	leaq	32(%rsi), %r14
	movb	%al, 32(%rsi,%rbx)
	incq	%rbx
	movq	%rbx, 16(%rsi)
	movq	24(%rsi), %rdx
	jmp	.LBB76_13
	.p2align	4
.LBB76_3:
	leaq	32(%rsi), %r14
.LBB76_13:
	subq	%rbx, %rdx
	leaq	(%r14,%rbx), %rcx
	callq	gi_read_stdin
	testq	%rax, %rax
	js	.LBB76_35
	je	.LBB76_17
	addq	%rax, %rbx
	movq	%rbx, 16(%rsi)
	jmp	.LBB76_2
.LBB76_7:
	movl	$16384, %edx
	cmpq	24(%rsi), %rdx
	jg	.LBB76_11
	jmp	.LBB76_12
.LBB76_16:
	leaq	32(%rsi), %r14
.LBB76_17:
	testq	%rbx, %rbx
	je	.LBB76_21
	xorl	%eax, %eax
	movl	$2, %edx
	jmp	.LBB76_19
	.p2align	4
.LBB76_20:
	addq	%rcx, %rax
	cmpq	%rbx, %rax
	jae	.LBB76_21
.LBB76_19:
	movzbl	(%r14,%rax), %r8d
	movl	$1, %ecx
	testb	%r8b, %r8b
	jns	.LBB76_20
	cmpb	$-16, %r8b
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %r8b
	cmovbl	%edx, %ecx
	leal	11(%r8), %r9d
	cmpb	$-51, %r9b
	jb	.LBB76_33
	movq	%rbx, %r9
	subq	%rax, %r9
	cmpq	%rcx, %r9
	jb	.LBB76_33
	movl	$127, %r11d
	shrl	%cl, %r11d
	leaq	(%r14,%rax), %rdi
	andl	%r8d, %r11d
	movl	$1, %r15d
	.p2align	4
.LBB76_25:
	movl	%r11d, %r9d
	movzbl	(%rdi,%r15), %r11d
	cmpb	$-65, %r11b
	jg	.LBB76_33
	movl	%r9d, %r10d
	shll	$6, %r10d
	andl	$63, %r11d
	orl	%r10d, %r11d
	incq	%r15
	cmpq	%r15, %rcx
	jne	.LBB76_25
	andb	$-16, %r8b
	cmpb	$-32, %r8b
	jne	.LBB76_29
	cmpl	$2048, %r10d
	jb	.LBB76_33
.LBB76_29:
	cmpl	$4, %ecx
	jne	.LBB76_31
	cmpl	$65536, %r10d
	jb	.LBB76_33
.LBB76_31:
	cmpl	$1114111, %r10d
	ja	.LBB76_33
	andl	$67108832, %r9d
	cmpl	$864, %r9d
	jne	.LBB76_20
.LBB76_33:
	leaq	.Lconst6(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB76_21:
	movq	%rsi, %rax
	addq	$48, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	popq	%r15
	retq
.LBB76_35:
	leaq	.Lconst29(%rip), %rcx
	movl	$10, %edx
	callq	gi_fault_line
.LBB76_37:
	leaq	.Lconst3(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB76_36:
	callq	gi_overflow
	int3
	.seh_endproc

	.section	.text$087,"xr"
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

	.section	.text$088,"xr"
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
	je	.LBB78_15
	movq	%rax, %rdi
	movslq	76(%rsp), %rax
	leaq	8(,%rax,8), %rcx
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB78_3
	callq	*(%rax)
	jmp	.LBB78_4
.LBB78_3:
	callq	malloc
.LBB78_4:
	movq	%rax, %rbx
	testq	%rax, %rax
	je	.LBB78_17
	cmpl	$0, 76(%rsp)
	jle	.LBB78_16
	xorl	%r14d, %r14d
	xorps	%xmm6, %xmm6
	.p2align	4
.LBB78_8:
	movq	(%rdi,%r14,8), %r8
	movups	%xmm6, 48(%rsp)
	movl	$0, 40(%rsp)
	movq	$0, 32(%rsp)
	movl	$65001, %ecx
	movl	$128, %edx
	movl	$-1, %r9d
	callq	WideCharToMultiByte
	testl	%eax, %eax
	je	.LBB78_14
	movl	%eax, %ebp
	movslq	%eax, %rcx
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB78_11
	callq	*(%rax)
	testq	%rax, %rax
	jne	.LBB78_13
	jmp	.LBB78_17
	.p2align	4
.LBB78_11:
	callq	malloc
	testq	%rax, %rax
	je	.LBB78_17
.LBB78_13:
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
	je	.LBB78_14
	incq	%r14
	movslq	76(%rsp), %rax
	cmpq	%rax, %r14
	jl	.LBB78_8
.LBB78_16:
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
.LBB78_14:
	leaq	.Lconst6(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB78_17:
	leaq	.Lconst2(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB78_15:
	leaq	.Lconst29(%rip), %rcx
	movl	$10, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$089,"xr"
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
	jle	.LBB79_6
	xorl	%edi, %edi
	jmp	.LBB79_2
	.p2align	4
.LBB79_4:
	movq	8(%rsi), %rax
	movq	(%rax,%rdi,8), %rcx
	callq	free
.LBB79_5:
	incq	%rdi
	movslq	(%rsi), %rax
	cmpq	%rax, %rdi
	jge	.LBB79_6
.LBB79_2:
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB79_4
	movq	8(%rsi), %rcx
	movq	(%rcx,%rdi,8), %rcx
	callq	*24(%rax)
	jmp	.LBB79_5
.LBB79_6:
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB79_8
	movq	8(%rsi), %rcx
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	rex64	jmpq *24(%rax)
.LBB79_8:
	movq	8(%rsi), %rcx
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	jmp	free
	.seh_endproc

	.section	.text$090,"xr"
	.p2align	4
gi_load_icu:
	.seh_proc	gi_load_icu
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$48, %rsp
	.seh_stackalloc	48
	.seh_endprologue
	leaq	.Lconst30(%rip), %rcx
	xorl	%edx, %edx
	movl	$2048, %r8d
	callq	LoadLibraryExW
	testq	%rax, %rax
	je	.LBB80_4
	movq	%rax, %rsi
	leaq	.Lconst31(%rip), %rdx
	movq	%rax, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_map_open(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst32(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_map_close(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst33(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_map_lower(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst34(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_map_upper(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
	leaq	.Lconst35(%rip), %rdx
	movq	%rsi, %rcx
	callq	GetProcAddress
	movq	%rax, 40(%rsp)
	leaq	gi_map_fold(%rip), %rcx
	leaq	40(%rsp), %rdx
	movl	$8, %r8d
	callq	memcpy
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
	testl	%ecx, %ecx
	jne	.LBB80_4
	movl	$0, 40(%rsp)
	leaq	.Lconst36(%rip), %rcx
	leaq	40(%rsp), %r8
	xorl	%edx, %edx
	callq	*%rax
	movq	%rax, gi_case_context(%rip)
	testq	%rax, %rax
	je	.LBB80_5
	cmpl	$0, 40(%rsp)
	jg	.LBB80_5
.LBB80_4:
	movl	$1, %eax
	addq	$48, %rsp
	popq	%rsi
	retq
.LBB80_5:
	leaq	.Lconst19(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$091,"xr"
	.p2align	4
gi_load_normalize:
	.seh_proc	gi_load_normalize
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$48, %rsp
	.seh_stackalloc	48
	.seh_endprologue
	leaq	.Lconst30(%rip), %rcx
	xorl	%edx, %edx
	movl	$2048, %r8d
	callq	LoadLibraryExW
	testq	%rax, %rax
	je	.LBB81_2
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
.LBB81_2:
	movl	$1, %eax
	addq	$48, %rsp
	popq	%rsi
	retq
	.seh_endproc

	.section	.rdata$092,"dr"
.Lconst0:
	.asciz	"Overflow\n"

	.section	.rdata$093,"dr"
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

	.section	.bss$094,"bw"
	.globl	gi_allocator
	.p2align	3
gi_allocator:
	.quad	0

	.section	.rdata$095,"dr"
.Lconst4:
	.asciz	"Expected aggregate\n"

	.section	.rdata$096,"dr"
.Lconst5:
	.asciz	"Expected Text\n"

	.section	.rdata$097,"dr"
.Lconst3:
	.asciz	"Bounds\n"

	.section	.rdata$098,"dr"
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

	.section	.rdata$099,"dr"
.Lconst20:
	.asciz	"Expected Int\n"

	.section	.rdata$100,"dr"
.Lconst21:
	.asciz	"true"

	.section	.rdata$101,"dr"
.Lconst22:
	.asciz	"false"

	.section	.rdata$102,"dr"
.Lconst23:
	.asciz	"Expected Bool\n"

	.section	.bss$103,"bw"
	.globl	gi_error_handler
	.p2align	3
gi_error_handler:
	.quad	0

	.section	.rdata$104,"dr"
.Lconst24:
	.asciz	"\n"

	.section	.rdata$105,"dr"
.Lconst26:
	.asciz	"Arity: wrong number of arguments\n"

	.section	.rdata$106,"dr"
.Lconst27:
	.asciz	"StackLimit\n"

	.section	.bss$107,"bw"
	.p2align	3
gi_floor:
	.quad	0

	.section	.bss$108,"bw"
	.p2align	2
gi_depth:
	.long	0

	.section	.bss$109,"bw"
	.p2align	4
gi_read_stdin.pending:
	.zero	1539

	.section	.bss$110,"bw"
	.p2align	3
gi_read_stdin.first:
	.quad	0

	.section	.bss$111,"bw"
	.p2align	3
gi_read_stdin.end:
	.quad	0

	.section	.rdata$112,"dr"
.Lconst28:
	.asciz	"-"

	.section	.rdata$113,"dr"
.Lconst29:
	.asciz	"ReadError\n"

	.section	.bss$114,"bw"
	.globl	gi_argc
	.p2align	2
gi_argc:
	.long	0

	.section	.bss$115,"bw"
	.globl	gi_argv
	.p2align	3
gi_argv:
	.quad	0

	.section	.rdata$116,"dr"
.Lconst1:
	.asciz	"DivideByZero\n"

	.section	.rdata$117,"dr"
.Lconst2:
	.asciz	"OutOfMemory\n"

	.section	.rdata$118,"dr"
.Lconst6:
	.asciz	"InvalidUtf8\n"

	.section	.rdata$119,"dr"
.Lconst9:
	.asciz	"Utf8Boundary\n"

	.section	.bss$120,"bw"
	.p2align	3
gi_icu_once:
	.quad	0

	.section	.bss$121,"bw"
	.p2align	3
gi_map_open:
	.quad	0

	.section	.bss$122,"bw"
	.p2align	3
gi_map_close:
	.quad	0

	.section	.bss$123,"bw"
	.p2align	3
gi_map_lower:
	.quad	0

	.section	.bss$124,"bw"
	.p2align	3
gi_map_upper:
	.quad	0

	.section	.bss$125,"bw"
	.p2align	3
gi_map_fold:
	.quad	0

	.section	.rdata$126,"dr"
.Lconst19:
	.asciz	"UnicodeError\n"

	.section	.bss$127,"bw"
	.p2align	3
gi_case_context:
	.quad	0

	.section	.rdata$128,"dr"
.Lconst31:
	.asciz	"ucasemap_open"

	.section	.rdata$129,"dr"
.Lconst32:
	.asciz	"ucasemap_close"

	.section	.rdata$130,"dr"
.Lconst33:
	.asciz	"ucasemap_utf8ToLower"

	.section	.rdata$131,"dr"
.Lconst34:
	.asciz	"ucasemap_utf8ToUpper"

	.section	.rdata$132,"dr"
.Lconst35:
	.asciz	"ucasemap_utf8FoldCase"

	.section	.rdata$133,"dr"
	.p2align	1
.Lconst30:
	.short	105
	.short	99
	.short	117
	.short	46
	.short	100
	.short	108
	.short	108
	.short	0

	.section	.rdata$134,"dr"
.Lconst36:
	.zero	1

	.section	.rdata$135,"dr"
	.p2align	1
.Lconst18:
	.zero	2

	.section	.bss$136,"bw"
	.p2align	3
gi_normal_once:
	.quad	0

	.section	.bss$137,"bw"
	.p2align	4
gi_forms:
	.zero	32

	.section	.bss$138,"bw"
	.p2align	3
gi_transform:
	.quad	0

	.section	.bss$139,"bw"
	.p2align	3
gi_from_utf8:
	.quad	0

	.section	.bss$140,"bw"
	.p2align	3
gi_to_utf8:
	.quad	0

	.section	.rdata$141,"dr"
.Lconst37:
	.asciz	"unorm2_getNFCInstance"

	.section	.rdata$142,"dr"
.Lconst38:
	.asciz	"unorm2_getNFDInstance"

	.section	.rdata$143,"dr"
.Lconst39:
	.asciz	"unorm2_getNFKCInstance"

	.section	.rdata$144,"dr"
.Lconst40:
	.asciz	"unorm2_getNFKDInstance"

	.section	.rdata$145,"dr"
.Lconst41:
	.asciz	"unorm2_normalize"

	.section	.rdata$146,"dr"
.Lconst42:
	.asciz	"u_strFromUTF8"

	.section	.rdata$147,"dr"
.Lconst43:
	.asciz	"u_strToUTF8"

	.section	.rdata$148,"dr"
.Lconst25:
	.asciz	"WriteError\n"
