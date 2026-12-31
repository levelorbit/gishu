	.section	.text.000,"ax"
	.globl	g_os_sha
	.p2align	4
g_os_sha:
	pushq	%rbx
	subq	$96, %rsp
	movq	%rdi, %rbx
	addq	$32, %rdi
	movq	16(%rbx), %rsi
	movq	%rsp, %rdx
	callq	sha256
	movq	%rbx, %rdi
	callq	gi_drop@PLT
	xorl	%eax, %eax
	leaq	g_os_sha.digits(%rip), %rcx
	.p2align	4
.LBB0_1:
	movzbl	(%rsp,%rax), %edx
	movl	%edx, %esi
	shrl	$4, %esi
	movzbl	(%rsi,%rcx), %esi
	movb	%sil, 32(%rsp,%rax,2)
	andl	$15, %edx
	movzbl	(%rdx,%rcx), %edx
	movb	%dl, 33(%rsp,%rax,2)
	incq	%rax
	cmpq	$32, %rax
	jne	.LBB0_1
	leaq	32(%rsp), %rdi
	movl	$64, %esi
	callq	gi_string@PLT
	addq	$96, %rsp
	popq	%rbx
	retq

	.section	.rodata.001,"a"
	.p2align	4
.LCPI1_0:
	.short	255
	.short	0
	.short	255
	.short	0
	.short	255
	.short	0
	.short	255
	.short	0

	.section	.text.002,"ax"
	.p2align	4
sha256:
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$160, %rsp
	movaps	.L__const.sha256.state+16(%rip), %xmm0
	movaps	%xmm0, 16(%rsp)
	movaps	.L__const.sha256.state(%rip), %xmm0
	movaps	%xmm0, (%rsp)
	movq	%rsi, %rax
	shrq	$61, %rax
	jne	.LBB1_10
	movq	%rdx, %rbx
	movq	%rsi, %r14
	movq	%rdi, %r12
	cmpq	$64, %rsi
	jb	.LBB1_2
	movq	%rsp, %r13
	movq	%r14, %r15
	.p2align	4
.LBB1_4:
	movq	%r13, %rdi
	movq	%r12, %rsi
	callq	sha_block
	addq	$64, %r12
	addq	$-64, %r15
	cmpq	$63, %r15
	ja	.LBB1_4
	jmp	.LBB1_5
.LBB1_2:
	movq	%r14, %r15
.LBB1_5:
	xorps	%xmm0, %xmm0
	movaps	%xmm0, 144(%rsp)
	movaps	%xmm0, 128(%rsp)
	movaps	%xmm0, 112(%rsp)
	movaps	%xmm0, 96(%rsp)
	movaps	%xmm0, 80(%rsp)
	movaps	%xmm0, 64(%rsp)
	movaps	%xmm0, 48(%rsp)
	movaps	%xmm0, 32(%rsp)
	testq	%r15, %r15
	je	.LBB1_7
	leaq	32(%rsp), %rdi
	movq	%r12, %rsi
	movq	%r15, %rdx
	callq	memcpy@PLT
.LBB1_7:
	movb	$-128, 32(%rsp,%r15)
	xorl	%eax, %eax
	cmpq	$56, %r15
	setae	%al
	shll	$6, %eax
	leal	(,%r14,8), %ecx
	movb	%cl, 95(%rsp,%rax)
	movl	%r14d, %ecx
	shrl	$5, %ecx
	movb	%cl, 94(%rsp,%rax)
	movl	%r14d, %ecx
	shrl	$13, %ecx
	movb	%cl, 93(%rsp,%rax)
	movl	%r14d, %ecx
	shrl	$21, %ecx
	movb	%cl, 92(%rsp,%rax)
	movq	%r14, %rcx
	shrq	$29, %rcx
	movb	%cl, 91(%rsp,%rax)
	movq	%r14, %rcx
	shrq	$37, %rcx
	movb	%cl, 90(%rsp,%rax)
	movq	%r14, %rcx
	shrq	$45, %rcx
	movb	%cl, 89(%rsp,%rax)
	shrq	$53, %r14
	movb	%r14b, 88(%rsp,%rax)
	movq	%rsp, %rdi
	leaq	32(%rsp), %rsi
	callq	sha_block
	cmpq	$56, %r15
	jb	.LBB1_9
	leaq	96(%rsp), %rsi
	movq	%rsp, %rdi
	callq	sha_block
.LBB1_9:
	movd	(%rsp), %xmm0
	pshufd	$0, %xmm0, %xmm1
	movdqa	%xmm1, %xmm0
	psrld	$8, %xmm0
	punpckhqdq	%xmm1, %xmm0
	movdqa	%xmm1, %xmm2
	psrld	$16, %xmm2
	psrld	$24, %xmm1
	punpcklqdq	%xmm2, %xmm1
	shufps	$204, %xmm0, %xmm1
	movaps	.LCPI1_0(%rip), %xmm0
	andps	%xmm0, %xmm1
	packuswb	%xmm1, %xmm1
	packuswb	%xmm1, %xmm1
	movd	%xmm1, (%rbx)
	movd	4(%rsp), %xmm1
	pshufd	$0, %xmm1, %xmm1
	movdqa	%xmm1, %xmm2
	psrld	$8, %xmm2
	punpckhqdq	%xmm1, %xmm2
	movdqa	%xmm1, %xmm3
	psrld	$16, %xmm3
	psrld	$24, %xmm1
	punpcklqdq	%xmm3, %xmm1
	shufps	$204, %xmm2, %xmm1
	andps	%xmm0, %xmm1
	packuswb	%xmm1, %xmm1
	packuswb	%xmm1, %xmm1
	movd	%xmm1, 4(%rbx)
	movd	8(%rsp), %xmm1
	pshufd	$0, %xmm1, %xmm1
	movdqa	%xmm1, %xmm2
	psrld	$8, %xmm2
	punpckhqdq	%xmm1, %xmm2
	movdqa	%xmm1, %xmm3
	psrld	$16, %xmm3
	psrld	$24, %xmm1
	punpcklqdq	%xmm3, %xmm1
	shufps	$204, %xmm2, %xmm1
	andps	%xmm0, %xmm1
	packuswb	%xmm1, %xmm1
	packuswb	%xmm1, %xmm1
	movd	%xmm1, 8(%rbx)
	movd	12(%rsp), %xmm1
	pshufd	$0, %xmm1, %xmm1
	movdqa	%xmm1, %xmm2
	psrld	$8, %xmm2
	punpckhqdq	%xmm1, %xmm2
	movdqa	%xmm1, %xmm3
	psrld	$16, %xmm3
	psrld	$24, %xmm1
	punpcklqdq	%xmm3, %xmm1
	shufps	$204, %xmm2, %xmm1
	andps	%xmm0, %xmm1
	packuswb	%xmm1, %xmm1
	packuswb	%xmm1, %xmm1
	movd	%xmm1, 12(%rbx)
	movd	16(%rsp), %xmm1
	pshufd	$0, %xmm1, %xmm1
	movdqa	%xmm1, %xmm2
	psrld	$8, %xmm2
	punpckhqdq	%xmm1, %xmm2
	movdqa	%xmm1, %xmm3
	psrld	$16, %xmm3
	psrld	$24, %xmm1
	punpcklqdq	%xmm3, %xmm1
	shufps	$204, %xmm2, %xmm1
	andps	%xmm0, %xmm1
	packuswb	%xmm1, %xmm1
	packuswb	%xmm1, %xmm1
	movd	%xmm1, 16(%rbx)
	movd	20(%rsp), %xmm1
	pshufd	$0, %xmm1, %xmm1
	movdqa	%xmm1, %xmm2
	psrld	$8, %xmm2
	punpckhqdq	%xmm1, %xmm2
	movdqa	%xmm1, %xmm3
	psrld	$16, %xmm3
	psrld	$24, %xmm1
	punpcklqdq	%xmm3, %xmm1
	shufps	$204, %xmm2, %xmm1
	andps	%xmm0, %xmm1
	packuswb	%xmm1, %xmm1
	packuswb	%xmm1, %xmm1
	movd	%xmm1, 20(%rbx)
	movd	24(%rsp), %xmm1
	pshufd	$0, %xmm1, %xmm1
	movdqa	%xmm1, %xmm2
	psrld	$8, %xmm2
	punpckhqdq	%xmm1, %xmm2
	movdqa	%xmm1, %xmm3
	psrld	$16, %xmm3
	psrld	$24, %xmm1
	punpcklqdq	%xmm3, %xmm1
	shufps	$204, %xmm2, %xmm1
	andps	%xmm0, %xmm1
	packuswb	%xmm1, %xmm1
	packuswb	%xmm1, %xmm1
	movd	%xmm1, 24(%rbx)
	movd	28(%rsp), %xmm1
	pshufd	$0, %xmm1, %xmm1
	movdqa	%xmm1, %xmm2
	psrld	$8, %xmm2
	punpckhqdq	%xmm1, %xmm2
	movdqa	%xmm1, %xmm3
	psrld	$16, %xmm3
	psrld	$24, %xmm1
	punpcklqdq	%xmm3, %xmm1
	shufps	$204, %xmm2, %xmm1
	andps	%xmm0, %xmm1
	packuswb	%xmm1, %xmm1
	packuswb	%xmm1, %xmm1
	movd	%xmm1, 28(%rbx)
	addq	$160, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB1_10:
	leaq	.L.str.10(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line@PLT

	.section	.text.003,"ax"
	.globl	g_os_sha_bytes
	.p2align	4
g_os_sha_bytes:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	subq	$32, %rsp
	movq	%rdx, %rbx
	movq	%rdi, %r14
	callq	pack
	movq	%rax, %r15
	movq	%r14, %rdi
	callq	gi_drop@PLT
	movq	%rsp, %rdx
	movq	%r15, %rdi
	movq	%rbx, %rsi
	callq	sha256
	movq	%r15, %rdi
	callq	free@PLT
	movl	$2, %edi
	movl	$32, %esi
	callq	gi_sequence@PLT
	movdqa	(%rsp), %xmm1
	pxor	%xmm0, %xmm0
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 32(%rax)
	movzwl	2(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 48(%rax)
	movd	4(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 64(%rax)
	movzwl	6(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 80(%rax)
	movq	8(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 96(%rax)
	movzwl	10(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 112(%rax)
	movd	12(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 128(%rax)
	movzwl	14(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 144(%rax)
	movdqa	16(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 160(%rax)
	movzwl	18(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 176(%rax)
	movd	20(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 192(%rax)
	movzwl	22(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 208(%rax)
	movq	24(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 224(%rax)
	movzwl	26(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 240(%rax)
	movd	28(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 256(%rax)
	movzwl	30(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 272(%rax)
	addq	$32, %rsp
	popq	%rbx
	popq	%r14
	popq	%r15
	retq

	.section	.text.004,"ax"
	.p2align	4
pack:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	movq	%rdx, %rax
	orq	%rsi, %rax
	js	.LBB3_11
	movq	%rdx, %rbx
	movq	16(%rdi), %rax
	subq	%rsi, %rax
	cmpq	%rax, %rdx
	jg	.LBB3_11
	movq	%rsi, (%rsp)
	movq	%rdi, %r14
	cmpq	$1, %rbx
	movq	%rbx, %rdi
	adcq	$0, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB3_12
	movq	%rax, %r12
	testq	%rbx, %rbx
	movq	(%rsp), %rcx
	jle	.LBB3_10
	movq	8(%r14), %r13
	leaq	(%r14,%rcx,8), %rbp
	addq	$32, %rbp
	xorl	%r15d, %r15d
	.p2align	4
.LBB3_5:
	cmpq	$2, %r13
	jne	.LBB3_7
	movq	(%rbp,%r15,8), %rax
	jmp	.LBB3_8
	.p2align	4
.LBB3_7:
	movq	(%rsp), %rax
	leaq	(%rax,%r15), %rsi
	movq	%r14, %rdi
	callq	gi_at@PLT
.LBB3_8:
	cmpq	$256, %rax
	jae	.LBB3_11
	movb	%al, (%r12,%r15)
	incq	%r15
	cmpq	%r15, %rbx
	jne	.LBB3_5
.LBB3_10:
	movq	%r12, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB3_11:
	leaq	.L.str.1(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line@PLT
.LBB3_12:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT

	.section	.text.005,"ax"
	.globl	g_os_utf8
	.p2align	4
g_os_utf8:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	movq	%rdx, %rbx
	movq	%rdi, %r14
	callq	pack
	movq	%rax, %r15
	movq	%r14, %rdi
	callq	gi_drop@PLT
	movq	%r15, %rdi
	movq	%rbx, %rsi
	callq	gi_string@PLT
	movq	%rax, %rbx
	movq	%r15, %rdi
	callq	free@PLT
	movq	%rbx, %rax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq

	.section	.text.006,"ax"
	.globl	g_os_scalar
	.p2align	4
g_os_scalar:
	pushq	%rax
	cmpq	$1114111, %rdi
	ja	.LBB5_10
	movl	%edi, %eax
	andl	$2095104, %eax
	cmpl	$55296, %eax
	je	.LBB5_10
	cmpq	$128, %rdi
	jae	.LBB5_4
	movl	$1, %esi
	xorl	%ecx, %ecx
	jmp	.LBB5_7
.LBB5_4:
	cmpq	$65536, %rdi
	movl	$4, %esi
	sbbq	$0, %rsi
	cmpq	$2048, %rdi
	movl	$2, %ecx
	cmovaeq	%rsi, %rcx
	movl	%edi, %r8d
	andb	$63, %r8b
	orb	$-128, %r8b
	movq	%rdi, %rax
	shrq	$6, %rax
	leaq	4(%rsp), %rdx
	movb	%r8b, -1(%rcx,%rdx)
	cmpq	$2047, %rdi
	jbe	.LBB5_5
	andb	$63, %al
	orb	$-128, %al
	movb	%al, -2(%rcx,%rdx)
	movq	%rdi, %rax
	shrq	$12, %rax
	cmpq	$4, %rcx
	jb	.LBB5_6
	andb	$63, %al
	orb	$-128, %al
	movb	%al, -3(%rcx,%rdx)
	movq	%rdi, %rax
	shrq	$18, %rax
	jmp	.LBB5_6
.LBB5_5:
	movl	$2, %esi
.LBB5_6:
	xorl	%edx, %edx
	cmpq	$65536, %rdi
	setae	%dl
	shll	$4, %edx
	orq	$224, %rdx
	cmpq	$2048, %rdi
	movl	$192, %ecx
	cmovaeq	%rdx, %rcx
	movq	%rax, %rdi
.LBB5_7:
	orl	%edi, %ecx
	movb	%cl, 4(%rsp)
	leaq	4(%rsp), %rdi
	callq	gi_string@PLT
	popq	%rcx
	retq
.LBB5_10:
	leaq	.L.str(%rip), %rdi
	movl	$13, %esi
	callq	gi_fault_line@PLT

	.section	.text.007,"ax"
	.globl	g_os_same
	.p2align	4
g_os_same:
	pushq	%r14
	pushq	%rbx
	pushq	%rax
	movq	%rsi, %rbx
	xorl	%r14d, %r14d
	cmpq	%rsi, %rdi
	sete	%r14b
	callq	gi_drop@PLT
	movq	%rbx, %rdi
	callq	gi_drop@PLT
	movq	%r14, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	retq

	.section	.text.008,"ax"
	.globl	g_os_bucket
	.p2align	4
g_os_bucket:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	testq	%rsi, %rsi
	jle	.LBB7_2
	movq	%rsi, %rbx
	movq	%rdi, %r14
	movq	%rdi, %r15
	shrq	$4, %r15
	callq	gi_drop@PLT
	shrq	$17, %r14
	xorq	%r15, %r14
	movq	%r14, %rax
	xorl	%edx, %edx
	divq	%rbx
	movq	%rdx, %rax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB7_2:
	leaq	.L.str.1(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line@PLT

	.section	.text.009,"ax"
	.globl	g_os_context
	.p2align	4
g_os_context:
	pushq	%rbx
	movq	%rdi, %rbx
	movq	context(%rip), %rdi
	callq	gi_drop@PLT
	movq	%rbx, context(%rip)
	xorl	%eax, %eax
	popq	%rbx
	retq

	.section	.text.010,"ax"
	.globl	g_os_current
	.p2align	4
g_os_current:
	movq	context(%rip), %rdi
	testq	%rdi, %rdi
	je	.LBB9_2
	jmp	gi_retain@PLT
.LBB9_2:
	pushq	%rbx
	leaq	.L.str.2(%rip), %rbx
	movq	%rbx, %rdi
	callq	strlen@PLT
	movq	%rbx, %rdi
	movq	%rax, %rsi
	popq	%rbx
	jmp	gi_string@PLT

	.section	.text.011,"ax"
	.p2align	4
text:
	pushq	%rbx
	movq	%rdi, %rbx
	callq	strlen@PLT
	movq	%rbx, %rdi
	movq	%rax, %rsi
	popq	%rbx
	jmp	gi_string@PLT

	.section	.text.012,"ax"
	.globl	g_os_args
	.p2align	4
g_os_args:
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	movq	gi_argc@GOTPCREL(%rip), %r15
	movl	(%r15), %eax
	cmpl	$2, %eax
	movl	$1, %esi
	cmovgel	%eax, %esi
	decl	%esi
	movl	$3, %edi
	callq	gi_sequence@PLT
	movq	%rax, %rbx
	cmpl	$2, (%r15)
	jl	.LBB11_3
	movl	$1, %r12d
	movq	gi_argv@GOTPCREL(%rip), %r13
	.p2align	4
.LBB11_2:
	movq	(%r13), %rax
	movq	(%rax,%r12,8), %r14
	movq	%r14, %rdi
	callq	strlen@PLT
	movq	%r14, %rdi
	movq	%rax, %rsi
	callq	gi_string@PLT
	movq	%rax, 24(%rbx,%r12,8)
	incq	%r12
	movslq	(%r15), %rax
	cmpq	%rax, %r12
	jl	.LBB11_2
.LBB11_3:
	movq	%rbx, %rax
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq

	.section	.text.013,"ax"
	.globl	g_os_print
	.p2align	4
g_os_print:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	leaq	-3(%rdi), %rax
	cmpq	$-3, %rax
	jbe	.LBB12_4
	movq	%rsi, %r14
	movq	%rdi, %rbx
	addq	$32, %rsi
	movq	16(%r14), %rdx
	callq	gi_write@PLT
	movq	%rax, %r15
	movq	%r14, %rdi
	callq	gi_drop@PLT
	cmpq	$2, %rbx
	je	.LBB12_3
	testq	%r15, %r15
	je	.LBB12_5
.LBB12_3:
	xorl	%eax, %eax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB12_4:
	leaq	.L.str.1(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line@PLT
.LBB12_5:
	leaq	.L.str.3(%rip), %rdi
	movl	$11, %esi
	callq	gi_fault_line@PLT

	.section	.text.014,"ax"
	.globl	gi_watch_interrupts
	.p2align	4
gi_watch_interrupts:
	leaq	interrupt(%rip), %rsi
	movl	$2, %edi
	jmp	signal@PLT

	.section	.text.015,"ax"
	.p2align	4
interrupt:
	movl	$1, cancelled(%rip)
	retq

	.section	.text.016,"ax"
	.globl	g_os_cancelled
	.p2align	4
g_os_cancelled:
	movslq	cancelled(%rip), %rax
	retq

	.section	.text.017,"ax"
	.globl	g_os_target
	.p2align	4
g_os_target:
	pushq	%rbx
	leaq	.L.str.4(%rip), %rbx
	movq	%rbx, %rdi
	callq	strlen@PLT
	movq	%rbx, %rdi
	movq	%rax, %rsi
	popq	%rbx
	jmp	gi_string@PLT

	.section	.text.018,"ax"
	.globl	g_os_worker_image
	.p2align	4
g_os_worker_image:
	pushq	%rbx
	leaq	.L.str.2(%rip), %rbx
	movq	%rbx, %rdi
	callq	strlen@PLT
	movq	%rbx, %rdi
	movq	%rax, %rsi
	popq	%rbx
	jmp	gi_string@PLT

	.section	.text.019,"ax"
	.globl	g_os_now
	.p2align	4
g_os_now:
	subq	$24, %rsp
	leaq	8(%rsp), %rsi
	movl	$1, %edi
	callq	clock_gettime@PLT
	testl	%eax, %eax
	jne	.LBB18_2
	imulq	$1000000000, 8(%rsp), %rax
	addq	16(%rsp), %rax
	addq	$24, %rsp
	retq
.LBB18_2:
	leaq	.L.str.5(%rip), %rdi
	callq	fail

	.section	.text.020,"ax"
	.p2align	4
fail:
	pushq	%rax
	callq	text
	movq	%rax, %rdi
	callq	gi_fail@PLT

	.section	.text.021,"ax"
	.globl	g_os_peak
	.p2align	4
g_os_peak:
	subq	$152, %rsp
	leaq	8(%rsp), %rsi
	xorl	%edi, %edi
	callq	getrusage@PLT
	movq	40(%rsp), %rcx
	shlq	$10, %rcx
	testl	%eax, %eax
	movabsq	$9223372036854775807, %rax
	cmoveq	%rcx, %rax
	addq	$152, %rsp
	retq

	.section	.text.022,"ax"
	.globl	g_os_executable_bytes
	.p2align	4
g_os_executable_bytes:
	pushq	%rbx
	subq	$144, %rsp
	leaq	.L.str.6(%rip), %rdx
	xorl	%ebx, %ebx
	movq	%rsp, %rcx
	movl	$262, %edi
	movl	$-100, %esi
	xorl	%r8d, %r8d
	xorl	%eax, %eax
	callq	syscall@PLT
	negl	%eax
	sbbq	%rbx, %rbx
	orq	48(%rsp), %rbx
	movq	%rbx, %rax
	addq	$144, %rsp
	popq	%rbx
	retq

	.section	.text.023,"ax"
	.globl	g_os_child
	.p2align	4
g_os_child:
	pushq	%rbp
	pushq	%r14
	pushq	%rbx
	subq	$16, %rsp
	callq	fork@PLT
	testl	%eax, %eax
	js	.LBB22_10
	je	.LBB22_2
	movl	%eax, %ebx
	leaq	12(%rsp), %r14
	.p2align	4
.LBB22_4:
	movl	%ebx, %edi
	movq	%r14, %rsi
	xorl	%edx, %edx
	xorl	%ecx, %ecx
	callq	wait4@PLT
	movl	%eax, %ebp
	testl	%eax, %eax
	jns	.LBB22_6
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB22_4
.LBB22_6:
	movl	$-1, %eax
	cmpl	%ebx, %ebp
	jne	.LBB22_8
	movl	12(%rsp), %eax
.LBB22_8:
	cltq
	movq	%rax, child_status(%rip)
	xorl	%eax, %eax
	jmp	.LBB22_9
.LBB22_2:
	movq	$0, temporary(%rip)
	movl	$1, %eax
.LBB22_9:
	addq	$16, %rsp
	popq	%rbx
	popq	%r14
	popq	%rbp
	retq
.LBB22_10:
	leaq	.L.str.7(%rip), %rdi
	callq	fail

	.section	.text.024,"ax"
	.globl	g_os_done
	.p2align	4
g_os_done:
	pushq	%rax
	callq	_exit@PLT

	.section	.text.025,"ax"
	.globl	g_os_measure_open
	.p2align	4
g_os_measure_open:
	pushq	%rbx
	cmpq	$0, measurements(%rip)
	je	.LBB24_2
	xorl	%ebx, %ebx
	jmp	.LBB24_4
.LBB24_2:
	xorl	%ebx, %ebx
	movl	$262144, %esi
	xorl	%edi, %edi
	movl	$3, %edx
	movl	$33, %ecx
	movl	$-1, %r8d
	xorl	%r9d, %r9d
	callq	mmap@PLT
	cmpq	$-1, %rax
	je	.LBB24_4
	movq	%rax, measurements(%rip)
	movl	$1, %ebx
.LBB24_4:
	movq	%rbx, %rax
	popq	%rbx
	retq

	.section	.text.026,"ax"
	.globl	g_os_measure_quiet
	.p2align	4
g_os_measure_quiet:
	pushq	%rbp
	pushq	%rbx
	pushq	%rax
	leaq	.L.str.8(%rip), %rdi
	xorl	%ebx, %ebx
	movl	$131649, %esi
	movl	$384, %edx
	xorl	%eax, %eax
	callq	open@PLT
	testl	%eax, %eax
	js	.LBB25_7
	cmpl	$1, %eax
	je	.LBB25_4
	movl	%eax, %edi
	movl	$1, %esi
	movl	%eax, %ebx
	callq	dup2@PLT
	movl	%eax, %ebp
	movl	%ebx, %edi
	callq	close@PLT
	cmpl	$1, %ebp
	jne	.LBB25_3
.LBB25_4:
	leaq	.L.str.8(%rip), %rdi
	xorl	%ebx, %ebx
	movl	$131649, %esi
	movl	$384, %edx
	xorl	%eax, %eax
	callq	open@PLT
	testl	%eax, %eax
	js	.LBB25_7
	movl	$1, %ebx
	cmpl	$2, %eax
	je	.LBB25_7
	movl	%eax, %edi
	movl	$2, %esi
	movl	%eax, %ebp
	callq	dup2@PLT
	xorl	%ebx, %ebx
	cmpl	$2, %eax
	sete	%bl
	movl	%ebp, %edi
	callq	close@PLT
	jmp	.LBB25_7
.LBB25_3:
	xorl	%ebx, %ebx
.LBB25_7:
	movq	%rbx, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%rbp
	retq

	.section	.text.027,"ax"
	.p2align	4
redirect:
	pushq	%rbp
	pushq	%r14
	pushq	%rbx
	movl	%esi, %ebx
	testl	%esi, %esi
	je	.LBB26_2
	testl	%edx, %edx
	movl	$131649, %eax
	movl	$131265, %esi
	cmovel	%eax, %esi
	movl	$384, %edx
	xorl	%eax, %eax
	callq	open@PLT
	testl	%eax, %eax
	js	.LBB26_4
.LBB26_5:
	movl	$1, %ebp
	cmpl	%ebx, %eax
	je	.LBB26_7
	movl	%eax, %edi
	movl	%ebx, %esi
	movl	%eax, %r14d
	callq	dup2@PLT
	xorl	%ebp, %ebp
	cmpl	%ebx, %eax
	sete	%bpl
	movl	%r14d, %edi
	callq	close@PLT
	jmp	.LBB26_7
.LBB26_2:
	xorl	%esi, %esi
	xorl	%eax, %eax
	callq	open@PLT
	testl	%eax, %eax
	jns	.LBB26_5
.LBB26_4:
	xorl	%ebp, %ebp
.LBB26_7:
	movl	%ebp, %eax
	popq	%rbx
	popq	%r14
	popq	%rbp
	retq

	.section	.text.028,"ax"
	.globl	g_os_measure_post
	.p2align	4
g_os_measure_post:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	pushq	%rax
	movq	%rsi, %rbx
	movq	16(%rsi), %r14
	movq	measurements(%rip), %rax
	testq	%rax, %rax
	setne	%cl
	cmpq	$4, %rdi
	setb	%dl
	cmpq	$65529, %r14
	setb	%bpl
	andb	%dl, %bpl
	andb	%cl, %bpl
	cmpb	$1, %bpl
	jne	.LBB27_2
	shlq	$16, %rdi
	addq	%rdi, %rax
	addq	$8, %rax
	leaq	32(%rbx), %rsi
	movq	%rdi, %r15
	movq	%rax, %rdi
	movq	%r14, %rdx
	callq	memcpy@PLT
	movq	measurements(%rip), %rax
	movq	%r14, (%rax,%r15)
.LBB27_2:
	movq	%rbx, %rdi
	callq	gi_drop@PLT
	movzbl	%bpl, %eax
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	popq	%r15
	popq	%rbp
	retq

	.section	.text.029,"ax"
	.globl	g_os_measure_result
	.p2align	4
g_os_measure_result:
	pushq	%rbx
	movq	%rdi, %rax
	movq	measurements(%rip), %rdi
	testq	%rdi, %rdi
	setne	%cl
	cmpq	$4, %rax
	setb	%dl
	testb	%cl, %dl
	je	.LBB28_3
	shlq	$16, %rax
	movq	(%rdi,%rax), %rsi
	cmpq	$65529, %rsi
	jb	.LBB28_2
.LBB28_3:
	leaq	.L.str.2(%rip), %rbx
	movq	%rbx, %rdi
	callq	strlen@PLT
	movq	%rbx, %rdi
	movq	%rax, %rsi
	popq	%rbx
	jmp	gi_string@PLT
.LBB28_2:
	addq	%rax, %rdi
	addq	$8, %rdi
	popq	%rbx
	jmp	gi_string@PLT

	.section	.text.030,"ax"
	.globl	g_os_measure_close
	.p2align	4
g_os_measure_close:
	movq	measurements(%rip), %rdi
	testq	%rdi, %rdi
	je	.LBB29_1
	pushq	%rax
	movl	$262144, %esi
	callq	munmap@PLT
	movq	$0, measurements(%rip)
	cltq
	addq	$8, %rsp
	retq
.LBB29_1:
	xorl	%eax, %eax
	retq

	.section	.text.031,"ax"
	.globl	g_os_precise
	.p2align	4
g_os_precise:
	subq	$24, %rsp
	leaq	8(%rsp), %rsi
	movl	$1, %edi
	callq	clock_gettime@PLT
	testl	%eax, %eax
	jne	.LBB30_2
	imulq	$1000000000, 8(%rsp), %rax
	addq	16(%rsp), %rax
	addq	$24, %rsp
	retq
.LBB30_2:
	leaq	.L.str.5(%rip), %rdi
	callq	fail

	.section	.text.032,"ax"
	.globl	g_os_trial_peak
	.p2align	4
g_os_trial_peak:
	movq	trial_peak(%rip), %rax
	retq

	.section	.text.033,"ax"
	.globl	g_os_child_status
	.p2align	4
g_os_child_status:
	movq	child_status(%rip), %rax
	retq

	.section	.text.034,"ax"
	.globl	g_os_info
	.p2align	4
g_os_info:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	subq	$416, %rsp
	testq	%rdi, %rdi
	je	.LBB33_4
	leaq	16(%rsp), %rdi
	callq	uname@PLT
	testl	%eax, %eax
	je	.LBB33_3
	leaq	.L.str.15(%rip), %rbx
	jmp	.LBB33_7
.LBB33_4:
	movl	$-2147483648, %eax
	xorl	%ecx, %ecx
	cpuid
	cmpl	$-2147483644, %eax
	jae	.LBB33_6
	leaq	.L.str.9(%rip), %rbx
	jmp	.LBB33_7
.LBB33_3:
	leaq	146(%rsp), %rbx
	movq	%rbx, %rdi
	callq	strlen@PLT
	movq	%rbx, %rdi
	movq	%rax, %rsi
	callq	gi_string@PLT
	movq	%rax, %rbx
	leaq	.L.str.16(%rip), %r14
	movq	%r14, %rdi
	callq	strlen@PLT
	movq	%r14, %rdi
	movq	%rax, %rsi
	callq	gi_string@PLT
	movq	%rax, %r14
	leaq	.L.str.17(%rip), %r15
	movq	%r15, %rdi
	callq	strlen@PLT
	movq	%r15, %rdi
	movq	%rax, %rsi
	callq	gi_string@PLT
	movq	%rax, %rdi
	movq	%rbx, %rsi
	callq	gi_concat@PLT
	movq	%rax, %rdi
	movq	%r14, %rsi
	callq	gi_concat@PLT
	movq	%rax, %r15
	movq	%rbx, %rdi
	callq	gi_drop@PLT
	movq	%r14, %rdi
	callq	gi_drop@PLT
	movq	%r15, %rax
	jmp	.LBB33_8
.LBB33_6:
	movl	$-2147483646, %eax
	xorl	%ecx, %ecx
	cpuid
	movl	%eax, (%rsp)
	movl	%ebx, 4(%rsp)
	movl	%ecx, 8(%rsp)
	movl	%edx, 12(%rsp)
	leaq	16(%rsp), %r14
	movq	%rsp, %r15
	movl	$16, %edx
	movq	%r14, %rdi
	movq	%r15, %rsi
	callq	memcpy@PLT
	movl	$-2147483645, %eax
	xorl	%ecx, %ecx
	cpuid
	movl	%eax, (%rsp)
	movl	%ebx, 4(%rsp)
	movl	%ecx, 8(%rsp)
	movl	%edx, 12(%rsp)
	leaq	32(%rsp), %rdi
	movl	$16, %edx
	movq	%r15, %rsi
	callq	memcpy@PLT
	movl	$-2147483644, %eax
	xorl	%ecx, %ecx
	cpuid
	movl	%eax, (%rsp)
	movl	%ebx, 4(%rsp)
	movl	%ecx, 8(%rsp)
	movl	%edx, 12(%rsp)
	leaq	48(%rsp), %rdi
	movl	$16, %edx
	movq	%r15, %rsi
	callq	memcpy@PLT
	movb	$0, 64(%rsp)
	movq	%r14, %rdi
	callq	strlen@PLT
	movq	%r14, %rdi
	movq	%rax, %rsi
	callq	gi_valid_utf8@PLT
	testl	%eax, %eax
	leaq	.L.str.9(%rip), %rbx
	cmovneq	%r14, %rbx
.LBB33_7:
	movq	%rbx, %rdi
	callq	strlen@PLT
	movq	%rbx, %rdi
	movq	%rax, %rsi
	callq	gi_string@PLT
.LBB33_8:
	addq	$416, %rsp
	popq	%rbx
	popq	%r14
	popq	%r15
	retq

	.section	.text.035,"ax"
	.globl	g_os_read
	.p2align	4
g_os_read:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	movq	%rdi, %rbx
	callq	input_file
	movl	%eax, %ebp
	movq	%rbx, %rdi
	callq	gi_drop@PLT
	movl	$16384, %r15d
	movl	$16384, %edi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB34_18
	movq	%rax, %rbx
	xorl	%r14d, %r14d
	jmp	.LBB34_2
	.p2align	4
.LBB34_11:
	addq	%rax, %r14
	testq	%rax, %rax
	je	.LBB34_12
.LBB34_2:
	cmpq	%r15, %r14
	jne	.LBB34_5
	movq	%r14, %rax
	shrq	$62, %rax
	jne	.LBB34_17
	leaq	(%r14,%r14), %r15
	movq	%rbx, %rdi
	movq	%r15, %rsi
	callq	realloc@PLT
	movq	%rax, %rbx
	testq	%rax, %rax
	je	.LBB34_18
.LBB34_5:
	leaq	(%rbx,%r14), %r12
	movq	%r15, %r13
	subq	%r14, %r13
	cmpl	$-2, %ebp
	jne	.LBB34_6
	movq	%r12, %rdi
	movq	%r13, %rsi
	callq	gi_read_stdin@PLT
	testq	%rax, %rax
	js	.LBB34_8
	addq	%rax, %r14
	testq	%rax, %rax
	jne	.LBB34_2
	jmp	.LBB34_13
	.p2align	4
.LBB34_6:
	movl	%ebp, %edi
	movq	%r12, %rsi
	movq	%r13, %rdx
	callq	read@PLT
	testq	%rax, %rax
	jns	.LBB34_11
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB34_6
.LBB34_8:
	leaq	.L.str.12(%rip), %rdi
	callq	fail
.LBB34_12:
	movl	%ebp, %edi
	callq	close@PLT
.LBB34_13:
	movq	%rbx, %rdi
	movq	%r14, %rsi
	callq	gi_valid_utf8@PLT
	testl	%eax, %eax
	je	.LBB34_19
	xorl	%edi, %edi
	movq	%r14, %rsi
	callq	gi_sequence@PLT
	movq	%rax, %r15
	testq	%r14, %r14
	je	.LBB34_16
	movq	%r15, %rdi
	addq	$32, %rdi
	movq	%rbx, %rsi
	movq	%r14, %rdx
	callq	memcpy@PLT
.LBB34_16:
	movq	%rbx, %rdi
	callq	free@PLT
	movq	%r15, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB34_18:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT
.LBB34_17:
	leaq	.L.str.10(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line@PLT
.LBB34_19:
	leaq	.L.str.19(%rip), %rdi
	callq	fail

	.section	.text.036,"ax"
	.p2align	4
input_file:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r12
	pushq	%rbx
	movq	%rdi, %rbx
	movq	16(%rdi), %r14
	leaq	32(%rdi), %r15
	cmpq	$1, %r14
	jne	.LBB35_2
	movl	$-2, %eax
	cmpb	$45, (%r15)
	je	.LBB35_5
.LBB35_2:
	movq	%r15, %rdi
	xorl	%esi, %esi
	movq	%r14, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB35_6
	leaq	1(%r14), %rax
	cmpq	$1, %rax
	movq	%r14, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB35_7
	movq	%rax, %r12
	movq	%rax, %rdi
	movq	%r15, %rsi
	movq	%r14, %rdx
	callq	memcpy@PLT
	movb	$0, (%r12,%r14)
	movq	%r12, %rdi
	movl	$524288, %esi
	xorl	%eax, %eax
	callq	open@PLT
	movl	%eax, %ebp
	movq	%r12, %rdi
	callq	free@PLT
	movl	%ebp, %eax
	cmpl	$-1, %ebp
	je	.LBB35_8
.LBB35_5:
	popq	%rbx
	popq	%r12
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB35_6:
	leaq	.L.str.22(%rip), %rdi
	callq	fail
.LBB35_7:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT
.LBB35_8:
	leaq	.L.str.18(%rip), %rdi
	callq	text
	movq	%rax, %rdi
	movq	%rbx, %rsi
	callq	gi_concat@PLT
	movq	%rax, %rdi
	callq	gi_fail@PLT

	.section	.text.037,"ax"
	.globl	g_os_read_prefix
	.p2align	4
g_os_read_prefix:
	pushq	%r15
	pushq	%r14
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	testq	%rsi, %rsi
	js	.LBB36_22
	movabsq	$1152921504606846960, %r12
	movq	%rsp, %rdx
	callq	binary_file
	movq	%rax, %rbx
	movq	(%rsp), %r14
	leaq	11(%r12), %rax
	cmpq	%rax, %r14
	ja	.LBB36_23
	movl	$2, %edi
	movq	%r14, %rsi
	callq	gi_sequence@PLT
	movq	%rax, %r15
	testq	%r14, %r14
	je	.LBB36_21
	movq	%r15, %rax
	addq	$32, %rax
	cmpq	$4, %r14
	jb	.LBB36_4
	leaq	(%rbx,%r14), %rcx
	cmpq	%rax, %rcx
	seta	%cl
	leaq	(%rax,%r14,8), %rdx
	cmpq	%rdx, %rbx
	setb	%dl
	testb	%dl, %cl
	je	.LBB36_7
.LBB36_4:
	xorl	%ecx, %ecx
.LBB36_16:
	movq	%r14, %rsi
	movq	%rcx, %rdx
	andq	$3, %rsi
	je	.LBB36_19
	movq	%rcx, %rdx
	.p2align	4
.LBB36_18:
	movzbl	(%rbx,%rdx), %edi
	movq	%rdi, (%rax,%rdx,8)
	incq	%rdx
	decq	%rsi
	jne	.LBB36_18
.LBB36_19:
	subq	%r14, %rcx
	cmpq	$-4, %rcx
	ja	.LBB36_21
	.p2align	4
.LBB36_20:
	movzbl	(%rbx,%rdx), %ecx
	movq	%rcx, (%rax,%rdx,8)
	movzbl	1(%rbx,%rdx), %ecx
	movq	%rcx, 8(%rax,%rdx,8)
	movzbl	2(%rbx,%rdx), %ecx
	movq	%rcx, 16(%rax,%rdx,8)
	movzbl	3(%rbx,%rdx), %ecx
	movq	%rcx, 24(%rax,%rdx,8)
	addq	$4, %rdx
	cmpq	%rdx, %r14
	jne	.LBB36_20
.LBB36_21:
	movq	%rbx, %rdi
	callq	free@PLT
	movq	%r15, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB36_7:
	cmpq	$16, %r14
	jae	.LBB36_9
	xorl	%ecx, %ecx
	jmp	.LBB36_13
.LBB36_9:
	movq	%r14, %rcx
	andq	%r12, %rcx
	xorl	%edx, %edx
	pxor	%xmm0, %xmm0
	.p2align	4
.LBB36_10:
	movdqu	(%rbx,%rdx), %xmm1
	movdqa	%xmm1, %xmm2
	punpcklbw	%xmm0, %xmm2
	movdqa	%xmm2, %xmm3
	punpcklwd	%xmm0, %xmm3
	movdqa	%xmm3, %xmm4
	punpckldq	%xmm0, %xmm4
	punpckhdq	%xmm0, %xmm3
	punpckhwd	%xmm0, %xmm2
	movdqa	%xmm2, %xmm5
	punpckldq	%xmm0, %xmm5
	punpckhdq	%xmm0, %xmm2
	punpckhbw	%xmm0, %xmm1
	movdqa	%xmm1, %xmm6
	punpcklwd	%xmm0, %xmm6
	movdqa	%xmm6, %xmm7
	punpckldq	%xmm0, %xmm7
	punpckhdq	%xmm0, %xmm6
	punpckhwd	%xmm0, %xmm1
	movdqa	%xmm1, %xmm8
	punpckldq	%xmm0, %xmm8
	punpckhdq	%xmm0, %xmm1
	movdqu	%xmm1, 112(%rax,%rdx,8)
	movdqu	%xmm8, 96(%rax,%rdx,8)
	movdqu	%xmm6, 80(%rax,%rdx,8)
	movdqu	%xmm7, 64(%rax,%rdx,8)
	movdqu	%xmm2, 48(%rax,%rdx,8)
	movdqu	%xmm5, 32(%rax,%rdx,8)
	movdqu	%xmm3, 16(%rax,%rdx,8)
	movdqu	%xmm4, (%rax,%rdx,8)
	addq	$16, %rdx
	cmpq	%rdx, %rcx
	jne	.LBB36_10
	cmpq	%rcx, %r14
	je	.LBB36_21
	testb	$12, %r14b
	je	.LBB36_16
.LBB36_13:
	movq	%rcx, %rdx
	addq	$12, %r12
	movq	%r12, %rcx
	andq	%r14, %rcx
	pxor	%xmm0, %xmm0
	.p2align	4
.LBB36_14:
	movd	(%rbx,%rdx), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	movdqa	%xmm1, %xmm2
	punpckldq	%xmm0, %xmm2
	punpckhdq	%xmm0, %xmm1
	movdqu	%xmm1, 16(%rax,%rdx,8)
	movdqu	%xmm2, (%rax,%rdx,8)
	addq	$4, %rdx
	cmpq	%rdx, %rcx
	jne	.LBB36_14
	cmpq	%rcx, %r14
	je	.LBB36_21
	jmp	.LBB36_16
.LBB36_22:
	leaq	.L.str.1(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line@PLT
.LBB36_23:
	leaq	.L.str.10(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line@PLT

	.section	.text.038,"ax"
	.p2align	4
binary_file:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$168, %rsp
	movq	%rdx, %r15
	movq	%rsi, %r14
	movq	%rdi, %rbx
	movq	16(%rdi), %r13
	leaq	32(%rdi), %rbp
	movq	%rbp, %rdi
	xorl	%esi, %esi
	movq	%r13, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB37_31
	leaq	1(%r13), %rax
	cmpq	$1, %rax
	movq	%r13, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB37_32
	movq	%rax, %r12
	movq	%rbx, 16(%rsp)
	movq	%rax, %rdi
	movq	%rbp, %rsi
	movq	%r13, %rdx
	callq	memcpy@PLT
	movb	$0, (%r12,%r13)
	movq	%r12, %rdi
	movl	$526336, %esi
	xorl	%eax, %eax
	callq	open@PLT
	testl	%eax, %eax
	js	.LBB37_7
	movl	%eax, %ebp
	leaq	24(%rsp), %rdx
	movl	$5, %edi
	movl	%eax, %esi
	xorl	%eax, %eax
	callq	syscall@PLT
	testq	%rax, %rax
	jne	.LBB37_6
	movl	$61440, %eax
	andl	48(%rsp), %eax
	cmpl	$32768, %eax
	jne	.LBB37_6
	movq	72(%rsp), %rbx
	testq	%rbx, %rbx
	js	.LBB37_6
	movq	%r12, %rdi
	callq	free@PLT
	cmpq	%r14, %rbx
	cmovbq	%rbx, %r14
	movq	%r14, (%r15)
	cmpq	$1, %r14
	adcq	$0, %r14
	movq	%r14, %rdi
	callq	malloc@PLT
	movq	%rax, 8(%rsp)
	testq	%rax, %rax
	je	.LBB37_32
	xorl	%ecx, %ecx
.LBB37_10:
	movq	%rcx, %r14
	movq	(%r15), %r12
	subq	%rcx, %r12
	jbe	.LBB37_15
	movq	8(%rsp), %rax
	leaq	(%rax,%r14), %r13
	.p2align	4
.LBB37_12:
	movl	%ebp, %edi
	movq	%r13, %rsi
	movq	%r12, %rdx
	callq	read@PLT
	testq	%rax, %rax
	jns	.LBB37_14
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB37_12
	jmp	.LBB37_15
	.p2align	4
.LBB37_14:
	leaq	(%rax,%r14), %rcx
	testq	%rax, %rax
	jne	.LBB37_10
.LBB37_15:
	cmpq	(%r15), %r14
	jne	.LBB37_16
	cmpq	%rbx, %r14
	jne	.LBB37_23
	leaq	7(%rsp), %r15
	.p2align	4
.LBB37_19:
	movl	$1, %edx
	movl	%ebp, %edi
	movq	%r15, %rsi
	callq	read@PLT
	testq	%rax, %rax
	jns	.LBB37_22
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB37_19
	movl	$1, %eax
.LBB37_22:
	testq	%rax, %rax
	sete	%bl
	jmp	.LBB37_26
.LBB37_23:
	xorl	%r14d, %r14d
	leaq	24(%rsp), %rdx
	movl	$5, %edi
	movl	%ebp, %esi
	xorl	%eax, %eax
	callq	syscall@PLT
	testq	%rax, %rax
	jne	.LBB37_25
	movl	$61440, %eax
	andl	48(%rsp), %eax
	cmpl	$32768, %eax
	sete	%al
	movq	72(%rsp), %rcx
	testq	%rcx, %rcx
	setns	%r14b
	andb	%al, %r14b
.LBB37_25:
	cmpq	%rbx, %rcx
	sete	%bl
	andb	%r14b, %bl
.LBB37_26:
	movl	%ebp, %edi
	callq	close@PLT
	testl	%eax, %eax
	jne	.LBB37_28
	testb	%bl, %bl
	je	.LBB37_28
	movq	16(%rsp), %rdi
	callq	gi_drop@PLT
	movq	8(%rsp), %rax
	addq	$168, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB37_32:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT
.LBB37_6:
	movl	%ebp, %edi
	callq	close@PLT
.LBB37_7:
	movq	%r12, %rdi
	jmp	.LBB37_29
.LBB37_31:
	leaq	.L.str.22(%rip), %rdi
	callq	fail
.LBB37_16:
	movl	%ebp, %edi
	callq	close@PLT
.LBB37_28:
	movq	8(%rsp), %rdi
.LBB37_29:
	callq	free@PLT
	leaq	.L.str.20(%rip), %rdi
	callq	text
	movq	%rax, %rdi
	movq	16(%rsp), %rsi
	callq	gi_concat@PLT
	movq	%rax, %rdi
	callq	gi_fail@PLT

	.section	.text.039,"ax"
	.globl	g_os_read_bytes
	.p2align	4
g_os_read_bytes:
	pushq	%r15
	pushq	%r14
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	movabsq	$1152921504606846960, %r12
	movabsq	$9223372036854775807, %rsi
	movq	%rsp, %rdx
	callq	binary_file
	movq	%rax, %rbx
	movq	(%rsp), %r14
	leaq	11(%r12), %rax
	cmpq	%rax, %r14
	ja	.LBB38_21
	movl	$2, %edi
	movq	%r14, %rsi
	callq	gi_sequence@PLT
	movq	%rax, %r15
	testq	%r14, %r14
	je	.LBB38_20
	movq	%r15, %rax
	addq	$32, %rax
	cmpq	$4, %r14
	jb	.LBB38_3
	leaq	(%rbx,%r14), %rcx
	cmpq	%rax, %rcx
	seta	%cl
	leaq	(%rax,%r14,8), %rdx
	cmpq	%rdx, %rbx
	setb	%dl
	testb	%dl, %cl
	je	.LBB38_6
.LBB38_3:
	xorl	%ecx, %ecx
.LBB38_15:
	movq	%r14, %rsi
	movq	%rcx, %rdx
	andq	$3, %rsi
	je	.LBB38_18
	movq	%rcx, %rdx
	.p2align	4
.LBB38_17:
	movzbl	(%rbx,%rdx), %edi
	movq	%rdi, (%rax,%rdx,8)
	incq	%rdx
	decq	%rsi
	jne	.LBB38_17
.LBB38_18:
	subq	%r14, %rcx
	cmpq	$-4, %rcx
	ja	.LBB38_20
	.p2align	4
.LBB38_19:
	movzbl	(%rbx,%rdx), %ecx
	movq	%rcx, (%rax,%rdx,8)
	movzbl	1(%rbx,%rdx), %ecx
	movq	%rcx, 8(%rax,%rdx,8)
	movzbl	2(%rbx,%rdx), %ecx
	movq	%rcx, 16(%rax,%rdx,8)
	movzbl	3(%rbx,%rdx), %ecx
	movq	%rcx, 24(%rax,%rdx,8)
	addq	$4, %rdx
	cmpq	%rdx, %r14
	jne	.LBB38_19
.LBB38_20:
	movq	%rbx, %rdi
	callq	free@PLT
	movq	%r15, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB38_6:
	cmpq	$16, %r14
	jae	.LBB38_8
	xorl	%ecx, %ecx
	jmp	.LBB38_12
.LBB38_8:
	movq	%r14, %rcx
	andq	%r12, %rcx
	xorl	%edx, %edx
	pxor	%xmm0, %xmm0
	.p2align	4
.LBB38_9:
	movdqu	(%rbx,%rdx), %xmm1
	movdqa	%xmm1, %xmm2
	punpcklbw	%xmm0, %xmm2
	movdqa	%xmm2, %xmm3
	punpcklwd	%xmm0, %xmm3
	movdqa	%xmm3, %xmm4
	punpckldq	%xmm0, %xmm4
	punpckhdq	%xmm0, %xmm3
	punpckhwd	%xmm0, %xmm2
	movdqa	%xmm2, %xmm5
	punpckldq	%xmm0, %xmm5
	punpckhdq	%xmm0, %xmm2
	punpckhbw	%xmm0, %xmm1
	movdqa	%xmm1, %xmm6
	punpcklwd	%xmm0, %xmm6
	movdqa	%xmm6, %xmm7
	punpckldq	%xmm0, %xmm7
	punpckhdq	%xmm0, %xmm6
	punpckhwd	%xmm0, %xmm1
	movdqa	%xmm1, %xmm8
	punpckldq	%xmm0, %xmm8
	punpckhdq	%xmm0, %xmm1
	movdqu	%xmm1, 112(%rax,%rdx,8)
	movdqu	%xmm8, 96(%rax,%rdx,8)
	movdqu	%xmm6, 80(%rax,%rdx,8)
	movdqu	%xmm7, 64(%rax,%rdx,8)
	movdqu	%xmm2, 48(%rax,%rdx,8)
	movdqu	%xmm5, 32(%rax,%rdx,8)
	movdqu	%xmm3, 16(%rax,%rdx,8)
	movdqu	%xmm4, (%rax,%rdx,8)
	addq	$16, %rdx
	cmpq	%rdx, %rcx
	jne	.LBB38_9
	cmpq	%rcx, %r14
	je	.LBB38_20
	testb	$12, %r14b
	je	.LBB38_15
.LBB38_12:
	movq	%rcx, %rdx
	addq	$12, %r12
	movq	%r12, %rcx
	andq	%r14, %rcx
	pxor	%xmm0, %xmm0
	.p2align	4
.LBB38_13:
	movd	(%rbx,%rdx), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	movdqa	%xmm1, %xmm2
	punpckldq	%xmm0, %xmm2
	punpckhdq	%xmm0, %xmm1
	movdqu	%xmm1, 16(%rax,%rdx,8)
	movdqu	%xmm2, (%rax,%rdx,8)
	addq	$4, %rdx
	cmpq	%rdx, %rcx
	jne	.LBB38_13
	cmpq	%rcx, %r14
	je	.LBB38_20
	jmp	.LBB38_15
.LBB38_21:
	leaq	.L.str.10(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line@PLT

	.section	.text.040,"ax"
	.globl	g_os_packet
	.p2align	4
g_os_packet:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	cmpq	$67108865, %rdi
	jae	.LBB39_10
	movq	%rdi, %r15
	cmpq	$1, %rdi
	adcq	$0, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB39_11
	movq	%rax, %rbx
	xorl	%r14d, %r14d
	.p2align	4
.LBB39_3:
	movq	%r15, %rsi
	subq	%r14, %rsi
	jle	.LBB39_6
	leaq	(%rbx,%r14), %rdi
	callq	gi_read_stdin@PLT
	testq	%rax, %rax
	js	.LBB39_12
	addq	%rax, %r14
	testq	%rax, %rax
	jne	.LBB39_3
.LBB39_6:
	movq	%rbx, %rdi
	movq	%r14, %rsi
	callq	gi_valid_utf8@PLT
	testl	%eax, %eax
	je	.LBB39_13
	xorl	%edi, %edi
	movq	%r14, %rsi
	callq	gi_sequence@PLT
	movq	%rax, %r15
	testq	%r14, %r14
	je	.LBB39_9
	movq	%r15, %rdi
	addq	$32, %rdi
	movq	%rbx, %rsi
	movq	%r14, %rdx
	callq	memcpy@PLT
.LBB39_9:
	movq	%rbx, %rdi
	callq	free@PLT
	movq	%r15, %rax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB39_12:
	leaq	.L.str.12(%rip), %rdi
	callq	fail
.LBB39_10:
	leaq	.L.str.1(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line@PLT
.LBB39_11:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT
.LBB39_13:
	leaq	.L.str.19(%rip), %rdi
	callq	fail

	.section	.text.041,"ax"
	.globl	g_os_line
	.p2align	4
g_os_line:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	movl	$8192, %edi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB40_4
	movq	%rax, %rbx
	xorl	%r14d, %r14d
	.p2align	4
.LBB40_2:
	leaq	(%rbx,%r14), %r15
	movl	$1, %esi
	movq	%r15, %rdi
	callq	gi_read_stdin@PLT
	testq	%rax, %rax
	js	.LBB40_3
	je	.LBB40_10
	cmpb	$10, (%r15)
	je	.LBB40_9
	incq	%r14
	cmpq	$8192, %r14
	jne	.LBB40_2
	movl	$8192, %r14d
	jmp	.LBB40_10
.LBB40_9:
	incq	%r14
.LBB40_10:
	movq	%rbx, %rdi
	movq	%r14, %rsi
	callq	gi_valid_utf8@PLT
	testl	%eax, %eax
	je	.LBB40_14
	xorl	%edi, %edi
	movq	%r14, %rsi
	callq	gi_sequence@PLT
	movq	%rax, %r15
	testq	%r14, %r14
	je	.LBB40_13
	movq	%r15, %rdi
	addq	$32, %rdi
	movq	%rbx, %rsi
	movq	%r14, %rdx
	callq	memcpy@PLT
.LBB40_13:
	movq	%rbx, %rdi
	callq	free@PLT
	movq	%r15, %rax
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB40_3:
	leaq	.L.str.12(%rip), %rdi
	callq	fail
.LBB40_4:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT
.LBB40_14:
	leaq	.L.str.19(%rip), %rdi
	callq	fail

	.section	.text.042,"ax"
	.globl	g_os_open_input
	.p2align	4
g_os_open_input:
	pushq	%r14
	pushq	%rbx
	pushq	%rax
	movq	%rdi, %r14
	callq	input_file
	movl	%eax, %ebx
	movq	%r14, %rdi
	callq	gi_drop@PLT
	movabsq	$9223372036854775807, %rax
	cmpq	%rax, last_input(%rip)
	je	.LBB41_3
	movl	$8232, %edi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB41_4
	movl	%ebx, 16(%rax)
	xorps	%xmm0, %xmm0
	movups	%xmm0, 24(%rax)
	movq	last_input(%rip), %rcx
	incq	%rcx
	movq	%rcx, last_input(%rip)
	movq	%rcx, 8(%rax)
	movq	inputs(%rip), %rdx
	movq	%rdx, (%rax)
	movq	%rax, inputs(%rip)
	movq	%rcx, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	retq
.LBB41_3:
	leaq	.L.str.10(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line@PLT
.LBB41_4:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT

	.section	.text.043,"ax"
	.globl	g_os_next_line
	.p2align	4
g_os_next_line:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$24, %rsp
	leaq	inputs(%rip), %r13
	.p2align	4
.LBB42_1:
	movq	(%r13), %r13
	testq	%r13, %r13
	je	.LBB42_29
	cmpq	%rdi, 8(%r13)
	jne	.LBB42_1
	leaq	40(%r13), %r14
	movq	$0, (%rsp)
	movq	$0, 8(%rsp)
	xorl	%r12d, %r12d
	jmp	.LBB42_4
	.p2align	4
.LBB42_16:
	movq	(%rsp), %rax
.LBB42_23:
	movq	%rax, (%rsp)
	addq	%rax, %r12
	movq	%r12, %rdi
	movq	16(%rsp), %rsi
	movq	%rbp, %rdx
	callq	memcpy@PLT
	movq	%rbx, %r12
	testq	%r15, %r15
	jne	.LBB42_24
.LBB42_4:
	movq	24(%r13), %rcx
	movq	32(%r13), %rax
	cmpq	%rax, %rcx
	jne	.LBB42_13
	movl	16(%r13), %ebx
	cmpl	$-2, %ebx
	jne	.LBB42_6
	movl	$8192, %esi
	movq	%r14, %rdi
	callq	gi_read_stdin@PLT
	testq	%rax, %rax
	js	.LBB42_8
.LBB42_10:
	testq	%rax, %rax
	je	.LBB42_11
	movq	$0, 24(%r13)
	movq	%rax, 32(%r13)
	xorl	%ecx, %ecx
.LBB42_13:
	leaq	(%r14,%rcx), %rbx
	subq	%rcx, %rax
	movq	%rbx, %rdi
	movl	$10, %esi
	movq	%rax, %rdx
	callq	memchr@PLT
	movq	%rax, %r15
	testq	%rax, %rax
	movq	%rbx, 16(%rsp)
	je	.LBB42_14
	movq	%r15, %rbp
	subq	%rbx, %rbp
	incq	%rbp
	addq	%rbp, 24(%r13)
	testq	%r12, %r12
	jne	.LBB42_15
	jmp	.LBB42_18
	.p2align	4
.LBB42_6:
	movl	$8192, %edx
	movl	%ebx, %edi
	movq	%r14, %rsi
	callq	read@PLT
	testq	%rax, %rax
	jns	.LBB42_10
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB42_6
	jmp	.LBB42_8
	.p2align	4
.LBB42_14:
	movq	32(%r13), %rax
	movq	%rax, %rbp
	subq	24(%r13), %rbp
	movq	%rax, 24(%r13)
.LBB42_15:
	leaq	(%r12,%rbp), %rbx
	cmpq	8(%rsp), %rbx
	jbe	.LBB42_16
	movq	%rbx, %rax
	shrq	$62, %rax
	jne	.LBB42_31
	leaq	(%rbx,%rbx), %rsi
	movq	(%rsp), %rdi
	movq	%rsi, 8(%rsp)
	callq	realloc@PLT
	testq	%rax, %rax
	jne	.LBB42_23
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT
.LBB42_18:
	movq	%rbx, %rdi
	movq	%rbp, %rsi
	callq	gi_valid_utf8@PLT
	testl	%eax, %eax
	je	.LBB42_30
	xorl	%edi, %edi
	movq	%rbp, %rsi
	callq	gi_sequence@PLT
	movq	%rax, %r14
	testq	%rbp, %rbp
	je	.LBB42_28
	movq	%r14, %rdi
	addq	$32, %rdi
	movq	%rbx, %rsi
	movq	%rbp, %rdx
	callq	memcpy@PLT
	jmp	.LBB42_28
.LBB42_11:
	movq	%r12, %rbx
.LBB42_24:
	movq	(%rsp), %rdi
	movq	%rbx, %rsi
	callq	gi_valid_utf8@PLT
	testl	%eax, %eax
	je	.LBB42_30
	xorl	%edi, %edi
	movq	%rbx, %rsi
	callq	gi_sequence@PLT
	movq	%rax, %r14
	testq	%rbx, %rbx
	movq	(%rsp), %r15
	je	.LBB42_27
	leaq	32(%r14), %rdi
	movq	%r15, %rsi
	movq	%rbx, %rdx
	callq	memcpy@PLT
.LBB42_27:
	movq	%r15, %rdi
	callq	free@PLT
.LBB42_28:
	movq	%r14, %rax
	addq	$24, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB42_8:
	leaq	.L.str.13(%rip), %rdi
	callq	fail
.LBB42_29:
	leaq	.L.str.21(%rip), %rdi
	callq	fail
.LBB42_31:
	leaq	.L.str.10(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line@PLT
.LBB42_30:
	leaq	.L.str.19(%rip), %rdi
	callq	fail

	.section	.text.044,"ax"
	.globl	g_os_close_input
	.p2align	4
g_os_close_input:
	pushq	%r14
	pushq	%rbx
	pushq	%rax
	leaq	inputs(%rip), %rbx
	.p2align	4
.LBB43_1:
	movq	%rbx, %rax
	movq	(%rbx), %rbx
	testq	%rbx, %rbx
	je	.LBB43_7
	cmpq	%rdi, 8(%rbx)
	jne	.LBB43_1
	movq	(%rbx), %rcx
	movq	%rcx, (%rax)
	movl	16(%rbx), %edi
	cmpl	$-2, %edi
	jne	.LBB43_5
	xorl	%r14d, %r14d
	jmp	.LBB43_6
.LBB43_5:
	callq	close@PLT
	movslq	%eax, %r14
.LBB43_6:
	movq	%rbx, %rdi
	callq	free@PLT
	movq	%r14, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	retq
.LBB43_7:
	leaq	.L.str.21(%rip), %rdi
	callq	fail

	.section	.text.045,"ax"
	.globl	g_os_mkdir
	.p2align	4
g_os_mkdir:
	pushq	%r15
	pushq	%r14
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	movq	%rdi, %rbx
	movq	16(%rdi), %r14
	leaq	32(%rdi), %r15
	movq	%r15, %rdi
	xorl	%esi, %esi
	movq	%r14, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB44_3
	leaq	1(%r14), %rax
	cmpq	$1, %rax
	movq	%r14, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB44_4
	movq	%rax, %r12
	movq	%rax, %rdi
	movq	%r15, %rsi
	movq	%r14, %rdx
	callq	memcpy@PLT
	movb	$0, (%r12,%r14)
	movq	%r12, %rdi
	movl	$448, %esi
	callq	mkdir@PLT
	xorl	%r14d, %r14d
	testl	%eax, %eax
	sete	%r14b
	movq	%r12, %rdi
	callq	free@PLT
	movq	%rbx, %rdi
	callq	gi_drop@PLT
	movq	%r14, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB44_3:
	leaq	.L.str.22(%rip), %rdi
	callq	fail
.LBB44_4:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT

	.section	.text.046,"ax"
	.globl	g_os_exists
	.p2align	4
g_os_exists:
	pushq	%r15
	pushq	%r14
	pushq	%r12
	pushq	%rbx
	subq	$152, %rsp
	movq	%rdi, %rbx
	movq	16(%rdi), %r14
	leaq	32(%rdi), %r12
	movq	%r12, %rdi
	xorl	%esi, %esi
	movq	%r14, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB45_3
	leaq	1(%r14), %rax
	cmpq	$1, %rax
	movq	%r14, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB45_4
	movq	%rax, %r15
	movq	%rax, %rdi
	movq	%r12, %rsi
	movq	%r14, %rdx
	callq	memcpy@PLT
	movb	$0, (%r15,%r14)
	leaq	8(%rsp), %rcx
	movl	$262, %edi
	movl	$-100, %esi
	movq	%r15, %rdx
	movl	$256, %r8d
	xorl	%eax, %eax
	callq	syscall@PLT
	xorl	%r14d, %r14d
	testl	%eax, %eax
	sete	%r14b
	movq	%r15, %rdi
	callq	free@PLT
	movq	%rbx, %rdi
	callq	gi_drop@PLT
	movq	%r14, %rax
	addq	$152, %rsp
	popq	%rbx
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB45_3:
	leaq	.L.str.22(%rip), %rdi
	callq	fail
.LBB45_4:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT

	.section	.text.047,"ax"
	.globl	g_os_same_file
	.p2align	4
g_os_same_file:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$296, %rsp
	movq	%rsi, %rbx
	movq	%rdi, %r14
	movq	16(%rdi), %r12
	leaq	32(%rdi), %r13
	movq	%r13, %rdi
	xorl	%esi, %esi
	movq	%r12, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB46_11
	leaq	1(%r12), %rax
	cmpq	$1, %rax
	movq	%r12, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB46_12
	movq	%rax, %r15
	movq	%rax, %rdi
	movq	%r13, %rsi
	movq	%r12, %rdx
	callq	memcpy@PLT
	movb	$0, (%r15,%r12)
	movq	16(%rbx), %r13
	leaq	32(%rbx), %rbp
	movq	%rbp, %rdi
	xorl	%esi, %esi
	movq	%r13, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB46_11
	leaq	1(%r13), %rax
	cmpq	$1, %rax
	movq	%r13, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB46_12
	movq	%rax, %r12
	movq	%rax, %rdi
	movq	%rbp, %rsi
	movq	%r13, %rdx
	callq	memcpy@PLT
	movb	$0, (%r12,%r13)
	xorl	%r13d, %r13d
	leaq	152(%rsp), %rcx
	movl	$262, %edi
	movl	$-100, %esi
	movq	%r15, %rdx
	xorl	%r8d, %r8d
	xorl	%eax, %eax
	callq	syscall@PLT
	testl	%eax, %eax
	jne	.LBB46_10
	cmpb	$0, (%r12)
	leaq	.L.str.6(%rip), %rax
	movq	%r12, %rdx
	cmoveq	%rax, %rdx
	leaq	8(%rsp), %rcx
	movl	$262, %edi
	movl	$-100, %esi
	xorl	%r8d, %r8d
	xorl	%eax, %eax
	callq	syscall@PLT
	testl	%eax, %eax
	je	.LBB46_9
	cmpb	$0, (%r12)
	je	.LBB46_8
	xorl	%r13d, %r13d
	jmp	.LBB46_10
.LBB46_9:
	movq	152(%rsp), %rax
	xorq	8(%rsp), %rax
	movq	16(%rsp), %rcx
	xorq	160(%rsp), %rcx
	xorl	%r13d, %r13d
	orq	%rax, %rcx
	sete	%r13b
.LBB46_10:
	movq	%r15, %rdi
	callq	free@PLT
	movq	%r12, %rdi
	callq	free@PLT
	movq	%r14, %rdi
	callq	gi_drop@PLT
	movq	%rbx, %rdi
	callq	gi_drop@PLT
	movq	%r13, %rax
	addq	$296, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB46_11:
	leaq	.L.str.22(%rip), %rdi
	callq	fail
.LBB46_12:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT
.LBB46_8:
	leaq	.L.str.23(%rip), %rdi
	callq	fail

	.section	.text.048,"ax"
	.globl	g_os_save
	.p2align	4
g_os_save:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	movq	%rdx, %r15
	movq	%rsi, %rbx
	movq	%rdi, %r14
	movq	16(%rdi), %r12
	leaq	32(%rdi), %rbp
	movq	%rbp, %rdi
	xorl	%esi, %esi
	movq	%r12, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB47_3
	leaq	1(%r12), %rax
	cmpq	$1, %rax
	movq	%r12, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB47_4
	movq	%rax, %r13
	movq	%rax, %rdi
	movq	%rbp, %rsi
	movq	%r12, %rdx
	callq	memcpy@PLT
	movb	$0, (%r13,%r12)
	leaq	32(%rbx), %rsi
	movq	16(%rbx), %rdx
	xorl	%ecx, %ecx
	testq	%r15, %r15
	setne	%cl
	movq	%r13, %rdi
	callq	save_file
	movl	%eax, %ebp
	movq	%r13, %rdi
	callq	free@PLT
	movq	%r14, %rdi
	callq	gi_drop@PLT
	movq	%rbx, %rdi
	callq	gi_drop@PLT
	movl	%ebp, %eax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB47_3:
	leaq	.L.str.22(%rip), %rdi
	callq	fail
.LBB47_4:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT

	.section	.text.049,"ax"
	.p2align	4
save_file:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$168, %rsp
	movl	%ecx, %r15d
	movq	%rdx, %r12
	movq	%rsi, %r13
	movq	%rdi, %r14
	leal	-3(%r15), %eax
	xorl	%esi, %esi
	cmpl	$2, %eax
	setb	%bpl
	xorl	%ebx, %ebx
	cmpl	$1, %ecx
	jne	.LBB48_1
	movq	%r14, %rdi
	callq	canonicalize_file_name@PLT
	xorl	%esi, %esi
	jmp	.LBB48_3
.LBB48_1:
	xorl	%eax, %eax
.LBB48_3:
	cmpl	$1, %r15d
	setne	%dl
	testq	%rax, %rax
	setne	%cl
	orb	%dl, %cl
	cmpb	$1, %cl
	jne	.LBB48_37
	movb	%bpl, %sil
	orl	$6, %esi
	shll	$6, %esi
	movl	%esi, 4(%rsp)
	testq	%rax, %rax
	cmovneq	%rax, %r14
	testb	$3, %r15b
	movq	%rax, 16(%rsp)
	je	.LBB48_8
	leaq	24(%rsp), %rcx
	movl	$262, %edi
	movl	$-100, %esi
	movq	%r14, %rdx
	movl	$256, %r8d
	xorl	%eax, %eax
	callq	syscall@PLT
	testl	%eax, %eax
	je	.LBB48_6
	cmpl	$1, %r15d
	je	.LBB48_17
	callq	__errno_location@PLT
	cmpl	$2, (%rax)
	jne	.LBB48_17
	jmp	.LBB48_8
.LBB48_6:
	movl	48(%rsp), %eax
	movl	%eax, %ecx
	andl	$61440, %ecx
	cmpl	$32768, %ecx
	setne	%cl
	testb	$-110, %al
	sete	%dl
	orb	%cl, %dl
	je	.LBB48_7
.LBB48_17:
	xorl	%ebx, %ebx
	jmp	.LBB48_36
.LBB48_7:
	andl	$511, %eax
	cmpl	$1, %r15d
	movl	4(%rsp), %ecx
	cmovel	%eax, %ecx
	movl	%ecx, 4(%rsp)
.LBB48_8:
	movq	%r14, %rdi
	callq	strlen@PLT
	testq	%rax, %rax
	je	.LBB48_12
	movq	%rax, %rbx
	.p2align	4
.LBB48_10:
	cmpb	$47, -1(%r14,%rbx)
	je	.LBB48_13
	decq	%rbx
	jne	.LBB48_10
.LBB48_12:
	xorl	%ebx, %ebx
.LBB48_13:
	leaq	17(%rbx), %rax
	cmpq	$1, %rax
	movq	%rbx, %rdi
	adcq	$17, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB48_14
	movq	%rax, %rbp
	movq	%rax, %rdi
	movq	%r14, %rsi
	movq	%rbx, %rdx
	callq	memcpy@PLT
	movq	%rbp, %rdi
	addq	%rbx, %rdi
	leaq	.L.str.24(%rip), %rsi
	movl	$17, %edx
	callq	memcpy@PLT
	movq	%rbp, 8(%rsp)
	movq	%rbp, %rdi
	callq	mkstemp@PLT
	testl	%eax, %eax
	js	.LBB48_19
	movl	%eax, %ebx
	jmp	.LBB48_21
	.p2align	4
.LBB48_23:
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	jne	.LBB48_27
.LBB48_21:
	movl	%ebx, %edi
	testq	%r12, %r12
	je	.LBB48_26
	movq	%r13, %rsi
	movq	%r12, %rdx
	callq	write@PLT
	testq	%rax, %rax
	js	.LBB48_23
	je	.LBB48_27
	addq	%rax, %r13
	subq	%rax, %r12
	jmp	.LBB48_21
.LBB48_26:
	movl	4(%rsp), %esi
	callq	fchmod@PLT
	testl	%eax, %eax
	je	.LBB48_30
.LBB48_27:
	movl	%ebx, %edi
	callq	close@PLT
	xorl	%ebx, %ebx
.LBB48_28:
	movq	8(%rsp), %r15
.LBB48_29:
	movq	%r15, %rdi
	callq	unlink@PLT
	jmp	.LBB48_35
.LBB48_19:
	xorl	%ebx, %ebx
	movq	8(%rsp), %r15
.LBB48_35:
	movq	%r15, %rdi
	callq	free@PLT
.LBB48_36:
	movq	16(%rsp), %rdi
	callq	free@PLT
.LBB48_37:
	movl	%ebx, %eax
	addq	$168, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB48_30:
	movl	%ebx, %edi
	callq	fsync@PLT
	movl	%eax, %r12d
	movl	%ebx, %edi
	callq	close@PLT
	xorl	%ebx, %ebx
	orl	%r12d, %eax
	jne	.LBB48_28
	testb	$3, %r15b
	je	.LBB48_32
	movq	8(%rsp), %r15
	movq	%r15, %rdi
	movq	%r14, %rsi
	callq	rename@PLT
	testl	%eax, %eax
	jne	.LBB48_29
	movl	$1, %ebx
	jmp	.LBB48_35
.LBB48_32:
	movq	8(%rsp), %r15
	movq	%r15, %rdi
	movq	%r14, %rsi
	callq	link@PLT
	xorl	%ebx, %ebx
	testl	%eax, %eax
	sete	%bl
	jmp	.LBB48_29
.LBB48_14:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT

	.section	.text.050,"ax"
	.globl	g_os_save_bytes
	.p2align	4
g_os_save_bytes:
	xorl	%edx, %edx
	jmp	save_bytes

	.section	.text.051,"ax"
	.p2align	4
save_bytes:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	movl	%edx, %ebx
	movq	%rsi, %r15
	movq	%rdi, %r14
	movq	16(%rdi), %r13
	leaq	32(%rdi), %rbp
	movq	%rbp, %rdi
	xorl	%esi, %esi
	movq	%r13, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB50_3
	leaq	1(%r13), %rax
	cmpq	$1, %rax
	movq	%r13, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB50_4
	movq	%rax, %r12
	movq	%rax, %rdi
	movq	%rbp, %rsi
	movq	%r13, %rdx
	callq	memcpy@PLT
	movb	$0, (%r12,%r13)
	movq	16(%r15), %r13
	movq	%r15, %rdi
	xorl	%esi, %esi
	movq	%r13, %rdx
	callq	pack
	movq	%rax, %rbp
	movq	%r15, %rdi
	callq	gi_drop@PLT
	movq	%r14, %rdi
	callq	gi_drop@PLT
	movq	%r12, %rdi
	movq	%rbp, %rsi
	movq	%r13, %rdx
	movl	%ebx, %ecx
	callq	save_file
	movl	%eax, %ebx
	movq	%rbp, %rdi
	callq	free@PLT
	movq	%r12, %rdi
	callq	free@PLT
	movl	%ebx, %eax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB50_3:
	leaq	.L.str.22(%rip), %rdi
	callq	fail
.LBB50_4:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT

	.section	.text.052,"ax"
	.globl	g_os_publish
	.p2align	4
g_os_publish:
	cmpq	$1, %rdx
	movl	$3, %edx
	sbbl	$0, %edx
	jmp	save_bytes

	.section	.text.053,"ax"
	.globl	g_os_copy_build
	.p2align	4
g_os_copy_build:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	movq	%rsi, %rbx
	movq	%rsp, %rdx
	movq	$-1, %rsi
	callq	binary_file
	movq	%rax, %r14
	movq	16(%rbx), %r15
	leaq	32(%rbx), %r12
	movq	%r12, %rdi
	xorl	%esi, %esi
	movq	%r15, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB52_3
	leaq	1(%r15), %rax
	cmpq	$1, %rax
	movq	%r15, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB52_4
	movq	%rax, %r13
	movq	%rax, %rdi
	movq	%r12, %rsi
	movq	%r15, %rdx
	callq	memcpy@PLT
	movb	$0, (%r13,%r15)
	movq	(%rsp), %rdx
	movq	%r13, %rdi
	movq	%r14, %rsi
	movl	$4, %ecx
	callq	save_file
	movl	%eax, %ebp
	movq	%r14, %rdi
	callq	free@PLT
	movq	%r13, %rdi
	callq	free@PLT
	movq	%rbx, %rdi
	callq	gi_drop@PLT
	movl	%ebp, %eax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB52_3:
	leaq	.L.str.22(%rip), %rdi
	callq	fail
.LBB52_4:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT

	.section	.text.054,"ax"
	.globl	g_os_temp
	.p2align	4
g_os_temp:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	leaq	.L.str.25(%rip), %rdi
	callq	getenv@PLT
	testq	%rax, %rax
	je	.LBB53_2
	movq	%rax, %r14
	cmpb	$47, (%rax)
	je	.LBB53_3
.LBB53_2:
	leaq	.L.str.26(%rip), %r14
.LBB53_3:
	movq	%r14, %rdi
	callq	strlen@PLT
	movq	%rax, %r15
	addq	$25, %rax
	cmpq	$1, %rax
	movq	%r15, %rdi
	adcq	$25, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB53_6
	movq	%rax, %rbx
	movq	%rax, %rdi
	movq	%r14, %rsi
	movq	%r15, %rdx
	callq	memcpy@PLT
	addq	%rbx, %r15
	leaq	.L.str.27(%rip), %rsi
	movl	$17, %edx
	movq	%r15, %rdi
	callq	memcpy@PLT
	movq	%rbx, %rdi
	callq	mkdtemp@PLT
	testq	%rax, %rax
	je	.LBB53_7
	movq	%rbx, %rdi
	callq	strlen@PLT
	movq	%rbx, %rdi
	addq	%rax, %rdi
	leaq	.L.str.28(%rip), %rsi
	movl	$9, %edx
	callq	memcpy@PLT
	movl	$16, %edi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB53_6
	movq	temporary(%rip), %rcx
	movq	%rcx, (%rax)
	movq	%rbx, 8(%rax)
	movq	%rax, temporary(%rip)
	movq	%rbx, %rdi
	callq	strlen@PLT
	movq	%rbx, %rdi
	movq	%rax, %rsi
	popq	%rbx
	popq	%r14
	popq	%r15
	jmp	gi_string@PLT
.LBB53_6:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT
.LBB53_7:
	movq	%rbx, %rdi
	callq	free@PLT
	leaq	.L.str.14(%rip), %rdi
	callq	fail

	.section	.text.055,"ax"
	.globl	gi_cleanup_temps
	.p2align	4
gi_cleanup_temps:
	pushq	%r14
	pushq	%rbx
	pushq	%rax
	jmp	.LBB54_1
	.p2align	4
.LBB54_7:
	movb	$0, -1(%r14,%rax)
	movq	%r14, %rdi
	callq	rmdir@PLT
.LBB54_8:
	movq	8(%rbx), %rdi
	callq	free@PLT
	movq	%rbx, %rdi
	callq	free@PLT
.LBB54_1:
	movq	temporary(%rip), %rbx
	testq	%rbx, %rbx
	je	.LBB54_9
	movq	(%rbx), %rax
	movq	%rax, temporary(%rip)
	movq	8(%rbx), %r14
	movq	%r14, %rdi
	callq	unlink@PLT
	testl	%eax, %eax
	je	.LBB54_4
	callq	__errno_location@PLT
	cmpl	$2, (%rax)
	jne	.LBB54_8
.LBB54_4:
	movq	%r14, %rdi
	callq	strlen@PLT
	testq	%rax, %rax
	je	.LBB54_8
	.p2align	4
.LBB54_6:
	cmpb	$47, -1(%r14,%rax)
	je	.LBB54_7
	decq	%rax
	jne	.LBB54_6
	jmp	.LBB54_8
.LBB54_9:
	addq	$8, %rsp
	popq	%rbx
	popq	%r14
	retq

	.section	.text.056,"ax"
	.globl	g_os_remove
	.p2align	4
g_os_remove:
	pushq	%r15
	pushq	%r14
	pushq	%r12
	pushq	%rbx
	pushq	%rax
	movq	%rdi, %rbx
	movq	16(%rdi), %r15
	leaq	32(%rdi), %r12
	movq	%r12, %rdi
	xorl	%esi, %esi
	movq	%r15, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB55_19
	leaq	1(%r15), %rax
	cmpq	$1, %rax
	movq	%r15, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB55_20
	movq	%rax, %r14
	movq	%rax, %rdi
	movq	%r12, %rsi
	movq	%r15, %rdx
	callq	memcpy@PLT
	movb	$0, (%r14,%r15)
	movq	temporary(%rip), %rax
	testq	%rax, %rax
	je	.LBB55_6
	leaq	temporary(%rip), %r12
	xorl	%r15d, %r15d
	.p2align	4
.LBB55_4:
	movq	8(%rax), %rdi
	movq	%r14, %rsi
	callq	strcmp@PLT
	movq	(%r12), %rcx
	testl	%eax, %eax
	je	.LBB55_7
	movq	(%rcx), %rax
	movq	%rcx, %r12
	testq	%rax, %rax
	jne	.LBB55_4
	jmp	.LBB55_18
.LBB55_7:
	testq	%rcx, %rcx
	je	.LBB55_6
	movq	%r14, %rdi
	callq	unlink@PLT
	testl	%eax, %eax
	je	.LBB55_10
	callq	__errno_location@PLT
	cmpl	$2, (%rax)
	jne	.LBB55_6
.LBB55_10:
	movq	%r14, %rdi
	callq	strlen@PLT
	xorl	%r15d, %r15d
	testq	%rax, %rax
	je	.LBB55_18
	.p2align	4
.LBB55_11:
	cmpb	$47, -1(%r14,%rax)
	je	.LBB55_15
	decq	%rax
	jne	.LBB55_11
	jmp	.LBB55_18
.LBB55_15:
	movb	$0, -1(%r14,%rax)
	movq	%r14, %rdi
	callq	rmdir@PLT
	testl	%eax, %eax
	je	.LBB55_17
.LBB55_6:
	xorl	%r15d, %r15d
.LBB55_18:
	movq	%r14, %rdi
	callq	free@PLT
	movq	%rbx, %rdi
	callq	gi_drop@PLT
	movq	%r15, %rax
	addq	$8, %rsp
	popq	%rbx
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB55_17:
	movq	(%r12), %r15
	movq	(%r15), %rax
	movq	%rax, (%r12)
	movq	8(%r15), %rdi
	callq	free@PLT
	movq	%r15, %rdi
	callq	free@PLT
	movl	$1, %r15d
	jmp	.LBB55_18
.LBB55_19:
	leaq	.L.str.22(%rip), %rdi
	callq	fail
.LBB55_20:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT

	.section	.text.057,"ax"
	.globl	g_os_run
	.p2align	4
g_os_run:
	pushq	%rax
	movq	$-1, (%rsp)
	xorl	%edx, %edx
	xorl	%ecx, %ecx
	xorl	%r8d, %r8d
	movq	$-1, %r9
	callq	execute
	popq	%rcx
	retq

	.section	.text.058,"ax"
	.p2align	4
execute:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$2376, %rsp
	movq	%r9, 72(%rsp)
	movq	%r8, %r14
	movq	%rcx, %rbx
	movq	%rdx, %r12
	movq	%rdi, %r15
	movq	$0, trial_peak(%rip)
	testq	%rdx, %rdx
	setne	%dl
	movq	%rsi, 120(%rsp)
	movq	16(%rsi), %r13
	testq	%rcx, %rcx
	sete	%al
	orb	%dl, %al
	cmpq	$256, %r13
	setb	%cl
	orb	%al, %cl
	movabsq	$2305843009213693950, %rax
	cmpq	%rax, %r13
	setb	%al
	andb	%cl, %al
	movq	$-1, %rbp
	cmpb	$1, %al
	jne	.LBB57_88
	movb	%dl, 20(%rsp)
	movq	%rbx, 112(%rsp)
	movq	%r12, 8(%rsp)
	leaq	16(,%r13,8), %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB57_89
	movq	%rax, %rbx
	movq	%r15, %rax
	movq	16(%r15), %r15
	movq	%rax, 64(%rsp)
	leaq	32(%rax), %r12
	movq	%r12, %rdi
	xorl	%esi, %esi
	movq	%r15, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB57_90
	movq	%r14, 104(%rsp)
	leaq	1(%r15), %rax
	cmpq	$1, %rax
	movq	%r15, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB57_89
	movq	%rax, %rbp
	movq	%rax, %rdi
	movq	%r12, %rsi
	movq	%r15, %rdx
	callq	memcpy@PLT
	movb	$0, (%rbp,%r15)
	movq	%rbp, (%rbx)
	testq	%r13, %r13
	je	.LBB57_9
	xorl	%r15d, %r15d
	.p2align	4
.LBB57_6:
	movq	120(%rsp), %rdi
	movq	%r15, %rsi
	callq	gi_at@PLT
	movq	%rax, %rbp
	movq	16(%rax), %r12
	addq	$32, %rbp
	movq	%rbp, %rdi
	xorl	%esi, %esi
	movq	%r12, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB57_90
	leaq	1(%r12), %rax
	cmpq	$1, %rax
	movq	%r12, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB57_89
	movq	%rax, %r14
	movq	%rax, %rdi
	movq	%rbp, %rsi
	movq	%r12, %rdx
	callq	memcpy@PLT
	movb	$0, (%r14,%r12)
	movq	%r14, 8(%rbx,%r15,8)
	incq	%r15
	cmpq	%r15, %r13
	jne	.LBB57_6
.LBB57_9:
	movq	$0, 8(%rbx,%r13,8)
	movq	8(%rsp), %r12
	testq	%r12, %r12
	je	.LBB57_15
	movq	16(%r12), %r15
	testq	%r15, %r15
	je	.LBB57_15
	addq	$32, %r12
	movq	%r12, %rdi
	xorl	%esi, %esi
	movq	%r15, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB57_90
	leaq	1(%r15), %rax
	cmpq	$1, %rax
	movq	%r15, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB57_89
	movq	%rax, %r14
	movq	%rax, %rdi
	movq	%r12, %rsi
	movq	%r15, %rdx
	callq	memcpy@PLT
	movb	$0, (%r14,%r15)
	movq	8(%rsp), %r12
	jmp	.LBB57_16
.LBB57_15:
	xorl	%r14d, %r14d
.LBB57_16:
	movq	112(%rsp), %rax
	testq	%rax, %rax
	je	.LBB57_20
	movq	16(%rax), %r15
	leaq	32(%rax), %r12
	movq	%r12, %rdi
	xorl	%esi, %esi
	movq	%r15, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB57_90
	leaq	1(%r15), %rax
	cmpq	$1, %rax
	movq	%r15, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB57_89
	movq	%rax, %rbp
	movq	%rax, %rdi
	movq	%r12, %rsi
	movq	%r15, %rdx
	callq	memcpy@PLT
	movb	$0, (%rbp,%r15)
	movq	8(%rsp), %r12
	jmp	.LBB57_21
.LBB57_20:
	xorl	%ebp, %ebp
.LBB57_21:
	movq	%rbp, 24(%rsp)
	movq	104(%rsp), %rax
	testq	%rax, %rax
	movq	%r14, 88(%rsp)
	je	.LBB57_25
	movq	16(%rax), %r15
	leaq	32(%rax), %r12
	movq	%r12, %rdi
	xorl	%esi, %esi
	movq	%r15, %rdx
	callq	memchr@PLT
	testq	%rax, %rax
	jne	.LBB57_90
	leaq	1(%r15), %rax
	cmpq	$1, %rax
	movq	%r15, %rdi
	adcq	$1, %rdi
	callq	malloc@PLT
	testq	%rax, %rax
	je	.LBB57_89
	movq	%rax, %r14
	movq	%rax, %rdi
	movq	%r12, %rsi
	movq	%r15, %rdx
	callq	memcpy@PLT
	movq	%r14, 56(%rsp)
	movb	$0, (%r14,%r15)
	movq	8(%rsp), %r12
	jmp	.LBB57_26
.LBB57_25:
	movq	$0, 56(%rsp)
.LBB57_26:
	leaq	40(%rsp), %rdi
	movl	$524288, %esi
	callq	pipe2@PLT
	movq	$-1, %rbp
	testl	%eax, %eax
	movq	64(%rsp), %r15
	jne	.LBB57_85
	callq	fork@PLT
	testl	%eax, %eax
	je	.LBB57_92
	movl	%eax, %r15d
	movl	44(%rsp), %edi
	callq	close@PLT
	movl	40(%rsp), %ebp
	testl	%r15d, %r15d
	js	.LBB57_31
	cmpl	$-2, %ebp
	jne	.LBB57_32
	leaq	7(%rsp), %rdi
	movl	$1, %esi
	callq	gi_read_stdin@PLT
	movq	%rax, 48(%rsp)
	jmp	.LBB57_37
.LBB57_31:
	movl	%ebp, %edi
	callq	close@PLT
	movq	$-1, %rbp
	jmp	.LBB57_84
.LBB57_32:
	leaq	7(%rsp), %r12
	.p2align	4
.LBB57_33:
	movl	$1, %edx
	movl	%ebp, %edi
	movq	%r12, %rsi
	callq	read@PLT
	testq	%rax, %rax
	jns	.LBB57_36
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB57_33
	movl	$1, %eax
.LBB57_36:
	movq	%rax, 48(%rsp)
	movq	8(%rsp), %r12
.LBB57_37:
	movl	40(%rsp), %edi
	callq	close@PLT
	cmpq	$0, 72(%rsp)
	js	.LBB57_40
	leaq	320(%rsp), %rsi
	movl	$1, %edi
	callq	clock_gettime@PLT
	testl	%eax, %eax
	jne	.LBB57_91
	imulq	$-1000000000, 320(%rsp), %rax
	subq	328(%rsp), %rax
	movq	%rax, 80(%rsp)
	jmp	.LBB57_41
.LBB57_40:
	movq	$0, 80(%rsp)
.LBB57_41:
	movq	24(%rsp), %rcx
	movq	2432(%rsp), %r14
	testq	%r12, %r12
	sete	%al
	testq	%rcx, %rcx
	setne	%cl
	andb	%al, %cl
	movzbl	%cl, %eax
	movl	%eax, 20(%rsp)
	movl	$3435973837, %r12d
	jmp	.LBB57_43
	.p2align	4
.LBB57_42:
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	jne	.LBB57_79
.LBB57_43:
	movl	%r15d, %edi
	leaq	36(%rsp), %rsi
	movl	20(%rsp), %edx
	leaq	176(%rsp), %rcx
	callq	wait4@PLT
	testl	%eax, %eax
	js	.LBB57_42
	cmpl	%r15d, %eax
	je	.LBB57_76
	movq	$-2, %rbp
	cmpl	$0, cancelled(%rip)
	jne	.LBB57_81
	cmpq	$0, 72(%rsp)
	js	.LBB57_49
	movl	$1, %edi
	leaq	320(%rsp), %rsi
	callq	clock_gettime@PLT
	testl	%eax, %eax
	jne	.LBB57_91
	imulq	$1000000000, 320(%rsp), %rax
	movq	328(%rsp), %rcx
	addq	80(%rsp), %rcx
	addq	%rax, %rcx
	cmpq	72(%rsp), %rcx
	jge	.LBB57_81
.LBB57_49:
	testq	%r14, %r14
	js	.LBB57_67
	movl	$6, %edx
	leaq	128(%rsp), %rdi
	leaq	.L.str.30(%rip), %rsi
	callq	memcpy@PLT
	movl	$1, %ecx
	cmpl	$10, %r15d
	jb	.LBB57_53
	movl	$1, %ecx
	.p2align	4
.LBB57_52:
	addl	%ecx, %ecx
	leal	(%rcx,%rcx,4), %ecx
	movl	%r15d, %eax
	xorl	%edx, %edx
	divl	%ecx
	cmpl	$9, %eax
	ja	.LBB57_52
.LBB57_53:
	leaq	134(%rsp), %rdi
	leaq	320(%rsp), %r14
	.p2align	4
.LBB57_54:
	movl	%r15d, %eax
	xorl	%edx, %edx
	divl	%ecx
	movq	%rax, %rdx
	imulq	%r12, %rdx
	shrq	$35, %rdx
	addl	%edx, %edx
	leal	(%rdx,%rdx,4), %edx
	subl	%edx, %eax
	orb	$48, %al
	movb	%al, (%rdi)
	movl	%ecx, %eax
	imulq	%r12, %rax
	shrq	$35, %rax
	incq	%rdi
	cmpl	$9, %ecx
	movl	%eax, %ecx
	ja	.LBB57_54
	movl	$8, %edx
	leaq	.L.str.31(%rip), %rsi
	callq	memcpy@PLT
	leaq	128(%rsp), %rdi
	movl	$524288, %esi
	xorl	%eax, %eax
	callq	open@PLT
	movl	%eax, %ebp
	movq	$-1, %rax
	testl	%ebp, %ebp
	js	.LBB57_66
	.p2align	4
.LBB57_56:
	movl	$2048, %edx
	movl	%ebp, %edi
	movq	%r14, %rsi
	callq	read@PLT
	testq	%rax, %rax
	jns	.LBB57_59
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB57_56
	movl	%ebp, %edi
	callq	close@PLT
	jmp	.LBB57_65
.LBB57_59:
	movl	%ebp, %edi
	movq	%rax, 96(%rsp)
	callq	close@PLT
	movq	96(%rsp), %rcx
	cmpq	$8, %rcx
	jb	.LBB57_65
	movq	$-7, %r14
	leaq	321(%rsp), %rbp
	jmp	.LBB57_62
	.p2align	4
.LBB57_61:
	decq	%r14
	incq	%rbp
	movq	%rcx, %rax
	addq	%r14, %rax
	je	.LBB57_65
.LBB57_62:
	cmpb	$10, -1(%rbp)
	jne	.LBB57_61
	movl	$6, %edx
	movq	%rbp, %rdi
	leaq	.L.str.32(%rip), %rsi
	callq	memcmp@PLT
	movq	96(%rsp), %rcx
	testl	%eax, %eax
	jne	.LBB57_61
	negq	%r14
	cmpq	%rcx, %r14
	jl	.LBB57_69
	jmp	.LBB57_71
	.p2align	4
.LBB57_65:
	movq	$-1, %rax
.LBB57_66:
	movq	2432(%rsp), %r14
	cmpq	%r14, %rax
	jge	.LBB57_80
.LBB57_67:
	movl	$250, %edi
	callq	usleep@PLT
	jmp	.LBB57_43
	.p2align	4
.LBB57_68:
	incq	%r14
	movl	$0, %eax
	cmpq	%r14, %rcx
	je	.LBB57_66
.LBB57_69:
	movzbl	320(%rsp,%r14), %eax
	cmpl	$32, %eax
	je	.LBB57_68
	cmpl	$9, %eax
	je	.LBB57_68
.LBB57_71:
	xorl	%eax, %eax
	cmpq	%rcx, %r14
	jge	.LBB57_66
.LBB57_72:
	movq	%rax, %rsi
	movzbl	320(%rsp,%r14), %eax
	leal	-48(%rax), %edx
	cmpb	$9, %dl
	ja	.LBB57_75
	leaq	(%rsi,%rsi,4), %rdx
	incq	%r14
	leaq	(%rax,%rdx,2), %rax
	addq	$-48, %rax
	cmpq	%r14, %rcx
	jne	.LBB57_72
	shlq	$10, %rax
	jmp	.LBB57_66
.LBB57_75:
	movq	%rsi, %rax
	shlq	$10, %rax
	jmp	.LBB57_66
.LBB57_76:
	movq	$-1, %rbp
	cmpq	$0, 48(%rsp)
	movq	8(%rsp), %r12
	jne	.LBB57_84
	movq	208(%rsp), %rax
	shlq	$10, %rax
	movq	%rax, trial_peak(%rip)
	testq	%r14, %r14
	sets	%cl
	cmpq	%r14, %rax
	setl	%al
	orb	%cl, %al
	movq	$-3, %rbp
	cmpb	$1, %al
	jne	.LBB57_84
	movl	36(%rsp), %eax
	movzbl	%ah, %ebp
	andl	$127, %eax
	leal	128(%rax), %ecx
	testl	%eax, %eax
	cmovnel	%ecx, %ebp
	jmp	.LBB57_84
.LBB57_79:
	movq	$-1, %rbp
	movq	8(%rsp), %r12
	jmp	.LBB57_84
.LBB57_80:
	movq	$-3, %rbp
.LBB57_81:
	movl	%r15d, %edi
	movl	$9, %esi
	callq	kill@PLT
	leaq	36(%rsp), %r14
	movq	8(%rsp), %r12
	.p2align	4
.LBB57_82:
	movl	%r15d, %edi
	movq	%r14, %rsi
	xorl	%edx, %edx
	xorl	%ecx, %ecx
	callq	wait4@PLT
	testl	%eax, %eax
	jns	.LBB57_84
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB57_82
.LBB57_84:
	movq	64(%rsp), %r15
.LBB57_85:
	movq	88(%rsp), %rdi
	callq	free@PLT
	movq	24(%rsp), %rdi
	callq	free@PLT
	movq	56(%rsp), %rdi
	callq	free@PLT
	incq	%r13
	xorl	%r14d, %r14d
	.p2align	4
.LBB57_86:
	movq	(%rbx,%r14,8), %rdi
	callq	free@PLT
	incq	%r14
	cmpq	%r14, %r13
	jne	.LBB57_86
	movq	%rbx, %rdi
	callq	free@PLT
	movq	104(%rsp), %r14
	movq	112(%rsp), %rbx
.LBB57_88:
	movq	%r15, %rdi
	callq	gi_drop@PLT
	movq	120(%rsp), %rdi
	callq	gi_drop@PLT
	movq	%r12, %rdi
	callq	gi_drop@PLT
	movq	%rbx, %rdi
	callq	gi_drop@PLT
	movq	%r14, %rdi
	callq	gi_drop@PLT
	movq	%rbp, %rax
	addq	$2376, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq
.LBB57_89:
	leaq	.L.str.11(%rip), %rdi
	movl	$12, %esi
	callq	gi_fault_line@PLT
.LBB57_90:
	leaq	.L.str.22(%rip), %rdi
	callq	fail
.LBB57_91:
	leaq	.L.str.5(%rip), %rdi
	callq	fail
.LBB57_92:
	movl	40(%rsp), %edi
	callq	close@PLT
	cmpq	$0, 24(%rsp)
	leaq	.L.str.8(%rip), %rdi
	movq	88(%rsp), %rax
	cmoveq	%rax, %rdi
	testq	%r12, %r12
	cmovneq	%rax, %rdi
	testq	%rdi, %rdi
	je	.LBB57_94
	xorl	%esi, %esi
	xorl	%edx, %edx
	callq	redirect
	testl	%eax, %eax
	je	.LBB57_98
.LBB57_94:
	cmpq	$0, 24(%rsp)
	je	.LBB57_97
	xorl	%edx, %edx
	movzbl	20(%rsp), %eax
	movb	%al, %dl
	movq	24(%rsp), %rdi
	movl	$1, %esi
	movl	%edx, %ebp
	callq	redirect
	testl	%eax, %eax
	je	.LBB57_98
	movq	56(%rsp), %rdi
	movl	$2, %esi
	movl	%ebp, %edx
	callq	redirect
	testl	%eax, %eax
	je	.LBB57_98
.LBB57_97:
	movq	(%rbx), %rdi
	movq	%rbx, %rsi
	callq	execv@PLT
.LBB57_98:
	leaq	.L.str.29(%rip), %rbx
.LBB57_99:
	movl	44(%rsp), %edi
	movl	$1, %edx
	movq	%rbx, %rsi
	callq	write@PLT
	testq	%rax, %rax
	jns	.LBB57_101
	callq	__errno_location@PLT
	cmpl	$4, (%rax)
	je	.LBB57_99
.LBB57_101:
	movl	$127, %edi
	callq	_exit@PLT

	.section	.text.059,"ax"
	.globl	g_os_run_capture
	.p2align	4
g_os_run_capture:
	pushq	%rax
	movq	$-1, (%rsp)
	movq	$-1, %r9
	callq	execute
	popq	%rcx
	retq

	.section	.text.060,"ax"
	.globl	g_os_trial
	.p2align	4
g_os_trial:
	pushq	%rax
	movq	%r8, %rax
	movq	%rcx, %r8
	movq	%rdx, %rcx
	movq	%r9, (%rsp)
	xorl	%edx, %edx
	movq	%rax, %r9
	callq	execute
	popq	%rcx
	retq

	.section	.text.061,"ax"
	.p2align	4
sha_block:
	pushq	%rbp
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	subq	$184, %rsp
	xorl	%eax, %eax
	.p2align	4
.LBB60_1:
	movl	(%rsi,%rax,4), %ecx
	bswapl	%ecx
	movl	%ecx, -80(%rsp,%rax,4)
	incq	%rax
	cmpq	$16, %rax
	jne	.LBB60_1
	movl	$16, %eax
	movl	-80(%rsp), %edx
	.p2align	4
.LBB60_3:
	movl	-140(%rsp,%rax,4), %ecx
	movl	-88(%rsp,%rax,4), %esi
	movl	%ecx, %r8d
	roll	$25, %r8d
	movl	%ecx, %r9d
	roll	$14, %r9d
	xorl	%r8d, %r9d
	movl	%ecx, %r8d
	shrl	$3, %r8d
	xorl	%r9d, %r8d
	addl	%edx, %r8d
	movl	%esi, %edx
	roll	$15, %edx
	movl	%esi, %r9d
	roll	$13, %r9d
	xorl	%edx, %r9d
	shrl	$10, %esi
	xorl	%r9d, %esi
	addl	-108(%rsp,%rax,4), %r8d
	addl	%esi, %r8d
	movl	%r8d, -80(%rsp,%rax,4)
	incq	%rax
	movl	%ecx, %edx
	cmpq	$64, %rax
	jne	.LBB60_3
	movl	(%rdi), %r12d
	movl	4(%rdi), %r10d
	movl	8(%rdi), %ecx
	movl	12(%rdi), %r9d
	movl	16(%rdi), %edx
	movl	20(%rdi), %ebp
	movl	24(%rdi), %ebx
	movq	%rdi, -88(%rsp)
	movl	28(%rdi), %esi
	xorl	%r14d, %r14d
	leaq	sha_block.k(%rip), %rdi
	movl	%r12d, -120(%rsp)
	movl	%r10d, -116(%rsp)
	movl	%esi, -92(%rsp)
	movl	%ebx, -96(%rsp)
	movl	%ebp, -100(%rsp)
	movl	%edx, -104(%rsp)
	movl	%r9d, -108(%rsp)
	movl	%ecx, -112(%rsp)
	.p2align	4
.LBB60_5:
	movl	%ecx, %r8d
	movl	%edx, %r11d
	movl	%ebp, %r13d
	roll	$26, %edx
	movl	%ebx, %r15d
	movl	%r11d, %ebx
	roll	$21, %ebx
	movl	%r10d, %ecx
	movl	%r11d, %ebp
	roll	$7, %ebp
	movl	%r12d, %r10d
	roll	$30, %r12d
	xorl	%edx, %ebx
	movl	%r10d, %edx
	roll	$19, %edx
	xorl	%ebx, %ebp
	movl	%r10d, %ebx
	roll	$10, %ebx
	xorl	%r12d, %edx
	xorl	%edx, %ebx
	movl	%r13d, %eax
	xorl	%r15d, %eax
	andl	%r11d, %eax
	xorl	%r15d, %eax
	addl	%esi, %eax
	addl	%ebp, %eax
	addl	(%r14,%rdi), %eax
	addl	-80(%rsp,%r14), %eax
	movl	%ecx, %edx
	xorl	%r8d, %edx
	andl	%r10d, %edx
	movl	%ecx, %r12d
	andl	%r8d, %r12d
	xorl	%edx, %r12d
	addl	%ebx, %r12d
	movl	%r9d, %edx
	addl	%eax, %edx
	addl	%eax, %r12d
	addq	$4, %r14
	movl	%r15d, %esi
	movl	%r13d, %ebx
	movl	%r11d, %ebp
	movl	%r8d, %r9d
	cmpq	$256, %r14
	jne	.LBB60_5
	addl	-120(%rsp), %r12d
	movq	-88(%rsp), %rax
	movl	%r12d, (%rax)
	addl	-116(%rsp), %r10d
	movl	%r10d, 4(%rax)
	addl	-112(%rsp), %ecx
	movl	%ecx, 8(%rax)
	addl	-108(%rsp), %r8d
	movl	%r8d, 12(%rax)
	addl	-104(%rsp), %edx
	movl	%edx, 16(%rax)
	addl	-100(%rsp), %r11d
	movl	%r11d, 20(%rax)
	addl	-96(%rsp), %r13d
	movl	%r13d, 24(%rax)
	addl	-92(%rsp), %r15d
	movl	%r15d, 28(%rax)
	addq	$184, %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	retq

	.section	.rodata.062,"a"
	.p2align	4
g_os_sha.digits:
	.asciz	"0123456789abcdef"

	.section	.rodata.063,"a"
.L.str:
	.asciz	"Utf8Boundary\n"
.L.str.1:
	.asciz	"Bounds\n"

	.section	.bss.064,"aw",@nobits
	.p2align	3
context:
	.quad	0

	.section	.rodata.065,"a"
.L.str.2:
	.zero	1
.L.str.3:
	.asciz	"WriteError\n"

	.section	.bss.066,"aw",@nobits
	.p2align	2
cancelled:
	.long	0

	.section	.rodata.067,"a"
.L.str.4:
	.asciz	"linux-x64"
.L.str.5:
	.asciz	"ClockError  Cannot read monotonic time."
.L.str.6:
	.asciz	"/proc/self/exe"
.L.str.7:
	.asciz	"WorkerError  Cannot start worker."

	.section	.bss.068,"aw",@nobits
	.p2align	3
temporary:
	.quad	0

	.section	.bss.069,"aw",@nobits
	.p2align	3
child_status:
	.quad	0

	.section	.bss.070,"aw",@nobits
	.p2align	3
measurements:
	.quad	0

	.section	.rodata.071,"a"
.L.str.8:
	.asciz	"/dev/null"

	.section	.bss.072,"aw",@nobits
	.p2align	3
trial_peak:
	.quad	0

	.section	.rodata.073,"a"
.L.str.9:
	.asciz	"x86-64"
.L.str.10:
	.asciz	"Overflow\n"
.L.str.11:
	.asciz	"OutOfMemory\n"
.L.str.12:
	.asciz	"FileError  Cannot read input."

	.section	.bss.074,"aw",@nobits
	.p2align	3
last_input:
	.quad	0

	.section	.bss.075,"aw",@nobits
	.p2align	3
inputs:
	.quad	0

	.section	.rodata.076,"a"
.L.str.13:
	.asciz	"DriverRead  Cannot read driver input."
.L.str.14:
	.asciz	"FileError  Cannot create a private temporary directory."

	.section	.rodata.077,"a"
	.p2align	4
.L__const.sha256.state:
	.long	1779033703
	.long	3144134277
	.long	1013904242
	.long	2773480762
	.long	1359893119
	.long	2600822924
	.long	528734635
	.long	1541459225

	.section	.rodata.078,"a"
	.p2align	4
sha_block.k:
	.long	1116352408
	.long	1899447441
	.long	3049323471
	.long	3921009573
	.long	961987163
	.long	1508970993
	.long	2453635748
	.long	2870763221
	.long	3624381080
	.long	310598401
	.long	607225278
	.long	1426881987
	.long	1925078388
	.long	2162078206
	.long	2614888103
	.long	3248222580
	.long	3835390401
	.long	4022224774
	.long	264347078
	.long	604807628
	.long	770255983
	.long	1249150122
	.long	1555081692
	.long	1996064986
	.long	2554220882
	.long	2821834349
	.long	2952996808
	.long	3210313671
	.long	3336571891
	.long	3584528711
	.long	113926993
	.long	338241895
	.long	666307205
	.long	773529912
	.long	1294757372
	.long	1396182291
	.long	1695183700
	.long	1986661051
	.long	2177026350
	.long	2456956037
	.long	2730485921
	.long	2820302411
	.long	3259730800
	.long	3345764771
	.long	3516065817
	.long	3600352804
	.long	4094571909
	.long	275423344
	.long	430227734
	.long	506948616
	.long	659060556
	.long	883997877
	.long	958139571
	.long	1322822218
	.long	1537002063
	.long	1747873779
	.long	1955562222
	.long	2024104815
	.long	2227730452
	.long	2361852424
	.long	2428436474
	.long	2756734187
	.long	3204031479
	.long	3329325298

	.section	.rodata.079,"a"
.L.str.15:
	.asciz	"Linux x64"
.L.str.16:
	.asciz	" x64"
.L.str.17:
	.asciz	"Linux "
.L.str.18:
	.asciz	"FileError  Cannot read "
.L.str.19:
	.asciz	"FileError  stream did not contain valid UTF-8"
.L.str.20:
	.asciz	"FileError  Cannot read binary file "
.L.str.21:
	.asciz	"DriverRead  Invalid input handle."
.L.str.22:
	.asciz	"FileError  Embedded NUL in path or argument."
.L.str.23:
	.asciz	"FileError  Cannot identify the running compiler via /proc/self/exe."
.L.str.24:
	.asciz	".hellfire.XXXXXX"
.L.str.25:
	.asciz	"TMPDIR"
.L.str.26:
	.asciz	"/tmp"
.L.str.27:
	.asciz	"/hellfire.XXXXXX"
.L.str.28:
	.asciz	"/program"
.L.str.29:
	.asciz	"!"
.L.str.30:
	.asciz	"/proc/"
.L.str.31:
	.asciz	"/status"
.L.str.32:
	.asciz	"VmHWM:"
