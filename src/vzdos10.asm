; z80dasm 1.1.2
; command line: z80dasm -a -l -t -g 0x4000 -o vzdos10.asm bin\vzdos10.rom


	include "floppyio.inc"
	include "dosstruct.inc"
	include "sysvars.inc"
	include "syscalls.inc"
	include "keybvars.inc"

;***************************************************************************************************
; ROM SEQUENCE & INIT PROC
	org	$4000
	db $aa,$55,$e7,$18																				;4000	aa 55 e7 18 

;***************************************************************************************************

	di								; disable Interrupts											;4004	f3 
	
	jp DOSInit						; DOS initialize routine 										;4005	c3 47 40 	. G @ 
	jp PWRON						; Disk power ON													;4008(!)c3 26 5e 	. & ^ 
	jp PWROFF						; Disk power OFF												;400b(!)c3 37 5e 	. 7 ^ 
	jp ERROR						; Error handling routine										;400e(!)c3 3d 42 	. = B 
	jp RDMAP						; Read the track map of the disk								;4011(!)c3 fd 46 	. . F 
	jp CLEAR						; Clear a sector of the disk									;4014(!)c3 2f 47 	. / G 
	jp SVMAP						; Save sector allocation map to the disk						;4017(!)c3 3a 47 	. : G 
	jp INIT							; Initialize the disk											;401a(!)c3 e9 4a 	. . J 
	jp CSI							; Command string interpreter									;401d(!)c3 6a 52 	. j R 
	jp HEX							; Convert ASCII to HEX											;4020(!)c3 bc 52 	. . R 
	jp IDAM							; Read identification address mark								;4023(!)c3 ed 52 	. . R 
	jp CREATE						; Create an entry in directory									;4026(!)c3 7e 57 	. ~ W 
	jp MAP							; Search for empty sector										;4029(!)c3 c2 57 	. . W 
	jp SEARCH						; Search for file in directory									;402c(!)c3 16 58 	. . X 
	jp FIND							; Search empty space in directory								;402f(!)c3 67 58 	. g X 
	jp WRITE						; Write a sector to disk										;4032(!)c3 9c 58 	. . X 
	jp READ							; Read a sector from disk										;4035(!)c3 22 5a 	. " Z 
	jp DLY							; Delay mS in reg C												;4038(!)c3 a3 5d 	. . ] 
	jp STPIN						; Track step in													;403b(!)c3 b3 5d 	. . ] 
	jp STPOUT						; Track step out												;403e(!)c3 e6 5d 	. . ] 
	jp LOAD							; Load a file from disk											;4041(!)c3 9c 43 	. . C 
	jp SAVE							; Save a file to disk											;4044(!)c3 59 44 	. Y D 



;***************************************************************************************************
; DOS INIT
; Executes at computer BOOT time when OS detects DOS ROM exists.
; - Resets Floppy Drive Controller hardware do default state.
; - Allocates 311 bytes at top of RAM for DOS Work Area (variables and buffers)
; - install hook to intercept BASIC command parser
;***************************************************************************************************
DOSInit:
; Setup Drive Controller 
; * Step Motor 0001
; * Drive 1 disabled
; * Drive 2 disabled
; * Write Request (inactive)
; * Write Data = 1
	ld a,%01100001					; Write Req + Write Data + Step Motor Phase (0001)				;4047	3e 61 	> a 
	out (FLCTRL),a					; set Flopy Control byte										;4049	d3 10 	. . 

; -- Allocate DOS memory - check top memory
	ld hl,(SysMemTopPtr)			; hl - current top memory address								;404b	2a b1 78 	* . x 
	push hl							; save hl - top address											;404e	e5 	. 
	ld de,-310						; de = -310 bytes to substract									;404f	11 ca fe 	. . . 
	add hl,de						; substract 310 bytes											;4052	19 	. 
	push hl							; transfer hl - new top address									;4053	e5 	. 
	pop iy							; ... to IY register - DOS Base									;4054	fd e1 	. . 

; -- check if enough memory
	pop hl							; hl - old top memory											;4056	e1 	. 
	ld de,$8000						; de = -32767													;4057	11 00 80 	. . . 
	or a							; clear Carry Flag												;405a	b7 	. 
	sbc hl,de						; check if top mem less than $8000								;405b	ed 52 	. R 
	jp nc,.continue					; no - continue													;405d	d2 6a 40 	. j @ 

; -- not enough memory - display error and jump to BASIC
	ld hl,ERR_InsufficientMemoryForDOS	; Error message												;4060	21 40 41 	! @ A 
	ei								; enable interrupts												;4063	fb 	. 
	call SysMsgOut					; print message on screen										;4064	cd a7 28 	. . ( 
	jp SysStartBASIC				; jump to BASIC													;4067	c3 19 1a 	. . . 


; **************************************************************************************************
; Reserve 311 bytes for DOS Structure
; Reallocate all BASIC pointers
.continue:
; -- set new MEMTOP 311 bytes lower
	add hl,de						; restore hl back to old top memory								;406a	19 	. 
	ld de,311						; reserve 311 bytes of memory									;406b	11 37 01 	. 7 . 
	sbc hl,de						; substract 311 bytes from old top mem							;406e	ed 52 	. R 
	ld (SysMemTopPtr),hl			; store as new MEMTOP											;4070	22 b1 78 	" . x 
; -- update BASIC String Space Pointer 
	ld (SysStrSpacePtr),hl			; store as new String Space Pointer								;4073	22 d6 78 	" . x 
; -- update BASIC Stack Address
	ld de,50						; 50 bytes of String Space										;4076	11 32 00 	. 2 . 
	or a							; clear Carry Flag												;4079	b7 	. 
	sbc hl,de						; calculate new address											;407a	ed 52 	. R 
	ld (SysBASICStack),hl			; store as new BASIC Stack Address								;407c	22 a0 78 	" . x 
; -- update BASIC Backspaced Stack Address
	dec hl																							;407f	2b 	+ 
	dec hl							; decrement by 2												;4080	2b 	+ 
	ld (SysBackupStack),hl			; store as new Backspaced Stack Address							;4081	22 e8 78 	" . x 
; -- set CPU Stack Pointer to new value
	inc hl																							;4084	23 	# 
	inc hl							; increment back by 2											;4085	23 	# 
	ld sp,hl						; set CPU stack Pointer											;4086	f9 	. 



; **************************************************************************************************
; Initialize DOS Block Memory
; Reset all parameters to default values
;
	ld (iy+DTRCK),0					; Current Track Number = 0	(Drive Head position)				;4087	fd 36 14 00 	. 6 . . 
	ld (iy+TRCK),0					; User Track Number	= 0											;408b	fd 36 12 00 	. 6 . . 
	ld (iy+SCTR),0					; User Sector Number = 0										;408f	fd 36 11 00 	. 6 . . 
	ld (iy+RETRY),10				; Read/Write Retry Counter = 10									;4093	fd 36 13 0a 	. 6 . . 
	ld (iy+NTRK),0					; Next Track = 0												;4097	fd 36 16 00 	. 6 . . 
	ld (iy+NSCT),0					; Next Sector = 0												;409b	fd 36 15 00 	. 6 . . 
	ld (iy+FCB1),0					; File Control Block 1 Open Flag = not open 					;409f	fd 36 17 00 	. 6 . . 
	ld (iy+FCB2),0					; File Control Block 2 Open Flag = not open						;40a3	fd 36 24 00 	. 6 $ . 
	ld (iy+DK),$10					; Selected Drive 1												;40a7	fd 36 0b 10 	. 6 . . 
	ld (iy+LTHCPY),%01100001		; Update Shadow Register with value written to FDC Control 		;40ab	fd 36 33 61 	. 6 3 a 
; -- Stepper Phase contains 4 bits values duplicated in high and low nibble
;    this way futher rotation operations used by StepIn and StepOut don't need any corrections
	ld (iy+PHASE),%00010001			; Stepper Phase 0001-0001										;40af	fd 36 38 11 	. 6 8 . 

; -- set address of Sector Data as operation Buffer
	push iy							; iy - DOS base address											;40b3	fd e5 	. . 
	pop hl							; copy to hl													;40b5	e1 	. 
	ld de,SectorBuffer				; offset from DOS Base to Sector Buffer							;40b6	11 4d 00 	. M . 
	add hl,de						; hl - absolute address of Sector Data Buffer					;40b9	19 	. 
	ld (iy+DBFR),l					; store as Data Buffer (low byte)								;40ba	fd 75 31 	. u 1 
	ld (iy+DBFR+1),h				; store as Data Buffer (high byte)								;40bd	fd 74 32 	. t 2 

; -- fill Sector Header data with default values
; only 10 bytes of Sector Header ending sequence: GAP2 + IDAM ending
	ld de,-10						; de = -10 														;40c0	11 f6 ff 	. . . 
	add hl,de						; hl - 10 bytes before sector buffer							;40c3	19 	. 
	ex de,hl						; de - SectorHeader address 									;40c4	eb 	. 
	ld hl,SectorGAP2Data			; hl - default Sector Header ending sequence (source)			;40c5	21 3e 4d 	! > M 
	ld bc,10						; 10 bytes to copy												;40c8	01 0a 00 	. . . 
	ldir							; copy template data											;40cb	ed b0 	. . 

; --set address for Disk Allocation Map Buffer
	push iy							; iy - DOS base address											;40cd	fd e5 	. . 
	pop hl							; copy to hl													;40cf	e1 	. 
	ld de,MapBuffer					; offset from DOS base to Alloc Map Buffer area					;40d0	11 e7 00 	. . . 
	add hl,de						; hl - absolute address of Alloc Map Buffer						;40d3	19 	. 
	ld (iy+MAPADR),l				; store low byte												;40d4	fd 75 34 	. u 4 
	ld (iy+MAPADR+1),h				; store high byte												;40d7	fd 74 35 	. t 5 

; -- reset Head position in Floppy Drive 1 to Track 00
;    move Head 40 times so it will be on Track 00 no matter where it was when power off
	call PWRON						; Disk power ON													;40da	cd 26 5e 	. & ^ 
	ld b,40							; max 40 tracks to STEPOUT										;40dd	06 28 	. ( 
	call STPOUT						; step out 40 times 											;40df	cd e6 5d 	. . ] 
	call PWROFF						; Disk power OFF												;40e2	cd 37 5e 	. 7 ^ 

; -- Hook Up BASIC parser (RST 10) to allow DOS Commands
	ld hl,DOSCheckNextChar			; NextToken replace routine										;40e5	21 86 42 	! . B 
	ld (SysVecParse+1),hl			; set new jump address to intercept BASIC Parser				;40e8	22 04 78 	" . x 

; -- print DOS BASIC V1.0
	ld hl,TxtDosBasic10				; text message "DOS BASIC V1.1"									;40eb	21 0f 41 	! . A 
	ei								; enable interrupt 												;40ee	fb 	. 
	call SysMsgOut					; print message on screen via System routine					;40ef	cd a7 28 	. . ( 

; -- check if another ROM is present - continue chain initialization
	ld hl,$6000						; ROM address 													;40f2	21 00 60 	! . ` 
; -- test ROM sequence: AA 55 E7 18
	ld a,$aa						; a - 1st sequence byte											;40f5	3e aa 	> . 
	cp (hl)							; test if matches												;40f7	be 	. 
	inc hl							; hl - next ROM address											;40f8	23 	# 
	jr nz,.finish					; no - start BASIC												;40f9	20 10 	  . 
	ld a,$55						; a - 2nd sequence byte											;40fb	3e 55 	> U 
	cp (hl)							; test if matches												;40fd	be 	. 
	inc hl							; hl - next ROM address											;40fe	23 	# 
	jr nz,.finish					; no - start BASIC												;40ff	20 0a 	  . 
	ld a,$e7						; a - 3rd sequence byte											;4101	3e e7 	> . 
	cp (hl)							; test if matches												;4103	be 	. 
	inc hl							; hl - next ROM address											;4104	23 	# 
	jr nz,.finish					; no - start BASIC												;4105	20 04 	  . 
	ld a,$18						; a - 4th sequence byte											;4107	3e 18 	> . 
	cp (hl)							; test if matches												;4109	be 	. 
	inc hl							; hl - next ROM address											;410a	23 	# 
.finish:
	jp nz,SysStartBASIC				; no - start BASIC --------------------------------------------	;410b	c2 19 1a 	. . . 
; -- if match found then start ROM init routine
	jp (hl)							; jump to ROM Init ($6004) ------------------------------------	;410e	e9 	. 


; **************************************************************************************************
; DOS Title Text
TxtDosBasic10:
	db UP,UP,"DOS BASIC V1.0",CR,CR,0	;410f	1b 1b 44 4f 53 20 42 41 53 49 43 20 56 31 2e 30 0d 0d 00 	. 

ErrorsTable:	
									; Error 00   NO ERROR (OK)
									; Error 01   SYNTAX ERROR
	dw ERR_FileAlreadyExists		; Error 02   FILE ALREADY EXISTS								;4122	5e 41 	A 
	dw ERR_DirectoryFull			; Error 03   DIRECTORY FULL										;4124	73 41 	A 
	dw ERR_DiskWriteProtected		; Error 04   DISK WRITE PROTECTED								;4126	83 41 	A 
	dw ERR_FileNotOpen				; Error 05   FILE NOT OPEN										;4128	99 41 	A 
	dw ERR_DiskIOError				; Error 06   DISK I/O ERROR										;412a	a8 41 	A 
	dw ERR_DiskFull					; Error 07   DISK FULL											;412c	b8 41 	A 
	dw ERR_FileAlreadyOpen			; Error 08   FILE ALREADY OPEN									;412e	c3 41 	. A . 
	dw ERR_DiskIOError				; Error 09   SECTOR NOT FOUND									;4130	a8 41 	A 
	dw ERR_DiskIOError				; Error 10   CHECKSUM ERROR										;4132	a8 41 	A 
	dw ERR_UnsupportedDevice		; Error 11   UNSUPPORTED DEVICE									;4134	d6 41 	. A 
	dw ERR_FileTypeMismatch			; Error 12   FILE TYPE MISMATCH									;4136	ea 41 	. A . 
	dw ERR_FileNotFound				; Error 13   FILE NOT FOUND										;4138	fe 41 	A 
	dw ERR_DiskBufferFull			; Error 14   DISK BUFFER FULL									;413a	0e 42 	. B 
	dw ERR_IllegalRead				; Error 15   ILLEGAL READ										;413c	20 42 	  B 
	dw ERR_IllegalWrite				; Error 16   ILLEGAL WRITE										;413e	2e 42 	. B 
									; Error 17   BREAK

; **************************************************************************************************
; Error Texts
; Every text is terminated with byte 0 (NULL)
ERR_InsufficientMemoryForDOS:
	db "?INSUFFICIENT MEMORY FOR DOS",CR,0	;4140	3f 49 4e 53 55 46 46 49 43 49 45 4e 54 20 4d 45 4d 4f 52 59 20 46 4f 52 20 44 4f 53 0d 00 	. 
ERR_FileAlreadyExists:
	db "?FILE ALREADY EXISTS",0				;415e	3f 46 49 4c 45 20 41 4c 52 45 41 44 59 20 45 58 49 53 54 53 00 	. 
ERR_DirectoryFull:
	db "?DIRECTORY FULL",0					;4173	3f 44 49 52 45 43 54 4f 52 59 20 46 55 4c 4c 00 	. 
ERR_DiskWriteProtected:
	db "?DISK WRITE PROTECTED",0			;4183	3f 44 49 53 4b 20 57 52 49 54 45 20 50 52 4f 54 45 43 54 45 44 00 	. 
ERR_FileNotOpen:
	db "?FILE NOT OPEN",0					;4199	3f 46 49 4c 45 20 4e 4f 54 20 4f 50 45 4e 00 	. 
ERR_DiskIOError:
	db "?DISK I/O ERROR",0					;41a8	3f 44 49 53 4b 20 49 2f 4f 20 45 52 52 4f 52 00 	. 
ERR_DiskFull:
	db "?DISK FULL",0						;41b8	3f 44 49 53 4b 20 46 55 4c 4c 00 	. 
ERR_FileAlreadyOpen:
	db "?FILE ALREADY OPEN",0				;41c3	3f 46 49 4c 45 20 41 4c 52 45 41 44 59 20 4f 50 45 4e 00 	. 
ERR_UnsupportedDevice:	
	db "?UNSUPPORTED DEVICE",0				;41d6	3f 55 4e 53 55 50 50 4f 52 54 45 44 20 44 45 56 49 43 45 00 	. 
ERR_FileTypeMismatch:	
	db "?FILE TYPE MISMATCH",0				;41ea	3f 46 49 4c 45 20 54 59 50 45 20 4d 49 53 4d 41 54 43 48 00 	. 
ERR_FileNotFound:
	db "?FILE NOT FOUND",0					;41fe	3f 46 49 4c 45 20 4e 4f 54 20 46 4f 55 4e 44 00 	. 
ERR_DiskBufferFull:
	db "?DISK BUFFER FULL",0				;420e	3f 44 49 53 4b 20 42 55 46 46 45 52 20 46 55 4c 4c 00 	. 
ERR_IllegalRead:
	db "?ILLEGAL READ",0					;4220	3f 49 4c 4c 45 47 41 4c 20 52 45 41 44 00 	. 
ERR_IllegalWrite:
	db "?ILLEGAL WRITE",0					;422e	3f 49 4c 4c 45 47 41 4c 20 57 52 49 54 45 00 	. 



;***************************************************************************************************
; Error handling routine
;---------------------------------------------------------------------------------------------------
; Reads the content of register A and prints the .error message before going back to BASIC.
; IN: A - Error Code (0..17)
; OUT: Exit to BASIC
; Handle error:
; * 0 - no error 					-> switch to BASIC
; * 1 - Syntax Error 				-> handled by BASIC standard routine
; * 2..16 - custom DOS error 		-> show error text and switch to BASIC
; * 17 - Break Key pressed 			-> hadled by BASIC standard routine
;***************************************************************************************************
ERROR:
; -- check if No Error (Error Code = 0)
	or a							; check if 0 - No Error											;423d	b7 	. 
	jr z,.GotoBASICReady			; yes - switch to BASIC											;423e	28 34 	( 4 

; -- check if Syntax Error (Error Code 1)
	cp 01							; check if Error Code = 1 (Syntax Error)						;4240	fe 01 	. . 
	jp z,SysRaiseSyntaxError		; yes - use BASIC routine to handle Syntax Error				;4242	ca 97 19 	. . . 

; -- check if BREAK (Error Code 17)
	cp 17							; check if Error Code = 17 (BREAK)								;4245	fe 11 	. . 
	jp z,.GotoBASICBreak			; yes - switch to BASIC handler									;4247	ca 7d 42 	. } B 

; -- Move Screen cursor to begin of next line 
	push af							; save a - Error Code											;424a	f5 	. 
	call SysNewLine					; call system routine to print CR 								;424b	cd f9 20 	. .   
	pop af							; restore a - Error Code										;424e	f1 	. 

; -- calculate address of error text for Code 
;    ErrorsTable has addresses for errors 2..16 so shift begin by 2 entries 2 bytes each 
	ld hl,ErrorsTable-4				; table with addr of error messages (minus 2 entries)			;424f	21 1e 41 	! . A 
	sla a							; a = Error Code x 2 bytes per entry							;4252	cb 27 	. ' 
	add a,l							; add to hl														;4254	85 	. 
	ld l,a																							;4255	6f 	o 
	ld a,0																							;4256	3e 00 	> . 
	adc a,h																							;4258	8c 	. 
	ld h,a							; hl - points to entry in ErrorsTable for specyfic Error		;4259	67 	g 
	ld e,(hl)						; e - low byte of oddress of Error text							;425a	5e 	^ 
	inc hl							; next byte of address											;425b	23 	# 
	ld d,(hl)						; de - address of Error text									;425c	56 	V 
	ex de,hl						; hl - address of Error text									;425d	eb 	. 

; -- turn Disk Off and print error on screen
	call PWROFF						; Turn Off Disk power 											;425e	cd 37 5e 	. 7 ^ 
	call SysMsgOut					; print error text												;4261	cd a7 28 	. . ( 

; -- set BASIC line number where Error was found
	ld hl,(SysBASICLineNo)			; hl - Current line being processed by BASIC or Command			;4264	2a a2 78 	* . x 
	ld (SysErrorLineNo),hl			; set BASIC Line where Error occoured							;4267	22 ea 78 	" . x 
	ld (SysEditLineNo),hl			; BASIC Line currently edited									;426a	22 ec 78 	" . x 

; -- check if error was found in program line or wrote on screen as direct command (-1)
	inc hl							; hl will be 0 if outside of BASIC program						;426d	23 	# 
	ld a,l																							;426e	7d 	} 
	or h							; check if hl not equal 0 (error in line)						;426f	b4 	. 
	dec hl							; hl - Basic line												;4270	2b 	+ 
	call nz,PrintMsg_IN_LINE		; yes - Print IN <line number from hl>							;4271	c4 a7 0f 	. . . 

.GotoBASICReady:
; -- transfer control to BASIC/ROM 
	ld bc,SysStartBASIC				; address of BASICReady entry point routune to execute			;4274	01 19 1a 	. . . 
	ld hl,(SysBackupStack)			; initial address of BASIC stack								;4277	2a e8 78 	* . x 
	jp SysBASICReset				; reset BASIC variables and go to BASIC Ready -----------------	;427a	c3 9a 1b 	. . . 

.GotoBASICBreak:
; -- transfer control to BASIC/ROM simulating BREAK Key Pressed
	call PWROFF						; Disk power OFF												;427d	cd 37 5e 	. 7 ^ 
	ld a,1							; BREAK Key to simulate via BASIC								;4280	3e 01 	> . 
	ei								; enable interrupts												;4282	fb 	. 
	jp SysBASICStop					; jump to BASIC STOP routine ----------------------------------	;4283	c3 a0 1d 	. . . 



;***************************************************************************************************
; Routine called when BASIC parse next char/token 
; IN: hl - address of next char/token to parse
;     [sp] - return address to calling routine
DOSCheckNextChar:
; -- test if this code was called from specific ROM routine
	exx								; save bc,de,hl to alteranate register set						;4286	d9 	. 
	ld hl,$1d5b						; expected return address										;4287	21 5b 1d 	! [ . 
	pop de							; de - return address to calling routine						;428a	d1 	. 
	or a							; clear Carry flag												;428b	b7 	. 
	sbc hl,de						; is return address is eual to expected? 						;428c	ed 52 	. R 
	push de							; push back original return address on stack					;428e	d5 	. 
	exx								; restore bc,de,hl from alternate register set					;428f	d9 	. 
	jp nz,SysCheckNextChar			; not equal - jump to ROM original routine 						;4290	c2 78 1d 	. x . 

; -- this code was called from expected BASIC ROM routine
	push hl							; save hl - address of next char to parse						;4293	e5 	. 
	call SysCheckNextChar			; call BASIC Parser Main routine first							;4294	cd 78 1d 	. x . 
	jr nz,.StartParse				; if not end of BASIC expression - try to parse					;4297	20 02 	  . 

; -- end of expression (':') or end of BASIC line ('\0') found
.exit:
	pop de							; restore stack pointer 										;4299	d1 	. 
	ret								; ---------------------- End of Proc --------------------------	;429a	c9 	. 

;***************************************************************************************************
; Parse BASIC expression
; IN: hl - address of next char/token to parse
;     a - next char/token to parse
;---------------------------------------------------------------------------------------------------
.StartParse:
	or a							; is it BASIC token char (a >= 128)?							;429b	b7 	. 
	jp p,ParseCmdText				; no - parse expression as text (command)						;429c	f2 e2 42 	. . B 
; -- command token
	cp $8e							; is it RUN command?											;429f	fe 8e 	. . 
	jr nz,.exit						; no - return to BASIC ----------------------------------------	;42a1	20 f6 	  . 


;***************************************************************************************************
; DOS Command RUN
;---------------------------------------------------------------------------------------------------
; Syntax: RUN "filaname"
; Load one file specified by filename (which has the file type code "T") from a Floppy Disk 
; and RUN it (execute). Filename may have no more than 8 characters. If user typed just RUN command
; without filename then standard BASIC 'RUN' command will be parsed and executed. 
DCmdRUN:
	inc hl							; hl - next char or token										;42a3	23 	# 
	ld a,(hl)						; a -  next char or token										;42a4	7e 	~ 
	or a							; is it '\0' - end of BASIC line								;42a5	b7 	. 
	jr z,.backToROM					; yes - just 'RUN' command - jump to ROM original routine -----	;42a6	28 10 	( . 

; -- skip trailing spaces
	cp ' '							; is it ' ' char?												;42a8	fe 20 	.   
	jr z,DCmdRUN					; yes - ignore it - parse next char								;42aa	28 f7 	( . 

; -- expected name of file enclosed in double quote chars '"'
	cp '"'							; is it double quote char '"' ?									;42ac	fe 22 	. " 
	jr nz,.backToROM				; no - no filename after 'RUN' - jump to ROM original routine 	;42ae	20 08 	  . 

; -- found '"' char - expecting filename
	pop de							; de - address of command start to parse 						;42b0	d1 	. 
	ld bc,LoadAndRunFile			; bc - routine to load file and execute BASIC RUN command		;42b1	01 c6 45 	. . E 
	dec hl							; hl - last char of filename									;42b4	2b 	+ 
	ex de,hl						; hl - start of command RUN, de - end of filename				;42b5	eb 	. 
	jr ExecDOSCmd					; execute LoadAndRunFile and return to BASIC ------------------	;42b6	18 61 	. a 

.backToROM:
	pop hl							; restore hl - parse point 										;42b8	e1 	. 
	jp SysCheckNextChar				; jump to ROM original routine --------------------------------	;42b9	c3 78 1d 	. x . 


;***************************************************************************************************
; There is a chance that 2 DOS commands will be tokenized "mixed" way: BRUN and DCOPY.
; Because standard BASCI already have commands RUN and COPY it can tokenize above DOS comands
; as 1 ASCII char and standard command token: 'B'+token of RUN and 'D'+token of COPY.
; This routine covers these two cases.
TryParseMixedSyntax:
	pop hl							; restore hl - parse point 										;42bc	e1 	. 
	push hl							; save hl back - parse point									;42bd	e5 	. 

; -- check if it's stored as "mixed" BRUN (where 'B' is ASCII char and 'RUN' is a token $8e)
	inc hl							; hl - point to next char of expression							;42be	23 	# 
	ld a,(hl)						; a - parsed char 												;42bf	7e 	~ 
	cp 'B'							; is it 'B'?													;42c0	fe 42 	. B 
	jr nz,.checkDCopy				; no - check possible DCOPY Command								;42c2	20 0b 	  . 
	inc hl							; point to next char											;42c4	23 	# 
	ld a,(hl)						; a - parsed char/token											;42c5	7e 	~ 
	cp $8e							; is it BASIC 'RUN" token?										;42c6	fe 8e 	. . 
	jr nz,.backToROM				; no - transfer control to BASIC Parser Main routine			;42c8	20 14 	  . 
	ld b,6							; b - index of DOS 'BRUN' Command								;42ca	06 06 	. . 
	push bc							; put bc on stack - DOS 'BRUN' Command							;42cc	c5 	. 
	jr ExecIdxDOSCmd				; execute DOS command determined by index in register b			;42cd	18 39 	. 9 

.checkDCopy:
; -- check if it's stored as "mixed" DCOPY (where 'D' is ASCII char and 'COPY' is a token $96)
	cp 'D'							; is it 'D'?													;42cf	fe 44 	. D 
	jr nz,.backToROM				; no - transfer control to BASIC Parser Main routine			;42d1	20 0b 	  . 
	inc hl							; point to next char											;42d3	23 	# 
	ld a,(hl)						; a - parsed char/token											;42d4	7e 	~ 
	cp $96							; is it BASIC 'COPY" token?										;42d5	fe 96 	. . 
	jr nz,.backToROM				; no - transfer control to BASIC Parser Main routine			;42d7	20 05 	  . 
	ld b,14							; b - index of DOS 'DCOPY' Command								;42d9	06 0e 	. . 
	push bc							; put bc on stack - DOS 'DCOPY' Command							;42db	c5 	. 
	jr ExecIdxDOSCmd				; execute DOS command determined by index in register b			;42dc	18 2a 	. * 
.backToROM
	pop hl							; restore hl - parse point 										;42de	e1 	. 
	jp SysCheckNextChar				; jump to ROM original routine --------------------------------	;42df	c3 78 1d 	. x . 



;***************************************************************************************************
; Parse and execute BASIC text expression as DOS command
; IN: hl - address of text expression
ParseCmdText:
	ld de,DOSCmdNames-1				; de - table with all DOS commands text (will be incremented)	;42e2	11 20 43 	.   C 
	ld b,-1							; b - Command number 											;42e5	06 ff 	. . 

.compareCmd:
	ld c,(hl)						; c - first char to check										;42e7	4e 	N 
	ex de,hl						; hl - address in Commands Table, de - point to parsed char 	;42e8	eb 	. 

.searchNext:
; -- find start of DOS command text (with bit 7 set)
	inc hl							; point to next char in Commands Table							;42e9	23 	# 
	or (hl)							; is 7th bit set?												;42ea	b6 	. 
	jp p,.searchNext				; no - keep search start of DOS Command							;42eb	f2 e9 42 	. . B 

; -- found start of command
	inc b							; b - number of command (00..0d)								;42ee	04 	. 
	ld a,(hl)						; a - 1st char of DOS Command									;42ef	7e 	~ 
	and %01111111					; clear 7th bit (convert to ascii) - end of table if was $80?	;42f0	e6 7f 	.  
	jr z,TryParseMixedSyntax		; yes - try parse "mixed" format BRUN							;42f2	28 c8 	( . 
; -- compare 1st chars 
	cp c							; is 1st char of DOS command equal to parsed char?				;42f4	b9 	. 
	jr nz,.searchNext				; no - keep search start of DOS command							;42f5	20 f2 	  . 

; -- first char match
	ex de,hl						; de - address in Commands Table, hl - point to parsed char		;42f7	eb 	. 
	push hl							; save hl - point to parsed char								;42f8	e5 	. 
.compareNext:
	inc de							; point to next char in Commands Table							;42f9	13 	. 
	ld a,(de)						; a - next char of DOS Command									;42fa	1a 	. 
	or a							; is bit 7 set? (start of next command name)					;42fb	b7 	. 
	jp m,ExecIdxDOSCmd				; yes - execute DOS command determined by index in register b	;42fc	fa 08 43 	. . C 

; -- compare next chars
	ld c,a							; c - char of Command from Commands Table						;42ff	4f 	O 
	inc hl							; point to next parsed char										;4300	23 	# 
	ld a,(hl)						; a - parsed char												;4301	7e 	~ 
	cp c							; is the same as char from Commands Table?						;4302	b9 	. 
	jr z,.compareNext				; yes - continue to compare next chars							;4303	28 f4 	( . 
; -- chars differs - try next entry from Commands Table
	pop hl							; restore hl - start of parsed text								;4305	e1 	. 
	jr .compareCmd					; compare to next DOS Command ---------------------------------	;4306	18 df 	. . 


;***************************************************************************************************
; Find entry point of DOS Command and Execute it
; IN: b - index of DOS Command to execute 
ExecIdxDOSCmd:
	ld a,b							; a - DOS Command index											;4308	78 	x 
; -- clean up stack
	pop bc							; take out value - move CPU stack pointer						;4309	c1 	. 
	pop bc							; take out value - move CPU stack pointer						;430a	c1 	. 
	pop bc							; take out value - move CPU stack pointer						;430b	c1 	. 

; -- find address of code to execute for this command
	sla a							; a - command index * 2 (every table entry has 16bit address) 	;430c	cb 27 	. ' 
	ld c,a							; c - offset in DOS Command Pointers table						;430e	4f 	O 
	ld b,0							; bc - offset in DOS Command Pointers table						;430f	06 00 	. . 
	ex de,hl						; de - piont to parsed char										;4311	eb 	. 
	ld hl,DOSCmdPointers			; hl - table with pointers for every DOS Command 				;4312	21 5e 43 	! ^ C 
	add hl,bc						; add offset for DOS Command									;4315	09 	. 
	ld c,(hl)						; c - LSB of code address 										;4316	4e 	N 
	inc hl							; point to next byte with MSB									;4317	23 	# 
	ld b,(hl)						; bc - address of code to execute for DOS Command				;4318	46 	F 


; IN: de - point to parsed char
;     bc - address of routine to execute
ExecDOSCmd:
	ld hl,SysParseNextExpr			; hl address of System routine to continue run next expression	;4319	21 1e 1d 	! . . 
	push hl							; push on stack as return after executing DOS command			;431c	e5 	. 
	ex de,hl						; hl - next parsed char											;431d	eb 	. 
	inc hl							; hl - parse point												;431e	23 	# 
	push bc							; push DOS Command routine address on stack						;431f	c5 	. 
	ret								; execute code routine ----------------------------------------	;4320	c9 	. 



; **************************************************************************************************
; DOS Commands Names for Parser
; First byte of Name has bit 7 set to 1. End of table is marked with byte $80 (0 with 7th bit set).
DOSCmdNames:
	defb 	$80|'L','OAD'			; 00 LOAD			; Load program file from Disk				;4321	cc 4f 41 44 	D 
	defb	$80|'S','AVE'			; 01 SAVE			; Save program file to Disk					;4325	d3 41 56 45 	E 
	defb	$80|'O','PEN'			; 02 OPEN			; Open file on Disk to read or write		;4329	cf 50 45 4e 	N 
	defb	$80|'C','LOSE'			; 03 CLOSE			; Close opened file							;432d	c3 4c 4f 53 45 	E 
	defb	$80|'B','SAVE'			; 04 BSAVE			; Save binary file							;4332	c2 53 41 56 45 	E 
	defb	$80|'B','LOAD'			; 05 BLOAD			; Load binary file							;4337	c2 4c 4f 41 44 	D 
	defb	$80|'B','RUN'			; 06 BRUN			; Load and Run binary program				;433c	c2 52 55 4e 	N 
	defb	$80|'D','IR'			; 05 DIR			; Print Directory (list files)				;4340	c4 49 52 	. I R 
	defb	$80|'E','RA'			; 06 ERA			; Erase (delete) file from Disk				;4343	c5 52 41 	A 
	defb	$80|'R','EN'			; 07 REN			; Rename file on Disk						;4346	d2 45 4e 	. E N 
	defb	$80|'I','NIT'			; 08 INIT			; Initialize (format) Disk					;4349	c9 4e 49 54 	T 
	defb	$80|'D','RIVE'			; 09 DRIVE			; Select active Drive						;434d	c4 52 49 56 45 	E 
	defb	$80|'I','N#'			; 0A IN#			; Read data from channel # 					;4352	c9 4e 23 	# 
	defb	$80|'P','R#'			; 0B PR#			; Print data to channel #					;4355	d0 52 23 	# 
	defb	$80|'D','COPY'			; 0C DCOPY			; Disk copy									;4358	c4 43 4f 50 59 	Y 
	defb	$80						; -----------------	; End of Table marker ---------------------	;435d	80 	. 

DOSCmdPointers:
	defw	DCmdLOAD				; 00 LOAD			; Load program file from Disk				;435e	7c 43 	C 
	defw	DCmdSAVE				; 01 SAVE			; Save program file to Disk					;4360	39 44 	D 
	defw	DCmdOPEN				; 02 OPEN			; Open file on Disk to read or write		;4362	e0 45 	E 
	defw	DCmdCLOSE				; 03 CLOSE			; Close opened file							;4364	c2 47 	. G . 
	defw	DCmdBSAVE				; 04 BSAVE			; Save binary file							;4366	1e 48 	H 
	defw	DCmdBLOAD				; 05 BLOAD			; Load binary file							;4368	a9 48 	H 
	defw	DCmdBRUN				; 06 BRUN			; Load and Run binary program				;436a	d4 48 	. H . 
	defw	DCmdDIR					; 05 DIR			; Print Directory (list files)				;436c	eb 48 	H 
	defw	DCmdERA					; 06 ERA			; Erase (delete) file from Disk				;436e	79 49 	I 
	defw	DCmdREN					; 07 REN			; Rename file on Disk						;4370	61 4a 	J 
	defw	DCmdINIT				; 08 INIT			; Initialize (format) Disk					;4372	e9 4a 	J 
	defw	DCmdDRIVE				; 09 DRIVE			; Select active Drive						;4374	59 4d 	M 
	defw	DCmdIN#					; 0A IN#			; Read data from channel # 					;4376	73 4d 	M 
	defw	DCmdPR#					; 0B PR#			; Print data to channel #					;4378	3c 4e 	N 
	defw	DCmdDCOPY				; 0C DCOPY			; Disk copy									;437a	98 4f 	O 
;	defw	DCmdSTATUS				; 0D STATUS			; Print status of active Disk				;438f	d5 52 	R 


;***************************************************************************************************
; DOS Command LOAD
; Syntax: LOAD "filaname"
; -----------------------
; Load file specified by filename (which has the file type code "T") from a Floppy Disk.
; Filename may have no more than 8 characters.
; IN: hl - parse point (just after 'LOAD' text)
DCmdLOAD:
; -- expected required name of file enclosed with double quote chars 
;    and termianted with \0 or ':' char (end of BASIC expression)
	call CSI						; parse filename and copy it to (iy+FNAM)						;437c	cd 6a 52 	. j R 
	push hl							; save hl - parse point											;437f	e5 	. 
	or a							; was any Error?												;4380	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4381	c2 3d 42 	. = B 

; -- set type of file as BASIC text ('T') and call DOS routine
	ld (iy+TYPE),'T'				; set type of file as BASIC text ('T')							;4384	fd 36 09 54 	. 6 . T 
	call LOAD						; Load a file from disk											;4388	cd 9c 43 	. . C 
	or a							; was any Error?												;438b	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;438c	c2 3d 42 	. = B 

; -- print 'READY' on screen
	ld hl,SYS_TXT_READY				; hl - address of 'READY' text in ROM							;438f	21 29 19 	! ) . 
	call SysMsgOut					; display text on screen										;4392	cd a7 28 	. . ( 
; -- push on Stack address of 1st BASIC line and run it
	ld hl,(SysBASPrgStartPtr)		; start of current BASIC Program 								;4395	2a a4 78 	* . x 
	push hl							; push hl on stack as next thing to parse and run				;4398	e5 	. 
	jp SysSetPrgReady				; Reset BASIC and set BASIC Program ready to run --------------	;4399	c3 e8 1a 	. . . 




;***************************************************************************************************
; Load the file specified in IY+FNAM to the memory.
;---------------------------------------------------------------------------------------------------
; NOTE: Aside from filename, file type, sector and track, directory entry for that file contains 
; 16-bit addresses of start and end (excluded) of memory area where file will be loaded.
; IN: interrups disabled
;     (iy+FNAM) - name of the file to load 
;     (iy+TYPE) - type of the file to load 
; OUT: a - Error code
;      File loaded in memory
;***************************************************************************************************
LOAD:
	di								; disable interrupts											;439c	f3 	. 
	call PWRON						; Disk power ON													;439d	cd 26 5e 	. & ^ 
	push bc							; save bc														;43a0	c5 	. 
	ld bc,50						; number of miliseconds to delay								;43a1	01 32 00 	. 2 . 
	call DLY						; delay 50 ms													;43a4	cd a3 5d 	. . ] 
	pop bc							; restore bc													;43a7	c1 	. 

; -- try to find file on disk
	call SEARCH						; Search for file in disk directory								;43a8	cd 16 58 	. . X 
	cp 2							; was Error 02 - FILE ALREADY EXISTS?							;43ab	fe 02 	. . 
	jp z,.verifyType				; yes - file found - continue and verify file type				;43ad	ca b5 43 	. . C 

; -- could be other Error
	or a							; is any Error?													;43b0	b7 	. 
	ret nz							; yes - ------------- End of Proc (with Error) ----------------	;43b1	c0 	. 

; -- no errors means file not found
	ld a,13							; a - Error 13 - FILE NOT FOUND									;43b2	3e 0d 	> . 
	ret								; ------------------- End of Proc (with Error) ----------------	;43b4	c9 	. 

.verifyType:
; -- verify file types 
	ld a,(iy+TYPE)					; a - requested file type										;43b5	fd 7e 09 	. ~ . 
	cp (iy+TYPE+1)					; is the same as type of file just found?						;43b8	fd be 0a 	. . . 
	ld a,12							; a - Error 12 - FILE TYPE MISMATCH								;43bb	3e 0c 	> . 
	ret nz							; no - ------------------ End of Proc (with Error) ------------	;43bd	c0 	. 

; --------------------------------------------------------------------------------------------------
; When SEARCH returns with Error 02 (FILE ALREADY EXISTS) it means we have found Directory Entry
; with that file. In this case registers are set as:
; de - address of file track number (next byte after filename in loaded Directory Entry)


;***************************************************************************************************
; Load program bytes from disk into memory.
; File must be type 'T' (BASIC) or 'B' (binary) and directory entry of file must be loaded into buffer.
; Directory entry contains: Track Number, Sector Number, Program Start address and Program End Address
; IN: de - address in directory entry just after filename (pointing to Track Number)
LoadProgramData:
; -- set track number of Sector to read
	ld a,(de)						; a - Track Number of file										;43be	1a 	. 
	inc de							; de - address of Sector Number in Directory Entry 				;43bf	13 	. 
	ld (iy+TRCK),a					; set as requested Track Number									;43c0	fd 77 12 	. w . 

; -- set Sector Number of Sector to read
	ld a,(de)						; a - Sector Number of file										;43c3	1a 	. 
	inc de							; de - address of file Start/Load address						;43c4	13 	. 
	ld (iy+SCTR),a					; set as requested Sector Number								;43c5	fd 77 11 	. w . 

; -- set boundary of memory where file must be loaded
	ex de,hl						; hl - address of file Start/Load address						;43c8	eb 	. 
	ld e,(hl)						; e - LSB of destination address								;43c9	5e 	^ 
	inc hl							; point to MSB of dectination address							;43ca	23 	# 
	ld d,(hl)						; de - address of memory where load file						;43cb	56 	V 
	inc hl							; point to LSB of end of memory area							;43cc	23 	# 

; -- set destination address as BASIC program Start and DOS Buffer
	ld (SysBASPrgStartPtr),de		; store destination program start as BASIC Program Start 		;43cd	ed 53 a4 78 	. S . x 
	ld (iy+UBFR),e					; store destination program start as buffer address				;43d1	fd 73 0e 	. s . 
	ld (iy+UBFR+1),d																				;43d4	fd 72 0f 	. r . 

; -- set end of destination address as BASIC program End
	ld e,(hl)						; e - LSB of memory address where loaded file ends 				;43d7	5e 	^ 
	inc hl							; point to MSB of memory address								;43d8	23 	# 
	ld d,(hl)						; de - memory address where loaded file ends (excluded)			;43d9	56 	V 
	ld (SysBASPrgEndPtr),de			; set address as BASIC Program End								;43da	ed 53 f9 78 	. S . x 

;***************************************************************************************************
; File will be loaded chunk by chunk. Every chunk will be 126 bytes from Sector Data.
; Two last bytes contains Track and Sector Number of next chunk - next sector to read.

; -- load data chunk 

.loadFileChunk:
	call READ						; Read a sector from disk										;43de	cd 22 5a 	. " Z 
	or a							; was it any Error?												;43e1	b7 	. 
	jp nz,.exitError				; yes - cleanup BASIC addresses and exit with Error				;43e2	c2 2c 44 	. , D 

; -- no error 
	ld l,(iy+DBFR)					; 																;43e5	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)				; hl - address of buffer with Sector data						;43e8	fd 66 32 	. f 2 

; -- setup track and sector number to read next
	push hl							; save hl - address of Sector data								;43eb	e5 	. 
	ld de,126						; only 126 bytes from Sector are File Data chunk				;43ec	11 7e 00 	. ~ . 
	add hl,de						; hl - points to Track Number of Sector with next data chunk	;43ef	19 	. 
	ld a,(hl)						; a - Track Number of Sector with next data chunk				;43f0	7e 	~ 
	inc hl							; hl - points to Number of Sector with next data chunk			;43f1	23 	# 
	ld (iy+TRCK),a					; set Track Number to read next									;43f2	fd 77 12 	. w . 
	ld a,(hl)						; a - Number of Sector with next data chunk						;43f5	7e 	~ 
	ld (iy+SCTR),a					; set Sector Number to read next								;43f6	fd 77 11 	. w . 
	pop hl							; restore hl - address with Sector data							;43f9	e1 	. 

; -- copy program chunk from Sector Buffer to destination memory
	ld e,(iy+UBFR)																					;43fa	fd 5e 0e 	. ^ . 
	ld d,(iy+UBFR+1)				; de - destination address to copy program chunk				;43fd	fd 56 0f 	. V . 
	ld bc,126						; 126 bytes to copy	(full sector w/o linking to next data)		;4400	01 7e 00 	. ~ . 

; -- if next track and sector equals 0 than this is last sector
; -- size of data in last sector can be smaller than 126 bytes 
	ld a,(iy+TRCK)					; a - next Track Number											;4403	fd 7e 12 	. ~ . 
	or (iy+SCTR)					; is track and sector numbers = 0?								;4406	fd b6 11 	. . . 
	jr z,.loadLastChunk				; red next file chunk from next sector ------------------------	;4409	28 10 	( . 

; -- not last sector - copy data
	ldir							; copy 126 bytes to memory										;440b	ed b0 	. . 
; -- update destination address for next program chunk
	ld (iy+UBFR),e					; store LSB of destination address								;440d	fd 73 0e 	. s . 
	ld (iy+UBFR+1),d				; store MSB of destination address								;4410	fd 72 0f 	. r . 

; -- check if it was last sector (Z=1) 
	ld a,(iy+TRCK)					; a - next Track number											;4413	fd 7e 12 	. ~ . 
	or (iy+SCTR)					; is track and sector numbers both are 0?						;4416	fd b6 11 	. . . 
	jr .loadFileChunk				; red next file chunk from next sector ------------------------	;4419	18 c3 	. . 


.loadLastChunk:
; -- calculate how many bytes left in last sector
	push hl							; save hl - address of loaded sector data						;441b	e5 	. 
	ld hl,(SysBASPrgEndPtr)			; hl - address of program end 									;441c	2a f9 78 	* . x 
	or a							; clear Carry flag												;441f	b7 	. 
	sbc hl,de						; subtract address of program chunk start, hl - data size 		;4420	ed 52 	. R 
	ld c,l							; copy hl to bc													;4422	4d 	M 
	ld b,h							; bc - number of chunk bytes to copy							;4423	44 	D 
	pop hl							; restore hl - address of loaded sector data					;4424	e1 	. 
; -- copy bc bytes from memory pointed by hl to memory pointed by de
	ldir							; copy chunk of file											;4425	ed b0 	. . 
; -- file loaded - turn off Drive and return with No Error
	call PWROFF						; Disk power OFF												;4427	cd 37 5e 	. 7 ^ 
	xor a							; a - Error 0 - NO ERROR										;442a	af 	. 
	ret								; -------------------- End of Proc ----------------------------	;442b	c9 	. 

; -- Clear BASIC Program addresses and Exit with error in a register
.exitError:
	ld hl,(SysBASPrgStartPtr)		; hl - start of BASIC Program									;442c	2a a4 78 	* . x 
; -- put 0000 as End of BASIC mark
	ld (hl),0						; store LSB of 0000												;442f	36 00 	6 . 
	inc hl							; point to next byte											;4431	23 	# 
	ld (hl),0						; store MSB of 0000												;4432	36 00 	6 . 
	inc hl							; hl - next address after End of BASIC							;4434	23 	# 
	ld (SysBASPrgEndPtr),hl			; store as End of current BASIC Program address					;4435	22 f9 78 	" . x 
	ret								; --------------- End of Proc (with Error) --------------------	;4438	c9 	. 





;***************************************************************************************************
; DOS Command SAVE
; Syntax: SAVE "filaname"
; -----------------------
; Save BASIC program from memory to one file specified by filename (which will have file type code "T")
; on Disk. Filename may have no more than 8 characters.
; IN: hl - parse point (just after 'SAVE' text)
DCmdSAVE:
; -- expected required name of file enclosed with double quote chars and terminated with \0 or ':'
	call CSI						; parse filename and copy it to (iy+FNAM)						;4439	cd 6a 52 	. j R 
	push hl							; save hl - parse point											;443c	e5 	. 
	or a							; was any Error?												;443d	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;443e	c2 3d 42 	. = B 

; -- turn on Disk Drive and wait 2 ms
	call PWRON						; Disk power ON													;4441	cd 26 5e 	. & ^ 
	push bc							; save bc 														;4444	c5 	. 
	ld bc,2							; bc - 2 miliseconds to delay									;4445	01 02 00 	. . . 
	call DLY						; delay 2 ms 													;4448	cd a3 5d 	. . ] 
	pop bc							; restore bc													;444b	c1 	. 

; -- check if Disk is not Write-Protected
	in a,(FLWRPROT)					; a - read Write Protected flag from FDC						;444c	db 13 	. . 
	or a							; is bit 7 set? (write protected)								;444e	b7 	. 
	ld a,04							; a - Error 04 - DISK WRITE PROTECTED							;444f	3e 04 	> . 
	jp m,ERROR						; yes - go to Error handling routine --------------------------	;4451	fa 3d 42 	. = B 

; -- set type of file as BASIC text ('T') and continue as DOS routine
	ld (iy+TYPE),'T'				; set type of file as BASIC text ('T')							;4454	fd 36 09 54 	. 6 . T 
	pop hl							; restore hl - parse point										;4458	e1 	. 



;***************************************************************************************************
; Save program or memory to disk.
;---------------------------------------------------------------------------------------------------
; Program or menory block is sepcified by start address in (SYS_BASIC_START_PTR) 
; end end address in (SYS_BASIC_END_PTR). 
; It will be saved fo file specified by name in (iy+FNAM) and type in (iy+TYPE).
; IN: (iy+FNAM) - filename to save
;     (iy+TYPE) - type of file 
;     (SYS_BASIC_START_PTR) - memory address where program starts
;     (SYS_BASIC_END_PTR) - memory address where program ends (excluded)
; OUT: a - Error code
;***************************************************************************************************
SAVE:
; -- save start and end of Program for future restore
	ld de,(SysBASPrgEndPtr)			; end of current BASIC Program 									;4459	ed 5b f9 78 	. [ . x 
	push de							; save de - end of Program										;445d	d5 	. 
	ld de,(SysBASPrgStartPtr)		; start of current BASIC Program 								;445e	ed 5b a4 78 	. [ . x 
	push de							; save de - start of Program									;4462	d5 	. 
	push hl							; save hl - 													;4463	e5 	. 

DoSaveFile:
	di								; disable interrupts											;4464	f3 	. 
; -- delay 50 ms
	push bc							; save bc 														;4465	c5 	. 
	ld bc,50						; bc - number of miliseconds to delay							;4466	01 32 00 	. 2 . 
	call DLY						; delay 50 ms													;4469	cd a3 5d 	. . ] 
	pop bc							; restore bc													;446c	c1 	. 

; -- setup address of Program as data source
	ld de,(SysBASPrgStartPtr)		; de - start of current BASIC Program 							;446d	ed 5b a4 78 	. [ . x 
	ld (iy+UBFR),e					; store LSB of address											;4471	fd 73 0e 	. s . 
	ld (iy+UBFR+1),d				; set Program address as Copy Buffer (source)					;4474	fd 72 0f 	. r . 

; -- read Disk Allocation Map
	ld (iy+TRCK),0					; Track 0 contains Sector with Disk Map							;4477	fd 36 12 00 	. 6 . . 
	ld (iy+SCTR),15					; Sector 15 (on track 0) contains Disk Map						;447b	fd 36 11 0f 	. 6 . . 
	call READ						; Read Disk Map into Sector Buffer from disk					;447f	cd 22 5a 	. " Z 
	or a							; was any Error?												;4482	b7 	. 
	jp nz,SaveExitError				; yes -  exit with Error --------------------------------------	;4483	c2 7f 48 	.  H 

; -- no error - copy Disk Map from Sector Buffer to Map Buffer
	ld e,(iy+MAPADR)																				;4486	fd 5e 34 	. ^ 4 
	ld d,(iy+MAPADR+1)				; de - (dst) buffer for Disk Map								;4489	fd 56 35 	. V 5 
	ld l,(iy+DBFR)																					;448c	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)				; hl - (src) buffer with sector data							;448f	fd 66 32 	. f 2 
	ld bc,80						; bc - number of bytes to copy									;4492	01 50 00 	. P . 
	ldir							; copy Disk Map 												;4495	ed b0 	. . 
; -- create Directory Entry for file
	call CREATE						; Create an entry in directory									;4497	cd 7e 57 	. ~ W 
	or a							; was any Error?												;449a	b7 	. 
	jp nz,SaveExitError				; yes -  exit with Error --------------------------------------	;449b	c2 7f 48 	.  H 

; -- Directory Entry was created for this file
; NTRK and NSCT contains values for sector alloacated for chunk of file data
; 

writeNextChunk:
; -- check next Track and Sector - if 0 then last sector has been written
	ld a,(iy+NTRK)					; a - track numer for first free sector							;449e	fd 7e 16 	. ~ . 
	or (iy+NSCT)					; track and sector numbers are 0? (no free sectors)				;44a1	fd b6 15 	. . . 
	jp z,.finalizeSave				; yes - finalize save (update dir entry, disk map, etc)			;44a4	ca 67 45 	. g E 

; -- save track and sector numbers allocated for 1st chunk of file
	ld d,(iy+NTRK)					; d - Track Number for chunk of file 							;44a7	fd 56 16 	. V . 
	ld e,(iy+NSCT)					; e - Sector Number for chunk of file 							;44aa	fd 5e 15 	. ^ . 

; -- check if there is free space on Disk for next sector
	call MAP						; search for empty sector in Disk Map							;44ad	cd c2 57 	. . W 
	cp 7							; was Error 07 - DISK FULL?										;44b0	fe 07 	. . 
	jr nz,.checkOtherError			; no - check if other error										;44b2	20 19 	  . 

; -- disk full 
	call SEARCH						; Search for file in directory									;44b4	cd 16 58 	. . X 
	cp 2							; is Error 02 - FILE ALREADY EXISTS?							;44b7	fe 02 	. . 
	ld a,6							; a - Error 6 - DISK I/O ERROR									;44b9	3e 06 	> . 
	jp nz,SaveExitError				; no - exit with Error 06 -------------------------------------	;44bb	c2 7f 48 	.  H 

; -- disk full but file exists on Disk - mark it as deleted
	ex de,hl						; hl - address in Directory Entry (after filename)				;44be	eb 	. 
	ld de,-10						; de - 10 bytes to begin of Dir Entry (filetype byte)			;44bf	11 f6 ff 	. . . 
	add hl,de						; hl - address of FileType byte in Dir Entry					;44c2	19 	. 
	ld (hl),1						; set FileType as deleted										;44c3	36 01 	6 . 
	call WRITE						; Write a sector with Directory to disk							;44c5	cd 9c 58 	. . X 
	ld a,7							; a - Error 07 - DISK FULL										;44c8	3e 07 	> . 
	jp SaveExitError				; exit with Error 07 ------------------------------------------	;44ca	c3 7f 48 	.  H 

.checkOtherError:
	or a							; was any Error (after Find Empty Sector)?						;44cd	b7 	. 
	jp nz,SaveExitError				; yes - exit with Error ---------------------------------------	;44ce	c2 7f 48 	.  H 

; -- setup destination sector to write file chunk
	ld (iy+TRCK),d					; set Track Number												;44d1	fd 72 12 	. r . 
	ld (iy+SCTR),e					; set Sector Number												;44d4	fd 73 11 	. s . 

; -- prepare sector buffer 
	ld l,(iy+DBFR)					; 																;44d7	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)				; hl - address of Sector buffer									;44da	fd 66 32 	. f 2 
	push hl							; save hl - address of Sector Buffer							;44dd	e5 	. 
; -- fill with 0 bytes 
	ld e,l							; copy hl to de													;44de	5d 	] 
	ld d,h							; de - address of buffer 										;44df	54 	T 
	inc de							; start from 2nd byte											;44e0	13 	. 
	ld (hl),0						; store 0 in 1st byte											;44e1	36 00 	6 . 
	ld bc,128						; 128 bytes to clear 											;44e3	01 80 00 	. . . 
	ldir							; fill buffer with 0 values										;44e6	ed b0 	. . 

; -- get address of data chunk 
	ld l,(iy+UBFR)					; hl - address of data chunk to write on Disk					;44e8	fd 6e 0e 	. n . 
	ld h,(iy+UBFR+1)				; 																;44eb	fd 66 0f 	. f . 
	push hl							; save hl - address of data chunk								;44ee	e5 	. 
; -- determine chunk length
	ld de,(SysBASPrgEndPtr)			; de - address of Program end 									;44ef	ed 5b f9 78 	. [ . x 
	or a							; clear Carry flag												;44f3	b7 	. 
	sbc hl,de						; hl - negative offset from end of data to write				;44f4	ed 52 	. R 
	jp nc,.writeLastSector			; if it's positive or 0? (start >= end)							;44f6	d2 25 45 	. % E 

; -- maximum 126 bytes per sector
	ld de,126						; 126 bytes can be write to one sector 							;44f9	11 7e 00 	. ~ . 
	add hl,de						; add 126 to negative offset - negative offset for next chunk	;44fc	19 	. 
	jp c,.partialSector				; if positive then less than 126 bytes to write					;44fd	da 61 45 	. a E 

; -- full sector with 126 bytes of data
; -- store start of next chunk 
	ld de,(SysBASPrgEndPtr)			; end of data to write											;4500	ed 5b f9 78 	. [ . x 
	add hl,de						; add negative offset - address of next chunk of data			;4504	19 	. 
	ld (iy+UBFR),l					; store address of next chunk of data							;4505	fd 75 0e 	. u . 
	ld (iy+UBFR+1),h																				;4508	fd 74 0f 	. t . 

; -- copy 126 bytes of program to Sector Buffer 
	pop hl							; hl - address of data block to write							;450b	e1 	. 
	pop de							; de - address of Sector Buffer									;450c	d1 	. 
	ld bc,126						; bc - 126 bytes to copy										;450d	01 7e 00 	. ~ . 
	ldir							; copy program data to sector buffer							;4510	ed b0 	. . 
; -- store link - next Track and Sector Number into last 2 bytes of sector
	ld a,(iy+NTRK)					; a - Track Number of sector for next chunk of file 			;4512	fd 7e 16 	. ~ . 
	ld (de),a						; store Track number as 127th byte of sector					;4515	12 	. 
	inc de							; de - points to 128th byte of sector							;4516	13 	. 
	ld a,(iy+NSCT)					; a - Sector NUmber for next chunk of file						;4517	fd 7e 15 	. ~ . 
	ld (de),a						; store Sector NUmber as 128th byte of sector					;451a	12 	. 

.flushSector:
	call WRITE						; Write a sector to disk										;451b	cd 9c 58 	. . X 
	or a							; was any Error?												;451e	b7 	. 
	jp nz,SaveExitError				; yes - exit with Error ---------------------------------------	;451f	c2 7f 48 	.  H 
	jp writeNextChunk				; no - write next chunk of data -------------------------------	;4522	c3 9e 44 	. . D 

.writeLastSector:
	push hl							; save hl - number of bytes to write 							;4525	e5 	. 
; -- get Disk Map address 
	ld l,(iy+MAPADR)																				;4526	fd 6e 34 	. n 4 
	ld h,(iy+MAPADR+1)				; hl - address of Disk Map 										;4529	fd 66 35 	. f 5 
; -- calculate byte offset 
	ld a,(iy+NTRK)					; a - Track Number of sector for next chunk of file				;452c	fd 7e 16 	. ~ . 
	dec a							; a = a -1 (Disk Map covers sectors from track 1)				;452f	3d 	= 
	sla a							; track * 2 (2 bytes in Map covers 1 track)						;4530	cb 27 	. ' 
	ld e,a							; e - offset in Disk Map for Track								;4532	5f 	_ 
	ld d,0							; de - offset in Disk Map for Track								;4533	16 00 	. . 
	ld a,(iy+NSCT)					; a - Sector number for next chunk of file						;4535	fd 7e 15 	. ~ . 
	cp 8							; set Carry flag if Sector < 8 									;4538	fe 08 	. . 
	ccf								; invert Carry - will be 1 if Sector >= 8 						;453a	3f 	? 
	adc hl,de						; hl - address in Disk Map of bitmask with this sector			;453b	ed 5a 	. Z 
; -- calculate bit number 
	and %0111						; a - bit number for this sector								;453d	e6 07 	. . 
	inc a							; preincrement for number of rotates 1..8						;453f	3c 	< 
	ld b,a							; b - how many times to rotate bitmask							;4540	47 	G 
; -- reset bit for this sector (not used)
	ld c,(hl)						; c - bitmask with this sector									;4541	4e 	N 
	rlc c							; pre-rotate left (set Carry from 7th bit)						;4542	cb 01 	. . 
.loop1:
	rrc c							; rotate right bitmask											;4544	cb 09 	. . 
	djnz .loop1						; keep rotate until bit is at position 0						;4546	10 fc 	. . 
	res 0,c							; clear bit for this sector										;4548	cb 81 	. . 
	ld b,a							; b - number of rotates to do									;454a	47 	G 
	rrc c							; pre-rotate right (set Carry from 0th bit)						;454b	cb 09 	. . 
.loop2:
	rlc c							; rotate left bitmask											;454d	cb 01 	. . 
	djnz .loop2						; keep rotate until bit returns to its original position		;454f	10 fc 	. . 
	ld (hl),c						; store updated byte to Disk Map								;4551	71 	q 
; -- copy last chunk of data into sector buffer
	pop bc							; bc - number of bytes to copy									;4552	c1 	. 
	pop hl							; hl - address of last chunk of data							;4553	e1 	. 
	pop de							; de - sector buffer address									;4554	d1 	. 
	ldir							; copy last chunk of data to Sector buffer						;4555	ed b0 	. . 
; -- set it was last chunk of file
	ld (iy+NTRK),0					; set next track to 0 (no next sector)							;4557	fd 36 16 00 	. 6 . . 
	ld (iy+NSCT),0					; set next sectro to 0 (no next sector)							;455b	fd 36 15 00 	. 6 . . 
	jr .flushSector					; write sector to Disk and continue ---------------------------	;455f	18 ba 	. . 


.partialSector:
	ex de,hl						; de - bytes above end of data, hl - chunk length (126)			;4561	eb 	. 
	or a							; clear Carry Flag												;4562	b7 	. 
	sbc hl,de						; hl - length of partial chunk (less than 126)					;4563	ed 52 	. R 
	jr .writeLastSector				; write as last sector (126 bytes or less)						;4565	18 be 	. . 

; -- all data stored on Disk
.finalizeSave:
	call SEARCH						; Search for file in directory									;4567	cd 16 58 	. . X 
	cp 2							; was Error 2 - FILE ALREADY EXISTS								;456a	fe 02 	. . 
	jp nz,SaveExitError				; no - exit with Error ----------------------------------------	;456c	c2 7f 48 	.  H 

; -- file found - update Directory Entry
	inc de							; skip track number	byte 										;456f	13 	. 
	inc de							; skip sector number byte										;4570	13 	. 
; -- update program start address 
	ld hl,(SysBASPrgStartPtr)		; hk - start of current BASIC Program							;4571	2a a4 78 	* . x 
	ex de,hl						; de - program start, hl - address in Directory Entry 			;4574	eb 	. 
	ld (hl),e						; store LSB of program start									;4575	73 	s 
	inc hl							; point to MSB													;4576	23 	# 
	ld (hl),d						; store MSB of program start									;4577	72 	r 
	inc hl							; point to program end in Directory Entry						;4578	23 	# 
; -- update program end address
	ex de,hl						; exchange de and hl											;4579	eb 	. 
	ld hl,(SysBASPrgEndPtr)			; hl - end of current BASIC Program 							;457a	2a f9 78 	* . x 
	ex de,hl						; de - program end, hl - address in Directory Entry 			;457d	eb 	. 
	ld (hl),e						; store LSB of program end										;457e	73 	s 
	inc hl							; point to MSB													;457f	23 	# 
	ld (hl),d						; store MSB of program end										;4580	72 	r 
; -- write directory entry to Disk
	call WRITE						; Write a sector with Directory to Disk							;4581	cd 9c 58 	. . X 
	or a							; was any Error?												;4584	b7 	. 
	jp nz,SaveExitError				; yes - exit with Error ---------------------------------------	;4585	c2 7f 48 	.  H 

; -- update Disk Map sector

; -- clear data buffer (fill with 0 bytes)
	ld l,(iy+DBFR)					; hl - address of data buffer									;4588	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;458b	fd 66 32 	. f 2 
	push hl							; save hl - address of data buffer								;458e	e5 	. 
	ld e,l							; copy hl to de (destination)									;458f	5d 	] 
	ld d,h																							;4590	54 	T 
	inc de							; de - points to 2nd byte of buffer								;4591	13 	. 
	ld (hl),0						; store 0 in 1st byte of buffer									;4592	36 00 	6 . 
	ld bc,128						; bc - 128 bytes to fill										;4594	01 80 00 	. . . 
	ldir							; fill data buffer with 0										;4597	ed b0 	. . 
; -- copy disk Map into data buffer
	pop hl							; restore hl - address of data buffer							;4599	e1 	. 
	ld e,(iy+MAPADR)				; de - address of Disk Map data									;459a	fd 5e 34 	. ^ 4 
	ld d,(iy+MAPADR+1)																				;459d	fd 56 35 	. V 5 
	ex de,hl						; de - data buffer (dst), hl - Disk Map data (src)				;45a0	eb 	. 
	ld bc,80						; bc - 80 bytes to copy											;45a1	01 50 00 	. P . 
	ldir							; copy Disk Map into data buffer								;45a4	ed b0 	. . 
; -- write Disk Map into Disk
	ld (iy+TRCK),0					; set Track Number 0											;45a6	fd 36 12 00 	. 6 . . 
	ld (iy+SCTR),15					; set Sector Number 15											;45aa	fd 36 11 0f 	. 6 . . 
	call WRITE						; Write a sector to disk										;45ae	cd 9c 58 	. . X 
; -- turn off disk drive
	push af							; save a - error code after Write Sector						;45b1	f5 	. 
	call PWROFF						; Disk power OFF												;45b2	cd 37 5e 	. 7 ^ 
	pop af							; restore a - error code after Write Sector						;45b5	f1 	. 

; -- restore BASIC variables
	pop hl							; restore hl - 													;45b6	e1 	. 
	pop de							; restore de - BASIC Program Start								;45b7	d1 	. 
	ld (SysBASPrgStartPtr),de		; store into start of current BASIC Program variable			;45b8	ed 53 a4 78 	. S . x 
	pop de							; restore de - BASIC Program End								;45bc	d1 	. 
	ld (SysBASPrgEndPtr),de			; store into end of current BASIC Program variable				;45bd	ed 53 f9 78 	. S . x 
; -- exit
	or a							; was any Error after Write Disk Map to Disk?					;45c1	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine							;45c2	c2 3d 42 	. = B 
	ret								; ----------------- End of Proc -------------------------------	;45c5	c9 	. 


LoadAndRunFile:
	call CSI						; Parse filename typed by user									;45c6	cd 6a 52 	. j R 
	push hl							; save hl - next char after filename (parser pointer)			;45c9	e5 	. 
	or a							; was any error?												;45ca	b7 	. 
	jp nz,ERROR						; yes - goto Error handling routine	---------------------------	;45cb	c2 3d 42 	. = B 
; -- valid filename detected
	ld (iy+TYPE),'T'				; set File Type 'T' - BASIC text program						;45ce	fd 36 09 54 	. 6 . T 
	call LOAD						; Load a file from disk											;45d2	cd 9c 43 	. . C 
	or a							; was any Error?												;45d5	b7 	. 
	jp nz,ERROR						; yes - goto Error handling routine	---------------------------	;45d6	c2 3d 42 	. = B 
	ld de,(SysBASPrgStartPtr)		; de - start of current BASIC Program 							;45d9	ed 5b a4 78 	. [ . x 
	jp SysExecRUN					; Execute BASIC RUN command - start from address in de --------	;45dd	c3 e9 36 	. . 6 
	


;***************************************************************************************************
; DOS Command OPEN
; Syntax: OPEN "filaname",mode
;         mode - 0 read, 1 - write
; ----------------------------
; Open file specified by "filename" (which has the file type code "D") for Read or Write.
; Argument mode must be 0 (for read) or 1 (for write). After open file is ready to read from 
; via DOS command 'IN#' or to write to via DOS command 'PR#'
; NOTE: This command must always be used from inside BASIC program. 
; IN: hl - parse point 
DCmdOPEN:	
; -- throw ILLEGAL DIRECT Error if current BASIC line <> FFFF
	call SysCheckIllegalDirect		; verify command used from BASIC program 						;45e0	cd 28 28 	. ( ( 

; -- parse first argument - filename
	call ParseFilename				; Verify syntax and copy filename to DOS Filename Buffer		;45e3	cd 7b 52 	. { R 
	push hl							; save hl - points to next char after filename					;45e6	e5 	. 
	or a							; was any Error?												;45e7	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine							;45e8	c2 3d 42 	. = B 
	pop af							; take value from CPU stack - adjust CPU Stack Pointer			;45eb	f1 	. 

; -- parse next char - must be ','
	rst 8							; verify this char is ',' (comma) and point hl to next			;45ec	cf 	. 
	defb ','						; expected char													;45ed	2c 	, 

; -- parse next argument - accrss mode 
	call SysEvalByteExpr			; a - parsed integer value										;45ee	cd 1c 2b 	. . + 
	or a							; is it 0? (open file to read)									;45f1	b7 	. 
	jr z,.continue					; yes - set Access mode flag and continue						;45f2	28 05 	( . 
	cp 2							; is it 2 or greater? (invalid mode)							;45f4	fe 02 	. . 
	jp nc,SysErrRaiseFuncCode		; yes - Raise BASIC FUNCTION CODE Error							;45f6	d2 4a 1e 	. J . 

; -- open to read
.continue:
	ld (iy+RQST),a					; store access type (read or write) 							;45f9	fd 77 0c 	. w . 
	push hl							; save hl -  points to next char after mode 					;45fc	e5 	. 
; -- check if file is already opened
	call FindFCBForOpen				; Find FCB Block to use or get one if file already opened		;45fd	cd 5e 47 	. ^ G 
	cp 05							; was Error 05   FILE NOT OPEN? (means OK)						;4600	fe 05 	. . 
; -- File is already opened or both FCB are used
	jp nz,ERROR						; no - go to Error handling routine	---------------------------	;4602	c2 3d 42 	. = B 

; -- set FCB is used
	ld (hl),1						; set FCB flag - used but file not active						;4605	36 01 	6 . 
	inc hl							; hl - address of Access type field								;4607	23 	# 
; -- set Access type (read/write)
	ld a,(iy+RQST)					; a - requested access type (read.write)						;4608	fd 7e 0c 	. ~ . 
	ld (hl),a						; set Access type in FCB										;460b	77 	w 
	inc hl							; hl - address of Filename field 								;460c	23 	# 
; -- set Filename (FNAM)
	push iy							; iy - DOS base address											;460d	fd e5 	. . 
	pop de							; copy to de													;460f	d1 	. 
	inc de							; de - address of FNAM in DOS Structure							;4610	13 	. 
	ex de,hl						; de - FNAM field in FCB, hl - FNAM field in DOS structure 		;4611	eb 	. 
	ld bc,8							; bc - 8 chars of filename 										;4612	01 08 00 	. . . 
	ldir							; copy filename to FCB											;4615	ed b0 	. . 
; -- 	
	push de							; save de - address of TRK# field in FCB						;4617	d5 	. 
	di								; disable interrupts											;4618	f3 	. 

; -- turn Disk power ON 
	call PWRON						; Disk power ON													;4619	cd 26 5e 	. & ^ 
	push bc							; save bc														;461c	c5 	. 
	ld bc,50						; bc - number of miliseconds to delay							;461d	01 32 00 	. 2 . 
	call DLY						; delay 50 ms													;4620	cd a3 5d 	. . ] 
	pop bc							; restore bc													;4623	c1 	. 

; -- check if file exists
	call SEARCH						; Search for file in directory									;4624	cd 16 58 	. . X 
	cp 02							; file found? (Error 02 - FILE ALREADY EXISTS?) 				;4627	fe 02 	. . 
	jp nz,.fileNotExists			; no - create if mode=Write, error if mode=read					;4629	c2 51 46 	. Q F 

; -- file exists already - must be 'D' type (data)
	ld a,(iy+TYPE+1)				; a - file type of found file									;462c	fd 7e 0a 	. ~ . 
	cp 'D'							; is it type 'D' (data)?										;462f	fe 44 	. D 
	ld a,12							; a - Error 12   FILE TYPE MISMATCH								;4631	3e 0c 	> . 
	jp nz,ERROR						; no - go to Error handling routine								;4633	c2 3d 42 	. = B 

; -- file exists and is type 'D' - fill 1st sector data in FCB
	pop hl							; pop hl - address of TRK# field in FCB							;4636	e1 	. 
; -- set Track from Directory Entry of found file
	ld a,(de)						; a - Track Number from disk Directory Entry 					;4637	1a 	. 
	ld (hl),a						; set as Track Number in FCB									;4638	77 	w 
	ld (iy+TRCK),a					; set as Track Number in DOS Structure							;4639	fd 77 12 	. w . 
	inc de							; de - address of Sector Number in Directory Entry				;463c	13 	. 
	inc hl							; hl - address of Sector Number in FCB							;463d	23 	# 
; -- set Sector from Directory Entry of found file
	ld a,(de)						; a - Sector Number from disk Directory Entry 					;463e	1a 	. 
	ld (hl),a						; set as Sector Number in FCB									;463f	77 	w 
	ld (iy+SCTR),a					; set as Sector Number in DOS Structure							;4640	fd 77 11 	. w . 
; -- set Byte-in-Sector Index (PTR)
	xor a							; a - index of current byte in Sector = 0						;4643	af 	. 
	inc hl							; hl - address of PTR field in FCB								;4644	23 	# 
	ld (hl),a						; set Index (PTR) to 0											;4645	77 	w 

; -- if mode = read we are done, if mode = write we have to read whole file and find end of data
	ld a,(iy+RQST)					; a - requested access type (mode) (read/write)					;4646	fd 7e 0c 	. ~ . 
	or a							; is it 0 (read)?												;4649	b7 	. 
	jr nz,.seekEndOfFile			; no - seek End of file and setup point of write				;464a	20 53 	  S 

; -- file is ready to read from - turn driive power off and exit
	call PWROFF						; Disk power OFF												;464c	cd 37 5e 	. 7 ^ 
	pop hl							; restore hl - address of next char in BASIC					;464f	e1 	. 
	ret								; -------------------- End of Proc ----------------------------	;4650	c9 	. 


.fileNotExists:
; -- file not exists - error if mode=read	
	ld c,a							; save a - previous error code (FILE NOT EXISTS)				;4651	4f 	O 
	ld a,(iy+RQST)					; requested access type (read/write)							;4652	fd 7e 0c 	. ~ . 
	or a							; is it 0 (read)?												;4655	b7 	. 
	ld a,c							; a - restore previous error code								;4656	79 	y 
	jp z,.exitError					; yes - release FCB and exit with Error 						;4657	ca 8e 46 	. . F 

; -- mode=write - need to create file - check if Disk is not Write-Protected
	in a,(FLWRPROT)					; a - read Write Protected flag from FDC						;465a	db 13 	. . 
	or a							; is bit 7 set? (write protected)								;465c	b7 	. 
	ld c,04							; c - Error 04 - DISK WRITE PROTECTED							;465d	0e 04 	. . 
	jp m,.exitError					; yes - release FCB and exit with Error 						;465f	fa 8e 46 	. . F 

; -- create file type 'D'	
	call RDMAP						; Read the allocation map of the disk							;4662	cd fd 46 	. . F 
	ld (iy+TYPE),'D'				; set file type 'D' (data)										;4665	fd 36 09 44 	. 6 . D 
	call CREATE						; Create an entry in directory									;4669	cd 7e 57 	. ~ W 
	or a							; was any error?												;466c	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;466d	c2 3d 42 	. = B 

; -- file created update - properities of allocated 1st Sector
	pop hl							; restore hl - address of TRK# field in FCB						;4670	e1 	. 
	ld a,(iy+NTRK)					; a - Track number of allocated Sector							;4671	fd 7e 16 	. ~ . 
	ld (iy+TRCK),a					; set as Track Number in DOS structure							;4674	fd 77 12 	. w . 
	ld (hl),a						; set as Track Number in FCB									;4677	77 	w 
	inc hl							; hl - address of SCTR# field in FCB							;4678	23 	# 
	ld a,(iy+NSCT)					; a - Sector Number of allocated Sector							;4679	fd 7e 15 	. ~ . 
	ld (iy+SCTR),a					; set as Sector Number in DOS structure							;467c	fd 77 11 	. w . 
	ld (hl),a						; set as Sector Number in FCB									;467f	77 	w 
	inc hl							; hl - address of PTR field in FCB								;4680	23 	# 
	ld (hl),0						; set Byte-in-Sector Index (PTR) to 0							;4681	36 00 	6 . 
; -- clear Sector buffer and write it to Disk 
	call CLEAR						; Clear a sector of the disk									;4683	cd 2f 47 	. / G 
; -- update Disk Allocation Map
	call SVMAP						; Save allocation Map to the disk								;4686	cd 3a 47 	. : G 

; -- file is ready to write to - turn driive power off and exit
	call PWROFF						; Disk power OFF												;4689	cd 37 5e 	. 7 ^ 
	pop hl							; restore hl - address of next char in BASIC					;468c	e1 	. 
	ret								; -------------------- End of Proc ----------------------------	;468d	c9 	. 


.exitError:
; -- release FCB (set flag to "not used"
	pop hl							; restore hl - address of TRK# field in FCB						;468e	e1 	. 
	ld de,-10						; de - offset to FCB Open flag from TRK# field					;468f	11 f6 ff 	. . . 
	add hl,de						; hl - address of FCB Open flag									;4692	19 	. 
	ld (hl),0						; set Flag to 0 - FCB not used									;4693	36 00 	6 . 
; -- exit with previous error (if was any)
	ld a,c							; a - previous Error code										;4695	79 	y 
	or a							; was any error?												;4696	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4697	c2 3d 42 	. = B 

; -- no previous code - exit with Error 13 - FILE NOT FOUND
	ld a,13							; a - Error 13 - FILE NOT FOUND									;469a	3e 0d 	> . 
	jp ERROR						; go to Error handling routine --------------------------------	;469c	c3 3d 42 	. = B 


.seekEndOfFile:
; -- file exists and requested mode=write - read sector into buffer
	push hl							; save hl - address of PTR field in FCB							;469f	e5 	. 
.readNextSector:
	call READ						; Read a sector from disk										;46a0	cd 22 5a 	. " Z 
	or a							; was any error?												;46a3	b7 	. 
	jp nz,ERROR						; yes - goto Error handling routine								;46a4	c2 3d 42 	. = B 
; -- get next sector params from file
	ld l,(iy+DBFR)					; hl - address of sector data buffer							;46a7	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;46aa	fd 66 32 	. f 2 
	ld de,126						; de - offset in sector to next track/sector data				;46ad	11 7e 00 	. ~ . 
	add hl,de						; hl - address of Next Track Number of file						;46b0	19 	. 
	ld a,(hl)						; a - Next Track Number											;46b1	7e 	~ 
	or a							; is it 0? (it was last sector of this file)?					;46b2	b7 	. 
	jr z,.lastSecFound				; yes - find end of data in this sector 						;46b3	28 0a 	( . 
; -- set next sector params to read
	inc hl							; hl - address of Next Sector Number of file					;46b5	23 	# 
	ld (iy+TRCK),a					; set Track NUmber to read next									;46b6	fd 77 12 	. w . 
	ld a,(hl)						; a - Next Sector Number 										;46b9	7e 	~ 
	ld (iy+SCTR),a					; set Sector Number to read next								;46ba	fd 77 11 	. w . 
	jr .readNextSector				; read next sector --------------------------------------------	;46bd	18 e1 	. . 

.lastSecFound:
; -- check how many bytes are used in this sector
	ld b,126						; b - 126 bytes of data in buffer								;46bf	06 7e 	. ~ 
	ld l,(iy+DBFR)					; hl - address of buffer with sector data						;46c1	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;46c4	fd 66 32 	. f 2 
.nextByte:
	ld a,(hl)						; a - data byte from last sector								;46c7	7e 	~ 
	inc hl							; hl - address of next byte										;46c8	23 	# 
	or a							; is daba byte = 0? (end of data)?								;46c9	b7 	. 
	jr z,.updateFCBexit				; yes - update FCB with this sector params and exit				;46ca	28 1d 	( . 
	djnz .nextByte					; no - check all 126 bytes ------------------------------------	;46cc	10 f9 	. . 

; -- all 126 bytes are used - need to create 1 more sector
	call RDMAP						; Read disk allocation Map										;46ce	cd fd 46 	. . F 
	call MAP						; Search for empty sector and alloacte it						;46d1	cd c2 57 	. . W 
	or a							; was any error?												;46d4	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;46d5	c2 3d 42 	. = B 
; -- no error - set new sector track and Sector Number
	ld a,(iy+NTRK)					; a - Track Number of new sector								;46d8	fd 7e 16 	. ~ . 
	ld (iy+TRCK),a					; set as Track Number in DOS structure							;46db	fd 77 12 	. w . 
	ld a,(iy+NSCT)					; a - Sector Number of new sector								;46de	fd 7e 15 	. ~ . 
	ld (iy+SCTR),a					; set as Sector Number in DOS structure							;46e1	fd 77 11 	. w . 
; -- clear buffer and write empty sector to disk
	call CLEAR						; Clear a sector of the disk									;46e4	cd 2f 47 	. / G 

	ld b,126						; b - 126 free bytes in this sector								;46e7	06 7e 	. ~ 
.updateFCBexit:
	ld a,126						; a - total 126 bytes can be stored in one sector				;46e9	3e 7e 	> ~ 
	sub b							; subtract number of free bytes (index of 1st byte to use)		;46eb	90 	. 
	pop hl							; restore hl - address of PTR field in FCB						;46ec	e1 	. 
	ld (hl),a						; set as Byte-inSector Index (PTR) in FCB						;46ed	77 	w 
	dec hl							; hl - address of Sector Number (SCTR#) in FCB					;46ee	2b 	+ 
	ld a,(iy+SCTR)					; a - Sector Number from DOS Structure							;46ef	fd 7e 11 	. ~ . 
	ld (hl),a						; set as Sector Number in FCB									;46f2	77 	w 
	dec hl							; hl - address of Track Number (TRK#) in FCB					;46f3	2b 	+ 
	ld a,(iy+TRCK)					; a - Track Number from DOS Structure							;46f4	fd 7e 12 	. ~ . 
	ld (hl),a						; set as Track Number in FCB									;46f7	77 	w 
; -- file is ready to write to - turn driive power off and exit 
	call PWROFF						; Disk power OFF												;46f8	cd 37 5e 	. 7 ^ 
	pop hl							; restore hl - address of next char in BASIC					;46fb	e1 	. 
	ret								; -------------------- End of Proc ----------------------------	;46fc	c9 	. 



;***************************************************************************************************
; Read Sector Allocation Map.
;---------------------------------------------------------------------------------------------------
; The sectors allocation map is loaded from sector 15 of track 0 from the disk 
; into the memory pointed by adress stored in iy+MAPADR
; IN: Disabled interrupts
; OUT: a - error code or 0 if no error
;***************************************************************************************************
RDMAP:
; -- read sector 15 on track 0
	ld (iy+TRCK),0					; Track number 0												;46fd	fd 36 12 00 	. 6 . . 
	ld (iy+SCTR),15					; Sector Number 15												;4701	fd 36 11 0f 	. 6 . . 
	call READ						; Read a sector from disk into Sector Buffer					;4705	cd 22 5a 	. " Z 
	or a							; check if error (a != 0)										;4708	b7 	. 
	jp nz,ERROR						; yes - jump to Error handling routine							;4709	c2 3d 42 	. = B 
; -- copy map data from read buffer into MapData
	ld e,(iy+MAPADR)																				;470c	fd 5e 34 	. ^ 4 
	ld d,(iy+MAPADR+1)				; dst - de - Allocation Map Address 							;470f	fd 56 35 	. V 5 
	ld l,(iy+DBFR)																					;4712	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)				; src - hl - Data Buffer										;4715	fd 66 32 	. f 2 
	ld bc,80						; 80 bytes to copy (1 bit for Sector -> 640 sectors)			;4718	01 50 00 	. P . 
	ldir							; copy bytes													;471b	ed b0 	. . 
	ret								; ------------------------- End of Proc -----------------------	;471d	c9 	. 



;***************************************************************************************************
; Fill Data Buffer with value 0
; IN: none
; OUT: none
;***************************************************************************************************
ClearDataBuffer:
	ld l,(iy+DBFR)																					;471e	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)				; src - hl - Data Buffer address								;4721	fd 66 32 	. f 2 
	ld (hl),0						; set first byte to 0											;4724	36 00 	6 . 
	ld e,l																							;4726	5d 	] 
	ld d,h							; dst - de - Data Buffer address								;4727	54 	T 
	inc de							; dst - de - address of next byte 								;4728	13 	. 
	ld bc,128						; 128 bytes to clear											;4729	01 80 00 	. . . 
	ldir							; fill buffer with 0 											;472c	ed b0 	. . 
	ret								; -------------------------- End of Proc ----------------------	;472e	c9 	. 



;***************************************************************************************************
; Clear a sector of the disk
; IN: Disabled interrupts
;     IY+TRCK - track number 
;     IY+SCTR - sector number
;     IY+DRVS - drive selected  
; OUT: a - error code or 0 if no error
;***************************************************************************************************
CLEAR:
	call ClearDataBuffer			; clear 128 bytes in Data Buffer								;472f	cd 1e 47 	. . G 
	call WRITE						; Write a sector to disk										;4732	cd 9c 58 	. . X 
	or a							; check if error (a != 0)										;4735	b7 	. 
	jp nz,ERROR						; yes - jump to Error handling routine							;4736	c2 3d 42 	. = B 
	ret								; -------------------------- End of Proc ----------------------	;4739	c9 	. 



;***************************************************************************************************
; Save the track map pointed by iy+MAPADR to the disk (track 0, sector 15)
;---------------------------------------------------------------------------------------------------
; IN: Disabled interrupts
;     IY+DRVS - drive selected  
;	  IY+MAPADR - pointer to updated Sector Allocation Map
;	  The corresponding drive must be switched on.
; OUT: a - error code or 0 if no error
;***************************************************************************************************
SVMAP:
; -- clear sector buffer
	call ClearDataBuffer			; clear 128 bytes in Data Buffer								;473a	cd 1e 47 	. . G 

; -- setup parameters (track=0,sector=15)
	ld (iy+TRCK),0					; Track number 0												;473d	fd 36 12 00 	. 6 . . 
	ld (iy+SCTR),15					; Sector number 15												;4741	fd 36 11 0f 	. 6 . . 

; -- copy Sector Map data into Sector Data Buffer
	ld e,(iy+DBFR)																					;4745	fd 5e 31 	. ^ 1 
	ld d,(iy+DBFR+1)				; dst - de - address of Data Buffer								;4748	fd 56 32 	. V 2 
	ld l,(iy+MAPADR)																				;474b	fd 6e 34 	. n 4 
	ld h,(iy+MAPADR+1)				; src - hl - address of MapData									;474e	fd 66 35 	. f 5 
	ld bc,80						; 80 bytes to copy (rest of sector is already cleared to 0)		;4751	01 50 00 	. P . 
	ldir							; copy bytes do Data Buffer										;4754	ed b0 	. . 
; -- write buffer to Disk Sector
	call WRITE						; Write a sector to disk										;4756	cd 9c 58 	. . X 
	or a							; check if error (a != 0)										;4759	b7 	. 
	jp nz,ERROR						; yes - jump to Error handling routine							;475a	c2 3d 42 	. = B 
	ret								; -------------------------- End of Proc ----------------------	;475d	c9 	. 


;***************************************************************************************************
; Find File Control Block for Open file
; If file already open it returns FCB for that file, if not returns free FCB to use.
; If both FCBs are used by another files then returns Error 14 - DISK BUFFER FULL 
; IN: hl - parse point 
;     (iy+FNAM) - filename to close
; OUT: a - error/status codes: 8 - FILE ALREADY OPEN or 5 - FILE NOT OPEN
;      de - address of FCB (if file is Opened)
;      hl - address of FCB to use (if file is not Opened)
FindFCBForOpen:
	push iy							; iy - DOS base address											;475e	fd e5 	. . 
	pop hl							; copy to hl													;4760	e1 	. 

; -- check if file is open and use FCB Block 1
	ld (iy+FILNO),0					; set File # to 0 - current used FCB Block 1					;4761	fd 36 00 00 	. 6 . . 
	ld de,FCB1						; de - offset to 1st FCB Block									;4765	11 17 00 	. . . 
	add hl,de						; hl - address of FCB Block	1									;4768	19 	. 
	ld a,(hl)						; a - Open Flag 												;4769	7e 	~ 
	or a							; is file Opened in FCB 1?										;476a	b7 	. 
	jr z,.checkFCB2					; no - check FCB Block 2 --------------------------------------	;476b	28 09 	( . 

; -- check if FCB Block 1 handles this file
	call FCBHandlesFile				; check if filenames in FCB and (iy+FNAM) match					;476d	cd a4 47 	. . G 
	cp 8							; is Error 8 - FILE ALREADY OPEN ?								;4770	fe 08 	. . 
	ret z							; yes - ------------------ End Of Proc ------------------------	;4772	c8 	. 

; -- set FCB 2 is used 
	inc (iy+FILNO)					; set File # to 1 - current used FCB Block 2					;4773	fd 34 00 	. 4 . 
.checkFCB2:
; -- check if file is open and use FCB Block 2
	ld de,13						; de - size of FCB Block structure								;4776	11 0d 00 	. . . 
	add hl,de						; hl - address of FCB Block	2									;4779	19 	. 
	ld a,(hl)						; a - Open Flag 												;477a	7e 	~ 
	or a							; is file Opened using FCB 2?									;477b	b7 	. 
	jr nz,.checkFilenameMatches		; yes - check if FCB Block 2 handles this file ----------------	;477c	20 14 	  . 

; -- file is not Open - return FILE NOT OPEN
;    de - will contain free FCB to use 
	push iy							; iy - DOS base address											;477e	fd e5 	. . 
	pop hl							; copy to hl													;4780	e1 	. 
	ld de,FCB1						; de - offset to 1st FCB Block									;4781	11 17 00 	. . . 
	add hl,de						; hl - address of FCB Block	1									;4784	19 	. 
	ld a,(iy+FILNO)					; a - FCB block used											;4785	fd 7e 00 	. ~ . 
	or a							; is it FCB block 1?											;4788	b7 	. 
	jr z,.exitError					; yes - hl has address of FCB 1 - return with error				;4789	28 04 	( . 
; -- used FCB 2
	ld de,13						; de - offset from FCB1 to FCB2									;478b	11 0d 00 	. . . 
	add hl,de						; hl has address of FCB 2 - return with error					;478e	19 	. 
.exitError:
; -- return Error 5 - FILE NOT OPEN
	ld a,5							; set Error 5 - FILE NOT OPEN									;478f	3e 05 	> . 
	ret								; ---------------------- End of Proc --------------------------	;4791	c9 	. 

.checkFilenameMatches:
; -- check if FCB Block 2 handles this file
	call FCBHandlesFile				; check if filenames in FCB and (iy+FNAM) match					;4792	cd a4 47 	. . G 
	cp 8							; is Error 8 - FILE ALREADY OPEN ?								;4795	fe 08 	. . 
	ret z							; yes - ------------------ End Of Proc ------------------------	;4797	c8 	. 

; -- FCB 2 used by another file - check FCB 1 can be used?
	ld a,(iy+FCB1)					; a - FCB1 Open flag											;4798	fd 7e 17 	. ~ . 
	and (iy+FCB2)					; NZ if FCB2 is also Open										;479b	fd a6 24 	. . $ 
	ld a,14							; set Error 14 - DISK BUFFER FULL								;479e	3e 0e 	> . 
	ret nz							; no - ------------------- End of Proc (with Error) ----------	;47a0	c0 	. 

; -- return Error 5 - FILE NOT OPEN - FCB1 can be used
	ld a,5							; set Error 5 - FILE NOT OPEN									;47a1	3e 05 	> . 
	ret								; ---------------------- End of Proc --------------------------	;47a3	c9 	. 


;***************************************************************************************************
; Check if FCB specified by hl handles filename specified in iy+FNAM  
; IN: hl - address of FCB (File Control Block) 
;     (iy+FNAM) - filename to close
; OUT: a - error/status codes: 8 - FILE ALREADY OPEN or 5 - FILE NOT OPEN
;	   Z flag - 1 - filenames match, 0 - filenames are different	
;      de - (if fileanmes match) address of FCB
;      hl - (if fileanmes match) points to next char after filename (track number in FCB)
FCBHandlesFile:
	push iy							; save iy - DOS base											;47a4	fd e5 	. . 
	push hl							; save hl - FCB structure										;47a6	e5 	. 
	ld b,8							; b - 8 chars of filename										;47a7	06 08 	. . 
	inc hl							; skip Status byte												;47a9	23 	# 
	inc hl							; hl - filename in FCB											;47aa	23 	# 
.nextChar:
	ld a,(iy+FNAM)					; a - char of filename to compare								;47ab	fd 7e 01 	. ~ . 
	cp (hl)							; is it the same in FCB?										;47ae	be 	. 
	inc hl							; hl - next char of filename in FCB								;47af	23 	# 
	inc iy							; iy - next char of filename in DOS structure					;47b0	fd 23 	. # 
	jr nz,.returnNotOpen			; not match - return with Error FILE NOT OPEN -----------------	;47b2	20 08 	  . 
	djnz .nextChar					; continue to compare all 8 chars -----------------------------	;47b4	10 f5 	. . 
	ld a,8							; a - Error 5 - FILE ALREADY OPEN								;47b6	3e 08 	> . 
	pop de							; restore de - FCB Structure									;47b8	d1 	. 
	pop iy							; restore iy - DOS base											;47b9	fd e1 	. . 
	ret								; ----------------- End of Proc -------------------------------	;47bb	c9 	. 
.returnNotOpen:
	pop hl							; restore hl - FCB Structure									;47bc	e1 	. 
	pop iy							; restore iy - DOS base											;47bd	fd e1 	. . 
	ld a,5							; a - Error 5 - FILE NOT OPEN									;47bf	3e 05 	> . 
	ret								; ----------------- End of Proc -------------------------------	;47c1	c9 	. 


;***************************************************************************************************
; DOS Command CLOSE
; Syntax: CLOSE "filaname"
; ------------------------
; Close file specified by "filename" (which has the file type code "D") previously opened by OPEN.
; Filename may have no more than 8 characters.
; IN: hl - parse point (just after 'CLOSE' text)
DCmdCLOSE:
; -- parse required filename (must be terminated with 0 or ':')
	call CSI						; parse filename and copy it to (iy+FNAM)						;47c2	cd 6a 52 	. j R 
	or a							; was any Error?												;47c5	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;47c6	c2 3d 42 	. = B 
	push hl							; save hl - address of next character in BASIC					;47c9	e5 	. 

; -- test if command is called from BASIC program or direct 
	ld hl,(SysBASICLineNo)			; hl - Current line being processed by BASIC					;47ca	2a a2 78 	* . x 
	inc hl							; if was -1 (oxffff) then now will be 0							;47cd	23 	# 
	ld a,h																							;47ce	7c 	| 
	or l							; is hl = 0 (called as direct command)?							;47cf	b5 	. 
	jr nz,.fromBasicProg			; no - continue 												;47d0	20 0a 	  . 

; -- called from direct command 
	call FindFCBForOpen				; Find FCB Block used by this file if file already opened		;47d2	cd 5e 47 	. ^ G 
	pop hl							; restore hl - address of next character in BASIC				;47d5	e1 	. 
	cp 08							; is file Opened? (Error 08   FILE ALREADY OPEN)				;47d6	fe 08 	. . 
	ret nz							; no ------------------- End of Proc --------------------------	;47d8	c0 	. 
; -- file was Opened - release FCB
	xor a							; a - error code 00 - OK (and also FCB not used flag)			;47d9	af 	. 
	ld (de),a						; set FCB Open flag as "not used"								;47da	12 	. 
	ret								; --------------------- End of Proc --------------------------	;47db	c9 	. 

; -- called from BASIC Program - needs extra cleanup
.fromBasicProg:
	call FindFCBForOpen				; Find FCB Block used by this file if file already opened		;47dc	cd 5e 47 	. ^ G 
	pop hl							; restore hl - address of next character in BASIC				;47df	e1 	. 
	cp 08							; is file Opened? (Error 08   FILE ALREADY OPEN)				;47e0	fe 08 	. . 
	ret nz							; no ------------------- End of Proc --------------------------	;47e2	c0 	. 

; -- file was Opened - release FCB
	ld a,(de)						; a - FCB Open flag												;47e3	1a 	. 
	cp 2							; is file opened and active?									;47e4	fe 02 	. . 
	ld a,0							; a - "not used" value 											;47e6	3e 00 	> . 
	ld (de),a						; set as FCB Open flag (release FCB)							;47e8	12 	. 
	ret nz							; no ------------------- End of Proc --------------------------	;47e9	c0 	. 

; -- file is opened and active (data in sector buffer)
	inc de							; de - address of Access type (read/write) in FCB				;47ea	13 	. 
	ld a,(de)						; a - access type (read/write)									;47eb	1a 	. 
	or a							; is it 0 (read)?												;47ec	b7 	. 
	ret z							; yes ------------------ End of Proc --------------------------	;47ed	c8 	. 

; -- file was opened to write - need to flush data from buffer to disk
	push hl							; save hl - address of next character in BASIC					;47ee	e5 	. 
	ex de,hl						; hl - address of Access type (read/write) in FCB				;47ef	eb 	. 
	ld de,9							; de - offset from Access field to TRK# field in FCB			;47f0	11 09 00 	. . . 
	add hl,de						; hl - address of Track Number (TRK#) in FCB					;47f3	19 	. 
	ld a,(hl)						; a - Track Number from FCB										;47f4	7e 	~ 
	inc hl							; hl - address of Sector Number (TRK#) in FCB					;47f5	23 	# 
	ld (iy+TRCK),a					; set as Track Number to write									;47f6	fd 77 12 	. w . 
	ld a,(hl)						; a - Sector Number from FCB									;47f9	7e 	~ 
	ld (iy+SCTR),a					; set as Sector Number to write									;47fa	fd 77 11 	. w . 

; -- write data from sector buffer to disk
	di								; enable interrupts												;47fd	f3 	. 

; -- turn on Disk Drive and wait 50 ms
	call PWRON						; Disk power ON													;47fe	cd 26 5e 	. & ^ 
	push bc							; save bc 														;4801	c5 	. 
	ld bc,50						; bc - number of miliseconds to delay							;4802	01 32 00 	. 2 . 
	call DLY						; delay 50 ms													;4805	cd a3 5d 	. . ] 
	pop bc							; restore bc													;4808	c1 	. 

; -- check if Disk is not Write-Protected
	in a,(FLWRPROT)					; a - read Write Protected flag from FDC						;4809	db 13 	. . 
	or a							; is bit 7 set? (write protected)								;480b	b7 	. 
	ld a,04							; a - Error 04 - DISK WRITE PROTECTED							;480c	3e 04 	> . 
	jp m,ERROR						; yes - go to Error handling routine --------------------------	;480e	fa 3d 42 	. = B 

; -- write sector to disk
	call WRITE						; Write a sector to disk										;4811	cd 9c 58 	. . X 
	or a							; was any error?												;4814	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4815	c2 3d 42 	. = B 

; -- no error - power off and exit
	ei								; enable interrupts												;4818	fb 	. 
	call PWROFF						; Disk power OFF												;4819	cd 37 5e 	. 7 ^ 
	pop hl							; restore hl - address of next character in BASIC				;481c	e1 	. 
	ret								; ---------------------- End of Proc --------------------------	;481d	c9 	. 




;***************************************************************************************************
; DOS Command BSAVE
; Syntax: BSAVE "filename", SSSS, EEEE
; ------------------------------------
; Save part of memory to file specified by "filename" to Disk as file Type 'B'. 
; Memory part is defined as all bytes from address SSSS (included) to address EEEE (included).
; Filename may have no more than 8 characters. Both addresses SSSS and EEEE must be provided
; as hexadecimal 16bit number.
; IN: hl - parse point (just after 'LOAD' text)
DCmdBSAVE:
; -- expected required name of file enclosed with double quote chars 
	call ParseFilename				; Verify syntax and copy filename to DOS Filename Buffer		;481e	cd 7b 52 	. { R 
	push hl							; save hl - parse point											;4821	e5 	. 
	or a							; was any Error?												;4822	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4823	c2 3d 42 	. = B 

; -- expected ',' char 
	pop hl							; restore hl - parse point										;4826	e1 	. 
	rst $08							; Assert next char is ','										;4827	cf 	. 
	defb ','						; next char must be ','											;4828	2c 	, 

; -- save current addresses of BASIC program on stack
	ld de,(SysBASPrgEndPtr)			; end of current BASIC Program 									;4829	ed 5b f9 78 	. [ . x 
	push de							; save de - end of program 										;482d	d5 	. 
	ld de,(SysBASPrgStartPtr)		; start of current BASIC Program 								;482e	ed 5b a4 78 	. [ . x 
	push de							; save de - start of programm									;4832	d5 	. 

; -- convert hex text (4 chars) into 16bit address - start of memory to save
	call HEX						; de - 16bit address from 4 chars of Hex text					;4833	cd bc 52 	. . R 
	ld a,1							; a - Error 01 - SYNTAX ERROR									;4836	3e 01 	> . 
	jp c,RestoreExitError			; if parse hex error - exit with Error 01 ---------------------	;4838	da 9c 48 	. . H 
	ld (SysBASPrgStartPtr),de		; no error - save as start of memory to save 					;483b	ed 53 a4 78 	. S . x 

; -- expected ',' char 
	rst $08							; Assert next char is ','										;483f	cf 	. 
	defb ','						; next char must be ','											;4840	2c 	, 

; -- convert hex text (4 chars) into 16bit address - end of memory to save
	call HEX						; de - 16bit address from 4 chars of Hex text					;4841	cd bc 52 	. . R 
	ld a,1							; a - Error 01 - SYNTAX ERROR									;4844	3e 01 	> . 
	jp c,RestoreExitError			; if parse hex error - exit with Error 01 ---------------------	;4846	da 9c 48 	. . H 
	inc de							; de - next address after last byte to save						;4849	13 	. 
	ld (SysBASPrgEndPtr),de			; save end of current BASIC Program 							;484a	ed 53 f9 78 	. S . x 

; -- verify syntax - must be end of line ('\0') or end of expression ':'
	ld a,(hl)						; a - next parsed char											;484e	7e 	~ 
	or a							; is it \0 ? (end of BASIC line)								;484f	b7 	. 
	jr z,.continue					; yes - continue												;4850	28 07 	( . 
	cp ':'							; is it ':' (end of expression)?								;4852	fe 3a 	. : 
	ld a,1							; a - Error 01 - SYNTAX ERROR									;4854	3e 01 	> . 
	jp nz,RestoreExitError			; if not \0 nor ':' - exit with Error 01 ----------------------	;4856	c2 9c 48 	. . H 

.continue:
; -- set type of file as Binary Program ('B')
	ld (iy+TYPE),'B'				; set type of file as Binary Program ('B')						;4859	fd 36 09 42 	. 6 . B 
	push hl							; save hl - parse point											;485d	e5 	. 

; -- verify start addres is smaller than end address 
	ld hl,(SysBASPrgStartPtr)		; hl - start of memory area to save, de - end of area 			;485e	2a a4 78 	* . x 
	or a							; clear Carry flag												;4861	b7 	. 
	sbc hl,de						; difference - is hl >= de ? 									;4862	ed 52 	. R 
	ld a,1							; a - Error 01 - SYNTAX ERROR									;4864	3e 01 	> . 
	jp nc,SaveExitError				; if hl >= de - exit with Error 01 ----------------------------	;4866	d2 7f 48 	.  H 

; -- no error - turn on Disk Drive and wait 2ms
	call PWRON						; Disk power ON													;4869	cd 26 5e 	. & ^ 
	push bc							; save bc														;486c	c5 	. 
	ld bc,2							; bc - 2 miliseconds to delay									;486d	01 02 00 	. . . 
	call DLY						; delay 2 ms 													;4870	cd a3 5d 	. . ] 
	pop bc							; restore bc													;4873	c1 	. 

; -- check if Disk is not Write-Protected
	in a,(FLWRPROT)					; a - read Write Protected flag from FDC						;4874	db 13 	. . 
	or a							; is bit 7 set? (write protected)								;4876	b7 	. 
	ld a,04							; a - Error 04 - DISK WRITE PROTECTED							;4877	3e 04 	> . 
	jp m,SaveExitError				; yes - go to Error handling routine --------------------------	;4879	fa 7f 48 	.  H 
	jp DoSaveFile					; continue reusing part of 'SAVEFILE' DOS routine -------------	;487c	c3 64 44 	. d D 


SaveExitError:
; -- was it canceled by user pressing BREAK?
	cp 17							; is it Error 17 - BREAK by user 								;487f	fe 11 	. . 
	jr nz,.exitWithError			; no - exit with other error									;4881	20 18 	  . 

; -- 
	call SEARCH						; Search for file in directory									;4883	cd 16 58 	. . X 
	cp 2							; was Error 2 - FILE ALREADY EXISTS ?							;4886	fe 02 	. . 
	ld a,17							; set Error 17 - BREAK by user									;4888	3e 11 	> . 
	jr nz,.exitWithError			; file not found - 												;488a	20 0f 	  . 

; -- there is Directory Entry for this file - mark as deleted 
	ex de,hl						; hl - address of byte in Dir Entry (just after filename)		;488c	eb 	. 
	ld de,-10						; 10 bytes from start of Directory Entry						;488d	11 f6 ff 	. . . 
	add hl,de						; hl - start of Dir Entry - File Type byte						;4890	19 	. 
	ld (hl),1						; mark file in Directory Entry as deleted 						;4891	36 01 	6 . 
	call WRITE						; Write sector with Directory to Disk							;4893	cd 9c 58 	. . X 
	or a							; was any Error?												;4896	b7 	. 
	jr nz,.exitWithError			; yes - pass it through 										;4897	20 02 	  . 
	ld a,17							; no - set Error 17 - BREAK by user								;4899	3e 11 	> . 
.exitWithError:
	pop hl							; restore hl - BASIC Parser Pointer (???)						;489b	e1 	. 

;***************************************************************************************************
; Restore BASIC Program addresses from Stack and go o DOS Error handler
; IN: a - Error code
RestoreExitError:
	pop de							; restore de - start of program									;489c	d1 	. 
	ld (SysBASPrgStartPtr),de		; store to start of current BASIC Program variable				;489d	ed 53 a4 78 	. S . x 
	pop de							; restore de - end of program									;48a1	d1 	. 
	ld (SysBASPrgEndPtr),de			; store to end of current BASIC Program variable				;48a2	ed 53 f9 78 	. S . x 
	jp ERROR						; got Error handling routine ----------------------------------	;48a6	c3 3d 42 	. = B 




;***************************************************************************************************
; DOS Command BLOAD
; Syntax: BLOAD "filename"
; ------------------------
; Load file specified by filename (which has the file type code "B") from a Floppy Disk.
; The address where file will be loaded is already defined on Disk (after saving via BSAVE command).
; Filename may have no more than 8 characters.
; IN: hl - parse point (just after 'BLOAD' text)
DCmdBLOAD:
; -- expected required name of file enclosed with double quote chars
	call CSI						; parse filename and copy it to (iy+FNAM)						;48a9	cd 6a 52 	. j R 
	push hl							; save hl - parse point											;48ac	e5 	. 
	or a							; was any Error?												;48ad	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;48ae	c2 3d 42 	. = B 

; -- set type of file as Binary Program ('B') 
	ld (iy+TYPE),'B'				; set type of file as Binary Program ('B')						;48b1	fd 36 09 42 	. 6 . B 

; -- save current Program start and end addresses 
	pop hl							; restore hl - parse point										;48b5	e1 	. 
	ld de,(SysBASPrgEndPtr)			; de - end of current Program 									;48b6	ed 5b f9 78 	. [ . x 
	push de							; save de - end of current Program								;48ba	d5 	. 
	ld de,(SysBASPrgStartPtr)		; de - start of current Program 								;48bb	ed 5b a4 78 	. [ . x 
	push de							; save de - start of current Program							;48bf	d5 	. 
	push hl							; save hl - parse point											;48c0	e5 	. 

; -- call DOS routine
	call LOAD						; Load a file from disk											;48c1	cd 9c 43 	. . C 

; -- restore current Program start and end addresses
	pop hl							; restore hl - parse point										;48c4	e1 	. 
	pop de							; restore de - saved start of current Program					;48c5	d1 	. 
	ld (SysBASPrgStartPtr),de		; set as Start of current Program 								;48c6	ed 53 a4 78 	. S . x 
	pop de							; restore de - saved end of current Program						;48ca	d1 	. 
	ld (SysBASPrgEndPtr),de			; set as End of current Program 								;48cb	ed 53 f9 78 	. S . x 
; -- now check if was any Error 
	or a							; was any Error?												;48cf	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;48d0	c2 3d 42 	. = B 
	ret								; no ----------------- End of Proc ----------------------------	;48d3	c9 	. 



;***************************************************************************************************
; DOS Command BRUN
; Syntax: BRUN "filename"
; -----------------------
; Load file specified by filename (which has the file type code "B") from a Floppy Disk and execute it.
; The address where file will be loaded is already defined on Disk (after saving via BSAVE command).
; Filename may have no more than 8 characters.
; IN: hl - parse point (just after 'BRUN' text)
DCmdBRUN:
; -- expected required name of file enclosed with double quote chars
	call CSI						; parse filename and copy it to (iy+FNAM)						;48d4	cd 6a 52 	. j R 
	push hl							; save hl - parse point											;48d7	e5 	. 
	or a							; was any Error?												;48d8	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;48d9	c2 3d 42 	. = B 

; -- set type of file as Binary Program ('B') and call DOS routine
	ld (iy+TYPE),'B'				; set type of file as Binary Program ('B')						;48dc	fd 36 09 42 	. 6 . B 
	call LOAD						; Load a file from disk											;48e0	cd 9c 43 	. . C 
	or a							; was any Error?												;48e3	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;48e4	c2 3d 42 	. = B 

; -- execute loaded code from 1st byte
	ld hl,(SysBASPrgStartPtr)		; hl - start of loaded Program 									;48e7	2a a4 78 	* . x 
	jp (hl)							; execute loaded Program --------------------------------------	;48ea	e9 	. 



;***************************************************************************************************
; DOS Command DIR
; Syntax: DIR
; -----------
; Display list of all files on Disk. For every file the file Type will be printed as well.
; For example: T:MYFILE
; File Types: 'T' - BASIC text file, 'B' - binary program, 'D' - data file which should be handled
; by DOS commands like 'IN#' and 'PR#'
; IN: hl - parse point (just after 'BRUN' text)
DCmdDIR:
	push hl							; save hl - parse point											;48eb	e5 	. 
	di								; disable interrupts											;48ec	f3 	. 

; -- turn on Disk Drive and wait 50 ms
	call PWRON						; Disk power ON													;48ed	cd 26 5e 	. & ^ 
	push bc							; save bc														;48f0	c5 	. 
	ld bc,50						; bc - 50 miliseconds to delay									;48f1	01 32 00 	. 2 . 
	call DLY						; delay 50 ms													;48f4	cd a3 5d 	. . ] 
	pop bc							; restore bc													;48f7	c1 	. 

; -- set 1st sector with Directory Entries to read
	ld (iy+TRCK),0					; set Track Number 0											;48f8	fd 36 12 00 	. 6 . . 
	ld (iy+SCTR),0					; set Sector Number 0											;48fc	fd 36 11 00 	. 6 . . 

.nextSector:
	di								; disable interrupts											;4900	f3 	. 
	call READ						; Read sector from disk											;4901	cd 22 5a 	. " Z 
	or a							; was any Error?												;4904	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4905	c2 3d 42 	. = B 

; -- setup for 1st Directory Entry on this Sector
	ld l,(iy+DBFR)					; hl - address of data from Sector								;4908	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;490b	fd 66 32 	. f 2 
	ld de,6							; de - 6 bytes to skip after filename in Directory Entry		;490e	11 06 00 	. . . 
	ld c,8							; c - 8 entries per Sector										;4911	0e 08 	. . 

.printDirEntry:
; -- check 1st char of Directory Entry - file type, file deleted or end of Directory List
	ld a,(hl)						; a - file type 												;4913	7e 	~ 
	or a							; is it 0? (end of Directory List)								;4914	b7 	. 
	jr z,.exit						; yes - turn off Disk and exit --------------------------------	;4915	28 5d 	( ] 
	cp 1							; is it 1? (deleted entry)										;4917	fe 01 	. . 
	jr nz,.printFilename			; no - print 10 chars of entry (filename) on screen 			;4919	20 08 	  . 

; -- entry deleted - skip 10 chars (without printing on screen) 
	push bc							; save bc														;491b	c5 	. 
	ld bc,10						; bc - 10 chars to skip											;491c	01 0a 00 	. . . 
	add hl,bc						; hl - point to byte just after filename						;491f	09 	. 
	pop bc							; restore bc													;4920	c1 	. 
	jr .testSPACEPress				; skip printing code and continue -----------------------------	;4921	18 0e 	. . 

.printFilename:
; -- print on screen 10 chars from Directory Entry (filetype,';', and filename)
	ld b,10							; b - 10 chars to print on screen								;4923	06 0a 	. . 
.printNextChar:
	ld a,(hl)						; a - char from Driectory Entry									;4925	7e 	~ 
	call SysPrintChar				; call ROM routine to print char on screen						;4926	cd 2a 03 	. * . 
	inc hl							; hl - next char												;4929	23 	# 
	djnz .printNextChar				; keep printing all 10 chars ----------------------------------	;492a	10 f9 	. . 
; -- move cursor to next line
	ld a,CR							; a - new line character										;492c	3e 0d 	> . 
	call SysPrintChar				; call ROM routine to move cursor to next line					;492e	cd 2a 03 	. * . 

.testSPACEPress:
; -- test if SPACE key pressed - to PAUSE printing
	di								; disable interrupts											;4931	f3 	. 
	ld a,(SpaceKeyRow)				; a - read Keyboard row with SPACE key							;4932	3a ef 68 	: . h 
	bit SpaceKeyCol,a				; is SPACE key pressed?											;4935	cb 67 	. g 
	jr nz,.moveToNextEntry			; no - continue listing Directory Entries ---------------------	;4937	20 2d 	  - 
; -- SPACE key is pressed - delay 20 ms 
	push bc							; save bc														;4939	c5 	. 
	ld bc,20						; bc - 20 miliseconds to delay									;493a	01 14 00 	. . . 
	call DLY						; delay 20 ms													;493d	cd a3 5d 	. . ] 
	pop bc							; restore bc													;4940	c1 	. 
.waitKeyReleased:
; -- wait for SPACE Key to be released
	ld a,(SpaceKeyRow)				; a - read Keyboard row with SPACE key							;4941	3a ef 68 	: . h 
	bit SpaceKeyCol,a				; is SPACE key pressed?											;4944	cb 67 	. g 
	jr z,.waitKeyReleased			; yes - wait until released -----------------------------------	;4946	28 f9 	( . 
; -- SPACE key is released - delay 20 ms 
	push bc							; save bc														;4948	c5 	. 
	ld bc,20						; bc - 20 miliseconds to delay									;4949	01 14 00 	. . . 
	call DLY						; delay 20 ms													;494c	cd a3 5d 	. . ] 
	pop bc							;494f	c1 	. 


.waitKeyPressed:
	ld a,(SpaceKeyRow)				; a - read Keyboard row with SPACE key							;4950	3a ef 68 	: . h 
	bit SpaceKeyCol,a				; is SPACE key pressed?											;4953	cb 67 	. g 
	jr nz,.waitKeyPressed			; no - wait until pressed -------------------------------------	;4955	20 f9 	  . 
; -- SPACE key is pressed - delay 20 ms 
	push bc							; save bc														;4957	c5 	. 
	ld bc,20						; bc - 20 miliseconds to delay									;4958	01 14 00 	. . . 
	call DLY						; delay 20 ms													;495b	cd a3 5d 	. . ] 
	pop bc							; restore bc													;495e	c1 	. 
.waitKeyRelAgain:
; -- wait for SPACE Key to be released
	ld a,(SpaceKeyRow)				; a - read Keyboard row with SPACE key							;495f	3a ef 68 	: . h 
	bit SpaceKeyCol,a				; is SPACE key pressed?											;4962	cb 67 	. g 
	jr z,.waitKeyRelAgain			; yes - wait until released -----------------------------------	;4964	28 f9 	( . 

.moveToNextEntry:
; -- update pointer to next Directory Entry to read 
	add hl,de						; hl - begin of next Entry (skip 6 bytes)						;4966	19 	. 
	dec c							; are 8 entries already printed from this Sector?				;4967	0d 	. 
	jr nz,.printDirEntry			; no - print next Directory Entry -----------------------------	;4968	20 a9 	  . 

; -- 8 entries been read - setup next Sector to read
	inc (iy+SCTR)					; increment Sector Number										;496a	fd 34 11 	. 4 . 
	ld a,(iy+SCTR)					; a - number of next Sector to read								;496d	fd 7e 11 	. ~ . 
	cp 15							; all 14 sectors already read?									;4970	fe 0f 	. . 
	jr nz,.nextSector				; no - read next Sector ---------------------------------------	;4972	20 8c 	  . 

.exit:
	call PWROFF						; Disk power OFF												;4974	cd 37 5e 	. 7 ^ 
	pop hl							; restore hl - parse point										;4977	e1 	. 
	ret								; -------------------- End of Proc ----------------------------	;4978	c9 	. 



;***************************************************************************************************
; DOS Command ERA
; Syntax: ERA "filename"
; ----------------------
; Deleted file specified by filename from Disk. 
; Filename may have no more than 8 characters.
; IN: hl - parse point (just after 'ERA' text)
DCmdERA:
; -- expected required name of file enclosed with double quote chars
	call CSI						; parse filename and copy it to (iy+FNAM)						;4979	cd 6a 52 	. j R 
	push hl							; save hl - parse point											;497c	e5 	. 
	or a							; was any Error?												;497d	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;497e	c2 3d 42 	. = B 

; -- turn on Disk Drive and wait 50 ms
	di								; disable interrupts											;4981	f3 	. 
	call PWRON						; Disk power ON													;4982	cd 26 5e 	. & ^ 
	push bc							; save bc														;4985	c5 	. 
	ld bc,50						; bc - 50 miliseconds to delay									;4986	01 32 00 	. 2 . 
	call DLY						; delay 50 ms													;4989	cd a3 5d 	. . ] 
	pop bc							; restore bc													;498c	c1 	. 

; -- check if Disk is not Write-Protected
	in a,(FLWRPROT)					; a - read Write Protected flag from FDC						;498d	db 13 	. . 
	or a							; is bit 7 set? (write protected)								;498f	b7 	. 
	ld a,04							; a - Error 04 - DISK WRITE PROTECTED							;4990	3e 04 	> . 
	jp m,ERROR						; yes - go to Error handling routine --------------------------	;4992	fa 3d 42 	. = B 

; -- find Directory Entry for this file
	call SEARCH						; Search for file in directory									;4995	cd 16 58 	. . X 
	cp 02							; was Error 2 - FILE ALREADY EXISTS	?							;4998	fe 02 	. . 
	jr z,.fileFound					; yes - continue deleting file --------------------------------	;499a	28 09 	( . 
; -- other error or No Error
	or a							; other error?													;499c	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;499d	c2 3d 42 	. = B 
; -- No Error - means there are no requested file on Disk
	ld a,13							; a - Error 13 - FILE NOT FOUND									;49a0	3e 0d 	> . 
	jp ERROR						; go to Error handling routine --------------------------------	;49a2	c3 3d 42 	. = B 

; -- in FINDFILE routine de is set to address of 10th byte of Directory Entry - file Track number
.fileFound:
; -- set track and sector numbers for 1st sector of file 
	ld a,(de)						; a - Track number of 1st file sector 							;49a5	1a 	. 
	inc de							; de - point to Sector Number									;49a6	13 	. 
	ld (iy+NTRK),a					; set Track Number for Sector to delete 						;49a7	fd 77 16 	. w . 
	ld a,(de)						; a - Sector Number of 1st file sector							;49aa	1a 	. 
	ld (iy+NSCT),a					; set Sector Number fo Sector to delete							;49ab	fd 77 15 	. w . 

; -- mark file's Directory Entry as deleted
	ex de,hl						; hl - address in Directory Entry								;49ae	eb 	. 
	ld de,-11						; de - 11 bytes back will be start of Directory Entry 			;49af	11 f5 ff 	. . . 
	add hl,de						; hl - start of Directory Entry - file type						;49b2	19 	. 
	ld (hl),1						; set file type byte to 1 - entry deleted						;49b3	36 01 	6 . 
	call WRITE						; Write sector with Directory to disk							;49b5	cd 9c 58 	. . X 

; -- read Disk Map Sector from Disk
	ld (iy+TRCK),0					; set Track Number 0 											;49b8	fd 36 12 00 	. 6 . . 
	ld (iy+SCTR),15					; set Sector Number 15											;49bc	fd 36 11 0f 	. 6 . . 
	call READ						; Read Disk Map sector from disk								;49c0	cd 22 5a 	. " Z 
	or a							; was any Error?												;49c3	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;49c4	c2 3d 42 	. = B 
; -- copy sector data to Disk Map buffer
	ld e,(iy+MAPADR)				; de - (dst) address of Disk Map buffer							;49c7	fd 5e 34 	. ^ 4 
	ld d,(iy+MAPADR+1)																				;49ca	fd 56 35 	. V 5 
	ld l,(iy+DBFR)					; hl - (src) address of Sector data read from Disk				;49cd	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;49d0	fd 66 32 	. f 2 
	ld bc,80						; bc - 80 bytes to copy											;49d3	01 50 00 	. P . 
	ldir							; copy Disk Map data 											;49d6	ed b0 	. . 

; -- get all sectors for this file and mark them as unused in Disk Map
.nextFileSector:
; -- read file sector 
	ld a,(iy+NTRK)					; a - Track  Number to read										;49d8	fd 7e 16 	. ~ . 
	or a							; is it 0? (no more sectors used by file)						;49db	b7 	. 
	jp z,.saveDiskMap				; yes - update Disk Map to disk									;49dc	ca 30 4a 	. 0 J 
	ld (iy+TRCK),a					; set as Track Number of sector to read							;49df	fd 77 12 	. w . 
	ld a,(iy+NSCT)					; a - Sector Number												;49e2	fd 7e 15 	. ~ . 
	ld (iy+SCTR),a					; set as Sector Number of sector to read						;49e5	fd 77 11 	. w . 
	call READ						; Read a sector from disk										;49e8	cd 22 5a 	. " Z 
	or a							; was any Error?												;49eb	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;49ec	c2 3d 42 	. = B 

; -- read last 2 bytes to get next sector number and track number
	ld l,(iy+DBFR)					; hl - address of Sector data 									;49ef	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;49f2	fd 66 32 	. f 2 
	ld de,126						; de - offset from begin of sector data buffer					;49f5	11 7e 00 	. ~ . 
	add hl,de						; hl - points to next Track Number								;49f8	19 	. 
	ld a,(hl)						; a - track number of next sector								;49f9	7e 	~ 
	ld (iy+NTRK),a					; store as next Track Number									;49fa	fd 77 16 	. w . 
	inc hl							; hl - points to next Sector Number								;49fd	23 	# 
	ld a,(hl)						; a - sector number of next sector								;49fe	7e 	~ 
	ld (iy+NSCT),a					; stor as next Sector Number									;49ff	fd 77 15 	. w . 

; -- get Disk Map address 
	ld l,(iy+MAPADR)				; hl - address of Disk Map buffer								;4a02	fd 6e 34 	. n 4 
	ld h,(iy+MAPADR+1)																				;4a05	fd 66 35 	. f 5 
; -- calculate byte offset 
	ld a,(iy+TRCK)					; a - Track Number of sector for next chunk of file				;4a08	fd 7e 12 	. ~ . 
	dec a							; a = a -1 (Disk Map covers sectors from track 1)				;4a0b	3d 	= 
	sla a							; track * 2 (2 bytes in Map covers 1 track)						;4a0c	cb 27 	. ' 
	ld e,a							; e - offset in Disk Map for Track								;4a0e	5f 	_ 
	ld d,0							; de - offset in Disk Map for Track								;4a0f	16 00 	. . 
	ld a,(iy+SCTR)					; a - Sector number for next chunk of file						;4a11	fd 7e 11 	. ~ . 
	cp 8							; set Carry flag if Sector < 8 									;4a14	fe 08 	. . 
	ccf								; invert Carry - will be 1 if Sector >= 8 						;4a16	3f 	? 
	adc hl,de						; hl - address in Disk Map of bitmask with this sector			;4a17	ed 5a 	. Z 
; -- calculate bit number 
	and  %0111						; a - bit number (in 0..7 range) for this sector				;4a19	e6 07 	. . 
	inc a							; preincrement for number of rotates 1..8						;4a1b	3c 	< 
	ld b,a							; b - how many times to rotate bitmask							;4a1c	47 	G 
; -- reset bit for this sector (not used)
	ld c,(hl)						; c - bitmask with this sector									;4a1d	4e 	N 
	rlc c							; pre-rotate left (set Carry from 7th bit)						;4a1e	cb 01 	. . 
.loop1:
	rrc c							; rotate right bitmask											;4a20	cb 09 	. . 
	djnz .loop1						; keep rotate until bit is at position 0						;4a22	10 fc 	. . 
	res 0,c							; clear bit for this sector										;4a24	cb 81 	. . 
	ld b,a							; b - number of rotates to do									;4a26	47 	G 
	rrc c							; pre-rotate right (set Carry from 0th bit)						;4a27	cb 09 	. . 
.loop2:
	rlc c							; rotate left bitmask											;4a29	cb 01 	. . 
	djnz .loop2						; keep rotate until bit returns to its original position		;4a2b	10 fc 	. . 
	ld (hl),c						; store updated byte to Disk Map								;4a2d	71 	q 
	jr .nextFileSector				; get next Sector of file and mark it as unused ---------------	;4a2e	18 a8 	. . 

.saveDiskMap:
; -- clear Sector Buffer
	ld l,(iy+DBFR)					; hl - (src) address of Sector Buffer							;4a30	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;4a33	fd 66 32 	. f 2 
	push hl							; save hl - address of Sector Buffer							;4a36	e5 	. 
	ld (hl),0						; set 1st byte to 0												;4a37	36 00 	6 . 
	ld e,l							; copy hl to de													;4a39	5d 	] 
	ld d,h							; de - address of Sector Buffer 								;4a3a	54 	T 
	inc de							; de - (dst) address of 2db byte in Sector Buffer				;4a3b	13 	. 
	ld bc,127						; bc - 125 bytes to clear										;4a3c	01 7f 00 	.  . 
	ldir							; clear (copy byte 0) Sector Buffer								;4a3f	ed b0 	. . 
; -- copy 80 bytes of Disk Map to Sector Buffer	
	pop de							; restore de - (dst) address of Sector Buffer					;4a41	d1 	. 
	ld l,(iy+MAPADR)				; hl - (src) address of Disk Map buffer							;4a42	fd 6e 34 	. n 4 
	ld h,(iy+MAPADR+1)																				;4a45	fd 66 35 	. f 5 
	ld bc,80						; bc - 80 bytes to copy											;4a48	01 50 00 	. P . 
	ldir							; copy Disk Map to Sector Buffer								;4a4b	ed b0 	. . 
; -- save Disk Map to Disk
	ld (iy+TRCK),0					; set Track Number 0											;4a4d	fd 36 12 00 	. 6 . . 
	ld (iy+SCTR),15					; set Sector Number 15											;4a51	fd 36 11 0f 	. 6 . . 
	call WRITE						; Write Disk Map to sector on Disk								;4a55	cd 9c 58 	. . X 
	or a							; was any Error?												;4a58	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4a59	c2 3d 42 	. = B 
; -- file deleted 
	call PWROFF						; Disk power OFF												;4a5c	cd 37 5e 	. 7 ^ 
	pop hl							; restore hl - parse point										;4a5f	e1 	. 
	ret								; ----------------- End of Proc -------------------------------	;4a60	c9 	. 



;***************************************************************************************************
; DOS Command REN
; Syntax: REN "oldfilename", "newfilename"
; ----------------------------------------
; Change name of the file specified by oldfilename to newfilename on Disk.
; Both filenames may have no more than 8 characters. File Type stays unchanged. 
; IN: hl - parse point (just after 'REN' text)
DCmdREN:
; -- expected required name of old file enclosed with double quote chars
	push hl							; save hl - parse point											;4a61	e5 	. 
	call ParseFilename				; Verify syntax and copy old filename to DOS Filename Buffer	;4a62	cd 7b 52 	. { R 
	or a							; was any Error?												;4a65	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4a66	c2 3d 42 	. = B 
; -- expected ',' char 
	rst $08							; Assert next char is ','										;4a69	cf 	. 
	defb ','						; next char must be ','											;4a6a	2c 	, 
; -- expected required name of new file enclosed with double quote chars
	call CSI						; parse new filename and copy it to (iy+FNAM)					;4a6b	cd 6a 52 	. j R 
	or a							; was any Error?												;4a6e	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4a6f	c2 3d 42 	. = B 
; -- 
	pop hl							; restore hl - parse point										;4a72	e1 	. 
	push hl							; save hl - parse point (just after 'REN')						;4a73	e5 	. 
	call ParseFilename				; hl - parse point just after '"' char							;4a74	cd 7b 52 	. { R 
	inc hl							; skip comma ',' char											;4a77	23 	# 
	push hl							; save hl - start of new filename text (1st '"' char)			;4a78	e5 	. 

; -- turn on Disk Drive and wait 50 ms
	di								; disable interrupts											;4a79	f3 	. 
	call PWRON						; Disk power ON													;4a7a	cd 26 5e 	. & ^ 
	push bc							; save bc														;4a7d	c5 	. 
	ld bc,50						; bc - 50 miliseconds to delay									;4a7e	01 32 00 	. 2 . 
	call DLY						; delay 50 ms													;4a81	cd a3 5d 	. . ] 
	pop bc							; restore bc 													;4a84	c1 	. 

; -- check if Disk is not Write-Protected
	in a,(FLWRPROT)					; a - read Write Protected flag from FDC						;4a85	db 13 	. . 
	or a							; is bit 7 set? (write protected)								;4a87	b7 	. 
	ld a,04							; a - Error 04 - DISK WRITE PROTECTED							;4a88	3e 04 	> . 
	jp m,ERROR						; yes - go to Error handling routine --------------------------	;4a8a	fa 3d 42 	. = B 

; -- find Directory Entry for this file
	call SEARCH						; Search for old filename in directory							;4a8d	cd 16 58 	. . X 
	cp 02							; was Error 2 - FILE ALREADY EXISTS	?							;4a90	fe 02 	. . 
	jp z,.oldFilenameFound			; yes - continue renaming file --------------------------------	;4a92	ca 9e 4a 	. . J 

; -- other error or No Error
	or a							; other error?													;4a95	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4a96	c2 3d 42 	. = B 

; -- No Error - means there are no requested file on Disk
	ld a,13							; a - Error 13 - FILE NOT FOUND									;4a99	3e 0d 	> . 
	jp ERROR						; go to Error handling routine --------------------------------	;4a9b	c3 3d 42 	. = B 

.oldFilenameFound:
	pop hl							; restore hl - start of new filename text						;4a9e	e1 	. 
	call CSI						; parse new filename and copy it to (iy+FNAM)					;4a9f	cd 6a 52 	. j R 
	ex (sp),hl						; save hl - parse point (after whole command)					;4aa2	e3 	. 
	push hl							; save hl - parse point (just after 'REN')						;4aa3	e5 	. 

; -- check if already exists file with new filename in Directory Entry
	call SEARCH						; Search for new filename in directory							;4aa4	cd 16 58 	. . X 
	cp 13							; was Error 13 - FILE NOT FOUND ?								;4aa7	fe 0d 	. . 
	jr z,.newFilenameNotFound		; yes - continue renaming 										;4aa9	28 04 	( . 

; -- other error or No Error
	or a							; any other Error?												;4aab	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4aac	c2 3d 42 	. = B 

.newFilenameNotFound:
; -- get sector wit directory Entry for file to rename
	pop hl							; restore hl - parse point (just after 'REN')					;4aaf	e1 	. 
	call ParseFilename				; copy old filename to DOS Filename Buffer						;4ab0	cd 7b 52 	. { R 
	inc hl							; skip ',' char													;4ab3	23 	# 
	push hl							; save hl - start of new filename								;4ab4	e5 	. 
	call SEARCH						; find Directory Entry for old filename							;4ab5	cd 16 58 	. . X 
	cp 02							; was Error 2 - FILE ALREADY EXISTS ?							;4ab8	fe 02 	. . 
	jp nz,ERROR						; no - go to Error handling routine ---------------------------	;4aba	c2 3d 42 	. = B 

; -- save hl and de registers (end of filename in DOS buffer and Directory Entry buffer)
	pop bc							; bc - start of new filename									;4abd	c1 	. 
	push hl							; save hl - end of old filename in (iy+FNAM)					;4abe	e5 	. 
	push de							; save de - end of old filename in Dir Entry Buffer				;4abf	d5 	. 
; -- copy given new filename to DOS buffer
	ld l,c							; copy bc to hl													;4ac0	69 	i 
	ld h,b							; hl - start of new filename									;4ac1	60 	` 
	call CSI						; parse new filename and copy it to (iy+FNAM)					;4ac2	cd 6a 52 	. j R 
; -- restore hl and de pointers and move them to begin of filename in DOS buffer and Dir Entry
	pop de							; restore de - end of old filename in Dir Entry Buffer			;4ac5	d1 	. 
	pop hl							; restore hl - end of now new filename in (iy+FNAM)				;4ac6	e1 	. 
	ld bc,-8						; bc - 8 bytes of name to move back pointer						;4ac7	01 f8 ff 	. . . 
	add hl,bc						; hl - start of new filename in DOS Buffer						;4aca	09 	. 
	ex de,hl						; de - start of new filename in DOS buffer						;4acb	eb 	. 
	add hl,bc						; hl - start of old filename in Dir Entry Buffer				;4acc	09 	. 

; -- fill Directory Entry with new file type and name
	dec hl							; move back hl													;4acd	2b 	+ 
	dec hl							; hl - points to File Type char in Dir Entry					;4ace	2b 	+ 
; -- copy FileType
	ld a,(iy+TYPE+1)				; a - new file Type												;4acf	fd 7e 0a 	. ~ . 
	ld (hl),a						; store in Directory Entry										;4ad2	77 	w 
	inc hl							; hl - points to separator char in Dir Entry					;4ad3	23 	# 
; -- copy separator
	ld (hl),':'						; store separator char ':'										;4ad4	36 3a 	6 : 
	inc hl							; hl - start of filename in Dir Entry							;4ad6	23 	# 
; -- copy 8 chars of filename
	ex de,hl						; de - (dst) Dir entry, hl - (src) DOS buffer					;4ad7	eb 	. 
	ld bc,8							; bc - 8 chars to copy											;4ad8	01 08 00 	. . . 
	ldir							; copy new filename to Directory Entry							;4adb	ed b0 	. . 
	call WRITE						; Write sector with Directory to disk							;4add	cd 9c 58 	. . X 
	or a							; was any Error?												;4ae0	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4ae1	c2 3d 42 	. = B 
; -- no error - turn off DIsk and return
	call PWROFF						; Disk power OFF												;4ae4	cd 37 5e 	. 7 ^ 
	pop hl							; restore hl - parse point (after whole command)				;4ae7	e1 	. 
	ret								; ------------------- End of Proc -----------------------------	;4ae8	c9 	. 




;***************************************************************************************************
; DOS Command INIT
; Syntax: INIT
; ----------------
; Initialize the disk (format)
; Used also from DOS jump Table
; IN: IY+DK - selected Drive
; OUT: none						
;***************************************************************************************************
DCmdINIT:
INIT:
; -- turn on disk drive 
	di								; disable interrupts											;4ae9	f3 	. 
	call PWRON						; Disk power ON													;4aea	cd 26 5e 	. & ^ 

; -- wait 1 sek to have Disk Drive ready
	push bc							; save bc 														;4aed	c5 	. 
	ld bc,1000						; 1000 ms delay													;4aee	01 e8 03 	. . . 
	call DLY						; wait 1000 ms 		 											;4af1	cd a3 5d 	. . ] 
	pop bc							; restore bc													;4af4	c1 	. 

; -- check if disk is write protected and raise Error 04 if it's the case
	in a,(FLWRPROT)					; a - read Write Protected flag from FDC						;4af5	db 13 	. . 
	or a							; check if bit 7 is set 										;4af7	b7 	. 
	ld a,04							; Error Code 4 - "?DISK WRITE PROTECTED"						;4af8	3e 04 	> . 
	jp m,ERROR						; yes - go to Error handling routine --------------------------	;4afa	fa 3d 42 	. = B 

; -- prepeare sector data to copy on disk 
	push hl							; save hl 														;4afd	e5 	. 
	push iy							; iy - DOS base address											;4afe	fd e5 	. . 
	pop hl							; copy to hl													;4b00	e1 	. 
	ld de,SectorBuffer				; offset to Sector Buffer										;4b01	11 4d 00 	. M . 
	add hl,de						; hl - address of Sector Buffer									;4b04	19 	. 
	ld (iy+TRCK),0					; set Track Number 0											;4b05	fd 36 12 00 	. 6 . . 
	ld (iy+SCTR),0					; set Sector Number 0											;4b09	fd 36 11 00 	. 6 . . 
	ld (iy+UBFR),l					; set Sector buffer as address to copy from						;4b0d	fd 75 0e 	. u . 
	ld (iy+UBFR+1),h																				;4b10	fd 74 0f 	. t . 

; -- copy Template of sector header into Sector Buffer 
	ex de,hl						; dst - de - address of Sector Buffer							;4b13	eb 	. 
	ld hl,SecHeaderInitData			; src - hl - sector init data template							;4b14	21 30 4d 	! 0 M 
	ld bc,24						; Sector Header has 24 bytes to copy							;4b17	01 18 00 	. . . 
	ldir							; copy 24 bytes to Sector Buffer								;4b1a	ed b0 	. . 

; clear 128 bytes (sector data) + 2 bytes (checksum)
	ld h,d							; src - hl - 1st byte of Sector Data Area						;4b1c	62 	b 
	ld l,e																							;4b1d	6b 	k 
	ld (hl),0						; clear 1st byte 												;4b1e	36 00 	6 . 
	inc de							; dst - de - naxt byte in buffer								;4b20	13 	. 
	ld bc,128+2						; 130 bytes to clear (data+checksum)							;4b21	01 82 00 	. . . 
	ldir							; clear 130 bytes in buffer										;4b24	ed b0 	. . 

; -- move drive Head to track 0
	ld (iy+PHASE),%00010001			; set Step Motor to 0001-0001 									;4b26	fd 36 38 11 	. 6 8 . 
	ld b,40							; max 40 tracks to StepOut										;4b2a	06 28 	. ( 
	call STPOUT						; execute Track Step Out 										;4b2c	cd e6 5d 	. . ] 
; -- wait 400ms 
	push bc							; save bc														;4b2f	c5 	. 
	ld bc,400						; 400 ms delay													;4b30	01 90 01 	. . . 
	call DLY						; wait 400 ms Delay												;4b33	cd a3 5d 	. . ] 
	pop bc							; restore bc													;4b36	c1 	. 

; -- set registers hl,de,bc to adresses in buffer for Trk#,Sect#,TSCRC
	ld l,(iy+UBFR)					; hl - address of Copy buffer									;4b37	fd 6e 0e 	. n . 
	ld h,(iy+UBFR+1)																				;4b3a	fd 66 0f 	. f . 
	ld de,11						; offset to byte with Track number value						;4b3d	11 0b 00 	. . . 
	add hl,de						; hl - address of Track Number in Sector Buffer					;4b40	19 	. 
	ld d,h							; de = hl														;4b41	54 	T 
	ld e,l							; de - address of Track Number in Sector Buffer					;4b42	5d 	] 
	inc de							; de - address of Sector Number in Sector Buffer				;4b43	13 	. 
	ld b,d							; bc = de														;4b44	42 	B 
	ld c,e							; bc - address of Sector Number in Sector Buffer				;4b45	4b 	K 
	inc bc							; bc - address of Track+Sector CRC in Sector Buffer				;4b46	03 	. 
	exx								; save bc,de,hl into alt registers								;4b47	d9 	. 


DI_WriteTrack:
; -- wait 100 ms delay
	push bc							; save bc 														;4b48	c5 	. 
	ld bc,100						; 100 ms Delay													;4b49	01 64 00 	. d . 
	call DLY						; wait 100 ms Delay 											;4b4c	cd a3 5d 	. . ] 
	pop bc							; restore bc													;4b4f	c1 	. 

; -- send Write Request to drive
	ld a,(iy+LTHCPY)				; a - last value sent to FLCtrl									;4b50	fd 7e 33 	. ~ 3 
	res 6,a							; clear bit 6 - Write Request (active LOW)						;4b53	cb b7 	. . 
	ld (iy+LTHCPY),a				; store FLCtrl to shadow register								;4b55	fd 77 33 	. w 3 
	out (FLCTRL),a					; set Flopy Control byte										;4b58	d3 10 	. . 

; -- wait 100 ms delay
	push bc							; save bc 														;4b5a	c5 	. 
	ld bc,100						; 100 ms Delay													;4b5b	01 64 00 	. d . 
	call DLY						; wait 100 ms Delay 											;4b5e	cd a3 5d 	. . ] 
	pop bc							; restore bc													;4b61	c1 	. 
; -- 
	ld ix,SectorsSequence			; ix - table of Sectors on Track interlave sequence				;4b62	dd 21 48 4d 	. ! H M 

DI_WriteSector:
	ld l,(iy+UBFR)					; hl - address of Copy buffer 									;4b66	fd 6e 0e 	. n . 
	ld h,(iy+UBFR+1)																				;4b69	fd 66 0f 	. f . 
	ld d,(iy+LTHCPY)				; d - last value sent to FLCtrl									;4b6c	fd 56 33 	. V 3 

; -- write copy buffer to drive bit by bit
	ld b,24+128+2					; 154 bytes to send per sector									;4b6f	06 9a 	. . 

; --------------------------------------------------------------------------------------------------
; IN: b - number of bytes to write
;     d - backed up value sent to FDC Control Register
;     hl - pointer to current byte in Copy Buffer
;     Initial Write Data Bit = 1
DI_WriteByte:
; -- send 1 bit at the time
	ld c,(hl)						; c - byte from Copy buffer to send 							;4b71	4e 	N 

; -- write bit 7 of data byte	
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;4b72	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;4b74	aa 	. 
; -- set CY flag to bit 7 of data byte
	rl c							; Carry flag = bit 7 of data byte - is it 1?					;4b75	cb 11 	. . 
	jp nc,.writeBit7_0				; no - write cell with data bit = 0								;4b77	d2 85 4b 	. . K 
.writeBit7_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;4b7a	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;4b7c	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL											;4b7e	57 	W 
	dec hl							; delay 6 cycles												;4b7f	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;4b80	d3 10 	. . 
	jp .contBit7					; continue with next bit 6										;4b82	c3 90 4b 	. . K 
.writeBit7_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;4b85	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;4b87	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;4b89	57 	W 
	dec hl							; delay 6 cycles												;4b8a	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;4b8b	d3 10 	. . 
	jp .contBit7					; continue with next bit 6										;4b8d	c3 90 4b 	. . K 
.contBit7:
	inc hl							; delay 6 cycles												;4b90	23 	# 
	jp .delayBit7					; delay 10 cycles												;4b91	c3 94 4b 	. . K 
.delayBit7:
	jp .writeBit6Cell				; delay 10 cycles												;4b94	c3 97 4b 	. . K 

.writeBit6Cell:
; -- write bit 6 of data byte	
	in a,(FLPOOL)					; send clock to drive controller								;4b97	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;4b99	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;4b9b	aa 	. 
; -- set CY flag to bit 6 of data byte
	rl c							; Carry flag = bit 6 of data byte - is it 1?					;4b9c	cb 11 	. . 
	jp nc,.writeBit6_0				; no - write cell with data bit = 0								;4b9e	d2 ac 4b 	. . K 
.writeBit6_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;4ba1	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;4ba3	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;4ba5	57 	W 
	dec hl							; delay 6 cycles												;4ba6	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;4ba7	d3 10 	. . 
	jp .contBit6					; continue with next bit 5										;4ba9	c3 b7 4b 	. . K 
.writeBit6_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;4bac	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;4bae	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;4bb0	57 	W 
	dec hl							; delay 6 cycles												;4bb1	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;4bb2	d3 10 	. . 
	jp .contBit6					; continue with next bit 5										;4bb4	c3 b7 4b 	. . K 
.contBit6:
	inc hl							; delay 6 cycles												;4bb7	23 	# 
	jp .delayBit6					; delay 10 cycles												;4bb8	c3 bb 4b 	. . K 
.delayBit6:
	jp .writeBit5Cell				; delay 10 cycles												;4bbb	c3 be 4b 	. . K 
.writeBit5Cell:
; -- write bit 5 of data byte	
	in a,(FLPOOL)					; send clock to drive controller								;4bbe	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;4bc0	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;4bc2	aa 	. 
; -- set CY flag to bit 5 of data byte
	rl c							; Carry flag = bit 5 of data byte - is it 1?					;4bc3	cb 11 	. . 
	jp nc,.writeBit5_0				; no - write cell with data bit = 0								;4bc5	d2 d3 4b 	. . K 
.writeBit5_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;4bc8	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;4bca	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;4bcc	57 	W 
	dec hl							; delay 6 cycles												;4bcd	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;4bce	d3 10 	. . 
	jp .contBit5					; continue with next bit 4										;4bd0	c3 de 4b 	. . K 
.writeBit5_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;4bd3	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;4bd5	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;4bd7	57 	W 
	dec hl							; delay 6 cycles												;4bd8	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;4bd9	d3 10 	. . 
	jp .contBit5					; continue with next bit 4										;4bdb	c3 de 4b 	. . K 
.contBit5:
	inc hl							; delay 6 cycles												;4bde	23 	# 
	jp .delayBit5					; delay 10 cycles												;4bdf	c3 e2 4b 	. . K 
.delayBit5:
	jp .writeBit4Cell				; delay 10 cycles												;4be2	c3 e5 4b 	. . K 

.writeBit4Cell:
; -- write bit 4 of data byte	
	in a,(FLPOOL)					; send clock to drive controller								;4be5	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;4be7	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;4be9	aa 	. 
; -- set CY flag to bit 4 of data byte
	rl c							; Carry flag = bit 4 of data byte - is it 1?					;4bea	cb 11 	. . 
	jp nc,.writeBit4_0				; no - write cell with data bit = 0								;4bec	d2 fa 4b 	. . K 
.writeBit4_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;4bef	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;4bf1	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;4bf3	57 	W 
	dec hl							; delay 6 cycles												;4bf4	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;4bf5	d3 10 	. . 
	jp .contBit4					; continue with next bit 3										;4bf7	c3 05 4c 	. . L 
.writeBit4_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;4bfa	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;4bfc	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;4bfe	57 	W 
	dec hl							; delay 6 cycles												;4bff	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;4c00	d3 10 	. . 
	jp .contBit4					; continue with next bit 3										;4c02	c3 05 4c 	. . L 
.contBit4:
	inc hl							; delay 6 cycles												;4c05	23 	# 
	jp .delayBit4					; delay 10 cycles												;4c06	c3 09 4c 	. . L 
.delayBit4:
	jp .writeBit3Cell				; delay 10 cycles												;4c09	c3 0c 4c 	. . L 

.writeBit3Cell:
; -- write bit 3 of data byte	
	in a,(FLPOOL)					; send clock to drive controller								;4c0c	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;4c0e	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;4c10	aa 	. 
; -- set CY flag to bit 3 of data byte
	rl c							; Carry flag = bit 3 of data byte - is it 1?					;4c11	cb 11 	. . 
	jp nc,.writeBit3_0				; no - write cell with data bit = 0								;4c13	d2 21 4c 	. ! L 
.writeBit3_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;4c16	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;4c18	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;4c1a	57 	W 
	dec hl							; delay 6 cycles												;4c1b	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;4c1c	d3 10 	. . 
	jp .contBit3					; continue with next bit 2										;4c1e	c3 2c 4c 	. , L 
.writeBit3_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;4c21	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;4c23	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;4c25	57 	W 
	dec hl							; delay 6 cycles												;4c26	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;4c27	d3 10 	. . 
	jp .contBit3					; continue with next bit 2										;4c29	c3 2c 4c 	. , L 
.contBit3:
	inc hl							; delay 6 cycles												;4c2c	23 	# 
	jp .delayBit3					; delay 10 cycles												;4c2d	c3 30 4c 	. 0 L 
.delayBit3:
	jp .writeBit2Cell				; delay 10 cycles												;4c30	c3 33 4c 	. 3 L 

.writeBit2Cell:
; -- write bit 2 of data byte	
	in a,(FLPOOL)					; send clock to drive controller								;4c33	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;4c35	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;4c37	aa 	. 
; -- set CY flag to bit 2 of data byte
	rl c							; Carry flag = bit 2 of data byte - is it 1?					;4c38	cb 11 	. . 
	jp nc,.writeBit2_0				; no - write cell with data bit = 0								;4c3a	d2 48 4c 	. H L 
.writeBit2_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;4c3d	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;4c3f	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;4c41	57 	W 
	dec hl							; delay 6 cycles												;4c42	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;4c43	d3 10 	. . 
	jp .contBit2					; continue with next bit 1										;4c45	c3 53 4c 	. S L 
.writeBit2_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;4c48	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;4c4a	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;4c4c	57 	W 
	dec hl							; delay 6 cycles												;4c4d	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;4c4e	d3 10 	. . 
	jp .contBit2					; continue with next bit 1										;4c50	c3 53 4c 	. S L 
.contBit2:
	inc hl							; delay 6 cycles												;4c53	23 	# 
	jp .delayBit2					; delay 10 cycles												;4c54	c3 57 4c 	. W L 
.delayBit2:
	jp .writeBit1Cell				; continue 														;4c57	c3 5a 4c 	. Z L 

.writeBit1Cell:
; -- write bit 1 of data byte	
	in a,(FLPOOL)					; send clock to drive controller								;4c5a	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;4c5c	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;4c5e	aa 	. 
; -- set CY flag to bit 1 of data byte
	rl c							; Carry flag = bit 1 of data byte - is it 1?					;4c5f	cb 11 	. . 
	jp nc,.writeBit1_0				; no - write cell with data bit = 0								;4c61	d2 6f 4c 	. o L 
.writeBit1_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;4c64	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;4c66	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;4c68	57 	W 
	dec hl							; delay 6 cycles												;4c69	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;4c6a	d3 10 	. . 
	jp .contBit1					; continue with next bit 0										;4c6c	c3 7a 4c 	. z L 
.writeBit1_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;4c6f	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;4c71	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;4c73	57 	W 
	dec hl							; delay 6 cycles												;4c74	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;4c75	d3 10 	. . 
	jp .contBit1					; continue with next bit 0										;4c77	c3 7a 4c 	. z L 
.contBit1:
	inc hl							; delay 6 cycles												;4c7a	23 	# 
	jp .delayBit1					; delay 10 cycles												;4c7b	c3 7e 4c 	. ~ L 
.delayBit1:
	jp .writeBit0Cell				; delay 10 cycles												;4c7e	c3 81 4c 	. . L 

.writeBit0Cell:
; -- write bit 0 of data byte	
	in a,(FLPOOL)					; send clock to drive controller								;4c81	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;4c83	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;4c85	aa 	. 
; -- set CY flag to bit 0 of data byte
	rl c							; Carry flag = bit 0 of data byte - is it 1?					;4c86	cb 11 	. . 
	jp nc,.writeBit0_0				; no - write cell with data bit = 0								;4c88	d2 96 4c 	. . L 
.writeBit0_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;4c8b	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;4c8d	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;4c8f	57 	W 
	dec hl							; delay 6 cycles												;4c90	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;4c91	d3 10 	. . 
	jp .nextByte					; continue with next byte										;4c93	c3 a1 4c 	. . L 
.writeBit0_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;4c96	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;4c98	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;4c9a	57 	W 
	dec hl							; delay 6 cycles												;4c9b	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;4c9c	d3 10 	. . 
	jp .nextByte					; continue with next byte										;4c9e	c3 a1 4c 	. . L 

.nextByte:
	inc hl							; hl was decremented previously									;4ca1	23 	# 
	inc hl							; hl - address of next byte in buffer							;4ca2	23 	# 
	nop								; delay 4 cycles												;4ca3	00 	. 
	dec b							; decrement bytes-to-send counter								;4ca4	05 	. 
	jp nz,DI_WriteByte				; continue to write all 154 bytes do Disk						;4ca5	c2 71 4b 	. q K 


; -- update FLCtrl shadow
	ld (iy+LTHCPY),d				; store value as last sent to FLCtrl							;4ca8	fd 72 33 	. r 3 

; -- update next Sector Number and calculate checksum 
	exx								; restore hl,de,bc -> Trk#, Sect#, TSCRC						;4cab	d9 	. 
	ld a,(ix+1)						; a - next Sector Number										;4cac	dd 7e 01 	. ~ . 
	inc ix							; increment ix ready for next round								;4caf	dd 23 	. # 
	ld (de),a						; set Sector Number	to next value from inteleave sequence		;4cb1	12 	. 
	add a,(hl)						; add Track number 												;4cb2	86 	. 
	ld (bc),a						; set as checksum value											;4cb3	02 	. 
	ld a,(de)						; a - sector number to check									;4cb4	1a 	. 
	exx								; exchange hl,de,bc with alt registers							;4cb5	d9 	. 
	cp $ff							; check if all sectors written for this track 					;4cb6	fe ff 	. . 
	jp nz,DI_WriteSector			; no - write next Sector										;4cb8	c2 66 4b 	. f K 

; -- next Track
	exx								; restore hl,de,bc -> Trk#, Sect#, TSCRC						;4cbb	d9 	. 
	xor a							; a - sector number = 0											;4cbc	af 	. 
	ld (de),a						; set Sector Number to 0										;4cbd	12 	. 
	ld a,(hl)						; a - current Track number										;4cbe	7e 	~ 
	inc a							; increment track												;4cbf	3c 	< 
	ld (hl),a						; set new track number											;4cc0	77 	w 
	ld (bc),a						; set as checksum (valid because Sector Number = 0)				;4cc1	02 	. 
	exx								; exchange hl,de,bc with alt registers							;4cc2	d9 	. 
	cp 40							; check if all 40 tracks written								;4cc3	fe 28 	. ( 
	jp z,DI_VerifyDisk				; yes - verify written disk										;4cc5	ca da 4c 	. . L 

; -- turn off Write Request
	ld a,(iy+LTHCPY)				; a - FLCtrl value from shadow register							;4cc8	fd 7e 33 	. ~ 3 
	or FL_WRITE_REQ					; turn off Write Request										;4ccb	f6 40 	. @ 
	ld (iy+LTHCPY),a				; store FLCtrl to shadow register								;4ccd	fd 77 33 	. w 3 
	out (FLCTRL),a					; set Flopy Control byte										;4cd0	d3 10 	. . 

; -- advance to next track
	ld b,1							; 1 track to step in											;4cd2	06 01 	. . 
	call STPIN						; move Read/Write Head in drive									;4cd4	cd b3 5d 	. . ] 
	jp DI_WriteTrack				; write next track												;4cd7	c3 48 4b 	. H K 


DI_VerifyDisk:
; -- turn off Write Request
	ld a,(iy+LTHCPY)				; a - FLCtrl value												;4cda	fd 7e 33 	. ~ 3 
	or FL_WRITE_REQ					; turn off Write Request										;4cdd	f6 40 	. @ 
	ld (iy+LTHCPY),a				; store FLCtrl to shadow register								;4cdf	fd 77 33 	. w 3 
	out (FLCTRL),a					; set Flopy Control byte										;4ce2	d3 10 	. . 

; -- move drive Head to track 0, sector 0
	ld b,39							; 39 tracks to step out											;4ce4	06 27 	. ' 
	call STPOUT						; move Read/Write Head in drive									;4ce6	cd e6 5d 	. . ] 
	ld (iy+TRCK),0					; set Track Number to 0											;4ce9	fd 36 12 00 	. 6 . . 
	ld (iy+SCTR),0					; set Sector Number to 0										;4ced	fd 36 11 00 	. 6 . . 

DI_VerifyTrack:
	ld ix,SectorsSequence			; ix - table of Sectors on Track interlave sequence				;4cf1	dd 21 48 4d 	. ! H M 

DI_VerifySector:
; -- try read IDAM for given Track and Sector (only IDAM start, TrackNo, SectorNo and verify Checksum of those two)
	call IDAM						; Read identification address mark (IDAM) 						;4cf5	cd ed 52 	. . R 
	jr nz,DI_ExitError				; jump if Error	09 - SECTOR NOT FOUND							;4cf8	20 2c 	  , 

; -- sector found
	ld a,(ix+1)						; a - next Sector Number										;4cfa	dd 7e 01 	. ~ . 
	inc ix							; increment ix ready for next round								;4cfd	dd 23 	. # 
	ld (iy+SCTR),a					; set Sector Number	to next seq value							;4cff	fd 77 11 	. w . 
	cp $ff							; check if all sectors for this track 							;4d02	fe ff 	. . 
	jr nz,DI_VerifySector			; no - read next Sector											;4d04	20 ef 	  . 
; -- next track
	xor a							; sector number 0												;4d06	af 	. 
	ld (iy+SCTR),a					; set Sector Number to 0										;4d07	fd 77 11 	. w . 
	ld a,(iy+TRCK)					; a - current Track number										;4d0a	fd 7e 12 	. ~ . 
	inc a							; increment track												;4d0d	3c 	< 
	ld (iy+TRCK),a					; set next track number											;4d0e	fd 77 12 	. w . 
	cp 40							; check if all 40 tracks written								;4d11	fe 28 	. ( 
	jr z,DI_ExitOK					; yes - exit with no error										;4d13	28 07 	( . 
; -- more tracks to verify
	ld b,1							; 1 track to step in											;4d15	06 01 	. . 
	call STPIN						; move R/W Head to next track									;4d17	cd b3 5d 	. . ] 
	jr DI_VerifyTrack				; verify next track												;4d1a	18 d5 	. . 

; -- all 40 tracks verified
DI_ExitOK:
; -- move Head back on Track 00
	ld b,39							; 39 tracks to Step Out											;4d1c	06 27 	. ' 
	call STPOUT						; Track step out												;4d1e	cd e6 5d 	. . ] 
	call PWROFF						; Disk power OFF												;4d21	cd 37 5e 	. 7 ^ 
	pop hl							; restore hl 													;4d24	e1 	. 
	ret								; ------------- End of Proc -----------------------------------	;4d25	c9 	. 
DI_ExitError:
	cp 17							; is it Error 17 (BREAK)										;4d26	fe 11 	. . 
	jp z,ERROR						; yes - jump to Error handling routine							;4d28	ca 3d 42 	. = B 
	ld a,6							; no - set Error 6 (DISK I/O ERROR)								;4d2b	3e 06 	> . 
	jp ERROR						; jump to Error handling routine ------------------------------ ;4d2d	c3 3d 42 	. = B 

SecHeaderInitData:
	db $80,$80,$80,$80,$80,$80,$00	; GAP 1 bytes													;4d30	80 80 80 80 80 80 00 	. 
	db $fe,$e7,$18,$c3				; IDAM signature 												;4d37	fe e7 18 c3 	. . 
	db $00							; Track number													;4d3b	00 	. 
	db $00							; Sector number													;4d3c	00 	. 
	db $00							; Header checksum												;4d3d	00 	. 

SectorGAP2Data:
	db $80,$80,$80,$80,$80,$00		; GAP 2 bytes													;4d3e	80 80 80 80 80 00 	. 
	db $c3,$18,$e7,$fe				; IDAM (reversed) signature										;4d44	c3 18 e7 fe	. . . 

SectorsSequence:
	db 0,11,6, 1,12,7, 2,13,8, 3,14,9, 4,15,10, 5		;4d48	00 0b 06 01 0c 07 02 0d 08 03 0e 09 04 0f 0a 05 	. 
	db $ff												;4d58	ff 	. 



;***************************************************************************************************
; DOS Command DRIVE
; Syntax: DRIVE number
; --------------------
; Activate Drive 1 or Drive 2. All DOS operations will be performed on Active Drive.
; Only '1' or '2' is accepted as Drive number  
DCmdDRIVE:
; -- parse argument - drive number 
	call SysEvalByteExpr			; a - parsed integer value										;4d59	cd 1c 2b 	. . + 
	or a							; is it 0? (invalid Drive number)								;4d5c	b7 	. 
	jp z,SysErrRaiseFuncCode		; yes - Raise BASIC FUNCTION CODE Error							;4d5d	ca 4a 1e 	. J . 
	cp 3							; is it 3 or greater? (invalid Drive number)					;4d60	fe 03 	. . 
	jp nc,SysErrRaiseFuncCode		; yes - Raise BASIC FUNCTION CODE Error							;4d62	d2 4a 1e 	. J . 


;***************************************************************************************************
; Set selected Drive (1 or 2)
; IN: a - drive to select 
SelectDriveNo:
	cp 1							; is it Drive 1 to select?										;4d65	fe 01 	. . 
	jr nz,.selectDrive2				; no - set Drive 2 selected										;4d67	20 05 	  . 
	ld (iy+DK),$10					; set Drive 1 selected 											;4d69	fd 36 0b 10 	. 6 . . 
	ret								; ---------------------- End of Proc --------------------------	;4d6d	c9 	. 
.selectDrive2:
	ld (iy+DK),$80					; set Drive 2 selected 											;4d6e	fd 36 0b 80 	. 6 . . 
	ret								; ---------------------- End of Proc --------------------------	;4d72	c9 	. 


;***************************************************************************************************
; DOS Command IN#
; Syntax: IN# "filaname", var1, var2, ...
; ----------------------------------------
; Load data from file specified by filename (which has the file type code "D") into specified variables.
; File must be previously opened by 'OPEN' command. Variables var1, var2, ... are BASIC variable names.
; Variables can be string or numeric and must match types saved by PR# command.
; Filename may have no more than 8 characters
; NOTE: This command must always be used from inside BASIC program. 
DCmdIN#:
; -- throw ILLEGAL DIRECT Error if current BASIC line <> FFFF
	call SysCheckIllegalDirect		; verify command used from BASIC program 						;4d73	cd 28 28 	. ( ( 

; -- parse first argument - filename
	call ParseFilename				; Verify syntax and copy filename to DOS Filename Buffer		;4d76	cd 7b 52 	. { R 
	or a							; was any Error?												;4d79	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine							;4d7a	c2 3d 42 	. = B 

; -- parse next char - must be ','
	rst 8							; verify this char is ',' (comma) and point hl to next			;4d7d	cf 	. 
	defb ','						; expected char													;4d7e	2c 	, 
	push hl							; save hl - next char in BASIC program							;4d7f	e5 	. 

; -- get File Control Block used to open this file
	call FindFCBForOpen				; Find FCB Block to use or get one if file already opened		;4d80	cd 5e 47 	. ^ G 
	cp 08							; was it Error 08   FILE ALREADY OPEN (means OK)?				;4d83	fe 08 	. . 
	ld a,05							; a - Error 05   FILE NOT OPEN for return						;4d85	3e 05 	> . 
	jp nz,ERROR						; no (was other error) go to Error handling routine				;4d87	c2 3d 42 	. = B 

; -- check if file is opened for read
	inc de							; de - address of Accress field in FCB							;4d8a	13 	. 
	ld a,(de)						; a - Open Access mode (read/write)								;4d8b	1a 	. 
	or a							; is it 0 (read)?												;4d8c	b7 	. 
	ld a,15							; a - Error 15   ILLEGAL READ									;4d8d	3e 0f 	> . 
	jp nz,ERROR						; no - go to Error handling routine	---------------------------	;4d8f	c2 3d 42 	. = B 

; -- check if data from file already loaded into buffer
	dec de							; de - address of Open flag in FCB								;4d92	1b 	. 
	ld a,(de)						; a - open flag (file active/inactive)							;4d93	1a 	. 
	cp 2							; is it active (sector already loaded to buffer)?				;4d94	fe 02 	. . 
	jr z,.readyToRead				; yes - skip loading sector into buffer							;4d96	28 2b 	( + 

; -- flush data from buffers to disk if needed
	call FlushSectorData			; Flush Sector Data to disk from both FCBs 						;4d98	cd 7d 4f 	. } O 

; -- set open flag as file opened and active
	ld a,2							; a - open flag "active" value									;4d9b	3e 02 	> . 
	ld (de),a						; set as Open flag in FCB										;4d9d	12 	. 

; -- set Track and Sector Number to read
	ex de,hl						; hl - address of FCB											;4d9e	eb 	. 
	ld de,10						; de - offset to Track Number (TRK#) field in FCB				;4d9f	11 0a 00 	. . . 
	add hl,de						; hl - address of Track Number (TRK#) field in FCB				;4da2	19 	. 
	ld a,(hl)						; a - Track Number from FCB										;4da3	7e 	~ 
	inc hl							; hl - address of Sector Number (SCTR#) field in FCB			;4da4	23 	# 
	ld (iy+TRCK),a					; set as Track Number to read									;4da5	fd 77 12 	. w . 
	ld a,(hl)						; a - Sector Number from FCB									;4da8	7e 	~ 
	ld (iy+SCTR),a					; set as Sector Number to read									;4da9	fd 77 11 	. w . 

; -- disable interrupt and read Sector into buffer
	di								; disable interrupts											;4dac	f3 	. 

; -- turn on Disk Drive and wait 50 ms
	call PWRON						; Disk power ON													;4dad	cd 26 5e 	. & ^ 
	push bc							; save bc														;4db0	c5 	. 
	ld bc,50						; bc - number of miliseconds to delay							;4db1	01 32 00 	. 2 . 
	call DLY						; delay 50 ms													;4db4	cd a3 5d 	. . ] 
	pop bc							; restore bc													;4db7	c1 	. 

; -- read Sector
	call READ						; Read a sector from disk										;4db8	cd 22 5a 	. " Z 
	or a							; was any error?												;4dbb	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4dbc	c2 3d 42 	. = B 

; -- enable interrupts and turn Disk Power Off
	ei								; enable interrupts												;4dbf	fb 	. 
	call PWROFF						; Disk power OFF												;4dc0	cd 37 5e 	. 7 ^ 


.readyToRead:
	ld b,250						; b - max length of string to read from disk 					;4dc3	06 fa 	. . 
	ld hl,(SysBASICLineBufPtr)		; hl - address of BASIC Line buffer								;4dc5	2a a7 78 	* . x 
.nextChar:
	call .getCharFromFile			; read char from file											;4dc8	cd d6 4d 	. . M 
	ld (hl),a						; store char into BASIC line buffer								;4dcb	77 	w 
	inc hl							; hl - address in BASIC line Buffer for next char				;4dcc	23 	# 
	cp CR							; is it end of data ?		 									;4dcd	fe 0d 	. . 
	jr z,.evalExprToVariable		; yes - terminate string and convert to value via BASIC proc	;4dcf	28 02 	( . 
	djnz .nextChar					; read chars until CR or max length ---------------------------	;4dd1	10 f5 	. . 

.evalExprToVariable:
	jp SysExecINPUTProc				; Execute part of BASIC INPUT cmd to evaluate Variable value	;4dd3	c3 bd 21 	. . ! 


.getCharFromFile:
; -- save registers
	push hl							; save hl														;4dd6	e5 	. 
	push de							; save de														;4dd7	d5 	. 
	push bc							; save bc														;4dd8	c5 	. 

; -- get File Control Block
	call FindFCBForOpen				; Find FCB Block used for this file 							;4dd9	cd 5e 47 	. ^ G 

; -- get index of current byte in sector
	ld hl,12						; hl - offset to Byte-in-Sector index (PTR) in FCB				;4ddc	21 0c 00 	! . . 
	ex de,hl						; hl - address of FCB, de - offset to PTR						;4ddf	eb 	. 
	add hl,de						; hl - address of Byte-in-Sector index (PTR) in FCB				;4de0	19 	. 
	ld a,(hl)						; a - index to current byte in sector							;4de1	7e 	~ 

; -- calculate absolute addres of byte
	ex de,hl						; de - address of Byte-in-Sector index (PTR) in FCB				;4de2	eb 	. 
	ld l,(iy+DBFR)					; hl - address of buffer with Sector data						;4de3	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;4de6	fd 66 32 	. f 2 
	add a,l							; add index to LSB of buffer addres								;4de9	85 	. 
	ld l,a							; store back LSB												;4dea	6f 	o 
	ld a,0							; a - 0 (MSB of index)											;4deb	3e 00 	> . 
	adc a,h							; add Carry to MSB of buffer address							;4ded	8c 	. 
	ld h,a							; store back MSB												;4dee	67 	g 

; -- get byte - check if end of data (0)
	ld a,(hl)						; a - data byte from file										;4def	7e 	~ 
	or a							; is it 0 (end of data)?										;4df0	b7 	. 
	jr nz,.continue					; no - advance FCB state to read next char						;4df1	20 04 	  . 
	ld c,CR							; c - End of Line char as result								;4df3	0e 0d 	. . 
	jr .returnByte					; return CR char as end of data 								;4df5	18 3b 	. ; 

.continue:
	ld c,a							; c - data byte from file										;4df7	4f 	O 
; -- increment byte-in-sector index 
	ld a,(de)						; a - index														;4df8	1a 	. 
	inc a							; increment by 1												;4df9	3c 	< 
	ld (de),a						; store back to PTR field in FCB								;4dfa	12 	. 
; -- check if all 126 bytes from sector consumed
	cp 126							; is it end of sector data?										;4dfb	fe 7e 	. ~ 
	jr nz,.returnByte				; no - return byte saved in c									;4dfd	20 33 	  3 

; -- all sector data consumed - need to read next sector of file
	xor a							; a - byte in sector index = 0									;4dff	af 	. 
	ld (de),a						; update new PTR value in FCB									;4e00	12 	. 

; -- determine next sector of file
	ld l,(iy+DBFR)					; hl - address of buffer with current Sector data				;4e01	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;4e04	fd 66 32 	. f 2 
	push de							; save de - address of PTR field in FCB							;4e07	d5 	. 
	ld de,126						; de - offset in sector to next Track Number					;4e08	11 7e 00 	. ~ . 
	add hl,de						; hl - address of next Track Number								;4e0b	19 	. 
	pop de							; restore de - address of PTR field in FCB						;4e0c	d1 	. 
	ld a,(hl)						; a - next Track Number											;4e0d	7e 	~ 
	or a							; is it 0? (no more sectors in this file)?						;4e0e	b7 	. 
	jr z,.returnLastByte			; yes - set PTR to 127 and return (end of data)					;4e0f	28 26 	( & 

; -- we can read 1 more sector - setup DOS structure and update FCB
	ld (iy+TRCK),a					; set Track Number in DOS structure								;4e11	fd 77 12 	. w . 
	inc hl							; hl - address of byte with next Sector Number					;4e14	23 	# 
	ld a,(hl)						; a - next Sector Number										;4e15	7e 	~ 
	ld (iy+SCTR),a					; set Sector Number in DOS structure							;4e16	fd 77 11 	. w . 

; -- disable interrupt and read Sector from Disk into buffer
	di								; disable interrupts											;4e19	f3 	. 

; -- turn disk power ON and wait 50 ms
	call PWRON						; Disk power ON													;4e1a	cd 26 5e 	. & ^ 
	push bc							; save bc														;4e1d	c5 	. 
	ld bc,50						; bc - number of miliseconds to delay							;4e1e	01 32 00 	. 2 . 
	call DLY						; delay 50 ms 													;4e21	cd a3 5d 	. . ] 
	pop bc							; restore bc 													;4e24	c1 	. 

; -- read Sector from disk
	push bc							; save bc 														;4e25	c5 	. 
	call READ						; Read a sector from disk										;4e26	cd 22 5a 	. " Z 
	pop bc							; restore bc													;4e29	c1 	. 
	or a							; was any error?												;4e2a	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4e2b	c2 3d 42 	. = B 

; -- turn disk power off and enable interrupts
	call PWROFF						; Disk power OFF												;4e2e	cd 37 5e 	. 7 ^ 
	ei								; enable interrupts												;4e31	fb 	. 

.returnByte:
	ld a,c							; a - byte from file											;4e32	79 	y 
; -- restore registers
	pop bc							; restore bc													;4e33	c1 	. 
	pop de							; restore de													;4e34	d1 	. 
	pop hl							; restore hl													;4e35	e1 	. 
	ret								; ----------------------- End of Proc -------------------------	;4e36	c9 	. 

.returnLastByte:
; -- set Byte-in-sector index to 127 - next read will be 0 (since next Track is 0)
	ld a,127						; a - index 127 (pointing to 0)									;4e37	3e 7f 	>  
	ld (de),a						; set byte-in-sector index (PTR) field in FCB					;4e39	12 	. 
	jr .returnByte					; return last byte -------------------------------------------- ;4e3a	18 f6 	. . 


;***************************************************************************************************
; DOS Command PR#
; Syntax: PR# "filaname", D1, D2, ...
; -----------------------------------
; Send data to file specified by filename (which has the file type code "D") and was previously 
; opened by 'OPEN' command. Data D1, D2, ... are data to be saved and can be string or numeric.
; Filename may have no more than 8 characters
; NOTE: This command must always be used from inside BASIC program. 
DCmdPR#:
; -- throw ILLEGAL DIRECT Error if current BASIC line <> FFFF
	call SysCheckIllegalDirect		; verify command used from BASIC program 						;4e3c	cd 28 28 	. ( ( 

; -- parse first argument - filename
	call ParseFilename				; Verify syntax and copy filename to DOS Filename Buffer		;4e3f	cd 7b 52 	. { R 
	or a							; was any Error?												;4e42	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4e43	c2 3d 42 	. = B 

; -- get File Control Block used to open this file
	push hl							; save hl - address of next char in BASIC expression			;4e46	e5 	. 
	call FindFCBForOpen				; Find FCB Block to use or get one if file already opened		;4e47	cd 5e 47 	. ^ G 
	cp 08							; was it Error 08   FILE ALREADY OPEN (means OK)?				;4e4a	fe 08 	. . 
	ld a,05							; a - Error 05   FILE NOT OPEN for return						;4e4c	3e 05 	> . 
	jp nz,ERROR						; no (was other error) go to Error handling routine				;4e4e	c2 3d 42 	. = B 
	pop hl							; restore hl - address of next char in BASIC expression			;4e51	e1 	. 

; -- parse next char - must be ','
	rst 8							; verify this char is ',' (commx) and point hl to next			;4e52	cf 	. 
	defb ','						; expected char													;4e53	2c 	, 

.nextExpression:
	dec hl							; hl - addres before variable/value expression 					;4e54	2b 	+ 
	rst $10							; call system NextToken routine - check expression				;4e55	d7 	. 
	call z,.writeCR					; if no more expressions - write CR to file 					;4e56	cc 84 4e 	. . N 
.nextOrExit:
	ret z							; if no more expression ------- End of Proc ------------------- ;4e59	c8 	. 

; -- check if next char in statement is separator
	push hl							; save hl - address of next BASIC char							;4e5a	e5 	. 
	cp ','							; is it ',' (variable/value separator)?							;4e5b	fe 2c 	. , 
	jp z,.writeComma				; yes - write ',' char to data file continue with next char		;4e5d	ca 8b 4e 	. . N 
	cp ':'							; is it ':' (end of this PR# command)?							;4e60	fe 3a 	. : 
	jr z,.parseNextChar				; yes - dont write anything to file - parse next char			;4e62	28 2b 	( + 
	pop bc							; restore bc - address of next BASIC char						;4e64	c1 	. 

; -- calculate value from given BASIC expression
	call SysEvalBasicExpr			; evaluate BASIC expression and place result in ACC				;4e65	cd 37 23 	. 7 # 
; -- test variable type stored in ACC 
	push hl							; save hl - address of next BASIC char							;4e68	e5 	. 
	rst $20							; test type of variable in ACC (NTF)							;4e69	e7 	. 
	jr z,.writeStringFromACC		; jump if it is STRING variable	(write to file as it is)		;4e6a	28 12 	( . 

; -- numeric variable - convert to string
	call SysNumToStr				; convert numeric value from ACC to String (hl points to start)	;4e6c	cd bd 0f 	. . . 
	call SysStrToACC				; Create String Vector from (hl) and store in ACC				;4e6f	cd 65 28 	. e ( 
	ld hl,(SYS_ACC)					; hl - string value from BASIC Accumulator	(ACC)				;4e72	2a 21 79 	* ! y 
	call WriteStrToDataFile			; write string from ACC to data file							;4e75	cd 92 4e 	. . N 
	ld a,' '						; a - space char												;4e78	3e 20 	>   
	call WriteCharToDataFile		; write ' ' to file												;4e7a	cd a2 4e 	. . N 
	or a							; always non-zero to skip next WriteStrToDataFile call			;4e7d	b7 	. 
.writeStringFromACC:
	call z,WriteStrToDataFile		; write string to file 											;4e7e	cc 92 4e 	. . N 
	pop hl							; restore hl - address of next BASIC char						;4e81	e1 	. 
	jr .nextExpression				; check next expression to write								;4e82	18 d0 	. . 


.writeCR:
	ld a,CR							; a - CR char (end of record)									;4e84	3e 0d 	> . 
	call WriteCharToDataFile		; write CR do file												;4e86	cd a2 4e 	. . N 
	xor a							; a = 0 (end of BASIC statement/line) 							;4e89	af 	. 
	ret								; ---------------- End of Proc --------------------------------	;4e8a	c9 	. 


.writeComma:
	call WriteCharToDataFile		; write char to file											;4e8b	cd a2 4e 	. . N 
	pop hl							; restore hl - address of next BASIC char						;4e8e	e1 	. 
.parseNextChar:
	rst $10							; call system NextToken routine - check expression				;4e8f	d7 	. 
	jr .nextOrExit					; continure to write next expressions or exit if no more		;4e90	18 c7 	. . 


;***************************************************************************************************
; Write String to Data File
; IN: ACC - string variable to write
WriteStrToDataFile:
; -- get VARPTR of string stored in ACC
	call SysGetStrVarPtr			; get VARPTR of string stored in ACC							;4e92	cd da 29 	. . ) 
; -- get string address and length
	call SysStrVarToBCD				; Copy String Variable to BCD (BC=chars address, D=length)		;4e95	cd c4 09 	. . . 
	inc d							; preincrement char-to-write counter							;4e98	14 	. 
.next:
	dec d							; decrement chars-to-write counter - all was written?			;4e99	15 	. 
	ret z							; yes -------------------- End of Proc ------------------------	;4e9a	c8 	. 
; -- write one char to data file
	ld a,(bc)						; a - next char of string  to write								;4e9b	0a 	. 
	call WriteCharToDataFile		; write char to file											;4e9c	cd a2 4e 	. . N 
	inc bc							; bc - address of next char										;4e9f	03 	. 
	jr .next						; write next char if any left ---------------------------------	;4ea0	18 f7 	. . 
    

;***************************************************************************************************
; Write Char to Data File
; IN: a - char to write
WriteCharToDataFile:
	push hl							; save hl														;4ea2	e5 	. 
	push de							; save de														;4ea3	d5 	. 
	push bc							; save bc														;4ea4	c5 	. 
	push af							; save af														;4ea5	f5 	. 

; -- get File Control Block used for this file
	call FindFCBForOpen				; Find FCB Block to use or get one if file already opened		;4ea6	cd 5e 47 	. ^ G 
	ex de,hl						; hl - address of FCB											;4ea9	eb 	. 

; -- throw Error 16 ILLEGAL WRITE if file is open for read 
	inc hl							; hl - address of Access (read/write) field of FCB 				;4eaa	23 	# 
	ld a,(hl)						; a - Access mode used 											;4eab	7e 	~ 
	or a							; is it 0 (read)?												;4eac	b7 	. 
	ld a,16							; a - Error 16   ILLEGAL WRITE									;4ead	3e 10 	> . 
	jp z,ERROR						; yes - go to Error handling routine --------------------------	;4eaf	ca 3d 42 	. = B 

; -- 
	dec hl							; hl - address of Open flag in FCB								;4eb2	2b 	+ 
	ld a,(hl)						; a - Open flag													;4eb3	7e 	~ 
	cp 2							; is it 2? (open and active - sector data in buffer)			;4eb4	fe 02 	. . 
	jr z,.writeByte					; yes - skip read sector into buffer							;4eb6	28 2c 	( , 

; -- flush data from buffers to disk before load new sector
	call FlushSectorData			; Flush Sector Data to disk from both FCBs 						;4eb8	cd 7d 4f 	. } O 

; -- set Track and Sector Number to read
	ld de,10						; de - offset to Track Number in FCB							;4ebb	11 0a 00 	. . . 
	add hl,de						; hl - address of Track Number in FCB							;4ebe	19 	. 
	ld a,(hl)						; a - Track Number from FCB										;4ebf	7e 	~ 
	inc hl							; hl - address of Sector Number in FCB							;4ec0	23 	# 
	ld (iy+TRCK),a					; set Track Number of Sector to read							;4ec1	fd 77 12 	. w . 
	ld a,(hl)						; a - Sector Number from FCB									;4ec4	7e 	~ 
	inc hl							; hl - address of Index (PTR) field in FCB						;4ec5	23 	# 
	ld (iy+SCTR),a					; set Sector Number of Sectr to read							;4ec6	fd 77 11 	. w . 

; -- disable interrupt and read data from sector into buffer
	di								; disable interrupts											;4ec9	f3 	. 

; -- turn on Disk Drive 
	call PWRON						; Disk power ON													;4eca	cd 26 5e 	. & ^ 

; -- check if Disk is not Write-Protected
	in a,(FLWRPROT)					; a - read Write Protected flag from FDC						;4ecd	db 13 	. . 
	or a							; is bit 7 set? (write protected)								;4ecf	b7 	. 
	ld a,04							; a - Error 04 - DISK WRITE PROTECTED							;4ed0	3e 04 	> . 
	jp m,ERROR						; yes - go to Error handling routine --------------------------	;4ed2	fa 3d 42 	. = B 

; -- read data from sector
	push hl							; save hl - address of Index (PTR) field in FCB					;4ed5	e5 	. 
	call READ						; Read a sector from disk										;4ed6	cd 22 5a 	. " Z 
	or a							; was any error?												;4ed9	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4eda	c2 3d 42 	. = B 

; -- update FCB Open flag - sector data in buffer
	pop hl							; restore hl - address of Index (PTR) field in FCB				;4edd	e1 	. 
	ld de,-12						; de - offset to Open flag in FCB								;4ede	11 f4 ff 	. . . 
	add hl,de						; hl - address of Open flag in FCB								;4ee1	19 	. 
	ld (hl),2						; set Open flag - file opened and active						;4ee2	36 02 	6 . 

.writeByte:
;-- increment byte-in-sector index (PTR))
	ld de,12						; de - offset to Index (PTR) field in FCB						;4ee4	11 0c 00 	. . . 
	add hl,de						; de - address of Index (PTR) field in FCB						;4ee7	19 	. 
	ld e,(hl)						; e - index of first not used byte in Sector 					;4ee8	5e 	^ 
	inc (hl)						; increment index (for next use)								;4ee9	34 	4 
	ld d,0							; de - offset to first not used byte in Sector					;4eea	16 00 	. . 

; -- store given byte into sector buffer
	ld l,(iy+DBFR)					; hl - address of sector buffer									;4eec	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;4eef	fd 66 32 	. f 2 
	add hl,de						; hl - address of first not used byte in sector					;4ef2	19 	. 
	pop af							; restore a - given byte to write								;4ef3	f1 	. 
	push af							; save af														;4ef4	f5 	. 
	ld (hl),a						; store byte in sector buffer									;4ef5	77 	w 

; -- check if all 126 data bytes of sector are used already
	ld a,e							; a - index of byte we just used								;4ef6	7b 	{ 
	inc a							; increment by 1												;4ef7	3c 	< 
	cp 126							; is it 126 (all bytes used)?									;4ef8	fe 7e 	. ~ 
	jr nz,.exit						; no - restre registers and return								;4efa	20 78 	  x 

; -- whole sector used - create new one
	di								; disable interrupts											;4efc	f3 	. 

; -- turn on Disk Drive and wait 2 ms
	call PWRON						; Disk power ON													;4efd	cd 26 5e 	. & ^ 
	push bc							; save bc 														;4f00	c5 	. 
	ld bc,2							; bc - number of miliseconds to delay							;4f01	01 02 00 	. . . 
	call DLY						; delay 2 ms													;4f04	cd a3 5d 	. . ] 
	pop bc							; restore bc													;4f07	c1 	. 

; -- check if Disk is not Write-Protected
	in a,(FLWRPROT)					; a - read Write Protected flag from FDC						;4f08	db 13 	. . 
	or a							; is bit 7 set? (write protected)								;4f0a	b7 	. 
	ld a,04							; a - Error 04 - DISK WRITE PROTECTED							;4f0b	3e 04 	> . 
	jp m,ERROR						; yes - go to Error handling routine --------------------------	;4f0d	fa 3d 42 	. = B 

; -- write sector data from buffer to disk
	ld e,(iy+SCTR)					; e - Sector Number												;4f10	fd 5e 11 	. ^ . 
	ld d,(iy+TRCK)					; d - Track Number												;4f13	fd 56 12 	. V . 
	push de							; save de - Track and Sector Numbers							;4f16	d5 	. 
	call WRITE						; Write a sector to disk										;4f17	cd 9c 58 	. . X 
	or a							; was any error?												;4f1a	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4f1b	c2 3d 42 	. = B 

; -- read Sector Allocation Map
	call RDMAP						; Read disk allocation Map										;4f1e	cd fd 46 	. . F 
	or a							; was any error?												;4f21	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4f22	c2 3d 42 	. = B 

; -- Allocate new Sector
	call MAP						; Search for empty sector and allocate it						;4f25	cd c2 57 	. . W 
	or a							; was any error?												;4f28	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4f29	c2 3d 42 	. = B 
	call SVMAP						; Save the track map to the disk								;4f2c	cd 3a 47 	. : G 

; -- read again old sector we just used for update links to new sector
	pop de							; restore de - Track and Sector Number							;4f2f	d1 	. 
	ld (iy+SCTR),e					; set Sector Number to read										;4f30	fd 73 11 	. s . 
	ld (iy+TRCK),d					; set Track Number to read										;4f33	fd 72 12 	. r . 
	call READ						; Read a sector from disk										;4f36	cd 22 5a 	. " Z 
	or a							; was any error?												;4f39	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4f3a	c2 3d 42 	. = B 

; -- update sector buffer with next Track and Sector of this file
	ld l,(iy+DBFR)					; hl - address of sector buffer									;4f3d	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;4f40	fd 66 32 	. f 2 
	ld de,126						; de - offset to Next Track byte in Sector						;4f43	11 7e 00 	. ~ . 
	add hl,de						; hl - address of Next Track byte in Sector						;4f46	19 	. 
	ld a,(iy+NTRK)					; a - Next Track of sector allocated by MAP routine				;4f47	fd 7e 16 	. ~ . 
	ld (hl),a						; store Next Track Number in buffer								;4f4a	77 	w 
	inc hl							; hl - address of Next Sector byte in Sector					;4f4b	23 	# 
	ld a,(iy+NSCT)					; a - Next Sector NUmber of sector allocated by MAP routine		;4f4c	fd 7e 15 	. ~ . 
	ld (hl),a						; store Next Sector Number in buffer							;4f4f	77 	w 
; -- write back sector to disk
	call WRITE						; Write a sector to disk										;4f50	cd 9c 58 	. . X 
	or a							; was any error?												;4f53	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4f54	c2 3d 42 	. = B 

; -- update FCB and DOS structure with properties of new Sector
	call FindFCBForOpen				; Find FCB Block to use or get one if file already opened		;4f57	cd 5e 47 	. ^ G 
	ex de,hl						; hl - address of FCB											;4f5a	eb 	. 
	ld de,10						; de - offset to Track Number (TRK#) field in FCB				;4f5b	11 0a 00 	. . . 
	add hl,de						; hl - address of Track Number (TRK#) field in FCB				;4f5e	19 	. 
	ld a,(iy+NTRK)					; a - Track Number of sector allocated by MAP routine			;4f5f	fd 7e 16 	. ~ . 
	ld (iy+TRCK),a					; set as current Track Number in DOS structure					;4f62	fd 77 12 	. w . 
	ld (hl),a						; set as current Track Number in FCB							;4f65	77 	w 
	inc hl							; hl - address of Sector Number (SCTR#) field in FCB			;4f66	23 	# 
	ld a,(iy+NSCT)					; a - Sector Number of sector allocated by MAP routine			;4f67	fd 7e 15 	. ~ . 
	ld (iy+SCTR),a					; set as current Sector Number in DOS structure					;4f6a	fd 77 11 	. w . 
	ld (hl),a						; set as current Sector Number in FCB							;4f6d	77 	w 
	inc hl							; hl - address of Byte-in-Sector Index (PTR) field in FCB		;4f6e	23 	# 
	xor a							; a - 0 - index 												;4f6f	af 	. 
	ld (hl),a						; set as index to first not used byte in sector					;4f70	77 	w 
; -- clear sector buffer - fill with 0
	call CLEAR						; Clear a sector of the disk									;4f71	cd 2f 47 	. / G 
.exit:
; -- turn disk power off and enable interrupts
	call PWROFF						; Disk power OFF												;4f74	cd 37 5e 	. 7 ^ 
	ei								; enable interrupts												;4f77	fb 	. 
; -- restore registers and exit
	pop af							; restore af													;4f78	f1 	. 
	pop bc							; restore bc													;4f79	c1 	. 
	pop de							; restore de													;4f7a	d1 	. 
	pop hl							; restore hl													;4f7b	e1 	. 
	ret								; -------------------- End of Proc ----------------------------	;4f7c	c9 	. 


;***************************************************************************************************
; Flush Sector Data to disk from both File Control Blocks
FlushSectorData:
; -- check if FCB1 is used 
	ld a,(iy+FCB1)					; a - FCB Open flag												;4f7d	fd 7e 17 	. ~ . 
	or a							; is FCB used?													;4f80	b7 	. 
	jr z,tryFCB2					; no - try if FCB2 is Open										;4f81	28 08 	( . 
	cp 2							; is FCB used and file active?									;4f83	fe 02 	. . 
	jr nz,tryFCB2					; no - try if FCB2 is Open										;4f85	20 04 	  . 
	ld (iy+FCB1),1					; set FCB used but file is not active							;4f87	fd 36 17 01 	. 6 . . 
tryFCB2:
; -- check if FCB2 is used 
	ld a,(iy+FCB2)					; a - FCB Open flag												;4f8b	fd 7e 24 	. ~ $ 
	or a							; is FCB used?													;4f8e	b7 	. 
	ret z							; no ---------------------- End Of Proc -----------------------	;4f8f	c8 	. 
	cp 2							; is FCB used and file active?									;4f90	fe 02 	. . 
	ret nz							; no ---------------------- End Of Proc -----------------------	;4f92	c0 	. 
	ld (iy+FCB2),1					; set FCB used but file is not active							;4f93	fd 36 24 01 	. 6 $ . 
	ret								; ------------------------- End Of Proc ----------------------- ;4f97	c9 	. 




;***************************************************************************************************
; DOS Command DCOPY
; Syntax: DCOPY "filaname"
;         DCOPY
; ------------------------
; Transfer a single file (specified by filename) or all the files in a diskette from one to another.
; To transfer all files type DCOPY without filename argument.
; Filename may have no more than 8 characters
DCmdDCOPY:
; -- check if invoked as direct command
	ld de,(SysBASICLineNo)			; de - current line number (ffff if direct command)				;4f98	ed 5b a2 78 	. [ . x 
	inc de							; de - 0 if direct command, non zero if BASIC program			;4f9c	13 	. 
	ld a,d							; a - LSB of result												;4f9d	7a 	z 
	or e							; is de 0000? (direct command)?									;4f9e	b3 	. 
	ld e,$16						; e - BASIC Error 16 - ILLEGAL DIRECT							;4f9f	1e 16 	. . 
	jp nz,SysRaiseError				; no - raise BASIC Error --------------------------------------	;4fa1	c2 a2 19 	. . . 

; -- check command variant - with or without "filename"
	dec hl							; decrement parser pointer										;4fa4	2b 	+ 
	rst $10							; call system NextToken routine - is it end ? (no params)?		;4fa5	d7 	. 
	jr z,.copyWholeDisk				; yes - copy all files from one disk to another					;4fa6	28 4e 	( N 

; -- command with parameter - must be filename as only param
	call CSI						; parse filename and copy it to (iy+FNAM)						;4fa8	cd 6a 52 	. j R 
	or a							; was any error?												;4fab	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4fac	c2 3d 42 	. = B 

;    --------------------------------
; -- copy one file from disk to disk 
;    --------------------------------

	push hl							; save hl - address of next char after filename (parser point)	;4faf	e5 	. 
	call AskUserForSrcAndDst		; Ask user to choose source and destination disk number			;4fb0	cd fd 50 	. . P 

; -- select source drive (ask user if the same as destination)
	call SelectSrcDrive				; select source drive											;4fb3	cd ae 51 	. . Q 

; -- turn disk power on and wait 50 ms
	di								; disable interrupts											;4fb6	f3 	. 
	call PWRON						; Disk power ON													;4fb7	cd 26 5e 	. & ^ 
	push bc							; save bc 														;4fba	c5 	. 
	ld bc,50						; bc - number of miliseconds to delay							;4fbb	01 32 00 	. 2 . 
	call DLY						; delay 50 ms													;4fbe	cd a3 5d 	. . ] 
	pop bc							; restore bc													;4fc1	c1 	. 

; -- search for file on disk
	call SEARCH						; Search for file in directory									;4fc2	cd 16 58 	. . X 
	cp 02							; was Error 02 - FILE ALREADY EXISTS? (means OK)				;4fc5	fe 02 	. . 
	jr z,.fileFound					; yes - continue												;4fc7	28 09 	( . 
; -- file not found or other error
	or a							; was any other error?											;4fc9	b7 	. 
	jp nz,ERROR						; yes - go to Error handling routine --------------------------	;4fca	c2 3d 42 	. = B 
	ld a,13							; a - Error 13   FILE NOT FOUND									;4fcd	3e 0d 	> . 
	jp ERROR						; go to Error handling routine --------------------------------	;4fcf	c3 3d 42 	. = B 

.fileFound:
; -- copy file type and verify it is 'B' (binary) or 'T' (BASIC)
	ld a,(iy+TYPE+1)				; a - type of found file 										;4fd2	fd 7e 0a 	. ~ . 
	ld (iy+TYPE),a					; set as destination file type									;4fd5	fd 77 09 	. w . 
	cp 'D'							; is it type 'D' (data file)?									;4fd8	fe 44 	. D 
	ld a,12							; a - Error 12   FILE TYPE MISMATCH								;4fda	3e 0c 	> . 
	jp z,ERROR						; yes - go to Error handling routine --------------------------	;4fdc	ca 3d 42 	. = B 

; -- load file as program into RAM
	call LoadProgramData			; load program file into memory as normal						;4fdf	cd be 43 	. . C 
	or a							; was any error?												;4fe2	b7 	. 
	jp nz,ClearAndError				; yes - Clear BASIC Program and raise Error -------------------	;4fe3	c2 f7 50 	. . P 

; -- select sdestination drive (ask user if the same as source)
	call SelectDstDrive				; select destination drive										;4fe6	cd 0a 52 	. . R 
; -- save BASIC program from memory to disk
	call PWRON						; Disk power ON													;4fe9	cd 26 5e 	. & ^ 
	call SAVE						; Save program  to disk											;4fec	cd 59 44 	. Y D 
	or a							; was any error?												;4fef	b7 	. 
	jp nz,ClearAndError				; yes - Clear BASIC Program and raise Error -------------------	;4ff0	c2 f7 50 	. . P 
	jp .cleanAndExit				; no - Clear BASIC Program and exit w/o error					;4ff3	c3 d0 50 	. . P 


;    --------------------------------
; -- copy disk to another disk 
;    --------------------------------


.copyWholeDisk:
	push hl							; save hl - address of next char after filename (parser point)	;4ff6	e5 	. 
; -- allocate memory area for buffer + 58 extra bytes
	ld hl,-58						; hl - 58 bytes to reserve on stack								;4ff7	21 c6 ff 	! . . 
	add hl,sp						; allocate 58 bytes on CPU stack								;4ffa	39 	9 
	ld de,SysBASICStartMem			; address of first byte of BASIC program 						;4ffb	11 e9 7a 	. . z 
	or a							; clear Carry flag												;4ffe	b7 	. 
	sbc hl,de						; hl - number of bytes free above program and below CPU Stack	;4fff	ed 52 	. R 
; -- allocate memory buffer for X tracks
;    1 track = 16 sectors  x 128 bytes = 8 memory pages = 2kB
	srl h							; h - number of memory pages x 2								;5001	cb 3c 	. < 
	srl h							; h - number of memory pages x 4								;5003	cb 3c 	. < 
	srl h							; h - number of memory pages x 8								;5005	cb 3c 	. < 
	ld (iy+TRKCNT),h				; set as number of tracks we can load into memory at once		;5007	fd 74 36 	. t 6 
	ld (iy+TRKPTR),0				; set 0 as number of tracks loaded								;500a	fd 36 37 00 	. 6 7 . 

; -- copying starts from Track 0 Sector 0
	ld (iy+TRCK),0					; set Track Number to 0											;500e	fd 36 12 00 	. 6 . . 
	ld (iy+SCTR),0					; set Sector Number to 0										;5012	fd 36 11 00 	. 6 . . 
	call FlushSectorData			; Flush Sector Data to disk from both FCBs 						;5016	cd 7d 4f 	. } O 
	call AskUserForSrcAndDst		; Ask user to choose source and destination disk number			;5019	cd fd 50 	. . P 

.readTracks:
	ld de,SysBASICStartMem			; de - address first byte of free memory (Buffer) 				;501c	11 e9 7a 	. . z 
	ld (SysBASPrgStartPtr),de		; set as current pointer 										;501f	ed 53 a4 78 	. S . x 

; -- select source drive (ask user if the same as destination)
	call SelectSrcDrive				; select source drive											;5023	cd ae 51 	. . Q 

; -- load whole track (16 sectors) into memory
	di								; disable interrupts											;5026	f3 	. 
	call PWRON						; Disk power ON													;5027	cd 26 5e 	. & ^ 
.readNextSector:
; -- read one sector
	call READ						; Read a sector from disk										;502a	cd 22 5a 	. " Z 
	or a							; was any error?												;502d	b7 	. 
	jp nz,ClearAndError				; yes - Clear BASIC Program and raise Error -------------------	;502e	c2 f7 50 	. . P 
; -- copy sector buffer to copy buffer
	ld l,(iy+DBFR)					; hl - address of Sector Buffer (source)						;5031	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;5034	fd 66 32 	. f 2 
	ld de,(SysBASPrgStartPtr)		; de - address in allocated Track buffer (destination) 			;5037	ed 5b a4 78 	. [ . x 
	ld bc,128						; bc - 128 bytes to copy (sector data)							;503b	01 80 00 	. . . 
	ldir							; copy data														;503e	ed b0 	. . 

; -- advance destination pointer and sector number
	ld (SysBASPrgStartPtr),de		; update current pointer in Track Buffer 						;5040	ed 53 a4 78 	. S . x 
	inc (iy+SCTR)					; increment Sector Number by 1									;5044	fd 34 11 	. 4 . 
	ld a,(iy+SCTR)					; a - next Sector Number										;5047	fd 7e 11 	. ~ . 
	cp 16							; is it 16? (all 16 sectors loaded into memory)					;504a	fe 10 	. . 
	jr nz,.readNextSector			; no - read next sector ---------------------------------------	;504c	20 dc 	  . 

; -- advance track number 
	ld (iy+SCTR),0					; set Sector Number to 0										;504e	fd 36 11 00 	. 6 . . 
	inc (iy+TRCK)					; increment Track number by 1									;5052	fd 34 12 	. 4 . 
	ld a,(iy+TRCK)					; a - next Track Number											;5055	fd 7e 12 	. ~ . 
	cp 40							; is it 40? (end of disk)										;5058	fe 28 	. ( 
	jr z,.writeTracks				; yes - write track from memory to destination disk				;505a	28 08 	( . 
; -- 
	sub (iy+TRKPTR)					; subtract number of tracks already written 					;505c	fd 96 37 	. . 7 
	sub (iy+TRKCNT)					; subtract max number of tracks can be loaded - 0 left?			;505f	fd 96 36 	. . 6 
	jr nz,.readNextSector			; no - read next sector ---------------------------------------	;5062	20 c6 	  . 

.writeTracks:
; -- set Track number to write
	ld a,(iy+TRKPTR)				; a - first track loaded in memory								;5064	fd 7e 37 	. ~ 7 
	ld (iy+TRCK),a					; set as current track to write									;5067	fd 77 12 	. w . 
; -- turn disk power off and select destination drive
	call PWROFF						; Disk power OFF												;506a	cd 37 5e 	. 7 ^ 

; -- select destination drive (ask user if the same as source)
	call SelectDstDrive				; select destination drive 										;506d	cd 0a 52 	. . R 

; -- write all tracks from memory to destination Disk
	di								; disable interrupts											;5070	f3 	. 

; -- turn on Disk Drive and wait 2 ms
	call PWRON						; Disk power ON													;5071	cd 26 5e 	. & ^ 
	push bc							; save bc 														;5074	c5 	. 
	ld bc,2							; bc - number of miliseconds to delay							;5075	01 02 00 	. . . 
	call DLY						; delay 2 ms													;5078	cd a3 5d 	. . ] 
	pop bc							; restore bc													;507b	c1 	. 

; -- check if Disk is not Write-Protected
	in a,(FLWRPROT)					; a - read Write Protected flag from FDC						;507c	db 13 	. . 
	or a							; is bit 7 set? (write protected)								;507e	b7 	. 
	ld a,04							; a - Error 04 - DISK WRITE PROTECTED							;507f	3e 04 	> . 
	jp m,ClearAndError				; yes - Clear BASIC Program and raise Error						;5081	fa f7 50 	. . P 

; -- reset buffer pointer
	ld hl,SysBASICStartMem			; hl - address of first byte of free memory (buffer) 			;5084	21 e9 7a 	! . z 
	ld (SysBASPrgStartPtr),hl		; set as current pointer 										;5087	22 a4 78 	" . x 

.writeNextSector:
; -- copy sector data from Tracks Buffer (memory) to Sector Buffer
	ld hl,(SysBASPrgStartPtr)		; hl - address in allocated Track buffer (source)	 			;508a	2a a4 78 	* . x 
	ld e,(iy+DBFR)					; de - address of Sector BUffer (destination)					;508d	fd 5e 31 	. ^ 1 
	ld d,(iy+DBFR+1)																				;5090	fd 56 32 	. V 2 
	ld bc,128						; bc - 128 bytes to copy (sector data)							;5093	01 80 00 	. . . 
	ldir							; copy data														;5096	ed b0 	. . 

; -- advance source pointer
	ld (SysBASPrgStartPtr),hl		; update current pointer in Track Buffer 						;5098	22 a4 78 	" . x 
; -- write sector 
	call WRITE						; Write a sector to disk										;509b	cd 9c 58 	. . X 
	or a							; was any error?												;509e	b7 	. 
	jr nz,ClearAndError				; yes - Clear BASIC Program and raise Error ------------------- ;509f	20 56 	  V 

; -- advance destination sector number
	inc (iy+SCTR)					; increment Sector Number by 1									;50a1	fd 34 11 	. 4 . 
	ld a,(iy+SCTR)					; a - next Sector Number										;50a4	fd 7e 11 	. ~ . 
	cp 16							; is it 16? (all 16 sectors written to disk)					;50a7	fe 10 	. . 
	jr nz,.writeNextSector			; no - write next sector --------------------------------------	;50a9	20 df 	  . 

; -- advance track number 
	ld (iy+SCTR),0					; set Sector Number to 0										;50ab	fd 36 11 00 	. 6 . . 
	inc (iy+TRCK)					; increment Track Number by 1									;50af	fd 34 12 	. 4 . 
	ld a,(iy+TRCK)					; a - next Track Number											;50b2	fd 7e 12 	. ~ . 
	cp 40							; is it 40?  (end of disk)										;50b5	fe 28 	. ( 
	jr z,.cleanAndExit				; yes - cleanup and exit to BASIC								;50b7	28 17 	( . 

; -- check if there is free space in buffer for next track
	sub (iy+TRKPTR)					; subtract number of tracks already written 					;50b9	fd 96 37 	. . 7 
	sub (iy+TRKCNT)					; subtract max number of tracks stored in buffer - 0 left?		;50bc	fd 96 36 	. . 6 
	jr nz,.writeNextSector			; no - write next sector										;50bf	20 c9 	  . 

; -- advance tracks-written counter
	ld a,(iy+TRKCNT)				; a - number of tracks in Buffer								;50c1	fd 7e 36 	. ~ 6 
	add a,(iy+TRKPTR)				; add number of tracks already written							;50c4	fd 86 37 	. . 7 
	ld (iy+TRKPTR),a				; store as new number of tracks already written to disk			;50c7	fd 77 37 	. w 7 

; -- turn disk power OFF and continue copy remaining tracks
	call PWROFF						; Disk power OFF												;50ca	cd 37 5e 	. 7 ^ 
	jp .readTracks					; continue copy remaining tracks ------------------------------	;50cd	c3 1c 50 	. . P 

.cleanAndExit:
; -- cleanup BASIC memory and exit to BASIC
	call PWROFF						; Disk power OFF												;50d0	cd 37 5e 	. 7 ^ 
	call ClearBASIC					; clean BASIC variables											;50d3	cd dd 50 	. . P 
	ld bc,SysStartBASIC				; bc - address of BASIC start routine to take control			;50d6	01 19 1a 	. . . 
	push bc							; push routine addres on stack									;50d9	c5 	. 
	jp SysBASICDeletePrg			; Wipe out BASIC variables and set BASIC Ready					;50da	c3 4d 1b 	. M . 



;***************************************************************************************************
; Clear BASIC Program and select D1 drive
ClearBASIC:
; -- clear BASIC program
	ld hl,SysBASICStartMem			; address of first byte of BASIC program 						;50dd	21 e9 7a 	! . z 
	ld (SysBASPrgStartPtr),hl		; store it as start of current BASIC Program 					;50e0	22 a4 78 	" . x 
; -- store two 00 bytes as "end of BASIC" sequence
	ld (hl),0						; 0 as low byte of address										;50e3	36 00 	6 . 
	inc hl							; next address in memory										;50e5	23 	# 
	ld (hl),0						; store 0000 as address of next BASIC line						;50e6	36 00 	6 . 
	inc hl							; next addres after BASIC Program								;50e8	23 	# 
; -- set end of BASIC area (including 0 bytes allocated for DIM variables)
	ld (SysBASPrgEndPtr),hl			; store it as end of current BASIC Program 						;50e9	22 f9 78 	" . x 
	ld (SysArrayStartPtr),hl		; store it as start of area for BASIC arrays					;50ec	22 fb 78 	" . x 
	ld (SysArrayEndPtr),hl			; store it as end of area for BASIC arrays						;50ef	22 fd 78 	" . x 
; -- select drive D1
	ld (iy+DK),$10					; set Drive 1 selected											;50f2	fd 36 0b 10 	. 6 . . 
	ret								; --------------------- End of Proc ---------------------------	;50f6	c9 	. 


;***************************************************************************************************
; Clear BASIC Program and raise Error
ClearAndError:
	call ClearBASIC					; clear BASIC Program from memory								;50f7	cd dd 50 	. . P 
	jp ERROR						; go to Error handling routine --------------------------------	;50fa	c3 3d 42 	. = B 


;***************************************************************************************************
; Ask user to choose source and destination disk number
AskUserForSrcAndDst:
; -- print input string for Source Disk and get choice from user
	ld hl,TXT_ASKSOURCEDISK			; hl - text "SOURCE DISK(1/2)? " 								;50fd	21 81 51 	! . Q 
	call SysMsgOut					; print text on screen											;5100	cd a7 28 	. . ( 
	call GetDriveNoInput			; get Drive number from user									;5103	cd 27 51 	. ' Q 
; -- echo back user choice
	ld a,c							; a - char from user											;5106	79 	y 
	call SysPrintChar				; print char on screen											;5107	cd 2a 03 	. * . 
; -- store source disk number
	and %0011						; convert from ASCII (31 -> 1, 32 -> 2)							;510a	e6 03 	. . 
	ld (iy+SOURCE),a				; set source Drive number (1 or 2) 								;510c	fd 77 0d 	. w . 

; -- print input string for Destination Disk and get choice from user
	ld hl,TXT_ASKDESTDISK			; hl - text "DESTINATION DISK(1/2)? " 							;510f	21 95 51 	! . Q 
	call SysMsgOut					; print text on screen											;5112	cd a7 28 	. . ( 
	call GetDriveNoInput			; get Drive number from user									;5115	cd 27 51 	. ' Q 
; -- echo back user choice
	ld a,c							; a - char from user											;5118	79 	y 
	call SysPrintChar				; print char on screen											;5119	cd 2a 03 	. * . 
; -- store destination disk number
	and %0011						; convert from ASCII (31 -> 1, 32 -> 2)							;511c	e6 03 	. . 
	ld (iy+DESTIN),a				; set destination Drive number (1 or 2) 						;511e	fd 77 10 	. w . 

; -- print CR and exit
	ld a,CR							; a - CR char 													;5121	3e 0d 	> . 
	call SysPrintChar				; print char on screen											;5123	cd 2a 03 	. * . 
	ret								; --------------------- End of Proc ---------------------------	;5126	c9 	. 


;***************************************************************************************************
; Get Drive Number from User (only 1 or 2)
; User can press Ctrl+Break to cancel DCOPY command
; OUT: c - char pressed by user ('1' or '2') 
GetDriveNoInput:
	ld a,(SysEditBufCnt)			; a - number of characters in Edit Buffer left to process		;5127	3a af 7a 	: . z 
	or a							; is it 0 (buffer empty)?										;512a	b7 	. 
	jr nz,GetDriveNoInput			; no - wait until all are processed ---------------------------	;512b	20 fa 	  . 

; -- disable System keyboard handler 
	di								; disable interrupts											;512d	f3 	. 
	ld e,16							; e - inverse char under Cursor every 16 frames 				;512e	1e 10 	. . 
	ld d,e							; d - frame counter												;5130	53 	S 
	ld hl,(SysCursorAddr)			; hl - address of Cursor position on Screen 					;5131	2a 20 78 	*   x 
.waitForINT:
; -- wait for interrupt (end of frame)
	ld a,(SysHwINTState)			; read hardware INT line (on bit 7)								;5134	3a 00 68 	: . h 
	or a							; is INT line 0? (end of video frame)							;5137	b7 	. 
	jp m,.waitForINT				; no - wait for INT line low ----------------------------------	;5138	fa 34 51 	. 4 Q 

; -- check frame counter for Cursor blink
	dec d							; decrement frame counter - is 16 counted?						;513b	15 	. 
	jr nz,.waitForINTEnd			; no - read key from user -------------------------------------	;513c	20 05 	  . 
; -- reset counter and blink Cursor
	ld d,e							; reset frame counter to 16										;513e	53 	S 
	ld a,$40						; a - bit 6 to toggle in char code (inverse)					;513f	3e 40 	> @ 
	xor (hl)						; inverse char under Cursor on screen							;5141	ae 	. 
	ld (hl),a						; put modified char on screen									;5142	77 	w 
.waitForINTEnd:
; -- wait for end of interrupt (start new frame)
	ld a,(SysHwINTState)			; read hardware INT line										;5143	3a 00 68 	: . h 
	or a							; is INT line 1? (start of video frame)							;5146	b7 	. 
	jp p,.waitForINTEnd				; no - wait for INT line high ---------------------------------	;5147	f2 43 51 	. C Q 

; -- check if user pressed Ctrl+BREAK
	ld a,(BreakKeybRow)				; read Keyboard Row with BREAK key								;514a	3a df 68 	: . h 
	bit BreakKeyCol,a				; test only BREAK key - is it 0? (key is pressed)				;514d	cb 57 	. W 
	jr nz,.test1or2KeyPress			; no - test if user pressed '1' or '2'							;514f	20 0f 	  . 
	ld a,(CtrlKeyRow)				; read Keyboard Row with CTRL key								;5151	3a fd 68 	: . h 
	bit CtrlKeyCol,a				; test only CTRL key - is it 0? (key is pressed)				;5154	cb 57 	. W 
	jr nz,.test1or2KeyPress			; no - test if user pressed '1' or '2'							;5156	20 08 	  . 

; -- user pressed CTRL+BREAK - cleanup and exit with error
	call ClearBASIC					; clean BASIC variables											;5158	cd dd 50 	. . P 
	ld a,17							; a - Error 17   BREAK											;515b	3e 11 	> . 
	jp ERROR						; go to Error handling routine --------------------------------	;515d	c3 3d 42 	. = B 

.test1or2KeyPress:
	ld a,(NumsKeyRow)				; read Keyboard Row with numbers (keys: 1,2,3,4,5)				;5160	3a f7 68 	: . h 
	bit Num1KeyCol,a				; test only '1' key - is it 0? (key is pressed)					;5163	cb 67 	. g 
	ld c,'1'						; c - '1' char as return										;5165	0e 31 	. 1 
	jr z,.exit						; yes - wait for key released and return '1' ------------------	;5167	28 06 	( . 
	bit Num2KeyCol,a				; test only '2' key - is it 0? (key is pressed)					;5169	cb 4f 	. O 
	ld c,'2'						; c - '2' char as return										;516b	0e 32 	. 2 
	jr nz,.waitForINT				; no - wait another video frame -------------------------------	;516d	20 c5 	  . 

.exit:
; -- wait 100 ms delay
	push bc							; save bc														;516f	c5 	. 
	ld bc,100						; bc - number of miliseconds to delay							;5170	01 64 00 	. d . 
	call DLY						; delay 100 ms													;5173	cd a3 5d 	. . ] 
	pop bc							; restore bc													;5176	c1 	. 
.waitKeysReleased:
; -- wait for all keys released
	ld a,(AllKeyRows)				; read all keys at once 										;5177	3a 00 68 	: . h 
	or %10000000					; set bit 7 to ignore INT line									;517a	f6 80 	. . 
	inc a							; was it $FF? (no keys pressed)									;517c	3c 	< 
	jr nz,.waitKeysReleased			; no - wait for all keys released -----------------------------	;517d	20 f8 	  . 
; -- enable interrupts and return
	ei								; enable interrupts												;517f	fb 	. 
	ret								; ---------------------- End of Proc --------------------------	;5180	c9 	. 


TXT_ASKSOURCEDISK:
	defm	CR,"SOURCE DISK(1/2)? ",0 			;5181	0d 53 4f 55 52 43 45 20 44 49 53 4b 28 31 2f 32 29 3f 20 00 	  . 
TXT_ASKDESTDISK:
	defm	CR,"DESTINATION DISK(1/2)? ", 0		;5195	0d 44 45 53 54 49 4e 41 54 49 4f 4e 20 44 49 53 4b 28 31 2f 32 29 3f 20 00 	  . 

SelectSrcDrive:
	ld a,(iy+SOURCE)				; a - source drive (1 or 2) 									;51ae	fd 7e 0d 	. ~ . 
	call SelectDriveNo				; Set selected Drive (1 or 2)									;51b1	cd 65 4d 	. e M 
	cp (iy+DESTIN)					; is the same as destination Drive 								;51b4	fd be 10 	. . . 
	ret nz							; no - no need to ask user to exchange disks ------------------	;51b7	c0 	. 
; -- prompt user to insert proper disk
	ld hl,TXT_INSERTSRCDISK			; hl - text "INSERT SOURCE DISKETTE"							;51b8	21 19 52 	! . R 
WaitUserReady:
	call SysMsgOut					; print text on screen											;51bb	cd a7 28 	. . ( 
	ld hl,TXT_PRESSSPACEREADY		; hl - text "(PRESS SPACE WHEN READY)"							;51be	21 32 52 	! 2 R 
	call SysMsgOut					; print text on screen											;51c1	cd a7 28 	. . ( 
.wait:
; -- wait for system Edit Buffer is empty
	ld a,(SysEditBufCnt)			; a - number of chars in Edit Buffer left to process			;51c4	3a af 7a 	: . z 
	or a							; is it 0? (buffer empty)										;51c7	b7 	. 
	jr nz,.wait						; no - wait for all characters in Edit Buffer be processed		;51c8	20 fa 	  . 

; -- disable System keyboard handler 
	di								; disable interrupts											;51ca	f3 	. 
; -- setup to provide Cursor blinking on Screen
	ld e,16							; e - inverse char under Cursor every 16 frames 				;51cb	1e 10 	. . 
	ld d,e							; d - frame counter												;51cd	53 	S 
	ld hl,(SysCursorAddr)			; hl - address of Cursor position on Screen 					;51ce	2a 20 78 	*   x 

.waitForINT:
; -- wait for interrupt (end of frame)
	ld a,(SysHwINTState)			; read hardware INT line (on bit 7)								;51d1	3a 00 68 	: . h 
	or a							; is INT line 0? (end of video frame)							;51d4	b7 	. 
	jp m,.waitForINT				; no - wait for INT line low ----------------------------------	;51d5	fa d1 51 	. . Q 
; -- check frame counter for Cursor blink
	dec d							; decrement frame counter - is 16 counted?						;51d8	15 	. 
	jr nz,.waitForINTEnd			; no - read key from user -------------------------------------	;51d9	20 05 	  . 
; -- reset counter and blink Cursor
	ld d,e							; reset frame counter to 16										;51db	53 	S 
	ld a,$40						; a - bit 6 to toggle in char code (inverse)					;51dc	3e 40 	> @ 
	xor (hl)						; inverse char under Cursor on screen							;51de	ae 	. 
	ld (hl),a						; put modified char on screen									;51df	77 	w 

.waitForINTEnd:
	ld a,(SysHwINTState)			; read hardware INT line										;51e0	3a 00 68 	: . h 
	or a							; is INT line 1? (start of video frame)							;51e3	b7 	. 
	jp p,.waitForINTEnd				; no - wait for INT line high ---------------------------------	;51e4	f2 e0 51 	. . Q 

; -- check if user pressed Ctrl+BREAK
	ld a,(BreakKeybRow)				; read Keyboard Row with BREAK key								;51e7	3a df 68 	: . h 
	bit BreakKeyCol,a				; test only BREAK key - is it 0? (key is pressed)				;51ea	cb 57 	. W 
	jr nz,.testSpacePress			; no - test if user pressed SPACE								;51ec	20 0f 	  . 
	ld a,(CtrlKeyRow)				; read Keyboard Row with CTRL key								;51ee	3a fd 68 	: . h 
	bit CtrlKeyCol,a				; test only CTRL key - is it 0? (key is pressed)				;51f1	cb 57 	. W 
	jr nz,.testSpacePress			; no - test if user pressed SPACE								;51f3	20 08 	  . 

; -- user pressed CTRL+BREAK - cleanup and exit with error
	call ClearBASIC					; clean BASIC variables											;51f5	cd dd 50 	. . P 
	ld a,17							; a - Error 17   BREAK											;51f8	3e 11 	> . 
	jp ERROR						; go to Error handling routine --------------------------------	;51fa	c3 3d 42 	. = B 

.testSpacePress:
	ld a,(SpaceKeyRow)				; read Keyboard Row with SPACE key								;51fd	3a ef 68 	: . h 
	bit SpaceKeyCol,a				; test only SPACE key - is it 0? (key is pressed)				;5200	cb 67 	. g 
	jr nz,.waitForINT				; no - wait another video frame -------------------------------	;5202	20 cd 	  . 

; -- user pressed SPACE - restore Cursor character and exit
	ld a,(SysCursorChar)			; a - oryginal char under screen Cursor							;5204	3a 3c 78 	: < x 
	ld (hl),a						; put oryginal char on screen 									;5207	77 	w 
	ei								; enable interrupts												;5208	fb 	. 
	ret								; --------------------- End of Proc ---------------------------	;5209	c9 	. 


SelectDstDrive:
; -- select destination drive
	ld a,(iy+DESTIN)				; a - destination Drive (1 or 2) 								;520a	fd 7e 10 	. ~ . 
	call SelectDriveNo				; Set selected Drive (1 or 2)									;520d	cd 65 4d 	. e M 
; -- check if only one drive used and user must insert destination disk
	cp (iy+SOURCE)					; is the same as source drive? 									;5210	fd be 0d 	. . . 
	ret nz							; no - 2 drive mode - no needs to ask user to put dest disk		;5213	c0 	. 
	ld hl,TXT_INSERTDSTDISK			; hl - text "INSERT DESTINATION DISKETTE"						;5214	21 4c 52 	! L R 
	jr WaitUserReady				; wait until user press SPACE --------------------------------- ;5217	18 a2 	. . 


TXT_INSERTSRCDISK	:
	defm	CR,"INSERT SOURCE DISKETTE",CR,0  		;5219	0d 49 4e 53 45 52 54 20 53 4f 55 52 43 45 20 44 49 53 4b 45 54 54 45 0d 00 	. 
TXT_PRESSSPACEREADY:
	defm	"(PRESS SPACE WHEN READY)",CR,0			;5232	28 50 52 45 53 53 20 53 50 41 43 45 20 57 48 45 4e 20 52 45 41 44 59 29 0d 00 	. 
TXT_INSERTDSTDISK:
	defm 	CR,"INSERT DESTINATION DISKETTE",CR,0	;524c	0d 49 4e 53 45 52 54 20 44 45 53 54 49 4e 41 54 49 4f 4e 20 44 49 53 4b 45 54 54 45 0d 00 	. 




;***************************************************************************************************
; Command string interpreter			
; This subroutine reads the user specified filename and puts into IY+FNAM if the syntax is correct.
; IN: hl - Input text typed by user enclosed with '"' chars 
;          Text must be terminated with 0 (end of BASIC line) or ':' (end of BASIC statement)
; OUT: a - Error code	
;     hl - address of next char after filename	
;***************************************************************************************************
CSI:
	call ParseFilename				; verify syntax and copy filename to DOS Filename Buffer		;526a	cd 7b 52 	. { R 
	or a							; is Error 0? - No Error										;526d	b7 	. 
	jp nz,ERROR						; no - jump to Error handling routine -------------------------	;526e	c2 3d 42 	. = B 
; -- filename is copied - hl points to next char after filename
	ld a,(hl)						; a - next char in command or BASIC line						;5271	7e 	~ 
	or a							; is it 0? - end of cmd/BASIC line?								;5272	b7 	. 
	ret z							; yes - ------------ End of Proc ------------------------------ ;5273	c8 	. 
; -- inside BASIC line ':' char separates statements
	cp ':'							; is it ':' char? - end of BASIC statement?						;5274	fe 3a 	. : 
	jp nz,SysRaiseSyntaxError		; no -  Raise BASIC Syntax Error routine ----------------------	;5276	c2 97 19 	. . . 
; -- correct statement - return with No Error
	xor a							; a - Error Code 00 - No Error									;5279	af 	. 
	ret								; ----------------- End of Proc -------------------------------	;527a	c9 	. 




;***************************************************************************************************
; Parse Filename
; Verify syntax and copy filename to DOS Filename Buffer		
; IN: iy - DOS base address
;     hl - filename text enclosed with '"' chars
; OUT: a - Error code		
ParseFilename:
; -- fill DOS Filename buffer (8 chars) with ' ' char
	push iy							; save iy - DOS base address									;527b	fd e5 	. . 
	ld b,8							; filename is 8 chars length 									;527d	06 08 	. . 
.next:
	ld (iy+FNAM),' '				; store space char into Filename Buffor							;527f	fd 36 01 20 	. 6 .   
	inc iy							; increment pointer for next char								;5283	fd 23 	. # 
	djnz .next						; fill all 8 bytes with ' ' char	 							;5285	10 f8 	. . 
	pop iy							; restore iy - DOS base address									;5287	fd e1 	. . 

; -- skip trailing spaces 
.skipSpaces:
	ld a,(hl)						; a - char typed by user										;5289	7e 	~ 
	inc hl							; increment for next char										;528a	23 	# 
	cp ' '							; is it space char?												;528b	fe 20 	.   
	jr z,.skipSpaces				; yes - keep skipping											;528d	28 fa 	( . 
; -- char other than ' ', expected '"'
	dec hl							; point hl to this char (other than ' ')						;528f	2b 	+ 
	rst 8							; verify this char is '"' (double quote) and point hl to next	;5290	cf 	. 
	defb '"'						; expected char													;5291	22 	" . . 
	ld b,8							; filename has no more than 8 chars max							;5292	06 08
; -- test if filename is empty - Syntax Error
	ld a,(hl)						; a - next char typed by user									;5294	7e 	~ 
	cp '"'							; is it also '"' (double quote)?								;5295	fe 22 	. " 
	jr nz,.copyChars				; no - copy filename to DOS filename buffer						;5297	20 03 	  . 

.exitSyntaxError:
	ld a,1							; a - Error Code 01 - SYNTAX ERROR								;5299	3e 01 	> . 
	ret								; --------------- End of Proc (with Error 1) ------------------	;529b	c9 	. 

.copyChars:
; -- copy filename (max 8 chars) to DOS Filename Buffer
	push iy							; save iy - DOS base address									;529c	fd e5 	. . 
.copyNext:
	ld a,(hl)						; a - char of filename typed by user							;529e	7e 	~ 
	inc hl							; point to next char											;529f	23 	# 
	cp '"'							; is it '"' (double quote) char? - end of filename text			;52a0	fe 22 	. " 
	jr z,.exitNoErrPopIY			; yes - return with No Error (0) - No Error -------------------	;52a2	28 14 	( . 
	ld (iy+FNAM),a					; store filename char in DOS Filename Buffer					;52a4	fd 77 01 	. w . 
	inc iy							; increment for next byte in filename Buffer					;52a7	fd 23 	. # 
	djnz .copyNext					; copy next char if the max length (8 char) is not exceeded		;52a9	10 f3 	. . 

; -- ignore any following chars until closing '"' char or 0 terminator
	pop iy							; restore iy - DOS base address									;52ab	fd e1 	. . 
.checkNext:
	ld a,(hl)						; a - char of filename typed by user							;52ad	7e 	~ 
	inc hl							; point to nextt char											;52ae	23 	# 
	or a							; is it 0? - end of text w/o closing '"' char					;52af	b7 	. 
	jr z,.exitSyntaxError			; yes - return with Error 01 - SYNTAX ERROR	-------------------	;52b0	28 e7 	( . 
	cp '"'							; is it '"' (double quote) closing char?						;52b2	fe 22 	. " 
	jr z,.exitNoError				; yes - return with No Error (0) - No Error -------------------	;52b4	28 04 	( . 
	jr .checkNext					; other char - continue skipping chars							;52b6	18 f5 	. . 
.exitNoErrPopIY:
	pop iy							; restore iy - DOS base address									;52b8	fd e1 	. . 
.exitNoError:
	xor a							; a - Error 00 - No Error										;52ba	af 	. 
	ret								; ------------------ End of Proc ------------------------------	;52bb	c9 	. 



;*******************************************************************************************************************
; Convert ASCII to HEX		
; This subroutine converts 4 bytes of ASCII pointed to by HL into DE reg pair.
; IN: hl - address of 4 ASCII chars
; OUT: CY flag - 1 if Error, 0 if no error
;      de - converted value (2 bytes/4 nibbles)	
;	   hl - address of next byte after sequence
;*******************************************************************************************************************
HEX:
	call Conv2Chars					; e - converted 2 chars 										;52bc	cd c4 52 	. . R 
	ret c							; return if Error												;52bf	d8 	. 
	ld d,e							; move converted value to high byte								;52c0	53 	S 
	jp Conv2Chars					; e - covvert 2 chars and return								;52c1	c3 c4 52 	. . R 
Conv2Chars:
; -- take first char and convert it to 4 bit value
	ld a,(hl)						; a - char to convert											;52c4	7e 	~ 
	inc hl							; hl - address of next char										;52c5	23 	# 
	call Conv1Char					; convert char into low 4 bits of a								;52c6	cd d8 52 	. . R 
	ret c							; return if Error												;52c9	d8 	. 
; -- move 4 bits to high nibble of byte
	rla								; shift bits 3..0 to 7..4										;52ca	17 	. 
	rla																								;52cb	17 	. 
	rla																								;52cc	17 	. 
	rla																								;52cd	17 	. 
	ld e,a							; store converted to e											;52ce	5f 	_ 
; -- take second char and convert it to 4 bit value
	ld a,(hl)						; a - next char to convert										;52cf	7e 	~ 
	inc hl							; hl - address of next char										;52d0	23 	# 
	call Conv1Char					; convert char into low 4 bits of a								;52d1	cd d8 52 	. . R 
	ret c							; return if Error												;52d4	d8 	. 
; -- combine low and high nibbles into 1 byte
	or e							; add stored bits 7..4 											;52d5	b3 	. 
	ld e,a							; e - 2 chars converted											;52d6	5f 	_ 
	ret								; -------------------- End of Proc ----------------------------	;52d7	c9 	. 
Conv1Char:
; -- chars '0'..'9' 
	cp '0'							; check if less than '0' (illegal char)							;52d8	fe 30 	. 0 
	ret c							; yes - return with Error										;52da	d8 	. 
	cp '9'+1						; check if greater than '9' - can be 'A'..'F'					;52db	fe 3a 	. : 
	jr nc,.tryAtoF					; yes - try 'A'..'F'											;52dd	30 03 	0 . 
; -- chars '0'..'9' contain its numeric value in low nibble	(and also clear CY flag)		
	and %00001111					; mask 4 lower bits -> ('0' becomes 0, '1'->1,etc)				;52df	e6 0f 	. . 
	ret								; -------------------- End of Proc ----------------------------	;52e1	c9 	. 
.tryAtoF:
; -- chars 'A'..'F'
	cp 'A'							; check if less than 'A' (illegal char)							;52e2	fe 41 	. A 
	ret c							; yes - return with Error										;52e4	d8 	. 
	cp 'F'+1						; check if greater than 'F' (illegal char)						;52e5	fe 47 	. G 
	jr nc,.exit						; yes - set Carry Flag (error) and return						;52e7	30 02 	0 . 
; -- chars 'A'..'F' can be convert by substract 'A' (65) and add 10
	add a,-55						; convert 'A'->10 ($A), 'B'->11 ($B), etc						;52e9	c6 c9 	. . 
; -- since above operation sets CY flag, below inversion will clear it - No Error 
.exit:
	ccf								; invert CY flag 												;52eb	3f 	? 
	ret								; -------------------- End of Proc ----------------------------	;52ec	c9 	. 




;***************************************************************************************************
; Search for identification address mark (IDAM) of the disk
; IN: (iy+TRCK) - requested track
;     (iy+SCTR)	- requested sector	
; OUT: a - Error Code (0 - Success)		
;***************************************************************************************************
IDAM:
	ld h,165						; set Sector Try Counter - try to find Sector 165 times			;52ed	26 a5 	& . 
	ld l,10							; set Try Counter - try to read 10 times						;52ef	2e 0a 	. . 
	jr IDAM_SetTrack				; set requested Track on Drive and start read					;52f1	18 0b 	. . 
ResetTrackTo0:
	ld l,10							; set Try Counter - try to read 10 times						;52f3	2e 0a 	. . 
	ld (iy+PHASE),%00010001			; reset Step Motor lines to 0001-0001 							;52f5	fd 36 38 11 	. 6 8 . 
; -- move Head to Track 00
	ld b,40							; max 40 tracks to Step Out										;52f9	06 28 	. ( 
	call STPOUT						; Track step out												;52fb	cd e6 5d 	. . ] 


;***************************************************************************************************
; Setup Floppy Drive to Read requested Track
IDAM_SetTrack:
	ld a,(iy+TRCK)					; a - requested track number									;52fe	fd 7e 12 	. ~ . 
	sub (iy+DTRCK)					; calculate difference (tracks to step in/out)					;5301	fd 96 14 	. . . 
	jr z,IDAM_TrackIsSet			; no difference - track is already set							;5304	28 1a 	( . 
	jp p,IDAM_NeedStepIn			; reqested track is greater - need to Step In 					;5306	f2 14 53 	. . S 
; -- requested track is less than current - need to Step Out
.needStepOut
	neg								; get positive value of difference								;5309	ed 44 	. D 
	ld b,a							; b - number of tracks to Step Out								;530b	47 	G 
	call STPOUT						; move R/W Head on drive to req track							;530c	cd e6 5d 	. . ] 
	jr IDAM_TrackIsSet				; track is set - calculate T+S checksum and start read	 		;530f	18 0f 	. . 

IDAM_BreakExit:
	jp RD_BreakError				; set BREAK Error and return ----------------------------------	;5311	c3 9f 5d 	. . ] 

IDAM_NeedStepIn:
; -- reqested track is greater than current - need to Step In
	ld b,a							; b - number of tracks to Step In								;5314	47 	G 
	call STPIN						; move R/W Head on drive to req track							;5315	cd b3 5d 	. . ] 
; -- wait delay 100 ms
	push bc							; save bc														;5318	c5 	. 
	ld bc,100						; 100 ms to delay												;5319	01 64 00 	. d . 
	call DLY						; delay 100 ms													;531c	cd a3 5d 	. . ] 
	pop bc							; restore bc													;531f	c1 	. 
IDAM_TrackIsSet:
	ld c,FLPOOL						; I/O Port address to pool clock		 						;5320	0e 12 	. . 
	ld a,(iy+TRCK)					; a - track number												;5322	fd 7e 12 	. ~ . 
	add a,(iy+SCTR)					; add - sector number											;5325	fd 86 11 	. . . 
	ld d,a							; d = checksum													;5328	57 	W 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register)				;5329	db 11 	. . 
.wait:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;532b	ed 78 	. x 
	jp p,.wait						; wait until Clock BIt = 1										;532d	f2 2b 53 	. + S 
	nop								; spare 16 clock cycles - short delay							;5330	00 	. 
	nop																								;5331	00 	. 
	nop																								;5332	00 	. 
	nop																								;5333	00 	. 


;***************************************************************************************************
; Find GAP1
; Read incomming bistream from Floppy Disk until $80 value is found or BREAK key pressed
; NOTE: In order to read 1 byte from FDC we have to read FLDATA register 8 times (bit by bit)
;       FLDATA hardware register will be shifted every time we read it.

; ---------- [1] --- read bits from Disk until $80 received
IDAM_WaitFor80:
; -- test if BREAK key is pressed
	ld a,(BreakKeybRow)				; read Keyboard Row with BREAK key								;5334	3a df 68 	: . h 
	and BreakKeybMask				; mask only BREAK key - if 0 -> key is pressed					;5337	e6 04 	. . 
	jr z,IDAM_BreakExit				; yes - exit reading											;5339	28 d6 	( . 

; -- read data (bit)
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register)				;533b	db 11 	. . 
	ld b,a							; b - store byte 												;533d	47 	G 
.waitClockBit:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;533e	ed 78 	. x 
	jp p,.waitClockBit				; wait until Clock BIt = 1										;5340	f2 3e 53 	. > S 
; -- test if we have $80 received
	ld a,b							; byte being received											;5343	78 	x 
	cp $80							; is this $80 - GAP1 start sequence								;5344	fe 80 	. . 
	jp nz,IDAM_WaitFor80			; no - keep reding until $80 received (or BREAK key pressed)	;5346	c2 34 53 	. 4 S 

; -- we have $80 received - next byte can be:
; $80 - still GAP1 byte -> keep reading
; other - end of GAP1 -> go to IDAM sequence read
.readByte:
	nop								; delay 4 clock cycles											;5349	00 	. 
	nop								; delay 4 clock cycles											;534a	00 	. 
	nop								; delay 4 clock cycles											;534b	00 	. 
	ld a,0							; delay 7 clock cycles											;534c	3e 00 	> . 
	ld a,0							; delay 7 clock cycles	(26 in total)							;534e	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;5350	db 11 	. . 
.waitClockBit1:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5352	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;5354	f2 52 53 	. R S 
	dec hl							; delay 6 clock cycles											;5357	2b 	+ 
	inc hl							; delay 6 clock cycles											;5358	23 	# 
	dec hl							; delay 6 clock cycles											;5359	2b 	+ 
	inc hl							; delay 6 clock cycles											;535a	23 	# 
	dec hl							; delay 6 clock cycles											;535b	2b 	+ 
	inc hl							; delay 6 clock cycles											;535c	23 	# 
	nop								; delay 4 clock cycles											;535d	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;535e	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;5360	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5362	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;5364	f2 62 53 	. b S 
	dec hl							; delay 6 clock cycles											;5367	2b 	+ 
	inc hl							; delay 6 clock cycles											;5368	23 	# 
	dec hl							; delay 6 clock cycles											;5369	2b 	+ 
	inc hl							; delay 6 clock cycles											;536a	23 	# 
	dec hl							; delay 6 clock cycles											;536b	2b 	+ 
	inc hl							; delay 6 clock cycles											;536c	23 	# 
	nop								; delay 4 clock cycles											;536d	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;536e	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;5370	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5372	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;5374	f2 72 53 	. r S 
	dec hl							; delay 6 clock cycles											;5377	2b 	+ 
	inc hl							; delay 6 clock cycles											;5378	23 	# 
	dec hl							; delay 6 clock cycles											;5379	2b 	+ 
	inc hl							; delay 6 clock cycles											;537a	23 	# 
	dec hl							; delay 6 clock cycles											;537b	2b 	+ 
	inc hl							; delay 6 clock cycles											;537c	23 	# 
	nop								; delay 4 clock cycles											;537d	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;537e	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;5380	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5382	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;5384	f2 82 53 	. . S 
	dec hl							; delay 6 clock cycles											;5387	2b 	+ 
	inc hl							; delay 6 clock cycles											;5388	23 	# 
	dec hl							; delay 6 clock cycles											;5389	2b 	+ 
	inc hl							; delay 6 clock cycles											;538a	23 	# 
	dec hl							; delay 6 clock cycles											;538b	2b 	+ 
	inc hl							; delay 6 clock cycles											;538c	23 	# 
	nop								; delay 6 clock cycles											;538d	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;538e	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;5390	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5392	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;5394	f2 92 53 	. . S 
	dec hl							; delay 6 clock cycles											;5397	2b 	+ 
	inc hl							; delay 6 clock cycles											;5398	23 	# 
	dec hl							; delay 6 clock cycles											;5399	2b 	+ 
	inc hl							; delay 6 clock cycles											;539a	23 	# 
	dec hl							; delay 6 clock cycles											;539b	2b 	+ 
	inc hl							; delay 6 clock cycles											;539c	23 	# 
	nop								; delay 4 clock cycles											;539d	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;539e	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;53a0	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;53a2	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;53a4	f2 a2 53 	. . S 
	dec hl							; delay 6 clock cycles											;53a7	2b 	+ 
	inc hl							; delay 6 clock cycles											;53a8	23 	# 
	dec hl							; delay 6 clock cycles											;53a9	2b 	+ 
	inc hl							; delay 6 clock cycles											;53aa	23 	# 
	dec hl							; delay 6 clock cycles											;53ab	2b 	+ 
	inc hl							; delay 6 clock cycles											;53ac	23 	# 
	nop								; delay 4 clock cycles											;53ad	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;53ae	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;53b0	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;53b2	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;53b4	f2 b2 53 	. . S 
	dec hl							; delay 6 clock cycles											;53b7	2b 	+ 
	inc hl							; delay 6 clock cycles											;53b8	23 	# 
	dec hl							; delay 6 clock cycles											;53b9	2b 	+ 
	inc hl							; delay 6 clock cycles											;53ba	23 	# 
	dec hl							; delay 6 clock cycles											;53bb	2b 	+ 
	inc hl							; delay 6 clock cycles											;53bc	23 	# 
	nop								; delay 4 clock cycles											;53bd	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;53be	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 0]		;53c0	db 11 	. . 
	ld b,a							; store for compare												;53c2	47 	G 
.waitClockBit8:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;53c3	ed 78 	. x 
	jp p,.waitClockBit8				; wait until Clock BIt = 1										;53c5	f2 c3 53 	. . S 



; -- We have 1 byte read - if 80 then still reading GAP1
	ld a,b							; a - byte from Floppy Disk										;53c8	78 	x 
	cp $80							; is it still $80 - GAP1 sequence byte?							;53c9	fe 80 	. . 
	jp z,.readByte					; yes - read next byte from disk								;53cb	ca 49 53 	. I S 
; -- byte from disk is NOT $80 (expected 00 but not verified)


;***************************************************************************************************
;
; Read IDAM sequence 1st byte - $fe
;

; ---------- [2] --- read byte FE - fist in IDAM sequence

IDAM_Read_FE:
	nop								; delay 4 clock cycles											;53ce	00 	. 
	nop								; delay 4 clock cycles											;53cf	00 	. 
	nop								; delay 4 clock cycles											;53d0	00 	. 
	ld a,0							; delay 7 clock cycles											;53d1	3e 00 	> . 
	ld a,0							; delay 7 clock cycles	(26 in total)							;53d3	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;53d5	db 11 	. . 
.waitClockBit1:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;53d7	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;53d9	f2 d7 53 	. . S 
	dec hl							; delay 6 clock cycles											;53dc	2b 	+ 
	inc hl							; delay 6 clock cycles											;53dd	23 	# 
	dec hl							; delay 6 clock cycles											;53de	2b 	+ 
	inc hl							; delay 6 clock cycles											;53df	23 	# 
	dec hl							; delay 6 clock cycles											;53e0	2b 	+ 
	inc hl							; delay 6 clock cycles											;53e1	23 	# 
	nop								; delay 4 clock cycles											;53e2	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;53e3	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;53e5	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;53e7	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;53e9	f2 e7 53 	. . S 
	dec hl							; delay 6 clock cycles											;53ec	2b 	+ 
	inc hl							; delay 6 clock cycles											;53ed	23 	# 
	dec hl							; delay 6 clock cycles											;53ee	2b 	+ 
	inc hl							; delay 6 clock cycles											;53ef	23 	# 
	dec hl							; delay 6 clock cycles											;53f0	2b 	+ 
	inc hl							; delay 6 clock cycles											;53f1	23 	# 
	nop								; delay 4 clock cycles											;53f2	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;53f3	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;53f5	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;53f7	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;53f9	f2 f7 53 	. . S 
	dec hl							; delay 6 clock cycles											;53fc	2b 	+ 
	inc hl							; delay 6 clock cycles											;53fd	23 	# 
	dec hl							; delay 6 clock cycles											;53fe	2b 	+ 
	inc hl							; delay 6 clock cycles											;53ff	23 	# 
	dec hl							; delay 6 clock cycles											;5400	2b 	+ 
	inc hl							; delay 6 clock cycles											;5401	23 	# 
	nop								; delay 4 clock cycles											;5402	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5403	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;5405	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5407	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;5409	f2 07 54 	. . T 
	dec hl							; delay 6 clock cycles											;540c	2b 	+ 
	inc hl							; delay 6 clock cycles											;540d	23 	# 
	dec hl							; delay 6 clock cycles											;540e	2b 	+ 
	inc hl							; delay 6 clock cycles											;540f	23 	# 
	dec hl							; delay 6 clock cycles											;5410	2b 	+ 
	inc hl							; delay 6 clock cycles											;5411	23 	# 
	nop								; delay 4 clock cycles											;5412	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5413	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;5415	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5417	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;5419	f2 17 54 	. . T 
	dec hl							; delay 6 clock cycles											;541c	2b 	+ 
	inc hl							; delay 6 clock cycles											;541d	23 	# 
	dec hl							; delay 6 clock cycles											;541e	2b 	+ 
	inc hl							; delay 6 clock cycles											;541f	23 	# 
	dec hl							; delay 6 clock cycles											;5420	2b 	+ 
	inc hl							; delay 6 clock cycles											;5421	23 	# 
	nop								; delay 4 clock cycles											;5422	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5423	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;5425	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5427	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;5429	f2 27 54 	. ' T 
	dec hl							; delay 6 clock cycles											;542c	2b 	+ 
	inc hl							; delay 6 clock cycles											;542d	23 	# 
	dec hl							; delay 6 clock cycles											;542e	2b 	+ 
	inc hl							; delay 6 clock cycles											;542f	23 	# 
	dec hl							; delay 6 clock cycles											;5430	2b 	+ 
	inc hl							; delay 6 clock cycles											;5431	23 	# 
	nop								; delay 4 clock cycles											;5432	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5433	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;5435	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5437	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;5439	f2 37 54 	. 7 T 
	dec hl							; delay 6 clock cycles											;543c	2b 	+ 
	inc hl							; delay 6 clock cycles											;543d	23 	# 
	dec hl							; delay 6 clock cycles											;543e	2b 	+ 
	inc hl							; delay 6 clock cycles											;543f	23 	# 
	dec hl							; delay 6 clock cycles											;5440	2b 	+ 
	inc hl							; delay 6 clock cycles											;5441	23 	# 
	nop								; delay 4 clock cycles											;5442	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5443	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 0]		;5445	db 11 	. . 
	ld b,a							; store for compare												;5447	47 	G 
.waitClockBit8:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5448	ed 78 	. x 
	jp p,.waitClockBit8				; wait until Clock BIt = 1										;544a	f2 48 54 	. H T 

; -- We have 1st byte read (expected $fe)
	ld a,b							; a - byte from Floppy Disk										;544d	78 	x 
	cp $fe							; is it FE (first byte of IDAM)?								;544e	fe fe 	. . 
	jp nz,IDAM_WaitFor80			; no - start over and find byte = $80							;5450	c2 34 53 	. 4 S 

;***************************************************************************************************
;
; Read IDAM sequence 2nd byte - $e7
;

; ---------- [3] --- read byte E7 - second in IDAM sequence

IDAM_Read_E7:
	nop								; delay 4 clock cycles											;5453	00 	. 
	nop								; delay 4 clock cycles											;5454	00 	. 
	nop								; delay 4 clock cycles											;5455	00 	. 
	ld a,0							; delay 7 clock cycles											;5456	3e 00 	> . 
	ld a,0							; delay 7 clock cycles	(26 in total)							;5458	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;545a	db 11 	. . 
.waitClockBit1:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;545c	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;545e	f2 5c 54 	. \ T 
	dec hl							; delay 6 clock cycles											;5461	2b 	+ 
	inc hl							; delay 6 clock cycles											;5462	23 	# 
	dec hl							; delay 6 clock cycles											;5463	2b 	+ 
	inc hl							; delay 6 clock cycles											;5464	23 	# 
	dec hl							; delay 6 clock cycles											;5465	2b 	+ 
	inc hl							; delay 6 clock cycles											;5466	23 	# 
	nop								; delay 4 clock cycles											;5467	00 	. 
	ld a,0							; delay 7 clock cycles (47 in total)							;5468	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;546a	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;546c	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;546e	f2 6c 54 	. l T 
	dec hl							; delay 6 clock cycles											;5471	2b 	+ 
	inc hl							; delay 6 clock cycles											;5472	23 	# 
	dec hl							; delay 6 clock cycles											;5473	2b 	+ 
	inc hl							; delay 6 clock cycles											;5474	23 	# 
	dec hl							; delay 6 clock cycles											;5475	2b 	+ 
	inc hl							; delay 6 clock cycles											;5476	23 	# 
	nop								; delay 4 clock cycles											;5477	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5478	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;547a	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;547c	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;547e	f2 7c 54 	. | T 
	dec hl							; delay 6 clock cycles											;5481	2b 	+ 
	inc hl							; delay 6 clock cycles											;5482	23 	# 
	dec hl							; delay 6 clock cycles											;5483	2b 	+ 
	inc hl							; delay 6 clock cycles											;5484	23 	# 
	dec hl							; delay 6 clock cycles											;5485	2b 	+ 
	inc hl							; delay 6 clock cycles											;5486	23 	# 
	nop								; delay 4 clock cycles											;5487	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5488	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;548a	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;548c	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;548e	f2 8c 54 	. . T 
	dec hl							; delay 6 clock cycles											;5491	2b 	+ 
	inc hl							; delay 6 clock cycles											;5492	23 	# 
	dec hl							; delay 6 clock cycles											;5493	2b 	+ 
	inc hl							; delay 6 clock cycles											;5494	23 	# 
	dec hl							; delay 6 clock cycles											;5495	2b 	+ 
	inc hl							; delay 6 clock cycles											;5496	23 	# 
	nop								; delay 4 clock cycles											;5497	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5498	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;549a	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;549c	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;549e	f2 9c 54 	. . T 
	dec hl							; delay 6 clock cycles											;54a1	2b 	+ 
	inc hl							; delay 6 clock cycles											;54a2	23 	# 
	dec hl							; delay 6 clock cycles											;54a3	2b 	+ 
	inc hl							; delay 6 clock cycles											;54a4	23 	# 
	dec hl							; delay 6 clock cycles											;54a5	2b 	+ 
	inc hl							; delay 6 clock cycles											;54a6	23 	# 
	nop								; delay 4 clock cycles											;54a7	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;54a8	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;54aa	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;54ac	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;54ae	f2 ac 54 	. . T 
	dec hl							; delay 6 clock cycles											;54b1	2b 	+ 
	inc hl							; delay 6 clock cycles											;54b2	23 	# 
	dec hl							; delay 6 clock cycles											;54b3	2b 	+ 
	inc hl							; delay 6 clock cycles											;54b4	23 	# 
	dec hl							; delay 6 clock cycles											;54b5	2b 	+ 
	inc hl							; delay 6 clock cycles											;54b6	23 	# 
	nop								; delay 4 clock cycles											;54b7	00 	. 
	ld a,0							; delay 7 clock cycles											;54b8	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;54ba	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;54bc	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;54be	f2 bc 54 	. . T 
	dec hl							; delay 6 clock cycles											;54c1	2b 	+ 
	inc hl							; delay 6 clock cycles											;54c2	23 	# 
	dec hl							; delay 6 clock cycles											;54c3	2b 	+ 
	inc hl							; delay 6 clock cycles											;54c4	23 	# 
	dec hl							; delay 6 clock cycles											;54c5	2b 	+ 
	inc hl							; delay 6 clock cycles											;54c6	23 	# 
	nop								; delay 4 clock cycles											;54c7	00 	. 
	ld a,0							; delay 7 clock cycles											;54c8	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 0]		;54ca	db 11 	. . 
	ld b,a							; store for compare												;54cc	47 	G 
.waitClockBit8:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;54cd	ed 78 	. x 
	jp p,.waitClockBit8				; wait until Clock BIt = 1										;54cf	f2 cd 54 	. . T 

; -- We have 2nd byte read (expected $e7)
	ld a,b							; a - byte from Floppy Disk										;54d2	78 	x 
	cp $e7							; is it E7 (second byte of IDAM)?								;54d3	fe e7 	. . 
	jp nz,IDAM_WaitFor80			; no - start over and find byte = $80							;54d5	c2 34 53 	. 4 S 


;***************************************************************************************************
;
; Read IDAM sequence 3rd byte - $18
;

; ---------- [4] --- read byte 18 - third in IDAM sequence

IDAM_Read_18:
	nop								; delay 4 clock cycles											;54d8	00 	. 
	nop								; delay 4 clock cycles											;54d9	00 	. 
	nop								; delay 4 clock cycles											;54da	00 	. 
	ld a,0							; delay 7 clock cycles											;54db	3e 00 	> . 
	ld a,0							; delay 7 clock cycles	(26 in total)							;54dd	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;54df	db 11 	. . 
.waitClockBit1:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;54e1	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;54e3	f2 e1 54 	. . T 
	dec hl							; delay 6 clock cycles											;54e6	2b 	+ 
	inc hl							; delay 6 clock cycles											;54e7	23 	# 
	dec hl							; delay 6 clock cycles											;54e8	2b 	+ 
	inc hl							; delay 6 clock cycles											;54e9	23 	# 
	dec hl							; delay 6 clock cycles											;54ea	2b 	+ 
	inc hl							; delay 6 clock cycles											;54eb	23 	# 
	nop								; delay 4 clock cycles											;54ec	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;54ed	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;54ef	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;54f1	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;54f3	f2 f1 54 	. . T 
	dec hl							; delay 6 clock cycles											;54f6	2b 	+ 
	inc hl							; delay 6 clock cycles											;54f7	23 	# 
	dec hl							; delay 6 clock cycles											;54f8	2b 	+ 
	inc hl							; delay 6 clock cycles											;54f9	23 	# 
	dec hl							; delay 6 clock cycles											;54fa	2b 	+ 
	inc hl							; delay 6 clock cycles											;54fb	23 	# 
	nop								; delay 4 clock cycles											;54fc	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;54fd	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;54ff	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5501	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;5503	f2 01 55 	. . U 
	dec hl							; delay 6 clock cycles											;5506	2b 	+ 
	inc hl							; delay 6 clock cycles											;5507	23 	# 
	dec hl							; delay 6 clock cycles											;5508	2b 	+ 
	inc hl							; delay 6 clock cycles											;5509	23 	# 
	dec hl							; delay 6 clock cycles											;550a	2b 	+ 
	inc hl							; delay 6 clock cycles											;550b	23 	# 
	nop								; delay 4 clock cycles											;550c	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;550d	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;550f	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5511	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;5513	f2 11 55 	. . U 
	dec hl							; delay 6 clock cycles											;5516	2b 	+ 
	inc hl							; delay 6 clock cycles											;5517	23 	# 
	dec hl							; delay 6 clock cycles											;5518	2b 	+ 
	inc hl							; delay 6 clock cycles											;5519	23 	# 
	dec hl							; delay 6 clock cycles											;551a	2b 	+ 
	inc hl							; delay 6 clock cycles											;551b	23 	# 
	nop								; delay 4 clock cycles											;551c	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;551d	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;551f	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5521	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;5523	f2 21 55 	. ! U 
	dec hl							; delay 6 clock cycles											;5526	2b 	+ 
	inc hl							; delay 6 clock cycles											;5527	23 	# 
	dec hl							; delay 6 clock cycles											;5528	2b 	+ 
	inc hl							; delay 6 clock cycles											;5529	23 	# 
	dec hl							; delay 6 clock cycles											;552a	2b 	+ 
	inc hl							; delay 6 clock cycles											;552b	23 	# 
	nop								; delay 4 clock cycles											;552c	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;552d	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;552f	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5531	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;5533	f2 31 55 	. 1 U 
	dec hl							; delay 6 clock cycles											;5536	2b 	+ 
	inc hl							; delay 6 clock cycles											;5537	23 	# 
	dec hl							; delay 6 clock cycles											;5538	2b 	+ 
	inc hl							; delay 6 clock cycles											;5539	23 	# 
	dec hl							; delay 6 clock cycles											;553a	2b 	+ 
	inc hl							; delay 6 clock cycles											;553b	23 	# 
	nop								; delay 4 clock cycles											;553c	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;553d	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;553f	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5541	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;5543	f2 41 55 	. A U 
	dec hl							; delay 6 clock cycles											;5546	2b 	+ 
	inc hl							; delay 6 clock cycles											;5547	23 	# 
	dec hl							; delay 6 clock cycles											;5548	2b 	+ 
	inc hl							; delay 6 clock cycles											;5549	23 	# 
	dec hl							; delay 6 clock cycles											;554a	2b 	+ 
	inc hl							; delay 6 clock cycles											;554b	23 	# 
	nop								; delay 4 clock cycles											;554c	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;554d	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 0]		;554f	db 11 	. . 
	ld b,a							; store for compare												;5551	47 	G 
.waitClockBit8:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5552	ed 78 	. x 
	jp p,.waitClockBit8				; wait until Clock BIt = 1										;5554	f2 52 55 	. R U 

; -- We have 3rd byte read (expected $18)
	ld a,b							; a - byte from Floppy Disk										;5557	78 	x 
	cp $18							; is it 18 (third byte of IDAM)?								;5558	fe 18 	. . 
	jp nz,IDAM_WaitFor80			; no - start over and find byte = $80							;555a	c2 34 53 	. 4 S 

;***************************************************************************************************
;
; Read IDAM sequence 4th byte - $c3
;

; ---------- [5] --- read byte C3 - forth in IDAM sequence

IDAM_Read_C3:
	nop								; delay 4 clock cycles											;555d	00 	. 
	nop								; delay 4 clock cycles											;555e	00 	. 
	nop								; delay 4 clock cycles											;555f	00 	. 
	ld a,0							; delay 7 clock cycles											;5560	3e 00 	> . 
	ld a,0							; delay 7 clock cycles	(26 in total)							;5562	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;5564	db 11 	. . 
.waitClockBit1:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5566	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;5568	f2 66 55 	. f U 
	dec hl							; delay 6 clock cycles											;556b	2b 	+ 
	inc hl							; delay 6 clock cycles											;556c	23 	# 
	dec hl							; delay 6 clock cycles											;556d	2b 	+ 
	inc hl							; delay 6 clock cycles											;556e	23 	# 
	dec hl							; delay 6 clock cycles											;556f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5570	23 	# 
	nop								; delay 4 clock cycles											;5571	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5572	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;5574	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5576	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;5578	f2 76 55 	. v U 
	dec hl							; delay 6 clock cycles											;557b	2b 	+ 
	inc hl							; delay 6 clock cycles											;557c	23 	# 
	dec hl							; delay 6 clock cycles											;557d	2b 	+ 
	inc hl							; delay 6 clock cycles											;557e	23 	# 
	dec hl							; delay 6 clock cycles											;557f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5580	23 	# 
	nop								; delay 4 clock cycles											;5581	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5582	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;5584	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5586	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;5588	f2 86 55 	. . U 
	dec hl							; delay 6 clock cycles											;558b	2b 	+ 
	inc hl							; delay 6 clock cycles											;558c	23 	# 
	dec hl							; delay 6 clock cycles											;558d	2b 	+ 
	inc hl							; delay 6 clock cycles											;558e	23 	# 
	dec hl							; delay 6 clock cycles											;558f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5590	23 	# 
	nop								; delay 4 clock cycles											;5591	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5592	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;5594	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5596	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;5598	f2 96 55 	. . U 
	dec hl							; delay 6 clock cycles											;559b	2b 	+ 
	inc hl							; delay 6 clock cycles											;559c	23 	# 
	dec hl							; delay 6 clock cycles											;559d	2b 	+ 
	inc hl							; delay 6 clock cycles											;559e	23 	# 
	dec hl							; delay 6 clock cycles											;559f	2b 	+ 
	inc hl							; delay 6 clock cycles											;55a0	23 	# 
	nop								; delay 4 clock cycles											;55a1	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;55a2	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;55a4	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;55a6	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;55a8	f2 a6 55 	. . U 
	dec hl							; delay 6 clock cycles											;55ab	2b 	+ 
	inc hl							; delay 6 clock cycles											;55ac	23 	# 
	dec hl							; delay 6 clock cycles											;55ad	2b 	+ 
	inc hl							; delay 6 clock cycles											;55ae	23 	# 
	dec hl							; delay 6 clock cycles											;55af	2b 	+ 
	inc hl							; delay 6 clock cycles											;55b0	23 	# 
	nop								; delay 4 clock cycles											;55b1	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;55b2	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;55b4	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;55b6	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;55b8	f2 b6 55 	. . U 
	dec hl							; delay 6 clock cycles											;55bb	2b 	+ 
	inc hl							; delay 6 clock cycles											;55bc	23 	# 
	dec hl							; delay 6 clock cycles											;55bd	2b 	+ 
	inc hl							; delay 6 clock cycles											;55be	23 	# 
	dec hl							; delay 6 clock cycles											;55bf	2b 	+ 
	inc hl							; delay 6 clock cycles											;55c0	23 	# 
	nop								; delay 4 clock cycles											;55c1	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;55c2	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;55c4	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;55c6	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;55c8	f2 c6 55 	. . U 
	dec hl							; delay 6 clock cycles											;55cb	2b 	+ 
	inc hl							; delay 6 clock cycles											;55cc	23 	# 
	dec hl							; delay 6 clock cycles											;55cd	2b 	+ 
	inc hl							; delay 6 clock cycles											;55ce	23 	# 
	dec hl							; delay 6 clock cycles											;55cf	2b 	+ 
	inc hl							; delay 6 clock cycles											;55d0	23 	# 
	nop								; delay 4 clock cycles											;55d1	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;55d2	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 0]		;55d4	db 11 	. . 
	ld b,a							; store for compare												;55d6	47 	G 
.waitClockBit8:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;55d7	ed 78 	. x 
	jp p,.waitClockBit8				; wait until Clock BIt = 1										;55d9	f2 d7 55 	. . U 

; -- We have 4th byte read (expected $c3)

	ld a,b							; a - byte from Floppy Disk										;55dc	78 	x 
	cp $c3							; is it c3 (fourth byte of IDAM)?								;55dd	fe c3 	. . 
	jp nz,IDAM_WaitFor80			; no - start over and find byte = $80							;55df	c2 34 53 	. 4 S 


;***************************************************************************************************
;
; Read Track Number from IDAM sequence
;

; ---------- [6] --- read Track Number

IDAM_Read_TrkNo:
	nop								; delay 4 clock cycles											;55e2	00 	. 
	nop								; delay 4 clock cycles											;55e3	00 	. 
	nop								; delay 4 clock cycles											;55e4	00 	. 
	ld a,0							; delay 7 clock cycles											;55e5	3e 00 	> . 
	ld a,0							; delay 7 clock cycles	(26 in total)							;55e7	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;55e9	db 11 	. . 
.waitClockBit1:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;55eb	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;55ed	f2 eb 55 	. . U 
	dec hl							; delay 6 clock cycles											;55f0	2b 	+ 
	inc hl							; delay 6 clock cycles											;55f1	23 	# 
	dec hl							; delay 6 clock cycles											;55f2	2b 	+ 
	inc hl							; delay 6 clock cycles											;55f3	23 	# 
	dec hl							; delay 6 clock cycles											;55f4	2b 	+ 
	inc hl							; delay 6 clock cycles											;55f5	23 	# 
	nop								; delay 4 clock cycles											;55f6	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;55f7	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;55f9	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;55fb	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;55fd	f2 fb 55 	. . U 
	dec hl							; delay 6 clock cycles											;5600	2b 	+ 
	inc hl							; delay 6 clock cycles											;5601	23 	# 
	dec hl							; delay 6 clock cycles											;5602	2b 	+ 
	inc hl							; delay 6 clock cycles											;5603	23 	# 
	dec hl							; delay 6 clock cycles											;5604	2b 	+ 
	inc hl							; delay 6 clock cycles											;5605	23 	# 
	nop								; delay 4 clock cycles											;5606	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5607	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;5609	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;560b	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;560d	f2 0b 56 	. . V 
	dec hl							; delay 6 clock cycles											;5610	2b 	+ 
	inc hl							; delay 6 clock cycles											;5611	23 	# 
	dec hl							; delay 6 clock cycles											;5612	2b 	+ 
	inc hl							; delay 6 clock cycles											;5613	23 	# 
	dec hl							; delay 6 clock cycles											;5614	2b 	+ 
	inc hl							; delay 6 clock cycles											;5615	23 	# 
	nop								; delay 4 clock cycles											;5616	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5617	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;5619	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;561b	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;561d	f2 1b 56 	. . V 
	dec hl							; delay 6 clock cycles											;5620	2b 	+ 
	inc hl							; delay 6 clock cycles											;5621	23 	# 
	dec hl							; delay 6 clock cycles											;5622	2b 	+ 
	inc hl							; delay 6 clock cycles											;5623	23 	# 
	dec hl							; delay 6 clock cycles											;5624	2b 	+ 
	inc hl							; delay 6 clock cycles											;5625	23 	# 
	nop								; delay 4 clock cycles											;5626	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5627	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;5629	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;562b	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;562d	f2 2b 56 	. + V 
	dec hl							; delay 6 clock cycles											;5630	2b 	+ 
	inc hl							; delay 6 clock cycles											;5631	23 	# 
	dec hl							; delay 6 clock cycles											;5632	2b 	+ 
	inc hl							; delay 6 clock cycles											;5633	23 	# 
	dec hl							; delay 6 clock cycles											;5634	2b 	+ 
	inc hl							; delay 6 clock cycles											;5635	23 	# 
	nop								; delay 4 clock cycles											;5636	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5637	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;5639	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;563b	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;563d	f2 3b 56 	. ; V 
	dec hl							; delay 6 clock cycles											;5640	2b 	+ 
	inc hl							; delay 6 clock cycles											;5641	23 	# 
	dec hl							; delay 6 clock cycles											;5642	2b 	+ 
	inc hl							; delay 6 clock cycles											;5643	23 	# 
	dec hl							; delay 6 clock cycles											;5644	2b 	+ 
	inc hl							; delay 6 clock cycles											;5645	23 	# 
	nop								; delay 4 clock cycles											;5646	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5647	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;5649	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;564b	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;564d	f2 4b 56 	. K V 
	ld a,(iy+TRCK)					; a - requested track number 									;5650	fd 7e 12 	. ~ . 
	ld b,a							; b - requested track number									;5653	47 	G 
	nop								; delay 4 clock cycles											;5654	00 	. 
	jp .continue1					; delay 10 clock cycles											;5655	c3 58 56 	. X V 
.continue1:
	jp .continue2					; delay 10 clock cycles											;5658	c3 5b 56 	. [ V 
.continue2:
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register)  [bit 0]		;565b	db 11 	. . 
	ex af,af'						; save a (byte from Floppy Disk) in alt register				;565d	08 	. 
.waitClockBit8:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;565e	ed 78 	. x 
	jp p,.waitClockBit8				; wait until Clock BIt = 1										;5660	f2 5e 56 	. ^ V 

; -- We have Track number byte read (expected the same as requested)

	ex af,af'						; restore a - track number read from disk 						;5663	08 	. 
	cp b							; is the same as requested (in IY+TRCK)							;5664	b8 	. 
	jp z,IDAM_Read_SecNo			; yes - continue to read Sector number 							;5665	ca 6f 56 	. o V 

; -- wrong track number

	dec l							; decrement Try Counter - is it 0?								;5668	2d 	- 
	jp nz,IDAM_SetTrack				; no - set Track on Drive and start again						;5669	c2 fe 52 	. . R 
	jp ResetTrackTo0				; yes - no more try - Reset Track to 0 and try 10 times again 	;566c	c3 f3 52 	. . R 


;***************************************************************************************************
;
; Read Sector Number from IDAM sequence
;

; ---------- [7] --- read Sector Number

IDAM_Read_SecNo:
	nop								; delay 4 clock cycles											;566f	00 	. 
	nop								; delay 4 clock cycles											;5670	00 	. 
	nop								; delay 4 clock cycles											;5671	00 	. 
	jp .continue					; delay 10 clock cycles 										;5672	c3 75 56 	. u V 
.continue:
	ld a,0							; delay 7 clock cycles											;5675	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;5677	db 11 	. . 
.waitClockBit1:
	in a,(c)						; read Clock Bit from Flopy Drive								;5679	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;567b	f2 79 56 	. y V 
	dec hl							; delay 6 clock cycles											;567e	2b 	+ 
	inc hl							; delay 6 clock cycles											;567f	23 	# 
	dec hl							; delay 6 clock cycles											;5680	2b 	+ 
	inc hl							; delay 6 clock cycles											;5681	23 	# 
	dec hl							; delay 6 clock cycles											;5682	2b 	+ 
	inc hl							; delay 6 clock cycles											;5683	23 	# 
	nop								; delay 4 clock cycles											;5684	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5685	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;5687	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5689	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;568b	f2 89 56 	. . V 
	dec hl							; delay 6 clock cycles											;568e	2b 	+ 
	inc hl							; delay 6 clock cycles											;568f	23 	# 
	dec hl							; delay 6 clock cycles											;5690	2b 	+ 
	inc hl							; delay 6 clock cycles											;5691	23 	# 
	dec hl							; delay 6 clock cycles											;5692	2b 	+ 
	inc hl							; delay 6 clock cycles											;5693	23 	# 
	nop								; delay 4 clock cycles											;5694	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5695	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;5697	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5699	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;569b	f2 99 56 	. . V 
	dec hl							; delay 6 clock cycles											;569e	2b 	+ 
	inc hl							; delay 6 clock cycles											;569f	23 	# 
	dec hl							; delay 6 clock cycles											;56a0	2b 	+ 
	inc hl							; delay 6 clock cycles											;56a1	23 	# 
	dec hl							; delay 6 clock cycles											;56a2	2b 	+ 
	inc hl							; delay 6 clock cycles											;56a3	23 	# 
	nop								; delay 4 clock cycles											;56a4	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;56a5	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;56a7	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;56a9	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;56ab	f2 a9 56 	. . V 
	dec hl							; delay 6 clock cycles											;56ae	2b 	+ 
	inc hl							; delay 6 clock cycles											;56af	23 	# 
	dec hl							; delay 6 clock cycles											;56b0	2b 	+ 
	inc hl							; delay 6 clock cycles											;56b1	23 	# 
	dec hl							; delay 6 clock cycles											;56b2	2b 	+ 
	inc hl							; delay 6 clock cycles											;56b3	23 	# 
	nop								; delay 4 clock cycles											;56b4	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;56b5	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;56b7	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;56b9	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;56bb	f2 b9 56 	. . V 
	dec hl							; delay 6 clock cycles											;56be	2b 	+ 
	inc hl							; delay 6 clock cycles											;56bf	23 	# 
	dec hl							; delay 6 clock cycles											;56c0	2b 	+ 
	inc hl							; delay 6 clock cycles											;56c1	23 	# 
	dec hl							; delay 6 clock cycles											;56c2	2b 	+ 
	inc hl							; delay 6 clock cycles											;56c3	23 	# 
	nop								; delay 4 clock cycles											;56c4	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;56c5	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;56c7	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;56c9	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;56cb	f2 c9 56 	. . V 
	dec hl							; delay 6 clock cycles											;56ce	2b 	+ 
	inc hl							; delay 6 clock cycles											;56cf	23 	# 
	dec hl							; delay 6 clock cycles											;56d0	2b 	+ 
	inc hl							; delay 6 clock cycles											;56d1	23 	# 
	dec hl							; delay 6 clock cycles											;56d2	2b 	+ 
	inc hl							; delay 6 clock cycles											;56d3	23 	# 
	nop								; delay 4 clock cycles											;56d4	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;56d5	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;56d7	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;56d9	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;56db	f2 d9 56 	. . V 
	ld a,(iy+SCTR)					; a - requested sector number 									;56de	fd 7e 11 	. ~ . 
	ld b,a							; b - requested sector number 									;56e1	47 	G 
	nop								; delay 4 clock cycles											;56e2	00 	. 
	jp .continue1					; delay 10 clock cycles											;56e3	c3 e6 56 	. . V 
.continue1:
	jp .continue2					; delay 10 clock cycles											;56e6	c3 e9 56 	. . V 
.continue2:
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 0]		;56e9	db 11 	. . 
	ex af,af'						; save a (byte from Floppy Disk) in alt register				;56eb	08 	. 
.waitClockBit8:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;56ec	ed 78 	. x 
	jp p,.waitClockBit8				; wait until Clock BIt = 1										;56ee	f2 ec 56 	. . V 

; -- We have Sector Number byte read (expected the same as requested)

	ex af,af'						; restore a - Sector Number read from disk 						;56f1	08 	. 
	cp b							; is the same as requested (in IY+SCTR)							;56f2	b8 	. 
	jp z,IDAM_Read_Crc				; yes - continue to read Checksum Byte 							;56f3	ca fe 56 	. . V 

; -- wrong Sector Number

	dec h							; decrement Sector Try Counter - is it 0?						;56f6	25 	% 
	jp nz,IDAM_WaitFor80			; no - start over and read next sector on this track			;56f7	c2 34 53 	. 4 S 

; -- been trying too many times - return with Error

	ld a,09							; Error code 09 - SECTOR NOT FOUND								;56fa	3e 09 	> . 
	or a							; clear Carry Flag												;56fc	b7 	. 
	ret								; -------------- End of proc (with Error) ---------------------	;56fd	c9 	. 

;***************************************************************************************************
;
; Read and verify Checksum for Track and Sector Number
;

; ---------- [8] --- read/verify Track+Sector Number CRC


IDAM_Read_Crc:
	nop								; delay 4 clock cycles											;56fe	00 	. 
	nop								; delay 4 clock cycles											;56ff	00 	. 
	nop								; delay 4 clock cycles											;5700	00 	. 
	jp .continue1					; delay 10 clock cycles											;5701	c3 04 57 	. . W 
.continue1:
	ld a,0							; delay 7 clock cycles	(29 in total)							;5704	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;5706	db 11 	. . 
.waitClockBit1:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5708	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;570a	f2 08 57 	. . W 
	dec hl							; delay 6 clock cycles											;570d	2b 	+ 
	inc hl							; delay 6 clock cycles											;570e	23 	# 
	dec hl							; delay 6 clock cycles											;570f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5710	23 	# 
	dec hl							; delay 6 clock cycles											;5711	2b 	+ 
	inc hl							; delay 6 clock cycles											;5712	23 	# 
	nop								; delay 4 clock cycles											;5713	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5714	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;5716	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5718	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;571a	f2 18 57 	. . W 
	dec hl							; delay 6 clock cycles											;571d	2b 	+ 
	inc hl							; delay 6 clock cycles											;571e	23 	# 
	dec hl							; delay 6 clock cycles											;571f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5720	23 	# 
	dec hl							; delay 6 clock cycles											;5721	2b 	+ 
	inc hl							; delay 6 clock cycles											;5722	23 	# 
	nop								; delay 4 clock cycles											;5723	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5724	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;5726	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5728	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;572a	f2 28 57 	. ( W 
	dec hl							; delay 6 clock cycles											;572d	2b 	+ 
	inc hl							; delay 6 clock cycles											;572e	23 	# 
	dec hl							; delay 6 clock cycles											;572f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5730	23 	# 
	dec hl							; delay 6 clock cycles											;5731	2b 	+ 
	inc hl							; delay 6 clock cycles											;5732	23 	# 
	nop								; delay 4 clock cycles											;5733	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5734	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;5736	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5738	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;573a	f2 38 57 	. 8 W 
	dec hl							; delay 6 clock cycles											;573d	2b 	+ 
	inc hl							; delay 6 clock cycles											;573e	23 	# 
	dec hl							; delay 6 clock cycles											;573f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5740	23 	# 
	dec hl							; delay 6 clock cycles											;5741	2b 	+ 
	inc hl							; delay 6 clock cycles											;5742	23 	# 
	nop								; delay 4 clock cycles											;5743	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5744	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;5746	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5748	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;574a	f2 48 57 	. H W 
	dec hl							; delay 6 clock cycles											;574d	2b 	+ 
	inc hl							; delay 6 clock cycles											;574e	23 	# 
	dec hl							; delay 6 clock cycles											;574f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5750	23 	# 
	dec hl							; delay 6 clock cycles											;5751	2b 	+ 
	inc hl							; delay 6 clock cycles											;5752	23 	# 
	nop								; delay 4 clock cycles											;5753	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5754	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;5756	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5758	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;575a	f2 58 57 	. X W 
	dec hl							; delay 6 clock cycles											;575d	2b 	+ 
	inc hl							; delay 6 clock cycles											;575e	23 	# 
	dec hl							; delay 6 clock cycles											;575f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5760	23 	# 
	dec hl							; delay 6 clock cycles											;5761	2b 	+ 
	inc hl							; delay 6 clock cycles											;5762	23 	# 
	nop								; delay 4 clock cycles											;5763	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5764	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;5766	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5768	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;576a	f2 68 57 	. h W 
	dec hl							; delay 6 clock cycles											;576d	2b 	+ 
	inc hl							; delay 6 clock cycles											;576e	23 	# 
	dec hl							; delay 6 clock cycles											;576f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5770	23 	# 
	dec hl							; delay 6 clock cycles											;5771	2b 	+ 
	inc hl							; delay 6 clock cycles											;5772	23 	# 
	nop								; delay 4 clock cycles											;5773	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5774	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 0]		;5776	db 11 	. . 

; -- We have IDAM Crc read (expected the same as calculated before for this track and sector)

	cp d							; is it the same as calculated?									;5778	ba 	. 
	jp nz,IDAM_WaitFor80			; no - start over and read again								;5779	c2 34 53 	. 4 S 

; -- Found requested Sector and Crc is OK - return with Error 00 
	
	xor a							; set Error Code 00 - NO ERROR									;577c	af 	. 
	ret								; -------------------- End of Proc ----------------------------	;577d	c9 	. 





;***************************************************************************************************
; Create an entry in the disk directory
; IN: (iy+FNAM) - name of file to create
;     (iy+TYPE) - type of file to create ('T','B', etc)
;     Interrupt disabled
; OUT: a - Error code
;     (iy+NTRK) - Track where is 1st sector for data
;     (iy+NSCT) - 1st sector for data
;***************************************************************************************************
CREATE:
; -- check if requested fire already exists
	call SEARCH						; Search for file in Disk Directory 							;577e	cd 16 58 	. . X 
	cp 13							; Error 13 - File Not Found?									;5781	fe 0d 	. . 
	jr z,.checkSpace				; yes - continute and check if there is enough space			;5783	28 02 	( . 
	or a							; other error? (FILE ALREADY EXISTS, CHECKSUM ERROR, etc)?		;5785	b7 	. 
	ret nz							; yes ------------------- End of Proc (with Error) ------------	;5786	c0 	. 

.checkSpace:
; -- check if there is enough space for new Entry in Directory
	call FIND						; Search empty space in Directory								;5787	cd 67 58 	. g X 
	or a							; was any Error? 												;578a	b7 	. 
	ret nz							; yes - ------------ End of Proc (with Error) -----------------	;578b	c0 	. 

; -- hl will point to address in Data Buffer with empty space for new Directory Entry
	ld d,(iy+SCTR)					; d - Sector Number with empty Directory Entry					;578c	fd 56 11 	. V . 
	push de							; save de - Sector number										;578f	d5 	. 
	push hl							; save hl - address in Data Buffer								;5790	e5 	. 
; -- find first not used Sector on Disk
	call MAP						; Search for empty sector in Map and mark it as used (allocate)	;5791	cd c2 57 	. . W 
	pop hl							; restore hl - address in Data Buffer of Directory Entry		;5794	e1 	. 
	pop de							; restore d - Sector Number with empty Directory Entry			;5795	d1 	. 
	or a							; any Sector allocate error? 									;5796	b7 	. 
	ret nz							; yes --------------- End of Proc (with Error) ----------------	;5797	c0 	. 


; -- read Sector with empty space for new Directory Entry
	ld (iy+SCTR),d					; set Sector Number (track is still 0)							;5798	fd 72 11 	. r . 
	push hl							; save hl - address in Data Buffer of new Directory Entry		;579b	e5 	. 
	call READ						; Read a sector from disk into Data Buffer						;579c	cd 22 5a 	. " Z 
	pop hl							; restore hl - address in Data Buffer of new Directory Entry	;579f	e1 	. 
	or a							; any Sector Read error? 										;57a0	b7 	. 
	ret nz							; yes --------------- End of Proc (with Error) ----------------	;57a1	c0 	. 

; -- create Directory Entry - fill with data
	ex de,hl						; de - address in Data Buffer (Entry block)						;57a2	eb 	. 
; -- store File Type
	ld a,(iy+TYPE)					; a - File Type specified by user								;57a3	fd 7e 09 	. ~ . 
	ld (de),a						; store as 1st char in Directory Entry							;57a6	12 	. 
; -- store constant separator char
	inc de							; de - address of separator										;57a7	13 	. 
	ld a,':'						; a - separator char ':'										;57a8	3e 3a 	> : 
	ld (de),a						; store as 2nd char in Directory Entry							;57aa	12 	. 
; -- store filename (8 chars)
	inc de							; de - address of filename area									;57ab	13 	. 
	push iy							; iy - DOS base address											;57ac	fd e5 	. . 
	pop hl							; hl - DOS base address											;57ae	e1 	. 
	inc hl							; hl - points to filename field									;57af	23 	# 
	ld bc,8							; bc - 8 chars to copy											;57b0	01 08 00 	. . . 
	ldir							; copy filename													;57b3	ed b0 	. . 
; -- store file start Track number
	ld a,(iy+NTRK)					; a - Track number 												;57b5	fd 7e 16 	. ~ . 
	ld (de),a						; store as 10th byte in Directory Entry							;57b8	12 	. 
; -- store file start Sector number
	inc de							; de - address of start Sector number byte						;57b9	13 	. 
	ld a,(iy+NSCT)					; a - Sector number												;57ba	fd 7e 15 	. ~ . 
	ld (de),a						; store as 11th byte in Directory Entry							;57bd	12 	. 
	call WRITE						; Write back sector with Directory Entries to disk				;57be	cd 9c 58 	. . X 
	ret								; ---------- End of Proc (with Error from WRITESECTOR) --------	;57c1	c9 	. 




;***************************************************************************************************
; Search for an empty sector in the allocation map.
;---------------------------------------------------------------------------------------------------
; IN: (iy+MAPADR) - address of Disk Map data
; OUT: a - Error Code
;      hl - address in Disk Map data of byte bitmap for empty sector
;      (iy+NSCT) - number of first not used Serctor
;      (iy+NTRK) - Track number with first not used Serctor
;      Allocated Sector bit is set to 1 in Allocation Map
;***************************************************************************************************
MAP:
; -- setup starting point
	ld (iy+NTRK),1					; start search from Track 1										;57c2	fd 36 16 01 	. 6 . . 
	ld (iy+NSCT),0					; start search from Sector 0									;57c6	fd 36 15 00 	. 6 . . 
	ld l,(iy+MAPADR)																				;57ca	fd 6e 34 	. n 4 
	ld h,(iy+MAPADR+1)				; hl - address of Disk Map data									;57cd	fd 66 35 	. f 5 
	dec hl							; hl - point to byte just before Disk Map data					;57d0	2b 	+ 
.nextMapByte:
	inc hl							; hl - address of Map byte										;57d1	23 	# 
	ld c,(hl)						; c - 8 bit for 8 disk sectors - bit set means sector is used	;57d2	4e 	N 
.checkNextBit:
	rrc c							; Carry flag - least significant bit - is Sector used?			;57d3	cb 09 	. . 
	jr nc,.markSectorUsed			; no - mark it as Used and update Disk Map in buffer			;57d5	30 2b 	0 + 

; -- current Sector is used - get next sector number
	inc (iy+NSCT)					; increment Sector number										;57d7	fd 34 15 	. 4 . 
	ld a,(iy+NSCT)					; a - sector number												;57da	fd 7e 15 	. ~ . 
	cp 8							; is it 8? - sector marked in next Map Byte						;57dd	fe 08 	. . 
	jr nz,.checkNextBit				; no - check next bit of current Map Byte						;57df	20 f2 	  . 

; -- 8 sectors checked - get next byte from Disk Map
	inc hl							; hl - address of Map byte										;57e1	23 	# 
	ld c,(hl)						; c - 8 bit for 8 disk sectors - bit set means sector is used	;57e2	4e 	N 
.checkNextBit1:
	rrc c							; Carry flag - least significant bit - is Sector used?			;57e3	cb 09 	. . 
	jr nc,.markSectorUsed			; no - mark it as Used and update Disk Map in buffer			;57e5	30 1b 	0 . 

; -- current Sector is used - get next sector number
	inc (iy+NSCT)					; increment Sector number										;57e7	fd 34 15 	. 4 . 
	ld a,(iy+NSCT)					; a - sector number												;57ea	fd 7e 15 	. ~ . 
	cp 16							; is it 16? - sector marked in next Map Byte					;57ed	fe 10 	. . 
	jr nz,.checkNextBit1			; no - check next bit of current Map Byte						;57ef	20 f2 	  . 

; -- 16 sectors checked (whole track) - set sector 0 on next track 
	ld (iy+NSCT),0					; set Sector number 0											;57f1	fd 36 15 00 	. 6 . . 
	inc (iy+NTRK)					; increment Track number										;57f5	fd 34 16 	. 4 . 
	ld a,(iy+NTRK)					; a - Track number												;57f8	fd 7e 16 	. ~ . 
	cp 40							; is it 40? - all Tracks checked already?						;57fb	fe 28 	. ( 
	jr nz,.nextMapByte				; no - continue to check all 40 tracks 							;57fd	20 d2 	  . 

; -- all sectors on all tracks are used - return Error 07 - DISK FULL
	ld a,7							; a - Error 07 - DISK FULL										;57ff	3e 07 	> . 
	ret								; ----------------- End of Proc (with Error) ------------------	;5801	c9 	. 

; -- found 1st empty sector - mark it as used (allocate) and update Disk Map
.markSectorUsed:
; -- update Map Byte
	rlc c							; rotate back Map Byte so bit 0 is for current sector 			;5802	cb 01 	. . 
	set 0,c							; set current Sector as used									;5804	cb c1 	. . 
	ld a,(iy+NSCT)					; a - current Sector number										;5806	fd 7e 15 	. ~ . 
	and %0111						; a - how many times we rotated Map Byte so far					;5809	e6 07 	. . 
	inc a							; pre increment counter											;580b	3c 	< 
	ld b,a							; b - loop couner for rotate Map Byte back						;580c	47 	G 
	rrc c							; rotate Map Byte to match current Sector						;580d	cb 09 	. . 
.rotateBack:
	rlc c							; rotate Map Byte												;580f	cb 01 	. . 
	djnz .rotateBack				; continute to rotate Map Byte b times							;5811	10 fc 	. . 
	ld (hl),c						; store back modified byte to Disk Map memory					;5813	71 	q 
	xor a							; a - Error 00 - NO ERROR										;5814	af 	. 
	ret								; ---------------------- End of Proc --------------------------	;5815	c9 	. 





;***************************************************************************************************
; Search for matching of filename from IY+FNAM with that in the disk directory.
; IN: interrupt disabled
;     (iy+FNAM) - name of file to find
; OUT: a - Error code
; --- in case Error 02 - FILE ALREADY EXISTS ----
;      de - address of file Track Number (next byte after filename in loaded Directory Entry)
;      (iy+TYPE+1) - type of file 
;      (iy+SCTR) - Sector Number of directory entry 
;      (iy+TRCK) - Track Number of directory entry 
;      Buffer (iy+DBFR) sector with directory entry
;***************************************************************************************************
SEARCH:
; -- setup starting condition: data buffer, track and sector number 
	ld l,(iy+DBFR)					; hl - address of DOS Data Buffer								;5816	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;5819	fd 66 32 	. f 2 
	ld (iy+TRCK),0					; search will start from Track Number 0							;581c	fd 36 12 00 	. 6 . . 
	ld (iy+SCTR),0					; search will start from Sector Number 0						;5820	fd 36 11 00 	. 6 . . 

; -- read Sector from Disk and compare all directory entries
.readNextSector:
	call READ						; Read a sector from disk into iy+SectorBuffer					;5824	cd 22 5a 	. " Z 
	ld b,8							; b - 8 Directory Entries in 1 Sector							;5827	06 08 	. . 
	ld l,(iy+DBFR)																					;5829	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)				; hl - address of Data Buffer with 1st directory entry			;582c	fd 66 32 	. f 2 
	push iy							; iy - DOS base address											;582f	fd e5 	. . 
	pop de							; copy to de register											;5831	d1 	. 
	inc de							; de + 1 - address of searched filename in DOS base structure	;5832	13 	. 
.compareEntry:
	ld a,(hl)						; a - 1st char from disk - fileType								;5833	7e 	~ 
	or a							; is it 0? - no more directory entries in data					;5834	b7 	. 
	ret z							; yes - ------------ End of Proc (No Error) -------------------	;5835	c8 	. 

; -- filetype other than 0
	push de							; save de - address of filename to find (to compare)			;5836	d5 	. 
	push hl							; save hl - address in Data Buffer of directory entry			;5837	e5 	. 
	cp 1							; is filetype = 1 (deleted file entry)							;5838	fe 01 	. . 
	jr z,.nextDirEntry				; yes - get next directory entry								;583a	28 16 	( . 
; -- filetype other than 0 or 1
	ld (iy+TYPE+1),a				; store filetype in filetype field of DOS structure (2nd byte)	;583c	fd 77 0a 	. w . 
	inc hl							; skip 1 byte from Data Buffer (that will be ':')				;583f	23 	# 
	inc hl							; hl - points to filename chars in Data Buffer					;5840	23 	# 


; -- compare if filename from Data Buffer (entry) equals searched fileane
	ld c,8							; c - max 8 chars of filename									;5841	0e 08 	. . 
	ex de,hl						; de - address in Data Buffer, hl - address in DOS structure	;5843	eb 	. 
.compareNextChar:
	ld a,(de)						; a - char of filename to find									;5844	1a 	. 
	cp (hl)							; is it equal to char of filename from Disk?					;5845	be 	. 
	jr nz,.nextDirEntry				; no - skip to next Directory Entry								;5846	20 0a 	  . 
	inc hl							; yes - point to next char from Disk							;5848	23 	# 
	inc de							; de - point to next char of filename to find					;5849	13 	. 
	dec c							; decrement chars to compare counter - all compared?			;584a	0d 	. 
	jr nz,.compareNextChar			; no - continute to compare all 8 chars							;584b	20 f7 	  . 
; -- filenames match
	pop af							; discard (hl) from Stack Pointer								;584d	f1 	. 
	pop af							; discard (de) from Stack Pointer								;584e	f1 	. 
	ld a,2							; a - Error 02 - FILE ALREADY EXISTS							;584f	3e 02 	> . 
	ret								; ------------------ End of Proc (with Error 02) --------------	;5851	c9 	. 

.nextDirEntry:
; -- deleted file 
	pop hl							; restore hl - address in Data Buffer of directory entry		;5852	e1 	. 
	ld de,16						; de - 16 bytes per directory entry 							;5853	11 10 00 	. . . 
	add hl,de						; hl - point to next entry										;5856	19 	. 
	pop de							; restore de - address of filename to find (to compare)			;5857	d1 	. 
	djnz .compareEntry				; continue to compare all 8 dir entries in this Sector			;5858	10 d9 	. . 

; -- all 8 entries compared - read next Sector 
	inc (iy+SCTR)					; increment Sector number (track still 0) to read				;585a	fd 34 11 	. 4 . 
	ld a,(iy+SCTR)					; a - next sector number										;585d	fd 7e 11 	. ~ . 
	cp 15							; is it 15? - end of disk directory (only 14 sectors) 			;5860	fe 0f 	. . 
	jr nz,.readNextSector			; no - continure to search all 14 sectors						;5862	20 c0 	  . 

; -- all 14 sectors scaned 
	ld a,13							; a - Error 13 - FILE NOT FOUND									;5864	3e 0d 	> . 
	ret								; ------------------ End of Proc (with Error 13) --------------	;5866	c9 	. 





;***************************************************************************************************
; Search for an empty space in the directory.
;---------------------------------------------------------------------------------------------------
; IN: Interrupt disabled.
; OUT: a - Error Code
;      hl - address od first empty directory entry (in Data Buffer)
;      (iy+SCTR) - sector with empty entry (already loaded to Data Buf)
;      (iy+TRCK) - track where is sector with empty entry (already loaded to Data Buf)
;***************************************************************************************************
FIND:
; -- setup starting condition: data buffer, track and sector number 
	ld l,(iy+DBFR)					; hl - address of DOS Data Buffer								;5867	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)																				;586a	fd 66 32 	. f 2 
	ld (iy+TRCK),0					; search will start from Track Number 0							;586d	fd 36 12 00 	. 6 . . 
	ld (iy+SCTR),0					; search will start from Sector Number 0						;5871	fd 36 11 00 	. 6 . . 

; -- read Sector from Disk and find first empty place for directory entry
.readNextSector:
	call READ						; Read a sector from disk into iy+SectorBuffer					;5875	cd 22 5a 	. " Z 
	ld b,8							; b - 8 Directory Entries in one Sector							;5878	06 08 	. . 
	ld l,(iy+DBFR)																					;587a	fd 6e 31 	. n 1 
	ld h,(iy+DBFR+1)				; hl - address of Data Buffer with 1st directory/file entry		;587d	fd 66 32 	. f 2 
.checkDirEntry:
	ld a,(hl)						; a - 1st char from disk - fileType								;5880	7e 	~ 
	or a							; is it 0? - no more directory entries in data					;5881	b7 	. 
	ret z							; yes - ------------ End of Proc (No Error) -------------------	;5882	c8 	. 

; -- filetype other than 0	
	cp 1							; is filetype = 1 (deleted file entry)?							;5883	fe 01 	. . 
	jr nz,.nextDirEntry				; no - get next directory entry									;5885	20 02 	  . 
; -- deleted file entry - we can reuse it - return with No Error
	xor a							; a - Error 00 - NO ERROR										;5887	af 	. 
	ret								; ------------------ End of Proc (No Error) -------------------	;5888	c9 	. 
.nextDirEntry:
	ld de,16						; de - 16 bytes per directory entry 							;5889	11 10 00 	. . . 
	add hl,de						; hl - point to next entry										;588c	19 	. 
	djnz .checkDirEntry				; continue to check all 8 dir entries in this Sector			;588d	10 f1 	. . 

; -- all 8 entries checked - read next Sector 
	inc (iy+SCTR)					; increment Sector number (track still 0) to read				;588f	fd 34 11 	. 4 . 
	ld a,(iy+SCTR)					; a - next sector number										;5892	fd 7e 11 	. ~ . 
	cp 15							; is it 15? - end of disk directory (only 14 sectors) 			;5895	fe 0f 	. . 
	jr nz,.readNextSector			; no - continure to search all 14 sectors						;5897	20 dc 	  . 

; -- all 14 sectors scaned 
	ld a,3							; a - Error 03 - DIRECTORY FULL									;5899	3e 03 	> . 
	ret								; ---------------- End of Proc (with Error) -------------------	;589b	c9 	. 



;***************************************************************************************************
; Write sector to disk.
;---------------------------------------------------------------------------------------------------
; Write the content of the buffer pointed to by iy+DBFR to the track and sector 
; specified by user.
; IN: (iy+TRCK) - track number
;     (iy+SCTR) - sector number
;     (iy+DBFR) - address of 128 bytes buffer with data to write
; OUT: a - Error code
;***************************************************************************************************
; -- calculate CRC
WRITE:
	call CalcSectorCRC				; Calculate Sector Checksum and sore in de register				;589c	cd 0b 5a 	. . Z 
	push de							; save de - calculated Checksum of Sector data					;589f	d5 	. 

; -- store Checksum into Sector Buffer  
	push iy							; iy - DOS base address											;58a0	fd e5 	. . 
	pop hl							; copy to hl													;58a2	e1 	. 
	ld de,SectorCRCBuf				; de - offset where CRC to be stored (just after sector data)	;58a3	11 cd 00 	. . . 
	add hl,de						; hl - address in Sector Buffer to store Checksum 				;58a6	19 	. 
	pop de							; restore de - calculated Checksum of Sector data				;58a7	d1 	. 
	ld (hl),e						; store LSB of Checksum											;58a8	73 	s 
	inc hl							; hl - points to MSB											;58a9	23 	# 
	ld (hl),d						; store MSB of Checksum											;58aa	72 	r 

; -- find sector to write to and set ready to write data
	push iy							; iy - DOS base address											;58ab	fd e5 	. . 
	pop hl							; copy to hl													;58ad	e1 	. 
	ld de,SectorHeader				; de - offset to Sector Header bytes							;58ae	11 43 00 	. C . 
	add hl,de						; hl - address of Sector Header bytes							;58b1	19 	. 
	ld b,10+128+2					; 10 bytes GAP2+IDAM, 128 bytes Sector Data, 2 bytes CRC		;58b2	06 8c 	. . 
	exx								; save bc,de,hl to alternate registers							;58b4	d9 	. 
	call IDAM						; Read identification address mark (Disk head on start sector)	;58b5	cd ed 52 	. . R 
	jp z,.setWriteReqActive			; 0 - no error - set Write Request and continue					;58b8	ca c1 58 	. . X 

; -- we have Error - was it canceled by user (pressing Break Key)?
	cp 17							; was it Error 17 - BREAK?										;58bb	fe 11 	. . 
	ret z							; yes -------------- End of Proc (with Error) -----------------	;58bd	c8 	. 

; -- other error - return with Error 9 - SECTOR NOT FOUND
	ld a,9							; a - Error 9 - SECTOR NOT FOUND								;58be	3e 09 	> . 
	ret								; ------------------ End of Proc (with Error) -----------------	;58c0	c9 	. 


.setWriteReqActive:
	exx								; restore bc,de,hl from alternate registers						;58c1	d9 	. 
; -- set Write Request bit in hardware Floppy Control Register
	ld d,(iy+LTHCPY)				; d - last value sent to FLCtrl									;58c2	fd 56 33 	. V 3 
	res 6,d							; clear bit 6 - Write Request (active)							;58c5	cb b2 	. . 
	ld a,d							; a - new value of Control bits									;58c7	7a 	z 
	out (FLCTRL),a					; set Write Request Bit to 0 (active)							;58c8	d3 10 	. . 

; --------------------------------------------------------------------------------------------------
; IN: b - number of bytes to write
;     d - backed up value sent to FDC Control Register
;     hl - pointer to current byte in Copy Buffer
WR_WriteByte:
	ld c,(hl)						; c - byte from buffer to send		 							;58ca	4e 	N 

; -- write bit 7 of data byte	
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;58cb	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;58cd	aa 	. 
; -- set CY flag to bit 7 of data byte
	rl c							; Carry flag = bit 7 of data byte - is it 1?					;58ce	cb 11 	. . 
	jp nc,.writeBit7_0				; no - write cell with data bit = 0								;58d0	d2 de 58 	. . X 
.writeBit7_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;58d3	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;58d5	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;58d7	57 	W 
	dec hl							; delay 6 cycles												;58d8	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;58d9	d3 10 	. . 
	jp .contBit7					; continue with next bit 6										;58db	c3 e9 58 	. . X 
.writeBit7_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;58de	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;58e0	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;58e2	57 	W 
	dec hl							; delay 6 cycles												;58e3	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;58e4	d3 10 	. . 
	jp .contBit7					; continue with next bit 6										;58e6	c3 e9 58 	. . X 
.contBit7:
	inc hl							; delay 6 cycles												;58e9	23 	# 
	jp .delayBit7					; delay 10 cycles												;58ea	c3 ed 58 	. . X 
.delayBit7:
	jp .writeBit6Cell				; delay 10 cycles												;58ed	c3 f0 58 	. . X 

.writeBit6Cell:
; -- write bit 6 of data byte
	in a,(FLPOOL)					; send clock to drive controller								;58f0	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;58f2	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;58f4	aa 	. 
; -- set CY flag to bit 6 of data byte
	rl c							; Carry flag = bit 6 of data byte - is it 1?					;58f5	cb 11 	. . 
	jp nc,.writeBit6_0				; no - write cell with data bit = 0								;58f7	d2 05 59 	. . Y 
.writeBit6_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;58fa	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;58fc	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;58fe	57 	W 
	dec hl							; delay 6 cycles												;58ff	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;5900	d3 10 	. . 
	jp .contBit6					; continue with next bit 5										;5902	c3 10 59 	. . Y 
.writeBit6_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;5905	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;5907	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;5909	57 	W 
	dec hl							; delay 6 cycles												;590a	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;590b	d3 10 	. . 
	jp .contBit6					; continue with next bit 5										;590d	c3 10 59 	. . Y 
.contBit6:
	inc hl							; delay 6 cycles												;5910	23 	# 
	jp .delayBit6					; delay 10 cycles												;5911	c3 14 59 	. . Y 
.delayBit6:
	jp .writeBit5Cell				; delay 10 cycles												;5914	c3 17 59 	. . Y 

.writeBit5Cell:
; -- write bit 5 of data byte	
	in a,(FLPOOL)					; send clock to drive controller								;5917	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;5919	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;591b	aa 	. 
; -- set CY flag to bit 5 of data byte
	rl c							; Carry flag = bit 5 of data byte - is it 1?					;591c	cb 11 	. . 
	jp nc,.writeBit5_0				; no - write cell with data bit = 0								;591e	d2 2c 59 	. , Y 
.writeBit5_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;5921	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;5923	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;5925	57 	W 
	dec hl							; delay 6 cycles												;5926	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;5927	d3 10 	. . 
	jp .contBit5					; continue with next bit 4										;5929	c3 37 59 	. 7 Y 
.writeBit5_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;592c	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;592e	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;5930	57 	W 
	dec hl							; delay 6 cycles												;5931	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;5932	d3 10 	. . 
	jp .contBit5					; continue with next bit 4										;5934	c3 37 59 	. 7 Y 
.contBit5:
	inc hl							; delay 6 cycles												;5937	23 	# 
	jp .delayBit5					; delay 10 cycles												;5938	c3 3b 59 	. ; Y 
.delayBit5:
	jp .writeBit4Cell				; delay 10 cycles												;593b	c3 3e 59 	. > Y 

.writeBit4Cell:
; -- write bit 4 of data byte	
	in a,(FLPOOL)					; send clock to drive controller								;593e	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;5940	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;5942	aa 	. 
; -- set CY flag to bit 4 of data byte
	rl c							; Carry flag = bit 4 of data byte - is it 1?					;5943	cb 11 	. . 
	jp nc,.writeBit4_0				; no - write cell with data bit = 0								;5945	d2 53 59 	. S Y 
.writeBit4_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;5948	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;594a	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;594c	57 	W 
	dec hl							; delay 6 cycles												;594d	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;594e	d3 10 	. . 
	jp .contBit4					; continue with next bit 3										;5950	c3 5e 59 	. ^ Y 
.writeBit4_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;5953	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;5955	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;5957	57 	W 
	dec hl							; delay 6 cycles												;5958	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;5959	d3 10 	. . 
	jp .contBit4					; continue with next bit 3										;595b	c3 5e 59 	. ^ Y 
.contBit4:
	inc hl							; delay 6 cycles												;595e	23 	# 
	jp .delayBit4					; delay 10 cycles												;595f	c3 62 59 	. b Y 
.delayBit4:
	jp .writeBit3Cell				; delay 10 cycles												;5962	c3 65 59 	. e Y 

.writeBit3Cell:
; -- write bit 3 of data byte	
	in a,(FLPOOL)					; send clock to drive controller								;5965	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;5967	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;5969	aa 	. 
; -- set CY flag to bit 3 of data byte
	rl c							; Carry flag = bit 3 of data byte - is it 1?					;596a	cb 11 	. . 
	jp nc,.writeBit3_0				; no - write cell with data bit = 0								;596c	d2 7a 59 	. z Y 
.writeBit3_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;596f	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;5971	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;5973	57 	W 
	dec hl							; delay 6 cycles												;5974	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;5975	d3 10 	. . 
	jp .contBit3					; continue with next bit 2										;5977	c3 85 59 	. . Y 
.writeBit3_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;597a	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;597c	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;597e	57 	W 
	dec hl							; delay 6 cycles												;597f	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;5980	d3 10 	. . 
	jp .contBit3					; continue with next bit 2										;5982	c3 85 59 	. . Y 
.contBit3:
	inc hl							; delay 6 cycles												;5985	23 	# 
	jp .delayBit3					; delay 10 cycles												;5986	c3 89 59 	. . Y 
.delayBit3:
	jp .writeBit2Cell				; delay 10 cycles												;5989	c3 8c 59 	. . Y 

.writeBit2Cell:
; -- write bit 2 of data byte	
	in a,(FLPOOL)					; send clock to drive controller								;598c	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;598e	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;5990	aa 	. 
; -- set CY flag to bit 2 of data byte
	rl c							; Carry flag = bit 2 of data byte - is it 1?					;5991	cb 11 	. . 
	jp nc,.writeBit2_0				; no - write cell with data bit = 0								;5993	d2 a1 59 	. . Y 
.writeBit2_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;5996	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;5998	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;599a	57 	W 
	dec hl							; delay 6 cycles												;599b	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;599c	d3 10 	. . 
	jp .contBit2					; continue with next bit 1										;599e	c3 ac 59 	. . Y 
.writeBit2_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;59a1	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;59a3	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;59a5	57 	W 
	dec hl							; delay 6 cycles												;59a6	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;59a7	d3 10 	. . 
	jp .contBit2					; continue with next bit 1										;59a9	c3 ac 59 	. . Y 
.contBit2:
	inc hl							; delay 6 cycles												;59ac	23 	# 
	jp .delayBit2					; delay 10 cycles												;59ad	c3 b0 59 	. . Y 
.delayBit2:
	jp .writeBit1Cell				; delay 10 cycles												;59b0	c3 b3 59 	. . Y 

.writeBit1Cell:
; -- write bit 1 of data byte	
	in a,(FLPOOL)					; send clock to drive controller								;59b3	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;59b5	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;59b7	aa 	. 
; -- set CY flag to bit 1 of data byte
	rl c							; Carry flag = bit 1 of data byte - is it 1?					;59b8	cb 11 	. . 
	jp nc,.writeBit1_0				; no - write cell with data bit = 0								;59ba	d2 c8 59 	. . Y 
.writeBit1_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;59bd	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;59bf	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;59c1	57 	W 
	dec hl							; delay 6 cycles												;59c2	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;59c3	d3 10 	. . 
	jp .contBit1					; continue with next bit 0										;59c5	c3 d3 59 	. . Y 
.writeBit1_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;59c8	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;59ca	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;59cc	57 	W 
	dec hl							; delay 6 cycles												;59cd	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;59ce	d3 10 	. . 
	jp .contBit1					; continue with next bit 0										;59d0	c3 d3 59 	. . Y 
.contBit1:
	inc hl							; delay 6 cycles												;59d3	23 	# 
	jp .delayBit1					; delay 10 cycles												;59d4	c3 d7 59 	. . Y 
.delayBit1:
	jp .writeBit0Cell				; delay 10 cycles												;59d7	c3 da 59 	. . Y 

.writeBit0Cell:
; -- write bit 0 of data byte	
	in a,(FLPOOL)					; send clock to drive controller								;59da	db 12 	. . 
	ld a,FL_WRITE_DATA				; bit 5 (Write Data) to toggle 									;59dc	3e 20 	>   
	xor d							; invert last sent Write Data Bit (0->1 or 1>0)					;59de	aa 	. 
; -- set CY flag to bit 0 of data byte
	rl c							; Carry flag = bit 0 of data byte - is it 1?					;59df	cb 11 	. . 
	jp nc,.writeBit0_0				; no - write cell with data bit = 0								;59e1	d2 ef 59 	. . Y 
.writeBit0_1:
; -- write cell with bit=1 - 0-1 or 1-0
	out (FLCTRL),a					; set Write Data Bit 											;59e4	d3 10 	. . 
	xor FL_WRITE_DATA				; toggle bit 5 (Write Data 0->1 or 1->0)						;59e6	ee 20 	.   
	ld d,a							; save as last value sent to FLCTRL								;59e8	57 	W 
	dec hl							; delay 6 cycles												;59e9	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit 											;59ea	d3 10 	. . 
	jp .nextByte					; continue with next byte										;59ec	c3 fa 59 	. . Y 
.writeBit0_0:
; -- write cell with bit=0 - 0-0 or 1-1
	out (FLCTRL),a					; set Write Data Bit 											;59ef	d3 10 	. . 
	xor %00000000					; no change of Write Data Bit (0->0) (delay 7 cycles)			;59f1	ee 00 	. . 
	ld d,a							; save as last value sent to FLCTRL								;59f3	57 	W 
	dec hl							; delay 6 cycles												;59f4	2b 	+ 
	out (FLCTRL),a					; set Write Data Bit (unchanged)								;59f5	d3 10 	. . 
	jp .nextByte					; continue with next byte										;59f7	c3 fa 59 	. . Y 

.nextByte:
	inc hl							; hl was decremented previously									;59fa	23 	# 
	inc hl							; hl - address of next byte in buffer							;59fb	23 	# 
	nop								; delay 4 cycles												;59fc	00 	. 
	dec b							; decrement bytes-to-send counter								;59fd	05 	. 
	jp nz,WR_WriteByte				; continue to write all 140 bytes do Disk						;59fe	c2 ca 58 	. . X 

; -- reset Wriite Request bit and update FLCtrl shadow
	set 6,d							; set bit 6 - Write Request (inactive)							;5a01	cb f2 	. . 
	ld a,d							; a - new value of FDC Conntrol Register						;5a03	7a 	z 
	out (FLCTRL),a					; set Flopy Control byte										;5a04	d3 10 	. . 
	ld (iy+LTHCPY),a				; store FLCtrl to shadow register								;5a06	fd 77 33 	. w 3 

; -- return with No Error
	xor a							; a - Error 0 - NO ERROR										;5a09	af 	. 
	ret								; ------------------- End of Proc -----------------------------	;5a0a	c9 	. 


;***************************************************************************************************
; Calculate Sector Checksum and sore in de register
; It is a 16bit sum of 128 bytes stored in Sector Buffer
; IN: (iy+SectorBuffer) - 128 bytes of data 
; OUT: de - calculated checksum
CalcSectorCRC:
; -- setup address of data to calculate checksum
	push iy							; iy - DOS base address											;5a0b	fd e5 	. . 
	pop hl							; copy to hl register											;5a0d	e1 	. 
	ld de,SectorBuffer				; de offset from DOS base to Buffer with Sector data			;5a0e	11 4d 00 	. M . 
	add hl,de						; hl - address of first byte in Sector Buffer					;5a11	19 	. 
; -- just get first byte - no point to add it to 0
	ld e,(hl)						; e - low byte of checksum of first byte						;5a12	5e 	^ 
	ld d,$00						; de - checksum of first byte									;5a13	16 00 	. . 
	ld b,128-1						; number of bytes to add to checksum (1 added already)			;5a15	06 7f 	.  
.addNext:
	inc hl							; hl - points to next byte in Sector Buffer						;5a17	23 	# 
; -- 16 bit addition of de and byte
	ld a,e							; a - low byte of checksum										;5a18	7b 	{ 
	add a,(hl)						; add byte from buffer											;5a19	86 	. 
	ld e,a							; store back to e register										;5a1a	5f 	_ 
	ld a,0							; a - high byte to add											;5a1b	3e 00 	> . 
	adc a,d							; add Carry flag from adding low bytes							;5a1d	8a 	. 
	ld d,a							; de - checksum new value										;5a1e	57 	W 
	djnz .addNext					; continue until 127 bytes added								;5a1f	10 f6 	. . 
	ret								; ----------------------- End of Proc -------------------------	;5a21	c9 	. 




;***************************************************************************************************
; Read sector from disk
;---------------------------------------------------------------------------------------------------
; Read the content of specified Sector on specified Track into DOS Data Buffer
; IN: (iy+TRCK) - Track number to read
;     (iy+SCTR) - Sector number to read
;	  (iy+DBFR) - address of 128 byte buffer to store sector
;     interrupt disabled
;	  c - port	
; OUT: a - Error Code
;***************************************************************************************************
READ:
; -- set number of tries
	ld (iy+RETRY),10				; try to read sector max 10 times								;5a22	fd 36 13 0a 	. 6 . . 
RD_StartRead:
	call IDAM						; find and Read IDAM header for requested Sector				;5a26	cd ed 52 	. . R 
	jp z,.sectorFound				; if 0 (No Error) continue to read Sector Data					;5a29	ca 32 5a 	. 2 Z 

; -- can't find or read specified Sector
	cp 17							; was it BREAK error (canceled by user)?						;5a2c	fe 11 	. . 
	ret z							; yes -------------- End of Proc (with Error 17) --------------	;5a2e	c8 	. 
; -- other error - return with SECTOR NOT FOUND Error
	ld a,9							; a - Error 09 - SECTOR NOT FOUND								;5a2f	3e 09 	> . 
	ret								; ------------------ End of Proc (with Error 09) --------------	;5a31	c9 	. 


.sectorFound:
; -- set destination address to store Sector data of destination 
	push iy							; iy - DOS base address											;5a32	fd e5 	. . 
	pop hl							; copy to hl 													;5a34	e1 	. 
	ld de,SectorBuffer-1			; add offset from DOS base to Sector Buffer -1					;5a35	11 4c 00 	. L . 
	add hl,de						; hl - points to byte just before Sector Buffer memory			;5a38	19 	. 
; -- set number of bytes to read - 128 bytes Sector data, 2 bytes Data Checksum, 1 - ???
	ld e,128+3						; e - number of bytes to read from Disk (128 + 2 + 1)			;5a39	1e 83 	. . 
	jr RD_ReadyRead					; wait for Clock Bit and synchronize to byte 80					;5a3b	18 03 	. . 

RD_BreakExit:
	jp RD_BreakError				; set BREAK Error and return									;5a3d	c3 9f 5d 	. . ] 

RD_ReadyRead:
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;5a40	db 11 	. . 
.waitClockBit:
	in a,(c)						; read Clock Bit from Flopy Drive								;5a42	ed 78 	. x 
	jp p,.waitClockBit				; wait until Clock BIt = 1										;5a44	f2 42 5a 	. B Z 
	nop								; delay 4 clock cycles											;5a47	00 	. 
	nop								; delay 4 clock cycles											;5a48	00 	. 
	nop								; delay 4 clock cycles											;5a49	00 	. 
	nop								; delay 4 clock cycles											;5a4a	00 	. 


;***************************************************************************************************
; Find GAP2
; Read incomming bistream from Floppy Disk until $80 value is found or BREAK key pressed
; NOTE: In order to read 1 byte from FDC we have to read FLDATA register 8 times (bit by bit)
;       FLDATA hardware register will be shifted every time we read it.

; ---------- [1] --- read bits from Disk until $80 received

RD_WaitFor80:
; -- test if BREAK key is pressed
	ld a,(BreakKeybRow)				; read Keyboard Row with BREAK key								;5a4b	3a df 68 	: . h 
	and BreakKeybMask				; mask only BREAK key - if 0 -> key is pressed					;5a4e	e6 04 	. . 
	jr z,RD_BreakExit				; yes - exit reading											;5a50	28 eb 	( . 

; -- read data (bit)
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register)				;5a52	db 11 	. . 
	ld b,a							; b - store byte 												;5a54	47 	G 
.waitClockBit:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5a55	ed 78 	. x 
	jp p,.waitClockBit				; wait until Clock BIt = 1										;5a57	f2 55 5a 	. U Z 
; -- test if we have $80 received
	ld a,b							; byte being received											;5a5a	78 	x 
	cp $80							; is this $80 - GAP2 start sequence								;5a5b	fe 80 	. . 
	jp nz,RD_WaitFor80				; no - keep reding until $80 received (or BREAK key pressed)	;5a5d	c2 4b 5a 	. K Z 

; -- we have $80 received - next byte can be:
; $80 - still GAP2 byte -> keep reading
; other - end of GAP1 -> go to IDAM (ending) sequence read
.readByte:
	nop								; delay 4 clock cycles											;5a60	00 	. 
	nop								; delay 4 clock cycles											;5a61	00 	. 
	nop								; delay 4 clock cycles											;5a62	00 	. 
	ld a,0							; delay 7 clock cycles											;5a63	3e 00 	> . 
	ld a,0							; delay 7 clock cycles	(26 in total)							;5a65	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;5a67	db 11 	. . 
.waitClockBit1:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5a69	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;5a6b	f2 69 5a 	. i Z 
	dec hl							; delay 6 clock cycles											;5a6e	2b 	+ 
	inc hl							; delay 6 clock cycles											;5a6f	23 	# 
	dec hl							; delay 6 clock cycles											;5a70	2b 	+ 
	inc hl							; delay 6 clock cycles											;5a71	23 	# 
	dec hl							; delay 6 clock cycles											;5a72	2b 	+ 
	inc hl							; delay 6 clock cycles											;5a73	23 	# 
	nop								; delay 4 clock cycles											;5a74	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5a75	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;5a77	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5a79	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;5a7b	f2 79 5a 	. y Z 
	dec hl							; delay 6 clock cycles											;5a7e	2b 	+ 
	inc hl							; delay 6 clock cycles											;5a7f	23 	# 
	dec hl							; delay 6 clock cycles											;5a80	2b 	+ 
	inc hl							; delay 6 clock cycles											;5a81	23 	# 
	dec hl							; delay 6 clock cycles											;5a82	2b 	+ 
	inc hl							; delay 6 clock cycles											;5a83	23 	# 
	nop								; delay 4 clock cycles											;5a84	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5a85	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;5a87	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5a89	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;5a8b	f2 89 5a 	. . Z 
	dec hl							; delay 6 clock cycles											;5a8e	2b 	+ 
	inc hl							; delay 6 clock cycles											;5a8f	23 	# 
	dec hl							; delay 6 clock cycles											;5a90	2b 	+ 
	inc hl							; delay 6 clock cycles											;5a91	23 	# 
	dec hl							; delay 6 clock cycles											;5a92	2b 	+ 
	inc hl							; delay 6 clock cycles											;5a93	23 	# 
	nop								; delay 4 clock cycles											;5a94	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5a95	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;5a97	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5a99	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;5a9b	f2 99 5a 	. . Z 
	dec hl							; delay 6 clock cycles											;5a9e	2b 	+ 
	inc hl							; delay 6 clock cycles											;5a9f	23 	# 
	dec hl							; delay 6 clock cycles											;5aa0	2b 	+ 
	inc hl							; delay 6 clock cycles											;5aa1	23 	# 
	dec hl							; delay 6 clock cycles											;5aa2	2b 	+ 
	inc hl							; delay 6 clock cycles											;5aa3	23 	# 
	nop								; delay 4 clock cycles											;5aa4	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5aa5	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;5aa7	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5aa9	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;5aab	f2 a9 5a 	. . Z 
	dec hl							; delay 6 clock cycles											;5aae	2b 	+ 
	inc hl							; delay 6 clock cycles											;5aaf	23 	# 
	dec hl							; delay 6 clock cycles											;5ab0	2b 	+ 
	inc hl							; delay 6 clock cycles											;5ab1	23 	# 
	dec hl							; delay 6 clock cycles											;5ab2	2b 	+ 
	inc hl							; delay 6 clock cycles											;5ab3	23 	# 
	nop								; delay 4 clock cycles											;5ab4	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5ab5	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;5ab7	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5ab9	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;5abb	f2 b9 5a 	. . Z 
	dec hl							; delay 6 clock cycles											;5abe	2b 	+ 
	inc hl							; delay 6 clock cycles											;5abf	23 	# 
	dec hl							; delay 6 clock cycles											;5ac0	2b 	+ 
	inc hl							; delay 6 clock cycles											;5ac1	23 	# 
	dec hl							; delay 6 clock cycles											;5ac2	2b 	+ 
	inc hl							; delay 6 clock cycles											;5ac3	23 	# 
	nop								; delay 4 clock cycles											;5ac4	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5ac5	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;5ac7	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5ac9	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;5acb	f2 c9 5a 	. . Z 
	dec hl							; delay 6 clock cycles											;5ace	2b 	+ 
	inc hl							; delay 6 clock cycles											;5acf	23 	# 
	dec hl							; delay 6 clock cycles											;5ad0	2b 	+ 
	inc hl							; delay 6 clock cycles											;5ad1	23 	# 
	dec hl							; delay 6 clock cycles											;5ad2	2b 	+ 
	inc hl							; delay 6 clock cycles											;5ad3	23 	# 
	nop								; delay 4 clock cycles											;5ad4	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in totoal)							;5ad5	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 0]		;5ad7	db 11 	. . 
	ld b,a							; store for compare												;5ad9	47 	G 
.waitClockBit8:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5ada	ed 78 	. x 
	jp p,.waitClockBit8				; wait until Clock BIt = 1										;5adc	f2 da 5a 	. . Z 


; -- We have 1 byte read - if 80 then still reading GAP2
	ld a,b							; a - byte from Floppy Disk										;5adf	78 	x 
	cp $80							; is it still $80 - GAP2 sequence byte?							;5ae0	fe 80 	. . 
	jp z,.readByte					; yes - read next byte from disk								;5ae2	ca 60 5a 	. ` Z 

; -- byte from disk is NOT $80 (expected 00 but not verified)



;***************************************************************************************************
;
; Read IDAM (ending) sequence 1st byte - $c3
;

; ---------- [2] --- read byte C3 - fist in IDAM (ending) sequence

RD_IDAM_C3:
	nop								; delay 4 clock cycles											;5ae5	00 	. 
	nop								; delay 4 clock cycles											;5ae6	00 	. 
	nop								; delay 4 clock cycles											;5ae7	00 	. 
	ld a,0							; delay 7 clock cycles											;5ae8	3e 00 	> . 
	ld a,0							; delay 7 clock cycles	(26 in total)							;5aea	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;5aec	db 11 	. . 
.waitClockBit1:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5aee	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;5af0	f2 ee 5a 	. . Z 
	dec hl							; delay 6 clock cycles											;5af3	2b 	+ 
	inc hl							; delay 6 clock cycles											;5af4	23 	# 
	dec hl							; delay 6 clock cycles											;5af5	2b 	+ 
	inc hl							; delay 6 clock cycles											;5af6	23 	# 
	dec hl							; delay 6 clock cycles											;5af7	2b 	+ 
	inc hl							; delay 6 clock cycles											;5af8	23 	# 
	nop								; delay 4 clock cycles											;5af9	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5afa	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;5afc	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5afe	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;5b00	f2 fe 5a 	. . Z 
	dec hl							; delay 6 clock cycles											;5b03	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b04	23 	# 
	dec hl							; delay 6 clock cycles											;5b05	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b06	23 	# 
	dec hl							; delay 6 clock cycles											;5b07	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b08	23 	# 
	nop								; delay 4 clock cycles											;5b09	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5b0a	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;5b0c	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5b0e	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;5b10	f2 0e 5b 	. . [ 
	dec hl							; delay 6 clock cycles											;5b13	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b14	23 	# 
	dec hl							; delay 6 clock cycles											;5b15	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b16	23 	# 
	dec hl							; delay 6 clock cycles											;5b17	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b18	23 	# 
	nop								; delay 4 clock cycles											;5b19	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5b1a	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;5b1c	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5b1e	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;5b20	f2 1e 5b 	. . [ 
	dec hl							; delay 6 clock cycles											;5b23	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b24	23 	# 
	dec hl							; delay 6 clock cycles											;5b25	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b26	23 	# 
	dec hl							; delay 6 clock cycles											;5b27	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b28	23 	# 
	nop								; delay 4 clock cycles											;5b29	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5b2a	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;5b2c	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5b2e	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;5b30	f2 2e 5b 	. . [ 
	dec hl							; delay 6 clock cycles											;5b33	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b34	23 	# 
	dec hl							; delay 6 clock cycles											;5b35	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b36	23 	# 
	dec hl							; delay 6 clock cycles											;5b37	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b38	23 	# 
	nop								; delay 4 clock cycles											;5b39	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5b3a	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;5b3c	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5b3e	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;5b40	f2 3e 5b 	. > [ 
	dec hl							; delay 6 clock cycles											;5b43	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b44	23 	# 
	dec hl							; delay 6 clock cycles											;5b45	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b46	23 	# 
	dec hl							; delay 6 clock cycles											;5b47	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b48	23 	# 
	nop								; delay 4 clock cycles											;5b49	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5b4a	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;5b4c	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5b4e	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;5b50	f2 4e 5b 	. N [ 
	dec hl							; delay 6 clock cycles											;5b53	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b54	23 	# 
	dec hl							; delay 6 clock cycles											;5b55	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b56	23 	# 
	dec hl							; delay 6 clock cycles											;5b57	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b58	23 	# 
	nop								; delay 4 clock cycles											;5b59	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5b5a	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 0]		;5b5c	db 11 	. . 
	ld b,a							; store for compare												;5b5e	47 	G 
.waitClockBit8:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5b5f	ed 78 	. x 
	jp p,.waitClockBit8				; wait until Clock BIt = 1										;5b61	f2 5f 5b 	. _ [ 

; -- We have 1st byte read (expected $c3)

	ld a,b							; a - byte from Floppy Disk										;5b64	78 	x 
	cp $c3							; is it C3 (first byte of IDAM ending)?							;5b65	fe c3 	. . 
	jp nz,RD_WaitFor80				; no - start over and find byte = $80							;5b67	c2 4b 5a 	. K Z 

;***************************************************************************************************
;
; Read IDAM (ending) sequence 2nd byte - $18
;

; ---------- [3] --- read byte 18 - second in IDAM sequence

RD_IDAM_18:
	nop								; delay 4 clock cycles											;5b6a	00 	. 
	nop								; delay 4 clock cycles											;5b6b	00 	. 
	nop								; delay 4 clock cycles											;5b6c	00 	. 
	ld a,0							; delay 7 clock cycles											;5b6d	3e 00 	> . 
	ld a,0							; delay 7 clock cycles	(26 in total)							;5b6f	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;5b71	db 11 	. . 
.waitClockBit1:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5b73	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;5b75	f2 73 5b 	. s [ 
	dec hl							; delay 6 clock cycles											;5b78	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b79	23 	# 
	dec hl							; delay 6 clock cycles											;5b7a	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b7b	23 	# 
	dec hl							; delay 6 clock cycles											;5b7c	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b7d	23 	# 
	nop								; delay 4 clock cycles											;5b7e	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5b7f	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;5b81	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5b83	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;5b85	f2 83 5b 	. . [ 
	dec hl							; delay 6 clock cycles											;5b88	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b89	23 	# 
	dec hl							; delay 6 clock cycles											;5b8a	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b8b	23 	# 
	dec hl							; delay 6 clock cycles											;5b8c	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b8d	23 	# 
	nop								; delay 4 clock cycles											;5b8e	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5b8f	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;5b91	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5b93	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;5b95	f2 93 5b 	. . [ 
	dec hl							; delay 6 clock cycles											;5b98	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b99	23 	# 
	dec hl							; delay 6 clock cycles											;5b9a	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b9b	23 	# 
	dec hl							; delay 6 clock cycles											;5b9c	2b 	+ 
	inc hl							; delay 6 clock cycles											;5b9d	23 	# 
	nop								; delay 4 clock cycles											;5b9e	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5b9f	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;5ba1	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5ba3	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;5ba5	f2 a3 5b 	. . [ 
	dec hl							; delay 6 clock cycles											;5ba8	2b 	+ 
	inc hl							; delay 6 clock cycles											;5ba9	23 	# 
	dec hl							; delay 6 clock cycles											;5baa	2b 	+ 
	inc hl							; delay 6 clock cycles											;5bab	23 	# 
	dec hl							; delay 6 clock cycles											;5bac	2b 	+ 
	inc hl							; delay 6 clock cycles											;5bad	23 	# 
	nop								; delay 4 clock cycles											;5bae	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5baf	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;5bb1	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5bb3	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;5bb5	f2 b3 5b 	. . [ 
	dec hl							; delay 6 clock cycles											;5bb8	2b 	+ 
	inc hl							; delay 6 clock cycles											;5bb9	23 	# 
	dec hl							; delay 6 clock cycles											;5bba	2b 	+ 
	inc hl							; delay 6 clock cycles											;5bbb	23 	# 
	dec hl							; delay 6 clock cycles											;5bbc	2b 	+ 
	inc hl							; delay 6 clock cycles											;5bbd	23 	# 
	nop								; delay 4 clock cycles											;5bbe	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5bbf	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;5bc1	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5bc3	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;5bc5	f2 c3 5b 	. . [ 
	dec hl							; delay 6 clock cycles											;5bc8	2b 	+ 
	inc hl							; delay 6 clock cycles											;5bc9	23 	# 
	dec hl							; delay 6 clock cycles											;5bca	2b 	+ 
	inc hl							; delay 6 clock cycles											;5bcb	23 	# 
	dec hl							; delay 6 clock cycles											;5bcc	2b 	+ 
	inc hl							; delay 6 clock cycles											;5bcd	23 	# 
	nop								; delay 4 clock cycles											;5bce	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5bcf	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;5bd1	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5bd3	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;5bd5	f2 d3 5b 	. . [ 
	dec hl							; delay 6 clock cycles											;5bd8	2b 	+ 
	inc hl							; delay 6 clock cycles											;5bd9	23 	# 
	dec hl							; delay 6 clock cycles											;5bda	2b 	+ 
	inc hl							; delay 6 clock cycles											;5bdb	23 	# 
	dec hl							; delay 6 clock cycles											;5bdc	2b 	+ 
	inc hl							; delay 6 clock cycles											;5bdd	23 	# 
	nop								; delay 4 clock cycles											;5bde	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5bdf	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 0]		;5be1	db 11 	. . 
	ld b,a							; store for compare												;5be3	47 	G 
.waitClockBit8:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5be4	ed 78 	. x 
	jp p,.waitClockBit8				; wait until Clock BIt = 1										;5be6	f2 e4 5b 	. . [ 

; -- We have 2nd byte read (expected $18)

	ld a,b							; a - byte from Floppy Disk										;5be9	78 	x 
	cp $18							; is it 18 (second byte of IDAM ending)?						;5bea	fe 18 	. . 
	jp nz,READ						; no - start over and Read a sector from disk					;5bec	c2 22 5a 	. " Z 


;***************************************************************************************************
;
; Read IDAM (ending) sequence 3rd byte - $E7
;

; ---------- [4] --- read byte E7 - third in IDAM (ending) sequence

RD_IDAM_E7:
	nop								; delay 4 clock cycles											;5bef	00 	. 
	nop								; delay 4 clock cycles											;5bf0	00 	. 
	nop								; delay 4 clock cycles											;5bf1	00 	. 
	ld a,0							; delay 7 clock cycles											;5bf2	3e 00 	> . 
	ld a,0							; delay 7 clock cycles	(26 in total)							;5bf4	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;5bf6	db 11 	. . 
.waitClockBit1:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5bf8	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;5bfa	f2 f8 5b 	. . [ 
	dec hl							; delay 6 clock cycles											;5bfd	2b 	+ 
	inc hl							; delay 6 clock cycles											;5bfe	23 	# 
	dec hl							; delay 6 clock cycles											;5bff	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c00	23 	# 
	dec hl							; delay 6 clock cycles											;5c01	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c02	23 	# 
	nop								; delay 4 clock cycles											;5c03	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5c04	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;5c06	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5c08	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;5c0a	f2 08 5c 	. . \ 
	dec hl							; delay 6 clock cycles											;5c0d	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c0e	23 	# 
	dec hl							; delay 6 clock cycles											;5c0f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c10	23 	# 
	dec hl							; delay 6 clock cycles											;5c11	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c12	23 	# 
	nop								; delay 4 clock cycles											;5c13	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5c14	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;5c16	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5c18	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;5c1a	f2 18 5c 	. . \ 
	dec hl							; delay 6 clock cycles											;5c1d	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c1e	23 	# 
	dec hl							; delay 6 clock cycles											;5c1f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c20	23 	# 
	dec hl							; delay 6 clock cycles											;5c21	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c22	23 	# 
	nop								; delay 4 clock cycles											;5c23	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5c24	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;5c26	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5c28	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;5c2a	f2 28 5c 	. ( \ 
	dec hl							; delay 6 clock cycles											;5c2d	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c2e	23 	# 
	dec hl							; delay 6 clock cycles											;5c2f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c30	23 	# 
	dec hl							; delay 6 clock cycles											;5c31	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c32	23 	# 
	nop								; delay 4 clock cycles											;5c33	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5c34	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;5c36	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5c38	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;5c3a	f2 38 5c 	. 8 \ 
	dec hl							; delay 6 clock cycles											;5c3d	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c3e	23 	# 
	dec hl							; delay 6 clock cycles											;5c3f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c40	23 	# 
	dec hl							; delay 6 clock cycles											;5c41	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c42	23 	# 
	nop								; delay 4 clock cycles											;5c43	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5c44	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;5c46	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5c48	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;5c4a	f2 48 5c 	. H \ 
	dec hl							; delay 6 clock cycles											;5c4d	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c4e	23 	# 
	dec hl							; delay 6 clock cycles											;5c4f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c50	23 	# 
	dec hl							; delay 6 clock cycles											;5c51	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c52	23 	# 
	nop								; delay 4 clock cycles											;5c53	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5c54	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;5c56	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5c58	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;5c5a	f2 58 5c 	. X \ 
	dec hl							; delay 6 clock cycles											;5c5d	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c5e	23 	# 
	dec hl							; delay 6 clock cycles											;5c5f	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c60	23 	# 
	dec hl							; delay 6 clock cycles											;5c61	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c62	23 	# 
	nop								; delay 4 clock cycles											;5c63	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5c64	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 0]		;5c66	db 11 	. . 
	ld b,a							; store for compare												;5c68	47 	G 
.waitClockBit8:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5c69	ed 78 	. x 
	jp p,.waitClockBit8				; wait until Clock BIt = 1										;5c6b	f2 69 5c 	. i \ 

; -- We have 3rd byte read (expected $e7)

	ld a,b							; a - byte from Floppy Disk										;5c6e	78 	x 
	cp $e7							; is it E7 (third byte of IDAM ending)?							;5c6f	fe e7 	. . 
	jp nz,READ						; no - start over and Read a sector from disk					;5c71	c2 22 5a 	. " Z 

;***************************************************************************************************
;
; Read IDAM (ending) sequence 4th byte - $FE
;

; ---------- [5] --- read byte FE - forth in IDAM (ending) sequence

RD_IDAM_FE:
	nop								; delay 4 clock cycles											;5c74	00 	. 
	nop								; delay 4 clock cycles											;5c75	00 	. 
	nop								; delay 4 clock cycles											;5c76	00 	. 
	ld a,0							; delay 7 clock cycles											;5c77	3e 00 	> . 
	ld a,0							; delay 7 clock cycles	(26 in total)							;5c79	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;5c7b	db 11 	. . 
.waitClockBit1:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5c7d	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;5c7f	f2 7d 5c 	. } \ 
	dec hl							; delay 6 clock cycles											;5c82	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c83	23 	# 
	dec hl							; delay 6 clock cycles											;5c84	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c85	23 	# 
	dec hl							; delay 6 clock cycles											;5c86	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c87	23 	# 
	nop								; delay 4 clock cycles											;5c88	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5c89	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;5c8b	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5c8d	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;5c8f	f2 8d 5c 	. . \ 
	dec hl							; delay 6 clock cycles											;5c92	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c93	23 	# 
	dec hl							; delay 6 clock cycles											;5c94	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c95	23 	# 
	dec hl							; delay 6 clock cycles											;5c96	2b 	+ 
	inc hl							; delay 6 clock cycles											;5c97	23 	# 
	nop								; delay 4 clock cycles											;5c98	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5c99	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;5c9b	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5c9d	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;5c9f	f2 9d 5c 	. . \ 
	dec hl							; delay 6 clock cycles											;5ca2	2b 	+ 
	inc hl							; delay 6 clock cycles											;5ca3	23 	# 
	dec hl							; delay 6 clock cycles											;5ca4	2b 	+ 
	inc hl							; delay 6 clock cycles											;5ca5	23 	# 
	dec hl							; delay 6 clock cycles											;5ca6	2b 	+ 
	inc hl							; delay 6 clock cycles											;5ca7	23 	# 
	nop								; delay 4 clock cycles											;5ca8	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5ca9	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;5cab	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5cad	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;5caf	f2 ad 5c 	. . \ 
	dec hl							; delay 6 clock cycles											;5cb2	2b 	+ 
	inc hl							; delay 6 clock cycles											;5cb3	23 	# 
	dec hl							; delay 6 clock cycles											;5cb4	2b 	+ 
	inc hl							; delay 6 clock cycles											;5cb5	23 	# 
	dec hl							; delay 6 clock cycles											;5cb6	2b 	+ 
	inc hl							; delay 6 clock cycles											;5cb7	23 	# 
	nop								; delay 4 clock cycles											;5cb8	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5cb9	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;5cbb	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5cbd	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;5cbf	f2 bd 5c 	. . \ 
	dec hl							; delay 6 clock cycles											;5cc2	2b 	+ 
	inc hl							; delay 6 clock cycles											;5cc3	23 	# 
	dec hl							; delay 6 clock cycles											;5cc4	2b 	+ 
	inc hl							; delay 6 clock cycles											;5cc5	23 	# 
	dec hl							; delay 6 clock cycles											;5cc6	2b 	+ 
	inc hl							; delay 6 clock cycles											;5cc7	23 	# 
	nop								; delay 4 clock cycles											;5cc8	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5cc9	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;5ccb	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5ccd	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;5ccf	f2 cd 5c 	. . \ 
	dec hl							; delay 6 clock cycles											;5cd2	2b 	+ 
	inc hl							; delay 6 clock cycles											;5cd3	23 	# 
	dec hl							; delay 6 clock cycles											;5cd4	2b 	+ 
	inc hl							; delay 6 clock cycles											;5cd5	23 	# 
	dec hl							; delay 6 clock cycles											;5cd6	2b 	+ 
	inc hl							; delay 6 clock cycles											;5cd7	23 	# 
	nop								; delay 4 clock cycles											;5cd8	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5cd9	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;5cdb	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5cdd	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;5cdf	f2 dd 5c 	. . \ 
	dec hl							; delay 6 clock cycles											;5ce2	2b 	+ 
	inc hl							; delay 6 clock cycles											;5ce3	23 	# 
	dec hl							; delay 6 clock cycles											;5ce4	2b 	+ 
	inc hl							; delay 6 clock cycles											;5ce5	23 	# 
	dec hl							; delay 6 clock cycles											;5ce6	2b 	+ 
	inc hl							; delay 6 clock cycles											;5ce7	23 	# 
	nop								; delay 4 clock cycles											;5ce8	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5ce9	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 0]		;5ceb	db 11 	. . 
	ld b,a							; store for compare												;5ced	47 	G 
.waitClockBit8:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5cee	ed 78 	. x 
	jp p,.waitClockBit8				; wait until Clock BIt = 1										;5cf0	f2 ee 5c 	. . \ 

; -- We have 4th byte read (expected $fe)

	ld a,b							; a - byte from Floppy Disk										;5cf3	78 	x 
	cp $fe							; is it FE (fourth byte of IDAM ending)?						;5cf4	fe fe 	. . 
	jp nz,READ						; no - start over and  Read a sector from disk					;5cf6	c2 22 5a 	. " Z 

;***************************************************************************************************
;
; Read Sector Data Bytes and Checksum (128+2 bytes) 
;

; ---------- [6] --- read Sector Data Byte

RD_DataByte:
	nop								; delay 4 clock cycles											;5cf9	00 	. 
	nop								; delay 4 clock cycles											;5cfa	00 	. 
	nop								; delay 4 clock cycles											;5cfb	00 	. 
	ld a,0							; delay 7 clock cycles											;5cfc	3e 00 	> . 
	ld a,0							; delay 7 clock cycles	(26 in total)							;5cfe	3e 00 	> . 
RD_NextDataByte:
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 7]		;5d00	db 11 	. . 
.waitClockBit1:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5d02	ed 78 	. x 
	jp p,.waitClockBit1				; wait until Clock BIt = 1										;5d04	f2 02 5d 	. . ] 
	dec hl							; delay 6 clock cycles											;5d07	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d08	23 	# 
	dec hl							; delay 6 clock cycles											;5d09	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d0a	23 	# 
	dec hl							; delay 6 clock cycles											;5d0b	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d0c	23 	# 
	nop								; delay 4 clock cycles											;5d0d	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5d0e	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 6]		;5d10	db 11 	. . 
.waitClockBit2:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5d12	ed 78 	. x 
	jp p,.waitClockBit2				; wait until Clock BIt = 1										;5d14	f2 12 5d 	. . ] 
	dec hl							; delay 6 clock cycles											;5d17	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d18	23 	# 
	dec hl							; delay 6 clock cycles											;5d19	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d1a	23 	# 
	dec hl							; delay 6 clock cycles											;5d1b	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d1c	23 	# 
	nop								; delay 4 clock cycles											;5d1d	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5d1e	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 5]		;5d20	db 11 	. . 
.waitClockBit3:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5d22	ed 78 	. x 
	jp p,.waitClockBit3				; wait until Clock BIt = 1										;5d24	f2 22 5d 	. " ] 
	dec hl							; delay 6 clock cycles											;5d27	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d28	23 	# 
	dec hl							; delay 6 clock cycles											;5d29	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d2a	23 	# 
	dec hl							; delay 6 clock cycles											;5d2b	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d2c	23 	# 
	nop								; delay 4 clock cycles											;5d2d	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5d2e	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 4]		;5d30	db 11 	. . 
.waitClockBit4:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5d32	ed 78 	. x 
	jp p,.waitClockBit4				; wait until Clock BIt = 1										;5d34	f2 32 5d 	. 2 ] 
	dec hl							; delay 6 clock cycles											;5d37	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d38	23 	# 
	dec hl							; delay 6 clock cycles											;5d39	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d3a	23 	# 
	dec hl							; delay 6 clock cycles											;5d3b	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d3c	23 	# 
	nop								; delay 4 clock cycles											;5d3d	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5d3e	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 3]		;5d40	db 11 	. . 
.waitClockBit5:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5d42	ed 78 	. x 
	jp p,.waitClockBit5				; wait until Clock BIt = 1										;5d44	f2 42 5d 	. B ] 
	dec hl							; delay 6 clock cycles											;5d47	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d48	23 	# 
	dec hl							; delay 6 clock cycles											;5d49	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d4a	23 	# 
	dec hl							; delay 6 clock cycles											;5d4b	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d4c	23 	# 
	nop								; delay 4 clock cycles											;5d4d	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5d4e	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 2]		;5d50	db 11 	. . 
.waitClockBit6:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5d52	ed 78 	. x 
	jp p,.waitClockBit6				; wait until Clock BIt = 1										;5d54	f2 52 5d 	. R ] 
	dec hl							; delay 6 clock cycles											;5d57	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d58	23 	# 
	dec hl							; delay 6 clock cycles											;5d59	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d5a	23 	# 
	dec hl							; delay 6 clock cycles											;5d5b	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d5c	23 	# 
	nop								; delay 4 clock cycles											;5d5d	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5d5e	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 1]		;5d60	db 11 	. . 
.waitClockBit7:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5d62	ed 78 	. x 
	jp p,.waitClockBit7				; wait until Clock BIt = 1										;5d64	f2 62 5d 	. b ] 
	dec hl							; delay 6 clock cycles											;5d67	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d68	23 	# 
	dec hl							; delay 6 clock cycles											;5d69	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d6a	23 	# 
	dec hl							; delay 6 clock cycles											;5d6b	2b 	+ 
	inc hl							; delay 6 clock cycles											;5d6c	23 	# 
	nop								; delay 4 clock cycles											;5d6d	00 	. 
	ld a,0							; delay 7 clock cycles	(47 in total)							;5d6e	3e 00 	> . 
	in a,(FLDATA)					; a - read byte from disk (shift FLDATA register) [bit 0]		;5d70	db 11 	. . 
	ex af,af'						; save a (byte from Floppy Disk) in alt register				;5d72	08 	. 
.waitClockBit8:
; -- wait for FDC Clock Pulse
	in a,(c)						; read Clock Bit from Flopy Drive								;5d73	ed 78 	. x 
	jp p,.waitClockBit8				; wait until Clock BIt = 1										;5d75	f2 73 5d 	. s ] 

; -- We have Data byte from Disk

	inc hl							; increment address in Sector Buffer to store new Byte			;5d78	23 	# 
	dec e							; decrement number of bytes to read from Disk					;5d79	1d 	. 
	jr z,RD_VerifyCRC				; if all read verify Sector Data Checksum						;5d7a	28 07 	( . 

; -- store Data Byte into Sector Buffer and read next byte
	ex af,af'						; restore a - Data Byte from Disk								;5d7c	08 	. 
	ld (hl),a						; store Data Byte in Sector Buffer								;5d7d	77 	w 
	ld a,r							; delay 9 clock cycles											;5d7e	ed 5f 	. _ 
	jp RD_NextDataByte				; start read next Data Byte										;5d80	c3 00 5d 	. . ] 

;***************************************************************************************************
;
; Verify Sector Data Checksum
;

; ---------- [7] --- read Track Number

RD_VerifyCRC:
	call CalcSectorCRC				; de - sum of all 128 bytes from Sector Buffer					;5d83	cd 0b 5a 	. . Z 
	inc hl							; hl - points to next byte from Disk (checksum LSB)				;5d86	23 	# 
	ld a,(hl)						; a - checksum LSB from Disk									;5d87	7e 	~ 
	cp e							; is equal to calculated ?										;5d88	bb 	. 
	jr nz,RD_Error					; no - try read again or exit with Error 10 - CHECKSUM ERROR	;5d89	20 05 	  . 
	inc hl							; hl - points to next byte from Disk (checksum MSB)				;5d8b	23 	# 
	ld a,(hl)						; a - checksum MSB from Disk									;5d8c	7e 	~ 
	cp d							; is equal to calculated ?										;5d8d	ba 	. 
	jr z,RS_ExitOK					; yes - exit with Error 0 - NO ERROR							;5d8e	28 0d 	( . 

RD_Error:
	ld a,(iy+RETRY)					; a - number of read tries when CRC error 						;5d90	fd 7e 13 	. ~ . 
	dec a							; decrement Try Counter	- is it already 0?						;5d93	3d 	= 
	ld (iy+RETRY),a					; store back number of tries									;5d94	fd 77 13 	. w . 
	jp nz,RD_StartRead				; no - start Read Sector again									;5d97	c2 26 5a 	. & Z 
; -- no more try - exit with Error 10 - CHECKSUM ERROR
	ld a,10							; a - Error 10 - CHECKSUM ERROR									;5d9a	3e 0a 	> . 
	ret								; --------------------- End of Proc (with Error) --------------	;5d9c	c9 	. 

RS_ExitOK:
; -- Success
	xor a							; a - Error 00 - NO ERROR										;5d9d	af 	. 
	ret								; --------------------- End of Proc ---------------------------	;5d9e	c9 	. 



;***************************************************************************************************
; Wait for Break key released
; IN: none
; OUT: a - Error code (17) - BREAK pressed
RD_BreakError:
; -- wait until Break key is released
	ld a,17							; a - Error 17 - BREAK											;5d9f	3e 11 	> . 
	or a							; clear Z flag													;5da1	b7 	. 
	ret								; -------------------- End of Proc ----------------------------	;5da2	c9 	. 




;***************************************************************************************************
; Delay n miliseconds
; Routine is tuned for CPU running at 3.58 MHz
;---------------------------------------------------------------------------------------------------
; IN: BC - number of miliseconds to delay
; OUT: none 
;***************************************************************************************************
DLY:
	push bc							; save bc - number of miliseconds								;5da3	c5 	. 
; -- setup 1ms loop 
	ld bc,137						; number of loop iteration per 1 ms								;5da4	01 89 00 	. . . 
.loop:
	dec bc							; decrement loop counter										;5da7	0b 	. 
	ld a,b							; test if counter is 0											;5da8	78 	x 
	or c							; is bc == 0 ?													;5da9	b1 	. 
	jr nz,.loop						; no - continue loop											;5daa	20 fb 	  . 
; -- decrement number of miliseconds of wait
	pop bc							; restore bc - miliseconds counter								;5dac	c1 	. 
	dec bc							; decrement miliseconds counter									;5dad	0b 	. 
	ld a,b							; test if counter is 0											;5dae	78 	x 
	or c							; is bc == 0 ?													;5daf	b1 	. 
	jr nz,DLY						; no - wait another milisecond									;5db0	20 f1 	  . 
	ret								; -------------------- End of Proc ----------------------------	;5db2	c9 	. 



;***************************************************************************************************
; Step the stepper N tracks inwards specified by register b 
;---------------------------------------------------------------------------------------------------
; NOTE: Stepper Phase variable contains 4 bits values duplicated in high and low nibble
; this way futher rotation operations used by StepIn and StepOut don't need any corrections
; IN: b - how many tracks to stepin
;***************************************************************************************************
STPIN:
; -- calculate maximum number of tracks we can step in from current
	ld a,(iy+DTRCK)					; a - current Track Number										;5db3	fd 7e 14 	. ~ . 
	add a,b							; add number of tracks requested								;5db6	80 	. 
	cp 40							; is final Track number >= 40?									;5db7	fe 28 	. ( 
	jr c,.continue					; no - continue													;5db9	38 02 	8 . 

; -- DOS supports only 40 tracks - force last one
	ld a,39							; set final target Track number to 39							;5dbb	3e 27 	> ' 

.continue:
	ld (iy+DTRCK),a					; set final number as current track number						;5dbd	fd 77 14 	. w . 
	sla b							; b - physical steps needed (b * 2 steps per Track)				;5dc0	cb 20 	.   

.doStepIn:
; -- calculate and store new Step Phase 
	ld a,(iy+PHASE)					; a - current Step Phase										;5dc2	fd 7e 38 	. ~ 8 
	ld c,a							; c - save current Step Phase									;5dc5	4f 	O 
	rlca							; rotate left to get next Phase (i.e. 0001 -> 0010)				;5dc6	07 	. 

; -- write Half-Step Phase to FDC (combined old and new bits)
; -- example: when old Phase was 0001 and new Phase is 0010 then combined Phase is 0011
	push af							; save a - new Step Phase										;5dc7	f5 	. 
	ld (iy+PHASE),a					; set new value as current Step Phase							;5dc8	fd 77 38 	. w 8 
	or c							; a - combine old and new values to Half-Step Phase				;5dcb	b1 	. 
; -- write Step Phase
	call WriteStepPhase				; write Half-Step to FDC - move Disk Head						;5dcc	cd 17 5e 	. . ^ 
; -- delay 2 ms
	push bc							; save bc - physical steps needed								;5dcf	c5 	. 
	ld bc,2							; number of miliseconds to delay								;5dd0	01 02 00 	. . . 
	call DLY						; delay 2 ms 													;5dd3	cd a3 5d 	. . ] 
	pop bc							; restore bc - physical steps needed							;5dd6	c1 	. 
; -- write Step Phase
	pop af							; restore a - new Step Phase									;5dd7	f1 	. 
	call WriteStepPhase				; write new Step Phase to FDC - move Disk Head					;5dd8	cd 17 5e 	. . ^ 
; -- delay 14 ms
	push bc							; save bc - physical steps needed								;5ddb	c5 	. 
	ld bc,14						; number of miliseconds to delay								;5ddc	01 0e 00 	. . . 
	call DLY						; delay 14 ms													;5ddf	cd a3 5d 	. . ] 
	pop bc							; restore bc - physical steps needed							;5de2	c1 	. 
	djnz .doStepIn					; continue to Step-in required times							;5de3	10 dd 	. . 
	ret								; ----------------------- End of Proc -------------------------	;5de5	c9 	. 



;***************************************************************************************************
; Step the stepper N tracks outwards specified by register b 
;---------------------------------------------------------------------------------------------------
; NOTE: Stepper Phase variable contains 4 bits values duplicated in high and low nibble
; this way futher rotation operations used by StepIn and StepOut don't need any corrections
; IN: b - how many tracks to step out
;***************************************************************************************************
STPOUT:
; -- calculate maximum number of tracks we can step out from current
	ld a,(iy+DTRCK)					; a - current Track Number										;5de6	fd 7e 14 	. ~ . 
	sub b							; subtract number of tracks requested - is result < 0 ?			;5de9	90 	. 
	jp p,.continue					; no - continue													;5dea	f2 ee 5d 	. . ] 

; -- DOS supports tracks from 0 to 39 - force first one
	xor a							; set final target Track number to 0							;5ded	af 	. 

.continue:
	ld (iy+DTRCK),a					; set final number as current track number						;5dee	fd 77 14 	. w . 
	sla b							; b - physical steps needed (b * 2 steps per Track)				;5df1	cb 20 	.   

.doStepOut:
; -- calculate and store new Step Phase 
	ld a,(iy+PHASE)					; a - current Step Phase										;5df3	fd 7e 38 	. ~ 8 
	ld c,a							; c - save current Step Phase									;5df6	4f 	O 
	rrca							; rotate right to get next Phase (i.e. 0100 -> 0010)			;5df7	0f 	. 

; -- write Half-Step Phase to FDC (combined old and new bits)
; -- example: when old Phase was 0100 and new Phase is 0010 then combined Phase is 0110
	push af							; save a - new Step Phase										;5df8	f5 	. 
	ld (iy+PHASE),a					; set new value as current Step Phase							;5df9	fd 77 38 	. w 8 
	or c							; a - combine old and new values to Half-Step Phase				;5dfc	b1 	. 
; -- write Step Phase
	call WriteStepPhase				; write Half-Step to FDC - move Disk Head						;5dfd	cd 17 5e 	. . ^ 
; -- delay 2 ms
	push bc							; save bc - physical steps needed								;5e00	c5 	. 
	ld bc,2							; number of miliseconds to delay								;5e01	01 02 00 	. . . 
	call DLY						; delay 2 ms 													;5e04	cd a3 5d 	. . ] 
	pop bc							; restore bc - physical steps needed							;5e07	c1 	. 
; -- write Step Phase
	pop af							; restore a - new Step Phase									;5e08	f1 	. 
	call WriteStepPhase				; write new Step Phase to FDC - move Disk Head					;5e09	cd 17 5e 	. . ^ 
	push bc							; save bc - physical steps needed								;5e0c	c5 	. 
	ld bc,14						; number of miliseconds to delay								;5e0d	01 0e 00 	. . . 
	call DLY						; delay 14 ms 													;5e10	cd a3 5d 	. . ] 
	pop bc							; restore bc - physical steps needed							;5e13	c1 	. 
	djnz .doStepOut					; continue to Step-out required times							;5e14	10 dd 	. . 
	ret								; ----------------------- End of Proc -------------------------	;5e16	c9 	. 


;***************************************************************************************************
; Write new Step Phase bits to Floppy Disk COntroller
; IN: a - new Step Phase in lower 4 bits 
WriteStepPhase:
	and FL_STEPPER_MASK				; only lower 4 bits of value									;5e17	e6 0f 	. . 
	ld c,a							; c - new Step Phase bits										;5e19	4f 	O 
	ld a,%11110000					; mask to select only high 4 bits								;5e1a	3e f0 	> . 
	and (iy+LTHCPY)					; a - FLCtrl last value w/o Step Phase bits						;5e1c	fd a6 33 	. . 3 
	or c							; a - add new Step Phase bits									;5e1f	b1 	. 
	ld (iy+LTHCPY),a				; store FLCtrl to shadow register								;5e20	fd 77 33 	. w 3 
	out (FLCTRL),a					; set Flopy Control byte										;5e23	d3 10 	. . 
	ret								; ------------------ End of Proc ------------------------------	;5e25	c9 	. 


;***************************************************************************************************
; Disk power ON
; --------------------------------------------------------------------------------------------------
; Turn ON the power of the drive selected in DOS vector IY+DK. 
; IN: IY+DK: $10 - Drive 1 selected, $80 - Drive 2 selected
; OUT: ---
; Registers affected: A
;***************************************************************************************************
PWRON:
; -- get current state of FDD Step Motor
	ld a,(iy+PHASE)					; get current Step Motor Phase									;5e26	fd 7e 38 	. ~ 8 
	and FL_STEPPER_MASK				; only 4 low bits												;5e29	e6 0f 	. . 
; -- add bits sent before to Floppy Drive Control Register 
	or (iy+LTHCPY)					; add last byte sent to FLCtrl 									;5e2b	fd b6 33 	. . 3 
; -- select drive
	or (iy+DK)						; set bit for selected drive 									;5e2e	fd b6 0b 	. . . 
; -- write new parameters to Control register and it's shadow
	ld (iy+LTHCPY),a				; store FLCtrl to shadow register								;5e31	fd 77 33 	. w 3 
	out (FLCTRL),a					; set Flopy Control byte										;5e34	d3 10 	. . 
	ret								; ------------------ End of Proc ------------------------------	;5e36	c9 	. 


;***************************************************************************************************
; Disk power OFF
;---------------------------------------------------------------------------------------------------
; Turn OFF the power to the disk. 
; Both disks are turned OFF no matter which one was selected in iy+DK.
; IN: ---
; OUT: ---
;***************************************************************************************************
PWROFF:
; -- get bits sent before to Floppy Drive Control Register 
	ld a,(iy+LTHCPY)				; get last byte sent to FLCtrl 									;5e37	fd 7e 33 	. ~ 3 
; -- clear WriteReq bit (deactivate) 
	or FL_WRITE_REQ					; set bit 6 - Write Request (inactive)							;5e3a	f6 40 	. @ 
; -- disable drive D1 and D2 and set Step Motor Phase to 0-0-0-0
	and %01100000					; clear all bits except WriteReq and Write Data					;5e3c	e6 60 	. ` 
; -- write new parameters to Control register and it's shadow
	ld (iy+LTHCPY),a				; store FLCtrl to shadow register								;5e3e	fd 77 33 	. w 3 
	out (FLCTRL),a					; set Flopy Control byte										;5e41	d3 10 	. . 
	ret								; ------------------ End of Proc ------------------------------	;5e43	c9 	. 
	
	
;***************************************************************************************************
; END	
	ds	444, $ff					;5e44	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	. 
									;5e54	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5e64	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5e74	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5e84	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5e94	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5ea4	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5eb4	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5ec4	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5ed4	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5ee4	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5ef4	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5f04	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5f14	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5f24	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5f34	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5f44	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5f54	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5f64	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5f74	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5f84	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5f94	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5fa4	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5fb4	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5fc4	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5fd4	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5fe4	ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff ff 	.  
									;5ff4	ff ff ff ff ff ff ff ff ff ff ff ff 
