// Lzsa1Decode:
#ifndef FLAT32
//   input   ds:si=inStream, es:di=outStream
//   output  outStream[], ds:si, es:di
	.code16
#define AX	%ax
#define BX	%bx
#define SI	%si
#define DI	%di
#else
//   input   esi=inStream, edi=outStream
//   output  outStream[], ds:esi, es:edi
	.code32
#define AX	%eax
#define BX	%ebx
#define SI	%esi
#define DI	%edi
#endif

MATCH_RUN_LEN		=	15
LITERALS_RUN_LEN	=	7
MIN_MATCH_SIZE		=	3
MIN_LITERALS_SIZE	=	0

#define PACKED_ONLY			// assume no copy block, optional
//#define PARANOIA			// cover rare cases, optional
 
lzsa1main:
#ifdef PARANOIA
	cld
#endif
#ifndef RAW_FORMAT
# if defined(PARANOIA) && !defined(FLAT32) && !defined(FLAT16)
	xorw	%cx, %cx
	call	normalize
# endif
# ifndef NO_LZSA1_HEADER
	lodsw
	cmpw	$0x9E7B, %ax	// magic
	jne	lzsa1main
	lodsb
	cmpb	$0, %al		// lzsa1
	jne	lzsa1main
# endif
lzsa1block:			// uncompress chunk
	lodsw			// block size
	xchgw	%ax, %cx
	lodsb
# ifndef PACKED_ONLY
	orb	%al, %al
	jns	lzsa1compressed
#  if !defined(FLAT32) && !defined(FLAT16OUT)
	movw	%cx, %dx
	andb	$0x7F, %ch
	andw	$0x8000, %dx
copy32k:
	call	lzsa1movStr
	xchg	%dx, %cx
	incw	%cx
	loop	copy32k
#  else
	movsb			// copy block
copylp:
	movsb			// copy block
	loop	copylp		// handle 64K case
#  endif
	jmp	lzsa1block
lzsa1compressed:
	jne	lzsa1chunk	// 64Kb block
# endif
	jcxz	lzsa1quit	// bail if we hit EOD
	movw	%cx, %dx
# if !defined(FLAT32) && !defined(FLAT16)
	xorw	%cx, %cx
	call	normalize
# endif
	addw	%si, %dx
#endif
lzsa1chunk:			// uncompress chunk
	lodsb			// get token O|LLL|MMMM
	movb	%al, %bl	// keep token in bl
	shrb	$4, %al		// shift literals length into place
	movw	$LITERALS_RUN_LEN*256+MIN_LITERALS_SIZE, %cx
	call	lzsa1len	// %ch = LITERALS_RUN_LEN
#if !defined(FLAT32) && !defined(FLAT16OUT)
	call	lzsa1movLit	// copy %cx literals from %ds:%si to %es:%di
#else
	rep	movsb		// copy %cx literals from %ds:%si to %es:%di
#endif
#ifndef RAW_FORMAT
	cmpw	%dx, %si
	jae	lzsa1block	// bail if we hit EOD
#endif
#ifdef FLAT32
	orl	$-1, %eax
#else
	movb	$-1, %ah
#endif
	testb	%bl, %bl	// check match offset size in token (O bit)
	jns	lzsa1ShortOfs
	lodsw
	.byte	0x3C		// mask lodsb with cmpb $0xAC, %al
lzsa1ShortOfs:
	lodsb
#ifdef RAW_FORMAT
	orw	%ax, %ax
	jz	lzsa1quit	// bail if we hit EOD
#endif
	xchg	AX, BX		// %bx: match offset  %ax: original token
	movw	$MATCH_RUN_LEN*256+MIN_MATCH_SIZE, %cx
	call	lzsa1len
#if !defined(FLAT32) && !defined(FLAT16OUT)
	pushw	%ds
	pushw	%si
	movw	%di, %si
	addw	%bx, %si
	movw	%es, %ax
	jc	dxok
	subb	$0x10, %ah
dxok:
	movw	%ax, %ds
	call	lzsa1movStr	// copy string
	popw	%si
	popw	%ds
#else
	xchg	AX, SI		// save %si	
	lea	(BX,DI), SI
	rep movsb	%es:(SI), %es:(DI)
	xchg	AX, SI		// restore %si	
#endif
	jmp	lzsa1chunk

lzsa1len:			// get length in %ecx
	andb	%ch, %al
	cbw			// clear %ah
	cmpb	%al, %ch
	jne	lzsa1minNumber	// S=0-6, L=0-14
	lodsb
	addb	%cl, %ch
	addb	%ch, %al
	jnc	lzsa1gotNumber  // 0-255
	movb	%al, %ah	// S=256-1791, L=256-3839 or S=256-511, L=256-511
	jne	lzsa1midNumber
	lodsw			// 0-65535
	.byte	0x3C		// mask lodsb with cmpb $0xAC, %al
lzsa1midNumber:
	lodsb
lzsa1gotNumber:
	xchgw	%ax, %cx
lzsa1quit:
	ret
lzsa1minNumber:
	addb	%cl, %al
	xchgw	%ax, %cx
	ret

#if !defined(FLAT32) && !defined(FLAT16OUT)
# if defined(PARANOIA)
lzsa1movlp:
	decw	%ch
	rep movsb
	incw	%ch
# endif
normalize:
lzsa1movStr:
	movw	%si, %ax
	andw	$0xF, %si
	shrw	$4, %ax
	movw	%ds, %bp
	addw	%ax, %bp
	movw	%bp, %ds
lzsa1movLit:
	movw	%di, %ax
	andw	$0xF, %di
	shrw	$4, %ax
	movw	%es, %bp
	addw	%ax, %bp
	movw	%bp, %es
# if defined(PARANOIA)
	cmpb	$0xFF, %ch	// catch FFFX case
	je	lzsa1movlp
# endif
	rep movsb
	ret
#endif
