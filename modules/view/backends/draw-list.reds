Red/System [
	Title:	"Values the Draw contexts keep from a command to the next"
	Author: "Nenad Rakocevic"
	File: 	%draw-list.reds
	Note:	"Used by every Draw backend"
	Tabs: 	4
	Rights: "Copyright (C) 2026 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

draw-list: context [							;-- records of unit bytes in a byte series, used by index: push and
												;-- draw-begin note the count, pop and draw-end cut back to it
	make: func [								;-- a new empty list; its owner keeps the node with collector/keep
		unit	[integer!]						;-- in a GC callback, as the GC moves nodes
		return:	[node!]
	][
		alloc-bytes 16 * unit
	]

	count: func [								;-- number of records; list can be null
		list	[node!]
		unit	[integer!]
		return:	[integer!]
		/local
			s	[series!]
	][
		if null? list [return 0]
		s: as series! list/value
		((as-integer s/tail) - (as-integer s/offset)) / unit
	]

	add: func [									;-- room for size bytes at the end, valid until the next Red allocation
		list	[node!]
		size	[integer!]
		return:	[byte-ptr!]
	][
		alloc-tail-unit as series! list/value size
	]

	pick: func [								;-- record i, valid until the next Red allocation
		list	[node!]
		i		[integer!]
		unit	[integer!]
		return:	[byte-ptr!]
		/local
			s	[series!]
	][
		s: as series! list/value
		(as byte-ptr! s/offset) + (i * unit)
	]

	cut: func [									;-- keeps the first n records; list can be null
		list	[node!]
		n		[integer!]
		unit	[integer!]
		/local
			s	[series!]
	][
		if null? list [exit]
		s: as series! list/value
		s/tail: as cell! (as byte-ptr! s/offset) + (n * unit)
	]
]

shadow-chain: context [							;-- every `shadow` of the Draw contexts, one shadow! record each;
	list: as node! 0							;-- a context's shadows are its records head..head + cnt - 1

	count: func [return: [integer!]][draw-list/count list size? shadow!]

	on-gc-mark: does [collector/keep as int-ptr! :list]	;-- keeps the list and updates list if the GC moves its node

	new-record: func [							;-- a record added at the end, valid until the next Red allocation
		return:	[shadow!]
	][
		if null? list [
			list: draw-list/make size? shadow!
			collector/register as int-ptr! :on-gc-mark
		]
		as shadow! draw-list/add list size? shadow!
	]

	record: func [								;-- record i, valid until the next Red allocation
		i		[integer!]
		return:	[shadow!]
	][
		as shadow! draw-list/pick list i size? shadow!
	]

	cut: func [n [integer!]][draw-list/cut list n size? shadow!]	;-- keeps the first n records
]
