Red/System [
	Title:   "File! datatype runtime functions"
	Author:  "Nenad Rakocevic"
	File: 	 %file.reds
	Tabs:	 4
	Rights:  "Copyright (C) 2013-2018 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/red-system/runtime/BSL-License.txt
	}
]

file: context [
	verbose: 0

	;-- two literals, one need decode, another no need
	;-- this's no decode version
	load: func [
		src		 [c-string!]							;-- source string buffer
		size	 [integer!]
		encoding [integer!]
		return:  [red-file!]
		/local
			file [red-file!]
	][
		file: as red-file! string/load src size encoding
		set-type as red-value! file TYPE_FILE
		file
	]

	push: func [
		file [red-file!]
	][
		#if debug? = yes [if verbose > 0 [print-line "file/push"]]
		
		copy-cell as red-value! file stack/push*
	]

	to-OS-path: func [
		src		[red-file!]
		return: [c-string!]
		/local
			str [red-string!]
			s	[series!]
			len [integer!]
			ret [c-string!]
	][
		len: string/rs-length? as red-string! src
		s: GET_BUFFER(src)
		if zero? len [len: 1]
		str: string/rs-make-at stack/push* len << (GET_UNIT(s) >> 1)
		to-local-path src str no

		#either OS = 'Windows [
			ret: unicode/to-utf16 str
		][
			len: -1
			ret: unicode/to-utf8 str :len
		]
		stack/pop 1
		ret
	]

	get-current-dir: func [
		return: [red-string!]
		/local
			len  [integer!]
			path [c-string!]
			dir  [red-string!]
	][
		len: 0
		path: platform/get-current-dir :len
		#either OS = 'Windows [
			dir: string/load path len UTF-16LE
			if (string/rs-abs-at dir len - 1) <> as-integer #"\" [
				string/concatenate-literal dir "\"
			]
		][
			dir: string/load path len UTF-8
			if (string/rs-abs-at dir len - 1) <> as-integer #"/" [
				string/concatenate-literal dir "/"
			]
		]
		free as byte-ptr! path
		dir
	]

	to-local-path: func [
		src		[red-file!]
		out		[red-string!]
		full?	[logic!]
		/local
			s	 [series!]
			p	 [byte-ptr!]
			end  [byte-ptr!]
			unit [integer!]
			c	 [integer!]
			d	 [integer!]
	][
		s: GET_BUFFER(src)
		unit: GET_UNIT(s)
		p: (as byte-ptr! s/offset) + (src/head << (unit >> 1))
		end: (as byte-ptr! s/tail)
		s: GET_BUFFER(out)

		;-- prescan for: /c/dir, convert it to c:/ on Windows
		c: string/get-char p unit
		either c = as-integer #"/" [
			p: p + unit
			#if OS = 'Windows [
				if p < end [
					c: string/get-char p unit
					p: p + unit
				]
				if c <> as-integer #"/" [		;-- %/c
					d: as-integer #"/"
					if p < end [d: string/get-char p unit]
					either d = as-integer #"/" [
						s: string/append-char s c
						s: string/append-char s as-integer #":"
						p: p + unit
					][
						s: string/append-char s OS_DIR_SEP
						p: p - unit
					]
				]
			]
			s: string/append-char s OS_DIR_SEP
		][
			if full? [string/concatenate out get-current-dir -1 0 yes no]
		]
		s: GET_BUFFER(out)								;-- refresh s after string/concatenate (possible expansion)
		
		while [p < end][
			c: string/get-char p unit
			s: string/append-char s either c = as-integer #"/" [OS_DIR_SEP][c]
			p: p + unit
		]
	]

	normalize: func [
		file    [red-file!]
		/local
			s	   [series!]
			unit   [integer!]
			cp	   [integer!]
			p	   [byte-ptr!]
			tail   [byte-ptr!]
	][
		s: GET_BUFFER(file)
		unit: GET_UNIT(s)
		p: (as byte-ptr! s/offset) + (file/head << (unit >> 1))
		tail: as byte-ptr! s/tail

		while [p < tail][
			cp: string/get-char p unit
			if cp = as-integer #"\" [
				string/poke-char s p as-integer #"/"
			]
			p: p + unit
		]
	]

	;-- Actions --

	mold: func [
		file    [red-file!]
		buffer	[red-string!]
		only?	[logic!]
		all?	[logic!]
		flat?	[logic!]
		arg		[red-value!]
		part 	[integer!]
		indent	[integer!]
		return: [integer!]
		/local
			int	   [red-integer!]
			limit  [integer!]
			s	   [series!]
			unit   [integer!]
			cp	   [integer!]
			idx	   [integer!]
			p	   [byte-ptr!]
			p4	   [int-ptr!]
			head   [byte-ptr!]
			tail   [byte-ptr!]
			empty? [logic!]
			esc?   [logic!]
	][
		#if debug? = yes [if verbose > 0 [print-line "file/mold"]]

		limit: either OPTION?(arg) [
			int: as red-integer! arg
			int/value
		][0]

		s: GET_BUFFER(file)
		unit: GET_UNIT(s)
		NORMALIZE_ANY_STRING_HEAD(file)
		p: (as byte-ptr! s/offset) + (file/head << (log-b unit))
		head: p
		empty?: p = as byte-ptr! s/tail

		tail: either zero? limit [						;@@ rework that part
			as byte-ptr! s/tail
		][
			either negative? part [p][p + (part << (log-b unit))]
		]
		if tail > as byte-ptr! s/tail [tail: as byte-ptr! s/tail]

		string/append-char GET_BUFFER(buffer) as-integer #"%"
		either empty? [
			string/concatenate-literal buffer {""}
		][
			while [p < tail][							;-- prescan for special characters
				cp: switch unit [
					Latin1 [as-integer p/value]
					UCS-2  [(as-integer p/2) << 8 + p/1]
					UCS-4  [p4: as int-ptr! p p4/value]
				]
				idx: cp + 1
				if any [
					all [cp < MAX_URL_CHARS url/url-encode-tbl/idx = #"^(00)"]
					cp = as-integer #":"					;-- delimiters, force the quoted form
					cp = as-integer #"@"
				][
					break
				]
				p: p + unit
			]
			esc?: p < tail
			p: head
			if esc? [string/append-char GET_BUFFER(buffer) as-integer #"^""]
			
			while [p < tail][							;-- generate the molded version
				cp: switch unit [
					Latin1 [as-integer p/value]
					UCS-2  [(as-integer p/2) << 8 + p/1]
					UCS-4  [p4: as int-ptr! p p4/value]
				]
				case [
					not esc? [string/append-char GET_BUFFER(buffer) cp]
					cp = as-integer #"^"" [string/concatenate-literal buffer "^^(22)"] ;-- a quoted file can't hold ^"
					true [string/append-escaped-char buffer cp ESC_CHAR no]
				]
				p: p + unit
			]
			if esc? [string/append-char GET_BUFFER(buffer) as-integer #"^""]
		]
		part - ((as-integer tail - head) >> (log-b unit)) - 1
	]

	;-- I/O actions
	
	delete: func [
		file	[red-value!]
		return: [red-value!]
	][
		as red-value! logic/box simple-io/delete as red-file! file
	]

	query: func [
		file	[red-value!]
		return: [red-value!]
	][
		as red-value! simple-io/query as red-file! file
	]

	rename: func [
		from	[red-value!]
		to		[red-value!]
		return: [red-value!]
	][
		as red-value! logic/box simple-io/rename from to
	]

	read: func [
		src		[red-value!]
		part	[red-value!]
		seek	[red-value!]
		binary? [logic!]
		lines?	[logic!]
		info?	[logic!]
		as-arg	[red-value!]
		return:	[red-value!]
	][
		if OPTION?(as-arg) [--NOT_IMPLEMENTED--]
		simple-io/read as red-file! src part seek binary? lines?
	]

	write: func [
		dest	[red-value!]
		data	[red-value!]
		binary? [logic!]
		lines?	[logic!]
		info?	[logic!]
		append? [logic!]
		part	[red-value!]
		seek	[red-value!]
		allow	[red-value!]
		as-arg	[red-value!]
		return:	[red-value!]
	][
		if any [
			OPTION?(allow)
			OPTION?(as-arg)
		][
			--NOT_IMPLEMENTED--
		]
		simple-io/write as red-file! dest data part seek binary? append? lines?
		as red-value! unset-value
	]

	init: does [
		datatype/register [
			TYPE_FILE
			TYPE_URL
			"file!"
			;-- General actions --
			INHERIT_ACTION	;make
			null			;random
			null			;reflect
			INHERIT_ACTION	;to
			INHERIT_ACTION	;form
			:mold
			INHERIT_ACTION	;eval-path
			null			;set-path
			INHERIT_ACTION	;compare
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
			INHERIT_ACTION	;append
			INHERIT_ACTION	;at
			INHERIT_ACTION	;back
			INHERIT_ACTION	;change
			INHERIT_ACTION	;clear
			INHERIT_ACTION	;copy
			INHERIT_ACTION	;find
			INHERIT_ACTION	;head
			INHERIT_ACTION	;head?
			INHERIT_ACTION	;index?
			INHERIT_ACTION	;insert
			INHERIT_ACTION	;length?
			INHERIT_ACTION	;move
			INHERIT_ACTION	;next
			INHERIT_ACTION	;pick
			INHERIT_ACTION	;poke
			null			;put
			INHERIT_ACTION	;remove
			INHERIT_ACTION	;reverse
			INHERIT_ACTION	;select
			null			;sort
			INHERIT_ACTION	;skip
			INHERIT_ACTION	;swap
			INHERIT_ACTION	;tail
			INHERIT_ACTION	;tail?
			INHERIT_ACTION	;take
			null			;trim
			;-- I/O actions --
			null			;create
			null			;close
			:delete
			INHERIT_ACTION	;modify
			null			;open
			null			;open?
			:query
			:read
			:rename
			null			;update
			:write
		]
	]
]
