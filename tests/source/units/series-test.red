Red [
	Title:   "Red series test script"
	Author:  "Nenad Rakocevic & Peter W A Wood"
	File: 	 %series-test.red
	Tabs:	 4
	Rights:  "Copyright (C) 2011-2015 Red Foundation. All rights reserved."
	License: "BSD-3 - https://github.com/red/red/blob/origin/BSD-3-License.txt"
]

#include  %../../../quick-test/quick-test.red

~~~start-file~~~ "series"

===start-group=== "first, second, third, fourth, fifth"

	--test-- "series-fstff-1"
	  sf1-ser:  [1 2 3 4 5]
		--assert 1 = first sf1-ser
		--assert 2 = second sf1-ser
		--assert 3 = third sf1-ser
		--assert 4 = fourth sf1-ser
		--assert 5 = fifth sf1-ser
		--assert 5 = last sf1-ser

	--test-- "series-fstff-2"
	  sf2-ser:  [1 2 3 4 5]
	  --assert 2 = first next sf2-ser
	
	--test-- "series-fstff-3"
	  sf3-ser:  "12345"
	  --assert 49 = first sf3-ser
	  --assert 53 = last sf3-ser
	
	--test-- "series-fstff-4"
	  sf4-ser:  [1 2 3 4 5]
	  --assert none = fifth next sf4-ser
	
	--test-- "series-fstff-5"
	  sf5-ser:  "12345"
	  --assert 53 = fifth sf5-ser
	
	--test-- "series-fstff-6"
	  stf6-ser: #{000102}
		--assert 0 = first stf6-ser
		--assert 1 = second stf6-ser
		--assert 2 = last stf6-ser
	
	--test-- "series-fstff-7"
		--assert 'a = first [a b c d]
	
	--test-- "series-fstff-8"
		--assert 'a = first first first first first first first first first [[[[[[[[[a]]]]]]]]]
	
	--test-- "series-fstff-9"
		--assert #"^(00)" = first "^(00)"
	
	--test-- "series-fstff-10"
		--assert #"^(00)" = first "^(00)a" 
	  
	--test-- "series-fstff-11"
		--assert #"^(00)" = second "a^(00)"
	
	--test-- "series-fstff-12"
		--assert #"^(00)" = second "a^(00)b"

	--test-- "series-fstff-13"
		sf6-ser: make hash! [a b]
		--assert 'a = first sf6-ser
		--assert 'b = last sf6-ser

	--test-- "series-fstff-14"
		sf7-ser: make hash! [1 2 3]
		--assert 2 = first next sf7-ser
		--assert none = fifth next sf7-ser
	
===end-group===

===start-group=== "next"
  --test-- "series-next-1"
  	--assert 2 = first next [1 2 3 4 5]
  --test-- "series-next-2"
  	--assert 3 = first next next [1 2 3 4 5]
  --test-- "series-next-3"
  	--assert 4 = first next next next [1 2 3 4 5]
  --test-- "series-next-4"
  	--assert 5 = first next next next next [1 2 3 4 5]
  --test-- "series-next-5"
  	--assert none = first next next next next next [1 2 3 4 5]
  --test-- "series-next-6"
 	 --assert 50 = first next "12345"
  --test-- "series-next-7"
 	 --assert 51 = first next next "12345"
  --test-- "series-next-8"
	  --assert 52 = first next next next "12345"
  --test-- "series-next-9"
	  --assert 53 = first next next next next "12345"
  --test-- "series-next-10"
 	 --assert none = first next next next next next "12345"
  --test-- "series-next-11"
  	--assert #"^(00)" = first next "a^(00)"
  --test-- "series-next-12"
 	 --assert #"^(00)" = first next "a^(00)b" 
  --test-- "series-next-13"
 	 --assert 1 = first next #{000102} 
  --test-- "series-next-14"
 	 --assert 1 = first next make hash! [0 1 2 3]
===end-group===

===start-group=== "back"
  --test-- "series-back-1"
  	--assert 1 = first back next [1 2 3 4 5]
  --test-- "series-back-2"
  	--assert 1 = first back back next next [1 2 3 4 5]
  --test-- "series-back-3"
 	 --assert 1 = first back back back next next next [1 2 3 4 5]
  --test-- "series-back-4"
 	 --assert 1 = first back back back back next next next next [1 2 3 4 5]
  --test-- "series-back-5"
 	 --assert 1 = first back back back back back next next next next next [1 2 3 4 5]
  --test-- "series-back-6"
 	 --assert 49 = first back next "12345"
  --test-- "series-back-7"
 	 --assert 50 = first back next next "12345"
  --test-- "series-back-8"
 	 --assert 51 = first back next next next "12345"
  --test-- "series-back-9"
 	 --assert 52 = first back next next next next "12345"
  --test-- "series-back-10"
  	--assert 53 = first back next next next next next "12345"
  --test-- "series-back-11"
  	--assert 49 = first back "12345"
  --test-- "series-back-12"
  	--assert 1 = first back next make hash! [1 2 3 4 5]
  --test-- "series-back-13"
 	 --assert 1 = first back next next #{00010203}
===end-group===

===start-group=== "tail"
  --test-- "series-tail-1"
  	--assert 5 = first back tail [1 2 3 4 5]
  --test-- "series-tail-2" 
  	--assert none = pick tail [1 2 3 4 5] 1
  --test-- "series-tail-3"
  	hs-ser-1: make hash! [1 2 3 4 5]
  	--assert 5 = first back tail hs-ser-1
  --test-- "series-tail-4"
  	hs-ser-2: make hash! [1 2 3 4 5]
  	--assert none = pick tail hs-ser-2 1
  --test-- "series-tail-5"
  	--assert #{02} = back tail #{0102}
===end-group===

===start-group=== "pick"

  --test-- "series-pick-1"
  	--assert none = pick "" 1
  
  --test-- "series-pick-2"
  	--assert none = pick "" 0
  
  --test-- "series-pick-3"
 	 --assert none = pick "" 2
  
  --test-- "series-pick-4"
 	 --assert 49 = pick "12345" 1
  
  --test-- "series-pick-5"
 	 --assert 53 = pick "12345" 5
  
  --test-- "series-pick-6"
	  --assert 1 = pick [1 2 3 4 5] 1
  
  --test-- "series-pick-7"
	  --assert 2 = pick [1 2 3 4 5] 2
  
  --test-- "series-pick-8"
 	 --assert 4 = pick [1 2 3 4 5] 4
  
  --test-- "series-pick-9"
 	 --assert 5 = pick [1 2 3 4 5] 5
  
  --test-- "series-pick-10"
	  --assert 2 = pick next next next [1 2 3 4 5] -2
  
  --test-- "series-pick-11"
 	 --assert 3 = pick next next next [1 2 3 4 5] -1
  
  --test-- "series-pick-12"
 	 --assert none = pick next next next [1 2 3 4 5] 0
  
  --test-- "series-pick-13"
 	 --assert none = pick "12345" -1
  
  --test-- "series-pick-14"
    sp14-i: 1
    --assert 1 = pick [1 2 3 4 5] sp14-i
  
  --test-- "series-pick-15"
    sp15-i: 4
    --assert 4 = pick [1 2 3 4 5] sp15-i
  
  --test-- "series-pick-16"
    sp16-i: -2
    --assert 2 = pick next next next [1 2 3 4 5] sp16-i
  
  --test-- "series-pick-17"
    sp17-i: 0
    --assert none = pick next next next [1 2 3 4 5] sp17-i
  
  --test-- "series-pick-18"
    sp18-i: -1
    --assert none = pick "12345" sp18-i
  
  --test-- "series-pick-19"
  	--assert 5 = pick make hash! [1 2 3 4 5] 5
  
  --test-- "series-pick-20"
  	--assert 2 = pick next next next make hash! [1 2 3 4 5] -2
  
  --test-- "series-pick-21"
  	--assert  2 = pick #{0102} 2

  --test-- "series-pick-22"
  	--assert  1 = pick tail #{0102} -2
  
  --test-- "series-pick-23"
  	sp23-b: [4 7 9 [11] test /ref 'red]
  	--assert 7 = pick sp23-b 2
  	
  --test-- "series-pick-24"
  	sp24-b: [4 7 9 [11] test /ref 'red]
  	--assert 11 = pick pick sp24-b 4 1
 
  --test-- "series-pick-25"
  	sp25-b: [4 7 9 [11] test /ref 'red]
  	--assert /ref = pick sp25-b 6
  	
  --test-- "series-pick-26"
  	sp26-b: [4 7 9 [11] test /ref 'red]
  	--assert 'red = pick sp26-b 7
  	
===end-group===

===start-group=== "select"
	--test-- "series-select-1"
		--assert 2 = select [1 2 3 4 5] 1
	--test-- "series-select-2"
		--assert 5 = select [1 2 3 4 5] 4
	--test-- "series-select-3"
		--assert none = select [1 2 3 4 5] 0
	--test-- "series-select-4"
		--assert none = select [1 2 3 4 5] 5
  
	--test-- "series-select-5"
		a: [2 3 5 test #"A" a/b 5 "tesT"]
		--assert #"A" = select a 'test
		
	--test-- "series-select-6"
		list: [a 1 b 2 c 3]
		--assert 2 = list/b
		
	--test-- "series-select-6"
		--assert 'test = select/skip a 5 2

	--test-- "series-select-7"
		s: "Hello, Red World!"
		--assert #"e" = select s #"r"

	--test-- "series-select-8"
		--assert #"l" = select/last s #"r"

	--test-- "series-select-9"
		--assert #"d" = select/skip s "e" 2

	--test-- "series-select-10"
		--assert none? select s #"!"

  --test-- "series-select-11"
  --assert none = select #{0102} 2

  --test-- "series-select-12"
  --assert 2 = select #{0102} 1

  --test-- "series-select-13"
  --assert 2 = select #{0102} #{01}

  --test-- "series-select-14"
  --assert 3 = select #{010203} #{0102}

  --test-- "series-select-15"
  --assert 4 = select/skip #{01030304} #{03} 2

	--test-- "series-select-16"
		--assert 5 = select make hash! [1 2 3 4 5] 4

	--test-- "series-select-17"
		hs-sel-1: make hash! [2 3 5 test #"A" a/b 5 "tesT"]
		--assert #"A" = select hs-sel-1 'test
		
	--test-- "series-select-18"
		list: make hash! [a 1 b 2 c 3]
		--assert 2 = list/b

	--test-- "series-select-19"
		--assert 'test = select/skip hs-sel-1 5 2

	--test-- "series-select-20"
		hs-select-1: make hash! [aBc 1 abc 2 ABc 3]
		--assert 1 = select hs-select-1 'abc
		--assert 2 = select/case hs-select-1 'abc
	
	--test-- "series-select-21"
		ss21-h: make hash! [1x2 0 3x4 1]
		--assert 0 = select ss21-h 1x2

	--test-- "series-select-22"
		ss22-b: [1x2 0 3x4 1]
		--assert 0 = select ss22-b 1x2
		
===end-group===

===start-group=== "append"
  --test-- "series-append-1"
  --assert 6 = last append [1 2 3 4 5] 6
  --test-- "series-append-2"
  --assert 6 = last append [1 2 3 4] [5 6]
  --assert 4 = fourth append [1 2 3 4] [5 6]
  --assert 5 = fifth append [1 2 3 4] [5 6]
  --test-- "series-append-3"
  --assert 55 = last append "12345" "67"
  --test-- "series-append-4"
  --assert 233 = last append "abcde" "é" ;; utf-8 C3 A9
  --test-- "series-append-5"
  --assert 49 = last append "abcdeé" "1" ;; utf-8 C3 A9
  --test-- "series-append-6"
  --assert 10000 = last append "abcde" "✐"
  --test-- "series-append-7"
  --assert 48 = last append "abcde^(2710)" "0"
  --test-- "series-append-8"
  --assert 10000 = last append "abcdeé" "^(2710)"
  --test-- "series-append-9"
  --assert 233 = last append "abcde^(2710)" "é"
  --test-- "series-append-10"
  --assert 65536 = last append "abcde" "^(010000)"   
  --test-- "series-append-11"
  --assert 48 = last append "abcde^(010000)" "0"
  --test-- "series-append-12"
  --assert 65536 = last append "abcde^(2710)é" "^(010000)" 
  
  --test-- "series-append-13"
	blk: make block! 1
	append blk 'x/y
	append/only blk  'r/s
	--assert "[x y r/s]" = mold blk

  --test-- "series-append-14"
	blk: [1 2]
	append/dup/part blk [4 5 6] 3 2
	--assert "[1 2 4 5 4 5 4 5]" = mold blk
	
  --test-- "series-append-15"
	blk: [1 2]
	append/dup/part blk [4 5 6] 2 3
	--assert "[1 2 4 5 6 4 5 6]" = mold blk	

  --test-- "series-append-15.1"
	blk: [1 2]
	append/dup/part blk [] 2 3
	--assert "[1 2]" = mold blk

  --test-- "series-append-16"
	str: "12"
	append/dup/part str "456" 3 2 
	--assert str = "12454545"

  --test-- "series-append-17"
	str: "12"
	append/part/dup str "456" 3 2 
	--assert str = "12456456"

  --test-- "series-append-18"
  --assert 4 = last append #{010203} #{04}
  --test-- "series-append-19"
  --assert #{01020304} = append #{01} [#{02} #{0304}]
  --test-- "series-append-20"
  --assert #{0161} = append #{01} "a"
  --test-- "series-append-21"
  --assert #{C3A9} = append #{} #"é"
  --test-- "series-append-22"
  --assert #{C3A9} = append #{} "é"
  --test-- "series-append-23"
  --assert #{01020102} = append/part/dup #{} #{010203} 2 2
  --test-- "series-append-24"
  hs-append-1: make hash! [a 1 b 2]
  --assert 6 = last append hs-append-1 [c 6]
  --assert 6 = select hs-append-1 'c

  --test-- "series-append-25"
  --assert "a#{6263}" = append "a" #{6263}
  --assert #{6162} = append #{} "ab"

  --test-- "series-append-26"
  --assert #{6162} = append/part #{} #{616263} 2
  --assert #{6162} = append/part #{} "abc" 2
  --assert #{C3A9} = append/part #{} "ébc" 2
  --assert #{C3A96263} = append #{} "ébc"
  
  --test-- "series-append-27"
      str: "12"
      append/dup/part str "4é6" 3 2
      --assert str = "124é4é4é"
  
  --test-- "series-append-28"
      str: "12"
      append/dup/part str "4^(010000)6" 3 2   
      --assert str = "124^(010000)4^(010000)4^(010000)"
  
  --test-- "series-append-29"
      str: "1é"
      append/dup/part str "4^(010000)6" 3 2  
    --assert str = "1é4^(010000)4^(010000)4^(010000)"


===end-group===

===start-group=== "series-put"
  --test-- "series-put-1"
    sp-1: [a 1 b 2]
    put sp-1 'b 3
  --assert sp-1 = [a 1 b 3]
  --test-- "series-put-2"
    sp-2: make hash! [a 1 b 2]
    put sp-2 'b 3
  --assert sp-2 = make hash! [a 1 b 3]
  --test-- "series-put-3"
    sp-3: make hash! [a 1]
    put sp-3 'b 2
    put sp-3 'b 3
  --assert sp-3 = make hash! [a 1 b 3]

  --test-- "series-put-issue 3567"
	v: [a 1 c]
	put v 'c 3
	--assert v = [a 1 c 3]
===end-group===

===start-group=== "series-equal"

  --test-- "series-equal-1"
  --assert [] = []
  
  --test-- "series-equal-2"
    se2-b: []
  --assert [] = se2-b
  
  --test-- "series-equal-3"
    se3-b: []
  --assert se3-b = []
  
  --test-- "series-equal-4"
    se4-b: [1]
  --assert se4-b = [1]
  
  --test-- "series-equal-5"
    se5-b: ["abcde"]
  --assert se5-b = ["abcde"]

  --test-- "series-equal-6"
  --assert #{} = #{}

  --test-- "series-equal-7"
  --assert #{01} = next #{0001}

  --test-- "series-equal-8"
  --assert (make hash! []) = make hash! []

  --test-- "series-equal-9"
  --assert (make hash! [a 2 b 4]) = make hash! [a 2 b 4]

  --test-- "series-equal-10"
    se10-h: make hash! []
    append se10-h [a 2 b 4]
  --assert se10-h = make hash! [a 2 b 4]

  
===end-group===

===start-group=== "series-find"

  --test-- "series-find-1"
  --assert 3 = first find [1 2 3 4 5] 3 
  
  --test-- "series-find-2"
  --assert 'a = first find [a b c d e] 'a
  
  --test-- "series-find-3"
  --assert 'e = first find [a b c d e] 'e
  
  --test-- "series-find-4"
  --assert none = find [] 'a
  
  --test-- "series-find-5"
  --assert none = find [1 2 3 4] 'a
  
  --test-- "series-find-6"
  --assert none = find next [a b c d e] 'a
  
  --test-- "series-find-7"
  --assert 51 = first find "12345" "3"
  
  --test-- "series-find-8"
  --assert 51 = first find "12345" "^(33)"
  
  --test-- "series-find-9"
  --assert 51 = first find "12345" first "^(33)"
  
  --test-- "series-find-10"
  --assert 51 = first find "12345" #"3"
  
  --test-- "series-find-11"
  --assert 51 = first find "12345" #"^(33)"
  
  --test-- "series-find-12"
  --assert #"3" = first find "12345" #"3"
  
  --test-- "series-find-13"
  --assert #"a" = first find "abcdefghijklmno" #"a"
  
  --test-- "series-find-14"
  --assert "ghijklmno" = find "abcdefghijklmno" "ghij"
  
  --test-- "series-find-15"
  --assert #"o" = first find "abcdefghijklmno" #"o"
  
  --test-- "series-find-16"
  --assert "o" = find "abcdefghijklmno" #"o"
  
  --test-- "series-find-17"
  --assert #"o" = first find "abcdefghijklmno" "o"
  
  --test-- "series-find-18"
  --assert "o" = find "abcdefghijklmno" "o"
  
  --test-- "series-find-19"
  --assert none = find "" #"a"
  
  --test-- "series-find-20"
  --assert none = find "" #"^(00)"
  
  --test-- "series-find-21"
  --assert none = find "" ""
  
  --test-- "series-find-22"
  --assert "^(00)" = find "^(00)" "^(00)"
  
  --test-- "series-find-23"
  --assert "a^(00)" = find "a^(00)" "a^(00)"
  
  --test-- "series-find-24"
  --assert "^(00)a" = find "^(00)a" "^(00)a"
  
  --test-- "series-find-25"
  --assert "^(00)" = find "^(00)" #"^(00)"
  
  --test-- "series-find-26"
  --assert #"^(00)" = first find "^(00)" #"^(00)"
  
  --test-- "series-find-27"
  --assert #"é" = first find "abcdeé" #"é" 
  
  --test-- "series-find-28"
  --assert "é" = find "abcdeé" "é" 
  
  --test-- "series-find-29"
  --assert "é" = find append "abcde" "é" "é" 
  
  --test-- "series-find-30"
  --assert 10000 = first find "abcde✐" "✐"
  
  --test-- "series-find-30a"
  --assert 10000 = first find "abcde✐" #"✐"
  
  --test-- "series-find-31"
  --assert none = find "012345" 48
  
  --test-- "series-find-32"
  --assert "^(010000)" = find "abcde^(2710)é^(010000)" "^(010000)" 
  
  --test-- "series-find-33"
  --assert "^(010000)cde^(2710)é" = find "ab^(010000)cde^(2710)é" #"^(010000)"
  
  --test-- "series-find-34"
  --assert "^(010000)cde^(2710)é" = find "ab^(010000)cde^(2710)é" "^(010000)"

	--test-- "series-find-35"  
		a: [2 3 5 test #"A" a/b 5 "tesT"]
		append a datatype!
		--assert 3 = index? find a 5
	
	--test-- "series-find-36"
		--assert 8 = index? find a "test"

	--test-- "series-find-37"
		--assert none? find a 99

	--test-- "series-find-38"
		--assert none? find/skip a 'test 2
		
	--test-- "series-find-39"
		--assert 4 = index? find/skip a 'test 3

	--test-- "series-find-40"
		--assert 7 = index? find/last a 5
		
	--test-- "series-find-41"
		--assert 2 = index? find/reverse skip a 4 3

	--test-- "series-find-42"
		--assert 8 = index? find skip a 3 "test"
		
	--test-- "series-find-43"
		--assert none? find/last/part a 3 1

	--test-- "series-find-44"
		--assert 2 = index? find/last/part a 3 2

	--test-- "series-find-45"
		--assert none? find/part a 'test 3

	--test-- "series-find-46"
		--assert 4 = index? find/part a 'test 4

	--test-- "series-find-47"
		--assert 2 = index? find a [3 5]
		
	--test-- "series-find-48"
		--assert 3 = index? find a [5 'test]
	
	--test-- "series-find-49"
		--assert none? find a 'a/b
	
	--test-- "series-find-50"
		--assert 6 = index? find/only a 'a/b

	--test-- "series-find-51"
		--assert 2 = index? find/match/tail a 2

	--test-- "series-find-52"
		--assert none? find/match/tail a 3

	--test-- "series-find-53"
		--assert 4 = index? find/match/tail a [2 3 5]

	--test-- "series-find-54"
		--assert none? find/match/tail next a [2 3 5]
		
	--test-- "series-find-55"
		--assert 4 = index? find/tail a 5

	--test-- "series-find-56"
		--assert 3 = index? find 'a/b/3/d 3
		
	--test-- "series-find-57"
		--assert 2 = index? find 'a/b/3/d 'b
		
	--test-- "series-find-58"
		s: "Hello, Red World!"
		--assert 6 = index? find s ","

	--test-- "series-find-59"
		--assert 8 = index? find s "Red"

	--test-- "series-find-60"
		--assert 8 = index? find s "red"

	--test-- "series-find-61"
		--assert 6 = index? find s #","

	--test-- "series-find-62"
		--assert 1 = index? find "^(00)" "^(00)"

	--test-- "series-find-63"
		--assert 5 = index? find/skip s #"o" 2
		
	--test-- "series-find-64"
		--assert 13 = index? find/skip s #"o" 3

	--test-- "series-find-65"
		--assert 15 = index? find/last s #"l"

	--test-- "series-find-66"
		--assert 13 = index? find/last s "o"

	--test-- "series-find-67"
		--assert none? find/part s #"o" 4

	--test-- "series-find-68"
		--assert 5 = index? find/part s #"o" 5

	--test-- "series-find-69"
		--assert 2 = index? find/match/tail s #"h"

	--test-- "series-find-70"
		--assert 5 = index? find/match/tail s "hell"

	--test-- "series-find-71"
		--assert 5 = index? find/match/tail s "Hell"

	--test-- "series-find-72"
		--assert none? find/match/case/tail s "hell"

	--test-- "series-find-73"
		--assert 5 = index? find/match/case/tail s "Hell"

	--test-- "series-find-74"
		--assert none? find/match/tail next s "hell"

	--test-- "series-find-75"
		--assert 8 = index? find/case s "Red"

	--test-- "series-find-76"  
		hs-fd-1: make hash! [2 3 5 test #"A" a/b 5 "tesT"]
		append hs-fd-1 datatype!
		--assert 3 = index? find hs-fd-1 5
	
	--test-- "series-find-77"
		--assert 8 = index? find hs-fd-1 "test"

	--test-- "series-find-78"
		--assert none? find hs-fd-1 99

	--test-- "series-find-79"
		--assert none? find/skip hs-fd-1 'test 2
		
	--test-- "series-find-80"
		--assert 4 = index? find/skip hs-fd-1 'test 3

	--test-- "series-find-81"
		--assert 7 = index? find/last hs-fd-1 5
		
	--test-- "series-find-82"
		--assert 2 = index? find/reverse skip hs-fd-1 4 3

	--test-- "series-find-83"
		--assert 8 = index? find skip hs-fd-1 3 "test"
		
	--test-- "series-find-84"
		--assert none? find/last/part hs-fd-1 3 1

	--test-- "series-find-85"
		--assert 2 = index? find/last/part hs-fd-1 3 2

	--test-- "series-find-86"
		--assert none? find/part hs-fd-1 'test 3

	--test-- "series-find-87"
		--assert 4 = index? find/part hs-fd-1 'test 4

	--test-- "series-find-88"
		--assert 2 = index? find hs-fd-1 [3 5]
		
	--test-- "series-find-89"
		--assert 3 = index? find hs-fd-1 [5 'test]
	
	--test-- "series-find-90"
		--assert none? find hs-fd-1 'a/b
	
	--test-- "series-find-91"
		--assert 6 = index? find/only hs-fd-1 'a/b

	--test-- "series-find-92"
		--assert 2 = index? find/match/tail hs-fd-1 2

	--test-- "series-find-93"
		--assert none? find/match/tail hs-fd-1 3

	--test-- "series-find-94"
		--assert 4 = index? find/match/tail hs-fd-1 [2 3 5]

	--test-- "series-find-95"
		--assert none? find/match/tail next hs-fd-1 [2 3 5]
		
	--test-- "series-find-96"
		--assert 4 = index? find/tail hs-fd-1 5

	--test-- "series-find-97"
		--assert 2 = index? find #{010203} #{02}
	--test-- "series-find-98"
		--assert 2 = index? find #{61626342} #"b"
	--test-- "series-find-99"
		--assert 4 = index? find/case #{61626342} #"B"
	--test-- "series-find-100"
		--assert 3 = index? find/tail #{61626342} #"b"
	--test-- "series-find-101"
		--assert 4 = index? find/reverse tail #{42626342} #{42}
		
	--test-- "series-find-102"
		--assert [3x4 1] = find [1x2 0 3x4 1] 3x4
	
	--test-- "series-find-103"
		--assert equal? make hash! [3x4 1] find make hash! [1x2 0 3x4 1] 3x4

	--test-- "series-find-104"
		sf-104: make hash! []
		append sf-104 [a 1 b 2]
		--assert (make hash! [b 2]) = find sf-104 'b

	--test-- "series-find-105"
		sf-105: make hash! []
		put sf-105 'a 1
		--assert (make hash! [a 1]) = find sf-105 'a

	--test-- "series-find-106"
		--assert " b c" = find/last/part "a b c" space 3
		--assert " b c" = find/last/part skip "xyza b c" 3 space 3
	
	--test-- "series-find-107"
		--assert [x b x c] = find/last/part [a x b x c] 'x 3
		--assert [x b x c] = find/last/part skip [x x x a x b x c] 3 'x 3
	
	--test-- "series-find-108"
		--assert none? find/last/part "abc" #"^(01)" 100

	--test-- "series-find-109"
		hs-bs: make hash! append/dup [] [1 2 3] 10000
		--assert none? find hs-bs [3 4]
	
===end-group===

===start-group=== "remove"

	--test-- "remove-blk-1"
		a: [1 2 3]
		--assert [2 3] = remove a
		--assert [2 3] = a

	--test-- "remove-blk-2"
		a: [1 2 3]
		--assert [3] = remove next a
		--assert [1 3] = a

	--test-- "remove-blk-3"
		--assert tail? head remove []

	--test-- "remove-blk-4"
		a: [1 2 3]
		--assert [3] = remove/part a 2
		--assert [3] = a

	--test-- "remove-blk-5"
		a: [1 2 3]
		--assert [1 2 3] = remove/part a a

	--test-- "remove-blk-6"
		a: [1 2 3]
		--assert [2 3] = remove/part a next a
		--assert [2 3] = a
	
	--test-- "remove-blk-7"
		a: [1 2 3]
		--assert [1 2 3] =  remove/part a 0

	--test-- "remove-blk-8"
		blk: [a 1 b 2 c 3]
		--assert [a 1 c 3] =  remove/key blk 'b

	--test-- "remove-blk-9"
		blk: [a 1 1 b 2 2 c 3 3]
		--assert [a 1 1 c 3 3] =  remove/key/part blk 'b 2

	--test-- "remove-hash-1"
		hs-remove-1: make hash! [a 2 3]
		--assert (make hash! [2 3]) = remove hs-remove-1
		--assert none? hs-remove-1/a

	--test-- "remove-hash-2"
		hs-remove-1: make hash! [a 2 3]
		remove next hs-remove-1
		--assert 3 = hs-remove-1/a

	--test-- "remove-hash-3"
		--assert tail? head remove make hash! []

	--test-- "remove-hash-4"
		hs-remove-1: make hash! [a b c 2]
		remove/part hs-remove-1 2
		--assert 2 = hs-remove-1/c

	--test-- "remove-hash-5"
		hs-remove-1: make hash! [a b c 2]
		remove/part next hs-remove-1 2
		--assert 2 = hs-remove-1/a
		--assert none? hs-remove-1/b
		--assert none? hs-remove-1/c

	--test-- "remove-hash-6"
		hs: make hash! [a 1 b 2 c 3]
		--assert (make hash! [a 1 c 3]) =  remove/key hs 'b

	--test-- "remove-hash-7"
		hs: make hash! [a 1 1 b 2 2 c 3 3]
		--assert (make hash! [a 1 1 c 3 3]) =  remove/key/part hs 'b 2

	--test-- "remove-hash-8 - issue #5118"
		hs-remove-8: make hash! [a b c a b c]
		remove/part skip hs-remove-8 3 3
		--assert 1 = index? find/last hs-remove-8 'a
		--assert 2 = index? find/last hs-remove-8 'b
		--assert 3 = index? find/last hs-remove-8 'c

	--test-- "remove-str-1"
		a: "123"
		--assert "23" = remove a
		--assert "23" = a

	--test-- "remove-str-2"
		a: "123"
		--assert "3" = remove next a
		--assert "13" = a

	--test-- "remove-str-3"
		--assert tail? head remove ""

	--test-- "remove-str-4"
		a: "123"
		--assert "3" = remove/part a 2
		--assert "3" = a

	--test-- "remove-str-5"
		a: "123"
		--assert "123" = remove/part a a

	--test-- "remove-str-6"
		a: "123"
		--assert "23"= remove/part a next a
		--assert "23" = a
	
	--test-- "remove-str-7"
		a: "123"
		--assert "123" = remove/part a 0
	
	--test-- "remove-str-8"
		a: "str123"
		--assert "" = remove back tail a
		--assert "str12" = head a

	--test-- "remove-bin-1"
		b: #{00010203}
		--assert #{010203} = remove b
	--test-- "remove-bin-2"
		--assert #{0203} = remove next #{00010203}
	--test-- "remove-bin-3"
		--assert #{000203} = head remove next #{00010203}
	--test-- "remove-bin-4"
		--assert #{0003} = head remove/part next #{00010203} 2

===end-group===

===start-group=== "clear"
	
	--test-- "clear-1"
		c1-b: [1 2 3 4 5]
	--assert [] = clear c1-b
	
	--test-- "clear-2"
		c2-s: "a"
	--assert "" = clear c2-s
	
	--test-- "clear-3"
		c3-s: "é"
	--assert "" = clear c2-s
	
	--test-- "clear-4"
		c4-s: "✐"
	--assert "" = clear c4-s
	
	--test-- "clear-5"
		c5-s: "^(2710)"
	--assert "" = clear c5-s
	
	--test-- "clear-6"
		c6-b: [a [b] c]
		clear second c6-b
	--assert [a [] c] = c6-b
	
	--test-- "clear-7"
		c7-b: [a b c d e f]
		c7-b: next next next c7-b
	--assert [a b c] = head clear c7-b
	
	--test-- "clear-8"
		c8-b: "123^(2710)"
		c8-b: next next next c8-b
	--assert "123" = head clear c8-b
	
	--test-- "clear-9"
		c9-b: "^(2710)123"
		c9-b:  next c9-b
		--assert "^(2710)" = head clear c9-b

	--test-- "clear-10"
		c1-h: make hash! [a 1 b 2 c 3 d 4 5]
		clear skip c1-h 4
		--assert 2 = c1-h/b
		--assert none? c1-h/c

	--test-- "clear-11"
		--assert empty? clear #{0102}
	--test-- "clear-12"
		--assert #{01} = head clear next #{010203}
===end-group===

===start-group=== "at"
	
	--test-- "at-1 #issue 501"
		--assert "c" = at tail "abc" -1
		--assert "" = at tail "abc" 0
	
	--test-- "at-2"
		--assert "bcde" = at "abcde" 2
		--assert "abcde" = at "abcde" 1
		--assert "abcde" = at "abcde" 0
		--assert "abcde" = at "abcde" -1
		--assert "abcde" = at "abcde" -256
		--assert "e" = at "abcde" 5
		--assert "" = at "abcde" 6
		--assert "" = at "abcde" 1028
	
	--test-- "at-3"
		--assert [b c d e] = at [a b c d e] 2
		--assert [a b c d e] = at [a b c d e] 1
		--assert [a b c d e] = at [a b c d e] 0
		--assert [a b c d e] = at [a b c d e] -1
		--assert [a b c d e] = at [a b c d e] -256
		--assert [e] = at [a b c d e] 5
		--assert [] = at [a b c d e] 6
		--assert [] = at [a b c d e] 1028

	--test-- "at-4"
		hs-at-1: make hash! [a b c d e]
		--assert (next hs-at-1) = at hs-at-1 2
		--assert hs-at-1 = at hs-at-1 1
		--assert hs-at-1 = at hs-at-1 0
		--assert hs-at-1 = at hs-at-1 -1
		--assert (make hash! [e]) = at hs-at-1 5
		
	--test-- "at-5"
		--assert #{0203} = at #{010203} 2
		--assert #{} = at #{010203} 4
		--assert #{} = at #{010203} 1028
		--assert #{010203} = at #{010203} -3
		--assert #{03} = at tail #{010203} -1
	
===end-group===

===start-group=== "replace"
	
	--test-- "replace-block-1-issue-#667"
		code: [print "Hello"]
		--assert 'print = first replace code "Hello" "Cheers"
		--assert "Cheers" = second code
	--test-- "replace-str"
		--assert "Xbab" = replace "abab" #"a" #"X"
		--assert "XbXb" = replace/all "abab" #"a" #"X"
		--assert "Xab" = replace "abab" "ab" "X"
		--assert "abab" = replace/all "abab" #"a" #"a"

	--test-- "replace-bin"
		--assert #{FF0201} = replace #{010201} #{01} #{FF}
		--assert #{FF02FF} = replace/all #{010201} #{01} #{FF}
		--assert #{FF03}   = replace #{010203} #{0102} #{FF}
		--assert #{FFFFFF03} = replace #{010203} #{0102} #{FFFFFF}

	--test-- "replace-bitset-issue-#3132"
		--assert "s" = replace/all "test" charset [#"t" #"e"] ""
	
===end-group===

===start-group=== "max/min"			;-- have some overlap with lesser tests

	--test-- "max1"
		--assert "abe"  = max "abc" "abe"
		--assert "abcd" = max "abc" "abcd"

	--test-- "min1"
		--assert ""		= min "" 	"abcdef"
		--assert "abc"	= min "abc" "abcd"

	--test-- "max2"					;@@ need to add tests for word!, path!
		blk1: [1 1.0 #"a" "ab" %ab/cd [] [2] (1 2)]
		blk2: [1 1.0 #"a" "ab" %ab/cd [] [2] (1 3)]
		--assert blk2 = max blk1 blk2
		blk1: next blk1
		--assert blk2 = max blk1 blk2

	--test-- "max-bin"
		--assert #{0203} = max #{0102} #{0203}
		--assert #{01020304} = max #{01020304} #{010203}

	--test-- "min-bin"
		--assert #{0102} = min #{0102} #{0203}
		--assert #{010203} = min #{01020304} #{010203}

===end-group===

===start-group=== "reverse"

	--test-- "reverse-str-1"			;-- 4 bytes code point
		--assert "dc𠃌21ba" = reverse "ab12𠃌cd"	;--  = #"^(E818)"
                                                    	;-- 𠃌 = #"^(200CC)"
	--test-- "reverse-str-2"			;-- 2 bytes code point
		--assert "dc21ba" = reverse "ab12cd"

	--test-- "reverse-str-3"			;-- 1 bytes code point
		--assert "dc21ba" = reverse "ab12cd"

	--test-- "reverse-str-4"
		--assert "1ba2𠃌cd" = reverse/part "ab12𠃌cd" 4

	--test-- "reverse-str-5"
		s: "abcdef"
		p: next next next s
		--assert "cbadef" = reverse/part s p

	--test-- "reverse-file-1"			;-- inherit from string!
		--assert %321cba = reverse/part %abc123 6

	--test-- "reverse-blk-1"
		--assert [a b c d] = reverse [d c b a]

	--test-- "reverse-blk-2"
		--assert [c b [a] d] = reverse/part [[a] b c d] 3

	--test-- "reverse-blk-3"
		blk: [1 [2] a b c ]
		p: next next next blk
		--assert [a [2] 1 b c] = reverse/part blk p

	--test-- "reverse-path-1"			;-- inherit from block!
		p1: first [ab/cd/ef]
		p2: first [ef/cd/ab]
		--assert p2 = reverse p1

	--test-- "reverse-hash-1"
		hash: make hash! [d c b a]
		--assert (make hash! [a b c d]) = reverse hash
		--assert 'c = hash/b

	--test-- "reverse-hash-2"
		hash: make hash! [[a] b c d]
		reverse/part hash 3
		--assert [a] = hash/b
		
	--test-- "reverse-bin"
		--assert #{0201} = reverse #{0102}
		--assert #{020103} = reverse/part #{010203} 2
		--assert #{010302} = head reverse next #{010203}

===end-group===

===start-group=== "reverse/skip"
	--test-- "reverse/skip-1"
		--assert error? try [reverse/skip [0]   0]
		--assert error? try [reverse/skip [-1] -1]
		--assert error? try [reverse/skip ["1"] "1"]
	
	--test-- "reverse/skip-2"
		--assert error? try [reverse/skip [1 2 3] 2]
		--assert error? try [reverse/skip [1 2 3] 4]
	
	--test-- "reverse/skip-3"
		--assert error? try [reverse/skip/part [a b c d e f] 6 2]
		--assert error? try [reverse/skip/part [a b c d e f] 3 4]
	
	--test-- "reverse/skip-4"
		--assert [a b c] == reverse/skip [a b c] 3
		--assert <abc>   == reverse/skip <abc> 3
		
	--test-- "reverse/skip-5"
		series: make vector! [integer! 16 [1 2 3 4]]
		reverse/skip series 2
		--assert series == make vector! [integer! 16 [3 4 1 2]]
	
	--test-- "reverse/skip-6"
		series: make hash! [#"a" #"b" #"c" #"d"]
		reverse/skip series 2
		--assert series == make hash! [#"c" #"d" #"a" #"b"]
		--assert #"d" == series/(#"c")
		--assert #"a" == select series #"d"
		--assert #"b" == last series
		--assert head? find series #"c"
	
	--test-- "reverse/skip-7"
		--assert [d e f a b c] == reverse/skip [a b c d e f] 3
		--assert [e f c d a b] == reverse/skip [a b c d e f] 2
		--assert [f e d c b a] == reverse/skip [a b c d e f] 1
	
	--test-- "reverse/skip-8"
		--assert "🍇🍏🍑🍒🍉🍊🍌🍎" == reverse/skip "🍉🍊🍌🍎🍇🍏🍑🍒" 4
		--assert "🍑🍒🍇🍏🍌🍎🍉🍊" == reverse/skip "🍉🍊🍌🍎🍇🍏🍑🍒" 2
		--assert "🍒🍑🍏🍇🍎🍌🍊🍉" == reverse/skip "🍉🍊🍌🍎🍇🍏🍑🍒" 1
	
	--test-- "reverse/skip-9"
		--assert [c d a b e f g h] == reverse/skip/part [a b c d e f g h] 2 4
	
	--test-- "reverse/skip-10"
		series: <abcdefgh>
		--assert <abefcdgh> == head reverse/part/skip skip series 2 skip series 6 2
	
	--test-- "reverse/skip-11"
		--assert strict-equal?
			reverse <abc>
			reverse/skip <abc> 1
===end-group===

===start-group=== "take"

	--test-- "take-blk-1"
		a: [1 2 3]
		--assert 1 = take a
		--assert [2 3] = a

	--test-- "take-blk-2"
		a: [1 2 3]
		--assert 3 = take/last a
		--assert [1 2] = a

	--test-- "take-blk-3"
		a: [1 2 3]
		--assert 2 = take next a
		--assert [1 3] = a

	--test-- "take-blk-4"
		--assert none = take []

	--test-- "take-blk-5"
		a: [1 2 3]
		--assert [1 2] = take/part a 2
		--assert [3] = a

	--test-- "take-blk-6"
		a: [1 2 3]
		--assert [1] = take/part a next a
		--assert [2 3] = a

	--test-- "take-blk-7"
		a: [1 2 3]
		--assert [2 3] = take/part/last a next a
		--assert [1] = a

	--test-- "take-blk-8"
		a: [1 2 3]
		--assert [] = take/part a 0
		--assert [1 2 3] = a

	--test-- "take-blk-9"
		b: "abc"
		a: reduce [b 2 3]
		--assert b = c: take/deep a
		--assert b <> remove c

	--test-- "take-blk-5"
		a: [1 2 3]
		--assert [1 2 3] = take/part a 22
		--assert [] = a

	--test-- "take-str-1"
		a: "123"
		--assert #"1" = take a
		--assert "23" = a

	--test-- "take-str-2"
		a: "123"
		--assert #"3" = take/last a
		--assert "12" = a

	--test-- "take-str-3"
		a: "123"
		--assert #"2" = take next a
		--assert "13" = a

	--test-- "take-str-4"
		--assert none = take ""

	--test-- "take-str-5"
		a: "123"
		--assert "12" = take/part a 2
		--assert "3" = a

	--test-- "take-str-6"
		a: "123"
		--assert "23" = take/part/last a 2
		--assert "1" = a

	--test-- "take-str-7"
		a: "123"
		--assert "" = take/part a a
		--assert "123" = a

	--test-- "take-str-8"
		a: "123"
		--assert "1"= take/part a next a
		--assert "23" = a

	--test-- "take-str-9"
		a: "123"
		--assert "23" = take/part/last a next a
		--assert "1"  = a

	--test-- "take-str-10"
		a: "123"
		--assert "123" = take/part a 22
		--assert "" = a

	--test-- "take-hash-1"
		h: make hash! [1 2 3]
		--assert 1 = take h
		--assert none? select h 1
		--assert 3 = select h 2

	--test-- "take-hash-2"
		h: make hash! [1 2 3]
		--assert 3 = take/last h
		--assert none? select h 2

	--test-- "take-hash-3"
		h: make hash! [1 2 3]
		--assert 2 = take next h
		--assert 3 = select h 1

	take-hash-index: function [h [hash!]][			;-- index of each key, 0 if not found
		collect [foreach k [a b c d e f][keep either p: find h k [index? p][0]]]
	]

	--test-- "take-hash-4"
		h: make hash! [a b c d e f]
		--assert (make hash! [c]) = take/part skip h 3 -1
		--assert (make hash! [a b d e f]) = h
		--assert [1 2 0 3 4 5] = take-hash-index h

	--test-- "take-hash-5"
		h: make hash! [a b c d e f]
		--assert empty? take/part h -1
		--assert (make hash! [a b]) = take/part skip h 2 -5
		--assert [0 0 1 2 3 4] = take-hash-index h

	--test-- "take-hash-6"
		h: make hash! [a b c d e f]
		--assert 'c = take skip h 2
		--assert [1 2 0 3 4 5] = take-hash-index h

	--test-- "take-hash-7"
		h: make hash! [a b c d e f]
		--assert (make hash! [e f]) = take/last/part skip h 2 2
		--assert [1 2 3 4 0 0] = take-hash-index h

	--test-- "take-hash-8"
		h: make hash! [a b a c b a]
		--assert (make hash! [a c]) = take/part skip h 4 -2
		--assert none? find h 'c
		--assert [1 4 2 3] = reduce [index? find h 'a index? find/last h 'a index? find h 'b index? find/last h 'b]

	--test-- "take-hash-9"
		h: make hash! []
		repeat i 30002 [append h i]
		--assert 1 = take h
		--assert 3 = select h 2
		--assert 30002 = select h 30001

	--test-- "take-hash-10"
		h: make hash! [a b c]
		h2: take/part h -1
		append h2 [x y]
		--assert (make hash! [y]) = find h2 'y
		--assert none? find h 'y

	--test-- "take-bin-1"
		b: #{0102}
		--assert 1 = take b
		--assert #{02} = b

	--test-- "take-bin-2"
		b: #{010203}
		--assert 3 = take/last b
		--assert #{0102} = b

	--test-- "take-bin-3"
		b: #{010203}
		--assert 2 = take next b
		--assert #{0103} = b

	--test-- "take-bin-4"
		--assert none = take #{}

	--test-- "take-bin-5"
		b: #{010203}
		--assert #{0102} = take/part b 2
		--assert #{03} = b

	--test-- "take-bin-6"
		b: #{010203}
		--assert #{0203} = take/part/last b 2
		--assert #{01} = b

	--test-- "take-bin-7"
		b: #{010203}
		--assert #{} = take/part b b
		--assert #{010203} = b

	--test-- "take-bin-8"
		b: #{010203}
		--assert #{01} = take/part b next b
		--assert #{0203} = b

	--test-- "take-bin-9"
		b: #{010203}
		--assert #{0203} = take/part/last b next b
		--assert #{01} = b

===end-group===

===start-group=== "swap"

	--test-- "swap-str-1"			;-- 4 bytes code point
		a: "1234"
		b: "𠃌"						;-- 𠃌 = #"^(200CC)"
		--assert "𠃌234" = swap a b
		--assert "𠃌234" = a
		--assert "1"	 = b

	--test-- "swap-str-2"			;-- 2 bytes code point
		a: "1234"
		b: "ab"					;--  = #"^(E818)"
		--assert "234" = swap a next b
		--assert "234" = a
		--assert "a1b"	 = b

	--test-- "swap-str-3"			;-- 1 bytes code point
		--assert "a234" = swap "1234" "abc"

	--test-- "swap-str-4"
		--assert "123" = swap "123" ""

	--test-- "swap-blk-1"
		a: [1 2]
		b: [a b]
		--assert [a 2] = swap a b
		--assert [a 2] = a
		--assert [1 b] = b

	--test-- "swap-blk-2"
		a: [1 2]
		b: [a b]
		--assert [a]   = swap next a b
		--assert [1 a] = a
		--assert [2 b] = b

	--test-- "swap-blk-3"
		--assert [1 a] = swap [1 a] []

	--test-- "swap-hash-1"
		a: make hash! [1 2]
		b: make hash! [a b]
		swap a b
		--assert 2 = a/a
		--assert 'b = select b 1

	--test-- "swap-bin"
		a: #{0102}
		b: #{0304}					;-- 𠃌 = #"^(200CC)"
		--assert #{0302} = swap a b
		--assert #{0302} = a
		--assert #{0104} = b
		--assert #{0104} = swap b #{}

===end-group===

===start-group=== "trim"

	str: " ^(A0) ^-a b  ^- c  ^(2000) "
	mstr: {   a ^-1^/    ab2^-  ^/  ac3  ^/  ^/^/}

	--test-- "trim-str-1"
		--assert "a b  ^- c" = trim copy str

	--test-- "trim-str-2"
		--assert "a ^-1^/ab2^/ac3^/" = trim copy mstr

	--test-- "trim-str-3"
		--assert "a ^-1^/    ab2^-  ^/  ac3  ^/  ^/^/" = trim/head copy mstr

	--test-- "trim-str-4"
		--assert "   a ^-1^/    ab2^-  ^/  ac3" = trim/tail copy mstr

	--test-- "trim-str-5"
		--assert "a ^-1^/    ab2^-  ^/  ac3" = trim/head/tail copy mstr

	--test-- "trim-str-6"
		--assert "a 1 ab2 ac3" = trim/lines copy mstr

	--test-- "trim-str-7"
		--assert "a1ab2ac3" = trim/all copy mstr

	--test-- "trim-str-8"
		--assert "    ^-1^/    2^-  ^/  c3  ^/  ^/^/" = trim/with copy mstr "ab"

	--test-- "trim-str-9"
		--assert "a1ab2ac3" = trim/all { a ^-1^/ ab2^- ^/ ac3 ^/ ^/^/}

	--test-- "trim-str-10"
		--assert "    ^-1^/    b2^-  ^/  c3  ^/  ^/^/" = trim/with copy mstr #"a"

	--test-- "trim-str-11"
		--assert "    ^-1^/    b2^-  ^/  c3  ^/  ^/^/" = trim/with copy mstr 97

	--test-- "trim-str-12 issue #5076"
		--assert 2 = length? trim first split {х^/+й} "+"

	--test-- "trim-block-1"
		--assert [1 2] = trim [#(none) 1 #(none) 2 #(none)]

	--test-- "trim-bin-1"	--assert #{} = trim #{00}
	--test-- "trim-bin-2"	--assert #{1234} = trim #{000012340000}
	--test-- "trim-bin-3"	--assert #{12340000} = trim/head #{000012340000}
	--test-- "trim-bin-4"	--assert #{00001234} = trim/tail #{000012340000}
	--test-- "trim-bin-5"	--assert #{} = trim/tail #{000000}
	--test-- "trim-bin-6"	--assert #{11} = head trim/tail at #{11000000} 1
	--test-- "trim-bin-7"	--assert #{11} = head trim/tail at #{11000000} 2
	--test-- "trim-bin-8"	--assert #{1100} = head trim/tail at #{11000000} 3
	--test-- "trim-bin-9"	--assert #{110000} = head trim/tail at #{11000000} 4
	--test-- "trim-bin-10"	--assert #{11000000} = head trim/tail at #{11000000} 5
	--test-- "trim-bin-11"	--assert #{} = trim/head #{000000}
	--test-- "trim-bin-12"	--assert #{} = trim at #{11000000} 2

===end-group===

===start-group=== "sort"

	--test-- "sort-str-1"			;-- 4 bytes code point
		a: "g4C28c𠃌9A15Hf3iEG076eBIdbFaDh"
		--assert "0123456789aAbBcCDdEeFfGgHhIi𠃌" = sort a

	--test-- "sort-str-2"			;-- 2 bytes code point
		a: "g4C28c大9A15Hf3iEG076eBIdbFaDh"
		--assert "0123456789aAbBcCDdEeFfGgHhIi大" = sort a

	--test-- "sort-str-3"			;-- 1 bytes code point
		a: "g4C28c9A15Hf3iEG076eBIdbFaDh"
		--assert "0123456789aABbCcdDEefFgGHhIi" = sort a
		--assert "0123456789ABCDEFGHIabcdefghi" = sort/case a
		--assert "ihgfedcbaIHGFEDCBA9876543210" = sort/case/reverse a

	--test-- "sort-str-4"
		a: "4gh2ab1cd3ef"
		--assert "1cd2ab3ef4gh" = sort/skip a 3
		--assert "12abcd3ef4gh" = sort/part a 6
		--assert "34efgh" = sort/part skip a 6 tail a

    --test-- "sort-str-5"                              ;-- invalid refinements combos
        --assert not error? try [sort/skip/part "abc" 2 0]  ;-- zero part is OK with any skip
        --assert error? try [sort/all/compare "abc" 1]      ;-- either /all or /compare
        --assert error? try [sort/compare "abc" 1]          ;-- needs /skip
        --assert error? try [sort/all "abc" 1]              ;-- needs /skip

    --test-- "sort-str-6"
        s: does [copy "313312"]
        --assert "123331" = sort/skip s 2
        --assert "123331" = sort/skip/compare s 2 1
        --assert "311233" = sort/skip/compare s 2 2
        --assert "123133" = sort/skip/all s 2

	--test-- "sort-blk-1"
		a: [bc 799 ab2 42 bb1 321.3 "Mo" "Curly" "Larry" -24 0 321.8] 
		--assert ["Curly" "Larry" "Mo" -24 0 42 321.3 321.8 799 ab2 bb1 bc] = sort a
		--assert [bc bb1 ab2 799 321.8 321.3 42 0 -24 "Mo" "Larry" "Curly"] = sort/reverse a

	--test-- "sort-blk-2"
		a: ["Larry" 45 "Curly" 50 "Mo" 42]
		--assert ["Curly" 50 "Larry" 45 "Mo" 42] = sort/skip a 2
		--assert ["Curly" "Larry" 45 50 "Mo" 42] = sort/part a 4
		--assert ["Mo" 42 45 50] = sort/part skip a 2 tail a

	--test-- "sort-blk-3"
		a: ["Larry" 45 "Curly" 50 "Mo" 42]
		--assert ["Mo" 42 "Larry" 45 "Curly" 50] = sort/skip/compare a 2 2
		--assert ["Curly" 50 "Larry" 45 "Mo" 42] = sort/skip/compare a 2 func [a b][a < b]
		--assert ["Mo" 42 "Larry" 45 "Curly" 50] = sort/skip/compare/all a 2 func [a b][a/2 < b/2]

	--test-- "sort-blk-4"
		o1: context [a: 2 i: "a"]
		o2: context [a: 1 i: "b"]
		o3: context [a: 1 i: "c"]
		o4: context [a: 1 i: "d"]
		o5: context [a: 1 i: "e"]
		o6: context [a: 1 i: "f"]
		o7: context [a: 3 i: "g"]
		o8: context [a: 3 i: "h"]
		a: reduce [o1 o2 o3 o8 o4 o5 o6 o7]
		res: reduce [o2 o3 o4 o5 o6 o1 o8 o7]
		--assert res = sort/compare/stable a func [a b][b/a - a/a]
		
	--test-- "sort-blk-5"
		--assert [1 3 2] = sort/compare [1 3 2] func [a b] [-5]
		--assert [2 3 1] = sort/compare [1 3 2] func [a b] [5]
		--assert [6 5 4 3 2 1] = sort/compare [1 2 3 4 5 6] func [a b] [5]
		--assert [1 2 3 4 5 6] = sort/compare [1 2 3 4 5 6] func [a b] [-5]
		--assert [1 2 3] = sort/compare [1 3 2] func [a b] [a < b]
		--assert [3 2 1] = sort/compare [1 3 2] func [a b] [a > b]
		--assert [1 2 3 4 5 6] = sort/compare [1 2 3 4 5 6] func [a b] [a < b]
		--assert [6 5 4 3 2 1] = sort/compare [1 2 3 4 5 6] func [a b] [a > b]

    --test-- "sort-blk-6"                               ;-- invalid refinements combos
        --assert not error? try [sort/skip/part [a b c] 2 0]    ;-- zero part is OK with any skip
        --assert error? try [sort/all/compare [a b c] 1]        ;-- either /all or /compare
        --assert error? try [sort/compare [a b c] 1]            ;-- needs /skip
        --assert error? try [sort/all [a b c] 1]                ;-- needs /skip

    --test-- "sort-blk-7"
        s: does [copy [3 1 3 3 1 2]]
        --assert [1 2 3 3 3 1] = sort/skip s 2
        --assert [1 2 3 3 3 1] = sort/skip/compare s 2 1
        --assert [3 1 1 2 3 3] = sort/skip/compare s 2 2
        --assert [1 2 3 1 3 3] = sort/skip/all s 2

    --test-- "sort-blk-8 issue 5265"
		o1: make object! [x: 1 y: 90]
		o2: make object! [x: 2 y: 1]
		o3: make object! [x: 2 y: 2]

		data: reduce [o1 o2 o3]
		sort/compare data func [a b /local ra rb][
		   ra: a/x + a/y
		   rb: b/x + b/y
		   return ra < rb
		]
		--assert data = reduce [o2 o3 o1]

    --test-- "sort-blk-9 issue #5700"
    	--assert [b 2 a 3] = sort/skip/all/compare [a 3 b 2] 2 func [a b] [append a 'x  a/2 < b/2]

    --test-- "sort-vec-1"
        s: does  [make vector! [3 1 3 3 1 2]]
        --assert (make vector! [1 2 3 3 3 1]) = sort/skip s 2
        --assert (make vector! [1 2 3 3 3 1]) = sort/skip/compare s 2 1
        --assert (make vector! [3 1 1 2 3 3]) = sort/skip/compare s 2 2
        --assert (make vector! [1 2 3 1 3 3]) = sort/skip/all s 2

    --test-- "sort-vec-2"                               ;-- a function compares the vector's own values
        svc-v: make vector! [float! 64 [1.5 -2.25 0.0 100.0]]
        --assert [-2.25 0.0 1.5 100.0] = to block! sort/compare svc-v func [a b][a < b]
        svc-v: make vector! [integer! 8 [5 -3 100 -128]]
        --assert [-128 -3 5 100] = to block! sort/compare svc-v func [a b][a < b]
        svc-v: make vector! [percent! 64 [15% -22% 0%]]
        --assert [-22% 0% 15%] = to block! sort/compare svc-v func [a b][a < b]
        --assert [-22% 0% 15%] = to block! sort make vector! [percent! 64 [15% -22% 0%]]
        svc-v: make vector! [float! 64 [3.0 1.0 -1.0 5.0 2.0 0.0]]
        --assert [-1.0 5.0 2.0 0.0 3.0 1.0] = to block! sort/skip/all/compare svc-v 2 func [a b][a/1 < b/1]

    --test-- "sort-vec-3"                               ;-- signed 8- and 16-bit integers
        svc-v: make vector! [integer! 8 [5 -3 100 -128 0 127 -1]]
        --assert [-128 -3 -1 0 5 100 127] = to block! sort svc-v
        svc-v: make vector! [integer! 16 [500 -300 32767 -32768 0 -1]]
        --assert [-32768 -300 -1 0 500 32767] = to block! sort/stable copy svc-v
        --assert [32767 500 0 -1 -300 -32768] = to block! sort/reverse svc-v
        svc-v: make vector! [integer! 8 [3 -1 -2 7 1 9]]
        --assert [-2 7 1 9 3 -1] = to block! sort/skip svc-v 2

    --test-- "sort-vec-4"                               ;-- a function gets 8- and 16-bit chars unsigned
        svc-t: copy []
        sort/compare make vector! [char! 8 [#"^(E9)" #"a" #"z"]] func [a b][append svc-t reduce [to integer! a to integer! b] a < b]
        --assert [97 122 233] = sort unique svc-t
        clear svc-t
        sort/compare make vector! [char! 16 [#"^(8000)" #"a"]] func [a b][append svc-t reduce [to integer! a to integer! b] a < b]
        --assert [97 32768] = sort unique svc-t

    --test-- "sort-bin-1"
        s: does  [make binary! [3 1 3 3 1 2]]
        --assert (make binary! [1 2 3 3 3 1]) = sort/skip s 2
        --assert (make binary! [1 2 3 3 3 1]) = sort/skip/compare s 2 1
        --assert (make binary! [3 1 1 2 3 3]) = sort/skip/compare s 2 2
        --assert (make binary! [1 2 3 1 3 3]) = sort/skip/all s 2

    --test-- "sort-bin-2"                               ;-- a function gets bytes as integers, records as binaries
        sbn-b: #{43FF00418012}
        sbn-t: copy []
        --assert #{0012414380FF} = sort/compare copy sbn-b func [a b][append sbn-t type?/word a a < b]
        --assert [integer!] = unique sbn-t
        --assert #{FF8043411200} = attempt [sort/stable/compare copy sbn-b func [a b][b - a < 0]]
        clear sbn-t
        --assert #{004143FF8012} = sort/skip/all/compare copy sbn-b 2 func [a b][append sbn-t type?/word a a/1 < b/1]
        --assert [binary!] = unique sbn-t

    --test-- "sort-bin-3"                               ;-- bytes in their order, also without /case
        --assert #{41426162} = sort #{62614241}
        --assert #{4161} = sort/stable #{6141}
        --assert #{62614241} = sort/reverse #{41426162}
        --assert #{41026101} = sort/skip #{61014102} 2
        --assert #{41026101} = sort/stable/skip/compare #{61014102} 2 1

	--test-- "sort-past-tail-1"						;-- past-tail hash! crashed
		spt-h: make hash! [3 1 2]
		spt-p: at spt-h 3
		clear spt-h
		--assert empty? sort spt-p
		--assert empty? sort/skip spt-p 2
		--assert empty? sort/part spt-p -2
		--assert empty? spt-h

	--test-- "sort-past-tail-2"						;-- negative /part sorted cells past the tail
		spt-h: make hash! [3 1 2 5]
		spt-p: at spt-h 4
		remove/part spt-h 3
		--assert empty? sort/part spt-p -3
		--assert [5] = to block! spt-h
		--assert not none? find spt-h 5

	--test-- "sort-past-tail-3"
		spt-b: copy [3 1 2 5]
		spt-p: at spt-b 4
		remove/part spt-b 3
		--assert empty? sort spt-p
		--assert empty? sort/skip spt-p 2
		--assert empty? sort/part spt-p -3
		--assert [5] = spt-b
		
	--test-- "sort-cmp-1"								;-- a comparator recycling during a stable sort
		scmp-b: collect [repeat i 1000 [keep append form random 100000 "-x"]]
		scmp-e: sort/stable/compare copy/deep scmp-b func [a b][a < b]
		scmp-n: 0
		sort/stable/compare scmp-b func [a b][if zero? (scmp-n: scmp-n + 1) % 50 [recycle] a < b]
		--assert scmp-e = scmp-b

	--test-- "sort-cmp-2"								;-- records compared as strings while recycling
		scmp-s: make string! 1000
		loop 1000 [append scmp-s #"a" + random 25]
		scmp-e: sort/skip/all/compare copy scmp-s 2 func [a b][a < b]
		scmp-n: 0
		sort/skip/all/compare scmp-s 2 func [a b][if zero? (scmp-n: scmp-n + 1) % 50 [recycle] a < b]
		--assert scmp-e = scmp-s
		scmp-s: make string! 1000
		loop 1000 [append scmp-s #"^(1F600)" + random 25]
		scmp-e: sort/skip/all/compare copy scmp-s 2 func [a b][a < b]
		sort/stable/skip/all/compare scmp-s 2 func [a b][if zero? (scmp-n: scmp-n + 1) % 50 [recycle] a < b]
		--assert scmp-e = scmp-s

	--test-- "sort-cmp-3"								;-- one record
		--assert [1] = sort/stable/compare [1] func [a b][a < b]
		--assert [2 1] = sort/stable/skip/all/compare [2 1] 2 func [a b][a/1 < b/1]

	--test-- "sort-cmp-4"								;-- records of 2^20 elements and more
		scmp-s: make string! 2097154
		append/dup scmp-s #"b" 1048577
		append/dup scmp-s #"a" 1048577
		scmp-n: none
		sort/skip/all/compare scmp-s 1048577 func [a b][unless scmp-n [scmp-n: length? a] (first a) < (first b)]
		--assert 1048577 = scmp-n
		--assert #"a" = first scmp-s

	--test-- "sort-stable-1"							;-- elements of 1, 2 or 6 bytes
		sst-s: make string! 99
		loop 99 [append sst-s #"a" + random 25]
		--assert (sort copy sst-s) = sort/stable copy sst-s
		sst-s: make string! 99
		loop 99 [append sst-s #"^(3A0)" + random 25]
		--assert (sort copy sst-s) = sort/stable copy sst-s
		--assert (sort/skip/all copy sst-s 3) = sort/stable/skip/all copy sst-s 3
		sst-b: make binary! 99
		loop 99 [append sst-b random 64]
		--assert (sort copy sst-b) = sort/stable copy sst-b

	--test-- "sort-stable-2"							;-- equal keys keep their order
		sst-s: copy ""
		sst-e: copy ""
		sst-z: copy ""
		repeat i 60 [
			sst-r: rejoin [pick "ab" even? i #"0" + (i % 10)]
			append sst-s sst-r
			append either even? i [sst-e][sst-z] sst-r
		]
		--assert (append sst-e sst-z) = sort/stable/skip/compare sst-s 2 1

	--test-- "sort-stable-3"							;-- /case keeps it stable
		random/seed 6
		sst-b: collect [repeat i 300 [keep reduce [pick "aAbB" random 4 #"0" + (i % 10)]]]
		sst-s: rejoin sst-b
		--assert (rejoin sort/stable/case/skip copy sst-b 2) = sort/stable/case/skip sst-s 2
		sst-b: collect [repeat i 300 [keep reduce [random 4 i]]]
		sst-v: make vector! compose/only [integer! 32 (sst-b)]
		--assert (sort/stable/skip copy sst-b 2) = to block! sort/stable/case/skip sst-v 2

===end-group===

===start-group=== "path access"	

	--test-- "path-blk-1 : issue #939"
		pb1-b: [#"x" #"y"]
		--assert #"y" = pb1-b/(#"x")
		
	--test-- "path-blk-2"
		pb2-b: [#"x" #"y"]
		pb2-c: #"x"
		--assert #"y" = pb2-b/:pb2-c

	--test-- "path-hash-1 issue #3720"
		ph1-h: make hash! [a: 1]
		ph1-h/a: 2
		--assert 2 = ph1-h/a

	--test-- "path-str-1"
		pb1-s: "xy"
		--assert #"y" = pb1-s/(#"x")
		
	--test-- "path-str-2"
		ps2-s: "xy"
		ps2-c: #"x"
		--assert #"y" = ps2-s/:ps2-c
	
	--test-- "path-str-3"
		ps3-s: "xy"
		ps3-ss: "x"
		--assert #"y" = ps3-s/:ps3-ss
		
===end-group===

===start-group=== "set operations"	

	--test-- "set-op-blk"
		a: [1 3 2 4]
		b: [3 4 5 4 6]
		--assert [3 4 5 6]		= unique b
		--assert [1 3 2 4 5 6]	= union a b
		--assert [3 4]			= intersect a b
		--assert [1 2 5 6]		= difference a b
		--assert [1 2]			= exclude a b
		--assert [5 6]			= exclude b a

	--test-- "set-op-blk-2"
		a: [[1] [2] [3] [4] [5]]
		b: [[3] [4] [5] [6] [7]]
		--assert [[3] [4] [5]] = intersect a b
		--assert [[1] [2] [3] [4] [5] [6] [7]] = union a b
		--assert [[1] [2] [3]]= unique [[1] [2] [1] [2] [3]]
		--assert [[1] [2] [6] [7]] = difference a b
		--assert [[1] [2]] = exclude a b
		--assert [[6] [7]] = exclude b a

	--test-- "set-op-hash"
		a: make hash! [5 6 7 8]
		b: skip a 2
		--assert (make hash! [7 8])		= unique b
		--assert (make hash! [5 6 7 8])	= unique a
		--assert (make hash! [5 6 7 8])	= union a b
		--assert (make hash! [7 8])		= intersect a b
		--assert (make hash! [7 8])		= intersect b a
		--assert (make hash! [5 6])		= difference a b
		--assert (make hash! [5 6])		= difference b a
		--assert (make hash! [5 6])		= exclude a b
		--assert (make hash! [])		= exclude b a

	--test-- "set-op-str"
		a: "CBAD"
		b: "EDCCF"
		--assert "EDCF"		= unique b
		--assert "CBADEF"	= union a b
		--assert "CD"		= intersect a b
		--assert "BAEF"		= difference a b
		--assert "BA"		= exclude a b
		--assert "EF"		= exclude b a

	--test-- "set-op-bitset"
		a: make bitset! [1 2 3 4]
		b: make bitset! [4 5 23]
		--assert "make bitset! #{7C0001}" = mold union a b
		--assert "make bitset! #{080000}" = mold intersect a b
		--assert "make bitset! #{740001}" = mold difference a b
		--assert "make bitset! #{700000}" = mold exclude a b
		--assert "make bitset! #{040001}" = mold exclude b a

	--test-- "series-union-1"
		su1-a: ["a" "A" "b" "B"]
		su1-b: ["b" "B" "e" "E"]
		--assert ["a" "b" "e"] = sort union su1-a su1-b
		
	--test-- "series-union-2"
		su2-a: ["a" "A" "b" "B"]
		su2-b: ["b" "B" "e" "E"]
		--assert ["a""A" "b" "B" "e" "E"] = sort union/case su2-a su2-b

	--test-- "series-union-3"
		su3-a: ["a" "A" "b" "B"]
		su3-b: ["b" "B" "e" "E"]
		su3-c: union/skip su3-a su3-b 2
		--assert ["a" "A" "b" "B" "e" "E"] = sort/skip su3-c 2

	--test-- "mix-block-hash-1 issue #5344"
		mix-1: union make hash! [1 2] [2 3]
		--assert mix-1 = make hash! [1 2 3]

	--test-- "mix-block-hash-2 issue #5344"
		mix-2: union [1 2] make hash! [2 3]
		--assert mix-2 = make hash! [1 2 3]
===end-group===

===start-group=== "change"
	--test-- "change-blk-1"
		blk: [1 2 3]
		blk1: change blk 6
		--assert [2 3] = blk1
		--assert 6 = first blk
	--test-- "change-blk-2"
		blk2: change blk1 [a b]
		--assert empty? blk2
		--assert 'a = first blk1
	--test-- "change-blk-3"
		blk3: change blk1 [9 8 7 6 5 4 3]
		--assert empty? blk3
		--assert 8 = length? blk

	--test-- "change-str-1"
		str: "abcde"
		str1: change str 30
		--assert "cde" = str1
		--assert #"3" = first str
	--test-- "change-str-2"
		str2: change str1 "123"
		--assert empty? str2
		--assert #"1" = first str1
	--test-- "change-str-3"
		str3: change str1 "abcdef"
		--assert empty? str3
		--assert 8 = length? str
	--test-- "change-str-4"
		str4: change str "^(2710)"
		--assert "0abcdef" = str4
		--assert #"^(2710)" = first str
		--assert 8 = length? str
	--test-- "change-str-5"
		str4: change str #"变"
		--assert "0abcdef" = str4
		--assert #"变" = first str
		--assert 8 = length? str
	--test-- "change-str-6"
		str: change "1234" [a b]
		--assert "34" = str
		--assert "ab34" = head str
	--test-- "change-str-7"
		str: "我ab/cd"
		--assert "-cd" = back change/part skip str 3 "-" skip str 4

	--test-- "change-bin-1"
		bin: #{12345678}
		bin1: change bin 30
		--assert #{345678} = bin1
		--assert 30 = first bin
	--test-- "change-bin-2"
		bin2: change bin1 "123"
		--assert empty? bin2
		--assert 49 = first bin1
	--test-- "change-bin-3"
		bin2: change bin1 #{ABCD}
		--assert #{33} = bin2
		--assert #{ABCD33} = bin1
	--test-- "change-bin-4"
		bin4: change bin #"^(2710)"
		--assert #{33} = bin4
		--assert #{E29C9033} = bin
	--test-- "change-bin-5"
		bin: change bin [a b]
		--assert #{9033} = bin
		--assert #{61629033} = head bin

	--test-- "change-vec-1"
		vec: make vector! [1 2 3 4]
		vec2: change vec 30
		--assert vec2 = make vector! [2 3 4]
		--assert 30 = first vec
	--test-- "change-vec-2"
		vec3: change vec2 [31 32 33]
		--assert empty? vec3
		--assert vec = make vector! [30 31 32 33]
	--test-- "change-vec-3"
		vec4: change vec3 [34 35 36 37]
		--assert empty? vec4
		--assert 8 = length? vec

	--test-- "change-hash-1"
		hs: make hash! [a b c 1 2 3]
		hs2: change hs [x y z]
		--assert 'y = select hs 'x
		--assert 3  = select hs 2
	--test-- "change-hash-2"
		change hs2 [a b c d e f]
		--assert 'y = select hs 'x
		--assert 'f  = select hs 'e
===end-group===

===start-group=== "change/only"

	--test-- "change/only-blk-1"
		blk: [1 2 3 4]
		blk1: change/only blk [a b]
		--assert [2 3 4] = blk1
		--assert [[a b] 2 3 4] = blk
	
	--test-- "change/only-str-1"
		str: "1234"
		str1: change/only str [a b]
		--assert "34" = str1
		--assert "ab34" = str

	--test-- "change/only-bin-1"
		bin: #{1234}
		bin1: change/only bin [a b]
		--assert empty? bin1
		--assert #{6162} = bin

	--test-- "change/only-vec-1"
		vec: make vector! [1.0 2.0 3.0 4.0]
		vec1: change/only vec [11.0 12.0]
		--assert vec1 = make vector! [3.0 4.0]
		--assert 11.0 = first vec
===end-group===

===start-group=== "change/dup"

	--test-- "change/dup-blk-1"
		blk: [1 2 3 4]
		blk1: change/dup blk #"o" 3
		--assert [4] = blk1
		--assert [#"o" #"o" #"o" 4] = blk
	
	--test-- "change/dup-blk-2"
		blk2: change/dup blk1 'a 0
		--assert blk2 = blk1
		blk3: change/dup blk1 'b -1
		--assert blk3 = blk1
	
	--test-- "change/dup-blk-3"
		blk3: change/dup blk [a b] 4
		--assert 8 = length? blk
		--assert 'b = last blk
		--assert empty? blk3
	
	--test-- "change/dup-str-1"
		str: "1234"
		str1: change/dup str #"x" 3
		--assert "4" = str1
		--assert "xxx4" = str

	--test-- "change/dup-str-2"
		str2: change/dup str "ab" 4
		--assert 8 = length? str
		--assert #"b" = last str
		--assert empty? str2

	--test-- "change/dup-bin-1"
		bin: #{12345678}
		bin1: change/dup bin #"x" 3
		--assert #{78} = bin1
		--assert #{78787878} = bin

	--test-- "change/dup-bin-2"
		bin2: change/dup bin #{ABCD} 4
		--assert 8 = length? bin
		--assert 205 = last bin
		--assert empty? bin2

	--test-- "change/dup-vec-1"
		vec: make vector! [1 2 3 4]
		vec1: change/dup vec 5 3
		--assert vec1 = make vector! [4]
		--assert vec = make vector! [5 5 5 4]

	--test-- "change/dup-hash-1"
		hs: make hash! [a b c 1 2 3]
		change/dup hs [x y] 2
		--assert 'y = select hs 'x
		--assert 3  = select hs 2
===end-group===

===start-group=== "change/part"

	--test-- "change/part-blk-1"
		blk: [1 2 3 4]
		blk1: change/part blk #"o" 3
		--assert [4] = blk1
		--assert [#"o" 4] = blk
	
	--test-- "change/part-blk-2"
		blk2: change/part blk [a b c] 1
		--assert [4] = blk2
		--assert [a b c 4] = blk

	--test-- "change/part-blk-3"
		val: first blk2
		blk3: change/part blk2 [z] -2
		--assert val = first blk3
		--assert [a z 4] = blk

	--test-- "change/part-blk-4"
		val: first blk
		blk3: change/part blk [x y] 0
		--assert val = first blk3
		--assert 5 = length? blk
		--assert 'x = first blk

	--test-- "change/part-str-1"
		str: "1234"
		str1: change/part str #"x" 3
		--assert "4" = str1
		--assert "x4" = str

	--test-- "change/part-str-2"
		str2: change/part str "abc" 1
		--assert "abc4" = str
		--assert "4" = str2

	--test-- "change/part-str-3"
		val: first str2
		str3: change/part str2 #"z" -2
		--assert val = first str3
		--assert "az4" = str

	--test-- "change/part-str-4"
		val: first str
		str3: change/part str [x y] 0
		--assert val = first str3
		--assert 5 = length? str
		--assert #"x" = first str

	--test-- "change/part-bin-1"
		bin: #{12345678}
		bin1: change/part bin #"x" 3
		--assert #{78} = bin1
		--assert #{7878} = bin

	--test-- "change/part-bin-2"
		bin2: change/part bin "abc" 1
		--assert #{78} = bin2 
		--assert #{61626378} = bin

	--test-- "change/part-bin-3"
		val: first bin2
		bin3: change/part bin2 #"z" -2
		--assert val = first bin3
		--assert #{617A78} = bin

	--test-- "change/part-bin-4"
		val: first bin
		bin3: change/part bin [x y] 0
		--assert val = first bin3
		--assert 5 = length? bin
		--assert 120 = first bin
	;--test-- "change/part-vec-1"

	--test-- "change/part-hash-1"
		hs: make hash! [a b c 1 2 3]
		change/part hs [x y] 4
		--assert 'y = select hs 'x
		--assert 3  = select hs 2
	--test-- "change/part-hash-2"
		change/part hs [n m o p] 1
		--assert none = select hs 'x
		--assert 'y = select hs 'p
		--assert 3  = select hs 2
===end-group===

===start-group=== "copy"
	--test-- "copy-1"
		c1-a: ["a" "b" "c"]
		c1-b: copy c1-a
		--assert equal? c1-a c1-b
		--assert not same? c1-a c1-b
	--test-- "copy-2"
		c2-a: ["a" "b" "c"]
		c2-b: copy a
		c2-a: next c2-a
		--assert not equal? c2-a c2-b

	--test-- "copy-3"
		a: "12345678"
		b: skip a 6
		c: tail a
		d: skip a 2
		remove/part a 4
		--assert "5678" = a
		--assert empty? b
		--assert empty? copy b
		--assert empty? c
		--assert empty? copy c
		--assert "78" = d
		--assert "78" = copy d
		--assert "78" = copy/part d b
		--assert "78" = copy/part b d
		clear a
		--assert empty? d
		--assert empty? copy d
		--assert empty? copy/part d b

	--test-- "copy-4"
		a: "12345678"
		b: skip a 6
		--assert empty? copy/part a -4
		--assert "3456" = copy/part b -4
		--assert "123456" = copy/part b -10

  --test-- "copy-5"  --assert empty? copy/part "" 1x5
  --test-- "copy-6"  --assert empty? copy/part "" 1x-5
  --test-- "copy-7"  --assert empty? copy/part "" -1x5
  --test-- "copy-8"  --assert empty? copy/part "" -1x-5
  --test-- "copy-9"  --assert empty? copy/part "" -5x-1
  --test-- "copy-10" --assert empty? copy/part "hello new world" 10x7
  --test-- "copy-11" --assert empty? copy/part skip "hello new world" 10 -1x-5
  --test-- "copy-12" --assert empty? copy/part "hello" 0x0     ;-- index 0 <=> index 1
  --test-- "copy-13" --assert empty? copy/part "hello" 1x1
  --test-- "copy-14" --assert "h"      == copy/part "hello" 0x1  
  --test-- "copy-15" --assert "h"      == copy/part "hello" 1x2
  --test-- "copy-16" --assert "new"    == copy/part "hello new world" 7x10
  --test-- "copy-17" --assert "worl"   == copy/part skip "hello new world" 10 1x5
  --test-- "copy-18" --assert " world" == copy/part skip "hello new world" 10 -1x5
  --test-- "copy-19" --assert " new"   == copy/part skip "hello new world" 10 -5x-1

  --test-- "copy-20" --assert empty? copy/part [] 1x5
  --test-- "copy-21" --assert empty? copy/part [] 1x-5
  --test-- "copy-22" --assert empty? copy/part [] -1x5
  --test-- "copy-23" --assert empty? copy/part [] -1x-5
  --test-- "copy-24" --assert empty? copy/part [] -5x-1
  --test-- "copy-25" --assert empty? copy/part [a b c d e f g h i j] 5x4
  --test-- "copy-26" --assert empty? copy/part skip [a b c d e f g h i j] 5 -1x-5
  --test-- "copy-27" --assert empty? copy/part [a b c d e] 0x0     ;-- index 0 <=> index 1
  --test-- "copy-28" --assert empty? copy/part [a b c d e] 1x1
  --test-- "copy-29" --assert [a]       == copy/part [a b c d e] 0x1
  --test-- "copy-30" --assert [a]       == copy/part [a b c d e] 1x2
  --test-- "copy-31" --assert [c d]     == copy/part [a b c d e f g h i j] 3x5
  --test-- "copy-32" --assert [e f g h] == copy/part skip [a b c d e f g h i j] 4 1x5
  --test-- "copy-33" --assert [d e f g h i]  == copy/part skip [a b c d e f g h i j] 4 -1x5
  --test-- "copy-34" --assert [d e f g] == copy/part skip [a b c d e f g h i j] 8 -5x-1

	--test-- "copy-35"									;-- hash! nested in a block
		cp35-h: make hash! [a 1 b 2]
		cp35-b: copy/deep reduce [cp35-h]
		--assert not same? cp35-h cp35-b/1
		--assert 2 = select cp35-b/1 'b

	--test-- "copy-36"									;-- cycle below the top level
		cp36-b: [x]
		append/only cp36-b cp36-b
		cp36-e: try [copy/deep reduce [cp36-b]]
		--assert error? cp36-e
		--assert cp36-e/id = 'no-cycle

	--test-- "copy-37"									;-- hash! index after a partial copy
		cp37-h: make hash! [a 1 b 2 c 3 d 4]
		cp37-c: copy skip cp37-h 2
		--assert 2 = select cp37-c 'b
		--assert 3 = select cp37-c 'c
		--assert none? find cp37-c 'a
		cp37-c: copy/part cp37-h 4
		--assert 2 = select cp37-c 'b
		--assert none? select cp37-c 'c
		cp37-c: make hash! skip cp37-h 4
		--assert 3 = select cp37-c 'c
		--assert none? find cp37-c 'b

	--test-- "copy-38"									;-- hash! index after copy/deep (blocks are hashed by identity)
		cp38-h: make hash! []
		repeat cp38-i 32 [append cp38-h reduce [reduce [cp38-i] cp38-i]]
		cp38-c: copy/deep cp38-h
		--assert not same? first cp38-h first cp38-c
		cp38-n: 0
		foreach [cp38-k cp38-v] cp38-c [if cp38-v = select/only/same cp38-c cp38-k [cp38-n: cp38-n + 1]]
		--assert 32 = cp38-n

	--test-- "copy-39"									;-- hash! holding itself
		cp39-h: make hash! [a 1]
		append/only cp39-h cp39-h
		cp39-e: try [copy/deep reduce [cp39-h]]
		--assert error? cp39-e
		--assert cp39-e/id = 'no-cycle

===end-group===

===start-group=== "copy/types"

	--test-- "copy-types-1"								;-- one level
		cpt1-b: reduce ['a "s" reduce ['b "t"]]
		cpt1-c: copy/types cpt1-b string!
		--assert cpt1-b = cpt1-c
		--assert not same? cpt1-b/2 cpt1-c/2
		--assert same? cpt1-b/3 cpt1-c/3

	--test-- "copy-types-2"
		cpt2-b: reduce ['a "s" reduce ['b "t"]]
		cpt2-c: copy/types cpt2-b block!
		--assert not same? cpt2-b/3 cpt2-c/3
		--assert same? cpt2-b/3/2 cpt2-c/3/2
		--assert same? cpt2-b/2 cpt2-c/2

	--test-- "copy-types-3"								;-- /deep only visits copied values
		cpt3-b: reduce [reduce [reduce ["x"]]]
		cpt3-c: copy/deep/types cpt3-b block!
		--assert not same? cpt3-b/1 cpt3-c/1
		--assert not same? cpt3-b/1/1 cpt3-c/1/1
		--assert same? cpt3-b/1/1/1 cpt3-c/1/1/1
		cpt3-c: copy/deep/types cpt3-b string!
		--assert same? cpt3-b/1 cpt3-c/1

	--test-- "copy-types-4"								;-- typeset!
		cpt4-b: reduce [%f.txt http://x.y <t> "s" reduce ['q "r"]]
		cpt4-c: copy/deep/types cpt4-b any-string!
		--assert cpt4-b = cpt4-c
		--assert not same? cpt4-b/1 cpt4-c/1
		--assert not same? cpt4-b/2 cpt4-c/2
		--assert not same? cpt4-b/3 cpt4-c/3
		--assert not same? cpt4-b/4 cpt4-c/4
		--assert same? cpt4-b/5 cpt4-c/5

	--test-- "copy-types-5"								;-- series! as /deep
		cpt5-b: reduce ["s" reduce ["t" reduce [#{01}]] make vector! [1 2]]
		cpt5-c: copy/deep/types cpt5-b series!
		--assert cpt5-b = cpt5-c
		--assert not same? cpt5-b/1 cpt5-c/1
		--assert not same? cpt5-b/2/1 cpt5-c/2/1
		--assert not same? cpt5-b/2/2/1 cpt5-c/2/2/1
		--assert not same? cpt5-b/3 cpt5-c/3

	--test-- "copy-types-6"								;-- non-copyable types are ignored
		cpt6-b: reduce [1 'a "s" reduce ["t"]]
		cpt6-c: copy/types cpt6-b integer!
		--assert cpt6-b = cpt6-c
		--assert same? cpt6-b/3 cpt6-c/3
		cpt6-c: copy/deep/types cpt6-b any-type!
		--assert cpt6-b = cpt6-c
		--assert not same? cpt6-b/4/1 cpt6-c/4/1

	--test-- "copy-types-7"								;-- object!
		cpt7-o: make object! [s: "s" sub: make object! [t: "t"]]
		cpt7-b: reduce [cpt7-o]
		cpt7-c: copy/types cpt7-b object!
		--assert not same? cpt7-o cpt7-c/1
		--assert same? cpt7-o/s cpt7-c/1/s
		--assert same? cpt7-o/sub cpt7-c/1/sub
		cpt7-c/1/s: "new"
		--assert "s" = cpt7-o/s
		cpt7-c: copy/deep/types cpt7-b union series! make typeset! [object!]
		--assert not same? cpt7-o/sub cpt7-c/1/sub
		--assert not same? cpt7-o/sub/t cpt7-c/1/sub/t

	--test-- "copy-types-8"								;-- map!
		cpt8-m: #[k: "v" n: #[z: "w"]]
		cpt8-c: copy/types reduce [cpt8-m] map!
		--assert not same? cpt8-m cpt8-c/1
		--assert "v" = select cpt8-c/1 'k
		--assert same? cpt8-m/k cpt8-c/1/k
		put cpt8-c/1 'extra 1
		--assert none? select cpt8-m 'extra
		cpt8-c: copy/deep/types reduce [cpt8-m] union series! make typeset! [map!]
		--assert not same? cpt8-m/n cpt8-c/1/n
		--assert not same? cpt8-m/n/z cpt8-c/1/n/z

	--test-- "copy-types-9"								;-- hash!
		cpt9-h: make hash! [a "x" b 2]
		cpt9-c: copy/types reduce [cpt9-h] hash!
		--assert not same? cpt9-h cpt9-c/1
		--assert 2 = select cpt9-c/1 'b
		--assert same? cpt9-h/2 cpt9-c/1/2
		cpt9-c: copy/types cpt9-h string!
		--assert hash? cpt9-c
		--assert not same? cpt9-h/2 cpt9-c/2
		--assert 2 = select cpt9-c 'b

	--test-- "copy-types-10"							;-- bitset!
		cpt10-s: charset "ab"
		cpt10-c: copy/types reduce [cpt10-s] bitset!
		--assert not same? cpt10-s cpt10-c/1
		--assert cpt10-s = cpt10-c/1

	--test-- "copy-types-11"							;-- /part
		cpt11-b: reduce ["a" "b" "c"]
		cpt11-c: copy/part/types cpt11-b 2 string!
		--assert ["a" "b"] = cpt11-c
		--assert not same? cpt11-b/1 cpt11-c/1

	--test-- "copy-types-12"							;-- no nested values
		cpt12-s: "abc"
		cpt12-c: copy/types cpt12-s string!
		--assert "abc" = cpt12-c
		--assert not same? cpt12-s cpt12-c
		--assert #{01} = copy/deep/types #{01} binary!

	--test-- "copy-types-13"							;-- cycles
		cpt13-b: [x]
		append/only cpt13-b cpt13-b
		cpt13-e: try [copy/deep/types reduce [cpt13-b] block!]
		--assert error? cpt13-e
		--assert cpt13-e/id = 'no-cycle
		cpt13-o: make object! [p: none]
		cpt13-o/p: cpt13-o
		cpt13-e: try [copy/deep/types reduce [cpt13-o] object!]
		--assert error? cpt13-e
		--assert cpt13-e/id = 'no-cycle
		cpt13-m: #[]
		cpt13-m/self: cpt13-m
		cpt13-e: try [copy/deep/types reduce [cpt13-m] map!]
		--assert error? cpt13-e
		--assert cpt13-e/id = 'no-cycle
		--assert not error? try [copy/types reduce [cpt13-o] object!]

	--test-- "copy-types-14"							;-- invalid /types argument
		cpt14-e: try [copy/types [] 123]
		--assert error? cpt14-e
		--assert cpt14-e/id = 'expect-arg

	--test-- "copy-types-15"							;-- paths
		cpt15-p: to path! reduce ['a to paren! [1 2]]
		cpt15-c: copy/types cpt15-p paren!
		--assert cpt15-p = cpt15-c
		--assert not same? second cpt15-p second cpt15-c

	--test-- "copy-types-16"							;-- hash! index after copying map! values
		cpt16-h: make hash! []
		repeat cpt16-i 32 [append cpt16-h reduce [make map! reduce ['a cpt16-i] cpt16-i]]
		cpt16-c: copy/types cpt16-h map!
		--assert not same? first cpt16-h first cpt16-c
		cpt16-n: 0
		foreach [cpt16-k cpt16-v] cpt16-c [if cpt16-v = select cpt16-c cpt16-k [cpt16-n: cpt16-n + 1]]
		--assert 32 = cpt16-n

	--test-- "copy-types-17"							;-- hash! index after copying object! values
		cpt17-h: make hash! []
		repeat cpt17-i 32 [append cpt17-h reduce [make object! [a: 0] cpt17-i]]
		cpt17-c: copy/types cpt17-h object!
		--assert not same? first cpt17-h first cpt17-c
		cpt17-n: 0
		foreach [cpt17-k cpt17-v] cpt17-c [if cpt17-v = select/same cpt17-c cpt17-k [cpt17-n: cpt17-n + 1]]
		--assert 32 = cpt17-n

===end-group===

===start-group=== "random"

	--test-- "ser-random-1"
		res: random/only #{AA}
		--assert integer? res
		--assert 170 = res

	--test-- "ser-random-2"
		--assert 2 = random/only next [1 2]

	--test-- "ser-random-3"
		s: "1234567890"
		r: random copy s
		--assert s <> r
		summed: 0 foreach c r [summed: summed + c]
		--assert summed = 525

	--test-- "ser-random-4"
		s: "1234567890"
		r: random/secure copy s
		--assert s <> r
		summed: 0 foreach c r [summed: summed + c]
		--assert summed = 525

===end-group===


===start-group=== "poke"

	--test-- "hash-poke-1"
	h: make hash! [1 2 3 4 5]
	h/1: 10
	--assert h = find h 10
	poke h 2 20
	--assert (next h) = find h 20

===end-group===


===start-group=== "past-tail block series"

    code: [clear head s: tail copy [1 2 3 4]]
    idx: 5

    --test-- "pt-1" 
        do code
        --assert idx = index? s
    
    --test-- "pt-2"
        do code
        --assert 1 = length? append s 5
        --assert idx = index? s
    
    --test-- "pt-3"
        do code
        --assert 1 = length? head insert s 5
        --assert idx = index? s

    --test-- "pt-4"
       do code
       --assert 1 = length? head change s 5
       --assert idx = index? s
        
    --test-- "pt-5"
        do code
        --assert empty? to paren! s
        --assert idx = index? s

    --test-- "pt-6"
        do code
        --assert empty? copy s
        --assert idx = index? s
        
    --test-- "pt-7"
        do code
        --assert tail? at s 1
        --assert idx = index? s
        
    --test-- "pt-8"
        do code
        --assert tail? back s
        --assert idx = index? s

    --test-- "pt-9"
        do code
        --assert none? find s none
        --assert idx = index? s

    --test-- "pt-10"
        do code
        --assert tail? head s
        --assert idx = index? s

;    --test-- "pt-11"
;        do code
;        --assert tail? s
;        --assert idx = index? s

    --test-- "pt-12"
        do code
        --assert zero? length? s
        --assert idx = index? s

    --test-- "pt-13"
        do code
        next s
        --assert idx = index? s

    --test-- "pt-14"
        do code
        --assert none? pick s 1
        --assert idx = index? s

    --test-- "pt-15"
        do code
        --assert tail? skip s 1
        --assert idx = index? s

    --test-- "pt-16"
        do code
        --assert none? select s none
        --assert idx = index? s

    --test-- "pt-17"
        do code
        --assert tail? tail s
        --assert idx = index? s

    --test-- "pt-18"
        do code
        --assert tail? s
        --assert idx = index? s

    --test-- "pt-19"
        do code
        clear s
        --assert idx = index? s

    --test-- "pt-20"
        do code
        move s s
        --assert idx = index? s

    --test-- "pt-21"
        do code
        try [poke s 1 1]
        --assert idx = index? s

    --test-- "pt-22"
        do code
        put s 'a 1
        --assert 2 = length? head s
        --assert idx = index? s

    --test-- "pt-23"
        do code
        random s
        --assert idx = index? s

    --test-- "pt-24"
        do code
        --assert empty? reverse s
        --assert idx = index? s

    --test-- "pt-25"
        do code
        --assert empty? sort s
        --assert idx = index? s

    --test-- "pt-26"
        do code
        --assert empty? swap s s
        --assert idx = index? s

    --test-- "pt-27"
        do code
        --assert none? take s
        --assert idx = index? s
        
    --test-- "pt-28"
        do code
        --assert empty? remove s
        --assert idx = index? s

    --test-- "pt-29"
        do code
        --assert empty? trim s
        --assert idx = index? s

    --test-- "pt-30"
        do code
        --assert empty? make s s
        --assert idx = index? s

    --test-- "pt-31"
        do code
        --assert "" == form s
        --assert idx = index? s

    --test-- "pt-32"
        do code
        --assert "[]" == mold s
        --assert idx = index? s

    --test-- "pt-33"
        do code
        --assert empty? unique s
        --assert idx = index? s

    --test-- "pt-34"
        do code
        --assert parse s s
        --assert idx = index? s

   --test-- "pt-34.1"
        do code
        --assert parse s reduce [s 'any reduce [s]]
        --assert idx = index? s

    --test-- "pt-35"
        do code
        try reduce ['while s s]
        --assert idx = index? s
    
    --test-- "pt-36"
        do code
        any s
        --assert idx = index? s

    --test-- "pt-37"
        do code
        all s
        --assert idx = index? s

    --test-- "pt-38"
        do code
        do reduce ['if true s]
        --assert idx = index? s

    --test-- "pt-38.1"
        do code
        do reduce ['unless false s]
        --assert idx = index? s

    --test-- "pt-39"
        do code
        do reduce ['either true s s]
        --assert idx = index? s

    --test-- "pt-40"
        do code
        set [a b] s
        --assert none? :a
        --assert none? :b
        --assert idx = index? s

    --test-- "pt-41"
        do code
        do reduce ['case s]
        --assert idx = index? s

    --test-- "pt-42"
        do code
        try s
        --assert idx = index? s

    --test-- "pt-43"
        do code
        do s
        --assert idx = index? s

    --test-- "pt-44"
        do code
        try s
        --assert idx = index? s

    --test-- "pt-45"
        do code
        catch s
        --assert idx = index? s

    --test-- "pt-46"
        do code
        do reduce ['loop 1 s]
        --assert idx = index? s

    --test-- "pt-47"
        do code
        do reduce ['repeat 'w 1 s]
        --assert idx = index? s

    --test-- "pt-48"
        do code
        do reduce ['foreach 'w [1] s]
        --assert idx = index? s

    --test-- "pt-49"
        do code
        do reduce ['remove-each 'w [1] s]
        --assert idx = index? s

    --test-- "pt-50"
        do code
        f-pt50: func s s
        do [--assert unset? f-pt50]                 ;-- not compilation compatible pattern
        --assert idx = index? s

    --test-- "pt-51"
        do code
        f-pt51: function s s
        do [--assert unset? f-pt51]                 ;-- not compilation compatible pattern
        --assert idx = index? s

    --test-- "pt-52"
        do code
        f-pt52: has s s
        do [--assert unset? f-pt52]                 ;-- not compilation compatible pattern
        --assert idx = index? s

    --test-- "pt-53"
        do code
        f-pt53: does s
        do [--assert unset? f-pt53]                 ;-- not compilation compatible pattern
        --assert idx = index? s

    --test-- "pt-54"
        do code
        switch 1 s
        --assert idx = index? s

    --test-- "pt-55"
        do code
        --assert unset? do s
        --assert idx = index? s

    --test-- "pt-56"
        do code
        --assert [] == reduce s
        --assert idx = index? s

    --test-- "pt-57"
        do code
        --assert [] == compose s
        --assert idx = index? s

    --test-- "pt-58"
        do code
        print s
        --assert idx = index? s

    --test-- "pt-59"
        do code
        --assert same? s s
        --assert idx = index? s

    --test-- "pt-59.1"
        do code
        --assert s = s
        --assert idx = index? s

    --test-- "pt-59.2"
        do code
        --assert s == s
        --assert idx = index? s

    --test-- "pt-60"
        do code
        --assert [] == bind s 's
        --assert idx = index? s
        
    --test-- "pt-61"
        do code
        --assert [] == union s s
        --assert idx = index? s

    --test-- "pt-62"
        do code
        --assert [] == intersect s s
        --assert idx = index? s

    --test-- "pt-63"
        do code
        --assert [] == difference s s
        --assert idx = index? s

    --test-- "pt-64"
        do code
        --assert [] == exclude s s
        --assert idx = index? s

;    --test-- "pt-65"
;        do code
;        --assert [] == max s s
;        --assert idx = index? s

;    --test-- "pt-66"
;        do code
;        --assert [] == min s s
;        --assert idx = index? s

    --test-- "pt-67"
        do code
        --assert (object []) == construct s
        --assert idx = index? s

    --test-- "pt-68"
        do code
        new-line s yes
        --assert idx = index? s

    --test-- "pt-69"
        do code
        new-line/all s yes
        --assert idx = index? s

    --test-- "pt-70"
        do code
        --assert none? apply 'reduce s
        --assert idx = index? s

    --test-- "pt-71"
        do code
        --assert object? make object! s
        --assert idx = index? s

    --test-- "pt-72"
        do code
        --assert block? make block! s
        --assert idx = index? s

    --test-- "pt-73"
        do code
        --assert hash? make hash! s
        --assert idx = index? s

    --test-- "pt-74"
        do code
        --assert paren? make paren! s
        --assert idx = index? s

    --test-- "pt-75"
        do code
        --assert path? make path! s
        --assert idx = index? s

    --test-- "pt-76"
        do code
        --assert typeset? make typeset! s
        --assert idx = index? s

    --test-- "pt-77"
        do code
        --assert vector? make vector! s
        --assert idx = index? s

    --test-- "pt-78"
        do code
        --assert map? make map! s
        --assert idx = index? s

===end-group===

===start-group=== "past-tail string series"

    code: [clear head s: tail copy "1234"]

    --test-- "pt-101"   
        do code
        --assert idx = index? s
    
    --test-- "pt-102"
        do code
        --assert 1 = length? append s 5
        --assert idx = index? s
    
    --test-- "pt-103"
        do code
        --assert 1 = length? head insert s 5
        --assert idx = index? s

    --test-- "pt-104"
        do code
        --assert 1 = length? head change s 5
        --assert idx = index? s
        
    --test-- "pt-105"
        do code
        --assert empty? to binary! s
        --assert idx = index? s

    --test-- "pt-106"
        do code
        --assert empty? copy s
        --assert idx = index? s
        
    --test-- "pt-107"
        do code
        --assert tail? at s 1
        --assert idx = index? s
        
    --test-- "pt-108"
        do code
        --assert tail? back s
        --assert idx = index? s

    --test-- "pt-109"
        do code
        --assert none? find s #"A"
        --assert idx = index? s

    --test-- "pt-110"
        do code
        --assert tail? head s
        --assert idx = index? s

;    --test-- "pt-111"
;        do code
;        --assert head? s
;        --assert idx = index? s

    --test-- "pt-112"
        do code
        --assert zero? length? s
        --assert idx = index? s

    --test-- "pt-113"
        do code
        --assert tail? next s
        --assert idx = index? s

    --test-- "pt-114"
        do code
        --assert none? pick s 1
        --assert idx = index? s

    --test-- "pt-115"
        do code
        --assert tail? skip s 1
        --assert idx = index? s

    --test-- "pt-116"
        do code
        --assert none? select s none
        --assert idx = index? s

    --test-- "pt-117"
        do code
        --assert tail? tail s
        --assert idx = index? s

    --test-- "pt-118"
        do code
        --assert tail? s
        --assert idx = index? s

    --test-- "pt-119"
        do code
        --assert tail? clear s
        --assert idx = index? s

    --test-- "pt-120"
        do code
        --assert tail? move s s
        --assert idx = index? s

    --test-- "pt-121"
        do code
        try [poke s 1 1]
        --assert idx = index? s

;    --test-- "pt-122"
;        do code
;        put s #"a" 1
;        --assert 2 = length? head s
;        --assert idx = index? s

    --test-- "pt-123"
        do code
        --assert tail? random s
        --assert idx = index? s

    --test-- "pt-124"
        do code
        --assert tail? reverse s
        --assert idx = index? s

    --test-- "pt-125"
        do code
        --assert tail? sort s
        --assert idx = index? s

    --test-- "pt-126"
        do code
        --assert tail? swap s s
        --assert idx = index? s

    --test-- "pt-127"
        do code
        --assert none? take s                           ;-- just test that's not crashing
        --assert idx = index? s
        
    --test-- "pt-128"
        do code
        --assert tail? remove s
        --assert idx = index? s

    --test-- "pt-129"
        do code
        --assert tail? trim s
        --assert idx = index? s

    --test-- "pt-130"
        do code
        --assert tail? make s s
        --assert idx = index? s

    --test-- "pt-131"
        do code
        --assert "" == form s
        --assert idx = index? s
        
    --test-- "pt-132"
        do code
        --assert {""} == mold s
        --assert idx = index? s
        
    --test-- "pt-133"
        do code
        --assert tail? unique s
        --assert idx = index? s

    --test-- "pt-134"
        do code
        --assert parse s [any skip]
        --assert idx = index? s
        
    --test-- "pt-158"
        do code
        print s
        --assert idx = index? s
        
    --test-- "pt-159"
        do code
        --assert same? s s
        --assert idx = index? s
        
    --test-- "pt-159.1"
        do code
        --assert s = s
        --assert idx = index? s
        
    --test-- "pt-159.2"
        do code
        --assert s == s
        --assert idx = index? s
        
    --test-- "pt-161"
        do code
        --assert "" == union s s
        --assert idx = index? s
        
    --test-- "pt-162"
        do code
        --assert "" == intersect s s
        --assert idx = index? s
        
    --test-- "pt-163"
        do code
        --assert "" == difference s s
        --assert idx = index? s
        
    --test-- "pt-164"
        do code
        --assert "" == exclude s s
        --assert idx = index? s
        
;    --test-- "pt-165"
;        do code
;        --assert "" == max s s
;        --assert idx = index? s
        
;    --test-- "pt-166"
;        do code
;        --assert "" == min s s
;        --assert idx = index? s
        
    --test-- "pt-167"
        do code
        --assert [] == load s
        --assert idx = index? s
        
    --test-- "pt-168"
        do code
        --assert "" == uppercase s
        --assert idx = index? s
        
    --test-- "pt-169"
        do code
        --assert "" == lowercase s
        --assert idx = index? s
        
    --test-- "pt-170"
        do code
        --assert binary? checksum s 'MD5
        --assert idx = index? s
        
===end-group===

===start-group=== "past-tail binary series"

    code: [clear head s: tail copy #{01020304}]

    --test-- "pt-201"   
        do code
        --assert idx = index? s
    
    --test-- "pt-202"
        do code
        --assert 1 = length? append s 5
        --assert idx = index? s
    
    --test-- "pt-203"
        do code
        --assert 1 = length? head insert s 5
        --assert idx = index? s


    --test-- "pt-204"
        do code
        --assert 1 = length? head change s 5
        --assert idx = index? s
        
    --test-- "pt-205"
        do code
        --assert empty? to string! s
        --assert idx = index? s

    --test-- "pt-206"
        do code
        --assert empty? copy s
        --assert idx = index? s
        
    --test-- "pt-207"
        do code
        --assert tail? at s 1
        --assert idx = index? s
        
    --test-- "pt-208"
        do code
        --assert tail? back s
        --assert idx = index? s

    --test-- "pt-209"
        do code
        --assert none? find s 1
        --assert idx = index? s

    --test-- "pt-210"
        do code
        --assert tail? head s
        --assert idx = index? s

;    --test-- "pt-211"
;        do code
;        --assert head? s
;        --assert idx = index? s

    --test-- "pt-212"
        do code
        --assert zero? length? s
        --assert idx = index? s

    --test-- "pt-213"
        do code
        --assert tail? next s
        --assert idx = index? s

    --test-- "pt-214"
        do code
        --assert none? pick s 1
        --assert idx = index? s

    --test-- "pt-215"
        do code
        --assert tail? skip s 1
        --assert idx = index? s

    --test-- "pt-216"
        do code
        --assert none? select s none
        --assert idx = index? s

    --test-- "pt-217"
        do code
        --assert tail? tail s
        --assert idx = index? s

    --test-- "pt-218"
        do code
        --assert tail? s
        --assert idx = index? s

    --test-- "pt-219"
        do code
        --assert tail? clear s
        --assert idx = index? s

    --test-- "pt-220"
        do code
        --assert tail? move s s
        --assert idx = index? s

    --test-- "pt-221"
        do code
        try [poke s 1 1]                                ;-- just test that's not crashing

;    --test-- "pt-222"
;        do code
;        put s 2 1                                       ;-- just test that's not crashing

    --test-- "pt-223"
        do code
        --assert tail? random s
        --assert idx = index? s

    --test-- "pt-224"
        do code
        --assert tail? reverse s
        --assert idx = index? s

    --test-- "pt-225"
        do code
        --assert tail? sort s
        --assert idx = index? s

    --test-- "pt-226"
        do code
        --assert tail? swap s s
        --assert idx = index? s

    --test-- "pt-227"
        do code
        --assert none? take s                           ;-- just test that's not crashing
        --assert idx = index? s
        
    --test-- "pt-228"
        do code
        --assert tail? remove s
        --assert idx = index? s

    --test-- "pt-229"
        do code
        --assert tail? trim s
        --assert idx = index? s

    --test-- "pt-230"
        do code
        --assert tail? make s s
        --assert idx = index? s

    --test-- "pt-231"
        do code
        --assert "#{}" == form s
        --assert idx = index? s
        
    --test-- "pt-232"
        do code
        --assert "#{}" == mold s
        --assert idx = index? s
        
    --test-- "pt-234"
        do code
        --assert parse s [any skip]
        --assert idx = index? s
        
    --test-- "pt-258"
        do code
        print s
        --assert idx = index? s

    --test-- "pt-259"
        do code
        --assert same? s s
        --assert idx = index? s

    --test-- "pt-259.1"
        do code
        --assert s = s
        --assert idx = index? s

    --test-- "pt-259.2"
        do code
        --assert s == s
        --assert idx = index? s
        
;    --test-- "pt-265"
;        do code
;        --assert "" == max s s
;        --assert idx = index? s

;    --test-- "pt-266"
;        do code
;        --assert "" == min s s
;        --assert idx = index? s

===end-group===

===start-group=== "past-tail vector series"

    code: [clear head s: tail copy make vector! [1 2 3 4]]
    idx: 5

    --test-- "pt-301"   
        do code
        --assert idx = index? s
    
    --test-- "pt-302"
        do code
        --assert 1 = length? append s 5
        --assert idx = index? s
    
    --test-- "pt-303"
        do code
        --assert 1 = length? head insert s 5
        --assert idx = index? s

    --test-- "pt-304"
        do code
        --assert 1 = length? head change s 5
        --assert idx = index? s
        
    --test-- "pt-305"
        do code
        --assert empty? to string! s
        --assert idx = index? s

    --test-- "pt-306"
        do code
        --assert empty? copy s
        --assert idx = index? s
        
    --test-- "pt-307"
        do code
        --assert tail? at s 1
        --assert idx = index? s
        
    --test-- "pt-308"
        do code
        --assert tail? back s
        --assert idx = index? s

    --test-- "pt-309"
        do code
        --assert none? find s 1
        --assert idx = index? s

    --test-- "pt-310"
        do code
        --assert tail? head s
        --assert idx = index? s

;    --test-- "pt-311"
;        do code
;        --assert head? s
;        --assert idx = index? s

    --test-- "pt-312"
        do code
        --assert zero? length? s
        --assert idx = index? s

    --test-- "pt-313"
        do code
        --assert tail? next s
        --assert idx = index? s

    --test-- "pt-314"
        do code
        --assert none? pick s 1
        --assert idx = index? s

    --test-- "pt-315"
        do code
        --assert tail? skip s 1
        --assert idx = index? s

    --test-- "pt-316"
        do code
        --assert none? select s none
        --assert idx = index? s

    --test-- "pt-317"
        do code
        --assert tail? tail s
        --assert idx = index? s

    --test-- "pt-318"
        do code
        --assert tail? s
        --assert idx = index? s

    --test-- "pt-319"
        do code
        --assert tail? clear s
        --assert idx = index? s

    --test-- "pt-320"
        do code
        --assert tail? move s s
        --assert idx = index? s

    --test-- "pt-321"
        do code
        try [poke s 1 1]
        --assert idx = index? s

;   --test-- "pt-322"
;        do code
;        put s 2 1
;		--assert idx = index? s

    --test-- "pt-323"
        do code
        --assert tail? random s
        --assert idx = index? s

    --test-- "pt-324"
        do code
        --assert tail? reverse s
        --assert idx = index? s

    --test-- "pt-325"
        do code
        --assert tail? sort s
        --assert idx = index? s

;    --test-- "pt-326"
;        do code
;        s: swap s s
;        --assert idx = index? s

    --test-- "pt-327"
        do code
        --assert none? take s
        --assert idx = index? s
        
    --test-- "pt-328"
        do code
        --assert tail? remove s
        --assert idx = index? s

;    --test-- "pt-329"
;        do code
;        s: trim s
;        --assert idx = index? s

;    --test-- "pt-330"
;        do code
;        s: make s s
;        --assert idx = index? s

    --test-- "pt-331"
        do code
        --assert "" == form s
        --assert idx = index? s

    --test-- "pt-332"
        do code
        --assert "make vector! [integer! 32 []]" == mold s
        --assert idx = index? s

;    --test-- "pt-333"
;        do code
;        s: unique s
;        --assert idx = index? s

    --test-- "pt-358"
        do code
        print s
        --assert idx = index? s

    --test-- "pt-359"
        do code
        --assert same? s s
        --assert idx = index? s

    --test-- "pt-359.1"
        do code
        --assert s = s
        --assert idx = index? s

    --test-- "pt-359.2"
        do code
        --assert s == s
        --assert idx = index? s
        
;    --test-- "pt-361"
;        do code
;        --assert "" == union s s

;    --test-- "pt-362"
;        do code
;        --assert "" == intersect s s

;    --test-- "pt-363"
;        do code
;        --assert "" == difference s s

;    --test-- "pt-364"
;        do code
;        --assert "" == exclude s s

;    --test-- "pt-365"
;        do code
;        --assert "" == max s s
;        --assert idx = index? s

;    --test-- "pt-366"
;        do code
;        --assert "" == min s s
;        --assert idx = index? s

===end-group===

~~~end-file~~~
