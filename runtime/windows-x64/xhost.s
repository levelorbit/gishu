	.section	.text$000,"xr"
	.globl	g_os_sha
	.p2align	4
g_os_sha:
	.seh_proc	g_os_sha
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$128, %rsp
	.seh_stackalloc	128
	.seh_endprologue
	movq	%rcx, %rsi
	movq	16(%rcx), %rdx
	addq	$32, %rcx
	leaq	32(%rsp), %r8
	callq	sha256
	movq	%rsi, %rcx
	callq	gi_drop
	xorl	%eax, %eax
	leaq	suffix.digits(%rip), %rcx
	.p2align	4
.LBB0_1:
	movzbl	32(%rsp,%rax), %edx
	movl	%edx, %r8d
	shrl	$4, %r8d
	movzbl	(%r8,%rcx), %r8d
	movb	%r8b, 64(%rsp,%rax,2)
	andl	$15, %edx
	movzbl	(%rdx,%rcx), %edx
	movb	%dl, 65(%rsp,%rax,2)
	incq	%rax
	cmpq	$32, %rax
	jne	.LBB0_1
	leaq	64(%rsp), %rcx
	movl	$64, %edx
	callq	gi_string
	nop
	addq	$128, %rsp
	popq	%rsi
	retq
	.seh_endproc

	.section	.rdata$001,"dr"
	.p2align	4
.Lconst0:
	.short	255
	.short	0
	.short	255
	.short	0
	.short	255
	.short	0
	.short	255
	.short	0

	.section	.text$002,"xr"
	.p2align	4
sha256:
	.seh_proc	sha256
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
	subq	$192, %rsp
	.seh_stackalloc	192
	.seh_endprologue
	movaps	__const.sha256.state+16(%rip), %xmm0
	movaps	%xmm0, 48(%rsp)
	movaps	__const.sha256.state(%rip), %xmm0
	movaps	%xmm0, 32(%rsp)
	movq	%rdx, %rax
	shrq	$61, %rax
	jne	.LBB1_10
	movq	%r8, %rsi
	movq	%rdx, %rdi
	movq	%rcx, %r14
	cmpq	$64, %rdx
	jb	.LBB1_2
	leaq	32(%rsp), %r15
	movq	%rdi, %rbx
	.p2align	4
.LBB1_4:
	movq	%r15, %rcx
	movq	%r14, %rdx
	callq	sha_block
	addq	$64, %r14
	addq	$-64, %rbx
	cmpq	$63, %rbx
	ja	.LBB1_4
	jmp	.LBB1_5
.LBB1_2:
	movq	%rdi, %rbx
.LBB1_5:
	xorps	%xmm0, %xmm0
	movaps	%xmm0, 176(%rsp)
	movaps	%xmm0, 160(%rsp)
	movaps	%xmm0, 144(%rsp)
	movaps	%xmm0, 128(%rsp)
	movaps	%xmm0, 112(%rsp)
	movaps	%xmm0, 96(%rsp)
	movaps	%xmm0, 80(%rsp)
	movaps	%xmm0, 64(%rsp)
	testq	%rbx, %rbx
	je	.LBB1_7
	leaq	64(%rsp), %rcx
	movq	%r14, %rdx
	movq	%rbx, %r8
	callq	memcpy
.LBB1_7:
	movb	$-128, 64(%rsp,%rbx)
	xorl	%eax, %eax
	cmpq	$56, %rbx
	setae	%al
	shll	$6, %eax
	leal	(,%rdi,8), %ecx
	movb	%cl, 127(%rsp,%rax)
	movl	%edi, %ecx
	shrl	$5, %ecx
	movb	%cl, 126(%rsp,%rax)
	movl	%edi, %ecx
	shrl	$13, %ecx
	movb	%cl, 125(%rsp,%rax)
	movl	%edi, %ecx
	shrl	$21, %ecx
	movb	%cl, 124(%rsp,%rax)
	movq	%rdi, %rcx
	shrq	$29, %rcx
	movb	%cl, 123(%rsp,%rax)
	movq	%rdi, %rcx
	shrq	$37, %rcx
	movb	%cl, 122(%rsp,%rax)
	movq	%rdi, %rcx
	shrq	$45, %rcx
	movb	%cl, 121(%rsp,%rax)
	shrq	$53, %rdi
	movb	%dil, 120(%rsp,%rax)
	leaq	32(%rsp), %rcx
	leaq	64(%rsp), %rdx
	callq	sha_block
	cmpq	$56, %rbx
	jb	.LBB1_9
	leaq	128(%rsp), %rdx
	leaq	32(%rsp), %rcx
	callq	sha_block
.LBB1_9:
	movd	32(%rsp), %xmm0
	pshufd	$0, %xmm0, %xmm1
	movdqa	%xmm1, %xmm0
	psrld	$8, %xmm0
	punpckhqdq	%xmm1, %xmm0
	movdqa	%xmm1, %xmm2
	psrld	$16, %xmm2
	psrld	$24, %xmm1
	punpcklqdq	%xmm2, %xmm1
	shufps	$204, %xmm0, %xmm1
	movaps	.Lconst0(%rip), %xmm0
	andps	%xmm0, %xmm1
	packuswb	%xmm1, %xmm1
	packuswb	%xmm1, %xmm1
	movd	%xmm1, (%rsi)
	movd	36(%rsp), %xmm1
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
	movd	%xmm1, 4(%rsi)
	movd	40(%rsp), %xmm1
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
	movd	%xmm1, 8(%rsi)
	movd	44(%rsp), %xmm1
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
	movd	%xmm1, 12(%rsi)
	movd	48(%rsp), %xmm1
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
	movd	%xmm1, 16(%rsi)
	movd	52(%rsp), %xmm1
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
	movd	%xmm1, 20(%rsi)
	movd	56(%rsp), %xmm1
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
	movd	%xmm1, 24(%rsi)
	movd	60(%rsp), %xmm1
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
	movd	%xmm1, 28(%rsi)
	addq	$192, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	popq	%r15
	retq
.LBB1_10:
	leaq	.Lconst1(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$003,"xr"
	.globl	g_os_sha_binary
	.p2align	4
g_os_sha_binary:
	.seh_proc	g_os_sha_binary
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$72, %rsp
	.seh_stackalloc	72
	.seh_endprologue
	movq	%r8, %rsi
	movq	%rcx, %rdi
	testq	%r9, %r9
	setne	%bl
	callq	pack
	movq	%rax, %r14
	movq	%rdi, %rcx
	callq	gi_drop
	addb	%bl, %bl
	movl	%ebx, %ecx
	shlq	%cl, %rsi
	leaq	32(%rsp), %r8
	movq	%r14, %rcx
	movq	%rsi, %rdx
	callq	sha256
	movq	%r14, %rcx
	callq	free
	movl	$2, %ecx
	movl	$32, %edx
	callq	gi_sequence
	movdqa	32(%rsp), %xmm1
	pxor	%xmm0, %xmm0
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 32(%rax)
	movzwl	34(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 48(%rax)
	movd	36(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 64(%rax)
	movzwl	38(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 80(%rax)
	movq	40(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 96(%rax)
	movzwl	42(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 112(%rax)
	movd	44(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 128(%rax)
	movzwl	46(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 144(%rax)
	movdqa	48(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 160(%rax)
	movzwl	50(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 176(%rax)
	movd	52(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 192(%rax)
	movzwl	54(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 208(%rax)
	movq	56(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 224(%rax)
	movzwl	58(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 240(%rax)
	movd	60(%rsp), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 256(%rax)
	movzwl	62(%rsp), %ecx
	movd	%ecx, %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	punpckldq	%xmm0, %xmm1
	movdqu	%xmm1, 272(%rax)
	addq	$72, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
	.seh_endproc

	.section	.text$004,"xr"
	.p2align	4
pack:
	.seh_proc	pack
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
	movq	%r8, %rax
	orq	%rdx, %rax
	js	.LBB3_16
	movq	%r8, %rdi
	movq	%rdx, %rbx
	movq	%rcx, %r14
	movq	16(%rcx), %rax
	subq	%rdx, %rax
	cmpq	%rax, %r8
	jg	.LBB3_16
	movl	%r9d, %esi
	testl	%r9d, %r9d
	sete	%al
	cmpq	$1073741824, %rdi
	setl	%cl
	orb	%al, %cl
	je	.LBB3_17
	testl	%esi, %esi
	setne	%cl
	addb	%cl, %cl
	movq	%rdi, %rax
	shlq	%cl, %rax
	cmpq	$1, %rax
	adcq	$0, %rax
	movq	%rax, %rcx
	callq	malloc
	movq	%rax, 48(%rsp)
	testq	%rax, %rax
	je	.LBB3_18
	testq	%rdi, %rdi
	jle	.LBB3_15
	movq	8(%r14), %rbp
	leaq	44(%rsp), %r12
	movq	48(%rsp), %r15
	movq	%r15, %r13
	jmp	.LBB3_6
	.p2align	4
.LBB3_14:
	incq	%rbx
	incq	%r15
	addq	$4, %r13
	decq	%rdi
	je	.LBB3_15
.LBB3_6:
	cmpq	$2, %rbp
	jne	.LBB3_8
	movq	32(%r14,%rbx,8), %rax
	testl	%esi, %esi
	jne	.LBB3_10
.LBB3_12:
	cmpq	$256, %rax
	jae	.LBB3_16
	movb	%al, (%r15)
	jmp	.LBB3_14
	.p2align	4
.LBB3_8:
	movq	%r14, %rcx
	movq	%rbx, %rdx
	callq	gi_at
	testl	%esi, %esi
	je	.LBB3_12
.LBB3_10:
	movq	%rax, %rcx
	shrq	$32, %rcx
	jne	.LBB3_16
	movl	%eax, 44(%rsp)
	movl	$4, %r8d
	movq	%r13, %rcx
	movq	%r12, %rdx
	callq	memcpy
	jmp	.LBB3_14
.LBB3_15:
	movq	48(%rsp), %rax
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
.LBB3_16:
	leaq	.Lconst2(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB3_17:
	leaq	.Lconst1(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB3_18:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$005,"xr"
	.globl	g_os_utf8
	.p2align	4
g_os_utf8:
	.seh_proc	g_os_utf8
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%r8, %rsi
	movq	%rcx, %rdi
	xorl	%r9d, %r9d
	callq	pack
	movq	%rax, %rbx
	movq	%rdi, %rcx
	callq	gi_drop
	movq	%rbx, %rcx
	movq	%rsi, %rdx
	callq	gi_string
	movq	%rax, %rsi
	movq	%rbx, %rcx
	callq	free
	movq	%rsi, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$006,"xr"
	.globl	g_os_scalar
	.p2align	4
g_os_scalar:
	.seh_proc	g_os_scalar
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	cmpq	$1114111, %rcx
	ja	.LBB5_10
	movl	%ecx, %eax
	andl	$2095104, %eax
	cmpl	$55296, %eax
	je	.LBB5_10
	cmpq	$128, %rcx
	jae	.LBB5_4
	movl	$1, %edx
	xorl	%r8d, %r8d
	jmp	.LBB5_7
.LBB5_4:
	cmpq	$65536, %rcx
	movl	$4, %edx
	sbbq	$0, %rdx
	cmpq	$2048, %rcx
	movl	$2, %r8d
	cmovaeq	%rdx, %r8
	movl	%ecx, %r10d
	andb	$63, %r10b
	orb	$-128, %r10b
	movq	%rcx, %rax
	shrq	$6, %rax
	leaq	36(%rsp), %r9
	movb	%r10b, -1(%r8,%r9)
	cmpq	$2047, %rcx
	jbe	.LBB5_5
	andb	$63, %al
	orb	$-128, %al
	movb	%al, -2(%r8,%r9)
	movq	%rcx, %rax
	shrq	$12, %rax
	cmpq	$4, %r8
	jb	.LBB5_6
	andb	$63, %al
	orb	$-128, %al
	movb	%al, -3(%r8,%r9)
	movq	%rcx, %rax
	shrq	$18, %rax
	jmp	.LBB5_6
.LBB5_5:
	movl	$2, %edx
.LBB5_6:
	xorl	%r9d, %r9d
	cmpq	$65536, %rcx
	setae	%r9b
	shll	$4, %r9d
	orq	$224, %r9
	cmpq	$2048, %rcx
	movl	$192, %r8d
	cmovaeq	%r9, %r8
	movq	%rax, %rcx
.LBB5_7:
	orl	%ecx, %r8d
	movb	%r8b, 36(%rsp)
	leaq	36(%rsp), %rcx
	callq	gi_string
	nop
	addq	$40, %rsp
	retq
.LBB5_10:
	leaq	.Lconst4(%rip), %rcx
	movl	$13, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$007,"xr"
	.globl	g_os_same
	.p2align	4
g_os_same:
	.seh_proc	g_os_same
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movq	%rdx, %rsi
	xorl	%edi, %edi
	cmpq	%rdx, %rcx
	sete	%dil
	callq	gi_drop
	movq	%rsi, %rcx
	callq	gi_drop
	movq	%rdi, %rax
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$008,"xr"
	.globl	g_os_bucket
	.p2align	4
g_os_bucket:
	.seh_proc	g_os_bucket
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
	jle	.LBB7_2
	movq	%rdx, %rsi
	movq	%rcx, %rdi
	movq	%rcx, %rbx
	shrq	$4, %rbx
	callq	gi_drop
	shrq	$17, %rdi
	xorq	%rbx, %rdi
	movq	%rdi, %rax
	xorl	%edx, %edx
	divq	%rsi
	movq	%rdx, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB7_2:
	leaq	.Lconst2(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$009,"xr"
	.globl	g_os_context
	.p2align	4
g_os_context:
	.seh_proc	g_os_context
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%rcx, %rsi
	movq	context(%rip), %rcx
	callq	gi_drop
	movq	%rsi, context(%rip)
	xorl	%eax, %eax
	addq	$32, %rsp
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$010,"xr"
	.globl	g_os_current
	.p2align	4
g_os_current:
	.seh_proc	g_os_current
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	context(%rip), %rcx
	testq	%rcx, %rcx
	je	.LBB9_2
	addq	$32, %rsp
	popq	%rsi
	jmp	gi_retain
.LBB9_2:
	leaq	.Lconst5(%rip), %rsi
	movq	%rsi, %rcx
	callq	strlen
	movq	%rsi, %rcx
	movq	%rax, %rdx
	addq	$32, %rsp
	popq	%rsi
	jmp	gi_string
	.seh_endproc

	.section	.text$011,"xr"
	.p2align	4
text:
	.seh_proc	text
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%rcx, %rsi
	callq	strlen
	movq	%rsi, %rcx
	movq	%rax, %rdx
	addq	$32, %rsp
	popq	%rsi
	jmp	gi_string
	.seh_endproc

	.section	.text$012,"xr"
	.globl	g_os_args
	.p2align	4
g_os_args:
	.seh_proc	g_os_args
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movl	gi_argc(%rip), %eax
	cmpl	$2, %eax
	movl	$1, %edx
	cmovgel	%eax, %edx
	decl	%edx
	movl	$3, %ecx
	callq	gi_sequence
	movq	%rax, %rsi
	cmpl	$2, gi_argc(%rip)
	jl	.LBB11_3
	movl	$1, %ebx
	.p2align	4
.LBB11_2:
	movq	gi_argv(%rip), %rax
	movq	(%rax,%rbx,8), %rdi
	movq	%rdi, %rcx
	callq	strlen
	movq	%rdi, %rcx
	movq	%rax, %rdx
	callq	gi_string
	movq	%rax, 24(%rsi,%rbx,8)
	incq	%rbx
	movslq	gi_argc(%rip), %rax
	cmpq	%rax, %rbx
	jl	.LBB11_2
.LBB11_3:
	movq	%rsi, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$013,"xr"
	.globl	g_os_print
	.p2align	4
g_os_print:
	.seh_proc	g_os_print
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	leaq	-3(%rcx), %rax
	cmpq	$-3, %rax
	jbe	.LBB12_4
	movq	%rdx, %rdi
	movq	%rcx, %rsi
	movq	16(%rdx), %r8
	addq	$32, %rdx
	callq	gi_write
	movq	%rax, %rbx
	movq	%rdi, %rcx
	callq	gi_drop
	cmpq	$2, %rsi
	je	.LBB12_3
	testq	%rbx, %rbx
	je	.LBB12_5
.LBB12_3:
	xorl	%eax, %eax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB12_4:
	leaq	.Lconst2(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB12_5:
	leaq	.Lconst6(%rip), %rcx
	movl	$11, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$014,"xr"
	.globl	gi_watch_interrupts
	.p2align	4
gi_watch_interrupts:
	leaq	interrupt(%rip), %rcx
	movl	$1, %edx
	jmp	SetConsoleCtrlHandler

	.section	.text$015,"xr"
	.p2align	4
interrupt:
	xorl	%eax, %eax
	cmpl	$1, %ecx
	ja	.LBB14_2
	movl	$1, cancelled(%rip)
	movl	$1, %eax
.LBB14_2:
	retq

	.section	.text$016,"xr"
	.globl	g_os_cancelled
	.p2align	4
g_os_cancelled:
	movl	cancelled(%rip), %eax
	retq

	.section	.text$017,"xr"
	.globl	g_os_target
	.p2align	4
g_os_target:
	.seh_proc	g_os_target
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	leaq	.Lconst7(%rip), %rsi
	movq	%rsi, %rcx
	callq	strlen
	movq	%rsi, %rcx
	movq	%rax, %rdx
	addq	$32, %rsp
	popq	%rsi
	jmp	gi_string
	.seh_endproc

	.section	.text$018,"xr"
	.globl	g_os_now
	.p2align	4
g_os_now:
	.seh_proc	g_os_now
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	cmpq	$0, g_os_now.frequency(%rip)
	jne	.LBB17_3
	leaq	g_os_now.frequency(%rip), %rcx
	callq	QueryPerformanceFrequency
	testl	%eax, %eax
	je	.LBB17_12
	cmpq	$0, g_os_now.frequency(%rip)
.LBB17_3:
	jle	.LBB17_12
	leaq	32(%rsp), %rcx
	callq	QueryPerformanceCounter
	testl	%eax, %eax
	je	.LBB17_12
	movq	32(%rsp), %rax
	movq	g_os_now.frequency(%rip), %rcx
	movq	%rax, %rdx
	orq	%rcx, %rdx
	shrq	$32, %rdx
	je	.LBB17_6
	cqto
	idivq	%rcx
	jmp	.LBB17_8
.LBB17_6:
	xorl	%edx, %edx
	divl	%ecx
.LBB17_8:
	imulq	$1000000000, %rax, %r8
	imulq	$1000000000, %rdx, %rax
	movq	%rax, %rdx
	orq	%rcx, %rdx
	shrq	$32, %rdx
	je	.LBB17_9
	xorl	%edx, %edx
	divq	%rcx
	jmp	.LBB17_11
.LBB17_9:
	xorl	%edx, %edx
	divl	%ecx
.LBB17_11:
	addq	%r8, %rax
	addq	$40, %rsp
	retq
.LBB17_12:
	leaq	.Lconst8(%rip), %rcx
	callq	fail
	int3
	.seh_endproc

	.section	.text$019,"xr"
	.p2align	4
fail:
	.seh_proc	fail
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	callq	text
	movq	%rax, %rcx
	callq	gi_fail
	int3
	.seh_endproc

	.section	.text$020,"xr"
	.globl	g_os_peak
	.p2align	4
g_os_peak:
	.seh_proc	g_os_peak
	subq	$104, %rsp
	.seh_stackalloc	104
	.seh_endprologue
	callq	GetCurrentProcess
	movl	$72, 32(%rsp)
	leaq	32(%rsp), %rdx
	movq	%rax, %rcx
	movl	$72, %r8d
	callq	K32GetProcessMemoryInfo
	movq	40(%rsp), %rcx
	movabsq	$9223372036854775807, %rdx
	cmpq	%rdx, %rcx
	cmovaeq	%rdx, %rcx
	testl	%eax, %eax
	cmoveq	%rdx, %rcx
	movq	%rcx, %rax
	addq	$104, %rsp
	retq
	.seh_endproc

	.section	.text$021,"xr"
	.globl	g_os_worker_image
	.p2align	4
g_os_worker_image:
	.seh_proc	g_os_worker_image
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movl	$65536, %ecx
	callq	malloc
	testq	%rax, %rax
	je	.LBB20_3
	movq	%rax, %rsi
	xorl	%ecx, %ecx
	movq	%rax, %rdx
	movl	$32768, %r8d
	callq	GetModuleFileNameW
	addl	$-32768, %eax
	cmpl	$-32768, %eax
	jbe	.LBB20_4
	movq	%rsi, %rcx
	callq	utf8
	movq	%rax, %rdi
	movq	%rax, %rcx
	callq	strlen
	movq	%rdi, %rcx
	movq	%rax, %rdx
	callq	gi_string
	movq	%rax, %rbx
	movq	%rdi, %rcx
	callq	free
	movq	%rsi, %rcx
	callq	free
	movq	%rbx, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB20_3:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB20_4:
	leaq	.Lconst9(%rip), %rcx
	callq	fail
	int3
	.seh_endproc

	.section	.text$022,"xr"
	.p2align	4
utf8:
	.seh_proc	utf8
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$64, %rsp
	.seh_stackalloc	64
	.seh_endprologue
	movq	%rcx, %rsi
	xorps	%xmm0, %xmm0
	movups	%xmm0, 48(%rsp)
	movl	$0, 40(%rsp)
	movq	$0, 32(%rsp)
	movl	$65001, %ecx
	movl	$128, %edx
	movq	%rsi, %r8
	movl	$-1, %r9d
	callq	WideCharToMultiByte
	testl	%eax, %eax
	je	.LBB21_3
	movl	%eax, %ebx
	movslq	%eax, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB21_4
	movq	%rax, %rdi
	xorps	%xmm0, %xmm0
	movups	%xmm0, 48(%rsp)
	movl	%ebx, 40(%rsp)
	movq	%rax, 32(%rsp)
	movl	$65001, %ecx
	movl	$128, %edx
	movq	%rsi, %r8
	movl	$-1, %r9d
	callq	WideCharToMultiByte
	testl	%eax, %eax
	je	.LBB21_3
	movq	%rdi, %rax
	addq	$64, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB21_3:
	leaq	.Lconst10(%rip), %rcx
	callq	fail
.LBB21_4:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$023,"xr"
	.globl	g_os_executable_bytes
	.p2align	4
g_os_executable_bytes:
	.seh_proc	g_os_executable_bytes
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$112, %rsp
	.seh_stackalloc	112
	.seh_endprologue
	movl	$65536, %ecx
	callq	malloc
	testq	%rax, %rax
	je	.LBB22_6
	movq	%rax, %rsi
	xorl	%ecx, %ecx
	movq	%rax, %rdx
	movl	$32768, %r8d
	callq	GetModuleFileNameW
	addl	$-32768, %eax
	cmpl	$-32768, %eax
	jbe	.LBB22_7
	movq	$0, 48(%rsp)
	movl	$33554432, 40(%rsp)
	movl	$3, 32(%rsp)
	movq	%rsi, %rcx
	xorl	%edx, %edx
	movl	$7, %r8d
	xorl	%r9d, %r9d
	callq	CreateFileW
	cmpq	$-1, %rax
	je	.LBB22_3
	movq	%rax, %rdi
	leaq	60(%rsp), %rdx
	movq	%rax, %rcx
	callq	GetFileInformationByHandle
	movl	%eax, %ebx
	movq	%rdi, %rcx
	callq	CloseHandle
	testl	%ebx, %ebx
	sete	%bl
	jmp	.LBB22_5
.LBB22_3:
	movb	$1, %bl
.LBB22_5:
	movq	%rsi, %rcx
	callq	free
	movl	92(%rsp), %eax
	movl	96(%rsp), %ecx
	shlq	$32, %rax
	orq	%rax, %rcx
	testb	%bl, %bl
	movq	$-1, %rax
	cmoveq	%rcx, %rax
	addq	$112, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB22_6:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB22_7:
	leaq	.Lconst9(%rip), %rcx
	callq	fail
	int3
	.seh_endproc

	.section	.text$024,"xr"
	.globl	g_os_child
	.p2align	4
g_os_child:
	.seh_proc	g_os_child
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	callq	no_fork
	int3
	.seh_endproc

	.section	.text$025,"xr"
	.p2align	4
no_fork:
	.seh_proc	no_fork
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	leaq	.Lconst11(%rip), %rcx
	callq	fail
	int3
	.seh_endproc

	.section	.text$026,"xr"
	.globl	g_os_done
	.p2align	4
g_os_done:
	.seh_proc	g_os_done
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	callq	exit
	int3
	.seh_endproc

	.section	.text$027,"xr"
	.globl	g_os_measure_open
	.p2align	4
g_os_measure_open:
	.seh_proc	g_os_measure_open
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	callq	no_fork
	int3
	.seh_endproc

	.section	.text$028,"xr"
	.globl	g_os_measure_quiet
	.p2align	4
g_os_measure_quiet:
	.seh_proc	g_os_measure_quiet
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	callq	no_fork
	int3
	.seh_endproc

	.section	.text$029,"xr"
	.globl	g_os_measure_post
	.p2align	4
g_os_measure_post:
	.seh_proc	g_os_measure_post
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	callq	no_fork
	int3
	.seh_endproc

	.section	.text$030,"xr"
	.globl	g_os_measure_result
	.p2align	4
g_os_measure_result:
	.seh_proc	g_os_measure_result
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	callq	no_fork
	int3
	.seh_endproc

	.section	.text$031,"xr"
	.globl	g_os_measure_close
	.p2align	4
g_os_measure_close:
	.seh_proc	g_os_measure_close
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	callq	no_fork
	int3
	.seh_endproc

	.section	.text$032,"xr"
	.globl	g_os_precise
	.p2align	4
g_os_precise:
	.seh_proc	g_os_precise
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	cmpq	$0, g_os_now.frequency(%rip)
	jne	.LBB31_3
	leaq	g_os_now.frequency(%rip), %rcx
	callq	QueryPerformanceFrequency
	testl	%eax, %eax
	je	.LBB31_12
	cmpq	$0, g_os_now.frequency(%rip)
.LBB31_3:
	jle	.LBB31_12
	leaq	32(%rsp), %rcx
	callq	QueryPerformanceCounter
	testl	%eax, %eax
	je	.LBB31_12
	movq	32(%rsp), %rax
	movq	g_os_now.frequency(%rip), %rcx
	movq	%rax, %rdx
	orq	%rcx, %rdx
	shrq	$32, %rdx
	je	.LBB31_6
	cqto
	idivq	%rcx
	jmp	.LBB31_8
.LBB31_6:
	xorl	%edx, %edx
	divl	%ecx
.LBB31_8:
	imulq	$1000000000, %rax, %r8
	imulq	$1000000000, %rdx, %rax
	movq	%rax, %rdx
	orq	%rcx, %rdx
	shrq	$32, %rdx
	je	.LBB31_9
	xorl	%edx, %edx
	divq	%rcx
	jmp	.LBB31_11
.LBB31_9:
	xorl	%edx, %edx
	divl	%ecx
.LBB31_11:
	addq	%r8, %rax
	addq	$40, %rsp
	retq
.LBB31_12:
	leaq	.Lconst8(%rip), %rcx
	callq	fail
	int3
	.seh_endproc

	.section	.text$033,"xr"
	.globl	g_os_trial_peak
	.p2align	4
g_os_trial_peak:
	movq	trial_peak(%rip), %rax
	retq

	.section	.text$034,"xr"
	.globl	g_os_child_status
	.p2align	4
g_os_child_status:
	xorl	%eax, %eax
	retq

	.section	.text$035,"xr"
	.globl	g_os_info
	.p2align	4
g_os_info:
	.seh_proc	g_os_info
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$112, %rsp
	.seh_stackalloc	112
	.seh_endprologue
	testq	%rcx, %rcx
	je	.LBB34_1
	leaq	.Lconst12(%rip), %rsi
	movq	%rsi, %rcx
	callq	strlen
	movq	%rsi, %rcx
	movq	%rax, %rdx
	addq	$112, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	jmp	gi_string
.LBB34_1:
	movl	$-2147483648, %eax
	xorl	%ecx, %ecx
	cpuid
	cmpl	$-2147483644, %eax
	jae	.LBB34_3
	leaq	.Lconst13(%rip), %rdi
	jmp	.LBB34_4
.LBB34_3:
	movl	$-2147483646, %eax
	xorl	%ecx, %ecx
	cpuid
	movl	%eax, 32(%rsp)
	movl	%ebx, 36(%rsp)
	movl	%ecx, 40(%rsp)
	movl	%edx, 44(%rsp)
	leaq	48(%rsp), %rsi
	leaq	32(%rsp), %rdi
	movl	$16, %r8d
	movq	%rsi, %rcx
	movq	%rdi, %rdx
	callq	memcpy
	movl	$-2147483645, %eax
	xorl	%ecx, %ecx
	cpuid
	movl	%eax, 32(%rsp)
	movl	%ebx, 36(%rsp)
	movl	%ecx, 40(%rsp)
	movl	%edx, 44(%rsp)
	leaq	64(%rsp), %rcx
	movl	$16, %r8d
	movq	%rdi, %rdx
	callq	memcpy
	movl	$-2147483644, %eax
	xorl	%ecx, %ecx
	cpuid
	movl	%eax, 32(%rsp)
	movl	%ebx, 36(%rsp)
	movl	%ecx, 40(%rsp)
	movl	%edx, 44(%rsp)
	leaq	80(%rsp), %rcx
	movl	$16, %r8d
	movq	%rdi, %rdx
	callq	memcpy
	movb	$0, 96(%rsp)
	movq	%rsi, %rcx
	callq	strlen
	movq	%rsi, %rcx
	movq	%rax, %rdx
	callq	gi_valid_utf8
	testl	%eax, %eax
	leaq	.Lconst13(%rip), %rdi
	cmovneq	%rsi, %rdi
.LBB34_4:
	movq	%rdi, %rcx
	callq	strlen
	movq	%rdi, %rcx
	movq	%rax, %rdx
	callq	gi_string
	nop
	addq	$112, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$036,"xr"
	.globl	g_os_read
	.p2align	4
g_os_read:
	.seh_proc	g_os_read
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
	movq	%rcx, %rsi
	callq	input_file
	movq	%rax, %rbx
	movq	%rsi, %rcx
	callq	gi_drop
	movl	$16384, %r14d
	movl	$16384, %ecx
	callq	malloc
	testq	%rax, %rax
	je	.LBB35_19
	movq	%rax, %rsi
	xorl	%edi, %edi
	movl	$2147483647, %r12d
	leaq	52(%rsp), %r15
	.p2align	4
.LBB35_2:
	cmpq	%r14, %rdi
	jne	.LBB35_5
	movq	%rdi, %rax
	shrq	$62, %rax
	jne	.LBB35_18
	leaq	(%rdi,%rdi), %r14
	movq	%rsi, %rcx
	movq	%r14, %rdx
	callq	realloc
	movq	%rax, %rsi
	testq	%rax, %rax
	je	.LBB35_19
.LBB35_5:
	movq	%r14, %r8
	subq	%rdi, %r8
	leaq	(%rsi,%rdi), %rdx
	testq	%rbx, %rbx
	je	.LBB35_6
	cmpq	$2147483647, %r8
	cmovaeq	%r12, %r8
	movq	$0, 32(%rsp)
	movq	%rbx, %rcx
	movq	%r15, %r9
	callq	ReadFile
	testl	%eax, %eax
	je	.LBB35_9
	movl	52(%rsp), %eax
	testq	%rax, %rax
	jns	.LBB35_11
	jmp	.LBB35_20
	.p2align	4
.LBB35_6:
	movq	%rdx, %rcx
	movq	%r8, %rdx
	callq	gi_read_stdin
	testq	%rax, %rax
	jns	.LBB35_11
	jmp	.LBB35_20
	.p2align	4
.LBB35_9:
	callq	GetLastError
	cmpl	$38, %eax
	setne	%cl
	cmpl	$109, %eax
	setne	%al
	andb	%cl, %al
	movzbl	%al, %eax
	negq	%rax
	testq	%rax, %rax
	js	.LBB35_20
.LBB35_11:
	addq	%rax, %rdi
	testq	%rax, %rax
	jne	.LBB35_2
	testq	%rbx, %rbx
	je	.LBB35_14
	movq	%rbx, %rcx
	callq	CloseHandle
.LBB35_14:
	movq	%rsi, %rcx
	movq	%rdi, %rdx
	callq	gi_valid_utf8
	testl	%eax, %eax
	je	.LBB35_21
	xorl	%ecx, %ecx
	movq	%rdi, %rdx
	callq	gi_sequence
	movq	%rax, %rbx
	testq	%rdi, %rdi
	je	.LBB35_17
	movq	%rbx, %rcx
	addq	$32, %rcx
	movq	%rsi, %rdx
	movq	%rdi, %r8
	callq	memcpy
.LBB35_17:
	movq	%rsi, %rcx
	callq	free
	movq	%rbx, %rax
	addq	$56, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB35_20:
	leaq	.Lconst14(%rip), %rcx
	callq	fail
.LBB35_19:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB35_18:
	leaq	.Lconst1(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB35_21:
	leaq	.Lconst15(%rip), %rcx
	callq	fail
	int3
	.seh_endproc

	.section	.text$037,"xr"
	.p2align	4
input_file:
	.seh_proc	input_file
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$56, %rsp
	.seh_stackalloc	56
	.seh_endprologue
	movq	%rcx, %rsi
	movq	16(%rcx), %rdi
	leaq	32(%rcx), %r14
	cmpq	$1, %rdi
	jne	.LBB36_3
	cmpb	$45, (%r14)
	jne	.LBB36_3
	xorl	%eax, %eax
	jmp	.LBB36_6
.LBB36_3:
	movq	%r14, %rcx
	xorl	%edx, %edx
	movq	%rdi, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB36_7
	leaq	1(%rdi), %rax
	cmpq	$1, %rax
	movq	%rdi, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB36_8
	movq	%rax, %rbx
	movq	%rax, %rcx
	movq	%r14, %rdx
	movq	%rdi, %r8
	callq	memcpy
	movb	$0, (%rbx,%rdi)
	movq	%rbx, %rcx
	callq	wide_path
	movq	%rax, %rdi
	movq	$0, 48(%rsp)
	movl	$128, 40(%rsp)
	movl	$3, 32(%rsp)
	movq	%rax, %rcx
	movl	$-2147483648, %edx
	movl	$7, %r8d
	xorl	%r9d, %r9d
	callq	CreateFileW
	movq	%rax, %r14
	movq	%rdi, %rcx
	callq	free
	movq	%rbx, %rcx
	callq	free
	movq	%r14, %rax
	cmpq	$-1, %r14
	je	.LBB36_9
.LBB36_6:
	addq	$56, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
.LBB36_7:
	leaq	.Lconst16(%rip), %rcx
	callq	fail
.LBB36_8:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB36_9:
	leaq	.Lconst17(%rip), %rcx
	callq	text
	movq	%rax, %rcx
	movq	%rsi, %rdx
	callq	gi_concat
	movq	%rax, %rcx
	callq	gi_fail
	int3
	.seh_endproc

	.section	.text$038,"xr"
	.globl	g_os_read_prefix
	.p2align	4
g_os_read_prefix:
	.seh_proc	g_os_read_prefix
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$104, %rsp
	.seh_stackalloc	104
	movdqa	%xmm8, 80(%rsp)
	.seh_savexmm	%xmm8, 80
	movdqa	%xmm7, 64(%rsp)
	.seh_savexmm	%xmm7, 64
	movdqa	%xmm6, 48(%rsp)
	.seh_savexmm	%xmm6, 48
	.seh_endprologue
	testq	%rdx, %rdx
	js	.LBB37_22
	movabsq	$1152921504606846960, %r14
	leaq	40(%rsp), %r8
	callq	binary_file
	movq	%rax, %rsi
	movq	40(%rsp), %rdi
	leaq	11(%r14), %rax
	cmpq	%rax, %rdi
	ja	.LBB37_23
	movl	$2, %ecx
	movq	%rdi, %rdx
	callq	gi_sequence
	movq	%rax, %rbx
	testq	%rdi, %rdi
	je	.LBB37_21
	movq	%rbx, %rax
	addq	$32, %rax
	cmpq	$4, %rdi
	jb	.LBB37_4
	leaq	(%rsi,%rdi), %rcx
	cmpq	%rax, %rcx
	seta	%cl
	leaq	(%rax,%rdi,8), %rdx
	cmpq	%rdx, %rsi
	setb	%dl
	testb	%dl, %cl
	je	.LBB37_7
.LBB37_4:
	xorl	%ecx, %ecx
.LBB37_16:
	movq	%rdi, %r8
	movq	%rcx, %rdx
	andq	$3, %r8
	je	.LBB37_19
	movq	%rcx, %rdx
	.p2align	4
.LBB37_18:
	movzbl	(%rsi,%rdx), %r9d
	movq	%r9, (%rax,%rdx,8)
	incq	%rdx
	decq	%r8
	jne	.LBB37_18
.LBB37_19:
	subq	%rdi, %rcx
	cmpq	$-4, %rcx
	ja	.LBB37_21
	.p2align	4
.LBB37_20:
	movzbl	(%rsi,%rdx), %ecx
	movq	%rcx, (%rax,%rdx,8)
	movzbl	1(%rsi,%rdx), %ecx
	movq	%rcx, 8(%rax,%rdx,8)
	movzbl	2(%rsi,%rdx), %ecx
	movq	%rcx, 16(%rax,%rdx,8)
	movzbl	3(%rsi,%rdx), %ecx
	movq	%rcx, 24(%rax,%rdx,8)
	addq	$4, %rdx
	cmpq	%rdx, %rdi
	jne	.LBB37_20
.LBB37_21:
	movq	%rsi, %rcx
	callq	free
	movq	%rbx, %rax
	movaps	48(%rsp), %xmm6
	movaps	64(%rsp), %xmm7
	movaps	80(%rsp), %xmm8
	addq	$104, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
.LBB37_7:
	cmpq	$16, %rdi
	jae	.LBB37_9
	xorl	%ecx, %ecx
	jmp	.LBB37_13
.LBB37_9:
	movq	%rdi, %rcx
	andq	%r14, %rcx
	xorl	%edx, %edx
	pxor	%xmm0, %xmm0
	.p2align	4
.LBB37_10:
	movdqu	(%rsi,%rdx), %xmm1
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
	jne	.LBB37_10
	cmpq	%rcx, %rdi
	je	.LBB37_21
	testb	$12, %dil
	je	.LBB37_16
.LBB37_13:
	movq	%rcx, %rdx
	addq	$12, %r14
	movq	%r14, %rcx
	andq	%rdi, %rcx
	pxor	%xmm0, %xmm0
	.p2align	4
.LBB37_14:
	movd	(%rsi,%rdx), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	movdqa	%xmm1, %xmm2
	punpckldq	%xmm0, %xmm2
	punpckhdq	%xmm0, %xmm1
	movdqu	%xmm1, 16(%rax,%rdx,8)
	movdqu	%xmm2, (%rax,%rdx,8)
	addq	$4, %rdx
	cmpq	%rdx, %rcx
	jne	.LBB37_14
	cmpq	%rcx, %rdi
	je	.LBB37_21
	jmp	.LBB37_16
.LBB37_22:
	leaq	.Lconst2(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB37_23:
	leaq	.Lconst1(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$039,"xr"
	.p2align	4
binary_file:
	.seh_proc	binary_file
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
	movq	%r8, %r14
	movq	%rdx, %rbx
	movq	%rcx, %rsi
	movq	16(%rcx), %rdi
	leaq	32(%rcx), %r12
	movq	%r12, %rcx
	xorl	%edx, %edx
	movq	%rdi, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB38_36
	leaq	1(%rdi), %rax
	cmpq	$1, %rax
	movq	%rdi, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB38_37
	movq	%rax, %r15
	movq	%rax, %rcx
	movq	%r12, %rdx
	movq	%rdi, %r8
	callq	memcpy
	movb	$0, (%r15,%rdi)
	movq	%r15, %rcx
	callq	wide_path
	movq	%rax, %r12
	movq	$0, 48(%rsp)
	movl	$128, 40(%rsp)
	movl	$3, 32(%rsp)
	movq	%rax, %rcx
	movl	$-2147483648, %edx
	movl	$7, %r8d
	xorl	%r9d, %r9d
	callq	CreateFileW
	movq	%rax, %rdi
	movq	%r12, %rcx
	callq	free
	cmpq	$-1, %rdi
	je	.LBB38_7
	movq	%rdi, %rcx
	callq	GetFileType
	cmpl	$1, %eax
	jne	.LBB38_6
	leaq	64(%rsp), %rdx
	movq	%rdi, %rcx
	callq	GetFileSizeEx
	testl	%eax, %eax
	je	.LBB38_6
	movq	64(%rsp), %r12
	testq	%r12, %r12
	js	.LBB38_6
	movq	%r15, %rcx
	callq	free
	cmpq	%rbx, %r12
	cmovbq	%r12, %rbx
	movq	%rbx, (%r14)
	cmpq	$1, %rbx
	adcq	$0, %rbx
	movq	%rbx, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB38_37
	movq	%rax, %rbx
	xorl	%ecx, %ecx
	movl	$2147483647, %ebp
	leaq	64(%rsp), %r15
	jmp	.LBB38_10
	.p2align	4
.LBB38_12:
	movq	%rdx, %rcx
	movq	%r8, %rdx
	callq	gi_read_stdin
.LBB38_16:
	leaq	(%rax,%r13), %rcx
	testq	%rax, %rax
	jle	.LBB38_17
.LBB38_10:
	movq	%rcx, %r13
	movq	(%r14), %rax
	movq	%rax, %r8
	subq	%rcx, %r8
	jbe	.LBB38_18
	leaq	(%rbx,%r13), %rdx
	testq	%rdi, %rdi
	je	.LBB38_12
	cmpq	$2147483647, %r8
	cmovaeq	%rbp, %r8
	movq	$0, 32(%rsp)
	movq	%rdi, %rcx
	movq	%r15, %r9
	callq	ReadFile
	testl	%eax, %eax
	je	.LBB38_15
	movl	64(%rsp), %eax
	jmp	.LBB38_16
	.p2align	4
.LBB38_15:
	callq	GetLastError
	cmpl	$38, %eax
	setne	%cl
	cmpl	$109, %eax
	setne	%al
	andb	%cl, %al
	movzbl	%al, %eax
	negq	%rax
	jmp	.LBB38_16
.LBB38_17:
	movq	(%r14), %rax
.LBB38_18:
	cmpq	%rax, %r13
	jne	.LBB38_19
	cmpq	%r12, %r13
	jne	.LBB38_27
	testq	%rdi, %rdi
	je	.LBB38_22
	movq	$0, 32(%rsp)
	leaq	63(%rsp), %rdx
	leaq	64(%rsp), %r9
	movq	%rdi, %rcx
	movl	$1, %r8d
	callq	ReadFile
	testl	%eax, %eax
	je	.LBB38_25
	movl	64(%rsp), %eax
	jmp	.LBB38_26
.LBB38_27:
	movq	%rdi, %rcx
	callq	GetFileType
	cmpl	$1, %eax
	jne	.LBB38_28
	leaq	64(%rsp), %rdx
	movq	%rdi, %rcx
	callq	GetFileSizeEx
	testl	%eax, %eax
	setne	%dl
	movq	64(%rsp), %rcx
	testq	%rcx, %rcx
	setns	%al
	andb	%dl, %al
	jmp	.LBB38_30
.LBB38_28:
	xorl	%eax, %eax
.LBB38_30:
	cmpq	%r12, %rcx
	sete	%bpl
	andb	%al, %bpl
	jmp	.LBB38_31
.LBB38_22:
	leaq	63(%rsp), %rcx
	movl	$1, %edx
	callq	gi_read_stdin
	jmp	.LBB38_26
.LBB38_25:
	callq	GetLastError
	cmpl	$38, %eax
	setne	%cl
	cmpl	$109, %eax
	setne	%al
	andb	%cl, %al
	movzbl	%al, %eax
	negq	%rax
.LBB38_26:
	testq	%rax, %rax
	sete	%bpl
.LBB38_31:
	movq	%rdi, %rcx
	callq	CloseHandle
	testl	%eax, %eax
	je	.LBB38_33
	testb	%bpl, %bpl
	je	.LBB38_33
	movq	%rsi, %rcx
	callq	gi_drop
	movq	%rbx, %rax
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
.LBB38_37:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB38_6:
	movq	%rdi, %rcx
	callq	CloseHandle
.LBB38_7:
	movq	%r15, %rcx
	jmp	.LBB38_34
.LBB38_36:
	leaq	.Lconst16(%rip), %rcx
	callq	fail
.LBB38_19:
	movq	%rdi, %rcx
	callq	CloseHandle
.LBB38_33:
	movq	%rbx, %rcx
.LBB38_34:
	callq	free
	leaq	.Lconst18(%rip), %rcx
	callq	text
	movq	%rax, %rcx
	movq	%rsi, %rdx
	callq	gi_concat
	movq	%rax, %rcx
	callq	gi_fail
	int3
	.seh_endproc

	.section	.text$040,"xr"
	.globl	g_os_packet
	.p2align	4
g_os_packet:
	.seh_proc	g_os_packet
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	cmpq	$67108865, %rcx
	jae	.LBB39_10
	movq	%rcx, %rbx
	cmpq	$1, %rcx
	adcq	$0, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB39_11
	movq	%rax, %rsi
	xorl	%edi, %edi
	.p2align	4
.LBB39_3:
	movq	%rbx, %rdx
	subq	%rdi, %rdx
	jle	.LBB39_6
	leaq	(%rsi,%rdi), %rcx
	callq	gi_read_stdin
	testq	%rax, %rax
	js	.LBB39_12
	addq	%rax, %rdi
	testq	%rax, %rax
	jne	.LBB39_3
.LBB39_6:
	movq	%rsi, %rcx
	movq	%rdi, %rdx
	callq	gi_valid_utf8
	testl	%eax, %eax
	je	.LBB39_13
	xorl	%ecx, %ecx
	movq	%rdi, %rdx
	callq	gi_sequence
	movq	%rax, %rbx
	testq	%rdi, %rdi
	je	.LBB39_9
	movq	%rbx, %rcx
	addq	$32, %rcx
	movq	%rsi, %rdx
	movq	%rdi, %r8
	callq	memcpy
.LBB39_9:
	movq	%rsi, %rcx
	callq	free
	movq	%rbx, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB39_12:
	leaq	.Lconst14(%rip), %rcx
	callq	fail
.LBB39_10:
	leaq	.Lconst2(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB39_11:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB39_13:
	leaq	.Lconst15(%rip), %rcx
	callq	fail
	int3
	.seh_endproc

	.section	.text$041,"xr"
	.globl	g_os_line
	.p2align	4
g_os_line:
	.seh_proc	g_os_line
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movl	$8192, %ecx
	callq	malloc
	testq	%rax, %rax
	je	.LBB40_4
	movq	%rax, %rsi
	xorl	%edi, %edi
	.p2align	4
.LBB40_2:
	leaq	(%rsi,%rdi), %rbx
	movl	$1, %edx
	movq	%rbx, %rcx
	callq	gi_read_stdin
	testq	%rax, %rax
	js	.LBB40_3
	je	.LBB40_10
	cmpb	$10, (%rbx)
	je	.LBB40_9
	incq	%rdi
	cmpq	$8192, %rdi
	jne	.LBB40_2
	movl	$8192, %edi
	jmp	.LBB40_10
.LBB40_9:
	incq	%rdi
.LBB40_10:
	movq	%rsi, %rcx
	movq	%rdi, %rdx
	callq	gi_valid_utf8
	testl	%eax, %eax
	je	.LBB40_14
	xorl	%ecx, %ecx
	movq	%rdi, %rdx
	callq	gi_sequence
	movq	%rax, %rbx
	testq	%rdi, %rdi
	je	.LBB40_13
	movq	%rbx, %rcx
	addq	$32, %rcx
	movq	%rsi, %rdx
	movq	%rdi, %r8
	callq	memcpy
.LBB40_13:
	movq	%rsi, %rcx
	callq	free
	movq	%rbx, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB40_3:
	leaq	.Lconst14(%rip), %rcx
	callq	fail
.LBB40_4:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB40_14:
	leaq	.Lconst15(%rip), %rcx
	callq	fail
	int3
	.seh_endproc

	.section	.text$042,"xr"
	.globl	g_os_open_input
	.p2align	4
g_os_open_input:
	.seh_proc	g_os_open_input
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movq	%rcx, %rdi
	callq	input_file
	movq	%rax, %rsi
	movq	%rdi, %rcx
	callq	gi_drop
	movabsq	$9223372036854775807, %rax
	cmpq	%rax, last_input(%rip)
	je	.LBB41_3
	movl	$8232, %ecx
	callq	malloc
	testq	%rax, %rax
	je	.LBB41_4
	movq	%rsi, 16(%rax)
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
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	retq
.LBB41_3:
	leaq	.Lconst1(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB41_4:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$043,"xr"
	.globl	g_os_next_line
	.p2align	4
g_os_next_line:
	.seh_proc	g_os_next_line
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
	leaq	inputs(%rip), %rdi
	.p2align	4
.LBB42_1:
	movq	(%rdi), %rdi
	testq	%rdi, %rdi
	je	.LBB42_30
	cmpq	%rcx, 8(%rdi)
	jne	.LBB42_1
	leaq	40(%rdi), %rax
	movq	%rax, 40(%rsp)
	xorl	%esi, %esi
	xorl	%r14d, %r14d
	xorl	%r15d, %r15d
	jmp	.LBB42_4
	.p2align	4
.LBB42_24:
	addq	%rsi, %r15
	movq	%r15, %rcx
	movq	%r12, %rdx
	movq	%r13, %r8
	callq	memcpy
	movq	%rbp, %r15
	testq	%rbx, %rbx
	jne	.LBB42_25
.LBB42_4:
	movq	24(%rdi), %rax
	movq	32(%rdi), %r8
	cmpq	%r8, %rax
	jne	.LBB42_14
	movq	16(%rdi), %rcx
	testq	%rcx, %rcx
	je	.LBB42_6
	movq	$0, 32(%rsp)
	movq	40(%rsp), %rdx
	movl	$8192, %r8d
	leaq	52(%rsp), %r9
	callq	ReadFile
	testl	%eax, %eax
	je	.LBB42_9
	movl	52(%rsp), %r8d
	testq	%r8, %r8
	jns	.LBB42_11
	jmp	.LBB42_31
.LBB42_6:
	movl	$8192, %edx
	movq	40(%rsp), %rcx
	callq	gi_read_stdin
	movq	%rax, %r8
	testq	%r8, %r8
	jns	.LBB42_11
	jmp	.LBB42_31
.LBB42_9:
	callq	GetLastError
	cmpl	$38, %eax
	setne	%cl
	cmpl	$109, %eax
	setne	%al
	andb	%cl, %al
	movzbl	%al, %r8d
	negq	%r8
	testq	%r8, %r8
	js	.LBB42_31
.LBB42_11:
	je	.LBB42_12
	movq	$0, 24(%rdi)
	movq	%r8, 32(%rdi)
	xorl	%eax, %eax
.LBB42_14:
	movq	40(%rsp), %rcx
	leaq	(%rcx,%rax), %r12
	subq	%rax, %r8
	movq	%r12, %rcx
	movl	$10, %edx
	callq	memchr
	movq	%rax, %rbx
	testq	%rax, %rax
	je	.LBB42_15
	movq	%rbx, %r13
	subq	%r12, %r13
	incq	%r13
	addq	%r13, 24(%rdi)
	testq	%r15, %r15
	jne	.LBB42_16
	jmp	.LBB42_20
	.p2align	4
.LBB42_15:
	movq	32(%rdi), %rax
	movq	%rax, %r13
	subq	24(%rdi), %r13
	movq	%rax, 24(%rdi)
.LBB42_16:
	leaq	(%r15,%r13), %rbp
	cmpq	%r14, %rbp
	jbe	.LBB42_24
	movq	%rbp, %rax
	shrq	$62, %rax
	jne	.LBB42_18
	leaq	(,%rbp,2), %r14
	movq	%rsi, %rcx
	movq	%r14, %rdx
	callq	realloc
	movq	%rax, %rsi
	testq	%rax, %rax
	jne	.LBB42_24
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB42_20:
	movq	%r12, %rcx
	movq	%r13, %rdx
	callq	gi_valid_utf8
	testl	%eax, %eax
	je	.LBB42_32
	xorl	%ecx, %ecx
	movq	%r13, %rdx
	callq	gi_sequence
	movq	%rax, %rdi
	testq	%r13, %r13
	je	.LBB42_29
	movq	%rdi, %rcx
	addq	$32, %rcx
	movq	%r12, %rdx
	movq	%r13, %r8
	callq	memcpy
	jmp	.LBB42_29
.LBB42_12:
	movq	%r15, %rbp
.LBB42_25:
	movq	%rsi, %rcx
	movq	%rbp, %rdx
	callq	gi_valid_utf8
	testl	%eax, %eax
	je	.LBB42_32
	xorl	%ecx, %ecx
	movq	%rbp, %rdx
	callq	gi_sequence
	movq	%rax, %rdi
	testq	%rbp, %rbp
	je	.LBB42_28
	leaq	32(%rdi), %rcx
	movq	%rsi, %rdx
	movq	%rbp, %r8
	callq	memcpy
.LBB42_28:
	movq	%rsi, %rcx
	callq	free
.LBB42_29:
	movq	%rdi, %rax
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
.LBB42_30:
	leaq	.Lconst19(%rip), %rcx
	callq	fail
.LBB42_31:
	leaq	.Lconst20(%rip), %rcx
	callq	fail
.LBB42_18:
	leaq	.Lconst1(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
.LBB42_32:
	leaq	.Lconst15(%rip), %rcx
	callq	fail
	int3
	.seh_endproc

	.section	.text$044,"xr"
	.globl	g_os_close_input
	.p2align	4
g_os_close_input:
	.seh_proc	g_os_close_input
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	leaq	inputs(%rip), %rsi
	.p2align	4
.LBB43_1:
	movq	%rsi, %rax
	movq	(%rsi), %rsi
	testq	%rsi, %rsi
	je	.LBB43_7
	cmpq	%rcx, 8(%rsi)
	jne	.LBB43_1
	movq	(%rsi), %rcx
	movq	%rcx, (%rax)
	movq	16(%rsi), %rcx
	testq	%rcx, %rcx
	je	.LBB43_4
	callq	CloseHandle
	xorl	%edi, %edi
	testl	%eax, %eax
	sete	%dil
	jmp	.LBB43_6
.LBB43_4:
	xorl	%edi, %edi
.LBB43_6:
	movq	%rsi, %rcx
	callq	free
	movq	%rdi, %rax
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	retq
.LBB43_7:
	leaq	.Lconst19(%rip), %rcx
	callq	fail
	int3
	.seh_endproc

	.section	.text$045,"xr"
	.globl	g_os_mkdir
	.p2align	4
g_os_mkdir:
	.seh_proc	g_os_mkdir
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
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%rcx, %rsi
	movq	16(%rcx), %rdi
	leaq	32(%rcx), %r14
	movq	%r14, %rcx
	xorl	%edx, %edx
	movq	%rdi, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB44_3
	leaq	1(%rdi), %rax
	cmpq	$1, %rax
	movq	%rdi, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB44_4
	movq	%rax, %rbx
	movq	%rax, %rcx
	movq	%r14, %rdx
	movq	%rdi, %r8
	callq	memcpy
	movb	$0, (%rbx,%rdi)
	movq	%rbx, %rcx
	callq	wide_path
	movq	%rax, %rdi
	movq	%rax, %rcx
	xorl	%edx, %edx
	callq	CreateDirectoryW
	movl	%eax, %ebp
	movq	%rdi, %rcx
	callq	free
	movq	%rbx, %rcx
	callq	free
	movq	%rsi, %rcx
	callq	gi_drop
	movslq	%ebp, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
.LBB44_3:
	leaq	.Lconst16(%rip), %rcx
	callq	fail
.LBB44_4:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$046,"xr"
	.globl	g_os_exists
	.p2align	4
g_os_exists:
	.seh_proc	g_os_exists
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
	movq	16(%rcx), %rdi
	leaq	32(%rcx), %r14
	movq	%r14, %rcx
	xorl	%edx, %edx
	movq	%rdi, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB45_3
	leaq	1(%rdi), %rax
	cmpq	$1, %rax
	movq	%rdi, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB45_4
	movq	%rax, %rbx
	movq	%rax, %rcx
	movq	%r14, %rdx
	movq	%rdi, %r8
	callq	memcpy
	movb	$0, (%rbx,%rdi)
	movq	%rbx, %rcx
	callq	wide_path
	movq	%rax, %rdi
	movq	%rax, %rcx
	callq	GetFileAttributesW
	xorl	%r14d, %r14d
	cmpl	$-1, %eax
	setne	%r14b
	movq	%rdi, %rcx
	callq	free
	movq	%rbx, %rcx
	callq	free
	movq	%rsi, %rcx
	callq	gi_drop
	movq	%r14, %rax
	addq	$40, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
.LBB45_3:
	leaq	.Lconst16(%rip), %rcx
	callq	fail
.LBB45_4:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$047,"xr"
	.globl	g_os_same_file
	.p2align	4
g_os_same_file:
	.seh_proc	g_os_same_file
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
	subq	$168, %rsp
	.seh_stackalloc	168
	.seh_endprologue
	movq	%rdx, %rsi
	movq	%rcx, %rdi
	movq	16(%rcx), %r14
	leaq	32(%rcx), %r15
	movq	%r15, %rcx
	xorl	%edx, %edx
	movq	%r14, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB46_25
	leaq	1(%r14), %rax
	cmpq	$1, %rax
	movq	%r14, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB46_24
	movq	%rax, %rbx
	movq	%rax, %rcx
	movq	%r15, %rdx
	movq	%r14, %r8
	callq	memcpy
	movb	$0, (%rbx,%r14)
	movq	16(%rsi), %r15
	leaq	32(%rsi), %r12
	movq	%r12, %rcx
	xorl	%edx, %edx
	movq	%r15, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB46_25
	leaq	1(%r15), %rax
	cmpq	$1, %rax
	movq	%r15, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB46_24
	movq	%rax, %r14
	movq	%rax, %rcx
	movq	%r12, %rdx
	movq	%r15, %r8
	callq	memcpy
	movb	$0, (%r14,%r15)
	movq	%rbx, %rcx
	callq	wide_path
	movq	%rax, %r15
	movq	$0, 48(%rsp)
	movl	$33554432, 40(%rsp)
	movl	$3, 32(%rsp)
	movq	%rax, %rcx
	xorl	%edx, %edx
	movl	$7, %r8d
	xorl	%r9d, %r9d
	callq	CreateFileW
	cmpq	$-1, %rax
	je	.LBB46_8
	movq	%rax, %r12
	leaq	116(%rsp), %rdx
	movq	%rax, %rcx
	callq	GetFileInformationByHandle
	movl	%eax, %ebp
	movq	%r12, %rcx
	callq	CloseHandle
	movq	%r15, %rcx
	callq	free
	testl	%ebp, %ebp
	je	.LBB46_22
	cmpb	$0, (%r14)
	je	.LBB46_10
	movq	%r14, %rcx
	callq	wide_path
	movq	%rax, %r15
	jmp	.LBB46_12
.LBB46_8:
	movq	%r15, %rcx
	callq	free
	jmp	.LBB46_22
.LBB46_10:
	movl	$65536, %ecx
	callq	malloc
	testq	%rax, %rax
	je	.LBB46_24
	movq	%rax, %r15
	xorl	%ecx, %ecx
	movq	%rax, %rdx
	movl	$32768, %r8d
	callq	GetModuleFileNameW
	addl	$-32768, %eax
	cmpl	$-32768, %eax
	jbe	.LBB46_26
.LBB46_12:
	movq	$0, 48(%rsp)
	movl	$33554432, 40(%rsp)
	movl	$3, 32(%rsp)
	xorl	%r13d, %r13d
	movq	%r15, %rcx
	xorl	%edx, %edx
	movl	$7, %r8d
	xorl	%r9d, %r9d
	callq	CreateFileW
	cmpq	$-1, %rax
	je	.LBB46_14
	movq	%rax, %r12
	leaq	64(%rsp), %rdx
	movq	%rax, %rcx
	callq	GetFileInformationByHandle
	movl	%eax, %ebp
	movq	%r12, %rcx
	callq	CloseHandle
	testl	%ebp, %ebp
	setne	%r13b
.LBB46_14:
	movq	%r15, %rcx
	callq	free
	cmpb	$0, (%r14)
	jne	.LBB46_16
	testb	%r13b, %r13b
	je	.LBB46_26
.LBB46_16:
	testb	%r13b, %r13b
	je	.LBB46_22
	movl	144(%rsp), %eax
	cmpl	92(%rsp), %eax
	jne	.LBB46_22
	movl	160(%rsp), %eax
	cmpl	108(%rsp), %eax
	jne	.LBB46_22
	movl	164(%rsp), %eax
	xorl	%r15d, %r15d
	cmpl	112(%rsp), %eax
	sete	%r15b
	jmp	.LBB46_23
.LBB46_22:
	xorl	%r15d, %r15d
.LBB46_23:
	movq	%rbx, %rcx
	callq	free
	movq	%r14, %rcx
	callq	free
	movq	%rdi, %rcx
	callq	gi_drop
	movq	%rsi, %rcx
	callq	gi_drop
	movq	%r15, %rax
	addq	$168, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB46_24:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB46_25:
	leaq	.Lconst16(%rip), %rcx
	callq	fail
.LBB46_26:
	leaq	.Lconst9(%rip), %rcx
	callq	fail
	int3
	.seh_endproc

	.section	.text$048,"xr"
	.globl	g_os_save
	.p2align	4
g_os_save:
	.seh_proc	g_os_save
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
	movq	%r8, %rbx
	movq	%rdx, %rsi
	movq	%rcx, %rdi
	movq	16(%rcx), %r14
	leaq	32(%rcx), %r12
	movq	%r12, %rcx
	xorl	%edx, %edx
	movq	%r14, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB47_3
	leaq	1(%r14), %rax
	cmpq	$1, %rax
	movq	%r14, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB47_4
	movq	%rax, %r15
	movq	%rax, %rcx
	movq	%r12, %rdx
	movq	%r14, %r8
	callq	memcpy
	movb	$0, (%r15,%r14)
	xorl	%r9d, %r9d
	testq	%rbx, %rbx
	setne	%r9b
	movq	16(%rsi), %r8
	leaq	32(%rsi), %rdx
	movq	%r15, %rcx
	callq	save_file
	movl	%eax, %ebx
	movq	%r15, %rcx
	callq	free
	movq	%rdi, %rcx
	callq	gi_drop
	movq	%rsi, %rcx
	callq	gi_drop
	movslq	%ebx, %rax
	addq	$40, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB47_3:
	leaq	.Lconst16(%rip), %rcx
	callq	fail
.LBB47_4:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$049,"xr"
	.p2align	4
save_file:
	.seh_proc	save_file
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
	movl	%r9d, %edi
	movq	%r8, %rbx
	movq	%rdx, %r14
	movq	%rcx, %r15
	callq	wide_path
	movq	%rax, %rsi
	movq	%rax, %rcx
	callq	GetFileAttributesW
	cmpl	$-1, %eax
	je	.LBB48_1
	testb	$3, %dil
	sete	%cl
	testl	$1041, %eax
	setne	%al
	xorl	%ebp, %ebp
	orb	%cl, %al
	je	.LBB48_4
	jmp	.LBB48_27
.LBB48_1:
	xorl	%ebp, %ebp
	cmpl	$1, %edi
	je	.LBB48_27
	callq	GetLastError
	cmpl	$2, %eax
	jne	.LBB48_27
.LBB48_4:
	movq	%r15, %rcx
	callq	strlen
	testq	%rax, %rax
	movl	%edi, 64(%rsp)
	je	.LBB48_9
	movq	%rax, %r13
	movabsq	$35184372090881, %rax
	jmp	.LBB48_6
	.p2align	4
.LBB48_8:
	decq	%r13
	je	.LBB48_9
.LBB48_6:
	movzbl	-1(%r15,%r13), %ecx
	addl	$-47, %ecx
	cmpl	$45, %ecx
	ja	.LBB48_8
	btq	%rcx, %rax
	jae	.LBB48_8
	jmp	.LBB48_10
.LBB48_9:
	xorl	%r13d, %r13d
.LBB48_10:
	leaq	27(%r13), %rax
	cmpq	$1, %rax
	movq	%r13, %rcx
	adcq	$27, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB48_28
	movq	%rax, %r12
	movq	%rax, %rcx
	movq	%r15, %rdx
	movq	%r13, %r8
	callq	memcpy
	movq	%r12, %rbp
	addq	%r13, %rbp
	movl	$32, %edi
	jmp	.LBB48_12
	.p2align	4
.LBB48_15:
	decl	%edi
	je	.LBB48_16
.LBB48_12:
	movq	%rbp, %rcx
	callq	suffix
	movq	%r12, %rcx
	callq	wide_path
	movq	%rax, %r15
	movq	$0, 48(%rsp)
	movl	$128, 40(%rsp)
	movl	$1, 32(%rsp)
	movq	%rax, %rcx
	movl	$1073741824, %edx
	xorl	%r8d, %r8d
	xorl	%r9d, %r9d
	callq	CreateFileW
	cmpq	$-1, %rax
	jne	.LBB48_17
	callq	GetLastError
	movl	%eax, %r13d
	movq	%r15, %rcx
	callq	free
	cmpl	$183, %r13d
	je	.LBB48_15
	cmpl	$80, %r13d
	je	.LBB48_15
.LBB48_16:
	movq	%r12, %rcx
	callq	free
	xorl	%ebp, %ebp
	jmp	.LBB48_27
.LBB48_17:
	movq	%rax, %r13
	movq	%r12, %rcx
	callq	free
	leaq	68(%rsp), %r12
	.p2align	4
.LBB48_18:
	testq	%rbx, %rbx
	je	.LBB48_22
	cmpq	$2147483647, %rbx
	movl	$2147483647, %r8d
	cmovbq	%rbx, %r8
	movq	$0, 32(%rsp)
	movq	%r13, %rcx
	movq	%r14, %rdx
	movq	%r12, %r9
	callq	WriteFile
	testl	%eax, %eax
	je	.LBB48_21
	movl	68(%rsp), %eax
	addq	%rax, %r14
	subq	%rax, %rbx
	testl	%eax, %eax
	jne	.LBB48_18
.LBB48_21:
	movq	%r13, %rcx
	callq	CloseHandle
	jmp	.LBB48_25
.LBB48_22:
	movq	%r13, %rcx
	callq	FlushFileBuffers
	movl	%eax, %ebx
	movq	%r13, %rcx
	callq	CloseHandle
	testl	%eax, %eax
	je	.LBB48_25
	testl	%ebx, %ebx
	je	.LBB48_25
	movl	64(%rsp), %eax
	andl	$3, %eax
	cmpl	$1, %eax
	movl	$8, %r8d
	sbbl	$-1, %r8d
	movq	%r15, %rcx
	movq	%rsi, %rdx
	callq	MoveFileExW
	movl	%eax, %ebp
	testl	%eax, %eax
	jne	.LBB48_26
.LBB48_25:
	movq	%r15, %rcx
	callq	DeleteFileW
	xorl	%ebp, %ebp
.LBB48_26:
	movq	%r15, %rcx
	callq	free
.LBB48_27:
	movq	%rsi, %rcx
	callq	free
	movl	%ebp, %eax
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
.LBB48_28:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$050,"xr"
	.globl	g_os_save_bytes
	.p2align	4
g_os_save_bytes:
	xorl	%r8d, %r8d
	xorl	%r9d, %r9d
	jmp	save_bytes

	.section	.text$051,"xr"
	.p2align	4
save_bytes:
	.seh_proc	save_bytes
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
	movl	%r9d, %ebp
	movl	%r8d, %esi
	movq	%rdx, %r14
	movq	%rcx, %rdi
	movq	16(%rcx), %r15
	leaq	32(%rcx), %r12
	movq	%r12, %rcx
	xorl	%edx, %edx
	movq	%r15, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB50_3
	leaq	1(%r15), %rax
	cmpq	$1, %rax
	movq	%r15, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB50_4
	movq	%rax, %rbx
	movq	%rax, %rcx
	movq	%r12, %rdx
	movq	%r15, %r8
	callq	memcpy
	movb	$0, (%rbx,%r15)
	movq	16(%r14), %r15
	movq	%r14, %rcx
	xorl	%edx, %edx
	movq	%r15, %r8
	movl	%ebp, %r9d
	callq	pack
	movq	%rax, %r12
	testl	%ebp, %ebp
	setne	%bpl
	movq	%r14, %rcx
	callq	gi_drop
	movq	%rdi, %rcx
	callq	gi_drop
	addb	%bpl, %bpl
	movl	%ebp, %ecx
	shlq	%cl, %r15
	movq	%rbx, %rcx
	movq	%r12, %rdx
	movq	%r15, %r8
	movl	%esi, %r9d
	callq	save_file
	movl	%eax, %esi
	movq	%r12, %rcx
	callq	free
	movq	%rbx, %rcx
	callq	free
	movslq	%esi, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r14
	popq	%r15
	retq
.LBB50_3:
	leaq	.Lconst16(%rip), %rcx
	callq	fail
.LBB50_4:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$052,"xr"
	.globl	g_os_publish_binary
	.p2align	4
g_os_publish_binary:
	cmpq	$1, %r8
	movl	$3, %r8d
	sbbl	$0, %r8d
	jmp	save_bytes

	.section	.text$053,"xr"
	.globl	g_os_copy_build
	.p2align	4
g_os_copy_build:
	.seh_proc	g_os_copy_build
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
	movq	%rdx, %rsi
	leaq	40(%rsp), %r8
	movq	$-1, %rdx
	callq	binary_file
	movq	%rax, %rdi
	movq	16(%rsi), %rbx
	leaq	32(%rsi), %r14
	movq	%r14, %rcx
	xorl	%edx, %edx
	movq	%rbx, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB52_3
	leaq	1(%rbx), %rax
	cmpq	$1, %rax
	movq	%rbx, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB52_4
	movq	%rax, %r15
	movq	%rax, %rcx
	movq	%r14, %rdx
	movq	%rbx, %r8
	callq	memcpy
	movb	$0, (%r15,%rbx)
	movq	40(%rsp), %r8
	movq	%r15, %rcx
	movq	%rdi, %rdx
	movl	$4, %r9d
	callq	save_file
	movl	%eax, %ebx
	movq	%rdi, %rcx
	callq	free
	movq	%r15, %rcx
	callq	free
	movq	%rsi, %rcx
	callq	gi_drop
	movslq	%ebx, %rax
	addq	$48, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	popq	%r15
	retq
.LBB52_3:
	leaq	.Lconst16(%rip), %rcx
	callq	fail
.LBB52_4:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$054,"xr"
	.globl	g_os_temp
	.p2align	4
g_os_temp:
	.seh_proc	g_os_temp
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
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movl	$65536, %ecx
	callq	malloc
	testq	%rax, %rax
	je	.LBB53_7
	movq	%rax, %rsi
	movl	$32768, %ecx
	movq	%rax, %rdx
	callq	GetTempPathW
	addl	$-32768, %eax
	cmpl	$-32767, %eax
	jb	.LBB53_8
	movq	%rsi, %rcx
	callq	utf8
	movq	%rax, %rdi
	movq	%rsi, %rcx
	callq	free
	movq	%rdi, %rcx
	callq	strlen
	movq	%rax, %rbx
	addq	$39, %rax
	cmpq	$1, %rax
	movq	%rbx, %rcx
	adcq	$39, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB53_7
	movq	%rax, %rsi
	movq	%rax, %rcx
	movq	%rdi, %rdx
	movq	%rbx, %r8
	callq	memcpy
	movq	%rdi, %rcx
	callq	free
	movq	%rsi, %rdi
	addq	%rbx, %rdi
	movl	$32, %r14d
	.p2align	4
.LBB53_5:
	movq	%rdi, %rcx
	callq	suffix
	movq	%rsi, %rcx
	callq	wide_path
	movq	%rax, %rbx
	movq	%rax, %rcx
	xorl	%edx, %edx
	callq	CreateDirectoryW
	movl	%eax, %ebp
	movq	%rbx, %rcx
	callq	free
	testl	%ebp, %ebp
	jne	.LBB53_6
	decl	%r14d
	jne	.LBB53_5
.LBB53_8:
	movq	%rsi, %rcx
	callq	free
	leaq	.Lconst21(%rip), %rcx
	callq	fail
.LBB53_6:
	addq	$26, %rdi
	leaq	.Lconst22(%rip), %rdx
	movl	$13, %r8d
	movq	%rdi, %rcx
	callq	memcpy
	movl	$24, %ecx
	callq	malloc
	testq	%rax, %rax
	je	.LBB53_7
	movq	temporary(%rip), %rcx
	movq	%rcx, (%rax)
	movq	%rsi, 8(%rax)
	movq	$0, 16(%rax)
	movq	%rax, temporary(%rip)
	movq	%rsi, %rcx
	callq	strlen
	movq	%rsi, %rcx
	movq	%rax, %rdx
	addq	$32, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r14
	jmp	gi_string
.LBB53_7:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$055,"xr"
	.globl	gi_cleanup_temps
	.p2align	4
gi_cleanup_temps:
	.seh_proc	gi_cleanup_temps
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	jmp	.LBB54_1
.LBB54_8:
	movb	$0, -1(%rdi,%rax)
	movq	%rdi, %rcx
	movl	$1, %edx
	callq	remove_temporary
	.p2align	4
.LBB54_9:
	movq	8(%rsi), %rcx
	callq	free
	movq	%rsi, %rcx
	callq	free
.LBB54_1:
	movq	temporary(%rip), %rsi
	testq	%rsi, %rsi
	je	.LBB54_10
	movq	(%rsi), %rax
	movq	%rax, temporary(%rip)
	movq	8(%rsi), %rdi
	movq	16(%rsi), %rcx
	testq	%rcx, %rcx
	je	.LBB54_4
	callq	CloseHandle
	movq	$0, 16(%rsi)
	testl	%eax, %eax
	je	.LBB54_9
.LBB54_4:
	movq	%rdi, %rcx
	xorl	%edx, %edx
	callq	remove_temporary
	testl	%eax, %eax
	je	.LBB54_9
	movq	%rdi, %rcx
	callq	strlen
	testq	%rax, %rax
	je	.LBB54_9
	.p2align	4
.LBB54_7:
	cmpb	$47, -1(%rdi,%rax)
	je	.LBB54_8
	decq	%rax
	jne	.LBB54_7
	jmp	.LBB54_9
.LBB54_10:
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$056,"xr"
	.globl	g_os_remove
	.p2align	4
g_os_remove:
	.seh_proc	g_os_remove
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
	movq	%rcx, %rsi
	movq	16(%rcx), %rbx
	leaq	32(%rcx), %r14
	movq	%r14, %rcx
	xorl	%edx, %edx
	movq	%rbx, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB55_20
	leaq	1(%rbx), %rax
	cmpq	$1, %rax
	movq	%rbx, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB55_21
	movq	%rax, %rdi
	movq	%rax, %rcx
	movq	%r14, %rdx
	movq	%rbx, %r8
	callq	memcpy
	movb	$0, (%rdi,%rbx)
	movq	temporary(%rip), %rax
	testq	%rax, %rax
	je	.LBB55_18
	leaq	temporary(%rip), %r14
	xorl	%ebx, %ebx
	.p2align	4
.LBB55_4:
	movq	8(%rax), %rcx
	movq	%rdi, %rdx
	callq	strcmp
	movq	(%r14), %r15
	testl	%eax, %eax
	je	.LBB55_7
	movq	(%r15), %rax
	movq	%r15, %r14
	testq	%rax, %rax
	jne	.LBB55_4
	jmp	.LBB55_19
.LBB55_7:
	testq	%r15, %r15
	je	.LBB55_18
	movq	16(%r15), %rcx
	testq	%rcx, %rcx
	je	.LBB55_10
	callq	CloseHandle
	movq	$0, 16(%r15)
	testl	%eax, %eax
	je	.LBB55_18
.LBB55_10:
	xorl	%ebx, %ebx
	movq	%rdi, %rcx
	xorl	%edx, %edx
	callq	remove_temporary
	testl	%eax, %eax
	je	.LBB55_19
	movq	%rdi, %rcx
	callq	strlen
	xorl	%ebx, %ebx
	testq	%rax, %rax
	je	.LBB55_19
	.p2align	4
.LBB55_12:
	cmpb	$47, -1(%rdi,%rax)
	je	.LBB55_16
	decq	%rax
	jne	.LBB55_12
	jmp	.LBB55_19
.LBB55_16:
	movb	$0, -1(%rdi,%rax)
	movq	%rdi, %rcx
	movl	$1, %edx
	callq	remove_temporary
	testl	%eax, %eax
	je	.LBB55_18
	movq	(%r14), %rbx
	movq	(%rbx), %rax
	movq	%rax, (%r14)
	movq	8(%rbx), %rcx
	callq	free
	movq	%rbx, %rcx
	callq	free
	movl	$1, %ebx
	jmp	.LBB55_19
.LBB55_18:
	xorl	%ebx, %ebx
.LBB55_19:
	movq	%rdi, %rcx
	callq	free
	movq	%rsi, %rcx
	callq	gi_drop
	movq	%rbx, %rax
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	popq	%r15
	retq
.LBB55_20:
	leaq	.Lconst16(%rip), %rcx
	callq	fail
.LBB55_21:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$057,"xr"
	.globl	g_os_run
	.p2align	4
g_os_run:
	.seh_proc	g_os_run
	subq	$56, %rsp
	.seh_stackalloc	56
	.seh_endprologue
	movq	$-1, 48(%rsp)
	movq	$-1, 40(%rsp)
	movq	$0, 32(%rsp)
	xorl	%r8d, %r8d
	xorl	%r9d, %r9d
	callq	execute
	nop
	addq	$56, %rsp
	retq
	.seh_endproc

	.section	.rdata$058,"dr"
	.p2align	4
.Lconst23:
	.zero	16,92

	.section	.text$059,"xr"
	.p2align	4
execute:
	.seh_proc	execute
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
	subq	$360, %rsp
	.seh_stackalloc	360
	.seh_endprologue
	movq	%r9, %r13
	movq	%r8, %rbp
	movq	%rdx, %r14
	movq	464(%rsp), %r15
	movq	$0, trial_peak(%rip)
	testq	%r8, %r8
	setne	%bl
	movq	16(%rdx), %rsi
	testq	%r9, %r9
	sete	%al
	orb	%bl, %al
	cmpq	$256, %rsi
	setb	%dl
	orb	%al, %dl
	movabsq	$2305843009213693950, %rax
	cmpq	%rax, %rsi
	setb	%al
	andb	%dl, %al
	movq	$-1, %rdi
	cmpb	$1, %al
	jne	.LBB57_124
	movq	%rcx, 144(%rsp)
	leaq	16(,%rsi,8), %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB57_125
	movq	%rax, %r12
	movq	%rbp, 120(%rsp)
	movq	144(%rsp), %rax
	movq	16(%rax), %rdi
	leaq	32(%rax), %r15
	movq	%r15, %rcx
	xorl	%edx, %edx
	movq	%rdi, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB57_126
	movq	%r13, 96(%rsp)
	leaq	1(%rdi), %rax
	cmpq	$1, %rax
	movq	%rdi, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB57_125
	movq	%rax, %rbp
	movq	%rax, %rcx
	movq	%r15, %rdx
	movq	%rdi, %r8
	callq	memcpy
	movb	$0, (%rbp,%rdi)
	movq	%rbp, (%r12)
	testq	%rsi, %rsi
	je	.LBB57_9
	xorl	%edi, %edi
	.p2align	4
.LBB57_6:
	movq	%r14, %rcx
	movq	%rdi, %rdx
	callq	gi_at
	movq	%rax, %r15
	movq	16(%rax), %rbp
	addq	$32, %r15
	movq	%r15, %rcx
	xorl	%edx, %edx
	movq	%rbp, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB57_126
	leaq	1(%rbp), %rax
	cmpq	$1, %rax
	movq	%rbp, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB57_125
	movq	%rax, %r13
	movq	%rax, %rcx
	movq	%r15, %rdx
	movq	%rbp, %r8
	callq	memcpy
	movb	$0, (%r13,%rbp)
	movq	%r13, 8(%r12,%rdi,8)
	incq	%rdi
	cmpq	%rdi, %rsi
	jne	.LBB57_6
.LBB57_9:
	movq	$0, 8(%r12,%rsi,8)
	movq	120(%rsp), %rax
	testq	%rax, %rax
	movb	%bl, 112(%rsp)
	je	.LBB57_14
	movq	16(%rax), %rdi
	testq	%rdi, %rdi
	movq	96(%rsp), %r13
	movq	464(%rsp), %rbp
	je	.LBB57_15
	leaq	32(%rax), %r15
	movq	%r15, %rcx
	xorl	%edx, %edx
	movq	%rdi, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB57_126
	movl	$0, 92(%rsp)
	leaq	1(%rdi), %rax
	cmpq	$1, %rax
	movq	%rdi, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB57_125
	movq	%rax, %rbx
	movq	%rax, %rcx
	movq	%r15, %rdx
	movq	%rdi, %r8
	callq	memcpy
	movb	$0, (%rbx,%rdi)
	jmp	.LBB57_16
.LBB57_14:
	movl	$0, 92(%rsp)
	xorl	%ebx, %ebx
	movq	96(%rsp), %r13
	movq	464(%rsp), %rbp
	jmp	.LBB57_16
.LBB57_15:
	movl	$0, 92(%rsp)
	xorl	%ebx, %ebx
.LBB57_16:
	movq	%rbx, 136(%rsp)
	testq	%r13, %r13
	je	.LBB57_23
	movq	16(%r13), %rdi
	leaq	32(%r13), %r15
	movq	%r15, %rcx
	xorl	%edx, %edx
	movq	%rdi, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB57_126
	leaq	1(%rdi), %rax
	cmpq	$1, %rax
	movq	%rdi, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB57_125
	movq	%rax, %rbx
	movq	%rax, %rcx
	movq	%r15, %rdx
	movq	%rdi, %r8
	callq	memcpy
	movb	$0, (%rbx,%rdi)
	testq	%rbp, %rbp
	je	.LBB57_24
.LBB57_20:
	movq	16(%rbp), %rdi
	leaq	32(%rbp), %r15
	movq	%r15, %rcx
	xorl	%edx, %edx
	movq	%rdi, %r8
	callq	memchr
	testq	%rax, %rax
	jne	.LBB57_126
	leaq	1(%rdi), %rax
	cmpq	$1, %rax
	movq	%rdi, %rcx
	adcq	$1, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB57_125
	movq	%rax, %rbp
	movq	%rax, %rcx
	movq	%r15, %rdx
	movq	%rdi, %r8
	callq	memcpy
	movb	$0, (%rbp,%rdi)
	jmp	.LBB57_25
.LBB57_23:
	xorl	%ebx, %ebx
	testq	%rbp, %rbp
	jne	.LBB57_20
.LBB57_24:
	xorl	%ebp, %ebp
.LBB57_25:
	movq	%rbp, 128(%rsp)
	movq	(%r12), %rcx
	testq	%rcx, %rcx
	je	.LBB57_30
	movq	%r12, %r15
	addq	$8, %r15
	movl	$1, %ebp
	movq	$-1, %rdi
	.p2align	4
.LBB57_27:
	callq	strlen
	cmpq	$131071, %rax
	ja	.LBB57_121
	cmpq	$262144, %rbp
	ja	.LBB57_121
	leaq	3(%rbp,%rax,2), %rbp
	movq	(%r15), %rcx
	addq	$8, %r15
	testq	%rcx, %rcx
	jne	.LBB57_27
	jmp	.LBB57_31
.LBB57_30:
	movl	$1, %ebp
.LBB57_31:
	movq	%rbp, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB57_125
	movq	%rax, %rbp
	cmpq	$0, (%r12)
	movq	%rax, %rcx
	je	.LBB57_54
	xorl	%eax, %eax
	movaps	.Lconst23(%rip), %xmm0
	movq	%rbp, %rcx
	jmp	.LBB57_35
	.p2align	4
.LBB57_34:
	movb	$34, (%rcx)
	incq	%rcx
	cmpq	$0, 8(%r12,%rax,8)
	leaq	1(%rax), %rax
	je	.LBB57_54
.LBB57_35:
	testq	%rax, %rax
	je	.LBB57_37
	movb	$32, (%rcx)
	incq	%rcx
.LBB57_37:
	movb	$34, (%rcx)
	incq	%rcx
	movq	(%r12,%rax,8), %rdx
	movzbl	(%rdx), %r9d
	testb	%r9b, %r9b
	je	.LBB57_34
	.p2align	4
.LBB57_38:
	xorl	%r10d, %r10d
	xorl	%r8d, %r8d
	cmpb	$92, %r9b
	jne	.LBB57_40
	.p2align	4
.LBB57_39:
	movzbl	1(%rdx,%r8), %r9d
	incq	%r8
	addq	$2, %r10
	cmpb	$92, %r9b
	je	.LBB57_39
.LBB57_40:
	movzbl	%r9b, %r11d
	testl	%r11d, %r11d
	je	.LBB57_43
	cmpl	$34, %r11d
	je	.LBB57_43
	movq	%r8, %r10
.LBB57_43:
	xorl	%r11d, %r11d
	cmpb	$34, %r9b
	sete	%r11b
	addq	%r10, %r11
	je	.LBB57_52
	cmpq	$32, %r11
	jae	.LBB57_46
	movq	%r11, %r9
	movq	%rcx, %r10
	jmp	.LBB57_49
	.p2align	4
.LBB57_46:
	movq	%r11, %rdi
	andq	$-32, %rdi
	movl	%r11d, %r9d
	andl	$31, %r9d
	leaq	(%rcx,%rdi), %r10
	xorl	%r15d, %r15d
	.p2align	4
.LBB57_47:
	movups	%xmm0, (%rcx,%r15)
	movups	%xmm0, 16(%rcx,%r15)
	addq	$32, %r15
	cmpq	%r15, %rdi
	jne	.LBB57_47
	cmpq	%rdi, %r11
	je	.LBB57_51
.LBB57_49:
	movq	%r10, %rcx
	.p2align	4
.LBB57_50:
	leaq	1(%rcx), %r10
	movb	$92, (%rcx)
	movq	%r10, %rcx
	decq	%r9
	jne	.LBB57_50
.LBB57_51:
	movzbl	(%rdx,%r8), %r9d
	movq	%r10, %rcx
.LBB57_52:
	testb	%r9b, %r9b
	je	.LBB57_34
	movb	%r9b, (%rcx)
	movzbl	1(%rdx,%r8), %r9d
	addq	%r8, %rdx
	incq	%rdx
	incq	%rcx
	testb	%r9b, %r9b
	jne	.LBB57_38
	jmp	.LBB57_34
.LBB57_54:
	movl	92(%rsp), %eax
	movzbl	112(%rsp), %edx
	movb	%dl, %al
	movl	%eax, 92(%rsp)
	movb	$0, (%rcx)
	movq	%rbp, %rcx
	callq	wide
	movq	%rax, %rdi
	movq	%rbp, %rcx
	callq	free
	movq	$-1, %rax
	.p2align	4
.LBB57_55:
	cmpw	$0, 2(%rdi,%rax,2)
	leaq	1(%rax), %rax
	jne	.LBB57_55
	cmpq	$32768, %rax
	jae	.LBB57_61
	movq	%rbx, 112(%rsp)
	movq	(%r12), %rcx
	callq	wide_path
	movq	%rax, 104(%rsp)
	movq	temporary(%rip), %rax
	testq	%rax, %rax
	movq	120(%rsp), %r13
	je	.LBB57_66
	movq	(%r12), %r15
	leaq	temporary(%rip), %rbx
	.p2align	4
.LBB57_59:
	movq	8(%rax), %rcx
	movq	%r15, %rdx
	callq	strcmp
	movq	(%rbx), %rbx
	testl	%eax, %eax
	je	.LBB57_62
	movq	(%rbx), %rax
	testq	%rax, %rax
	jne	.LBB57_59
	jmp	.LBB57_66
.LBB57_61:
	movq	%rdi, %rcx
	callq	free
	movq	$-1, %rdi
	jmp	.LBB57_121
.LBB57_62:
	testq	%rbx, %rbx
	je	.LBB57_66
	cmpq	$0, 16(%rbx)
	jne	.LBB57_66
	movq	$0, 48(%rsp)
	movl	$69206016, 40(%rsp)
	movl	$3, 32(%rsp)
	movq	104(%rsp), %rcx
	movl	$65536, %edx
	movl	$7, %r8d
	xorl	%r9d, %r9d
	callq	CreateFileW
	cmpq	$-1, %rax
	je	.LBB57_66
	movq	%rax, 16(%rbx)
.LBB57_66:
	testq	%r13, %r13
	setne	%al
	xorps	%xmm0, %xmm0
	movaps	%xmm0, 176(%rsp)
	movaps	%xmm0, 224(%rsp)
	movaps	%xmm0, 240(%rsp)
	movaps	%xmm0, 208(%rsp)
	movaps	%xmm0, 192(%rsp)
	movl	$104, 176(%rsp)
	movl	$256, 236(%rsp)
	movq	112(%rsp), %r15
	testq	%r15, %r15
	sete	%cl
	orb	%al, %cl
	movb	%cl, 91(%rsp)
	leaq	.Lconst24(%rip), %rdx
	cmovneq	136(%rsp), %rdx
	xorl	%r13d, %r13d
	xorl	%ecx, %ecx
	xorl	%r8d, %r8d
	callq	redirect
	movq	%rax, %rbp
	movq	%rax, 256(%rsp)
	movl	$1, %ecx
	movq	%r15, %rdx
	movl	92(%rsp), %ebx
	movl	%ebx, %r8d
	callq	redirect
	movq	%rax, %r15
	movq	%rax, 264(%rsp)
	movl	$2, %ecx
	movq	128(%rsp), %rdx
	movl	%ebx, %r8d
	callq	redirect
	movq	%rax, 272(%rsp)
	cmpq	$-1, %rbp
	je	.LBB57_86
	cmpq	$-1, %r15
	movq	480(%rsp), %rbx
	je	.LBB57_87
	cmpq	$-1, %rax
	movq	104(%rsp), %r15
	je	.LBB57_70
	leaq	152(%rsp), %rax
	movq	%rax, 72(%rsp)
	leaq	176(%rsp), %rax
	movq	%rax, 64(%rsp)
	xorps	%xmm0, %xmm0
	movups	%xmm0, 48(%rsp)
	movl	$0, 40(%rsp)
	movl	$1, 32(%rsp)
	movq	%r15, %rcx
	movq	%rdi, %rdx
	xorl	%r8d, %r8d
	xorl	%r9d, %r9d
	callq	CreateProcessW
	testl	%eax, %eax
	setne	%r13b
	movq	256(%rsp), %rbp
.LBB57_70:
	cmpq	$-1, %rbp
	je	.LBB57_72
.LBB57_71:
	movq	%rbp, %rcx
	callq	CloseHandle
.LBB57_72:
	movq	264(%rsp), %rcx
	cmpq	$-1, %rcx
	je	.LBB57_74
	callq	CloseHandle
.LBB57_74:
	movq	272(%rsp), %rcx
	cmpq	$-1, %rcx
	je	.LBB57_76
	callq	CloseHandle
.LBB57_76:
	movq	%r15, %rcx
	callq	free
	movq	%rdi, %rcx
	callq	free
	movq	$-1, %rdi
	testb	%r13b, %r13b
	movq	96(%rsp), %r13
	je	.LBB57_120
	movq	160(%rsp), %rcx
	callq	CloseHandle
	cmpq	$0, 472(%rsp)
	js	.LBB57_85
	cmpq	$0, g_os_now.frequency(%rip)
	jne	.LBB57_81
	leaq	g_os_now.frequency(%rip), %rcx
	callq	QueryPerformanceFrequency
	testl	%eax, %eax
	je	.LBB57_127
	cmpq	$0, g_os_now.frequency(%rip)
.LBB57_81:
	jle	.LBB57_127
	leaq	288(%rsp), %rcx
	callq	QueryPerformanceCounter
	testl	%eax, %eax
	je	.LBB57_127
	movq	288(%rsp), %rax
	movq	g_os_now.frequency(%rip), %rcx
	movq	%rax, %rdx
	orq	%rcx, %rdx
	shrq	$32, %rdx
	je	.LBB57_88
	cqto
	idivq	%rcx
	jmp	.LBB57_89
.LBB57_85:
	xorl	%r15d, %r15d
	movzbl	91(%rsp), %r8d
	jmp	.LBB57_93
.LBB57_86:
	movq	480(%rsp), %rbx
.LBB57_87:
	movq	104(%rsp), %r15
	cmpq	$-1, %rbp
	jne	.LBB57_71
	jmp	.LBB57_72
.LBB57_88:
	xorl	%edx, %edx
	divl	%ecx
.LBB57_89:
	movzbl	91(%rsp), %r8d
	imulq	$-1000000000, %rax, %r15
	imulq	$1000000000, %rdx, %rax
	movq	%rax, %rdx
	orq	%rcx, %rdx
	shrq	$32, %rdx
	je	.LBB57_91
	xorl	%edx, %edx
	divq	%rcx
	jmp	.LBB57_92
.LBB57_91:
	xorl	%edx, %edx
	divl	%ecx
.LBB57_92:
	subq	%rax, %r15
.LBB57_93:
	movzbl	%r8b, %ebp
	negl	%ebp
	orl	$1, %ebp
	leaq	288(%rsp), %r13
	.p2align	4
.LBB57_94:
	movq	152(%rsp), %rcx
	movl	%ebp, %edx
	callq	WaitForSingleObject
	movl	%eax, %edi
	movq	152(%rsp), %rcx
	movl	$72, 288(%rsp)
	movq	%r13, %rdx
	movl	$72, %r8d
	callq	K32GetProcessMemoryInfo
	cmpl	$1, %eax
	movl	$0, %ecx
	sbbq	%rcx, %rcx
	orq	296(%rsp), %rcx
	movq	trial_peak(%rip), %rax
	cmpq	%rax, %rcx
	jle	.LBB57_96
	movq	%rcx, trial_peak(%rip)
	movq	%rcx, %rax
.LBB57_96:
	cmpl	$258, %edi
	jne	.LBB57_116
	movl	cancelled(%rip), %ecx
	movq	$-2, %rdi
	testl	%ecx, %ecx
	jne	.LBB57_115
	cmpq	$0, 472(%rsp)
	js	.LBB57_112
	cmpq	$0, g_os_now.frequency(%rip)
	jne	.LBB57_102
	leaq	g_os_now.frequency(%rip), %rcx
	callq	QueryPerformanceFrequency
	testl	%eax, %eax
	je	.LBB57_127
	cmpq	$0, g_os_now.frequency(%rip)
.LBB57_102:
	jle	.LBB57_127
	movq	%r13, %rcx
	callq	QueryPerformanceCounter
	testl	%eax, %eax
	je	.LBB57_127
	movq	288(%rsp), %rax
	movq	g_os_now.frequency(%rip), %r8
	movq	%rax, %rcx
	orq	%r8, %rcx
	shrq	$32, %rcx
	je	.LBB57_106
	cqto
	idivq	%r8
	movq	%rax, %rcx
	jmp	.LBB57_107
.LBB57_106:
	xorl	%edx, %edx
	divl	%r8d
	movl	%eax, %ecx
.LBB57_107:
	imulq	$1000000000, %rdx, %rax
	movq	%rax, %rdx
	orq	%r8, %rdx
	shrq	$32, %rdx
	je	.LBB57_109
	xorl	%edx, %edx
	divq	%r8
	jmp	.LBB57_110
.LBB57_109:
	xorl	%edx, %edx
	divl	%r8d
.LBB57_110:
	imulq	$1000000000, %rcx, %rcx
	addq	%r15, %rcx
	addq	%rax, %rcx
	cmpq	472(%rsp), %rcx
	jge	.LBB57_115
	movq	trial_peak(%rip), %rax
.LBB57_112:
	testq	%rbx, %rbx
	js	.LBB57_94
	cmpq	%rbx, %rax
	jl	.LBB57_94
	movq	$-3, %rdi
.LBB57_115:
	movq	152(%rsp), %rcx
	movl	$1, %edx
	callq	TerminateProcess
	movq	152(%rsp), %rcx
	movl	$-1, %edx
	callq	WaitForSingleObject
	jmp	.LBB57_119
.LBB57_116:
	testl	%edi, %edi
	jne	.LBB57_118
	movq	152(%rsp), %rcx
	leaq	288(%rsp), %rdx
	callq	GetExitCodeProcess
	xorl	%ecx, %ecx
	cmpl	$1, %eax
	sbbq	%rcx, %rcx
	movl	288(%rsp), %eax
	orq	%rax, %rcx
	cmpq	%rbx, trial_peak(%rip)
	movq	$-3, %rdi
	cmovlq	%rcx, %rdi
	testq	%rbx, %rbx
	cmovsq	%rcx, %rdi
	jmp	.LBB57_119
.LBB57_118:
	movq	$-1, %rdi
.LBB57_119:
	movq	96(%rsp), %r13
	movq	152(%rsp), %rcx
	callq	CloseHandle
.LBB57_120:
	movq	112(%rsp), %rbx
.LBB57_121:
	movq	136(%rsp), %rcx
	callq	free
	movq	%rbx, %rcx
	callq	free
	movq	128(%rsp), %rcx
	callq	free
	incq	%rsi
	xorl	%ebx, %ebx
	.p2align	4
.LBB57_122:
	movq	(%r12,%rbx,8), %rcx
	callq	free
	incq	%rbx
	cmpq	%rbx, %rsi
	jne	.LBB57_122
	movq	%r12, %rcx
	callq	free
	movq	464(%rsp), %r15
	movq	120(%rsp), %rbp
	movq	144(%rsp), %rcx
.LBB57_124:
	callq	gi_drop
	movq	%r14, %rcx
	callq	gi_drop
	movq	%rbp, %rcx
	callq	gi_drop
	movq	%r13, %rcx
	callq	gi_drop
	movq	%r15, %rcx
	callq	gi_drop
	movq	%rdi, %rax
	addq	$360, %rsp
	popq	%rbx
	popq	%rbp
	popq	%rdi
	popq	%rsi
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	retq
.LBB57_125:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
.LBB57_126:
	leaq	.Lconst16(%rip), %rcx
	callq	fail
.LBB57_127:
	leaq	.Lconst8(%rip), %rcx
	callq	fail
	int3
	.seh_endproc

	.section	.text$060,"xr"
	.globl	g_os_run_capture
	.p2align	4
g_os_run_capture:
	.seh_proc	g_os_run_capture
	subq	$56, %rsp
	.seh_stackalloc	56
	.seh_endprologue
	movq	96(%rsp), %rax
	movq	%rax, 32(%rsp)
	movq	$-1, 48(%rsp)
	movq	$-1, 40(%rsp)
	callq	execute
	nop
	addq	$56, %rsp
	retq
	.seh_endproc

	.section	.text$061,"xr"
	.globl	g_os_trial
	.p2align	4
g_os_trial:
	.seh_proc	g_os_trial
	subq	$56, %rsp
	.seh_stackalloc	56
	.seh_endprologue
	movq	%r8, %rax
	movaps	96(%rsp), %xmm0
	movups	%xmm0, 40(%rsp)
	movq	%r9, 32(%rsp)
	xorl	%r8d, %r8d
	movq	%rax, %r9
	callq	execute
	nop
	addq	$56, %rsp
	retq
	.seh_endproc

	.section	.text$062,"xr"
	.p2align	4
sha_block:
	.seh_proc	sha_block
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
	subq	$312, %rsp
	.seh_stackalloc	312
	.seh_endprologue
	xorl	%eax, %eax
	.p2align	4
.LBB60_1:
	movl	(%rdx,%rax,4), %r8d
	bswapl	%r8d
	movl	%r8d, 48(%rsp,%rax,4)
	incq	%rax
	cmpq	$16, %rax
	jne	.LBB60_1
	movl	$16, %eax
	movl	48(%rsp), %r8d
	.p2align	4
.LBB60_3:
	movl	-12(%rsp,%rax,4), %edx
	movl	40(%rsp,%rax,4), %r9d
	movl	%edx, %r10d
	roll	$25, %r10d
	movl	%edx, %r11d
	roll	$14, %r11d
	xorl	%r10d, %r11d
	movl	%edx, %r10d
	shrl	$3, %r10d
	xorl	%r11d, %r10d
	addl	%r8d, %r10d
	movl	%r9d, %r8d
	roll	$15, %r8d
	movl	%r9d, %r11d
	roll	$13, %r11d
	xorl	%r8d, %r11d
	shrl	$10, %r9d
	xorl	%r11d, %r9d
	addl	20(%rsp,%rax,4), %r10d
	addl	%r9d, %r10d
	movl	%r10d, 48(%rsp,%rax,4)
	incq	%rax
	movl	%edx, %r8d
	cmpq	$64, %rax
	jne	.LBB60_3
	movl	(%rcx), %r12d
	movl	4(%rcx), %esi
	movl	8(%rcx), %edx
	movl	12(%rcx), %r11d
	movl	16(%rcx), %r8d
	movl	20(%rcx), %ebp
	movl	24(%rcx), %ebx
	movq	%rcx, 40(%rsp)
	movl	28(%rcx), %r9d
	xorl	%r14d, %r14d
	leaq	sha_block.k(%rip), %rcx
	movl	%r12d, 8(%rsp)
	movl	%esi, 12(%rsp)
	movl	%r9d, 36(%rsp)
	movl	%ebx, 32(%rsp)
	movl	%ebp, 28(%rsp)
	movl	%r8d, 24(%rsp)
	movl	%r11d, 20(%rsp)
	movl	%edx, 16(%rsp)
	.p2align	4
.LBB60_5:
	movl	%edx, %r10d
	movl	%r8d, %edi
	movl	%ebp, %r13d
	roll	$26, %r8d
	movl	%ebx, %r15d
	movl	%edi, %ebx
	roll	$21, %ebx
	movl	%esi, %edx
	movl	%edi, %ebp
	roll	$7, %ebp
	movl	%r12d, %esi
	roll	$30, %r12d
	xorl	%r8d, %ebx
	movl	%esi, %r8d
	roll	$19, %r8d
	xorl	%ebx, %ebp
	movl	%esi, %ebx
	roll	$10, %ebx
	xorl	%r12d, %r8d
	xorl	%r8d, %ebx
	movl	%r13d, %eax
	xorl	%r15d, %eax
	andl	%edi, %eax
	xorl	%r15d, %eax
	addl	%r9d, %eax
	addl	%ebp, %eax
	addl	(%r14,%rcx), %eax
	addl	48(%rsp,%r14), %eax
	movl	%edx, %r8d
	xorl	%r10d, %r8d
	andl	%esi, %r8d
	movl	%edx, %r12d
	andl	%r10d, %r12d
	xorl	%r8d, %r12d
	addl	%ebx, %r12d
	movl	%r11d, %r8d
	addl	%eax, %r8d
	addl	%eax, %r12d
	addq	$4, %r14
	movl	%r15d, %r9d
	movl	%r13d, %ebx
	movl	%edi, %ebp
	movl	%r10d, %r11d
	cmpq	$256, %r14
	jne	.LBB60_5
	addl	8(%rsp), %r12d
	movq	40(%rsp), %rax
	movl	%r12d, (%rax)
	addl	12(%rsp), %esi
	movl	%esi, 4(%rax)
	addl	16(%rsp), %edx
	movl	%edx, 8(%rax)
	addl	20(%rsp), %r10d
	movl	%r10d, 12(%rax)
	addl	24(%rsp), %r8d
	movl	%r8d, 16(%rax)
	addl	28(%rsp), %edi
	movl	%edi, 20(%rax)
	addl	32(%rsp), %r13d
	movl	%r13d, 24(%rax)
	addl	36(%rsp), %r15d
	movl	%r15d, 28(%rax)
	addq	$312, %rsp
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

	.section	.text$063,"xr"
	.p2align	4
wide_path:
	.seh_proc	wide_path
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
	callq	wide
	movq	%rax, %rdi
	movq	%rsi, %rcx
	callq	strlen
	cmpq	$225, %rax
	jae	.LBB61_2
.LBB61_1:
	movq	%rdi, %rsi
	jmp	.LBB61_14
.LBB61_2:
	cmpw	$92, (%rdi)
	jne	.LBB61_6
	cmpw	$92, 2(%rdi)
	jne	.LBB61_6
	cmpw	$63, 4(%rdi)
	je	.LBB61_1
.LBB61_6:
	movl	$65552, %ecx
	callq	malloc
	testq	%rax, %rax
	je	.LBB61_15
	movq	%rax, %rsi
	leaq	16(%rax), %rbx
	movq	%rdi, %rcx
	movl	$32768, %edx
	movq	%rbx, %r8
	xorl	%r9d, %r9d
	callq	GetFullPathNameW
	movl	%eax, %r14d
	leal	-32760(%r14), %eax
	cmpl	$-32760, %eax
	ja	.LBB61_9
	movq	%rsi, %rcx
	callq	free
	movq	%rdi, %rsi
	jmp	.LBB61_14
.LBB61_9:
	movq	%rdi, %rcx
	callq	free
	cmpw	$92, (%rbx)
	jne	.LBB61_12
	cmpw	$92, 18(%rsi)
	jne	.LBB61_12
	decl	%r14d
	addq	%r14, %r14
	movq	%rsi, %rdx
	addq	$20, %rdx
	movq	%rbx, %rcx
	movq	%r14, %r8
	callq	memmove
	leaq	.Lconst25(%rip), %rdx
	movl	$16, %r8d
	jmp	.LBB61_13
.LBB61_12:
	leal	2(,%r14,2), %r8d
	movq	%rsi, %rcx
	addq	$8, %rcx
	movq	%rbx, %rdx
	callq	memmove
	leaq	.Lconst26(%rip), %rdx
	movl	$8, %r8d
.LBB61_13:
	movq	%rsi, %rcx
	callq	memcpy
.LBB61_14:
	movq	%rsi, %rax
	addq	$40, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
.LBB61_15:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$064,"xr"
	.p2align	4
wide:
	.seh_proc	wide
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
	movl	$0, 40(%rsp)
	movq	$0, 32(%rsp)
	movl	$65001, %ecx
	movl	$8, %edx
	movq	%rsi, %r8
	movl	$-1, %r9d
	callq	MultiByteToWideChar
	testl	%eax, %eax
	je	.LBB62_3
	movl	%eax, %ebx
	movslq	%eax, %rcx
	addq	%rcx, %rcx
	callq	malloc
	testq	%rax, %rax
	je	.LBB62_4
	movq	%rax, %rdi
	movl	%ebx, 40(%rsp)
	movq	%rax, 32(%rsp)
	movl	$65001, %ecx
	movl	$8, %edx
	movq	%rsi, %r8
	movl	$-1, %r9d
	callq	MultiByteToWideChar
	testl	%eax, %eax
	je	.LBB62_3
	movq	%rdi, %rax
	addq	$48, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB62_3:
	leaq	.Lconst27(%rip), %rcx
	callq	fail
.LBB62_4:
	leaq	.Lconst3(%rip), %rcx
	movl	$12, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$065,"xr"
	.p2align	4
suffix:
	.seh_proc	suffix
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%rcx, %rsi
	callq	GetCurrentProcessId
	movl	%eax, %edi
	shlq	$32, %rdi
	movq	suffix.serial(%rip), %rbx
	incq	%rbx
	movq	%rbx, suffix.serial(%rip)
	xorq	%rbx, %rdi
	leaq	temp_prefix(%rip), %rdx
	movl	$10, %r8d
	movq	%rsi, %rcx
	callq	memcpy
	movl	%ebx, %ecx
	andl	$15, %ecx
	leaq	suffix.digits(%rip), %rax
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 10(%rsi)
	movl	%ebx, %ecx
	shrl	$4, %ecx
	andl	$15, %ecx
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 11(%rsi)
	movl	%ebx, %ecx
	shrl	$8, %ecx
	andl	$15, %ecx
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 12(%rsi)
	movl	%ebx, %ecx
	shrl	$12, %ecx
	andl	$15, %ecx
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 13(%rsi)
	movl	%ebx, %ecx
	shrl	$16, %ecx
	andl	$15, %ecx
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 14(%rsi)
	movl	%ebx, %ecx
	shrl	$20, %ecx
	andl	$15, %ecx
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 15(%rsi)
	movl	%ebx, %ecx
	shrl	$24, %ecx
	andl	$15, %ecx
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 16(%rsi)
	shrl	$28, %ebx
	movzbl	(%rbx,%rax), %ecx
	movb	%cl, 17(%rsi)
	movq	%rdi, %rcx
	shrq	$32, %rcx
	andl	$15, %ecx
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 18(%rsi)
	movq	%rdi, %rcx
	shrq	$36, %rcx
	andl	$15, %ecx
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 19(%rsi)
	movq	%rdi, %rcx
	shrq	$40, %rcx
	andl	$15, %ecx
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 20(%rsi)
	movq	%rdi, %rcx
	shrq	$44, %rcx
	andl	$15, %ecx
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 21(%rsi)
	movq	%rdi, %rcx
	shrq	$48, %rcx
	andl	$15, %ecx
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 22(%rsi)
	movq	%rdi, %rcx
	shrq	$52, %rcx
	andl	$15, %ecx
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 23(%rsi)
	movq	%rdi, %rcx
	shrq	$56, %rcx
	andl	$15, %ecx
	movzbl	(%rcx,%rax), %ecx
	movb	%cl, 24(%rsi)
	shrq	$60, %rdi
	movzbl	(%rdi,%rax), %eax
	movb	%al, 25(%rsi)
	movb	$0, 26(%rsi)
	addq	$32, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$066,"xr"
	.p2align	4
remove_temporary:
	.seh_proc	remove_temporary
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
	movl	%edx, %edi
	callq	wide_path
	movq	%rax, %rsi
	movl	$1, %ebx
	movabsq	$12884901920, %r14
	jmp	.LBB64_1
	.p2align	4
.LBB64_11:
	movl	%ecx, %edx
	btq	%rdx, %r14
	jae	.LBB64_9
.LBB64_12:
	movl	%ebx, %ecx
	callq	Sleep
	addl	%ebx, %ebx
.LBB64_1:
	movq	%rsi, %rcx
	testl	%edi, %edi
	je	.LBB64_3
	callq	RemoveDirectoryW
	testl	%eax, %eax
	je	.LBB64_5
	jmp	.LBB64_10
	.p2align	4
.LBB64_3:
	callq	DeleteFileW
	testl	%eax, %eax
	jne	.LBB64_10
.LBB64_5:
	callq	GetLastError
	movl	%eax, %ecx
	andl	$-2, %eax
	cmpl	$2, %eax
	je	.LBB64_6
	xorl	%eax, %eax
	cmpl	$128, %ebx
	ja	.LBB64_10
	cmpl	$33, %ecx
	jbe	.LBB64_11
.LBB64_9:
	cmpl	$145, %ecx
	je	.LBB64_12
	jmp	.LBB64_10
.LBB64_6:
	movl	$1, %eax
.LBB64_10:
	movq	%rsi, %rcx
	movl	%eax, %esi
	callq	free
	movl	%esi, %eax
	addq	$40, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
	.seh_endproc

	.section	.text$067,"xr"
	.p2align	4
redirect:
	.seh_proc	redirect
	pushq	%r14
	.seh_pushreg	%r14
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$88, %rsp
	.seh_stackalloc	88
	.seh_endprologue
	movl	%r8d, %edi
	movq	%rdx, %r14
	movl	%ecx, %esi
	testq	%rdx, %rdx
	jne	.LBB65_4
	movl	$-10, %ecx
	subl	%esi, %ecx
	callq	GetStdHandle
	movq	%rax, %rbx
	callq	GetCurrentProcess
	leaq	1(%rbx), %rcx
	cmpq	$2, %rcx
	jae	.LBB65_2
.LBB65_3:
	leaq	.Lconst24(%rip), %r14
.LBB65_4:
	movq	%r14, %rcx
	callq	wide_path
	movq	%rax, %rbx
	leaq	.Lconst24(%rip), %rdx
	movq	%r14, %rcx
	callq	strcmp
	xorl	%ecx, %ecx
	cmpl	$1, %edi
	adcl	$1, %ecx
	testl	%eax, %eax
	movq	__const.redirect.access+16(%rip), %rax
	movq	%rax, 80(%rsp)
	movups	__const.redirect.access(%rip), %xmm0
	movl	$3, %eax
	cmovel	%eax, %ecx
	movaps	%xmm0, 64(%rsp)
	testl	%esi, %esi
	cmovel	%eax, %ecx
	movl	$-2147483648, %eax
	movl	$1073741824, %edx
	cmovel	%eax, %edx
	movl	%ecx, 32(%rsp)
	movq	$0, 48(%rsp)
	movl	$128, 40(%rsp)
	leaq	64(%rsp), %r9
	movq	%rbx, %rcx
	movl	$7, %r8d
	callq	CreateFileW
	movq	%rax, %rsi
	movq	%rbx, %rcx
	callq	free
.LBB65_5:
	movq	%rsi, %rax
	addq	$88, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	popq	%r14
	retq
.LBB65_2:
	movl	$2, 48(%rsp)
	movl	$1, 40(%rsp)
	movl	$0, 32(%rsp)
	leaq	64(%rsp), %r9
	movq	%rax, %rcx
	movq	%rbx, %rdx
	movq	%rax, %r8
	callq	DuplicateHandle
	testl	%eax, %eax
	je	.LBB65_3
	movq	64(%rsp), %rsi
	jmp	.LBB65_5
	.seh_endproc

	.section	.rdata$068,"dr"
.Lconst4:
	.asciz	"Utf8Boundary\n"

	.section	.rdata$069,"dr"
.Lconst2:
	.asciz	"Bounds\n"

	.section	.bss$070,"bw"
	.p2align	3
context:
	.quad	0

	.section	.rdata$071,"dr"
.Lconst5:
	.zero	1

	.section	.rdata$072,"dr"
.Lconst6:
	.asciz	"WriteError\n"

	.section	.bss$073,"bw"
	.p2align	2
cancelled:
	.long	0

	.section	.rdata$074,"dr"
.Lconst7:
	.asciz	"windows-x64"

	.section	.bss$075,"bw"
	.p2align	3
g_os_now.frequency:
	.quad	0

	.section	.rdata$076,"dr"
.Lconst8:
	.asciz	"ClockError  Cannot read monotonic time."

	.section	.bss$077,"bw"
	.p2align	3
trial_peak:
	.quad	0

	.section	.rdata$078,"dr"
.Lconst13:
	.asciz	"x86-64"

	.section	.rdata$079,"dr"
.Lconst1:
	.asciz	"Overflow\n"

	.section	.rdata$080,"dr"
.Lconst3:
	.asciz	"OutOfMemory\n"

	.section	.rdata$081,"dr"
.Lconst14:
	.asciz	"FileError  Cannot read input."

	.section	.bss$082,"bw"
	.p2align	3
last_input:
	.quad	0

	.section	.bss$083,"bw"
	.p2align	3
inputs:
	.quad	0

	.section	.rdata$084,"dr"
.Lconst20:
	.asciz	"DriverRead  Cannot read driver input."

	.section	.rdata$085,"dr"
.Lconst21:
	.asciz	"FileError  Cannot create a private temporary directory."

	.section	.bss$086,"bw"
	.p2align	3
temporary:
	.quad	0

	.section	.rdata$087,"dr"
	.p2align	4
__const.sha256.state:
	.long	1779033703
	.long	3144134277
	.long	1013904242
	.long	2773480762
	.long	1359893119
	.long	2600822924
	.long	528734635
	.long	1541459225

	.section	.rdata$088,"dr"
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

	.section	.rdata$089,"dr"
.Lconst9:
	.asciz	"FileError  Cannot identify the running compiler."

	.section	.rdata$090,"dr"
.Lconst10:
	.asciz	"FileError  Invalid UTF-16."

	.section	.rdata$091,"dr"
.Lconst11:
	.asciz	"UnsupportedHost  This command requires process snapshots, unavailable on Windows."

	.section	.rdata$092,"dr"
.Lconst12:
	.asciz	"Windows x64"

	.section	.rdata$093,"dr"
.Lconst17:
	.asciz	"FileError  Cannot read "

	.section	.rdata$094,"dr"
	.p2align	1
.Lconst25:
	.short	92
	.short	92
	.short	63
	.short	92
	.short	85
	.short	78
	.short	67
	.short	92
	.short	0

	.section	.rdata$095,"dr"
	.p2align	1
.Lconst26:
	.short	92
	.short	92
	.short	63
	.short	92
	.short	0

	.section	.rdata$096,"dr"
.Lconst27:
	.asciz	"FileError  Invalid UTF-8."

	.section	.rdata$097,"dr"
.Lconst15:
	.asciz	"FileError  stream did not contain valid UTF-8"

	.section	.rdata$098,"dr"
.Lconst18:
	.asciz	"FileError  Cannot read binary file "

	.section	.rdata$099,"dr"
.Lconst19:
	.asciz	"DriverRead  Invalid input handle."

	.section	.rdata$100,"dr"
.Lconst16:
	.asciz	"FileError  Embedded NUL in path or argument."

	.section	.bss$101,"bw"
	.p2align	3
suffix.serial:
	.quad	0

	.section	.rdata$102,"dr"
	.p2align	4
suffix.digits:
	.asciz	"0123456789abcdef"

	.section	.rdata$103,"dr"
temp_prefix:
	.asciz	".hellfire."

	.section	.rdata$104,"dr"
.Lconst22:
	.asciz	"/program.exe"

	.section	.rdata$105,"dr"
.Lconst24:
	.asciz	"NUL"

	.section	.rdata$106,"dr"
	.p2align	3
__const.redirect.access:
	.long	24
	.zero	4
	.quad	0
	.long	1
	.zero	4
