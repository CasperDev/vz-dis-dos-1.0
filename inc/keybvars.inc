SysHwINTState		equ		$6800		; Hardware INT line on bit 7 
AllKeyRows			equ		$6800		; Address to read all keys at once
CtrlKeyRow			equ		$68fd		; Address of Keyboard Row with CTRL key
CtrlKeyCol			equ		2			; Bit Number of Keyboard Column with CTRL key
SpaceKeyRow			equ		$68ef		; Address of Keyboard Row with SPACE key
SpaceKeyCol			equ		4			; Bit Number of Keyboard Column with SPACE key
BreakKeybRow		equ		$68df		; Address of Keyboard Row with BREAK key
BreakKeybMask		equ		%00000100	; Bitmask of Keyboard Column with BREAK key
BreakKeyCol			equ		2			; Bit Number of Keyboard Column with BREAK key
NumsKeyRow			equ		$68f7		; Address of Keyboard Row with Numbers (keys: 1,2,3,4,5)
Num1KeyCol			equ		4			; Bit Number of Keyboard Column with '1' key
Num2KeyCol			equ		1			; Bit Number of Keyboard Column with '2' key
