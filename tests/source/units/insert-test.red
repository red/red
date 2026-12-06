Red [
	Title:   "Red insert test script"
	Author:  "Nenad Rakocevic & Peter W A Wood"
	File: 	 %insert-test.red
	Tabs:	 4
	Rights:  "Copyright (C) 2011-2015 Red Foundation. All rights reserved."
	License: "BSD-3 - https://github.com/red/red/blob/origin/BSD-3-License.txt"
]

#include  %../../../quick-test/quick-test.red

~~~start-file~~~ "insert"

===start-group=== "insert"
	--test-- "insert-1"
	--assert 6 = first head insert [1 2 3 4 5] 6
	--assert [1 2 3 4 5] = insert [1 2 3 4 5] 6
	--test-- "insert-2"
	--assert 5 = first head insert [1 2 3 4] [5 6]
	--assert [1 2 3 4] = insert [1 2 3 4] [5 6]
	--assert [5 6 1 2 3 4] = head insert [1 2 3 4] [5 6]
	--test-- "insert-3"
	--assert "12345" = insert "12345" "67"
	--assert "6712345" = head insert "12345" "67"
	--test-- "insert-4"
	--assert "abcdeé" = head insert tail "abcde" "é"   	;; utf-8 C3 A9
	--assert "é" = back insert tail "abcde" "é" 			;; utf-8 C3 A9
	--assert #"é" = first back insert tail "abcde" "é"
	--test-- "insert-5"
	--assert 49 = first head insert "abcdeé" "1" ;; utf-8 C3 A9
	--test-- "insert-6"
	--assert 10000 = first head insert "abcde" "✐"
	--assert 10000 = first head insert "abcde" #"✐"
	--test-- "insert-7"
	--assert #"0" = first head insert "abcde^(2710)" "0"
	--assert #"0" = first head insert "abcde^(2710)" #"0"
	--assert #"^(2710)" = last insert "abcde^(2710)" "0"
	--test-- "insert-8"
	--assert 10000 = first head insert "abcdeé" "^(2710)"
	--assert 10000 = first head insert "abcdeé" #"^(2710)"
	--test-- "insert-9"
	--assert 233 = first head insert "abcde^(2710)" "é"
	--assert 233 = first head insert "abcde^(2710)" #"é"
	--test-- "insert-10"
	--assert 65536 = first head insert "abcde" "^(010000)"
	--assert 65536 = first head insert "abcde" #"^(010000)" 
	--test-- "insert-11"
	--assert 48 = first head insert "abcde^(010000)" "0"
	--assert 48 = first head insert "abcde^(010000)" #"0"
	--test-- "insert-12"
	--assert 65536 = first head insert "abcde^(2710)é" "^(010000)" 
	--assert 65536 = first head insert "abcde^(2710)é" #"^(010000)"
	--test-- "insert-13"
		blk: make block! 1
		insert blk 'x/y
		insert/only blk 'r/s
	--assert "[r/s x y]" = mold blk
	--test-- "insert-14"
		blk: [1 2]
		insert/dup/part blk [4 5 6] 3 2
	--assert "[4 5 4 5 4 5 1 2]" = mold blk
	--test-- "insert-15"
		blk: [1 2]
		insert/dup/part blk [4 5 6] 2 3
	--assert "[4 5 6 4 5 6 1 2]" = mold blk	
	--test-- "insert-16"
		str: "12"
		insert/dup/part str "456" 3 2 
	--assert str = "45454512"
	--test-- "insert-17"
		str: "12"
		insert/part/dup str "456" 3 2 
	--assert str = "45645612"
	--test-- "insert-18"
		hash: make hash! [a b c 1 2 3]
		insert hash [x y]
	--assert 'y = select hash 'x
	--assert 2  = select hash 1
	--test-- "insert-19"
		b: next a: [1 2 3]
		insert/part c: [] a b
	--assert [1] = c
	--test-- "insert-20"
		b: next a: "123"
		insert/part c: "" a b
	--assert "1" = c

	--test-- "insert-21 issue #4335"
		h: make hash! 40
		loop 1000 [insert h "ok"]
	--assert 1000 = length? h

	--test-- "insert-22 issue #4335"
		t: make hash! []
		repeat i 3 [insert/part t s: "abc" at s i]
		--assert "abc" = t/2
		
	--test-- "insert-29"
		str: next next "12é"
		--assert "é" = insert/part/dup str ["4" #"5" #"6" 7 a 'b x] 6 2
		--assert str = "4567ab4567abé"
		--assert (head str) = "124567ab4567abé"

	--test-- "insert-30"
		str: "12"
		--assert "12" = insert/part/dup str ["4" #"5" #"6" 7 é 'b x] 6 2
		--assert str = "4567éb4567éb12"

	--test-- "insert-31"
		str: "12"
		--assert "12" = insert/part/dup str ["4" #"5" #"é" 7 a 'b x] 6 2
		--assert str = "45é7ab45é7ab12"

	--test-- "insert-32"
		str: "12"
		--assert "12" = insert/part/dup str ["4" #"5" #"^(010000)" 7 a 'b x] 6 2
		--assert str = "45^(010000)7ab45^(010000)7ab12"

	--test-- "insert-33"
		str: "12é"
		--assert "12é" = insert/part/dup str ["4" #"5" #"^(010000)" 7 a 'b x] 6 2
		--assert str = "45^(010000)7ab45^(010000)7ab12é"

	--test-- "insert-34"
		str: "12^(010000)"
		--assert "12^(010000)" = insert/part/dup str ["4" #"5" #"6" 7 a 'b x] 6 2
		--assert str = "4567ab4567ab12^(010000)"

	--test-- "insert-34.1"
		str: next next "12é"
		--assert "é" = insert/part/dup str next ["4" #"5" #"6" 7 a 'b x] 6 2
		--assert str = "567abx567abxé"
		--assert (head str) = "12567abx567abxé"

	--test-- "insert-34.2"
		str: "12"
		--assert "12" = insert/part/dup str next next ["4" #"5" #"6" 7 é 'b x] 6 2
		--assert str = "67ébx67ébx12"

	--test-- "insert-34.3"
		str: "12"
		--assert "12" = insert/part/dup str next next ["4" #"5" #"é" 7 a 'b x] 4 2
		--assert str = "é7abé7ab12"

	--test-- "insert-34.4"
		str: "12"
		--assert "12" = insert/part/dup str next next ["4" #"5" #"^(010000)" 7 a 'b x] 4 2
		--assert str = "^(010000)7ab^(010000)7ab12"

	--test-- "insert-34.5"
		str: "12é"
		--assert "12é" = insert/part/dup str next next ["4" #"5" #"^(010000)" 7 a 'b x] 4 2
		--assert str = "^(010000)7ab^(010000)7ab12é"

	--test-- "insert-34.6"
		str: "12^(010000)"
		--assert "12^(010000)" = insert/part/dup str ["4" #"5" #"6" 7 a 'b x] 6 2
		--assert str = "4567ab4567ab12^(010000)"

	--test-- "insert-35"
		str: "12"
		--assert "12" = insert/part str "456" 0
		--assert str = "12"

	--test-- "insert-36"
		str: "12"
		--assert "12" = insert/dup/part str "456" 3 0
		--assert str = "12"

	--test-- "insert-36.1"
		str: "12"
		--assert "12" = insert/dup/part str "456" 0 0
		--assert str = "12"

	--test-- "insert-37"
		str: "12"
		--assert "12" = insert/part str "456" -1
		--assert str = "12"

	--test-- "insert-38"
		str: "12"
		--assert "12" = insert/dup/part str "456" 3 -1
		--assert str = "12"

	--test-- "insert-39"
		str: "12"
		--assert "12" = insert/dup str "456" -1
		--assert str = "12"

	--test-- "insert-40"
		str: "12"
		--assert "12" = insert/dup/part str "456" -1 -1
		--assert str = "12"

	--test-- "insert-41"
		str: "12"
		--assert "12" = insert/part str "456" 1
		--assert str = "412"

	--test-- "insert-42"
		str: "12"
		--assert "12" = insert/part str "456" 100000
		--assert str = "45612"

	--test-- "insert-43"
		str: "12"
		--assert "12" = insert/part str <456> 0
		--assert str = "12"

	--test-- "insert-44"
		str: "12"
		--assert "12" = insert/part str <456> 1
		--assert str = "<12"

	--test-- "insert-45"
		str: "12"
		--assert "12" = insert/part str <456> 2
		--assert str = "<412"

	--test-- "insert-46"
		str: "12"
		--assert "12" = insert/part str <456> 4
		--assert str = "<45612"

	--test-- "insert-47"
		str: "12"
		--assert "12" = insert/part str <456> 5
		--assert str = "<456>12"

	--test-- "insert-48"
		str: "12"
		--assert "12" = insert/part str <456> 10
		--assert str = "<456>12"
		
	--test-- "insert-49"
		str: "12"
		--assert "12" = insert/part str next <456> 10
		--assert str = "<56>12"

	--test-- "insert-49.1"
		str: "12"
		--assert "12" = insert/part str next <456> 2
		--assert str = "<512"

	--test-- "insert-49.2"
		str: "12"
		--assert "12" = insert/part/dup str next <456> 10 3
		--assert str = "<56><56><56>12"

	--test-- "insert-49.3"
		str: "12"
		--assert "12" = insert/part/dup str next <456> 2 3
		--assert str = "<5<5<512"
	
	--test-- "insert-49.4"
		str: copy "1234567890000"
		--assert "1234567890000" = insert/dup str #"0" 6
		--assert str = "0000001234567890000"

	--test-- "insert-np1"
		str: next next "1234"
		--assert "34" = insert/part str next [9] -1
		--assert (head str) = "12934"

	--test-- "insert-np1.1"
		str: next next "1234"
		--assert "34" = insert/part str next s2: [9] s2
		--assert (head str) = "12934"

	--test-- "insert-np1.2"
		str: next next "1234"
		--assert "34" = insert/part str s2: [9] next s2
		--assert (head str) = "12934"

	--test-- "insert-np2"
		str: next next "1234"
		--assert "34" = insert/part str next [9] -2
		--assert (head str) = "12934"

	--test-- "insert-np2.1"
		str: next next "1234"
		--assert "34" = insert/part str next s2: [9] skip s2 -2
		--assert (head str) = "12934"

	--test-- "insert-np2.2"
		str: next next "1234"
		--assert "34" = insert/part str skip s2: [9] -2 next s2
		--assert (head str) = "12934"

	--test-- "insert-np3"
		str: next next "1234"
		--assert "34" = insert/part str next [9] -100000
		--assert (head str) = "12934"

	--test-- "insert-np3.1"
		str: next next "1234"
		--assert "34" = insert/part str next s2: [9] skip s2 -100000
		--assert (head str) = "12934"

	--test-- "insert-np3.2"
		str: next next "1234"
		--assert "34" = insert/part str skip s2: [9] -100000 next s2
		--assert (head str) = "12934"

	--test-- "insert-np4"
		str: next next "1234"
		--assert "34" = insert/part str next [9 99] -2
		--assert (head str) = "12934"

	--test-- "insert-np4.1"
		str: next next "1234"
		--assert "34" = insert/part str next s2: [9 99] skip s2 -2
		--assert (head str) = "12934"

	--test-- "insert-np4.2"
		str: next next "1234"
		--assert "34" = insert/part str skip s2: [9 99] -2 next s2
		--assert (head str) = "12934"

	--test-- "insert-np5"
		str: next next "1234"
		--assert "34" = insert/part str tail [0 0 0 9 99] -2
		--assert (head str) = "129934"

	--test-- "insert-np5.1"
		str: next next "1234"
		--assert "34" = insert/part str s2: tail [0 0 0 9 99] skip s2 -2
		--assert (head str) = "129934"

	--test-- "insert-np5.2"
		str: next next "1234"
		--assert "34" = insert/part str skip s2: tail [0 0 0 9 99] -2 s2
		--assert (head str) = "129934"

	--test-- "insert-np5.3"
		str: next next "1234"
		--assert "34" = insert/part/only str tail [0 0 0 9 99] -2
		--assert (head str) = "129934"

	--test-- "insert-np5.4"
		str: next next "1234"
		--assert "34" = insert/part/only str s2: tail [0 0 0 9 99] skip s2 -2
		--assert (head str) = "129934"

	--test-- "insert-np5.5"
		str: next next "1234"
		--assert "34" = insert/part/only str skip s2: tail [0 0 0 9 99] -2 s2
		--assert (head str) = "129934"

	--test-- "insert-np6"
		str: next next "1234"
		--assert "34" = insert/part/dup str next next [5 6 7 8 9] -2 2
		--assert (head str) = "12565634"

	--test-- "insert-np6.1"
		str: next next "1234"
		--assert "34" = insert/part/dup str next next s2: [5 6 7 8 9] skip s2 -2 2
		--assert (head str) = "12565634"

	--test-- "insert-np6.2"
		str: next next "1234"
		--assert "34" = insert/part/dup str skip s2: [5 6 7 8 9] -2 next next s2 2
		--assert (head str) = "12565634"

	--test-- "insert-50"
		v: make vector! [1 2 3]
		insert v 4
		--assert v = make vector! [4 1 2 3]

	--test-- "insert-50.1"
		v: next make vector! [1 2 3]
		--assert (make vector! [2 3]) = insert v 4
		--assert (head v) = make vector! [1 4 2 3]

	--test-- "insert-51"
		v: next next make vector! [1 2 3]
		--assert (make vector! [3]) = insert v [4 5]
		--assert (head v) = make vector! [1 2 4 5 3]

	 --test-- "insert-52"
		v: next next make vector! []
		insert v []
		--assert v = make vector! []

	 --test-- "insert-52.1"
		v: next next make vector! [1 2 3]
		--assert (make vector! [3]) = insert/part v []  0
		--assert (make vector! [3]) = insert/part v []  1
		--assert (make vector! [3]) = insert/part v [] -1
		--assert (make vector! [3]) = insert/dup  v []  0
		--assert (make vector! [3]) = insert/dup  v []  1
		--assert (make vector! [3]) = insert/dup  v [] -1
		--assert (make vector! [3]) = insert/dup/part v [] 1 1
		--assert (head v) = make vector! [1 2 3]

	 --test-- "insert-53"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert v [5 6]
		--assert (head v) = make vector! [1 2 5 6 3 4]

	 --test-- "insert-54"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v [5 6 7] 0
		--assert (head v) = make vector! [1 2 3 4]

	 --test-- "insert-55"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v [5 6 7] -1
		--assert (head v) = make vector! [1 2 3 4]

	 --test-- "insert-56"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v [5 6 7] 1
		--assert (head v) = make vector! [1 2 5 3 4]

	 --test-- "insert-56.1"
		v: make vector! [1 2 3 4]
		--assert (make vector! [1 2 3 4]) = insert/part v [5 6 7] 1
		--assert (head v) = make vector! [5 1 2 3 4]

	 --test-- "insert-57"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v [5 6 7] 2
		--assert (head v) = make vector! [1 2 5 6 3 4]

	 --test-- "insert-58"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v [5 6 7] 3
		--assert (head v) = make vector! [1 2 5 6 7 3 4]

	 --test-- "insert-59"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v [5 6 7] 4
		--assert (head v) = make vector! [1 2 5 6 7 3 4]

	 --test-- "insert-60"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v [5 6 7] 1000000
		--assert (head v) = make vector! [1 2 5 6 7 3 4]

	 --test-- "insert-61"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/dup v -1 3
		--assert (head v) = make vector! [1 2 -1 -1 -1 3 4]

	 --test-- "insert-62"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/dup v -1 0
		--assert (head v) = make vector! [1 2 3 4]

	 --test-- "insert-63"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/dup v -1 -1
		--assert (head v) = make vector! [1 2 3 4]

	 --test-- "insert-64"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/dup v [5 6] 0
		--assert (head v) = make vector! [1 2 3 4]

	 --test-- "insert-65"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/dup v [5 6] -1
		--assert (head v) = make vector! [1 2 3 4]

	 --test-- "insert-66"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/dup v [5 6] 1
		--assert (head v) = make vector! [1 2 5 6 3 4]

	 --test-- "insert-67"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/dup v [5 6] 2
		--assert (head v) = make vector! [1 2 5 6 5 6 3 4]

	 --test-- "insert-68"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/dup v [5 6] 10
		--assert (head v) = make vector! [1 2 5 6 5 6 5 6 5 6 5 6 5 6 5 6 5 6 5 6 5 6 3 4]

	 --test-- "insert-69"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/dup/part v [5 6 7 8 9] 1 1
		--assert (head v) = make vector! [1 2 5 3 4]

	 --test-- "insert-70"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/dup/part v [5 6 7 8 9] 2 2
		--assert (head v) = make vector! [1 2 5 6 5 6 3 4]

	 --test-- "insert-71"
		v: next next make vector! [1 2 3 4]
		insert/dup/part v [5 6 7 8 9] 2 3
		--assert (head v) = make vector! [1 2 5 6 7 5 6 7 3 4]

	 --test-- "insert-72"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/dup/part v [5 6 7 8 9] 2 4
		--assert (head v) = make vector! [1 2 5 6 7 8 5 6 7 8 3 4]

	 --test-- "insert-73"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/dup/part v [5 6 7 8 9] 2 5
		--assert (head v) = make vector! [1 2 5 6 7 8 9 5 6 7 8 9 3 4]

	 --test-- "insert-74"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/dup/part v [5 6 7 8 9] 2 6
		--assert (head v) = make vector! [1 2 5 6 7 8 9 5 6 7 8 9 3 4]

	 --test-- "insert-75"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part/dup v [5 6 7 8 9] 1 2
		--assert (head v) = make vector! [1 2 5 5 3 4]

	  --test-- "insert-76"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part/dup v [5 6 7 8 9] 2 2
		--assert (head v) = make vector! [1 2 5 6 5 6 3 4]

	  --test-- "insert-77"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v next [9] -1
		--assert (head v) = make vector! [1 2 9 3 4]

	  --test-- "insert-77.1"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v next s2: [9] s2
		--assert (head v) = make vector! [1 2 9 3 4]

	  --test-- "insert-77.2"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v s2: [9] next s2
		--assert (head v) = make vector! [1 2 9 3 4]

	  --test-- "insert-78"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v next [9] -2
		--assert (head v) = make vector! [1 2 9 3 4]

	  --test-- "insert-78.1"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v next s2: [9] skip s2 -2
		--assert (head v) = make vector! [1 2 9 3 4]

	  --test-- "insert-78.2"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v skip s2: [9] -2 next s2
		--assert (head v) = make vector! [1 2 9 3 4]

	  --test-- "insert-79"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v next [9] -100000
		--assert (head v) = make vector! [1 2 9 3 4]

	  --test-- "insert-79.1"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v next s2: [9] skip s2 -100000
		--assert (head v) = make vector! [1 2 9 3 4]

	  --test-- "insert-79.2"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v skip s2: [9] -100000 next s2
		--assert (head v) = make vector! [1 2 9 3 4]

	  --test-- "insert-80"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v next [9 99] -2
		--assert (head v) = make vector! [1 2 9 3 4]

	  --test-- "insert-80.1"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v next s2: [9 99] skip s2 -2
		--assert (head v) = make vector! [1 2 9 3 4]

	  --test-- "insert-80.2"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v skip s2: [9 99] -2 next s2
		--assert (head v) = make vector! [1 2 9 3 4]

	  --test-- "insert-81"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v tail [0 0 0 9 99] -2
		--assert (head v) = make vector! [1 2 9 99 3 4]

	  --test-- "insert-81.1"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v s2: tail [0 0 0 9 99] skip s2 -2
		--assert (head v) = make vector! [1 2 9 99 3 4]

	  --test-- "insert-81.2"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part v skip s2: tail [0 0 0 9 99] -2 s2
		--assert (head v) = make vector! [1 2 9 99 3 4]

	  --test-- "insert-82"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part/dup v next next [5 6 7 8 9] -2 2
		--assert (head v) = make vector! [1 2 5 6 5 6 3 4]

	  --test-- "insert-82.1"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part/dup v next next s2: [5 6 7 8 9] skip s2 -2 2
		--assert (head v) = make vector! [1 2 5 6 5 6 3 4]

	  --test-- "insert-82.2"
		v: next next make vector! [1 2 3 4]
		--assert (make vector! [3 4]) = insert/part/dup v skip s2: [5 6 7 8 9] -2 next next s2 2
		--assert (head v) = make vector! [1 2 5 6 5 6 3 4]

	 --test-- "insert-150"
		v: next next make vector! [integer! 8 [1 2 3]]
		--assert (make vector! [integer! 8 [3]]) = insert v 4
		--assert (head v) = make vector! [integer! 8 [1 2 4 3]]

	 --test-- "insert-151"
		v: next next make vector! [integer! 8 [1 2 3]]
		--assert (make vector! [integer! 8 [3]]) = insert v [4 5]
		--assert (head v) = make vector! [integer! 8 [1 2 4 5 3]]

	 --test-- "insert-152"
		v: next next make vector! [integer! 8 []]
		insert v []
		--assert (head v) = make vector! [integer! 8 []]

	 --test-- "insert-153"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert v [5 6]
		--assert v = make vector! [integer! 8 [5 6 3 4]]
		--assert 3 = index? v
		--assert (head v) = make vector! [integer! 8 [1 2 5 6 3 4]]

	 --test-- "insert-154"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/part v [5 6 7] 0
		--assert (head v) = make vector! [integer! 8 [1 2 3 4]]

	 --test-- "insert-155"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/part v [5 6 7] -1
		--assert (head v) = make vector! [integer! 8 [1 2 3 4]]

	 --test-- "insert-156"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/part v [5 6 7] 1
		--assert (head v) = make vector! [integer! 8 [1 2 5 3 4]]

	 --test-- "insert-156.1"
		v: make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [1 2 3 4]]) = insert/part v [5 6 7] 1
		--assert (head v) = make vector! [integer! 8 [5 1 2 3 4]]

	 --test-- "insert-157"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/part v [5 6 7] 2
		--assert (head v) = make vector! [integer! 8 [1 2 5 6 3 4]]

	 --test-- "insert-158"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/part v [5 6 7] 3
		--assert (head v) = make vector! [1 2 5 6 7 3 4]

	 --test-- "insert-159"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/part v [5 6 7] 4
		--assert (head v) = make vector! [1 2 5 6 7 3 4]

	 --test-- "insert-160"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/part v [5 6 7] 1000000
		--assert (head v) = make vector! [1 2 5 6 7 3 4]

	 --test-- "insert-161"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup v -1 3
		--assert (head v) = make vector! [1 2 -1 -1 -1 3 4]

	 --test-- "insert-162"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup v -1 0
		--assert (head v) = make vector! [integer! 8 [1 2 3 4]]

	 --test-- "insert-163"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup v -1 -1
		--assert (head v) = make vector! [integer! 8 [1 2 3 4]]

	 --test-- "insert-164"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup v [5 6] 0
		--assert (head v) = make vector! [integer! 8 [1 2 3 4]]

	 --test-- "insert-165"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup v [5 6] -1
		--assert (head v) = make vector! [integer! 8 [1 2 3 4]]

	 --test-- "insert-166"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup v [5 6] 1
		--assert (head v) = make vector! [integer! 8 [1 2 5 6 3 4]]

	 --test-- "insert-167"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup v [5 6] 2
		--assert (head v) = make vector! [integer! 8 [1 2 5 6 5 6 3 4]]

	 --test-- "insert-168"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup v [5 6] 10
		--assert (head v) = make vector! [integer! 8 [1 2 5 6 5 6 5 6 5 6 5 6 5 6 5 6 5 6 5 6 5 6 3 4]]

	 --test-- "insert-169"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup/part v [5 6 7 8 9] 1 1
		--assert (head v) = make vector! [integer! 8 [1 2 5 3 4]]

	 --test-- "insert-170"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup/part v [5 6 7 8 9] 2 2
		--assert (head v) = make vector! [integer! 8 [1 2 5 6 5 6 3 4]]

	 --test-- "insert-171"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup/part v [5 6 7 8 9] 2 3
		--assert (head v) = make vector! [integer! 8 [1 2 5 6 7 5 6 7 3 4]]

	 --test-- "insert-172"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup/part v [5 6 7 8 9] 2 4
		--assert (head v) = make vector! [integer! 8 [1 2 5 6 7 8 5 6 7 8 3 4]]

	 --test-- "insert-173"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup/part v [5 6 7 8 9] 2 5
		--assert (head v) = make vector! [integer! 8 [1 2 5 6 7 8 9 5 6 7 8 9 3 4]]

	 --test-- "insert-174"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/dup/part v [5 6 7 8 9] 2 6
		--assert (head v) = make vector! [integer! 8 [1 2 5 6 7 8 9 5 6 7 8 9 3 4]]

	 --test-- "insert-175"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/part/dup v [5 6 7 8 9] 1 2
		--assert (head v) = make vector! [integer! 8 [1 2 5 5 3 4]]

	  --test-- "insert-176"
		v: next next make vector! [integer! 8 [1 2 3 4]]
		--assert (make vector! [integer! 8 [3 4]]) = insert/part/dup v [5 6 7 8 9] 2 2
		--assert (head v) = make vector! [integer! 8 [1 2 5 6 5 6 3 4]]


	 --test-- "insert-250"
		v: next next make vector! [integer! 16 [1 2 3]]
		--assert (make vector! [integer! 16 [3]]) = insert v 4
		--assert (head v) = make vector! [integer! 16 [1 2 4 3]]

	 --test-- "insert-251"
		v: next next make vector! [integer! 16 [1 2 3]]
		--assert (make vector! [integer! 16 [3]]) = insert v [4 5]
		--assert (head v) = make vector! [integer! 16 [1 2 4 5 3]]

	 --test-- "insert-252"
		v: next next make vector! [integer! 16 []]
		insert v []
		--assert (head v) = make vector! [integer! 16 []]

	 --test-- "insert-253"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert v [5 6]
		--assert v = make vector! [integer! 16 [5 6 3 4]]
		--assert 3 = index? v
		--assert (head v) = make vector! [integer! 16 [1 2 5 6 3 4]]

	 --test-- "insert-254"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/part v [5 6 7] 0
		--assert (head v) = make vector! [integer! 16 [1 2 3 4]]

	 --test-- "insert-255"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/part v [5 6 7] -1
		--assert (head v) = make vector! [integer! 16 [1 2 3 4]]

	 --test-- "insert-256"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/part v [5 6 7] 1
		--assert (head v) = make vector! [integer! 16 [1 2 5 3 4]]

	 --test-- "insert-256.1"
		v: make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [1 2 3 4]]) = insert/part v [5 6 7] 1
		--assert (head v) = make vector! [integer! 16 [5 1 2 3 4]]

	 --test-- "insert-257"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/part v [5 6 7] 2
		--assert (head v) = make vector! [integer! 16 [1 2 5 6 3 4]]

	 --test-- "insert-258"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/part v [5 6 7] 3
		--assert (head v) = make vector! [1 2 5 6 7 3 4]

	 --test-- "insert-259"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/part v [5 6 7] 4
		--assert (head v) = make vector! [1 2 5 6 7 3 4]

	 --test-- "insert-260"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/part v [5 6 7] 1000000
		--assert (head v) = make vector! [1 2 5 6 7 3 4]

	 --test-- "insert-261"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup v -1 3
		--assert (head v) = make vector! [1 2 -1 -1 -1 3 4]

	 --test-- "insert-262"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup v -1 0
		--assert (head v) = make vector! [integer! 16 [1 2 3 4]]

	 --test-- "insert-263"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup v -1 -1
		--assert (head v) = make vector! [integer! 16 [1 2 3 4]]

	 --test-- "insert-264"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup v [5 6] 0
		--assert (head v) = make vector! [integer! 16 [1 2 3 4]]

	 --test-- "insert-265"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup v [5 6] -1
		--assert (head v) = make vector! [integer! 16 [1 2 3 4]]

	 --test-- "insert-266"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup v [5 6] 1
		--assert (head v) = make vector! [integer! 16 [1 2 5 6 3 4]]

	 --test-- "insert-267"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup v [5 6] 2
		--assert (head v) = make vector! [integer! 16 [1 2 5 6 5 6 3 4]]

	 --test-- "insert-268"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup v [5 6] 10
		--assert (head v) = make vector! [integer! 16 [1 2 5 6 5 6 5 6 5 6 5 6 5 6 5 6 5 6 5 6 5 6 3 4]]

	 --test-- "insert-269"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup/part v [5 6 7 8 9] 1 1
		--assert (head v) = make vector! [integer! 16 [1 2 5 3 4]]

	 --test-- "insert-270"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup/part v [5 6 7 8 9] 2 2
		--assert (head v) = make vector! [integer! 16 [1 2 5 6 5 6 3 4]]

	 --test-- "insert-271"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup/part v [5 6 7 8 9] 2 3
		--assert (head v) = make vector! [integer! 16 [1 2 5 6 7 5 6 7 3 4]]

	 --test-- "insert-272"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup/part v [5 6 7 8 9] 2 4
		--assert (head v) = make vector! [integer! 16 [1 2 5 6 7 8 5 6 7 8 3 4]]

	 --test-- "insert-273"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup/part v [5 6 7 8 9] 2 5
		--assert (head v) = make vector! [integer! 16 [1 2 5 6 7 8 9 5 6 7 8 9 3 4]]

	 --test-- "insert-274"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/dup/part v [5 6 7 8 9] 2 6
		--assert (head v) = make vector! [integer! 16 [1 2 5 6 7 8 9 5 6 7 8 9 3 4]]

	 --test-- "insert-275"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/part/dup v [5 6 7 8 9] 1 2
		--assert (head v) = make vector! [integer! 16 [1 2 5 5 3 4]]

	  --test-- "insert-276"
		v: next next make vector! [integer! 16 [1 2 3 4]]
		--assert (make vector! [integer! 16 [3 4]]) = insert/part/dup v [5 6 7 8 9] 2 2
		--assert (head v) = make vector! [integer! 16 [1 2 5 6 5 6 3 4]]


	  --test-- "insert-450"
		b: #{010203}
		insert b 4
		insert b #"A"
		insert b #{1122334455}
		insert b "A"
		insert b "abc"
		insert b red
		insert b #"é"
		insert b "é"
		insert b "AéB"
		--assert b = #{41C3A942C3A9C3A9FF00006162634111223344554104010203}

	  --test-- "insert-450.1"
		b: #{010203}
		--assert #{010203} = insert insert insert insert insert insert insert insert insert b 4 #"A" #{1122334455} "A" "abc" red #"é" "é" "AéB"
		--assert b = #{0441112233445541616263FF0000C3A9C3A941C3A942010203}
		
		  --test-- "insert-450.2"
		b: #{010203}
		 --assert #{04010203} = insert b insert b 4
		
	  --test-- "insert-451"
		b: #{010203}
		insert b [4 5]
		--assert b = #{0405010203}

	  --test-- "insert-451.1"
		b: next next #{010203}
		--assert #{03} = insert b [4 5]
		--assert (head b) = #{0102040503}

	  --test-- "insert-452"
		b: #{}
		insert b []
		--assert b = #{}

	  --test-- "insert-452.1"
		b: #{010203}
		insert/part b []  0
		insert/part b []  1
		insert/part b [] -1
		insert/dup  b []  0
		insert/dup  b []  1
		insert/dup  b [] -1
		insert/dup/part b [] 1 1
		--assert b = #{010203}

	  --test-- "insert-453"
		b: next next #{01020304}
		--assert #{0304} = insert b [5 6]
		--assert b = #{05060304}
		--assert 3 = index? b
		--assert (head b) = #{010205060304}

	  --test-- "insert-453.1"							;-- Latin1 string (from `to string!`) re-encoded to UTF-8 by binary! insert
		--assert #{C3A9C3BC}         = head insert copy #{} to string! #{C3A9C3BC}			;-- "éü"
		--assert #{C3A9C3BC4242}     = head insert #{4242}  to string! #{C3A9C3BC}			;-- "éü" ahead of existing bytes
		--assert #{43616CC3A7C3A36F} = head insert copy #{} to string! #{43616CC3A7C3A36F}	;-- "Calção"

	  --test-- "insert-454"
		b: next next #{01020304}
		--assert #{0304} = insert/part b [5 6 7] 0
		--assert (head b) = #{01020304}

	  --test-- "insert-455"
		b: next next #{01020304}
		--assert #{0304} = insert/part b [5 6 7] -1
		--assert (head b) = #{01020304}

	  --test-- "insert-456"
		b: next next #{01020304}
		--assert #{0304} = insert/part b [5 6 7] 1
		--assert (head b) = #{0102050304}

	  --test-- "insert-457"
		b: next next #{01020304}
		--assert #{0304} = insert/part b [5 6 7] 2
		--assert (head b) = #{010205060304}

	  --test-- "insert-458"
		b: next next #{01020304}
		--assert #{0304} = insert/part b [5 6 7] 3
		--assert (head b) = #{01020506070304}

	  --test-- "insert-459"
		b: next next #{01020304}
		--assert #{0304} = insert/part b [5 6 7] 4
		--assert (head b) = #{01020506070304}

	  --test-- "insert-460"
		b: next next #{01020304}
		--assert #{0304} = insert/part b [5 6 7] 1000000
		--assert (head b) = #{01020506070304}

	  --test-- "insert-461"
		b: next next #{01020304}
		--assert #{0304} = insert/dup b -1 3
		--assert (head b) = #{0102FFFFFF0304}

	  --test-- "insert-462"
		b: next next #{01020304}
		--assert #{0304} = insert/dup b -1 0
		--assert (head b) = #{01020304}

	  --test-- "insert-463"
		b: next next #{01020304}
		--assert #{0304} = insert/dup b -1 -1
		--assert (head b) = #{01020304}

	  --test-- "insert-464"
		b: next next #{01020304}
		--assert #{0304} = insert/dup b [5 6] 0
		--assert (head b) = #{01020304}

	  --test-- "insert-465"
		b: next next #{01020304}
		--assert #{0304} = insert/dup b [5 6] -1
		--assert (head b) = #{01020304}

	  --test-- "insert-466"
		b: next next #{01020304}
		--assert #{0304} = insert/dup b [5 6] 1
		--assert (head b) = #{010205060304}

	  --test-- "insert-467"
		b: next next #{01020304}
		--assert #{0304} = insert/dup b [5 6] 2
		--assert (head b) = #{0102050605060304}

	  --test-- "insert-468"
		b: next next #{01020304}
		--assert #{0304} = insert/dup b [5 6] 10
		--assert (head b) = #{010205060506050605060506050605060506050605060304}

	  --test-- "insert-469"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part b [5 6 7 8 9] 1 1
		--assert (head b) = #{0102050304}

	  --test-- "insert-470"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part b [5 6 7 8 9] 2 2
		--assert (head b) = #{0102050605060304}

	  --test-- "insert-471"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part b [5 6 7 8 9] 2 3
		--assert (head b) = #{01020506070506070304}

	  --test-- "insert-472"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part b [5 6 7 8 9] 2 4
		--assert (head b) = #{010205060708050607080304}

	  --test-- "insert-473"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part b [5 6 7 8 9] 2 5
		--assert (head b) = #{0102050607080905060708090304}

	  --test-- "insert-474"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part b [5 6 7 8 9] 2 6
		--assert (head b) = #{0102050607080905060708090304}

	  --test-- "insert-475"
		b: next next #{01020304}
		--assert #{0304} = insert/part/dup b [5 6 7 8 9] 1 2
		--assert (head b) = #{010205050304}

	  --test-- "insert-476"
		b: next next #{01020304}
		--assert #{0304} = insert/part/dup b [5 6 7 8 9] 2 2
		--assert (head b) = #{0102050605060304}

	  --test-- "insert-477"
		values: [#"A" #{1122334455} "A" "abc" 123 255.0.0 #"é" "é" "AéB"]
		;results: [#{41} #{1122334455} #{41} #{616263} #{7B} #{FF0000} #{C3A9} #{C3A9} #{41C3A942}]
		results: #{411122334455416162637BFF0000C3A9C3A941C3A942}

		b: next next #{01020304}
		--assert #{0304} = insert/part b values 0
		--assert (head b) = #{01020304}

	  --test-- "insert-478"
		b: next next #{01020304}
		--assert #{0304} = insert/part b values 1
		--assert (head b) = #{0102410304}

	  --test-- "insert-479"
		b: next next #{01020304}
		--assert #{0304} = insert b values
		--assert 3 = index? b
		--assert (head b) = #{0102411122334455416162637BFF0000C3A9C3A941C3A9420304}

	  --test-- "insert-480"
		b: next next #{01020304}
		--assert #{0304} = insert/part b values 0
		--assert (head b) = #{01020304}

	  --test-- "insert-481"
		b: next next #{01020304}
		--assert #{0304} = insert/part b values -1
		--assert (head b) = #{01020304}

	  --test-- "insert-482"
		b: next next #{01020304}
		--assert #{0304} = insert/part b values 1
		--assert (head b) = #{0102410304}

	  --test-- "insert-483"
		b: next next #{01020304}
		--assert #{0304} = insert/part b values 2
		--assert (head b) = #{01024111223344550304}

	  --test-- "insert-483.1"
		b: next next #{01020304}
		--assert #{0304} = insert/part/only b values 2
		--assert (head b) = #{010241110304}

	  --test-- "insert-484"
		b: next next #{01020304}
		--assert #{0304} = insert/part b values 3
		--assert (head b) = #{0102411122334455410304}

	  --test-- "insert-484.1"
		b: next next #{01020304}
		--assert #{0304} = insert/part/only b values 3
		--assert (head b) = #{01024111220304}

	  --test-- "insert-485"
		b: next next #{01020304}
		--assert #{0304} = insert/part b values 4
		--assert (head b) = #{0102411122334455416162630304}

	  --test-- "insert-485.1"
		repeat i length? results [
			b: next next copy #{01020304}
			--assert #{0304} == insert/part/only b values i
			--assert #{0102} == copy/part (head b) 2
			--assert (copy/part b (length? b) - 2) == copy/part results i
		]

	  --test-- "insert-486"
		b: next next #{01020304}
		--assert #{0304} = insert/part b values 1000000
		--assert (head b) = #{0102411122334455416162637BFF0000C3A9C3A941C3A9420304}

	  --test-- "insert-487"
		b: next next #{01020304}
		--assert #{0304} = insert/dup b values 0
		--assert (head b) = #{01020304}

	  --test-- "insert-488"
		b: next next #{01020304}
		--assert #{0304} = insert/dup b values -1
		--assert (head b) = #{01020304}

	  --test-- "insert-489"
		b: next next #{01020304}
		--assert #{0304} = insert/dup b values 1
		--assert (head b) = #{0102411122334455416162637BFF0000C3A9C3A941C3A9420304}

	  --test-- "insert-490"
		b: next next #{01020304}
		--assert #{0304} = insert/dup b values 2
		--assert (head b) = #{0102411122334455416162637BFF0000C3A9C3A941C3A942411122334455416162637BFF0000C3A9C3A941C3A9420304}

	  --test-- "insert-491"
		b: next next #{01020304}
		--assert #{0304} = insert/dup b values 10
		--assert (head b) = #{0102411122334455416162637BFF0000C3A9C3A941C3A942411122334455416162637BFF0000C3A9C3A941C3A942411122334455416162637BFF0000C3A9C3A941C3A942411122334455416162637BFF0000C3A9C3A941C3A942411122334455416162637BFF0000C3A9C3A941C3A942411122334455416162637BFF0000C3A9C3A941C3A942411122334455416162637BFF0000C3A9C3A941C3A942411122334455416162637BFF0000C3A9C3A941C3A942411122334455416162637BFF0000C3A9C3A941C3A942411122334455416162637BFF0000C3A9C3A941C3A9420304}

	  --test-- "insert-492"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part b values 1 1
		--assert (head b) = #{0102410304}

	  --test-- "insert-493"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part b values 2 2
		--assert (head b) = #{01024111223344554111223344550304}

	  --test-- "insert-493.1"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part/only b values 2 2
		--assert (head b) = #{0102411141110304}

	  --test-- "insert-494"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part b values 2 3
		--assert (head b) = #{010241112233445541411122334455410304}

	  --test-- "insert-494.1"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part/only b values 2 3
		--assert (head b) = #{01024111224111220304}

	  --test-- "insert-495"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part b values 2 4
		--assert (head b) = #{010241112233445541616263411122334455416162630304}

	  --test-- "insert-495.1"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part/only b values 2 4
		--assert (head b) = #{010241112233411122330304}

	  --test-- "insert-496"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part b values 2 5
		--assert (head b) = #{0102411122334455416162637B411122334455416162637B0304}

	  --test-- "insert-496.1"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part/only b values 2 5
		--assert (head b) = #{0102411122334441112233440304}

	  --test-- "insert-497"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part b values 2 6
		--assert (head b) = #{0102411122334455416162637BFF0000411122334455416162637BFF00000304}

	  --test-- "insert-497.1"
		b: next next #{01020304}
		--assert #{0304} = insert/dup/part/only b values 2 6
		--assert (head b) = #{01024111223344554111223344550304}

	  --test-- "insert-498"
		b: next next #{01020304}
		--assert #{0304} = insert/part/dup b values 1 2
		--assert (head b) = #{010241410304}

	  --test-- "insert-498.1"
		b: next next #{01020304}
		--assert #{0304} = insert/part/dup/only b values 1 2
		--assert (head b) = #{010241410304}

	  --test-- "insert-499"
		b: next next #{01020304}
		--assert #{0304} = insert/part/dup b values 2 2
		--assert (head b) = #{01024111223344554111223344550304}

	   --test-- "insert-499.1"
		b: next next #{01020304}
		--assert #{0304} = insert/part/dup/only b values 2 2
		--assert (head b) = #{0102411141110304}

		--test-- "insert-500"							;@@ undefined semantics, just checks that it doesn't crash
		b: next next #{01020304}
		insert b b
		;--assert b == #{0102030401020304}

		--test-- "insert-501"							;@@ undefined semantics, just checks that it doesn't crash
		b: next next #{01020304}
		insert/part b b 1
		;--assert b == #{0102030401}

		--test-- "insert-502"							;@@ undefined semantics, just checks that it doesn't crash
		b: next next #{01020304}
		insert/part b b 2
		;--assert b == #{010203040102}

		--test-- "insert-503"							;@@ undefined semantics, just checks that it doesn't crash
		b: next next #{01020304}
		insert/part/dup b b 2 2 
		;--assert b == #{0102030401020102}

		--test-- "insert-504"							;@@ undefined semantics, just checks that it doesn't crash
		b: next next #{01020304}
		insert/part/dup b b 10 2
		;--assert b == #{010203040102030401020304}

		--test-- "insert-505"							;@@ undefined semantics, just checks that it doesn't crash
		b: next next #{01020304}
		insert/part/dup/only b b 2 2
		;--assert b == #{0102030401020102}

		--test-- "insert-506"							;@@ undefined semantics, just checks that it doesn't crash
		b: next next #{01020304}
		insert/part/dup/only b b 10 2
		;--assert b == #{010203040102030401020304}

		--test-- "insert-507"							;@@ undefined semantics, just checks that it doesn't crash
		b: next next #{01020304}
		insert/part/dup b reduce [b b b] 2 2
		;--assert b == #{010203040102030401020304}

		--test-- "insert-508"							;@@ undefined semantics, just checks that it doesn't crash
		b: next next #{01020304}
		insert/part/dup/only b reduce [b b b] 10 2
		;--assert b == #{010203040102030401020304}

===end-group===

===start-group=== "insert/dup"

	--test-- "insert/dup1"
		id1-s: copy ""
		insert/dup id1-s #" " 10
		--assert 10 = length? id1-s
		--assert "          " = id1-s
	
	--test-- "insert/dup2"
		id2-s: copy ""
		insert/dup id2-s #"1" 9
		--assert 9 = length? id2-s
		--assert "111111111" = id2-s
	
	--test-- "insert/dup3"
		id3-b: copy []
		insert/dup id3-b 1 8
		--assert 8 = length? id3-b
		--assert [1 1 1 1 1 1 1 1] = id3-b
	
	--test-- "insert/dup4"
		id4-s: copy " "
		insert/dup id4-s #" " 10
		--assert 11 = length? id4-s
		--assert "           " = id4-s

	--test-- "insert/dup5"
		hash: make hash! [a b c 1 2 3]
		insert/dup hash [x y] 2
		--assert 'y = select hash 'x
		--assert 2  = select hash 1
===end-group===

===start-group=== "insert not at head"

	--test-- "insert-not-at-head1"
		inah1-b: copy [1 2 3 4]
		insert next next inah1-b 'two&half 
		--assert [1 2 two&half 3 4] = head inah1-b
	
	--test-- "insert-not-at-head2"
		inah2-s: copy "1234"
		insert next next inah2-s "2.5" 
		--assert "122.534" = head inah2-s
	
	--test-- "insert-not-at-head3"
		inah3-s: copy "1234"
		insert next next inah3-s "^(2345)" 
		--assert "12^(2345)34" = head inah3-s
	
	--test-- "insert-not-at-head4"
		inah4-s: copy "1234^(2345)"
		insert next next inah4-s "2.5" 
		--assert "122.534^(2345)" = head inah4-s
	
	--test-- "insert-not-at-head5"
		inah5-s: copy "1234"
		insert next next inah5-s "^(010000)" 
		--assert "12^(010000)34" = head inah5-s
	
	--test-- "insert-not-at-head6"
		inah6-s: copy "1234^(010000)"
		insert next next inah6-s "2.5" 
		--assert "122.534^(010000)" = head inah6-s
	
	--test-- "insert-not-at-head7"
		inah7-s: copy "1234^(010000)"
		insert next next inah7-s "^(2345)" 
		--assert "12^(2345)34^(010000)" = head inah7-s
	
	--test-- "insert-not-at-head8"
		inah8-s: copy "1234^(2345)"
		insert next next inah8-s "^(010000)" 
		--assert "12^(10000)34^(02345)" = head inah8-s
	
	--test-- "insert-not-at-head9"
		inah9-s: copy "1234"
		insert next next inah9-s #"5" 
		--assert "12534" = head inah9-s
	
	--test-- "insert-not-at-head10"
		inah10-s: copy "1234"
		insert next next inah10-s #"^(2345)" 
		--assert "12^(2345)34" = head inah10-s
	
	--test-- "insert-not-at-head11"
		inah11-s: copy "1234^(2345)"
		insert next next inah11-s #"5" 
		--assert "12534^(2345)" = head inah11-s
	
	--test-- "insert-not-at-head12"
		inah12-s: copy "1234"
		insert next next inah12-s #"^(010000)" 
		--assert "12^(010000)34" = head inah12-s
	
	--test-- "insert-not-at-head13"
		inah13-s: copy "1234^(010000)"
		insert next next inah13-s #"5" 
		--assert "12534^(010000)" = head inah13-s
	
	--test-- "insert-not-at-head14"
		inah14-s: copy "1234^(010000)"
		insert next next inah14-s #"^(2345)" 
		--assert "12^(2345)34^(010000)" = head inah14-s
	
	--test-- "insert-not-at-head15"
		inah15-s: copy "1234^(2345)"
		insert next next inah15-s #"^(010000)" 
		--assert "12^(10000)34^(02345)" = head inah15-s

	--test-- "insert/insert-not-at-head16"
		hash: make hash! [a b c 1 2 3]
		insert skip hash 3 [x y]
		--assert 'b = select hash 'a
		--assert 'y = select hash 'x
		--assert 2  = select hash 1	
===end-group===

===start-group=== "insert at tail"

	--test-- "insert-at-tail1"
		inat1-b: copy [1 2 3 4]
		insert tail inat1-b 'two&half 
		--assert [1 2 3 4 two&half] = head inat1-b
	
	--test-- "insert-at-tail2"
		inat2-s: copy "1234"
		insert tail inat2-s "2.5" 
		--assert "12342.5" = head inat2-s
	
	--test-- "insert-at-tail3"
		inat3-s: copy "1234"
		insert tail inat3-s "^(2345)" 
		--assert "1234^(2345)" = head inat3-s
	
	--test-- "insert-at-tail4"
		inat4-s: copy "1234^(2345)"
		insert tail inat4-s "2.5" 
		--assert "1234^(2345)2.5" = head inat4-s
	
	--test-- "insert-at-tail5"
		inat5-s: copy "1234"
		insert tail inat5-s "^(010000)" 
		--assert "1234^(010000)" = head inat5-s
	
	--test-- "insert-at-tail6"
		inat6-s: copy "1234^(010000)"
		insert tail inat6-s "2.5" 
		--assert "1234^(010000)2.5" = head inat6-s
	
	--test-- "insert-at-tail7"
		inat7-s: copy "1234^(010000)"
		insert tail inat7-s "^(2345)" 
		--assert "1234^(010000)^(2345)" = head inat7-s
	
	--test-- "insert-at-tail8"
		inat8-s: copy "1234^(2345)"
		insert tail inat8-s "^(010000)" 
		--assert "1234^(02345)^(10000)" = head inat8-s
	
	--test-- "insert-at-tail9"
		inat9-s: copy "1234"
		insert tail inat9-s #"5" 
		--assert "12345" = head inat9-s
	
	--test-- "insert-at-tail10"
		inat10-s: copy "1234"
		insert tail inat10-s #"^(2345)" 
		--assert "1234^(2345)" = head inat10-s
	
	--test-- "insert-at-tail11"
		inat11-s: copy "1234^(2345)"
		insert tail inat11-s #"5" 
		--assert "1234^(2345)5" = head inat11-s
	
	--test-- "insert-at-tail12"
		inat12-s: copy "1234"
		insert tail inat12-s #"^(010000)" 
		--assert "1234^(010000)" = head inat12-s
	
	--test-- "insert-at-tail13"
		inat13-s: copy "1234^(010000)"
		insert tail inat13-s #"5" 
		--assert "1234^(010000)5" = head inat13-s
	
	--test-- "insert-at-tail14"
		inat14-s: copy "1234^(010000)"
		insert tail inat14-s #"^(2345)" 
		--assert "1234^(010000)^(2345)" = head inat14-s
	
	--test-- "insert-at-tail15"
		inat15-s: copy "1234^(2345)"
		insert tail inat15-s #"^(010000)" 
		--assert "1234^(02345)^(10000)" = head inat15-s

	--test-- "insert/insert-not-at-head16"
		hash: make hash! [a b c 1 2 3]
		insert skip hash 3 [x y]
		--assert 'b = select hash 'a
		--assert 'y = select hash 'x
		--assert 2  = select hash 1
		
===end-group===

===start-group=== "insert reported issues"

	--test-- "iri1 - issue #460"
	--assert "1" = head insert "" 1
	
	--test-- "iri2 - issue #460"
	--assert "a" = head insert "" 'a
	
	--test-- "iri3 - issue #460"
	--assert "abc" = head insert "" #abc
	
	--test-- "iri4 - issue #599"
	--assert "<56a<56aI" = head insert/part/dup "I" ["<" #"5" #"6" a x] 4 2

	--test-- "iri5 - issue #3705"
	--assert 5000 = length? head insert/dup #{} #{20} 5000

	--test-- "iri6 - issue #4335"
		t: make hash! []
		repeat i 3 [insert/part t s: "abc" at s i]
		forall t [--assert t/1 = "abc"]
	
	--test-- "iri7 - related to the fix for issue #5679"
		test-iri7: function [s] [
			parse s [any [3 skip insert #"'"]]
			s
		] 
		out: test-iri7 "99999999999"
		guard7: "----"									;-- guard string, for detecting eventual buffer overflow
		--assert "999'999'999'99" = out
		--assert guard7 == "----"
		
		str: "9999999999999"
		guard8: "----"									;-- guard string, for detecting eventual buffer overflow
		parse str [any [skip insert #"'" (--assert guard8 == "----")]]

===end-group===

===start-group=== "insert a block value past its tail"

	iev-v: tail copy [a b]
	clear head iev-v								;-- iev-v's index is past its tail

	--test-- "insert-past-tail-value-1"
		iev-x: copy [1 2 3]
		--assert 2 = index? insert next iev-x iev-v
		--assert [1 2 3] = iev-x
	--test-- "insert-past-tail-value-2"
		iev-x: copy [1 2 3]
		--assert 1 = index? insert iev-x iev-v
		--assert [1 2 3] = iev-x

===end-group===

===start-group=== "insert a value past its tail into binary! and vector!"

	ipv-b: tail copy #{0102}
	clear head ipv-b								;-- ipv-b's index is past its tail
	ipv-k: tail copy [7 8]
	clear head ipv-k								;-- ipv-k's index is past its tail

	--test-- "insert-past-tail-vector-1"
		ipv-x: make vector! [1 2 3]
		append ipv-x ipv-k
		--assert ipv-x = make vector! [1 2 3]
	--test-- "insert-past-tail-vector-2"
		ipv-x: make vector! [1 2 3]
		--assert 2 = index? insert next ipv-x ipv-k
		--assert ipv-x = make vector! [1 2 3]
	--test-- "insert-past-tail-binary-1"
		ipv-x: copy #{010203}
		append ipv-x ipv-b
		--assert #{010203} = ipv-x
	--test-- "insert-past-tail-binary-2"
		ipv-x: copy #{010203}
		--assert 2 = index? insert next ipv-x ipv-b
		--assert #{010203} = ipv-x
	--test-- "insert-past-tail-binary-3"
		ipv-x: copy #{010203}
		--assert 3 = index? insert next ipv-x reduce [#{AA} ipv-b]
		--assert #{01AA0203} = ipv-x

===end-group===

===start-group=== "insert/only a block into binary!"

	iob-big: append/dup copy #{} #{60} 100				;-- more bytes than the 16 per value of a block

	--test-- "insert-only-block-binary-1"
		iob-x: make binary! 8
		insert/only iob-x reduce [#{04} #{0506}]
		--assert #{040506} = iob-x
	--test-- "insert-only-block-binary-2"
		iob-x: make binary! 8
		insert/only iob-x reduce [#{04} iob-big]
		--assert 101 = length? iob-x
		--assert iob-x = append copy #{04} iob-big
	--test-- "insert-only-block-binary-3"
		iob-x: copy #{AABB}
		--assert #{BB} = insert/only next iob-x reduce [#{04} iob-big]
		--assert (head iob-x) = rejoin [#{AA04} iob-big #{BB}]
	--test-- "insert-only-block-binary-4"
		iob-x: make binary! 1000
		append/only iob-x reduce [#{04} iob-big]
		--assert iob-x = append copy #{04} iob-big
	--test-- "insert-only-block-binary-5"
		iob-x: make binary! 8
		repend iob-x [#{04} iob-big]
		--assert iob-x = append copy #{04} iob-big
	--test-- "insert-only-block-binary-6"
		iob-x: make binary! 8
		insert/only/part iob-x reduce [#{04} iob-big] 50	;-- /part counts bytes with /only
		--assert iob-x = append copy #{04} copy/part iob-big 49
	--test-- "insert-only-block-binary-7"
		iob-x: make binary! 8
		insert/only/dup iob-x reduce [#{04} iob-big] 2
		--assert iob-x = rejoin [#{04} iob-big #{04} iob-big]
	--test-- "insert-only-block-binary-8"
		iob-x: make binary! 8
		insert/only iob-x reduce [#{01} reduce [#{02} iob-big] "ab"]
		--assert iob-x = rejoin [#{0102} iob-big #{6162}]
	--test-- "insert-only-block-binary-9"
		iob-x: make binary! 8
		--assert parse #{01} [collect into iob-x [keep (reduce [#{04} iob-big]) skip]]
		--assert iob-x = append copy #{04} iob-big

===end-group===

~~~end-file~~~

