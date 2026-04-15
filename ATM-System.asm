.MODEL SMALL
.STACK 100H

.DATA
    ; --- UI MESSAGES ---
    msg_insert      db 13,10,'--- ATM SYSTEM ---',13,10,'Insert your card (press ENTER)...$'
    msg_pin         db 13,10,'Enter 4-digit PIN: $'
    msg_wrong_pin   db 13,10,'Incorrect PIN. Try again.',13,10,'$'
    msg_blocked     db 13,10,'Too many incorrect attempts. Card blocked.$'
    msg_timeout     db 13,10,13,10,'[!] SESSION EXPIRED DUE TO INACTIVITY.',13,10,'$'
    
    msg_menu        db 13,10,13,10,'--- MAIN MENU ---'
                    db 13,10,'1. Deposit'
                    db 13,10,'2. Withdraw'
                    db 13,10,'3. Exit'
                    db 13,10,'4. Change PIN'
                    db 13,10,'5. Balance Inquiry'
                    db 13,10,'6. Transaction History'
                    db 13,10,'Choice: $'

    msg_deposit     db 13,10,'Enter amount to deposit: $'
    msg_withdraw    db 13,10,'Enter amount to withdraw: $'
    msg_insuff      db 13,10,'Error: Insufficient funds.$'
    msg_balance     db 13,10,'Current balance: $'
    msg_exit        db 13,10,'Thank you. Goodbye.$'
    
    msg_curr_pin    db 13,10,'Enter current PIN to verify: $'
    msg_new_pin     db 13,10,'Enter NEW 4-digit PIN: $'
    msg_pin_changed db 13,10,'PIN changed! Logging out...$'

    msg_history     db 13,10,'--- Recent Transactions ---$'
    msg_dep         db 13,10,'Deposit:  $'
    msg_wit         db 13,10,'Withdraw: $'
    msg_none        db 13,10,'No transactions recorded.$'

    ; --- DATA VARIABLES ---
    correct_pin     db '1234'
    entered_pin     db 4 dup(0)
    attempts        db 3
    balance         dw 1000
    start_ticks     dw 0          ; Stores the clock value when waiting starts

    trans_type      db 5 dup(?)    
    trans_amount    dw 5 dup(?)        
    trans_count     dw 0

.CODE
MAIN PROC
    MOV AX, @DATA
    MOV DS, AX

START_SCREEN:
    LEA DX, msg_insert
    MOV AH, 09H
    INT 21H

WAIT_ENTER:
    MOV AH, 01H
    INT 21H
    CMP AL, 13
    JNE WAIT_ENTER

; =========================================================
; FEATURE 1: PIN AUTHENTICATION - Abdullah Al Adib
; =========================================================
AUTH:
    CMP attempts, 0
    JLE BLOCKED

    LEA DX, msg_pin
    MOV AH, 09H
    INT 21H

    MOV AH, 0CH ; Clear buffer
    MOV AL, 0
    INT 21H

    MOV SI, 0
READ_PIN_LOOP:
    CALL GET_KEY_TIMEOUT  ; Custom procedure with 2-min timer
    MOV entered_pin[SI], AL
    
    ; Echo character manually
    MOV DL, AL
    MOV AH, 02H
    INT 21H

    INC SI
    CMP SI, 4
    JNE READ_PIN_LOOP

    ; Compare Logic
    MOV SI, 0
    MOV CX, 4
CHECK_PIN:
    MOV AL, entered_pin[SI]
    CMP AL, correct_pin[SI]
    JNE WRONG_PIN
    INC SI
    LOOP CHECK_PIN
    
    MOV attempts, 3 
    JMP MENU

WRONG_PIN:
    DEC attempts
    LEA DX, msg_wrong_pin
    MOV AH, 09H
    INT 21H
    JMP AUTH

BLOCKED:
    LEA DX, msg_blocked
    MOV AH, 09H
    INT 21H
    JMP TERMINATE

; =========================================================
; MAIN MENU LOGIC
; =========================================================
MENU:
    LEA DX, msg_menu
    MOV AH, 09H
    INT 21H

    CALL GET_KEY_TIMEOUT
    CMP AL, '1'
    JE DEPOSIT_FEAT
    CMP AL, '2'
    JE WITHDRAW_FEAT
    CMP AL, '3'
    JE EXIT_FEAT
    CMP AL, '4'
    JE CHANGE_PIN_FEAT
    CMP AL, '5'
    JE BALANCE_FEAT
    CMP AL, '6'
    JE HISTORY_FEAT
    JMP MENU

; =========================================================
; FEATURE 3 & 4 (DEPOSIT/WITHDRAW)
; =========================================================
DEPOSIT_FEAT:
    LEA DX, msg_deposit
    MOV AH, 09H
    INT 21H
    CALL READ_NUM_TIMEOUT
    MOV BX, AX    
    ADD balance, BX
    MOV SI, trans_count
    CMP SI, 5
    JGE MENU
    MOV trans_type[SI], 'D'
    MOV DI, SI
    SHL DI, 1
    MOV trans_amount[DI], BX
    INC trans_count
    JMP MENU

WITHDRAW_FEAT:
    LEA DX, msg_withdraw
    MOV AH, 09H
    INT 21H
    CALL READ_NUM_TIMEOUT
    MOV BX, AX 
    MOV AX, balance
    CMP AX, BX
    JL INSUFFICIENT
    SUB balance, BX
    MOV SI, trans_count
    CMP SI, 5
    JGE BALANCE_FEAT
    MOV trans_type[SI], 'W'
    MOV DI, SI
    SHL DI, 1
    MOV trans_amount[DI], BX
    INC trans_count
    JMP BALANCE_FEAT

INSUFFICIENT:
    LEA DX, msg_insuff
    MOV AH, 09H
    INT 21H
    JMP MENU

; =========================================================
; FEATURE 2: HISTORY & BALANCE
; =========================================================
BALANCE_FEAT:
    LEA DX, msg_balance
    MOV AH, 09H
    INT 21H
    MOV AX, balance
    CALL PRINT_NUM
    JMP MENU

HISTORY_FEAT:
    MOV CX, trans_count
    CMP CX, 0
    JE NO_HISTORY
    LEA DX, msg_history
    MOV AH, 09H
    INT 21H
    MOV SI, 0 
    MOV DI, 0 
HIST_LOOP:
    PUSH CX
    CMP trans_type[SI], 'D'
    JE PRINT_DEP
    LEA DX, msg_wit
    JMP DISP_HIST
PRINT_DEP:
    LEA DX, msg_dep
DISP_HIST:
    MOV AH, 09H
    INT 21H
    MOV AX, trans_amount[DI]
    CALL PRINT_NUM
    INC SI
    ADD DI, 2
    POP CX
    LOOP HIST_LOOP
    JMP MENU
NO_HISTORY:
    LEA DX, msg_none
    MOV AH, 09H
    INT 21H
    JMP MENU

; =========================================================
; FEATURE 5: CHANGE PIN
; =========================================================
CHANGE_PIN_FEAT:
    LEA DX, msg_curr_pin
    MOV AH, 09H
    INT 21H
    MOV SI, 0
VERIFY_OLD:
    CALL GET_KEY_TIMEOUT
    ; Echo manually
    MOV DL, AL
    MOV AH, 02H
    INT 21H
    CMP AL, correct_pin[SI]
    JNE WRONG_PIN 
    INC SI
    CMP SI, 4
    JNE VERIFY_OLD

    LEA DX, msg_new_pin
    MOV AH, 09H
    INT 21H
    MOV SI, 0
SET_NEW:
    CALL GET_KEY_TIMEOUT
    ; Echo manually
    MOV DL, AL
    MOV AH, 02H
    INT 21H
    MOV correct_pin[SI], AL
    INC SI
    CMP SI, 4
    JNE SET_NEW

    LEA DX, msg_pin_changed
    MOV AH, 09H
    INT 21H
    JMP AUTH 

; =========================================================
; FEATURE 6: EXIT & TIMEOUT HANDLER
; =========================================================
SESSION_EXPIRED:
    LEA DX, msg_timeout
    MOV AH, 09H
    INT 21H
    MOV attempts, 3 ; Reset for next user
    JMP START_SCREEN

EXIT_FEAT:
    LEA DX, msg_exit
    MOV AH, 09H
    INT 21H
TERMINATE:
    MOV AX, 4C00H
    INT 21H

MAIN ENDP

; --- HELPERS ---

; Gets one character with a 2-minute timer logic
GET_KEY_TIMEOUT PROC
    ; Get current clock ticks
    MOV AH, 00H
    INT 1AH
    MOV [start_ticks], DX
POLL_KEY:
    ; Check if key pressed (Non-blocking)
    MOV AH, 01H
    INT 16H
    JNZ KEY_HIT  ; If ZF=0, a key is waiting

    ; No key pressed, check time difference
    MOV AH, 00H
    INT 1AH
    SUB DX, [start_ticks]
    
    ; 120 seconds * 18.2 = 2184 ticks
    CMP DX, 182 
    JA SESSION_EXPIRED_JUMP
    JMP POLL_KEY

KEY_HIT:
    ; Key is waiting, read it into AL
    MOV AH, 00H
    INT 16H
    RET

SESSION_EXPIRED_JUMP:
    ; We need a far jump if code segment is large, but JMP is fine here
    POP AX ; Clean return address from stack before jumping
    JMP SESSION_EXPIRED
GET_KEY_TIMEOUT ENDP

; Multi-digit number input with timeout support
READ_NUM_TIMEOUT PROC
    XOR BX, BX
RN_LOOP:
    CALL GET_KEY_TIMEOUT
    CMP AL, 13   ; Enter
    JE RN_EXIT
    
    ; Echo manually
    MOV DL, AL
    MOV AH, 02H
    INT 21H
    
    SUB AL, '0'  
    MOV AH, 0
    MOV CX, AX
    MOV AX, BX
    MOV DX, 10
    MUL DX       
    ADD AX, CX
    MOV BX, AX
    JMP RN_LOOP
RN_EXIT:
    MOV AX, BX
    RET
READ_NUM_TIMEOUT ENDP

PRINT_NUM PROC
    MOV BX, 10
    MOV CX, 0
PN1:
    XOR DX, DX
    DIV BX
    PUSH DX
    INC CX
    OR AX, AX
    JNE PN1
PN2:
    POP DX
    ADD DL, '0'
    MOV AH, 02H
    INT 21H
    LOOP PN2
    RET
PRINT_NUM ENDP

END MAIN