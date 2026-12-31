	.section	.text.000,"ax"
	.globl	g_os_bundle_size
	.p2align	4
g_os_bundle_size:
	pushq	%rax
	movq	gi_bundle@GOTPCREL(%rip), %rsi
	movq	%rsp, %rdi
	movl	$8, %edx
	callq	memcpy@PLT
	movq	(%rsp), %rax
	testq	%rax, %rax
	js	.LBB0_2
	popq	%rcx
	retq
.LBB0_2:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line@PLT

	.section	.text.001,"ax"
	.globl	g_os_bundle
	.p2align	4
g_os_bundle:
	pushq	%r15
	pushq	%r14
	pushq	%rbx
	subq	$16, %rsp
	movq	%rsi, %rax
	orq	%rdi, %rax
	js	.LBB1_25
	movq	%rsi, %rbx
	movq	%rdi, %r15
	movq	gi_bundle@GOTPCREL(%rip), %r14
	leaq	8(%rsp), %rdi
	movl	$8, %edx
	movq	%r14, %rsi
	callq	memcpy@PLT
	movq	8(%rsp), %rax
	testq	%rax, %rax
	js	.LBB1_24
	subq	%r15, %rax
	cmpq	%rax, %rbx
	jg	.LBB1_25
	movl	$2, %edi
	movq	%rbx, %rsi
	callq	gi_sequence@PLT
	testq	%rbx, %rbx
	jle	.LBB1_23
	leaq	8(%r15), %rdx
	movq	%rax, %rcx
	addq	$32, %rcx
	cmpq	$3, %rbx
	jbe	.LBB1_5
	leaq	(%r14,%r15), %rsi
	addq	%rbx, %rsi
	addq	$8, %rsi
	cmpq	%rcx, %rsi
	jbe	.LBB1_14
	leaq	(%rcx,%rbx,8), %rsi
	leaq	(%r14,%r15), %rdi
	addq	$8, %rdi
	cmpq	%rsi, %rdi
	jae	.LBB1_14
.LBB1_5:
	xorl	%esi, %esi
.LBB1_6:
	movq	%rbx, %r8
	movq	%rsi, %rdi
	andq	$3, %r8
	je	.LBB1_9
	movq	gi_bundle@GOTPCREL(%rip), %r9
	addq	%rdx, %r9
	movq	%rsi, %rdi
	.p2align	4
.LBB1_8:
	movzbl	(%r9,%rdi), %r10d
	movq	%r10, (%rcx,%rdi,8)
	incq	%rdi
	decq	%r8
	jne	.LBB1_8
.LBB1_9:
	subq	%rbx, %rsi
	cmpq	$-4, %rsi
	ja	.LBB1_23
	addq	%r14, %rdx
	addq	$3, %rdx
	.p2align	4
.LBB1_11:
	movzbl	-3(%rdx,%rdi), %esi
	movq	%rsi, (%rcx,%rdi,8)
	movzbl	-2(%rdx,%rdi), %esi
	movq	%rsi, 8(%rcx,%rdi,8)
	movzbl	-1(%rdx,%rdi), %esi
	movq	%rsi, 16(%rcx,%rdi,8)
	movzbl	(%rdx,%rdi), %esi
	movq	%rsi, 24(%rcx,%rdi,8)
	addq	$4, %rdi
	cmpq	%rdi, %rbx
	jne	.LBB1_11
.LBB1_23:
	addq	$16, %rsp
	popq	%rbx
	popq	%r14
	popq	%r15
	retq
.LBB1_14:
	movabsq	$9223372036854775792, %rdi
	cmpq	$16, %rbx
	jae	.LBB1_16
	xorl	%esi, %esi
	jmp	.LBB1_20
.LBB1_16:
	movq	%rbx, %rsi
	andq	%rdi, %rsi
	movq	gi_bundle@GOTPCREL(%rip), %r8
	addq	%rdx, %r8
	xorl	%r9d, %r9d
	pxor	%xmm0, %xmm0
	.p2align	4
.LBB1_17:
	movdqu	(%r8,%r9), %xmm1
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
	movdqu	%xmm1, 112(%rcx,%r9,8)
	movdqu	%xmm8, 96(%rcx,%r9,8)
	movdqu	%xmm6, 80(%rcx,%r9,8)
	movdqu	%xmm7, 64(%rcx,%r9,8)
	movdqu	%xmm2, 48(%rcx,%r9,8)
	movdqu	%xmm5, 32(%rcx,%r9,8)
	movdqu	%xmm3, 16(%rcx,%r9,8)
	movdqu	%xmm4, (%rcx,%r9,8)
	addq	$16, %r9
	cmpq	%r9, %rsi
	jne	.LBB1_17
	cmpq	%rsi, %rbx
	je	.LBB1_23
	testb	$12, %bl
	je	.LBB1_6
.LBB1_20:
	movq	%rsi, %r8
	addq	$12, %rdi
	movq	%rdi, %rsi
	andq	%rbx, %rsi
	movq	gi_bundle@GOTPCREL(%rip), %rdi
	addq	%rdx, %rdi
	pxor	%xmm0, %xmm0
	.p2align	4
.LBB1_21:
	movd	(%rdi,%r8), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	movdqa	%xmm1, %xmm2
	punpckldq	%xmm0, %xmm2
	punpckhdq	%xmm0, %xmm1
	movdqu	%xmm1, 16(%rcx,%r8,8)
	movdqu	%xmm2, (%rcx,%r8,8)
	addq	$4, %r8
	cmpq	%r8, %rsi
	jne	.LBB1_21
	cmpq	%rsi, %rbx
	jne	.LBB1_6
	jmp	.LBB1_23
.LBB1_25:
	leaq	.L.str.1(%rip), %rdi
	movl	$7, %esi
	callq	gi_fault_line@PLT
.LBB1_24:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line@PLT

	.section	.text.002,"ax"
	.globl	main
	.p2align	4
main:
	pushq	%rbp
	pushq	%rbx
	pushq	%rax
	movq	%rsi, %rbx
	movl	%edi, %ebp
	callq	gi_meter_hooks@PLT
	leaq	report_error(%rip), %rax
	movq	gi_error_handler@GOTPCREL(%rip), %rcx
	movq	%rax, (%rcx)
	movq	gi_argc@GOTPCREL(%rip), %rax
	movl	%ebp, (%rax)
	movq	gi_argv@GOTPCREL(%rip), %rax
	movq	%rbx, (%rax)
	callq	gi_watch_interrupts@PLT
	callq	g_gs_tool@PLT
	movq	%rax, %rbx
	callq	gi_cleanup_temps@PLT
	movl	%ebx, %eax
	addq	$8, %rsp
	popq	%rbx
	popq	%rbp
	retq

	.section	.text.003,"ax"
	.p2align	4
report_error:
	pushq	%rbx
	movq	%rdi, %rbx
	callq	gi_cleanup_temps@PLT
	movq	%rbx, %rdi
	popq	%rbx
	jmp	g_gs_error@PLT

	.section	.rodata.004,"a"
.L.str:
	.asciz	"Overflow\n"
.L.str.1:
	.asciz	"Bounds\n"
