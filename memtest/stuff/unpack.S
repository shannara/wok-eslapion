#define SYSTEM		0x10000
#define SETUP		14
#define SYSSIZE		0x1F4
#define SETUPSIZE	0x1F1

#define LINUX_HEADER		0
#define UPDATE_SYSSIZE		1
#define HARDCODED_SYSSIZE	1
#define HARDCODED_SETUPSIZE	1
#define FLAT16			1	// lzma case
//#define FLAT16OUT		0
#define SAVEREGS		0 
#define ELKS			0

	.text
	.code16
	.org	0

#if ELKS
	.arch	i8086
#define FLAT16			1
#define LINUX_HEADER		0
#define SAVEREGS		0 
#define TOPSEG		0x2000
#else
#define TOPSEG		0x8000
#endif

	.globl	_start
_start:
#if LINUX_HEADER
	jmp	start2
	.ascii	"HdrS"		// 202 magic
	.word	0x200		// 206 version 2.00
	.long	0		// 208 realmode_swtch
	.word	SYSTEM/16	// 20C start_sys_seg
	.word	0		// 20E kernel_version
	.byte	0		// 210 type_of_loader
	.byte	0		// 211 loadflags
	.word	0		// 212 setup_move_size
	.long	SYSTEM		// 214 code32_start
	.long	0		// 218 ramdisk_image
	.long	0		// 21C ramdisk_size
	.long	0		// 220 bootsect_kludge
start2:
#endif
#if SAVEREGS
	pushfw
	pushw	%cs
	pushw	$0
	pushal
	pushw	%ds
	cld
#else
	pushw	%cs		// return adress is %cs:0
# if FLAT16
	xorw	%di, %di
	pushw	%di
# else
	pushw	$0
# endif
#endif
#if ELKS
	movw	$0x100, %ax
	pushw	%ax
#else
# if UPDATE_SYSSIZE
	pushw	%ds			// <A>
# else
	pushw	%cs			// <A>
# endif
#endif
#if FLAT16
# 1- move 9020..9020+stp -> TOPSEG
# if ELKS
	movb	$TOPSEG/256, %ah
	movw	%ax, %es
# else
	pushw	$TOPSEG
	popw	%es			// %es:%di = TOPSEG:0
# endif
	movw	$0x200, %si		// %ds:%si = 9000:0200
# if SAVEREGS == 0
	pushw	%es
	call	jumpinto		// move setup & jmp %es:cont
# else
#  if HARDCODED_SETUPSIZE
setup_word:
	movw	$SETUP*256, %cx
#  else
	xorw	%cx, %cx
	movb	SETUPSIZE, %ch
	movw	%cx, %dx
#  endif
	pushw	%cx			// <B>
	pushw	%es
	pushw	%di
	rep
	  movsw
	lret
# endif
cont:
# 2- move 1000..1000+sys -> TOPSEG+stp
# if ELKS
	movw	$0x1000, %ax
	movw	%ax, %ds
# else
	pushw	$0x1000
	popw	%ds
# endif
	xorw	%si, %si		// %ds:%si = 1000:0
	subw	%di, %cx		// %cx = 64K - setupsz
	rep
	  movsb
# 3- unlz(TOPSEG+stp:end, 1000-stp:0)
	pushw	%es		// <C>
# if HARDCODED_SETUPSIZE
setup_seg:
#  if ELKS
#   if UPDATE_SYSSIZE
	movw	$0x1000-(SETUP*32)-32, %ax
#   else
	movw	$0x1000-(SETUP*32), %ax
#   endif
	movw	%ax, %es
#  else
#   if UPDATE_SYSSIZE
	pushw	$0x1000-(SETUP*32)-32
#   else
	pushw	$0x1000-(SETUP*32)
#   endif
	popw	%es
#  endif
# else
#  if UPDATE_SYSSIZE
	incb	%dh
#  endif
#   if ELKS
	shrw	$1, %dx
	shrw	$1, %dx
	shrw	$1, %dx
#   else
	shrw	$3, %dx
#   endif
	movw	%ds, %ax
	subw	%dx, %ax
	movw	%ax, %es
#  endif
# else		// FLAT16
# 1- move 1000..1000+sys -> 9000-sys
# if HARDCODED_SYSSIZE
packed_syssize:
	movw	$0x1000+0, %ax
# else
	movw	SYSSIZE, %ax
	addw	$0x1000, %ax
# endif
	movw	%ds, %dx
mvsys:
	decw	%ax
	decw	%dx
	movw	%ax, %ds
	movw	%dx, %es
	xorw	%si, %si
	xorw	%di, %di
	movw	$8, %cx
	rep
	  movsw
	cmpw	$0x1000, %ax
	jne	mvsys
# 2- move 9020..9020+stp -> 9000-sys-stp
	
# if HARDCODED_SETUPSIZE
setup_byte:
	movb	$SETUP, %ch
setup_para:
	subw	$SETUP*32, %dx
# else
	movb	%ss:SETUPSIZE, %ch
	movw	%cx, %ax
#  if ELKS
	shrw	$1, %ax
	shrw	$1, %ax
	shrw	$1, %ax
#  else
	shrw	$3, %ax
#  endif
	subw	%ax, %dx
# endif
# if SAVEREGS != 0
	pushw	%cx			// <B>
# endif
	movw	%dx, %es
	xorw	%si, %si		// %cs:%si = 9020:0
	xorw	%di, %di		// %es:%di = 9000-sys-stp:0
	rep
	  movsw	%cs:(%si),%es:(%di)
	pushw	%es			// <C>
# 3- reloc itself in 0x7C00
	pushw	$0x07C0
	popw	%es
	movw	$cont, %si		// %cs:%si = 9020:cont
	movw	%si, %di		// %es:%di = 7C0:cont
	movw	$end-_start, %cx
	pushw	%es
	pushw	%di
	rep
	  movsb	%cs:(%si),%es:(%di)
	lret
cont:
# 4- unlz(9000-sys-stp:end, 1000-stp:0)
# if HARDCODED_SETUPSIZE
setup_seg:
#  if UPDATE_SYSSIZE
	pushw	$0x1000-(SETUP*32)-32
#  else
	pushw	$0x1000-(SETUP*32)
#  endif
	popw	%es
# else
	negw	%ax
#  if UPDATE_SYSSIZE
	addw	$0x1000-32, %ax
#  else
	addw	$0x1000, %ax
#  endif
	movw	%ax, %es
# endif
#endif		// FLAT16
	popw	%ds			// <C>
	movw	$end-_start, %si	// %ds:%si = TOPSSEG:compressed / 9000-sys-stp:compressed
#if UPDATE_SYSSIZE
	movw	$SYSSIZE, %di		// %es:%di = 1000-setup-bootsector:SYSSIZE
#else
	xorw	%di, %di
#endif
	pushw	%di
	pushw	%es
	call	unpack
	popw	%ds
	popw	%si			// %ds:%si = 1000-setup-bootsector:SYSSIZE
	movw	%si, %di
#   if SAVEREGS != 0
	popw	%cx			// <B>
#if UPDATE_SYSSIZE
// not need with memtest	movb	$(512-SYSSIZE)/2, %cl
#endif
	popw	%es			// <A>
# 5- move 1000-stp..1000 -> 9020
#   else
	popw	%es			// <A>  %es:%di = 9000:SYSSIZE (the last 12 bytes are missing)
jumpinto:
# if HARDCODED_SETUPSIZE
setup_word:
	movw	$SETUP*256, %cx
# else
	xorw	%cx, %cx
	movb	%ss:SETUPSIZE, %ch
	movw	%cx, %dx
# endif
#  endif
	rep
	  movsw
#if SAVEREGS
	popw	%ds
	popal
	iret
#else
	lret
#endif

unpack:
#define NO_LZMA_HEADER
#define NO_LZSA2_HEADER
#define NO_LZSA1_HEADER
#define NO_LZ4_HEADER
#if ELKS
#define ONLY8086	1
#endif
#include "uncompress.S"

end:
