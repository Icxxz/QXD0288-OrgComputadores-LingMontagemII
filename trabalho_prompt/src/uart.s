/* Global Symbols */
.global .uart_putc
.global .uart_getc
.global .uart0_setup
.global .uart0
.global .limpar_buffer

/* Substitui funções do utils.o para evitar crash */
.global .print_string
.global .ascii_to_hex
.global .dec_digit_to_ascii

/* Símbolos Externos (Drivers de Hardware) */
.global .led_ON         
.global .led_OFF        
.global .blink_led      
.global .num_led        
.global .print_time     
.global .uart_to_rtc    
.global .reset          

/* Registradores UART */
.equ UART0_BASE, 0x44E09000

/* Text Section */
.section .text,"ax"
         .code 32
         .align 4

/********************************************************
UART0 SETUP 
********************************************************/
.uart0_setup:
    stmfd sp!,{r0-r2,lr}
    ldr r0, =UART0_BASE
    
    /* Configuração 115200 8N1 */
    ldr r1, =#0x83       /* LCR = 0x83 (DLAB=1, 8 bits) */
    strb r1, [r0, #0x0C]
    ldr r1, =#26         /* DLL = 26 (115200) */
    strb r1, [r0]
    mov r1, #0           /* DLH = 0 */
    strb r1, [r0, #0x04]
    ldr r1, =#0x03       /* LCR = 0x03 (DLAB=0, 8 bits) */
    strb r1, [r0, #0x0C]
    ldr r1, =#0x07       /* FCR = Enable FIFO + Clear */
    strb r1, [r0, #0x08]
    ldr r1, =#0x00       /* IER = Disable Interrupts */
    strb r1, [r0, #0x04]
    
    bl .limpar_buffer
    ldmfd sp!,{r0-r2,pc}

/********************************************************
UART0 PUTC (Polling Seguro)
********************************************************/
.uart_putc:
    stmfd sp!,{r1-r2,lr}
    ldr     r1, =UART0_BASE
.wait_tx:
    ldr r2, [r1, #0x14] 
    and r2, r2, #(1<<5) /* Check THRE (bit 5) */
    cmp r2, #0
    beq .wait_tx
    strb    r0, [r1]
    ldmfd sp!,{r1-r2,pc}

/********************************************************
LOOP PRINCIPAL
********************************************************/
.uart0:
    stmfd sp!,{r0-r5,lr}
    
    /* 1. Check RX (Non-blocking) */
    ldr     r1, =UART0_BASE
    ldr r2, [r1, #0x14] 
    and r2, r2, #(1<<0)
    cmp r2, #0
    beq .uart_exit 

    /* 2. Read Char */
    ldrb r0, [r1]
    
    /* 3. Filter Noise */
    cmp r0, #0x0A        /* Ignore \n */
    beq .uart_exit
    cmp r0, #0x00        /* Ignore Null */
    beq .uart_exit

    /* 4. Check ENTER (\r) */
    cmp r0, #0x0D
    beq .processar_comando
    
    /* 5. Echo & Save */
    bl .uart_putc
    bl .save
    
.uart_exit:
    ldmfd sp!,{r0-r5,pc}

.processar_comando:
    /* Nova linha limpa */
    ldr r0, =str_crlf
    bl .print_string
    
    /* Processa */
    bl .uart0_comandos
    
    /* Prompt e Limpa */
    ldr r0, =str_prompt
    bl .print_string
    bl .limpar_buffer
    
    ldmfd sp!,{r0-r5,pc}

/********************************************************
INTERPRETADOR (Dispatcher)
********************************************************/
.uart0_comandos:
    stmfd sp!,{r0-r5,lr}

    /* 1. Hello */
    ldr r0, =_buffer
    ldr r1, =cmd_hello
    bl .internal_strcmp
    cmp r0, #0
    beq .exec_hello

    /* 2. LED ON */
    ldr r0, =_buffer
    ldr r1, =cmd_ledon
    bl .internal_strcmp
    cmp r0, #0
    beq .exec_led_on

    /* 3. LED OFF */
    ldr r0, =_buffer
    ldr r1, =cmd_ledoff
    bl .internal_strcmp
    cmp r0, #0
    beq .exec_led_off

    /* 4. BLINK (Prefix 6) */
    ldr r0, =_buffer
    ldr r1, =cmd_blink
    mov r2, #6
    bl .internal_strncmp
    cmp r0, #0
    beq .exec_blink

    /* 5. LED Num (Prefix 4) */
    ldr r0, =_buffer
    ldr r1, =cmd_led
    mov r2, #4
    bl .internal_strncmp
    cmp r0, #0
    beq .exec_led_num

    /* 6. SET TIME (Prefix 9) */
    ldr r0, =_buffer
    ldr r1, =cmd_settime
    mov r2, #9
    bl .internal_strncmp
    cmp r0, #0
    beq .exec_set_time

    /* 7. TIME */
    ldr r0, =_buffer
    ldr r1, =cmd_time
    bl .internal_strcmp
    cmp r0, #0
    beq .exec_time

    /* 8. RESET */
    ldr r0, =_buffer
    ldr r1, =cmd_reset
    bl .internal_strcmp
    cmp r0, #0
    beq .exec_reset

    /* 9. GOTO */
    ldr r0, =_buffer
    ldr r1, =cmd_goto
    mov r2, #5
    bl .internal_strncmp
    cmp r0, #0
    beq .exec_goto

    /* Comando Desconhecido (Debug Info) */
    ldr r0, =str_unknown
    bl .print_string
    mov r0, #'['
    bl .uart_putc
    ldr r0, =_buffer
    bl .print_string
    mov r0, #']'
    bl .uart_putc
    ldr r0, =str_crlf
    bl .print_string
    b .fim_cmds

/* --- Ações --- */
.exec_hello:
    ldr r0, =msg_hello
    bl .print_string
    b .fim_cmds

.exec_led_on:
    ldr r0, =str_ok
    bl .print_string
    bl .led_ON
    b .fim_cmds

.exec_led_off:
    ldr r0, =str_ok
    bl .print_string
    bl .led_OFF
    b .fim_cmds

.exec_blink:
    ldr r0, =str_ok
    bl .print_string
    ldr r4, =_buffer
    add r4, r4, #6
    ldr r1, =_buffer_count
    ldrb r2, [r1]
    cmp r2, #6
    ble .fim_cmds
    sub r2, r2, #6
    bl .ascii_to_hex
    mov r0, r3
    bl .blink_led
    b .fim_cmds

.exec_led_num:
    ldr r0, =str_ok
    bl .print_string
    ldr r4, =_buffer
    add r4, r4, #4
    ldr r1, =_buffer_count
    ldrb r2, [r1]
    cmp r2, #4
    ble .fim_cmds
    sub r2, r2, #4
    bl .ascii_to_hex
    mov r3, r3
    bl .num_led
    b .fim_cmds

.exec_time:
    /* Agora usa print_string local, seguro */
    bl .print_time
    b .fim_cmds

.exec_set_time:
    ldr r0, =str_ok
    bl .print_string
    /* Parse simples */
    ldr r4, =_buffer
    add r4, r4, #9
    mov r2, #2
    bl .ascii_to_hex
    mov r5, r3, lsl #16
    
    ldr r4, =_buffer
    add r4, r4, #12
    mov r2, #2
    bl .ascii_to_hex
    orr r5, r5, r3, lsl #8
    
    ldr r4, =_buffer
    add r4, r4, #15
    mov r2, #2
    bl .ascii_to_hex
    orr r5, r5, r3
    
    bl .uart_to_rtc
    b .fim_cmds

.exec_reset:
    bl .reset
    b .fim_cmds

.exec_goto:
    ldr r4, =_buffer
    add r4, r4, #5
    ldr r1, =_buffer_count
    ldrb r2, [r1]
    cmp r2, #5
    ble .fim_cmds
    sub r2, r2, #5
    bl .ascii_to_hex
    bx r3
    b .fim_cmds

.fim_cmds:
    ldmfd sp!,{r0-r5,pc}


/********************************************************
FUNÇÕES AUXILIARES (Internalizadas)
********************************************************/

/* Print String Global (Substitui utils.o) */
.print_string:
    stmfd sp!,{r0-r2,lr}
    mov r1, r0
.ps_loop:
    ldrb r0, [r1], #1
    cmp r0, #0
    beq .ps_end
    bl .uart_putc
    b .ps_loop
.ps_end:
    ldmfd sp!,{r0-r2,pc}

/* ASCII to HEX Global (Substitui utils.o) */
/* R4=BufferPtr, R2=Count -> R3=Value */
.ascii_to_hex:
     stmfd sp!,{r0,r5,lr}
     mov r5, #0
     mov r3, #0
.a2h_loop:
     ldrb r0, [r4, r5]    
     cmp r0, #':'
     blt .a2h_num
     sub r0, r0, #0x57
.a2h_next:
     mov r3, r3, LSL #4 
     add r3, r3, r0 
     add r5, r5, #1
     cmp r2, r5     
     bne .a2h_loop
     ldmfd sp!,{r0,r5,pc}
.a2h_num:
	sub r0,r0, #0x30
	b .a2h_next

/* Dec Digit to ASCII Global (Para rtc.s) */
.dec_digit_to_ascii:
	add r0,r0,#0x30
	bx lr

/* Comparação de Strings */
.internal_strcmp:
    stmfd sp!,{r1-r4,lr}
    mov r2, #0
.sc_loop:
    ldrb r3, [r0, r2]
    ldrb r4, [r1, r2]
    cmp r3, r4
    bne .sc_diff
    cmp r3, #0
    beq .sc_equal
    add r2, r2, #1
    b .sc_loop
.sc_diff:
    mov r0, #1
    ldmfd sp!,{r1-r4,pc}
.sc_equal:
    mov r0, #0
    ldmfd sp!,{r1-r4,pc}

.internal_strncmp:
    stmfd sp!,{r1-r4,lr}
    mov r12, r2    /* Length */
    mov r2, #0
.snc_loop:
    cmp r2, r12
    bge .sc_equal  /* Max len reached = equal */
    ldrb r3, [r0, r2]
    ldrb r4, [r1, r2]
    cmp r3, r4
    bne .sc_diff
    add r2, r2, #1
    b .snc_loop

/* Buffer Save */
.save:
    stmfd sp!,{r0-r4,lr}
    ldr r3, =_buffer_count
    ldrb r2, [r3]
    cmp r2, #BUFFER_SIZE
    bge .save_end
    ldr r1, =_buffer
    strb r0, [r1, r2]
    add r2, r2, #1
    strb r2, [r3]
    mov r0, #0       /* Null terminator */
    strb r0, [r1, r2]
.save_end:
    ldmfd sp!,{r0-r4,pc}

.limpar_buffer:
    stmfd sp!,{r0-r2,lr}
    ldr r3, =_buffer_count
    mov r1, #0
    strb r1, [r3]
    ldr r3, =_buffer
    strb r1, [r3]
    ldmfd sp!,{r0-r2,pc}

/********************************************************/
/* CONSTANTES NA SEÇÃO .TEXT (Garanta que carrega!)     */
/********************************************************/
.align 4
str_crlf:       .asciz "\r\n"
str_prompt:     .asciz "> "
str_unknown:    .asciz "CMD UNK: "
str_ok:         .asciz "OK\r\n"
msg_hello:      .asciz "Hello World!\r\n"

/* Comandos */
cmd_hello:      .asciz "hello"
cmd_ledon:      .asciz "led on"
cmd_ledoff:     .asciz "led off"
cmd_blink:      .asciz "blink "
cmd_led:        .asciz "led "
cmd_time:       .asciz "time"
cmd_settime:    .asciz "set time "
cmd_reset:      .asciz "reset"
cmd_goto:       .asciz "goto "

/********************************************************/
.section .bss
.align 4
.equ BUFFER_SIZE, 32
_buffer: .fill BUFFER_SIZE
_buffer_count: .fill 4