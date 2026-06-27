/* Global Symbols */
.global INTC_BASE
.global INTC_ILR
.global _vector_table
.global CRLF
.global dump_separator
.global hex_prefix
.global ascii
.global _start
/* External symbols */
.global .uart0
.global .rtc_isr

/* Registers */
.equ INTC_BASE, 0x48200000
.equ INTC_ILR,  0x48200100

/* CPSR definitions */
.equ CPSR_I,   0x80
.equ CPSR_F,   0x40
.equ CPSR_IRQ, 0x12
.equ CPSR_USR, 0x10
.equ CPSR_FIQ, 0x11
.equ CPSR_SVC, 0x13
.equ CPSR_ABT, 0x17
.equ CPSR_UND, 0x1B
.equ CPSR_SYS, 0x1F

.equ VECTOR_BASE, 0x80000000 

/*******************************
Stack
/*******************************/
.set StackModeSize,  0x100
.equ StackUSR, (_stack_end - 0*StackModeSize)
.equ StackFIQ, (_stack_end - 1*StackModeSize)
.equ StackIRQ, (_stack_end - 2*StackModeSize)
.equ StackSVC, (_stack_end - 3*StackModeSize)
.equ StackABT, (_stack_end - 4*StackModeSize)
.equ StackUND, (_stack_end - 5*StackModeSize)
.equ StackSYS, (_stack_end - 6*StackModeSize)

.section .text,"ax"
         .code 32
         .align 4

/********************************************************/
/* Vector table (CORRIGIDO: Usa labels locais) */
/********************************************************/
_vector_table:
    ldr   pc, _reset_addr     /* reset */
    ldr   pc, _undf_addr      /* undefined */
    ldr   pc, _swi_addr       /* SWI */
    ldr   pc, _pabt_addr      /* program abort */
    ldr   pc, _dabt_addr      /* data abort */
    nop                       /* reserved */
    ldr   pc, _irq_addr       /* IRQ */
    ldr   pc, _fiq_addr       /* FIQ */

_reset_addr: .word _start
_undf_addr:  .word .undefined_handler
_swi_addr:   .word .swi_handler
_pabt_addr:  .word .prefetch_abort_handler
_dabt_addr:  .word .data_abort_handler
_irq_addr:   .word .irq_handler
_fiq_addr:   .word .fiq_handler

/********************************************************/
/* Startup Code */
/********************************************************/
_start:
    /* Configure CP15 (VBAR) */
    bl .cp15_configure
         
    /* init modes */
    mrs r0, cpsr
    bic r0, r0, #0x1F            
    orr r0, r0, #CPSR_SVC        
    orr r0, r0, #(CPSR_F | CPSR_I) 
    msr cpsr, r0

   /* Stack setup */
   mov r0, #(CPSR_I | CPSR_F) | CPSR_SVC
   msr cpsr_c, r0
   ldr sp,=StackSVC
  
   mov r0, #(CPSR_I | CPSR_F) | CPSR_IRQ
   msr cpsr_c, r0
   ldr sp,=StackIRQ

   mov r0, #(CPSR_I | CPSR_F) | CPSR_FIQ
   msr cpsr_c, r0
   ldr sp,=StackFIQ

   mov r0, #(CPSR_I | CPSR_F) | CPSR_UND
   msr cpsr_c, r0
   ldr sp,=StackUND

   mov r0, #(CPSR_I | CPSR_F) | CPSR_ABT
   msr cpsr_c, r0
   ldr sp,=StackABT

   mov r0, #(CPSR_I | CPSR_F) | CPSR_SYS
   msr cpsr_c, r0
   ldr sp,=StackSYS

   mov r0, #CPSR_USR
   msr cpsr_c, r0
   ldr sp,=StackUSR

    /* Hardware setup */
    bl .gpio_setup
    bl .disable_wdt
    bl .rtc_setup
    bl .uart0_setup
    
    /* Enable global irq */
    mrs r0, cpsr
    and r0, r0, #~(CPSR_I)
    msr cpsr, r0
    
/********************************************************/
/* Main Code */
/********************************************************/
.global _main
.type _main, %function

_main:
.main:
    /* Print Boot Message */
    ldr r0, =hello
    bl .print_string
    ldr r0, =digite
    bl .print_string

    /* Loop Principal do Sistema */
.main_loop:
    /* O loop verifica se há caracteres na UART e processa comandos */
    bl .uart0       
    b .main_loop 

/********************************************************
IRQ Handler
********************************************************/
.irq_handler:
    stmfd sp!, {r0-r3, r11, lr}
    mrs r11, spsr
    
    /* Interrupt Source */
    ldr r0,=INTC_BASE
    ldr r1, [r0, #0x40]
    and r1,r1, #0x7f
    
    /* Check RTC (75) */
    cmp r1, #75  
    bleq .rtc_isr   /* Descomentado */
    
    /* Check UART (72) */
    // cmp r1, #72
    // bleq .uart0     /* Nota: uart0 deve checar flag de interrupção ou ser adaptada se for ISR */

    /* New IRQ Ack */
    ldr r0, =INTC_BASE 
    ldr r1, =0x1
    str r1, [r0, #0x48]

    /* Data Sync Barrier */
    dsb
    msr spsr, r11
    ldmfd sp!, {r0-r3, r11, pc}^

/********************************************************/
/* Exception Handlers (Loops infinitos para debug) */
.fiq_handler:
    ldr r0, =fiq_mode_msg
    bl .print_string
    b .
.undefined_handler:
    ldr r0, =undefined_exception_msg
    bl .print_string
    b . 
.swi_handler:
    stmfd sp!,{r0-r12,lr} 
    ldr r0,[lr,#-4]      
    bic r1,r0,#0xff000000 
    ldr r0, =swi_msg
    bl .print_string
    mov r0, r1
    bl .hex_to_ascii
    ldr r0,=CRLF
    bl .print_string
    ldmfd sp!, {r0-r12,pc}^     
.prefetch_abort_handler:
    ldr r0, =prefetch_abort_msg
    bl .print_string
    b .
.data_abort_handler:
    ldr r0, =data_abort_msg
    bl .print_string
    b .

digite:                  .asciz "PROMPT DE COMANDOS\n\r"

/* Read-Only Data Section */
.section .rodata
.align 4

hello:                   .asciz "Hello world!!!\n\r"
irq_mode_msg:            .asciz "IRQ Mode!\n\r"
fiq_mode_msg:            .asciz "FIQ Mode!\n\r"
prefetch_abort_msg:      .asciz "Prefetch Abort!\n\r"
data_abort_msg:          .asciz "Data Abort!\n\r"
undefined_exception_msg: .asciz "Undefined Exception!\n\r"
swi_msg:                 .asciz "Software Interrupt Number: \n\r"
ascii:                   .asciz "0123456789ABCDEF"
dash:                    .asciz "-------------------------\n\r"
hex_prefix:              .asciz "0x"
CRLF:                    .asciz "\n\r"
dump_separator:          .asciz "  :  "

/* Data/BSS Section */
.section .data
.align 4
.section .bss
.align 4
/* Buffer movido para uart.s */