Red [
	Title:   "Red function test script"
	Author:  "Nenad Rakocevic & Peter W A Wood"
	File: 	 %routine-test.red
	Tabs:	 4
	Rights:  "Copyright (C) 2011-2015 Red Foundation. All rights reserved."
	License: "BSD-3 - https://github.com/red/red/blob/origin/BSD-3-License.txt"
]

#include  %../../../quick-test/quick-test.red

rca-value: none
rca-set: func [value][rca-value: value]

#either all [
	in system 'state
	system/state/interpreted?	
][
	rr1-r: func [] [
		1
	]
	ry1-r: func [
		i			[integer!]
	][
		i
	]
	ry4-r: func [
		l				[logic!]
	][
		l	
	]
	rrl1-r: func [
		/local i			
	][
		i: 1
	]	
	rr4-r: func [][
		true
	]
	rrl4-r: func [
		/local
		l				[logic!]
	][
		l: true
	]
	rs1-r: func [
		i			[integer!]
	][
		i + 1
	]
	rs4-r: func [
		l				[logic!]
	][	
		not l	
	]
	rri1-r: func [
		/local
			cp          [integer!]
	][
		cp: 0
	]

	rtc1: func [p [string!] series [series!] x [float!] return: [integer!]][123]
	rtc2: func [p [any-string!] series [series!] x [float!] return: [integer!]][123]
	rtc3: func [p [any-path!] series [series!] x [float!] return: [integer!]][123]

	rgc1-r: func [][1]
	rgc2-r: func [][1]
	rgc3-r: func [][1]
	rgc4-r: func [][1]

	rca1-r: func [s [string!]][rca-set s]
	rca2-r: func [s [string!]][rca-set s]

][
	rr1-r: routine [
		return:		[integer!]
	][
		1
	]
	ry1-r: routine [
		i			[integer!]
		return:		[integer!]
	][
		i
	]
	ry4-r: routine [
		l				[logic!]
		return:			[logic!]
	][
		l	
	]
	rrl1-r: routine [
		return:		[integer!]
		/local
		i			[integer!]
	][
		i: 1
		i
	]	
	rr4-r: routine [
		return:			[logic!]
	][
		true
	]
	rrl4-r: routine [
		return:			[logic!]
		/local
		l				[logic!]
	][
		l: true
		l
	]
	rs1-r: routine [
		i			[integer!]
		return:		[integer!]
	][
		i + 1
	]
	rs4-r: routine [
		l				[logic!]
		return:			[logic!]
	][	
		not l	
	]
	rri1-r: routine [
		return:			[integer!]
		/local
			b			[byte!]
			cp          [integer!]
	][
		cp: 1
		b: as byte! (cp >>> 6)
		cp: as integer! b
		cp
	]

	rtc1: routine [p [string!] series [series!] x [float!] return: [integer!]][123]
	rtc2: routine [p [any-string!] series [series!] x [float!] return: [integer!]][123]
	rtc3: routine [p [any-path!] series [series!] x [float!] return: [integer!]][123]

	;-- A series buffer pointer in a local past the first 31 stack slots: the GC moves the buffer,
	;-- the local must follow. Returns 1 if it does, 2 if it is left stale, 0 if nothing moved.
	rgc1-r: routine [
		return: [integer!]
		/local
			i0 i1 i2 i3 i4 i5 i6 i7 i8 i9 i10 i11 i12 i13 i14 i15
			i16 i17 i18 i19 i20 i21 i22 i23 i24 i25 i26 i27 i28 i29 i30 [integer!]	;-- slots 0-30
			blk	[red-block!]									;-- slot 31
			s	[series-buffer!]								;-- slot 32
			old	[integer!]
	][
		alloc-cells 100											;-- garbage before the block's buffer
		blk: block/make-at as red-block! stack/push* 1
		s: GET_BUFFER(blk)
		old: as-integer s
		collector/do-cycle										;-- frees the garbage, moves the buffer down
		stack/pop 1
		case [
			(as series! old) = GET_BUFFER(blk) [0]
			s = GET_BUFFER(blk) [1]
			true [2]
		]
	]
	;-- Same, after a float! that ends on the last slot of the first 31 (slots 29-30)
	rgc2-r: routine [
		return: [integer!]
		/local
			i0 i1 i2 i3 i4 i5 i6 i7 i8 i9 i10 i11 i12 i13 i14 i15
			i16 i17 i18 i19 i20 i21 i22 i23 i24 i25 i26 i27 i28 [integer!]	;-- slots 0-28
			f	[float!]										;-- slots 29-30
			s	[series-buffer!]								;-- slot 31
			blk	[red-block!]									;-- slot 32
			old	[integer!]
	][
		alloc-cells 100
		blk: block/make-at as red-block! stack/push* 1
		s: GET_BUFFER(blk)
		old: as-integer s
		collector/do-cycle
		stack/pop 1
		case [
			(as series! old) = GET_BUFFER(blk) [0]
			s = GET_BUFFER(blk) [1]
			true [2]
		]
	]

	#system [
		rgc-pb!: alias struct! [								;-- 8 bytes, 2 stack slots: a pointer, then 4 packed bytes
			p	[int-ptr!]
			a	[byte!]
			b	[byte!]
			c	[byte!]
			d	[byte!]
		]
		rgc-arg: func [											;-- a pointer field of a struct value argument
			st		[rgc-pb! value]
			blk		[red-block!]
			return: [integer!]
			/local
				old	[integer!]
		][
			old: as-integer st/p
			collector/do-cycle
			case [
				(as series! old) = GET_BUFFER(blk) [0]
				(as series! st/p) = GET_BUFFER(blk) [1]
				true [2]
			]
		]
	]
	rca1-r: routine [s [string!]][#call [rca-set as red-value! s]]
	rca2-r: routine [s [string!]][#call [rca-set (as red-value! s)]]

	;-- A pointer field of a struct value local with packed byte! fields, and a local after it
	rgc3-r: routine [
		return: [integer!]
		/local
			st	[rgc-pb! value]									;-- slots 0-1 (bytes, then st/p)
			s	[series-buffer!]								;-- slot 2
			blk	[red-block!]									;-- slot 3
			old	[integer!]
	][
		alloc-cells 100
		blk: block/make-at as red-block! stack/push* 1
		s: GET_BUFFER(blk)
		st/p: as int-ptr! s
		old: as-integer s
		collector/do-cycle
		stack/pop 1
		case [
			(as series! old) = GET_BUFFER(blk) [0]
			all [s = GET_BUFFER(blk) st/p = as int-ptr! s][1]
			true [2]
		]
	]
	;-- Same, as a struct value argument
	rgc4-r: routine [
		return: [integer!]
		/local
			st	[rgc-pb! value]
			blk	[red-block!]
			r	[integer!]
	][
		alloc-cells 100
		blk: block/make-at as red-block! stack/push* 1
		st/p: as int-ptr! blk/node/value
		r: rgc-arg st blk
		stack/pop 1
		r
	]
]

~~~start-file~~~ "routine"

===start-group=== "routine return tests"

	--test-- "rr1"
	--assert 1 = rr1-r

	--test-- "rr4"
	--assert rr4-r
	
===end-group===

===start-group=== "routine yo-yo tests"
	
	--test-- "ry1"
	--assert 1 = ry1-r 1
	
	--test-- "ry4"
	--assert ry4-r true 
	--assert not ry4-r false
	
===end-group===	

===start-group=== "routine return local tests"
	
	--test-- "rrl1"
	--assert 1 = rrl1-r
	
	--test-- "rrl4"
	--assert rrl4-r true 
	
===end-group===	

===start-group=== "routine simple tests"
	
	--test-- "rs1"
	--assert 2 = rs1-r 1
	
	--test-- "rs4"
	--assert rs4-r false 
	--assert not rs4-r true
	
===end-group===	

===start-group=== "routine arguments typechecking tests"
	
	--test-- "rtc1"	--assert error? try [rtc1 %fi/le [2 3] 1.5]
	--test-- "rtc2"	--assert 123 = rtc1 "string" [2 3] 1.5
	--test-- "rtc3"	--assert 123 = rtc2 %fi/le [2 3] 1.5
	--test-- "rtc4"	--assert error? try [rtc3 [] [2 3] 1.5]
	--test-- "rtc5"	--assert 123 = rtc3 'pa/th [2 3] 1.5

	do [
	--test-- "rtc11" --assert error? try [rtc1 %fi/le [2 3] 1.5]
	--test-- "rtc12" --assert 123 = rtc1 "string" [2 3] 1.5
	--test-- "rtc13" --assert 123 = rtc2 %fi/le [2 3] 1.5
	--test-- "rtc14" --assert error? try [rtc3 [] [2 3] 1.5]
	--test-- "rtc15" --assert 123 = rtc3 'pa/th [2 3] 1.5
	]

===end-group===	

===start-group=== "routine reported issues"

	--test-- "rri1 - issue #468"
	--assert 0 = rri1-r

	--test-- "rri2 - issue #5145"
	--assert 1 = set-quiet 'x 1

===end-group===

===start-group=== "routine #call with a casted argument"

	--test-- "rca1"
		rca1-r "abc"
		--assert "abc" = rca-value

	--test-- "rca2 - in parentheses"
		rca2-r "def"
		--assert "def" = rca-value

===end-group===

===start-group=== "routine locals past 31 stack slots and the GC"

	--test-- "rgc1"
	--assert 1 = rgc1-r

	--test-- "rgc2 - after a float! ending the first 31 slots"
	--assert 1 = rgc2-r

	--test-- "rgc3 - struct value local with byte! fields"
	--assert 1 = rgc3-r

	--test-- "rgc4 - struct value argument with byte! fields"
	--assert 1 = rgc4-r

===end-group===
	
~~~end-file~~~
