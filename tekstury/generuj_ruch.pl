# RuchMobow.module.luau z danych szkieletow: perl generuj_ruch.pl (w folderze tekstury, po generuj_szkielety.ps1)
use strict; my %n=(1=>"Szkielet",4=>"Mumia",3=>"Wojownik"); local $/;
my $o="-- ReplicatedStorage.RuchMobow: chód i ataki szkieletów i mumii (kości i klucze obrotów). Plik tworzy tekstury/generuj_ruch.pl z szkieletN_dane.luau.\nreturn {\n";
for my $i (1,4,3){ open my $h,"<:raw","szkielet${i}_dane.luau" or die; my $t=<$h>; $t=~s/\r//g; my($c)=$t=~/(czlony = \{\n.*?\n\}), sumaCzl/s or die; my($r)=$t=~/\n\}, ruchy = \{\n(.*?)\n\}, /s; $r=~/^\w+ = \{ czas/ or die; $r=skroc($r); $o.="$n{$i} = { $c, ruchy = {\n$r\n} },\n"; }
sub zaok{ my($v,$m)=@_; my $q=sprintf("%.${m}f",$v); $q=~s!0+$!! if $q=~m!\.!; $q=~s!\.$!!; $q eq "-0" ? "0" : $q }
# krocej: zaokraglenia, tor co druga klatka, miejsce w ktorym zebro leci jako osobny pocisk = poza schowana, liczba n = powtorz poprzednia klatke n razy
sub skroc{ my $r=shift; $r=~s!, suma = [-\d]+!!g; $r=~s!dy = \{([^}]*)\}!"dy = {".join(",",map{zaok($_,2)}split(",",$1))."}"!ge;
  if($r=~m!tory = \{(.*)\}, \}!s){ my $t="$1}"; my $nowe=""; while($t=~m!(\w+) = \{((?:\{[^}]*\},?)+)\}!g){ my($n,$k)=($1,$2); my @k=map{ my @v=split(",",$_); join(",",(map{zaok($_,2)}@v[0..2]),(map{zaok($_,1)}@v[3..5])) } $k=~m!\{([^}]*)\}!g; my @o; for(my $i=0;$i<@k;$i+=2){ push @o,($i>=46&&$i<64)?$k[64]:$k[$i]; } my(@w,$p); my $ile=0; for my $q (@o,undef){ if(defined $q&&defined $p&&$q eq $p){ $ile++; next } push @w,$ile if $ile; $ile=0; push @w,"{$q}" if defined $q; $p=$q; } $nowe.="$n = {".join(",",@w)."}, "; } $r=~s!tory = \{.*\}, \}!tory = { $nowe} !s; } $r }
open my $w,">:raw","../RuchMobow.module.luau"; print $w $o."}\n";
