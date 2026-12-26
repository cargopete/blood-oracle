# Sum of squares from 1 to N, written as a plain Python loop.
import sys
n = int(sys.argv[1]) if len(sys.argv) > 1 else 2000000
s = 0
for i in range(1, n + 1):
    s += i * i
print(s)
