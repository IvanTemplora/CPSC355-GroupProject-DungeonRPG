// mechanics.asm - Created by Caleb Chan
// removes game mechanics as turns pass
// 
// this function will hella clobber x0 - x2 and x9 - x15 last i checked
//
// public interface (all .global, or nothing else can see it):
//   mech_init          reset flags, turn counter, schedule position
//   mech_advance_turn  call once per round; clears flags that are due
//   mech_gate          w0 = mask, returns w0 = 1 if enabled.
//                      if removed: prints its silly message, returns w0 = 0
//   mech_enabled       w0 = mask, returns w0 = 1/0, prints nothing
//   mech_remove        w0 = mask, clears those flags right now
//   mech_get_flags     returns w0 = current flags word

.include "mechanics.inc" // allows access to the shared constants
// ---------------------------------------------------------------
// Data
// ---------------------------------------------------------------
.data
.balign 4
// these three MUST stay in this order, back to back
// code below reaches them as base+0, base+4, base+8
mech_flags:     .word ALL_MECHS         // +0  one bit per mechanic, 1 = enabled
mech_turn:      .word 0                 // +4  turns elapsed
mech_idx:       .word 0                 // +8  next schedule row to check

// schedule rows: (killcount, mask to remove) - keep sorted by turn.
mech_schedule:
        .word 4, MECH_FLEE
        .word 8, MECH_HEAL
        .word 0xFFFFFFFF, 0 // sentinel, we should not be getting here at ALL

// silly messages, order must match the bit positions in mechanics.inc.
// idk they're just here to be silly and add personality to the game lmao
// i suppose if you wanna know who these are based off, look for comments
// they're just from touhou project
msg_heal_1:     .string "A contrary girl flipped your potions upside down. The bottles had no cap, so they spilled. She thinks that is hilarious. [You can no longer heal!]\n" // seija kijin
msg_heal_2:     .string "A girl with crystal wings is curious what happens when potions break. She breaks all of them, one at a time, and giggles. [You can no longer heal!]\n" // flandre scarlet
msg_heal_3:     .string "A girl with mismatched wings waves a strange red and blue seed over your potions. Now nobody can tell if they heal or poison, and the label says only a question mark. [You can no longer heal!]\n" // nue houjuu
msg_flee_1:     .string "A moon princess in her pajamas says leaving is too much effort. Stay and play games! [You can no longer flee!]\n" // kaguya houraisan
msg_flee_2:     .string "A cheerful shrine maiden smiles and suggests you have more faith in yourself, and that you release your common sense. Surely you can find the courage to stay! [You can no longer flee!]\n" // sanae kochiya
msg_flee_3:     .string "A small goddess in a hat with big eyes says she is too sleepy to chase you, so she asks the frogs to do it. There are a lot of frogs. [You can no longer flee!]\n" // suwako moriya

// one row per mechanic (same order as the bits in mechanics.inc), MECH_MSG_VARIANTS entries per row
// every row MUST have exactly MECH_MSG_VARIANTS entries or the lookup in mech_gate goes off the end
        .equ    MECH_MSG_VARIANTS, 3
mech_msgs:      .xword msg_heal_1, msg_heal_2, msg_heal_3     // row 0: MECH_HEAL
                .xword msg_flee_1, msg_flee_2, msg_flee_3     // row 1: MECH_FLEE

// ---------------------------------------------------------------
// code
// ---------------------------------------------------------------
        .text
        .global mech_init
        .global mech_advance_tick
        .global mech_gate
        .global mech_enabled
        .global mech_remove
        .global mech_get_flags

// void mech_init(void)
mech_init:
        adrp    x9, mech_flags
        add     x9, x9, :lo12:mech_flags
        mov     w10, #ALL_MECHS
        str     w10, [x9]               // flags = everything on
        str     wzr, [x9, #4]           // turn = 0
        str     wzr, [x9, #8]           // idx = 0
        ret

// int mech_get_flags(void)  -> w0
mech_get_flags:
        adrp    x9, mech_flags
        add     x9, x9, :lo12:mech_flags
        ldr     w0, [x9]
        ret

// int mech_enabled(int mask)  -> w0 = 1 if any bit of mask is still set
mech_enabled:
        adrp    x9, mech_flags
        add     x9, x9, :lo12:mech_flags
        ldr     w9, [x9]
        tst     w0, w9                  // sets Z if no bits in common
        cset    w0, ne                  // w0 = 1 if not zero, else 0
        ret

// void mech_remove(int mask)  -> clears those flags immediately
mech_remove:
        adrp    x9, mech_flags
        add     x9, x9, :lo12:mech_flags
        ldr     w10, [x9]
        bic     w10, w10, w0            // flags = flags AND NOT mask
        str     w10, [x9]
        ret

// void mech_advance_tick(void)
// leaf function: only uses caller-saved temporaries x9-x15 - no stack frame
mech_advance_tick:

        adrp    x9, mech_flags
        add     x9, x9, :lo12:mech_flags    // x9 -> flags (turn at +4, idx at +8)

        ldr     w10, [x9, #4]
        add     w10, w10, #1
        str     w10, [x9, #4]               // turn++

        adrp    x11, mech_schedule
        add     x11, x11, :lo12:mech_schedule

.Ladv_check:
        ldr     w12, [x9, #8]               // idx
        add     x13, x11, x12, lsl #3       // &schedule[idx]  (8 bytes per row)
        ldr     w14, [x13]                  // row's turn threshold
        cmp     w10, w14
        b.lo    .Ladv_done                  // not time yet

        ldr     w15, [x13, #4]              // row's mask
        ldr     w14, [x9]                   // current flags
        bic     w14, w14, w15               // clear the due bits
        str     w14, [x9]

        add     w12, w12, #1
        str     w12, [x9, #8]               // idx++
        b       .Ladv_check                 // loop: handles two rows on the same turn
.Ladv_done:
        ret

// int mech_gate(int mask)
// if enabled: returns 1. If removed: prints the matching message, returns 0.
mech_gate:
        stp     x29, x30, [sp, #-32]!       // we call printf and rand, so save lr (+ room to save the bit index)
        mov     x29, sp

        adrp    x9, mech_flags
        add     x9, x9, :lo12:mech_flags
        ldr     w10, [x9]
        tst     w0, w10
        b.ne    .Lgate_on

        rbit    w1, w0                      // reverse bits so clz finds lowest set bit
        clz     w1, w1                      // w1 = bit index of mask
        str     w1, [x29, #16]              // keep it, the rand call below clobbers w1

        mov     x0, #MECH_MSG_VARIANTS
        bl      get_rand_num_under_n        // w0 = random number, 0 .. MECH_MSG_VARIANTS-1
        ldr     w1, [x29, #16]              // w1 = bit index again
        mov     w2, #MECH_MSG_VARIANTS
        madd    w1, w1, w2, w0              // w1 = bit index * variants + random variant

        adrp    x2, mech_msgs
        add     x2, x2, :lo12:mech_msgs
        ldr     x0, [x2, w1, uxtw #3]       // x0 = mech_msgs[index]
        bl      printf                      // todo: swap for the print routine
        mov     w0, #0
        b       .Lgate_ret

.Lgate_on:
        mov     w0, #1
.Lgate_ret:
        ldp     x29, x30, [sp], #32
        ret