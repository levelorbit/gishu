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
	leaq	.L.str.12(%rip), %rdi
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
	xorl	%ecx, %ecx
	cmpq	$1, %rdi
	sete	%cl
	addq	$3, %rcx
	testq	%rdi, %rdi
	cmoveq	%rdi, %rcx
	movabsq	$9223372036854775775, %rax
	shrq	%cl, %rax
	cmpq	%rax, %rdx
	ja	.LBB9_6
	movq	%rdx, %rbx
	movq	%rsi, %r14
	movq	%rdi, %r15
	movq	%rdx, %rdi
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
	leaq	.L.str.13(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line
.LBB9_6:
	callq	gi_overflow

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
	je	.LBB12_27
	pushq	%rbx
	movq	(%rdi), %rax
	cmpq	$-1, %rax
	je	.LBB12_26
	decq	%rax
	movq	%rax, (%rdi)
	je	.LBB12_3
.LBB12_26:
	popq	%rbx
.LBB12_27:
	xorl	%eax, %eax
	retq
	.p2align	4
.LBB12_24:
	callq	free@PLT
.LBB12_25:
	movq	%rbx, %rdi
	testq	%rbx, %rbx
	je	.LBB12_26
.LBB12_3:
	movq	(%rdi), %rbx
	movq	8(%rdi), %rax
	testq	%rax, %rax
	js	.LBB12_4
	movq	%rax, %rcx
	orq	$2, %rcx
	cmpq	$3, %rcx
	jne	.LBB12_22
	movq	16(%rdi), %rcx
	testq	%rcx, %rcx
	jle	.LBB12_22
	leaq	32(%rdi), %rdx
	movq	%rdx, %rsi
	xorl	%r8d, %r8d
	jmp	.LBB12_14
	.p2align	4
.LBB12_21:
	incq	%r8
	addq	$16, %rsi
	decq	%rcx
	je	.LBB12_22
.LBB12_14:
	cmpq	$3, %rax
	jne	.LBB12_16
	leaq	(%rdx,%r8,8), %r9
	jmp	.LBB12_17
	.p2align	4
.LBB12_16:
	cmpq	$0, 8(%rsi)
	movq	%rsi, %r9
	je	.LBB12_21
.LBB12_17:
	movq	(%r9), %r9
	testq	%r9, %r9
	je	.LBB12_21
	movq	(%r9), %r10
	cmpq	$-1, %r10
	je	.LBB12_21
	decq	%r10
	movq	%r10, (%r9)
	jne	.LBB12_21
	movq	%rbx, (%r9)
	movq	%r9, %rbx
	jmp	.LBB12_21
	.p2align	4
.LBB12_4:
	cmpq	$-1, %rax
	je	.LBB12_22
	notq	%rax
	jmp	.LBB12_6
	.p2align	4
.LBB12_10:
	leaq	-1(%rax), %rcx
	andq	%rcx, %rax
	je	.LBB12_22
.LBB12_6:
	rep	bsfq %rax, %rcx
	movq	32(%rdi,%rcx,8), %rcx
	testq	%rcx, %rcx
	je	.LBB12_10
	movq	(%rcx), %rdx
	cmpq	$-1, %rdx
	je	.LBB12_10
	decq	%rdx
	movq	%rdx, (%rcx)
	jne	.LBB12_10
	movq	%rbx, (%rcx)
	movq	%rcx, %rbx
	jmp	.LBB12_10
	.p2align	4
.LBB12_22:
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB12_24
	callq	*24(%rax)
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
	jne	.LBB18_3
	cmpq	24(%rbx), %r12
	jle	.LBB18_2
.LBB18_3:
	cmpq	%r15, %rsi
	setle	%cl
	movabsq	$4611686018427387903, %rdx
	cmpq	%rdx, %r15
	setg	%dl
	orb	%cl, %dl
	jne	.LBB18_5
	cmpq	$5, %r15
	movl	$4, %ecx
	cmovgeq	%r15, %rcx
	addq	%rcx, %rcx
	cmpq	%r12, %rcx
	cmovgq	%rcx, %r12
.LBB18_5:
	cmpq	$1, %rax
	jne	.LBB18_13
	cmpq	$0, 24(%rbx)
	js	.LBB18_13
	movq	8(%rbx), %rax
	xorl	%ecx, %ecx
	cmpq	$1, %rax
	sete	%cl
	addq	$3, %rcx
	testq	%rax, %rax
	cmoveq	%rax, %rcx
	movabsq	$9223372036854775775, %rax
	shrq	%cl, %rax
	cmpq	%rax, %r12
	ja	.LBB18_35
	movq	%r12, %rsi
	shlq	%cl, %rsi
	addq	$32, %rsi
	movq	gi_allocator(%rip), %rax
	movq	%rbx, %rdi
	testq	%rax, %rax
	je	.LBB18_10
	callq	*16(%rax)
	jmp	.LBB18_11
.LBB18_13:
	movq	8(%rbx), %rdi
	movq	%r15, %rsi
	movq	%r12, %rdx
	callq	gi_alloc
	movq	%rax, %r14
	testq	%r15, %r15
	je	.LBB18_15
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
.LBB18_15:
	movq	8(%rbx), %rax
	movq	%rax, %rcx
	orq	$2, %rcx
	cmpq	$3, %rcx
	jne	.LBB18_26
	testq	%r15, %r15
	jle	.LBB18_33
	movq	8(%r14), %rax
	movq	%r14, %rcx
	addq	$32, %rcx
	xorl	%edx, %edx
	movq	%rcx, %rsi
	jmp	.LBB18_18
	.p2align	4
.LBB18_25:
	incq	%rdx
	addq	$16, %rsi
	decq	%r15
	je	.LBB18_33
.LBB18_18:
	cmpq	$3, %rax
	jne	.LBB18_20
	leaq	(%rcx,%rdx,8), %rdi
	jmp	.LBB18_21
	.p2align	4
.LBB18_20:
	cmpq	$0, 8(%rsi)
	movq	%rsi, %rdi
	je	.LBB18_25
.LBB18_21:
	movq	(%rdi), %rdi
	testq	%rdi, %rdi
	je	.LBB18_25
	movq	(%rdi), %r8
	cmpq	$-1, %r8
	je	.LBB18_25
	incq	%r8
	jo	.LBB18_35
	movq	%r8, (%rdi)
	jmp	.LBB18_25
.LBB18_2:
	movq	%rbx, %r14
	jmp	.LBB18_34
.LBB18_26:
	cmpq	$-2, %rax
	jle	.LBB18_27
.LBB18_33:
	movq	%rbx, %rdi
	callq	gi_drop
	jmp	.LBB18_34
.LBB18_10:
	callq	realloc@PLT
.LBB18_11:
	movq	%rax, %r14
	testq	%rax, %rax
	je	.LBB18_36
	movq	%r12, 24(%r14)
.LBB18_34:
	movq	%r14, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB18_27:
	notq	%rax
	jmp	.LBB18_28
	.p2align	4
.LBB18_31:
	movq	%rdx, (%rcx)
.LBB18_32:
	leaq	-1(%rax), %rcx
	andq	%rcx, %rax
	je	.LBB18_33
.LBB18_28:
	rep	bsfq %rax, %rcx
	movq	32(%r14,%rcx,8), %rcx
	testq	%rcx, %rcx
	je	.LBB18_32
	movq	(%rcx), %rdx
	cmpq	$-1, %rdx
	je	.LBB18_32
	incq	%rdx
	jno	.LBB18_31
.LBB18_35:
	callq	gi_overflow
.LBB18_36:
	leaq	.L.str.13(%rip), %rdi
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
	callq	gi_overflow
.LBB25_43:
	leaq	.L.str.13(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line

	.section	.text.026,"ax"
	.globl	gi_valid_utf8
	.p2align	4
gi_valid_utf8:
	testq	%rsi, %rsi
	je	.LBB26_1
	pushq	%rbx
	movl	$2, %edx
.LBB26_4:
	movzbl	(%rdi), %r8d
	testb	%r8b, %r8b
	js	.LBB26_9
	incq	%rdi
	decq	%rsi
	testq	%rsi, %rsi
	jne	.LBB26_4
	jmp	.LBB26_7
	.p2align	4
.LBB26_9:
	cmpb	$-16, %r8b
	movl	$4, %ecx
	sbbl	$0, %ecx
	cmpb	$-32, %r8b
	cmovbl	%edx, %ecx
	leal	11(%r8), %r9d
	xorl	%eax, %eax
	cmpb	$-51, %r9b
	jb	.LBB26_8
	subq	%rcx, %rsi
	jb	.LBB26_8
	movl	$127, %r11d
	shrl	%cl, %r11d
	andl	%r8d, %r11d
	movl	$1, %ebx
	.p2align	4
.LBB26_12:
	movl	%r11d, %r9d
	movzbl	(%rdi,%rbx), %r11d
	cmpb	$-65, %r11b
	jg	.LBB26_8
	movl	%r9d, %r10d
	shll	$6, %r10d
	andl	$63, %r11d
	orl	%r10d, %r11d
	incq	%rbx
	cmpq	%rbx, %rcx
	jne	.LBB26_12
	andb	$-16, %r8b
	cmpb	$-32, %r8b
	jne	.LBB26_16
	cmpl	$2048, %r10d
	jb	.LBB26_8
.LBB26_16:
	cmpl	$4, %ecx
	jne	.LBB26_18
	cmpl	$65536, %r10d
	jb	.LBB26_8
.LBB26_18:
	cmpl	$1114111, %r10d
	ja	.LBB26_8
	andl	$67108832, %r9d
	cmpl	$864, %r9d
	je	.LBB26_8
	addq	%rcx, %rdi
	testq	%rsi, %rsi
	jne	.LBB26_4
.LBB26_7:
	movl	$1, %eax
.LBB26_8:
	popq	%rbx
	retq
.LBB26_1:
	movl	$1, %eax
	retq

	.section	.text.027,"ax"
	.globl	gi_string
	.p2align	4
gi_string:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	movq	%rsi, %rbx
	movq	%rdi, %r14
	callq	gi_valid_utf8
	testl	%eax, %eax
	je	.LBB27_6
	testq	%rbx, %rbx
	js	.LBB27_7
	je	.LBB27_3
	xorl	%edi, %edi
	movq	%rbx, %rsi
	movq	%rbx, %rdx
	callq	gi_alloc
	movq	%rax, %r15
	leaq	32(%rax), %rdi
	movq	%r14, %rsi
	movq	%rbx, %rdx
	callq	memcpy@PLT
	jmp	.LBB27_5
.LBB27_3:
	leaq	gi_sequence.empty(%rip), %r15
.LBB27_5:
	movq	%r15, %rax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB27_6:
	leaq	.L.str.14(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line
.LBB27_7:
	callq	gi_overflow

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
	js	.LBB30_12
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
	leaq	.L.str.15(%rip), %rdi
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
	callq	gi_overflow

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
	leaq	.L.str.14(%rip), %rdi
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
	movq	%rsi, %r8
	subq	%rdx, %r8
	jb	.LBB41_12
	jle	.LBB41_3
	cmpb	$-65, 32(%rdi,%rdx)
	jle	.LBB41_13
.LBB41_3:
	movq	16(%rax), %rcx
	cmpq	$1, %rcx
	sete	%r9b
	cmpq	$16, %r8
	setge	%r8b
	andb	%r9b, %r8b
	addq	$32, %rax
	cmpb	$1, %r8b
	jne	.LBB41_10
	movzbl	(%rax), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm0
	movdqu	32(%rdi,%rdx), %xmm1
	pcmpeqb	%xmm0, %xmm1
	pmovmskb	%xmm1, %eax
	testl	%eax, %eax
	jne	.LBB41_9
	addq	$-16, %rsi
	.p2align	4
.LBB41_6:
	cmpq	%rsi, %rdx
	je	.LBB41_7
	addq	$16, %rdx
	cmpq	%rsi, %rdx
	cmovaeq	%rsi, %rdx
	movdqu	32(%rdi,%rdx), %xmm1
	pcmpeqb	%xmm0, %xmm1
	pmovmskb	%xmm1, %eax
	testl	%eax, %eax
	je	.LBB41_6
.LBB41_9:
	rep	bsfl %eax, %eax
	addq	%rdx, %rax
	popq	%rbx
	retq
.LBB41_10:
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
.LBB41_7:
	movq	$-1, %rax
	popq	%rbx
	retq
.LBB41_12:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line
.LBB41_13:
	leaq	.L.str.15(%rip), %rdi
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
	movq	%rdx, %r14
	movq	16(%rdi), %rdx
	subq	%rsi, %rdx
	subq	%rcx, %rdx
	jae	.LBB42_3
.LBB42_26:
	movq	$-1, %r13
	jmp	.LBB42_27
.LBB42_1:
	xorl	%r13d, %r13d
.LBB42_27:
	movq	%r13, %rax
	addq	$72, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB42_3:
	leaq	(%rdi,%rsi), %rbp
	addq	$32, %rbp
	cmpq	$33, %rbx
	jb	.LBB42_20
	cmpq	$65, %rdx
	jb	.LBB42_20
	movq	%rdx, 16(%rsp)
	movq	%r14, %rdi
	movq	%rbx, %rsi
	xorl	%edx, %edx
	callq	gi_suffix
	movq	%rax, %r13
	movq	%rdx, 8(%rsp)
	movq	%r14, %rdi
	movq	%rbx, %rsi
	movl	$1, %edx
	callq	gi_suffix
	movq	%rax, %r15
	movq	%rdx, %r12
	cmpq	%rax, %r13
	cmovaeq	8(%rsp), %r12
	cmovaq	%r13, %r15
	movq	%rbx, %rax
	subq	%r12, %rax
	cmpq	%rax, %r15
	ja	.LBB42_7
	leaq	(%r14,%r12), %rsi
	movq	%r14, %rdi
	movq	%r15, %rdx
	movq	%rax, %r13
	callq	memcmp@PLT
	movq	%r13, %r10
	testl	%eax, %eax
	je	.LBB42_8
.LBB42_7:
	movq	%rbx, %rax
	subq	%r15, %rax
	leaq	1(%rax), %r12
	cmpq	%rax, %r15
	cmovaq	%r15, %r12
	xorl	%r10d, %r10d
.LBB42_8:
	leaq	-1(%rbp), %rax
	movl	$1, %ecx
	subq	%r15, %rcx
	xorl	%edx, %edx
	xorl	%r13d, %r13d
	movq	16(%rsp), %r9
.LBB42_9:
	cmpq	%rdx, %r15
	movq	%rdx, %rsi
	cmovaq	%r15, %rsi
	cmpq	%rbx, %rsi
	jae	.LBB42_13
	movq	%rbp, %rdi
	addq	%r13, %rdi
	.p2align	4
.LBB42_11:
	movzbl	(%rdi,%rsi), %r8d
	cmpb	(%r14,%rsi), %r8b
	jne	.LBB42_15
	incq	%rsi
	cmpq	%rsi, %rbx
	jne	.LBB42_11
.LBB42_13:
	cmpq	%rdx, %r15
	jbe	.LBB42_27
	leaq	(%rax,%r13), %rsi
	movq	%r15, %rdi
	.p2align	4
.LBB42_17:
	movzbl	(%rsi,%rdi), %r8d
	cmpb	-1(%r14,%rdi), %r8b
	jne	.LBB42_18
	decq	%rdi
	cmpq	%rdx, %rdi
	ja	.LBB42_17
	jmp	.LBB42_27
.LBB42_18:
	movq	%r12, %rsi
	movq	%r10, %rdx
	jmp	.LBB42_19
.LBB42_15:
	addq	%rcx, %rsi
	xorl	%edx, %edx
.LBB42_19:
	addq	%rsi, %r13
	cmpq	%r9, %r13
	jbe	.LBB42_9
	jmp	.LBB42_26
.LBB42_20:
	movzbl	(%r14), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm1
	movzbl	-1(%r14,%rbx), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm2
	xorl	%r12d, %r12d
	movl	$15, %ecx
	subq	%rdx, %rcx
	cmovbq	%r12, %rcx
	movq	%rbp, %rax
	subq	%rcx, %rax
	movdqu	(%rax), %xmm0
	movdqa	%xmm1, 48(%rsp)
	pcmpeqb	%xmm1, %xmm0
	movdqu	-1(%rax,%rbx), %xmm1
	movdqa	%xmm2, 32(%rsp)
	pcmpeqb	%xmm2, %xmm1
	pand	%xmm0, %xmm1
	movq	%rbp, %rax
	pmovmskb	%xmm1, %ebp
	shrl	%cl, %ebp
	addq	%rdx, %rcx
	addq	$-15, %rcx
	movq	%rcx, 8(%rsp)
	movq	%rax, 24(%rsp)
	incq	%rax
	movq	%rax, 16(%rsp)
	incq	%r14
	leaq	-2(%rbx), %r15
	testl	%ebp, %ebp
	je	.LBB42_25
	.p2align	4
.LBB42_22:
	rep	bsfl %ebp, %r13d
	addq	%r12, %r13
	cmpq	$3, %rbx
	jb	.LBB42_27
	movq	16(%rsp), %rax
	leaq	(%rax,%r13), %rdi
	movq	%r14, %rsi
	movq	%r15, %rdx
	callq	memcmp@PLT
	testl	%eax, %eax
	je	.LBB42_27
	leal	-1(%rbp), %eax
	andl	%ebp, %eax
	movl	%eax, %ebp
	jne	.LBB42_22
.LBB42_25:
	movq	8(%rsp), %rax
	cmpq	%rax, %r12
	je	.LBB42_26
	addq	$16, %r12
	cmpq	%rax, %r12
	cmovaeq	%rax, %r12
	movq	24(%rsp), %rcx
	leaq	(%rcx,%r12), %rax
	movdqu	(%rcx,%r12), %xmm0
	pcmpeqb	48(%rsp), %xmm0
	movdqu	-1(%rbx,%rax), %xmm1
	pcmpeqb	32(%rsp), %xmm1
	pand	%xmm0, %xmm1
	pmovmskb	%xmm1, %ebp
	testl	%ebp, %ebp
	jne	.LBB42_22
	jmp	.LBB42_25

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
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$88, %rsp
	movq	%rdx, %r12
	movq	%rsi, %rdx
	testq	%r12, %r12
	movq	%rdi, %rax
	cmovneq	%r12, %rax
	movq	16(%rax), %r13
	movq	16(%rsi), %rcx
	movq	%r12, %rax
	orq	%rcx, %rax
	je	.LBB47_4
	movq	%rdi, %rsi
	addq	$32, %rdx
	testq	%rcx, %rcx
	je	.LBB47_5
	movzbl	(%rdx), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm4
	movzbl	-1(%rdx,%rcx), %eax
	movd	%eax, %xmm0
	punpcklbw	%xmm0, %xmm0
	pshuflw	$0, %xmm0, %xmm0
	pshufd	$68, %xmm0, %xmm5
	testq	%r12, %r12
	jne	.LBB47_3
	jmp	.LBB47_6
.LBB47_4:
	movq	%r13, %r14
	jmp	.LBB47_9
.LBB47_5:
	pxor	%xmm5, %xmm5
	pxor	%xmm4, %xmm4
	testq	%r12, %r12
	jne	.LBB47_3
.LBB47_6:
	cmpq	$3, 8(%rsi)
	jne	.LBB47_3
	leaq	32(%rsi), %r9
	testq	%r13, %r13
	jg	.LBB47_11
.LBB47_8:
	xorl	%r14d, %r14d
.LBB47_9:
	movq	%r14, %rax
	addq	$88, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB47_3:
	xorl	%r9d, %r9d
	testq	%r13, %r13
	jle	.LBB47_8
.LBB47_11:
	leaq	32(%r12), %rax
	movq	%rax, 8(%rsp)
	leaq	32(%rsi), %rax
	movq	%rax, (%rsp)
	leaq	-1(%rcx), %rax
	movq	%rax, 32(%rsp)
	leaq	-2(%rcx), %r15
	xorl	%ebp, %ebp
	xorl	%r14d, %r14d
	movdqa	%xmm4, 64(%rsp)
	movdqa	%xmm5, 48(%rsp)
	movq	%rsi, 24(%rsp)
	movq	%r15, 16(%rsp)
	jmp	.LBB47_15
	.p2align	4
.LBB47_12:
	xorl	%esi, %esi
	movq	%r14, 40(%rsp)
	movq	%r9, %r14
	movq	%rcx, %r15
	movq	%rdx, %rbx
	callq	gi_find_text
	movq	%rbx, %rdx
	movq	%r15, %rcx
	movq	16(%rsp), %r15
	movq	%r14, %r9
	movq	40(%rsp), %r14
	movdqa	48(%rsp), %xmm5
	movdqa	64(%rsp), %xmm4
	movq	24(%rsp), %rsi
	testq	%rax, %rax
	js	.LBB47_14
.LBB47_13:
	incq	%r14
.LBB47_14:
	incq	%rbp
	cmpq	%r13, %rbp
	je	.LBB47_9
.LBB47_15:
	movq	%rbp, %rax
	testq	%r12, %r12
	je	.LBB47_20
	cmpq	16(%r12), %rbp
	jae	.LBB47_46
	cmpq	$1, 8(%r12)
	je	.LBB47_44
	movq	8(%rsp), %rax
	leaq	(%rax,%rbp,8), %rax
.LBB47_19:
	movq	(%rax), %rax
.LBB47_20:
	testq	%r9, %r9
	je	.LBB47_22
	leaq	(%r9,%rbp,8), %rax
	jmp	.LBB47_25
	.p2align	4
.LBB47_22:
	cmpq	16(%rsi), %rax
	jae	.LBB47_46
	cmpq	$1, 8(%rsi)
	je	.LBB47_45
	movq	(%rsp), %rdi
	leaq	(%rdi,%rax,8), %rax
.LBB47_25:
	movq	(%rax), %rdi
	movq	16(%rdi), %rax
	subq	%rcx, %rax
	jb	.LBB47_14
	cmpq	$7, 32(%rsp)
	ja	.LBB47_12
	cmpq	$15, %rax
	jb	.LBB47_12
	addq	%rdi, %rax
	addq	$17, %rax
	addq	$32, %rdi
	.p2align	4
.LBB47_29:
	leaq	16(%rdi), %rbx
	cmpq	%rax, %rbx
	cmovaq	%rax, %rbx
	movdqu	(%rdi), %xmm0
	movdqu	(%rbx), %xmm1
	pcmpeqb	%xmm4, %xmm1
	pcmpeqb	%xmm4, %xmm0
	cmpq	$1, %rcx
	jne	.LBB47_31
	por	%xmm1, %xmm0
	jmp	.LBB47_40
	.p2align	4
.LBB47_31:
	movdqu	-1(%rdi,%rcx), %xmm2
	pcmpeqb	%xmm5, %xmm2
	pand	%xmm2, %xmm0
	movdqu	-1(%rbx,%rcx), %xmm2
	pcmpeqb	%xmm5, %xmm2
	pand	%xmm2, %xmm1
	movdqa	%xmm1, %xmm2
	por	%xmm0, %xmm2
	pmovmskb	%xmm2, %r10d
	testl	%r10d, %r10d
	je	.LBB47_41
	cmpq	$3, %rcx
	jb	.LBB47_13
	movzbl	1(%rdx), %r10d
	movd	%r10d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	1(%rdi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	1(%rbx), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$1, %r15
	je	.LBB47_39
	movzbl	2(%rdx), %r10d
	movd	%r10d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	2(%rdi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	2(%rbx), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$2, %r15
	je	.LBB47_39
	movzbl	3(%rdx), %r10d
	movd	%r10d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	3(%rdi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	3(%rbx), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$3, %r15
	je	.LBB47_39
	movzbl	4(%rdx), %r10d
	movd	%r10d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	4(%rdi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	4(%rbx), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$4, %r15
	je	.LBB47_39
	movzbl	5(%rdx), %r10d
	movd	%r10d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	5(%rdi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	5(%rbx), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$5, %r15
	je	.LBB47_39
	movzbl	6(%rdx), %r10d
	movd	%r10d, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	6(%rdi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	6(%rbx), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	.p2align	4
.LBB47_39:
	por	%xmm1, %xmm0
	psllw	$7, %xmm0
.LBB47_40:
	pmovmskb	%xmm0, %edi
	testl	%edi, %edi
	jne	.LBB47_13
.LBB47_41:
	cmpq	%rax, %rbx
	je	.LBB47_14
	addq	$16, %rbx
	movq	%rax, %rdi
	cmpq	%rax, %rbx
	ja	.LBB47_29
	movq	%rbx, %rdi
	jmp	.LBB47_29
.LBB47_44:
	movq	%rbp, %rax
	shlq	$4, %rax
	addq	8(%rsp), %rax
	jmp	.LBB47_19
.LBB47_45:
	shlq	$4, %rax
	addq	(%rsp), %rax
	jmp	.LBB47_25
.LBB47_46:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line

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
	.globl	gi_text_filter
	.p2align	4
gi_text_filter:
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
	je	.LBB48_1
	leaq	gi_sequence.empty+64(%rip), %r14
	testq	%rbx, %rbx
	jle	.LBB48_53
	movq	%rsi, %r15
	movq	%rdi, %r12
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
	leaq	32(%rdi), %rdx
	cmpq	$3, 8(%rdi)
	setne	%al
	testq	%rdx, %rdx
	sete	%sil
	orb	%al, %sil
	leaq	-2(%r13), %r8
	cmpq	$256, %rbx
	movl	$256, %eax
	cmovbq	%rbx, %rax
	movq	%rax, 56(%rsp)
	xorl	%ebp, %ebp
	xorl	%r14d, %r14d
	movq	$0, 8(%rsp)
	movdqa	%xmm4, 32(%rsp)
	movq	%r8, 24(%rsp)
	movq	%rdx, 16(%rsp)
	movb	%sil, 7(%rsp)
	jmp	.LBB48_11
.LBB48_37:
	movq	%rbp, 80(%rsp,%rax,8)
.LBB48_47:
	incq	%rax
	movq	%rax, 8(%rsp)
.LBB48_48:
	movq	16(%rsp), %rdx
	movzbl	7(%rsp), %esi
.LBB48_49:
	incq	%rbp
	cmpq	%rbx, %rbp
	je	.LBB48_50
.LBB48_11:
	testb	%sil, %sil
	je	.LBB48_15
	cmpq	16(%r12), %rbp
	jae	.LBB48_54
	cmpq	$1, 8(%r12)
	je	.LBB48_14
.LBB48_15:
	leaq	(%rdx,%rbp,8), %rax
.LBB48_16:
	movq	(%rax), %rdi
	movq	16(%rdi), %rax
	subq	%r13, %rax
	jb	.LBB48_49
	cmpq	$8, %r13
	ja	.LBB48_35
	cmpq	$15, %rax
	jb	.LBB48_35
	addq	%rdi, %rax
	addq	$17, %rax
	addq	$32, %rdi
	.p2align	4
.LBB48_20:
	leaq	16(%rdi), %rcx
	cmpq	%rax, %rcx
	cmovaq	%rax, %rcx
	movdqu	(%rdi), %xmm0
	movdqu	(%rcx), %xmm1
	pcmpeqb	%xmm4, %xmm1
	pcmpeqb	%xmm4, %xmm0
	cmpq	$1, %r13
	jne	.LBB48_26
	por	%xmm1, %xmm0
	jmp	.LBB48_22
	.p2align	4
.LBB48_26:
	movdqu	-1(%rdi,%r13), %xmm2
	movdqa	64(%rsp), %xmm3
	pcmpeqb	%xmm3, %xmm2
	pand	%xmm2, %xmm0
	movdqu	-1(%rcx,%r13), %xmm2
	pcmpeqb	%xmm3, %xmm2
	pand	%xmm2, %xmm1
	movdqa	%xmm1, %xmm2
	por	%xmm0, %xmm2
	pmovmskb	%xmm2, %edx
	testl	%edx, %edx
	je	.LBB48_23
	cmpq	$3, %r13
	jb	.LBB48_36
	movzbl	1(%r15), %edx
	movd	%edx, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	1(%rdi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	1(%rcx), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$1, %r8
	je	.LBB48_34
	movzbl	2(%r15), %edx
	movd	%edx, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	2(%rdi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	2(%rcx), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$2, %r8
	je	.LBB48_34
	movzbl	3(%r15), %edx
	movd	%edx, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	3(%rdi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	3(%rcx), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$3, %r8
	je	.LBB48_34
	movzbl	4(%r15), %edx
	movd	%edx, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	4(%rdi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	4(%rcx), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$4, %r8
	je	.LBB48_34
	movzbl	5(%r15), %edx
	movd	%edx, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	5(%rdi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	5(%rcx), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	cmpq	$5, %r8
	je	.LBB48_34
	movzbl	6(%r15), %edx
	movd	%edx, %xmm2
	punpcklbw	%xmm2, %xmm2
	pshuflw	$0, %xmm2, %xmm2
	pshufd	$68, %xmm2, %xmm2
	movdqu	6(%rdi), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm0
	movdqu	6(%rcx), %xmm3
	pcmpeqb	%xmm2, %xmm3
	pand	%xmm3, %xmm1
	.p2align	4
.LBB48_34:
	por	%xmm1, %xmm0
	psllw	$7, %xmm0
.LBB48_22:
	pmovmskb	%xmm0, %edx
	testl	%edx, %edx
	jne	.LBB48_36
.LBB48_23:
	cmpq	%rax, %rcx
	je	.LBB48_48
	addq	$16, %rcx
	movq	%rax, %rdi
	cmpq	%rax, %rcx
	ja	.LBB48_20
	movq	%rcx, %rdi
	jmp	.LBB48_20
	.p2align	4
.LBB48_35:
	xorl	%esi, %esi
	movq	%r15, %rdx
	movq	%r13, %rcx
	callq	gi_find_text
	movq	24(%rsp), %r8
	movdqa	32(%rsp), %xmm4
	testq	%rax, %rax
	js	.LBB48_48
.LBB48_36:
	movq	8(%rsp), %rax
	cmpq	$127, %rax
	jle	.LBB48_37
	testq	%r14, %r14
	jne	.LBB48_40
	movl	$2, %edi
	movl	$128, %esi
	movq	56(%rsp), %rdx
	callq	gi_alloc
	movq	%rax, %r14
	leaq	32(%rax), %rdi
	movl	$1024, %edx
	leaq	80(%rsp), %rsi
	callq	memcpy@PLT
	movq	24(%rsp), %r8
	movdqa	32(%rsp), %xmm4
.LBB48_40:
	movq	16(%r14), %rax
	testq	%rax, %rax
	je	.LBB48_45
	cmpq	$1, 8(%r14)
	je	.LBB48_45
	cmpq	$1, (%r14)
	jne	.LBB48_45
	cmpq	24(%r14), %rax
	jge	.LBB48_45
	leaq	1(%rax), %rcx
	movq	%rcx, 16(%r14)
	movq	%rbp, 32(%r14,%rax,8)
	jmp	.LBB48_46
.LBB48_45:
	movq	%r14, %rdi
	movq	%rbp, %rsi
	xorl	%edx, %edx
	callq	gi_append_general
	movq	24(%rsp), %r8
	movdqa	32(%rsp), %xmm4
	movq	%rax, %r14
.LBB48_46:
	movq	8(%rsp), %rax
	jmp	.LBB48_47
.LBB48_14:
	movq	%rbp, %rax
	shlq	$4, %rax
	addq	%rdx, %rax
	jmp	.LBB48_16
.LBB48_50:
	testq	%r14, %r14
	jne	.LBB48_53
	leaq	gi_sequence.empty+64(%rip), %r14
	cmpq	$0, 8(%rsp)
	je	.LBB48_53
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
	jmp	.LBB48_53
.LBB48_1:
	testq	%rbx, %rbx
	jle	.LBB48_2
	movl	$2, %edi
	movq	%rbx, %rsi
	movq	%rbx, %rdx
	callq	gi_alloc
	movq	%rax, %r14
	cmpq	$4, %rbx
	jae	.LBB48_5
	xorl	%eax, %eax
	jmp	.LBB48_8
.LBB48_2:
	leaq	gi_sequence.empty+64(%rip), %r14
	jmp	.LBB48_53
.LBB48_5:
	movabsq	$9223372036854775804, %rax
	andq	%rbx, %rax
	movdqa	.LCPI48_0(%rip), %xmm0
	xorl	%ecx, %ecx
	movdqa	.LCPI48_1(%rip), %xmm1
	movdqa	.LCPI48_2(%rip), %xmm2
	.p2align	4
.LBB48_6:
	movdqa	%xmm0, %xmm3
	paddq	%xmm1, %xmm3
	movdqu	%xmm0, 32(%r14,%rcx,8)
	movdqu	%xmm3, 48(%r14,%rcx,8)
	addq	$4, %rcx
	paddq	%xmm2, %xmm0
	cmpq	%rcx, %rax
	jne	.LBB48_6
	jmp	.LBB48_7
.LBB48_54:
	leaq	.L.str.3(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line
.LBB48_7:
	cmpq	%rax, %rbx
	je	.LBB48_53
.LBB48_8:
	movq	%rax, 32(%r14,%rax,8)
	incq	%rax
	jmp	.LBB48_7
.LBB48_53:
	movq	%r14, %rax
	addq	$1112, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq

	.section	.text.052,"ax"
	.globl	gi_text_upper
	.p2align	4
gi_text_upper:
	movl	$1, %esi
	jmp	gi_case

	.section	.rodata.053,"a"
	.p2align	4
.LCPI50_0:
	.long	2147483648
	.long	2147483648
	.long	2147483648
	.long	2147483648
.LCPI50_1:
	.long	2147483674
	.long	2147483674
	.long	2147483674
	.long	2147483674
.LCPI50_2:
	.zero	16,32
.LCPI50_3:
	.long	2147483673
	.long	2147483673
	.long	2147483673
	.long	2147483673
.LCPI50_4:
	.short	8224
	.short	8224
	.zero	2
	.zero	2
	.zero	2
	.zero	2
	.zero	2
	.zero	2

	.section	.text.054,"ax"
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
	jle	.LBB50_17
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
.LBB50_2:
	movsbl	(%r14,%rax), %edx
	testl	%edx, %edx
	js	.LBB50_3
	subl	%ebx, %edx
	xorl	%esi, %esi
	cmpl	$26, %edx
	setb	%sil
	orl	%esi, %ecx
	incq	%rax
	cmpq	%rax, %r13
	jne	.LBB50_2
	testl	%ecx, %ecx
	je	.LBB50_17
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
	jne	.LBB50_32
	movabsq	$9223372036854775792, %rcx
	movd	%ebx, %xmm0
	cmpq	$16, %r13
	jae	.LBB50_25
	xorl	%r12d, %r12d
	jmp	.LBB50_29
.LBB50_17:
	testq	%r15, %r15
	je	.LBB50_18
	movq	(%r15), %rax
	cmpq	$-1, %rax
	je	.LBB50_37
	incq	%rax
	jo	.LBB50_38
	movq	%rax, (%r15)
	jmp	.LBB50_37
.LBB50_3:
	movl	$2147483648, %eax
	cmpq	%rax, %r13
	jge	.LBB50_38
	leaq	gi_linux_icu.once(%rip), %rdi
	leaq	gi_resolve_icu(%rip), %rsi
	callq	pthread_once@PLT
	testl	%eax, %eax
	jne	.LBB50_39
	movl	$0, 12(%rsp)
	movq	gi_case_context(%rip), %rax
	movq	%rax, 16(%rsp)
	movl	%r13d, %ebx
	.p2align	4
.LBB50_6:
	leaq	gi_sequence.empty(%rip), %r15
	testl	%ebx, %ebx
	je	.LBB50_8
	movslq	%ebx, %rdx
	xorl	%edi, %edi
	movq	%rdx, %rsi
	callq	gi_alloc
	movq	%rax, %r15
.LBB50_8:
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
	js	.LBB50_38
	movl	%eax, %r13d
	movl	12(%rsp), %eax
	cmpl	%ebx, %r13d
	jle	.LBB50_11
	cmpl	$15, %eax
	jne	.LBB50_11
	movq	%r15, %rdi
	callq	gi_drop
	movl	%r13d, %ebx
	movq	%r14, %r13
	movq	%r12, %r14
	jmp	.LBB50_6
.LBB50_11:
	cmpl	%ebx, %r13d
	jg	.LBB50_39
	testl	%eax, %eax
	jg	.LBB50_39
	movl	%r13d, %eax
	movq	%rax, 16(%r15)
	jmp	.LBB50_37
.LBB50_18:
	xorl	%r15d, %r15d
	jmp	.LBB50_37
.LBB50_25:
	movq	%r13, %r12
	andq	%rcx, %r12
	pshufd	$0, %xmm0, %xmm1
	xorl	%edx, %edx
	pxor	%xmm2, %xmm2
	movdqa	.LCPI50_0(%rip), %xmm3
	movdqa	.LCPI50_1(%rip), %xmm4
	movdqa	.LCPI50_2(%rip), %xmm5
	.p2align	4
.LBB50_26:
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
	jne	.LBB50_26
	cmpq	%r12, %r13
	je	.LBB50_36
	testb	$12, %r13b
	je	.LBB50_32
.LBB50_29:
	movq	%r12, %rdx
	addq	$12, %rcx
	movq	%rcx, %r12
	andq	%r13, %r12
	pshufd	$0, %xmm0, %xmm0
	pxor	%xmm1, %xmm1
	movdqa	.LCPI50_0(%rip), %xmm2
	movdqa	.LCPI50_3(%rip), %xmm3
	pcmpeqd	%xmm4, %xmm4
	movdqa	.LCPI50_4(%rip), %xmm5
	.p2align	4
.LBB50_30:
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
	jne	.LBB50_30
	cmpq	%r12, %r13
	je	.LBB50_36
.LBB50_32:
	movq	%r12, %rcx
	orq	$1, %rcx
	testb	$1, %r13b
	je	.LBB50_34
	movzbl	(%r14,%r12), %edx
	movl	%edx, %esi
	subl	%ebx, %esi
	cmpl	$26, %esi
	setb	%sil
	shlb	$5, %sil
	xorb	%dl, %sil
	movb	%sil, 32(%rax,%r12)
	movq	%rcx, %r12
.LBB50_34:
	cmpq	%rcx, %r13
	je	.LBB50_36
	.p2align	4
.LBB50_35:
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
	jne	.LBB50_35
.LBB50_36:
	movq	%rax, %r15
.LBB50_37:
	movq	%r15, %rax
	addq	$24, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB50_38:
	callq	gi_overflow
.LBB50_39:
	leaq	.L.str.16(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line

	.section	.text.055,"ax"
	.globl	gi_text_lower
	.p2align	4
gi_text_lower:
	xorl	%esi, %esi
	jmp	gi_case

	.section	.text.056,"ax"
	.globl	gi_text_fold
	.p2align	4
gi_text_fold:
	movl	$2, %esi
	jmp	gi_case

	.section	.text.057,"ax"
	.globl	gi_text_nfc
	.p2align	4
gi_text_nfc:
	xorl	%esi, %esi
	jmp	gi_normalize

	.section	.text.058,"ax"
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
	jle	.LBB54_1
	.p2align	4
.LBB54_5:
	cmpb	$0, (%r14,%rax)
	js	.LBB54_1
	incq	%rax
	cmpq	%rax, %rbx
	jne	.LBB54_5
	jmp	.LBB54_7
.LBB54_1:
	cmpq	%rbx, %rax
	jne	.LBB54_2
.LBB54_7:
	testq	%r15, %r15
	je	.LBB54_8
	movq	(%r15), %rax
	cmpq	$-1, %rax
	je	.LBB54_47
	incq	%rax
	jo	.LBB54_48
	movq	%rax, (%r15)
	jmp	.LBB54_47
.LBB54_2:
	movl	$2147483648, %eax
	cmpq	%rax, %rbx
	jge	.LBB54_48
	movl	%esi, %ebp
	leaq	gi_linux_icu.once(%rip), %rdi
	leaq	gi_resolve_icu(%rip), %rsi
	callq	pthread_once@PLT
	testl	%eax, %eax
	jne	.LBB54_4
	movl	$0, 12(%rsp)
	movl	%ebp, %eax
	leaq	gi_forms(%rip), %rcx
	leaq	12(%rsp), %rdi
	callq	*(%rcx,%rax,8)
	cmpl	$0, 12(%rsp)
	jg	.LBB54_4
	movq	%rax, %r15
	testq	%rax, %rax
	je	.LBB54_4
	movl	$0, 20(%rsp)
	movl	$0, 16(%rsp)
	movslq	%ebx, %rdi
	addq	%rdi, %rdi
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB54_16
	callq	*(%rax)
	jmp	.LBB54_17
.LBB54_8:
	xorl	%r15d, %r15d
	jmp	.LBB54_47
.LBB54_16:
	callq	malloc@PLT
.LBB54_17:
	movq	%rax, %r12
	testq	%rax, %rax
	je	.LBB54_49
	leaq	20(%rsp), %rdx
	leaq	12(%rsp), %r9
	movq	%r12, %rdi
	movl	%ebx, %esi
	movq	%r14, %rcx
	movl	%ebx, %r8d
	callq	*gi_from_utf8(%rip)
	cmpl	$0, 12(%rsp)
	jg	.LBB54_4
	movl	20(%rsp), %r13d
	jmp	.LBB54_20
	.p2align	4
.LBB54_28:
	callq	*24(%rax)
	movl	%ebp, %r13d
.LBB54_20:
	movslq	%r13d, %rdi
	addq	%rdi, %rdi
	movq	gi_allocator(%rip), %rax
	testq	%rax, %rax
	je	.LBB54_22
	callq	*(%rax)
	jmp	.LBB54_23
	.p2align	4
.LBB54_22:
	callq	malloc@PLT
.LBB54_23:
	movq	%rax, %r14
	testq	%rax, %rax
	je	.LBB54_49
	movl	$0, 12(%rsp)
	movl	20(%rsp), %edx
	movq	%r15, %rdi
	movq	%r12, %rsi
	movq	%r14, %rcx
	movl	%r13d, %r8d
	leaq	12(%rsp), %r9
	callq	*gi_transform(%rip)
	testl	%eax, %eax
	js	.LBB54_48
	movl	%eax, %ebp
	movq	gi_allocator(%rip), %rax
	cmpl	%r13d, %ebp
	jle	.LBB54_30
	cmpl	$15, 12(%rsp)
	jne	.LBB54_30
	movq	%r14, %rdi
	testq	%rax, %rax
	jne	.LBB54_28
	callq	free@PLT
	movl	%ebp, %r13d
	jmp	.LBB54_20
.LBB54_30:
	movq	%r12, %rdi
	testq	%rax, %rax
	je	.LBB54_32
	callq	*24(%rax)
	cmpl	%r13d, %ebp
	jle	.LBB54_34
	jmp	.LBB54_4
.LBB54_32:
	callq	free@PLT
	cmpl	%r13d, %ebp
	jg	.LBB54_4
.LBB54_34:
	cmpl	$0, 12(%rsp)
	jg	.LBB54_4
	leaq	16(%rsp), %r12
	leaq	12(%rsp), %r13
	.p2align	4
.LBB54_36:
	movl	$0, 12(%rsp)
	leaq	gi_sequence.empty(%rip), %r15
	testl	%ebx, %ebx
	je	.LBB54_38
	movslq	%ebx, %rdx
	xorl	%edi, %edi
	movq	%rdx, %rsi
	callq	gi_alloc
	movq	%rax, %r15
.LBB54_38:
	leaq	32(%r15), %rdi
	movl	%ebx, %esi
	movq	%r12, %rdx
	movq	%r14, %rcx
	movl	%ebp, %r8d
	movq	%r13, %r9
	callq	*gi_to_utf8(%rip)
	movl	16(%rsp), %eax
	testl	%eax, %eax
	js	.LBB54_48
	cmpl	%ebx, %eax
	jle	.LBB54_41
	cmpl	$15, 12(%rsp)
	jne	.LBB54_41
	movq	%r15, %rdi
	callq	gi_drop
	movl	16(%rsp), %ebx
	jmp	.LBB54_36
.LBB54_41:
	movq	gi_allocator(%rip), %rax
	movq	%r14, %rdi
	testq	%rax, %rax
	je	.LBB54_43
	callq	*24(%rax)
	cmpl	$0, 12(%rsp)
	jle	.LBB54_45
	jmp	.LBB54_4
.LBB54_43:
	callq	free@PLT
	cmpl	$0, 12(%rsp)
	jg	.LBB54_4
.LBB54_45:
	movslq	16(%rsp), %rax
	cmpl	%ebx, %eax
	jg	.LBB54_4
	movq	%rax, 16(%r15)
.LBB54_47:
	movq	%r15, %rax
	addq	$24, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB54_48:
	callq	gi_overflow
.LBB54_49:
	leaq	.L.str.13(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line
.LBB54_4:
	leaq	.L.str.16(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line

	.section	.text.059,"ax"
	.globl	gi_text_nfd
	.p2align	4
gi_text_nfd:
	movl	$1, %esi
	jmp	gi_normalize

	.section	.text.060,"ax"
	.globl	gi_text_nfkc
	.p2align	4
gi_text_nfkc:
	movl	$2, %esi
	jmp	gi_normalize

	.section	.text.061,"ax"
	.globl	gi_text_nfkd
	.p2align	4
gi_text_nfkd:
	movl	$3, %esi
	jmp	gi_normalize

	.section	.text.062,"ax"
	.globl	gi_arg_int
	.p2align	4
gi_arg_int:
	pushq	%rax
	movabsq	$-9223372036854775808, %rcx
	movb	(%rdi), %sil
	leaq	-1(%rcx), %r8
	xorl	%edx, %edx
	cmpb	$45, %sil
	sete	%dl
	cmoveq	%rcx, %r8
	movb	(%rdi,%rdx), %al
	testb	%al, %al
	je	.LBB58_7
	leaq	(%rdx,%rdi), %r9
	incq	%r9
	xorl	%edi, %edi
	pushq	$10
	popq	%r10
.LBB58_2:
	testb	%al, %al
	je	.LBB58_6
	movzbl	%al, %eax
	addl	$-48, %eax
	cmpl	$9, %eax
	ja	.LBB58_7
	movl	%eax, %r11d
	movq	%r8, %rax
	subq	%r11, %rax
	xorl	%edx, %edx
	divq	%r10
	cmpq	%rax, %rdi
	ja	.LBB58_7
	imulq	$10, %rdi, %rdi
	addq	%r11, %rdi
	movb	(%r9), %al
	incq	%r9
	jmp	.LBB58_2
.LBB58_6:
	movq	%rdi, %rax
	negq	%rax
	cmpb	$45, %sil
	cmovneq	%rdi, %rax
	testq	%rdi, %rdi
	cmovsq	%rcx, %rax
	popq	%rcx
	retq
.LBB58_7:
	leaq	.L.str.4(%rip), %rdi
	pushq	$13
	popq	%rsi
	callq	gi_fault_line

	.section	.text.063,"ax"
	.globl	gi_arg_bool
	.p2align	4
gi_arg_bool:
	pushq	%rax
	movb	(%rdi), %cl
	cmpb	$116, %cl
	leaq	.L.str.5(%rip), %rdx
	leaq	.L.str.6(%rip), %rax
	cmoveq	%rdx, %rax
	xorl	%edx, %edx
	movl	%ecx, %esi
.LBB59_2:
	cmpb	(%rax,%rdx), %sil
	jne	.LBB59_5
	testb	%sil, %sil
	je	.LBB59_4
	movb	1(%rdi,%rdx), %sil
	incq	%rdx
	jmp	.LBB59_2
.LBB59_4:
	xorl	%eax, %eax
	cmpb	$116, %cl
	sete	%al
	popq	%rcx
	retq
.LBB59_5:
	leaq	.L.str.7(%rip), %rdi
	pushq	$14
	popq	%rsi
	callq	gi_fault_line

	.section	.text.064,"ax"
	.globl	gi_print_int
	.p2align	4
gi_print_int:
	subq	$24, %rsp
	leaq	24(%rsp), %rcx
	movq	%rdi, %r8
	negq	%r8
	cmovsq	%rdi, %r8
	leaq	23(%rsp), %rsi
	movabsq	$-3689348814741910323, %r9
	.p2align	4
.LBB60_1:
	movq	%r8, %rax
	mulq	%r9
	shrq	$3, %rdx
	leal	(%rdx,%rdx), %eax
	leal	(%rax,%rax,4), %eax
	movl	%r8d, %r10d
	subl	%eax, %r10d
	orb	$48, %r10b
	movb	%r10b, (%rsi)
	decq	%rsi
	cmpq	$9, %r8
	movq	%rdx, %r8
	ja	.LBB60_1
	testq	%rdi, %rdi
	js	.LBB60_4
	incq	%rsi
	jmp	.LBB60_5
.LBB60_4:
	movb	$45, (%rsi)
.LBB60_5:
	subq	%rsi, %rcx
	movl	$1, %edi
	movq	%rcx, %rdx
	callq	gi_write
	testq	%rax, %rax
	je	.LBB60_8
	leaq	.L.str.8(%rip), %rsi
	movl	$1, %edx
	movl	$1, %edi
	callq	gi_write
	testq	%rax, %rax
	je	.LBB60_8
	xorl	%eax, %eax
	addq	$24, %rsp
	retq
.LBB60_8:
	leaq	.L.str.31(%rip), %rdi
	movl	$11, %esi
	callq	gi_fault_line

	.section	.text.065,"ax"
	.globl	gi_print_text
	.p2align	4
gi_print_text:
	pushq	%rbx
	movq	%rdi, %rbx
	leaq	32(%rdi), %rsi
	movq	16(%rdi), %rdx
	movl	$1, %edi
	callq	gi_write
	testq	%rax, %rax
	je	.LBB61_3
	leaq	.L.str.8(%rip), %rsi
	movl	$1, %edx
	movl	$1, %edi
	callq	gi_write
	testq	%rax, %rax
	je	.LBB61_3
	movq	%rbx, %rdi
	callq	gi_drop
	xorl	%eax, %eax
	popq	%rbx
	retq
.LBB61_3:
	leaq	.L.str.31(%rip), %rdi
	movl	$11, %esi
	callq	gi_fault_line

	.section	.text.066,"ax"
	.globl	gi_print_bool
	.p2align	4
gi_print_bool:
	pushq	%r14
	pushq	%rbx
	pushq	%rax
	xorl	%eax, %eax
	testq	%rdi, %rdi
	setne	%al
	leaq	(%rax,%rax,4), %rbx
	leaq	gi_text_bool.literals(%rip), %r14
	leaq	(%r14,%rbx,8), %rsi
	addq	$32, %rsi
	movq	16(%r14,%rbx,8), %rdx
	movl	$1, %edi
	callq	gi_write
	testq	%rax, %rax
	je	.LBB62_3
	leaq	.L.str.8(%rip), %rsi
	movl	$1, %edx
	movl	$1, %edi
	callq	gi_write
	testq	%rax, %rax
	je	.LBB62_3
	leaq	(%r14,%rbx,8), %rdi
	callq	gi_drop
	xorl	%eax, %eax
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	retq
.LBB62_3:
	leaq	.L.str.31(%rip), %rdi
	movl	$11, %esi
	callq	gi_fault_line

	.section	.text.067,"ax"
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
	jne	.LBB63_5
	testq	%r14, %r14
	je	.LBB63_9
	movq	(%r14), %rax
	cmpq	$-1, %rax
	je	.LBB63_26
	incq	%rax
	jo	.LBB63_33
.LBB63_4:
	movq	%rax, (%r14)
	jmp	.LBB63_26
.LBB63_5:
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
	jne	.LBB63_22
	movq	8(%rsp), %rbx
	cmpq	$3, 8(%rbx)
	jne	.LBB63_24
	leaq	32(%rbx), %rcx
	cmpq	$9, %rax
	jge	.LBB63_10
	movq	%rax, %rbx
	jmp	.LBB63_11
.LBB63_9:
	xorl	%r14d, %r14d
	jmp	.LBB63_26
.LBB63_10:
	movq	-8(%rcx,%rax,8), %rdx
	cmpq	$1, (%rdx)
	movl	$2, %edx
	movl	$8, %ebx
	cmoveq	%rdx, %rbx
.LBB63_11:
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
	jmp	.LBB63_13
	.p2align	4
.LBB63_12:
	decq	%r13
	cmpq	%r13, %rbx
	je	.LBB63_22
.LBB63_13:
	movq	(%r12,%r13,8), %r14
	cmpq	%r15, 16(%r14)
	jne	.LBB63_12
	movzbl	32(%r14), %eax
	cmpb	(%rsi), %al
	jne	.LBB63_12
	leaq	32(%r14), %rdi
	movzbl	(%rdi,%r8), %eax
	cmpb	(%rsi,%r8), %al
	jne	.LBB63_12
	cmpq	$3, %r15
	jb	.LBB63_18
	incq	%rdi
	movq	24(%rsp), %rsi
	movq	16(%rsp), %rdx
	callq	memcmp@PLT
	movq	32(%rsp), %r8
	movq	40(%rsp), %rsi
	testl	%eax, %eax
	jne	.LBB63_12
.LBB63_18:
	testq	%r14, %r14
	je	.LBB63_32
	movq	(%r14), %rax
	cmpq	$-1, %rax
	movq	8(%rsp), %rbx
	je	.LBB63_26
	incq	%rax
	jno	.LBB63_4
.LBB63_33:
	callq	gi_overflow
.LBB63_22:
	cmpq	%rbp, 48(%rsp)
	movq	8(%rsp), %rbx
	jne	.LBB63_24
	leaq	gi_sequence.empty(%rip), %r14
	jmp	.LBB63_25
.LBB63_24:
	xorl	%edi, %edi
	movq	%rsi, %r14
	movq	%r15, %rsi
	movq	%r15, %rdx
	callq	gi_alloc
	movq	%r14, %rsi
	movq	%rax, %r14
.LBB63_25:
	leaq	32(%r14), %rdi
	movq	%r15, %rdx
	callq	gi_copy_piece
.LBB63_26:
	movq	16(%rbx), %rax
	testq	%rax, %rax
	je	.LBB63_31
	cmpq	$1, 8(%rbx)
	je	.LBB63_31
	cmpq	$1, (%rbx)
	jne	.LBB63_31
	cmpq	24(%rbx), %rax
	jge	.LBB63_31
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
.LBB63_31:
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
.LBB63_32:
	xorl	%r14d, %r14d
	movq	8(%rsp), %rbx
	jmp	.LBB63_26

	.section	.text.068,"ax"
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
.LBB64_1:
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
	ja	.LBB64_1
	testq	%rsi, %rsi
	js	.LBB64_4
	incq	%rdi
	jmp	.LBB64_5
.LBB64_4:
	movb	$45, (%rdi)
.LBB64_5:
	movq	%r14, %r12
	subq	%rdi, %r12
	movq	16(%r15), %rbp
	movq	%rbp, %rdx
	addq	%r12, %rdx
	jo	.LBB64_11
	movq	16(%r10), %r13
	addq	%r13, %rdx
	jo	.LBB64_11
	movq	%r10, 8(%rsp)
	je	.LBB64_8
	xorl	%edi, %edi
	movq	%rdx, %rsi
	callq	gi_alloc
	movq	%rax, %rbx
	jmp	.LBB64_10
.LBB64_8:
	leaq	gi_sequence.empty(%rip), %rbx
.LBB64_10:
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
.LBB64_11:
	callq	gi_overflow

	.section	.text.069,"ax"
	.p2align	4
gi_copy_piece:
	testq	%rdx, %rdx
	je	.LBB65_7
	cmpq	$3, %rdx
	ja	.LBB65_3
	movb	(%rsi), %al
	movb	%al, (%rdi)
	movq	%rdx, %rax
	shrq	%rax
	movb	(%rsi,%rax), %cl
	movb	%cl, (%rdi,%rax)
	movb	-1(%rsi,%rdx), %al
	movb	%al, -1(%rdi,%rdx)
	retq
.LBB65_3:
	cmpq	$8, %rdx
	ja	.LBB65_5
	movl	(%rsi), %eax
	movl	%eax, (%rdi)
	movl	-4(%rsi,%rdx), %eax
	movl	%eax, -4(%rdi,%rdx)
	retq
.LBB65_5:
	cmpq	$16, %rdx
	ja	.LBB65_8
	movq	(%rsi), %rax
	movq	%rax, (%rdi)
	movq	-8(%rsi,%rdx), %rax
	movq	%rax, -8(%rdi,%rdx)
.LBB65_7:
	retq
.LBB65_8:
	cmpq	$32, %rdx
	ja	memcpy@PLT
	movups	(%rsi), %xmm0
	movups	%xmm0, (%rdi)
	movups	-16(%rsi,%rdx), %xmm0
	movups	%xmm0, -16(%rdi,%rdx)
	retq

	.section	.text.070,"ax"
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
	je	.LBB66_9
	movq	%rdx, %r14
	movq	%rsi, %r15
	movl	%edi, %ebp
	jmp	.LBB66_4
	.p2align	4
.LBB66_2:
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	jne	.LBB66_8
	testq	%r14, %r14
	je	.LBB66_9
.LBB66_4:
	movl	%ebp, %edi
	movq	%r15, %rsi
	movq	%r14, %rdx
	callq	write@PLT
	testq	%rax, %rax
	js	.LBB66_2
	je	.LBB66_8
	addq	%rax, %r15
	subq	%rax, %r14
	testq	%r14, %r14
	jne	.LBB66_4
	jmp	.LBB66_9
.LBB66_8:
	xorl	%ebx, %ebx
.LBB66_9:
	movq	%rbx, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	popq	%r15
	popq	%rbp
	retq

	.section	.text.071,"ax"
	.globl	gi_fail
	.p2align	4
gi_fail:
	pushq	%rax
	movq	%rdi, %rsi
	movq	gi_error_handler(%rip), %rax
	testq	%rax, %rax
	jne	.LBB67_1
	movq	16(%rsi), %rdx
	addq	$32, %rsi
	movl	$2, %edi
	callq	gi_write
	leaq	.L.str.8(%rip), %rdi
	movl	$1, %esi
	callq	gi_fault_line
.LBB67_1:
	movq	$0, gi_error_handler(%rip)
	movq	%rsi, %rdi
	callq	*%rax
	movl	%eax, %edi
	callq	exit@PLT

	.section	.text.072,"ax"
	.globl	gi_arity
gi_arity:
	pushq	%rax
	leaq	.L.str.9(%rip), %rdi
	pushq	$33
	popq	%rsi
	callq	gi_fault_line

	.section	.text.073,"ax"
	.globl	gi_bounds
gi_bounds:
	pushq	%rax
	leaq	.L.str.3(%rip), %rdi
	pushq	$7
	popq	%rsi
	callq	gi_fault_line

	.section	.text.074,"ax"
	.globl	gi_stack
gi_stack:
	pushq	%rax
	leaq	.L.str.10(%rip), %rdi
	pushq	$11
	popq	%rsi
	callq	gi_fault_line

	.section	.text.075,"ax"
	.globl	gi_enter
	.p2align	4
gi_enter:
	subq	$40, %rsp
	movq	gi_floor(%rip), %rax
	testq	%rax, %rax
	je	.LBB71_2
	leaq	15(%rsp), %rdx
	jmp	.LBB71_6
.LBB71_2:
	leaq	16(%rsp), %rsi
	movl	$3, %edi
	callq	getrlimit@PLT
	movl	$6291456, %ecx
	testl	%eax, %eax
	jne	.LBB71_5
	movq	16(%rsp), %rax
	cmpq	$6356991, %rax
	ja	.LBB71_5
	xorl	%ecx, %ecx
	subq	$65536, %rax
	cmovaeq	%rax, %rcx
.LBB71_5:
	leaq	15(%rsp), %rdx
	movq	%rdx, %rax
	subq	%rcx, %rax
	movq	%rax, gi_floor(%rip)
.LBB71_6:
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

	.section	.text.076,"ax"
	.globl	gi_leave
	.p2align	4
gi_leave:
	decl	gi_depth(%rip)
	retq

	.section	.text.077,"ax"
	.globl	gi_read_stdin
	.p2align	4
gi_read_stdin:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	testq	%rsi, %rsi
	je	.LBB73_1
	movq	%rsi, %rbx
	movq	%rdi, %r14
	.p2align	4
.LBB73_3:
	xorl	%edi, %edi
	movq	%r14, %rsi
	movq	%rbx, %rdx
	callq	read@PLT
	movq	%rax, %r15
	testq	%rax, %rax
	jns	.LBB73_5
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB73_3
	jmp	.LBB73_5
.LBB73_1:
	xorl	%r15d, %r15d
.LBB73_5:
	movq	%r15, %rax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq

	.section	.text.078,"ax"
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
	movq	%rdi, %r14
	cmpb	$45, (%rdi)
	jne	.LBB74_6
	cmpb	$0, 1(%r14)
	je	.LBB74_2
.LBB74_6:
	movq	%r14, %rdi
	callq	strlen@PLT
	movq	%rax, %r15
	movq	%r14, %rdi
	movq	%rax, %rsi
	callq	gi_valid_utf8
	testl	%eax, %eax
	je	.LBB74_21
	testq	%r15, %r15
	js	.LBB74_24
	je	.LBB74_9
	xorl	%edi, %edi
	movq	%r15, %rsi
	movq	%r15, %rdx
	callq	gi_alloc
	movq	%rax, %rbx
	leaq	32(%rax), %rdi
	movq	%r14, %rsi
	movq	%r15, %rdx
	callq	memcpy@PLT
	jmp	.LBB74_23
.LBB74_9:
	leaq	gi_sequence.empty(%rip), %rbx
	jmp	.LBB74_23
.LBB74_2:
	leaq	gi_sequence.empty(%rip), %rbx
	movb	$1, %r13b
	leaq	7(%rsp), %rbp
	xorl	%r14d, %r14d
	movq	%rbp, %r15
	movl	$1, %r12d
	jmp	.LBB74_3
	.p2align	4
.LBB74_4:
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	jne	.LBB74_5
.LBB74_3:
	xorl	%edi, %edi
	movq	%r15, %rsi
	movq	%r12, %rdx
	callq	read@PLT
	testq	%rax, %rax
	js	.LBB74_4
	je	.LBB74_11
	testb	$1, %r13b
	je	.LBB74_13
	testq	%r14, %r14
	je	.LBB74_15
	movq	%r14, %rsi
	incq	%rsi
	jo	.LBB74_24
	movq	%rax, %r15
	jmp	.LBB74_18
.LBB74_13:
	leaq	32(%rbx), %rdi
	jmp	.LBB74_19
.LBB74_15:
	movq	%rax, %r15
	movl	$16384, %esi
.LBB74_18:
	movq	%rbx, %rdi
	callq	gi_unique
	movq	%rax, %rbx
	movzbl	7(%rsp), %eax
	movb	%al, 32(%rbx,%r14)
	movq	%rbx, %rdi
	addq	$32, %rdi
	movq	%r15, %rax
.LBB74_19:
	addq	%rax, %r14
	movq	%r14, 16(%rbx)
	movq	24(%rbx), %r12
	leaq	(%rdi,%r14), %r15
	subq	%r14, %r12
	movl	$1, %eax
	cmoveq	%rax, %r12
	sete	%r13b
	cmoveq	%rbp, %r15
	testq	%r12, %r12
	jne	.LBB74_3
	jmp	.LBB74_20
.LBB74_11:
	leaq	32(%rbx), %rdi
.LBB74_20:
	movq	%r14, %rsi
	callq	gi_valid_utf8
	testl	%eax, %eax
	je	.LBB74_21
.LBB74_23:
	movq	%rbx, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB74_5:
	leaq	.L.str.11(%rip), %rdi
	movl	$10, %esi
	callq	gi_fault_line
.LBB74_24:
	callq	gi_overflow
.LBB74_21:
	leaq	.L.str.14(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line

	.section	.text.079,"ax"
	.p2align	4
gi_entry:
	movl	%edi, gi_argc(%rip)
	movq	%rsi, gi_argv(%rip)
	jmp	main@PLT

	.section	.text.080,"ax"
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

	.section	.text.081,"ax"
	.p2align	4
gi_suffix:
	pushq	%rbp
	pushq	%r14
	pushq	%rbx
	movabsq	$1, %r8
	xorl	%r9d, %r9d
	movq	%r8, %rbx
	xorl	%eax, %eax
.LBB77_1:
	leaq	(%rdi,%rax), %r11
	movq	%r8, %rcx
	movq	%rbx, %r10
.LBB77_2:
	xorl	%ebx, %ebx
.LBB77_3:
	leaq	(%r10,%rbx), %r14
	cmpq	%rsi, %r14
	jae	.LBB77_11
	movb	(%r11,%rbx), %bpl
	movb	(%rdi,%r14), %r14b
	cmpb	%r14b, %bpl
	jne	.LBB77_6
	incq	%rbx
	cmpq	%rcx, %rbx
	cmoveq	%r9, %rbx
	movl	$0, %r14d
	cmoveq	%rcx, %r14
	addq	%r14, %r10
	jmp	.LBB77_3
.LBB77_6:
	testl	%edx, %edx
	je	.LBB77_9
	cmpb	%r14b, %bpl
	jae	.LBB77_8
	jmp	.LBB77_10
.LBB77_9:
	cmpb	%r14b, %bpl
	jbe	.LBB77_8
.LBB77_10:
	addq	%rbx, %r10
	incq	%r10
	movq	%r10, %rcx
	subq	%rax, %rcx
	jmp	.LBB77_2
.LBB77_8:
	leaq	1(%r10), %rbx
	movq	%r10, %rax
	jmp	.LBB77_1
.LBB77_11:
	movq	%rcx, %rdx
	popq	%rbx
	popq	%r14
	popq	%rbp
	retq

	.section	.text.082,"ax"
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
.LBB78_1:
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
	jb	.LBB78_3
	decl	%ebp
	testq	%rax, %rax
	je	.LBB78_1
.LBB78_3:
	testq	%rax, %rax
	je	.LBB78_9
	leaq	.L.str.18(%rip), %rsi
	movq	%rax, %r14
	movq	%rax, %rdi
	callq	dlsym@PLT
	testq	%rax, %rax
	je	.LBB78_6
	movb	$0, 12(%rsp)
.LBB78_6:
	leaq	.L.str.18(%rip), %rsi
	leaq	12(%rsp), %rbx
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_open(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.19(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_close(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.20(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_lower(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.21(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_upper(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.22(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_map_fold(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.23(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_forms(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.24(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_forms+8(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.25(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_forms+16(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.26(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_forms+24(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.27(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_transform(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.28(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_from_utf8(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	leaq	.L.str.29(%rip), %rsi
	movq	%r14, %rdi
	movq	%rbx, %rdx
	callq	gi_icu_symbol
	movq	%rax, (%rsp)
	leaq	gi_to_utf8(%rip), %rdi
	movq	%rsp, %rsi
	movl	$8, %edx
	callq	memcpy@PLT
	movl	$0, (%rsp)
	leaq	.L.str.30(%rip), %rdi
	movq	%rsp, %rdx
	xorl	%esi, %esi
	callq	*gi_map_open(%rip)
	movq	%rax, gi_case_context(%rip)
	testq	%rax, %rax
	je	.LBB78_10
	cmpl	$0, (%rsp)
	jg	.LBB78_10
	addq	$32, %rsp
	popq	%rbx
	popq	%r14
	popq	%rbp
	retq
.LBB78_9:
	leaq	.L.str.17(%rip), %rdi
	movl	$57, %esi
	callq	gi_fault_line
.LBB78_10:
	leaq	.L.str.16(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line

	.section	.text.083,"ax"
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
	jbe	.LBB79_3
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
	je	.LBB79_3
	addq	$64, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB79_3:
	leaq	.L.str.16(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line

	.section	.rodata.084,"a"
.L.str:
	.asciz	"Overflow\n"

	.section	.rodata.085,"a"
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

	.section	.bss.086,"aw",@nobits
	.globl	gi_allocator
	.p2align	3
gi_allocator:
	.quad	0

	.section	.rodata.087,"a"
.L.str.1:
	.asciz	"Expected aggregate\n"
.L.str.2:
	.asciz	"Expected Text\n"
.L.str.3:
	.asciz	"Bounds\n"

	.section	.rodata.088,"a"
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

	.section	.rodata.089,"a"
.L.str.4:
	.asciz	"Expected Int\n"
.L.str.5:
	.asciz	"true"
.L.str.6:
	.asciz	"false"
.L.str.7:
	.asciz	"Expected Bool\n"

	.section	.bss.090,"aw",@nobits
	.globl	gi_error_handler
	.p2align	3
gi_error_handler:
	.quad	0

	.section	.rodata.091,"a"
.L.str.8:
	.asciz	"\n"
.L.str.9:
	.asciz	"Arity: wrong number of arguments\n"
.L.str.10:
	.asciz	"StackLimit\n"

	.section	.bss.092,"aw",@nobits
	.p2align	3
gi_floor:
	.quad	0

	.section	.bss.093,"aw",@nobits
	.p2align	2
gi_depth:
	.long	0

	.section	.rodata.094,"a"
.L.str.11:
	.asciz	"ReadError\n"

	.section	.bss.095,"aw",@nobits
	.globl	gi_argc
	.p2align	2
gi_argc:
	.long	0

	.section	.bss.096,"aw",@nobits
	.globl	gi_argv
	.p2align	3
gi_argv:
	.quad	0

	.section	.rodata.097,"a"
.L.str.12:
	.asciz	"DivideByZero\n"
.L.str.13:
	.asciz	"OutOfMemory\n"
.L.str.14:
	.asciz	"InvalidUtf8\n"
.L.str.15:
	.asciz	"Utf8Boundary\n"

	.section	.bss.098,"aw",@nobits
	.p2align	3
gi_case_context:
	.quad	0

	.section	.bss.099,"aw",@nobits
	.p2align	3
gi_map_fold:
	.quad	0

	.section	.bss.100,"aw",@nobits
	.p2align	3
gi_map_upper:
	.quad	0

	.section	.bss.101,"aw",@nobits
	.p2align	3
gi_map_lower:
	.quad	0

	.section	.rodata.102,"a"
.L.str.16:
	.asciz	"UnicodeError\n"

	.section	.bss.103,"aw",@nobits
	.p2align	2
gi_linux_icu.once:
	.long	0

	.section	.rodata.104,"a"
.L__const.gi_resolve_icu.path:
	.asciz	"libicuuc.so.00"
.L.str.17:
	.asciz	"UnicodeError: Install the system ICU runtime (libicuuc).\n"
.L.str.18:
	.asciz	"ucasemap_open"

	.section	.bss.105,"aw",@nobits
	.p2align	3
gi_map_open:
	.quad	0

	.section	.rodata.106,"a"
.L.str.19:
	.asciz	"ucasemap_close"

	.section	.bss.107,"aw",@nobits
	.p2align	3
gi_map_close:
	.quad	0

	.section	.rodata.108,"a"
.L.str.20:
	.asciz	"ucasemap_utf8ToLower"
.L.str.21:
	.asciz	"ucasemap_utf8ToUpper"
.L.str.22:
	.asciz	"ucasemap_utf8FoldCase"
.L.str.23:
	.asciz	"unorm2_getNFCInstance"

	.section	.bss.109,"aw",@nobits
	.p2align	4
gi_forms:
	.zero	32

	.section	.rodata.110,"a"
.L.str.24:
	.asciz	"unorm2_getNFDInstance"
.L.str.25:
	.asciz	"unorm2_getNFKCInstance"
.L.str.26:
	.asciz	"unorm2_getNFKDInstance"
.L.str.27:
	.asciz	"unorm2_normalize"

	.section	.bss.111,"aw",@nobits
	.p2align	3
gi_transform:
	.quad	0

	.section	.rodata.112,"a"
.L.str.28:
	.asciz	"u_strFromUTF8"

	.section	.bss.113,"aw",@nobits
	.p2align	3
gi_from_utf8:
	.quad	0

	.section	.rodata.114,"a"
.L.str.29:
	.asciz	"u_strToUTF8"

	.section	.bss.115,"aw",@nobits
	.p2align	3
gi_to_utf8:
	.quad	0

	.section	.rodata.116,"a"
.L.str.30:
	.zero	1
.L.str.31:
	.asciz	"WriteError\n"
