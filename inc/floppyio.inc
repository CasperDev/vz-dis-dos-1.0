;***************************************************************************************************
;
;   I / O   F L O P P Y   D I S K   C O N T R O L L E R   P O R T S
;
;---------------------------------------------------------------------------------------------------
;
; Bit 0..Bit 3 : Stepper-motor control phases (active HIGH)
; Bit 4        : Drive 1 enable.(active HIGH)
; Bit 5        : Write Data (inverted, active LOW writes 1) => Output pulse when writing to diskette
; Bit 6        : Write Request (active LOW) => Access type (0 = write, 1 = read)
; Bit 7        : Drive 2 enable (active HIGH)
FLCTRL				equ		$10		; (write only) Floppy Disk Control Register

FLDATA				equ		$11		; (read only) Data Byte from FDC

FLPOOL				equ		$12		; (read only) Clock Pulse from FDC (Bit 7)

FLWRPROT			equ		$13		; (read only) Write Protect Status (Bit 7) 1=Write Protected

;--------- Bits
FL_STEPPER_MASK	equ	%00001111		; Bit 0 -.Bit 3 :Stepper-motor control phases (active HIGH)
FL_DRV_1_ENABLE	equ	%00010000		; Bit 4 : Drive 1 enable.(active HIGH)
FL_WRITE_DATA	equ	%00100000		; Bit 5 : Write Data Bit 
FL_WRITE_REQ	equ	%01000000		; Bit 6 : Write Request (active LOW)
FL_DRV_2_ENABLE	equ	%10000000		; Bit 7 : Drive 2 enable (active HIGH)



