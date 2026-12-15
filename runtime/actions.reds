Red/System [
	Title:   "Red action functions"
	Author:  "Nenad Rakocevic"
	File: 	 %actions.reds
	Tabs:	 4
	Rights:  "Copyright (C) 2011-2018 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

actions: context [
	verbose: 0
	
	table: as int-ptr! 0
	
	#define PROCESS_PART_DUP_OPTIONS [
		cnt:   1
		if part > -1 [
			ser1: as red-series! stack/arguments + 1
			part-arg: stack/arguments + part
			type: TYPE_OF(ser1)
			if any [not ANY_SERIES_CLASS?(type) type = TYPE_IMAGE null? ser1/node][fire [TO_ERROR(script invalid-part) part-arg]]
			
			NORMALIZE_SERIES_HEAD_ALT(ser1)
			
			part: either TYPE_OF(part-arg) = TYPE_INTEGER [
				int: as red-integer! part-arg
				int/value
			][
				ser2: as red-series! stack/arguments + part
				unless all [TYPE_OF(ser2) = TYPE_OF(ser1) ser2/node = ser1/node TYPE_OF(ser1) <> TYPE_PORT][
					ERR_INVALID_REFINEMENT_ARG(refinements/_part ser2)
				]
				NORMALIZE_SERIES_HEAD_ALT(ser2)
				ser2/head - ser1/head
			]
			if part <= 0 [
				if any [zero? part zero? ser1/head][exit]
				p0: ser1/head + part
				if p0 < 0 [p0: 0]
				if ser1/head > p0 [						;-- swap bounds case; so /part extraction is always forward-looking
					part: ser1/head
					ser1/head: p0
					p0: part
					part: p0 - ser1/head
				]
			]
		]
		if dup > -1 [
			int: as red-integer! stack/arguments + dup
			cnt: int/value
			if cnt <= 0 [exit]							;@@ This will prevent action to be passed to port!
		]
	]
	
	register: func [
		[variadic]
		count	[integer!]
		list	[int-ptr!]
		/local
			index  [integer!]
	][
		index:  1
		
		until [
			table/index: list/value
			index: index + 1
			list: list + 1
			count: count - 1
			zero? count
		]
		assert index = (ACTIONS_NB + 1)
	]
	
	get-action-ptr-path: func [
		value	[red-value!]							;-- any-type! value
		action	[integer!]								;-- action ID
		path	[red-value!]
		element [red-value!]
		index	[integer!]
		return: [integer!]								;-- action pointer (datatype-dependent)
		/local
			p	 [red-block!]
			type [integer!]
			idx	 [integer!]
	][
		type:  TYPE_OF(value)
		idx: index
		idx: type << 8 + action
		idx: action-table/idx							;-- lookup action function pointer
		if zero? idx [
			either null? path [							;-- compiled path
				fire [
					TO_ERROR(script bad-path-type2)
					element
					datatype/push type
				]			
			][											;-- interpreted path
				p: block/clone as red-block! path no no
				block/rs-clear-at p index + 1
				fire [
					TO_ERROR(script bad-path-type)
					path
					datatype/push type
					p
				]
			]
		]
		idx
	]
	
	get-action-ptr-from: func [
		type	[integer!]								;-- datatype ID
		value	[red-value!]							;-- Red value to dispatch from
		action	[integer!]								;-- action ID
		return: [integer!]								;-- action pointer (datatype-dependent)
		/local
			index [integer!]
			actor [red-handle!]
			table [int-ptr!]
	][
		if TYPE_OF(value) = TYPE_PORT [
			actor: as red-handle! (object/get-values as red-object! value) + port/field-actor
			
			if all [action >= ACT_APPEND TYPE_OF(actor) = TYPE_HANDLE][
				table: as int-ptr! actor/value
				action: action - ACT_APPEND + 1			;-- index is 1-based
				index: table/action
				if zero? index [fire [TO_ERROR(access no-port-action)]]
				return index
			]
		]
		index: type << 8 + action
		index: action-table/index						;-- lookup action function pointer

		if zero? index [ERR_EXPECT_ARGUMENT(type 0)]
		index
	]
	
	;@@ temporary stack-oriented version kept until internal API fully changed
	get-action-ptr*: func [
		action	[integer!]								;-- action ID
		return: [integer!]								;-- action pointer (datatype-dependent)
		/local
			arg  [red-value!]
	][
		arg: stack/arguments
		get-action-ptr-from TYPE_OF(arg) arg action
	]	

	get-action-ptr: func [
		value	[red-value!]							;-- any-type! value
		action	[integer!]								;-- action ID
		return: [integer!]								;-- action pointer (datatype-dependent)
	][
		get-action-ptr-from TYPE_OF(value) value action
	]
	
	get-index-argument: func [
		return:	 [integer!]
		/local
			arg  [red-value!]
			int  [red-integer!]
			char [red-char!]
			bool [red-logic!]
	][
		arg: stack/arguments + 1
		switch TYPE_OF(arg) [
			TYPE_INTEGER [int:  as red-integer! arg int/value]
			TYPE_CHAR 	 [char: as red-char! 	arg char/value]
			TYPE_LOGIC	 [bool: as red-logic! 	arg 2 - as-integer bool/value]
			default		 [0]
		]
	]


	;--- Actions polymorphic calls ---

	make*: func [
		return:	[red-value!]
	][
		stack/set-last make stack/arguments stack/arguments + 1
	]

	make: func [
		proto 	 [red-value!]
		spec	 [red-value!]
		return:	 [red-value!]
		/local
			dt	 [red-datatype!]
			type [integer!]
			action-make
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/make"]]
		
		dt: null
		type: TYPE_OF(proto)
		if type = TYPE_DATATYPE [
			dt: as red-datatype! proto
			type: dt/value
		]

		action-make: as function! [
			proto 	 [red-value!]
			spec	 [red-value!]
			type	 [integer!]
			return:	 [red-value!]						;-- newly created value
		] get-action-ptr-from type proto ACT_MAKE
		
		action-make proto spec type
	]

	random*: func [
		seed	[integer!]
		secure	[integer!]
		only	[integer!]
		return:	[red-value!]
	][
		random
			as red-value! stack/arguments
			as logic! seed + 1
			as logic! secure + 1
			as logic! only + 1
	]

	random: func [
		value   [red-value!]
		seed?	[logic!]
		secure? [logic!]
		only?	[logic!]
		return: [red-value!]
		/local
			action-random
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/random"]]

		action-random: as function! [
			value	[red-value!]
			seed?	[logic!]
			secure? [logic!]
			only?	[logic!]
			return: [red-value!]
		] get-action-ptr value ACT_RANDOM

		action-random value seed? secure? only?
	]

	reflect*: func [
		return: [red-block!]
	][
		reflect stack/arguments as red-word! stack/arguments + 1
	]
	
	reflect: func [
		value	[red-value!]
		field	[red-word!]
		return: [red-block!]
		/local
			action-reflect
	][
		action-reflect: as function! [
			value	[red-value!]
			field	[integer!]
			return:	[red-block!]
		] get-action-ptr-from TYPE_OF(value) value ACT_REFLECT
			
		action-reflect value field/symbol
	]

	to*: func [
		return: [red-value!]
	][
		stack/set-last to stack/arguments stack/arguments + 1
	]

	to: func [
		proto 	 [red-value!]
		spec	 [red-value!]
		return:	 [red-value!]
		/local
			dt	 [red-datatype!]
			type [integer!]
			action-to
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/to"]]

		type: TYPE_OF(proto)
		if type = TYPE_DATATYPE [
			dt: as red-datatype! proto
			type: dt/value
		]

		action-to: as function! [
			proto 	 [red-value!]
			spec	 [red-value!]
			type	 [integer!]
			return:	 [red-value!]						;-- newly created value
		] get-action-ptr-from type proto ACT_TO

		action-to proto spec type
	]


	form*: func [
		part	   [integer!]
		;into	   [integer!]
		/local
			arg	   [red-value!]
			buffer [red-string!]
			int    [red-integer!]
			limit expected [integer!]
	][
		arg: stack/arguments + part
		expected: 0
		
		either part >= 0 [
			int: as red-integer! arg
			assert TYPE_OF(int) = TYPE_INTEGER
			limit: int/value
			if limit <= 0 [
				string/rs-make-at stack/arguments 1
				exit
			]
			expected: limit
		][limit: MAX_INT]
	
		stack/keep										;-- keep last value
		buffer: string/rs-make-at stack/push* 16		;@@ /part argument
;		buffer: as red-string! either into < 0 [
;			stack/arguments + into
;		][
;			string/rs-make-at stack/push* 16		;@@ /part argument
;		]
		form stack/arguments buffer arg limit
		
		if expected > 0 [string/truncate GET_BUFFER(buffer) expected]
		stack/set-last as red-value! buffer
	]
	
	form: func [
		value   [red-value!]							;-- FORM argument
		buffer  [red-string!]							;-- FORM buffer
		arg		[red-value!]							;-- max characters count
		part	[integer!]
		return: [integer!]
		/local
			action-form
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/form"]]

		action-form: as function! [
			value	[red-value!]						;-- FORM argument
			buffer	[red-string!]						;-- FORM buffer
			arg		[red-value!]						;-- max characters count
			part	[integer!]
			return: [integer!]							;-- remaining part count
		] get-action-ptr value ACT_FORM

		action-form value buffer arg part
	]
	
	mold*: func [
		only	[integer!]
		_all	[integer!]
		flat	[integer!]
		part	[integer!]
		/local
			arg	   [red-value!]
			buffer [red-string!]
			int    [red-integer!]
			limit expected [integer!]
	][
		arg: stack/arguments + part
		expected: 0

		either part >= 0 [
			int: as red-integer! arg
			assert TYPE_OF(int) = TYPE_INTEGER
			limit: int/value
			if limit <= 0 [
				string/rs-make-at stack/arguments 1
				exit
			]
			expected: limit
		][limit: MAX_INT]

		stack/keep										;-- keep last value
		buffer: string/rs-make-at stack/push* 16		;@@ /part argument
		mold
			stack/arguments
			buffer
			as logic! only + 1
			as logic! _all + 1
			as logic! flat + 1
			arg
			limit
			0
		
		if expected > 0 [string/truncate GET_BUFFER(buffer) expected]
		stack/set-last as red-value! buffer
	]
	
	mold: func [
		value    [red-value!]							;-- MOLD argument
		buffer   [red-string!]							;-- MOLD buffer
		only?	 [logic!]
		all?	 [logic!]
		flat?	 [logic!]
		arg		 [red-value!]
		part     [integer!]								;-- max characters count
		indent	 [integer!]
		return:  [integer!]
		/local
			action-mold
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/mold"]]

		action-mold: as function! [
			value	 [red-value!]						;-- FORM argument
			buffer	 [red-string!]						;-- FORM buffer
			only?	 [logic!]
			all?	 [logic!]
			flat?	 [logic!]
			part-arg [red-value!]		
			part	 [integer!]							;-- max characters count
			indent	 [integer!]
			return:  [integer!]							;-- remaining part count
		] get-action-ptr value ACT_MOLD

		action-mold value buffer only? all? flat? arg part indent
	]
	
	eval-path*: func [
		set?	[logic!]
		return:	[red-value!]
		/local
			value [red-value!]
	][
		value: either set? [stack/arguments + 2][null]
		stack/set-last eval-path 
			stack/arguments
			stack/arguments + 1
			value
			null
			null
			null
			-1
			no
			no
			yes
			no
	]
	
	eval-path: func [
		parent	[red-value!]
		element	[red-value!]
		value	[red-value!]
		path	[red-path!]
		gparent [red-value!]
		p-item	[red-value!]
		index	[integer!]
		case?	[logic!]
		get?	[logic!]
		tail?	[logic!]
		evt?	[logic!]
		return:	[red-value!]
		/local
			action-path
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/eval-path"]]
				
		action-path: as function! [
			parent	[red-value!]
			element	[red-value!]
			value	[red-value!]
			path	[red-value!]
			gparent [red-value!]
			p-item	[red-value!]
			index	[integer!]
			case?	[logic!]
			get?	[logic!]
			tail?	[logic!]
			evt?	[logic!]
			return:	[red-value!]
		] get-action-ptr-path parent ACT_EVALPATH as red-value! path element index
		
		action-path parent element value as red-value! path gparent p-item index case? get? tail? evt?
	]
	
	set-path*: func [][]
	
	compare*: func [
		op		[comparison-op!]
		return: [red-logic!]
		/local
			result [red-logic!]
	][
		result: as red-logic! stack/arguments
		result/value: compare stack/arguments stack/arguments + 1 op
		result/header: TYPE_LOGIC
		result
	]

	op2*: func [										;-- fused binary math op, int/int fast path
		op		[integer!]								;-- math-op!
		sym		[red-word!]								;-- op's symbol for the generic path frame
		left	[red-value!]
		right	[red-value!]
		return: [red-value!]
		/local
			l	 [red-integer!]
			r	 [red-integer!]
			cell [red-integer!]
			fl	 [red-float!]
			fl1	 [red-float!]
			fl2	 [red-float!]
			fc	 [red-float!]
			i1	 [integer!]
			i2	 [integer!]
			res	 [integer!]
	][
		either all [
			TYPE_OF(left)  = TYPE_INTEGER
			TYPE_OF(right) = TYPE_INTEGER
		][
			l: as red-integer! left
			r: as red-integer! right
			i1: l/value
			i2: r/value
			cell: as red-integer! stack/push*
			res: 0
			switch op [
				OP_ADD [
					res: i1 + i2
					if system/cpu/overflow? [
						fl: as red-float! cell			;-- promote to float
						fl/header: TYPE_FLOAT
						fl/value: (as-float i1) + as-float i2
						return as red-value! fl
					]
				]
				OP_SUB [
					res: i1 - i2
					if system/cpu/overflow? [
						fl: as red-float! cell			;-- promote to float
						fl/header: TYPE_FLOAT
						fl/value: (as-float i1) - as-float i2
						return as red-value! fl
					]
				]
				OP_MUL [
					res: i1 * i2
					if system/cpu/overflow? [
						fl: as red-float! cell			;-- promote to float
						fl/header: TYPE_FLOAT
						fl/value: (as-float i1) * as-float i2
						return as red-value! fl
					]
				]
				OP_AND [res: i1 and i2]
				OP_OR  [res: i1 or i2]
				OP_XOR [res: i1 xor i2]
			]
			cell/header: TYPE_INTEGER
			cell/value: res
			as red-value! cell
		][either all [
			TYPE_OF(left)  = TYPE_FLOAT					;-- float/float fast path (plain IEEE, no overflow)
			TYPE_OF(right) = TYPE_FLOAT
			any [op = OP_ADD op = OP_SUB op = OP_MUL]
		][
			fl1: as red-float! left
			fl2: as red-float! right
			fc:  as red-float! stack/push*
			fc/header: TYPE_FLOAT
			switch op [
				OP_ADD [fc/value: fl1/value + fl2/value]
				OP_SUB [fc/value: fl1/value - fl2/value]
				OP_MUL [fc/value: fl1/value * fl2/value]
			]
			as red-value! fc
		][
			stack/mark-native sym						;-- generic path, same as non-fused code
			stack/push left
			stack/push right
			switch op [
				OP_ADD [add*]
				OP_SUB [subtract*]
				OP_MUL [multiply*]
				OP_AND [and~*]
				OP_OR  [or~*]
				OP_XOR [xor~*]
			]
			stack/unwind
			stack/get-top
		]]
	]

	op2i*: func [										;-- fused binary math op, right operand is an integer literal
		op		[integer!]								;-- math-op!
		sym		[red-word!]
		left	[red-value!]
		i2		[integer!]
		return: [red-value!]
		/local
			l	 [red-integer!]
			cell [red-integer!]
			fl	 [red-float!]
			i1	 [integer!]
			res	 [integer!]
	][
		either TYPE_OF(left) = TYPE_INTEGER [
			l: as red-integer! left
			i1: l/value
			cell: as red-integer! stack/push*
			res: 0
			switch op [
				OP_ADD [
					res: i1 + i2
					if system/cpu/overflow? [
						fl: as red-float! cell			;-- promote to float
						fl/header: TYPE_FLOAT
						fl/value: (as-float i1) + as-float i2
						return as red-value! fl
					]
				]
				OP_SUB [
					res: i1 - i2
					if system/cpu/overflow? [
						fl: as red-float! cell			;-- promote to float
						fl/header: TYPE_FLOAT
						fl/value: (as-float i1) - as-float i2
						return as red-value! fl
					]
				]
				OP_MUL [
					res: i1 * i2
					if system/cpu/overflow? [
						fl: as red-float! cell			;-- promote to float
						fl/header: TYPE_FLOAT
						fl/value: (as-float i1) * as-float i2
						return as red-value! fl
					]
				]
				OP_AND [res: i1 and i2]
				OP_OR  [res: i1 or i2]
				OP_XOR [res: i1 xor i2]
			]
			cell/header: TYPE_INTEGER
			cell/value: res
			as red-value! cell
		][
			stack/mark-native sym						;-- generic path, same as non-fused code
			stack/push left
			cell: as red-integer! stack/push*
			cell/header: TYPE_INTEGER
			cell/value: i2
			switch op [
				OP_ADD [add*]
				OP_SUB [subtract*]
				OP_MUL [multiply*]
				OP_AND [and~*]
				OP_OR  [or~*]
				OP_XOR [xor~*]
			]
			stack/unwind
			stack/get-top
		]
	]

	cmp2*: func [										;-- fused comparison op, int/int fast path
		op		[integer!]								;-- comparison-op!
		sym		[red-word!]
		left	[red-value!]
		right	[red-value!]
		return: [red-logic!]
		/local
			l	 [red-integer!]
			r	 [red-integer!]
			cell [red-logic!]
			i1	 [integer!]
			i2	 [integer!]
			res	 [logic!]
	][
		either all [
			TYPE_OF(left)  = TYPE_INTEGER
			TYPE_OF(right) = TYPE_INTEGER
		][
			l: as red-integer! left
			r: as red-integer! right
			i1: l/value
			i2: r/value
			res: false
			switch op [
				COMP_EQUAL			[res: i1 = i2]
				COMP_NOT_EQUAL		[res: i1 <> i2]
				COMP_STRICT_EQUAL	[res: i1 = i2]
				COMP_LESSER			[res: i1 < i2]
				COMP_LESSER_EQUAL	[res: i1 <= i2]
				COMP_GREATER		[res: i1 > i2]
				COMP_GREATER_EQUAL	[res: i1 >= i2]
			]
			cell: as red-logic! stack/push*
			cell/header: TYPE_LOGIC
			cell/value: res
			cell
		][
			stack/mark-native sym						;-- generic path, same as non-fused code
			stack/push left
			stack/push right
			compare* op
			stack/unwind
			as red-logic! stack/get-top
		]
	]

	cmp2i*: func [										;-- fused comparison op, right operand is an integer literal
		op		[integer!]								;-- comparison-op!
		sym		[red-word!]
		left	[red-value!]
		i2		[integer!]
		return: [red-logic!]
		/local
			l	 [red-integer!]
			cell [red-logic!]
			val	 [red-integer!]
			i1	 [integer!]
			res	 [logic!]
	][
		either TYPE_OF(left) = TYPE_INTEGER [
			l: as red-integer! left
			i1: l/value
			res: false
			switch op [
				COMP_EQUAL			[res: i1 = i2]
				COMP_NOT_EQUAL		[res: i1 <> i2]
				COMP_STRICT_EQUAL	[res: i1 = i2]
				COMP_LESSER			[res: i1 < i2]
				COMP_LESSER_EQUAL	[res: i1 <= i2]
				COMP_GREATER		[res: i1 > i2]
				COMP_GREATER_EQUAL	[res: i1 >= i2]
			]
			cell: as red-logic! stack/push*
			cell/header: TYPE_LOGIC
			cell/value: res
			cell
		][
			stack/mark-native sym						;-- generic path, same as non-fused code
			stack/push left
			val: as red-integer! stack/push*
			val/header: TYPE_INTEGER
			val/value: i2
			compare* op
			stack/unwind
			as red-logic! stack/get-top
		]
	]

	cmp2b*: func [										;-- fused comparison as conditional test, no stack effect
		op		[integer!]								;-- comparison-op!
		sym		[red-word!]
		left	[red-value!]
		right	[red-value!]
		not?	[logic!]								;-- TRUE: negate the test result
		return: [logic!]
		/local
			l	 [red-integer!]
			r	 [red-integer!]
			cell [red-logic!]
			i1	 [integer!]
			i2	 [integer!]
			res	 [logic!]
	][
		either all [
			TYPE_OF(left)  = TYPE_INTEGER
			TYPE_OF(right) = TYPE_INTEGER
		][
			l: as red-integer! left
			r: as red-integer! right
			i1: l/value
			i2: r/value
			res: false
			switch op [
				COMP_EQUAL			[res: i1 = i2]
				COMP_NOT_EQUAL		[res: i1 <> i2]
				COMP_STRICT_EQUAL	[res: i1 = i2]
				COMP_LESSER			[res: i1 < i2]
				COMP_LESSER_EQUAL	[res: i1 <= i2]
				COMP_GREATER		[res: i1 > i2]
				COMP_GREATER_EQUAL	[res: i1 >= i2]
			]
		][
			stack/mark-native sym						;-- generic path, same as non-fused code
			stack/push left
			stack/push right
			cell: compare* op
			res: cell/value
			stack/unwind
			stack/top: stack/top - 1					;-- drop the test value
		]
		res <> not?
	]

	cmp2ib*: func [										;-- fused conditional test, right operand is an integer literal
		op		[integer!]								;-- comparison-op!
		sym		[red-word!]
		left	[red-value!]
		i2		[integer!]
		not?	[logic!]								;-- TRUE: negate the test result
		return: [logic!]
		/local
			l	 [red-integer!]
			cell [red-logic!]
			val	 [red-integer!]
			i1	 [integer!]
			res	 [logic!]
	][
		either TYPE_OF(left) = TYPE_INTEGER [
			l: as red-integer! left
			i1: l/value
			res: false
			switch op [
				COMP_EQUAL			[res: i1 = i2]
				COMP_NOT_EQUAL		[res: i1 <> i2]
				COMP_STRICT_EQUAL	[res: i1 = i2]
				COMP_LESSER			[res: i1 < i2]
				COMP_LESSER_EQUAL	[res: i1 <= i2]
				COMP_GREATER		[res: i1 > i2]
				COMP_GREATER_EQUAL	[res: i1 >= i2]
			]
		][
			stack/mark-native sym						;-- generic path, same as non-fused code
			stack/push left
			val: as red-integer! stack/push*
			val/header: TYPE_INTEGER
			val/value: i2
			cell: compare* op
			res: cell/value
			stack/unwind
			stack/top: stack/top - 1					;-- drop the test value
		]
		res <> not?
	]

	cmp2bl*: func [										;-- fused loop test: the result also fills the loop's value slot
		op		[integer!]								;-- comparison-op!
		sym		[red-word!]
		left	[red-value!]
		right	[red-value!]
		return: [logic!]
		/local
			l	 [red-integer!]
			r	 [red-integer!]
			cell [red-logic!]
			i1	 [integer!]
			i2	 [integer!]
			res	 [logic!]
	][
		either all [
			TYPE_OF(left)  = TYPE_INTEGER
			TYPE_OF(right) = TYPE_INTEGER
		][
			l: as red-integer! left
			r: as red-integer! right
			i1: l/value
			i2: r/value
			res: false
			switch op [
				COMP_EQUAL			[res: i1 = i2]
				COMP_NOT_EQUAL		[res: i1 <> i2]
				COMP_STRICT_EQUAL	[res: i1 = i2]
				COMP_LESSER			[res: i1 < i2]
				COMP_LESSER_EQUAL	[res: i1 <= i2]
				COMP_GREATER		[res: i1 > i2]
				COMP_GREATER_EQUAL	[res: i1 >= i2]
			]
		][
			stack/mark-native sym						;-- generic path, same as non-fused code
			stack/push left
			stack/push right
			cell: compare* op
			res: cell/value
			stack/unwind
			stack/top: stack/top - 1					;-- drop the test value
		]
		cell: as red-logic! stack/arguments				;-- loop frame's value slot
		cell/header: TYPE_LOGIC
		cell/value: res
		res
	]

	cmp2ibl*: func [									;-- fused loop test, right operand is an integer literal
		op		[integer!]								;-- comparison-op!
		sym		[red-word!]
		left	[red-value!]
		i2		[integer!]
		return: [logic!]
		/local
			l	 [red-integer!]
			cell [red-logic!]
			val	 [red-integer!]
			i1	 [integer!]
			res	 [logic!]
	][
		either TYPE_OF(left) = TYPE_INTEGER [
			l: as red-integer! left
			i1: l/value
			res: false
			switch op [
				COMP_EQUAL			[res: i1 = i2]
				COMP_NOT_EQUAL		[res: i1 <> i2]
				COMP_STRICT_EQUAL	[res: i1 = i2]
				COMP_LESSER			[res: i1 < i2]
				COMP_LESSER_EQUAL	[res: i1 <= i2]
				COMP_GREATER		[res: i1 > i2]
				COMP_GREATER_EQUAL	[res: i1 >= i2]
			]
		][
			stack/mark-native sym						;-- generic path, same as non-fused code
			stack/push left
			val: as red-integer! stack/push*
			val/header: TYPE_INTEGER
			val/value: i2
			cell: compare* op
			res: cell/value
			stack/unwind
			stack/top: stack/top - 1					;-- drop the test value
		]
		cell: as red-logic! stack/arguments				;-- loop frame's value slot
		cell/header: TYPE_LOGIC
		cell/value: res
		res
	]

	op2-top*: func [									;-- chained math op: left operand is the accumulator (stack top)
		op		[integer!]								;-- math-op!
		sym		[red-word!]
		right	[red-value!]
		return: [red-value!]
		/local
			l	 [red-integer!]
			r	 [red-integer!]
			left [red-value!]
			fl	 [red-float!]
			fl1	 [red-float!]
			fl2	 [red-float!]
			i1	 [integer!]
			i2	 [integer!]
			res	 [integer!]
	][
		left: stack/top - 1								;-- accumulator from the previous op
		either all [
			TYPE_OF(left)  = TYPE_INTEGER
			TYPE_OF(right) = TYPE_INTEGER
		][
			l: as red-integer! left
			r: as red-integer! right
			i1: l/value
			i2: r/value
			res: 0
			switch op [
				OP_ADD [
					res: i1 + i2
					if system/cpu/overflow? [
						fl: as red-float! left			;-- promote in place
						fl/header: TYPE_FLOAT
						fl/value: (as-float i1) + as-float i2
						return left
					]
				]
				OP_SUB [
					res: i1 - i2
					if system/cpu/overflow? [
						fl: as red-float! left
						fl/header: TYPE_FLOAT
						fl/value: (as-float i1) - as-float i2
						return left
					]
				]
				OP_MUL [
					res: i1 * i2
					if system/cpu/overflow? [
						fl: as red-float! left
						fl/header: TYPE_FLOAT
						fl/value: (as-float i1) * as-float i2
						return left
					]
				]
				OP_AND [res: i1 and i2]
				OP_OR  [res: i1 or i2]
				OP_XOR [res: i1 xor i2]
			]
			l/header: TYPE_INTEGER
			l/value: res
			left
		][either all [
			TYPE_OF(left)  = TYPE_FLOAT					;-- float/float fast path, updated in place
			TYPE_OF(right) = TYPE_FLOAT
			any [op = OP_ADD op = OP_SUB op = OP_MUL]
		][
			fl1: as red-float! left
			fl2: as red-float! right
			switch op [
				OP_ADD [fl1/value: fl1/value + fl2/value]
				OP_SUB [fl1/value: fl1/value - fl2/value]
				OP_MUL [fl1/value: fl1/value * fl2/value]
			]
			left
		][
			stack/mark-native sym						;-- generic path: rebuild [acc right] frame
			stack/push left								;-- copy accumulator into arguments[0]
			stack/push right
			switch op [
				OP_ADD [add*]
				OP_SUB [subtract*]
				OP_MUL [multiply*]
				OP_AND [and~*]
				OP_OR  [or~*]
				OP_XOR [xor~*]
			]
			stack/unwind
			copy-cell stack/top - 1 left				;-- move result down onto the accumulator slot
			stack/top: stack/top - 1
			left
		]]
	]

	op2-topi*: func [									;-- chained math op, right operand is an integer literal
		op		[integer!]								;-- math-op!
		sym		[red-word!]
		i2		[integer!]
		return: [red-value!]
		/local
			l	 [red-integer!]
			left [red-value!]
			cell [red-integer!]
			fl	 [red-float!]
			i1	 [integer!]
			res	 [integer!]
	][
		left: stack/top - 1
		either TYPE_OF(left) = TYPE_INTEGER [
			l: as red-integer! left
			i1: l/value
			res: 0
			switch op [
				OP_ADD [
					res: i1 + i2
					if system/cpu/overflow? [
						fl: as red-float! left
						fl/header: TYPE_FLOAT
						fl/value: (as-float i1) + as-float i2
						return left
					]
				]
				OP_SUB [
					res: i1 - i2
					if system/cpu/overflow? [
						fl: as red-float! left
						fl/header: TYPE_FLOAT
						fl/value: (as-float i1) - as-float i2
						return left
					]
				]
				OP_MUL [
					res: i1 * i2
					if system/cpu/overflow? [
						fl: as red-float! left
						fl/header: TYPE_FLOAT
						fl/value: (as-float i1) * as-float i2
						return left
					]
				]
				OP_AND [res: i1 and i2]
				OP_OR  [res: i1 or i2]
				OP_XOR [res: i1 xor i2]
			]
			l/header: TYPE_INTEGER
			l/value: res
			left
		][
			stack/mark-native sym						;-- generic path
			stack/push left
			cell: as red-integer! stack/push*
			cell/header: TYPE_INTEGER
			cell/value: i2
			switch op [
				OP_ADD [add*]
				OP_SUB [subtract*]
				OP_MUL [multiply*]
				OP_AND [and~*]
				OP_OR  [or~*]
				OP_XOR [xor~*]
			]
			stack/unwind
			copy-cell stack/top - 1 left
			stack/top: stack/top - 1
			left
		]
	]

	cmp2-top*: func [									;-- chained comparison, left operand is the accumulator
		op		[integer!]								;-- comparison-op!
		sym		[red-word!]
		right	[red-value!]
		return: [red-value!]
		/local
			l	 [red-integer!]
			r	 [red-integer!]
			left [red-value!]
			lg	 [red-logic!]
			i1	 [integer!]
			i2	 [integer!]
			res	 [logic!]
	][
		left: stack/top - 1
		either all [
			TYPE_OF(left)  = TYPE_INTEGER
			TYPE_OF(right) = TYPE_INTEGER
		][
			l: as red-integer! left
			r: as red-integer! right
			i1: l/value
			i2: r/value
			res: false
			switch op [
				COMP_EQUAL			[res: i1 = i2]
				COMP_NOT_EQUAL		[res: i1 <> i2]
				COMP_STRICT_EQUAL	[res: i1 = i2]
				COMP_LESSER			[res: i1 < i2]
				COMP_LESSER_EQUAL	[res: i1 <= i2]
				COMP_GREATER		[res: i1 > i2]
				COMP_GREATER_EQUAL	[res: i1 >= i2]
			]
			lg: as red-logic! left						;-- overwrite accumulator in place
			lg/header: TYPE_LOGIC
			lg/value: res
			left
		][
			stack/mark-native sym						;-- generic path
			stack/push left
			stack/push right
			compare* op
			stack/unwind
			copy-cell stack/top - 1 left
			stack/top: stack/top - 1
			left
		]
	]

	cmp2-topi*: func [									;-- chained comparison, right operand is an integer literal
		op		[integer!]								;-- comparison-op!
		sym		[red-word!]
		i2		[integer!]
		return: [red-value!]
		/local
			l	 [red-integer!]
			left [red-value!]
			lg	 [red-logic!]
			cell [red-integer!]
			i1	 [integer!]
			res	 [logic!]
	][
		left: stack/top - 1
		either TYPE_OF(left) = TYPE_INTEGER [
			l: as red-integer! left
			i1: l/value
			res: false
			switch op [
				COMP_EQUAL			[res: i1 = i2]
				COMP_NOT_EQUAL		[res: i1 <> i2]
				COMP_STRICT_EQUAL	[res: i1 = i2]
				COMP_LESSER			[res: i1 < i2]
				COMP_LESSER_EQUAL	[res: i1 <= i2]
				COMP_GREATER		[res: i1 > i2]
				COMP_GREATER_EQUAL	[res: i1 >= i2]
			]
			lg: as red-logic! left
			lg/header: TYPE_LOGIC
			lg/value: res
			left
		][
			stack/mark-native sym						;-- generic path
			stack/push left
			cell: as red-integer! stack/push*
			cell/header: TYPE_INTEGER
			cell/value: i2
			compare* op
			stack/unwind
			copy-cell stack/top - 1 left
			stack/top: stack/top - 1
			left
		]
	]

	compare: func [
		value1  [red-value!]
		value2  [red-value!]
		op	    [comparison-op!]
		return: [logic!]
		/local
			action-compare value res
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/compare"]]

		action-compare: DISPATCH_COMPARE(value1)
		
		value: action-compare value1 value2 op
		if all [
			value = -2
			op <> COMP_EQUAL
			op <> COMP_SAME
			op <> COMP_STRICT_EQUAL
			op <> COMP_STRICT_EQUAL_WORD
			op <> COMP_EQUAL_WORD
			op <> COMP_NOT_EQUAL
			op <> COMP_FIND
		][
			fire [TO_ERROR(script invalid-compare) value1 value2]
		]
		switch op [
			COMP_EQUAL
			COMP_FIND
			COMP_SAME
			COMP_STRICT_EQUAL
			COMP_STRICT_EQUAL_WORD
			COMP_EQUAL_WORD			[res: value =  0]
			COMP_NOT_EQUAL 			[res: value <> 0]
			COMP_LESSER				[res: value <  0]
			COMP_LESSER_EQUAL		[res: value <= 0]
			COMP_GREATER			[res: value >  0]
			COMP_GREATER_EQUAL		[res: value >= 0]
		]
		res
	]

	compare-value: func [								;-- Compare function return integer!
		value1  [red-value!]
		value2  [red-value!]
		op		[comparison-op!]
		return: [integer!]
		/local
			action-compare res
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/compare-value"]]

		action-compare: DISPATCH_COMPARE(value1)

		switch TYPE_OF(value1) [
			TYPE_LOGIC	 [res: value1/data1 - value2/data1]
			TYPE_NATIVE
			TYPE_ACTION
			TYPE_OP		 [res: SIGN_COMPARE_RESULT(value1/data1 value2/data1)]
			TYPE_FUNCTION
			TYPE_ROUTINE [res: SIGN_COMPARE_RESULT(value1/data3 value2/data3)]
			default		 [res: action-compare value1 value2 op]
		]
		res
	]
	
	modify*: func [
		case?	[integer!]
		return:	[red-value!]
	][	
		modify
			stack/arguments
			stack/arguments + 1
			stack/arguments + 2
			case? <> -1

		stack/set-last stack/arguments
	]


	modify: func [
		target	[red-value!]
		field	[red-value!]
		value	[red-value!]
		case?	[logic!]
		/local
			action-modify
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/modify"]]

		action-modify: as function! [
			target	[red-value!]
			field	[red-value!]
			value	[red-value!]
			case?	[logic!]
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr target ACT_MODIFY

		action-modify target field value case?
	]
	
	absolute*: func [
		return:	[red-value!]
		/local
			action-absolute
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/absolute"]]

		action-absolute: as function! [
			return:	[red-value!]						;-- absoluted value
		] get-action-ptr* ACT_ABSOLUTE
		action-absolute
	]
	
	add*: func [
		return:	[red-value!]
		/local
			action-add
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/add"]]

		action-add: as function! [
			return:	[red-value!]						;-- addition resulting value
		] get-action-ptr* ACT_ADD
		action-add
	]
	
	divide*: func [
		return:	[red-value!]
		/local
			action-divide
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/divide"]]

		action-divide: as function! [
			return:	[red-value!]						;-- division resulting value
		] get-action-ptr* ACT_DIVIDE
		action-divide
	]
	
	multiply*: func [
		return:	[red-value!]
		/local
			action-multiply
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/multiply"]]

		action-multiply: as function! [
			return:	[red-value!]						;-- multiplication resulting value
		] get-action-ptr* ACT_MULTIPLY
		action-multiply
	]
	
	negate*: func [
		return:	[red-value!]
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/negate"]]

		negate-action stack/arguments
	]

	negate-action: func [								;-- negate is a Red/System keyword
		value	[red-value!]
		return:	[red-value!]
		/local
			action-negate
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/negate"]]

		action-negate: as function! [
			value	[red-value!]
			return:	[red-value!]						;-- negated value
		] get-action-ptr value ACT_NEGATE
		
		action-negate value
	]

	power*: func [
		return:	[red-value!]
		/local
			action-power
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/power"]]

		action-power: as function! [
			return:	[red-value!]						;-- addition resulting value
		] get-action-ptr* ACT_POWER
		action-power
	]

	remainder*: func [
		return:	  [red-value!]
		/local
			action-remainder
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/remainder"]]

		action-remainder: as function! [
			return:	  [red-value!]
		] get-action-ptr* ACT_REMAINDER
		action-remainder
	]

	round*: func [
		_to		  [integer!]
		even	  [integer!]
		down	  [integer!]
		half-down [integer!]
		floor	  [integer!]
		ceil	  [integer!]
		half-ceil [integer!]
		/local
			scale [red-value!]
	][
		scale: stack/arguments + _to
		round
			stack/arguments
			scale
			as logic! even	+ 1
			as logic! down	+ 1
			as logic! half-down + 1
			as logic! floor + 1
			as logic! ceil  + 1
			as logic! half-ceil + 1
	]

	round: func [
		value		[red-value!]
		scale		[red-value!]
		_even?		[logic!]
		down?		[logic!]
		half-down?	[logic!]
		floor?		[logic!]
		ceil?		[logic!]
		half-ceil?	[logic!]
		return:		[red-value!]
		/local
			action-round
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/round"]]

		action-round: as function! [
			value		[red-value!]
			scale		[red-value!]
			_even?		[logic!]
			down?		[logic!]
			half-down?	[logic!]
			floor?		[logic!]
			ceil?		[logic!]
			half-ceil?	[logic!]
			return:		[red-value!]
		] get-action-ptr value ACT_ROUND

		action-round value scale _even? down? half-down? floor? ceil? half-ceil?
	]

	subtract*: func [
		return:	[red-value!]
		/local
			action-subtract
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/subtract"]]

		action-subtract: as function! [
			return:	[red-value!]						;-- addition resulting value
		] get-action-ptr* ACT_SUBTRACT
		action-subtract
	]
	
	even?*: func [
		return:	[red-logic!]
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/even?"]]
		
		logic/box even? stack/arguments
	]
	
	even?: func [
		value	[red-value!]
		return: [logic!]
		/local
			action-even?
	][
		action-even?: as function! [
			value	[red-value!]
			return: [logic!]							;-- TRUE if value is even.
		] get-action-ptr value ACT_EVEN?
		
		action-even? value
	]
	
	odd?*: func [
		return:	[red-logic!]
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/odd?"]]
		
		logic/box odd? stack/arguments
	]
	
	odd?: func [
		value	[red-value!]
		return: [logic!]
		/local
			action-odd?
	][
		action-odd?: as function! [
			value	[red-value!]
			return: [logic!]							;-- TRUE if value is odd.
		] get-action-ptr value ACT_ODD?
		
		action-odd? value
	]
	
	and~*: func [
		return:	[red-value!]
		/local
			action-and~
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/and~"]]

		action-and~: as function! [
			return:	[red-value!]						;-- division resulting value
		] get-action-ptr* ACT_AND~
		action-and~
	]
	
	complement*: does [
		stack/set-last complement stack/arguments
	]
	
	complement: func [
		value	[red-value!]
		return:	[red-value!]
		/local
			action-complement
	][
		action-complement: as function! [
			value	[red-value!]
			return:	[red-value!]						;-- complemented value
		] get-action-ptr value ACT_COMPLEMENT
		
		action-complement value
	]

	or~*: func [
		return:	[red-value!]
		/local
			action-or~
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/or~"]]

		action-or~: as function! [
			return:	[red-value!]						;-- division resulting value
		] get-action-ptr* ACT_OR~
		action-or~
	]

	xor~*: func [
		return:	[red-value!]
		/local
			action-xor~
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/xor~"]]

		action-xor~: as function! [
			return:	[red-value!]						;-- division resulting value
		] get-action-ptr* ACT_XOR~
		action-xor~
	]

	append*: func [
		part  [integer!]
		only  [integer!]
		dup   [integer!]
		/local
			ser ser1 ser2 [red-series!]
			part-arg  [red-value!]
			int		  [red-integer!]
			cnt p0 type	[integer!]
	][
		ser: as red-series! stack/arguments
		type: TYPE_OF(ser)
		if ANY_SERIES?(type) [ser/head: 0]				;-- returns series head, even if nothing is appended
		PROCESS_PART_DUP_OPTIONS
		append
			as red-series! stack/arguments
			stack/arguments + 1
			part
			as logic! only + 1
			cnt
			yes
	]
	
	append: func [
		series  [red-series!]
		value   [red-value!]
		part	[integer!]
		only?	[logic!]
		cnt		[integer!]
		events? [logic!]
		return:	[red-value!]
		/local
			action-append
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/append"]]

		action-append: as function! [
			series  [red-series!]
			value   [red-value!]
			part	[integer!]
			only?	[logic!]
			cnt		[integer!]
			events? [logic!]
			return:	[red-value!]						;-- series after insertion position
		] get-action-ptr as red-value! series ACT_APPEND
		
		action-append series value part only? cnt events?
	]
	
	at*: func [
		return:	[red-value!]
		/local
			action-at
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/at"]]

		action-at: as function! [
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr* ACT_AT
		action-at
	]
	
	back*: func [
		return:	[red-value!]
		/local
			action-back
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/back"]]

		action-back: as function! [
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr* ACT_BACK
		action-back
	]

	change*: func [
		part	[integer!]
		only	[integer!]
		dup		[integer!]
		return: [red-series!]
		/local
			ser1 ser2 [red-series!]
			part-arg  [red-value!]
			int		  [red-integer!]
			cnt p0	  [integer!]
			series?   [logic!]
	][
		cnt: 1
		if part > -1 [
			part-arg: stack/arguments + part
			ser1: as red-series! stack/arguments		;-- /part offset is relative to the target series
			series?: all [TYPE_OF(ser1) <> TYPE_PORT TYPE_OF(ser1) <> TYPE_IMAGE]
			if series? [NORMALIZE_SERIES_HEAD_ALT(ser1)]

			part: either TYPE_OF(part-arg) = TYPE_INTEGER [
				int: as red-integer! part-arg
				int/value
			][
				ser2: as red-series! stack/arguments + part
				unless all [TYPE_OF(ser2) = TYPE_OF(ser1) ser2/node = ser1/node series?][
					ERR_INVALID_REFINEMENT_ARG(refinements/_part ser2)
				]
				NORMALIZE_SERIES_HEAD_ALT(ser2)
				ser2/head - ser1/head
			]
			if part < 0 [
				either series? [						;-- negative part counts backwards from the target's head
					p0: ser1/head + part
					if p0 < 0 [p0: 0]
					part: ser1/head - p0
					ser1/head: p0
				][
					part: 0								;-- no target head to count back from (port!/image!)
				]
			]
		]
		if dup > -1 [
			int: as red-integer! stack/arguments + dup
			cnt: int/value
			if cnt <= 0 [return as red-series! stack/arguments]	;@@ This will prevent action to be passed to port!
		]

		change
			as red-series! stack/arguments
			stack/arguments + 1
			part
			as logic! only + 1
			cnt
	]

	change: func [
		series	[red-series!]
		value	[red-value!]
		part	[integer!]
		only?	[logic!]
		cnt		[integer!]
		return: [red-series!]
		/local
			action-change
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/change"]]

		action-change: as function! [
			series	[red-series!]
			value	[red-value!]
			part	[integer!]
			only?	[logic!]
			cnt		[integer!]
			return: [red-series!]
		] get-action-ptr as red-value! series ACT_CHANGE

		action-change series value part only? cnt
	]

	clear*: func [
		return:	[red-value!]
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/clear"]]
		clear stack/arguments
	]
	
	clear: func [
		value	[red-value!]
		return:	[red-value!]
		/local
			action-clear
	][
		action-clear: as function! [
			value	[red-value!]
			return:	[red-value!]						;-- argument series
		] get-action-ptr value ACT_CLEAR
		
		action-clear value
	]
	
	copy*: func [
		part	[integer!]
		deep	[integer!]
		types	[integer!]
		return:	[red-value!]
		/local
			new  [red-value!]
			kind [red-value!]
			type [integer!]
	][
		if types > -1 [									;-- not type-checked in compiled code
			kind: stack/arguments + types
			type: TYPE_OF(kind)
			unless any [type = TYPE_DATATYPE type = TYPE_TYPESET][ERR_EXPECT_ARGUMENT(type 5)]
		]
		new: stack/push*
		assert new <> stack/arguments
		new/header: TYPE_UNSET
		stack/set-last copy
			as red-series! stack/arguments
			new
			stack/arguments + part
			as logic! deep + 1
			stack/arguments + types
	]
	
	copy: func [
		series  [red-series!]
		new		[red-value!]
		part	[red-value!]
		deep?	[logic!]
		types	[red-value!]
		return:	[red-value!]
		/local
			action-copy
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/copy"]]

		action-copy: as function! [
			series  [red-series!]
			new		[red-value!]
			part	[red-value!]
			deep?	[logic!]
			types	[red-value!]
			return: [red-series!]
		] get-action-ptr as red-value! series ACT_COPY
		
		as red-value! action-copy series new part deep? types
	]
	
	find*: func [
		part	 [integer!]
		only	 [integer!]
		case-arg [integer!]
		same-arg [integer!]
		any-arg  [integer!]
		with-arg [integer!]
		skip	 [integer!]
		last	 [integer!]
		reverse	 [integer!]
		tail	 [integer!]
		match	 [integer!]
	][
		; assert ANY-SERIES?(TYPE_OF(stack/arguments))
		stack/set-last find
			as red-series! stack/arguments
			stack/arguments + 1
			stack/arguments + part
			as logic! only + 1
			as logic! case-arg + 1
			as logic! same-arg + 1
			as logic! any-arg + 1
			as red-string!  stack/arguments + with-arg
			as red-integer! stack/arguments + skip
			as logic! last + 1
			as logic! reverse + 1
			as logic! tail + 1
			as logic! match + 1
	]
		
	find: func [
		series   [red-series!]
		value    [red-value!]
		part	 [red-value!]
		only?	 [logic!]
		case?	 [logic!]
		same?	 [logic!]
		any?	 [logic!]
		with-arg [red-string!]
		skip	 [red-integer!]
		last?	 [logic!]
		reverse? [logic!]
		tail?	 [logic!]
		match?	 [logic!]
		return:  [red-value!]
		/local
			action-find
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/find"]]
	
		action-find: as function! [
			series   [red-series!]
			value    [red-value!]
			part	 [red-value!]
			only?	 [logic!]
			case?	 [logic!]
			same?	 [logic!]
			any?	 [logic!]
			with-arg [red-string!]
			skip	 [red-integer!]
			last?	 [logic!]
			reverse? [logic!]
			tail?	 [logic!]
			match?	 [logic!]
			return:  [red-value!]
		] get-action-ptr as red-value! series ACT_FIND
			
		action-find series value part only? case? same? any? with-arg skip last? reverse? tail? match?
	]
	
	head*: func [
		return:	[red-value!]
		/local
			action-head
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/head"]]

		action-head: as function! [
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr* ACT_HEAD
		action-head
	]
	
	head?*: func [
		return:	[red-value!]
		/local
			action-head?
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/head?"]]

		action-head?: as function! [
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr* ACT_HEAD?
		action-head?
	]
	
	index?*: func [
		return:	[red-value!]
		/local
			action-index?
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/index?"]]

		action-index?: as function! [
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr* ACT_INDEX?
		action-index?
	]

	insert*: func [
		part  [integer!]
		only  [integer!]
		dup   [integer!]
		/local
			ser ser1 ser2 [red-series!]
			part-arg  [red-value!]
			int		  [red-integer!]
			cnt	p0 type [integer!]
	][
		ser: as red-series! stack/arguments
		if TYPE_OF(ser) <> TYPE_PORT [NORMALIZE_SERIES_HEAD_ALT(ser)]
		PROCESS_PART_DUP_OPTIONS
		insert
			ser
			stack/arguments + 1
			part
			as logic! only + 1
			cnt
			no
	]
	
	insert: func [
		series  [red-series!]
		value   [red-value!]
		part	[integer!]
		only?	[logic!]
		cnt		[integer!]
		append? [logic!]
		return:	[red-value!]
		/local
			action-insert
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/insert"]]

		action-insert: as function! [
			series  [red-series!]
			value   [red-value!]
			part	[integer!]
			only?	[logic!]
			cnt		[integer!]
			append? [logic!]
			return:	[red-value!]						;-- series after insertion position
		] get-action-ptr as red-value! series ACT_INSERT
		
		action-insert series value part only? cnt append?
	]
	
	length?*: func [
		return:	[red-integer!]
		/local
			int	  [red-integer!]
			value [integer!]
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/length?"]]

		int: as red-integer! stack/arguments
		value: length? stack/arguments					;-- must be set before slot is modified
		either value = -1 [
			none/push-last
		][
			int/value:  value
			int/header: TYPE_INTEGER
		]
		int
	]
	
	length?: func [
		value	[red-value!]
		return: [integer!]
		/local
			action-length?
	][
		action-length?: as function! [
			value	[red-value!]
			return:	[integer!]							;-- length of series
		] get-action-ptr value ACT_LENGTH?
		
		action-length? value
	]
	
	move*: func [
		part	[integer!]
		return:	[red-value!]
	][
		stack/set-last move
			as red-series!  stack/arguments
			as red-series!  stack/arguments + 1
			as red-integer! stack/arguments + part
	]
	
	move: func [
		origin  [red-series!]
		target  [red-series!]
		part	[red-integer!]
		return:	[red-value!]
		/local
			action-move
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/move"]]

		action-move: as function! [
			origin  [red-series!]
			target  [red-series!]
			part	[red-integer!]
			return:	[red-value!]						;-- next value from series
		] get-action-ptr as red-value! origin ACT_MOVE
		
		action-move origin target part
	]
	
	next*: func [
		return:	[red-value!]
		/local
			action-next
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/next"]]

		action-next: as function! [
			return:	[red-value!]						;-- next value from series
		] get-action-ptr* ACT_NEXT
		action-next
	]
	
	pick*: func [
		return:	 [red-value!]
	][
		stack/set-last pick
			as red-series! stack/arguments
			get-index-argument
			stack/arguments + 1
	]
	
	pick: func [
		series	[red-series!]
		index	[integer!]
		boxed	[red-value!]							;-- boxed index value
		return:	[red-value!]
		/local
			action-pick
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/pick"]]

		action-pick: as function! [
			series	[red-series!]
			index	[integer!]
			boxed	[red-value!]						;-- boxed index value
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr as red-value! series ACT_PICK
		
		action-pick series index boxed
	]
	
	poke*: func [
		return:	[red-value!]
	][	
		poke
			as red-series! stack/arguments
			get-index-argument
			stack/arguments + 2
			stack/arguments + 1

		stack/set-last stack/arguments + 2				;@@ inline that above
	]

	pick-int*: func [									;-- fused `base/<int-literal>` GET path: frameless block fast path + pick fallback
		base	[red-value!]						;-- resolved path base (a value-slot pointer)
		idx		[integer!]							;-- 1-based integer selector
		sym		[red-word!]							;-- head symbol for the fallback frame's traceback
		return:	[red-value!]
		/local
			blk	 [red-block!]
			s	 [series!]
			pos	 [integer!]
			cell [red-value!]
	][
		either TYPE_OF(base) = TYPE_BLOCK [			;-- fast path: block + integer index (no frame, no dispatch, no alloc)
			blk:  as red-block! base
			s:    GET_BUFFER(blk)
			either all [							;-- 1 <= idx <= remaining length (pick semantics), checked
				idx >= 1							;-- on the integers: a scaled pointer can wrap
				idx <= ((as-integer (s/tail - s/offset)) >> 4 - blk/head)
			][
				pos:  blk/head + idx - 1
				cell: s/offset + pos
				stack/push cell						;-- in range: copy element cell to stack top
			][
				none/push							;-- out of range -> none
			]
		][											;-- fallback: exact eval-path semantics (strings/vectors index, maps key-lookup, objects, errors)
			stack/mark-native sym
			stack/push base
			integer/push idx
			eval-path* no
			stack/unwind
			stack/get-top
		]
	]

	read1*: func [										;-- fused single-arg read-only action: frameless block fast path + framed fallback
		val		[red-value!]						;-- resolved operand (series candidate)
		op		[integer!]							;-- 1=length? 2=index? 3=head? 4=tail? 5=next 6=back 7=head 8=tail (matches compiler's readonly-actions)
		sym		[red-word!]							;-- action symbol, for the fallback frame's traceback
		return:	[red-value!]
		/local
			blk	 [red-block!]
			b	 [red-block!]
			n	 [integer!]
			h	 [integer!]
			cell [red-value!]
	][
		either TYPE_OF(val) = TYPE_BLOCK [			;-- frameless block fast path (no frame, no action-table dispatch)
			blk: as red-block! val
			n: block/rs-length? blk					;-- remaining from head (can be negative for past-end indexes)
			switch op [
				1 [if n < 0 [n: 0]  integer/push n]		;-- length? (clamp past-end head, matches action)
				2 [integer/push blk/head + 1]			;-- index?
				3 [logic/push blk/head = 0]				;-- head?
				4 [logic/push n <= 0]					;-- tail? (true at or past end; clamped)
				5 [cell: stack/push val  if n > 0 [b: as red-block! cell  b/head: blk/head + 1]]	;-- next (advance only if remaining > 0)
				6 [cell: stack/push val  b: as red-block! cell  h: blk/head - 1  if h < 0 [h: 0]  b/head: h]	;-- back (head-1, clamp 0)
				7 [cell: stack/push val  b: as red-block! cell  b/head: 0]		;-- head
				8 [cell: stack/push val  b: as red-block! cell  b/head: n + blk/head]	;-- tail (head := total length)
			]
		][											;-- fallback: exact framed action (strings/other series/non-series errors)
			stack/mark-native sym
			stack/push val
			switch op [
				1 [length?*]
				2 [index?*]
				3 [head?*]
				4 [tail?*]
				5 [next*]
				6 [back*]
				7 [head*]
				8 [tail*]
			]
			stack/unwind
		]
		stack/get-top								;-- result on stack top in both paths
	]


	poke: func [
		series	[red-series!]
		index	[integer!]								;-- unboxed value
		data	[red-value!]
		boxed	[red-value!]							;-- boxed index value
		/local
			action-poke
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/poke"]]

		action-poke: as function! [
			series	[red-series!]
			index	[integer!]
			data	[red-value!]
			boxed	[red-value!]
			return:	[red-value!]						;-- data argument passed as result
		] get-action-ptr as red-value! series ACT_POKE
		
		action-poke series index data boxed
	]
	
	put*: func [
		case? [integer!]
	][	
		stack/set-last put
			stack/arguments
			stack/arguments + 1
			stack/arguments + 2
			case? <> -1
	]

	put: func [
		series	[red-value!]
		key		[red-value!]
		value	[red-value!]
		case?	[logic!]
		return:	[red-value!]
		/local
			action-put
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/put"]]

		action-put: as function! [
			series	[red-value!]
			key		[red-value!]
			value	[red-value!]
			case?	[logic!]
			return:	[red-value!]						;-- value argument passed as result
		] get-action-ptr as red-value! series ACT_PUT

		action-put series key value case?
	]
	
	remove*: func [
		part [integer!]
		key  [integer!]
		/local
			part-arg [red-value!]
	][
		part-arg: either part < 0 [null][stack/arguments + part]
		remove as red-series! stack/arguments part-arg stack/arguments + key
	]
	
	remove: func [
		series  [red-series!]
		part	[red-value!]
		key		[red-value!]
		return:	[red-value!]
		/local
			action-remove
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/remove"]]
		
		action-remove: as function! [
			series	[red-series!]
			part	[red-value!]
			key		[red-value!]
			return:	[red-value!]
		] get-action-ptr as red-value! series ACT_REMOVE
		
		action-remove series part key
	]

	reverse*: func [
		part [integer!]
		skip [integer!]
	][
		reverse
			as red-series! stack/arguments
			stack/arguments + part
			stack/arguments + skip
	]

	reverse: func [
		series  [red-series!]
		part	[red-value!]
		skip    [red-value!]
		return:	[red-value!]
		/local
			action-reverse
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/reverse"]]

		action-reverse: as function! [
			series	[red-series!]
			part	[red-value!]
			skip    [red-value!]
			return:	[red-value!]
		] get-action-ptr as red-value! series ACT_REVERSE

		action-reverse series part skip
	]
	
	select*: func [
		part	 [integer!]
		only	 [integer!]
		case-arg [integer!]
		same-arg [integer!]
		any-arg  [integer!]
		with-arg [integer!]
		skip	 [integer!]
		last	 [integer!]
		reverse	 [integer!]
	][
		; assert ANY-SERIES?(TYPE_OF(stack/arguments))
		stack/set-last select
			as red-series! stack/arguments
			stack/arguments + 1
			stack/arguments + part
			as logic! only + 1
			as logic! case-arg + 1
			as logic! same-arg + 1
			as logic! any-arg + 1
			as red-string!  stack/arguments + with-arg
			as red-integer! stack/arguments + skip
			as logic! last + 1
			as logic! reverse + 1
	]

	select: func [
		series   [red-series!]
		value    [red-value!]
		part	 [red-value!]
		only?	 [logic!]
		case?	 [logic!]
		same?	 [logic!]
		any?	 [logic!]
		with-arg [red-string!]
		skip	 [red-integer!]
		last?	 [logic!]
		reverse? [logic!]
		return:  [red-value!]
		/local
			action-select
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/select"]]

		action-select: as function! [
			series   [red-series!]
			value    [red-value!]
			part	 [red-value!]
			only?	 [logic!]
			case?	 [logic!]
			same?	 [logic!]
			any?	 [logic!]
			with-arg [red-string!]
			skip	 [red-integer!]
			last?	 [logic!]
			reverse? [logic!]
			return:  [red-value!]
		] get-action-ptr as red-value! series ACT_SELECT

		action-select series value part only? case? same? any? with-arg skip last? reverse?
	]
	
	sort*: func [
		case-arg [integer!]
		skip-arg [integer!]
		compare  [integer!]
		part	 [integer!]
		all-arg  [integer!]
		reverse	 [integer!]
		stable	 [integer!]
	][
		; assert ANY-SERIES?(TYPE_OF(stack/arguments))
		stack/set-last sort
			as red-series!   stack/arguments
			as logic!		 case-arg + 1
			as red-integer!  stack/arguments + skip-arg
			as red-function! stack/arguments + compare
			stack/arguments + part
			as logic! all-arg + 1
			as logic! reverse + 1
			as logic! stable + 1
	]

	sort: func [
		series   [red-series!]
		case?    [logic!]
		skip	 [red-integer!]
		compare	 [red-function!]
		part	 [red-value!]
		all?	 [logic!]
		reverse? [logic!]
		stable?  [logic!]
		return:  [red-value!]
		/local
			action-sort
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/sort"]]

		action-sort: as function! [
			series   [red-series!]
			case?    [logic!]
			skip	 [red-integer!]
			compare	 [red-function!]
			part	 [red-value!]
			all?	 [logic!]
			reverse? [logic!]
			stable?  [logic!]
			return:  [red-value!]
		] get-action-ptr as red-value! series ACT_SORT

		action-sort series case? skip compare part all? reverse? stable?
	]

	skip*: func [
		return:	[red-value!]
		/local
			action-skip
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/skip"]]

		action-skip: as function! [
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr* ACT_SKIP
		action-skip
	]
	
	swap*: func [
		return: [red-series!]
	][
		swap
			as red-series! stack/arguments
			as red-series! stack/arguments + 1
	]

	swap: func [
		series1 [red-series!]
		series2	[red-series!]
		return:	[red-series!]
		/local
			action-swap
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/swap"]]

		action-swap: as function! [
			series1	[red-series!]
			series2	[red-series!]
			return:	[red-series!]
		] get-action-ptr as red-value! series1 ACT_SWAP

		action-swap series1 series2
	]
	
	tail*: func [
		return:	[red-value!]
		/local
			action-tail
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/tail"]]

		action-tail: as function! [
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr* ACT_TAIL
		action-tail
	]
	
	tail?*: func [
		return:	[red-value!]
		/local
			action-tail?
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/tail?"]]

		action-tail?: as function! [
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr* ACT_TAIL?
		action-tail?
	]

	take*: func [
		part	[integer!]
		deep	[integer!]
		last	[integer!]
		return:	[red-value!]
	][
		stack/set-last take
			as red-series! stack/arguments
			stack/arguments + part
			as logic! deep + 1
			as logic! last + 1
	]

	take: func [
		series  [red-series!]
		part	[red-value!]
		deep?	[logic!]
		last?	[logic!]
		return:	[red-value!]
		/local
			action-take
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/take"]]

		action-take: as function! [
			series  [red-series!]
			part	[red-value!]
			deep?	[logic!]
			last?	[logic!]
			return: [red-value!]
		] get-action-ptr as red-value! series ACT_TAKE

		action-take series part deep? last?
	]

	trim*: func [
		head	[integer!]
		tail	[integer!]
		auto	[integer!]
		lines	[integer!]
		_all	[integer!]
		with-arg [integer!]
		return:	[red-series!]
	][
		trim
			as red-series! stack/arguments
			as logic! head  + 1
			as logic! tail  + 1
			as logic! auto  + 1
			as logic! lines + 1
			as logic! _all  + 1
			stack/arguments + with-arg
	]

	trim: func [
		series  [red-series!]
		head?	[logic!]
		tail?	[logic!]
		auto?	[logic!]
		lines?	[logic!]
		all?	[logic!]
		with-arg [red-value!]
		return:	[red-series!]
		/local
			action-trim
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/trim"]]

		action-trim: as function! [
			series  [red-series!]
			head?	[logic!]
			tail?	[logic!]
			auto?	[logic!]
			lines?	[logic!]
			all?	[logic!]
			with-arg [red-value!]
			return:	[red-series!]
		] get-action-ptr as red-value! series ACT_TRIM

		action-trim series head? tail? auto? lines? all? with-arg
	]

	create*: func [
		return:	[red-value!]
	][
		stack/set-last create stack/arguments
	]
	
	create: func [
		spec	[red-value!]
		return: [red-value!]
		/local
			action-create
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/create"]]

		action-create: as function! [
			spec	[red-value!]
			return: [red-value!]
		] get-action-ptr spec ACT_CREATE

		action-create spec
	]
	
	close*: func [
		return:	[red-value!]
	][
		stack/set-last close stack/arguments
	]

	close: func [
		port	[red-value!]
		return: [red-value!]
		/local
			action-close
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/close"]]

		action-close: as function! [
			port	[red-value!]
			return: [red-value!]
		] get-action-ptr port ACT_CLOSE

		action-close port
	]
	
	delete*: func [
		return:	[red-value!]
	][
		stack/set-last delete stack/arguments
	]
	
	delete: func [
		file	[red-value!]
		return: [red-value!]
		/local
			action-delete
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/delete"]]

		action-delete: as function! [
			file	[red-value!]
			return: [red-value!]
		] get-action-ptr file ACT_DELETE

		action-delete file
	]

	open*: func [
		new   [integer!]
		read  [integer!]
		write [integer!]
		seek  [integer!]
		allow [integer!]
	][
		stack/set-last open
			stack/arguments
			new   <> -1
			read  <> -1
			write <> -1
			seek  <> -1
			stack/arguments + allow
	]
	
	open: func [
		spec	[red-value!]
		new?	[logic!]
		read?	[logic!]
		write?	[logic!]
		seek?	[logic!]
		allow	[red-value!]
		return: [red-value!]
		/local
			action-open
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/open"]]

		action-open: as function! [
			spec	[red-value!]
			new?	[logic!]
			read?	[logic!]
			write?	[logic!]
			seek?	[logic!]
			allow	[red-value!]
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr spec ACT_OPEN

		action-open spec new? read? write? seek? allow
	]
	
	open?*: func [][
		stack/set-last open? stack/arguments
	]

	open?: func [
		port	[red-value!]
		return:	[red-value!]
		/local
			action-open?
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/open?"]]

		action-open?: as function! [
			port	[red-value!]
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr port ACT_OPEN?

		action-open? port
	]

	query*: func [][
		stack/set-last query stack/arguments
	]

	query: func [
		target  [red-value!]
		return:	[red-value!]
		/local
			action-query
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/query"]]

		action-query: as function! [
			target  [red-value!]
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr target ACT_QUERY

		action-query target
	]

	read*: func [
		part	[integer!]
		seek	[integer!]
		binary? [integer!]
		lines?	[integer!]
		info?	[integer!]
		as-arg	[integer!]
		return:	[red-value!]
	][
		stack/set-last read
			stack/arguments
			stack/arguments + part
			stack/arguments + seek
			binary? <> -1
			lines? <> -1
			info? <> -1
			stack/arguments + as-arg
	]

	read: func [
		src		[red-value!]
		part	[red-value!]
		seek	[red-value!]
		binary? [logic!]
		lines?	[logic!]
		info?	[logic!]
		as-arg	[red-value!]
		return: [red-value!]
		/local
			action-read
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/read"]]

		action-read: as function! [
			src		[red-value!]
			part	[red-value!]
			seek	[red-value!]
			binary? [logic!]
			lines?	[logic!]
			info?	[logic!]
			as-arg	[red-value!]
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr src ACT_READ

		action-read src part seek binary? lines? info? as-arg
	]

	rename*: func [
		return:	[red-value!]
	][
		stack/set-last rename stack/arguments stack/arguments + 1
	]

	rename: func [
		from	[red-value!]
		to		[red-value!]
		return: [red-value!]
		/local
			action-rename
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/rename"]]

		action-rename: as function! [
			from	[red-value!]
			to		[red-value!]
			return: [red-value!]
		] get-action-ptr from ACT_RENAME

		action-rename from to
	]
	
	update*: func [
		return:	[red-value!]
	][
		stack/set-last update stack/arguments
	]

	update: func [
		port	[red-value!]
		return: [red-value!]
		/local
			action-update
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/update"]]

		action-update: as function! [
			port	[red-value!]
			return: [red-value!]
		] get-action-ptr port ACT_UPDATE

		action-update port
	]

	write*: func [
		binary? [integer!]
		lines?	[integer!]
		info?	[integer!]
		append? [integer!]
		part	[integer!]
		seek	[integer!]
		allow	[integer!]
		as-arg	[integer!]
		return:	[red-value!]
	][
		stack/set-last write
			stack/arguments
			stack/arguments + 1
			binary? <> -1
			lines? <> -1
			info? <> -1
			append? <> -1
			stack/arguments + part
			stack/arguments + seek
			stack/arguments + allow
			stack/arguments + as-arg
	]

	write: func [
		src		[red-value!]
		data	[red-value!]
		binary? [logic!]
		lines?	[logic!]
		info?	[logic!]
		append? [logic!]
		part	[red-value!]
		seek	[red-value!]
		allow	[red-value!]
		as-arg	[red-value!]
		return: [red-value!]
		/local
			action-write
	][
		#if debug? = yes [if verbose > 0 [print-line "actions/write"]]

		action-write: as function! [
			src		[red-value!]
			data	[red-value!]
			binary? [logic!]
			lines?	[logic!]
			info?	[logic!]
			append? [logic!]
			part	[red-value!]
			seek	[red-value!]
			allow	[red-value!]
			as-arg	[red-value!]
			return:	[red-value!]						;-- picked value from series
		] get-action-ptr src ACT_WRITE

		action-write src data binary? lines? info? append? part seek allow as-arg
	]
	
	
	init: does [
		table: as int-ptr! allocate ACTIONS_NB * size? integer!
		
		register [
			;-- General actions --
			:make*
			:random*
			:reflect*
			:to*
			:form*
			:mold*
			:eval-path*
			null			;set-path
			:compare
			;-- Scalar actions --
			:absolute*
			:add*
			:divide*
			:multiply*
			:negate*
			:power*
			:remainder*
			:round*
			:subtract*
			:even?*
			:odd?*
			;-- Bitwise actions --
			:and~*
			:complement*
			:or~*
			:xor~*
			;-- Series actions --
			:append*
			:at*
			:back*
			:change*
			:clear*
			:copy*
			:find*
			:head*
			:head?*
			:index?*
			:insert*
			:length?*
			:move*
			:next*
			:pick*
			:poke*
			:put*
			:remove*
			:reverse*
			:select*
			:sort*
			:skip*
			:swap*
			:tail*
			:tail?*
			:take*
			:trim*
			;-- I/O actions --
			:create*
			:close*
			:delete*
			:modify*
			:open*
			:open?*
			:query*
			:read*
			:rename*
			:update*
			:write*
		]
	]
]