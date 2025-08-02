;***************************************************************************************************
;
;   S Y S T E M   R O U T I N E S
;  
;---------------------------------------------------------------------------------------------------
SysPrintChar		equ		$032a	; Prints char from register a to screen (also spec char like CR)
SysNewLine			equ		$20f9	; Outputs CR to screen if cursor is not already at the beginning of line
SysMsgOut			EQU		$28a7	; MsgOut(hl)
SysStartBASIC		equ		$1a19	; Start BASIC
SysRaiseError 		equ		$19a2	; Raise BASIC Error - Error number in A
SysRaiseSyntaxError	equ		$1997	; Raise BASIC Syntax Error routine
SysBASICStop		equ		$1da0	; BASIC STOP proc with Break Key pressed
SysBASICReset		equ 	$1b9a	; Restart BASIC
SysBASICDeletePrg	equ		$1b4d	; Wipe out BASIC variables and set BASIC Ready
PrintMsg_IN_LINE	equ		$0fa7	; Print IN <line number from hl>
SysCheckNextChar	equ 	$1d78	; BASIC Parser Main routine
SysExecRUN			equ		$36e9	; Execute BASIC RUN command
SysParseNextExpr	equ		$1d1e	; Parse next BASIC expression
SysSetPrgReady		equ		$1ae8	; Reset BASIC and set BASIC Program ready to run (start adr pushed on Stack)

SysCheckIllegalDirect equ	$2828	; Throw ILLEGAL DIRECT Error if current BASIC line <> FFFF

SysEvalByteExpr		equ		$2b1c	; Evaluate Integer expression and places it in ACC and register de
SysEvalBasicExpr	equ		$2337	; Evaluate any BASIC expression and place result in ACC			
SysPrintNum			equ		$0faf	; Print 16bit integer number from reg HL on screen
SysNumToStr			equ		$0fbd	; Convert Numeric value from ACC to String (hl will point to start of string)
SysStrVarToBCD		equ		$09c4	; Copy String Vector to BCD (BC=chars address, D=length)
SysStrToACC			equ		$2865	; Create String Vector from (hl) and store in ACC
SysGetStrVarPtr		equ		$29da	; Get VARPTR of string stored in ACC
SysExecINPUTProc	equ		$21bd	; Execute part of BASIC INPUT command to evaluate Variable value 
SysErrRaiseFuncCode equ		$1e4a	; Raise BASIC FUNCTION CODE	Error
SYS_TXT_READY		equ		$1929	; 'READY' text
