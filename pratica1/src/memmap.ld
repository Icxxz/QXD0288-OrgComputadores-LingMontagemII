MEMORY
{
    ram : ORIGIN = 0x80000000, LENGTH = 0x1B400
}

SECTIONS
{
    .text : { *(.text*) } > ram
}
