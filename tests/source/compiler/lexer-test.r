Rebol [
	Title:   "Red lexer test script"
	Author:  "Peter W A Wood"
	File: 	 %byte-test.reds
	Tabs:	 4
	Rights:  "Copyright (C) 2011-2015 Peter W A Wood. All rights reserved."
	License: "BSD-3 - https://github.com/red/red/blob/origin/BSD-3-License.txt"
]

;; setup
store-halt: :halt
halt: func [][]

store-quiet-mode: system/options/quiet
system/options/quiet: true

do %../../../utils/encap-fs.r
do %../../../quick-test/quick-unit-test.r
do %../../../encapper/lexer.r


~~~start-file~~~ "lexer"

===start-group=== "process"

	--test-- "lexer-1"
	src: {Red [] 123}
	--assert [[] 123] = lexer/process src
	
	--test-- "lexer-2"
	src: {Red [] aa}
	--assert [[] aa] = lexer/process src
	
	--test-- "lexer-3"
	src: {Red [] 'a}
	--assert [[] 'a] = lexer/process src
	
	--test-- "lexer-4"
	src: {Red [] a:}
	--assert [[] a:] = lexer/process src

	--test-- "lexer-5"
	src: {Red [] :a}
	--assert [[] :a] = lexer/process src

	--test-- "lexer-6"
	src: {Red [] /}
	--assert [[] /] = lexer/process src

	--test-- "lexer-7"
	src: {Red [] /test}
	--assert [[] /test] = lexer/process src

	--test-- "lexer-8"
	src: {Red [] (a)}
	--assert [[] (a)] = lexer/process src

	--test-- "lexer-9"
	src: {Red [] []}
	--assert [[] []] = lexer/process src

	--test-- "lexer-10"
	src: {Red [] "t"}
	--assert [[] "t"] = lexer/process src

	--test-- "lexer-11"
	src: {Red [] #"a"}
	--assert [[] #\00000061] = lexer/process src

	--test-- "lexer-12"
	src: {Red [] #a}
	--assert [[] #a] = lexer/process src

	--test-- "lexer-13"
	src: {Red [] #"^^(00)"}
	--assert [[] #\00000000] = lexer/process src

	--test-- "lexer-14"
	src: {Red [] foo/bar}
	--assert [[] foo/bar] = lexer/process src

	--test-- "lexer-15"
	src: {Red [] 'foo/bar}
	--assert [[] 'foo/bar] = lexer/process src

	--test-- "lexer-16"
	src: {Red [] foo/bar:}
	--assert [[] foo/bar:] = lexer/process src
	
	--test-- "lexer-17"
	src: {
		Red [title: "test"]

		+ - 
		test123
		4 ttt 5655 /4545
		/ // -123 +5
		print /a 'lit-word
		b: (r + 4) test /refinement
		4545 "foo bar" ;-- comment

		#issue
		#{1234}

		#{
		45788956 ;-- test binary comment
		AAFFEEFF
		}

		comment {test

		}
		%foo/bar.red "foo^@^^/bar"

		{
	
	test
	^^(45)
	^^(A2)
	^^(00A2)
	^^(20AC)
	^^(024B62)
	}

		either a = b [
			print [ok]
		][
			print [now]
		]

		foo/bar 'foo/bar foo/bar:
		#(none) #(true ) #(false ) 
	}
	
	result: [
		[title: "test"]
		+ -
		test123
		4 ttt 5655 /4545
		/ // -123 5
		print /a 'lit-word
		b: (r + 4) test /refinement
		4545 "foo bar"
		#issue
		#{1234}
		#{45788956AAFFEEFF}
		comment "test^/^/^-^-"
		%foo/bar.red "foo^@^/bar"
		{
^-
^-test
^-E
^-¢
^-¢
^-€
^-𤭢
^-}
		either a = b [
			print [ok]
		] [
			print [now]
		]
		foo/bar 'foo/bar foo/bar:
		#[none] #[true] #[false]
	]
	--assert result = lexer/process src


	--test-- "lexer-20"
	  src: {
	    Red[]
	    a: 1
	  }
	--assert [[] a: 1] = lexer/process src

	--test-- "lexer-21"
	  src: {
	    Red[]
	    1: 1
	  }
	  lexer/process src
	--assert-printed? "*** Syntax Error: Invalid integer! value"
	--assert-printed? "*** line: 2"
	--assert-printed? {*** at: "1: 1}
	  
	;--test-- "lexer-22"
	;  src: {
	;    Red/System[]
	;    a: 1
	;  }
	;  lexer/process src
	;--assert-printed? "*** Syntax Error: Invalid Red program"
	;--assert-printed? "*** line: 1"
	;--assert-printed?  "*** at: {/System[]"
	
	--test-- "lexer-23"
	  src: {Red [] #"^^/"}
	--assert "[[] #\0000000A]" = mold lexer/process src

	--test-- "lexer-30"
	src: {Red [] 123.0}
	--assert "123.0" = mold second lexer/process src

	--test-- "lexer-31"
	src: {Red [] 1.123}
	--assert "1.123" = mold second lexer/process src

	--test-- "lexer-32"
	src: {Red [] .123}
	--assert "0.123" = mold second lexer/process src

	--test-- "lexer-33"
	src: {Red [] 1E2}
	--assert "100.0" = mold second lexer/process src

	--test-- "lexer-34"
	src: {Red [] 1.2E3}
	--assert "1200.0" = mold second lexer/process src

	--test-- "lexer-35"
	src: {Red [] .1E2}
	--assert "10.0" = mold second lexer/process src

	--test-- "lexer-36"
	src: {Red [] .123E2}
	--assert "12.3" = mold second lexer/process src

	--test-- "lexer-37"
		src: {Red [] "blah^2"}
		--assert [[] "blah2"] = lexer/process src

	--test-- "lexer-38"
		src: "Red [] 2#{00001111}"
		--assert "#{0F}" = mold second lexer/process src

	--test-- "lexer-39"
		src: "Red [] 2#{0000 11 11}"
		--assert "#{0F}" = mold second lexer/process src

	--test-- "lexer-40"
		src: {Red []
		2#{
		00 1 1
		11
		01

		}}
		--assert "#{3D}" = mold second lexer/process src

	--test-- "lexer-41"
		src: {Red []
			%{abc}%
			%{}%
			%%{}%%
			%{a^^b}%
			%{^}}%
			%%{Nice^^World^}% rawstring! }%%
		}
		--assert [
			"abc"
			""
			""
			"a^^b"
			"}"
			"Nice^^World}% rawstring! "
		] = next lexer/process src

	--test-- "lexer-42"								;-- refinements and issues holding a tag-like part used to hang
		src: {Red [] /<> /</ /<a> /a<b> /a</b> #a<b>}
		--assert "[/<> /< / /<a> /a<b> /a< /b> #a<b>]" = mold next lexer/process src
		--assert block? lexer/process {Red [] #<> #</}

	--test-- "lexer-43"								;-- ISO week and year day dates
		src: {Red [] 2004-W53-1 2020-W53 2016-366 19991005T1020}
		--assert [27-Dec-2004 28-Dec-2020 31-Dec-2016 5-Oct-1999/10:20] = next lexer/process src
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][make error! "syntax error"]
		--assert error? try [lexer/process {Red [] 2004-W00}]
		--assert error? try [lexer/process {Red [] 2004-W99}]
		--assert error? try [lexer/process {Red [] 2005-W53}]
		--assert error? try [lexer/process {Red [] 2004-W01-8}]
		--assert error? try [lexer/process {Red [] 2017-000}]
		--assert error? try [lexer/process {Red [] 2017-366}]
		--assert error? try [lexer/process {Red [] 2017-999}]
		lexer/throw-error: :lexer-err

	--test-- "lexer-44"								;-- time and zone ranges in dates
		src: {Red [] 1999-10-05/23:59:59 19991005T2359 1999-10-05/10:00-15}
		--assert [5-Oct-1999/23:59:59 5-Oct-1999/23:59 5-Oct-1999/10:00-15:00] = next lexer/process src
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][make error! "syntax error"]
		--assert error? try [lexer/process {Red [] 1999-10-05/24:00}]
		--assert error? try [lexer/process {Red [] 1999-10-05/10:60}]
		--assert error? try [lexer/process {Red [] 1999-10-05/10:20:60}]
		--assert error? try [lexer/process {Red [] 19991005T2400}]
		--assert error? try [lexer/process {Red [] 19991005T235960}]
		--assert error? try [lexer/process {Red [] 2004-W01-1T25:00}]
		--assert error? try [lexer/process {Red [] 1999-10-05T10:00+16}]
		--assert error? try [lexer/process {Red [] 19991005T1020+1600}]
		lexer/throw-error: :lexer-err

	--test-- "lexer-45"								;-- fractional seconds in ISO basic dates
		src: {Red [] 19991005T102030.5 19991005T102059.25+0530}
		--assert [5-Oct-1999/10:20:30.5 5-Oct-1999/10:20:59.25+5:30] = next lexer/process src

	--test-- "lexer-46"								;-- zone minutes
		--assert [5-Oct-1999/10:20+5:00] = next lexer/process {Red [] 5-Oct-1999/10:20+5:3}
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][make error! "syntax error"]
		--assert error? try [lexer/process {Red [] 5-Oct-1999/10:20+5:60}]
		--assert error? try [lexer/process {Red [] 19991005T1020+0599}]
		lexer/throw-error: :lexer-err

	--test-- "lexer-47"								;-- seconds ending with a dot
		--assert [10:20:30.5] = next lexer/process {Red [] 10:20:30.5}
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][make error! "syntax error"]
		--assert error? try [lexer/process {Red [] 10:20:30.}]
		--assert error? try [lexer/process {Red [] 10:20.}]
		lexer/throw-error: :lexer-err

	--test-- "lexer-48"								;-- a point can't be a path element
		--assert block? lexer/process {Red [] a/((1, 2)) a/(1)}
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][
			lex-msg: either with [reform msg][reform ["Invalid" mold lexer/type "value"]]
			make error! lex-msg
		]
		--assert "Invalid path! value" = all [error? try [lex-msg: none lexer/process {Red [] a/(1, 2)}] lex-msg]
		--assert "Invalid path! value" = all [error? try [lex-msg: none lexer/process {Red [] a/(1, 2, 3)/c}] lex-msg]
		--assert "Invalid path! value" = all [error? try [lex-msg: none lexer/process {Red [] 'a/(1, 2)}] lex-msg]
		--assert "Invalid path! value" = all [error? try [lex-msg: none lexer/process {Red [] :a/b/(1 , 2)}] lex-msg]
		lexer/throw-error: :lexer-err

	--test-- "lexer-49"								;-- a paren not closed inside a path
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][
			lex-msg: either with [reform msg][reform ["Invalid" mold lexer/type "value"]]
			make error! lex-msg
		]
		--assert {missing #")" character} = all [error? try [lex-msg: none lexer/process {Red [] a/(1 ]}] lex-msg]
		--assert {missing #")" character} = all [error? try [lex-msg: none lexer/process {Red [] a/((a)/c}] lex-msg]
		--assert {missing #")" character} = all [error? try [lex-msg: none lexer/process {Red [] 'a/b/(1}] lex-msg]
		--assert {missing #")" character} = all [error? try [lex-msg: none lexer/process {Red [] [a/(b, c)]}] lex-msg]
		lexer/throw-error: :lexer-err

	--test-- "lexer-50"								;-- numbers with no digit before the dot
		--assert [-0.5 0.5 -500.0 0.5] = next lexer/process {Red [] -.5 +.5 -.5e3 .5}
		--assert (reduce [to issue! ".5%" to issue! "-.5%"]) = next lexer/process {Red [] .5% -.5%}
		--assert [0.5 -0.5 2] = next first next lexer/process {Red [] (.5, -.5, 2)}
		--assert word? second first next lexer/process {Red [] a/.5}
		--assert word? second first next lexer/process {Red [] a/-.5}
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][
			lex-msg: either with [reform msg][reform ["Invalid" mold lexer/type "value"]]
			make error! lex-msg
		]
		--assert "Invalid pair! value" = all [error? try [lex-msg: none lexer/process {Red [] .5x3}] lex-msg]
		--assert "Invalid pair! value" = all [error? try [lex-msg: none lexer/process {Red [] -.5x3}] lex-msg]
		lexer/throw-error: :lexer-err

	--test-- "lexer-51"								;-- only integers make a time or a pair
		--assert [1:03 1x3] = next lexer/process {Red [] 1:3 1x3}
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][
			lex-msg: either with [reform msg][reform ["Invalid" mold lexer/type "value"]]
			make error! lex-msg
		]
		--assert "Invalid time! value" = all [error? try [lex-msg: none lexer/process {Red [] 1.5:3}] lex-msg]
		--assert "Invalid time! value" = all [error? try [lex-msg: none lexer/process {Red [] 1.5:3.2}] lex-msg]
		--assert "Invalid time! value" = all [error? try [lex-msg: none lexer/process {Red [] 1e1:3}] lex-msg]
		--assert "Invalid time! value" = all [error? try [lex-msg: none lexer/process {Red [] 5%:3}] lex-msg]
		--assert "Invalid time! value" = all [error? try [lex-msg: none lexer/process {Red [] 1x2:3}] lex-msg]
		--assert "Invalid pair! value" = all [error? try [lex-msg: none lexer/process {Red [] 5%x3}] lex-msg]
		lexer/throw-error: :lexer-err

	--test-- "lexer-52"								;-- no time in a path
		--assert "[a/1: 3 a/1.5: a/(1:03) a/(b/1 2:03)]" = mold next lexer/process {Red [] a/1: 3 a/1.5: a/(1:3) a/(b/1 2:3)}
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][
			lex-msg: either with [reform msg][reform ["Invalid" mold lexer/type "value"]]
			make error! lex-msg
		]
		--assert "Invalid set-path! value" = all [error? try [lex-msg: none lexer/process {Red [] a/1:3}] lex-msg]
		--assert "Invalid set-path! value" = all [error? try [lex-msg: none lexer/process {Red [] a/1:3/b}] lex-msg]
		--assert "Invalid set-path! value" = all [error? try [lex-msg: none lexer/process {Red [] a/1.5:3}] lex-msg]
		--assert "Invalid integer! value" = all [error? try [lex-msg: none lexer/process {Red [] a/(1:)}] lex-msg]
		lexer/throw-error: :lexer-err

	--test-- "lexer-53"								;-- integers too big for a pair
		--assert [2147483647x-2147483648] = next lexer/process {Red [] 2147483647x-2147483648}
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][
			lex-msg: either with [reform msg][reform ["Invalid" mold lexer/type "value"]]
			make error! lex-msg
		]
		--assert "Invalid pair! value" = all [error? try [lex-msg: none lexer/process {Red [] 1x2147483648}] lex-msg]
		--assert "Invalid pair! value" = all [error? try [lex-msg: none lexer/process {Red [] 1x-2147483649}] lex-msg]
		--assert "Invalid pair! value" = all [error? try [lex-msg: none lexer/process {Red [] a/1x99999999999}] lex-msg]
		lexer/throw-error: :lexer-err

	--test-- "lexer-54"								;-- numbers ending with a dot
		--assert [1.0 -30.0 [1.0] 1.0 2.0] = next lexer/process {Red [] 1. -30. [1.] 1. 2.}
		--assert (reduce [to issue! "1.%"]) = next lexer/process {Red [] 1.%}
		--assert [1.0 2.0] = next first next lexer/process {Red [] (1., 2.)}
		--assert 1.0 = second first next lexer/process {Red [] a/1.}
		--assert ["#,INF" "."] = reduce [mold second lexer/process {Red [] 1.#INF} mold second lexer/process {Red [] .}]
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][make error! "syntax error"]
		--assert error? try [lexer/process {Red [] 1..}]
		--assert error? try [lexer/process {Red [] 1.a}]
		--assert error? try [lexer/process {Red [] 1.e5}]
		--assert error? try [lexer/process {Red [] 10:20:30.}]
		lexer/throw-error: :lexer-err

	--test-- "lexer-55"								;-- times too big for Rebol's time!
		foreach [src value] [
			"596523:14:07"		 "596523:14:07"
			"596523:14:08"		 "#!%2147483648.0:0.0"
			"-596524:00"		 "#!%-2147486400.0:0.0"
			"2147483647:59:59.5" "#!%7730941132799.5:0.0"
			"99999999:30.5"		 "#!%5999999970.5:0.0"
			"0:0:3000000000"	 "#!%3000000000.0:0.0"
		][
			--assert value = mold second lexer/process append copy "Red [] " src
		]
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][make error! reform ["Invalid" mold lexer/type "value"]]
		--assert error? try [lexer/process {Red [] 2147483648:00}]
		--assert error? try [lexer/process {Red [] 1-1-2020/596524:00}]
		--assert error? try [lexer/process {Red [] 1-1-2020/10:99999999}]
		lexer/throw-error: :lexer-err

	--test-- "lexer-56"								;-- negative zeros
		foreach src ["-0.0" "-.0" "-.00" "-0.00" "-0." "-00.0" "-0'0.0" "-0e0" "-.0E3"][
			--assert "#,0-" = mold second lexer/process append copy "Red [] " src
		]
		--assert "[[#!\point! -1 #,0- #,0-]]" = mold next lexer/process {Red [] (-1, -0.0, -.0)}
		--assert [0.0 0.0 0 -0.5 -0.05] = next lexer/process {Red [] 0.0 +.0 -0 -.5 -0.05}
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][make error! reform ["Invalid" mold lexer/type "value"]]
		--assert error? try [lexer/process {Red [] -0.0x3}]
		--assert error? try [lexer/process {Red [] -0.0:3}]
		lexer/throw-error: :lexer-err

	--test-- "lexer-57"								;-- seconds starting with a dot
		src: {Red [] 10:20:.5 -10:20:.5 5-Oct-1999/10:20:.5 5-Oct-1999/10:20:.5+2 19991005T10:20:.25Z}
		--assert [10:20:00.5 -10:20:00.5 5-Oct-1999/10:20:00.5 5-Oct-1999/10:20:00.5+2:00 5-Oct-1999/10:20:00.25] = next lexer/process src

	--test-- "lexer-58"								;-- long fraction of seconds in ISO basic dates
		src: {Red [] 19991005T102030.1250000000 19991005T102030.50000000000000000000+0530}
		--assert [5-Oct-1999/10:20:30.125 5-Oct-1999/10:20:30.5+5:30] = next lexer/process src

	--test-- "lexer-59"								;-- dates followed by an invalid time
		--assert [5-Oct-1999 [1] 5-Oct-1999/10:20 <a>] = next lexer/process {Red [] 5-Oct-1999[1] 5-Oct-1999/10:20<a>}
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][make error! lex-msg: reform ["Invalid" mold lexer/type "value"]]
		foreach src [
			"5-Oct-1999/" "5-Oct-1999/10" "5-Oct-1999/10Z" "5-Oct-1999/x" "5-Oct-1999x" "5/10/1999/10" "1999-10-05T10"
			"5-Oct-1999/10:20:." "5-Oct-1999/10:20/5" "5-Oct-1999/10:20x" "5-Oct-1999/10:20Z/1" "5-Oct-1999/10:20+5/1"
		][
			lex-msg: none
			--assert error? try [lexer/process join "Red [] " src]
			--assert lex-msg = "Invalid date! value"
		]
		lexer/throw-error: :lexer-err

	--test-- "lexer-60"								;-- times followed by invalid characters
		--assert [10:20 /a 10:20:30.5 <a> 10:20 [1]] = next lexer/process {Red [] 10:20/a 10:20:30.5<a> 10:20[1]}
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][make error! lex-msg: reform ["Invalid" mold lexer/type "value"]]
		foreach src [
			"10:20a" "10:20:30a" "10:20:30.5a" "10:20.5a" "10:20x5" "10:20#a" "10:20+2" "10:20-5:15" "10:20:30:.5"
			"10:20:30.5e1" "10:20:30.5'5" "10:20.5e1" "10:20:.5e1" "10:20:." "10:20:30." "10:20."
		][
			lex-msg: none
			--assert error? try [lexer/process join "Red [] " src]
			--assert lex-msg = "Invalid time! value"
		]
		lexer/throw-error: :lexer-err

	--test-- "lexer-61"								;-- percents with an exponent
		--assert [#1e22% #0.5e5% #.5e5% #-1.5E+3% [#1e-8%]] = next lexer/process {Red [] 1e22% 0.5e5% .5e5% -1.5E+3% [1e-8%]}
		--assert 1e20  = lexer/decode-percent #1e22%
		--assert 1e-10 = lexer/decode-percent #1e-8%
		--assert -15.0 = lexer/decode-percent #-1.5E+3%
		--assert 0.5   = lexer/decode-percent #50%
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][make error! lex-msg: reform ["Invalid" mold lexer/type "value"]]
		foreach src ["1e311%" "-1e400%" "5E999%"][		;-- too big for a float
			lex-msg: none
			--assert error? try [lexer/process join "Red [] " src]
			--assert lex-msg = "Invalid issue! value"
		]
		lexer/throw-error: :lexer-err

	--test-- "lexer-62"								;-- refs, emails, issues, tuples, money and tags in paths
		list: next lexer/process {Red [] a/@b/c 'a/b/@c :a/#b a/## a/b@c/d a/5@b/6: a/(b)/@c b@c/d}
		--assert (reduce ['a to issue! "@b/c"]) = to block! list/1
		--assert (reduce ['a 'b to issue! "@c"]) = to block! list/2
		--assert lit-path? list/2
		--assert ":a/#b" = mold list/3
		--assert [word! issue!] = reduce [type?/word first list/4 type?/word second list/4]
		--assert (reduce ['a to email! "b@c" 'd]) = to block! list/5
		--assert set-path? list/6
		--assert (reduce ['a to email! "5@b" 6]) = to block! list/6
		--assert (to issue! "@c") = third list/7
		--assert (reduce [to email! "b@c" /d]) = skip list 7
		--assert 4 = length? next lexer/process {Red [] b@c^/d a/b@c^/d}
		list: next lexer/process {Red [] a/<t>/b a/<b c="d>">: a/1.2.3/b a/-usd$5.25: a/$5/<t> a/< a/<=/b}
		--assert (reduce ['a <t> 'b]) = to block! list/1
		--assert set-path? list/2
		--assert (reduce ['a <b c="d>">]) = to block! list/2
		--assert (reduce ['a to issue! "%010203" 'b]) = to block! list/3
		--assert set-path? list/4
		--assert (to issue! "$USD-0000000000000000525000") = second list/4
		--assert <t> = third list/5
		--assert "<" = form second list/6
		--assert "[a/<= a/-b a/- a/<<]" = mold next lexer/process {Red [] a/<= a/-b a/- a/<<}
		--assert [word! word! word!] = reduce [type?/word first list/7 type?/word second list/7 type?/word third list/7]
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][make error! ""]
		foreach src ["a/#b/c" "a/#b: 1" "a/b@c: 1" "a/@b@c" "a/#b@c" "a/@b<c" "a/1.2.3x" "a/1.2.3.4.5.6.7.8.9.10.11.12.13" "a/$5a" "a/<t>b"
			"a/#" "a/$" "a/ b" "'a/%f" ":a//b"
		][
			--assert error? try [lexer/process rejoin ["Red [] [" src "]"]]
		]
		lexer/throw-error: :lexer-err

	--test-- "lexer-63"								;-- money: at most 5 decimals, no sticky characters
		--assert (to issue! "$...+0000000000000000512345") = second lexer/process {Red [] $5.12345}
		--assert (to issue! "$USD-0000000000000000000001") = second lexer/process {Red [] -USD$0.00001}
		list: next lexer/process {Red [] $5"s" $5#a $5[1] $5(1) $5/b $5<t> [$5] ($5) $5;c}
		types: copy []
		foreach value list [append types type?/word :value]
		--assert [issue! string! issue! issue! issue! block! issue! paren! issue! refinement! issue! tag! block! paren! issue!] = types
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][make error! ""]
		foreach src ["$5.123456" "$0.000001" "$5.000000" "-USD$1.123456" "a/$5.123456"
			"$5abc" "$5.12.3" "$5.1$6" "$5x2" "$5." "$5%" "-$5+1" "USD$5a"
		][
			--assert error? try [lexer/process rejoin ["Red [] [" src "]"]]
		]
		lexer/throw-error: :lexer-err

	--test-- "lexer-64"								;-- words starting like a hexadecimal number, x after a tuple
		list: next lexer/process {Red [] FFhx2 FFhx: FFhx/2 FFhxFFh FFhx2@b 0Fh [FFh] FFh"s" FFh;x}
		types: copy []
		foreach value list [append types type?/word :value]
		--assert [word! set-word! path! word! email! integer! block! integer! string! integer!] = types
		--assert "FFhx2" = mold first list
		--assert "FFhx/2" = mold third list
		--assert [255] = list/7
		list: next lexer/process {Red [] FFh/b FFh/2: FFh/(1) FFh: FFh:(2) FFh:b FFh<t> 10h<t>}
		types: copy []
		foreach value list [append types type?/word :value]
		--assert [path! set-path! path! set-word! set-word! paren! url! integer! tag! integer! tag!] = types
		--assert "FFh/b" = mold first list
		--assert "FFh:" = mold fourth list
		--assert 255 = list/8
		--assert [5x2 -5x2 5X-2] = next lexer/process {Red [] 5x2 -5x2 5X-2}
		lexer-err: get in lexer 'throw-error
		lexer/throw-error: func [/with msg][make error! ""]
		foreach src ["1.2.3x2" "1.2.3X" "1.2.3.4x: 1" "1.2.3x[1]" "a/1.2.3x2" "10hx2" "10hX" "10h:b" "10h/b" "FFh/" "5x" "5.5x2" ".5x2" "5x2x3" "5%x2"][
			--assert error? try [lexer/process rejoin ["Red [] [" src "]"]]
		]
		lexer/throw-error: :lexer-err

	--test-- "lexer-65"								;-- < ends a word, except in words like << -<- =<= .<.
		src: {Red [] a<= 5 b< 1 c<- 2 *< 'd<< :e<> f<: 1 FF< 3}
		--assert "[a <= 5 b < 1 c <- 2 * < 'd << :e <> f <: 1 FF < 3]" = mold next lexer/process src
		--assert "[a <t> 'b </t> :c <u v> FF <w>]" = mold next lexer/process {Red [] a<t> 'b</t> :c<u v> FF<w>}
		src: {[-<- =<= .<. +<+ '=<= :-<- -<-: << '<< <<: <= a/<= a/b< /c< #d<]}
		--assert src = mold first next lexer/process join "Red [] " src
		--assert "[- <t> = <t> . </t>]" = mold next lexer/process {Red [] -<t> =<t> .</t>}
		src: "[cmp<: func [a b] [cmp<= a b] cmp<=: :cmp<]"	;-- Red/System names can contain <
		--assert src = mold/flat third lexer/process join "Red/System [] " src

===end-group===
	
~~~end-file~~~

;; tidy up
halt: :store-halt
system/options/quiet: :store-quiet-mode
prin ""

;;; #"a" #"^^/"

