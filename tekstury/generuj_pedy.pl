# 32x32 indeksy kolorow (0 = najciemniejszy .. 4 = najjasniejszy) dla tekstury zdzbel; bezszwowa, stale ziarno
use strict; use warnings;
my $N=32; my $z=20261222;
sub r { $z=($z*1103515245+12345)%2147483648; return $z/2147483648 }
r() for 1..50;
sub siatka { my($w,$h)=@_; my @g; for my $y(0..$h-1){ $g[$y][$_]=r() for 0..$w-1 } return \@g }
sub gladki { my($g,$w,$h,$x,$y)=@_; my($fx,$fy)=($x*$w/$N,$y*$h/$N); my($ix,$iy)=(int $fx,int $fy); my($u,$v)=($fx-$ix,$fy-$iy);
  my $a=sub{$g->[$_[1]%$h][$_[0]%$w]}; my $p=$a->($ix,$iy)*(1-$u)+$a->($ix+1,$iy)*$u; my $q=$a->($ix,$iy+1)*(1-$u)+$a->($ix+1,$iy+1)*$u; return $p*(1-$v)+$q*$v }
my $drobna=siatka(16,11); my $duza=siatka(6,5);
my @v; for my $y(0..$N-1){ for my $x(0..$N-1){ push @v,[0.62*gladki($drobna,16,11,$x,$y)+0.18*gladki($duza,6,5,$x,$y)+0.34*r(),$x,$y] } }
my @s=sort{$a->[0]<=>$b->[0]}@v; my @prog=(0.10,0.32,0.65,0.89,1); my @m; my $i=0;
for my $e(@s){ my $q=$i++/@s; my $k=0; $k++ while $q>=$prog[$k]; $m[$e->[2]][$e->[1]]=$k }
print join('',@$_),"\n" for @m;
