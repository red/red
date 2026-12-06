Red [
	Title:   "GIF codec"
	Author:  "Qingtian Xie"
	File:	 %GIF.red
	Tabs:	 4
	Rights:  "Copyright (C) 2015-2018 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

put system/codecs 'gif context [
	title: ""
	name: 'GIF
	mime-type: [image/gif]
	suffixes: [%.gif]
	
	encode: routine [img [image!] settings [any-type!]][
		#if not find [Android FreeBSD NetBSD Syllabe] OS [
			stack/set-last as cell! image/encode img none-value IMAGE_GIF
		]
	]

	decode: routine [data [any-type!] settings [any-type!]][
		#if not find [Android FreeBSD NetBSD Syllabe] OS [
			stack/set-last as cell! image/decode data
		]
	]
]