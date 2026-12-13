Red/System [
	Title:   "Red runtime Darwin API imported functions definitions"
	Author:  "Nenad Rakocevic"
	File: 	 %darwin.reds
	Tabs:	 4
	Rights:  "Copyright (C) 2011-2018 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/red-system/runtime/BSL-License.txt
	}
]


#define MMAP_PROT_NONE		00h
#define MMAP_PROT_RW		03h				;-- PROT_READ | PROT_WRITE
#define MMAP_PROT_RWX		07h				;-- PROT_READ | PROT_WRITE | PROT_EXEC

#define MMAP_MAP_PRIVATE    02h
#define MMAP_MAP_FIXED      10h
#define MMAP_MAP_ANONYMOUS  1000h

#define SC_PAGE_SIZE		29

#define SYSCALL_MMAP		197
#define SYSCALL_MUNMAP		73

#define RTLD_DEFAULT		-2				;-- dlsym handle: every loaded image

#define gestaltSystemVersion		1937339254			;-- "sysv"
#define gestaltSystemVersionMajor	1937339185			;-- "sys1"
#define gestaltSystemVersionMinor	1937339186			;-- "sys2"
#define gestaltSystemVersionBugFix	1937339187			;-- "sys3"

platform: context [ 

	#include %POSIX.reds

	#import  [
		LIBC-file cdecl [
			sysconf: "sysconf" [
				property	[integer!]
				return:		[integer!]
			]
			_NSGetEnviron: "_NSGetEnviron" [
				return: 	[int-ptr!]
			]
		]
	]
	
	environ: 0
	page-size: 0

	#syscall [
		mmap: SYSCALL_MMAP [
			address		[byte-ptr!]
			size		[integer!]
			protection	[integer!]
			flags		[integer!]
			fd			[integer!]
			offset		[integer!]
			return:		[byte-ptr!]
		]
		munmap: SYSCALL_MUNMAP [
			address		[byte-ptr!]
			size		[integer!]
			return:		[integer!]
		]
	]
	;-------------------------------------------
	;-- Allocate paged virtual memory region from OS
	;-------------------------------------------
	allocate-virtual: func [
		size 	[integer!]						;-- allocated size in bytes (page size multiple)
		exec? 	[logic!]						;-- TRUE => executable region
		return: [int-ptr!]						;-- allocated memory region pointer
		/local
			ptr  [byte-ptr!]
			prot [integer!]
	][
		assert zero? (size and (page-size - 1))	;-- size is a multiple of page size
		prot: either exec? [MMAP_PROT_RWX][MMAP_PROT_RW]

		ptr: mmap 
			null 
			size
			prot	
			MMAP_MAP_PRIVATE or MMAP_MAP_ANONYMOUS
			-1									;-- portable value
			0

		if 12 = as-integer ptr [throw OS_ERROR_VMEM_OUT_OF_MEMORY]
		as int-ptr! ptr
	]

	;-------------------------------------------
	;-- Free paged virtual memory region from OS
	;-------------------------------------------	
	free-virtual: func [
		ptr [int-ptr!]							;-- address of memory region to release
	][
		if -1 = munmap as byte-ptr! ptr ptr/value [
			throw OS_ERROR_VMEM_RELEASE_FAILED
		]
	]

	;-------------------------------------------
	;-- Reserve paged virtual memory region from OS, its first page committed
	;-------------------------------------------
	reserve-virtual: func [
		size 	[integer!]						;-- reserved size in bytes (page size multiple)
		return: [int-ptr!]						;-- reserved memory region pointer
		/local ptr [byte-ptr!]
	][
		ptr: mmap null size MMAP_PROT_NONE MMAP_MAP_PRIVATE or MMAP_MAP_ANONYMOUS -1 0
		if 12 = as-integer ptr [throw OS_ERROR_VMEM_OUT_OF_MEMORY]
		if 0 <> mprotect ptr page-size MMAP_PROT_RW [	;-- mprotect: from the Red/System runtime
			munmap ptr size
			throw OS_ERROR_VMEM_OUT_OF_MEMORY
		]
		as int-ptr! ptr
	]

	;-------------------------------------------
	;-- Commit the pages of a reserved region covering some bytes
	;-------------------------------------------
	commit-virtual: func [
		ptr		[byte-ptr!]						;-- first byte to commit
		size	[integer!]						;-- bytes to commit
		/local p [byte-ptr!]
	][
		p: as byte-ptr! (as-integer ptr) and (0 - page-size)	;-- start of its page
		if 0 <> mprotect p size + as-integer ptr - p MMAP_PROT_RW [throw OS_ERROR_VMEM_OUT_OF_MEMORY]
	]

	;-------------------------------------------
	;-- Decommit some pages of a reserved region, left reserved
	;-------------------------------------------
	decommit-virtual: func [
		ptr		[byte-ptr!]						;-- first page to decommit
		size	[integer!]						;-- bytes to decommit (page size multiple)
	][
		;-- new inaccessible pages replace them: their memory is freed at once
		if ptr <> mmap ptr size MMAP_PROT_NONE MMAP_MAP_FIXED or MMAP_MAP_PRIVATE or MMAP_MAP_ANONYMOUS -1 0 [
			throw OS_ERROR_VMEM_RELEASE_FAILED
		]
	]
	
	init: func [/local ptr [int-ptr!]][
		ptr: _NSGetEnviron
		environ: ptr/value
		page-size: sysconf SC_PAGE_SIZE
		setlocale __LC_ALL ""					;@@ check if "utf8" is present in returned string?
	]
]