# Sum of squares from 1 to N, written as a plain Perl loop.
my $n = @ARGV ? $ARGV[0] : 2000000;
my $s = 0;
for (my $i = 1; $i <= $n; $i++) { $s += $i * $i; }
print "$s\n";
