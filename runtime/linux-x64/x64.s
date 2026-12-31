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
	pushq	%rax
	testq	%rsi, %rsi
	je	.LBB5_6
	movq	%rsi, %rax
	notq	%rax
	movabsq	$-9223372036854775808, %rcx
	xorq	%rdi, %rcx
	orq	%rax, %rcx
	je	.LBB5_7
	movq	%rdi, %rax
	orq	%rsi, %rax
	shrq	$32, %rax
	je	.LBB5_3
	movq	%rdi, %rax
	cqto
	idivq	%rsi
	popq	%rcx
	retq
.LBB5_3:
	movl	%edi, %eax
	xorl	%edx, %edx
	divl	%esi
	popq	%rcx
	retq
.LBB5_6:
	leaq	.L.str.13(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line
.LBB5_7:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line

	.section	.text.006,"ax"
	.globl	gi_mod
	.p2align	4
gi_mod:
	pushq	%rax
	testq	%rsi, %rsi
	je	.LBB6_6
	movq	%rsi, %rax
	notq	%rax
	movabsq	$-9223372036854775808, %rcx
	xorq	%rdi, %rcx
	orq	%rax, %rcx
	je	.LBB6_7
	movq	%rdi, %rax
	orq	%rsi, %rax
	shrq	$32, %rax
	je	.LBB6_3
	movq	%rdi, %rax
	cqto
	idivq	%rsi
	movq	%rdx, %rax
	popq	%rcx
	retq
.LBB6_3:
	movl	%edi, %eax
	xorl	%edx, %edx
	divl	%esi
	movl	%edx, %eax
	popq	%rcx
	retq
.LBB6_6:
	leaq	.L.str.13(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line
.LBB6_7:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line

	.section	.text.007,"ax"
	.globl	gi_sequence
	.p2align	4
gi_sequence:
	testq	%rsi, %rsi
	sete	%al
	testq	%rdi, %rdi
	setns	%cl
	testb	%al, %cl
	jne	.LBB7_1
	movq	%rsi, %rdx
	jmp	gi_alloc
.LBB7_1:
	shlq	$5, %rdi
	leaq	gi_sequence.empty(%rip), %rax
	addq	%rdi, %rax
	retq

	.section	.text.008,"ax"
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
	ja	.LBB8_6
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
	je	.LBB8_3
	callq	*(%rax)
	testq	%rax, %rax
	je	.LBB8_7
.LBB8_5:
	movq	$1, (%rax)
	movq	%r15, 8(%rax)
	movq	%r14, 16(%rax)
	movq	%rbx, 24(%rax)
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB8_3:
	callq	malloc@PLT
	testq	%rax, %rax
	jne	.LBB8_5
.LBB8_7:
	leaq	.L.str.14(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line
.LBB8_6:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line

	.section	.text.009,"ax"
	.globl	gi_empty
	.p2align	4
gi_empty:
	leaq	gi_sequence.empty+32(%rip), %rax
	retq

	.section	.text.010,"ax"
	.globl	gi_retain
	.p2align	4
gi_retain:
	testq	%rdi, %rdi
	je	.LBB10_4
	movq	(%rdi), %rax
	cmpq	$-1, %rax
	je	.LBB10_4
	incq	%rax
	jo	.LBB10_5
	movq	%rax, (%rdi)
.LBB10_4:
	movq	%rdi, %rax
	retq
.LBB10_5:
	pushq	%rax
	callq	gi_overflow

	.section	.text.011,"ax"
	.globl	gi_drop
	.p2align	4
gi_drop:
	testq	%rdi, %rdi
	je	.LBB11_31
	pushq	%rbx
	movq	(%rdi), %rax
	cmpq	$-1, %rax
	je	.LBB11_30
	decq	%rax
	movq	%rax, (%rdi)
	je	.LBB11_3
.LBB11_30:
	popq	%rbx
.LBB11_31:
	xorl	%eax, %eax
	retq
	.p2align	4
.LBB11_26:
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB11_28
	callq	*24(%rax)
.LBB11_29:
	movq	%rbx, %rdi
	testq	%rbx, %rbx
	je	.LBB11_30
.LBB11_3:
	movq	(%rdi), %rbx
	movq	8(%rdi), %rax
	testq	%rax, %rax
	js	.LBB11_32
	cmpq	$1, %rax
	jne	.LBB11_14
	movq	24(%rdi), %rcx
	testq	%rcx, %rcx
	jns	.LBB11_15
	movq	8(%rcx,%rdi), %rcx
	testq	%rcx, %rcx
	jne	.LBB11_8
	jmp	.LBB11_26
	.p2align	4
.LBB11_28:
	callq	free@PLT
	jmp	.LBB11_29
	.p2align	4
.LBB11_32:
	movq	%rax, %rcx
	notq	%rcx
	testq	%rcx, %rcx
	je	.LBB11_26
.LBB11_8:
	leaq	32(%rdi), %rdx
	jmp	.LBB11_9
	.p2align	4
.LBB11_13:
	leaq	-1(%rcx), %rsi
	andq	%rsi, %rcx
	je	.LBB11_26
.LBB11_9:
	rep	bsfq %rcx, %rsi
	leal	(,%rsi,8), %r8d
	shll	$4, %esi
	testq	%rax, %rax
	cmovsq	%r8, %rsi
	movq	(%rdx,%rsi), %rsi
	testq	%rsi, %rsi
	je	.LBB11_13
	movq	(%rsi), %r8
	cmpq	$-1, %r8
	je	.LBB11_13
	decq	%r8
	movq	%r8, (%rsi)
	jne	.LBB11_13
	movq	%rbx, (%rsi)
	movq	%rsi, %rbx
	jmp	.LBB11_13
	.p2align	4
.LBB11_14:
	movq	%rax, %rcx
	orq	$2, %rcx
	cmpq	$3, %rcx
	jne	.LBB11_26
.LBB11_15:
	movq	16(%rdi), %rcx
	testq	%rcx, %rcx
	jle	.LBB11_26
	leaq	32(%rdi), %rdx
	movq	%rdx, %rsi
	xorl	%r8d, %r8d
	jmp	.LBB11_17
	.p2align	4
.LBB11_25:
	incq	%r8
	addq	$16, %rsi
	decq	%rcx
	je	.LBB11_26
.LBB11_17:
	cmpq	$3, %rax
	jne	.LBB11_19
	leaq	(%rdx,%r8,8), %r9
	jmp	.LBB11_21
	.p2align	4
.LBB11_19:
	cmpq	$1, %rax
	jne	.LBB11_25
	cmpq	$0, 8(%rsi)
	movq	%rsi, %r9
	je	.LBB11_25
.LBB11_21:
	movq	(%r9), %r9
	testq	%r9, %r9
	je	.LBB11_25
	movq	(%r9), %r10
	cmpq	$-1, %r10
	je	.LBB11_25
	decq	%r10
	movq	%r10, (%r9)
	jne	.LBB11_25
	movq	%rbx, (%r9)
	movq	%r9, %rbx
	jmp	.LBB11_25

	.section	.text.012,"ax"
	.globl	gi_at
	.p2align	4
gi_at:
	cmpq	16(%rdi), %rsi
	jae	.LBB12_2
	xorl	%ecx, %ecx
	cmpq	$1, 8(%rdi)
	sete	%cl
	addl	$3, %ecx
	shlq	%cl, %rsi
	movq	32(%rdi,%rsi), %rax
	retq
.LBB12_2:
	pushq	%rax
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.013,"ax"
	.globl	gi_count
	.p2align	4
gi_count:
	movq	16(%rdi), %rax
	retq

	.section	.text.014,"ax"
	.globl	gi_get
	.p2align	4
gi_get:
	pushq	%rax
	movq	8(%rdi), %rax
	testq	%rax, %rax
	je	.LBB14_3
	cmpq	16(%rdi), %rsi
	jae	.LBB14_4
	xorl	%ecx, %ecx
	cmpq	$1, %rax
	sete	%cl
	addl	$3, %ecx
	shlq	%cl, %rsi
	movq	32(%rdi,%rsi), %rax
	popq	%rcx
	retq
.LBB14_3:
	leaq	.L.str.1(%rip), %rdi
	movl	$19, %esi
	callq	gi_fault_line
.LBB14_4:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.015,"ax"
	.globl	gi_utf8
	.p2align	4
gi_utf8:
	cmpq	$0, 8(%rdi)
	jne	.LBB15_2
	addq	$32, %rdi
	movq	%rdi, %rax
	retq
.LBB15_2:
	pushq	%rax
	leaq	.L.str.2(%rip), %rdi
	movl	$14, %esi
	callq	gi_fault_line

	.section	.text.016,"ax"
	.globl	gi_reserve
	.p2align	4
gi_reserve:
	testq	%rsi, %rsi
	js	.LBB16_3
	cmpq	24(%rdi), %rsi
	jg	gi_unique
	movq	%rdi, %rax
	retq
.LBB16_3:
	pushq	%rax
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.017,"ax"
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
	jne	.LBB17_2
	cmpq	24(%rbx), %r12
	jle	.LBB17_26
.LBB17_2:
	cmpq	%r15, %rsi
	setle	%cl
	movabsq	$4611686018427387903, %rdx
	cmpq	%rdx, %r15
	setg	%dl
	orb	%cl, %dl
	jne	.LBB17_4
	cmpq	$5, %r15
	movl	$4, %ecx
	cmovgeq	%r15, %rcx
	addq	%rcx, %rcx
	cmpq	%r12, %rcx
	cmovgq	%rcx, %r12
.LBB17_4:
	cmpq	$1, %rax
	jne	.LBB17_9
	cmpq	$0, 24(%rbx)
	js	.LBB17_9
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
	je	.LBB17_29
	cmpq	%rdx, %r12
	ja	.LBB17_41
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
	jmp	.LBB17_31
.LBB17_9:
	movq	8(%rbx), %rdi
	movq	%r15, %rsi
	movq	%r12, %rdx
	callq	gi_alloc
	movq	%rax, %r14
	testq	%r15, %r15
	je	.LBB17_11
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
.LBB17_11:
	movq	8(%rbx), %rax
	movq	%rax, %rcx
	orq	$2, %rcx
	cmpq	$3, %rcx
	jne	.LBB17_27
	testq	%r15, %r15
	jle	.LBB17_28
	movq	8(%r14), %rax
	movq	%r14, %rcx
	addq	$32, %rcx
	xorl	%edx, %edx
	movq	%rcx, %rsi
	jmp	.LBB17_16
.LBB17_14:
	btq	%rdx, %rax
	jae	.LBB17_17
	.p2align	4
.LBB17_15:
	incq	%rdx
	addq	$16, %rsi
	cmpq	%rdx, %r15
	je	.LBB17_28
.LBB17_16:
	cmpq	$3, %rax
	jne	.LBB17_22
.LBB17_17:
	leaq	(%rcx,%rdx,8), %rdi
.LBB17_18:
	movq	(%rdi), %rdi
	testq	%rdi, %rdi
	je	.LBB17_15
	movq	(%rdi), %r8
	cmpq	$-1, %r8
	je	.LBB17_15
	incq	%r8
	jo	.LBB17_40
	movq	%r8, (%rdi)
	jmp	.LBB17_15
	.p2align	4
.LBB17_22:
	testq	%rax, %rax
	js	.LBB17_14
	cmpq	$1, %rax
	jne	.LBB17_15
	cmpq	$0, 8(%rsi)
	movq	%rsi, %rdi
	jne	.LBB17_18
	jmp	.LBB17_15
.LBB17_26:
	movq	%rbx, %r14
	jmp	.LBB17_33
.LBB17_27:
	cmpq	$-2, %rax
	jle	.LBB17_34
.LBB17_28:
	movq	%rbx, %rdi
	callq	gi_drop
	jmp	.LBB17_33
.LBB17_29:
	cmpq	%rdx, %r12
	ja	.LBB17_41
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
.LBB17_31:
	movq	%rax, %r14
	testq	%rax, %rax
	je	.LBB17_42
	movq	%r12, 24(%r14)
.LBB17_33:
	movq	%r14, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r14
	popq	%r15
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
	movq	32(%r14,%rcx,8), %rcx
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
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line
.LBB17_42:
	leaq	.L.str.14(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line

	.section	.text.018,"ax"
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

	.section	.text.019,"ax"
	.p2align	4
gi_put_general:
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	movq	%rsi, %r14
	movq	16(%rdi), %rsi
	cmpq	%rsi, %r14
	jae	.LBB19_16
	movq	%rcx, %rbx
	movq	%rdx, %r15
	callq	gi_unique
	movq	%rax, %r13
	movq	%rax, %r12
	movq	8(%rax), %rax
	cmpq	$3, %rax
	jne	.LBB19_3
.LBB19_2:
	movq	32(%r12,%r14,8), %rdi
	jmp	.LBB19_12
.LBB19_3:
	testq	%rax, %rax
	js	.LBB19_7
	cmpq	$1, %rax
	jne	.LBB19_11
	movq	%r14, %rax
	shlq	$4, %rax
	cmpq	$0, 40(%r12,%rax)
	je	.LBB19_11
	leaq	32(%r13), %rcx
	movq	(%rcx,%rax), %rdi
	jmp	.LBB19_12
.LBB19_7:
	btq	%r14, %rax
	jae	.LBB19_2
.LBB19_11:
	xorl	%edi, %edi
.LBB19_12:
	callq	gi_drop
	addq	$32, %r13
	cmpq	$1, 8(%r12)
	jne	.LBB19_14
	shlq	$4, %r14
	movq	%r15, (%r13,%r14)
	movq	%rbx, 8(%r13,%r14)
	jmp	.LBB19_15
.LBB19_14:
	movq	%r15, (%r13,%r14,8)
.LBB19_15:
	movq	%r12, %rax
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB19_16:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.020,"ax"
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

	.section	.text.021,"ax"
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
	jo	.LBB21_11
	movq	%rdx, %r14
	movq	%rsi, %r15
	cmpq	$1, (%rdi)
	jne	.LBB21_3
	cmpq	24(%rdi), %r12
	jl	.LBB21_4
.LBB21_3:
	movq	%rbx, %rsi
	callq	gi_unique
	movq	%rax, %rdi
.LBB21_4:
	testq	%r12, %r12
	jne	.LBB21_7
	cmpq	$1, 8(%rdi)
	je	.LBB21_7
	cmpq	$1, %r14
	movl	$3, %eax
	sbbq	$0, %rax
	movq	%rax, 8(%rdi)
.LBB21_7:
	leaq	32(%rdi), %rax
	cmpq	$1, 8(%rdi)
	jne	.LBB21_9
	shlq	$4, %r12
	movq	%r15, (%rax,%r12)
	movq	%r14, 8(%rax,%r12)
	jmp	.LBB21_10
.LBB21_9:
	movq	%r15, (%rax,%r12,8)
.LBB21_10:
	movq	%rbx, 16(%rdi)
	movq	%rdi, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB21_11:
	callq	gi_overflow

	.section	.text.022,"ax"
	.globl	gi_text_equal
	.p2align	4
gi_text_equal:
	movl	$1, %eax
	cmpq	%rsi, %rdi
	je	.LBB22_4
	movq	16(%rdi), %rdx
	cmpq	16(%rsi), %rdx
	jne	.LBB22_2
	pushq	%rax
	addq	$32, %rdi
	addq	$32, %rsi
	callq	memcmp@PLT
	movl	%eax, %ecx
	xorl	%eax, %eax
	testl	%ecx, %ecx
	sete	%al
	addq	$8, %rsp
.LBB22_4:
	retq
.LBB22_2:
	xorl	%eax, %eax
	retq

	.section	.text.023,"ax"
	.globl	gi_equal
	.p2align	4
gi_equal:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$232, %rsp
	movq	%rsi, %rdx
	movl	$1, %eax
	cmpq	%rsi, %rdi
	je	.LBB23_40
	movq	%rdi, %rsi
	xorps	%xmm0, %xmm0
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
	movaps	%xmm0, 32(%rsp)
	leaq	32(%rsp), %rbx
	movq	%rbx, 8(%rsp)
	movq	$0, 16(%rsp)
	movq	$8, 24(%rsp)
	leaq	8(%rsp), %rdi
	callq	gi_pair
	movl	%eax, %ebp
	testl	%eax, %eax
	je	.LBB23_35
	cmpq	$0, 16(%rsp)
	je	.LBB23_35
	xorl	%r15d, %r15d
.LBB23_4:
	movq	8(%rsp), %rax
	leaq	(%r15,%r15,2), %rcx
	movq	(%rax,%rcx,8), %r12
	movq	8(%rax,%rcx,8), %r13
	xorl	%ebp, %ebp
	xorl	%r14d, %r14d
	xorl	%ebx, %ebx
	jmp	.LBB23_7
	.p2align	4
.LBB23_5:
	leaq	8(%rsp), %rdi
	callq	gi_pair
	testl	%eax, %eax
	sete	%al
.LBB23_6:
	incq	%rbx
	addq	$8, %r14
	addq	$16, %rbp
	testb	%al, %al
	jne	.LBB23_34
.LBB23_7:
	cmpq	16(%r12), %rbx
	jge	.LBB23_33
	movq	8(%r12), %rax
	cmpq	$3, %rax
	jne	.LBB23_10
.LBB23_9:
	movq	32(%r12,%r14), %rsi
	jmp	.LBB23_19
	.p2align	4
.LBB23_10:
	testq	%rax, %rax
	js	.LBB23_14
	cmpq	$1, %rax
	jne	.LBB23_18
	cmpq	$0, 40(%r12,%r14,2)
	je	.LBB23_18
	movq	32(%r12,%r14,2), %rsi
	jmp	.LBB23_19
.LBB23_14:
	btq	%rbx, %rax
	jae	.LBB23_9
.LBB23_18:
	xorl	%esi, %esi
.LBB23_19:
	movq	8(%r13), %rcx
	cmpq	$3, %rcx
	jne	.LBB23_21
.LBB23_20:
	movq	32(%r13,%r14), %rdx
	jmp	.LBB23_30
	.p2align	4
.LBB23_21:
	testq	%rcx, %rcx
	js	.LBB23_25
	cmpq	$1, %rcx
	jne	.LBB23_29
	cmpq	$0, 40(%r13,%r14,2)
	je	.LBB23_29
	movq	32(%r13,%r14,2), %rdx
	jmp	.LBB23_30
.LBB23_25:
	btq	%rbx, %rcx
	jae	.LBB23_20
.LBB23_29:
	xorl	%edx, %edx
.LBB23_30:
	movq	%rsi, %rdi
	orq	%rdx, %rdi
	jne	.LBB23_5
	cmpq	16(%r13), %rbx
	jae	.LBB23_41
	cmpq	$1, %rax
	movq	%r14, %rax
	cmoveq	%rbp, %rax
	cmpq	$1, %rcx
	movq	%r14, %rcx
	cmoveq	%rbp, %rcx
	movq	32(%r12,%rax), %rax
	cmpq	32(%r13,%rcx), %rax
	setne	%al
	jmp	.LBB23_6
	.p2align	4
.LBB23_33:
	incq	%r15
	movl	$1, %ebp
	cmpq	16(%rsp), %r15
	leaq	32(%rsp), %rbx
	jb	.LBB23_4
	jmp	.LBB23_35
.LBB23_34:
	xorl	%ebp, %ebp
	leaq	32(%rsp), %rbx
.LBB23_35:
	movq	8(%rsp), %rdi
	cmpq	%rbx, %rdi
	je	.LBB23_39
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB23_38
	callq	*24(%rax)
	jmp	.LBB23_39
.LBB23_38:
	callq	free@PLT
.LBB23_39:
	movl	%ebp, %eax
.LBB23_40:
	addq	$232, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB23_41:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.024,"ax"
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
	je	.LBB24_8
	testq	%rsi, %rsi
	sete	%al
	testq	%rdx, %rdx
	sete	%cl
	orb	%al, %cl
	jne	.LBB24_7
	movq	8(%rsi), %rcx
	movq	8(%rdx), %r8
	testq	%rcx, %rcx
	je	.LBB24_9
	testq	%r8, %r8
	je	.LBB24_7
	movq	16(%rsi), %rax
	cmpq	16(%rdx), %rax
	jne	.LBB24_7
	xorq	$2, %rcx
	xorq	$2, %r8
	orq	%rcx, %r8
	jne	.LBB24_16
	addq	$32, %rsi
	addq	$32, %rdx
	shlq	$3, %rax
	jmp	.LBB24_12
.LBB24_9:
	cmpq	%r8, %rcx
	jne	.LBB24_7
	movq	16(%rsi), %rax
	cmpq	16(%rdx), %rax
	jne	.LBB24_7
	addq	$32, %rsi
	addq	$32, %rdx
.LBB24_12:
	movq	%rsi, %rdi
	movq	%rdx, %rsi
	movq	%rax, %rdx
	callq	memcmp@PLT
	testl	%eax, %eax
	sete	%bpl
	jmp	.LBB24_8
.LBB24_7:
	xorl	%ebp, %ebp
.LBB24_8:
	movzbl	%bpl, %eax
	addq	$24, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB24_16:
	movl	$2654435761, %r14d
	movq	16(%rdi), %r15
	movq	%r15, %rax
	shrq	%rax
	cmpq	%rax, 8(%rdi)
	jne	.LBB24_36
	movabsq	$384307168202282326, %rax
	cmpq	%rax, %r15
	jae	.LBB24_42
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
	je	.LBB24_21
	callq	*8(%rcx)
	jmp	.LBB24_22
.LBB24_21:
	callq	calloc@PLT
.LBB24_22:
	movq	(%rsp), %rdi
	movq	%rax, (%rdi)
	testq	%rax, %rax
	movq	8(%rsp), %rdx
	movq	16(%rsp), %rsi
	je	.LBB24_43
	movq	8(%rdi), %rcx
	testq	%rcx, %rcx
	je	.LBB24_31
	movq	16(%rdi), %r8
	decq	%r8
	xorl	%r9d, %r9d
	jmp	.LBB24_26
	.p2align	4
.LBB24_25:
	incq	%r9
	leaq	(%r11,%r11,2), %r10
	movq	%r9, 16(%rax,%r10,8)
	cmpq	%rcx, %r9
	je	.LBB24_31
.LBB24_26:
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
	jmp	.LBB24_28
	.p2align	4
.LBB24_27:
	incq	%r11
.LBB24_28:
	andq	%r8, %r11
	leaq	(%r11,%r11,2), %r13
	movq	16(%rax,%r13,8), %r13
	testq	%r13, %r13
	je	.LBB24_25
	leaq	(%r13,%r13,2), %r13
	cmpq	%r10, -24(%rax,%r13,8)
	jne	.LBB24_27
	leaq	(%rax,%r13,8), %r13
	cmpq	%r12, -16(%r13)
	jne	.LBB24_27
	jmp	.LBB24_25
.LBB24_31:
	cmpq	$8, %r15
	jbe	.LBB24_36
	movq	gi_allocator(%rip), %rax
	movq	%rbx, %rdi
	testq	%rax, %rax
	je	.LBB24_34
	callq	*24(%rax)
	jmp	.LBB24_35
.LBB24_34:
	callq	free@PLT
.LBB24_35:
	movq	8(%rsp), %rdx
	movq	16(%rsp), %rsi
	movq	(%rsp), %rdi
.LBB24_36:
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
	jmp	.LBB24_38
	.p2align	4
.LBB24_37:
	incq	%rcx
.LBB24_38:
	andq	%r8, %rcx
	leaq	(%rcx,%rcx,2), %r9
	movq	16(%rax,%r9,8), %r9
	testq	%r9, %r9
	je	.LBB24_41
	leaq	(%r9,%r9,2), %r9
	cmpq	%rsi, -24(%rax,%r9,8)
	jne	.LBB24_37
	leaq	(%rax,%r9,8), %r9
	cmpq	%rdx, -16(%r9)
	jne	.LBB24_37
	jmp	.LBB24_8
.LBB24_41:
	leaq	(%rcx,%rcx,2), %rcx
	movq	8(%rdi), %r8
	leaq	(%r8,%r8,2), %r9
	movq	%rsi, (%rax,%r9,8)
	movq	%rdx, 8(%rax,%r9,8)
	incq	%r8
	movq	%r8, 8(%rdi)
	movq	%r8, 16(%rax,%rcx,8)
	jmp	.LBB24_8
.LBB24_42:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line
.LBB24_43:
	leaq	.L.str.14(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line

	.section	.text.025,"ax"
	.globl	gi_valid_utf8
	.p2align	4
gi_valid_utf8:
	testq	%rsi, %rsi
	je	.LBB25_1
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	xorl	%edx, %edx
	movl	$2, %r8d
	jmp	.LBB25_4
	.p2align	4
.LBB25_5:
	addq	%rcx, %rdx
	cmpq	%rsi, %rdx
	jae	.LBB25_6
.LBB25_4:
	movzbl	(%rdi,%rdx), %r9d
	movl	$1, %ecx
	testb	%r9b, %r9b
	jns	.LBB25_5
	cmpb	$-16, %r9b
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %r9b
	cmovbl	%r8d, %ecx
	leal	11(%r9), %r10d
	xorl	%eax, %eax
	cmpb	$-51, %r10b
	jb	.LBB25_18
	movq	%rsi, %r10
	subq	%rdx, %r10
	cmpq	%rcx, %r10
	jb	.LBB25_18
	movl	$127, %ebx
	shrl	%cl, %ebx
	leaq	(%rdi,%rdx), %r14
	andl	%r9d, %ebx
	movl	$1, %r15d
	.p2align	4
.LBB25_10:
	movl	%ebx, %r10d
	movzbl	(%r14,%r15), %ebx
	cmpb	$-65, %bl
	jg	.LBB25_18
	movl	%r10d, %r11d
	shll	$6, %r11d
	andl	$63, %ebx
	orl	%r11d, %ebx
	incq	%r15
	cmpq	%r15, %rcx
	jne	.LBB25_10
	andb	$-16, %r9b
	cmpb	$-32, %r9b
	jne	.LBB25_14
	cmpl	$2048, %r11d
	jb	.LBB25_18
.LBB25_14:
	cmpl	$4, %ecx
	jne	.LBB25_16
	cmpl	$65536, %r11d
	jb	.LBB25_18
.LBB25_16:
	cmpl	$1114111, %r11d
	ja	.LBB25_18
	andl	$67108832, %r10d
	cmpl	$864, %r10d
	jne	.LBB25_5
	jmp	.LBB25_18
.LBB25_1:
	movl	$1, %eax
	retq
.LBB25_6:
	movl	$1, %eax
.LBB25_18:
	popq	%rbx
	popq	%r14
	popq	%r15
	retq

	.section	.text.026,"ax"
	.globl	gi_string
	.p2align	4
gi_string:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	testq	%rsi, %rsi
	je	.LBB26_1
	movq	%rdi, %rbx
	xorl	%eax, %eax
	movl	$2, %edx
	jmp	.LBB26_3
	.p2align	4
.LBB26_4:
	addq	%rcx, %rax
	cmpq	%rsi, %rax
	jae	.LBB26_5
.LBB26_3:
	movzbl	(%rbx,%rax), %edi
	movl	$1, %ecx
	testb	%dil, %dil
	jns	.LBB26_4
	cmpb	$-16, %dil
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %dil
	cmovbl	%edx, %ecx
	leal	11(%rdi), %r8d
	cmpb	$-51, %r8b
	jb	.LBB26_18
	movq	%rsi, %r8
	subq	%rax, %r8
	cmpq	%rcx, %r8
	jb	.LBB26_18
	movl	$127, %r10d
	shrl	%cl, %r10d
	leaq	(%rbx,%rax), %r11
	andl	%edi, %r10d
	movl	$1, %r14d
	.p2align	4
.LBB26_10:
	movl	%r10d, %r8d
	movzbl	(%r11,%r14), %r10d
	cmpb	$-65, %r10b
	jg	.LBB26_18
	movl	%r8d, %r9d
	shll	$6, %r9d
	andl	$63, %r10d
	orl	%r9d, %r10d
	incq	%r14
	cmpq	%r14, %rcx
	jne	.LBB26_10
	andb	$-16, %dil
	cmpb	$-32, %dil
	jne	.LBB26_14
	cmpl	$2048, %r9d
	jb	.LBB26_18
.LBB26_14:
	cmpl	$4, %ecx
	jne	.LBB26_16
	cmpl	$65536, %r9d
	jb	.LBB26_18
.LBB26_16:
	cmpl	$1114111, %r9d
	ja	.LBB26_18
	andl	$67108832, %r8d
	cmpl	$864, %r8d
	jne	.LBB26_4
.LBB26_18:
	leaq	.L.str.15(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line
.LBB26_5:
	testq	%rsi, %rsi
	js	.LBB26_6
	xorl	%edi, %edi
	movq	%rsi, %r15
	movq	%rsi, %rdx
	callq	gi_alloc
	movq	%rax, %r14
	leaq	32(%rax), %rdi
	movq	%rbx, %rsi
	movq	%r15, %rdx
	callq	memcpy@PLT
	jmp	.LBB26_20
.LBB26_1:
	leaq	gi_sequence.empty(%rip), %r14
.LBB26_20:
	movq	%r14, %rax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB26_6:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line

	.section	.rodata.027,"a"
	.p2align	4
.LCPI27_0:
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
.LCPI27_1:
	.quad	1
	.quad	1

	.section	.text.028,"ax"
	.globl	gi_len
	.p2align	4
gi_len:
	movq	16(%rdi), %rcx
	testq	%rcx, %rcx
	jle	.LBB27_1
	cmpq	$8, %rcx
	jae	.LBB27_5
	xorl	%edx, %edx
	xorl	%eax, %eax
	jmp	.LBB27_4
.LBB27_1:
	xorl	%eax, %eax
	retq
.LBB27_5:
	movabsq	$9223372036854775800, %rdx
	andq	%rcx, %rdx
	pxor	%xmm0, %xmm0
	xorl	%eax, %eax
	movdqa	.LCPI27_0(%rip), %xmm4
	movdqa	.LCPI27_1(%rip), %xmm5
	pxor	%xmm3, %xmm3
	pxor	%xmm2, %xmm2
	pxor	%xmm1, %xmm1
	.p2align	4
.LBB27_6:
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
	jne	.LBB27_6
	paddq	%xmm0, %xmm2
	paddq	%xmm3, %xmm1
	paddq	%xmm2, %xmm1
	pshufd	$238, %xmm1, %xmm0
	paddq	%xmm1, %xmm0
	movq	%xmm0, %rax
	jmp	.LBB27_8
.LBB27_4:
	xorl	%esi, %esi
	cmpb	$-64, 32(%rdi,%rdx)
	setge	%sil
	addq	%rsi, %rax
	incq	%rdx
.LBB27_8:
	cmpq	%rdx, %rcx
	jne	.LBB27_4
	retq

	.section	.text.029,"ax"
	.globl	gi_byte_at
	.p2align	4
gi_byte_at:
	cmpq	16(%rdi), %rsi
	jae	.LBB28_2
	movzbl	32(%rdi,%rsi), %eax
	retq
.LBB28_2:
	pushq	%rax
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.030,"ax"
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
	jne	.LBB29_7
	cmpq	16(%rbx), %r14
	jne	.LBB29_7
	testq	%rbx, %rbx
	je	.LBB29_3
	movq	(%rbx), %rax
	cmpq	$-1, %rax
	je	.LBB29_11
	incq	%rax
	jo	.LBB29_12
	movq	%rax, (%rbx)
	jmp	.LBB29_11
.LBB29_7:
	subq	%r15, %r14
	js	.LBB29_13
	jne	.LBB29_10
	leaq	gi_sequence.empty(%rip), %rbx
	jmp	.LBB29_11
.LBB29_10:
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
.LBB29_11:
	movq	%rbx, %rax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB29_3:
	xorl	%ebx, %ebx
	jmp	.LBB29_11
.LBB29_13:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line
.LBB29_12:
	callq	gi_overflow

	.section	.text.031,"ax"
	.p2align	4
gi_check_slice:
	pushq	%rax
	testq	%rsi, %rsi
	js	.LBB30_10
	cmpq	%rdx, %rsi
	jg	.LBB30_10
	movq	16(%rdi), %rax
	cmpq	%rax, %rdx
	jg	.LBB30_10
	cmpq	%rax, %rsi
	ja	.LBB30_10
	jge	.LBB30_6
	cmpb	$-65, 32(%rdi,%rsi)
	jle	.LBB30_11
.LBB30_6:
	cmpq	%rax, %rdx
	ja	.LBB30_10
	jge	.LBB30_9
	cmpb	$-65, 32(%rdi,%rdx)
	jle	.LBB30_11
.LBB30_9:
	popq	%rax
	retq
.LBB30_10:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line
.LBB30_11:
	leaq	.L.str.16(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line

	.section	.text.032,"ax"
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
	je	.LBB31_1
	movq	%rsi, %rbx
	movq	16(%rdi), %rbp
	testq	%rbp, %rbp
	je	.LBB31_3
	movq	%rbp, %r15
	addq	%r14, %r15
	jo	.LBB31_11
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
	jmp	.LBB31_10
.LBB31_1:
	movq	%rdi, %rbx
	jmp	.LBB31_10
.LBB31_3:
	testq	%rbx, %rbx
	je	.LBB31_7
	movq	(%rbx), %rax
	cmpq	$-1, %rax
	je	.LBB31_7
	incq	%rax
	jo	.LBB31_11
	movq	%rax, (%rbx)
.LBB31_7:
	callq	gi_drop
.LBB31_10:
	movq	%rbx, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB31_11:
	callq	gi_overflow

	.section	.text.033,"ax"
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
	je	.LBB32_7
	testq	%r15, %r15
	jne	.LBB32_3
	cmpq	16(%r14), %r13
	jne	.LBB32_3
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
.LBB32_3:
	movq	16(%rbx), %rax
	movq	%rax, %rbp
	addq	%r12, %rbp
	jo	.LBB32_9
	movq	%rax, (%rsp)
	movq	%rbp, %rsi
	cmpq	24(%rbx), %rbp
	jle	.LBB32_6
	movq	16(%r14), %rax
	cmpq	$96, %rax
	movl	$96, %esi
	cmovlq	%rax, %rsi
	cmpq	%rbp, %rsi
	cmovleq	%rbp, %rsi
.LBB32_6:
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
.LBB32_7:
	movq	%rbx, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB32_9:
	callq	gi_overflow

	.section	.text.034,"ax"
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
.LBB33_1:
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
	ja	.LBB33_1
	testq	%rdi, %rdi
	js	.LBB33_4
	incq	%rsi
	cmpq	$25, %rsi
	jge	.LBB33_10
.LBB33_6:
	cmpq	$24, %rsi
	jne	.LBB33_8
	leaq	gi_sequence.empty(%rip), %rax
	jmp	.LBB33_9
.LBB33_8:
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
.LBB33_9:
	addq	$32, %rsp
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB33_4:
	movb	$45, (%rsp,%rsi)
	cmpq	$25, %rsi
	jl	.LBB33_6
.LBB33_10:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line

	.section	.text.035,"ax"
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
.LBB34_1:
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
	ja	.LBB34_1
	testq	%rsi, %rsi
	js	.LBB34_4
	incq	%r8
	jmp	.LBB34_5
.LBB34_4:
	movb	$45, (%r8)
.LBB34_5:
	movq	%rbx, %r14
	subq	%r8, %r14
	movq	16(%rdi), %r13
	movq	%r13, %r15
	addq	%r14, %r15
	jo	.LBB34_7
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
.LBB34_7:
	callq	gi_overflow

	.section	.text.036,"ax"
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

	.section	.text.037,"ax"
	.globl	gi_text_repeat
	.p2align	4
gi_text_repeat:
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	testq	%rsi, %rsi
	js	.LBB36_15
	movq	%rsi, %rbx
	movq	16(%rdi), %r14
	cmpq	$1, %rsi
	setne	%al
	testq	%r14, %r14
	setne	%cl
	testb	%cl, %al
	je	.LBB36_2
	imulq	%r14, %rbx
	jo	.LBB36_16
	testq	%rbx, %rbx
	je	.LBB36_9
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
	jge	.LBB36_13
	.p2align	4
.LBB36_11:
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
	jl	.LBB36_11
.LBB36_13:
	movq	%r15, %rdi
	jmp	.LBB36_14
.LBB36_2:
	testq	%rdi, %rdi
	je	.LBB36_3
	movq	(%rdi), %rax
	cmpq	$-1, %rax
	je	.LBB36_14
	incq	%rax
	jo	.LBB36_16
	movq	%rax, (%rdi)
	jmp	.LBB36_14
.LBB36_3:
	xorl	%edi, %edi
	jmp	.LBB36_14
.LBB36_9:
	leaq	gi_sequence.empty(%rip), %rdi
.LBB36_14:
	movq	%rdi, %rax
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB36_15:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line
.LBB36_16:
	callq	gi_overflow

	.section	.text.038,"ax"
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
	je	.LBB37_6
	movq	%rdi, %rbx
	cmpq	$1, %r14
	jne	.LBB37_7
	movq	32(%rbx), %rax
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
	movq	8(%rsp), %rax
	movq	16(%rax), %r15
	leaq	-1(%r14), %rdx
	imulq	%r15, %rdx
	jo	.LBB37_31
	testq	%r14, %r14
	jle	.LBB37_12
	movq	8(%rbx), %rax
	leaq	32(%rbx), %rcx
	movq	%rcx, %rsi
	movq	%r14, %rdi
	.p2align	4
.LBB37_10:
	cmpq	$1, %rax
	movq	%rcx, %r8
	cmoveq	%rsi, %r8
	movq	(%r8), %r8
	addq	16(%r8), %rdx
	jo	.LBB37_31
	addq	$16, %rsi
	addq	$8, %rcx
	decq	%rdi
	jne	.LBB37_10
.LBB37_12:
	testq	%rdx, %rdx
	je	.LBB37_15
	xorl	%edi, %edi
	movq	%rdx, %rsi
	callq	gi_alloc
	testq	%r14, %r14
	jg	.LBB37_16
	jmp	.LBB37_30
.LBB37_14:
	xorl	%eax, %eax
	jmp	.LBB37_30
.LBB37_15:
	leaq	gi_sequence.empty(%rip), %rax
	testq	%r14, %r14
	jle	.LBB37_30
.LBB37_16:
	movq	%rax, 24(%rsp)
	movq	%r15, 16(%rsp)
	movq	%r14, 32(%rsp)
	cmpq	$0, 16(%rbx)
	je	.LBB37_32
	movq	24(%rsp), %rax
	movq	%rax, %r15
	leaq	32(%rax), %r13
	leaq	32(%rbx), %r14
	movq	(%r14), %rsi
	movq	16(%rsi), %rbp
	testq	%rbp, %rbp
	je	.LBB37_19
	addq	$32, %rsi
	movq	%r13, %rdi
	movq	%rbp, %rdx
	callq	memcpy@PLT
	addq	%rbp, %r13
.LBB37_19:
	cmpq	$1, 32(%rsp)
	movq	16(%rsp), %rbp
	jne	.LBB37_21
	movq	%r15, %rax
	jmp	.LBB37_30
.LBB37_21:
	addq	$32, 8(%rsp)
	leaq	16(%r14), %r12
	addq	$8, %r14
	movl	$1, %r15d
	jmp	.LBB37_23
	.p2align	4
.LBB37_22:
	movq	16(%rsp), %rbp
	incq	%r15
	addq	$16, %r12
	addq	$8, %r14
	cmpq	%r15, 32(%rsp)
	je	.LBB37_28
.LBB37_23:
	testq	%rbp, %rbp
	je	.LBB37_25
	movq	%r13, %rdi
	movq	8(%rsp), %rsi
	movq	%rbp, %rdx
	callq	memcpy@PLT
	addq	%rbp, %r13
.LBB37_25:
	cmpq	16(%rbx), %r15
	jae	.LBB37_32
	cmpq	$1, 8(%rbx)
	movq	%r14, %rax
	cmoveq	%r12, %rax
	movq	(%rax), %rsi
	movq	16(%rsi), %rbp
	testq	%rbp, %rbp
	je	.LBB37_22
	addq	$32, %rsi
	movq	%r13, %rdi
	movq	%rbp, %rdx
	callq	memcpy@PLT
	addq	%rbp, %r13
	jmp	.LBB37_22
.LBB37_28:
	movq	24(%rsp), %rax
.LBB37_30:
	addq	$40, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB37_31:
	callq	gi_overflow
.LBB37_32:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.039,"ax"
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
	je	.LBB38_1
	leaq	32(%rdi), %rax
	xorl	%esi, %esi
	movabsq	$4294983168, %r8
	movl	$2, %r9d
	jmp	.LBB38_3
	.p2align	4
.LBB38_27:
	addq	%rcx, %rsi
	cmpq	%rdx, %rsi
	jae	.LBB38_28
.LBB38_3:
	movzbl	(%rax,%rsi), %r11d
	movl	$1, %ecx
	testb	%r11b, %r11b
	js	.LBB38_5
	movl	%r11d, %r10d
	jmp	.LBB38_16
	.p2align	4
.LBB38_5:
	cmpb	$-16, %r11b
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %r11b
	cmovbl	%r9d, %ecx
	leal	11(%r11), %r10d
	cmpb	$-51, %r10b
	jb	.LBB38_57
	movq	%rdx, %r10
	subq	%rsi, %r10
	cmpq	%rcx, %r10
	jb	.LBB38_57
	movl	$127, %r10d
	shrl	%cl, %r10d
	leaq	(%rax,%rsi), %r14
	andl	%r11d, %r10d
	movl	$1, %r15d
	.p2align	4
.LBB38_8:
	movl	%r10d, %ebx
	movzbl	(%r14,%r15), %r10d
	cmpb	$-65, %r10b
	jg	.LBB38_57
	movl	%ebx, %ebp
	shll	$6, %ebp
	andl	$63, %r10d
	orl	%ebp, %r10d
	incq	%r15
	cmpq	%r15, %rcx
	jne	.LBB38_8
	andb	$-16, %r11b
	cmpb	$-32, %r11b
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
	cmpl	$132, %r10d
	jg	.LBB38_19
	cmpl	$32, %r10d
	ja	.LBB38_22
	movl	%r10d, %r11d
	btq	%r11, %r8
	jb	.LBB38_27
	jmp	.LBB38_22
	.p2align	4
.LBB38_19:
	cmpl	$133, %r10d
	je	.LBB38_27
	cmpl	$160, %r10d
	je	.LBB38_27
	cmpl	$5760, %r10d
	je	.LBB38_27
.LBB38_22:
	cmpl	$12288, %r10d
	je	.LBB38_27
	cmpl	$8287, %r10d
	je	.LBB38_27
	cmpl	$8239, %r10d
	je	.LBB38_27
	leal	-8192(%r10), %r11d
	cmpl	$11, %r11d
	jb	.LBB38_27
	andl	$2097150, %r10d
	cmpl	$8232, %r10d
	je	.LBB38_27
.LBB38_28:
	cmpq	%rsi, %rdx
	jbe	.LBB38_56
	movl	$2, %r9d
	jmp	.LBB38_30
.LBB38_54:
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
	jne	.LBB38_55
	.p2align	4
.LBB38_50:
	cmpq	%rsi, %rdx
	jbe	.LBB38_56
.LBB38_30:
	movq	%rdx, %r10
	leaq	-1(%rdx), %rcx
	cmpq	%rcx, %rsi
	movq	%rcx, %rdx
	cmovbq	%rsi, %rdx
	jae	.LBB38_33
	.p2align	4
.LBB38_31:
	movzbl	(%rax,%rcx), %ebx
	cmpb	$-64, %bl
	jge	.LBB38_34
	decq	%rcx
	cmpq	%rsi, %rcx
	ja	.LBB38_31
.LBB38_33:
	movzbl	(%rax,%rdx), %ebx
	jmp	.LBB38_35
	.p2align	4
.LBB38_34:
	movq	%rcx, %rdx
.LBB38_35:
	movzbl	%bl, %r11d
	testb	%r11b, %r11b
	jns	.LBB38_47
	cmpb	$-16, %bl
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %bl
	cmovbl	%r9d, %ecx
	leal	11(%rbx), %ebp
	cmpb	$-51, %bpl
	jb	.LBB38_57
	movq	%r10, %r14
	subq	%rdx, %r14
	cmpq	%rcx, %r14
	jb	.LBB38_57
	movl	$127, %ebp
	shrl	%cl, %ebp
	leaq	(%rax,%rdx), %r15
	andl	%r11d, %ebp
	movl	$1, %r12d
	movl	%ebp, %r11d
	.p2align	4
.LBB38_39:
	movl	%r11d, %ebp
	movzbl	(%r15,%r12), %r11d
	cmpb	$-65, %r11b
	jg	.LBB38_57
	movl	%ebp, %r14d
	shll	$6, %r14d
	andl	$63, %r11d
	orl	%r14d, %r11d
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
	cmpl	$132, %r11d
	jg	.LBB38_51
	cmpl	$32, %r11d
	ja	.LBB38_54
	movl	%r11d, %ecx
	btq	%rcx, %r8
	jb	.LBB38_50
	jmp	.LBB38_54
	.p2align	4
.LBB38_51:
	cmpl	$133, %r11d
	je	.LBB38_50
	cmpl	$160, %r11d
	je	.LBB38_50
	cmpl	$5760, %r11d
	je	.LBB38_50
	jmp	.LBB38_54
.LBB38_1:
	xorl	%esi, %esi
	xorl	%edx, %edx
.LBB38_56:
	popq	%rbx
	popq	%r12
	popq	%r14
	popq	%r15
	popq	%rbp
	jmp	gi_slice
.LBB38_55:
	movq	%r10, %rdx
	jmp	.LBB38_56
.LBB38_57:
	leaq	.L.str.15(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line

	.section	.text.040,"ax"
	.globl	gi_scan
	.p2align	4
gi_scan:
	pushq	%r14
	pushq	%rbx
	pushq	%rax
	testq	%rsi, %rsi
	js	.LBB39_6
	movq	16(%rdi), %rbx
	movq	%rbx, %rax
	subq	%rsi, %rax
	jle	.LBB39_5
	cmpq	$255, %rdx
	jbe	.LBB39_4
	movq	%rbx, %rsi
	jmp	.LBB39_5
.LBB39_4:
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
.LBB39_5:
	movq	%rsi, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	retq
.LBB39_6:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.041,"ax"
	.globl	gi_text_find_from
	.p2align	4
gi_text_find_from:
	pushq	%rbx
	movq	%rdx, %rbx
	cmpq	16(%rdi), %rdx
	ja	.LBB40_4
	movq	%rsi, %rdx
	jge	.LBB40_3
	cmpb	$-65, 32(%rdi,%rbx)
	jle	.LBB40_5
.LBB40_3:
	movq	16(%rdx), %rcx
	addq	$32, %rdx
	movq	%rbx, %rsi
	callq	gi_find_text
	addq	%rax, %rbx
	testq	%rax, %rax
	movq	$-1, %rax
	cmovnsq	%rbx, %rax
	popq	%rbx
	retq
.LBB40_4:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line
.LBB40_5:
	leaq	.L.str.16(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line

	.section	.text.042,"ax"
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
	je	.LBB41_1
	movq	%rcx, %rbx
	movq	16(%rdi), %rbp
	subq	%rsi, %rbp
	subq	%rcx, %rbp
	jae	.LBB41_3
.LBB41_50:
	movq	$-1, %r12
	jmp	.LBB41_51
.LBB41_1:
	xorl	%r12d, %r12d
.LBB41_51:
	movq	%r12, %rax
	addq	$72, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB41_3:
	movq	%rdx, %r14
	leaq	(%rdi,%rsi), %r12
	addq	$32, %r12
	cmpq	$33, %rbx
	jb	.LBB41_34
	cmpq	$65, %rbp
	jb	.LBB41_34
	movl	$1, %r8d
	xorl	%ecx, %ecx
	xorl	%eax, %eax
	movl	$1, %esi
	movl	$1, %r13d
	xorl	%edx, %edx
	jmp	.LBB41_6
	.p2align	4
.LBB41_7:
	incq	%rdx
	cmpq	%r13, %rdx
	cmoveq	%rcx, %rdx
	movl	$0, %edi
	cmoveq	%r13, %rdi
	addq	%rsi, %rdi
.LBB41_11:
	leaq	(%rdi,%rdx), %r8
	movq	%rdi, %rsi
	cmpq	%rbx, %r8
	jae	.LBB41_12
.LBB41_6:
	leaq	(%r14,%rax), %rdi
	movzbl	(%rdx,%rdi), %r9d
	movzbl	(%r14,%r8), %r8d
	cmpb	%r8b, %r9b
	je	.LBB41_7
	leaq	1(%rsi), %rdi
	cmpb	%r8b, %r9b
	jbe	.LBB41_9
	addq	%rdx, %rdi
	movq	%rdi, %r13
	subq	%rax, %r13
	xorl	%edx, %edx
	jmp	.LBB41_11
	.p2align	4
.LBB41_9:
	movl	$1, %r13d
	xorl	%edx, %edx
	movq	%rsi, %rax
	jmp	.LBB41_11
.LBB41_34:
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
	ja	.LBB41_45
	movdqu	(%r12), %xmm0
	movdqa	%xmm1, %xmm2
	movdqu	-1(%r12,%rbx), %xmm1
	movdqa	%xmm2, 48(%rsp)
	pcmpeqb	%xmm2, %xmm0
	pcmpeqb	%xmm3, %xmm1
	pand	%xmm0, %xmm1
	pmovmskb	%xmm1, %r13d
	cmpq	$2, %rbx
	ja	.LBB41_38
	testw	%r13w, %r13w
	je	.LBB41_38
	xorl	%ebp, %ebp
.LBB41_44:
	rep	bsfl %r13d, %r12d
	addq	%rbp, %r12
	jmp	.LBB41_51
.LBB41_12:
	movl	$1, %r9d
	xorl	%ecx, %ecx
	xorl	%r15d, %r15d
	movl	$1, %edi
	movl	$1, %edx
	xorl	%esi, %esi
	jmp	.LBB41_13
	.p2align	4
.LBB41_14:
	incq	%rsi
	cmpq	%rdx, %rsi
	cmoveq	%rcx, %rsi
	movl	$0, %r8d
	cmoveq	%rdx, %r8
	addq	%rdi, %r8
.LBB41_18:
	leaq	(%r8,%rsi), %r9
	movq	%r8, %rdi
	cmpq	%rbx, %r9
	jae	.LBB41_19
.LBB41_13:
	leaq	(%r14,%r15), %r8
	movzbl	(%rsi,%r8), %r10d
	movzbl	(%r14,%r9), %r9d
	cmpb	%r9b, %r10b
	je	.LBB41_14
	leaq	1(%rdi), %r8
	cmpb	%r9b, %r10b
	jae	.LBB41_16
	addq	%rsi, %r8
	movq	%r8, %rdx
	subq	%r15, %rdx
	xorl	%esi, %esi
	jmp	.LBB41_18
	.p2align	4
.LBB41_16:
	movl	$1, %edx
	xorl	%esi, %esi
	movq	%rdi, %r15
	jmp	.LBB41_18
.LBB41_19:
	cmpq	%r15, %rax
	cmovaq	%rax, %r15
	cmovbq	%rdx, %r13
	movq	%rbx, %rax
	subq	%r13, %rax
	cmpq	%rax, %r15
	ja	.LBB41_21
	leaq	(%r14,%r13), %rsi
	movq	%r14, %rdi
	movq	%r15, %rdx
	movq	%rax, (%rsp)
	callq	memcmp@PLT
	movq	(%rsp), %r10
	testl	%eax, %eax
	je	.LBB41_22
.LBB41_21:
	movq	%rbx, %rax
	subq	%r15, %rax
	leaq	1(%rax), %r13
	cmpq	%rax, %r15
	cmovaq	%r15, %r13
	xorl	%r10d, %r10d
.LBB41_22:
	movq	%r12, %r9
	leaq	-1(%r12), %rax
	movl	$1, %ecx
	subq	%r15, %rcx
	xorl	%edx, %edx
	xorl	%r12d, %r12d
.LBB41_23:
	cmpq	%rdx, %r15
	movq	%rdx, %rsi
	cmovaq	%r15, %rsi
	cmpq	%rbx, %rsi
	jae	.LBB41_27
	leaq	(%r9,%r12), %rdi
	.p2align	4
.LBB41_25:
	movzbl	(%rdi,%rsi), %r8d
	cmpb	(%r14,%rsi), %r8b
	jne	.LBB41_29
	incq	%rsi
	cmpq	%rsi, %rbx
	jne	.LBB41_25
.LBB41_27:
	cmpq	%rdx, %r15
	jbe	.LBB41_51
	leaq	(%rax,%r12), %rsi
	movq	%r15, %rdi
	.p2align	4
.LBB41_31:
	movzbl	(%rsi,%rdi), %r8d
	cmpb	-1(%r14,%rdi), %r8b
	jne	.LBB41_32
	decq	%rdi
	cmpq	%rdx, %rdi
	ja	.LBB41_31
	jmp	.LBB41_51
.LBB41_32:
	movq	%r13, %rsi
	movq	%r10, %rdx
	jmp	.LBB41_33
.LBB41_29:
	addq	%rcx, %rsi
	xorl	%edx, %edx
.LBB41_33:
	addq	%rsi, %r12
	cmpq	%rbp, %r12
	jbe	.LBB41_23
	jmp	.LBB41_50
.LBB41_45:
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
	je	.LBB41_50
	incq	%r12
	movq	%r12, %rbp
	incq	%r14
	leaq	-2(%rbx), %r15
	.p2align	4
.LBB41_47:
	rep	bsfl %r13d, %r12d
	cmpq	$3, %rbx
	jb	.LBB41_51
	leaq	(%r12,%rbp), %rdi
	movq	%r14, %rsi
	movq	%r15, %rdx
	callq	memcmp@PLT
	testl	%eax, %eax
	je	.LBB41_51
	leal	-1(%r13), %eax
	andl	%r13d, %eax
	movl	%eax, %r13d
	jne	.LBB41_47
	jmp	.LBB41_50
.LBB41_38:
	movq	%rax, 32(%rsp)
	leaq	1(%r12), %rax
	movq	%rax, 40(%rsp)
	incq	%r14
	leaq	-2(%rbx), %r15
	xorl	%ebp, %ebp
	movq	%r12, 24(%rsp)
	movdqa	%xmm3, (%rsp)
	.p2align	4
.LBB41_39:
	testl	%r13d, %r13d
	je	.LBB41_41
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
	jne	.LBB41_39
	jmp	.LBB41_51
.LBB41_41:
	movq	32(%rsp), %rax
	cmpq	%rax, %rbp
	je	.LBB41_50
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
	ja	.LBB41_39
	testw	%r13w, %r13w
	je	.LBB41_39
	jmp	.LBB41_44

	.section	.text.043,"ax"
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
	je	.LBB42_2
	xorl	%eax, %eax
	retq
.LBB42_2:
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

	.section	.text.044,"ax"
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

	.section	.text.045,"ax"
	.globl	gi_fill
	.p2align	4
gi_fill:
	testq	%rdi, %rdi
	jle	.LBB44_1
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
	jae	.LBB44_6
	xorl	%ecx, %ecx
	jmp	.LBB44_5
.LBB44_1:
	leaq	gi_sequence.empty+64(%rip), %rax
	retq
.LBB44_6:
	movabsq	$9223372036854775804, %rcx
	andq	%r14, %rcx
	movq	%rbx, %xmm0
	pshufd	$68, %xmm0, %xmm0
	xorl	%edx, %edx
	.p2align	4
.LBB44_7:
	movdqu	%xmm0, 32(%rax,%rdx,8)
	movdqu	%xmm0, 48(%rax,%rdx,8)
	addq	$4, %rdx
	cmpq	%rdx, %rcx
	jne	.LBB44_7
	jmp	.LBB44_8
.LBB44_5:
	movq	%rbx, 32(%rax,%rcx,8)
	incq	%rcx
.LBB44_8:
	cmpq	%rcx, %r14
	jne	.LBB44_5
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	retq

	.section	.rodata.046,"a"
	.p2align	4
.LCPI45_0:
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
.LCPI45_1:
	.quad	2
	.quad	2
.LCPI45_2:
	.quad	4
	.quad	4

	.section	.text.047,"ax"
	.globl	gi_range
	.p2align	4
gi_range:
	testq	%rdi, %rdi
	jle	.LBB45_1
	pushq	%rbx
	movq	%rdi, %rbx
	movl	$2, %edi
	movq	%rbx, %rsi
	movq	%rbx, %rdx
	callq	gi_alloc
	cmpq	$4, %rbx
	jae	.LBB45_6
	xorl	%ecx, %ecx
	jmp	.LBB45_5
.LBB45_1:
	leaq	gi_sequence.empty+64(%rip), %rax
	retq
.LBB45_6:
	movabsq	$9223372036854775804, %rcx
	andq	%rbx, %rcx
	movdqa	.LCPI45_0(%rip), %xmm0
	xorl	%edx, %edx
	movdqa	.LCPI45_1(%rip), %xmm1
	movdqa	.LCPI45_2(%rip), %xmm2
	.p2align	4
.LBB45_7:
	movdqa	%xmm0, %xmm3
	paddq	%xmm1, %xmm3
	movdqu	%xmm0, 32(%rax,%rdx,8)
	movdqu	%xmm3, 48(%rax,%rdx,8)
	addq	$4, %rdx
	paddq	%xmm2, %xmm0
	cmpq	%rdx, %rcx
	jne	.LBB45_7
	jmp	.LBB45_8
.LBB45_5:
	movq	%rcx, 32(%rax,%rcx,8)
	incq	%rcx
.LBB45_8:
	cmpq	%rcx, %rbx
	jne	.LBB45_5
	popq	%rbx
	retq

	.section	.text.048,"ax"
	.globl	gi_text_filter
	.p2align	4
gi_text_filter:
	jmp	gi_filter_rows

	.section	.rodata.049,"a"
	.p2align	4
.LCPI47_0:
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
.LCPI47_1:
	.quad	2
	.quad	2
.LCPI47_2:
	.quad	4
	.quad	4

	.section	.text.050,"ax"
	.p2align	4
gi_filter_rows:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$1112, %rsp
	movq	16(%rdi), %rbx
	movq	16(%rsi), %r13
	testq	%r13, %r13
	je	.LBB47_1
	leaq	gi_sequence.empty+64(%rip), %r14
	testq	%rbx, %rbx
	jle	.LBB47_52
	movq	%rsi, %r15
	movq	%rdi, %rdx
	addq	$32, %r15
	movzbl	(%r15), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm4
	movzbl	-1(%r15,%r13), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm0
	movdqa	%xmm0, 64(%rsp)
	leaq	32(%rdi), %rsi
	cmpq	$3, 8(%rdi)
	setne	%al
	testq	%rsi, %rsi
	sete	%r8b
	orb	%al, %r8b
	leaq	-2(%r13), %r12
	cmpq	$256, %rbx
	movl	$256, %eax
	cmovbq	%rbx, %rax
	movq	%rax, 56(%rsp)
	movq	$0, 8(%rsp)
	xorl	%ebp, %ebp
	xorl	%r14d, %r14d
	movq	%rdi, 24(%rsp)
	movdqa	%xmm4, 32(%rsp)
	movq	%rsi, 16(%rsp)
	movb	%r8b, 7(%rsp)
	jmp	.LBB47_11
.LBB47_37:
	movq	%rbp, 80(%rsp,%rdx,8)
.LBB47_46:
	incq	%rdx
	movq	%rdx, 8(%rsp)
.LBB47_47:
	movq	24(%rsp), %rdx
	movq	16(%rsp), %rsi
	movzbl	7(%rsp), %r8d
.LBB47_48:
	incq	%rbp
	cmpq	%rbx, %rbp
	je	.LBB47_49
.LBB47_11:
	testb	%r8b, %r8b
	je	.LBB47_12
	cmpq	16(%rdx), %rbp
	jae	.LBB47_53
	xorl	%ecx, %ecx
	cmpq	$1, 8(%rdx)
	sete	%cl
	addl	$3, %ecx
	movq	%rbp, %rax
	shlq	%cl, %rax
	addq	%rsi, %rax
	jmp	.LBB47_15
	.p2align	4
.LBB47_12:
	leaq	(%rsi,%rbp,8), %rax
.LBB47_15:
	movq	(%rax), %rdi
	movq	16(%rdi), %rax
	subq	%r13, %rax
	jb	.LBB47_48
	cmpq	$8, %r13
	ja	.LBB47_35
	cmpq	$15, %rax
	jb	.LBB47_35
	addq	$32, %rdi
	addq	$-15, %rax
	xorl	%r9d, %r9d
	jmp	.LBB47_19
	.p2align	4
.LBB47_34:
	movq	%rcx, %r9
.LBB47_19:
	leaq	16(%r9), %rdx
	cmpq	%rax, %rdx
	movq	%rax, %rcx
	cmovbq	%rdx, %rcx
	leaq	(%rdi,%r9), %r8
	leaq	(%rdi,%rcx), %rsi
	movdqu	(%rdi,%r9), %xmm0
	movdqu	(%rdi,%rcx), %xmm1
	cmpq	$1, %r13
	jne	.LBB47_21
	pcmpeqb	%xmm4, %xmm0
	pcmpeqb	%xmm4, %xmm1
	jmp	.LBB47_22
	.p2align	4
.LBB47_21:
	pcmpeqb	%xmm4, %xmm1
	pcmpeqb	%xmm4, %xmm0
	movdqu	-1(%r8,%r13), %xmm2
	movdqa	64(%rsp), %xmm3
	pcmpeqb	%xmm3, %xmm2
	pand	%xmm2, %xmm0
	movdqu	-1(%rsi,%r13), %xmm2
	pcmpeqb	%xmm3, %xmm2
	pand	%xmm2, %xmm1
.LBB47_22:
	movdqa	%xmm0, %xmm2
	por	%xmm1, %xmm2
	psllw	$7, %xmm2
	pmovmskb	%xmm2, %r9d
	testl	%r9d, %r9d
	je	.LBB47_31
	cmpq	$3, %r13
	jb	.LBB47_36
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
	cmpq	$1, %r12
	je	.LBB47_30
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
	cmpq	$2, %r12
	je	.LBB47_30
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
	cmpq	$3, %r12
	je	.LBB47_30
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
	cmpq	$4, %r12
	je	.LBB47_30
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
	cmpq	$5, %r12
	je	.LBB47_30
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
.LBB47_30:
	por	%xmm1, %xmm0
	psllw	$7, %xmm0
	pmovmskb	%xmm0, %esi
	testl	%esi, %esi
	jne	.LBB47_36
.LBB47_31:
	cmpq	%rdx, %rax
	jbe	.LBB47_47
	addq	$16, %rcx
	cmpq	%rax, %rcx
	jb	.LBB47_34
	movq	%rax, %rcx
	jmp	.LBB47_34
	.p2align	4
.LBB47_35:
	xorl	%esi, %esi
	movq	%r15, %rdx
	movq	%r13, %rcx
	callq	gi_find_text
	movdqa	32(%rsp), %xmm4
	testq	%rax, %rax
	js	.LBB47_47
.LBB47_36:
	movq	8(%rsp), %rdx
	cmpq	$127, %rdx
	jle	.LBB47_37
	testq	%r14, %r14
	jne	.LBB47_40
	movl	$2, %edi
	movl	$128, %esi
	movq	56(%rsp), %rdx
	callq	gi_alloc
	movq	%rax, %r14
	leaq	32(%rax), %rdi
	movl	$1024, %edx
	leaq	80(%rsp), %rsi
	callq	memcpy@PLT
	movdqa	32(%rsp), %xmm4
	movq	8(%rsp), %rdx
.LBB47_40:
	movq	16(%r14), %rax
	testq	%rax, %rax
	je	.LBB47_45
	cmpq	$1, 8(%r14)
	je	.LBB47_45
	cmpq	$1, (%r14)
	jne	.LBB47_45
	cmpq	24(%r14), %rax
	jge	.LBB47_45
	leaq	1(%rax), %rcx
	movq	%rcx, 16(%r14)
	movq	%rbp, 32(%r14,%rax,8)
	jmp	.LBB47_46
.LBB47_45:
	movq	%r14, %rdi
	movq	%rbp, %rsi
	xorl	%edx, %edx
	callq	gi_append_general
	movdqa	32(%rsp), %xmm4
	movq	8(%rsp), %rdx
	movq	%rax, %r14
	jmp	.LBB47_46
.LBB47_49:
	testq	%r14, %r14
	jne	.LBB47_52
	leaq	gi_sequence.empty+64(%rip), %r14
	cmpq	$0, 8(%rsp)
	je	.LBB47_52
	movl	$2, %edi
	movq	8(%rsp), %rbx
	movq	%rbx, %rsi
	movq	%rbx, %rdx
	callq	gi_alloc
	movq	%rax, %r14
	leaq	32(%rax), %rdi
	shlq	$3, %rbx
	leaq	80(%rsp), %rsi
	movq	%rbx, %rdx
	callq	memcpy@PLT
	jmp	.LBB47_52
.LBB47_1:
	testq	%rbx, %rbx
	jle	.LBB47_2
	movl	$2, %edi
	movq	%rbx, %rsi
	movq	%rbx, %rdx
	callq	gi_alloc
	movq	%rax, %r14
	cmpq	$4, %rbx
	jae	.LBB47_5
	xorl	%eax, %eax
	jmp	.LBB47_8
.LBB47_2:
	leaq	gi_sequence.empty+64(%rip), %r14
	jmp	.LBB47_52
.LBB47_5:
	movabsq	$9223372036854775804, %rax
	andq	%rbx, %rax
	movdqa	.LCPI47_0(%rip), %xmm0
	xorl	%ecx, %ecx
	movdqa	.LCPI47_1(%rip), %xmm1
	movdqa	.LCPI47_2(%rip), %xmm2
	.p2align	4
.LBB47_6:
	movdqa	%xmm0, %xmm3
	paddq	%xmm1, %xmm3
	movdqu	%xmm0, 32(%r14,%rcx,8)
	movdqu	%xmm3, 48(%r14,%rcx,8)
	addq	$4, %rcx
	paddq	%xmm2, %xmm0
	cmpq	%rcx, %rax
	jne	.LBB47_6
	jmp	.LBB47_7
.LBB47_53:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line
.LBB47_7:
	cmpq	%rax, %rbx
	je	.LBB47_52
.LBB47_8:
	movq	%rax, 32(%r14,%rax,8)
	incq	%rax
	jmp	.LBB47_7
.LBB47_52:
	movq	%r14, %rax
	addq	$1112, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq

	.section	.text.051,"ax"
	.globl	gi_text_upper
	.p2align	4
gi_text_upper:
	movl	$1, %esi
	jmp	gi_case

	.section	.rodata.052,"a"
	.p2align	4
.LCPI49_0:
	.long	2147483648
	.long	2147483648
	.long	2147483648
	.long	2147483648
.LCPI49_1:
	.long	2147483674
	.long	2147483674
	.long	2147483674
	.long	2147483674
.LCPI49_2:
	.zero	16,32
.LCPI49_3:
	.long	2147483673
	.long	2147483673
	.long	2147483673
	.long	2147483673
.LCPI49_4:
	.short	8224
	.short	8224
	.zero	2
	.zero	2
	.zero	2
	.zero	2
	.zero	2
	.zero	2

	.section	.text.053,"ax"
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
	jle	.LBB49_19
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
.LBB49_2:
	movsbl	(%r14,%rax), %edx
	testl	%edx, %edx
	js	.LBB49_3
	subl	%ebx, %edx
	xorl	%esi, %esi
	cmpl	$26, %edx
	setb	%sil
	orl	%esi, %ecx
	incq	%rax
	cmpq	%rax, %r13
	jne	.LBB49_2
	testl	%ecx, %ecx
	je	.LBB49_19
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
	jne	.LBB49_34
	movabsq	$9223372036854775792, %rcx
	movd	%ebx, %xmm0
	cmpq	$16, %r13
	jae	.LBB49_27
	xorl	%r12d, %r12d
	jmp	.LBB49_31
.LBB49_19:
	testq	%r15, %r15
	je	.LBB49_20
	movq	(%r15), %rax
	cmpq	$-1, %rax
	je	.LBB49_39
	incq	%rax
	jo	.LBB49_42
	movq	%rax, (%r15)
	jmp	.LBB49_39
.LBB49_3:
	movl	$2147483648, %eax
	cmpq	%rax, %r13
	jge	.LBB49_40
	leaq	gi_linux_icu.once(%rip), %rdi
	leaq	gi_resolve_icu(%rip), %rsi
	callq	pthread_once@PLT
	testl	%eax, %eax
	jne	.LBB49_41
	movl	$0, 12(%rsp)
	leaq	.L.str.17(%rip), %rdi
	leaq	12(%rsp), %rdx
	xorl	%esi, %esi
	callq	*gi_map_open(%rip)
	movq	%rax, 16(%rsp)
	testq	%rax, %rax
	je	.LBB49_41
	cmpl	$0, 12(%rsp)
	jg	.LBB49_41
	movl	%r13d, %ebx
	.p2align	4
.LBB49_8:
	leaq	gi_sequence.empty(%rip), %r15
	testl	%ebx, %ebx
	je	.LBB49_10
	movslq	%ebx, %rdx
	xorl	%edi, %edi
	movq	%rdx, %rsi
	callq	gi_alloc
	movq	%rax, %r15
.LBB49_10:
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
	js	.LBB49_40
	movl	%eax, %r13d
	movl	12(%rsp), %eax
	cmpl	%ebx, %r13d
	jle	.LBB49_13
	cmpl	$15, %eax
	jne	.LBB49_13
	movq	%r15, %rdi
	callq	gi_drop
	movl	%r13d, %ebx
	movq	%r14, %r13
	movq	%r12, %r14
	jmp	.LBB49_8
.LBB49_13:
	cmpl	%ebx, %r13d
	jg	.LBB49_41
	testl	%eax, %eax
	jg	.LBB49_41
	movl	%r13d, %eax
	movq	%rax, 16(%r15)
	movq	16(%rsp), %rdi
	callq	*gi_map_close(%rip)
	jmp	.LBB49_39
.LBB49_20:
	xorl	%r15d, %r15d
	jmp	.LBB49_39
.LBB49_27:
	movq	%r13, %r12
	andq	%rcx, %r12
	pshufd	$0, %xmm0, %xmm1
	xorl	%edx, %edx
	pxor	%xmm2, %xmm2
	movdqa	.LCPI49_0(%rip), %xmm3
	movdqa	.LCPI49_1(%rip), %xmm4
	movdqa	.LCPI49_2(%rip), %xmm5
	.p2align	4
.LBB49_28:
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
	jne	.LBB49_28
	cmpq	%r12, %r13
	je	.LBB49_38
	testb	$12, %r13b
	je	.LBB49_34
.LBB49_31:
	movq	%r12, %rdx
	addq	$12, %rcx
	movq	%rcx, %r12
	andq	%r13, %r12
	pshufd	$0, %xmm0, %xmm0
	pxor	%xmm1, %xmm1
	movdqa	.LCPI49_0(%rip), %xmm2
	movdqa	.LCPI49_3(%rip), %xmm3
	pcmpeqd	%xmm4, %xmm4
	movdqa	.LCPI49_4(%rip), %xmm5
	.p2align	4
.LBB49_32:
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
	jne	.LBB49_32
	cmpq	%r12, %r13
	je	.LBB49_38
.LBB49_34:
	movq	%r12, %rcx
	orq	$1, %rcx
	testb	$1, %r13b
	je	.LBB49_36
	movzbl	(%r14,%r12), %edx
	movl	%edx, %esi
	subl	%ebx, %esi
	cmpl	$26, %esi
	setb	%sil
	shlb	$5, %sil
	xorb	%dl, %sil
	movb	%sil, 32(%rax,%r12)
	movq	%rcx, %r12
.LBB49_36:
	cmpq	%rcx, %r13
	je	.LBB49_38
	.p2align	4
.LBB49_37:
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
	jne	.LBB49_37
.LBB49_38:
	movq	%rax, %r15
.LBB49_39:
	movq	%r15, %rax
	addq	$24, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB49_40:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line
.LBB49_41:
	leaq	.L.str.18(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line
.LBB49_42:
	callq	gi_overflow

	.section	.text.054,"ax"
	.globl	gi_text_lower
	.p2align	4
gi_text_lower:
	xorl	%esi, %esi
	jmp	gi_case

	.section	.text.055,"ax"
	.globl	gi_text_fold
	.p2align	4
gi_text_fold:
	movl	$2, %esi
	jmp	gi_case

	.section	.text.056,"ax"
	.globl	gi_text_nfc
	.p2align	4
gi_text_nfc:
	xorl	%esi, %esi
	jmp	gi_normalize

	.section	.text.057,"ax"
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
	jle	.LBB53_1
	.p2align	4
.LBB53_4:
	cmpb	$0, (%r14,%rax)
	js	.LBB53_1
	incq	%rax
	cmpq	%rax, %rbx
	jne	.LBB53_4
	jmp	.LBB53_6
.LBB53_1:
	cmpq	%rbx, %rax
	jne	.LBB53_2
.LBB53_6:
	testq	%r15, %r15
	je	.LBB53_7
	movq	(%r15), %rax
	cmpq	$-1, %rax
	je	.LBB53_47
	incq	%rax
	jo	.LBB53_48
	movq	%rax, (%r15)
	jmp	.LBB53_47
.LBB53_2:
	movl	$2147483648, %eax
	cmpq	%rax, %rbx
	jge	.LBB53_3
	movl	%esi, %ebp
	leaq	gi_linux_icu.once(%rip), %rdi
	leaq	gi_resolve_icu(%rip), %rsi
	callq	pthread_once@PLT
	testl	%eax, %eax
	jne	.LBB53_49
	movl	$0, 12(%rsp)
	movl	%ebp, %eax
	leaq	gi_forms(%rip), %rcx
	leaq	12(%rsp), %rdi
	callq	*(%rcx,%rax,8)
	cmpl	$0, 12(%rsp)
	jg	.LBB53_49
	movq	%rax, %r15
	testq	%rax, %rax
	je	.LBB53_49
	movl	$0, 20(%rsp)
	movl	$0, 16(%rsp)
	movslq	%ebx, %rdi
	addq	%rdi, %rdi
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB53_16
	callq	*(%rax)
	jmp	.LBB53_17
.LBB53_7:
	xorl	%r15d, %r15d
	jmp	.LBB53_47
.LBB53_16:
	callq	malloc@PLT
.LBB53_17:
	movq	%rax, %r12
	testq	%rax, %rax
	je	.LBB53_50
	leaq	20(%rsp), %rdx
	leaq	12(%rsp), %r9
	movq	%r12, %rdi
	movl	%ebx, %esi
	movq	%r14, %rcx
	movl	%ebx, %r8d
	callq	*gi_from_utf8(%rip)
	cmpl	$0, 12(%rsp)
	jg	.LBB53_49
	movl	20(%rsp), %r13d
	jmp	.LBB53_20
	.p2align	4
.LBB53_28:
	callq	*24(%rax)
	movl	%ebp, %r13d
.LBB53_20:
	movslq	%r13d, %rdi
	addq	%rdi, %rdi
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB53_22
	callq	*(%rax)
	jmp	.LBB53_23
	.p2align	4
.LBB53_22:
	callq	malloc@PLT
.LBB53_23:
	movq	%rax, %r14
	testq	%rax, %rax
	je	.LBB53_50
	movl	$0, 12(%rsp)
	movl	20(%rsp), %edx
	movq	%r15, %rdi
	movq	%r12, %rsi
	movq	%r14, %rcx
	movl	%r13d, %r8d
	leaq	12(%rsp), %r9
	callq	*gi_transform(%rip)
	testl	%eax, %eax
	js	.LBB53_3
	movl	%eax, %ebp
	movq	gi_allocator(%rip), %rax
	cmpl	%r13d, %ebp
	jle	.LBB53_30
	cmpl	$15, 12(%rsp)
	jne	.LBB53_30
	movq	%r14, %rdi
	testq	%rax, %rax
	jne	.LBB53_28
	callq	free@PLT
	movl	%ebp, %r13d
	jmp	.LBB53_20
.LBB53_30:
	movq	%r12, %rdi
	testq	%rax, %rax
	je	.LBB53_32
	callq	*24(%rax)
	cmpl	%r13d, %ebp
	jle	.LBB53_34
	jmp	.LBB53_49
.LBB53_32:
	callq	free@PLT
	cmpl	%r13d, %ebp
	jg	.LBB53_49
.LBB53_34:
	cmpl	$0, 12(%rsp)
	jg	.LBB53_49
	leaq	16(%rsp), %r12
	leaq	12(%rsp), %r13
	.p2align	4
.LBB53_36:
	movl	$0, 12(%rsp)
	leaq	gi_sequence.empty(%rip), %r15
	testl	%ebx, %ebx
	je	.LBB53_38
	movslq	%ebx, %rdx
	xorl	%edi, %edi
	movq	%rdx, %rsi
	callq	gi_alloc
	movq	%rax, %r15
.LBB53_38:
	leaq	32(%r15), %rdi
	movl	%ebx, %esi
	movq	%r12, %rdx
	movq	%r14, %rcx
	movl	%ebp, %r8d
	movq	%r13, %r9
	callq	*gi_to_utf8(%rip)
	movl	16(%rsp), %eax
	testl	%eax, %eax
	js	.LBB53_3
	cmpl	%ebx, %eax
	jle	.LBB53_41
	cmpl	$15, 12(%rsp)
	jne	.LBB53_41
	movq	%r15, %rdi
	callq	gi_drop
	movl	16(%rsp), %ebx
	jmp	.LBB53_36
.LBB53_41:
	movq	gi_allocator(%rip), %rax
	movq	%r14, %rdi
	testq	%rax, %rax
	je	.LBB53_43
	callq	*24(%rax)
	cmpl	$0, 12(%rsp)
	jle	.LBB53_45
	jmp	.LBB53_49
.LBB53_43:
	callq	free@PLT
	cmpl	$0, 12(%rsp)
	jg	.LBB53_49
.LBB53_45:
	movslq	16(%rsp), %rax
	cmpl	%ebx, %eax
	jg	.LBB53_49
	movq	%rax, 16(%r15)
.LBB53_47:
	movq	%r15, %rax
	addq	$24, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB53_3:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line
.LBB53_50:
	leaq	.L.str.14(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line
.LBB53_49:
	leaq	.L.str.18(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line
.LBB53_48:
	callq	gi_overflow

	.section	.text.058,"ax"
	.globl	gi_text_nfd
	.p2align	4
gi_text_nfd:
	movl	$1, %esi
	jmp	gi_normalize

	.section	.text.059,"ax"
	.globl	gi_text_nfkc
	.p2align	4
gi_text_nfkc:
	movl	$2, %esi
	jmp	gi_normalize

	.section	.text.060,"ax"
	.globl	gi_text_nfkd
	.p2align	4
gi_text_nfkd:
	movl	$3, %esi
	jmp	gi_normalize

	.section	.text.061,"ax"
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
	je	.LBB57_6
	leaq	(%rdx,%rdi), %r9
	incq	%r9
	xorl	%edi, %edi
	movabsq	$-3689348814741910323, %r10
	.p2align	4
.LBB57_2:
	movzbl	%al, %eax
	addl	$-48, %eax
	cmpl	$9, %eax
	ja	.LBB57_6
	movl	%eax, %r11d
	movq	%r8, %rax
	subq	%r11, %rax
	mulq	%r10
	shrq	$3, %rdx
	cmpq	%rdx, %rdi
	ja	.LBB57_6
	leaq	(%rdi,%rdi,4), %rax
	leaq	(%r11,%rax,2), %rdi
	movzbl	(%r9), %eax
	incq	%r9
	testb	%al, %al
	jne	.LBB57_2
	movq	%rdi, %rax
	negq	%rax
	cmpb	$45, %sil
	cmovneq	%rdi, %rax
	testq	%rdi, %rdi
	cmovsq	%rcx, %rax
	popq	%rcx
	retq
.LBB57_6:
	leaq	.L.str.4(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line

	.section	.text.062,"ax"
	.globl	gi_arg_bool
	.p2align	4
gi_arg_bool:
	pushq	%rbx
	movq	%rdi, %rbx
	leaq	.L.str.5(%rip), %rsi
	callq	strcmp@PLT
	testl	%eax, %eax
	je	.LBB58_1
	leaq	.L.str.6(%rip), %rsi
	movq	%rbx, %rdi
	callq	strcmp@PLT
	testl	%eax, %eax
	jne	.LBB58_5
	xorl	%eax, %eax
	popq	%rbx
	retq
.LBB58_1:
	movl	$1, %eax
	popq	%rbx
	retq
.LBB58_5:
	leaq	.L.str.7(%rip), %rdi
	movl	$14, %esi
	callq	gi_fault_line

	.section	.text.063,"ax"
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
.LBB59_1:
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
	ja	.LBB59_1
	testq	%rcx, %rcx
	js	.LBB59_4
	incq	%rdi
	jmp	.LBB59_5
.LBB59_4:
	movb	$45, (%rdi)
.LBB59_5:
	subq	%rdi, %rsi
	callq	gi_write_line
	xorl	%eax, %eax
	addq	$24, %rsp
	retq

	.section	.text.064,"ax"
	.p2align	4
gi_write_line:
	pushq	%r14
	pushq	%rbx
	pushq	%rax
	testq	%rsi, %rsi
	je	.LBB60_8
	movq	%rsi, %rbx
	movq	%rdi, %r14
	jmp	.LBB60_2
	.p2align	4
.LBB60_3:
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	jne	.LBB60_4
	testq	%rbx, %rbx
	je	.LBB60_8
.LBB60_2:
	movl	$1, %edi
	movq	%r14, %rsi
	movq	%rbx, %rdx
	callq	write@PLT
	testq	%rax, %rax
	js	.LBB60_3
	je	.LBB60_4
	addq	%rax, %r14
	subq	%rax, %rbx
	testq	%rbx, %rbx
	jne	.LBB60_2
.LBB60_8:
	movl	$1, %ebx
	leaq	.L.str.8(%rip), %r14
	jmp	.LBB60_9
	.p2align	4
.LBB60_10:
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	jne	.LBB60_4
	testq	%rbx, %rbx
	je	.LBB60_14
.LBB60_9:
	movl	$1, %edi
	movq	%r14, %rsi
	movq	%rbx, %rdx
	callq	write@PLT
	testq	%rax, %rax
	js	.LBB60_10
	je	.LBB60_4
	addq	%rax, %r14
	subq	%rax, %rbx
	testq	%rbx, %rbx
	jne	.LBB60_9
.LBB60_14:
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	retq
.LBB60_4:
	leaq	.L.str.32(%rip), %rdi
	movl	$11, %esi
	callq	gi_fault_line

	.section	.text.065,"ax"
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

	.section	.text.066,"ax"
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

	.section	.text.067,"ax"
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
	je	.LBB63_9
	movq	%rdx, %r14
	movq	%rsi, %r15
	movl	%edi, %ebp
	jmp	.LBB63_4
	.p2align	4
.LBB63_2:
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	jne	.LBB63_8
	testq	%r14, %r14
	je	.LBB63_9
.LBB63_4:
	movl	%ebp, %edi
	movq	%r15, %rsi
	movq	%r14, %rdx
	callq	write@PLT
	testq	%rax, %rax
	js	.LBB63_2
	je	.LBB63_8
	addq	%rax, %r15
	subq	%rax, %r14
	testq	%r14, %r14
	jne	.LBB63_4
	jmp	.LBB63_9
.LBB63_8:
	xorl	%ebx, %ebx
.LBB63_9:
	movq	%rbx, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	popq	%r15
	popq	%rbp
	retq

	.section	.text.068,"ax"
	.globl	gi_fail
	.p2align	4
gi_fail:
	pushq	%rax
	movq	%rdi, %rsi
	movq	gi_error_handler(%rip), %rax
	testq	%rax, %rax
	jne	.LBB64_1
	movq	16(%rsi), %rdx
	addq	$32, %rsi
	movl	$2, %edi
	callq	gi_write
	leaq	.L.str.8(%rip), %rdi
	movl	$1, %esi
	callq	gi_fault_line
.LBB64_1:
	movq	$0, gi_error_handler(%rip)
	movq	%rsi, %rdi
	callq	*%rax
	movl	%eax, %edi
	callq	exit@PLT

	.section	.text.069,"ax"
	.globl	gi_arity
	.p2align	4
gi_arity:
	pushq	%rax
	leaq	.L.str.9(%rip), %rdi
	movl	$33, %esi
	callq	gi_fault_line

	.section	.text.070,"ax"
	.globl	gi_bounds
	.p2align	4
gi_bounds:
	pushq	%rax
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

	.section	.text.071,"ax"
	.globl	gi_stack
	.p2align	4
gi_stack:
	pushq	%rax
	leaq	.L.str.10(%rip), %rdi
	movl	$11, %esi
	callq	gi_fault_line

	.section	.text.072,"ax"
	.globl	gi_enter
	.p2align	4
gi_enter:
	subq	$40, %rsp
	movq	gi_floor(%rip), %rax
	testq	%rax, %rax
	je	.LBB68_2
	leaq	15(%rsp), %rdx
	jmp	.LBB68_6
.LBB68_2:
	leaq	16(%rsp), %rsi
	movl	$3, %edi
	callq	getrlimit@PLT
	movl	$6291456, %ecx
	testl	%eax, %eax
	jne	.LBB68_5
	movq	16(%rsp), %rax
	cmpq	$6356991, %rax
	ja	.LBB68_5
	xorl	%ecx, %ecx
	subq	$65536, %rax
	cmovaeq	%rax, %rcx
.LBB68_5:
	leaq	15(%rsp), %rdx
	movq	%rdx, %rax
	subq	%rcx, %rax
	movq	%rax, gi_floor(%rip)
.LBB68_6:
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

	.section	.text.073,"ax"
	.globl	gi_leave
	.p2align	4
gi_leave:
	decl	gi_depth(%rip)
	retq

	.section	.text.074,"ax"
	.globl	gi_read_stdin
	.p2align	4
gi_read_stdin:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	testq	%rsi, %rsi
	je	.LBB70_1
	movq	%rsi, %rbx
	movq	%rdi, %r14
	.p2align	4
.LBB70_3:
	xorl	%edi, %edi
	movq	%r14, %rsi
	movq	%rbx, %rdx
	callq	read@PLT
	movq	%rax, %r15
	testq	%rax, %rax
	jns	.LBB70_5
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB70_3
	jmp	.LBB70_5
.LBB70_1:
	xorl	%r15d, %r15d
.LBB70_5:
	movq	%r15, %rax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq

	.section	.text.075,"ax"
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
	je	.LBB71_1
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
.LBB71_1:
	leaq	gi_sequence.empty(%rip), %rbx
	xorl	%r13d, %r13d
	leaq	7(%rsp), %r14
	.p2align	4
.LBB71_2:
	movq	24(%rbx), %r15
	cmpq	%r15, %r13
	jne	.LBB71_3
	.p2align	4
.LBB71_4:
	movl	$1, %edx
	xorl	%edi, %edi
	movq	%r14, %rsi
	callq	read@PLT
	testq	%rax, %rax
	jns	.LBB71_7
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB71_4
	jmp	.LBB71_6
	.p2align	4
.LBB71_3:
	leaq	32(%rbx), %rbp
	subq	%r13, %r15
	jne	.LBB71_16
	jmp	.LBB71_22
	.p2align	4
.LBB71_7:
	je	.LBB71_21
	testq	%r13, %r13
	je	.LBB71_9
	movq	%r13, %rsi
	incq	%rsi
	jo	.LBB71_40
	js	.LBB71_41
	cmpq	24(%rbx), %rsi
	jle	.LBB71_14
.LBB71_13:
	movq	%rbx, %rdi
	callq	gi_unique
	movq	%rax, %rbx
.LBB71_14:
	movzbl	7(%rsp), %eax
	leaq	32(%rbx), %rbp
	movb	%al, 32(%rbx,%r13)
	incq	%r13
	movq	%r13, 16(%rbx)
	movq	24(%rbx), %r15
	subq	%r13, %r15
	je	.LBB71_22
.LBB71_16:
	movq	%rbp, %r12
	addq	%r13, %r12
	.p2align	4
.LBB71_17:
	xorl	%edi, %edi
	movq	%r12, %rsi
	movq	%r15, %rdx
	callq	read@PLT
	testq	%rax, %rax
	jns	.LBB71_19
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB71_17
	jmp	.LBB71_6
	.p2align	4
.LBB71_19:
	je	.LBB71_22
	addq	%rax, %r13
	movq	%r13, 16(%rbx)
	jmp	.LBB71_2
.LBB71_9:
	movl	$16384, %esi
	cmpq	24(%rbx), %rsi
	jg	.LBB71_13
	jmp	.LBB71_14
.LBB71_21:
	leaq	32(%rbx), %rbp
.LBB71_22:
	testq	%r13, %r13
	je	.LBB71_26
	xorl	%eax, %eax
	movl	$2, %edx
	jmp	.LBB71_24
	.p2align	4
.LBB71_25:
	addq	%rcx, %rax
	cmpq	%r13, %rax
	jae	.LBB71_26
.LBB71_24:
	movzbl	(%rbp,%rax), %esi
	movl	$1, %ecx
	testb	%sil, %sil
	jns	.LBB71_25
	cmpb	$-16, %sil
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %sil
	cmovbl	%edx, %ecx
	leal	11(%rsi), %edi
	cmpb	$-51, %dil
	jb	.LBB71_38
	movq	%r13, %rdi
	subq	%rax, %rdi
	cmpq	%rcx, %rdi
	jb	.LBB71_38
	movl	$127, %r9d
	shrl	%cl, %r9d
	leaq	(%rax,%rbp), %r10
	andl	%esi, %r9d
	movl	$1, %r11d
	.p2align	4
.LBB71_30:
	movl	%r9d, %edi
	movzbl	(%r10,%r11), %r9d
	cmpb	$-65, %r9b
	jg	.LBB71_38
	movl	%edi, %r8d
	shll	$6, %r8d
	andl	$63, %r9d
	orl	%r8d, %r9d
	incq	%r11
	cmpq	%r11, %rcx
	jne	.LBB71_30
	andb	$-16, %sil
	cmpb	$-32, %sil
	jne	.LBB71_34
	cmpl	$2048, %r8d
	jb	.LBB71_38
.LBB71_34:
	cmpl	$4, %ecx
	jne	.LBB71_36
	cmpl	$65536, %r8d
	jb	.LBB71_38
.LBB71_36:
	cmpl	$1114111, %r8d
	ja	.LBB71_38
	andl	$67108832, %edi
	cmpl	$864, %edi
	jne	.LBB71_25
.LBB71_38:
	leaq	.L.str.15(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line
.LBB71_26:
	movq	%rbx, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB71_6:
	leaq	.L.str.12(%rip), %rdi
	movl	$10, %esi
	callq	gi_fault_line
.LBB71_41:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line
.LBB71_40:
	callq	gi_overflow

	.section	.text.076,"ax"
	.p2align	4
gi_entry:
	movl	%edi, gi_argc(%rip)
	movq	%rsi, gi_argv(%rip)
	jmp	main@PLT

	.section	.text.077,"ax"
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

	.section	.text.078,"ax"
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
.LBB74_1:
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
	jb	.LBB74_3
	decl	%ebp
	testq	%rax, %rax
	je	.LBB74_1
.LBB74_3:
	testq	%rax, %rax
	je	.LBB74_7
	leaq	.L.str.20(%rip), %rsi
	movq	%rax, %r14
	movq	%rax, %rdi
	callq	dlsym@PLT
	testq	%rax, %rax
	je	.LBB74_6
	movb	$0, 12(%rsp)
.LBB74_6:
	leaq	.L.str.20(%rip), %rsi
	leaq	12(%rsp), %rbx
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_open(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.21(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_close(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.22(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_lower(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.23(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_upper(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.24(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_fold(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.25(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_forms(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.26(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_forms+8(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.27(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_forms+16(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.28(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_forms+24(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.29(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_transform(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.30(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_from_utf8(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.31(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_to_utf8(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	addq	$32, %rsp
	popq	%rbx
	popq	%r14
	popq	%rbp
	retq
.LBB74_7:
	leaq	.L.str.19(%rip), %rdi
	movl	$57, %esi
	callq	gi_fault_line

	.section	.text.079,"ax"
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
	jbe	.LBB75_3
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
	je	.LBB75_3
	addq	$64, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB75_3:
	leaq	.L.str.18(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line

	.section	.rodata.080,"a"
.L.str:
	.asciz	"Overflow\n"

	.section	.rodata.081,"a"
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

	.section	.bss.082,"aw",@nobits
	.globl	gi_allocator
	.p2align	3
gi_allocator:
	.quad	0

	.section	.rodata.083,"a"
.L.str.1:
	.asciz	"Expected aggregate\n"
.L.str.2:
	.asciz	"Expected Text\n"
.L.str.3:
	.asciz	"Bounds\n"

	.section	.rodata.084,"a"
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

	.section	.rodata.085,"a"
.L.str.4:
	.asciz	"Expected Int\n"
.L.str.5:
	.asciz	"true"
.L.str.6:
	.asciz	"false"
.L.str.7:
	.asciz	"Expected Bool\n"

	.section	.bss.086,"aw",@nobits
	.globl	gi_error_handler
	.p2align	3
gi_error_handler:
	.quad	0

	.section	.rodata.087,"a"
.L.str.8:
	.asciz	"\n"
.L.str.9:
	.asciz	"Arity: wrong number of arguments\n"
.L.str.10:
	.asciz	"StackLimit\n"

	.section	.bss.088,"aw",@nobits
	.p2align	3
gi_floor:
	.quad	0

	.section	.bss.089,"aw",@nobits
	.p2align	2
gi_depth:
	.long	0

	.section	.rodata.090,"a"
.L.str.11:
	.asciz	"-"
.L.str.12:
	.asciz	"ReadError\n"

	.section	.bss.091,"aw",@nobits
	.globl	gi_argc
	.p2align	2
gi_argc:
	.long	0

	.section	.bss.092,"aw",@nobits
	.globl	gi_argv
	.p2align	3
gi_argv:
	.quad	0

	.section	.rodata.093,"a"
.L.str.13:
	.asciz	"DivideByZero\n"
.L.str.14:
	.asciz	"OutOfMemory\n"
.L.str.15:
	.asciz	"InvalidUtf8\n"
.L.str.16:
	.asciz	"Utf8Boundary\n"

	.section	.bss.094,"aw",@nobits
	.p2align	3
gi_map_open:
	.quad	0

	.section	.rodata.095,"a"
.L.str.17:
	.zero	1
.L.str.18:
	.asciz	"UnicodeError\n"

	.section	.bss.096,"aw",@nobits
	.p2align	3
gi_map_fold:
	.quad	0

	.section	.bss.097,"aw",@nobits
	.p2align	3
gi_map_upper:
	.quad	0

	.section	.bss.098,"aw",@nobits
	.p2align	3
gi_map_lower:
	.quad	0

	.section	.bss.099,"aw",@nobits
	.p2align	3
gi_map_close:
	.quad	0

	.section	.bss.100,"aw",@nobits
	.p2align	2
gi_linux_icu.once:
	.long	0

	.section	.rodata.101,"a"
.L__const.gi_resolve_icu.path:
	.asciz	"libicuuc.so.00"
.L.str.19:
	.asciz	"UnicodeError  Install the system ICU runtime (libicuuc).\n"
.L.str.20:
	.asciz	"ucasemap_open"
.L.str.21:
	.asciz	"ucasemap_close"
.L.str.22:
	.asciz	"ucasemap_utf8ToLower"
.L.str.23:
	.asciz	"ucasemap_utf8ToUpper"
.L.str.24:
	.asciz	"ucasemap_utf8FoldCase"
.L.str.25:
	.asciz	"unorm2_getNFCInstance"

	.section	.bss.102,"aw",@nobits
	.p2align	4
gi_forms:
	.zero	32

	.section	.rodata.103,"a"
.L.str.26:
	.asciz	"unorm2_getNFDInstance"
.L.str.27:
	.asciz	"unorm2_getNFKCInstance"
.L.str.28:
	.asciz	"unorm2_getNFKDInstance"
.L.str.29:
	.asciz	"unorm2_normalize"

	.section	.bss.104,"aw",@nobits
	.p2align	3
gi_transform:
	.quad	0

	.section	.rodata.105,"a"
.L.str.30:
	.asciz	"u_strFromUTF8"

	.section	.bss.106,"aw",@nobits
	.p2align	3
gi_from_utf8:
	.quad	0

	.section	.rodata.107,"a"
.L.str.31:
	.asciz	"u_strToUTF8"

	.section	.bss.108,"aw",@nobits
	.p2align	3
gi_to_utf8:
	.quad	0

	.section	.rodata.109,"a"
.L.str.32:
	.asciz	"WriteError\n"
