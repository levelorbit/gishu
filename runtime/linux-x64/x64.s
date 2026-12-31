	.section	.text.000,"ax"
	.globl	gi_overflow
gi_overflow:
	pushq	%rax
	leaq	.L.str(%rip), %rdi
	pushq	$9
	popq	%rsi
	callq	gi_fault_line

	.section	.text.001,"ax"
	.globl	gi_fault_line
	.p2align	4
gi_fault_line:
	pushq	%rax
	movq	%rsi, %rdx
	movq	%rdi, %rsi
	movl	$2, %edi
	callq	gi_write
	movl	$1, %edi
	callq	exit@PLT

	.section	.text.002,"ax"
	.globl	gi_add
	.p2align	4
gi_add:
	addq	%rsi, %rdi
	jo	.LBB2_2
	movq	%rdi, %rax
	retq
.LBB2_2:
	pushq	%rax
	callq	gi_overflow

	.section	.text.003,"ax"
	.globl	gi_sub
	.p2align	4
gi_sub:
	subq	%rsi, %rdi
	jo	.LBB3_2
	movq	%rdi, %rax
	retq
.LBB3_2:
	pushq	%rax
	callq	gi_overflow

	.section	.text.004,"ax"
	.globl	gi_mul
	.p2align	4
gi_mul:
	imulq	%rsi, %rdi
	jo	.LBB4_2
	movq	%rdi, %rax
	retq
.LBB4_2:
	pushq	%rax
	callq	gi_overflow

	.section	.text.005,"ax"
	.globl	gi_div
	.p2align	4
gi_div:
	leaq	1(%rsi), %rax
	cmpq	$1, %rax
	jbe	.LBB5_5
	movq	%rdi, %rax
	orq	%rsi, %rax
	shrq	$32, %rax
	je	.LBB5_2
	movq	%rdi, %rax
	cqto
	idivq	%rsi
	retq
.LBB5_2:
	movl	%edi, %eax
	xorl	%edx, %edx
	divl	%esi
	retq
.LBB5_5:
	xorl	%edx, %edx
	jmp	gi_edge_divisor

	.section	.text.006,"ax"
gi_edge_divisor:
	pushq	%rax
	testq	%rsi, %rsi
	je	.LBB6_3
	negq	%rdi
	jo	.LBB6_4
	xorl	%eax, %eax
	testl	%edx, %edx
	cmoveq	%rdi, %rax
	popq	%rcx
	retq
.LBB6_3:
	leaq	.L.str.13(%rip), %rdi
	pushq	$13
	popq	%rsi
	callq	gi_fault_line
.LBB6_4:
	callq	gi_overflow

	.section	.text.007,"ax"
	.globl	gi_mod
	.p2align	4
gi_mod:
	leaq	1(%rsi), %rax
	cmpq	$1, %rax
	jbe	.LBB7_5
	movq	%rdi, %rax
	orq	%rsi, %rax
	shrq	$32, %rax
	je	.LBB7_2
	movq	%rdi, %rax
	cqto
	idivq	%rsi
	movq	%rdx, %rax
	retq
.LBB7_2:
	movl	%edi, %eax
	xorl	%edx, %edx
	divl	%esi
	movl	%edx, %eax
	retq
.LBB7_5:
	movl	$1, %edx
	jmp	gi_edge_divisor

	.section	.text.008,"ax"
	.globl	gi_sequence
	.p2align	4
gi_sequence:
	testq	%rsi, %rsi
	sete	%al
	testq	%rdi, %rdi
	setns	%cl
	testb	%al, %cl
	jne	.LBB8_1
	movq	%rsi, %rdx
	jmp	gi_alloc
.LBB8_1:
	shlq	$5, %rdi
	leaq	gi_sequence.empty(%rip), %rax
	addq	%rdi, %rax
	retq

	.section	.text.009,"ax"
	.p2align	4
gi_alloc:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	cmpq	$1, %rdi
	movabsq	$576460752303423485, %rax
	movabsq	$1152921504606846971, %rcx
	cmoveq	%rax, %rcx
	testq	%rdi, %rdi
	movabsq	$9223372036854775775, %rax
	cmovneq	%rcx, %rax
	cmpq	%rax, %rdx
	ja	.LBB9_6
	movq	%rdx, %rbx
	movq	%rsi, %r14
	movq	%rdi, %r15
	cmpq	$1, %rdi
	sete	%al
	addb	$3, %al
	xorl	%edx, %edx
	testq	%rdi, %rdi
	movzbl	%al, %ecx
	cmovel	%edx, %ecx
	movq	%rbx, %rdi
	shlq	%cl, %rdi
	addq	$32, %rdi
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB9_3
	callq	*(%rax)
	testq	%rax, %rax
	je	.LBB9_7
.LBB9_5:
	movq	$1, (%rax)
	movq	%r15, 8(%rax)
	movq	%r14, 16(%rax)
	movq	%rbx, 24(%rax)
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB9_3:
	callq	malloc@PLT
	testq	%rax, %rax
	jne	.LBB9_5
.LBB9_7:
	leaq	.L.str.14(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line
.LBB9_6:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line

	.section	.text.010,"ax"
	.globl	gi_empty
	.p2align	4
gi_empty:
	leaq	gi_sequence.empty+32(%rip), %rax
	retq

	.section	.text.011,"ax"
	.globl	gi_retain
	.p2align	4
gi_retain:
	testq	%rdi, %rdi
	je	.LBB11_4
	movq	(%rdi), %rax
	cmpq	$-1, %rax
	je	.LBB11_4
	incq	%rax
	jo	.LBB11_5
	movq	%rax, (%rdi)
.LBB11_4:
	movq	%rdi, %rax
	retq
.LBB11_5:
	pushq	%rax
	callq	gi_overflow

	.section	.text.012,"ax"
	.globl	gi_drop
	.p2align	4
gi_drop:
	testq	%rdi, %rdi
	je	.LBB12_31
	pushq	%rbx
	movq	(%rdi), %rax
	cmpq	$-1, %rax
	je	.LBB12_30
	decq	%rax
	movq	%rax, (%rdi)
	je	.LBB12_3
.LBB12_30:
	popq	%rbx
.LBB12_31:
	xorl	%eax, %eax
	retq
	.p2align	4
.LBB12_26:
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB12_28
	callq	*24(%rax)
.LBB12_29:
	movq	%rbx, %rdi
	testq	%rbx, %rbx
	je	.LBB12_30
.LBB12_3:
	movq	(%rdi), %rbx
	movq	8(%rdi), %rax
	testq	%rax, %rax
	js	.LBB12_32
	cmpq	$1, %rax
	jne	.LBB12_14
	movq	24(%rdi), %rcx
	testq	%rcx, %rcx
	jns	.LBB12_15
	movq	8(%rcx,%rdi), %rcx
	testq	%rcx, %rcx
	jne	.LBB12_8
	jmp	.LBB12_26
	.p2align	4
.LBB12_28:
	callq	free@PLT
	jmp	.LBB12_29
	.p2align	4
.LBB12_32:
	movq	%rax, %rcx
	notq	%rcx
	testq	%rcx, %rcx
	je	.LBB12_26
.LBB12_8:
	leaq	32(%rdi), %rdx
	jmp	.LBB12_9
	.p2align	4
.LBB12_13:
	leaq	-1(%rcx), %rsi
	andq	%rsi, %rcx
	je	.LBB12_26
.LBB12_9:
	rep	bsfq %rcx, %rsi
	leal	(,%rsi,8), %r8d
	shll	$4, %esi
	testq	%rax, %rax
	cmovsq	%r8, %rsi
	movq	(%rdx,%rsi), %rsi
	testq	%rsi, %rsi
	je	.LBB12_13
	movq	(%rsi), %r8
	cmpq	$-1, %r8
	je	.LBB12_13
	decq	%r8
	movq	%r8, (%rsi)
	jne	.LBB12_13
	movq	%rbx, (%rsi)
	movq	%rsi, %rbx
	jmp	.LBB12_13
	.p2align	4
.LBB12_14:
	movq	%rax, %rcx
	orq	$2, %rcx
	cmpq	$3, %rcx
	jne	.LBB12_26
.LBB12_15:
	movq	16(%rdi), %rcx
	testq	%rcx, %rcx
	jle	.LBB12_26
	leaq	32(%rdi), %rdx
	movq	%rdx, %rsi
	xorl	%r8d, %r8d
	jmp	.LBB12_17
	.p2align	4
.LBB12_25:
	incq	%r8
	addq	$16, %rsi
	decq	%rcx
	je	.LBB12_26
.LBB12_17:
	cmpq	$3, %rax
	jne	.LBB12_19
	leaq	(%rdx,%r8,8), %r9
	jmp	.LBB12_21
	.p2align	4
.LBB12_19:
	cmpq	$1, %rax
	jne	.LBB12_25
	cmpq	$0, 8(%rsi)
	movq	%rsi, %r9
	je	.LBB12_25
.LBB12_21:
	movq	(%r9), %r9
	testq	%r9, %r9
	je	.LBB12_25
	movq	(%r9), %r10
	cmpq	$-1, %r10
	je	.LBB12_25
	decq	%r10
	movq	%r10, (%r9)
	jne	.LBB12_25
	movq	%rbx, (%r9)
	movq	%r9, %rbx
	jmp	.LBB12_25

	.section	.text.013,"ax"
	.globl	gi_at
	.p2align	4
gi_at:
	cmpq	16(%rdi), %rsi
	jae	.LBB13_5
	leaq	32(%rdi), %rax
	cmpq	$1, 8(%rdi)
	je	.LBB13_2
	leaq	(%rax,%rsi,8), %rax
	movq	(%rax), %rax
	retq
.LBB13_2:
	shlq	$4, %rsi
	addq	%rsi, %rax
	movq	(%rax), %rax
	retq
.LBB13_5:
	pushq	%rax
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.014,"ax"
	.globl	gi_count
	.p2align	4
gi_count:
	movq	16(%rdi), %rax
	retq

	.section	.text.015,"ax"
	.globl	gi_get
	.p2align	4
gi_get:
	pushq	%rax
	movq	8(%rdi), %rax
	testq	%rax, %rax
	je	.LBB15_6
	cmpq	16(%rdi), %rsi
	jae	.LBB15_7
	addq	$32, %rdi
	cmpq	$1, %rax
	je	.LBB15_3
	leaq	(%rdi,%rsi,8), %rdi
.LBB15_5:
	movq	(%rdi), %rax
	popq	%rcx
	retq
.LBB15_3:
	shlq	$4, %rsi
	addq	%rsi, %rdi
	jmp	.LBB15_5
.LBB15_6:
	leaq	.L.str.1(%rip), %rdi
	movl	$19, %esi
	callq	gi_fault_line
.LBB15_7:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.016,"ax"
	.globl	gi_utf8
	.p2align	4
gi_utf8:
	cmpq	$0, 8(%rdi)
	jne	.LBB16_2
	addq	$32, %rdi
	movq	%rdi, %rax
	retq
.LBB16_2:
	pushq	%rax
	leaq	.L.str.2(%rip), %rdi
	movl	$14, %esi
	callq	gi_fault_line

	.section	.text.017,"ax"
	.globl	gi_reserve
	.p2align	4
gi_reserve:
	testq	%rsi, %rsi
	js	.LBB17_3
	cmpq	24(%rdi), %rsi
	jg	gi_unique
	movq	%rdi, %rax
	retq
.LBB17_3:
	pushq	%rax
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.018,"ax"
	.p2align	4
gi_unique:
	pushq	%r15
	pushq	%r14
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	movq	%rdi, %rbx
	movq	(%rdi), %rax
	movq	16(%rdi), %r15
	cmpq	%r15, %rsi
	movq	%r15, %r12
	cmovgq	%rsi, %r12
	cmpq	$1, %rax
	jne	.LBB18_2
	cmpq	24(%rbx), %r12
	jle	.LBB18_26
.LBB18_2:
	cmpq	%r15, %rsi
	setle	%cl
	movabsq	$4611686018427387903, %rdx
	cmpq	%rdx, %r15
	setg	%dl
	orb	%cl, %dl
	jne	.LBB18_4
	cmpq	$5, %r15
	movl	$4, %ecx
	cmovgeq	%r15, %rcx
	addq	%rcx, %rcx
	cmpq	%r12, %rcx
	cmovgq	%rcx, %r12
.LBB18_4:
	cmpq	$1, %rax
	jne	.LBB18_9
	cmpq	$0, 24(%rbx)
	js	.LBB18_9
	movq	gi_allocator(%rip), %rax
	movq	8(%rbx), %rcx
	cmpq	$1, %rcx
	movabsq	$576460752303423485, %rdx
	movabsq	$1152921504606846971, %rsi
	cmoveq	%rdx, %rsi
	testq	%rcx, %rcx
	movabsq	$9223372036854775775, %rdx
	cmovneq	%rsi, %rdx
	testq	%rax, %rax
	je	.LBB18_29
	cmpq	%rdx, %r12
	ja	.LBB18_41
	cmpq	$1, %rcx
	sete	%dl
	addb	$3, %dl
	xorl	%esi, %esi
	testq	%rcx, %rcx
	movzbl	%dl, %ecx
	cmovel	%esi, %ecx
	movq	%r12, %rsi
	shlq	%cl, %rsi
	addq	$32, %rsi
	movq	%rbx, %rdi
	callq	*16(%rax)
	jmp	.LBB18_31
.LBB18_9:
	movq	8(%rbx), %rdi
	movq	%r15, %rsi
	movq	%r12, %rdx
	callq	gi_alloc
	movq	%rax, %r14
	testq	%r15, %r15
	je	.LBB18_11
	leaq	32(%r14), %rdi
	leaq	32(%rbx), %rsi
	movq	8(%rbx), %rax
	cmpq	$1, %rax
	sete	%cl
	addb	$3, %cl
	xorl	%edx, %edx
	testq	%rax, %rax
	movzbl	%cl, %ecx
	cmovel	%edx, %ecx
	movq	%r15, %rdx
	shlq	%cl, %rdx
	callq	memcpy@PLT
.LBB18_11:
	movq	8(%rbx), %rax
	movq	%rax, %rcx
	orq	$2, %rcx
	cmpq	$3, %rcx
	jne	.LBB18_27
	testq	%r15, %r15
	jle	.LBB18_28
	movq	8(%r14), %rax
	movq	%r14, %rcx
	addq	$32, %rcx
	xorl	%edx, %edx
	movq	%rcx, %rsi
	jmp	.LBB18_16
.LBB18_14:
	btq	%rdx, %rax
	jae	.LBB18_17
	.p2align	4
.LBB18_15:
	incq	%rdx
	addq	$16, %rsi
	cmpq	%rdx, %r15
	je	.LBB18_28
.LBB18_16:
	cmpq	$3, %rax
	jne	.LBB18_22
.LBB18_17:
	leaq	(%rcx,%rdx,8), %rdi
.LBB18_18:
	movq	(%rdi), %rdi
	testq	%rdi, %rdi
	je	.LBB18_15
	movq	(%rdi), %r8
	cmpq	$-1, %r8
	je	.LBB18_15
	incq	%r8
	jo	.LBB18_40
	movq	%r8, (%rdi)
	jmp	.LBB18_15
	.p2align	4
.LBB18_22:
	testq	%rax, %rax
	js	.LBB18_14
	cmpq	$1, %rax
	jne	.LBB18_15
	cmpq	$0, 8(%rsi)
	movq	%rsi, %rdi
	jne	.LBB18_18
	jmp	.LBB18_15
.LBB18_26:
	movq	%rbx, %r14
	jmp	.LBB18_33
.LBB18_27:
	cmpq	$-2, %rax
	jle	.LBB18_34
.LBB18_28:
	movq	%rbx, %rdi
	callq	gi_drop
	jmp	.LBB18_33
.LBB18_29:
	cmpq	%rdx, %r12
	ja	.LBB18_41
	cmpq	$1, %rcx
	sete	%al
	addb	$3, %al
	xorl	%edx, %edx
	testq	%rcx, %rcx
	movzbl	%al, %ecx
	cmovel	%edx, %ecx
	movq	%r12, %rsi
	shlq	%cl, %rsi
	addq	$32, %rsi
	movq	%rbx, %rdi
	callq	realloc@PLT
.LBB18_31:
	movq	%rax, %r14
	testq	%rax, %rax
	je	.LBB18_42
	movq	%r12, 24(%r14)
.LBB18_33:
	movq	%r14, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r14
	popq	%r15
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
	movq	32(%r14,%rcx,8), %rcx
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
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line
.LBB18_42:
	leaq	.L.str.14(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line

	.section	.text.019,"ax"
	.globl	gi_put
	.p2align	4
gi_put:
	cmpq	$1, (%rdi)
	jne	gi_put_general
	cmpq	$2, 8(%rdi)
	jne	gi_put_general
	cmpq	16(%rdi), %rsi
	jae	gi_put_general
	movq	%rdx, 32(%rdi,%rsi,8)
	movq	%rdi, %rax
	retq

	.section	.text.020,"ax"
	.p2align	4
gi_put_general:
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	movq	%rsi, %rbx
	movq	16(%rdi), %rsi
	cmpq	%rsi, %rbx
	jae	.LBB20_22
	movq	%rdx, %r14
	movq	%rdi, %r15
	movq	8(%rdi), %r12
	movq	%r12, %rax
	andq	$-2, %rax
	cmpq	$2, %rax
	jne	.LBB20_7
	cmpq	$1, (%r15)
	je	.LBB20_4
	movq	%r15, %rdi
	callq	gi_unique
	movq	%rax, %r15
.LBB20_4:
	cmpq	$3, %r12
	jne	.LBB20_6
	movq	32(%r15,%rbx,8), %rdi
	callq	gi_drop
.LBB20_6:
	movq	%r14, 32(%r15,%rbx,8)
	jmp	.LBB20_21
.LBB20_7:
	movq	%rcx, %r13
	movq	%r15, %rdi
	callq	gi_unique
	movq	%rax, %r12
	movq	%rax, %r15
	movq	8(%rax), %rax
	cmpq	$3, %rax
	jne	.LBB20_9
.LBB20_8:
	movq	32(%r15,%rbx,8), %rdi
	jmp	.LBB20_18
.LBB20_9:
	testq	%rax, %rax
	js	.LBB20_13
	cmpq	$1, %rax
	jne	.LBB20_17
	movq	%rbx, %rax
	shlq	$4, %rax
	cmpq	$0, 40(%r15,%rax)
	je	.LBB20_17
	leaq	32(%r12), %rcx
	movq	(%rcx,%rax), %rdi
	jmp	.LBB20_18
.LBB20_13:
	btq	%rbx, %rax
	jae	.LBB20_8
.LBB20_17:
	xorl	%edi, %edi
.LBB20_18:
	callq	gi_drop
	addq	$32, %r12
	cmpq	$1, 8(%r15)
	jne	.LBB20_20
	shlq	$4, %rbx
	movq	%r14, (%r12,%rbx)
	movq	%r13, 8(%r12,%rbx)
	jmp	.LBB20_21
.LBB20_20:
	movq	%r14, (%r12,%rbx,8)
.LBB20_21:
	movq	%r15, %rax
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB20_22:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.021,"ax"
	.globl	gi_append
	.p2align	4
gi_append:
	movq	16(%rdi), %rax
	testq	%rax, %rax
	je	gi_append_general
	cmpq	$1, 8(%rdi)
	je	gi_append_general
	cmpq	$1, (%rdi)
	jne	gi_append_general
	cmpq	24(%rdi), %rax
	jge	gi_append_general
	leaq	1(%rax), %rcx
	movq	%rcx, 16(%rdi)
	movq	%rsi, 32(%rdi,%rax,8)
	movq	%rdi, %rax
	retq

	.section	.text.022,"ax"
	.p2align	4
gi_append_general:
	pushq	%r15
	pushq	%r14
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	movq	16(%rdi), %r12
	movq	%r12, %rbx
	incq	%rbx
	jo	.LBB22_11
	movq	%rdx, %r14
	movq	%rsi, %r15
	cmpq	$1, (%rdi)
	jne	.LBB22_3
	cmpq	24(%rdi), %r12
	jl	.LBB22_4
.LBB22_3:
	movq	%rbx, %rsi
	callq	gi_unique
	movq	%rax, %rdi
.LBB22_4:
	testq	%r12, %r12
	jne	.LBB22_7
	cmpq	$1, 8(%rdi)
	je	.LBB22_7
	cmpq	$1, %r14
	movl	$3, %eax
	sbbq	$0, %rax
	movq	%rax, 8(%rdi)
.LBB22_7:
	leaq	32(%rdi), %rax
	cmpq	$1, 8(%rdi)
	jne	.LBB22_9
	shlq	$4, %r12
	movq	%r15, (%rax,%r12)
	movq	%r14, 8(%rax,%r12)
	jmp	.LBB22_10
.LBB22_9:
	movq	%r15, (%rax,%r12,8)
.LBB22_10:
	movq	%rbx, 16(%rdi)
	movq	%rdi, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB22_11:
	callq	gi_overflow

	.section	.text.023,"ax"
	.globl	gi_text_equal
	.p2align	4
gi_text_equal:
	movl	$1, %eax
	cmpq	%rsi, %rdi
	je	.LBB23_4
	movq	16(%rdi), %rdx
	cmpq	16(%rsi), %rdx
	jne	.LBB23_2
	pushq	%rax
	addq	$32, %rdi
	addq	$32, %rsi
	callq	memcmp@PLT
	movl	%eax, %ecx
	xorl	%eax, %eax
	testl	%ecx, %ecx
	sete	%al
	addq	$8, %rsp
.LBB23_4:
	retq
.LBB23_2:
	xorl	%eax, %eax
	retq

	.section	.text.024,"ax"
	.globl	gi_equal
	.p2align	4
gi_equal:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$248, %rsp
	movq	%rsi, %rdx
	movl	$1, %eax
	cmpq	%rsi, %rdi
	je	.LBB24_45
	movq	%rdi, %rsi
	xorps	%xmm0, %xmm0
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
	movaps	%xmm0, 48(%rsp)
	leaq	48(%rsp), %rbx
	movq	%rbx, 8(%rsp)
	movq	$0, 16(%rsp)
	movq	$8, 24(%rsp)
	leaq	8(%rsp), %rdi
	callq	gi_pair
	movl	%eax, %ebp
	testl	%eax, %eax
	je	.LBB24_40
	cmpq	$0, 16(%rsp)
	je	.LBB24_40
	xorl	%ecx, %ecx
.LBB24_4:
	movq	8(%rsp), %rax
	movq	%rcx, 32(%rsp)
	leaq	(%rcx,%rcx,2), %rcx
	movq	(%rax,%rcx,8), %r11
	movq	8(%rax,%rcx,8), %r12
	leaq	32(%r11), %r14
	leaq	32(%r12), %r13
	movl	$1, %ebx
	xorl	%r15d, %r15d
	xorl	%ebp, %ebp
	jmp	.LBB24_7
	.p2align	4
.LBB24_5:
	leaq	8(%rsp), %rdi
	movq	%rbx, 40(%rsp)
	movq	%r11, %rbx
	callq	gi_pair
	movq	%rbx, %r11
	movq	40(%rsp), %rbx
	testl	%eax, %eax
	sete	%al
.LBB24_6:
	incq	%rbp
	addq	$2, %rbx
	addq	$8, %r15
	testb	%al, %al
	jne	.LBB24_39
.LBB24_7:
	cmpq	16(%r11), %rbp
	jge	.LBB24_38
	movq	8(%r11), %rax
	cmpq	$3, %rax
	jne	.LBB24_10
.LBB24_9:
	movq	(%r14,%rbp,8), %rsi
	jmp	.LBB24_19
	.p2align	4
.LBB24_10:
	testq	%rax, %rax
	js	.LBB24_14
	cmpq	$1, %rax
	jne	.LBB24_18
	cmpq	$0, (%r14,%rbx,8)
	je	.LBB24_18
	movq	-8(%r14,%rbx,8), %rsi
	jmp	.LBB24_19
.LBB24_14:
	btq	%rbp, %rax
	jae	.LBB24_9
.LBB24_18:
	xorl	%esi, %esi
.LBB24_19:
	movq	8(%r12), %rcx
	cmpq	$3, %rcx
	jne	.LBB24_21
.LBB24_20:
	movq	(%r13,%rbp,8), %rdx
	jmp	.LBB24_30
	.p2align	4
.LBB24_21:
	testq	%rcx, %rcx
	js	.LBB24_25
	cmpq	$1, %rcx
	jne	.LBB24_29
	cmpq	$0, (%r13,%rbx,8)
	je	.LBB24_29
	movq	-8(%r13,%rbx,8), %rdx
	jmp	.LBB24_30
.LBB24_25:
	btq	%rbp, %rcx
	jae	.LBB24_20
.LBB24_29:
	xorl	%edx, %edx
.LBB24_30:
	movq	%rsi, %rdi
	orq	%rdx, %rdi
	jne	.LBB24_5
	cmpq	$1, %rax
	je	.LBB24_36
	leaq	(%r14,%r15), %rax
	cmpq	16(%r12), %rbp
	jae	.LBB24_46
.LBB24_33:
	cmpq	$1, %rcx
	je	.LBB24_37
	leaq	(%r15,%r13), %rcx
.LBB24_35:
	movq	(%rax), %rax
	cmpq	(%rcx), %rax
	setne	%al
	jmp	.LBB24_6
.LBB24_36:
	movq	%rbp, %rax
	shlq	$4, %rax
	addq	%r14, %rax
	cmpq	16(%r12), %rbp
	jb	.LBB24_33
	jmp	.LBB24_46
.LBB24_37:
	movq	%rbp, %rcx
	shlq	$4, %rcx
	addq	%r13, %rcx
	jmp	.LBB24_35
	.p2align	4
.LBB24_38:
	movq	32(%rsp), %rcx
	incq	%rcx
	movl	$1, %ebp
	cmpq	16(%rsp), %rcx
	leaq	48(%rsp), %rbx
	jb	.LBB24_4
	jmp	.LBB24_40
.LBB24_39:
	xorl	%ebp, %ebp
	leaq	48(%rsp), %rbx
.LBB24_40:
	movq	8(%rsp), %rdi
	cmpq	%rbx, %rdi
	je	.LBB24_44
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB24_43
	callq	*24(%rax)
	jmp	.LBB24_44
.LBB24_43:
	callq	free@PLT
.LBB24_44:
	movl	%ebp, %eax
.LBB24_45:
	addq	$248, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB24_46:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.025,"ax"
	.p2align	4
gi_pair:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$24, %rsp
	movb	$1, %bpl
	cmpq	%rdx, %rsi
	je	.LBB25_8
	testq	%rsi, %rsi
	sete	%al
	testq	%rdx, %rdx
	sete	%cl
	orb	%al, %cl
	jne	.LBB25_7
	movq	8(%rsi), %rcx
	movq	8(%rdx), %r8
	testq	%rcx, %rcx
	je	.LBB25_9
	testq	%r8, %r8
	je	.LBB25_7
	movq	16(%rsi), %rax
	cmpq	16(%rdx), %rax
	jne	.LBB25_7
	xorq	$2, %rcx
	xorq	$2, %r8
	orq	%rcx, %r8
	jne	.LBB25_16
	addq	$32, %rsi
	addq	$32, %rdx
	shlq	$3, %rax
	jmp	.LBB25_12
.LBB25_9:
	cmpq	%r8, %rcx
	jne	.LBB25_7
	movq	16(%rsi), %rax
	cmpq	16(%rdx), %rax
	jne	.LBB25_7
	addq	$32, %rsi
	addq	$32, %rdx
.LBB25_12:
	movq	%rsi, %rdi
	movq	%rdx, %rsi
	movq	%rax, %rdx
	callq	memcmp@PLT
	testl	%eax, %eax
	sete	%bpl
	jmp	.LBB25_8
.LBB25_7:
	xorl	%ebp, %ebp
.LBB25_8:
	movzbl	%bpl, %eax
	addq	$24, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB25_16:
	movl	$2654435761, %r14d
	movq	16(%rdi), %r15
	movq	%r15, %rax
	shrq	%rax
	cmpq	%rax, 8(%rdi)
	jne	.LBB25_36
	movabsq	$384307168202282326, %rax
	cmpq	%rax, %r15
	jae	.LBB25_42
	movq	%rsi, 16(%rsp)
	movq	%rdx, 8(%rsp)
	movq	(%rdi), %rbx
	leaq	(%r15,%r15), %rax
	movq	%rdi, (%rsp)
	movq	%rax, 16(%rdi)
	movq	gi_allocator(%rip), %rcx
	movl	$24, %esi
	movq	%rax, %rdi
	testq	%rcx, %rcx
	je	.LBB25_21
	callq	*8(%rcx)
	jmp	.LBB25_22
.LBB25_21:
	callq	calloc@PLT
.LBB25_22:
	movq	(%rsp), %rdi
	movq	%rax, (%rdi)
	testq	%rax, %rax
	movq	8(%rsp), %rdx
	movq	16(%rsp), %rsi
	je	.LBB25_43
	movq	8(%rdi), %rcx
	testq	%rcx, %rcx
	je	.LBB25_31
	movq	16(%rdi), %r8
	decq	%r8
	xorl	%r9d, %r9d
	jmp	.LBB25_26
	.p2align	4
.LBB25_25:
	incq	%r9
	leaq	(%r11,%r11,2), %r10
	movq	%r9, 16(%rax,%r10,8)
	cmpq	%rcx, %r9
	je	.LBB25_31
.LBB25_26:
	leaq	(,%r9,8), %r10
	leaq	(%r10,%r10,2), %r11
	movq	(%rbx,%r11), %r10
	movq	%r10, (%rax,%r11)
	movq	8(%rbx,%r11), %r12
	movq	%r12, 8(%rax,%r11)
	movq	%r10, %r11
	shrq	$3, %r11
	movq	%r12, %r13
	shrq	$3, %r13
	imulq	%r14, %r13
	addq	%r11, %r13
	movq	%r13, %r11
	shrq	$19, %r11
	xorq	%r13, %r11
	jmp	.LBB25_28
	.p2align	4
.LBB25_27:
	incq	%r11
.LBB25_28:
	andq	%r8, %r11
	leaq	(%r11,%r11,2), %r13
	movq	16(%rax,%r13,8), %r13
	testq	%r13, %r13
	je	.LBB25_25
	leaq	(%r13,%r13,2), %r13
	cmpq	%r10, -24(%rax,%r13,8)
	jne	.LBB25_27
	leaq	(%rax,%r13,8), %r13
	cmpq	%r12, -16(%r13)
	jne	.LBB25_27
	jmp	.LBB25_25
.LBB25_31:
	cmpq	$8, %r15
	jbe	.LBB25_36
	movq	gi_allocator(%rip), %rax
	movq	%rbx, %rdi
	testq	%rax, %rax
	je	.LBB25_34
	callq	*24(%rax)
	jmp	.LBB25_35
.LBB25_34:
	callq	free@PLT
.LBB25_35:
	movq	8(%rsp), %rdx
	movq	16(%rsp), %rsi
	movq	(%rsp), %rdi
.LBB25_36:
	movq	%rsi, %rax
	shrq	$3, %rax
	movq	%rdx, %r8
	shrq	$3, %r8
	imulq	%r14, %r8
	addq	%rax, %r8
	movq	%r8, %rcx
	shrq	$19, %rcx
	xorq	%r8, %rcx
	movq	(%rdi), %rax
	movq	16(%rdi), %r8
	decq	%r8
	jmp	.LBB25_38
	.p2align	4
.LBB25_37:
	incq	%rcx
.LBB25_38:
	andq	%r8, %rcx
	leaq	(%rcx,%rcx,2), %r9
	movq	16(%rax,%r9,8), %r9
	testq	%r9, %r9
	je	.LBB25_41
	leaq	(%r9,%r9,2), %r9
	cmpq	%rsi, -24(%rax,%r9,8)
	jne	.LBB25_37
	leaq	(%rax,%r9,8), %r9
	cmpq	%rdx, -16(%r9)
	jne	.LBB25_37
	jmp	.LBB25_8
.LBB25_41:
	leaq	(%rcx,%rcx,2), %rcx
	movq	8(%rdi), %r8
	leaq	(%r8,%r8,2), %r9
	movq	%rsi, (%rax,%r9,8)
	movq	%rdx, 8(%rax,%r9,8)
	incq	%r8
	movq	%r8, 8(%rdi)
	movq	%r8, 16(%rax,%rcx,8)
	jmp	.LBB25_8
.LBB25_42:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line
.LBB25_43:
	leaq	.L.str.14(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line

	.section	.text.026,"ax"
	.globl	gi_valid_utf8
	.p2align	4
gi_valid_utf8:
	testq	%rsi, %rsi
	je	.LBB26_1
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	xorl	%edx, %edx
	movl	$2, %r8d
	jmp	.LBB26_4
	.p2align	4
.LBB26_5:
	addq	%rcx, %rdx
	cmpq	%rsi, %rdx
	jae	.LBB26_6
.LBB26_4:
	movzbl	(%rdi,%rdx), %r9d
	movl	$1, %ecx
	testb	%r9b, %r9b
	jns	.LBB26_5
	cmpb	$-16, %r9b
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %r9b
	cmovbl	%r8d, %ecx
	leal	11(%r9), %r10d
	xorl	%eax, %eax
	cmpb	$-51, %r10b
	jb	.LBB26_18
	movq	%rsi, %r10
	subq	%rdx, %r10
	cmpq	%rcx, %r10
	jb	.LBB26_18
	movl	$127, %ebx
	shrl	%cl, %ebx
	leaq	(%rdi,%rdx), %r14
	andl	%r9d, %ebx
	movl	$1, %r15d
	.p2align	4
.LBB26_10:
	movl	%ebx, %r10d
	movzbl	(%r14,%r15), %ebx
	cmpb	$-65, %bl
	jg	.LBB26_18
	movl	%r10d, %r11d
	shll	$6, %r11d
	andl	$63, %ebx
	orl	%r11d, %ebx
	incq	%r15
	cmpq	%r15, %rcx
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
	jne	.LBB26_5
	jmp	.LBB26_18
.LBB26_1:
	movl	$1, %eax
	retq
.LBB26_6:
	movl	$1, %eax
.LBB26_18:
	popq	%rbx
	popq	%r14
	popq	%r15
	retq

	.section	.text.027,"ax"
	.globl	gi_string
	.p2align	4
gi_string:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	testq	%rsi, %rsi
	je	.LBB27_1
	movq	%rdi, %rbx
	xorl	%eax, %eax
	movl	$2, %edx
	jmp	.LBB27_3
	.p2align	4
.LBB27_4:
	addq	%rcx, %rax
	cmpq	%rsi, %rax
	jae	.LBB27_5
.LBB27_3:
	movzbl	(%rbx,%rax), %edi
	movl	$1, %ecx
	testb	%dil, %dil
	jns	.LBB27_4
	cmpb	$-16, %dil
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %dil
	cmovbl	%edx, %ecx
	leal	11(%rdi), %r8d
	cmpb	$-51, %r8b
	jb	.LBB27_18
	movq	%rsi, %r8
	subq	%rax, %r8
	cmpq	%rcx, %r8
	jb	.LBB27_18
	movl	$127, %r10d
	shrl	%cl, %r10d
	leaq	(%rbx,%rax), %r11
	andl	%edi, %r10d
	movl	$1, %r14d
	.p2align	4
.LBB27_10:
	movl	%r10d, %r8d
	movzbl	(%r11,%r14), %r10d
	cmpb	$-65, %r10b
	jg	.LBB27_18
	movl	%r8d, %r9d
	shll	$6, %r9d
	andl	$63, %r10d
	orl	%r9d, %r10d
	incq	%r14
	cmpq	%r14, %rcx
	jne	.LBB27_10
	andb	$-16, %dil
	cmpb	$-32, %dil
	jne	.LBB27_14
	cmpl	$2048, %r9d
	jb	.LBB27_18
.LBB27_14:
	cmpl	$4, %ecx
	jne	.LBB27_16
	cmpl	$65536, %r9d
	jb	.LBB27_18
.LBB27_16:
	cmpl	$1114111, %r9d
	ja	.LBB27_18
	andl	$67108832, %r8d
	cmpl	$864, %r8d
	jne	.LBB27_4
.LBB27_18:
	leaq	.L.str.15(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line
.LBB27_5:
	testq	%rsi, %rsi
	js	.LBB27_6
	xorl	%edi, %edi
	movq	%rsi, %r15
	movq	%rsi, %rdx
	callq	gi_alloc
	movq	%rax, %r14
	leaq	32(%rax), %rdi
	movq	%rbx, %rsi
	movq	%r15, %rdx
	callq	memcpy@PLT
	jmp	.LBB27_20
.LBB27_1:
	leaq	gi_sequence.empty(%rip), %r14
.LBB27_20:
	movq	%r14, %rax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB27_6:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line

	.section	.rodata.028,"a"
	.p2align	4
.LCPI28_0:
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
.LCPI28_1:
	.quad	1
	.quad	1

	.section	.text.029,"ax"
	.globl	gi_len
	.p2align	4
gi_len:
	movq	16(%rdi), %rcx
	testq	%rcx, %rcx
	jle	.LBB28_1
	cmpq	$8, %rcx
	jae	.LBB28_5
	xorl	%edx, %edx
	xorl	%eax, %eax
	jmp	.LBB28_4
.LBB28_1:
	xorl	%eax, %eax
	retq
.LBB28_5:
	movabsq	$9223372036854775800, %rdx
	andq	%rcx, %rdx
	pxor	%xmm0, %xmm0
	xorl	%eax, %eax
	movdqa	.LCPI28_0(%rip), %xmm4
	movdqa	.LCPI28_1(%rip), %xmm5
	pxor	%xmm3, %xmm3
	pxor	%xmm2, %xmm2
	pxor	%xmm1, %xmm1
	.p2align	4
.LBB28_6:
	movd	32(%rdi,%rax), %xmm6
	movd	36(%rdi,%rax), %xmm7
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
	cmpq	%rax, %rdx
	jne	.LBB28_6
	paddq	%xmm0, %xmm2
	paddq	%xmm3, %xmm1
	paddq	%xmm2, %xmm1
	pshufd	$238, %xmm1, %xmm0
	paddq	%xmm1, %xmm0
	movq	%xmm0, %rax
	jmp	.LBB28_8
.LBB28_4:
	xorl	%esi, %esi
	cmpb	$-64, 32(%rdi,%rdx)
	setge	%sil
	addq	%rsi, %rax
	incq	%rdx
.LBB28_8:
	cmpq	%rdx, %rcx
	jne	.LBB28_4
	retq

	.section	.text.030,"ax"
	.globl	gi_byte_at
	.p2align	4
gi_byte_at:
	cmpq	16(%rdi), %rsi
	jae	.LBB29_2
	movzbl	32(%rdi,%rsi), %eax
	retq
.LBB29_2:
	pushq	%rax
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.031,"ax"
	.globl	gi_slice
	.p2align	4
gi_slice:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	movq	%rdx, %r14
	movq	%rsi, %r15
	movq	%rdi, %rbx
	callq	gi_check_slice
	testq	%r15, %r15
	jne	.LBB30_7
	cmpq	16(%rbx), %r14
	jne	.LBB30_7
	testq	%rbx, %rbx
	je	.LBB30_3
	movq	(%rbx), %rax
	cmpq	$-1, %rax
	je	.LBB30_11
	incq	%rax
	jo	.LBB30_12
	movq	%rax, (%rbx)
	jmp	.LBB30_11
.LBB30_7:
	subq	%r15, %r14
	js	.LBB30_13
	jne	.LBB30_10
	leaq	gi_sequence.empty(%rip), %rbx
	jmp	.LBB30_11
.LBB30_10:
	addq	%rbx, %r15
	addq	$32, %r15
	xorl	%edi, %edi
	movq	%r14, %rsi
	movq	%r14, %rdx
	callq	gi_alloc
	movq	%rax, %rbx
	leaq	32(%rax), %rdi
	movq	%r15, %rsi
	movq	%r14, %rdx
	callq	memcpy@PLT
.LBB30_11:
	movq	%rbx, %rax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB30_3:
	xorl	%ebx, %ebx
	jmp	.LBB30_11
.LBB30_13:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line
.LBB30_12:
	callq	gi_overflow

	.section	.text.032,"ax"
	.p2align	4
gi_check_slice:
	pushq	%rax
	testq	%rsi, %rsi
	js	.LBB31_10
	cmpq	%rdx, %rsi
	jg	.LBB31_10
	movq	16(%rdi), %rax
	cmpq	%rax, %rdx
	jg	.LBB31_10
	cmpq	%rax, %rsi
	ja	.LBB31_10
	jge	.LBB31_6
	cmpb	$-65, 32(%rdi,%rsi)
	jle	.LBB31_11
.LBB31_6:
	cmpq	%rax, %rdx
	ja	.LBB31_10
	jge	.LBB31_9
	cmpb	$-65, 32(%rdi,%rdx)
	jle	.LBB31_11
.LBB31_9:
	popq	%rax
	retq
.LBB31_10:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line
.LBB31_11:
	leaq	.L.str.16(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line

	.section	.text.033,"ax"
	.globl	gi_concat
	.p2align	4
gi_concat:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	movq	16(%rsi), %r14
	testq	%r14, %r14
	je	.LBB32_1
	movq	%rsi, %rbx
	movq	16(%rdi), %rbp
	testq	%rbp, %rbp
	je	.LBB32_3
	movq	%rbp, %r15
	addq	%r14, %r15
	jo	.LBB32_11
	movq	%rdi, %r12
	movq	%r15, %rsi
	callq	gi_unique
	movq	%rax, %r13
	leaq	(%rax,%rbp), %rdi
	addq	$32, %rdi
	cmpq	%rbx, %r12
	cmoveq	%rax, %rbx
	addq	$32, %rbx
	movq	%rbx, %rsi
	movq	%r14, %rdx
	callq	memcpy@PLT
	movq	%r15, 16(%r13)
	movq	%r13, %rbx
	jmp	.LBB32_10
.LBB32_1:
	movq	%rdi, %rbx
	jmp	.LBB32_10
.LBB32_3:
	testq	%rbx, %rbx
	je	.LBB32_7
	movq	(%rbx), %rax
	cmpq	$-1, %rax
	je	.LBB32_7
	incq	%rax
	jo	.LBB32_11
	movq	%rax, (%rbx)
.LBB32_7:
	callq	gi_drop
.LBB32_10:
	movq	%rbx, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB32_11:
	callq	gi_overflow

	.section	.text.034,"ax"
	.globl	gi_add_slice
	.p2align	4
gi_add_slice:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	movq	%rcx, %r13
	movq	%rdx, %r15
	movq	%rsi, %r14
	movq	%rdi, %rbx
	movq	%rsi, %rdi
	movq	%rdx, %rsi
	movq	%rcx, %rdx
	callq	gi_check_slice
	movq	%r13, %r12
	subq	%r15, %r12
	je	.LBB33_7
	testq	%r15, %r15
	jne	.LBB33_3
	cmpq	16(%r14), %r13
	jne	.LBB33_3
	movq	%rbx, %rdi
	movq	%r14, %rsi
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	jmp	gi_concat
.LBB33_3:
	movq	16(%rbx), %rax
	movq	%rax, %rbp
	addq	%r12, %rbp
	jo	.LBB33_9
	movq	%rax, (%rsp)
	movq	%rbp, %rsi
	cmpq	24(%rbx), %rbp
	jle	.LBB33_6
	movq	16(%r14), %rax
	cmpq	$96, %rax
	movl	$96, %esi
	cmovlq	%rax, %rsi
	cmpq	%rbp, %rsi
	cmovleq	%rbp, %rsi
.LBB33_6:
	movq	%rbx, %rdi
	callq	gi_unique
	movq	%rax, %r13
	movq	(%rsp), %rax
	leaq	(%rax,%r13), %rdi
	addq	$32, %rdi
	cmpq	%rbx, %r14
	cmoveq	%r13, %r14
	leaq	(%r14,%r15), %rsi
	addq	$32, %rsi
	movq	%r12, %rdx
	callq	memcpy@PLT
	movq	%rbp, 16(%r13)
	movq	%r13, %rbx
.LBB33_7:
	movq	%rbx, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB33_9:
	callq	gi_overflow

	.section	.text.035,"ax"
	.globl	gi_text_int
	.p2align	4
gi_text_int:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	subq	$32, %rsp
	movq	%rdi, %rcx
	negq	%rcx
	cmovsq	%rdi, %rcx
	movl	$23, %esi
	movabsq	$-3689348814741910323, %r8
	.p2align	4
.LBB34_1:
	movq	%rcx, %rax
	mulq	%r8
	shrq	$3, %rdx
	leal	(%rdx,%rdx), %eax
	leal	(%rax,%rax,4), %eax
	movl	%ecx, %r9d
	subl	%eax, %r9d
	orb	$48, %r9b
	movb	%r9b, (%rsp,%rsi)
	decq	%rsi
	cmpq	$9, %rcx
	movq	%rdx, %rcx
	ja	.LBB34_1
	testq	%rdi, %rdi
	js	.LBB34_4
	incq	%rsi
	cmpq	$25, %rsi
	jge	.LBB34_10
.LBB34_6:
	cmpq	$24, %rsi
	jne	.LBB34_8
	leaq	gi_sequence.empty(%rip), %rax
	jmp	.LBB34_9
.LBB34_8:
	movl	$24, %ebx
	subq	%rsi, %rbx
	leaq	(%rsp,%rsi), %r14
	xorl	%edi, %edi
	movq	%rbx, %rsi
	movq	%rbx, %rdx
	callq	gi_alloc
	movq	%rax, %r15
	leaq	32(%rax), %rdi
	movq	%r14, %rsi
	movq	%rbx, %rdx
	callq	memcpy@PLT
	movq	%r15, %rax
.LBB34_9:
	addq	$32, %rsp
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB34_4:
	movb	$45, (%rsp,%rsi)
	cmpq	$25, %rsi
	jl	.LBB34_6
.LBB34_10:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line

	.section	.text.036,"ax"
	.globl	gi_add_int
	.p2align	4
gi_add_int:
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$32, %rsp
	leaq	24(%rsp), %rbx
	movq	%rsi, %rcx
	negq	%rcx
	cmovsq	%rsi, %rcx
	leaq	23(%rsp), %r8
	movabsq	$-3689348814741910323, %r9
	.p2align	4
.LBB35_1:
	movq	%rcx, %rax
	mulq	%r9
	shrq	$3, %rdx
	leal	(%rdx,%rdx), %eax
	leal	(%rax,%rax,4), %eax
	movl	%ecx, %r10d
	subl	%eax, %r10d
	orb	$48, %r10b
	movb	%r10b, (%r8)
	decq	%r8
	cmpq	$9, %rcx
	movq	%rdx, %rcx
	ja	.LBB35_1
	testq	%rsi, %rsi
	js	.LBB35_4
	incq	%r8
	jmp	.LBB35_5
.LBB35_4:
	movb	$45, (%r8)
.LBB35_5:
	movq	%rbx, %r14
	subq	%r8, %r14
	movq	16(%rdi), %r13
	movq	%r13, %r15
	addq	%r14, %r15
	jo	.LBB35_7
	movq	%r15, %rsi
	callq	gi_unique
	movq	%rax, %r12
	leaq	(%rax,%r13), %rdi
	addq	$32, %rdi
	subq	%r14, %rbx
	movq	%rbx, %rsi
	movq	%r14, %rdx
	callq	memcpy@PLT
	movq	%r15, 16(%r12)
	movq	%r12, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB35_7:
	callq	gi_overflow

	.section	.text.037,"ax"
	.globl	gi_text_bool
	.p2align	4
gi_text_bool:
	xorl	%eax, %eax
	testq	%rdi, %rdi
	setne	%al
	leaq	(%rax,%rax,4), %rax
	leaq	gi_text_bool.literals(%rip), %rcx
	leaq	(%rcx,%rax,8), %rax
	retq

	.section	.text.038,"ax"
	.globl	gi_text_repeat
	.p2align	4
gi_text_repeat:
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	testq	%rsi, %rsi
	js	.LBB37_15
	movq	%rsi, %rbx
	movq	16(%rdi), %r14
	cmpq	$1, %rsi
	setne	%al
	testq	%r14, %r14
	setne	%cl
	testb	%cl, %al
	je	.LBB37_2
	imulq	%r14, %rbx
	jo	.LBB37_16
	testq	%rbx, %rbx
	je	.LBB37_9
	movq	%rdi, %r13
	xorl	%edi, %edi
	movq	%rbx, %rsi
	movq	%rbx, %rdx
	callq	gi_alloc
	movq	%rax, %r15
	movq	%rax, %r12
	addq	$32, %r12
	addq	$32, %r13
	movq	%r12, %rdi
	movq	%r13, %rsi
	movq	%r14, %rdx
	callq	memcpy@PLT
	cmpq	%rbx, %r14
	jge	.LBB37_13
	.p2align	4
.LBB37_11:
	movq	%rbx, %r13
	subq	%r14, %r13
	cmpq	%r13, %r14
	cmovlq	%r14, %r13
	leaq	(%r12,%r14), %rdi
	movq	%r12, %rsi
	movq	%r13, %rdx
	callq	memcpy@PLT
	addq	%r13, %r14
	cmpq	%rbx, %r14
	jl	.LBB37_11
.LBB37_13:
	movq	%r15, %rdi
	jmp	.LBB37_14
.LBB37_2:
	testq	%rdi, %rdi
	je	.LBB37_3
	movq	(%rdi), %rax
	cmpq	$-1, %rax
	je	.LBB37_14
	incq	%rax
	jo	.LBB37_16
	movq	%rax, (%rdi)
	jmp	.LBB37_14
.LBB37_3:
	xorl	%edi, %edi
	jmp	.LBB37_14
.LBB37_9:
	leaq	gi_sequence.empty(%rip), %rdi
.LBB37_14:
	movq	%rdi, %rax
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB37_15:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line
.LBB37_16:
	callq	gi_overflow

	.section	.text.039,"ax"
	.globl	gi_text_join
	.p2align	4
gi_text_join:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$40, %rsp
	movq	%rsi, 8(%rsp)
	movq	16(%rdi), %r14
	testq	%r14, %r14
	je	.LBB38_6
	movq	%rdi, %rbx
	cmpq	$1, %r14
	jne	.LBB38_7
	movq	32(%rbx), %rax
	testq	%rax, %rax
	je	.LBB38_16
	movq	%rax, %rcx
	movq	(%rax), %rax
	cmpq	$-1, %rax
	je	.LBB38_33
	incq	%rax
	jo	.LBB38_35
	movq	%rax, (%rcx)
.LBB38_33:
	movq	%rcx, %rax
	jmp	.LBB38_34
.LBB38_6:
	leaq	gi_sequence.empty(%rip), %rax
	jmp	.LBB38_34
.LBB38_7:
	movq	8(%rsp), %rax
	movq	16(%rax), %r15
	leaq	-1(%r14), %rdx
	imulq	%r15, %rdx
	jo	.LBB38_35
	testq	%r14, %r14
	jle	.LBB38_14
	movq	8(%rbx), %rax
	leaq	32(%rbx), %rcx
	xorl	%esi, %esi
	movq	%rcx, %rdi
	movq	%r14, %r8
	.p2align	4
.LBB38_10:
	movq	%rdi, %r9
	cmpq	$1, %rax
	je	.LBB38_13
.LBB38_11:
	movq	(%r9), %r9
	addq	16(%r9), %rdx
	jo	.LBB38_35
	incq	%rsi
	addq	$8, %rdi
	decq	%r8
	jne	.LBB38_10
	jmp	.LBB38_14
.LBB38_13:
	movq	%rsi, %r9
	shlq	$4, %r9
	addq	%rcx, %r9
	jmp	.LBB38_11
.LBB38_14:
	testq	%rdx, %rdx
	je	.LBB38_17
	xorl	%edi, %edi
	movq	%rdx, %rsi
	callq	gi_alloc
	testq	%r14, %r14
	jg	.LBB38_18
	jmp	.LBB38_34
.LBB38_16:
	xorl	%eax, %eax
	jmp	.LBB38_34
.LBB38_17:
	leaq	gi_sequence.empty(%rip), %rax
	testq	%r14, %r14
	jle	.LBB38_34
.LBB38_18:
	movq	%rax, 16(%rsp)
	cmpq	$0, 16(%rbx)
	je	.LBB38_36
	movq	%r14, 24(%rsp)
	movq	16(%rsp), %rax
	movq	%rax, %r14
	leaq	32(%rax), %r13
	leaq	32(%rbx), %r12
	movq	(%r12), %rsi
	movq	16(%rsi), %rbp
	testq	%rbp, %rbp
	je	.LBB38_21
	addq	$32, %rsi
	movq	%r13, %rdi
	movq	%rbp, %rdx
	callq	memcpy@PLT
	addq	%rbp, %r13
.LBB38_21:
	cmpq	$1, 24(%rsp)
	jne	.LBB38_23
	movq	%r14, %rax
	jmp	.LBB38_34
.LBB38_23:
	addq	$32, 8(%rsp)
	movq	%r12, 32(%rsp)
	addq	$8, %r12
	movl	$1, %r14d
	jmp	.LBB38_25
	.p2align	4
.LBB38_24:
	incq	%r14
	addq	$8, %r12
	cmpq	%r14, 24(%rsp)
	je	.LBB38_32
.LBB38_25:
	testq	%r15, %r15
	je	.LBB38_27
	movq	%r13, %rdi
	movq	8(%rsp), %rsi
	movq	%r15, %rdx
	callq	memcpy@PLT
	addq	%r15, %r13
.LBB38_27:
	cmpq	16(%rbx), %r14
	jae	.LBB38_36
	cmpq	$1, 8(%rbx)
	movq	%r12, %rax
	je	.LBB38_31
.LBB38_29:
	movq	(%rax), %rsi
	movq	16(%rsi), %rbp
	testq	%rbp, %rbp
	je	.LBB38_24
	addq	$32, %rsi
	movq	%r13, %rdi
	movq	%rbp, %rdx
	callq	memcpy@PLT
	addq	%rbp, %r13
	jmp	.LBB38_24
.LBB38_31:
	movq	%r14, %rax
	shlq	$4, %rax
	addq	32(%rsp), %rax
	jmp	.LBB38_29
.LBB38_32:
	movq	16(%rsp), %rax
.LBB38_34:
	addq	$40, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB38_35:
	callq	gi_overflow
.LBB38_36:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.040,"ax"
	.globl	gi_text_trim
	.p2align	4
gi_text_trim:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r12
	pushq	%rbx
	movq	16(%rdi), %rdx
	testq	%rdx, %rdx
	je	.LBB39_1
	leaq	32(%rdi), %rax
	xorl	%esi, %esi
	movabsq	$4294983168, %r8
	movl	$2, %r9d
	jmp	.LBB39_3
	.p2align	4
.LBB39_27:
	addq	%rcx, %rsi
	cmpq	%rdx, %rsi
	jae	.LBB39_28
.LBB39_3:
	movzbl	(%rax,%rsi), %r11d
	movl	$1, %ecx
	testb	%r11b, %r11b
	js	.LBB39_5
	movl	%r11d, %r10d
	jmp	.LBB39_16
	.p2align	4
.LBB39_5:
	cmpb	$-16, %r11b
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %r11b
	cmovbl	%r9d, %ecx
	leal	11(%r11), %r10d
	cmpb	$-51, %r10b
	jb	.LBB39_57
	movq	%rdx, %r10
	subq	%rsi, %r10
	cmpq	%rcx, %r10
	jb	.LBB39_57
	movl	$127, %r10d
	shrl	%cl, %r10d
	leaq	(%rax,%rsi), %r14
	andl	%r11d, %r10d
	movl	$1, %r15d
	.p2align	4
.LBB39_8:
	movl	%r10d, %ebx
	movzbl	(%r14,%r15), %r10d
	cmpb	$-65, %r10b
	jg	.LBB39_57
	movl	%ebx, %ebp
	shll	$6, %ebp
	andl	$63, %r10d
	orl	%ebp, %r10d
	incq	%r15
	cmpq	%r15, %rcx
	jne	.LBB39_8
	andb	$-16, %r11b
	cmpb	$-32, %r11b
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
	cmpl	$132, %r10d
	jg	.LBB39_19
	cmpl	$32, %r10d
	ja	.LBB39_22
	movl	%r10d, %r11d
	btq	%r11, %r8
	jb	.LBB39_27
	jmp	.LBB39_22
	.p2align	4
.LBB39_19:
	cmpl	$133, %r10d
	je	.LBB39_27
	cmpl	$160, %r10d
	je	.LBB39_27
	cmpl	$5760, %r10d
	je	.LBB39_27
.LBB39_22:
	cmpl	$12288, %r10d
	je	.LBB39_27
	cmpl	$8287, %r10d
	je	.LBB39_27
	cmpl	$8239, %r10d
	je	.LBB39_27
	leal	-8192(%r10), %r11d
	cmpl	$11, %r11d
	jb	.LBB39_27
	andl	$2097150, %r10d
	cmpl	$8232, %r10d
	je	.LBB39_27
.LBB39_28:
	cmpq	%rsi, %rdx
	jbe	.LBB39_56
	movl	$2, %r9d
	jmp	.LBB39_30
.LBB39_54:
	leal	-8203(%r11), %ecx
	cmpl	$-11, %ecx
	setb	%cl
	movl	%r11d, %ebx
	andl	$2097150, %ebx
	cmpl	$8232, %ebx
	setne	%bl
	cmpl	$8239, %r11d
	setne	%bpl
	andb	%bl, %bpl
	cmpl	$8287, %r11d
	setne	%bl
	andb	%cl, %bl
	andb	%bpl, %bl
	cmpl	$12288, %r11d
	setne	%cl
	testb	%cl, %bl
	jne	.LBB39_55
	.p2align	4
.LBB39_50:
	cmpq	%rsi, %rdx
	jbe	.LBB39_56
.LBB39_30:
	movq	%rdx, %r10
	leaq	-1(%rdx), %rcx
	cmpq	%rcx, %rsi
	movq	%rcx, %rdx
	cmovbq	%rsi, %rdx
	jae	.LBB39_33
	.p2align	4
.LBB39_31:
	movzbl	(%rax,%rcx), %ebx
	cmpb	$-64, %bl
	jge	.LBB39_34
	decq	%rcx
	cmpq	%rsi, %rcx
	ja	.LBB39_31
.LBB39_33:
	movzbl	(%rax,%rdx), %ebx
	jmp	.LBB39_35
	.p2align	4
.LBB39_34:
	movq	%rcx, %rdx
.LBB39_35:
	movzbl	%bl, %r11d
	testb	%r11b, %r11b
	jns	.LBB39_47
	cmpb	$-16, %bl
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %bl
	cmovbl	%r9d, %ecx
	leal	11(%rbx), %ebp
	cmpb	$-51, %bpl
	jb	.LBB39_57
	movq	%r10, %r14
	subq	%rdx, %r14
	cmpq	%rcx, %r14
	jb	.LBB39_57
	movl	$127, %ebp
	shrl	%cl, %ebp
	leaq	(%rax,%rdx), %r15
	andl	%r11d, %ebp
	movl	$1, %r12d
	movl	%ebp, %r11d
	.p2align	4
.LBB39_39:
	movl	%r11d, %ebp
	movzbl	(%r15,%r12), %r11d
	cmpb	$-65, %r11b
	jg	.LBB39_57
	movl	%ebp, %r14d
	shll	$6, %r14d
	andl	$63, %r11d
	orl	%r14d, %r11d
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
	cmpl	$132, %r11d
	jg	.LBB39_51
	cmpl	$32, %r11d
	ja	.LBB39_54
	movl	%r11d, %ecx
	btq	%rcx, %r8
	jb	.LBB39_50
	jmp	.LBB39_54
	.p2align	4
.LBB39_51:
	cmpl	$133, %r11d
	je	.LBB39_50
	cmpl	$160, %r11d
	je	.LBB39_50
	cmpl	$5760, %r11d
	je	.LBB39_50
	jmp	.LBB39_54
.LBB39_1:
	xorl	%esi, %esi
	xorl	%edx, %edx
.LBB39_56:
	popq	%rbx
	popq	%r12
	popq	%r14
	popq	%r15
	popq	%rbp
	jmp	gi_slice
.LBB39_55:
	movq	%r10, %rdx
	jmp	.LBB39_56
.LBB39_57:
	leaq	.L.str.15(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line

	.section	.text.041,"ax"
	.globl	gi_scan
	.p2align	4
gi_scan:
	pushq	%r14
	pushq	%rbx
	pushq	%rax
	testq	%rsi, %rsi
	js	.LBB40_6
	movq	16(%rdi), %rbx
	movq	%rbx, %rax
	subq	%rsi, %rax
	jle	.LBB40_5
	cmpq	$255, %rdx
	jbe	.LBB40_4
	movq	%rbx, %rsi
	jmp	.LBB40_5
.LBB40_4:
	leaq	(%rdi,%rsi), %rcx
	addq	$32, %rcx
	addq	$32, %rdi
	movq	%rdi, %r14
	movq	%rcx, %rdi
	movl	%edx, %esi
	movq	%rax, %rdx
	callq	memchr@PLT
	movq	%rax, %rsi
	subq	%r14, %rsi
	testq	%rax, %rax
	cmoveq	%rbx, %rsi
.LBB40_5:
	movq	%rsi, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	retq
.LBB40_6:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.042,"ax"
	.globl	gi_text_find_from
	.p2align	4
gi_text_find_from:
	pushq	%rbx
	movq	%rsi, %rax
	movq	16(%rdi), %rsi
	subq	%rdx, %rsi
	jb	.LBB41_13
	jle	.LBB41_3
	cmpb	$-65, 32(%rdi,%rdx)
	jle	.LBB41_14
.LBB41_3:
	movq	16(%rax), %rcx
	cmpq	$1, %rcx
	sete	%r8b
	cmpq	$16, %rsi
	setge	%r9b
	andb	%r8b, %r9b
	addq	$32, %rax
	cmpb	$1, %r9b
	jne	.LBB41_11
	movzbl	(%rax), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm0
	movdqu	32(%rdi,%rdx), %xmm1
	pcmpeqb	%xmm0, %xmm1
	pmovmskb	%xmm1, %r8d
	testl	%r8d, %r8d
	je	.LBB41_6
	xorl	%eax, %eax
	jmp	.LBB41_10
.LBB41_11:
	movq	%rdx, %rsi
	movq	%rdx, %rbx
	movq	%rax, %rdx
	callq	gi_find_text
	addq	%rax, %rbx
	testq	%rax, %rax
	movq	$-1, %rax
	cmovnsq	%rbx, %rax
	popq	%rbx
	retq
.LBB41_6:
	leaq	(%rdi,%rdx), %rcx
	addq	$32, %rcx
	addq	$-16, %rsi
	xorl	%eax, %eax
	.p2align	4
.LBB41_7:
	cmpq	%rsi, %rax
	je	.LBB41_8
	addq	$16, %rax
	cmpq	%rsi, %rax
	cmovaeq	%rsi, %rax
	movdqu	(%rcx,%rax), %xmm1
	pcmpeqb	%xmm0, %xmm1
	pmovmskb	%xmm1, %r8d
	testl	%r8d, %r8d
	je	.LBB41_7
.LBB41_10:
	rep	bsfl %r8d, %ecx
	movzwl	%cx, %ecx
	addq	%rax, %rcx
	addq	%rcx, %rdx
	testq	%rcx, %rcx
	movq	$-1, %rax
	cmovnsq	%rdx, %rax
	popq	%rbx
	retq
.LBB41_8:
	movq	$-1, %rax
	popq	%rbx
	retq
.LBB41_13:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line
.LBB41_14:
	leaq	.L.str.16(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line

	.section	.text.043,"ax"
	.p2align	4
gi_find_text:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$72, %rsp
	testq	%rcx, %rcx
	je	.LBB42_1
	movq	%rcx, %rbx
	movq	16(%rdi), %rbp
	subq	%rsi, %rbp
	subq	%rcx, %rbp
	jae	.LBB42_3
.LBB42_50:
	movq	$-1, %r12
	jmp	.LBB42_51
.LBB42_1:
	xorl	%r12d, %r12d
.LBB42_51:
	movq	%r12, %rax
	addq	$72, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB42_3:
	movq	%rdx, %r14
	leaq	(%rdi,%rsi), %r12
	addq	$32, %r12
	cmpq	$33, %rbx
	jb	.LBB42_34
	cmpq	$65, %rbp
	jb	.LBB42_34
	movl	$1, %r8d
	xorl	%ecx, %ecx
	xorl	%eax, %eax
	movl	$1, %esi
	movl	$1, %r13d
	xorl	%edx, %edx
	jmp	.LBB42_6
	.p2align	4
.LBB42_7:
	incq	%rdx
	cmpq	%r13, %rdx
	cmoveq	%rcx, %rdx
	movl	$0, %edi
	cmoveq	%r13, %rdi
	addq	%rsi, %rdi
.LBB42_11:
	leaq	(%rdi,%rdx), %r8
	movq	%rdi, %rsi
	cmpq	%rbx, %r8
	jae	.LBB42_12
.LBB42_6:
	leaq	(%r14,%rax), %rdi
	movzbl	(%rdx,%rdi), %r9d
	movzbl	(%r14,%r8), %r8d
	cmpb	%r8b, %r9b
	je	.LBB42_7
	leaq	1(%rsi), %rdi
	cmpb	%r8b, %r9b
	jbe	.LBB42_9
	addq	%rdx, %rdi
	movq	%rdi, %r13
	subq	%rax, %r13
	xorl	%edx, %edx
	jmp	.LBB42_11
	.p2align	4
.LBB42_9:
	movl	$1, %r13d
	xorl	%edx, %edx
	movq	%rsi, %rax
	jmp	.LBB42_11
.LBB42_34:
	movzbl	(%r14), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm1
	movzbl	-1(%r14,%rbx), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm3
	leaq	-15(%rbp), %rax
	cmpq	$-17, %rax
	ja	.LBB42_45
	movdqu	(%r12), %xmm0
	movdqa	%xmm1, %xmm2
	movdqu	-1(%r12,%rbx), %xmm1
	movdqa	%xmm2, 48(%rsp)
	pcmpeqb	%xmm2, %xmm0
	pcmpeqb	%xmm3, %xmm1
	pand	%xmm0, %xmm1
	pmovmskb	%xmm1, %r13d
	cmpq	$2, %rbx
	ja	.LBB42_38
	testw	%r13w, %r13w
	je	.LBB42_38
	xorl	%ebp, %ebp
.LBB42_44:
	rep	bsfl %r13d, %r12d
	addq	%rbp, %r12
	jmp	.LBB42_51
.LBB42_12:
	movl	$1, %r9d
	xorl	%ecx, %ecx
	xorl	%r15d, %r15d
	movl	$1, %edi
	movl	$1, %edx
	xorl	%esi, %esi
	jmp	.LBB42_13
	.p2align	4
.LBB42_14:
	incq	%rsi
	cmpq	%rdx, %rsi
	cmoveq	%rcx, %rsi
	movl	$0, %r8d
	cmoveq	%rdx, %r8
	addq	%rdi, %r8
.LBB42_18:
	leaq	(%r8,%rsi), %r9
	movq	%r8, %rdi
	cmpq	%rbx, %r9
	jae	.LBB42_19
.LBB42_13:
	leaq	(%r14,%r15), %r8
	movzbl	(%rsi,%r8), %r10d
	movzbl	(%r14,%r9), %r9d
	cmpb	%r9b, %r10b
	je	.LBB42_14
	leaq	1(%rdi), %r8
	cmpb	%r9b, %r10b
	jae	.LBB42_16
	addq	%rsi, %r8
	movq	%r8, %rdx
	subq	%r15, %rdx
	xorl	%esi, %esi
	jmp	.LBB42_18
	.p2align	4
.LBB42_16:
	movl	$1, %edx
	xorl	%esi, %esi
	movq	%rdi, %r15
	jmp	.LBB42_18
.LBB42_19:
	cmpq	%r15, %rax
	cmovaq	%rax, %r15
	cmovbq	%rdx, %r13
	movq	%rbx, %rax
	subq	%r13, %rax
	cmpq	%rax, %r15
	ja	.LBB42_21
	leaq	(%r14,%r13), %rsi
	movq	%r14, %rdi
	movq	%r15, %rdx
	movq	%rax, (%rsp)
	callq	memcmp@PLT
	movq	(%rsp), %r10
	testl	%eax, %eax
	je	.LBB42_22
.LBB42_21:
	movq	%rbx, %rax
	subq	%r15, %rax
	leaq	1(%rax), %r13
	cmpq	%rax, %r15
	cmovaq	%r15, %r13
	xorl	%r10d, %r10d
.LBB42_22:
	movq	%r12, %r9
	leaq	-1(%r12), %rax
	movl	$1, %ecx
	subq	%r15, %rcx
	xorl	%edx, %edx
	xorl	%r12d, %r12d
.LBB42_23:
	cmpq	%rdx, %r15
	movq	%rdx, %rsi
	cmovaq	%r15, %rsi
	cmpq	%rbx, %rsi
	jae	.LBB42_27
	leaq	(%r9,%r12), %rdi
	.p2align	4
.LBB42_25:
	movzbl	(%rdi,%rsi), %r8d
	cmpb	(%r14,%rsi), %r8b
	jne	.LBB42_29
	incq	%rsi
	cmpq	%rsi, %rbx
	jne	.LBB42_25
.LBB42_27:
	cmpq	%rdx, %r15
	jbe	.LBB42_51
	leaq	(%rax,%r12), %rsi
	movq	%r15, %rdi
	.p2align	4
.LBB42_31:
	movzbl	(%rsi,%rdi), %r8d
	cmpb	-1(%r14,%rdi), %r8b
	jne	.LBB42_32
	decq	%rdi
	cmpq	%rdx, %rdi
	ja	.LBB42_31
	jmp	.LBB42_51
.LBB42_32:
	movq	%r13, %rsi
	movq	%r10, %rdx
	jmp	.LBB42_33
.LBB42_29:
	addq	%rcx, %rsi
	xorl	%edx, %edx
.LBB42_33:
	addq	%rsi, %r12
	cmpq	%rbp, %r12
	jbe	.LBB42_23
	jmp	.LBB42_50
.LBB42_45:
	movl	$15, %ecx
	subq	%rbp, %rcx
	movq	%r12, %rax
	subq	%rcx, %rax
	movdqu	(%rax), %xmm0
	pcmpeqb	%xmm1, %xmm0
	movdqu	-1(%rax,%rbx), %xmm1
	pcmpeqb	%xmm3, %xmm1
	pand	%xmm0, %xmm1
	pmovmskb	%xmm1, %r13d
	shrl	%cl, %r13d
	testl	%r13d, %r13d
	je	.LBB42_50
	incq	%r12
	movq	%r12, %rbp
	incq	%r14
	leaq	-2(%rbx), %r15
	.p2align	4
.LBB42_47:
	rep	bsfl %r13d, %r12d
	cmpq	$3, %rbx
	jb	.LBB42_51
	leaq	(%r12,%rbp), %rdi
	movq	%r14, %rsi
	movq	%r15, %rdx
	callq	memcmp@PLT
	testl	%eax, %eax
	je	.LBB42_51
	leal	-1(%r13), %eax
	andl	%r13d, %eax
	movl	%eax, %r13d
	jne	.LBB42_47
	jmp	.LBB42_50
.LBB42_38:
	movq	%rax, 32(%rsp)
	leaq	1(%r12), %rax
	movq	%rax, 40(%rsp)
	incq	%r14
	leaq	-2(%rbx), %r15
	xorl	%ebp, %ebp
	movq	%r12, 24(%rsp)
	movdqa	%xmm3, (%rsp)
	.p2align	4
.LBB42_39:
	testl	%r13d, %r13d
	je	.LBB42_41
	rep	bsfl %r13d, %r12d
	addq	%rbp, %r12
	movq	40(%rsp), %rax
	leaq	(%rax,%r12), %rdi
	movq	%r14, %rsi
	movq	%r15, %rdx
	callq	memcmp@PLT
	movdqa	(%rsp), %xmm3
	leal	-1(%r13), %ecx
	andl	%r13d, %ecx
	movl	%ecx, %r13d
	testl	%eax, %eax
	jne	.LBB42_39
	jmp	.LBB42_51
.LBB42_41:
	movq	32(%rsp), %rax
	cmpq	%rax, %rbp
	je	.LBB42_50
	addq	$16, %rbp
	cmpq	%rax, %rbp
	cmovaeq	%rax, %rbp
	movq	24(%rsp), %r12
	leaq	(%r12,%rbp), %rax
	movdqu	(%r12,%rbp), %xmm0
	movdqu	-1(%rbx,%rax), %xmm1
	pcmpeqb	48(%rsp), %xmm0
	pcmpeqb	%xmm3, %xmm1
	pand	%xmm0, %xmm1
	pmovmskb	%xmm1, %r13d
	cmpq	$2, %rbx
	ja	.LBB42_39
	testw	%r13w, %r13w
	je	.LBB42_39
	jmp	.LBB42_44

	.section	.text.044,"ax"
	.globl	gi_text_matches_at
	.p2align	4
gi_text_matches_at:
	movq	%rdx, %rax
	movq	16(%rdi), %rcx
	movq	16(%rsi), %rdx
	testq	%rax, %rax
	sets	%r8b
	subq	%rax, %rcx
	setl	%r9b
	orb	%r8b, %r9b
	cmpq	%rcx, %rdx
	setg	%cl
	orb	%r9b, %cl
	je	.LBB43_2
	xorl	%eax, %eax
	retq
.LBB43_2:
	pushq	%rax
	addq	%rax, %rdi
	addq	$32, %rdi
	addq	$32, %rsi
	callq	memcmp@PLT
	movl	%eax, %ecx
	xorl	%eax, %eax
	testl	%ecx, %ecx
	sete	%al
	addq	$8, %rsp
	retq

	.section	.text.045,"ax"
	.globl	gi_contains
	.p2align	4
gi_contains:
	pushq	%rax
	movq	16(%rsi), %rcx
	leaq	32(%rsi), %rdx
	xorl	%esi, %esi
	callq	gi_find_text
	notq	%rax
	shrq	$63, %rax
	popq	%rcx
	retq

	.section	.text.046,"ax"
	.globl	gi_fill
	.p2align	4
gi_fill:
	testq	%rdi, %rdi
	jle	.LBB45_1
	pushq	%r14
	pushq	%rbx
	pushq	%rax
	movq	%rsi, %rbx
	movq	%rdi, %r14
	movl	$2, %edi
	movq	%r14, %rsi
	movq	%r14, %rdx
	callq	gi_alloc
	cmpq	$4, %r14
	jae	.LBB45_6
	xorl	%ecx, %ecx
	jmp	.LBB45_5
.LBB45_1:
	leaq	gi_sequence.empty+64(%rip), %rax
	retq
.LBB45_6:
	movabsq	$9223372036854775804, %rcx
	andq	%r14, %rcx
	movq	%rbx, %xmm0
	pshufd	$68, %xmm0, %xmm0
	xorl	%edx, %edx
	.p2align	4
.LBB45_7:
	movdqu	%xmm0, 32(%rax,%rdx,8)
	movdqu	%xmm0, 48(%rax,%rdx,8)
	addq	$4, %rdx
	cmpq	%rdx, %rcx
	jne	.LBB45_7
	jmp	.LBB45_8
.LBB45_5:
	movq	%rbx, 32(%rax,%rcx,8)
	incq	%rcx
.LBB45_8:
	cmpq	%rcx, %r14
	jne	.LBB45_5
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	retq

	.section	.rodata.047,"a"
	.p2align	4
.LCPI46_0:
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
.LCPI46_1:
	.quad	2
	.quad	2
.LCPI46_2:
	.quad	4
	.quad	4

	.section	.text.048,"ax"
	.globl	gi_range
	.p2align	4
gi_range:
	testq	%rdi, %rdi
	jle	.LBB46_1
	pushq	%rbx
	movq	%rdi, %rbx
	movl	$2, %edi
	movq	%rbx, %rsi
	movq	%rbx, %rdx
	callq	gi_alloc
	cmpq	$4, %rbx
	jae	.LBB46_6
	xorl	%ecx, %ecx
	jmp	.LBB46_5
.LBB46_1:
	leaq	gi_sequence.empty+64(%rip), %rax
	retq
.LBB46_6:
	movabsq	$9223372036854775804, %rcx
	andq	%rbx, %rcx
	movdqa	.LCPI46_0(%rip), %xmm0
	xorl	%edx, %edx
	movdqa	.LCPI46_1(%rip), %xmm1
	movdqa	.LCPI46_2(%rip), %xmm2
	.p2align	4
.LBB46_7:
	movdqa	%xmm0, %xmm3
	paddq	%xmm1, %xmm3
	movdqu	%xmm0, 32(%rax,%rdx,8)
	movdqu	%xmm3, 48(%rax,%rdx,8)
	addq	$4, %rdx
	paddq	%xmm2, %xmm0
	cmpq	%rdx, %rcx
	jne	.LBB46_7
	jmp	.LBB46_8
.LBB46_5:
	movq	%rcx, 32(%rax,%rcx,8)
	incq	%rcx
.LBB46_8:
	cmpq	%rcx, %rbx
	jne	.LBB46_5
	popq	%rbx
	retq

	.section	.text.049,"ax"
	.globl	gi_filter_count
	.p2align	4
gi_filter_count:
	movl	$1, %ecx
	jmp	gi_filter_scan

	.section	.rodata.050,"a"
	.p2align	4
.LCPI48_0:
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
.LCPI48_1:
	.quad	2
	.quad	2
.LCPI48_2:
	.quad	4
	.quad	4

	.section	.text.051,"ax"
	.p2align	4
gi_filter_scan:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$1144, %rsp
	testq	%rdx, %rdx
	movq	%rdi, %rax
	cmovneq	%rdx, %rax
	movq	16(%rax), %r10
	movq	16(%rsi), %r13
	movq	%rdx, %rax
	orq	%r13, %rax
	movq	%r10, 32(%rsp)
	je	.LBB48_4
	movq	%rdx, %r14
	movq	%rsi, %r15
	movq	%rdi, %r11
	addq	$32, %r15
	testq	%r13, %r13
	je	.LBB48_8
	movzbl	(%r15), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm4
	movzbl	-1(%r15,%r13), %eax
	testq	%r14, %r14
	jne	.LBB48_3
	jmp	.LBB48_9
.LBB48_4:
	testl	%ecx, %ecx
	jne	.LBB48_75
	testq	%r10, %r10
	jle	.LBB48_68
	movl	$2, %edi
	movq	%r10, %rsi
	movq	%r10, %rdx
	callq	gi_alloc
	movq	32(%rsp), %rsi
	movq	%rax, %r10
	cmpq	$4, %rsi
	jae	.LBB48_69
	xorl	%ecx, %ecx
	jmp	.LBB48_74
.LBB48_8:
	pxor	%xmm4, %xmm4
	xorl	%eax, %eax
	testq	%r14, %r14
	jne	.LBB48_3
.LBB48_9:
	cmpq	$3, 8(%r11)
	jne	.LBB48_3
	leaq	32(%r11), %rdx
	testq	%r10, %r10
	jg	.LBB48_13
.LBB48_11:
	xorl	%r10d, %r10d
	testl	%ecx, %ecx
	leaq	gi_sequence.empty+64(%rip), %rax
	cmoveq	%rax, %r10
	jmp	.LBB48_75
.LBB48_3:
	xorl	%edx, %edx
	testq	%r10, %r10
	jle	.LBB48_11
.LBB48_13:
	movl	%ecx, 28(%rsp)
	movzbl	%al, %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm5
	leaq	32(%r14), %rax
	movq	%rax, 56(%rsp)
	leaq	32(%r11), %rax
	movq	%rax, 48(%rsp)
	leaq	-1(%r13), %rax
	movq	%rax, 104(%rsp)
	leaq	-2(%r13), %rbx
	cmpq	$256, %r10
	movl	$256, %eax
	cmovbq	%r10, %rax
	movq	%rax, 96(%rsp)
	movq	$0, (%rsp)
	xorl	%ebp, %ebp
	xorl	%esi, %esi
	movq	%r11, 40(%rsp)
	movq	%rdx, 8(%rsp)
	movdqa	%xmm4, 80(%rsp)
	movdqa	%xmm5, 64(%rsp)
.LBB48_14:
	movq	%rsi, 16(%rsp)
	jmp	.LBB48_17
	.p2align	4
.LBB48_15:
	movq	8(%rsp), %rdx
	movq	16(%rsp), %rsi
.LBB48_16:
	incq	%rbp
	cmpq	%r10, %rbp
	je	.LBB48_64
.LBB48_17:
	movq	%rbp, %r12
	testq	%r14, %r14
	je	.LBB48_22
	cmpq	16(%r14), %rbp
	jae	.LBB48_72
	cmpq	$1, 8(%r14)
	je	.LBB48_50
	movq	56(%rsp), %rax
	leaq	(%rax,%rbp,8), %rax
.LBB48_21:
	movq	(%rax), %r12
.LBB48_22:
	testq	%rdx, %rdx
	je	.LBB48_24
	leaq	(%rdx,%rbp,8), %rax
	jmp	.LBB48_27
	.p2align	4
.LBB48_24:
	cmpq	16(%r11), %r12
	jae	.LBB48_72
	cmpq	$1, 8(%r11)
	je	.LBB48_51
	movq	48(%rsp), %rax
	leaq	(%rax,%r12,8), %rax
.LBB48_27:
	movq	(%rax), %rdi
	movq	16(%rdi), %rax
	subq	%r13, %rax
	jb	.LBB48_16
	cmpq	$7, 104(%rsp)
	ja	.LBB48_47
	cmpq	$15, %rax
	jb	.LBB48_47
	addq	$32, %rdi
	addq	$-15, %rax
	xorl	%r9d, %r9d
	jmp	.LBB48_32
	.p2align	4
.LBB48_31:
	movq	%rcx, %r9
.LBB48_32:
	leaq	16(%r9), %rdx
	cmpq	%rax, %rdx
	movq	%rax, %rcx
	cmovbq	%rdx, %rcx
	leaq	(%rdi,%r9), %r8
	leaq	(%rdi,%rcx), %rsi
	movdqu	(%rdi,%r9), %xmm0
	movdqu	(%rdi,%rcx), %xmm1
	cmpq	$2, %r13
	jb	.LBB48_34
	pcmpeqb	%xmm4, %xmm1
	pcmpeqb	%xmm4, %xmm0
	movdqu	-1(%r8,%r13), %xmm2
	pcmpeqb	%xmm5, %xmm2
	pand	%xmm2, %xmm0
	movdqu	-1(%rsi,%r13), %xmm2
	pcmpeqb	%xmm5, %xmm2
	pand	%xmm2, %xmm1
	jmp	.LBB48_35
	.p2align	4
.LBB48_34:
	pcmpeqb	%xmm4, %xmm0
	pcmpeqb	%xmm4, %xmm1
.LBB48_35:
	movdqa	%xmm0, %xmm2
	por	%xmm1, %xmm2
	psllw	$7, %xmm2
	pmovmskb	%xmm2, %r9d
	testl	%r9d, %r9d
	je	.LBB48_44
	cmpq	$3, %r13
	jb	.LBB48_48
	movzbl	1(%r15), %r9d
	movd	%r9d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	1(%r8), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	1(%rsi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$1, %rbx
	je	.LBB48_43
	movzbl	2(%r15), %r9d
	movd	%r9d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	2(%r8), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	2(%rsi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$2, %rbx
	je	.LBB48_43
	movzbl	3(%r15), %r9d
	movd	%r9d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	3(%r8), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	3(%rsi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$3, %rbx
	je	.LBB48_43
	movzbl	4(%r15), %r9d
	movd	%r9d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	4(%r8), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	4(%rsi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$4, %rbx
	je	.LBB48_43
	movzbl	5(%r15), %r9d
	movd	%r9d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	5(%r8), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	5(%rsi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$5, %rbx
	je	.LBB48_43
	movzbl	6(%r15), %r9d
	movd	%r9d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	6(%r8), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	6(%rsi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	.p2align	4
.LBB48_43:
	por	%xmm1, %xmm0
	psllw	$7, %xmm0
	pmovmskb	%xmm0, %esi
	testl	%esi, %esi
	jne	.LBB48_48
.LBB48_44:
	cmpq	%rdx, %rax
	jbe	.LBB48_15
	addq	$16, %rcx
	cmpq	%rax, %rcx
	jb	.LBB48_31
	movq	%rax, %rcx
	jmp	.LBB48_31
	.p2align	4
.LBB48_47:
	xorl	%esi, %esi
	movq	%r15, %rdx
	movq	%r13, %rcx
	callq	gi_find_text
	movdqa	64(%rsp), %xmm5
	movdqa	80(%rsp), %xmm4
	movq	40(%rsp), %r11
	movq	32(%rsp), %r10
	testq	%rax, %rax
	js	.LBB48_15
.LBB48_48:
	cmpl	$0, 28(%rsp)
	je	.LBB48_52
	incq	(%rsp)
	jmp	.LBB48_15
.LBB48_50:
	movq	%rbp, %rax
	shlq	$4, %rax
	addq	56(%rsp), %rax
	jmp	.LBB48_21
.LBB48_51:
	movq	%r12, %rax
	shlq	$4, %rax
	addq	48(%rsp), %rax
	jmp	.LBB48_27
.LBB48_52:
	movq	(%rsp), %rax
	cmpq	$127, %rax
	movq	8(%rsp), %rdx
	movq	16(%rsp), %rsi
	jg	.LBB48_54
	movq	%r12, 112(%rsp,%rax,8)
	jmp	.LBB48_63
.LBB48_54:
	testq	%rsi, %rsi
	jne	.LBB48_56
	movl	$2, %edi
	movl	$128, %esi
	movq	96(%rsp), %rdx
	callq	gi_alloc
	movq	%rax, 16(%rsp)
	leaq	32(%rax), %rdi
	movl	$1024, %edx
	leaq	112(%rsp), %rsi
	callq	memcpy@PLT
	movq	16(%rsp), %rsi
	movdqa	64(%rsp), %xmm5
	movq	8(%rsp), %rdx
	movdqa	80(%rsp), %xmm4
	movq	40(%rsp), %r11
	movq	32(%rsp), %r10
.LBB48_56:
	movq	16(%rsi), %rax
	testq	%rax, %rax
	je	.LBB48_61
	cmpq	$1, 8(%rsi)
	je	.LBB48_61
	cmpq	$1, (%rsi)
	jne	.LBB48_61
	cmpq	24(%rsi), %rax
	jge	.LBB48_61
	leaq	1(%rax), %rcx
	movq	%rcx, 16(%rsi)
	movq	%r12, 32(%rsi,%rax,8)
	jmp	.LBB48_62
.LBB48_61:
	movq	%rsi, %rdi
	movq	%r12, %rsi
	xorl	%edx, %edx
	callq	gi_append_general
	movdqa	64(%rsp), %xmm5
	movq	8(%rsp), %rdx
	movdqa	80(%rsp), %xmm4
	movq	40(%rsp), %r11
	movq	32(%rsp), %r10
	movq	%rax, %rsi
.LBB48_62:
	movq	(%rsp), %rax
.LBB48_63:
	incq	%rax
	movq	%rax, (%rsp)
	incq	%rbp
	cmpq	%r10, %rbp
	jne	.LBB48_14
	jmp	.LBB48_65
.LBB48_64:
	movq	(%rsp), %r10
	cmpl	$0, 28(%rsp)
	jne	.LBB48_75
.LBB48_65:
	movq	%rsi, %r10
	testq	%rsi, %rsi
	jne	.LBB48_75
	movq	(%rsp), %r14
	testq	%r14, %r14
	je	.LBB48_68
	movl	$2, %edi
	movq	%r14, %rsi
	movq	%r14, %rdx
	callq	gi_alloc
	movq	%rax, %rbx
	leaq	32(%rax), %rdi
	shlq	$3, %r14
	leaq	112(%rsp), %rsi
	movq	%r14, %rdx
	callq	memcpy@PLT
	movq	%rbx, %r10
	jmp	.LBB48_75
.LBB48_68:
	leaq	gi_sequence.empty+64(%rip), %r10
	jmp	.LBB48_75
.LBB48_69:
	movabsq	$9223372036854775804, %rcx
	andq	%rsi, %rcx
	movdqa	.LCPI48_0(%rip), %xmm0
	xorl	%edx, %edx
	movdqa	.LCPI48_1(%rip), %xmm1
	movdqa	.LCPI48_2(%rip), %xmm2
	.p2align	4
.LBB48_70:
	movdqa	%xmm0, %xmm3
	paddq	%xmm1, %xmm3
	movdqu	%xmm0, 32(%r10,%rdx,8)
	movdqu	%xmm3, 48(%r10,%rdx,8)
	addq	$4, %rdx
	paddq	%xmm2, %xmm0
	cmpq	%rdx, %rcx
	jne	.LBB48_70
	jmp	.LBB48_73
.LBB48_72:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line
.LBB48_73:
	cmpq	%rcx, %rsi
	je	.LBB48_75
.LBB48_74:
	movq	%rcx, 32(%r10,%rcx,8)
	incq	%rcx
	jmp	.LBB48_73
.LBB48_75:
	movq	%r10, %rax
	addq	$1144, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq

	.section	.text.052,"ax"
	.globl	gi_text_filter
	.p2align	4
gi_text_filter:
	jmp	gi_filter_rows

	.section	.text.053,"ax"
	.p2align	4
gi_filter_rows:
	xorl	%edx, %edx
	xorl	%ecx, %ecx
	jmp	gi_filter_scan

	.section	.text.054,"ax"
	.globl	gi_text_upper
	.p2align	4
gi_text_upper:
	movl	$1, %esi
	jmp	gi_case

	.section	.rodata.055,"a"
	.p2align	4
.LCPI52_0:
	.long	2147483648
	.long	2147483648
	.long	2147483648
	.long	2147483648
.LCPI52_1:
	.long	2147483674
	.long	2147483674
	.long	2147483674
	.long	2147483674
.LCPI52_2:
	.zero	16,32
.LCPI52_3:
	.long	2147483673
	.long	2147483673
	.long	2147483673
	.long	2147483673
.LCPI52_4:
	.short	8224
	.short	8224
	.zero	2
	.zero	2
	.zero	2
	.zero	2
	.zero	2
	.zero	2

	.section	.text.056,"ax"
	.p2align	4
gi_case:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$24, %rsp
	movq	%rdi, %r15
	movq	16(%rdi), %r13
	testq	%r13, %r13
	jle	.LBB52_17
	movl	%esi, %ebp
	leaq	32(%r15), %r14
	xorl	%ebx, %ebx
	cmpl	$1, %esi
	sete	%bl
	shll	$5, %ebx
	orl	$65, %ebx
	xorl	%eax, %eax
	xorl	%ecx, %ecx
	.p2align	4
.LBB52_2:
	movsbl	(%r14,%rax), %edx
	testl	%edx, %edx
	js	.LBB52_3
	subl	%ebx, %edx
	xorl	%esi, %esi
	cmpl	$26, %edx
	setb	%sil
	orl	%esi, %ecx
	incq	%rax
	cmpq	%rax, %r13
	jne	.LBB52_2
	testl	%ecx, %ecx
	je	.LBB52_17
	xorl	%r12d, %r12d
	xorl	%edi, %edi
	movq	%r13, %rsi
	movq	%r13, %rdx
	callq	gi_alloc
	cmpq	$4, %r13
	setb	%cl
	movq	%rax, %rdx
	subq	%r15, %rdx
	cmpq	$16, %rdx
	setb	%dl
	orb	%cl, %dl
	jne	.LBB52_32
	movabsq	$9223372036854775792, %rcx
	movd	%ebx, %xmm0
	cmpq	$16, %r13
	jae	.LBB52_25
	xorl	%r12d, %r12d
	jmp	.LBB52_29
.LBB52_17:
	testq	%r15, %r15
	je	.LBB52_18
	movq	(%r15), %rax
	cmpq	$-1, %rax
	je	.LBB52_37
	incq	%rax
	jo	.LBB52_40
	movq	%rax, (%r15)
	jmp	.LBB52_37
.LBB52_3:
	movl	$2147483648, %eax
	cmpq	%rax, %r13
	jge	.LBB52_38
	leaq	gi_linux_icu.once(%rip), %rdi
	leaq	gi_resolve_icu(%rip), %rsi
	callq	pthread_once@PLT
	testl	%eax, %eax
	jne	.LBB52_39
	movl	$0, 12(%rsp)
	movq	gi_case_context(%rip), %rax
	movq	%rax, 16(%rsp)
	movl	%r13d, %ebx
	.p2align	4
.LBB52_6:
	leaq	gi_sequence.empty(%rip), %r15
	testl	%ebx, %ebx
	je	.LBB52_8
	movslq	%ebx, %rdx
	xorl	%edi, %edi
	movq	%rdx, %rsi
	callq	gi_alloc
	movq	%rax, %r15
.LBB52_8:
	testl	%ebp, %ebp
	leaq	gi_map_upper(%rip), %rax
	leaq	gi_map_lower(%rip), %rcx
	cmoveq	%rcx, %rax
	cmpl	$2, %ebp
	movl	$0, 12(%rsp)
	leaq	gi_map_fold(%rip), %rcx
	cmoveq	%rcx, %rax
	leaq	32(%r15), %rsi
	movq	16(%rsp), %rdi
	movl	%ebx, %edx
	movq	%r14, %r12
	movq	%r14, %rcx
	movq	%r13, %r14
	movl	%r13d, %r8d
	leaq	12(%rsp), %r9
	callq	*(%rax)
	testl	%eax, %eax
	js	.LBB52_38
	movl	%eax, %r13d
	movl	12(%rsp), %eax
	cmpl	%ebx, %r13d
	jle	.LBB52_11
	cmpl	$15, %eax
	jne	.LBB52_11
	movq	%r15, %rdi
	callq	gi_drop
	movl	%r13d, %ebx
	movq	%r14, %r13
	movq	%r12, %r14
	jmp	.LBB52_6
.LBB52_11:
	cmpl	%ebx, %r13d
	jg	.LBB52_39
	testl	%eax, %eax
	jg	.LBB52_39
	movl	%r13d, %eax
	movq	%rax, 16(%r15)
	jmp	.LBB52_37
.LBB52_18:
	xorl	%r15d, %r15d
	jmp	.LBB52_37
.LBB52_25:
	movq	%r13, %r12
	andq	%rcx, %r12
	pshufd	$0, %xmm0, %xmm1
	xorl	%edx, %edx
	pxor	%xmm2, %xmm2
	movdqa	.LCPI52_0(%rip), %xmm3
	movdqa	.LCPI52_1(%rip), %xmm4
	movdqa	.LCPI52_2(%rip), %xmm5
	.p2align	4
.LBB52_26:
	movdqu	(%r14,%rdx), %xmm6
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
	cmpq	%rdx, %r12
	jne	.LBB52_26
	cmpq	%r12, %r13
	je	.LBB52_36
	testb	$12, %r13b
	je	.LBB52_32
.LBB52_29:
	movq	%r12, %rdx
	addq	$12, %rcx
	movq	%rcx, %r12
	andq	%r13, %r12
	pshufd	$0, %xmm0, %xmm0
	pxor	%xmm1, %xmm1
	movdqa	.LCPI52_0(%rip), %xmm2
	movdqa	.LCPI52_3(%rip), %xmm3
	pcmpeqd	%xmm4, %xmm4
	movdqa	.LCPI52_4(%rip), %xmm5
	.p2align	4
.LBB52_30:
	movd	(%r14,%rdx), %xmm6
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
	cmpq	%rdx, %r12
	jne	.LBB52_30
	cmpq	%r12, %r13
	je	.LBB52_36
.LBB52_32:
	movq	%r12, %rcx
	orq	$1, %rcx
	testb	$1, %r13b
	je	.LBB52_34
	movzbl	(%r14,%r12), %edx
	movl	%edx, %esi
	subl	%ebx, %esi
	cmpl	$26, %esi
	setb	%sil
	shlb	$5, %sil
	xorb	%dl, %sil
	movb	%sil, 32(%rax,%r12)
	movq	%rcx, %r12
.LBB52_34:
	cmpq	%rcx, %r13
	je	.LBB52_36
	.p2align	4
.LBB52_35:
	movzbl	(%r14,%r12), %ecx
	movl	%ecx, %edx
	subl	%ebx, %edx
	cmpl	$26, %edx
	setb	%dl
	shlb	$5, %dl
	xorb	%cl, %dl
	movb	%dl, 32(%rax,%r12)
	movzbl	1(%r14,%r12), %ecx
	movl	%ecx, %edx
	subl	%ebx, %edx
	cmpl	$26, %edx
	setb	%dl
	shlb	$5, %dl
	xorb	%cl, %dl
	movb	%dl, 33(%rax,%r12)
	addq	$2, %r12
	cmpq	%r12, %r13
	jne	.LBB52_35
.LBB52_36:
	movq	%rax, %r15
.LBB52_37:
	movq	%r15, %rax
	addq	$24, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB52_38:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line
.LBB52_39:
	leaq	.L.str.17(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line
.LBB52_40:
	callq	gi_overflow

	.section	.text.057,"ax"
	.globl	gi_text_lower
	.p2align	4
gi_text_lower:
	xorl	%esi, %esi
	jmp	gi_case

	.section	.text.058,"ax"
	.globl	gi_text_fold
	.p2align	4
gi_text_fold:
	movl	$2, %esi
	jmp	gi_case

	.section	.text.059,"ax"
	.globl	gi_text_nfc
	.p2align	4
gi_text_nfc:
	xorl	%esi, %esi
	jmp	gi_normalize

	.section	.text.060,"ax"
	.p2align	4
gi_normalize:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$24, %rsp
	movq	%rdi, %r15
	movq	16(%rdi), %rbx
	leaq	32(%rdi), %r14
	xorl	%eax, %eax
	testq	%rbx, %rbx
	jle	.LBB56_1
	.p2align	4
.LBB56_4:
	cmpb	$0, (%r14,%rax)
	js	.LBB56_1
	incq	%rax
	cmpq	%rax, %rbx
	jne	.LBB56_4
	jmp	.LBB56_6
.LBB56_1:
	cmpq	%rbx, %rax
	jne	.LBB56_2
.LBB56_6:
	testq	%r15, %r15
	je	.LBB56_7
	movq	(%r15), %rax
	cmpq	$-1, %rax
	je	.LBB56_47
	incq	%rax
	jo	.LBB56_48
	movq	%rax, (%r15)
	jmp	.LBB56_47
.LBB56_2:
	movl	$2147483648, %eax
	cmpq	%rax, %rbx
	jge	.LBB56_3
	movl	%esi, %ebp
	leaq	gi_linux_icu.once(%rip), %rdi
	leaq	gi_resolve_icu(%rip), %rsi
	callq	pthread_once@PLT
	testl	%eax, %eax
	jne	.LBB56_49
	movl	$0, 12(%rsp)
	movl	%ebp, %eax
	leaq	gi_forms(%rip), %rcx
	leaq	12(%rsp), %rdi
	callq	*(%rcx,%rax,8)
	cmpl	$0, 12(%rsp)
	jg	.LBB56_49
	movq	%rax, %r15
	testq	%rax, %rax
	je	.LBB56_49
	movl	$0, 20(%rsp)
	movl	$0, 16(%rsp)
	movslq	%ebx, %rdi
	addq	%rdi, %rdi
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB56_16
	callq	*(%rax)
	jmp	.LBB56_17
.LBB56_7:
	xorl	%r15d, %r15d
	jmp	.LBB56_47
.LBB56_16:
	callq	malloc@PLT
.LBB56_17:
	movq	%rax, %r12
	testq	%rax, %rax
	je	.LBB56_50
	leaq	20(%rsp), %rdx
	leaq	12(%rsp), %r9
	movq	%r12, %rdi
	movl	%ebx, %esi
	movq	%r14, %rcx
	movl	%ebx, %r8d
	callq	*gi_from_utf8(%rip)
	cmpl	$0, 12(%rsp)
	jg	.LBB56_49
	movl	20(%rsp), %r13d
	jmp	.LBB56_20
	.p2align	4
.LBB56_28:
	callq	*24(%rax)
	movl	%ebp, %r13d
.LBB56_20:
	movslq	%r13d, %rdi
	addq	%rdi, %rdi
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB56_22
	callq	*(%rax)
	jmp	.LBB56_23
	.p2align	4
.LBB56_22:
	callq	malloc@PLT
.LBB56_23:
	movq	%rax, %r14
	testq	%rax, %rax
	je	.LBB56_50
	movl	$0, 12(%rsp)
	movl	20(%rsp), %edx
	movq	%r15, %rdi
	movq	%r12, %rsi
	movq	%r14, %rcx
	movl	%r13d, %r8d
	leaq	12(%rsp), %r9
	callq	*gi_transform(%rip)
	testl	%eax, %eax
	js	.LBB56_3
	movl	%eax, %ebp
	movq	gi_allocator(%rip), %rax
	cmpl	%r13d, %ebp
	jle	.LBB56_30
	cmpl	$15, 12(%rsp)
	jne	.LBB56_30
	movq	%r14, %rdi
	testq	%rax, %rax
	jne	.LBB56_28
	callq	free@PLT
	movl	%ebp, %r13d
	jmp	.LBB56_20
.LBB56_30:
	movq	%r12, %rdi
	testq	%rax, %rax
	je	.LBB56_32
	callq	*24(%rax)
	cmpl	%r13d, %ebp
	jle	.LBB56_34
	jmp	.LBB56_49
.LBB56_32:
	callq	free@PLT
	cmpl	%r13d, %ebp
	jg	.LBB56_49
.LBB56_34:
	cmpl	$0, 12(%rsp)
	jg	.LBB56_49
	leaq	16(%rsp), %r12
	leaq	12(%rsp), %r13
	.p2align	4
.LBB56_36:
	movl	$0, 12(%rsp)
	leaq	gi_sequence.empty(%rip), %r15
	testl	%ebx, %ebx
	je	.LBB56_38
	movslq	%ebx, %rdx
	xorl	%edi, %edi
	movq	%rdx, %rsi
	callq	gi_alloc
	movq	%rax, %r15
.LBB56_38:
	leaq	32(%r15), %rdi
	movl	%ebx, %esi
	movq	%r12, %rdx
	movq	%r14, %rcx
	movl	%ebp, %r8d
	movq	%r13, %r9
	callq	*gi_to_utf8(%rip)
	movl	16(%rsp), %eax
	testl	%eax, %eax
	js	.LBB56_3
	cmpl	%ebx, %eax
	jle	.LBB56_41
	cmpl	$15, 12(%rsp)
	jne	.LBB56_41
	movq	%r15, %rdi
	callq	gi_drop
	movl	16(%rsp), %ebx
	jmp	.LBB56_36
.LBB56_41:
	movq	gi_allocator(%rip), %rax
	movq	%r14, %rdi
	testq	%rax, %rax
	je	.LBB56_43
	callq	*24(%rax)
	cmpl	$0, 12(%rsp)
	jle	.LBB56_45
	jmp	.LBB56_49
.LBB56_43:
	callq	free@PLT
	cmpl	$0, 12(%rsp)
	jg	.LBB56_49
.LBB56_45:
	movslq	16(%rsp), %rax
	cmpl	%ebx, %eax
	jg	.LBB56_49
	movq	%rax, 16(%r15)
.LBB56_47:
	movq	%r15, %rax
	addq	$24, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB56_3:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line
.LBB56_50:
	leaq	.L.str.14(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line
.LBB56_49:
	leaq	.L.str.17(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line
.LBB56_48:
	callq	gi_overflow

	.section	.text.061,"ax"
	.globl	gi_text_nfd
	.p2align	4
gi_text_nfd:
	movl	$1, %esi
	jmp	gi_normalize

	.section	.text.062,"ax"
	.globl	gi_text_nfkc
	.p2align	4
gi_text_nfkc:
	movl	$2, %esi
	jmp	gi_normalize

	.section	.text.063,"ax"
	.globl	gi_text_nfkd
	.p2align	4
gi_text_nfkd:
	movl	$3, %esi
	jmp	gi_normalize

	.section	.text.064,"ax"
	.globl	gi_arg_int
	.p2align	4
gi_arg_int:
	pushq	%rax
	movabsq	$-9223372036854775808, %rcx
	movzbl	(%rdi), %esi
	leaq	-1(%rcx), %r8
	xorl	%edx, %edx
	cmpb	$45, %sil
	sete	%dl
	cmoveq	%rcx, %r8
	movzbl	(%rdi,%rdx), %eax
	testb	%al, %al
	je	.LBB60_6
	leaq	(%rdx,%rdi), %r9
	incq	%r9
	xorl	%edi, %edi
	movabsq	$-3689348814741910323, %r10
	.p2align	4
.LBB60_2:
	movzbl	%al, %eax
	addl	$-48, %eax
	cmpl	$9, %eax
	ja	.LBB60_6
	movl	%eax, %r11d
	movq	%r8, %rax
	subq	%r11, %rax
	mulq	%r10
	shrq	$3, %rdx
	cmpq	%rdx, %rdi
	ja	.LBB60_6
	leaq	(%rdi,%rdi,4), %rax
	leaq	(%r11,%rax,2), %rdi
	movzbl	(%r9), %eax
	incq	%r9
	testb	%al, %al
	jne	.LBB60_2
	movq	%rdi, %rax
	negq	%rax
	cmpb	$45, %sil
	cmovneq	%rdi, %rax
	testq	%rdi, %rdi
	cmovsq	%rcx, %rax
	popq	%rcx
	retq
.LBB60_6:
	leaq	.L.str.4(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line

	.section	.text.065,"ax"
	.globl	gi_arg_bool
	.p2align	4
gi_arg_bool:
	pushq	%rbx
	movq	%rdi, %rbx
	leaq	.L.str.5(%rip), %rsi
	callq	strcmp@PLT
	testl	%eax, %eax
	je	.LBB61_1
	leaq	.L.str.6(%rip), %rsi
	movq	%rbx, %rdi
	callq	strcmp@PLT
	testl	%eax, %eax
	jne	.LBB61_5
	xorl	%eax, %eax
	popq	%rbx
	retq
.LBB61_1:
	movl	$1, %eax
	popq	%rbx
	retq
.LBB61_5:
	leaq	.L.str.7(%rip), %rdi
	movl	$14, %esi
	callq	gi_fault_line

	.section	.text.066,"ax"
	.globl	gi_print_int
	.p2align	4
gi_print_int:
	subq	$24, %rsp
	movq	%rdi, %rcx
	leaq	24(%rsp), %rsi
	movq	%rdi, %r8
	negq	%r8
	cmovsq	%rdi, %r8
	leaq	23(%rsp), %rdi
	movabsq	$-3689348814741910323, %r9
	.p2align	4
.LBB62_1:
	movq	%r8, %rax
	mulq	%r9
	shrq	$3, %rdx
	leal	(%rdx,%rdx), %eax
	leal	(%rax,%rax,4), %eax
	movl	%r8d, %r10d
	subl	%eax, %r10d
	orb	$48, %r10b
	movb	%r10b, (%rdi)
	decq	%rdi
	cmpq	$9, %r8
	movq	%rdx, %r8
	ja	.LBB62_1
	testq	%rcx, %rcx
	js	.LBB62_4
	incq	%rdi
	jmp	.LBB62_5
.LBB62_4:
	movb	$45, (%rdi)
.LBB62_5:
	subq	%rdi, %rsi
	callq	gi_write_line
	xorl	%eax, %eax
	addq	$24, %rsp
	retq

	.section	.text.067,"ax"
	.p2align	4
gi_write_line:
	pushq	%r14
	pushq	%rbx
	pushq	%rax
	testq	%rsi, %rsi
	je	.LBB63_8
	movq	%rsi, %rbx
	movq	%rdi, %r14
	jmp	.LBB63_2
	.p2align	4
.LBB63_3:
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	jne	.LBB63_4
	testq	%rbx, %rbx
	je	.LBB63_8
.LBB63_2:
	movl	$1, %edi
	movq	%r14, %rsi
	movq	%rbx, %rdx
	callq	write@PLT
	testq	%rax, %rax
	js	.LBB63_3
	je	.LBB63_4
	addq	%rax, %r14
	subq	%rax, %rbx
	testq	%rbx, %rbx
	jne	.LBB63_2
.LBB63_8:
	movl	$1, %ebx
	leaq	.L.str.8(%rip), %r14
	jmp	.LBB63_9
	.p2align	4
.LBB63_10:
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	jne	.LBB63_4
	testq	%rbx, %rbx
	je	.LBB63_14
.LBB63_9:
	movl	$1, %edi
	movq	%r14, %rsi
	movq	%rbx, %rdx
	callq	write@PLT
	testq	%rax, %rax
	js	.LBB63_10
	je	.LBB63_4
	addq	%rax, %r14
	subq	%rax, %rbx
	testq	%rbx, %rbx
	jne	.LBB63_9
.LBB63_14:
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	retq
.LBB63_4:
	leaq	.L.str.32(%rip), %rdi
	movl	$11, %esi
	callq	gi_fault_line

	.section	.text.068,"ax"
	.globl	gi_print_text
	.p2align	4
gi_print_text:
	pushq	%rbx
	movq	%rdi, %rbx
	addq	$32, %rdi
	movq	16(%rbx), %rsi
	callq	gi_write_line
	movq	%rbx, %rdi
	callq	gi_drop
	xorl	%eax, %eax
	popq	%rbx
	retq

	.section	.text.069,"ax"
	.globl	gi_print_bool
	.p2align	4
gi_print_bool:
	pushq	%rbx
	xorl	%eax, %eax
	testq	%rdi, %rdi
	setne	%al
	leaq	(%rax,%rax,4), %rax
	leaq	gi_text_bool.literals(%rip), %rcx
	leaq	(%rcx,%rax,8), %rbx
	leaq	(%rcx,%rax,8), %rdi
	addq	$32, %rdi
	movq	16(%rcx,%rax,8), %rsi
	callq	gi_write_line
	movq	%rbx, %rdi
	callq	gi_drop
	xorl	%eax, %eax
	popq	%rbx
	retq

	.section	.text.070,"ax"
	.globl	gi_append_slice
	.p2align	4
gi_append_slice:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$56, %rsp
	movq	%rcx, %r12
	movq	%rdx, %rbp
	movq	%rsi, %r14
	movq	%rdi, %rbx
	movq	%rsi, %rdi
	movq	%rdx, %rsi
	movq	%rcx, %rdx
	callq	gi_check_slice
	movq	%r12, %r15
	subq	%rbp, %r15
	cmpq	16(%r14), %r15
	jne	.LBB66_5
	testq	%r14, %r14
	je	.LBB66_9
	movq	(%r14), %rax
	cmpq	$-1, %rax
	je	.LBB66_26
	incq	%rax
	jo	.LBB66_33
.LBB66_4:
	movq	%rax, (%r14)
	jmp	.LBB66_26
.LBB66_5:
	movq	%r12, 48(%rsp)
	leaq	(%r14,%rbp), %rsi
	addq	$32, %rsi
	movq	%rbx, 8(%rsp)
	movq	16(%rbx), %rax
	leaq	-1(%r15), %r8
	cmpq	$32, %r8
	setb	%cl
	testq	%rax, %rax
	setne	%dl
	andb	%cl, %dl
	cmpb	$1, %dl
	jne	.LBB66_22
	movq	8(%rsp), %rbx
	cmpq	$3, 8(%rbx)
	jne	.LBB66_24
	leaq	32(%rbx), %rcx
	cmpq	$9, %rax
	jge	.LBB66_10
	movq	%rax, %rbx
	jmp	.LBB66_11
.LBB66_9:
	xorl	%r14d, %r14d
	jmp	.LBB66_26
.LBB66_10:
	movq	-8(%rcx,%rax,8), %rdx
	cmpq	$1, (%rdx)
	movl	$2, %edx
	movl	$8, %ebx
	cmoveq	%rdx, %rbx
.LBB66_11:
	leaq	1(%rsi), %rdx
	movq	%rdx, 24(%rsp)
	leaq	-2(%r15), %rdx
	movq	%rdx, 16(%rsp)
	negq	%rbx
	leaq	(%rcx,%rax,8), %r12
	addq	$-8, %r12
	xorl	%r13d, %r13d
	movq	%rsi, 40(%rsp)
	movq	%r8, 32(%rsp)
	jmp	.LBB66_13
	.p2align	4
.LBB66_12:
	decq	%r13
	cmpq	%r13, %rbx
	je	.LBB66_22
.LBB66_13:
	movq	(%r12,%r13,8), %r14
	cmpq	%r15, 16(%r14)
	jne	.LBB66_12
	movzbl	32(%r14), %eax
	cmpb	(%rsi), %al
	jne	.LBB66_12
	leaq	32(%r14), %rdi
	movzbl	(%rdi,%r8), %eax
	cmpb	(%rsi,%r8), %al
	jne	.LBB66_12
	cmpq	$3, %r15
	jb	.LBB66_18
	incq	%rdi
	movq	24(%rsp), %rsi
	movq	16(%rsp), %rdx
	callq	memcmp@PLT
	movq	32(%rsp), %r8
	movq	40(%rsp), %rsi
	testl	%eax, %eax
	jne	.LBB66_12
.LBB66_18:
	testq	%r14, %r14
	je	.LBB66_32
	movq	(%r14), %rax
	cmpq	$-1, %rax
	movq	8(%rsp), %rbx
	je	.LBB66_26
	incq	%rax
	jno	.LBB66_4
.LBB66_33:
	callq	gi_overflow
.LBB66_22:
	cmpq	%rbp, 48(%rsp)
	movq	8(%rsp), %rbx
	jne	.LBB66_24
	leaq	gi_sequence.empty(%rip), %r14
	jmp	.LBB66_25
.LBB66_24:
	xorl	%edi, %edi
	movq	%rsi, %r14
	movq	%r15, %rsi
	movq	%r15, %rdx
	callq	gi_alloc
	movq	%r14, %rsi
	movq	%rax, %r14
.LBB66_25:
	leaq	32(%r14), %rdi
	movq	%r15, %rdx
	callq	gi_copy_piece
.LBB66_26:
	movq	16(%rbx), %rax
	testq	%rax, %rax
	je	.LBB66_31
	cmpq	$1, 8(%rbx)
	je	.LBB66_31
	cmpq	$1, (%rbx)
	jne	.LBB66_31
	cmpq	24(%rbx), %rax
	jge	.LBB66_31
	leaq	1(%rax), %rcx
	movq	%rcx, 16(%rbx)
	movq	%r14, 32(%rbx,%rax,8)
	movq	%rbx, %rax
	addq	$56, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB66_31:
	movl	$1, %edx
	movq	%rbx, %rdi
	movq	%r14, %rsi
	addq	$56, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	jmp	gi_append_general
.LBB66_32:
	xorl	%r14d, %r14d
	movq	8(%rsp), %rbx
	jmp	.LBB66_26

	.section	.text.071,"ax"
	.globl	gi_concat_int
	.p2align	4
gi_concat_int:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$40, %rsp
	movq	%rdx, %r10
	movq	%rdi, %r15
	leaq	40(%rsp), %r14
	movq	%rsi, %rcx
	negq	%rcx
	cmovsq	%rsi, %rcx
	leaq	39(%rsp), %rdi
	movabsq	$-3689348814741910323, %r8
	.p2align	4
.LBB67_1:
	movq	%rcx, %rax
	mulq	%r8
	shrq	$3, %rdx
	leal	(%rdx,%rdx), %eax
	leal	(%rax,%rax,4), %eax
	movl	%ecx, %r9d
	subl	%eax, %r9d
	orb	$48, %r9b
	movb	%r9b, (%rdi)
	decq	%rdi
	cmpq	$9, %rcx
	movq	%rdx, %rcx
	ja	.LBB67_1
	testq	%rsi, %rsi
	js	.LBB67_4
	incq	%rdi
	jmp	.LBB67_5
.LBB67_4:
	movb	$45, (%rdi)
.LBB67_5:
	movq	%r14, %r12
	subq	%rdi, %r12
	movq	16(%r15), %rbp
	movq	%rbp, %rdx
	addq	%r12, %rdx
	jo	.LBB67_11
	movq	16(%r10), %r13
	addq	%r13, %rdx
	jo	.LBB67_11
	movq	%r10, 8(%rsp)
	je	.LBB67_8
	xorl	%edi, %edi
	movq	%rdx, %rsi
	callq	gi_alloc
	movq	%rax, %rbx
	jmp	.LBB67_10
.LBB67_8:
	leaq	gi_sequence.empty(%rip), %rbx
.LBB67_10:
	leaq	32(%rbx), %rdi
	addq	$32, %r15
	movq	%r15, %rsi
	movq	%rbp, %rdx
	callq	gi_copy_piece
	leaq	(%rbx,%rbp), %r15
	addq	$32, %r15
	subq	%r12, %r14
	movq	%r15, %rdi
	movq	%r14, %rsi
	movq	%r12, %rdx
	callq	gi_copy_piece
	addq	%r12, %r15
	movq	8(%rsp), %rsi
	addq	$32, %rsi
	movq	%r15, %rdi
	movq	%r13, %rdx
	callq	gi_copy_piece
	movq	%rbx, %rax
	addq	$40, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB67_11:
	callq	gi_overflow

	.section	.text.072,"ax"
	.p2align	4
gi_copy_piece:
	testq	%rdx, %rdx
	je	.LBB68_7
	cmpq	$3, %rdx
	ja	.LBB68_3
	movb	(%rsi), %al
	movb	%al, (%rdi)
	movq	%rdx, %rax
	shrq	%rax
	movb	(%rsi,%rax), %cl
	movb	%cl, (%rdi,%rax)
	movb	-1(%rsi,%rdx), %al
	movb	%al, -1(%rdi,%rdx)
	retq
.LBB68_3:
	cmpq	$8, %rdx
	ja	.LBB68_5
	movl	(%rsi), %eax
	movl	%eax, (%rdi)
	movl	-4(%rsi,%rdx), %eax
	movl	%eax, -4(%rdi,%rdx)
	retq
.LBB68_5:
	cmpq	$16, %rdx
	ja	.LBB68_8
	movq	(%rsi), %rax
	movq	%rax, (%rdi)
	movq	-8(%rsi,%rdx), %rax
	movq	%rax, -8(%rdi,%rdx)
.LBB68_7:
	retq
.LBB68_8:
	cmpq	$32, %rdx
	ja	memcpy@PLT
	movups	(%rsi), %xmm0
	movups	%xmm0, (%rdi)
	movups	-16(%rsi,%rdx), %xmm0
	movups	%xmm0, -16(%rdi,%rdx)
	retq

	.section	.text.073,"ax"
	.globl	gi_write
	.p2align	4
gi_write:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	pushq	%rax
	movl	$1, %ebx
	testq	%rdx, %rdx
	je	.LBB69_9
	movq	%rdx, %r14
	movq	%rsi, %r15
	movl	%edi, %ebp
	jmp	.LBB69_4
	.p2align	4
.LBB69_2:
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	jne	.LBB69_8
	testq	%r14, %r14
	je	.LBB69_9
.LBB69_4:
	movl	%ebp, %edi
	movq	%r15, %rsi
	movq	%r14, %rdx
	callq	write@PLT
	testq	%rax, %rax
	js	.LBB69_2
	je	.LBB69_8
	addq	%rax, %r15
	subq	%rax, %r14
	testq	%r14, %r14
	jne	.LBB69_4
	jmp	.LBB69_9
.LBB69_8:
	xorl	%ebx, %ebx
.LBB69_9:
	movq	%rbx, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	popq	%r15
	popq	%rbp
	retq

	.section	.text.074,"ax"
	.globl	gi_fail
	.p2align	4
gi_fail:
	pushq	%rax
	movq	%rdi, %rsi
	movq	gi_error_handler(%rip), %rax
	testq	%rax, %rax
	jne	.LBB70_1
	movq	16(%rsi), %rdx
	addq	$32, %rsi
	movl	$2, %edi
	callq	gi_write
	leaq	.L.str.8(%rip), %rdi
	movl	$1, %esi
	callq	gi_fault_line
.LBB70_1:
	movq	$0, gi_error_handler(%rip)
	movq	%rsi, %rdi
	callq	*%rax
	movl	%eax, %edi
	callq	exit@PLT

	.section	.text.075,"ax"
	.globl	gi_arity
	.p2align	4
gi_arity:
	pushq	%rax
	leaq	.L.str.9(%rip), %rdi
	movl	$33, %esi
	callq	gi_fault_line

	.section	.text.076,"ax"
	.globl	gi_bounds
	.p2align	4
gi_bounds:
	pushq	%rax
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.077,"ax"
	.globl	gi_stack
	.p2align	4
gi_stack:
	pushq	%rax
	leaq	.L.str.10(%rip), %rdi
	movl	$11, %esi
	callq	gi_fault_line

	.section	.text.078,"ax"
	.globl	gi_enter
	.p2align	4
gi_enter:
	subq	$40, %rsp
	movq	gi_floor(%rip), %rax
	testq	%rax, %rax
	je	.LBB74_2
	leaq	15(%rsp), %rdx
	jmp	.LBB74_6
.LBB74_2:
	leaq	16(%rsp), %rsi
	movl	$3, %edi
	callq	getrlimit@PLT
	movl	$6291456, %ecx
	testl	%eax, %eax
	jne	.LBB74_5
	movq	16(%rsp), %rax
	cmpq	$6356991, %rax
	ja	.LBB74_5
	xorl	%ecx, %ecx
	subq	$65536, %rax
	cmovaeq	%rax, %rcx
.LBB74_5:
	leaq	15(%rsp), %rdx
	movq	%rdx, %rax
	subq	%rcx, %rax
	movq	%rax, gi_floor(%rip)
.LBB74_6:
	movl	gi_depth(%rip), %ecx
	incl	%ecx
	movl	%ecx, gi_depth(%rip)
	cmpl	$32769, %ecx
	setb	%cl
	cmpq	%rdx, %rax
	setb	%al
	andb	%cl, %al
	movzbl	%al, %eax
	addq	$40, %rsp
	retq

	.section	.text.079,"ax"
	.globl	gi_leave
	.p2align	4
gi_leave:
	decl	gi_depth(%rip)
	retq

	.section	.text.080,"ax"
	.globl	gi_read_stdin
	.p2align	4
gi_read_stdin:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	testq	%rsi, %rsi
	je	.LBB76_1
	movq	%rsi, %rbx
	movq	%rdi, %r14
	.p2align	4
.LBB76_3:
	xorl	%edi, %edi
	movq	%r14, %rsi
	movq	%rbx, %rdx
	callq	read@PLT
	movq	%rax, %r15
	testq	%rax, %rax
	jns	.LBB76_5
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB76_3
	jmp	.LBB76_5
.LBB76_1:
	xorl	%r15d, %r15d
.LBB76_5:
	movq	%r15, %rax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq

	.section	.text.081,"ax"
	.globl	gi_arg_text
	.p2align	4
gi_arg_text:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	movq	%rdi, %rbx
	leaq	.L.str.11(%rip), %rsi
	callq	strcmp@PLT
	testl	%eax, %eax
	je	.LBB77_1
	movq	%rbx, %rdi
	callq	strlen@PLT
	movq	%rbx, %rdi
	movq	%rax, %rsi
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	jmp	gi_string
.LBB77_1:
	leaq	gi_sequence.empty(%rip), %rbx
	xorl	%r13d, %r13d
	leaq	7(%rsp), %r14
	.p2align	4
.LBB77_2:
	movq	24(%rbx), %r15
	cmpq	%r15, %r13
	jne	.LBB77_3
	.p2align	4
.LBB77_4:
	movl	$1, %edx
	xorl	%edi, %edi
	movq	%r14, %rsi
	callq	read@PLT
	testq	%rax, %rax
	jns	.LBB77_7
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB77_4
	jmp	.LBB77_6
	.p2align	4
.LBB77_3:
	leaq	32(%rbx), %rbp
	subq	%r13, %r15
	jne	.LBB77_16
	jmp	.LBB77_22
	.p2align	4
.LBB77_7:
	je	.LBB77_21
	testq	%r13, %r13
	je	.LBB77_9
	movq	%r13, %rsi
	incq	%rsi
	jo	.LBB77_40
	js	.LBB77_41
	cmpq	24(%rbx), %rsi
	jle	.LBB77_14
.LBB77_13:
	movq	%rbx, %rdi
	callq	gi_unique
	movq	%rax, %rbx
.LBB77_14:
	movzbl	7(%rsp), %eax
	leaq	32(%rbx), %rbp
	movb	%al, 32(%rbx,%r13)
	incq	%r13
	movq	%r13, 16(%rbx)
	movq	24(%rbx), %r15
	subq	%r13, %r15
	je	.LBB77_22
.LBB77_16:
	movq	%rbp, %r12
	addq	%r13, %r12
	.p2align	4
.LBB77_17:
	xorl	%edi, %edi
	movq	%r12, %rsi
	movq	%r15, %rdx
	callq	read@PLT
	testq	%rax, %rax
	jns	.LBB77_19
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB77_17
	jmp	.LBB77_6
	.p2align	4
.LBB77_19:
	je	.LBB77_22
	addq	%rax, %r13
	movq	%r13, 16(%rbx)
	jmp	.LBB77_2
.LBB77_9:
	movl	$16384, %esi
	cmpq	24(%rbx), %rsi
	jg	.LBB77_13
	jmp	.LBB77_14
.LBB77_21:
	leaq	32(%rbx), %rbp
.LBB77_22:
	testq	%r13, %r13
	je	.LBB77_26
	xorl	%eax, %eax
	movl	$2, %edx
	jmp	.LBB77_24
	.p2align	4
.LBB77_25:
	addq	%rcx, %rax
	cmpq	%r13, %rax
	jae	.LBB77_26
.LBB77_24:
	movzbl	(%rbp,%rax), %esi
	movl	$1, %ecx
	testb	%sil, %sil
	jns	.LBB77_25
	cmpb	$-16, %sil
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %sil
	cmovbl	%edx, %ecx
	leal	11(%rsi), %edi
	cmpb	$-51, %dil
	jb	.LBB77_38
	movq	%r13, %rdi
	subq	%rax, %rdi
	cmpq	%rcx, %rdi
	jb	.LBB77_38
	movl	$127, %r9d
	shrl	%cl, %r9d
	leaq	(%rax,%rbp), %r10
	andl	%esi, %r9d
	movl	$1, %r11d
	.p2align	4
.LBB77_30:
	movl	%r9d, %edi
	movzbl	(%r10,%r11), %r9d
	cmpb	$-65, %r9b
	jg	.LBB77_38
	movl	%edi, %r8d
	shll	$6, %r8d
	andl	$63, %r9d
	orl	%r8d, %r9d
	incq	%r11
	cmpq	%r11, %rcx
	jne	.LBB77_30
	andb	$-16, %sil
	cmpb	$-32, %sil
	jne	.LBB77_34
	cmpl	$2048, %r8d
	jb	.LBB77_38
.LBB77_34:
	cmpl	$4, %ecx
	jne	.LBB77_36
	cmpl	$65536, %r8d
	jb	.LBB77_38
.LBB77_36:
	cmpl	$1114111, %r8d
	ja	.LBB77_38
	andl	$67108832, %edi
	cmpl	$864, %edi
	jne	.LBB77_25
.LBB77_38:
	leaq	.L.str.15(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line
.LBB77_26:
	movq	%rbx, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB77_6:
	leaq	.L.str.12(%rip), %rdi
	movl	$10, %esi
	callq	gi_fault_line
.LBB77_41:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line
.LBB77_40:
	callq	gi_overflow

	.section	.text.082,"ax"
	.p2align	4
gi_entry:
	movl	%edi, gi_argc(%rip)
	movq	%rsi, gi_argv(%rip)
	jmp	main@PLT

	.section	.text.083,"ax"
	.globl	gi_start
	.p2align	4
gi_start:
	xorl	%ebp, %ebp
	movq	%rdx, %r9
	popq	%rsi
	movq	%rsp, %rdx
	andq	$-16, %rsp
	pushq	%rax
	pushq	%rsp
	xorl	%r8d, %r8d
	xorl	%ecx, %ecx
	leaq	gi_entry(%rip), %rdi
	callq	__libc_start_main@PLT
	ud2

	.section	.text.084,"ax"
	.p2align	4
gi_resolve_icu:
	pushq	%rbp
	pushq	%r14
	pushq	%rbx
	subq	$32, %rsp
	movabsq	$13563774878559843, %rax
	movq	%rax, 23(%rsp)
	movabsq	$7166763451860281708, %rax
	movq	%rax, 16(%rsp)
	movl	$3158111, 12(%rsp)
	movl	$99, %ebp
	movl	$3435973837, %r14d
	leaq	16(%rsp), %rbx
	.p2align	4
.LBB80_1:
	movl	%ebp, %eax
	imulq	%r14, %rax
	shrq	$35, %rax
	leal	48(%rax), %ecx
	addl	%eax, %eax
	leal	(%rax,%rax,4), %eax
	movb	%cl, 28(%rsp)
	movb	%cl, 13(%rsp)
	movl	%ebp, %ecx
	subl	%eax, %ecx
	addb	$48, %cl
	movb	%cl, 29(%rsp)
	movb	%cl, 14(%rsp)
	movq	%rbx, %rdi
	movl	$2, %esi
	callq	dlopen@PLT
	cmpl	$61, %ebp
	jb	.LBB80_3
	decl	%ebp
	testq	%rax, %rax
	je	.LBB80_1
.LBB80_3:
	testq	%rax, %rax
	je	.LBB80_9
	leaq	.L.str.19(%rip), %rsi
	movq	%rax, %r14
	movq	%rax, %rdi
	callq	dlsym@PLT
	testq	%rax, %rax
	je	.LBB80_6
	movb	$0, 12(%rsp)
.LBB80_6:
	leaq	.L.str.19(%rip), %rsi
	leaq	12(%rsp), %rbx
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_open(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.20(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_close(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.21(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_lower(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.22(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_upper(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.23(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_fold(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.24(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_forms(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.25(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_forms+8(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.26(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_forms+16(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.27(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_forms+24(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.28(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_transform(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.29(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_from_utf8(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.30(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_to_utf8(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	movl	$0, (%rsp)
	leaq	.L.str.31(%rip), %rdi
	movq	%rsp, %rdx
	xorl	%esi, %esi
	callq	*gi_map_open(%rip)
	movq	%rax, gi_case_context(%rip)
	testq	%rax, %rax
	je	.LBB80_10
	cmpl	$0, (%rsp)
	jg	.LBB80_10
	addq	$32, %rsp
	popq	%rbx
	popq	%r14
	popq	%rbp
	retq
.LBB80_9:
	leaq	.L.str.18(%rip), %rdi
	movl	$57, %esi
	callq	gi_fault_line
.LBB80_10:
	leaq	.L.str.17(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line

	.section	.text.085,"ax"
	.p2align	4
gi_icu_symbol:
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$64, %rsp
	movq	%rdx, %r14
	movq	%rsi, %r15
	movq	%rdi, %rbx
	movq	%rsi, %rdi
	callq	strlen@PLT
	movq	%rax, %r12
	addq	$-61, %rax
	cmpq	$-66, %rax
	jbe	.LBB81_3
	movq	%rsp, %r13
	movq	%r13, %rdi
	movq	%r15, %rsi
	movq	%r12, %rdx
	callq	memcpy@PLT
	leaq	(%rsp,%r12), %rdi
	movl	$4, %edx
	movq	%r14, %rsi
	callq	memcpy@PLT
	movq	%rbx, %rdi
	movq	%r13, %rsi
	callq	dlsym@PLT
	testq	%rax, %rax
	je	.LBB81_3
	addq	$64, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB81_3:
	leaq	.L.str.17(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line

	.section	.rodata.086,"a"
.L.str:
	.asciz	"Overflow\n"

	.section	.rodata.087,"a"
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

	.section	.bss.088,"aw",@nobits
	.globl	gi_allocator
	.p2align	3
gi_allocator:
	.quad	0

	.section	.rodata.089,"a"
.L.str.1:
	.asciz	"Expected aggregate\n"
.L.str.2:
	.asciz	"Expected Text\n"
.L.str.3:
	.asciz	"Bounds\n"

	.section	.rodata.090,"a"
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

	.section	.rodata.091,"a"
.L.str.4:
	.asciz	"Expected Int\n"
.L.str.5:
	.asciz	"true"
.L.str.6:
	.asciz	"false"
.L.str.7:
	.asciz	"Expected Bool\n"

	.section	.bss.092,"aw",@nobits
	.globl	gi_error_handler
	.p2align	3
gi_error_handler:
	.quad	0

	.section	.rodata.093,"a"
.L.str.8:
	.asciz	"\n"
.L.str.9:
	.asciz	"Arity: wrong number of arguments\n"
.L.str.10:
	.asciz	"StackLimit\n"

	.section	.bss.094,"aw",@nobits
	.p2align	3
gi_floor:
	.quad	0

	.section	.bss.095,"aw",@nobits
	.p2align	2
gi_depth:
	.long	0

	.section	.rodata.096,"a"
.L.str.11:
	.asciz	"-"
.L.str.12:
	.asciz	"ReadError\n"

	.section	.bss.097,"aw",@nobits
	.globl	gi_argc
	.p2align	2
gi_argc:
	.long	0

	.section	.bss.098,"aw",@nobits
	.globl	gi_argv
	.p2align	3
gi_argv:
	.quad	0

	.section	.rodata.099,"a"
.L.str.13:
	.asciz	"DivideByZero\n"
.L.str.14:
	.asciz	"OutOfMemory\n"
.L.str.15:
	.asciz	"InvalidUtf8\n"
.L.str.16:
	.asciz	"Utf8Boundary\n"

	.section	.bss.100,"aw",@nobits
	.p2align	3
gi_case_context:
	.quad	0

	.section	.bss.101,"aw",@nobits
	.p2align	3
gi_map_fold:
	.quad	0

	.section	.bss.102,"aw",@nobits
	.p2align	3
gi_map_upper:
	.quad	0

	.section	.bss.103,"aw",@nobits
	.p2align	3
gi_map_lower:
	.quad	0

	.section	.rodata.104,"a"
.L.str.17:
	.asciz	"UnicodeError\n"

	.section	.bss.105,"aw",@nobits
	.p2align	2
gi_linux_icu.once:
	.long	0

	.section	.rodata.106,"a"
.L__const.gi_resolve_icu.path:
	.asciz	"libicuuc.so.00"
.L.str.18:
	.asciz	"UnicodeError  Install the system ICU runtime (libicuuc).\n"
.L.str.19:
	.asciz	"ucasemap_open"

	.section	.bss.107,"aw",@nobits
	.p2align	3
gi_map_open:
	.quad	0

	.section	.rodata.108,"a"
.L.str.20:
	.asciz	"ucasemap_close"

	.section	.bss.109,"aw",@nobits
	.p2align	3
gi_map_close:
	.quad	0

	.section	.rodata.110,"a"
.L.str.21:
	.asciz	"ucasemap_utf8ToLower"
.L.str.22:
	.asciz	"ucasemap_utf8ToUpper"
.L.str.23:
	.asciz	"ucasemap_utf8FoldCase"
.L.str.24:
	.asciz	"unorm2_getNFCInstance"

	.section	.bss.111,"aw",@nobits
	.p2align	4
gi_forms:
	.zero	32

	.section	.rodata.112,"a"
.L.str.25:
	.asciz	"unorm2_getNFDInstance"
.L.str.26:
	.asciz	"unorm2_getNFKCInstance"
.L.str.27:
	.asciz	"unorm2_getNFKDInstance"
.L.str.28:
	.asciz	"unorm2_normalize"

	.section	.bss.113,"aw",@nobits
	.p2align	3
gi_transform:
	.quad	0

	.section	.rodata.114,"a"
.L.str.29:
	.asciz	"u_strFromUTF8"

	.section	.bss.115,"aw",@nobits
	.p2align	3
gi_from_utf8:
	.quad	0

	.section	.rodata.116,"a"
.L.str.30:
	.asciz	"u_strToUTF8"

	.section	.bss.117,"aw",@nobits
	.p2align	3
gi_to_utf8:
	.quad	0

	.section	.rodata.118,"a"
.L.str.31:
	.zero	1
.L.str.32:
	.asciz	"WriteError\n"
