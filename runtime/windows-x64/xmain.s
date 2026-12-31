	.section	.text$000,"xr"
	.globl	g_os_bundle_size
	.p2align	4
g_os_bundle_size:
	.seh_proc	g_os_bundle_size
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	leaq	gi_bundle(%rip), %rdx
	leaq	32(%rsp), %rcx
	movl	$8, %r8d
	callq	memcpy
	movq	32(%rsp), %rax
	testq	%rax, %rax
	js	.LBB0_2
	addq	$40, %rsp
	retq
.LBB0_2:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$001,"xr"
	.globl	g_os_bundle
	.p2align	4
g_os_bundle:
	.seh_proc	g_os_bundle
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	pushq	%rbx
	.seh_pushreg	%rbx
	subq	$96, %rsp
	.seh_stackalloc	96
	movdqa	%xmm8, 80(%rsp)
	.seh_savexmm	%xmm8, 80
	movdqa	%xmm7, 64(%rsp)
	.seh_savexmm	%xmm7, 64
	movdqa	%xmm6, 48(%rsp)
	.seh_savexmm	%xmm6, 48
	.seh_endprologue
	movq	%rdx, %rax
	orq	%rcx, %rax
	js	.LBB1_24
	movq	%rdx, %rsi
	movq	%rcx, %rbx
	leaq	gi_bundle(%rip), %rdi
	leaq	40(%rsp), %rcx
	movl	$8, %r8d
	movq	%rdi, %rdx
	callq	memcpy
	movq	40(%rsp), %rax
	testq	%rax, %rax
	js	.LBB1_23
	subq	%rbx, %rax
	cmpq	%rax, %rsi
	jg	.LBB1_24
	movl	$2, %ecx
	movq	%rsi, %rdx
	callq	gi_sequence
	testq	%rsi, %rsi
	jle	.LBB1_22
	leaq	8(%rbx), %rdx
	movq	%rax, %rcx
	addq	$32, %rcx
	cmpq	$3, %rsi
	jbe	.LBB1_5
	leaq	(%rcx,%rsi,8), %r8
	leaq	(%rdi,%rbx), %r9
	addq	%rsi, %r9
	addq	$8, %r9
	cmpq	%rcx, %r9
	seta	%r9b
	leaq	(%rbx,%rdi), %r10
	addq	$8, %r10
	cmpq	%r8, %r10
	setb	%r8b
	testb	%r8b, %r9b
	je	.LBB1_13
.LBB1_5:
	xorl	%r8d, %r8d
.LBB1_6:
	movq	%rsi, %r10
	movq	%r8, %r9
	andq	$3, %r10
	je	.LBB1_9
	movq	%r8, %r9
	.p2align	4
.LBB1_8:
	leaq	(%rdx,%r9), %r11
	movzbl	(%rdi,%r11), %r11d
	movq	%r11, (%rcx,%r9,8)
	incq	%r9
	decq	%r10
	jne	.LBB1_8
.LBB1_9:
	subq	%rsi, %r8
	cmpq	$-4, %r8
	ja	.LBB1_22
	addq	%rdi, %rdx
	addq	$3, %rdx
	.p2align	4
.LBB1_11:
	movzbl	-3(%rdx,%r9), %r8d
	movq	%r8, (%rcx,%r9,8)
	movzbl	-2(%rdx,%r9), %r8d
	movq	%r8, 8(%rcx,%r9,8)
	movzbl	-1(%rdx,%r9), %r8d
	movq	%r8, 16(%rcx,%r9,8)
	movzbl	(%rdx,%r9), %r8d
	movq	%r8, 24(%rcx,%r9,8)
	addq	$4, %r9
	cmpq	%r9, %rsi
	jne	.LBB1_11
.LBB1_22:
	movaps	48(%rsp), %xmm6
	movaps	64(%rsp), %xmm7
	movaps	80(%rsp), %xmm8
	addq	$96, %rsp
	popq	%rbx
	popq	%rdi
	popq	%rsi
	retq
.LBB1_13:
	movabsq	$9223372036854775792, %r9
	cmpq	$16, %rsi
	jae	.LBB1_15
	xorl	%r8d, %r8d
	jmp	.LBB1_19
.LBB1_15:
	movq	%rsi, %r8
	andq	%r9, %r8
	xorl	%r10d, %r10d
	pxor	%xmm0, %xmm0
	.p2align	4
.LBB1_16:
	leaq	(%rdx,%r10), %r11
	movdqu	(%rdi,%r11), %xmm1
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
	movdqu	%xmm1, 112(%rcx,%r10,8)
	movdqu	%xmm8, 96(%rcx,%r10,8)
	movdqu	%xmm6, 80(%rcx,%r10,8)
	movdqu	%xmm7, 64(%rcx,%r10,8)
	movdqu	%xmm2, 48(%rcx,%r10,8)
	movdqu	%xmm5, 32(%rcx,%r10,8)
	movdqu	%xmm3, 16(%rcx,%r10,8)
	movdqu	%xmm4, (%rcx,%r10,8)
	addq	$16, %r10
	cmpq	%r10, %r8
	jne	.LBB1_16
	cmpq	%r8, %rsi
	je	.LBB1_22
	testb	$12, %sil
	je	.LBB1_6
.LBB1_19:
	movq	%r8, %r10
	addq	$12, %r9
	movq	%r9, %r8
	andq	%rsi, %r8
	pxor	%xmm0, %xmm0
	.p2align	4
.LBB1_20:
	leaq	(%rdx,%r10), %r9
	movd	(%rdi,%r9), %xmm1
	punpcklbw	%xmm0, %xmm1
	punpcklwd	%xmm0, %xmm1
	movdqa	%xmm1, %xmm2
	punpckldq	%xmm0, %xmm2
	punpckhdq	%xmm0, %xmm1
	movdqu	%xmm1, 16(%rcx,%r10,8)
	movdqu	%xmm2, (%rcx,%r10,8)
	addq	$4, %r10
	cmpq	%r10, %r8
	jne	.LBB1_20
	cmpq	%r8, %rsi
	jne	.LBB1_6
	jmp	.LBB1_22
.LBB1_24:
	leaq	.Lconst1(%rip), %rcx
	movl	$7, %edx
	callq	gi_fault_line
.LBB1_23:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$002,"xr"
	.globl	main
	.p2align	4
main:
	.seh_proc	main
	pushq	%rsi
	.seh_pushreg	%rsi
	pushq	%rdi
	.seh_pushreg	%rdi
	subq	$40, %rsp
	.seh_stackalloc	40
	.seh_endprologue
	movq	%rdx, %rsi
	movl	%ecx, %edi
	callq	gi_meter_hooks
	leaq	report_error(%rip), %rax
	movq	%rax, gi_error_handler(%rip)
	movl	%edi, gi_argc(%rip)
	movq	%rsi, gi_argv(%rip)
	callq	gi_watch_interrupts
	callq	g_gs_tool
	movq	%rax, %rsi
	callq	gi_cleanup_temps
	movl	%esi, %eax
	addq	$40, %rsp
	popq	%rdi
	popq	%rsi
	retq
	.seh_endproc

	.section	.text$003,"xr"
	.p2align	4
report_error:
	.seh_proc	report_error
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$32, %rsp
	.seh_stackalloc	32
	.seh_endprologue
	movq	%rcx, %rsi
	callq	gi_cleanup_temps
	movq	%rsi, %rcx
	addq	$32, %rsp
	popq	%rsi
	jmp	g_gs_error
	.seh_endproc

	.section	.rdata$004,"dr"
.Lconst0:
	.asciz	"Overflow\n"

	.section	.rdata$005,"dr"
.Lconst1:
	.asciz	"Bounds\n"
