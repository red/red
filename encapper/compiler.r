REBOL [
	Title:   "Red compiler"
	Author:  "Nenad Rakocevic"
	File: 	 %compiler.r
	Tabs:	 4
	Rights:  "Copyright (C) 2011-2018 Red Foundation. All rights reserved."
	License: "BSD-3 - https://github.com/red/red/blob/master/BSD-3-License.txt"
]

do-cache %system/compiler.r

red: context [
	verbose:	   0									;-- logs verbosity level
	job: 		   none									;-- reference the current job object
	script-name:   none
	script-path:   none
	script-file:   none									;-- #system metadata for R/S loader
	main-path:	   none
	runtime-path:  %runtime/
	include-stk:   make block! 3
	included-list: make block! 20
	script-stk:	   make block! 10
	needed:		   make block! 4
	symbols:	   make hash! 1000
	globals:	   make hash! 1000						;-- words defined in global context
	aliases: 	   make hash! 100
	exec-symbols:  make hash! 500						;-- symbols reached through exec/ (shadowed by a local): declared in exec
	frame-names:   make block! 1000						;-- [function source-word symbol...] for frames of context/renamed functions
	contexts:	   make hash! 100						;-- storage for statically compiled contexts
	ctx-stack:	   make block! 8						;-- contexts access path
	shadow-funcs:  make block! 1000						;-- shadow functions contexts [symbol object! ctx...]
	objects:	   make block! 600						;-- shadow objects contexts [name object! ctx...]
	obj-stack:	   to path! 'objects					;-- current object access path
	container-obj?: none								;-- closest wrapping object
	func-objs:	   none									;-- points to 'objects first in-function object
	paths-stack:   make block! 4						;-- stack of generated code for handling dual codepaths for paths
	native-ts:	   make block! 200						;-- prepared native! typesets: [name [<ts-list>] ...]
	rebol-gctx:	   bind? 'rebol
	expr-stack:	   make block! 8
	current-call:  none
	currencies:	   none									;-- extra user-defined currency codes from script's header
	
	unless value? 'Red [red: none]						;-- for %preprocessor to load
	
	lexer: 		   do bind load-cache %encapper/lexer.r 'self
	extracts:	   do bind load-cache %utils/extractor.r 'self
	redbin:		   do bind load-cache %utils/redbin.r 'self
	preprocessor:  do-cache file: %utils/preprocessor.r
	preprocessor:  do preprocessor/expand/clean load-cache file none ;-- apply preprocessor on itself
	
	sys-global:    make block! 1
	lit-vars: 	   reduce [
		'block	   make hash! 1000
		'string	   make hash! 1000
		'context   make hash! 1000
		'typeset   make hash! 100
	]
	 
	pc: 		   none
	locals:		   none
	locals-stack:  make block! 32
	output:		   make block! 100
	sym-table:	   make block! 1000
	literals:	   make block! 1000
	declarations:  make block! 1000
	boot-extras:   make block! 100
	bodies:		   make block! 1000
	ssa-names: 	   make block! 10						;-- unique names lookup table (SSA form)
	types-cache:   make hash!  100						;-- store compiled typesets [types array name...]
	last-type:	   none
	return-def:    to-set-word 'return					;-- return: keyword
	encapped:	   make block! 1
	s-counter:	   0									;-- series suffix counter
	depth:		   0									;-- expression nesting level counter
	max-depth:	   0
	root-slots:	   0									;-- extra root block slots counter
	booting?:	   none									;-- YES: compiling boot script
	nl: 		   newline
	set 'float!	   'float								;-- type names not defined in Rebol
	set 'handle!   'handle
	comment-marker: '------------|
 
	unboxed-set:   [integer! char! float! float32! logic!]
	block-set:	   [block! paren! path! set-path! lit-path!]	;@@ missing get-path!
	string-set:	   [string! binary!]
	series-set:	   union block-set string-set
	
	actions: 	   make block! 100
	op-actions:	   make block! 20
	keywords: 	   make block! 10
	
	actions-prefix: to path! 'actions
	natives-prefix: to path! 'natives
	
	intrinsics:   [
		if unless either any all while until loop repeat
		forever foreach forall func function does has
		exit return switch case routine set get reduce
		context object construct try break continue
		remove-each
	]
	
	logic-words:  [true false yes no on off]
	
	word-iterators: [repeat foreach forall remove-each]	;-- only the ones using word(s) as counter(s)
	
	iterators: [loop until while repeat foreach forall forever remove-each]
	
	standard-modules: load-cache %encapper/modules.r

	func-constructors: [
		'func | 'function | 'does | 'has | 'routine | 'make 'function!
	]

	functions: make hash! [
	;---name--type--arity----------spec----------------------------refs--
		make [action! 2 [type [datatype! word!] spec [any-type!]] #[none]]	;-- must be pre-defined
	]
	
	make-keywords: does [
		foreach [name spec] functions [
			if spec/1 = 'intrinsic! [
				repend keywords [name reduce [to word! join "comp-" name]]
			]
		]
		bind keywords self
	]

	set-last-none: does [copy [stack/reset none/push-last]]	;-- copy required for R/S line counting injection

	--not-implemented--: does [print "Feature not yet implemented!" halt]
	
	quit-on-error: does [
		clean-up
		if system/options/args [quit/return 1]
		halt
	]
	
	cut-lines: func [s [string!] n [integer!] /local c p][
		c: 0
		parse s [any [#"^/" p: (if n <= (c: c + 1) [append clear p "...]"]) | skip]]
		s
	]

	throw-error: func [err [word! string! block!] /near code [block!]][
		print [
			"*** Compilation Error:"
			either word? err [
				join uppercase/part mold err 1 " error"
			][reform err]
			"^/*** in file:" any [attempt [to-local-file script-name] "??"]
			;either locals [join "^/*** in function: " func-name][""]
		]
		if pc [
			print [
				;"*** at line:" calc-line lf
				"*** near:" cut-lines mold any [code copy/part pc 8] 40
			]
		]
		quit-on-error
	]

	fail: func [err [string! block!] /near code [block!]][
		print ["*** Compiler Internal Error:" reform err]
		if pc [
			print [
				;"*** at line:" calc-line lf
				"*** near:" mold any [code copy/part pc 8]
			]
		]
		quit-on-error
	]
	
	dispatch-ctx-keywords: func [original [any-word! none!] /with alt-value][
		if path? alt-value [alt-value: alt-value/1]
		
		switch/default any [alt-value pc/1][
			func	  [comp-func]
			function  [comp-function]
			has		  [comp-has]
			does	  [comp-does]
			routine	  [comp-routine]
			construct [comp-construct]
			object
			context	  [
				either obj: is-object? pc/2 [
					comp-context/with/extend original obj
				][
					comp-context/with original
				]
			]
		][no]
	]
	
	relative-path?: func [file [file!]][
		not find "/~" first file
	]
	
	process-include-paths: func [code [block!] /local rule file saved-script-path][
		saved-script-path: script-path
		parse code rule: [
			some [
				#include file: (
					script-path: any [script-path main-path]
					if all [script-path relative-path? file/1][
						file/1: clean-path join script-path file/1
					]
					unless empty? script-stk [
						insert next file reduce [#script last script-stk]
					]
				)
				| into rule
				| skip
			]
		]
		script-path: saved-script-path
	]
	
	process-calls: func [code [block!] /global /local rule pos mark][
		parse code rule: [
			some [
				#call pos: (
					mark: tail output
					process-call-directive pos/1 to logic! global
					change/part back pos mark 2
					clear mark
				)
				| #get pos: (process-get-directive pos/1 back pos)
				| into rule
				| skip
			]
		]
	]
	
	process-routine-calls: func [code [block!] ctx [word!] ignore [block!] obj [object!] /local rule name][
		parse code rule: [
			some [
				name: word! (
					if all [in obj name/1 not find ignore name/1][
						name/1: decorate-obj-member name/1 ctx
					]
				)
				| path! | set-path! | lit-path!
				| into rule
				| skip
			]
		]
	]
	
	preprocess-strings: func [code [block!] /local rule s][  ;-- re-encode strings for Red/System
		parse code rule: [
			any [
				s: string! (lexer/decode-UTF8-string s/1)
				| into rule
				| skip
			]
		]
	]
	
	convert-to-block: func [mark [block!]][
		change/part/only mark copy/deep mark tail mark	;-- put code between [...]
		clear next mark									;-- remove code at "upper" level
	]
	
	insert-head-last: func [body [block!] /local mark][
		mark: tail output
		do body
		insert mark/-1 mark
		clear mark
	]
	
	to-nibbles: func [src [string!] /local out][
		out: make string! 11
		foreach [high low] src [
			append out to char! add
				shift/left (to integer! high - #"0") 4
				to integer! low - #"0"
		]
		out
	]
	
	to-currency-code: func [code [string!] /local pos][
		code: to word! code
		case [
			pos: find extracts/currencies code [index? pos]
			all [currencies pos: find currencies code][(index? pos) + length? extracts/currencies]
			code = '... [0]
			'else [throw-error ["unknown money! currency" code ", add it to the Currencies: header."]]
		]
	]
	
	any-function?: func [value [word!]][
		find [native! action! op! function! routine!] value
	]
	
	scalar?: func [expr][
		find [
			unset!
			none!
			logic!
			datatype!
			char!
			integer!
			decimal!
			refinement!
			issue!
			lit-word!
			word! 
			get-word!
			set-word!
			pair!
			time!
			date!
		] type?/word :expr
	]
	
	local-bound?: func [original [any-word!] /local obj][
		all [
			not empty? locals-stack
			rebol-gctx <> obj: bind? original
			find shadow-funcs obj
		]
	]
	
	local-word?: func [name [word!]][
		all [not empty? locals-stack find last locals-stack name]
	]
	
	;-- lexer's special encodings use chars that a source issue cannot start with (after any leading "!")
	unicode-char?:  func [value][value/1 = #"\"]
	float-special?: func [value][value/1 = #","]
	tuple-value?:	func [value][value/1 = #"%"]
	money-value?:	func [value][value/1 = #"$"]
	ref-value?:		func [value][value/1 = #"@"]
	type-value?:	func [value][all [value/1 = #"!" value/2 = #","]]
	time-value?:	func [value][all [value/1 = #"!" value/2 = #"%"]]	;-- a time too big for R2's time!
	percent-value?: func [value][all [not ref-value? value #"%" = last value]]
	
	date-special?:  func [value][all [block? value value/1 = #!\date!]]
	map-value?:     func [value][all [block? value value/1 = #!\map!]]
	point-value?:   func [value][all [block? value value/1 = #!\point!]]
	plain-block?:   func [value][						;-- not a literal encoded as a block
		all [block? value not any [date-special? value map-value? value point-value? value]]
	]
	
	insert-lf: func [pos][
		new-line skip tail output pos yes
	]
	
	emit: func [value][
		either block? value [append output value][append/only output value]
	]
		
	emit-src-comment: func [pos [block! paren! none!] /with cmt [string!]][
		unless cmt [
			cmt: trim/lines mold/only/flat clean-lf-deep copy/deep/part pos offset? pos pc
		]
		if 50 < length? cmt [cmt: append copy/part cmt 50 "..."]
		emit reduce [
			comment-marker (cmt)
		]
	]
	
	find-ssa: func [name [word!]][find/skip ssa-names name 2]
	
	select-ssa: func [name [word!] /local pos][
		all [pos: find/skip ssa-names name 2 pos/2]
	]
	
	parent-object?: func [obj [object!]][
		all [not empty? locals-stack (next first obj) = container-obj?]
	]
	
	find-binding: func [original [any-word!] /local ctx idx obj][
		all [
			ctx: all [
				rebol-gctx <> obj: bind? original
				any [select objects obj select shadow-funcs obj]
			]
			any [
				attempt [idx: get-word-index/with to word! original ctx]
				all [									;-- an object's SELF: no slot, index -1
					word? :original
					original = 'self
					select objects obj
					idx: -1
				]
			]
			reduce [ctx idx]
		]
	]
	
	select-object: func [ctx [word!] /local pos][
		pos: find objects ctx
		either object? pos/2 [pos/2][pos/-1]
	]
	
	bind-function: func [body [block!] shadow [object!] /local self* rule pos][
		bind body shadow
		if 1 < length? obj-stack [
			self*: in do obj-stack 'self				;-- rebind SELF to the wrapping object
			
			parse body rule: [
				any [pos: 'self (pos/1: self*) | into rule | skip]
			]
		]
	]
	
	get-word-index: func [name [word!] /with c [word!] /local ctx pos list][
		if with [
			ctx: select contexts c
			return either pos: find ctx name [(index? pos) - 1][none]
		]
		list: tail ctx-stack
		until [											;-- search backward in parent contexts
			list: back list
			ctx: select contexts list/1
			if pos: find ctx name [
				return (index? pos) - 1					;-- 0-based access in context table
			]
			head? list
		]
		throw-error ["Should not happen: not found context for word: " mold name]
	]
	
	emit-word-ref: func [name [any-word!] /no-prefix /local obj idx ctx][
		case [
			rebol-gctx = obj: bind? name [
				emit either no-prefix [decorate-symbol name][prefix-exec name]
			]
			all [ctx: select objects obj attempt [idx: get-word-index/with name ctx]][
				emit 'word/push-local
				emit either parent-object? obj ['octx][ctx] ;-- optional parametrized context reference (octx)
				emit idx
			]
			ctx: select shadow-funcs obj [
				emit 'word/push-local
				emit ctx
				emit get-word-index name					;@@ replace that
			]
			'else [throw-error ["Should not happen: undefined context for word:" name]]
		]
	]
	
	emit-push-from: func [
		name [any-word!] original [any-word!] type [word!] actions [block!]
		/local ctx obj idx
	][
		either all [
			ctx: all [
				rebol-gctx <> obj: bind? original
				select objects obj
			]
			attempt [idx: get-word-index/with name ctx]
		][
			emit append to path! type actions/1
			emit either parent-object? obj ['octx][ctx] ;-- optional parametrized context reference (octx)
			emit idx
			insert-lf -3
		][
			emit append to path! type actions/2
			emit prefix-exec name
			insert-lf -2
		]
	]
	
	emit-push-word: func [name [any-word!] original [any-word!] /local type ctx obj][
		type: to word! form type? :name
		name: to word! :name
		
		either all [
			rebol-gctx <> obj: bind? original
			ctx: select shadow-funcs obj
			name <> 'self
		][
			emit append to path! type 'push-local
			emit ctx
			emit get-word-index name					;@@ replace that 
			insert-lf -3
		][
			emit-push-from name original type [push-local push]
		]
	]
	
	emit-set-top: func [name [any-word!] original [any-word!] /local obj ctx idx][
		name: to word! name
		either all [
			rebol-gctx <> obj: bind? original
			ctx: select shadow-funcs obj
			name <> 'self
		][
			either all [not empty? ctx-stack ctx <> last ctx-stack][
				emit [set-top* word/from]				;-- outer function's local: context may be inactive
				emit ctx
				emit get-word-index name
				insert-lf -4
			][
				emit 'set-top-in*						;-- fused set-word for function locals
				emit ctx
				emit get-word-index name
				insert-lf -3
			]
		][
			either all [
				ctx: all [
					rebol-gctx <> obj: bind? original
					select objects obj
				]
				attempt [idx: get-word-index/with name ctx]
			][
				emit 'word/set-in-ctx					;-- fused set-word for object fields
				emit either parent-object? obj ['octx][ctx]
				emit idx
				insert-lf -3
			][
				emit 'set-top*							;-- fused set-word, global word
				emit prefix-exec name
				insert-lf -2
			]
		]
	]

	logic-literals: [true yes on false no off]			;-- never rebound (sealed by language policy)

	emit-get-word: func [name [word!] original [any-word!] /any? /literal /local new obj ctx][
		if all [									;-- fold true/false/none/... into a direct literal push
			not literal
			not any?
			rebol-gctx = bind? original
			any [name = 'none find logic-literals name]
		][
			either name = 'none [
				emit 'none/push
				insert-lf -1
			][
				emit 'logic/push
				emit either find [true yes on] name ['true]['false] ;-- the R/S logic! literal word
				insert-lf -2
			]
			exit
		]
		either all [
			rebol-gctx <> obj: bind? original
			ctx: select shadow-funcs obj
		][
			either all [not empty? ctx-stack ctx <> last ctx-stack][
				emit 'word/get-local
				emit ctx
				emit get-word-index name				;-- word from another function context
				insert-lf -3
				exit
			][
				emit 'stack/push						;-- local word
			]
			emit decorate-symbol/no-alias name
		][
			if all [new: select-ssa name not find-function new new][name: new]
			emit case [									;-- global word
				all [
					literal
					obj = rebol-gctx
				][
					'get-word/get
				]
				any?  ['word/get-any]
				'else [
					emit-push-from name name 'word [get-local get]
					exit
				]
			]
			emit decorate-symbol name
		]
		insert-lf -2
	]
	
	get-path-word: func [
		original [any-word!] blk [block!] get? [logic!] first? [logic!]
		/local name new obj ctx idx
	][
		name: to word! original
		
		either all [
			rebol-gctx <> obj: bind? original
			find shadow-funcs obj
		][
			either get? [
				append blk decorate-symbol/no-alias name ;-- local word, point to value slot
			][
				append blk [as cell! get-root]
				append blk redbin/emit-word/root name select objects obj none
			]
		][
			if all [new: select-ssa name not find-function new new][name: new]
			either get? [
				either all [
					rebol-gctx <> obj
					ctx: select objects obj
					attempt [idx: get-word-index/with name ctx]
				][
					repend blk [
						pick [word/get-local word/push-local] get-word? original	;-- a get-word step: its value
						either parent-object? obj ['octx][ctx] ;-- optional parametrized context reference (octx)
						idx
					]
				][	
					unless first? [append/only blk '_context/get]
					append/only blk prefix-exec name
				]
			][
				append blk [as cell! get-root]
				append blk redbin/emit-word/root name none none
			]
			
		]
		blk
	]

	frame-kinds: make block! 8							;-- tracks open frame kinds for matching closers

	emit-open-frame: func [name [word!] /with type ctx-name /local symbol][
		symbol: either name = 'try-all ['try][name]
		unless any [find/skip frame-names symbol 3 find symbols symbol][add-symbol symbol]
		either any [
			type = 'function!
			'function! = all [
				not with
				type: find functions name
				first first next type
			]
		][
			emit 'stack/mark-func
			emit frame-symbol symbol
			emit get-func-ctx name ctx-name
			insert-lf -3
			append frame-kinds 'func
		][
			emit case [
				find iterators name ['stack/mark-loop]
				name = 'try			['stack/mark-try]
				name = 'try-all		['stack/mark-try-all]
				name = 'catch		['stack/mark-catch]
				'else				['stack/mark-native]
			]
			emit frame-symbol symbol
			insert-lf -2
			append frame-kinds 'other
		]
	]

	emit-close-frame: func [/last /local kind][
		kind: any [take/last frame-kinds 'other]
		emit either kind = 'func [					;-- function! frames restore ctx/values on close
			pick [stack/unwind-func-last stack/unwind-func] to logic! last
		][
			pick [stack/unwind-last stack/unwind] to logic! last
		]
		insert-lf -1
	]
	
	emit-stack-reset: does [
		unless find/only [stack/reset stack/unwind-flush] last output [ ;-- already clean: avoid doubled resets
			emit 'stack/reset
			insert-lf -1
		]
	]

	flush-statement-tail: does [					;-- statement value is discarded: fuse the trailing cleanup
		case [
			'stack/unwind = last output [
				change/only back tail output 'stack/unwind-flush
			]
			'stack/unwind-last = last output [		;-- statement-level loops: propagated value is dead
				change/only back tail output 'stack/unwind-flush
			]
			'stack/unwind-func = last output [		;-- function! frames keep their restoring closer
				change/only back tail output 'stack/unwind-func-flush
			]
			'set-top* = pick tail output -2 [
				change skip tail output -2 'set-top-flush*
			]
			'set-top-in* = pick tail output -3 [
				change skip tail output -3 'set-top-in-flush*
			]
			'word/set-in-ctx = pick tail output -3 [
				change skip tail output -3 'set-in-ctx-flush*
			]
			'else [emit-stack-reset]
		]
	]
	
	emit-dyn-check: does [
		;emit 'stack/check-call
		;insert-lf -1
	]
	
	build-exception-handler: has [body][
		body: make block! 8
		append body [
			0					[0]
		]
		unless find expr-stack 'while-cond [
			either empty? intersect iterators expr-stack [
				append body [
					RED_THROWN_BREAK
					RED_THROWN_CONTINUE [re-throw]
				]
			][
				append body [
					RED_THROWN_BREAK    [system/thrown: 0 break]
					RED_THROWN_CONTINUE [system/thrown: 0 continue]
				]
			]
		]
		append body [
			RED_THROWN_RETURN
		]
		append/only body pick [
			[re-throw]
			[stack/unroll stack/FRAME_FUNCTION system/thrown: 0 exit]
		] empty? locals-stack
		
		append body [
			RED_THROWN_EXIT
		]
		append/only body pick [
			[re-throw]
			[stack/unroll stack/FRAME_FUNCTION system/thrown: 0 exit]
		] empty? locals-stack

		append body [
			default [re-throw]
		]
		reduce [body]
	]
	
	emit-function: func [name [word!] /with ctx-name [word!]][
		emit decorate-func name
		insert-lf either with [emit ctx-name -2][-1]
	]
	
	emit-action: func [name [word!] /with options [block!]][
		emit join actions-prefix to word! join name #"*"
		insert-lf either with [
			emit options
			-1 - length? options
		][
			-1
		]
	]
	
	emit-native: func [name [word!] /with options [block!] /applied code [block!] /local wrap? pos body][
		if wrap?: to logic! find [parse do] name [
			emit compose [
				assert system/thrown = 0
				(either applied [first [system/thrown:]]['switch])
			]
		]
		either applied [
			emit code
			insert-lf -2
			if wrap? [
				emit [switch system/thrown]
				insert-lf -2
			]
		][
			emit join natives-prefix to word! join name #"*"
			emit 'true										;-- request run-time type-checking
			pos: either with [
				emit options
				-2 - length? options
			][
				-2
			]
			insert-lf pos - pick [1 0] wrap?
		]
		if wrap? [
			emit build-exception-handler
			emit [
				system/thrown: 0
			]
		]
	]
	
	emit-exit-function: does [
		emit [
			stack/unroll stack/FRAME_FUNCTION
			exit
		]
		insert-lf -3
	]
	
	emit-deep-check: func [path [series!] fpath [path!] /sealed /local obj-stk list check check2 obj top? parent-ctx][
		check:  [
			'object/unchanged?
				prefix-exec path/1						;-- word (object! value)
				third obj: find objects do obj-stk		;-- class id (integer!)
		]
		check2: [
			'object/unchanged2?
				parent-ctx								;-- ctx (node!)
				get-word-index/with path/1 parent-ctx	;-- object slot in parent's ctx
				third obj: find objects do obj-stk		;-- class id
		]
		obj-stk: copy/part fpath (index? find fpath path/1) - 1
		obj-stk/1: either find-contexts path/1 ['func-objs]['objects]

		either 2 = length? path [
			append obj-stk path/1
			reduce check
		][
			list: make block! 3 * length? path
			while [not tail? next path][
				append obj-stk path/1
				either all [sealed head? path][			;-- sealed root object: no guard
					obj: find objects do obj-stk
				][
					repend list get pick [check check2] head? path
				]
				parent-ctx: obj/2
				path: next path
			]
			either sealed [
				either 4 = length? list [list][			;-- a single guard needs no ALL
					new-line/all/skip list on 4
					reduce ['all list]
				]
			][
				new-line list on
				new-line skip list 3 on
				new-line/all/skip skip list 3 on 4
				reduce ['all list]
			]
		]
	]
	
	sealed-objects: [system]							;-- shape-frozen objects: compiled path reads skip their own
														;-- object/unchanged? guard (Red language policy); objects held
														;-- in their fields can be replaced, so those keep their guards
	sealed-path?: func [path [series! path!] /local w][
		all [
			word? w: path/1
			find sealed-objects w
			rebol-gctx = bind? w
		]
	]

	get-native-ID: func [name [word!] native? [logic!] /local id][
		name: join pick ["NAT_" "ACT_"] native? replace/all uppercase form name #"-" #"_"
		id: select extracts/definitions to-word name
		unless integer? id [fail ["get-native-ID failed on:" name native?]]
		id
	]
	
	get-RS-type-ID: func [name [word! datatype!] /word /local type][ ;-- Red type name to R/S type ID
		name: either datatype? name [form name][
			head remove back tail form name				;-- remove ending #"!"
		]
		replace/all name #"-" #"_"
		type: to word! uppercase head insert name "TYPE_"
		either word [type][select extracts/definitions type]
	]
	
	make-typeset: func [
		spec [block!] option [block! none!] f-spec [block!] native? [logic!]
		/local bs ts word bit idx name
	][
		spec: sort spec									;-- sort types to reduce cache misses
		
		either bs: find/only/skip types-cache spec 4 [
			ts: bs/2
			name: bs/3
		][
			ts: copy [0 0 0]

			foreach type spec [
				unless block? type [
					if type = 'red/cell! [type: 'any-type!]	;-- coming from routines
					type: either word: in extracts/scalars type [get word][reduce [type]]

					foreach word type [
						bit: get-RS-type-ID name: word
						unless bit [throw-error/near ["invalid datatype name:" name] f-spec]
						idx: (bit / 32) + 1
						poke ts idx ts/:idx or shift/logical -2147483648 bit and 255
					]
				]
			]
			forall ts [ts/1: to integer! to-bin32 ts/1]	;-- convert to little-endian values
			
			idx: redbin/emit-typeset/root ts/1 ts/2 ts/3
			redirect-to literals [
				name: decorate-series-var 'ts
				emit compose [(to set-word! name) as red-typeset! get-root (idx)]
				insert-lf -5
			]
			append types-cache reduce [spec ts name idx]
		]
		spec: either option [
			option: to word! join "~" clean-lf-flag option/1
			reduce ['type-check-alt option name]
		][
			reduce ['type-check name]
		]
		if native? [
			clear back tail spec
			append spec compose [as red-typeset! get-root (any [idx bs/4])]
		]
		spec
	]
	
	const-typeset-bits: func [						;-- typeset bits for a pure base-datatype spec, else none
		spec [block!] /local ts type word bit idx
	][
		ts: copy [0 0 0]
		foreach type spec [
			if block? type [return none]			;-- not a flat datatype list
			if all [any-word? type rebol-gctx <> bind? type][return none] ;-- locally bound word: its value is a runtime one
			type: either word: in extracts/scalars type [get word][reduce [type]]
			foreach word type [
				bit: get-RS-type-ID word
				unless bit [return none]				;-- not a base datatype (e.g. a typeset word): don't fold
				idx: (bit / 32) + 1
				poke ts idx ts/:idx or shift/logical -2147483648 bit and 255
			]
		]
		forall ts [ts/1: to integer! to-bin32 ts/1]
		ts
	]

	emit-type-checking: func [name [word!] spec [block!] /native /local pos type blk][
		unless native [name: to word! next form name]	;-- remove prefix decoration
		
		either pos: any [
			find spec name
			find spec to lit-word! name
		][
			type: case [
				all [block? pos/2 not empty? pos/2]	[pos/2]
				all [string? pos/3 block? pos/3]	[pos/3]
				'else 								[[default!]]
			]
			blk: make-typeset type find/reverse pos refinement! spec to logic! native
			if all [type = [default!] blk/1 = 'type-check][ ;-- only unset! can fail: cheaper check
				blk: copy [unset-check*]
			]
			blk
		][
			none
		]
	]
	
	symbol-index?: 	func [spec [block!] name [word!] /local c p][
		c: 0
		parse spec [
			some [
				p: [word! | refinement! | lit-word! | get-word!]
				   (if name = to word! p/1 [return c] c: c + 1)
				| skip
			]
		]
		fail ["symbol" mold name "not found in local context:" mold spec]
	]
	
	emit-argument-type-check: func [
		index [integer!] name [word!] slot [block! word! path!]
		/local spec count arg
	][
		spec: functions/:name/3
		count: 0
		forall spec [
			if find [word! lit-word! get-word!] type?/word spec/1 [
				either count = index [arg: spec/1 break][count: count + 1]
			]
		]

		emit emit-type-checking/native arg spec
		emit index
		emit slot
		insert-lf -7
	]
	
	get-func-ctx: func [name [word!] obj [word! none!] /local original alter entry][
		original: name
		if all [obj not find form name form obj][
			name: to word! rejoin [obj "~" clean-lf-flag name]
		]
		all [
			alter: get-prefix-func name
			find-function decorate-func alter name
			name: alter
		]
		all [alter: select-ssa name name: alter]
		any [
			all [
				entry: any [
					find shadow-funcs decorate-func name
					find shadow-funcs decorate-func original
				]
				decorate-exec-ctx entry/3
			]
			'null
		]
	]
	
	get-counter: does [s-counter: s-counter + 1]
	
	clean-lf-deep: func [blk [block! paren!] /local pos][
		blk: copy/deep blk
		parse blk rule: [
			pos: (new-line/all pos off)
			into rule | skip
		]
		blk
	]

	clean-lf-flag: func [name [word! lit-word! set-word! get-word! refinement!]][
		mold/flat to word! name
	]
	
	prefix-func: func [word [word!] /with path][
		if 1 < length? obj-stack [
			path: any [obj-func-call? word next any [path obj-stack]]
			word: decorate-obj-member word path
		]
		word
	]
	
	prefix-exec: func [word [word!]][
		either any [empty? locals-stack not find-contexts word][
			decorate-symbol word
		][
			decorate-exec-ctx decorate-symbol word ;-- 'exec prefix to access the word! and not the local value
		]
	]
	
	frame-symbol: func [name [word!] /local pos][		;-- symbol of the word naming the call frames of function `name`
		either pos: find/skip frame-names name 3 [		;-- context or renamed function: its source word's symbol
			either all [not empty? locals-stack find-contexts pos/2][decorate-exec-ctx pos/3][pos/3]
		][
			prefix-exec name
		]
	]
	
	add-frame-name: func [name [word!] src [word!] /local pos][	;-- `name` frames will use the symbol of its source word
		unless local-word? src [add-symbol src]			;-- not a local word: its case variant would get no alias
		if pos: find/case/skip symbols src 2 [repend frame-names [name src pos/2/1]]
	]
	
	generate-anon-name: has [name][
		add-symbol name: to word! rejoin ["~anon" get-counter #"~"]
		name
	]
	
	decorate-obj-member: func [word [word!] path /local value][
		parse value: mold path [some [p: #"/" (p/1: #"~") | skip]]
		to word! rejoin [value #"~" word]
	]
	
	decorate-type: func [type [word!]][
		to word! join "red-" mold/flat type
	]
	
	decorate-exec-ctx: func [name [word!]][
		if #"~" = first form name [						;-- a symbol reached past a local of the same name:
			unless find exec-symbols name [append exec-symbols name]	;-- keep it declared in exec
		]
		append to path! 'exec name
	]
	
	split-symbols: func [/local root pos][				;-- returns the symbol table to emit at R/S root level
		root: copy sym-table							;-- (no exec/ decoration, same word/load order); sym-table
		clear sym-table									;-- keeps the symbols reached through exec/, as copies
		pos: root
		while [not tail? pos][
			if find exec-symbols to word! pos/1 [
				repend sym-table [pos/1 to path! reduce ['system 'words to word! clean-lf-flag pos/1]]
				new-line skip tail sym-table -2 on
			]
			pos: skip pos 3
		]
		root
	]
	
	decorate-symbol: func [name [word!] /no-alias /local pos][
		if all [not no-alias not local-word? name pos: find/case/skip aliases name 2][name: pos/2]
		to word! join "~" clean-lf-flag name
	]
	
	decorate-func: func [name [word!] /strict /local new][
		if all [not strict new: select-ssa name][name: new]
		to word! join "f_" clean-lf-flag name
	]
	
	decorate-series-var: func [name [word!] /local new list][
		new: to word! append append mold/flat name "||" get-counter
		list: select lit-vars select [blk block str string ctx context ts typeset] name
		if all [list not find list new][append list new]
		new
	]
	
	declare-variable: func [name [string! word!] /init value /local var set-var][
		set-var: to set-word! var: to word! name

		unless find declarations set-var [
			repend declarations [set-var any [value 0]]	;-- declare variable at root level
			new-line skip tail declarations -2 yes
		]
		reduce [var set-var]
	]
	
	add-symbol: func [name [word!] /only /with original /local sym id alias][
		unless find/case symbols name [
			if find symbols name [
				if find/case/skip aliases name 2 [exit]
				alias: decorate-series-var name
				repend aliases [name alias]
			]
			sym: decorate-symbol name
			id: 1 + ((length? symbols) / 2)
			unless only [repend symbols [name reduce [sym id]]]
			repend sym-table [
				to set-word! sym 'word/load mold any [original name]
			]
			root-slots: root-slots + 1
			new-line skip tail sym-table -3 on
		]
	]
	
	add-global: func [name [word!]][
		unless any [
			local-word? name
			find globals name
		][
			repend globals [name 'unset!]
		]
	]
	
	push-call: func [name [word! tag!]][
		append expr-stack name
	]
	
	pop-call: does [
		remove back tail expr-stack
	]
	
	add-context: func [ctx [block!] /local name][
		append contexts name: decorate-series-var 'ctx
		append/only contexts ctx
		name
	]
	
	push-context: func [ctx [block!] /local name][
		append ctx-stack name: add-context ctx
		name
	]
	
	pop-context: does [
		clear back tail ctx-stack
	]
	
	find-contexts: func [name [word!]][
		ctx: tail ctx-stack
		while [not head? ctx][
			ctx: back ctx
			if find select contexts ctx/1 name [return ctx/1]
		]
		none
	]
	
	to-context-spec: func [spec [block!] /local pos][
		spec: copy spec
		if pos: find spec 'self [remove pos]			;-- avoid setting object/self to none (issue #5687)
		forall spec [spec/1: to set-word! spec/1]
		append spec none
		make object! spec
	]
	
	iterator-pending?: does [
		not empty? intersect expr-stack iterators
	]
	
	join-obj-stack: func [item [word! path!]][
		new-line/all join obj-stack item off
	]
	
	get-obj-base: func [name [any-word!]][
		either local-word? name [func-objs][objects]
	]
	
	get-obj-base-word: func [name [any-word!]][
		either local-word? name ['func-objs]['objects]
	]
	
	find-object: func [spec [word! object!] /by-name][
		case [
			by-name [find/skip get-obj-base spec spec 6]
			'else	[back find/skip next objects spec 6]
		]
	]
	
	find-proto: func [obj [block!] fun [word!] /local proto o multi?][
		if proto: obj/4 [
			all [
				multi?: 2 = length? proto				;-- multiple inheritance case
				in proto/1 fun
				in proto/2 fun
				return obj/1							;-- method redefined in spec
			]
			if in proto/1 fun [return obj/1]			;-- check <spec> prototype
			if o: find-proto find objects proto/1 fun [return o] ;-- recurse into previous prototypes
			
			unless proto/2 [return none]				;-- finish if simple inheritance case
			if in proto/2 fun [return proto/2]			;-- check <base> prototype
			if o: find-proto find objects proto/2 fun [return o] ;-- recurse into previous prototypes
		]
		none
	]
	
	search-obj: func [path [path!] /local search base fpath found?][
		search: [
			fpath: head insert copy path base
			until [									;-- evaluate nested paths from longer to shorter
				remove back tail fpath
				any [
					tail? next fpath
					object? found?: attempt [do fpath]	;-- path evaluates to an object: found!
				]
			]
		]

		base: get-obj-base-word path/1
		do search									;-- check if path is an absolute object path
		if all [not found? 1 < length? obj-stack][
			base: obj-stack
			do search								;-- check if path is a relative object path			
			unless all [
				found?
				find fpath path/1					;-- check if the start of path is in the found path (avoids false positive)
			][
				return none							;-- not an object access path
			]
		]
		reduce [found? fpath base]
	]
	
	object-access?: func [path [series!] /local res][
		either path/1 = 'self [
			bind? path/1
		][
			all [
				1 < length? obj-stack
				in do obj-stack path/1
				insert path next obj-stack			;-- insert prefix into object path
			]
			search-obj to path! path
		]
	]
	
	is-object?: func [expr /local pos][
		unless find [word! get-word! path!] type?/word expr [return none]
		any [
			attempt [do join-obj-stack expr]
			all [path? expr attempt [do head insert copy expr get-obj-base-word expr/1]]
			all [
				find [object! word!] type?/word expr
				pos: find-object/by-name expr
				pos/2
			]
		]
	]
	
	obj-func-call?: func [name [any-word!] /local obj][
		if any [rebol-gctx = obj: bind? name find shadow-funcs obj][return no]
		select objects obj
	]
	
	obj-func-path?: func [
		path [path!]
		/local fpath base symbol found? fun origin name obj info ctx
	][
		either path/1 = 'self [
			found?: bind? path/1
			path: copy path
			path/1: pick find objects found? -1
			fun: head insert copy path 'objects 
			fpath: head clear next copy path
		][
			set [found? fpath base] search-obj to path! path
			unless found? [
				if all [
					not empty? ctx-stack
					info: find-binding path/1
					ctx: find/skip skip objects 2 info/1 6
				][
					path: head insert copy path to word! form ctx/-2
					set [found? fpath base] search-obj to path! path
				]
				unless found? [return none]
			]

			fun: append copy fpath either base = obj-stack [ ;-- extract function access path without refinements
				pick path 1 + (length? fpath) - (length? obj-stack)
			][
				pick path length? fpath
			]
			unless function! = attempt [do fun][return none] ;-- not a function call
			remove fpath								;-- remove 'objects prefix
		]

		obj: 	find objects found?
		origin: find-proto obj last fun
		name:	either origin [select objects origin][obj/2]
		symbol: decorate-obj-member first find/tail fun fpath name

		either find functions symbol [
			fpath: next find path last fpath			;-- point to function name
			reduce [
				either 1 = length? fpath [fpath/1][copy fpath]
				symbol
				obj/2 									;-- object instance ctx name
			]
		][
			none
		]
	]
	
	system-words-path?: func [path [path! set-path!] /local get?][
		if all [
			2 < length? path
			any [
				find/match path 'system/words
				all [get?: get-word? path/1 path/1 = 'system path/2 = 'words]
			]
		][
			remove/part path 2
			if paren? path/1 [path/1: do path/1]
			if get? [path/1: to get-word! path/1]
			either 1 = length? path [
				switch type?/word pc/1: any [attempt [load mold path] path/1][
					set-word!	[comp-set-word]
					word!		[comp-word]
					get-word!	[comp-word/literal]
				]
				path: none
			][
				path/1: bind path/1 'rebol				;-- force binding to global context
			]
		]
		path
	]
	
	push-locals: func [symbols [block!]][
		append/only locals-stack symbols
	]

	pop-locals: does [
		also
			last locals-stack
			remove back tail locals-stack
	]
	
	literal-first-arg?: func [spec [block!]][
		parse spec [
			any [
				word! 		(return no)
				| lit-word! (return yes)
				| get-word! (return yes)
				| /local	(return no)
				| skip
			]
		]
		no
	]
	
	infix?: func [pos [block! paren!] /local specs left][
		all [
			not tail? pos
			word? pos/1
			specs: select functions pos/1
			'op! = specs/1
			not all [									;-- check if a literal argument is not expected
				word? left: pos/-1
				not local-word? left
				specs: select functions left
				literal-first-arg? specs/3				;-- literal arg needed, disable infix mode
			]
		]
	]
	
	convert-types: func [spec [block!] /local value][
		forall spec [
			if spec/1 = /local [break]					;-- avoid processing local variable
			if all [
				block? value: spec/1
				not find [integer! logic! float!] value/1 
			][
				value/1: decorate-type either value/1 = 'any-type! ['value!][value/1]
			]
		]
	]
	
	rewrite-locals: func [code [block!] /local rule s pos word ctx p?][
		parse code rule: [
			some [
				[
					'stack/push (p?: yes)
					| 'set-path* (p?: no)
					| 'eval-path (p?: no)
				] pos: (
					if #"~" = first word: form pos/1 [
						if ctx: find-contexts word: to word! next word [
							pos: either p? [back pos][pos]
							change/part pos reduce [
								'word/get-local ctx get-word-index word
							] pick [2 1] p?
							new-line pos yes
							pos: next pos				;-- skip the value
						]
					]
				) :pos
				| into rule
				| skip
			]
		]
	]
	
	find-function: func [name [word!] original [any-word!] /local entry bound?][
		all [
			entry: find functions name
			any [
				all [not bound?: local-bound? original head? functions]	;-- global case
				all [bound? not head? functions]		;-- local case
			]
			entry
		]
	]

	decode-attributes: func [spec [block!] /local do-error flags][
		do-error: [throw-error ["invalid function spec block:" mold pos]]
		flags: 0
		foreach attrib spec/1 [
			unless word? attrib [do-error]
			flags: switch/default attrib [				;-- keep those flags synced with %runtime/definitions.reds
				trace	 [flags or to-integer #{00000400}]
				no-trace [flags or to-integer #{00000200}]
			][0]
		]
		flags
	]
	
	check-invalid-exit: func [name [word!]][
		if empty? locals-stack [
			pc: back pc
			throw-error [uppercase form name "used outside of a function"]
		]
	]
	
	check-redefined: func [name [word!] original [any-word!] /only /local pos entry obj][
		if all [
			not only
			pos: find-function name original
			not all [									;-- if name is not bound to an object
				rebol-gctx <> obj: bind? original
				not find shadow-funcs obj
			]
		][
			remove/part pos 2							;-- remove previous function definition
		]
		if all [
			pos: find get-obj-base name name
			not all [
				entry: local-bound? original			;-- retrieve shadow function
				block? select entry/3 name				;-- if type(s) specified, keep object definition
			]
		][
			pos/1: none
		]
		true
	]
	
	check-func-name: func [name [word!] /local new pos][
		if find functions name [
			new: to word! append append mold/flat name "||" get-counter
			either pos: find-ssa name [
				pos/2: new
			][
				repend ssa-names [name new]
			]
			name: new
		]
		name
	]
	
	check-cloned-function: func [new [word!] original /local name alter entry pos alias old type path][
		if any [
			all [
				get-word? pc/1
				name: to word! pc/1	
				all [
					alter: get-prefix-func name
					entry: find functions alter
					name: alter
				]
			]
			all [
				path? path: pc/1
				2 < length? path
				all [get?: get-word? path/1 path/1 = 'system path/2 = 'words]
				entry: find functions name: last path
			]
		][
			all [
				ctx: obj-func-call? original
				new: decorate-obj-member new ctx
			]
			if alter: select-ssa name [
				entry: find functions alter
			]
			repend functions [new entry/2]

			unless local-bound? pc/-1 [
				switch/default type: entry/2/1 [
					routine! [
						alias: new
						old: decorate-exec-ctx name
					]
					native! [
						alias: decorate-func new
						old: load rejoin ["red/" natives-prefix slash name #"*"]
					]
					action! [
						alias: decorate-func new
						old: load rejoin ["red/" actions-prefix slash name #"*"]
					]
				][
					alias: decorate-func new
					old: decorate-exec-ctx decorate-func name
				]
				libRedRT/collect-aliased alias old
			]
			
			either pos: find-ssa new [					;-- add the real function name as alias
				pos/2: name
			][
				repend ssa-names [new name]
			]
		]
	]
	
	check-new-func-name: func [symbol [word!] ctx [word!] /local name][
		if any [
			set-word? name: pc/-1
			all [lit-word? name 'set = pc/-2]
		][
			name: to word! name
			repend functions [name append select functions symbol ctx]
			
			either pos: find-ssa name [					;-- add the real function name as alias
				pos/2: symbol
			][
				repend ssa-names [name symbol]
			]
		]
	]
	
	check-spec: func [spec [block!] /local symbols word pos stop locals return? loc? flags][
		symbols: make block! length? spec
		locals:  0
		flags:	 0
		loc?: 	 no
		
		unless parse spec [
			opt string!
			opt [pos: block! (flags: decode-attributes pos) opt string!]
			any [
				pos: /local (
					if loc? [stop: [end skip]]
					append symbols 'local
					loc?: yes
				) stop [
					any [
						pos: word! (
							unless find symbols word: to word! pos/1 [
								append symbols word
								locals: locals + 1
							]
						)
						pos: opt block! pos: opt string!
					]
				]
				| set-word! (
					if any [loc? return? pos/1 <> return-def][stop: [end skip]]
					return?: yes						;-- allow only one return: statement
				) stop pos: block! opt string!
				| [
					[word! | lit-word! | get-word!] opt block! opt string!
					| refinement! opt string! (if any [loc? return?][stop: [end skip]]) stop
				] (append symbols to word! pos/1)
			]
		][
			throw-error ["invalid function spec block:" mold pos]
		]

		s: copy spec
		forall s [if any-word? s/1 [s/1: to word! s/1]]
		
		forall s [
			if all [
				word? s/1
				find next s s/1
			][
				pc: skip pc -2
				throw-error ["duplicate word definition:" s/1]
			]
		]
		reduce [symbols locals flags]
	]
	
	make-attributs: func [spec [block!] /prolog locals /epilog /local flags trace? no-trace? out pos][
		unless all [
			any [
				block? flags: spec/1
				block? flags: spec/2
			]
			any [
				trace?:    find flags 'trace
				no-trace?: find flags 'no-trace
			]
		][return ()]
		
		out: copy []
		either prolog [
			either pos: find/tail locals /local [
				insert pos [prev [logic!]]
			][
				append locals [/local prev [logic!]]
			]
			append out [
				prev: interpreter/tracing?
			]
			if trace? 	 [append out [interpreter/tracing?: interpreter/trace?]]
			if no-trace? [append out [interpreter/tracing?: no]]
		][
			append out [interpreter/tracing?: prev]
		]
		new-line back back tail out yes
		out
	]
	
	make-refs-table: func [spec [block!] /local mark pos arity arg-rule list ref args][
		arity: 0
		arg-rule: [word! | lit-word! | get-word!]
		parse spec [
			any [
				arg-rule (arity: arity + 1)
				| mark: refinement! (pos: mark) break
				| skip
			]
		]
		if all [pos pos/1 <> /local][
			list: make block! 8
			ref: 0
			parse pos [
				some [
					pos: refinement! opt string! (
						ref: ref + 1
						if pos/1 = /local [return reduce [list arity]]
						repend list [pos/1 ref 0]
						args: 0
					)
					| arg-rule opt block! opt string! (
						change back tail list args: args + 1	;@@ one argument by refinement max!!
					)
					| set-word! break
				]
			]
		]
		reduce [list arity]
	]
	
	get-prefix-func: func [name [word!] /local path word ctx][
		if 1 < length? obj-stack [
			path: copy obj-stack
			while [1 < length? path][
				if all [word: in do path name function! = get word][
					return prefix-func/with name path
				]
				remove back tail path
			]
		]
		if all [										;-- check for method case during function compilation stage
			container-obj?
			ctx: obj-func-call? name
		][
			return decorate-obj-member name ctx
		]
		name
	]
	
	add-function: func [name [word!] spec [block!] /type kind [word!] /local refs arity pos][
		set [refs arity] make-refs-table spec
		repend functions [name reduce [any [kind 'function!] arity spec refs]]
	]
	
	fetch-functions: func [
		pos [block!]
		/local name type spec refs arity nat? proto entry saved defer invalid-spec
	][
		if any [tail? pos not any-word? pos/1][
			pc: back pc
			throw-error "Non-compilable function definition"
		]
		invalid-spec: [throw-error ["invalid argument function to make op!:" mold copy/part at pos 4 2]]
		
		name: to word! pos/1
		if find functions name [return none]			;-- mainly intended for 'make (hardcoded)

		switch type: pos/3 [
			native! [nat?: yes if find intrinsics name [type: 'intrinsic!]]
			action! [append actions name]
			op!     [
				if find [has does] pos/4 invalid-spec
				either find [func function] pos/4 [		;-- anon function case
					unless block? spec: pos/5 invalid-spec
					defer: name
				][
					repend op-actions [name proto: get-prefix-func to word! pos/4]
				]
			]
		]
		unless spec [
			spec: either pos/3 = 'op! [
				either entry: find functions proto [
					if 1 < length? obj-stack [
						append entry/2 select objects do obj-stack	;-- append context name if method
					]
					entry/2/3
				][
					throw-error ["Cannot MAKE OP! from unknown function:" mold pos/4]
				]
			][
				clean-lf-deep pos/4/1
			]
		]
		if nat? [prepare-typesets name spec]
		set [refs arity] make-refs-table spec
		repend functions [name reduce [type arity spec refs]]
		defer
	]
	
	emit-path: func [
		path [path! set-path!] set? [logic!] alt? [logic!]
		/local idx pos words item blk get? mark
	][
		either set? [
			emit-open-frame 'eval-set-path
			either alt? [								;-- object path (fallback case)
				emit [									;-- get arguments just below the stack record
					if stack/arguments > stack/bottom [stack/push stack/arguments - 1]
				]
				insert-lf -5
			][
				comp-expression							;-- fetch assigned value (normal case)
			]
		][
			emit-open-frame 'eval-path
		]
		if all [1 <> length? obj-stack path/1 = last obj-stack][remove path]		;-- remove temp object prefix inserted by object-access? (mind #4567!)
		
		idx: either empty? ctx-stack [
			redbin/emit-block path
		][
			redbin/emit-block/with path last ctx-stack
		]
		emit 'eval-path*
		
		words: reduce [to word! form set? 'get-root idx]
		blk: make block! 20								;-- requires by get-path-word, returned as result
		forall path [
			append words either integer? item: path/1 [
				reduce ['integer/push item]
			][
				get?: to logic! any [head? path get-word? item]
				get-path-word item clear blk get? head? path
			]
		]
		new-line/all words no
		emit reduce [words]
		insert-lf -2
		emit-close-frame
	]
	
	get-return-type: func [spec [block!] /local type][	;-- for routine spec blocks
		all [
			type: select spec return-def
			find [integer! logic! float!] type/1
			type
		]
	]
	
	emit-routine: func [name [word!] spec [block!] /local type cnt offset alter idx pos][
		idx: 0
		if block? spec/1 [spec: next spec]
		forall spec [
			if any [spec/1 = /local set-word? spec/1][break] ;-- avoid processing local variable
			if block? spec/1 [
				type: spec/1/1
				if type <> 'red-value! [					 ;-- any-type! => red-value! => no check
					if pos: find/match form type "red-" [type: to word! pos]
					type: reduce [type]
					emit make-typeset type none back spec yes ;-- inject type-checking calls for arguments
					emit idx
					either idx > 0 [
						emit reduce ['stack/arguments '+ idx]
						insert-lf -9
					][
						emit 'stack/arguments
						insert-lf -7
					]
				]
				idx: idx + 1
			]
		]
		spec: head spec
		
		declare-variable/init 'r_arg to paren! [as red-value! 0]
		emit [r_arg: stack/arguments]
		insert-lf -2

		offset: 0
		if type: get-return-type spec [
			offset: 1
			append/only output append to path! form get type/1 'box
		]
		if alter: select-ssa name [name: alter]
		emit name
		cnt: 0

		forall spec [
			if string? spec/1 [
				if tail? remove spec [break]
			]
			if any [spec/1 = /local set-word? spec/1][
				spec: head spec
				break									;-- avoid processing local variable	
			]
			unless block? spec/1 [
				unless block? spec/2 [
					insert/only next spec [red-value!]
				]
				either find [integer! logic! float!] spec/2/1 [
					type: either spec/2/1 = 'float! ['float][get spec/2/1]
					append/only output append to path! form type 'get
				][
					emit reduce ['as spec/2/1]
				]
				emit 'r_arg
				unless head? spec [emit reduce ['+ cnt]]
				cnt: cnt + 1
			]
		]
		insert-lf negate cnt * 2 + offset + 1
	]
	
	redirect-to: func [out [block!] body [block!] /local saved][
		saved: output
		output: out
		also
			do body
			output: saved
	]
	
	decode-time: func [value [time! issue!] /local parts][	;-- return the time in seconds
		if time? value [return to decimal! value]
		parts: parse to string! skip value 2 ":"
		(to decimal! parts/1) + to decimal! parts/2
	]
	
	encode-UTC-time: func [time [time! none!] zone [time! none!]][
		to decimal! either time [either zone [time - zone][time]][0.0]
	]
	
	encode-date: func [value [date!] /with zone /local date][
		unless zone [zone: value/zone]
		date:  (shift/left value/year 17)
			or (shift/left value/month 12)
			or (shift/left value/day 7)
			or (shift/left abs zone/hour 2)
			or (abs to-integer zone/minute / 15)
		if negative? zone [date: date or 64]			;-- zone negative bit
		if value/time [date: date or 65536]				;-- time? flag
		date
	]

	emit-float: func [value [decimal!] /local bin][
		bin: IEEE-754/to-binary64 value
		emit to integer! copy/part bin 4
		emit to integer! skip bin 4
	]
	
	comp-literal: func [
		/inactive /with val
		/local value char? special? percent? map? tuple? money? ref? dt-special? point? dtype? big-time?
			   name w make-block type idx zone
	][
		make-block: [
			value: to block! value
			either empty? ctx-stack [
				redbin/emit-block value
			][
				redbin/emit-block/with value last ctx-stack
			]
		]
		value: either with [val][pc/1]					;-- val can be NONE
		map?: map-value? :value
		dt-special?: date-special? :value
		point?: point-value? :value
		
		either any [
			all [
				issue? :value
				any [
					char?:	  unicode-char? value
					special?: float-special? value
					percent?: percent-value? value
					tuple?:	  tuple-value? value
					money?:	  money-value? value
					ref?:	  ref-value? value
					dtype?:	  type-value? value
					big-time?: time-value? value
				]
			]
			scalar? :value
			map?
			dt-special?
			point?
		][
			case [
				char? [
					emit 'char/push
					emit to integer! next value
					insert-lf -2
				]
				percent? [
					emit 'percent/push64
					emit-float lexer/decode-percent value
					insert-lf -3
				]
				special? [
					emit 'float/push64
					emit IEEE-754/to-binary64/split value
					insert-lf -3
				]
				map? [
					emit compose [map/push as red-hash! get-root (redbin/emit-block value)]
					insert-lf -3
				]
				decimal? :value [
					emit 'float/push64
					emit-float value
					insert-lf -3
				]
				tuple? [
					bin: tail reverse debase/base next value 16
					emit 'tuple/push
					emit length? head bin
					emit to integer! skip bin -4
					emit to integer! copy/part skip bin -4 -4
					emit to integer! copy/part skip bin -8 -4
					insert-lf -5
				]
				money? [
					emit 'money/push
					value: to string! next value
					emit pick [true false] value/4 = #"-"
					emit to-currency-code copy/part value 3
					emit to-nibbles copy skip value 4
				]
				ref? [
					idx: redbin/emit-string/root next value	;-- issue! is an any-string! in Rebol2
					emit 'ref/push
					emit compose [as red-string! get-root (idx)]
					insert-lf -5
				]
				dtype? [
					emit 'datatype/push
					emit get-RS-type-ID to-word form skip value 2
					insert-lf -2
				]
				any [big-time? time? :value][
					emit 'time/push
					emit decode-time value
					insert-lf -2
				]
				find [refinement! issue!] type?/word :value [
					w: to word! form value
					either issue? :value [add-symbol/only w][add-symbol w]
					type: to word! form type? :value
					
					either all [not issue? :value local-word? w][
						emit append to path! type 'push-local
						emit last ctx-stack
						emit get-word-index w
						insert-lf -3
					][
						emit to path! reduce [type 'push]
						emit decorate-exec-ctx decorate-symbol w	;@@ replace by prefix-exec
						insert-lf -2
					]
				]
				none? :value [
					emit 'none/push
					insert-lf -1
				]
				any-word? :value [
					add-symbol name: to word! :value
					either all [lit-word? :value not inactive][
						emit-push-word :name :value
					][
						emit-push-word :value :value
					]
				]
				pair? :value [
					emit 'pair/push
					emit reduce [value/1 value/2]
					insert-lf -3
				]
				dt-special? [
					emit 'date/push
					zone: value/3
					value: value/2
					emit reduce [encode-date/with value zone encode-UTC-time value/time zone]
					insert-lf -4
				]
				date? :value [
					emit 'date/push
					emit reduce [encode-date value encode-UTC-time value/time value/zone]
					insert-lf -4
				]
				point? [
					type: pick [point2D point3D] 2 = length? value: next value
					emit append to-path type 'push
					foreach v value [emit reduce ['as-float32 either integer? v [to-decimal v][v]]]
					insert-lf -5
				]
				'else [
					emit to path! reduce [to word! form type? :value 'push]
					emit load mold :value
					insert-lf -2
				]
			]
		][
			switch/default type?/word value [
				block!	[
					emit compose [block/push get-root (do make-block)]
					insert-lf -3
				]
				paren!	[
					emit compose [paren/push get-root (do make-block)]
					insert-lf -3
				]
				path! set-path!	[
					case [
						inactive [
							either get-word? pc/1/1 [	;-- R2 doesn't have get-path!
								emit 'get-path/push
								pc/1/1: to word! pc/1/1
							][
								emit to path! reduce [to word! form type? pc/1 'push]
								if path? pc/1 [emit [as red-path!]]
							]
						]
						lit-path? pc/1 [
							emit 'path/push
							emit [as red-path!]
						]
						true [
							emit to path! reduce [to word! form type? pc/1 'push]
							if path? pc/1 [emit [as red-path!]]
						]
					]
					idx: do make-block
					emit reduce ['get-root idx]
					insert-lf -3
				]
				string!	file! url! tag! email! [
					idx: redbin/emit-string/root value
					emit to path! reduce [to word! form type? value 'push]
					emit compose [as red-string! get-root (idx)]
					insert-lf -5
				]
				binary!	[
					idx: redbin/emit-string/root value
					emit 'binary/push
					emit compose [as red-binary! get-root (idx)]
					insert-lf -5
				]
			][
				throw-error ["comp-literal: unsupported type" mold value]
			]
		]
		unless with [pc: next pc]
		name
	]
	
	rebind-body: func [
		symbol [word!] entry [block!] ctx [object!]
		/local rule pos self*
	][
		self*: in ctx 'self

		;-- rebind the new body to the parent object's context
		entry: bind/copy copy/part next entry 8 ctx
		
		if object? shadow: select shadow-funcs decorate-func/strict symbol [
			;-- rebind the body to the function's context
			bind entry/2 shadow
			;-- rebind 'self words in body block to new object
			parse entry/2 rule: [any [pos: 'self (pos/1: self*) | into rule | skip]]
		]
		entry
	]
	
	inherit-functions: func [							 ;-- multiple inheritance case
		new [object!] extend [object!]
		/local symbol name entry
	][
		foreach word next first extend [
			if function! = get in extend word [
				symbol: decorate-obj-member word select objects extend
				
				repend functions [
					name: decorate-obj-member word select objects new
					select functions symbol
				]
				either entry: find bodies symbol [		;-- not allowed for libRedRT client programs
					append bodies name
					append bodies rebind-body symbol entry new	;-- merge the entry block
				][
					redirect-to literals [
						emit compose [#define (decorate-func name) (decorate-func symbol)]
					]
				]
				add-symbol name
			]
		]
	]
	
	comp-context: func [
		/with word
		/extend proto [object!]
		/passive only? [logic!]
		/locals
			words ctx spec name id func? obj original body pos entry symbol
			body? ctx2 new blk list path on-set-info values w defer mark blk-idx
			event pos2 loc-s loc-d shadow-path saved-pc saved set? evt-var
	][
		saved-pc: pc
		either set-path? original: pc/-1 [
			path: original
		][
			name: to word! original: any [word original]
			check-redefined/only name original
		]
		words: any [all [proto third proto] make block! 8] ;-- start from existing ctx or fresh
		list:  clear any [list []]
		values: make block! 8
		
		if proto [proto: reduce [proto]]
		
		either body?: block? pc/2 [
			parse body: pc/2 [							;-- collect words from body block
				some [
					(clear list)
					pos: set-word! (
						append list pos/1				;-- store new word
						value: pos
						until [
							value: next value
							any [tail? value not set-word? value/1]
						]
						value: value/1
						if all [not only? word? value][
							if find logic-words value [value: get value]
						]
						w: to word! pos/1
						either entry: find/skip values w 2 [ ;-- store first following value (CONSTRUCT)
							entry/2: value
						][
							repend values [w value]
						]
						func?: no
					)
					[func-constructors (func?: yes) | none] (
						foreach word list [
							either entry: find words word [
								if func? [entry/2: function!]
							][
								append words word
								append words either func? [function!][none]
							]
						]
					)
					| #include (comp-include/only pos) :pos
					| skip
				]
			]

			spec: make block! (length? words) / 2
			forskip words 2 [append spec to word! words/1]
		][
			unless extend [
				pos: tail output						;-- defer it to runtime evaluation	
				pc: next pc
				either pc/-1 = 'object! [
					emit-open-frame 'make
					emit-get-word pc/-1 pc/-1
					comp-expression
					emit-action 'make
				][
					emit-open-frame 'context
					comp-expression
					emit-function 'context
				]
				emit-close-frame
				defer: copy pos
				clear pos
				return defer
			]
			obj:    find objects proto/1				;-- simple inheritance case
			spec:   next first obj/1
			words:  third obj/1
			
			unless find [context object object!] pc/1 [
				if all [not new: is-object? pc/2 not passive][
					comp-call 'make select functions 'make ;-- fallback to runtime creation
					return none
				]
				
				if all [passive not new][new: proto/1]
				ctx2: select objects new proto/1		;-- multiple inheritance case
				spec: union spec next first new
				insert proto new
				
				forskip words 2 [
					if word: in new words/1 [words/2: get in new words/1]
				]
				foreach [name value] third new [
					unless find words name [repend words [name value]]
				]
			]
		]

		ctx: add-context spec
		blk-idx: redbin/emit-context/root ctx spec no yes 'object
		
		redirect-to literals [							;-- store spec and body blocks
			emit compose [
				(to set-word! ctx) get-root-node (blk-idx)	;-- assign context
			]
			insert-lf -3
		]
		
		symbol: either path [ctx][
			if pos: find get-obj-base name name [pos/1: none] ;-- unbind word with previous object
			
			get pick [name ctx] to logic! any [			;-- ctx for object's word, else name
				rebol-gctx = obj: bind? original
				find shadow-funcs obj
			]
		]
		
		repend objects [								;-- register shadow object	
			symbol										;-- object access word
			obj: make object! words						;-- shadow object
			ctx											;-- object's context name
			id: get-counter								;-- unique object ID
			proto										;-- optional prototype object
			none										;-- [idx loc idx2 loc2...] (for events)
		]
		on-set-info: back tail objects

		shadow-path: either all [
			with
			find [lit-word! lit-path!] type?/word saved-pc/-2
			saved-pc/-3 = 'set
		][
			set?: yes
			either lit-word? saved: saved-pc/-2 [		;-- from root level
				to path! reduce ['objects to word! saved]
			][
				head insert saved 'objects
			]
		][
			join-obj-stack either path [to path! path][name] ;-- account for current object stack
		]
		shadow-path: new-line/all shadow-path no
		
		either path [
			unless attempt [
				do reduce [to set-path! shadow-path obj] ;-- set object in shadow tree
			][
				path: symbol							;-- undefined object path, so use ctx name
			]
		][
			unless tail? next obj-stack [				;-- set object in shadow tree (if sub-object)
				do reduce [to set-path! shadow-path obj]
			]
		]
		if body? [bind body obj]
		if passive [return []]

		unless all [empty? locals-stack not iterator-pending?][	;-- in a function or iteration block
			emit compose [
				(to set-word! ctx) _context/clone-words get-root (blk-idx) CONTEXT_OBJECT ;-- rebuild context
			]
			insert-lf -3
		]
		
		if proto [
			if body? [inherit-functions obj last proto]
			emit reduce ['object/clone-series select objects last proto ctx 'true]
			insert-lf -4
		]
		if all [not body? not passive][
			inherit-functions obj new
			emit reduce ['object/transfer ctx2 ctx]
			insert-lf -3
		]

		emit-src-comment/with none rejoin [mold pc/-1 " context " mold spec]

		emit-open-frame 'body
		case [
			passive [									;-- CONSTRUCT support
				bind values obj
				foreach [name value] values [
					emit-open-frame 'set
					emit-push-word name name
					comp-literal/with value
					
					emit-native/with 'set [-1 -1 -1 -1]
					emit-close-frame
				]
				pc: skip pc 2
			]
			all [body? not empty? pc/2][
				saved: copy obj-stack					;-- preserve current object stack
				either set? [
					obj-stack: append to path! 'objects any [path name] ;-- from root
				][
					append obj-stack any [path name]	;-- from current objects stack
					new-line/all obj-stack off
				]
				pc: next pc
				comp-next-block yes
				obj-stack: saved						;-- restore objects stack
			]
			'else [
				pc: skip pc 2
			]
		]
		pos: none
		
		defer: reduce ['object/init-push ctx id] ;-- deferred emission
		new-line defer yes
		
		;-- events definitions processing
		loc-s: loc-d: 0
		event: 'on-change*
		if pos: find spec event [
			pos: (index? pos) - 1					;-- 0-based contexts arrays
			unless entry: any [
				find functions decorate-obj-member event ctx
				all [proto find functions decorate-obj-member event select objects proto/1]
			][
				pc: back pc
				throw-error ["invalid" event "event definition in object" name]
			]
			unless zero? loc-s: second check-spec entry/2/3 [
				loc-s: loc-s + 1					;-- account for /local
			]
		]
		event: 'on-deep-change*
		if pos2: find spec event [
			pos2: (index? pos2) - 1					;-- 0-based contexts arrays
			unless entry: any [
				find functions decorate-obj-member event ctx
				all [proto find functions decorate-obj-member event select objects proto/1]
			][
				pc: back pc
				throw-error ["invalid" event "event definition in object" name]
			]
			unless zero? loc-d: second check-spec entry/2/3 [
				loc-d: loc-d + 1					;-- account for /local
			]
		]
		if any [pos pos2][
			unless pos  [pos:  -1]
			unless pos2 [pos2: -1]
			evt-var: to-word join 'evt form id
			redirect-to literals [
				emit compose [
					(to set-word! evt-var) as node! 0
				]
				insert-lf -4
			]
			change/only on-set-info reduce [pos loc-s pos2 loc-d evt-var]	;-- cache values
			repend defer [to-set-word evt-var 'object/init-events ctx pos loc-s pos2 loc-d]
			new-line skip defer 3 yes
		]
		
		emit 'stack/revert
		insert-lf -1
		take/last frame-kinds							;-- body frame closed by stack/revert
		
		defer
	]
	
	comp-object: :comp-context
	
	comp-construct: has [only? with? body? obj defer mark][
		only?: with?: no
		
		if all [
			path? pc/1
			not parse pc/1 [skip 2 [opt ['only (only?: yes) | 'with (with?: yes)]]] ;@@ handle duplicates
		][
			throw-error "Invalid CONSTRUCT refinement"
		]
		body?: block? pc/2
		if all [
			find [set-word! set-path!] type?/word pc/-1
			any [all [body? not with?] all [with? obj: is-object? pc/3]]
		][
			either with? [
				comp-context/passive/extend only? obj
			][
				comp-context/passive only?
			]
		]
		pc: next pc
		mark: tail output
		emit-open-frame 'construct
		comp-expression
		if with? [comp-expression]
		emit-native/with 'construct reduce [pick [1 -1] with? pick [0 -1] only?]
		emit-close-frame
		defer: copy mark
		clear mark
		defer											;-- return object deferred block
	]
	
	comp-try: has [path all? keep? mark body call handlers][
		all?: keep?: no
		if path? path: pc/-1 [
			all?:  to logic! find path 'all
			keep?: to logic! find path 'keep
		]
		call: pick [try-all try] all?
		
		emit-open-frame 'body
		either block? pc/1 [
			emit-open-frame call
			emit [
				assert system/thrown = 0
				catch RED_THROWN_ERROR
			]
			insert-lf -2
			push-call call
			body: comp-sub-block 'try
			pop-call call
			if body/1 = 'stack/reset [remove body]
			mark: tail output
			insert body mark
			clear mark
			append body [
				stack/unwind
			]
			take/last frame-kinds						;-- TRY frame closed above, not by emit-close-frame
			unless all? [
				emit [switch system/thrown]
				handlers: build-exception-handler
				insert handlers/1 compose/deep [
					RED_THROWN_ERROR  [
						natives/handle-thrown-error (pick [true false] keep?)
					]
				]
				emit handlers
			]
			if all [keep? all?][
				emit [
					error/capture as red-object! stack/get-top
				]
			]
			emit either all? [
				[
					stack/adjust-post-try
				]
			][
				[
					if system/thrown <> RED_THROWN_ERROR [stack/adjust-post-try]
				]
			]
			emit [
				system/thrown: 0
			]
		][
			emit-open-frame call						;-- fallback option
			comp-expression
			unless all? [
				emit 'switch
				insert-lf -1
			]
			emit-native/with 'try reduce [pick [0 -1] all? pick [0 -1] keep?]
			new-line back tail output no
			unless all? [emit build-exception-handler]
			emit-close-frame
		]
		emit-close-frame
	]
	
	comp-boolean-expressions: func [type [word!] test [block!] /local list body][
		list: back tail comp-chunked-block
		
		if empty? head list [
			emit set-last-none
			insert-lf -1
			exit
		]
		bind test 'body
		
		;-- most nested test first (identical for ANY and ALL)
		body: compose/deep [if logic/false? [(set-last-none)]]
		new-line body yes
		insert body list/1
		
		;-- emit expressions tree from leaf to root
		while [not head? list][
			list: back list
			
			insert/only body 'stack/reset
			new-line body yes
			
			body: reduce test
			new-line body yes
			
			insert body list/1
		]
		emit-open-frame type
		emit body
		emit-close-frame
	]
	
	comp-any: does [
		either all [block? pc/1 not check-infix-operators no][
			comp-boolean-expressions 'any ['if 'logic/false? body]
		][
			emit-open-frame 'any
			comp-expression
			emit-native 'any
			emit-close-frame
		]
	]
	
	comp-all: does [
		either all [block? pc/1 not check-infix-operators no][
			comp-boolean-expressions 'all [
				'either 'logic/false? set-last-none body
			]
		][
			emit-open-frame 'all
			comp-expression
			emit-native 'all
			emit-close-frame
		]
	]
		
	comp-if: has [cond frameless?][
		frameless?: all [							;-- statement position, value unused: no frame needed
			stmt-root?
			block? pc/4									;-- if <v> <op> <v> [body]
			any [tail-dead? not tail? skip pc 4]		;-- a live tail feeds the enclosing block's value
			fusable-cond?
		]
		either frameless? [
			comp-expression/close-path
			either cond: take-fused-cond [
				emit-fused-cond/keyword cond no 'if		;-- if <test> [body]
				comp-sub-block/bare/dead 'if-body
			][
				emit [if logic/true?]					;-- safety net if the fusion did not happen
				insert-lf -2
				comp-sub-block/dead 'if-body
			]
		][
			emit-open-frame 'if
			comp-expression/close-path
			either cond: take-fused-cond [
				emit-fused-cond cond yes				;-- either <not test> [none][body]
				append/only output copy [none/push-last]
				comp-sub-block/bare 'if-body			;-- compile TRUE block
			][
				emit compose/deep [
					either logic/false? [(set-last-none)]
				]
				comp-sub-block 'if-body					;-- compile TRUE block
			]
			emit-close-frame
		]
	]

	comp-unless: has [cond frameless?][
		frameless?: all [							;-- statement position, value unused: no frame needed
			stmt-root?
			block? pc/4
			any [tail-dead? not tail? skip pc 4]
			fusable-cond?
		]
		either frameless? [
			comp-expression/close-path
			either cond: take-fused-cond [
				emit-fused-cond/keyword cond yes 'if	;-- if <not test> [body]
				comp-sub-block/bare/dead 'unless-body
			][
				emit [if logic/false?]					;-- safety net if the fusion did not happen
				insert-lf -2
				comp-sub-block/dead 'unless-body
			]
		][
			emit-open-frame 'unless
			comp-expression/close-path
			either cond: take-fused-cond [
				emit-fused-cond cond yes				;-- either <not test> [body][none]
				comp-sub-block/bare 'unless-body		;-- compile FALSE block
				append/only output copy [none/push-last]
			][
				emit [
					either logic/false?
				]
				comp-sub-block 'unless-body				;-- compile FALSE block
				append/only output set-last-none
			]
			emit-close-frame
		]
	]

	comp-either: has [cond frameless?][
		frameless?: all [							;-- statement position, value unused: no frame needed
			stmt-root?
			block? pc/4									;-- either <v> <op> <v> [b1][b2]
			block? pc/5
			any [tail-dead? not tail? skip pc 5]
			fusable-cond?
		]
		either frameless? [
			comp-expression/close-path
			either cond: take-fused-cond [
				emit-fused-cond cond no
				comp-sub-block/bare/dead 'either-true
				comp-sub-block/bare/dead 'either-false
			][
				emit [either logic/true?]				;-- safety net if the fusion did not happen
				insert-lf -2
				comp-sub-block/dead 'either-true
				comp-sub-block/dead 'either-false
			]
		][
			emit-open-frame 'either
			comp-expression/close-path
			either cond: take-fused-cond [
				emit-fused-cond cond no
				comp-sub-block/bare 'either-true		;-- compile TRUE block
				comp-sub-block/bare 'either-false		;-- compile FALSE block
			][
				emit [
					either logic/true?
				]
				comp-sub-block 'either-true				;-- compile TRUE block
				comp-sub-block 'either-false			;-- compile FALSE block
			]
			emit-close-frame
		]
	]
	
	comp-loop: has [name set-name mark stmt-root-saved? tail-dead-saved?][
		stmt-root-saved?: stmt-root?
		tail-dead-saved?: tail-dead?
		depth: depth + 1
		if depth > max-depth [max-depth: depth]

		set [name set-name] declare-variable join "i" depth
		
		emit-open-frame 'loop
		comp-expression/close-path						;@@ optimize case for literal counter
		emit-argument-type-check 0 'loop 'stack/arguments
		
		emit compose [
			natives/coerce-counter*
			(set-name) integer/get*
		]
		insert-lf -2
		emit compose/deep [
			either (name) <= 0 [(set-last-none)]
		]
		mark: tail output
		emit compose [
			loop (name)
		]
		new-line skip tail output -3 off
		
		push-call 'loop
		either all [stmt-root-saved? tail-dead-saved?] [
			comp-sub-block/dead 'loop-body				;-- compile body
		][
			comp-sub-block 'loop-body					;-- compile body
		]
		pop-call

		new-line skip tail last output -3 on
		new-line skip tail last output -7 on
		depth: depth - 1
		
		convert-to-block mark
		emit-close-frame
	]
	
	comp-until: does [
		emit-open-frame 'until
		emit [
			until
		]
		push-call 'until
		comp-sub-block 'until-body						;-- compile body
		pop-call
		unless fuse-cond-block last output [
			append/only last output 'logic/true?
			new-line back tail last output on
		]
		emit-close-frame
	]

	comp-while: has [dead?][
		dead?: all [									;-- body's tail value is dead if the while's value is
			stmt-root?
			any [tail-dead? all [block? pc/1 block? pc/2 not tail? skip pc 2]]
		]
		emit-open-frame 'while
		emit [
			while
		]
		push-call 'while-cond
		comp-sub-block 'while-condition					;-- compile condition
		unless fuse-cond-block last output [
			append/only last output 'logic/true?
			new-line back tail last output on
		]
		pop-call
		push-call 'while
		either dead? [
			comp-sub-block/dead 'while-body				;-- compile body
		][
			comp-sub-block 'while-body					;-- compile body
		]
		pop-call
		unless dead? [
			emit 'unset/push-last						;-- WHILE returns unset, as the interpreter
			insert-lf -1
		]
		emit-close-frame
	]
	
	comp-repeat: has [name obj stmt-root-saved? tail-dead-saved?][
		stmt-root-saved?: stmt-root?
		tail-dead-saved?: tail-dead?
		unless any-word? name: pc/1 [
			pc: back pc
			throw-error "REPEAT expects a word as first argument"
		]
		add-symbol name
		add-global name
		pc: next pc
		
		emit-open-frame 'repeat
		comp-expression									;-- fetch the upper limit for the counter
		emit 'natives/coerce-counter*					;-- eventually convert float to integer
		insert-lf -1
		emit-argument-type-check 1 'repeat 'stack/arguments

		either all [									;-- object field counter: set it through its object
			rebol-gctx <> obj: bind? name				;-- (on-change* and the dirty flag)
			not find shadow-funcs obj
			find objects obj
		][
			emit-open-frame 'set
			emit-push-word name name					;-- push the word
			emit [
				integer/push 0
				word/set								;-- initialize the counter word to 0
			]
			emit-close-frame
		][
			emit [
				integer/push 0							;-- initialize the counter word to 0
			]
			insert-lf -2
			emit-set-top name name
		]

		emit [loop integer/get stack/arguments]
		insert-lf -3
		push-call 'repeat
		either all [stmt-root-saved? tail-dead-saved?] [
			comp-sub-block/dead 'repeat-body
		][
			comp-sub-block 'repeat-body
		]
		pop-call
		insert-head-last [								;-- inject code at loop's head to pre-increment counter
			emit [										;-- forces a newline marker
				natives/inc-counter as red-word!		;-- increments the counter
			]
			emit-word-ref name
		]
		emit-close-frame/last
	]
	
	comp-forever: does [
		pc: back pc
		change/part pc [while [true]] 1
	]
		
	comp-foreach: has [word blk cond ctx idx][
		case [
			block? pc/1 [
				;TBD: raise error if not a block of words only
				foreach word blk: pc/1 [
					add-symbol word
					add-global word
				]
				idx: either ctx: find-contexts to word! blk/1 [
					redbin/emit-block/with blk ctx
				][
					redbin/emit-block blk
				]
			]
			word? pc/1 [
				add-symbol word: pc/1
				add-global word
			]
			'else [										;-- fallback option
				emit-open-frame 'foreach
				comp-expression
				comp-expression
				comp-expression
				emit-native 'foreach
				emit-close-frame
				exit
			]
		]
		pc: next pc
		
		emit-open-frame 'foreach
		comp-expression/close-path						;-- compile series argument
		emit-argument-type-check 1 'foreach 'stack/arguments
		
		either blk [
			cond: compose [natives/foreach-next-block (length? blk)]
			emit compose [block/push get-root (idx)]		;-- block argument
		][
			cond: compose [natives/foreach-next]
			emit-push-word word	word					;-- word argument
		]
		insert-lf -2
		
		emit-open-frame 'foreach
		emit compose/deep [
			while [(cond)]
		]
		push-call 'foreach
		comp-sub-block 'foreach-body					;-- compile body
		pop-call
		emit-close-frame
		emit-close-frame
	]
	
	comp-forall: has [word name mark][
		name: pc/1
		word: decorate-symbol name
		emit-get-word name name							;-- save series (for resetting on end)
		emit-push-word name name						;-- word argument
		pc: next pc
		
		emit-open-frame 'forall
		emit make-typeset [series!] none functions/forall/3 yes
		emit [0 stack/arguments - 2]					;-- index of first argument
		insert-lf -9
		
		emit [
			unless natives/forall-next? no
		]
		mark: tail output
		emit-open-frame 'forall
		emit 'forever
		insert-lf -1
		push-call 'forall
		comp-sub-block 'forall-body						;-- compile body
		pop-call
		
		append last output [							;-- inject at tail of body block
			if natives/forall-next? yes [break]			;-- move series to next position
		]
		emit [
			stack/unwind
			natives/forall-end							;-- reset series
			stack/unwind
		]
		take/last frame-kinds							;-- both FORALL frames closed above
		take/last frame-kinds
		convert-to-block mark
	]
	
	comp-remove-each: has [word blk cond ctx idx][
		either block? pc/1 [
			;TBD: raise error if not a block of words only
			foreach word blk: pc/1 [
				add-symbol word
				add-global word
			]
			idx: either ctx: find-contexts to word! blk/1 [
				redbin/emit-block/with blk ctx
			][
				redbin/emit-block blk
			]
		][
			add-symbol word: pc/1
			add-global word
		]
		pc: next pc
		
		emit-open-frame 'remove-each
		comp-expression/close-path						;-- compile series argument
		emit-argument-type-check 1 'remove-each [stack/arguments]
		emit [integer/push 0]							;-- store number of words to set
		insert-lf -2
		emit [stack/push stack/arguments]
		insert-lf -2

		either blk [
			cond: compose [natives/foreach-next-block (length? blk)]
			emit compose [block/push get-root (idx)]		;-- block argument
		][
			cond: compose [natives/foreach-next]
			emit-push-word word	word					;-- word argument
		]
		insert-lf -2

		emit-open-frame 'remove-each
		if blk [
			emit 'natives/remove-each-init
			insert-lf -1
		]
		emit compose/deep [
			while [(cond)]
		]
		push-call 'remove-each
		comp-sub-block 'remove-each-body				;-- compile body
		append last output compose [
			natives/remove-each-next (either blk [length? blk][1])
		]
		pop-call
		emit-close-frame
		emit-close-frame/last
	]
	
	comp-break: has [inner? loop][
		if empty? intersect iterators expr-stack [
			pc: back pc
			throw-error "BREAK used with no loop"
		]
		foreach name expr-stack [if find iterators name [loop: name]] ;-- innermost loop
		if inner?: 'forall = loop [
			emit 'natives/forall-end-adjust
			insert-lf -1
		]
		if loop = 'while [inner?: yes]					;-- WHILE sets its value after the loop: stay in its frame
		emit compose [stack/unroll-loop (to word! form inner?) break]
		insert-lf -3
	]
	
	comp-continue: has [loops][
		if empty? loops: intersect expr-stack iterators [
			pc: back pc
			throw-error "CONTINUE used with no loop"
		]
		if 'forall = last loops [
			emit copy/deep [if natives/forall-next? yes [break]] ;-- move series to next position
			insert-lf -3
		]
		emit [stack/unroll-loop yes continue]
		insert-lf -3
		insert-lf -1
	]
	
	comp-func-body: func [
		name [word!] spec [block!] body [block!] symbols [block!] locals-nb [integer!]
		/local init locals blk args? tracing
	][
		push-locals copy symbols						;-- prepare compiled spec block
		forall symbols [symbols/1: decorate-symbol/no-alias symbols/1]
		locals: either empty? symbols [copy []][		;-- symbols can stay untyped as they are stored on the Red stack (GC protected)
			append copy [/local] symbols
		]
		set/any 'tracing make-attributs/prolog spec locals
		blk: either container-obj? [head insert copy locals [octx [node!]]][locals]
		emit reduce [to set-word! decorate-func/strict name 'func blk]
		insert-lf -3

		comp-sub-block/with 'func-body body				;-- compile function's body

		;-- Function's prolog --
		pop-locals
		init: make block! 4 * length? symbols
		
		append init compose [							;-- values series already points to stack (caller-side swap)
			(get/any 'tracing)
		]
		args?: yes
		
		forall symbols [								;-- assign local variable to Red arguments
			append init to set-word! symbols/1
			new-line back tail init on
			if symbols/1 = '~local [args?: no]			;-- signal end of arguments
			
			if all [
				args?
				blk: emit-type-checking symbols/1 spec
			][
				append init blk
				append init (index? symbols) - 1		;-- index of argument for the type-checker
			]
			either head? symbols [
				append/only init 'stack/arguments
			][
				repend init [symbols/-1 '+ 1]
			]
		]
		unless zero? locals-nb [						;-- init local words on stack
			append init compose [
				_function/init-locals (1 + locals-nb)	;-- +1 for /local refinement
			]
		]
		
		append init compose [							;-- body stack frame, function's context swapped to its arguments
			stack/mark-func-body words/_body (last ctx-stack)
		]
		
		;-- Function's epilog --
		append last output compose [
			stack/unwind-last							;-- closing body stack frame, and propagating last value
			(make-attributs/epilog spec)				;-- context values restored by the caller-side unwind
		]
		new-line back tail last output yes
		
		insert last output init
	]
	
	collect-words: func [spec [block!] body [block!] /local pos loc end ignore words word rule counter][
		if pos: find spec /extern [
			either end: any [
				find next pos refinement!
				find next pos set-word!
			][
				ignore: copy/part next pos end
				remove/part pos end
			][
				ignore: copy next pos
				clear pos
			]
			unless empty? intersect ignore spec [
				pc: skip pc -2
				throw-error ["duplicate word definition in function:" pc/1]
			]
		]
		;-- Check if local words are duplicates of lit/get-word arguments
		if loc: find spec /local [
			pos: loc
			while [not tail? pos][
				either all [
					find [word! lit-word! get-word!] type?/word pos/1
					any [ 
						find/part spec to lit-word! pos/1 loc
						find/part spec to get-word! pos/1 loc
					]
				][
					throw-error ["duplicate word definition in function:" pos/1]
				][
					pos: next pos
				]
			]
		]
		
		foreach item spec [								;-- add all arguments to ignore list
			if find [word! lit-word! get-word! refinement!] type?/word item [
				unless ignore [ignore: make block! 1]
				item: to word! :item
				unless find ignore item [append ignore item]
			]
		]
		words: make block! 1
		
		make-local: [
			unless any [
				all [ignore	find ignore word]
				find words word
			][
				append words word
			]
		]
		parse body rule: [
			any [
				pos: set-word! (
					word: to word! pos/1
					do make-local
				)
				| pos: word! (
					if all [
						find word-iterators pos/1
						counter: pos/2
					][
						foreach word any [
							all [block? counter counter]
							all [any-word? counter reduce [counter]]
							[]
						] make-local
					]
				)
				| path! | lit-path! | set-path!
				| into rule
				| skip
			]
		]
		unless empty? words [
			remove find words 'local					;-- #4998
			pos: tail spec
			either parse spec [thru /local any word! loc: to end][
				insert loc words
			][
				append spec /local
				append spec words
			]
			new-line pos yes
			new-line/all next pos no
		]
	]
	
	comp-func: func [
		/collect /does /has
		/local
			name word spec body symbols locals-nb spec-idx body-idx ctx pos octx
			src-name original global? path obj fpath shadow defer ctx-idx body-code
			alter entry mark flags
	][
		unless all [block? pc/2 any [does block? pc/3]][ ;-- fallback if no literal spec & body blocks
			word: pc/1
			all [
				alter: get-prefix-func word
				entry: find-function alter word
				name: alter
			]
			pc: next pc
			mark: tail output
			comp-call/thru word entry/2
			defer: copy mark
			clear mark
			return defer
		]
		original: pc/-1
		case [
			set-path? original [
				path: original
				either all [
					set [obj fpath] object-access? path 
					obj
				][
					do reduce [join to set-path! fpath last path 'function!] ;-- update shadow object info
					obj: find objects obj
					name: to word! rejoin [any [obj/-1 obj/2] #"~" last path] 
					add-symbol name
				][
					name: generate-anon-name			;-- undetermined function assignment case
				]
			]
			any [
				all [set-word? :original]
				global?: all [lit-word? :original pc/-2 = 'set]
			][		
				src-name: to word! original
				unless global? [src-name: get-prefix-func src-name]
				name: check-func-name src-name
				word: to word! clean-lf-flag name
				src-name: to word! clean-lf-flag original
				if word <> src-name [add-frame-name word src-name]	;-- context or renamed function
				unless find/skip frame-names word 3 [add-symbol/with word src-name]
				unless any [
					local-word? name
					1 < length? obj-stack
				][
					add-global word
				]
			]
			'else [name: generate-anon-name]			;-- unassigned function case
		]
		
		pc: next pc
		spec: pc/1										;-- #5030
		body: pc/2
		
		case [
			collect [collect-words spec body]
			does	[body: spec spec: make block! 1 pc: back pc]
			has		[spec: head insert copy spec /local]
		]
		set [symbols locals-nb flags] check-spec spec
		add-function name spec
		if pos: find spec return-def [register-user-type/store name pos/2]

		
		push-locals symbols								;-- store spec and body blocks
		ctx: push-context copy symbols
		ctx-idx: redbin/emit-context/root ctx symbols yes no 'function
		spec-idx: redbin/emit-block spec
		redirect-to literals [
			emit compose [
				(to set-word! ctx) get-root-node (ctx-idx) ;-- build context with value on stack
			]
			insert-lf -3
		]
		pop-locals

		repend shadow-funcs [							;-- register a new shadow context
			decorate-func/strict name
			shadow: to-context-spec symbols
			ctx
			spec
		]
		bind-function body shadow
		
		body-code: either job/red-store-bodies? [
			body-idx: redbin/emit-block body
			reduce ['get-root body-idx]
		][
			[null]
		]
		
		octx: either 1 < length? obj-stack [select objects do obj-stack]['null]
		if all [global? octx <> 'null][append last functions octx]	;-- add origin obj ctx to function's entry
		
		defer: compose [
			_function/push get-root (spec-idx) (body-code) (ctx)
			as integer! (to get-word! decorate-func/strict name)
			(octx) (flags)
		]
		new-line defer yes
		new-line skip tail defer -4 no
		repend bodies [									;-- save context for deferred function compilation
			name spec body symbols locals-nb 
			copy locals-stack copy ssa-names copy ctx-stack
			all [1 < length? obj-stack next first do obj-stack] ;-- save optional wrapping object
		]
		pop-context
		pc: skip pc 2
		defer
	]
	
	comp-function: does [
		comp-func/collect
	]
	
	comp-does: does [
		comp-func/does
	]
	
	comp-has: does [
		comp-func/has
	]
	
	comp-routine: has [name word spec spec* body spec-idx body-idx original ctx ret][
		unless set-word? original: pc/-1 [throw-error "a routine must have a name"]
		name: check-func-name get-prefix-func to word! original
		add-symbol word: to word! clean-lf-flag name
		add-global word
		
		pc: next pc
		set [spec body] pc

		preprocess-strings body							;-- encode strings for Red/System
		check-spec spec
		add-function/type name spec 'routine!
		
		process-calls body								;-- process #call directives
		if ctx: find-binding original [
			process-routine-calls body ctx/1 spec select-object ctx/1
		]
		clear find spec*: copy spec /local
		parse spec* [any [word! [pos: block! | (insert/only pos [any-type!])] | skip]]
		spec-idx: redbin/emit-block spec*
		body-idx: either job/red-store-bodies? [
			reduce [redbin/emit-block body]
		][
			-1
		]
		convert-types spec
		emit reduce [to set-word! name 'func]
		insert-lf -2
		if block? body/1 [insert body 'comment]			;-- disables eventual metadata initial block (used by Red's callbacks)
		append/only output spec
		append/only output body
		
		ret: any [
			all [ret: get-return-type spec get-RS-type-ID ret/1]
			-1
		]
		
		pc: skip pc 2
		compose [
			routine/push get-root (spec-idx) get-root (body-idx) as integer! (to get-word! name) (ret) no
		]
	]
	
	comp-exit: does [
		check-invalid-exit 'exit
		pc: next pc
		emit [
			copy-cell unset-value stack/arguments
		]
		emit-exit-function
	]

	comp-return: does [
		check-invalid-exit 'return
		comp-expression
		unless find expr-stack 'try-all [emit-exit-function]
	]
	
	comp-self: func [original [any-word!] /local obj ctx][
		either rebol-gctx = obj: bind? original [
			pc: back pc									;-- backtrack and process word again
			comp-word/thru
		][
			obj: find objects obj
			either obj/5 [
				ctx: either empty? locals-stack [obj/2]['octx]
				emit reduce ['object/push ctx obj/5/5 obj/3 obj/5/1 obj/5/2 obj/5/3 obj/5/4] ;-- event(s) case
				insert-lf -8
			][
				emit reduce ['object/init-push obj/2 obj/3]
				insert-lf -3
			]
		]
	]
	
	comp-switch: has [mark arg body list cnt default? value idx][
		if path? pc/-1 [
			foreach ref next pc/-1 [
				switch/default ref [
					default [default?: yes]
					;all []
				][throw-error ["SWITCH has no refinement called" ref]]
			]
		]
		push-call 'switch
		emit-open-frame 'switch
		mark: tail output								;-- pre-compile the SWITCH argument
		comp-expression/close-path
		arg: copy mark
		clear mark
		
		body: pc/1
		if any [not block? body empty? body][
			append output arg
			comp-expression								;-- compile cases argument
			if default? [comp-expression]				;-- optionally compile /default argument
			emit-native/with 'switch reduce [pick [2 -1] to logic! default?]
			emit-close-frame
			pop-call
			exit
		]
		list: make block! 4
		cnt: 1
		foreach value body [							;-- build a [value index] pairs list
			either plain-block? :value [cnt: cnt + 1][repend list [:value cnt]]
		]
		idx: redbin/emit-block list
		
		emit-open-frame 'select-key*					;-- SWITCH lookup frame
		emit arg
		emit compose [block/push get-root (idx)]
		insert-lf -3
		emit [select-key* no no]
		insert-lf -2
		emit-close-frame
		
		emit [switch integer/get-any*]
		insert-lf -2
		
		clear list
		cnt: 1
		foreach value body [							;-- build SWITCH cases
			if plain-block? :value [
				mark: tail output
				comp-sub-block/with 'switch-body value
				pc: back pc								;-- restore PC position (no block consumed)
				repend list [cnt mark/1]
				clear mark
				cnt: cnt + 1
			]
		]
		pc: next pc
		
		append list 'default							;-- process default case
		either default? [
			comp-sub-block 'switch-default				;-- compile default block
			append/only list last output
			clear back tail output
		][
			append/only list copy [0]					;-- placeholder for keeping R/S compiler happy
		]
		append/only output list
		emit-close-frame
		pop-call
	]
	
	comp-case: has [all? path saved list mark body chunk][
		if path? path: pc/-1 [
			either path/2 = 'all [all?: yes][
				throw-error ["CASE has no refinement called" path/2]
			]
		]
		unless block? pc/1 [
			throw-error "CASE expects a block as argument"
		]
		if empty? pc/1 [
			emit 'none/push
			insert-lf -1
			pc: next pc
			exit
		]
		
		saved: pc
		pc: pc/1
		list: make block! length? pc
		push-call 'case
		
		while [not tail? pc][							;-- precompile all conditions and cases
			mark: tail output
			comp-expression/close-path					;-- process condition
			append/only list copy mark
			clear mark
			case [
				tail? pc [
					throw-error "CASE is missing a value"
				]
				plain-block? pc/1 [
					append/only list comp-sub-block 'case	;-- process case block
					clear back tail output
				]
				'else [
					chunk: tail output
					comp-expression/no-infix/root
					all [								;-- fixes #512
						not empty? chunk
						chunk/1 <> 'stack/reset
						insert/only chunk 'stack/reset
					]
					append/only list copy chunk
					clear chunk
				]
			]
		]
		pc: next saved
		
		either all? [
			emit-open-frame 'case
			foreach [test body] list [					;-- /all mode, the last condition gives the result
				emit-stack-reset
				emit test
				emit compose/deep [
					either logic/false? [(set-last-none)]
				]
				append/only output body
			]
			emit-close-frame
		][												;-- default single selection mode
			list: skip tail list -2
			body: reduce ['either 'logic/true? list/2 set-last-none]
			new-line body yes
			insert body list/1
			
			;-- emit expressions tree from leaf to root
			while [not head? list][
				list: skip list -2
				
				insert/only body 'stack/reset
				new-line body yes
				
				body: reduce ['either 'logic/true? list/2 body]
				new-line body yes
				insert body list/1
			]
			
			emit-open-frame 'case
			emit body
			emit-close-frame
		]
		pop-call
	]
	
	comp-reduce: has [list into?][
		push-call 'reduce
		
		into?: path? pc/-1
		unless plain-block? pc/1 [
			emit-open-frame 'reduce
			comp-expression							;-- compile not-literal-block argument
			if into? [comp-expression]				;-- optionally compile /into argument
			emit-native/with 'reduce reduce [pick [1 -1] into?]
			emit-close-frame
			pop-call
			exit
		]
		
		list: either empty? pc/1 [
			pc: next pc								;-- pass the empty source block
			make block! 1
		][
			comp-chunked-block						;-- compile literal block
		]
		
		either path? pc/-2 [						;-- -2 => account for block argument
			comp-expression							;-- compile /into argument
		][
			emit 'block/push-only*					;-- create a fresh new block on stack only
			emit max 1 length? list
			insert-lf -2
		]
		emit-open-frame 'reduce
		foreach chunk list [
			emit chunk
			either into? [
				emit 'block/insert-thru
				insert-lf -1
			][
				emit 'block/append-thru
				insert-lf -1
			]
			emit-stack-reset
		]
		emit-close-frame
		pop-call
		emit [stack/pop 1]
	]
	
	comp-set: has [name call any? case? only? some? w][
		either all [lit-word? pc/1 not path? pc/-1][
			name: to word! pc/1
			either local-bound? pc/1 [
				pc: next pc
				comp-local-set name
			][
				comp-set-word/native
			]
		][
			either block? pc/1 [						;-- if words are literals, register them
				foreach w pc/1 [
					unless any-word? w [throw-error ["Invalid argument to SET:" mold pc/1]]
					add-symbol w: to word! w
					unless local-word? w [add-global w]	;-- register it as global
				]
			][
				if lit-word? pc/1 [
					add-symbol w: to word! pc/1
					unless local-word? w [add-global w]	;-- register it as global
				]
			]
			call: pc/-1
			foreach [flag opt][any? any case? case only? only some? some][
				set flag pick [0 -1] to logic! all [path? call find call opt]
			]
			emit-open-frame 'set
			comp-expression
			comp-expression
			emit-native/with 'set reduce [any? case? only? some?]
			emit-close-frame
		]
	]
	
	comp-get: has [symbol original call any? case?][
		either lit-word? original: pc/1 [
			add-symbol symbol: to word! original
			either path? pc/-1 [						;@@ add check for validaty of refinements		
				emit-get-word/any? symbol original
			][
				emit-get-word symbol original
			]
			pc: next pc
		][
			call: pc/-1
			case?: to logic! all [path? call find call 'case]
			any?:  to logic! all [path? call find call 'any]
			emit-open-frame 'get
			comp-substitute-expression
			emit-native/with 'get reduce [pick [0 -1] any? pick [0 -1] case?]
			emit-close-frame
		]
	]
	
	comp-path: func [
		root? [logic!]
		/set?
		/local 
			path value emit? get? entry alter saved after dynamic? ctx mark obj? new t? p
			fpath symbol obj self? true-blk defer obj-field? parent fire index breaks sealed? sealed-root? base call marks cnt
			start frame framed?
	][
		path:  copy pc/1
		emit?: yes
		set?:  to logic! set?
		
		unless path: system-words-path? path [exit]
		
		if dynamic?: any [								;-- parens are compiled, interpreter/eval-path walks the path
			not parse next to block! path [any [word! | get-word! | integer!]]
			all [path/1 = 'self not parse next to block! path [some word!]]	;-- not a static SELF path
		][
			value: pc/1
			get?: get-word? value/1
			emit-open-frame 'body
			if set? [
				saved: pc
				pc: next pc
				comp-expression
				after: pc
				pc: saved
			]
			index: either empty? ctx-stack [
				redbin/emit-block value
			][
				redbin/emit-block/with value last ctx-stack
			]
			either any [								;-- a paren refining a function is left to the interpreter
				not any-word? value/1
				find functions to word! value/1			;-- also a local word named after a function
				find-function get-prefix-func to word! value/1 value/1
				all [
					p: find to block! value paren!
					p: copy/part head p p
					1 < length? p
					parse p [some word!]
					obj-func-path? to path! p
				]
			][
				unless set? [emit [stack/mark-native words/_body]]	;@@ not clean...
				emit compose [
					interpreter/eval-path as red-value! get-root (index) null null null (to word! form set?) (to word! form get?) (to word! form root?) no null
				]
				unless set? [emit [stack/unwind-last]]
			][
				call: compose [interpreter/eval-path-paren as red-value! get-root (index) (to word! form set?) (to word! form get?)]
				marks: make block! 4
				cnt: 0
				foreach item next to block! value [if paren? item [cnt: cnt + 1]]
				emit compose either zero? cnt [[(call) yes]][[if (call) yes]]	;-- each paren runs when the walk reaches it
				saved: pc
				pc: next value
				until [
					if paren? pc/1 [					;-- push the paren's value
						append/only marks tail output
						emit-open-frame 'body			;-- its code may keep or reset the frame's slots
						p: pc
						pc: pc/1
						either tail? pc [emit 'unset/push][
							until [
								comp-expression
								unless tail? pc [emit [stack/pop 1]]	;-- keep only the last value
								tail? pc
							]
						]
						pc: p
						emit-close-frame
						cnt: cnt - 1
						emit compose either zero? cnt [[(call) no]][[if (call) no]]
					]
					tail? pc: next pc
				]
				pc: saved
				foreach pos reverse marks [convert-to-block pos]	;-- nest each paren's code in the previous walk's IF
			]
			
			emit-close-frame
			pc: either set? [after][next pc]
			exit
		]
		
		if all [not set? defer: dispatch-ctx-keywords/with pc/1/1 path/1][
			if block? defer [emit defer]
			exit
		]
		
		forall path [									;-- preprocessing path
			switch/default type?/word value: path/1 [
				word! [
					if all [
						not set? not get?
						all [
							alter: get-prefix-func value
							entry: find-function alter value
							name: alter
						]
					][
						if head? path [
							if all [alter: select-ssa name name: alter][
								path/1: alter
								if new: find functions alter [entry: new]	;-- keep entry if alias target was redefined away
							]
							pc: next pc
							either ctx: any [
								obj-func-call? value
								pick entry/2 5
							][
								comp-call/with path entry/2 name ctx ;-- call function with refinements
							][
								comp-call path entry/2
							]
							exit
						]
					]
					add-symbol value					;-- ensure the word is defined in global context
				]
				get-word! [
					if head? path [
						get?: yes
						change path to word! path/1
					]
				]
				integer! paren! string!	[
					if head? path [path-head-error]
				]
			][
				throw-error ["cannot use" mold type? value "value in path:" pc/1]
			]
		]
		if all [										;-- (path superinstruction) fuse `word/<int-literal>` GET path
			not set?
			not get?
			2 = length? path
			word? path/1
			integer? path/2
			positive? path/2							;-- only idx >= 1 has simple in-place semantics; 0/negative -> eval-path
			base: fused-operand path/1					;-- base word resolvable to a value-slot pointer (excludes funcs/intrinsics)
			block? base
		][
			add-symbol 'pick							;-- fallback frame symbol
			emit 'actions/pick-int*
			emit base									;-- splice the base pointer feeder
			emit path/2									;-- integer selector
			emit prefix-exec 'pick						;-- sym for the fallback mark-native frame
			insert-lf negate (3 + length? base)
			pc: next pc
			exit
		]
		self?: path/1 = 'self
		if all [
			not any [set? dynamic? find path integer!]
			set [fpath symbol ctx] obj-func-path? path
		][
			either get? [
				check-new-func-name symbol ctx
			][
				pc: next pc
				comp-call/with fpath functions/:symbol symbol ctx
				exit
			]
		]
		
		obj?: all [
			not any [dynamic? find path integer!]
			set [obj fpath] object-access? path
			obj
		]
		
		if set? [
			pc: next pc
			start: tail output							;-- beginning of the assigned value's code
			either obj? [									;-- fetch assigned value earlier
				unless defer: dispatch-ctx-keywords none [	;-- detect function/object declaration
					comp-expression
				]
			][
				defer: dispatch-ctx-keywords none
			]
			if block? defer [emit defer]
		]
		

		if obj-field?: all [
			obj? 
			word? last path								;-- not allow get-words to pass (#1141)
			any [self? (length? path) = length? fpath]	;-- allow only object-path/field forms
		][
			either self? [
				p: path
				until [										;-- process nested objects
					t?: tail? next p: next p
					obj: find objects obj
					if all [not t? object? new: select obj/1 p/1][
						obj: new
						if t? [obj: find objects obj]
					]
					t?
				]
			][
				obj: find objects obj
			]
			ctx: second obj
			unless index: get-word-index/with last path ctx [
				throw-error ["word" last path "not defined in" path]
			]
			
			true-blk: compose/deep pick [
				[[word/set-in-ctx (ctx) (index)]]
				[[word/get-local  (ctx) (index)]]
			] set?
			
			mark: none
			sealed-root?: all [not set? not self? sealed-path? path]
			sealed?: all [sealed-root? 2 = length? path]	;-- sealed object field read: no guard, no fallback
			case [
				self? [
				if all [not empty? locals-stack	container-obj?][
					true-blk/1/2: 'octx
				]
				mark: tail output
				emit first true-blk
				]
				sealed? [
					mark: tail output
					emit first true-blk
				]
				'else [
				emit compose [
					either (either sealed-root? [emit-deep-check/sealed path fpath][emit-deep-check path fpath]) (true-blk)
				]
			]
			]
			if all [set? obj/5 obj/5/1 <> -1][			;-- detect on-set callback 
				insert clear any [mark last output] compose [
					stack/keep							;-- save new value
					word/replace (ctx) (get-word-index/with last path ctx)	;-- push old, set new
				]
				fire: pick [
					object/loc-fire-on-set*
					object/fire-on-set*
				] to logic! local-word? first back back tail path
				
				parent: case [
					2 < length? path [						;-- extract word from parent context
						breaks: [-12 -9 -6 -1]
						set [obj fpath] object-access? copy/part path (length? path) - 1
						ctx: second obj: find objects obj
						['word/from ctx get-word-index/with pick tail path -2 ctx]
					]
					self? [									;-- self/field
						breaks: [-10 -7 -4 -1]
						set [obj fpath] object-access? copy/part path 1
						ctx: second obj: find objects obj
						fire: 'object/loc-ctx-fire-on-set*
						[ctx]
					]
					'else [
						breaks: [-10 -7 -4 -1]				;-- word is in global context
						[decorate-symbol path/1]
					]
				]
				repend any [mark last output] compose [
					fire
						(parent)
						decorate-exec-ctx decorate-symbol last path
				]
				append any [mark last output][
					stack/reset
				]
				foreach pos breaks [new-line skip tail any [mark last output] pos yes]
				
				frame: tail output						;-- STACK/KEEP and STACK/RESET need the value at a frame's base
				emit-open-frame 'set-path
				insert start take/part frame tail output	;-- frame opened before the assigned value's code
				framed?: yes
			]
		]
		mark: tail output
		
		;either any [obj? set? get? dynamic? not parse path [some word!]][
			unless any [self? sealed?] [				;-- sealed reads need no eval-path fallback
				emit-path path set? to logic! any [obj? defer]
				unless obj-field? [obj?: no]			;-- static path emitted, not special anymore
			]
		;][
		;	append/only paths-stack path				;-- defer path generation
		;]
		
		if all [obj? not self? not sealed?][change/only/part mark copy mark tail output]
		if framed? [emit-close-frame]					;-- new value passed to the enclosing frame
		unless set? [pc: next pc]
	]
	
	comp-arguments: func [spec [block!] nb [integer!] /ref name [refinement!] /local word paths type][
		if ref [spec: find/tail spec name]
		paths: length? paths-stack
		
		repeat i nb [
			while [not any-word? spec/1][				;-- skip attributs and docstrings
				spec: next spec
			]
			switch type?/word spec/1 [
				lit-word! [
					either all [
						tail? pc
						all [spec/2 find spec/2 'any-type!]
					][
						emit 'unset/push				;-- provide unset as placeholder
						insert-lf -1
					][
						type: either all [path? pc/1 get-word? pc/1/1][
							'get-path!
						][type?/word pc/1]
						switch/default type [
							get-word! [
								add-symbol to word! pc/1
								comp-expression
							]
							lit-word! [
								add-symbol word: to word! pc/1
								emit 'lit-word/push
								emit decorate-symbol word
								insert-lf -2
								pc: next pc
							]
							word! [
								add-symbol word: to word! pc/1
								emit-push-word word	word	;@@ add specific type checking
								pc: next pc
							]
							lit-path! [comp-literal/inactive]
							paren! get-path! [comp-expression]
						][
							comp-literal
						]
					]
				]
				get-word! [comp-literal/inactive]
				word!     [comp-expression]
			]
			if paths < length? paths-stack [
				if find/only [stack/unwind stack/unwind-func] last output [i: i + 1] ;-- count nested argument with path
				repeat n nb - i + 1 [
					emit [stack/push pos +]
					emit n - 1
					insert-lf -4
				]
				return true								;-- stop compiling new arguments
			]
			spec: next spec
		]
		false
	]
		
	comp-call: func [
		call [word! path!]
		spec [block!]
		/with symbol ctx-name [word!]
		/thru
		/local 
			item name compact? refs ref? cnt pos ctx mark list offset emit-no-ref
			args option stop? original get? dyn-list blk native? code type v id
	][
		either all [not thru spec/1 = 'intrinsic!][
			switch any [all [path? call call/1] call] keywords
		][
			if all [path? call (length? call) <> length? unique call][
				pc: back pc
				throw-error ["duplicate or invalid refinement usage:" call]
			]
			compact?: spec/1 <> 'function!				;-- do not push refinements on stack
			refs: make block! 1							;-- refinements storage in compact mode
			cnt: 0
			
			name: original: either path? call [call/1][call]
			name: to word! clean-lf-flag name
			either all [with not empty? locals-stack not compact?][	;-- only if in a function's body
				emit reduce [							;-- special case for path-generated wrapper functions
					'stack/mark-func
					frame-symbol name
					get-func-ctx name ctx-name			;-- function's own context (for the caller-side swap)
				]
				insert-lf -3
				append frame-kinds 'func
			][
				emit-open-frame/with name spec/1 ctx-name
			]
			current-call: call							;-- for error reporting
			pos: pc
			comp-arguments spec/3 spec/2				;-- fetch arguments
			
			if all [path? call none? spec/4][
				pc: back pos
				throw-error [call/1 "has no refinement"]
			]
			
			either compact? [							;-- native/action/routine compact refinements case
				refs: either spec/4 [
					head insert/dup make block! 8 -1 (length? spec/4) / 3	;-- init with -1
				][
					[]									;-- function with no refinements
				]
				if path? call [
					cnt: spec/2							;-- function base arity
					get?: to-logic find call get-word!
					foreach ref next call [
						ref: to refinement! original: ref
						unless pos: find/skip spec/4 ref 3 [
							throw-error [call/1 "has no refinement called" ref]
						]
						either get? [
							unless dyn-list [dyn-list: make block! 2]
							redirect-to blk: make block! 4 either get-word? original [
								[emit-get-word to-word ref original]
							][
								[emit [logic/push true]]
							]
							repend dyn-list [to-paren blk pos/2 cnt pos/3]
						][
							poke refs pos/2 cnt				;-- set refinement's arguments base offset
						]
						unless stop? [
							stop?: comp-arguments/ref spec/3 pos/3 ref ;-- fetch refinement arguments
						]
						cnt: cnt + pos/3				;-- increase by nb of arguments
					]
					if dyn-list [
						insert dyn-list reduce [to-word form native?: spec/1 <> 'action! (length? spec/4) / 3]
						insert dyn-list get-native-ID name native?
						code: reduce ['call-with-array* dyn-list]
						either native? [emit-native/applied name code][emit code insert-lf -2]
						emit-close-frame
						exit
					]
				]
			][											;-- prepare function! stack layout
				emit-no-ref: [							;-- populate stack for unused refinement
					emit [logic/push false]				;-- unused refinement is set to FALSE
					insert-lf -2
					loop args [
						emit 'none/push					;-- unused arguments are set to NONE
						insert-lf -1
					]
				]
				either path? call [						;-- call with refinements?
					ctx: copy spec/4					;-- get a new context block
					foreach ref next call [
						unless find [word! get-word!] type?/word ref [throw-error ["incompatible type" ref "in" call]]
						option: to refinement! ref
						
						unless pos: find/skip spec/4 option 3 [
							throw-error [call/1 "has no refinement called" ref]
						]
						get?: get-word? ref
						offset: 2 + index? pos
						v: either not get? [true][
							unless dyn-list [dyn-list: make block! 2]
							repend dyn-list [ref  symbol-index? spec/3 to word! ref  pos/3]
							to-get-word ref
						]
						poke ctx index? pos v			;-- switch refinement to true or get-word in context
						unless zero? args: pos/3 [		;-- process refinement's arguments
							list: make block! 1
							ctx/:offset: list 			;-- compiled refinement arguments storage
							mark: tail output
							unless stop? [
								stop?: comp-arguments/ref spec/3 args option
							]
							append/only list copy mark
							clear mark
						]
					]
					forall ctx [						;-- push context values on stack
						switch type: type?/word ctx/1 [
							refinement! [				;-- unused refinement
								args: either block? ctx/3 [length? ctx/3][ctx/3]
								do emit-no-ref
							]
							logic!
							get-word! [					;-- used refinement
								emit compose [logic/push (pick [true false] type = 'logic!)]
								insert-lf -2
								if block? ctx/3 [
									foreach code ctx/3 [emit code] ;-- emit pre-compiled arguments
								]
							]
						]
					]
					if dyn-list [
						foreach [name idx nb] dyn-list [
							mark: tail output
							emit 'set-opt-refinement*
							emit-get-word to-word name name
							emit reduce [idx nb]
							new-line/all mark off
							insert-lf -5
						]
					]
				][										;-- call with no refinements
					if spec/4 [
						foreach [ref offset args] spec/4 emit-no-ref
					]
				]
			]
			
			switch spec/1 [
				intrinsic!								;-- fallback to native case
				native! 	[emit-native/with name refs]
				action! 	[emit-action/with name refs]
				op!			[]
				routine!	[emit-routine any [symbol name] spec/3]
				function! 	[
					emit decorate-func any [symbol name]
					insert-lf either with [emit ctx-name -2][-1]
				]
				
			]
			emit-close-frame
		]
	]
	
	comp-local-set: func [name [word!]][
		emit-open-frame 'set
		comp-expression
		emit [copy-cell stack/arguments]
		emit decorate-symbol name
		insert-lf -3
		emit-close-frame
	]
	
	comp-set-make: has [entry name ts idx][
		name: pc/-1
		switch/default pc/2 [
			datatype! [
				either pc/3 = #get-definition [
					redbin/emit-word/root/set? name none none
					redbin/emit-datatype pc/4
					pc: skip pc 4
					yes
				][
					no
				]
			]
			typeset! [									;-- fold constant `make typeset! [base-datatypes]`
				either all [block? pc/3 not infix? skip pc 3 ts: const-typeset-bits pc/3][ ;-- the block is the whole spec argument
					idx: redbin/emit-typeset/root ts/1 ts/2 ts/3 ;-- built at compile time, but assigned
					emit compose [							;-- where the source assigns it
						stack/push as red-value! get-root (idx)
					]
					insert-lf -5
					emit-set-top name name
					pc: skip pc 3
					yes
				][
					no
				]
			]
			action!
			native! [
				either pc/3/2 = #get-definition [
					redbin/emit-word/root/set? name none none
					either pc/2 = 'action! [
						redbin/emit-native/action pc/3/3 pc/3/1
					][
						redbin/emit-native pc/3/3 pc/3/1
					]
					fetch-functions back pc
					pc: skip pc 3
					yes
				][
					no
				]
			]
		][
			no
		]
	]
	
	comp-set-word: func [
		/native
		/local 
			name value ctx original obj obj-bound? deep? inherit? proto
			defer mark start take-frame preset? no-check?
	][
		name: original: pc/1
		pc: next pc
		unless local-word? name: to word! clean-lf-flag name [
			add-symbol name
			add-global name
		]
		
		if infix? pc [
			emit-push-word original original
			exit
		]
		if all [not booting? find intrinsics name][
			throw-error ["attempt to redefine a keyword:" name]
		]
		
		obj-bound?: all [
			rebol-gctx <> obj: bind? original
			not find shadow-funcs obj
		]
		deep?: 1 < length? obj-stack
		mark: tail output
		take-frame: [start: copy mark clear mark not block? pc/1]
		
		;-- Try to push the name/value pair into Redbin data --
		all [
			not deep?
			rebol-gctx = obj
			empty? expr-stack
			pc/1 = 'make
			comp-set-make
			exit
		]
		if all [word? name find [path! word!] type?/word pc/1 is-object? pc/1][
			register-object/store pc/1 name
			no-check?: yes
		]
		;-- General case: emit stack-oriented construction code --
		if native [										;-- fused set-word needs no frame nor word push
			emit-open-frame 'set
			pc: back pc
			comp-expression								;-- fetch a value (1st argument)
		]
		
		push-call 'set
		case [
			all [
				pc/1 = 'make
				any [pc/2 = 'object! proto: is-object? pc/2]
			][
				do take-frame
				check-redefined name original
				pc: next pc
				defer: either proto [
					comp-context/with/extend original proto
				][
					comp-context/with original
				]
				unless defer [insert mark start]		;-- restore beginning of frame
			]
			all [
				any [word? pc/1 all [path? pc/1 not get-word? pc/1/1]]
				do take-frame
				any [not find [object context construct] pc/1 check-redefined name original]
				defer: dispatch-ctx-keywords/with original pc/1
			][]
			'else [
				if start [emit start]
				unless any [obj-bound? no-check?][check-redefined name original]
				check-cloned-function name original
				comp-substitute-expression				;-- fetch a value (2nd argument)
			]
		]
		pop-call
		
		if block? defer [								;-- object or function case
			emit start
			emit defer
		]
		
		either native [
			emit-native/with 'set [-1 -1 -1 -1]			;@@ refinement not handled yet
			emit-close-frame
		][
			emit-set-top name original					;-- fused set-word: no frame, value on stack top
		]
	]

	comp-word: func [/literal /final /thru /local name local? alter emit-word original new ctx defer rd-op op][
		name: to word! original: pc/1
		local?: local-bound? original
		
		emit-word: [
			either lit-word? original [					;@@
				emit-push-word name original
			][
				either literal [
					emit-get-word/literal name original
				][
					emit-get-word name original
				]
			]
		]
		
		if defer: dispatch-ctx-keywords original [
			if block? defer [emit defer]
			exit
		]
		pc: next pc										;@@ move it deeper
		
		case [
			all [not thru name = 'exit	][comp-exit]
			all [not thru name = 'return][comp-return]
			all [not thru name = 'self	][comp-self original]
			all [
				not final
				not local?
				name = 'make
				word? pc/1
				any-function? pc/1
			][
				if pc/1 = 'routine! [throw-error "MAKE routine! is not supported"]
				defer: fetch-functions skip pc -2		;-- extract functions definitions
				pc: back pc
				comp-word/final
				if defer [								;-- make op! func ... post-processing
					repend op-actions [
						defer
						name: to word! next next form first find/last skip tail output -10 get-word!
					]
					all [
						entry: find functions name
						1 < length? obj-stack
						append entry/2 select objects do obj-stack	;-- append context name if method
					]
				]
			]
			all [
				not literal
				not local?
				any [
					all [
						alter: get-prefix-func original
						entry: find functions alter
						name: alter
					]
					all [
						rebol-gctx = bind? original
						entry: find functions name
					]
				]
			][
				;-- select-ssa may remap `name` to an alias target (e.g. `time-it: :dt`
				;-- => `time-it` -> `dt`) whose `functions` entry was removed by a later
				;-- redefinition (`dt:` set-word). Keep the existing entry in that case,
				;-- since the alias retained an equivalent spec.
				if all [alter: select-ssa name name: alter][
					if new: find functions alter [entry: new]
				]
			
				if all [									;-- (frameless read1*) read-only action with a simple operand
					rd-op: select readonly-actions name
					entry/2/1 = 'action!				;-- a real action (not user-redefined to a function)
					not tail? pc
					not infix? next pc					;-- operand is the complete arg (no trailing infix: length? a + b)
					op: fused-operand pc/1				;-- single simple operand -> value-slot pointer
					block? op
				][
					add-symbol name
					emit 'actions/read1*
					emit op								;-- splice operand pointer feeder
					emit rd-op							;-- op-id
					emit prefix-exec name				;-- sym for the fallback frame
					insert-lf negate (2 + length? op)
					pc: next pc							;-- consume the operand
					exit
				]
				either ctx: any [
					obj-func-call? original
					pick entry/2 5
				][
					comp-call/with name entry/2 name ctx
				][
					comp-call name entry/2
				]
			]
			any [
				find globals name
				find-contexts name
			][
				do emit-word
			]
			'else [
				either job/red-strict-check? [
					pc: back pc
					throw-error ["undefined word" pc/1]
				][
					add-symbol to word! first back pc
					do emit-word
				]
			]
		]
	]
	
	search-expr-end: func [pos [block! paren!]][
		if infix? next pos [pos: search-expr-end skip pos 2]
		pos
	]
	
	make-func-prefix: func [name [word!]][
		load rejoin [									;@@ cache results locally
			head remove back tail form functions/:name/1 "s/"
			name #"*"
		]
	]
	
	readonly-actions: [									;-- (frameless read1*) single-arg read-only series actions -> op-id (must match runtime read1*)
		length?	1
		index?	2
		head?	3
		tail?	4
		next	5
		back	6
		head	7
		tail	8
	]

	fused-op-id: [
	;--	prefix name			R/S op code			kind
		add					OP_ADD				math
		subtract			OP_SUB				math
		multiply			OP_MUL				math
		and~				OP_AND				math
		or~					OP_OR				math
		xor~				OP_XOR				math
		equal?				COMP_EQUAL			cmp
		not-equal?			COMP_NOT_EQUAL		cmp
		strict-equal?		COMP_STRICT_EQUAL	cmp
		lesser?				COMP_LESSER			cmp
		lesser-or-equal?	COMP_LESSER_EQUAL	cmp
		greater?			COMP_GREATER		cmp
		greater-or-equal?	COMP_GREATER_EQUAL	cmp
	]

	fused-operand: func [token /local obj ctx idx name new][
		;-- returns an emission block (red-value! pointer), an integer (literal) or none (not fusable)
		case [
			integer? :token [token]
			all [
				word? :token
				not find functions get-prefix-func to word! token ;-- a function or an object method: would be a call
				not find intrinsics token
				not find [true false yes no on off none] token
				token <> 'self							;-- compiled by comp-self
			][
				either all [
					rebol-gctx <> obj: bind? token
					ctx: select shadow-funcs obj
				][
					either all [not empty? ctx-stack ctx <> last ctx-stack][
						none							;-- outer function context: not fusable
					][
						reduce [decorate-symbol/no-alias token] ;-- local slot pointer
					]
				][
					either all [
						rebol-gctx <> obj
						ctx: select objects obj
						attempt [idx: get-word-index/with to word! token ctx]
					][
						reduce [						;-- object field slot pointer
							'get-local-ptr*
							either parent-object? obj ['octx][ctx]
							idx
						]
					][
						name: to word! token
						case [
							all [new: select-ssa name not find-function new new][
								none					;-- SSA-renamed: not fusable
							]
							all [
								job/red-strict-check?
								not find globals name
								not find-contexts name
							][
								none					;-- undefined word: let comp-word report it
							]
							'else [
								add-symbol name
								reduce ['get-ptr* prefix-exec name] ;-- global slot pointer
							]
						]
					]
				]
			]
			'else [none]
		]
	]

	fused-cmp-mark: none								;-- region of the last emitted fused comparison
	fused-cmp-end:  none

	fused-fname: func [kind [word!] first? [logic!] int? [logic!]][ ;-- pick the fused runtime entry
		either kind = 'math [
			either first? [
				either int? ['actions/op2i*]['actions/op2*]
			][
				either int? ['actions/op2-topi*]['actions/op2-top*]
			]
		][
			either first? [
				either int? ['actions/cmp2i*]['actions/cmp2*]
			][
				either int? ['actions/cmp2-topi*]['actions/cmp2-top*]
			]
		]
	]

	comp-fused-binop: func [
		;-- a left-associative chain of binary ops with simple operands: emit fused runtime
		;-- calls with no frames. First op takes a pointer left operand; the rest take the
		;-- running accumulator from the stack top (-top* variants).
		/local end n i op name entry spec operands ops codes kinds right left k single? int? fname cnt
	][
		end: search-expr-end pc							;-- points at the last operand
		n: offset? pc end								;-- number of ops × 2 (even)
		if any [n < 2 odd? n][return false]

		left: fused-operand pc/1
		unless block? left [return false]				;-- first left operand must be a pointer

		operands: reduce [left]
		ops:   make block! 4
		codes: make block! 4
		kinds: make block! 4
		i: 2
		forever [
			op: pick pc i
			unless word? op [return false]
			name: any [select op-actions op op]
			unless entry: find/skip fused-op-id name 3 [return false]
			spec: select functions name
			unless spec [return false]
			unless spec/1 = either entry/3 = 'math ['action!]['native!][return false]
			right: fused-operand pick pc i + 1
			if none? right [return false]
			append ops op
			append codes entry/2
			append kinds entry/3
			append/only operands right
			if i >= n [break]
			i: i + 2
		]

		single?: n = 2
		fused-cmp-mark: none
		repeat k length? ops [
			add-symbol op: to word! ops/:k
			right: operands/(k + 1)
			int?:  integer? right
			if all [single? kinds/1 = 'cmp][fused-cmp-mark: tail output] ;-- track single cmp for cond fusing
			fname: fused-fname kinds/:k k = 1 int?
			emit fname
			emit codes/:k								;-- math-op!/comparison-op! code
			emit prefix-exec op							;-- op's symbol for the generic-path frame
			cnt: 3										;-- fname + code + sym
			if k = 1 [emit operands/1 cnt: cnt + length? operands/1] ;-- pointer left operand (first op only)
			either int? [emit right cnt: cnt + 1][emit right cnt: cnt + length? right]
			insert-lf negate cnt
		]
		fused-cmp-end: if fused-cmp-mark [tail output]

		pc: next end									;-- step past the last operand
		true
	]

	fused-cond-call?: func [pos [block!]][			;-- does pos hold a complete trailing fused comparison?
		unless find/only reduce ['actions/cmp2* 'actions/cmp2i*] pos/1 [return no]
		pos: next pos
		while [not tail? pos][
			unless cond-arg? pos/1 [return no]
			pos: next pos
		]
		yes
	]

	take-fused-cond: func [/local tokens][			;-- extract a just-emitted fused comparison, if any
		unless all [
			fused-cmp-mark
			fused-cmp-end
			same? fused-cmp-end tail output
			not same? fused-cmp-mark fused-cmp-end
			fused-cond-call? fused-cmp-mark			;-- content check: output regions may get copied/cleared
		][return none]
		tokens: copy fused-cmp-mark
		clear fused-cmp-mark
		fused-cmp-mark: none
		fused-cmp-end: none
		tokens
	]

	emit-fused-cond: func [tokens [block!] not? [logic!] /keyword kw [word!]][ ;-- emit a direct conditional test
		change/only tokens select/only reduce [
			'actions/cmp2*  'actions/cmp2b*
			'actions/cmp2i* 'actions/cmp2ib*
		] tokens/1
		append tokens pick [yes no] not?				;-- negation flag
		new-line/all tokens off
		emit any [kw 'either]
		emit tokens
		insert-lf negate 1 + length? tokens
	]

	stmt-root?: no										;-- yes: current expression is in statement position
	tail-dead?: no										;-- yes: enclosing block's tail value is discarded

	fusable-cond?: func [/local op name entry spec][	;-- pure lookahead: pc starts a fusable comparison?
		all [
			word? op: pc/2
			entry: find/skip fused-op-id name: any [select op-actions op op] 3
			entry/3 = 'cmp
			spec: select functions name
			spec/1 = 'native!
			2 = offset? pc search-expr-end pc
			block? fused-operand pc/1					;-- pointer operand required on the left
			not none? fused-operand pc/3				;-- pointer or integer literal on the right
		]
	]

	cond-arg?: func [t][							;-- is the token a valid fused-comparison argument?
		any [
			integer? :t
			all [path? :t 'exec = first :t]
			:t = 'octx
			:t = 'get-ptr*
			:t = 'get-local-ptr*
			all [word? :t #"~" = first mold :t]
			all [word? :t find/match mold :t "ctx||"]
			all [word? :t find/match mold :t "COMP_"]
		]
	]

	fuse-cond-block: func [blk [block!] /local pos p t][	;-- rewrite a trailing fused comparison as direct test
		pos: back tail blk
		while [									;-- skip trailing source comments (-v >= 1)
			all [not head? pos any [string? pos/1 comment-marker = pos/1]]
		][
			pos: back pos
		]
		unless 'stack/reset = pos/1 [return no]			;-- statement boundary reset after the test value push
		p: pos
		t: none
		until [
			if any [head? p 9 < offset? p pos][return no]
			p: back p
			t: p/1
			any [
				find/only reduce ['actions/cmp2* 'actions/cmp2i*] t ;-- found the call head: stop
				either cond-arg? t [no][return no]				;-- skip over argument tokens only
			]
		]
		change/only p either t = 'actions/cmp2* ['actions/cmp2bl*]['actions/cmp2ibl*] ;-- also fills the loop's value slot
		remove pos										;-- the trailing reset is not needed anymore
		if all ['stack/reset = blk/1 2 = index? p][remove blk]	;-- head reset is dead if test is alone
		yes
	]

	check-infix-operators: func [
		root? [logic!]
		/local name op pos end ops spec substitute cnt paths single?
	][
		if infix? pc [return false]						;-- infix op already processed,
														;-- or used in prefix mode.
		if infix? next pc [
			if comp-fused-binop [return true]
			substitute: [
				if paths < length? paths-stack [
					emit [stack/push pos +]
					emit cnt
					insert-lf -4
					cnt: cnt + 1
				]
			]
			cnt: 0
			pos: pc
			end: search-expr-end pos					;-- recursive search of expression end
			
			ops: make block! 1
			pos: end									;-- start from end of expression
			until [
				op: pos/-1
				name: any [select op-actions op op]
				insert ops name							;-- remember ops in left-to-right order
				either 'function! = all [				;-- op backed by a function!: open a function frame
					spec: select functions name			;-- (required by the caller-side context swap)
					spec/1
				][
					unless find symbols op [add-symbol op]
					emit 'stack/mark-func
					emit prefix-exec op
					emit get-func-ctx name none
					insert-lf -3
					append frame-kinds 'func
				][
					emit-open-frame op
				]
				pos: skip pos -2						;-- process next previous op
				pos = pc								;-- until we reach the beginning of expression
			]
			paths: length? paths-stack
			comp-expression/no-infix					;-- fetch first left operand
			do substitute
			pc: next pc

			forall ops [
				paths: length? paths-stack
				single?: path? pc/1
				comp-expression/no-infix				;-- fetch right operand
				if single? [do substitute]
				
				name: ops/1
				spec: functions/:name
				switch/default spec/1 [
					function! [
						emit decorate-func name
						insert-lf either spec/5 [emit spec/5 -2][-1]
					]
					routine!  [emit-routine name spec/3]
				][
					emit make-func-prefix name
					insert-lf either spec/1 = 'native! [emit 'yes -2][-1] ;-- request run-time type-checking
				]
				
				emit-close-frame
				unless tail? next ops [pc: next pc]		;-- jump over op word unless last operand
			]
			return true									;-- infix expression processed
		]
		false											;-- not an infix expression
	]
	
	prepare-typesets: func [name [word!] spec [block!] /local list cnt arg expr][
		list: insert make block! 10 [0 0x0]				;-- insert fake debug header info
		cnt: 0
		
		parse spec [
			any [
				set arg [word! | lit-word! | get-word!] (
					append list compose [
						(emit-type-checking/native arg spec)
						(cnt)
						stack/arguments
					]
					new-line back tail list off
					insert-lf either cnt > 0 [
						expr: to paren! compose [stack/arguments + (cnt)]
						expr: insert expr [0 0x0]		;-- insert fake debug header info				
						change/only back tail list expr
						-5
					][-3]
					cnt: cnt + 1
				)
				| refinement! (cnt: cnt + 1)
				| skip
			]
		]
		unless empty? list [
			list: insert list [0 0x0]
			list: reduce ['if 'check? list]
			repend native-ts [name list]
		]
	]
		
	process-typecheck-directive: func [spec [word! block!] /local name res pos refs][
		name: either block? spec [spec/1][spec]
		if pos: select [								;-- words protected from macro replacement
			-unless-	unless
			-forever-	forever
			-does-		does
			-prin-		prin
			-positive?-	positive?
			-negative?-	negative?
			-max-		max
			-min-		min
			-zero?-     zero?
		] name [
			name: pos
		]
		res: select native-ts name
		
		if all [res block? spec][
			refs: functions/:name/4
			spec: next spec
			parse res/3 [								;-- rewrite checks for optional args
				some [
					pos: 'type-check-alt (
						if tail? spec [throw-error ["missing values in #typecheck block:" spec]]
						pos/1: 'type-check-opt
						pos/2: pick spec select refs to refinement! next form pos/2
						remove at pos 8
						new-line pos yes
					) 2 skip
					| skip
				]
			]
		]
		res
	]
	
	process-get-directive: func [
		spec code [block!] /local obj fpath ctx blk idx
	][
		switch/default type?/word spec [
			path! [
				unless parse spec [some word!][
					throw-error ["invalid #get argument:" spec]
				]
				set [obj fpath] object-access? spec
				ctx: second obj: find objects obj
				unless idx: get-word-index/with last spec ctx [return none]
				remove/part code 2
				blk: [red/word/get-in (decorate-exec-ctx ctx) (idx)]
				insert code compose blk
			]
			word! [
				remove/part code 2
				insert code compose [red/word/get (prefix-exec spec)]
			]
		][throw-error ["invalid #get argument:" spec]]
	]
	
	process-in-directive: func [
		path word code [block!] /local obj fpath ctx blk idx
	][
		if any [not path? path not any-word? :word][
			throw-error ["invalid #in argument:" mold path mold :word]
		]
		append path word
		set [obj fpath] object-access? path
		ctx: second obj: find objects obj
		unless idx: get-word-index/with word ctx [return none]
		remove/part code 3
		blk: [red/object/get-word (decorate-exec-ctx ctx) (idx)]
		insert code compose blk
	]
	
	process-call-directive: func [
		body [block!] global?
		/local name spec cmd types type arg path ctx offset
	][
		name: body/1
		switch/default type?/word name [
			word! [name: to word! clean-lf-flag name]
			path! [set [path name ctx] obj-func-path? body/1]
		][
			throw-error ["invalid function name in #call:" mold body]
		]
		if any [
			not spec: select functions name
			not spec/1 = 'function!
		][
			throw-error ["invalid #call function name:" name]
		]
		either global? [
			emit 'red/stack/mark-func
			emit frame-symbol name
			emit get-func-ctx name none
			insert-lf -3
		][
			emit-open-frame name
		]
		types: spec/3
		body: next body
		
		loop spec/2 [									;-- process arguments
			type: none
			types: find/tail types word!
			if block? types/1 [
				either 1 = length? types/1 [
					type: types/1/1
				][
					arg: body/1
					if word? arg [arg: attempt [get arg]]
					type: none
					foreach value types/1 [
						if value = type?/word arg [type: value break]
					]
				]
				if find [any-type! object!] type [type: none]
			]
			offset: either type [
				cmd: to path! reduce [to word! form get type 'push]
				if global? [insert cmd pick [exec red] type = 'event!] ;@@ ad-hoc treatment of event!...
				-1
			][
				cmd: [red/stack/push as cell!]
				-3
			]
			emit cmd
			insert-lf offset
			case [
				none? body/1 [
					throw-error ["missing argument(s) in #call body"]
				]
				body/1 = 'as [
					emit either type [copy/part body 3][body/3] ;-- no type: already casted to cell!
					body: skip body 3
				]
				all [not type paren? body/1 body/1/1 = 'as][
					emit to paren! skip body/1 2		;-- same, in parentheses
					body: next body
				]
				body/1 = 'none [
					body: next body
				]
				'else [
					emit body/1
					body: next body
				]
			]
		]
		
		types: next types								;-- process refinements
		while [not tail? types][
			switch type?/word types/1 [
				refinement! [
					if types/1 = /local [break]
					emit 'red/logic/push 
					emit to word! form to logic! all [
						path? path
						find path to word! types/1
					]
					insert-lf -2
				]
				word! [
					emit 'red/none/push
					insert-lf -1
				]
				set-word! [break]
			]
			types: next types
		]
		
		name: decorate-func name						;-- function call
		if global? [name: decorate-exec-ctx name]
		emit name
		insert-lf either ctx [emit decorate-exec-ctx ctx -2][-1]
		
		either global? [
			emit 'red/stack/unwind-func-last
			insert-lf -1
			emit 'red/stack/reset
		][
			emit-close-frame
			emit 'stack/reset
		]
		insert-lf -1
	]
	
	in-cache?: func [file [file!] /local path][
		either encap? [
			if exists?-cache file [return yes]
			if any [not value? 'script-path not script-path][return no]
			
			path: either slash = first script-path [
				skip script-path length? system/script/path
			][
				script-path
			]
			exists?-cache secure-clean-path join path file
		][
			no
		]
	]
	
	comp-include: func [pc [block!] /only /local file saved version mark script-file cache? saved-script-path saved-include-stk][
		unless file? file: pc/2 [
			throw-error ["#include requires a file argument:" pc/2]
		]
		cache?: in-cache? file
		if only [saved-include-stk: copy include-stk]
		append include-stk script-path
		saved-script-path: script-path

		if all [not booting? relative-path? file][
			file: clean-path join any [script-path main-path] file
		]
		script-path: either find file slash [
			first split-path file
		][
			none
		]

		unless any [cache? booting? exists? file][
			throw-error ["include file not found:" pc/2]
		]
		either find included-list file [
			script-path: take/last include-stk
			remove/part pc 2
			if only [script-path: saved-script-path]
		][
			script-file: file
			if all [slash <> first file	script-path][
				script-file: clean-path join script-path pc/2
			]
			append script-stk script-file
			emit reduce [						;-- force a newline at head
				#script script-file
			]
			saved: script-name
			unless only [insert skip pc 2 #pop-path]
			src: load-source/header file
			src: preprocessor/expand src job
			change/part pc next src 2			;@@ Header skipped, should be processed
			script-name: saved
			append included-list file
			if only [
				script-path: saved-script-path
				include-stk: saved-include-stk
			]
			unless any [only empty? expr-stack][comp-expression]
		]
	]

	comp-directive: has [mark value][
		switch pc/1 [
			#include [
				comp-include pc
				true
			]
			#pop-path [
				take/last script-stk
				script-path: take/last include-stk
				pc: next pc
			]
			#system [
				unless block? pc/2 [
					throw-error "#system requires a block argument"
				]
				process-include-paths pc/2
				process-calls pc/2
				preprocess-strings pc/2					;-- encode strings for Red/System
				emit reduce [							;-- force a newline at head
					#script script-name
				]
				mark: tail output
				emit pc/2
				new-line mark on
				emit reduce [							;-- force a newline at head
					#script script-name
				]
				pc: skip pc 2
				true
			]
			#system-global [
				unless block? pc/2 [
					throw-error "#system-global requires a block argument"
				]
				process-include-paths pc/2
				preprocess-strings pc/2					;-- encode strings for Red/System
				unless sys-global/1 = 'Red/System [
					append sys-global copy/deep [Red/System []]
				]
				append sys-global pc/2
				repend sys-global [						;-- force a newline at head
					#script script-name
				]
				pc: skip pc 2
				true
			]
			#get-definition [							;-- temporary directive
				either value: select extracts/definitions pc/2 [
					change/only/part pc value 2
					comp-expression						;-- continue expression fetching
				][
					pc: next pc
				]
				true
			]
			#register-intrinsics [						;-- internal boot-level directive
				if booting? [
					pc: next pc
					make-keywords						;-- register intrinsics functions
				]
				booting?
			]
		]
	]
	
	comp-substitute-expression: has [paths mark][
		paths: length? paths-stack
		mark: tail output
		
		comp-expression
		
		if all [
			paths < length? paths-stack
			not find mark [stack/push pos]
		][
			emit [stack/push pos + 0]
			insert-lf -4
		]
		mark: none
	]
	
	comp-expression: func [/no-infix /root /close-path /local out paths][
		root: to logic! root
		stmt-root?: root								;-- statement position info for keyword compilers
		if any [root close-path][out: tail output]
		paths: length? paths-stack
		
		unless no-infix [
			if check-infix-operators root [
				if all [root 'stack/reset <> last output][
					emit-stack-reset					;-- clear stack from last root expression result
				]
				exit
			]

		]
		if tail? pc [
			pc: any [find/reverse pc current-call back pc]
			throw-error "missing argument"
		]
		
		switch/default type?/word pc/1 [
			issue!		[
				either all [
					issue? pc/1
					any [
						unicode-char?  pc/1
						float-special? pc/1
						percent-value? pc/1
					]
				][
					comp-literal						;-- issue! used for special encoding
				][
					unless comp-directive [comp-literal]
				]
			]
			;-- active datatypes with specific literal form
			set-word!	[comp-set-word]
			word!		[comp-word]
			get-word!	[comp-word/literal]
			paren!		[comp-paren root]
			set-path!	[comp-path/set? root]
			path! 		[comp-path root]
		][
			comp-literal
		]
		if root [
			either all [tail? pc not tail-dead?][
				unless find/only [stack/reset stack/unwind] last output [
					emit-dyn-check
				]
			][
				if 'stack/reset <> last output [
					flush-statement-tail				;-- clear stack from last root expression result
				]
			]
		]
		if any [root close-path][
			if paths < length? paths-stack [
				emit-dynamic-path out
				if tail? pc [emit-dyn-check]
			]
		]
	]
	
	comp-paren: func [root? [logic!]][
		emit-open-frame 'paren
		comp-next-block root?
		emit-close-frame
	]
	
	comp-next-block: func [root? [logic!] /with blk /local saved pos saved-dead][
		saved: pc
		pc: any [blk pc/1]
		saved-dead: tail-dead?
		tail-dead?: no
		comp-block
		tail-dead?: saved-dead
		
		unless root? [
			case [
				'stack/reset = last output [remove back tail output]
				all [
					comment-marker = pick tail output -2
					'stack/reset = pick tail output -3
				][
					remove skip tail output -3
				]
			]
		]
		pc: next saved
	]
	
	comp-chunked-block: has [list mark saved saved-dead][
		list: make block! 10
		saved: pc
		pc: pc/1										;-- dive in nested code
		mark: tail output
		saved-dead: tail-dead?
		tail-dead?: no
		comp-block/with [
			mold mark									;-- black magic, fixes #509, R2 internal memory corruption
			append/only list copy mark
			clear mark
		]
		
		tail-dead?: saved-dead
		pc: next saved
		list
	]
	
	comp-sub-block: func [origin [word!] /bare /dead /with body /local mark saved saved-dead][
		unless any [with block? pc/1][
			throw-error [
				"expected a block for" uppercase form origin
				"instead of" mold type? pc/1 "value"
			]
		]

		mark: tail output
		saved: pc
		saved-dead: tail-dead?
		tail-dead?: to logic! dead						;-- propagate dead tail value info
		pc: any [body pc/1]								;-- dive in nested code
		comp-block
		tail-dead?: saved-dead
		pc: next saved									;-- step over block in source code

		convert-to-block mark
		either any [bare origin = 'func-body][			;-- no-op: nothing pushed before block entry
			head last output
		][
			head insert last output [
				stack/reset
			]
		]
	]
	
	comp-block: func [
		/with body [block!]
		/no-root
		/local expr size
	][
		if tail? pc [
			emit 'unset/push
			insert-lf -1
			exit
		]
		while [not tail? pc][
			expr: pc
			either no-root [comp-expression][comp-expression/root]
			
			if all [verbose > 3 positive? size: offset? expr pc][probe copy/part expr size]
			if verbose > 0 [emit-src-comment expr]
			
			if with [do body]
		]
	]
	
	store-header: func [spec [block!] /local saved][
		unless empty? spec [
			saved: pc
			pc: compose/only [system/script/header: construct/with (spec) system/standard/header]
			comp-block
			pc: saved
		]
	]
	
	register-object: func [obj [word! path!] name /store /local pos prev entry o][
		if pos: any [
			all [path? obj object? o: attempt [do head insert copy obj get-obj-base-word obj/1] find-object o]
			all [not path? obj find-object/by-name obj]
		][
			;if prev: find get-obj-base name name [prev/1: none] ;-- unbind word with previous object

			insert entry: tail objects copy/part pos 6
			entry/1: to word! name			;@@ set-path! case
			if store [
				obj: entry/2
				either set-path? name [
					do reduce [to set-path! join-obj-stack to path! name obj] ;-- set object in shadow tree
				][
					unless tail? next obj-stack [		;-- set object in shadow tree (if sub-object)
						do reduce [to set-path! join-obj-stack name obj]
					]
				]
			]
		]
	]
	
	register-user-type: func [name [any-word! set-path!] spec [block!] /store /local found? types pos prev entry obj][
		found?: no
		types: spec
		
		forall types [
			if #"!" <> last mold types/1 [				;-- enforce trailing ! convention
				throw-error ["invalid type specified:" mold spec]
			]
			if pos: find/skip objects types/1 6 [
				if found? [throw-error ["unsupported multiple object type spec:" mold spec]]
				if prev: find get-obj-base name name [prev/1: none] ;-- unbind word with previous object

				insert entry: tail objects copy/part pos 6
				entry/1: to word! name			;@@ set-path! case
				types/1: 'object!
				
				if store [
					obj: entry/2
					either set-path? name [
						do reduce [to set-path! join-obj-stack to path! name obj] ;-- set object in shadow tree
					][
						unless tail? next obj-stack [		;-- set object in shadow tree (if sub-object)
							do reduce [to set-path! join-obj-stack name obj]
						]
					]
				]
				found?: yes
			]
		]
	]
	
	preprocess-types: func [name spec [block!] /local pos][
		parse spec [
			any [pos: word! block! (register-user-type pos/1 pos/2) | skip]
		]
	]
	
	encap-preprocess: func [code [block!] /local prolog rule p][
		prolog: make block! 1
		parse code rule: [
			any [
				p: set-word! 'routine block! block! (
					insert/part tail prolog p 4
					p: remove/part p 4
				) :p
				| p: [#system | #system-global] block! (
					insert/part tail prolog p 2
					p: remove/part p 2
				) :p
				| p: #include (pc: p comp-include/only p) :p
				| p: [block! | paren!] :p into rule
				| skip
			]
		]
		reduce [prolog code]
	]
	
	comp-bodies: has [pos entry nested][
		obj-stack: to path! 'func-objs
		pos: tail objects
		
		foreach [name spec body symbols locals-nb stack ssa ctx obj?] bodies [
			locals-stack: stack
			ssa-names: ssa
			ctx-stack: ctx
			container-obj?: obj?
			func-objs: tail objects
			depth: max-depth
			nested: tail bodies
			preprocess-types name spec

			comp-func-body name spec body copy symbols locals-nb ;-- copy avoids symbols corruption by decoration
			
			entry: func-objs
			if tail? nested [forskip entry 6 [if find symbols entry/1 [entry/1: none]]] ;-- no nested function: hide the local words' objects from next bodies
		]
		clear pos
		clear locals-stack
		clear ssa-names
		func-objs: none
	]
	
	comp-init: does [
		redbin/init
		add-symbol 'datatype!
		add-global 'datatype!
		foreach [name specs] functions [
			add-symbol name
			add-global name
		]

		;-- Create datatype! datatype and word
		emit compose [
			stack/mark-native ~set
			word/push (decorate-symbol 'datatype!)
			datatype/push TYPE_DATATYPE
			word/set
			stack/unwind
			stack/reset
		]
	]
	
	comp-finish: does [
		redbin/finish pick [[compress] []] to logic! all [redc/load-lib? job/redbin-compress?]
	]
	
	comp-source: func [code [block!] /local user main saved mods][
		output: make block! 10000
		comp-init
		
		pc: next preprocessor/expand/clean load-source/hidden %encapper/boot.red job ;-- compile Red's boot script
		unless job/red-help? [clear-docstrings pc]
		booting?: yes
		comp-block
		append output boot-extras
		booting?: no
		
		mods: tail output
		append output [#user-code]
		foreach module needed [
			saved: if script-path [copy script-path]
			saved-main: if main-path [copy main-path]
			saved-include-stk: copy include-stk
			saved-script-stk: copy script-stk
			script-path: first split-path module
			pc: next preprocessor/expand load-source/hidden module job
			unless job/red-help? [clear-docstrings pc]
			comp-block
			script-path: saved
			main-path: saved-main
			include-stk: saved-include-stk
			script-stk: saved-script-stk
		]

		store-header code/1
		pc: code										;-- compile user code
		user: tail output
		comp-block
		append output [#user-code]
		
		main: output
		output: make block! 1000
		
		comp-bodies										;-- compile deferred functions
		comp-finish
		libRedRT/save-extras
		
		reduce [user mods main]
	]
	
	comp-as-lib: func [code [block!] /local user main mark defs pos ext-ctx slots syms][
		out: copy/deep [
			Red/System [
				type:   'dll
				origin: 'Red
			]
			
			***-root-size: <root-size>
			with red [
				<symbols>
				exec: context [
					<declarations>
					<script>
				]
			]
		]
		
		set [user mark main] comp-source code
		syms: split-symbols

		defs: make block! 10'000
		foreach [type cast][
			block	red-block!
			string	red-string!
			context node!
			typeset	red-typeset!
		][
			foreach name lit-vars/:type [
				repend defs [to set-word! name 'as cast 0]
				new-line skip tail defs -4 on
			]
		]
		foreach [name spec] symbols [
			if find exec-symbols spec/1 [				;-- root level symbols are declared before exec
				repend defs [to set-word! spec/1 'as 'red-word! 0]
				new-line skip tail defs -4 on
			]
		]
		
		append defs [
			obj: as red-object! 0
			------------| "Declarations"
		]
		append defs declarations
		pos: tail defs
		append defs [
			------------| "Functions"
		]
		append defs output
;		if verbose = 2 [probe pos]
		
		script: make block! 10'000
		append script [
			------------| "Symbols"
		]
		append script sym-table
		append script [
			------------| "Literals"
		]
		append script literals
		append script [
			red/boot?: no
			red/collector/active?: yes
			------------| "Main program"
		]
		append script main
;		if find [1 2] verbose [probe user]
		
		unless empty? sys-global [
			process-calls/global sys-global				;-- lazy #call processing
		]
		slots: redbin/index + 3000 + root-slots
		if job/dev-mode? [slots: slots + 100'000]		;-- Cannot know how many slots will be needed by the app
		change/only find out <root-size> slots
		
		pos: select last out 'context
		change find pos <script> script
		remove pos: find pos <declarations>
		insert pos defs
		change/part find last out <symbols> syms 1
		
		output: out	
		if verbose > 2 [?? output]
	]
	
	comp-as-exe: func [code [block!] /local out user mods main defs header syms][
		out: copy/deep either job/dev-mode? [[
			Red/System [origin: 'Red]

			<imports>
			***-root-size: <root-size>

			with red [
				stk-bottom: system/stack/top			;-- reset stk-bottom set by libRedRT to allow GC to mark all pointers on stack
				root-base: redbin/boot-load system/boot-data yes
				red/boot?: yes							;-- boot mode was reset by libRedRT
				<symbols>
				exec: context <script>
			]
		]][[
			Red/System [origin: 'Red]

			***-root-size: <root-size>
			red/init
			
			with red [
				<symbols>
				exec: context <script>
			]
		]]
		
		if all [job/dev-mode? not job/libRedRT?][
			replace out <imports> libRedRT/get-include-file job
		]
		if job/encap? [
			header: reduce [code/1]
			code: encap-preprocess code
			code: compose/deep [
				(header)
				(code/1)
				do [(next code/2)]
			]
		]
		
		set [user mods main] comp-source code
		syms: split-symbols
		
		;-- assemble all parts together in right order
		script: make block! 100'000
		
		append script [
			------------| "Symbols"
		]
		append script sym-table
		append script [
			------------| "Literals"
		]
		append script literals
		append script [
			------------| "Declarations"
		]
		append script declarations
		pos: tail script
		
		unless job/dev-mode? [append script [red/collector/active?: yes]]
		append script [
			red/boot?: no
			------------| "Functions"
		]
		append script output
		if verbose = 2 [probe pos]
		
		append script [
			------------| "Main program"
		]
		append script main
		if find [1 2] verbose [probe user]
		
		unless empty? sys-global [
			process-calls/global sys-global				;-- lazy #call processing
		]

		change/only find out <root-size> redbin/index + 3000 + root-slots
		change/part find last out <symbols> syms 1		;-- symbols declared at root level (outside exec)
		change/only find last out <script> script		;-- inject compilation result in template
		output: out
		if verbose > 2 [?? output]
	]
	
	clear-docstrings: func [script [block!] /local clean rule pos][
		clean: [any [pos: string! (remove pos) | skip]]
		
		parse script rule: [
			some [
				['action! | 'native!] into [into clean]
				| ['func | 'function | 'routine] into clean
				| into rule
				| skip
			]
		]
	]
	
	load-source: func [file [file! block!] /hidden /header /local src][
		if all [encap? header slash = first file not exists? file][
			file: head remove/part copy file length? system/script/path
		]
		either file? file [
			unless hidden [script-name: file]
			src: lexer/process read-cache file
		][
			unless hidden [script-name: 'in-memory]
			src: file
		]
		src
	]
	
	process-currencies: func [header [block!] /local spec c][
		if block? spec: select header quote Currencies: [
			foreach c spec [
				if any [not word? c 3 <> length? form c][
					throw-error ["invalid header currencies field:" spec]
				]
				append boot-extras compose [
					block/rs-append 
						as red-block! #get system/locale/currencies/list
						as red-value! word/load (uppercase mold c)
				]
			]
			currencies: copy spec
		]
	]
	
	process-config: func [header [block!] /local spec][
		if spec: select header quote config: [
			do bind spec job
			if job/command-line [do bind job/command-line job]		;-- ensures cmd-line options have priority
		]
		if all [job/type = 'dll job/OS <> 'Windows][job/PIC?: yes]	;-- ensure PIC mode is enabled
	]
	
	process-needs: func [header [block!] src [block!] /local list file mods][
		either all [
			list: select header first [Needs:]
			find [word! lit-word! block!] type?/word list	;-- do not process other types
		][
			unless block? list [list: reduce [list]]
			forall list [if error? try [list/1: to-word list/1][throw-error ["invalid module name:" list/1]]]
			
			job/modules: list
			mods: make block! 2
			
			foreach mod list [
				unless file: find standard-modules mod [
					throw-error ["module not found:" mod]
				]
				all [
					any [file/3 = 'all find file/3 job/OS]
					not find needed file/2
					append needed file/2
				]
			]
		][
			job/modules: make block! 0
		]
		if all [
			job/OS = 'Windows
			job/sub-system = 'GUI
			not find job/modules 'View
		][
			throw-error "Windows target requires View module (`Needs: View` in the header)"
		]
	]
	
	process-fields: func [header [block!] src [block!]][
		process-needs header src
		process-currencies header
	]
	
	clean-up: does [
		clear include-stk
		clear included-list
		clear script-stk
		clear needed
		clear symbols
		clear aliases
		clear exec-symbols
		clear frame-names
		clear globals
		clear sys-global
		clear contexts
		clear ctx-stack
		clear objects
		obj-stack: to path! 'objects					;-- reset it to original value
		clear paths-stack
		clear locals-stack
		clear output
		clear sym-table
		clear literals
		clear declarations
		clear boot-extras
		clear bodies
		clear actions
		clear op-actions
		clear frame-kinds
		clear keywords
		clear skip functions 2							;-- keep MAKE definition
		clear lit-vars/block
		clear lit-vars/string
		clear lit-vars/context
		clear lit-vars/typeset
		clear types-cache
		clear shadow-funcs
		clear native-ts
		s-counter: 0
		depth:	   0
		max-depth: 0
		root-slots:	  0
		redbin/index: 0									;-- required here by libRedRT
		container-obj?:
		script-path:
		script-file:
		main-path: 
		currencies: none
	]

	compile: func [
		file [file! block!]								;-- source file or block of code
		opts [object!]
		/local time src resources defs
	][
		verbose: opts/verbosity
		job: opts
		clean-up
		main-path: first split-path any [all [block? file system/options/path] file]
		resources: make block! 8

		time: dt [
			src: load-source file
			job/red-pass?: yes
			process-config src/1
			preprocessor/expand/clean src job
			if job/show = 'expanded [probe next src]	;-- show postprocessed source file
			process-fields src/1 next src
			extracts/init job
			if job/libRedRT? [libRedRT/init]
			if file? file [system-dialect/collect-resources src/1 resources file]
			
			if all [job/dev-mode? not job/libRedRT?][
				defs: libRedRT/get-definitions
				append clear functions defs/1
				;redbin/index:	defs/2
				globals:		defs/3
				objects:		compose/deep bind objects: defs/4 red
				contexts:		defs/5
				actions:		defs/6
				op-actions:		defs/7
				foreach w defs/8 [add-symbol w]
				append literals defs/9
				s-counter:		defs/10
				needed: 		exclude needed defs/11	;-- exclude already compiled modules
				shadow-funcs:	defs/12
				make-keywords
			]
			print [
				"...GUI backend      :" either find job/modules 'View [job/GUI-engine][#"-"] nl
				"...Modules          :" either empty? job/modules [#"-"][mold/only job/modules]
			]
			either job/type = 'dll [comp-as-lib src][comp-as-exe src]
		]
		reduce [output time redbin/buffer resources]
	]
]
