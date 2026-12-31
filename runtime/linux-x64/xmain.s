	.section	.text.000,"ax"
	.globl	g_os_bundle
	.p2align	4
g_os_bundle:
	pushq	%rbx
	subq	$16, %rsp
	movq	gi_bundle@GOTPCREL(%rip), %rbx
	leaq	8(%rsp), %rdi
	movl	$8, %edx
	movq	%rbx, %rsi
	callq	memcpy@PLT
	movq	8(%rsp), %rsi
	movabsq	$1152921504606846972, %rax
	cmpq	%rax, %rsi
	jae	.LBB0_5
	movl	$2, %edi
	callq	gi_sequence@PLT
	cmpq	$0, 8(%rsp)
	je	.LBB0_4
	xorl	%ecx, %ecx
	.p2align	4
.LBB0_3:
	movzbl	8(%rbx,%rcx), %edx
	movq	%rdx, 32(%rax,%rcx,8)
	incq	%rcx
	cmpq	8(%rsp), %rcx
	jb	.LBB0_3
.LBB0_4:
	addq	$16, %rsp
	popq	%rbx
	retq
.LBB0_5:
	leaq	.L.str(%rip), %rdi
	movl	$9, %esi
	callq	gi_fault_line@PLT

	.section	.text.001,"ax"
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

	.section	.text.002,"ax"
	.p2align	4
report_error:
	pushq	%rbx
	movq	%rdi, %rbx
	callq	gi_cleanup_temps@PLT
	movq	%rbx, %rdi
	popq	%rbx
	jmp	g_gs_error@PLT

	.section	.rodata.003,"a"
.L.str:
	.asciz	"Overflow\n"
