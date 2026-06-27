.equ CM_PER_GPIO1_CLKCTRL, 0x44E000AC      /* Clock Module para GPIO1 */
.equ GPIO1_BASE,           0x4804C000      /* Endereço base do GPIO1 */
.equ GPIO1_OE,             0x4804C134      /* Output Enable do GPIO1 */
.equ GPIO1_SETDATAOUT,     0x4804C194      /* Ligar pino do GPIO1 */
.equ GPIO1_CLEARDATAOUT,   0x4804C190      /* Desligar pino do GPIO1 */
.equ WDT1_BASE,            0x44E35000      /* Endereço base do Watchdog Timer 1 */
.equ WDT1_WSPR,            0x44E35048      /* Registrador de proteção do WDT1 */
.equ WDT1_WWPS,            0x44E35034      /* Registrador de status de escrita do WDT1 */

.equ LEDS_MASK,            ((1<<21)|(1<<22)|(1<<23)|(1<<24))

.global _start
_start:
  /* --- Inicialização do Processador --- */
  mrs r0, cpsr        /* Copia o registrador de status (cpsr) para r0 */
  bic r0, r0, #0x1F   /* Limpa os 5 bits de modo do processador */
  orr r0, r0, #0x13   /* Define o modo como SVC (Supervisor) */
  orr r0, r0, #0xC0   /* Desabilita as interrupções FIQ e IRQ */
  msr cpsr, r0        /* Move o valor modificado de volta para o cpsr */

  bl .disable_wdt    
  bl .gpio_setup     
  mov r3, #1          // Contador

.main_loop:
  ldr r0, =GPIO1_CLEARDATAOUT
  ldr r1, =LEDS_MASK
  str r1, [r0]

  mov r4, r3
  bl .count_led

  ldr r0, =GPIO1_SETDATAOUT
  str r4, [r0]
  bl .delay

  add r3, r3, #1
  cmp r3, #16
  blt .main_loop
  mov r3, #1          // Reiniciando Contador
  b .main_loop        

.count_led:
  mov r5, #0          // r5 com 0 (todos os LEDs apagados)
  tst r4, #(1<<0)     // Testa o bit 0 de r4
  orrne r5, r5, #(1<<21) // Se bit 0 for 1, acende LED1 (pino 21)

  tst r4, #(1<<1)    // Testa o bit 1 de r4
  orrne r5, r5, #(1<<22) // Se bit 1 for 1, acende LED2 (pino 22)...
  
  tst r4, #(1<<2)
  orrne r5, r5, #(1<<23)
  
  tst r4, #(1<<3)
  orrne r5, r5, #(1<<24)
  
  mov r4, r5          // Atualiza r4 com o valor dos LEDs
  bx lr

.disable_wdt:
  ldr r0, =WDT1_WSPR
  ldr r1, =0xAAAA     
  str r1, [r0]
.wdt_wait1:
  ldr r2, =WDT1_WWPS 
  ldr r3, [r2]
  tst r3, #(1<<4)      @ Testa o bit W_PEND_WSPR
  bne .wdt_wait1

  ldr r1, =0x5555     
  str r1, [r0]
.wdt_wait2:
  ldr r2, =WDT1_WWPS 
  ldr r3, [r2]
  tst r3, #(1<<4)
  bne .wdt_wait2
  
  bx lr             

.gpio_setup:
  ldr r0, =CM_PER_GPIO1_CLKCTRL
  ldr r1, =0x02        @ Valor para habilitar o módulo
  str r1, [r0]

  ldr r0, =GPIO1_OE   
  ldr r1, [r0]          
  ldr r2, =LEDS_MASK   
  bic r1, r1, r2       
  str r1, [r0]        

  bx lr               
  
.delay:
  ldr r2, =0x3FFFFFF   
.delay_loop:
  subs r2, r2, #1      
  bne .delay_loop     
  
  bx lr               