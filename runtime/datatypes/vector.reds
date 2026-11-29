Red/System [
	Title:   "Vector! datatype runtime functions"
	Author:  "Nenad Rakocevic"
	File: 	 %vector.reds
	Tabs:	 4
	Rights:  "Copyright (C) 2011-2018 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

vector: context [
	verbose: 0
	
	rs-length?: func [
		vec 	[red-vector!]
		return: [integer!]
	][
		_series/get-length as red-series! vec no
	]
	
	rs-skip: func [
		vec 	[red-vector!]
		len		[integer!]
		return: [logic!]
	][
		_series/rs-skip as red-series! vec len
	]
	
	rs-next: func [
		vec 	[red-vector!]
		return: [logic!]
		/local
			s [series!]
	][
		_series/rs-skip as red-series! vec 1
	]
	
	rs-head: func [
		vec	    [red-vector!]
		return: [byte-ptr!]
		/local
			s [series!]
	][
		s: GET_BUFFER(vec)
		(as byte-ptr! s/offset) + (vec/head << (log-b GET_UNIT(s)))
	]
	
	rs-tail: func [
		vec	    [red-vector!]
		return: [byte-ptr!]
		/local
			s [series!]
	][
		s: GET_BUFFER(vec)
		as byte-ptr! s/tail
	]

	rs-tail?: func [
		vec	    [red-vector!]
		return: [logic!]
		/local
			s [series!]
	][
		s: GET_BUFFER(vec)
		(as byte-ptr! s/offset) + (vec/head << (log-b GET_UNIT(s))) >= as byte-ptr! s/tail
	]

	rs-clear: func [
		vec [red-vector!]
		/local
			s [series!]
	][
		s: GET_BUFFER(vec)
		s/tail: as cell! (as byte-ptr! s/offset) + (vec/head << (log-b GET_UNIT(s)))
	]
	
	rs-append-int: func [
		vec		[red-vector!]
		n		[integer!]
		/local
			s	 [series!]
			p	 [byte-ptr!]
			p4	 [int-ptr!]
	][
		s: GET_BUFFER(vec)
		p: alloc-tail-unit s 4		
		p4: as int-ptr! p
		p4/value: n
	]
	
	rs-append: func [
		vec		[red-vector!]
		value	[red-value!]
		return: [red-value!]
		/local
			s	 [series!]
			p	 [byte-ptr!]
			unit [integer!]
	][
		if vec/type <> TYPE_OF(value) [
			fire [TO_ERROR(script invalid-arg) value]
		]

		assert TYPE_OF(value) = vec/type
		s: GET_BUFFER(vec)
		unit: GET_UNIT(s)
		p: alloc-tail-unit s unit
		set-value p value unit
		value
	]

	rs-overwrite: func [
		vec		[red-vector!]
		offset	[integer!]								;-- offset from head in elements
		value	[red-value!]
		return: [series!]
		/local
			s	  [series!]
			p	  [byte-ptr!]
			unit  [integer!]
	][
		if vec/type <> TYPE_OF(value) [
			fire [TO_ERROR(script invalid-arg) value]
		]
		s: GET_BUFFER(vec)
		unit: GET_UNIT(s)

		if ((as byte-ptr! s/tail) + unit) > ((as byte-ptr! s + 1) + s/size) [
			s: expand-series s 0
		]
		p: (as byte-ptr! s/offset) + (offset << (log-b unit))
		set-value p value unit

		if p >= (as byte-ptr! s/tail) [
			s/tail: as cell! (as byte-ptr! s/tail) + unit
		]
		s
	]
	
	rs-insert: func [
		vec		[red-vector!]
		offset	[integer!]								;-- offset from head in elements
		value	[red-value!]
		return: [series!]
		/local
			s	  [series!]
			p	  [byte-ptr!]
			unit  [integer!]
			len	  [integer!]
	][
		if vec/type <> TYPE_OF(value) [
			fire [TO_ERROR(script invalid-arg) value]
		]
		s: GET_BUFFER(vec)
		unit: GET_UNIT(s)

		if ((as byte-ptr! s/tail) + unit) > ((as byte-ptr! s + 1) + s/size) [
			s: expand-series s 0
		]
		p: (as byte-ptr! s/offset) + (offset << log-b unit)
		len: as-integer (as byte-ptr! s/tail) - p
		if len > 0 [move-memory	p + unit p len]			;-- make space
		s/tail: as cell! (as byte-ptr! s/tail) + unit
		set-value p value unit
		s
	]

	get-value-int: func [
		p		[int-ptr!]
		unit	[integer!]
		return: [integer!]
	][
		switch unit [
			1 [p/value and FFh << 24 >> 24]
			2 [p/value and FFFFh << 16 >> 16]
			4 [p/value]
		]
	]

	get-value-float: func [
		p		[byte-ptr!]
		unit	[integer!]
		return: [float!]
		/local
			pf	 [pointer! [float!]]
			pf32 [pointer! [float32!]]
	][
		either unit = 4 [
			pf32: as pointer! [float32!] p
			as-float pf32/value
		][
			pf: as pointer! [float!] p
			pf/value
		]
	]

	get-value: func [
		p		[byte-ptr!]
		unit	[integer!]
		type	[integer!]
		return: [red-value!]
		/local
			int    [red-integer!]
			float  [red-float!]
	][
		switch type [
			TYPE_CHAR
			TYPE_INTEGER [
				int: as red-integer! stack/push*
				int/header: type
				int/value: either type = TYPE_CHAR [string/get-char p unit][get-value-int as int-ptr! p unit]
				as red-value! int				
			]
			TYPE_FLOAT
			TYPE_PERCENT [
				float: as red-float! stack/push*
				float/header: type
				float/value: get-value-float p unit
				as red-value! float
			]
		]
	]

	set-value: func [
		p		[byte-ptr!]
		value	[red-value!]
		unit	[integer!]
		/local
			int  [red-integer!]
			f	 [red-float!]
			p4	 [int-ptr!]
			pf	 [pointer! [float!]]
			pf32 [pointer! [float32!]]
	][
		switch TYPE_OF(value) [
			TYPE_CHAR
			TYPE_INTEGER [ 			;-- char! and integer! structs are overlapping
				int: as red-integer! value
				p4: as int-ptr! p
				p4/value: switch unit [
					1 [int/value and FFh or (p4/value and FFFFFF00h)]
					2 [int/value and FFFFh or (p4/value and FFFF0000h)]
					4 [int/value]
				]
			]
			TYPE_FLOAT
			TYPE_PERCENT [
				f: as red-float! value
				either unit = 8 [
					pf: as pointer! [float!] p
					pf/value: f/value
				][
					pf32: as pointer! [float32!] p
					pf32/value: as float32! f/value
				]
			]
			default [
				fire [TO_ERROR(script invalid-type) datatype/push TYPE_OF(value)]
			]
		]
	]
	
	append-values: func [
		vec	[red-vector!]
		blk [red-block!]
		/local
			value [red-value!]
			tail  [red-value!]
	][
		value: block/rs-head blk
		tail:  block/rs-tail blk
		
		while [value < tail][
			rs-append vec value
			value: value + 1
		]
	]

	to-block: func [
		vec		[red-vector!]
		blk		[red-block!]
		return: [red-block!]
		/local
			s	 [series!]
			unit [integer!]
			type [integer!]
			len	 [integer!]
			nlen [integer!]
			p	 [byte-ptr!]
			end  [byte-ptr!]
			int  [red-integer!]
			f	 [red-float!]
			slot [red-value!]
	][
		type: vec/type
		len: rs-length? vec
		nlen: either zero? len [1][len]
		block/make-at blk nlen
		s: GET_BUFFER(blk)
		slot: s/offset
		s/tail: slot + len

		s: GET_BUFFER(vec)
		unit: GET_UNIT(s)
		p: (as byte-ptr! s/offset) + (vec/head << (log-b unit))
		end: as byte-ptr! s/tail

		while [p < end][
			switch type [
				TYPE_INTEGER
				TYPE_CHAR [
					int: as red-integer! slot
					int/value: either type = TYPE_CHAR [string/get-char p unit][get-value-int as int-ptr! p unit]
				]
				TYPE_FLOAT
				TYPE_PERCENT [
					f: as red-float! slot
					f/value: get-value-float p unit
				]
			]
			slot/header: type
			slot: slot + 1
			p: p + unit
		]
		blk
	]

	serialize: func [
		vec		[red-vector!]
		buffer	[red-string!]
		only?	[logic!]
		all?	[logic!]
		flat?	[logic!]
		arg		[red-value!]
		part	[integer!]
		mold?	[logic!]
		return: [integer!]
		/local
			s		[series!]
			p		[byte-ptr!]
			end		[byte-ptr!]
			unit	[integer!]
			pf		[pointer! [float!]]
			pf32	[pointer! [float32!]]
			fl		[float!]
			formed	[c-string!]
	][
		#if debug? = yes [if verbose > 0 [print-line "vector/serialize"]]

		s: GET_BUFFER(vec)
		unit: GET_UNIT(s)
		p: (as byte-ptr! s/offset) + (vec/head << (log-b unit))
		end: as byte-ptr! s/tail

		while [p < end][
			if all [OPTION?(arg) part <= 0][return part]

			either vec/type = TYPE_CHAR [
				part: either mold? [
					string/concatenate-literal buffer {#"}
					string/append-escaped-char
							buffer
							string/get-char p unit
							ESC_CHAR
							all?
					string/append-char GET_BUFFER(buffer) as-integer #"^""
					part - 4
				][
					string/append-escaped-char
							buffer
							string/get-char p unit
							ESC_CHAR
							all?
					part - 1
				]
			][
				switch vec/type [
					TYPE_INTEGER [
						formed: integer/form-signed get-value-int as int-ptr! p unit
					]
					TYPE_FLOAT [
						formed: either unit = 8 [
							pf: as pointer! [float!] p
							float/form-float pf/value float/FORM_FLOAT_64
						][
							pf32: as pointer! [float32!] p
							float/form-float as-float pf32/value float/FORM_FLOAT_32
						]
					]
					TYPE_PERCENT [
						formed: either unit = 8 [
							pf: as pointer! [float!] p
							float/form-float pf/value * 100.0 float/FORM_PERCENT
						][
							pf32: as pointer! [float32!] p
							float/form-float as-float pf32/value * as float32! 100.0 float/FORM_PERCENT_32
						]
					]
				]
				string/concatenate-literal buffer formed
				part: part - system/words/length? formed	;@@ optimize by removing length?
			]
			if p + unit < end [
				string/append-char GET_BUFFER(buffer) as-integer space
				part: part - 1
			]
			p: p + unit
		]
		part	
	]

	;-- integer/do-math-op on elements: an overflow of + - * wraps to 32 bits, as
	;-- the elements wrap to their width; / truncates
	int-math: func [
		left	[integer!]
		right	[integer!]
		op		[math-op!]
		return: [integer!]
		/local
			slot [red-integer! value]
			s	 [red-integer!]
			res	 [integer!]
	][
		slot/header: TYPE_UNSET
		s: slot
		if op = OP_DIV [s: null]							;-- (no float promotion for /)
		res: integer/do-math-op left right op s
		if TYPE_OF(slot) = TYPE_FLOAT [						;-- integer overflow: wrapped
			switch op [
				OP_ADD [res: left + right]
				OP_SUB [res: left - right]
				OP_MUL [res: left * right]
			]
		]
		res
	]

	do-math-scalar: func [
		op		[math-op!]
		left	[red-vector!]
		right	[red-value!]
		return: [red-value!]
		/local
			type	[integer!]
			s		[series!]
			unit	[integer!]
			len		[integer!]
			v1		[integer!]
			v2		[integer!]
			i		[integer!]
			p		[byte-ptr!]
			p4		[int-ptr!]
			f1		[float!]
			f2		[float!]
			pf		[pointer! [float!]]
			pf32	[pointer! [float32!]]
			int		[red-integer!]
			fl		[red-float!]
	][
		s: GET_BUFFER(left)
		unit: GET_UNIT(s)
		len: rs-length? left
		p: (as byte-ptr! s/offset) + (left/head << (log-b unit))
		type: TYPE_OF(right)
		i: 0

		either any [left/type = TYPE_FLOAT left/type = TYPE_PERCENT] [
			switch type [
				TYPE_INTEGER [
					int: as red-integer! right
					f2: as-float int/value
				]
				TYPE_FLOAT
				TYPE_PERCENT [
					fl: as red-float! right
					f2: fl/value
				]
				default [--NOT_IMPLEMENTED--]
			]
			unless any [
				all [f2 = 0.0 any [op = OP_ADD op = OP_SUB]]	;-- vector +- 0.0
				all [f2 = 1.0 any [op = OP_MUL op = OP_DIV]]	;-- vector */ 1.0
			][
				while [i < len][
					f1: get-value-float p unit
					f1: float/do-math-op f1 f2 op
					either unit = 8 [
						pf: as pointer! [float!] p
						pf/value: f1
					][
						pf32: as pointer! [float32!] p
						pf32/value: as float32! f1
					]
					i: i + 1
					p: p + unit
				]
			]
		][
			switch type [
				TYPE_INTEGER [
					int: as red-integer! right
					v2: int/value
				]
				TYPE_FLOAT
				TYPE_PERCENT [
					fl: as red-float! right
					f1: fl/value
					v2: as-integer f1
				]
				default [--NOT_IMPLEMENTED--]
			]
			unless any [
				all [v2 = 0 any [op = OP_ADD op = OP_SUB]]		;-- vector +- 0
				all [v2 = 1 any [op = OP_MUL op = OP_DIV]]		;-- vector */ 1
			][
				while [i < len][
					v1: either left/type = TYPE_CHAR [string/get-char p unit][get-value-int as int-ptr! p unit]
					v1: int-math v1 v2 op
					switch unit [
						1 [p/value: as-byte v1]
						2 [p/1: as-byte v1 and FFh p/2: as-byte v1 >> 8]
						4 [p4: as int-ptr! p p4/value: v1]
					]
					i: i + 1
					p: p + unit
				]
			]
		]
		as red-value! left
	]

	do-math: func [
		type		[math-op!]
		return:		[red-value!]
		/local
			left	[red-vector!]
			right	[red-vector!]
			s1		[series!]
			s2		[series!]
			unit	[integer!]
			unit1	[integer!]
			unit2	[integer!]
			len1	[integer!]
			len2	[integer!]
			v1		[integer!]
			v2		[integer!]
			i		[integer!]
			node	[node!]
			buffer	[series!]
			p		[byte-ptr!]
			p1		[byte-ptr!]
			p2		[byte-ptr!]
			p4		[int-ptr!]
			f1		[float!]
			f2		[float!]
			pf		[pointer! [float!]]
			pf32	[pointer! [float32!]]
	][
		left: as red-vector! stack/arguments
		right: left + 1

		if TYPE_OF(right) <> TYPE_VECTOR [
			return do-math-scalar type left as red-value! right
		]

		if left/type <> right/type [fire [TO_ERROR(script not-same-type)]]

		s1: GET_BUFFER(left)
		s2: GET_BUFFER(right)
		unit1: GET_UNIT(s1)
		unit2: GET_UNIT(s2)
		unit: either unit1 > unit2 [unit1][unit2]

		len1: rs-length? left
		len2: rs-length? right
		if len1 > len2 [len1: len2]

		p1: (as byte-ptr! s1/offset) + (left/head << (log-b unit1))
		p2: (as byte-ptr! s2/offset) + (right/head << (log-b unit2))

		node: alloc-bytes len1 << (log-b unit)
		buffer: as series! node/value
		buffer/flags: buffer/flags and flag-unit-mask or unit
		buffer/tail: as cell! (as byte-ptr! buffer/offset) + (len1 << (log-b unit))

		i: 0
		p:  as byte-ptr! buffer/offset
		either any [left/type = TYPE_FLOAT left/type = TYPE_PERCENT] [
			while [i < len1][
				f1: get-value-float p1 unit1
				f2: get-value-float p2 unit2
				f1: float/do-math-op f1 f2 type
				either unit = 8 [
					pf: as pointer! [float!] p
					pf/value: f1
				][
					pf32: as pointer! [float32!] p
					pf32/value: as float32! f1
				]
				i:  i  + 1
				p:  p  + unit
				p1: p1 + unit1
				p2: p2 + unit2
			]
		][
			while [i < len1][
				either left/type = TYPE_CHAR [					;-- `right` has the same type
					v1: string/get-char p1 unit1
					v2: string/get-char p2 unit2
				][
					v1: get-value-int as int-ptr! p1 unit1
					v2: get-value-int as int-ptr! p2 unit2
				]
				v1: int-math v1 v2 type
				switch unit [
					1 [p/value: as-byte v1]
					2 [p/1: as-byte v1 and FFh p/2: as-byte v1 >> 8]
					4 [p4: as int-ptr! p p4/value: v1]
				]
				i:  i  + 1
				p:  p  + unit
				p1: p1 + unit1
				p2: p2 + unit2
			]
		]
		left/node: node
		left/head: 0
		as red-value! left
	]
	
	push: func [
		vec [red-vector!]
	][
		#if debug? = yes [if verbose > 0 [print-line "vector/push"]]

		copy-cell as red-value! vec stack/push*
	]
	
	make-at: func [
		slot	[red-value!]
		size	[integer!]
		type	[integer!]
		unit	[integer!]
		return: [red-vector!]
		/local
			vec [red-vector!]
			s	[series!]
	][
		if overflow? [size: size * unit][fire [TO_ERROR(internal no-memory)]]
		
		vec: as red-vector! slot
		vec/header: TYPE_UNSET
		vec/head: 	0
		vec/node: 	alloc-bytes size
		vec/type:	type
		vec/header: TYPE_VECTOR							;-- implicit reset of all header flags
		
		s: GET_BUFFER(vec)
		s/flags: s/flags and flag-unit-mask or unit
		vec
	]

	compare-float32: func [								;-- for string/sort: 32-bit float elements
		p1		[byte-ptr!]
		p2		[byte-ptr!]
		op		[integer!]
		flags	[integer!]
		return: [integer!]
		/local
			pf		[pointer! [float32!]]
			f1		[float32!]
			f2		[float32!]
			count	[integer!]
			res		[integer!]
			rev		[integer!]
	][
		rev: either flags and sort-reverse-mask = sort-reverse-mask [-1][1]
		either flags and sort-all-mask = sort-all-mask [
			count: flags >> 2
		][
			count: flags and -4							;-- flags >> 2 * 4
			p1: p1 + count
			p2: p2 + count
			count: 1
		]
		loop count [
			pf: as pointer! [float32!] p1
			f1: pf/1
			pf: as pointer! [float32!] p2
			f2: pf/1
			res: SIGN_COMPARE_RESULT(f1 f2)
			res: res * rev
			unless zero? res [break]
			p1: p1 + 4 p2: p2 + 4
		]
		res
	]

	compare-float: func [								;-- for string/sort: 64-bit float elements
		p1		[byte-ptr!]
		p2		[byte-ptr!]
		op		[integer!]
		flags	[integer!]
		return: [integer!]
		/local
			pf		[pointer! [float!]]
			f1		[float!]
			f2		[float!]
			count	[integer!]
			res		[integer!]
			rev		[integer!]
	][
		rev: either flags and sort-reverse-mask = sort-reverse-mask [-1][1]
		either flags and sort-all-mask = sort-all-mask [
			count: flags >> 2
		][
			count: flags and -4 << 1					;-- flags >> 2 * 8
			p1: p1 + count
			p2: p2 + count
			count: 1
		]
		loop count [
			pf: as pointer! [float!] p1
			f1: pf/1
			pf: as pointer! [float!] p2
			f2: pf/1
			res: SIGN_COMPARE_RESULT(f1 f2)
			res: res * rev
			unless zero? res [break]
			p1: p1 + 8 p2: p2 + 8
		]
		res
	]

	compare-int8: func [								;-- for string/sort: signed 8-bit elements
		p1		[byte-ptr!]
		p2		[byte-ptr!]
		op		[integer!]
		flags	[integer!]
		return: [integer!]
		/local
			c1		[integer!]
			c2		[integer!]
			count	[integer!]
			res		[integer!]
			rev		[integer!]
	][
		rev: either flags and sort-reverse-mask = sort-reverse-mask [-1][1]
		either flags and sort-all-mask = sort-all-mask [
			count: flags >> 2
		][
			count: flags >> 2							;-- the offset, in bytes
			p1: p1 + count
			p2: p2 + count
			count: 1
		]
		loop count [
			c1: (as-integer p1/1) << 24 >> 24
			c2: (as-integer p2/1) << 24 >> 24
			res: c1 - c2 * rev
			unless zero? res [break]
			p1: p1 + 1 p2: p2 + 1
		]
		res
	]

	compare-int16: func [								;-- for string/sort: signed 16-bit elements
		p1		[byte-ptr!]
		p2		[byte-ptr!]
		op		[integer!]
		flags	[integer!]
		return: [integer!]
		/local
			c1		[integer!]
			c2		[integer!]
			count	[integer!]
			res		[integer!]
			rev		[integer!]
	][
		rev: either flags and sort-reverse-mask = sort-reverse-mask [-1][1]
		either flags and sort-all-mask = sort-all-mask [
			count: flags >> 2
		][
			count: flags >> 2 << 1						;-- the offset, in bytes
			p1: p1 + count
			p2: p2 + count
			count: 1
		]
		loop count [
			c1: (as-integer p1/2) << 8 + p1/1 << 16 >> 16
			c2: (as-integer p2/2) << 8 + p2/1 << 16 >> 16
			res: c1 - c2 * rev
			unless zero? res [break]
			p1: p1 + 2 p2: p2 + 2
		]
		res
	]

	;--- Actions ---
	
	make: func [
		proto	[red-value!]
		spec	[red-value!]
		dtype	[integer!]
		return:	[red-vector!]
		/local
			s	   [series!]
			w	   [red-word!]
			vec	   [red-vector!]
			int	   [red-integer!]
			fl	   [red-float!]
			value  [red-value!]
			blk    [red-block!]
			sym    [integer!]
			size   [integer!]
			blk-sz [integer!]
			unit   [integer!]
			type   [integer!]
			saved  [integer!]
			fill?  [logic!]
			err?   [logic!]
			end	   [byte-ptr!]
	][
		#if debug? = yes [if verbose > 0 [print-line "vector/make"]]

		fill?: yes
		size: 0
		unit: 0
		blk: as red-block! spec
		saved: blk/head
		type: TYPE_OF(spec)
		
		switch type [
			TYPE_INTEGER
			TYPE_FLOAT [type: TYPE_INTEGER size: get-int-from spec]
			TYPE_BLOCK [
				size:  block/rs-length? as red-block! spec
				either zero? size [
					type: TYPE_INTEGER
				][
					value: block/rs-head as red-block! spec
					type:  TYPE_OF(value)
					if type = TYPE_WORD [
						if size < 2 [
							fire [TO_ERROR(script bad-make-arg) proto spec]
						]

						;-- data type
						w: as red-word! value
						sym: symbol/resolve w/symbol
						type: case [
							sym = words/integer!	[TYPE_INTEGER]
							sym = words/char!		[TYPE_CHAR]
							sym = words/float!		[TYPE_FLOAT]
							sym = words/percent!	[TYPE_PERCENT]
							true					[
								fire [TO_ERROR(script bad-make-arg) proto spec]
								0
							]
						]

						;-- bit size
						block/rs-next as red-block! spec
						value: block/rs-head as red-block! spec
						int: as red-integer! value
						either TYPE_OF(int) <> TYPE_INTEGER [
							if type <> TYPE_PERCENT [
								fire [TO_ERROR(script invalid-spec-field) spec]
							]
							unit: 64
						][
							unit: int/value
							err?: no
							switch type [
								TYPE_CHAR
								TYPE_INTEGER [
									err?: all [unit <> 8 unit <> 16 unit <> 32]
								]
								TYPE_FLOAT [
									err?: all [unit <> 32 unit <> 64]
								]
								TYPE_PERCENT [unit: 64]
							]
							if err? [
								blk/head: saved
								fire [TO_ERROR(script bad-make-arg) proto spec]
							]
							block/rs-next as red-block! spec
						]
						unit: unit >> 3

						;-- size or block values
						value: block/rs-head as red-block! spec
						either TYPE_OF(value) = TYPE_INTEGER [
							int: as red-integer! value
							size: int/value
							either block/rs-next as red-block! spec [
								spec: value
							][
								spec: block/rs-head as red-block! spec
							]
						][
							either TYPE_OF(value) = TYPE_BLOCK [
								spec: value
								size: block/rs-length? as red-block! spec
							][
								blk/head: saved
								fire [TO_ERROR(script invalid-spec-field) spec]
							]
						]
					]
					if zero? unit [
						unit: switch type [
							TYPE_CHAR
							TYPE_INTEGER [size? integer!]
							TYPE_FLOAT
							TYPE_PERCENT [size? float!]
							default [
								fire [TO_ERROR(script invalid-type) datatype/push type]
								0
							]
						]
					]
				]
			]
			default [--NOT_IMPLEMENTED--]
		]

		if TYPE_OF(spec) = TYPE_BLOCK [
			blk-sz: block/rs-length? as red-block! spec
			if blk-sz >= size [size: blk-sz fill?: no]
		]
		if size <= 0 [fill?: no size: 1]
		if zero? unit [unit: 4]
		vec: make-at stack/push* size type unit

		if TYPE_OF(spec) = TYPE_BLOCK [
			append-values vec as red-block! spec
		]
		if fill? [
			s: GET_BUFFER(vec)
			end: (as byte-ptr! s/offset) + (size * unit)
			fill as byte-ptr! s/tail end null
			s/tail: as cell! end
		]
		vec
	]
	
	form: func [
		vec		[red-vector!]
		buffer	[red-string!]
		arg		[red-value!]
		part 	[integer!]
		return: [integer!]
	][
		#if debug? = yes [if verbose > 0 [print-line "vector/form"]]
		
		serialize vec buffer no no no arg part no
	]
	
	mold: func [
		vec		[red-vector!]
		buffer	[red-string!]
		only?	[logic!]
		all?	[logic!]
		flat?	[logic!]
		arg		[red-value!]
		part	[integer!]
		indent	[integer!]
		return:	[integer!]
		/local
			formed [c-string!]
			s	   [series!]
			unit   [integer!]
			type   [integer!]
	][
		#if debug? = yes [if verbose > 0 [print-line "vector/mold"]]
		
		unless only? [
			string/concatenate-literal buffer "make vector! ["
			part: part - 14
		]
		s: GET_BUFFER(vec)
		unit: GET_UNIT(s)
		type: vec/type

		either all [
			s/offset < s/tail							;-- if empty, use the verbose serialization
			any [
				all [unit = 4 any [type = TYPE_CHAR type = TYPE_INTEGER]]
				all [unit = 8 any [type = TYPE_FLOAT type = TYPE_PERCENT]]
			]
		][
			part: serialize vec buffer only? all? flat? arg part yes
			either only? [part][
				string/append-char GET_BUFFER(buffer) as-integer #"]"
				part - 1
			]
		][
			string/concatenate-literal buffer switch type [
				TYPE_CHAR		[part: part - 5 "char!"]
				TYPE_INTEGER	[part: part - 8 "integer!"]
				TYPE_FLOAT		[part: part - 6 "float!"]
				TYPE_PERCENT	[part: part - 8 "percent!"]
			]
			string/append-char GET_BUFFER(buffer) as-integer space

			formed: integer/form-signed unit << 3
			string/concatenate-literal buffer formed
			string/append-char GET_BUFFER(buffer) as-integer space
			part: part - system/words/length? formed

			string/append-char GET_BUFFER(buffer) as-integer #"["
			part: part - 3									;-- 2 spaces + "["

			part: serialize vec buffer only? all? flat? arg part yes

			either only? [part][
				string/concatenate-literal buffer "]]"
				part - 2
			]
		]
	]

	compare: func [
		vec1	[red-vector!]
		vec2	[red-vector!]
		op		[integer!]
		return:	[integer!]
		/local
			s1		[series!]
			s2		[series!]
			unit1	[integer!]
			unit2	[integer!]
			type	[integer!]
			len1	[integer!]
			len2	[integer!]
			v1		[integer!]
			v2		[integer!]
			end 	[byte-ptr!]
			p1		[byte-ptr!]
			p2		[byte-ptr!]
			f1		[float!]
			f2		[float!]
			same?	[logic!]
	][
		#if debug? = yes [if verbose > 0 [print-line "vector/compare"]]

		if TYPE_OF(vec2) <> TYPE_VECTOR [RETURN_COMPARE_OTHER]
		if vec1/type <> vec2/type [fire [TO_ERROR(script not-same-type)]]

		same?: all [
			vec1/node = vec2/node
			vec1/head = vec2/head
		]
		if op = COMP_SAME [return either same? [0][-1]]
		if all [
			same?
			any [op = COMP_EQUAL op = COMP_FIND op = COMP_STRICT_EQUAL op = COMP_NOT_EQUAL]
		][return 0]
		
		s1: GET_BUFFER(vec1)
		s2: GET_BUFFER(vec2)
		unit1: GET_UNIT(s1)
		unit2: GET_UNIT(s2)
		len1: rs-length? vec1
		len2: rs-length? vec2

		end: as byte-ptr! s2/tail

		either len1 <> len2 [							;-- shortcut exit for different sizes
			if any [
				op = COMP_EQUAL op = COMP_FIND op = COMP_STRICT_EQUAL op = COMP_NOT_EQUAL
			][return 1]

			if len2 > len1 [
				end: end - (len2 - len1 << (log-b unit2))
			]
		][
			if zero? len1 [return 0]					;-- shortcut exit for empty vector!
		]

		type: vec1/type
		p1: (as byte-ptr! s1/offset) + (vec1/head << (log-b unit1))
		p2: (as byte-ptr! s2/offset) + (vec2/head << (log-b unit2))

		switch type [
			TYPE_CHAR
			TYPE_INTEGER [
				until [
					either type = TYPE_CHAR [
						v1: string/get-char p1 unit1
						v2: string/get-char p2 unit2
					][
						v1: get-value-int as int-ptr! p1 unit1
						v2: get-value-int as int-ptr! p2 unit2
					]
					p1: p1 + unit1
					p2: p2 + unit2
					any [
						v1 <> v2
						p2 >= end
					]
				]
				if v1 = v2 [v1: len1 v2: len2]
				SIGN_COMPARE_RESULT(v1 v2)
			]
			TYPE_FLOAT
			TYPE_PERCENT [
				until [
					f1: get-value-float p1 unit1
					f2: get-value-float p2 unit2
					p1: p1 + unit1
					p2: p2 + unit2
					any [
						f1 <> f2
						p2 >= end
					]
				]
				either f1 = f2 [
					SIGN_COMPARE_RESULT(len1 len2)
				][
					SIGN_COMPARE_RESULT(f1 f2)
				]
			]
		]
	]

	;--- Modifying actions ---
			
	insert: func [
		vec		 [red-vector!]
		value	 [red-value!]
		part	 [integer!]
		only?	 [logic!]
		cnt		 [integer!]
		append?	 [logic!]
		return:	 [red-value!]
		/local
			src		  [red-block!]
			slot	  [red-value!]
			int		  [red-integer!]
			sp		  [red-vector!]
			s s2	  [series!]
			p p0	  [byte-ptr!]
			type size added madded unit len lu right [integer!]
			values?	tail? [logic!]
	][
		#if debug? = yes [if verbose > 0 [print-line "vector/insert"]]

		s: GET_BUFFER(vec)
		NORMALIZE_ANY_STRING_HEAD(vec)
		unit: GET_UNIT(s)
		len: (as-integer s/tail - s/offset) >> (log-b GET_UNIT(s))
		tail?: any [append? len = vec/head]
		
		;-- Precalculate extra size --
		type: TYPE_OF(value)
		values?: ANY_LIST?(type)
		either values? [
			src: as red-block! value
			s2: GET_BUFFER(src)
			added: (as-integer s2/tail - (s2/offset + src/head)) >> 4
			if added <= 0 [return as red-value! vec]	;-- empty value (or index past its tail)
			either part > 0 [if part < added [added: part]][part: added]
		][
			added: 1
		]
		if overflow? [
			madded: added * cnt
			size: (madded + len) * unit
		][fire [TO_ERROR(internal no-memory)]]
		
		if size > s/size [
			if s/size * 2 > size [size: 0]				;-- double existing space (0 arg) if size can fit into that
			s: expand-series s size
		]
		lu: log-b unit
		;-- If needed, move right part forward --
		either tail? [p0: as byte-ptr! s/tail][
			p0: (as byte-ptr! s/offset) + (vec/head << lu)
			right: as-integer (as byte-ptr! s/tail) - p0
			if right > 0 [move-memory p0 + (madded << lu) p0 right]	;-- move right segment to the right, making space
		]
		;-- Copy value(s) at insert point --
		either values? [
			src: as red-block! value
			s2: GET_BUFFER(src)
			slot:  s2/offset + src/head
			p: p0
			while [all [slot < s2/tail part > 0]][	;-- multiple values case
				set-value p slot unit
				p: p + unit
				part: part - 1
				slot: slot + 1
			]
		][
			set-value p0 value unit
		]
		s/tail: as cell! (as byte-ptr! s/tail) + (madded << lu)
		if cnt > 1 [dup-memory p0 added << lu cnt]		;-- /dup support
		unless append? [vec/head: vec/head + madded]
		as red-value! vec
	]

	change: func [
		vec		 [red-vector!]
		value	 [red-value!]
		part	 [integer!]
		only?	 [logic!]
		cnt		 [integer!]
		return:	 [red-series!]
		/local
			src		[red-block!]
			slot	[red-value!]
			vec2	[red-vector!]
			s s2	[series!]
			p p0	[byte-ptr!]
			removed n added index avail len unit lu size type voff [integer!]
			part? values? vec? chk?  [logic!]
	][
		#if debug? = yes [if verbose > 0 [print-line "vector/change"]]

		NORMALIZE_SERIES_HEAD_ALT(vec)

		s:	   GET_BUFFER(vec)
		unit:  GET_UNIT(s)
		lu:	   log-b unit
		len:   (as-integer s/tail - s/offset) >> lu
		index: vec/head
		avail: len - index

		type:	 TYPE_OF(value)
		values?: ANY_BLOCK?(type)
		vec?:	 type = TYPE_VECTOR						;-- a vector value spreads its (raw) elements
		added:	 either values? [						;-- nb of items in ONE value instance
			src: as red-block! value
			s2:	 GET_BUFFER(src)
			(as-integer s2/tail - (s2/offset + src/head)) >> 4
		][
			either vec? [_series/get-length as red-series! value no][1]
		]
		if negative? added [added: 0]					;-- value index past its tail
		part?: part > -1								;-- /part: nb of target items to replace (decoded by the action wrapper)
		if part > avail [part: avail]
		;-- Ownership pre-check --
		either part? [n: part][n: added * cnt]
		if n > avail [n: avail]
		chk?: ownership/check as red-value! vec words/_change null index n

		if overflow? [									;-- precompute item counts, overflow-guarded
			n:		 added * cnt
			removed: either part? [part][either n < avail [n][avail]]
			size:	 (len + n - removed) << lu
		][fire [TO_ERROR(internal no-memory)]]

		s: GET_BUFFER(vec)
		if size > s/size [s: expand-series s size]
		p0: (as byte-ptr! s/offset) + (index << lu)

		if n <> removed [								;-- shift right piece to its final position
			move-memory p0 + (n << lu) p0 + (removed << lu) (len - index - removed) << lu
		]
		s/tail: as cell! (as byte-ptr! s/offset) + ((len + n - removed) << lu)

		either values? [								;-- block value: write each item, coerced to the vector's unit
			src:  as red-block! value
			s2:	  GET_BUFFER(src)
			slot: s2/offset + src/head
			p:	  p0
			loop added [
				set-value p slot unit
				p: p + unit
				slot: slot + 1
			]
		][
			either vec? [								;-- vector value: raw element copy (move-memory handles self-overlap)
				vec2: as red-vector! value
				s2:	  GET_BUFFER(vec2)
				voff: vec2/head
				if all [vec2/node = vec/node voff >= (index + removed)][voff: voff + n - removed] ;-- self: value shifted with the right piece
				move-memory p0 ((as byte-ptr! s2/offset) + (voff << lu)) (added << lu)
			][
				set-value p0 value unit					;-- scalar value: coerce a single element
			]
		]
		if cnt > 1 [dup-memory p0 added << lu cnt]		;-- replicate the one instance for /dup

		if chk? [ownership/check as red-value! vec words/_changed null index n]

		vec/head: index + n
		s: GET_BUFFER(vec)
		if (as byte-ptr! s/offset) + (vec/head << lu) > as byte-ptr! s/tail [ ;-- guard against object event past-end
			vec/head: (as-integer s/tail - s/offset) >> lu
		]
		as red-series! vec
	]

	add: func [return: [red-value!]][
		#if debug? = yes [if verbose > 0 [print-line "vector/add"]]
		do-math OP_ADD 
	]

	divide: func [return: [red-value!]][
		#if debug? = yes [if verbose > 0 [print-line "vector/divide"]]
		do-math OP_DIV
	]

	multiply: func [return: [red-value!]][
		#if debug? = yes [if verbose > 0 [print-line "vector/multiply"]]
		do-math OP_MUL
	]

	remainder: func [return: [red-value!]][
		#if debug? = yes [if verbose > 0 [print-line "vector/remainder"]]
		do-math OP_REM
	]

	subtract: func [return: [red-value!]][
		#if debug? = yes [if verbose > 0 [print-line "vector/subtract"]]
		do-math OP_SUB
	]

	and~: func [return: [red-value!]][
		#if debug? = yes [if verbose > 0 [print-line "vector/and~"]]
		do-math OP_AND
	]

	or~: func [return: [red-value!]][
		#if debug? = yes [if verbose > 0 [print-line "vector/or~"]]
		do-math OP_OR
	]

	xor~: func [return: [red-value!]][
		#if debug? = yes [if verbose > 0 [print-line "vector/xor~"]]
		do-math OP_XOR
	]

	init: does [
		datatype/register [
			TYPE_VECTOR
			TYPE_STRING
			"vector!"
			;-- General actions --
			:make
			INHERIT_ACTION	;random
			INHERIT_ACTION	;reflect
			null			;to
			:form
			:mold
			INHERIT_ACTION	;eval-path
			null			;set-path
			:compare
			;-- Scalar actions --
			null			;absolute
			:add
			:divide
			:multiply
			null			;negate
			null			;power
			:remainder
			null			;round
			:subtract
			null			;even?
			null			;odd?
			;-- Bitwise actions --
			:and~
			null			;complement
			:or~
			:xor~
			;-- Series actions --
			:insert			;append
			INHERIT_ACTION	;at
			INHERIT_ACTION	;back
			:change
			INHERIT_ACTION	;clear
			INHERIT_ACTION	;copy
			INHERIT_ACTION
			INHERIT_ACTION	;head
			INHERIT_ACTION	;head?
			INHERIT_ACTION	;index?
			:insert
			INHERIT_ACTION	;length?
			INHERIT_ACTION	;move
			INHERIT_ACTION	;next
			INHERIT_ACTION	;pick
			INHERIT_ACTION	;poke
			null			;put
			INHERIT_ACTION	;remove
			INHERIT_ACTION	;reverse
			INHERIT_ACTION	;select
			INHERIT_ACTION	;sort
			INHERIT_ACTION	;skip
			null			;swap
			INHERIT_ACTION	;tail
			INHERIT_ACTION	;tail?
			INHERIT_ACTION	;take
			null			;trim
			;-- I/O actions --
			null			;create
			null			;close
			null			;delete
			INHERIT_ACTION	;modify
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
