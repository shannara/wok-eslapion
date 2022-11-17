// Lzsa2Decode:
#ifndef FLAT32
//   input   ds:si=inStream, es:di=outStream
//   output  outStream[], ds:si, es:di
	.code16
#define AX	%ax
#define BX	%bx
#define BP	%bp
#define SI	%si
#define DI	%di
#else
//   input   esi=inStream, edi=outStream
//   output  outStream[], ds:esi, es:edi
	.code32
#define AX	%eax
#define BX	%ebx
#define BP	%ebp
#define SI	%esi
#define DI	%edi
#endif

MATCH_RUN_LEN		=	7
LITERALS_RUN_LEN	=	3
MIN_MATCH_SIZE		=	2
MIN_LITERALS_SIZE	=	0

#define PACKED_ONLY			// assume no copy block, optional
//#define PARANOIA			// cover rare cases, optional
 
lzsa2main:
#ifdef PARANOIA
	cld
#endif
#ifndef RAW_FORMAT
# if defined(PARANOIA) && !defined(FLAT32) && !defined(FLAT16)
	xorw	%cx, %cx
	call	normalize
# endif
	lodsw
	cmpw	$0x9E7B, %ax	// magic
	jne	lzsa2main
	lodsb
	testb	$0x20, %al	// lzsa2
	je	lzsa2main
lzsa2block:			// uncompress chunk
# if !defined(FLAT32) && !defined(FLAT16)
	xorw	%cx, %cx
	call	normalize
# endif
	lodsw			// block size
	xchgw	%ax, %cx
	lodsb
# ifndef PACKED_ONLY
	orb	%al, %al
	jns	lzsa2compressed
#  if !defined(FLAT32) && !defined(FLAT16OUT)
	movw	%cx, %dx
	andb	$0x7F, %ch
	andw	$0x8000, %dx
copy32k:
	call	lzsa2movStr
	xchg	%dx, %cx
	incw	%cx
	loop	copy32k
#  else
	movsb			// copy block
copylp:
	movsb			// copy block
	loop	copylp		// handle 64K case
#  endif
	jmp	lzsa2block
lzsa2compressed:
	jne	lzsa2chunk	// 64Kb block
# endif
	jcxz	lzsa2quit	// bail if we hit EOD
# if !defined(FLAT16)
	movw	%cx, %dx
	xorw	%cx, %cx
	call	normalize
	addw	%si, %dx
	xchgw	%ax, %dx
# else
	movw	%si, %ax
	addw	%cx, %ax
# endif
	call	nothing
nothing:
	popw	%bx
	movw	%ax, %cs:maxsi+2-nothing(%bx)
#else
# if !defined(FLAT16)
	xorw	%cx, %cx
	call	normalize
# endif
#endif
	movb	$1, %dh		// no nibble stored
lzsa2chunk:			// uncompress chunk
	lodsb			// get token XYZ|LL|MMM
#if !defined(FLAT32) && !defined(FLAT16OUT)
	pushw	%ax
#else
	movb	%al, %bl	// keep token in bl
#endif
	shrb	$3, %al		// shift literals length into place
	movw	$LITERALS_RUN_LEN*256+MIN_LITERALS_SIZE, %cx
	call	lzsa2len	// %ch = LITERALS_RUN_LEN
#if !defined(FLAT32) && !defined(FLAT16OUT)
	call	lzsa2movLit	// copy %cx literals from %ds:%si to %es:%di
	popw	%bx
#else
	rep	movsb		// copy %cx literals from %ds:%si to %es:%di
#endif
#ifndef RAW_FORMAT
maxsi:
	cmpw	$0x1234, %si
	jae	lzsa2block	// bail if we hit EOD
#endif
#ifdef FLAT32
	orl	$-1, %eax	// set offset bits 31-8 to 1
#else
	movb	$-1, %ah	// set offset bits 15-8 to 1
#endif
// XYZ
	movb	%bl, %al
	testb	$0xC0, %al	//  check match offset mode in token (X bit)
	js	rep_match_or_large_offset
	jne	offset_9_bit
// 00Z 5-bit offset: read a nibble for offset bits 1-4 and use the inverted bit Z of the token as bit 0 of the offset.
//                   set bits 5-15 of the offset to 1.
	cmpb	$0x20, %al	// test bit 5
	call	getByteFromNibble
	jmp	get_match_length
offset_9_bit:
// 01Z 9-bit offset: read a byte for offset bits 0-7 and use the inverted bit Z for bit 8 of the offset.
//                   set bits 9-15 of the offset to 1.
	cmpb	$0x60, %al      // test bit 5 (knowing that bit 6 is also set)
	adcb	%ah, %ah	// clear bit 8 if Z bit is clear
	jmp	get_match_length_0

getNibble:
	negb	%dh
	jns	gotnibble
	lodsb
	movb	%al, %dl
gotnibble:
	rolb	$4, %dl
	movb	%dl, %al
	andb	$0xF, %al
lzsa2quit:
	ret

rep_match_or_large_offset:
	jpe	rep_match_or_16_bit
//10Z 13-bit offset: read a nibble for offset bits 9-12 and use the inverted bit Z for bit 8 of the offset,
//                   then read a byte for offset bits 0-7. set bits 13-15 of the offset to 1.
//                   substract 512 from the offset to get the final value.
	cmpb	$0xA0, %al	// test bit 5 (knowing that bit 7 is also set)
	call	getByteFromNibble
	subb	$2, %al		// substract 512
	jmp	get_match_length_1
rep_match_or_16_bit:
	testb	$0x20, %al	// test bit Z (offset bit 8)
	jne	repeat_match	// rep-match
//110 16-bit offset: read a byte for offset bits 8-15, then another byte for offset bits 0-7.
	lodsb			// Get 2-byte match offset
get_match_length_1:
	xchgb	%al, %ah
get_match_length_0:
	lodsb			// load match offset bits 0-7
get_match_length:
	xchgw	%ax, %bp	// bp: offset
repeat_match:
//111 repeat offset: reuse the offset value of the previous match command.

	xchg	AX, BX		// %ax: original token
	movw	$MATCH_RUN_LEN*256+MIN_MATCH_SIZE, %cx
	call	lzsa2len
#ifdef RAW_FORMAT
	jz	lzsa2quit	// bail if we hit EOD
#endif
#if !defined(FLAT32) && !defined(FLAT16OUT)
	pushw	%ds
	pushw	%si
	movw	%di, %si
	addw	%bp, %si
	movw	%es, %ax
	jc	dxok
	subb	$0x10, %ah
dxok:
	movw	%ax, %ds
	call	lzsa2movStr	// copy string
	popw	%si
	popw	%ds
#else
	xchg	AX, SI		// save %si	
	lea	(BP,DI), SI
	rep movsb	%es:(SI), %es:(DI)
	xchg	AX, SI		// restore %si	
#endif
	jmp	lzsa2chunk

getByteFromNibble:
	pushfw
	call	getNibble	// get nibble for offset bits 0-3
	popfw
	rclb	$1, %al
	orb	$0xE0, %al	// set offset bits 7-5 to 1
	ret

lzsa2len:			// get length in %ecx
	andb	%ch, %al
	cbw			// clear %ah
	cmpb	%al, %ch
	jne	lzsa2minNumber	// S=0-2, L=0-6
	call	getNibble
	cmp	$0xF, %al
	jne	lzsa2noExtraByte
	lodsb
	addb	$0xF, %cl
lzsa2noExtraByte:
	addb	%ch, %cl
lzsa2minNumber:
	addb	%cl, %al
	jnc	lzsa2gotNumber  // 0-255
#if 0
	je	lzsa2BigNumber
	movb	$-1, %ah
	subb	%al, %ah	// S=-256-767, L=-256-1791
	lodsb	
	.byte	0xB1		// mask lodsb with movb $0xAD, %cl
lzsa2BigNumber:
#endif
	lodsw			// 0-65535
lzsa2gotNumber:
	xchgw	%ax, %cx
	ret

#if !defined(FLAT32) && !defined(FLAT16OUT)
# if defined(PARANOIA)
lzsa2movlp:
	decw	%ch
	rep movsb
	incw	%ch
# endif
normalize:
lzsa2movStr:
	movw	%si, %ax
	andw	$0xF, %si
	shrw	$4, %ax
	movw	%ds, %bx
	addw	%ax, %bx
	movw	%bx, %ds
lzsa2movLit:
	movw	%di, %ax
	andw	$0xF, %di
	shrw	$4, %ax
	movw	%es, %bx
	addw	%ax, %bx
	movw	%bx, %es
# if defined(PARANOIA)
	cmpb	$0xFF, %ch	// catch FFFX case
	je	lzsa2movlp
# endif
	rep movsb
	ret
#endif
