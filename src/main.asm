.include "mechanics.inc" // connect the mechanics constants to this file
define(fp, x29)
define(lr, x30)

                .data
intro_fmt:      .string "Welcome to Dungeon RPG!\nEnter 1 to start!"
enemy_encounter_fmt: .string "Enemy encountered!\nHealth: %ld\n"
choices_fmt:    .string "1) Attack\n2) Heal\n3) Run\n-1) quit\n"
fmt_in:         .string "%ld"
invalid_fmt:    .string "Invalid Choice\n"
run_fmt:        .string "Player decided to run\n"
enemy_dead_fmt: .string "\nEnemy has died\n"
player_dead_fmt:    .string "Player has died. Game over!\n"
player_win_fmt: .string "You have won the game!\n"
heal_prompt_fmt: .string "Which potion would you like to use (1-4): "
potion_slot_fmt: .string "%d"

        .text
        .balign 4
        .global main
/* Introduce game
    - Initialize player
    - Initialize kill counter
    
    - Callee-Saved Register
        - x19 = Current enemy
        - x20 = Current Enemy Health
        - x21 = Kill Counter
 */
main:
        stp     x29, x30, [sp, -64]!
        mov     x29, sp

        str     x19, [fp, 16] // Current Enemy
        str     x20, [fp, 24] // Current Enemy Health
        str     x21, [fp, 32] // Kill Counter


        //Initialize Player
        bl      player_init
        bl      mech_init // initialize mechanic flags
        mov     x21, #0

        bl seed_rand //seed random number generator

        //print intro
        ldr     x0, =intro_fmt
        bl      printf

        ldr     x0, =fmt_in
        add x1, fp, 40 //x1 = fp + 40
        bl      scanf
        
        //Check if player starts
check_player_start:
        // if 1 (valid input) branch to create_enemy, else print invalid and branch back
        ldr x9, [fp, 40] //load user input from stack
        cmp     w0, 1 
        b.eq    create_enemy
        b      invalid

        b       main

/* Initialize enemy
 */
create_enemy:

    // Generate enemy
    bl      generate_enemy
    mov     x19, x0         //Set x19 to the enemy generated (x0)

    //Get Enemy health
    mov     x0, x19
    bl      get_max_health
    mov     x20, x0         // Set x20 to enemy health

    ldr     x0, =enemy_encounter_fmt
    mov x1, x20 
    bl      printf

    b       game_loop

/* subroutine for invalid input
 */
invalid:
    ldr     x0, =invalid_fmt
    bl      printf
    b check_player_start

/* Game start loop
    - generate enemy
    - ask for choice
        - Attack -> branch to combat_loop
        - Run -> branch to run
        - Heal -> branch to heal
 */
game_loop:

    //Give options
    ldr     x0, =choices_fmt
    bl      printf

    ldr     x0, =fmt_in
    add x1, fp, 40 //x1 = fp + 40
    bl      scanf

    /* Choice comparision
        1 = attack -> branch to combat_loop
        2 = heal -> branch to heal
        3 = run -> branch to run
     */

    ldr w0, [fp, 40] //load user input
    cmp w0, -1
    b.eq game_done
    cmp     w0, 1
    b.eq     main_player_attack
    cmp     w0, 2
    b.eq      heal
    cmp     w0, 3
    b.eq      run

    b       game_loop //Branch back to main if choice invalid

/* Combat loop (if attack is chosen)
    - Check if enemy dead
        - If dead -> branch to enemy_dead
            - level up?
    - Attack if enemy not dead -> continue in combat_loop
        - Calculate damage and change player stats
        - Check player alive or not
            - if alive -> branch to game_loop
            - if dead -> branch to game_over
 */
main_player_attack:
    mov x0, x19 //x0 = enemy type
    mov     x1, x20 //x1 = enemy health
    bl combat_player_attack
    mov x20, x0 //x20 = new enemy health

    mov x0, x20 //x0 = enemy health
    bl is_enemy_alive
    cmp     w0, 0
    b.le    enemy_dead //If enemy health <= 0, go to enemy_dead

    b main_enemy_attack

main_enemy_attack:
    mov x0, x19 //x0 = enemy type
    bl combat_enemy_attack

    bl is_player_alive
    cmp x0, 1 
    b.ne game_over
    b game_loop


/* Run option
    - branch to game_loop: generate new enemy?
 */
run:
    // check to see if you can run in the first place
    mov     w0, #MECH_FLEE // load flag mask
    bl      mech_gate // branch to check flag, also prints funny message if flag is 0
    cmp     w0, #0 // is flag 0
    b.eq    game_loop // if it's 0, skip running and branch

    // Print run dialogue -> branch to create enemy (restart)
    ldr     x0, =run_fmt
    bl      printf

    b       create_enemy


/* Heal option
    - Heal player
        - change stats
 */
heal:


    bl bag_print
    ldr x0, =heal_prompt_fmt
    bl printf

    add x1, fp, 40 //get address at fp + 40
    ldr x0, =potion_slot_fmt
    bl scanf //fp + 40 = bag slot num

    ldr w9, [fp, 40] //load user input
    cmp w9, 4 
    b.gt heal //if user input is greater than 4, get input again
    cmp w9, 1
    b.lt heal //if user input is less than 1, get input again
    
    mov w0, w9                 // pass in the slot the player typed
    bl combat_player_heal
    cmp w0, 0
    b.eq game_loop             // nothing was used... so no turn is spent
    b main_enemy_attack


/* Player has killed enemy
    - Increment kill counter
    - Generate item as reward
        - ask to take or leave
    - branch back to game_loop
 */
enemy_dead:
    bl      mech_advance_tick // advances mechanic removal system one tick per enemy killed
    add     x21, x21, #1

    cmp     x21, #10        // check if player has killed 10 or more enemies, branch to game_won if yes
    b.ge    game_won

    ldr     x0, =enemy_dead_fmt
    bl      printf

    cmp     x21, #10        // check if player has killed 10 or more enemies, branch to game_won if yes
    b.ge    game_won

    mov x0, x21 //pass in enemies killed
    mov x1, x19 //pass in latest enemy type
    bl generate_reward

    b       create_enemy

/* Game Over
    - Player has died
 */
game_over:
    ldr     x0, =player_dead_fmt
    bl      printf

    b       game_done

/* Game won
    - Player has won
 */
game_won:
    ldr     x0, =player_win_fmt
    bl      printf

    b       game_done

/* Game Done
 */
game_done:
        mov     x0, 0

        ldr     x19, [fp, 16]
        ldr     x20, [fp, 24]
        ldr     x21, [fp, 32]

        ldp     x29, x30, [sp], 64
        ret