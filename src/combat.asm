.include "mechanics.inc" // connect the mechanics constants to this file
.data
enemy_dmg_fmt: .string "The %s was hit. It's health is now %d.\n"
player_did_no_dmg_fmt: .string "The enemy completely shrugged off the attack. It takes no damage.\n"
player_dmg_fmt: .string "The %s's attack lands. Your health is now %d.\n"
player_heal_fmt: .string "You used a potion to heal yourself. Your health is now %d.\n"
enemy_drop_worse_fmt: .string "The downed enemy has dropped something. But it is no better than what you have, so you leave it.\n"
enemy_drop_fmt: .string "The downed enemy has dropped a %s. You have equipped it.\n"
enemy_drop_potion: .string "The downed enemy has dropped a potion.\n"
heal_empty_fmt: .string "You reach in your bag, but that slot is empty. You look kind of goofy. [Turn unused]\n"

.text

//Takes an enemy type, and determines the amount of damage done to the player (including reductions based on armor bonus). Print's player's new health
//called combat_enemy_attack to avoid naming with collision with subroutine in enemy.asm
.balign 4
.global combat_enemy_attack
combat_enemy_attack:
stp x29, x30, [sp, -48]!
mov x29, sp
str x19, [x29, 16] //store value in x19 on stack
mov x19, x0 //x19 = enemy type

bl get_player_defence
mov x1, x0 //x1 = player armour bonus
mov x0, x19 //x0 = enemy type
bl enemy_attack 

bl player_take_damage
str x20, [x29, 24] //store value in x20 on stack
mov x20, x0 //x20 = damage done by enemy

mov x0, x19
bl get_player_curr_health
str x21, [x29, 32] //store value in x21 on stack
mov w21, w0 //w21 = player's current health

mov x0, x19 //x0 = enemy type
bl get_enemy_name
mov x1, x0 //x1 = enemy's name as string
mov w2, w21 //pass in player's current health
ldr x0, =player_dmg_fmt
bl printf

ldr x19, [x29, 16] //restore x19
ldr x20, [x29, 24] //restore x20
ldr x21, [x29, 32] //restore x21

ldp x29, x30, [sp], 48
ret

//Takes an enemy's type, and current health and returns the enemy's new health after the player has attacked the enemy
.balign 4
.global combat_player_attack
combat_player_attack:
stp x29, x30, [sp, -48]!
mov x29, sp
str x19, [x29, 16] //store value in x19 on stack
mov x19, x0 //x19 = enemy type

str x20, [x29, 24] //store value in x20 on stack
mov x20, x1 //x20 = enemy health

bl get_player_damage
str x21, [x29, 32] //store value in x21 on stack
mov x21, x0 //x21 = damage done by player

mov x0, x19 //pass in enemy type
mov x1, x20 //pass in enemy health
mov x2, x21 //pass in damage done by player
bl take_damage //enemy take_damage
mov x9, x20 //temporarily save old health in x9
mov x20, x0 //x20 = new enemy health

cmp x9, x20 
b.eq enemy_took_no_dmg

mov x0, x19 //pass in enemy type
bl get_enemy_name //get address of enemy name as string
mov x1, x0//load enemy name as string
ldr x0, =enemy_dmg_fmt
mov x2, x20 // pass in new enemy health
bl printf
b player_attack_done

enemy_took_no_dmg:
ldr x0, =player_did_no_dmg_fmt
bl printf

player_attack_done:

mov x0, x20 //return new enemy health
ldr x19, [x29, 16] //restore x19
ldr x20, [x29, 24] //restore x20
ldr x21, [x29, 32] //restore x21

ldp x29, x30, [sp], 48
ret

//Takes a bag slot number (1-4) and heals the player then prints the player's new health
//Returns w0 = 1 if a potion was used, 0 if nothing happened (healing removed or empty slot)
.balign 4
.global combat_player_heal
combat_player_heal:
stp x29, x30, [sp, -32]! // uh to whomever is working on this part, i needed an extra 16 bits so i changed it from 16 to 32, lmk if something goes horrifically wrong
mov x29, sp

// check if you can heal
str x0, [x29, 16]               // save the slot number
mov w0, #MECH_HEAL              // load specific flag mask
bl mech_gate                    // check mechanic via that flag, print funny message if it's 0
cmp w0, #0 // check if flag is 0
b.eq combat_heal_removed // if it's 0, skip healing (w0 is already 0, so we return 0)
ldr x0, [x29, 16] // put back what was there before (i.e restore slot number)

bl bag_use_potion //assume slot number is in x0, returns the health healed (0 if the slot was empty/invalid)
cbz w0, combat_heal_empty // nothing to drink, tell the player and skip healing
mov x9, -1
mul x0, x0, x9 //x0 = -(health healed by potion)
bl player_take_damage //player_take_damage uses sub, so health - (-(health bonus)) = health + health bonus

bl get_player_curr_health
mov w1, w0 //w1 = player current health
ldr x0, =player_heal_fmt
bl printf
mov w0, #1 // return 1 = a potion was used
b combat_heal_removed // skip over the empty slot message

combat_heal_empty:
ldr x0, =heal_empty_fmt
bl printf
mov w0, #0 // return 0 = nothing happened

combat_heal_removed: // nothing happens if healing isnt skipped, if it is skipped we well... skip healing
ldp x29, x30, [sp], 32 // the str above was changed to 32 so changed accordingly
ret


//takes the number of enemies killed, the type of the last killed enemy and generates a reward
.balign 4
.global generate_reward
generate_reward:
stp x29, x30, [sp, -48]!
mov x29, sp

str x19, [x29, 16] //store x19 on stack
mov x19, x0 //x19 = enemies kill
str x20, [x29, 24] //store x20 on stack
mov x20, x1 //x20 = type of last killed Enemy
str x21, [x29, 32] //store x21 on stack

mov x9, 3
udiv x21, x19, x9 //number of enemies killed / 3
msub x21, x9, x21, x19 //remainder of enemies killed / 3

cmp x21, 2
b.ne remainder_not_eq_first
bl generate_weapon

b body_done
remainder_not_eq_first:
cmp x21, 1
b.ne remainder_not_eq_second
bl generate_armour

b body_done
remainder_not_eq_second:
cmp x21, 0
b.ne body_done
bl generate_potion

body_done:

ldr x19, [x29, 16] //restore x19 
ldr x20, [x29, 24] //restore x20
ldr x21, [x29, 32] //restore x21

ldp x29, x30, [sp], 48
ret

//Generates a weapon and equips it if it is better than what the player has
.balign 4
.global generate_weapon
generate_weapon:
stp x29, x30, [sp, -32]!
mov x29, sp
bl loot_weapon
str w0, [x29, 16] //store looted weapon

bl get_equipped_weapon
str w0, [x29, 20] //store currently equipped weapon
ldr w0, [x29, 16] //load looted weapon
bl equip_armour_if_better //w0 = weapon now currently worn by player

ldr w9, [x29, 20] //load previously equipped weapon
cmp w0, w9
b.eq did_not_equip_armor //if player is using the same weapon, drop was worse than what they had

bl get_weapon_name
mov x1, x0 //x1 = weapon name
ldr x0, =enemy_drop_fmt
bl printf
b weapon_generate_done

did_not_equip_weapon:
ldr x0, =enemy_drop_worse_fmt
bl printf

weapon_generate_done:

ldp x29, x30, [sp], 32
ret

//generates new armour and equips it if it is better than what the player has
.balign 4
.global generate_armour
generate_armour:
stp x29, x30, [sp, -32]!
mov x29, sp

bl loot_armour
str w0, [x29, 16] //store looted armor

bl get_equipped_armour
str w0, [x29, 20] //store currently equipped armor

ldr w0, [x29, 16] //load looted armor
bl equip_armour_if_better //w0 = armor now currently worn by player

ldr w9, [x29, 20] //load previously equipped armor
cmp w0, w9
b.eq did_not_equip_armor //if player is wearing the same armor, drop was worse than what they had

bl get_armour_name
mov x1, x0 //x1 = armour name
ldr x0, =enemy_drop_fmt
bl printf
b armor_generate_done

did_not_equip_armor:
ldr x0, =enemy_drop_worse_fmt
bl printf

armor_generate_done:


ldp x29, x30, [sp], 32
ret

//generates a potion and adds it to the player's bag if the player has space
.balign 4
.global generate_potion
generate_potion:
stp x29, x30, [sp, -32]!
mov x29, sp

ldr x0, =enemy_drop_potion
bl printf

bl loot_potion
bl offer_potion


ldp x29, x30, [sp], 32
ret



