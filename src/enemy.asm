.data
enemy1: .string "enemy1"
enemy2: .string "enemy2"
enemy3: .string "enemy3"
enemy4: .string "enemy4"
enemy5: .string "enemy5"
enemy6: .string "enemy6"
enemy7: .string "enemy7"
enemy8: .string "enemy8"
invalid_m: .string "enemy invalid"

.balign 8
enemies: .dword enemy1, enemy2, enemy3, enemy4, enemy5, enemy6, enemy7, enemy8 //contains addresses for all enemy names; used to print enemy names

enemy_types = 8

.text

.balign 4
.global generate_enemy
generate_enemy:
    stp x29, x30, [sp, -16]!
    mov x29, sp

    mov x0, enemy_types //x0 = n
    bl get_rand_num_under_n

    //x0 should be the random number, so no need to set it to anything else
    ldp x29, x30, [sp], 16
    ret

.balign 4
.global get_enemy_name
//takes an enemy type and returns the address to it's name as a string
get_enemy_name:
    cmp w0, 7 //is type less than 7
    b.le enemy_valid
    cmp w0, 0 //is type less than 0
    b.ge enemy_valid

    ldr x0, =invalid_m
    b got_name
enemy_valid:
    mov w9, w0 //w9 = enemy type
    ldr x10, =enemies //x10 = address of name addresses
    ldr x0, [x10, w9, sxtw 3] // x0 = address of string at enemy type

got_name:    
    ret

.balign 4
.global enemy_attack
//Takes an enemy type, and an armor type/bonus and returns the damage done by the enemy
enemy_attack:
stp x29, x30, [sp, -32]!
mov x29, sp

str x0, [x29, 16] //store enemy type at fp + 16
str x1, [x29, 20] //store armor bonus at fp + 20

//sample way for getting damage, not set in stone
mov x0, 5 //base damage max
bl get_rand_num_under_n

ldr w10, [x29, 16]//load enemy type from fp + 16
mov w9, 2
mul w10, w10, w9 //w10 = enemy type * 2
add w0, w0, w10 // w0 = base damage + enemy type * 2

ldr w10, [x29, 20] //load armor bonus from fp + 16
sub w0, w0, w10

cmp w0, 0 // w0 < 0
csel w0, wzr, w0, lt //w0 = (w0 < 0) ? 0 : w0, ensures that negative damage is not dealt
ldp x29, x30, [sp], 32
ret

.balign 4
.global get_max_health
//Takes an enemy type and returns the initial max health of the enemy
get_max_health:
    mov x9, 12
    mul x0, x9, x0 //x0 = enemy type * multiplier
    add x0, x0, 10 //enemy type * multiplier + bonus = health
    ret //max_health in x0

.balign 4
.global take_damage
//takes an enemy type, its health and damage done by the player. Applies damage - enemy's armor bonus and returns the new health
take_damage:
    //get armor bonus
    add w10, w0, 2 //enemy type + n = armor bonus

    sub x9, x2, x10 //player damage - armor bonus = total damage
    cmp x9, 0 //total damage < 0
    csel x9, xzr, x9, lt //x9 = (x9 < 0) ? 0 : x9, if total damage < 0, total damage = 0

    //take health
    sub x1, x1, x9 //enemy health - total damage = new enemy health
    cmp x1, 0 //new health < 0
    csel x1, xzr, x1, lt //if new health < 0, then new health = 0, else new health = new health
    mov x0, x1 //return new health
    ret
    
.balign 4
.global is_enemy_alive
//takes an enemy's health and returns a 1 if the health is greater than 0, 0 otherwise
is_enemy_alive:
cmp x0, 0 //x0 == 0
mov x9, 1 //flag value for enemy being alive
csel x0, xzr, x9, eq //x0 = (x0 == 0) ? 0 : 1
ret

