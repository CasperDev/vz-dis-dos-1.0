CR					EQU		$0d			; CR char
UP					EQU		$1b			; Cursor Up			

;***************************************************************************************************
;
;   S Y S T E M   V A R I A B L E S
;  
;---------------------------------------------------------------------------------------------------
SysVecParse			equ		$7803	; System Jump to Parser routine
SysCursorAddr		equ		$7820	; Address of Cursor position on Screen 
SysCursorChar		equ 	$783c	; holds oryginal char under screen Cursor
SysBASICStack		EQU		$78a0	
SysMemTopPtr    	EQU     $78B1   ; Address of highest available RAM 
SysStrSpacePtr		EQU		$78d6 	; String space pointer (current location).
SysBackupStack		EQU		$78e8   ; backspaced stack address
SysBASICStartMem	equ		$7ae9	; address of first byte of BASIC program
SysBASPrgStartPtr	equ 	$78a4	; 16bit pointer to start of current BASIC Program
SysBASPrgEndPtr		equ 	$78f9	; 16bit pointer to end of current BASIC Program
SysArrayStartPtr	equ 	$78fb	; 16bit pointer to start of area for BASIC arrays
SysArrayEndPtr		equ 	$78fd	; 16bit pointer to end of area for BASIC arrays
SysBASICLineNo		equ		$78a2	; Current line being processed by BASIC.
SysBASICLineBufPtr	equ		$78a7	; Current line being processed by BASIC.

SysINPUTSrcFlag		equ     $78a9	; Source for DATA/INPUT - 0 if cassete input else non zero
SysErrorLineNo		equ		$78ea	; BASIC Line where Error occoured
SysEditLineNo		equ		$78ec	; BASIC Line currently edited
SysEditBufCnt		equ		$7aaf	; Number of characters in Edit Buffer left to process		
SYS_ACC				equ		$7921	; BASIC Accumulator starts here (double 8 bytes, single 4 bytes, int 2 bytes, string 3 bytes) 
