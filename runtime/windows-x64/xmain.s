	.section	.text$000,"xr"
	.globl	g_os_bundle
	.p2align	4
g_os_bundle:
	.seh_proc	g_os_bundle
	pushq	%rsi
	.seh_pushreg	%rsi
	subq	$48, %rsp
	.seh_stackalloc	48
	.seh_endprologue
	leaq	gi_bundle(%rip), %rsi
	leaq	40(%rsp), %rcx
	movl	$8, %r8d
	movq	%rsi, %rdx
	callq	memcpy
	movq	40(%rsp), %rdx
	movabsq	$1152921504606846972, %rax
	cmpq	%rax, %rdx
	jae	.LBB0_5
	movl	$2, %ecx
	callq	gi_sequence
	cmpq	$0, 40(%rsp)
	je	.LBB0_4
	xorl	%ecx, %ecx
	.p2align	4
.LBB0_3:
	movzbl	8(%rcx,%rsi), %edx
	movq	%rdx, 32(%rax,%rcx,8)
	incq	%rcx
	cmpq	40(%rsp), %rcx
	jb	.LBB0_3
.LBB0_4:
	addq	$48, %rsp
	popq	%rsi
	retq
.LBB0_5:
	leaq	.Lconst0(%rip), %rcx
	movl	$9, %edx
	callq	gi_fault_line
	int3
	.seh_endproc

	.section	.text$001,"xr"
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

	.section	.text$002,"xr"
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

	.section	.rdata$003,"dr"
.Lconst0:
	.asciz	"Overflow\n"
