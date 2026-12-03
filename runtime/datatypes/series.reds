Red/System [
	Title:   "Series! datatype runtime functions"
	Author:  "Nenad Rakocevic, Qingtian Xie"
	File: 	 %series.reds
	Tabs:	 4
	Rights:  "Copyright (C) 2015-2018 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

_series: context [
	verbose: 0
	take-buffer: as node! 0
	
	rs-tail?: func [
		ser		[red-series!]
		return: [logic!]
		/local
			s	   [series!]
			offset [integer!]
	][
		s: GET_BUFFER(ser)
		offset: ser/head << (log-b GET_UNIT(s))
		(as byte-ptr! s/offset) + offset >= as byte-ptr! s/tail
	]
	
	rs-tail: func [
		ser		[red-series!]
		return:	[integer!]
		/local
			s	[series!]
	][
		s: GET_BUFFER(ser)
		(as-integer s/tail - s/offset) >> (log-b GET_UNIT(s))
	]

	rs-skip: func [
		ser 	[red-series!]
		len		[integer!]
		return: [logic!]
		/local
			s	   [series!]
			offset [integer!]
	][
		assert len >= 0
		s: GET_BUFFER(ser)
		offset: ser/head + len << (log-b GET_UNIT(s))

		if (as byte-ptr! s/offset) + offset <= as byte-ptr! s/tail [
			ser/head: ser/head + len
		]
		(as byte-ptr! s/offset) + offset >= as byte-ptr! s/tail
	]

	get-position: func [
		base	   [integer!]
		return:	   [integer!]
		/local
			ser	   [red-series!]
			index  [red-integer!]
			s	   [series!]
			offset [integer!]
			width  [integer!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/get-position"]]

		ser: as red-series! stack/arguments
		index: as red-integer! ser + 1
		if TYPE_OF(index) <> TYPE_INTEGER [fire [TO_ERROR(script invalid-arg) index]]

		s: GET_BUFFER(ser)

		if all [base = 1 index/value <= 0][base: base - 1]
		offset: ser/head + index/value - base			;-- index is one-based
		if negative? offset [offset: 0]
		width: (as-integer s/tail - s/offset) >> (log-b GET_UNIT(s))
		if offset > width [offset: width]
		offset
	]

	get-length: func [
		ser		   [red-series!]
		absolute?  [logic!]
		return:	   [integer!]
		/local
			s	   [series!]
			offset [integer!]
			width  [integer!]
	][
		s: GET_BUFFER(ser)
		offset: either absolute? [0][ser/head]
		if negative? offset [offset: 0]					;-- @@ beware of symbol/index leaking here...
		width: (as-integer s/tail - s/offset) >> (log-b GET_UNIT(s))
		either offset > width [ser/head: width 0][width - offset] ;-- past-end index adjustment
	]

	;-- Actions --

	random: func [
		ser		[red-series!]
		seed?	[logic!]
		secure? [logic!]
		only?   [logic!]
		return: [red-value!]
		/local
			int	 [red-integer!]
			char [red-char!]
			vec  [red-vector!]
			s	 [series!]
			size [integer!]
			unit [integer!]
			len	 [integer!]
			val  [red-value! value]						;-- used for swapping values, GC-safe.
			temp [byte-ptr!]
			idx	 [byte-ptr!]
			head [byte-ptr!]
			chk? [logic!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/random"]]

		either seed? [
			s: GET_BUFFER(ser)
			_random/srand murmur3-x86-32
				(as byte-ptr! s/offset) + ser/head
				(as-integer s/tail - s/offset) - ser/head
			ser/header: TYPE_UNSET
		][
			s: GET_BUFFER(ser)
			unit: GET_UNIT(s)
			size: (as-integer s/tail - s/offset) >> (log-b unit) - ser/head
			chk?: ownership/check as red-value! ser words/_random null ser/head size
			s: GET_BUFFER(ser)							;-- the owner's handler may have changed it
			unit: GET_UNIT(s)
			head: (as byte-ptr! s/offset) + (ser/head << (log-b unit))
			size: (as-integer s/tail - s/offset) >> (log-b unit) - ser/head
			if negative? size [size: 0]

			either only? [
				either positive? size [
					idx: head + ((-1 + _random/int-uniform-distr secure? size) << (log-b unit))
					switch TYPE_OF(ser) [
						TYPE_BLOCK
						TYPE_HASH
						TYPE_PAREN [
							copy-cell as cell! idx as cell! ser
						]
						TYPE_VECTOR [
							vec: as red-vector! ser
							copy-cell vector/get-value idx unit vec/type as cell! ser
						]
						TYPE_BINARY [
							int: as red-integer! ser
							int/header: TYPE_INTEGER
							int/value: string/get-char idx unit
						]
						default [								;@@ ANY-STRING!
							char: as red-char! ser
							char/header: TYPE_CHAR
							char/value: string/get-char idx unit
						]
					]
				][
					ser/header: TYPE_NONE
				]
			][
				len: size
				temp: as byte-ptr! val
				while [size > 0][
					idx: head + ((-1 + _random/int-uniform-distr secure? size) << (log-b unit))
					if idx <> head [
						copy-memory temp head unit
						copy-memory head idx unit
						copy-memory idx temp unit
					]
					head: head + unit
					size: size - 1
				]
				if chk? [ownership/check as red-value! ser words/_randomized null ser/head len]
			]
		]
		as red-value! ser
	]
	
	reflect: func [
		ser		[red-series!]
		field	[integer!]
		return:	[red-value!]
		/local
			obj [red-object!]
			res [red-value!]
	][
		case [
			field = words/owned [
				obj: ownership/owned? ser/node
				res: as red-value! either null? obj [none-value][obj]
			]
			true [
				--NOT_IMPLEMENTED--						;@@ raise error
			]
		]
		stack/set-last res
	]

	;--- Property reading actions ---

	head?: func [
		return:	  [red-value!]
		/local
			ser	  [red-series!]
			state [red-logic!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/head?"]]

		ser:   as red-series! stack/arguments
		state: as red-logic! ser

		state/header: TYPE_LOGIC
		state/value:  zero? ser/head
		as red-value! state
	]

	tail?: func [
		return:	  [red-value!]
		/local
			ser	  [red-series!]
			state [red-logic!]
			s	  [series!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/tail?"]]

		ser:   as red-series! stack/arguments
		state: as red-logic! ser

		s: GET_BUFFER(ser)

		state/header: TYPE_LOGIC
		state/value:  (as byte-ptr! s/offset) + (ser/head << (log-b GET_UNIT(s))) >= as byte-ptr! s/tail
		as red-value! state
	]

	index?: func [
		return:	  [red-value!]
		/local
			ser	  [red-series!]
			index [red-integer!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/index?"]]

		ser:   as red-series! stack/arguments
		index: as red-integer! ser

		index/header: TYPE_INTEGER
		index/value:  ser/head + 1
		as red-value! index
	]

	length?: func [
		ser		[red-series!]
		return: [integer!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/length?"]]

		get-length ser no
	]

	;--- Navigation actions ---

	at: func [
		return:	[red-value!]
		/local
			ser	[red-series!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/at"]]

		ser: as red-series! stack/arguments
		ser/head: get-position 1
		as red-value! ser
	]

	back: func [
		return:	[red-value!]
		/local
			ser	[red-series!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/back"]]
		
		ser: as red-series! stack/arguments
		if ser/head >= 1 [ser/head: ser/head - 1]
		as red-value! ser
	]

	next: func [
		return:	[red-value!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/next"]]

		rs-skip as red-series! stack/arguments 1
		stack/arguments
	]

	skip: func [
		return:	[red-value!]
		/local
			ser	[red-series!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/skip"]]

		ser: as red-series! stack/arguments
		ser/head: get-position 0
		as red-value! ser
	]

	head: func [
		return:	[red-value!]
		/local
			ser	[red-series!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/head"]]

		ser: as red-series! stack/arguments
		ser/head: 0
		as red-value! ser
	]

	tail: func [
		return:	[red-value!]
		/local
			ser	[red-series!]
			s	[series!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/tail"]]

		ser: as red-series! stack/arguments
		s: GET_BUFFER(ser)
		ser/head: (as-integer s/tail - s/offset) >> (log-b GET_UNIT(s))
		as red-value! ser
	]

	;--- Reading actions ---

	pick: func [
		ser		[red-series!]
		index	[integer!]
		boxed	[red-value!]
		return:	[red-value!]
		/local
			char   [red-char!]
			vec    [red-vector!]
			s	   [series!]
			offset [integer!]
			unit   [integer!]
			p1	   [byte-ptr!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/pick"]]

		s: GET_BUFFER(ser)
		unit: GET_UNIT(s)

		offset: ser/head + index - 1					;-- index is one-based
		if negative? index [offset: offset + 1]

		either any [
			zero? index
			offset < 0
			offset >= ((as-integer s/tail - s/offset) >> (log-b unit))
		][
			none-value
		][
			p1: (as byte-ptr! s/offset) + (offset << (log-b unit))
			switch TYPE_OF(ser) [
				TYPE_BLOCK								;@@ any-block?
				TYPE_HASH
				TYPE_MAP
				TYPE_PAREN
				TYPE_PATH
				TYPE_GET_PATH
				TYPE_SET_PATH
				TYPE_LIT_PATH [s/offset + offset]
				TYPE_VECTOR [
					vec: as red-vector! ser
					vector/get-value p1 unit vec/type
				]
				TYPE_BINARY [integer/push as-integer p1/value]
				default [								;@@ ANY-STRING!
					char: as red-char! stack/push*
					char/header: TYPE_CHAR
					char/value:  string/get-char p1 unit
					as red-value! char
				]
			]
		]
	]

	;--- Modifying actions ---
	
	move: func [
		origin   [red-series!]
		target   [red-series!]
		part-arg [red-value!]
		return:	 [red-value!]
		/local
			s	  [series!]
			s2	  [series!]
			part  [integer!]
			limit [integer!]
			items [integer!]
			unit  [integer!]
			unit2 [integer!]
			size  [integer!]
			index [integer!]
			type1 [integer!]
			type2 [integer!]
			src   [byte-ptr!]
			tail  [byte-ptr!]
			dst   [byte-ptr!]
			end	  [byte-ptr!]
			temp  [byte-ptr!]
			int	  [red-integer!]
			hash  [red-hash!]
			cell  [red-value!]
			err	  [integer!]
	][
		type2: TYPE_OF(target)
		unless ANY_SERIES?(type2) [ERR_EXPECT_ARGUMENT(type2 1)]	;-- only origin's type is checked by the dispatch

		s:    GET_BUFFER(origin)
		unit: GET_UNIT(s)
		src: (as byte-ptr! s/offset) + (origin/head << (log-b unit))
		tail: as byte-ptr! s/tail
		if src = tail [return as red-value! target]
		
		part: unit
		items: 1

		if OPTION?(part-arg) [
			int: as red-integer! part-arg
			part: int/value
			if part <= 0 [return as red-value! target]	;-- early exit if negative /part index
			limit: (as-integer tail - src) >> log-b unit
			if part > limit [part: limit]
			items: part
			part: part << (log-b unit)
		]
		
		type1: TYPE_OF(origin)
		either origin/node = target/node [				;-- same series case
			dst: (as byte-ptr! s/offset) + (target/head << (log-b unit))
			if all [src <= dst dst < (src + part)][		;-- no move if the target is inside the moved part
				return as red-value! target
			]
			if all [dst > src dst <> tail part > (as-integer tail - dst)][
				return as red-value! origin
			]
			if dst > tail [dst: tail]					;-- avoid overflows if part is too big
			ownership/check as red-value! target words/_move as red-value! origin origin/head items
			s: GET_BUFFER(origin)						;-- the owner's handler may have changed it, its unit too:
			unit: GET_UNIT(s)							;-- the same indexes in the series as it is now
			src: (as byte-ptr! s/offset) + (origin/head << (log-b unit))
			dst: (as byte-ptr! s/offset) + (target/head << (log-b unit))
			tail: as byte-ptr! s/tail
			if src >= tail [return as red-value! target]
			limit: (as-integer tail - src) >> log-b unit
			if items > limit [items: limit]				;-- move only what the handler left
			part: items << (log-b unit)
			if dst > tail [dst: tail]
			if all [src <= dst dst < (src + part)][return as red-value! target]
			if all [dst > src dst <> tail part > (as-integer tail - dst)][return as red-value! origin]

			temp: allocate part							;@@ suboptimal for unit < 16
			copy-memory	temp src part
			either dst > src [							;-- slide in-between elements
				end: src + part
				size: as-integer dst - end
				either dst = tail [
					move-memory src end size
				][
					move-memory src end size + unit		;-- extend size to include target slot
					dst: dst + unit						;-- ensure insertion is done past the provided index
				]
				dst: dst - part							;-- adjust dst after moving items
			][
				move-memory dst + part dst as-integer src - dst 
			]
			copy-memory dst temp part
			free temp

			if type1 = TYPE_HASH [
				hash: as red-hash! origin
				_hashtable/move hash/table target/head origin/head items
			]

			index: (as-integer dst - as byte-ptr! s/offset) >> (log-b unit)	;-- where the values landed
		][												;-- different series case
			if any [
				all [ANY_BLOCK?(type1)  ANY_STRING?(type2)]
				all [ANY_STRING?(type1)	ANY_BLOCK?(type2)]
			][
				fire [TO_ERROR(script move-bad) datatype/push type1 datatype/push type2]
			]
			ownership/check as red-value! origin words/_move as red-value! origin origin/head items	;-- the values leaving; the target gets `moved`
			s: GET_BUFFER(origin)						;-- the owner's handler may have changed it
			unit: GET_UNIT(s)
			src: (as byte-ptr! s/offset) + (origin/head << (log-b unit))
			tail: as byte-ptr! s/tail
			if src > tail [src: tail]					;-- move only what the handler left
			limit: (as-integer tail - src) >> log-b unit
			if items > limit [items: limit]
			part: items << (log-b unit)
			
			s2:    GET_BUFFER(target)
			unit2: GET_UNIT(s2)
			if unit <> unit2 [
				if any [
					type1 = TYPE_BINARY
					type1 = TYPE_VECTOR
					type2 = TYPE_BINARY
					type2 = TYPE_VECTOR
				][
					fire [TO_ERROR(script move-bad) datatype/push type1 datatype/push type2]
				]
				string/move-chars as red-string! origin as red-string! target part
				ownership/check as red-value! target words/_moved null target/head items
				ownership/check as red-value! origin words/_moved null origin/head 0
				return as red-value! target
			]
			;-- make enough space in target
			size: as-integer (as byte-ptr! s2/tail) + part - as byte-ptr! s2/offset
			if size > s2/size [s2: expand-series s2 size * 2]
			dst: (as byte-ptr! s2/offset) + (target/head << (log-b unit))
			
			;-- slide target series to right from insertion position
			move-memory dst + part dst as-integer (as byte-ptr! s2/tail) - dst
			s2/tail: as cell! (as byte-ptr! s2/tail) + part
			
			;-- copy elements from source to target
			copy-memory dst src part
			
			;-- collapse source series over copied elements
			move-memory src src + part as-integer tail - (src + part)
			s/tail: as cell! tail - part

			if all [type1 = TYPE_HASH items > 0][
				hash: as red-hash! origin
				part: (as-integer s/tail - s/offset) >> 4 - hash/head
				if HASH_TABLE_ERR_REHASH = _hashtable/refresh hash/table 0 - items hash/head + items part yes [
					_hashtable/rehash hash/table get-length origin yes
				]
			]
			if type2 = TYPE_HASH [
				hash: as red-hash! target
				part: (as-integer s2/tail - dst) >> 4 - items
				either HASH_TABLE_ERR_REHASH = _hashtable/refresh hash/table items hash/head part yes [
					_hashtable/rehash hash/table get-length target yes	;-- indexes the moved values too
				][
					cell: as red-value! dst
					err: 0
					loop items [
						_hashtable/put-err hash/table cell :err
						if err = HASH_TABLE_ERR_REBUILT [break]	;-- the rehash indexed the remaining values
						cell: cell + 1
					]
				]
			]
			index: target/head
		]
		ownership/check as red-value! target words/_moved null index items
		if origin/node <> target/node [ownership/check as red-value! origin words/_moved null origin/head 0]	;-- its values left, after the target took them
		as red-value! target
	]
	
	clear: func [
		ser		[red-series!]
		return:	[red-value!]
		/local
			s	 [series!]
			size [integer!]
			hash [red-hash!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/clear"]]

		s: GET_BUFFER(ser)
		size: (as-integer s/tail - s/offset) >> (log-b GET_UNIT(s)) - ser/head

		if size <= 0 [return as red-value! ser]    ;-- early exit if nothing to clear

		ownership/check as red-value! ser words/_clear null ser/head size
		s: GET_BUFFER(ser)								;-- the owner's handler may have changed it
		size: (as-integer s/tail - s/offset) >> (log-b GET_UNIT(s)) - ser/head
		if all [size > 0 TYPE_OF(ser) = TYPE_HASH][
			hash: as red-hash! ser
			_hashtable/clear hash/table ser/head size
		]
		if size > 0 [s/tail: as cell! (as byte-ptr! s/offset) + (ser/head << (log-b GET_UNIT(s)))]
		ownership/check as red-value! ser words/_cleared null ser/head 0
		as red-value! ser
	]

	poke: func [
		ser		[red-series!]
		index	[integer!]
		data	[red-value!]
		boxed	[red-value!]
		return:	[red-value!]
		/local
			s	   [series!]
			offset [integer!]
			pos	   [byte-ptr!]
			unit   [integer!]
			char   [red-char!]
			chk?   [logic!]
			hash   [red-hash!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/poke"]]

		s: GET_BUFFER(ser)
		unit: GET_UNIT(s)

		offset: ser/head + index - 1					;-- index is one-based
		if negative? index [offset: offset + 1]

		either any [
			zero? index
			offset < 0
			offset >= ((as-integer s/tail - s/offset) >> (log-b unit))
		][
			fire [
				TO_ERROR(script out-of-range)
				integer/push index
			]
		][
			chk?: ownership/check as red-value! ser words/_poke data offset 1
			s: GET_BUFFER(ser)							;-- the owner's handler may have changed it
			unit: GET_UNIT(s)
			if offset >= ((as-integer s/tail - s/offset) >> (log-b unit)) [
				fire [TO_ERROR(script out-of-range) integer/push index]
			]
			pos: (as byte-ptr! s/offset) + (offset << (log-b unit))
			switch TYPE_OF(ser) [
				TYPE_HASH [
					copy-cell data s/offset + offset
					hash: as red-hash! ser
					_hashtable/put hash/table s/offset + offset
				]
				TYPE_BLOCK								;@@ any-block?
				TYPE_PAREN
				TYPE_PATH
				TYPE_GET_PATH
				TYPE_SET_PATH
				TYPE_LIT_PATH [
					copy-cell data s/offset + offset
				]
				TYPE_BINARY [binary/set-value pos data]
				TYPE_VECTOR [
					if TYPE_OF(data) <> ser/extra [
						fire [TO_ERROR(script invalid-arg) data]
					]
					vector/set-value pos data unit
				]
				default [								;@@ ANY-STRING!
					char: as red-char! data
					if TYPE_OF(char) <> TYPE_CHAR [
						fire [TO_ERROR(script invalid-arg) char]
					]
					string/poke-char s pos char/value
				]
			]
			if chk? [ownership/check as red-value! ser words/_poked data offset 1]
			stack/set-last data
		]
		data
	]

	remove: func [
		ser	 	 [red-series!]
		part-arg [red-value!]							;-- null if no /part
		key-arg  [red-value!]
		return:	 [red-series!]
		/local
			s		[series!]
			part	[integer!]
			items	[integer!]
			unit	[integer!]
			head	[byte-ptr!]
			tail	[byte-ptr!]
			int		[red-integer!]
			ser2	[red-series!]
			hash	[red-hash!]
	][
		s:    GET_BUFFER(ser)
		unit: GET_UNIT(s)
		items: 1

		if part-arg <> null [
			part: either TYPE_OF(part-arg) = TYPE_INTEGER [
				int: as red-integer! part-arg
				int/value
			][
				ser2: as red-series! part-arg
				unless all [
					TYPE_OF(ser2) = TYPE_OF(ser)		;-- handles ANY-STRING!
					ser2/node = ser/node
				][
					ERR_INVALID_REFINEMENT_ARG(refinements/_part part-arg)
				]
				ser2/head - ser/head
			]
			if part <= 0 [return ser]					;-- early exit if negative /part index
			items: part
		]

		if OPTION?(key-arg) [
			ser: as red-series! actions/find ser key-arg null no yes no no null null no no no no
			if TYPE_OF(ser) = TYPE_NONE [return ser]
			items: items + 1			;-- remove key + value
		]

		head: (as byte-ptr! s/offset) + (ser/head << (log-b unit))
		tail: as byte-ptr! s/tail

		if head >= tail [return ser]						;-- early exit if nothing to remove
		part: (as-integer tail - head) >> (log-b unit)	;-- nb of values up to the tail
		if items > part [items: part]					;-- nb of values removed
		part: items << (log-b unit)

		ownership/check as red-value! ser words/_remove null ser/head items
		s: GET_BUFFER(ser)								;-- the owner's handler may have changed it
		unit: GET_UNIT(s)
		head: (as byte-ptr! s/offset) + (ser/head << (log-b unit))
		tail: as byte-ptr! s/tail
		if head > tail [head: tail]
		part: items << (log-b unit)
		if part > (as-integer tail - head) [part: as-integer tail - head]	;-- remove only what it left
		
		either head + part < tail [
			move-memory
				head
				head + part
				as-integer tail - (head + part)
			s/tail: as red-value! tail - part
		][
			s/tail: as red-value! head
		]
		if TYPE_OF(ser) = TYPE_HASH [
			items: as-integer tail - (head + part)
			part: part >> 4
			hash: as red-hash! ser
			if HASH_TABLE_ERR_REHASH = _hashtable/refresh hash/table 0 - part ser/head + part items >> 4 yes [
				_hashtable/rehash hash/table get-length ser yes
			]
		]
		ownership/check as red-value! ser words/_removed null ser/head 0
		ser
	]

	reverse: func [
		ser	 	 [red-series!]
		part-arg [red-value!]
		skip-arg [red-value!]
		return:	 [red-series!]
		/local
			s		[series!]
			part	[integer!]
			skip	[integer!]
			items	[integer!]
			unit	[integer!]
			one     [integer!]
			head	[byte-ptr!]
			head2	[byte-ptr!]
			tail	[byte-ptr!]
			tail2	[byte-ptr!]
			temp	[byte-ptr!]
			val     [red-value! value]					;-- used for swapping values, GC-safe.
			int		[red-integer!]
			ser2	[red-series!]
			hash?	[logic!]
			hash	[red-hash!]
			table	[node!]
			err		[integer!]
			size	[integer!]
			skip?	[logic!]
			big?    [logic!]
			chk?	[logic!]
	][
		s:    GET_BUFFER(ser)
		unit: GET_UNIT(s)
		one:  unit
		head: (as byte-ptr! s/offset) + (ser/head << (log-b unit))
		tail: as byte-ptr! s/tail
		skip: 1
		part: 0
		
		if head = tail [return ser]						;-- early exit if nothing to reverse
		
		either OPTION?(part-arg) [
			part: either TYPE_OF(part-arg) = TYPE_INTEGER [
				int: as red-integer! part-arg
				int/value
			][
				ser2: as red-series! part-arg
				unless all [
					TYPE_OF(ser2) = TYPE_OF(ser)		;-- handles ANY-STRING!
					ser2/node = ser/node
				][
					ERR_INVALID_REFINEMENT_ARG(refinements/_part part-arg)
				]
				ser2/head - ser/head
			]
			if part <= 0 [return ser]					;-- early exit if negative /part index
			items: part
			part: part << (log-b unit)
		][
			items: get-length ser no
		]
		
		skip?: OPTION?(skip-arg)
		if skip? [
			unless TYPE_OF(skip-arg) = TYPE_INTEGER [ERR_INVALID_REFINEMENT_ARG(refinements/_skip skip-arg)]
			int:  as red-integer! skip-arg
			skip: int/value								;-- 1/2 of series length max
			
			if skip = items [return ser]				;-- early exit if nothing to reverse
			if skip <= 0 [fire [TO_ERROR(script out-of-range) skip-arg]]
			if any [skip > items items % skip <> 0][ERR_INVALID_REFINEMENT_ARG(refinements/_skip skip-arg)]
			
			unit: unit * skip
		]
		
		hash?: TYPE_OF(ser) = TYPE_HASH
		if hash? [
			hash: as red-hash! ser
			table: hash/table
			err: 0
		]
		size: get-length ser no
		if items > size [items: size  part: size << (log-b one)]	;-- nb of values reversed (/skip is checked against /part)
		chk?: ownership/check as red-value! ser words/_reverse null ser/head items
		s: GET_BUFFER(ser)								;-- the owner's handler may have changed it
		one: GET_UNIT(s)
		unit: one * skip
		head: (as byte-ptr! s/offset) + (ser/head << (log-b one))
		tail: as byte-ptr! s/tail
		if positive? part [part: items << (log-b one)]	;-- /part: the values it was told about, at most
		big?: all [skip? skip <> 1]
		if all [positive? part head + part < tail][tail: head + part]
		tail: tail - unit								;-- point to last value or multi-value record
		temp: either big? [allocate unit][as byte-ptr! val]
		while [head < tail][							;-- TODO: optimise it according to unit
			copy-memory temp head unit
			copy-memory head tail unit
			copy-memory tail temp unit
			if hash? [
				assert skip > 0
				assert one = size? cell!
				head2: head
				tail2: tail
				loop skip [								;-- rehash elements in record one-by-one
					_hashtable/delete table as red-value! head2
					_hashtable/delete table as red-value! tail2
					_hashtable/put-err table as red-value! head2 :err
					if err <> HASH_TABLE_ERR_REBUILT [				;-- a rehash indexed both
						_hashtable/put table as red-value! tail2
					]
					
					head2: head2 + one					;-- both from start to end
					tail2: tail2 + one
				]
			]
			head: head + unit
			tail: tail - unit
		]
		if big? [free temp]
		if chk? [ownership/check as red-value! ser words/_reversed null ser/head items]
		ser
	]

	take: func [
		ser	    	[red-series!]
		part-arg	[red-value!]
		deep?		[logic!]
		last?		[logic!]
		return:		[red-value!]
		/local
			int		[red-integer!]
			ser2	[red-series!]
			offset	[byte-ptr!]
			tail	[byte-ptr!]
			s		[series!]
			buffer	[series!]
			node	[node!]
			unit	[integer!]
			part	[integer!]
			bytes	[integer!]
			size	[integer!]
			ty		[integer!]
			hash	[red-hash!]
			part2	[integer!]
			index	[integer!]
			items	[integer!]
			check?	[logic!]
			part?	[logic!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/take"]]

		size: get-length ser no
		if size <= 0 [									;-- early exit if nothing to take
			set-type as cell! ser TYPE_NONE
			return as red-value! ser
		]
		s: GET_BUFFER(ser)
		unit: GET_UNIT(s)
		part: 1
		part2: 1
		part?: OPTION?(part-arg)
		ty: TYPE_OF(ser)

		if part? [
			part: either TYPE_OF(part-arg) = TYPE_INTEGER [
				int: as red-integer! part-arg
				int/value
			][
				ser2: as red-series! part-arg
				unless all [
					TYPE_OF(ser2) = ty					;-- handles ANY-STRING!
					ser2/node = ser/node
				][
					ERR_INVALID_REFINEMENT_ARG(refinements/_part part-arg)
				]
				either ser2/head < ser/head [0][
					either last? [size - (ser2/head - ser/head)][ser2/head - ser/head]
				]
			]
			part2: part
			if negative? part [
				size: ser/head
				part: either last? [1][0 - part]
			]
			if part > size [part: size]
			if zero? part [part: 1]	
		]
		index: ser/head									;-- range of the removed values, for the events
		items: part
		either positive? part2 [
			if last? [index: index + size - part]
		][
			either any [last? part > ser/head][items: 0][index: index - part]
		]
		check?: ownership/check as red-value! ser words/_take null index items
		s: GET_BUFFER(ser)
		unit: GET_UNIT(s)								;-- the owner's handler may have changed it:
		size: get-length ser no							;-- take only what it left
		if all [positive? part2 part > size][part: size]
		if zero? size [									;-- as on entry: nothing from the head = none
			if check? [ownership/check as red-value! ser words/_taken null ser/head 0]
			set-type as cell! ser TYPE_NONE
			return as red-value! ser
		]

		bytes: part << (log-b unit)
		either part? [
			node:	alloc-bytes bytes
			buffer: as series! node/value
			buffer/flags: s/flags						;@@ filter flags?
		][												;-- take 1 element
			if null? take-buffer [take-buffer: alloc-fixed-series 1 16 0]
			node:	take-buffer
			buffer: as series! node/value
			buffer/flags: buffer/flags and flag-unit-mask or unit
		]

		ser2: as red-series! stack/push*
		ser2/header: ty
		ser2/extra:  either any [ty = TYPE_VECTOR ty = TYPE_HASH][ser/extra][0]
		ser2/node:   node
		ser2/head:   0

		offset: (as byte-ptr! s/offset) + (ser/head << log-b unit)
		tail: as byte-ptr! s/tail
		either positive? part2 [
			if last? [
				offset: tail - bytes
				s/tail: as cell! offset
			]
		][
			if any [last? part > ser/head][
				if ty = TYPE_HASH [						;-- own table: ser2/extra is the source's one
					hash: as red-hash! ser2
					hash/table: _hashtable/init 1 as red-block! ser2 HASH_TABLE_HASH 1
				]
				return as red-value! ser2
			]
			offset: offset - bytes
		]
		copy-memory as byte-ptr! buffer/offset offset bytes
		buffer/tail: as cell! (as byte-ptr! buffer/offset) + bytes
		index: (as-integer offset - as byte-ptr! s/offset) >> (log-b unit)	;-- where they were taken, as the handler left the series

		unless last? [
			move-memory
				offset
				offset + bytes
				as-integer tail - offset - bytes
			s/tail: as cell! tail - bytes
		]

		if ty = TYPE_HASH [
			unit: (as-integer offset + bytes - as byte-ptr! s/offset) >> 4	;-- first value after the taken ones
			hash: as red-hash! ser
			if HASH_TABLE_ERR_REHASH = _hashtable/refresh hash/table 0 - part unit (as-integer tail - offset - bytes) >> 4 yes [
				_hashtable/rehash hash/table get-length ser yes
			]
			hash: as red-hash! ser2
			hash/header: TYPE_BLOCK						;-- set to TYPE_BLOCK so we don't mark hash/table
			hash/table: _hashtable/init part as red-block! ser2 HASH_TABLE_HASH 1
			hash/header: TYPE_HASH
		]
		
		if check? [ownership/check as red-value! ser words/_taken null index 0]
		as red-value! ser2
	]

	;--- Misc actions ---

	copy: func [
		ser	    	[red-series!]
		new			[red-series!]
		part-arg	[red-value!]
		deep?		[logic!]
		types		[red-value!]
		return:		[red-series!]
		/local
			int		[red-integer!]
			ser2	[red-series!]
			pair	[red-pair!]
			offset	[integer!]
			s		[series!]
			buffer	[series!]
			node	[node!]
			unit	[integer!]
			part	[integer!]
			type	[integer!]
			flag	[integer!]
			len		[integer!]
	][
		#if debug? = yes [if verbose > 0 [print-line "series/copy"]]

		type: TYPE_OF(ser)
		s: GET_BUFFER(ser)
		unit: GET_UNIT(s)
		flag: ser/header and flag-new-line

		offset: ser/head
		len: (as-integer s/tail - s/offset) >> (log-b unit)
		part: len - offset
		if part < 0 [part: 0]

		if OPTION?(part-arg) [
			part: switch TYPE_OF(part-arg) [
				TYPE_INTEGER [
					int: as red-integer! part-arg
					int/value
				]
				TYPE_PAIR [
					pair: as red-pair! part-arg
					offset: offset + pair/x - 1
					if negative? pair/x [offset: offset + 1] ;-- merges indexes 0 and 1
					if offset < 0 [offset: 0]
					either pair/y < pair/x [0][pair/y - pair/x]
				]
				default [
					ser2: as red-series! part-arg
					unless all [
						TYPE_OF(ser2) = type				;-- handles ANY-STRING!
						ser2/node = ser/node
					][
						ERR_INVALID_REFINEMENT_ARG(refinements/_part part-arg)
					]
					ser2/head - ser/head
				]
			]
			if negative? part [
				part: 0 - part
				offset: offset - part
				if negative? offset [offset: 0 part: ser/head]
			]
		]

		if offset > len [part: 0 offset: len]
		if offset + part > len [part: len - offset]

		if ser <> new [new/header: TYPE_UNSET]
		part:	part << (log-b unit)
		node:	alloc-bytes part
		s: GET_BUFFER(ser)
		buffer: as series! node/value
		buffer/flags: s/flags							;@@ filter flags?
		buffer/flags: buffer/flags and not flag-series-owned

		unless zero? part [
			offset: offset << (log-b unit)
			copy-memory
				as byte-ptr! buffer/offset
				(as byte-ptr! s/offset) + offset
				part

			buffer/tail: as cell! (as byte-ptr! buffer/offset) + part
		]

		new/header: type or flag
		new/node:   node
		new/head:   0
		new/extra:  either type = TYPE_VECTOR [ser/extra][0]

		as red-series! new
	]
	
	modify: func [
		ser	    [red-series!]
		field	[red-word!]
		value	[red-value!]
		case?	[logic!]
		return:	[red-value!]
		/local
			args [red-value!]
			sym	 [integer!]
	][
		sym: symbol/resolve field/symbol
		case [
			sym = words/owned [
				if TYPE_OF(value) = TYPE_NONE [
					ownership/unbind as red-value! ser
				]
				if TYPE_OF(value) = TYPE_BLOCK [
					args: block/rs-head as red-block! value
					assert TYPE_OF(args) = TYPE_OBJECT	;@@ raise error on invalid block
					ownership/set-owner 
						as red-value! ser
						as red-object! args
						as red-word! args + 1
				]
			]
			true [0]
		]
		value
	]

	init: does [
		datatype/register [
			TYPE_SERIES
			TYPE_VALUE
			"series!"
			;-- General actions --
			null			;make
			:random
			:reflect
			null			;to
			null			;form
			null			;mold
			null			;eval-path
			null			;set-path
			null			;compare
			;-- Scalar actions --
			null			;absolute
			null			;add
			null			;divide
			null			;multiply
			null			;negate
			null			;power
			null			;remainder
			null			;round
			null			;subtract
			null			;even?
			null			;odd?
			;-- Bitwise actions --
			null			;and~
			null			;complement
			null			;or~
			null			;xor~
			;-- Series actions --
			null			;append
			:at
			:back
			null			;change
			:clear
			:copy
			null			;find
			:head
			:head?
			:index?
			null			;insert
			:length?
			:move
			:next
			:pick
			:poke
			null			;put
			:remove
			:reverse
			null			;select
			null			;sort
			:skip
			null			;swap
			:tail
			:tail?
			:take
			null			;trim
			;-- I/O actions --
			null			;create
			null			;close
			null			;delete
			:modify
			null			;open
			null			;open?
			null			;query
			null			;read
			null			;rename
			null			;update
			null			;write
		]
	]
]
