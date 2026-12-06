Red [
	Title:   "Codec API test script"
	Author:  "Nenad Rakocevic"
	File: 	 %codec-test.red
	Tabs:	 4
	Needs:	 [JSON CSV]
	Rights:  "Copyright (C) 2026 Red Foundation. All rights reserved."
	License: "BSD-3 - https://github.com/red/red/blob/origin/BSD-3-License.txt"
]

#include  %../../../quick-test/quick-test.red

~~~start-file~~~ "codec"

===start-group=== "encode and decode"

	codec-img: make image! reduce [2x2 #{FF000000FF000000FFFFFFFF}]

	--test-- "codec-images"
		foreach codec-type [png bmp tiff gif][
			codec-bin: encode codec-type codec-img
			--assert binary? codec-bin
			codec-img2: decode codec-type codec-bin
			--assert codec-img2/rgb = codec-img/rgb
		]
		codec-img2: decode 'jpeg encode 'jpeg codec-img		;-- lossy
		--assert codec-img2/size = 2x2

	--test-- "codec-json"
		--assert {{"a":1,"b":"x"}} = encode 'json #[a: 1 b: "x"]
		--assert #[a: 1] = decode 'json {{"a":1}}
		--assert #[a: 1] = decode 'json to binary! {{"a":1}}

	--test-- "codec-csv"
		--assert "1,2^/3,4^/" = encode 'csv [[1 2] [3 4]]
		--assert [["1" "2"] ["3" "4"]] = decode 'csv "1,2^/3,4^/"

	--test-- "codec-redbin"
		--assert [a 1 "b"] = decode 'redbin encode 'redbin [a 1 "b"]

===end-group===

===start-group=== "options"

	codec-echo: context [
		title: "echo"
		name: 'echo
		mime-type: []
		suffixes: []
		settings: object [a: 1 b: 2]
		encode: func [data [any-type!] settings [object!]][settings]
		decode: function [data [binary! string!] settings [object!]][s: settings s]
	]
	put system/codecs 'codec-echo codec-echo

	--test-- "codec-options-none"
		--assert same? codec-echo/settings encode 'codec-echo 0

	--test-- "codec-options-block"
		codec-s: encode/options 'codec-echo 0 [b: x c: no]
		--assert codec-s/a = 1
		--assert codec-s/b = 'x								;-- not evaluated
		--assert codec-s/c = false							;-- except logic words
		--assert codec-echo/settings/b = 2

	--test-- "codec-options-object"
		codec-s: decode/options 'codec-echo #{} object [b: 3 c: 4]
		--assert codec-s/a = 1
		--assert codec-s/b = 3
		--assert codec-s/c = 4
		--assert codec-echo/settings/b = 2

	--test-- "codec-options-redbin"
		--assert 1 = ((pick encode 'redbin [a] 8) and 1)		;-- compact flag
		--assert 0 = ((pick encode/options 'redbin [a] [compact?: no] 8) and 1)
		--assert 0 = ((pick encode/options 'redbin [a] object [compact?: no] 8) and 1)
		--assert system/codecs/redbin/settings/compact?

	remove/key system/codecs 'codec-echo

===end-group===

===start-group=== "errors"

	--test-- "codec-no-codec"
		codec-e: try [decode 'codec-none #{00}]
		--assert all [error? codec-e codec-e/id = 'no-codec]
		codec-e: try [encode 'codec-none 0]
		--assert all [error? codec-e codec-e/id = 'no-codec]

	--test-- "codec-no-function"
		put system/codecs 'codec-empty context [settings: none]
		codec-e: try [encode 'codec-empty 0]
		--assert all [error? codec-e codec-e/id = 'no-codec]
		remove/key system/codecs 'codec-empty

	--test-- "codec-wrong-type"
		codec-e: try [encode 'png "abc"]
		--assert all [error? codec-e codec-e/id = 'expect-arg codec-e/arg2 = string! codec-e/arg3 = 'img]
		codec-e: try [do-codec system/codecs/json 'decode 12 none]
		--assert all [error? codec-e codec-e/id = 'expect-arg codec-e/arg2 = integer! codec-e/arg3 = 'text]

	--test-- "codec-wrong-type-function"
		put system/codecs 'codec-typed context [encode: func [data [integer!] settings][data]]
		codec-e: try [encode 'codec-typed "abc"]
		--assert all [error? codec-e codec-e/id = 'expect-arg codec-e/arg2 = string! codec-e/arg3 = 'data]
		--assert 1 = encode 'codec-typed 1
		remove/key system/codecs 'codec-typed

===end-group===

===start-group=== "load and save"

	--test-- "codec-file"
		codec-f: qt-tmp-dir/codec-test.json
		save codec-f #[a: 1]
		--assert #[a: 1] = load codec-f
		delete codec-f

	--test-- "codec-as"
		--assert #[a: 1] = load/as save/as #{} #[a: 1] 'json 'json
		--assert error? try [load/as #{00} 'codec-none]

===end-group===

~~~end-file~~~
