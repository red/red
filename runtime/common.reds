Red/System [
	Title:   "Common datatypes utility functions"
	Author:  "Nenad Rakocevic"
	File: 	 %common.reds
	Tabs:	 4
	Rights:  "Copyright (C) 2011-2018 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

object!-type: declare red-datatype!
object!-type/header: TYPE_DATATYPE
object!-type/value: TYPE_OBJECT

names!: alias struct! [
	buffer	[c-string!]								;-- datatype name string
	size	[integer!]								;-- buffer size - 1 (not counting terminal `!`)
	word	[red-word!]								;-- datatype name as word! value
]

name-table:	  as names! 0	 						;-- datatype names table
action-table: as int-ptr! 0							;-- actions jump table

#if all [libRedRT? = yes type = 'dll][
	get-libRedRT-bitarray: func [return: [int-ptr!]][
		as int-ptr! system/image/base + system/image/bitarray
	]
]

get-build-date: func [return: [c-string!]][			;-- used by red.r
	#build-date
]

set-type: func [										;@@ convert to macro?
	cell [cell!]
	type [integer!]
][
	cell/header: cell/header and type-mask or type
]

clear-newline: func [
	cell [red-value!]
][
	cell/header: cell/header and flag-nl-mask
]

alloc-at-tail: func [
	blk		[red-block!]
	return: [cell!]
][
	assert any [blk <> root ***-root-size > block/rs-length? root]
	alloc-tail as series! blk/node/value
]

alloc-tail: func [
	s		 [series!]
	return:  [cell!]
	/local 
		cell [red-value!]
][
	if (as byte-ptr! s/tail) = ((as byte-ptr! s + 1) + s/size) [
		s: expand-series s 0							;-- expand-series refreshes node pointer if needed
	]
	
	cell: s/tail
	;-- ensure that cell is within series upper boundary
	assert (as byte-ptr! cell) < ((as byte-ptr! s + 1) + s/size)
	cell/header: TYPE_UNSET
	
	s/tail: cell + 1									;-- move tail to next cell
	cell
]

alloc-tail-unit: func [
	s		 [series!]
	unit 	 [integer!]
	return:  [byte-ptr!]
	/local 
		p	 [byte-ptr!]
		size [integer!]
][
	if ((as byte-ptr! s/tail) + unit) > ((as byte-ptr! s + 1) + s/size) [
		size: either unit > s/size [unit << 1][0]
		s: expand-series s size
	]
	
	p: as byte-ptr! s/tail
	;-- ensure that cell is within series upper boundary
	assert p < ((as byte-ptr! s + 1) + s/size)
	
	s/tail: as cell! p + unit							;-- move tail to next unit slot
	p
]

copy-cell: func [
	src		[cell!]
	dst		[cell!]
	return: [red-value!]
	/local
		d s [int-ptr!]
][
	if src = dst [return dst]
	d: as int-ptr! dst
	s: as int-ptr! src
	d/1: s/1											;@@ should use SIMD 128-bit copying when possible
	d/2: s/2
	d/3: s/3
	d/4: s/4
	dst
]

copy-part: func [		;-- copy part of the series!
	node	[node!]
	offset	[integer!]
	len		[integer!]
	return: [node!]
	/local
		s		[series!]
		unit	[integer!]
		new		[node!]
		buf		[series!]
][
	s: as series! node/value
	unit: GET_UNIT(s)
	len:  len << (log-b unit)

	new: alloc-bytes len
	buf: as series! new/value
	buf/flags: s/flags and not flag-series-owned
	offset: offset << (log-b unit)
	copy-memory
		as byte-ptr! buf/offset
		(as byte-ptr! s/offset) + offset
		len
	buf/tail: as cell! (as byte-ptr! buf/offset) + len
	new
]

get-root: func [
	idx		[integer!]
	return: [red-block!]
][
	as red-block! redbin/root-base + idx
]

get-root-node: func [
	idx		[integer!]
	return: [node!]
	/local
		obj [red-object!]
][
	obj: as red-object! get-root idx
	assert TYPE_OF(obj) = TYPE_OBJECT
	obj/ctx
]

get-root-node2: func [									;-- alias used by libRedRT
	idx		[integer!]
	return: [node!]
][
	get-root-node idx
]

report: func [
	type  [red-value!]
	id    [red-value!]
	arg1  [red-value!]
	arg2  [red-value!]
	arg3  [red-value!]
][	
	stack/mark-native words/_body
	stack/set-last as red-value! error/create type id arg1 arg2 arg3
	natives/print* no
	stack/set-last unset-value
	stack/unwind
]

fire: func [
	[variadic]
	count	[integer!]
	list	[int-ptr!]
	/local
		arg1 [red-value!]
		arg2 [red-value!]
		arg3 [red-value!]
		err	 [red-object!]
		saved [integer!]
][
	assert count <= 5
	arg1: null
	arg2: null
	arg3: null
	
	count: count - 2
	unless zero? count [
		arg1: as red-value! list/3
		count: count - 1
		unless zero? count [
			arg2: as red-value! list/4
			count: count - 1
			unless zero? count [arg3: as red-value! list/5]
		]
	]
	err: error/create as red-value! list/1 as red-value! list/2 arg1 arg2 arg3
	with [interpreter][
		if tracing? [
			saved: system/thrown
			system/thrown: 0
			fire-event EVT_ERROR null null null as red-value! err
			system/thrown: saved
		]
	]
	stack/throw-error err
]

throw-make: func [
	proto [red-value!]
	spec  [red-block!]
][
	fire [TO_ERROR(script bad-make-arg) proto spec]
]

type-check-opt: func [									;-- used by #typecheck
	ref		 [integer!]
	expected [red-typeset!]
	index	 [integer!]
][
	if ref > -1 [type-check expected index stack/arguments + ref]
]

type-check-alt: func [									;-- for compiled user code
	ref		 [red-value!]
	expected [red-typeset!]
	index	 [integer!]
	arg		 [red-value!]
	return:  [red-value!]
	/local
		bool [red-logic!]
][
	bool: as red-logic! ref
	either bool/value [type-check expected index arg][arg]
]

type-check: func [
	expected [red-typeset!]
	index	 [integer!]
	arg		 [red-value!]
	return:  [red-value!]
	/local
		type [integer!]
		bits [byte-ptr!]
		pos	 [byte-ptr!]								;-- required by BS_TEST_BIT
		set? [logic!]									;-- required by BS_TEST_BIT
][
	type: TYPE_OF(arg)
	bits: (as byte-ptr! expected) + 4
	BS_TEST_BIT(bits type set?)
	unless set? [ERR_EXPECT_ARGUMENT(type index)]
	arg													;-- pass-thru argument
]

unset-check*: func [									;-- default! argument checking (only unset! rejected)
	index	[integer!]
	arg		[red-value!]
	return: [red-value!]
][
	if TYPE_OF(arg) = TYPE_UNSET [ERR_EXPECT_ARGUMENT(TYPE_UNSET index)]
	arg													;-- pass-thru argument
]

set-top*: func [										;-- fused set-word: value taken from stack top
	word	[red-word!]
	return: [red-value!]
	/local
		value [red-value!]
][
	value: stack/get-top
	if TYPE_OF(value) = TYPE_UNSET [
		fire [TO_ERROR(script need-value) word]
	]
	_context/set word value
]

set-top-in*: func [										;-- fused set-word for function locals
	node	[node!]
	index	[integer!]
	return: [red-value!]
	/local
		ctx	   [red-context!]
		value  [red-value!]
		values [series!]
		slot   [red-value!]
][
	value: stack/get-top
	ctx: TO_CTX(node)
	if TYPE_OF(value) = TYPE_UNSET [
		fire [TO_ERROR(script need-value) _hashtable/get-ctx-word ctx index]
	]
	slot: either ON_STACK?(ctx) [
		(as red-value! ctx/values) + index
	][
		values: as series! ctx/values/value
		values/offset + index
	]
	copy-cell value slot
]

get-ptr*: func [										;-- get word's value slot pointer (no stack push)
	word	 [red-word!]
	return:  [red-value!]
	/local
		value [red-value!]
][
	value: _context/get word
	if TYPE_OF(value) = TYPE_UNSET [
		fire [TO_ERROR(script no-value) word]
	]
	value
]

set-top-flush*: func [									;-- fused set-word at statement end: set then drop the value
	word	[red-word!]
	/local
		value [red-value!]
][
	value: stack/get-top
	if TYPE_OF(value) = TYPE_UNSET [
		fire [TO_ERROR(script need-value) word]
	]
	_context/set word value
	stack/top: stack/arguments					;-- statement end: restore a clean stack state
]

set-top-in-flush*: func [								;-- fused local set-word at statement end
	node	[node!]
	index	[integer!]
	/local
		ctx	   [red-context!]
		value  [red-value!]
		values [series!]
		slot   [red-value!]
][
	value: stack/get-top
	ctx: TO_CTX(node)
	if TYPE_OF(value) = TYPE_UNSET [
		fire [TO_ERROR(script need-value) _hashtable/get-ctx-word ctx index]
	]
	slot: either ON_STACK?(ctx) [
		(as red-value! ctx/values) + index
	][
		values: as series! ctx/values/value
		values/offset + index
	]
	copy-cell value slot
	stack/top: stack/arguments					;-- statement end: restore a clean stack state
]

set-in-ctx-flush*: func [								;-- fused object field set-word at statement end
	node	[node!]
	index	[integer!]
	/local
		ctx	   [red-context!]
		value  [red-value!]
		w	   [red-word!]
		values [series!]
][
	value: stack/get-top
	ctx: TO_CTX(node)
	if GET_CTX_TYPE(ctx) = CONTEXT_OBJECT [
		w: _hashtable/get-ctx-word ctx index
		w/header: w/header or flag-word-dirty
	]
	values: as series! ctx/values/value
	copy-cell value values/offset + index
	stack/top: stack/arguments					;-- statement end: restore a clean stack state
]

get-local-ptr*: func [									;-- get local value slot pointer (no stack push)
	node	[node!]
	index	[integer!]
	return: [red-value!]
	/local
		ctx	[red-context!]
		s	[series!]
][
	ctx: TO_CTX(node)
	if null? ctx/values [
		s: _hashtable/get-ctx-words ctx
		fire [TO_ERROR(script not-defined) s/offset + index]
	]
	either ON_STACK?(ctx) [
		(as red-value! ctx/values) + index
	][
		s: as series! ctx/values/value
		s/offset + index
	]
]

set-opt-refinement*: func [
	value [red-value!]
	idx	  [integer!]
	nb	  [integer!]
	/local
		ref [red-logic!]
		arg [red-value!]
		t?	[logic!]
][
	t?: logic/rs-true? value off null
	ref: as red-logic! stack/arguments + idx
	either t? [
		ref/value: true
	][
		arg: as red-value! ref + 1
		loop nb [arg/header: TYPE_NONE arg: arg + 1]
	]
]

call-with-array*: func [
	[variadic]
	count	[integer!]
	list	[int-ptr!]
	return: [integer!]
	/local
		arg			[red-value!]
		ref-array p	[int-ptr!]
		size ref-pos arg-pos nb id	[integer!]
		native? t?	[logic!]
		call		[function! [return: [integer!]]]	;-- compiler expects an integer returned when invoked on do*, parse*
][
	id: list/1
	native?: as-logic list/2
	size: list/3
	list: list + 3
	count: count - 3
	
	p: either native? [natives/table][actions/table]
	call: as function! [return: [integer!]] p/id

	loop size [push -1]
	ref-array: system/stack/top
	
	until [
		t?: logic/rs-true? as red-value! list/1 off null
		ref-pos: list/2
		arg-pos: list/3
		nb: list/4
		either t? [
			ref-array/ref-pos: arg-pos
		][	
			arg: stack/arguments + arg-pos
			loop nb [arg/header: TYPE_NONE arg: arg + 1]
		]
		list: list + 4
		count: count - 4
		zero? count
	]
	system/stack/top: ref-array
	if native? [push yes]
	call
]

eval-path*: func [
	[variadic]
	count [integer!]
	list  [int-ptr!]
	/local
		arg value gparent prev item parent p-item [red-value!]
		path [red-path!]
		obj	 [red-object!]
		ser	 [red-series!]
		w	 [red-word!]
		idx	total [integer!]
		set? tail? evt? [logic!]
][
	set?: as-logic list/value
	list: list + 1
	count: count - 1
	
	path: as red-path! list/value
	list: list + 1
	count: count - 1

	arg: either set? [stack/arguments][null]
	gparent: null
	value: null
	tail?: no
	
	total: count
	item: as red-value! list/value
	p-item: item
	list: list + 1
	count: count - 1
	
	either TYPE_OF(item) <> TYPE_WORD [parent: item][	;-- compiler generates non-word head value for function's words
		w: as red-word! item
		parent: _context/get w
		if w/ctx <> global-ctx [
			obj: as red-object! GET_CTX(w) + 1
			if TYPE_OF(obj) <> TYPE_OBJECT [gparent: as red-value! obj]
		]
	]
	prev: null
	idx:  0
	
	while [count > 0][
		item: as red-value! list/value
		tail?: count = 1
		if tail? [value: arg]
	
		evt?: no
		prev: parent
		
		if all [set? total > 2 count = 1][				;-- check only if set-path of length > 2
			ser: as red-series! gparent
			evt?: either ser = null [no][
				obj: as red-object! ser
				switch TYPE_OF(ser) [
					TYPE_OBJECT [
						if all [obj/on-set <> null TYPE_OF(p-item) <> TYPE_WORD][	;-- not a word step: the field set
							p-item: object/slot-word obj parent
						]
						all [obj/on-set <> null p-item <> null]
					]
					TYPE_ANY_BLOCK	 [gparent <> null]
					default			 [no]
				]
			]
		]
		parent: actions/eval-path parent item value path gparent p-item idx no no tail? evt?
		gparent: prev
		p-item: item
		
		idx: idx + 1
		list: list + 1
		count: count - 1
	]
	stack/set-last parent
]

select-key*: func [										;-- called by compiler for SWITCH
	sub?	[logic!]
	fetch?	[logic!]
	return: [red-value!]
	/local
		blk	  [red-block!]
		key	  [red-value!]
		value [red-value!]
		tail  [red-value!]
		s	  [series!]
		step  [integer!]
][
	key: as red-value! stack/arguments
	blk: as red-block! key + 1
	assert TYPE_OF(blk) = TYPE_BLOCK
	
	unless TYPE_OF(key) = TYPE_BLOCK [
		s: GET_BUFFER(blk)
		value: s/offset + blk/head
		tail:  s/tail
		step:  either sub? [1][2]

		while [value < tail][
			if TYPE_OF(key) = TYPE_OF(value) [
				if actions/compare key value COMP_EQUAL [
					either fetch? [
						value: value + 1
						while [value < tail][
							if TYPE_OF(value) = TYPE_BLOCK [break]
							value: value + 1
						]
					][
						value: either value + 1 < tail [value + 1][value]
					]
					either sub? [stack/push value][stack/set-last value]
					return value
				]
			]
			value: value + step
		]
	]
	either sub? [as red-value! none/push][
		value: stack/arguments
		value/header: TYPE_NONE
		value
	]
]

load-single-value: func [
	str		[red-string!]
	slot	[red-value!]
	return: [red-value!]
	/local
		blk	  [red-block!]
		value [red-value!]
		len	  [integer!]
][
	len: 0
	lexer/scan-alt slot str -1 yes yes yes yes :len null null
	if len < string/rs-length? str [return as red-value! none-value] ;-- extra characters case
	
	blk: as red-block! slot
	assert TYPE_OF(blk) = TYPE_BLOCK

	either zero? block/rs-length? blk [
		value: as red-value! blk
		value/header: TYPE_UNSET
	][
		value: block/rs-head blk
	]
	value
]

load-value: func [str [red-string!] return: [red-value!]][
	load-single-value str stack/arguments
]

form-value: func [
	arg		[red-value!]
	part	[integer!]								;-- pass 0 for full string
	return: [red-string!]
	/local
		buffer [red-string!]
][
	buffer: string/rs-make-at stack/push* 16
	actions/form stack/arguments buffer arg part

	if part > 0 [string/truncate GET_BUFFER(buffer) part]
	buffer
]

get-int-from: func [
	spec	[red-value!]
	return: [integer!]
	/local
		fl  [red-float!]
		int [red-integer!]
][
	either TYPE_OF(spec) = TYPE_FLOAT [
		fl: as red-float! spec
		if any [
			fl/value >  2147483647.0
			fl/value < -2147483648.0
			fl/value <> fl/value						;-- NaN check (;
		][
			fire [TO_ERROR(script out-of-range) fl]
		]
		as-integer fl/value
	][
		int: as red-integer! spec
		int/value
	]
]

do-indent: func [
	buffer	[red-string!]
	tabs	[integer!]
	part	[integer!]
	return:	[integer!]
][
	loop tabs [string/concatenate-literal buffer "    "]
	part - (tabs * 4)
]

dup-memory: func [
	base	[byte-ptr!]									;-- start of memory region
	len		[integer!]									;-- length in bytes to replicate
	count	[integer!]									;-- number of replications (including the base one)
	return: [byte-ptr!]
	/local
		total  [integer!]
		filled [integer!]
][
	total:  len * count
	filled: len
	if filled > 0 [
		while [total - filled >= filled][				;-- geometric progression: double the copied region
			copy-memory base + filled base filled
			filled: filled << 1
		]
		if total > filled [copy-memory base + filled base total - filled]
	]
	base + total
]

cycles: context [
	size: 1000											;-- max depth allowed (arbitrary)
	bottom: as node! allocate size * size? node!		;-- cycles detection stack
	top: bottom
	end: bottom + size

	push: func [node [node!]][
		top/value: as-integer node
		top: top + 1
		if top = end [reset fire [TO_ERROR(internal too-deep)]]
	]

	pop: does [if top > bottom [top: top - 1]]

	pop-n: func [n [integer!]][
		assert top - n >= bottom
		top: top - n
	]
	
	reset: does [top: bottom]
	
	refresh: does [collector/refresh-array bottom top]	;-- called during GC pass
	
	find?: func [node [node!] return: [logic!] /local p [node!]][
		if top = bottom [return no]
		p: bottom
		until [
			if node = as node! p/value [return yes]
			p: p + 1
			p = top
		]
		no
	]
	
	detect?: func [
		value	[red-value!]
		buffer	[red-string!]
		part	[int-ptr!]
		mold?	[logic!]
		return: [logic!]
		/local
			obj	 [red-object!]
			blk	 [red-block!]
			s	 [c-string!]
			node [node!]
			size [integer!]
	][
		node: either TYPE_OF(value) = TYPE_OBJECT [
			obj: as red-object! value
			obj/ctx
		][
			blk: as red-block! value
			blk/node
		]
		either find? node [
			either mold? [
				switch TYPE_OF(value) [
					TYPE_BLOCK	  
					TYPE_HASH	  [s: "[...]"			   size: 5 ]
					TYPE_PAREN	  [s: "(...)"			   size: 5 ]
					TYPE_MAP	  [s: "#[...]"			   size: 6 ]
					TYPE_OBJECT	  [s: "make object! [...]" size: 18]
					TYPE_PATH
					TYPE_GET_PATH 
					TYPE_LIT_PATH
					TYPE_SET_PATH [s: "..."				   size: 3 ]
					default		  [assert false]
				]
			][
				s: "..."
				size: 3
			]
			string/concatenate-literal buffer s
			part/value: part/value - size
			yes
		][
			no
		]
	]
]

words: context [
	spec:			-1
	body:			-1
	words:			-1
	class:			-1
	logic!:			-1
	integer!:		-1
	char!:			-1
	float!:			-1
	percent!:		-1
	any-type!:		-1
	repeat:			-1
	foreach:		-1
	map-each:		-1
	remove-each:	-1
	exit*:			-1
	return*:		-1
	self:			-1
	values:			-1
	owner:			-1
	owned:			-1
	events?:		-1
	
	windows:		-1
	syllable:		-1
	macOS:			-1
	linux:			-1
	netbsd:			-1
 
	any*:			-1
	break*:			-1
	copy:			-1
	end:			-1
	fail:			-1
	into:			-1
	opt:			-1
	not*:			-1
	quote:			-1
	case*:			-1
	reject:			-1
	set:			-1
	skip:			-1
	some:			-1
	thru:			-1
	to:				-1
	none:			-1
	pipe:			-1
	dash:			-1
	if*:			-1
	remove:			-1
	while*:			-1
	insert:			-1
	only:			-1
	collect:		-1
	keep:			-1
	pick:			-1
	ahead:			-1
	after:			-1
	x:				-1
	y:				-1
	z:				-1
	
	_true:			-1
	_false:			-1
	_yes:			-1
	_no:			-1
	_on:			-1
	_off:			-1
	
	type:			-1
	face:			-1
	window:			-1
	offset:			-1
	key:			-1
	flag:			-1
	code:			-1
	picked:			-1
	flags:			-1
	away?:			-1
	ctrl?:			-1
	shift?:			-1
	down?:			-1
	mid-down?:		-1
	alt-down?:		-1
	aux-down?:		-1
	orientation:	-1

	get:			-1
	put:			-1
	post:			-1
	head:			-1

	size:			-1
	rgb:			-1
	alpha:			-1
	argb:			-1
	
	date:			-1
	year:			-1
	month:			-1
	day:			-1
	zone:			-1
	week:			-1
	isoweek:		-1
	weekday:		-1
	yearday:		-1
	julian:			-1
	time:			-1
	hour:			-1
	minute:			-1
	second:			-1
	timezone:		-1
	
	code:			-1
	amount:			-1
	
	user:			-1
	host:			-1
	
	system:			-1
	system-global:	-1
	stack:			-1
	
	trace:			-1
	no-trace:		-1
	
	changed:		-1

	_body:			as red-word! 0
	_windows:		as red-word! 0
	_syllable:		as red-word! 0
	_macOS:			as red-word! 0
	_linux:			as red-word! 0
	_netbsd:		as red-word! 0
 
	_push:			as red-word! 0
	_pop:			as red-word! 0
	_fetch:			as red-word! 0
	_match:			as red-word! 0
	_iterate:		as red-word! 0
	_paren:			as red-word! 0
	_anon:			as red-word! 0
	_end:			as red-word! 0
	_not-found:		as red-word! 0
	_add:			as red-word! 0
	_subtract:		as red-word! 0
	_divide:		as red-word! 0
	
	_to:			as red-word! 0
	_thru:			as red-word! 0
	_not:			as red-word! 0
	_remove:		as red-word! 0
	_while:			as red-word! 0
	_collect:		as red-word! 0
	_keep:			as red-word! 0
	_ahead:			as red-word! 0
	_pipe:			as red-word! 0
	_any:			as red-word! 0
	_some:			as red-word! 0
	_copy:			as red-word! 0
	_opt:			as red-word! 0
	_into:			as red-word! 0
	_insert: 		as red-word! 0
	_if: 			as red-word! 0
	_quote: 		as red-word! 0
	_collect: 		as red-word! 0
	_set: 			as red-word! 0
	_case:			as red-word! 0
	
	;-- navigating actions
	_at:			as red-word! 0
	_back:			as red-word! 0
	_find:			as red-word! 0
	_head:			as red-word! 0
	_head?:			as red-word! 0
	_index?:		as red-word! 0
	_length?:		as red-word! 0
	_next:			as red-word! 0
	_pick:			as red-word! 0
	_select:		as red-word! 0
	_skip:			as red-word! 0
	_tail:			as red-word! 0
	_tail?:			as red-word! 0
	
	;-- modifying actions
	_change:		as red-word! 0
	_changed:		as red-word! 0
	_clear:			as red-word! 0
	_cleared:		as red-word! 0
	_set-path:		as red-word! 0
	_append:		as red-word! 0
	_appended:		as red-word! 0
	_poke:			as red-word! 0
	_poked:			as red-word! 0
	_put:			as red-word! 0
	_put-ed:		as red-word! 0
	;_remove:		as red-word! 0
	_removed:		as red-word! 0
	_random:		as red-word! 0
	_randomized:	as red-word! 0
	_reverse:		as red-word! 0
	_reversed:		as red-word! 0
	_sort:			as red-word! 0
	_sorted:		as red-word! 0
	_swap:			as red-word! 0
	_swaped:		as red-word! 0
	_take:			as red-word! 0
	_taken:			as red-word! 0
	_move:			as red-word! 0
	_moved:			as red-word! 0
	_trim:			as red-word! 0
	_trimmed:		as red-word! 0
	_inserted: 		as red-word! 0

	;-- modifying natives
	_uppercase:		as red-word! 0
	_lowercase:		as red-word! 0
	_checksum:		as red-word! 0
	
	_on-parse-event: as red-word! 0
	_on-change*:	 as red-word! 0
	_on-deep-change*: as red-word! 0
	
	_type:			as red-word! 0
	_id:			as red-word! 0
	_try:			as red-word! 0
	_catch:			as red-word! 0
	_name:			as red-word! 0
	
	_multiply:		as red-word! 0
	_browse:		as red-word! 0
	
	;-- I/O actions
	_open:			as red-word! 0
	_create:		as red-word! 0
	_close:			as red-word! 0
	_delete:		as red-word! 0
	_modify:		as red-word! 0
	_query:			as red-word! 0
	_read:			as red-word! 0
	_rename:		as red-word! 0
	_update:		as red-word! 0
	_write:			as red-word! 0
	
	;-- lexer events
	_prescan:		as red-word! 0
	_scan:			as red-word! 0
	_load:			as red-word! 0
	_error:			as red-word! 0
	_comment:		as red-word! 0

	;-- interpreter events
	_init:			as red-word! 0
	_exec:			as red-word! 0
	_call:			as red-word! 0
	_return:		as red-word! 0
	_enter:			as red-word! 0
	_exit:			as red-word! 0
	_prolog:		as red-word! 0
	_epilog:		as red-word! 0
	_throw:			as red-word! 0
	_expr:			as red-word! 0
	
	_interp-cb:		as red-word! 0
	_lexer-cb:		as red-word! 0
	_parse-cb:		as red-word! 0
	_compare-cb:	as red-word! 0
	
	_local: 		as red-word! 0
	_applied: 		as red-word! 0
	_settings:		as red-word! 0
	
	errors: context [
		_throw:		as red-word! 0
		note:		as red-word! 0
		syntax:		as red-word! 0
		script:		as red-word! 0
		math:		as red-word! 0
		access:		as red-word! 0
		user:		as red-word! 0
		internal:	as red-word! 0
		invalid-error: as red-word! 0
	]

	build: does [
		spec:			symbol/make "spec"
		body:			symbol/make "body"
		words:			symbol/make "words"
		class:			symbol/make "class"
		logic!:			symbol/make "logic!"
		integer!:		symbol/make "integer!"
		char!:			symbol/make "char!"
		float!:			symbol/make "float!"
		percent!:		symbol/make "percent!"
		any-type!:		symbol/make "any-type!"
		exit*:			symbol/make "exit"
		return*:		symbol/make "return"

		windows:		symbol/make "Windows"
		syllable:		symbol/make "Syllable"
		macOS:			symbol/make "macOS"
		linux:			symbol/make "Linux"
		netbsd:			symbol/make "NetBSD"
		
		repeat:			symbol/make "repeat"
		foreach:		symbol/make "foreach"
		map-each:		symbol/make "map-each"
		remove-each:	symbol/make "remove-each"
		
		any*:			symbol/make "any"
		break*:			symbol/make "break"
		copy:			symbol/make "copy"
		end:			symbol/make "end"
		fail:			symbol/make "fail"
		into:			symbol/make "into"
		opt:			symbol/make "opt"
		not*:			symbol/make "not"
		quote:			symbol/make "quote"
		case*:			symbol/make "case"
		reject:			symbol/make "reject"
		set:			symbol/make "set"
		skip:			symbol/make "skip"
		some:			symbol/make "some"
		thru:			symbol/make "thru"
		to:				symbol/make "to"
		none:			symbol/make "none"
		pipe:			symbol/make "|"
		dash:			symbol/make "-"
		if*:			symbol/make "if"
		remove:			symbol/make "remove"
		while*:			symbol/make "while"
		insert:			symbol/make "insert"
		only:			symbol/make "only"
		collect:		symbol/make "collect"
		keep:			symbol/make "keep"
		pick:			symbol/make "pick"
		ahead:			symbol/make "ahead"
		after:			symbol/make "after"

		x:				symbol/make "x"
		y:				symbol/make "y"
		z:				symbol/make "z"
		
		self:			symbol/make "self"
		values:			symbol/make "values"
		owner:			symbol/make "owner"
		owned:			symbol/make "owned"
		events?:		symbol/make "events?"

		_true:			symbol/make "true"
		_false:			symbol/make "false"
		_yes:			symbol/make "yes"
		_no:			symbol/make "no"
		_on:			symbol/make "on"
		_off:			symbol/make "off"
		
		type:			symbol/make "type"
		face:			symbol/make "face"
		window:			symbol/make "window"
		offset:			symbol/make "offset"
		key:			symbol/make "key"
		flag:			symbol/make "flag"
		code:			symbol/make "code"
		picked:			symbol/make "picked"
		flags:			symbol/make "flags"
		away?:			symbol/make "away?"
		ctrl?:			symbol/make "ctrl?"
		shift?:			symbol/make "shift?"
		down?:			symbol/make "down?"
		mid-down?:		symbol/make "mid-down?"
		alt-down?:		symbol/make "alt-down?"
		aux-down?:		symbol/make "aux-down?"
		orientation:	symbol/make "orientation"

		get:			symbol/make "get"
		put:			symbol/make "put"
		post:			symbol/make "post"
		head:			symbol/make "head"

		size:			symbol/make "size"
		rgb:			symbol/make "rgb"
		alpha:			symbol/make "alpha"
		argb:			symbol/make "argb"
		
		date:			symbol/make "date"
		year:			symbol/make "year"
		month:			symbol/make "month"
		day:			symbol/make "day"
		zone:			symbol/make "zone"
		isoweek:		symbol/make "isoweek"
		week:			symbol/make "week"
		weekday:		symbol/make "weekday"
		yearday:		symbol/make "yearday"
		julian:			symbol/make "julian"
		time:			symbol/make "time"
		hour:			symbol/make "hour"
		minute:			symbol/make "minute"
		second:			symbol/make "second"
		timezone:		symbol/make "timezone"
		
		code:			symbol/make "code"
		amount:			symbol/make "amount"
		
		user:			symbol/make "user"
		host:			symbol/make "host"
		
		system:			symbol/make "system"
		system-global:	symbol/make "system-global"
		stack			symbol/make "stack"
		
		trace:			symbol/make "trace"
		no-trace:		symbol/make "no-trace"

		_windows:		_context/add-global windows
		_syllable:		_context/add-global syllable
		_macOS:			_context/add-global macOS
		_linux:			_context/add-global linux
		_netbsd:		_context/add-global netbsd
		
		_to:			_context/add-global to
		_thru:			_context/add-global thru
		_not:			_context/add-global not*
		_remove:		_context/add-global remove
		_while:			_context/add-global while*
		_collect:		_context/add-global collect
		_keep:			_context/add-global keep
		_ahead:			_context/add-global ahead
		_pipe:			_context/add-global pipe
		_any:			_context/add-global any*
		_some:			_context/add-global some
		_copy:			_context/add-global copy
		_opt:			_context/add-global opt
		_into:			_context/add-global into
		_insert: 		_context/add-global insert
		_if: 			_context/add-global if*
		_quote: 		_context/add-global quote
		_collect: 		_context/add-global collect
		_set: 			_context/add-global set
		_case:			_context/add-global case*
		
		;-- navigating actions
		_at:			word/load "at"
		_back:			word/load "back"
		_find:			word/load "find"
		_head:			word/load "head"
		_head?:			word/load "head?"
		_index?:		word/load "index?"
		_length?:		word/load "length?"
		_next:			word/load "next"
		_pick:			word/load "pick"
		_skip:			word/load "skip"
		_select:		word/load "select"
		_tail:			word/load "tail"
		_tail?:			word/load "tail?"
		
		;-- modifying actions
		_change:		word/load "change"
		_changed:		word/load "changed"
		_clear:			word/load "clear"
		_cleared:		word/load "cleared"
		_set-path:		word/load "set-path"
		_append:		word/load "append"
		_appended:		word/load "appended"
		_move:			word/load "move"
		_moved:			word/load "moved"
		_poke:			word/load "poke"
		_poked:			word/load "poked"
		_put:			word/load "put"
		_put-ed:		word/load "put-ed"
		;_remove:		word/load "remove"
		_removed:		word/load "removed"
		_random:		word/load "random"
		_randomized:	word/load "randomized"
		_reverse:		word/load "reverse"
		_reversed:		word/load "reversed"
		_sort:			word/load "sort"
		_sorted:		word/load "sorted"
		_swap:			word/load "swap"
		_swaped:		word/load "swaped"
		_take:			word/load "take"
		_taken:			word/load "taken"
		_trim:			word/load "trim"
		_trimmed:		word/load "trimmed"
		_inserted: 		word/load "inserted"

		;-- modifying natives
		_uppercase:		word/load "uppercase"
		_lowercase:		word/load "lowercase"
		_checksum:		word/load "checksum"
		
		_push:			word/load "push"
		_pop:			word/load "pop"
		_fetch:			word/load "fetch"
		_match:			word/load "match"
		_iterate:		word/load "iterate"
		_paren:			word/load "paren"
		_anon:			word/load "<anon>"				;-- internal usage
		_body:			word/load "<body>"				;-- internal usage
		_not-found:		word/load "<not-found>"			;-- internal usage
		_end:			_context/add-global end
		_add:			word/load "add"
		_subtract:		word/load "subtract"
		_divide:		word/load "divide"
		
		_on-parse-event:  word/load "on-parse-event"
		_on-change*:	  word/load "on-change*"
		_on-deep-change*: word/load "on-deep-change*"
		
		_type:			word/load "type"
		_id:			word/load "id"
		_try:			word/load "try"
		_catch:			word/load "catch"
		_name:			word/load "name"
		
		_multiply:		word/load "multiply"
		_browse:		word/load "browse"
		
		;-- I/O actions
		_open:			word/load "open"
		_create:		word/load "create"
		_close:			word/load "close"
		_delete:		word/load "delete"
		_modify:		word/load "modify"
		_query:			word/load "query"
		_read:			word/load "read"
		_rename:		word/load "rename"
		_update:		word/load "update"
		_write:			word/load "write"
		
		;-- lexer events
		_prescan:		word/load "prescan"
		_scan:			word/load "scan"
		_load:			word/load "load"
		_error:			word/load "error"
		_comment:		word/load "comment"

		;-- interpreter events
		_init:			word/load "init"
		_exec:			word/load "exec"
		_call:			word/load "call"
		_return:		word/load "return"
		_enter:			word/load "enter"
		_exit:			word/load "exit"
		_prolog:		word/load "prolog"
		_epilog:		word/load "epilog"
		_throw:			word/load "throw"
		_expr:			word/load "expr"
		
		_interp-cb:		word/load "<interp-callback>"
		_lexer-cb:		word/load "<lexer-callback>"
		_parse-cb:		word/load "<parse-callback>"
		_compare-cb:	word/load "<compare-callback>"
		
		errors/throw:	 word/load "throw"
		errors/note:	 word/load "note"
		errors/syntax:	 word/load "syntax"
		errors/script:	 word/load "script"
		errors/math:	 word/load "math"
		errors/access:	 word/load "access"
		errors/user:	 word/load "user"
		errors/internal: word/load "internal"
		errors/invalid-error: word/load "invalid-error"
		
		_local:			 word/load "local"
		_applied:		 word/load "<applied>"
		_settings:		 word/load "settings"
		
		;-- object events
		changed:		_changed/symbol
	]
]

refinements: context [
	local: 		as red-refinement! 0
	extern: 	as red-refinement! 0
	compare:	as red-refinement! 0

	_part:		as red-refinement! 0
	_skip:		as red-refinement! 0
	_with:		as red-refinement! 0

	build: does [
		local:		refinement/load "local"
		extern:		refinement/load "extern"
		compare:	refinement/load "compare"

		_part:		refinement/load "part"
		_skip:		refinement/load "skip"
		_with:		refinement/load "with"
	]
]

issues: context [
	ooo:	as red-word! 0
	
	build: does [
		ooo: issue/load "ooo"
	]
]