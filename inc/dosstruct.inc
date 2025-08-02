;***************************************************************************************************
;
;  D O S   S T R U C T U R E   F I E L D S
;
;---------------------------------------------------------------------------------------------------
;
; File number.
; When processing a data file, this is the number of the FCB block used.
;   0 = FCB1 
;   1 = FCB2
FILNO 				equ		0		; IY+00 FILE# (1 byte)

; Filename 
; Name of the file to process. Must be entered by the user program before 
; each file/program access.
FNAM				equ		1		; IY+0l FILENAME (8 bytes)

; File Type (2 bytes)
;   Byte 1 = target type.
;   Byte 2 = actual type.
; From the user program, the type of file to be processed is in the first byte.
TYPE 				equ		9		; IY+09 FILE TYPE (2 bytes)

; Selected Drive.
;   0x10 = Drive 1
;   0x80 = Drive 2
; Drive 1 (0x10) is set during initialization.
DK 					equ		11		; IY+0b SELECTED DRIVE#  (1 byte)

; Access type.
;   0 = read 
;   1 = write 
; Must be set by the user program. 
; With BASIC, this is done with the OPEN command.
RQST 				equ		12		; IY+0c REQUEST CODE (1 byte)

; Starting drive (source)
;   1 = Drive 1
;   2 = Drive 2
; Used by DCOPY command
SOURCE 				equ		13		; IY+0d SOURCE DRIVE FOR DCOPY (1 byte)

; User Buffer Address
; Address of a user buffer area to or from which data is to be transferred.
; When loading and saving programs, this is the program area.
; When reading data files, it is the BASIC input/output buffer.
UBFR 				equ		14		; IY+0e USER BUFFER ADDRESS (16bit address)

; Target drive (destination)
;   1 = Drive 1
;   2 = Drive 2
; Used by DCOPY command
DESTIN 				equ		16		; IY+10 DEST DRIVE FOR DCOPY (1 byte)

; User Sector Number.
; Number of the Sector to be used in current operation.
SCTR 				equ		17		; IY+11 USER SPEC. SECTOR NUMBER

; User Track Number.
; Number of the Track to be used in current operation.
TRCK 				equ		18		; IY+12 USER SPEC. TRACK NUMBER

; Retry counter for read errors (checksum).
; Set to 10 upon initialization.
RETRY 				equ		19		; IY+13 RETRY COUNT (1 byte)

; Current track number over which the read/write head is located.
DTRCK 				equ		20		; IY+14 CURRENT TRACK NUMBER (1 byte)

; Marker field for the next sector to be addressed.
NSCT 				equ		21		; IY+15 NEXT SCTR NUMBER (1 byte)

; Marker field for the next track to be addressed.
NTRK 				equ		22		; IY+16 NEXT TRK NUMBER (1 byte)

; File Control Block 1. (13 bytes)
;   0  FLAG Indicates the status of the FCB. 
;             0 - FCB not used 
;             1 - FCB used, file currently not active 
;             2 - FCR used, file active.
;            Active means that a current sector of this file is in the data buffer for processing
;   1 ACCESS Access type for this file.
;             0 - read
;             1 - write
;   2 FNAM   Filename (8 bytes)
;  10 TRK#   Track Number 
;  11 SCTR#  Number of currently processed Sector
;  12 PTR    Index to the next byte in this sector to be processed
FCB1 				equ		23		; IY+17 FILE CONTROL BLOCK 1 (13 bytes) 

; File Control Block 2. (13 bytes)
;   0  FLAG Indicates the status of the FCB. 
;             0 - FCB not used 
;             1 - FCB used, file currently not active 
;             2 - FCR used, file active.
;            Active means that a current sector of this file is in the data buffer for processing
;   1 ACCESS Access type for this file.
;             0 - read
;             1 - write
;   2 FNAM   Filename (8 bytes)
;  10 TRK#   Track Number 
;  11 SCTR#  Number of currently processed Sector
;  12 PTR    Index to the next byte in this sector to be processed

FCB2 				equ		36		; IY+24 FILE CONTROL BLOCK 1 (13 bytes) 


; Pointer to the DOS data buffer.
; Used for writing and reading a sector.
; This is located immediately after the DOS vectors in the work area.
DBFR 				equ		49		; IY+31 DATA BUFFER ADDRESS (16bit address)

; Copy of the command byte sent to the Floppy Disk Controller.
LTHCPY 				equ		51		; IY+33 COPY OF LATCH (1 byte)

; Disk Allocation Map buffer.
; Pointer to the DOS buffer in which 
; the sector alloacation map is temporarily stored.
; This is behind the data buffer in the DOS work area.
MAPADR 				equ		52		; IY+34 TRACK/SECTOR MAP ADDRESS (16bit address)

; Track counter for the DCOPY command.
TRKCNT 				equ		54		; IY+36 TRK CNT FOR DCOPY (1 byte)

; Track pointer for the DCOPY command.
TRKPTR 				equ		55		; IY+37 TRK PTR FOR DCOPY (1 byte)


; Step pulse raster for moving drive head (track adjustment).
; Floppy Controller accept 4 bits of Stepping Motor Phase but for simplicity
; of futher calculations this variable holds 8 bits with 4 lower bits mirrored in 4 high bits.
PHASE 				equ		56		; IY+38 STEPPER PHASE (1 byte)

; Flag for DCOPY
DCPYF				equ 	57		; IY+39 DCOPY FLAG (1 byte)

; Reserved for extensions.
RESVE				equ 	58		; IY+3a  Reserved for extensions. (10 bytes)

SectorHeader		equ		67		; IY+43 SECTOR HEADER (10 bytes) (ending sequence: GAP2 + IDAM ending)

SectorBuffer		equ		77		; IY+4d BUFFER DATA (128 bytes + 2 bytes Checksum)

SectorCRCBuf		equ		205		; IY+CD	BUFFER DATA CRC (2 bytes)	

Unknown				equ     207  	; IY+CF ??? (24 bytes)

MapBuffer			equ		231		; IY+e7 DISK ALLOCATION MAP BUFFER (80 bytes)

