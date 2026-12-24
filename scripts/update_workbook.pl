#!/usr/bin/env perl
# Bring the original Excel workbook in line with the PEACE web app (data/updates.json, data/births.json).
#
#     perl scripts/update_workbook.pl peace_tool_2026_open.xlsx peace_tool_2026_updated.xlsx
#
# Edits the workbook XML in place, so formatting, images and comments are kept; recomputes the cached value
# of every formula; sets Excel to recalculate on opening; and adds two sheets: "Country estimates" (births and
# exposure prevalence by country or region) and "Corrections 2026" (every changed cell, old and new value).
# Needs only Perl (as in Git for Windows) and unzip.
use strict; use warnings; use utf8;
use JSON::PP; use File::Temp qw(tempdir); use File::Find; use File::Basename; use Cwd qw(abs_path);
use IO::Compress::Zip qw(:all);
binmode STDOUT, ':utf8';
my ($in, $out) = @ARGV; die "usage: update_workbook.pl in.xlsx out.xlsx\n" unless $in && $out;
die "$out already exists\n" if -e $out;
my $ROOT = dirname(dirname(abs_path($0)));
my $D = tempdir(CLEANUP => 1);
system('unzip', '-qo', $in, '-d', $D) == 0 or die "unzip failed\n";

sub slurp { my $f = shift; open my $h, '<:raw:encoding(UTF-8)', $f or die "$f: $!"; local $/; my $t = <$h>; $t }
sub spew { my ($f, $t) = @_; open my $h, '>:raw:encoding(UTF-8)', $f or die "$f: $!"; print $h $t; close $h }
sub json { my $f = shift; open my $h, '<:raw', $f or die "$f: $!"; local $/; decode_json(<$h>) }
sub enc { my $s = shift; $s =~ s/&/&amp;/g; $s =~ s/</&lt;/g; $s =~ s/>/&gt;/g; $s }
sub dec { my $s = shift; $s =~ s/&lt;/</g; $s =~ s/&gt;/>/g; $s =~ s/&quot;/"/g; $s =~ s/&apos;/'/g; $s =~ s/&#(\d+);/chr $1/ge; $s =~ s/&#x([0-9a-fA-F]+);/chr hex $1/ge; $s =~ s/&amp;/&/g; $s }
my $U = json("$ROOT/data/updates.json"); my $B = json("$ROOT/data/births.json");

# ---------- reading ----------
my $sst = slurp("$D/xl/sharedStrings.xml");
my @SI = $sst =~ m{(<si>.*?</si>|<si/>)}gs;
sub si_text { join '', map { dec($_ // '') } $_[0] =~ m{<t(?:\s[^>]*)?>(.*?)</t>}gs }
sub add_string { push @SI, '<si><t xml:space="preserve">' . enc($_[0]) . '</t></si>'; $#SI }

my %FILE = (faq=>1, dash=>2, res=>3, smoking=>4, diabetes=>5, obesity=>6, exo=>7, exe=>8, us=>9);
my %NAME; { my $wb = slurp("$D/xl/workbook.xml"); my @n = map { dec($_) } $wb =~ /<sheet name="([^"]*)"/g; $NAME{$_} = $n[$FILE{$_}-1] for keys %FILE; }
die "unexpected sheet order\n" unless $NAME{dash} eq 'data entry DASHBOARD' && $NAME{obesity} eq 'BMI>30' && $NAME{us} eq 'US example';
# each sheet: text before and after the rows, and rows of cells {r, a (other attributes), t, fa, f, v}
my %S;
sub parse_cells { my @c; my $x = shift;
  while ($x =~ m{<c ([^>]*?)(?:/>|>(.*?)</c>)}gs) { my ($a, $b) = ($1, $2 // ''); my %c;
    $a =~ s/\s*\br="([^"]*)"// and $c{r} = $1; $a =~ s/\s*\bt="([^"]*)"// and $c{t} = $1; $a =~ s/^\s+//; $c{a} = $a;
    if ($b =~ s{<f([^>]*?)(?:/>|>(.*?)</f>)}{}s) { $c{fa} = $1; $c{f} = dec($2 // '') }
    if ($b =~ s{<v[^>]*>(.*?)</v>}{}s) { $c{v} = dec($1) }
    die "unhandled cell content $c{r}: $b\n" if $b =~ /\S/ && $b !~ m{^<v/>$};
    push @c, \%c } \@c }
for my $k (keys %FILE) { my $t = slurp("$D/xl/worksheets/sheet$FILE{$k}.xml");
  $t =~ m{^(.*?<sheetData>)(.*)(</sheetData>.*)$}s or die "no data in $k"; my ($pre, $d, $post) = ($1, $2, $3); my @r;
  while ($d =~ m{<row ([^>]*?)(?:/>|>(.*?)</row>)}gs) { my ($a, $b) = ($1, $2 // ''); $a =~ s/\s*\br="(\d+)"//; my $n = $1; $a =~ s/^\s+//; push @r, {n=>$n, a=>$a, c=>parse_cells($b)} }
  $S{$k} = {pre=>$pre, post=>$post, rows=>\@r} }

sub cnum { my $n = 0; $n = $n*26 + ord($_) - 64 for split //, $_[0]; $n }
sub cstr { my $n = shift; my $s = ''; while ($n) { my $r = ($n-1) % 26; $s = chr(65+$r) . $s; $n = int(($n-1)/26) } $s }
sub split_ref { $_[0] =~ /^([A-Z]+)(\d+)$/ or die "bad ref $_[0]"; ($1, $2) }
sub row_of { my ($sh, $n) = @_; (grep { $_->{n} == $n } @{$S{$sh}{rows}})[0] }
sub find_cell { my ($sh, $ref) = @_; my (undef, $n) = split_ref($ref); my $row = row_of($sh, $n) or return; (grep { $_->{r} eq $ref } @{$row->{c}})[0] }
sub cell { find_cell(@_) || die "missing cell $_[0]!$_[1]\n" }
sub get_cell { my ($sh, $ref) = @_; my $c = find_cell($sh, $ref); return $c if $c; my ($col, $n) = split_ref($ref);
  my $row = row_of($sh, $n);
  if (!$row) { $row = {n=>$n, a=>'', c=>[]}; @{$S{$sh}{rows}} = sort { $a->{n} <=> $b->{n} } @{$S{$sh}{rows}}, $row }
  $row->{a} =~ s/\s*\bspans="[^"]*"//; $c = {r=>$ref, a=>''};
  @{$row->{c}} = sort { cnum((split_ref($a->{r}))[0]) <=> cnum((split_ref($b->{r}))[0]) } @{$row->{c}}, $c; $c }
sub text { my $c = shift; my $v = $c->{v}; $v = si_text($SI[$v]) if defined $v && ($c->{t} // '') eq 's'; $v }
sub cur { my $c = shift; defined $c->{f} && length $c->{f} ? "=$c->{f}" : text($c) }

# ---------- editing ----------
my @LOG;  # [sheet key, cell, old, new]
sub clear { my $c = shift; delete @$c{qw(t f fa v)} }
sub set_text { my ($sh, $ref, $x) = @_; my $c = cell($sh, $ref); my $o = cur($c); clear($c); $c->{t} = 's'; $c->{v} = add_string($x); push @LOG, [$sh, $ref, $o, $x] }
sub set_num { my ($sh, $ref, $x) = @_; my $c = cell($sh, $ref); my $o = cur($c); clear($c); $c->{v} = 0+$x; push @LOG, [$sh, $ref, $o, 0+$x] }
sub put_formula { my ($sh, $ref, $f, $style) = @_; my $c = get_cell($sh, $ref); my $o = cur($c); clear($c); $c->{f} = $f; $c->{fa} = ''; $c->{v} = 0;
  if (defined $style) { $c->{a} =~ s/\s*\bs="\d+"//; $c->{a} = qq(s="$style" $c->{a}) } push @LOG, [$sh, $ref, $o, "=$f"] }

# recompute every formula; returns the number of cached values that differ
sub recalc { my (%V, %F, %C, %memo); my $ev;
  my $REF = qr/(?:('(?:[^']|'')+'|[A-Za-z_][\w.]*)!)?(\$?)([A-Z]{1,3})(\$?)(\d+)(?![\w(])/;
  for my $k (keys %S) { my %m; my $nm = $NAME{$k};
    for my $c (map { @{$_->{c}} } @{$S{$k}{rows}}) { my $id = "$nm|$c->{r}"; $C{$id} = $c; $V{$id} = text($c) if defined $c->{v};
      next unless defined $c->{f}; my $f = $c->{f};
      if ($c->{fa} =~ /t="shared"/) { my ($si) = $c->{fa} =~ /si="(\d+)"/;
        if (length $f) { $m{$si} = [$f, split_ref($c->{r})] }
        else { my ($mf, $mc, $mr) = @{$m{$si} or die "no master $id"}; my ($cc, $cr) = split_ref($c->{r}); my ($dc, $dr) = (cnum($cc)-cnum($mc), $cr-$mr);
          ($f = $mf) =~ s{$REF}{ ($1 ? "$1!" : '') . $2 . ($2 ? $3 : cstr(cnum($3)+$dc)) . $4 . ($4 ? $5 : $5+$dr) }ge } }
      $F{$id} = $f } }
  my $rng = sub { my ($s, $c1, $r1, $c2, $r2) = @_; map { my $c = cstr($_); map { $ev->($s, "$c$_") } $r1..$r2 } $c1..$c2 };
  my $SUM = sub { my $t = 0; $t += $_ for grep { defined && /^-?[\d.]+(?:[eE][-+]?\d+)?$/ } @_; $t };
  $ev = sub { my ($s, $r) = @_; my $id = "$s|$r"; return $memo{$id} if exists $memo{$id};
    return $memo{$id} = $V{$id} // 0 unless exists $F{$id};
    my $nm = sub { my $x = shift; return $s unless $x; $x =~ s/^'|'$//g; $x =~ s/''/'/g; $x }; my @A; my $e = $F{$id};
    $e =~ s{(?:('(?:[^']|'')+'|[A-Za-z_][\w.]*)!)?\$?([A-Z]{1,3})\$?(\d+):\$?([A-Z]{1,3})\$?(\d+)}{ push @A, [$nm->($1), cnum($2), $3, cnum($4), $5]; "\$rng->(\@{\$A[$#A]})" }ge;
    $e =~ s{$REF}{ push @A, [$nm->($1), "$3$5"]; "\$ev->(\@{\$A[$#A]})" }ge; $e =~ s/\bSUM\(/\$SUM->(/g; $e =~ s/\^/**/g;
    no warnings; my $x = eval $e; if ($@) { die "formula $id: $F{$id}: $@" unless $@ =~ /division by zero/; $x = '#DIV/0!' } $memo{$id} = $x };
  my $changed = 0;
  for my $id (keys %F) { my $x = $ev->(split /\|/, $id, 2); my $c = $C{$id}; my $old = $V{$id};
    my $num = defined $x && $x =~ /^-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?$/;
    my $same = defined $old && ($num && $old =~ /^-?[\d.]+(?:[eE][-+]?\d+)?$/ ? abs($old-$x) <= 1e-9*(abs($x) > 1 ? abs $x : 1) : $old eq $x); $changed++ unless $same;
    if ($num) { delete $c->{t}; $c->{v} = $same ? $old : sprintf('%.17g', $x) } else { $c->{t} = $x =~ /^#/ ? 'e' : 'str'; $c->{v} = $x } }
  (scalar(keys %F), $changed, sub { $ev->($NAME{$_[0]}, $_[1]) }) }
{ my ($n, $ch) = recalc(); print "original: $n formulas, $ch differ from the values Excel saved\n"; die "formula check failed\n" if $ch }

# 1. odds ratios and their references
my %OR = map { ("$_->{riskFactor}|$_->{outcome}" => $_) } @{$U->{orUpdates}}; my %done;
sub append_ref { my ($sh, $x) = @_; my $L = (sort { $b->{n} <=> $a->{n} } grep { my $n = $_->{n}; my $c = (grep { $_->{r} eq "A$n" } @{$_->{c}})[0]; $c && length(cur($c) // '') } @{$S{$sh}{rows}})[0];
  my $l = $L->{n}; my $n = $l+1; die "row $n in use on $sh\n" if row_of($sh, $n) && grep { defined $_->{v} } @{row_of($sh, $n)->{c}};
  @{$S{$sh}{rows}} = grep { $_->{n} != $n } @{$S{$sh}{rows}};
  my @c = map { my %x = %$_; $x{r} =~ s/\d+$/$n/; \%x } @{$L->{c}}; clear($_) for grep { $_->{r} ne "A$n" } @c;
  @{$S{$sh}{rows}} = sort { $a->{n} <=> $b->{n} } @{$S{$sh}{rows}}, {n=>$n, a=>$L->{a}, c=>\@c};
  if ($S{$sh}{post} =~ /<mergeCell ref="A$l:([A-Z]+)$l"\/>/) { my $e = $1; $S{$sh}{post} =~ s{<mergeCells count="(\d+)">(.*?)</mergeCells>}{'<mergeCells count="'.($1+1).qq(">$2<mergeCell ref="A$n:$e$n"/></mergeCells>)}se }
  my $o = $c[0]; clear($o); $S{$sh}{pre} =~ s/(<dimension ref="[^"]*?)(\d+)"/$1.($2 < $n ? $n : $2).'"'/e; set_text($sh, "A$n", $x) }
for (['obesity',10,'Pre-eclampsia','A38'], ['obesity',15,'Infant death (0-1y)','A42'], ['obesity',33,'Asthma / Wheezing','A50'], ['obesity',34,'Overweight / Obesity','A51','Child overweight or obesity'],
     ['smoking',29,'Sudden infant death','A50'], ['diabetes',13,'All major congenital anomalies','A25'], ['diabetes',12,'Preterm birth','A24'], ['diabetes',11,'Perinatal death','A23'],
     ['diabetes',10,'Stillbirth',''], ['obesity',16,'Large for gestational age','A43'], ['obesity',17,'Macrosomia > 4,000 g','A44'], ['smoking',11,'Placenta previa','A40'],
     ['smoking',25,'Clubfoot',''], ['smoking',27,'Craniosynostosis','+A45'], ['smoking',34,'Acute lymphoblastic leukemia','A54'],
     ['smoking',28,'Gastroschisis',''], ['smoking',21,'Cleft palate','A47'], ['smoking',22,'Cleft lip with or without palate','A48','Cleft lip with or without cleft palate'],
     ['smoking',32,'Overweight','A53','Child overweight'], ['smoking',33,'Obesity','-','Child obesity'],
     # one reference covers the six heart defect rows: written once, with cardiovascular defect ("-": no reference cell for this row)
     ['diabetes',9,'Pre-eclampsia','A22'], ['diabetes',14,'Cardiovascular defect','A26'], ['diabetes',15,'d-transposition of the great arteries','-'], ['diabetes',16,'Atrioventricular septal defects','-'],
     ['diabetes',17,'Tetralogy of Fallot','-'], ['diabetes',18,'Hypoplastic left heart S.','-','Hypoplastic left heart syndrome'], ['diabetes',19,'Coarctation of aorta','-']) {
  my ($sh, $r, $name, $rc, $app) = @$_; $app //= $name; (my $l = cur(cell($sh, "A$r"))) =~ s/^\s+|\s+$//g; die "$sh row $r is $l\n" unless $l eq $name;
  my $o = $OR{"$sh|$app"} or die $app; $done{"$sh|$app"} = 1; set_num($sh, "D$r", $o->{or}); set_num($sh, "F$r", $o->{lo}); set_num($sh, "H$r", $o->{hi});
  next if $rc eq '-';
  if ($rc =~ s/^\+//) { (my $t = cur(cell($sh, $rc))) =~ s/\s+$//; set_text($sh, $rc, "$t $o->{note}") } elsif ($rc) { set_text($sh, $rc, "$o->{ref} $o->{note}") } else { append_ref($sh, "$o->{ref} $o->{note}") } }
for (keys %OR) { die "no cell known for odds ratio $_\n" unless $done{$_} }

# 2. default exposure prevalences (stored as proportions) and outcome prevalences, with references
for my $i (0..$#{$U->{rfDefaults}}) { my $d = $U->{rfDefaults}[$i]; die 'order' unless $d->{riskFactor} eq (qw(smoking diabetes obesity))[$i];
  set_num('dash', 'E'.(8+$i), sprintf('%.6g', $d->{prev}/100)); set_text('dash', 'A'.(62+$i), $d->{exposureRef}) }
for my $o (@{$U->{outcomeDefaults}}) { my $c = "B$o->{row}"; die "$c is not $o->{from}\n" unless cur(cell('dash', $c)) == $o->{from}; set_num('dash', $c, $o->{prev});
  my @m = grep { index(cur($_->{c}[0]) // '', $o->{refStartsWith}) == 0 } grep { $_->{n} > 61 && @{$_->{c}} } @{$S{dash}{rows}}; die "reference for $c\n" unless @m == 1; set_text('dash', "A$m[0]{n}", $o->{ref}) }

# 3. cases prevented: potential impact fraction (shared master formula; relative references carry down)
for my $sh (qw(smoking diabetes obesity)) { my $c = cell($sh, 'AB9'); my $f = 'K9*(B$6*AA$6*(D9-1))/(1+B$6*(D9-1))'; push @LOG, [$sh, 'AB9 and below', cur($c), "=$f"]; $c->{f} = $f }

# 4. blank region, 0% reduction
set_text('dash', 'B4', ''); set_num($_, 'AA6', 0) for qw(smoking diabetes obesity);

# 5. child outcomes renamed
set_text($_->[0], $_->[1], $U->{renameOutcomes}{$_->[2]}) for ['dash','A55',55], ['dash','A56',56], ['dash','A57',57], ['obesity','A34',55], ['smoking','A32',56], ['smoking','A33',57], ['res','A55',55], ['res','A56',56], ['res','A57',57];

# 6. notes on outcomes the app leaves out or shows as a fraction only
my $NX = 'Note (2026): the PEACE web app leaves this outcome out, because it mostly occurs without a birth, so case counts per birth do not apply.';
my $NE = 'Note (2026): measured per pregnancy, not per birth, so the PEACE web app shows the attributable fraction only.';
for (['H66',$NX,'Female infertility'], ['H74',$NX,'Spontaneous abortion'], ['H67',$NE,'Ectopic pregnancy']) { my ($ref, $x, $l) = @$_; (my $a = $ref) =~ s/H/A/; die $ref unless index(cur(cell('dash', $a)), $l) == 0;
  die "$ref exists\n" if find_cell('dash', $ref); get_cell('dash', $ref); set_text('dash', $ref, $x) }

# styles: case counts (#,##0), bold, wrapped text
my $st = slurp("$D/xl/styles.xml"); my ($CNT, $BOLD, $WRAP, $INT, $DEC);
{ $st =~ m{<cellXfs count="(\d+)">(.*?)</cellXfs>}s or die; my $body = $2; my @x = $body =~ m{(<xf\b[^>]*?/>|<xf\b.*?</xf>)}gs; my $b = $x[409]; $b =~ s/numFmtId="\d+"/numFmtId="3"/; $b =~ s/ applyNumberFormat="\d"//; $b =~ s/<xf /<xf applyNumberFormat="1" /;
  $st =~ m{<fonts count="(\d+)"} or die; my $font = $1; $st =~ s{<fonts count="\d+"(.*?)</fonts>}{'<fonts count="'.($font+1).qq("$1<font><b/><sz val="11"/><name val="Calibri"/><family val="2"/></font></fonts>)}se;
  my $dec = 900; $dec++ while $st =~ /numFmtId="$dec"/; $st =~ s{<numFmts count="(\d+)">}{'<numFmts count="'.($1+1).qq("><numFmt numFmtId="$dec" formatCode="0.0"/>)}e or die 'numFmts';
  ($CNT, $BOLD, $WRAP, $INT, $DEC) = map { @x+$_ } 0..4;
  $body .= $b . qq(<xf numFmtId="0" fontId="$font" fillId="0" borderId="0" xfId="0" applyFont="1" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf>) . '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf>' . join('', map { qq(<xf numFmtId="$_" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>) } 3, $dec);
  my $n = @x+5; $st =~ s{<cellXfs count="\d+">.*?</cellXfs>}{<cellXfs count="$n">$body</cellXfs>}s; spew("$D/xl/styles.xml", $st) }

# 6b. US example: odds ratios linked to the Smoking sheet, and attributable cleft cases for each state
die 'US example layout' unless cur(cell('us','K5')) eq 'Alabama' && cur(cell('us','B5')) eq 'Alabama' && cur(cell('us','K55')) eq cur(cell('us','B55'));
set_text('us', 'H1', 'OR, cleft lip with or without palate (Smoking sheet)'); set_text('us', 'I1', 'OR, cleft palate (Smoking sheet)');
put_formula('us', 'H2', 'Smoking!D22'); put_formula('us', 'I2', 'Smoking!D21');
set_text('us', 'H3', 'Cleft lip with or without palate: cases attributable to smoking'); set_text('us', 'I3', 'Cleft palate: cases attributable to smoking');
for my $r (5..55) { for (['H',22], ['I',21]) { my ($c, $s) = @$_; put_formula('us', "$c$r", "\$C$r*Smoking!\$B\$$s/10000*(\$L$r/100*($c\$2-1))/(1+\$L$r/100*($c\$2-1))", $CNT) } }
get_cell('us', 'B61'); set_text('us', 'B61', 'Total, 50 states and District of Columbia'); my ($c55) = cell('us','C55')->{a} =~ /s="(\d+)"/;
put_formula('us', 'C61', 'SUM(C5:C55)', $c55); $S{us}{pre} =~ s{(<col min="3" max="3" width=")[\d.]+(")}{${1}16$2} or die 'US example column C'; # the total needs a wider column
 put_formula('us', "${_}61", "SUM(${_}5:${_}55)", $CNT) for qw(H I);
get_cell('us', 'B1'); set_text('us', 'B1', q{Illustrative only (2026): attributable cleft cases = births x cleft prevalence (Smoking sheet, per 10,000) x PAF, with PAF from Levin's formula using the odds ratios on the Smoking sheet. The exposure in column L is smoking among women of childbearing age, which is higher than smoking during pregnancy, so these counts overstate the cases attributable to smoking in pregnancy. The previous relative risks (1.31 and 1.49) had no source in the workbook. Territories have no smoking data and are left blank.});

# 6c. added odds ratios: rows inserted after afterRow; everything below, and every reference to it, shifts down
# (afterRow is a row of the original sheet, so the lowest block comes first in updates.json)
for my $A (@{$U->{orAdditions}}) { my $sh = $A->{riskFactor}; my $at = $A->{afterRow}+1; my $n = @{$A->{rows}}; my $nm = $NAME{$sh};
  my $sr = sub { my ($f, $on) = @_; $f =~ s{(?:('(?:[^']|'')+'|[A-Za-z_][\w.]*)!)?(\$?)([A-Z]{1,3})(\$?)(\d+)(?![\w(])}{ my ($q, $a, $b, $c, $r) = ($1, $2, $3, $4, $5); my $t = $q // ''; $t =~ s/^'|'$//g; $r += $n if ($q ? $t eq $nm : $on) && $r >= $at; ($q ? "$q!" : '') . "$a$b$c$r" }ge; $f };
  my $sa = sub { my $x = shift; $x =~ s/(\$?[A-Z]+\$?)(\d+)/$1.($2 >= $at ? $2+$n : $2)/ge; $x };
  for my $k (keys %S) { for my $row (@{$S{$k}{rows}}) { for my $c (@{$row->{c}}) { $c->{f} = $sr->($c->{f}, $k eq $sh) if length($c->{f} // ''); next unless $k eq $sh;
        $c->{fa} =~ s/ref="([^"]*)"/'ref="'.$sa->($1).'"'/e if $c->{fa}; $c->{r} = $sa->($c->{r}) }
      $row->{n} += $n if $k eq $sh && $row->{n} >= $at } }
  for ($S{$sh}{pre}, $S{$sh}{post}) { s/((?:<mergeCell|<conditionalFormatting|<dimension|<selection)\b[^>]*>)/my $t = $1; $t =~ s{((?:ref|sqref|activeCell)=")([^"]*)"}{$1.$sa->($2).'"'}ge; $t/ge }
  for my $g (slurp("$D/xl/worksheets/_rels/sheet$FILE{$sh}.xml.rels") =~ m{drawings/(drawing\d+\.xml)}g) { my $x = slurp("$D/xl/drawings/$g"); $x =~ s{(<xdr:row>)(\d+)}{$1.($2 >= $at-1 ? $2+$n : $2)}ge; spew("$D/xl/drawings/$g", $x) }
  for (@LOG) { $_->[1] = $sa->($_->[1]) if $_->[0] eq $sh && $_->[1] =~ /^[A-Z]+\d+$/ }
  my %FORM = (K=>'B{r}*B$4/10000', M=>'(B$6*(D{r}-1))/((1+B$6*(D{r}-1)))', O=>'(B$6*(F{r}-1))/((1+B$6*(F{r}-1)))', Q=>'(B$6*(H{r}-1))/((1+B$6*(H{r}-1)))', T=>'M{r}*$K{r}', V=>'O{r}*$K{r}', X=>'Q{r}*$K{r}', AA=>'T{r}-AB{r}', AB=>'K{r}*(B$6*AA$6*(D{r}-1))/(1+B$6*(D{r}-1))');
  my $T = row_of($sh, $A->{afterRow});
  for my $i (0..$n-1) { my $o = $A->{rows}[$i]; my $r = $at+$i; my %v = (D=>$o->{or}, F=>$o->{lo}, H=>$o->{hi}); (my $l = cur(cell('dash', "A$o->{deRow}"))) =~ s/\s+$//; die $l unless $l eq $o->{outcome};
    my @c = map { my %x = %$_; my ($col) = split_ref($x{r}); $x{r} = "$col$r";
      if ($col eq 'B') { clear(\%x); $x{f} = "'data entry DASHBOARD'!B$o->{deRow}"; $x{fa} = ''; $x{v} = 0 } elsif ($FORM{$col}) { clear(\%x); ($x{f} = $FORM{$col}) =~ s/\{r\}/$r/g; $x{fa} = ''; $x{v} = 0 }
      elsif ($v{$col}) { clear(\%x); $x{v} = $v{$col} } elsif ($col eq 'A' || $col eq 'J') { clear(\%x) } \%x } @{$T->{c}};
    @{$S{$sh}{rows}} = sort { $a->{n} <=> $b->{n} } @{$S{$sh}{rows}}, {n=>$r, a=>$T->{a}, c=>\@c};
    set_text($sh, "A$r", $o->{outcome}); push @LOG, [$sh, "$_$r", undef, $v{$_}] for qw(D F H);
    for (['D','T'], ['E','M']) { my ($c, $s) = @$_; die "results cell $c$o->{deRow} in use\n" if defined cell('res', "$c$o->{deRow}")->{f}; put_formula('res', "$c$o->{deRow}", "'$nm'!$s$r") } }
  append_ref($sh, "$A->{ref} $A->{note}") }

# 7. text corrections in all strings
for (@{$U->{replaceText}}) { my ($f, $r) = @$_{qw(find replace)}; $r = "'bias factor' field on the data entry dashboard" if $r =~ /Population inputs/; my $hits = 0;
  for my $si (@SI) { next if index(si_text($si), $f) < 0; $hits++;
    while ((my $a = index(si_text($si), $f)) >= 0) { my $b = $a + length $f; my ($pos, $first) = (0, 1);
      $si =~ s{<t(?:\s[^>]*)?>(.*?)</t>}{ my $x = dec($1); my ($s0, $s1) = ($pos, $pos + length $x); $pos = $s1;
        if ($s1 > $a && $s0 < $b) { my $l = $a > $s0 ? substr($x, 0, $a-$s0) : ''; my $rt = $s1 > $b ? substr($x, $b-$s0) : ''; $x = $l . ($first ? $r : '') . $rt; $first = 0 } '<t xml:space="preserve">' . enc($x) . '</t>' }gse;
      $si =~ s{<r>(?:<rPr>(?:(?!</rPr>).)*</rPr>)?<t[^>]*></t></r>}{}gs }  # Excel refuses a file with an empty text run
    }
  print "text not found: $f\n" unless $hits; push @LOG, ['(all sheets)', 'text', $f, $r] if $hits }

# taller rows where a reference no longer fits (merged cells do not grow by themselves)
for (['smoking',37], ['diabetes',27], ['obesity',36], ['dash',61]) { my ($sh, $from) = @$_;
  for my $row (grep { $_->{n} > $from } @{$S{$sh}{rows}}) { my $c = (grep { $_->{r} eq "A$row->{n}" } @{$row->{c}})[0] or next; my $h = 4 + 18.5*(1 + int(length(text($c) // '')/($sh eq 'dash' ? 170 : 200)));
    $row->{a} =~ s/\bht="([^"]*)"/'ht="'.($1 > $h ? $1 : $h).'"'/e; $row->{a} .= ' customHeight="1"' if $row->{a} =~ /\bht=/ && $row->{a} !~ /customHeight/ } }

# Diabetes sheet: two decimals for the heart defect odds ratios, and a wider column F, where the lower limits did not fit
{ my %new; my $t = slurp("$D/xl/styles.xml"); $t =~ m{<cellXfs count="\d+">(.*?)</cellXfs>}s or die; my $body = $1; my @x = $body =~ m{(<xf\b[^>]*?/>|<xf\b.*?</xf>)}gs;
  for my $r (19..26) { for my $c (map { cell('diabetes', "$_$r") } qw(D F H)) { my ($s) = $c->{a} =~ /\bs="(\d+)"/ or die "no style $c->{r}\n";
      $new{$s} //= do { (my $y = $x[$s]) =~ s/numFmtId="\d+"/numFmtId="2"/; push @x, $y; $#x }; $c->{a} =~ s/\bs="\d+"/s="$new{$s}"/ } }
  $t =~ s{<cellXfs count="\d+">.*?</cellXfs>}{'<cellXfs count="'.@x.'">'.join('', @x).'</cellXfs>'}se; spew("$D/xl/styles.xml", $t);
  $S{diabetes}{pre} =~ s{(<col min="6" max="6" width=")[\d.]+(")}{${1}7.7265625$2} or die 'column F' }

# ---------- values, then writing ----------
my ($nf, $nc, $val) = recalc(); print "updated: $nf formulas, $nc values changed\n";
for my $k (keys %S) { my $x = join '', map { my $row = $_; "<row r=\"$row->{n}\"" . ($row->{a} ? " $row->{a}" : '') . '>' . join('', map { my $c = $_; (my $a = $c->{a}) =~ s/\s+$//;
      "<c r=\"$c->{r}\"" . ($a ? " $a" : '') . (defined $c->{t} ? " t=\"$c->{t}\"" : '') . '>' . (defined $c->{f} ? "<f$c->{fa}>" . enc($c->{f}) . '</f>' : '') . (defined $c->{v} ? '<v>' . enc($c->{v}) . '</v>' : '') . '</c>' } @{$row->{c}}) . '</row>' } @{$S{$k}{rows}};
  spew("$D/xl/worksheets/sheet$FILE{$k}.xml", $S{$k}{pre} . $x . $S{$k}{post}) }

# 8. new sheets. Rows are lists of values; [value, style] sets a style
sub sheet { my ($cols, $freeze, $rows, $merge) = @_; my $i = 0; my $x = '';
  for my $row (@$rows) { $i++; $x .= "<row r=\"$i\">"; my $j = 0; for my $cell (@$row) { $j++; next unless defined $cell; my ($v, $s) = ref $cell ? @$cell : ($cell); next unless defined $v; my $at = 'r="' . cstr($j) . "$i\"" . (defined $s ? " s=\"$s\"" : '');
      $x .= $v =~ /^-?\d+(?:\.\d+)?$/ && !(defined $s && $s == $WRAP) ? "<c $at><v>$v</v></c>" : "<c $at t=\"s\"><v>" . add_string($v) . '</v></c>' } $x .= '</row>' }
  my $c = ''; my $q = 0; for (@$cols) { $q++; $c .= "<col min=\"$q\" max=\"$q\" width=\"$_\" customWidth=\"1\"/>" }
  '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' . "\n" . '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetViews><sheetView workbookViewId="0">' . ($freeze ? "<pane ySplit=\"$freeze\" topLeftCell=\"A" . ($freeze+1) . '" activePane="bottomLeft" state="frozen"/>' : '') . "</sheetView></sheetViews><cols>$c</cols><sheetData>$x</sheetData>"
  . (@{$merge||[]} ? '<mergeCells count="' . @$merge . '">' . join('', map { "<mergeCell ref=\"$_\"/>" } @$merge) . '</mergeCells>' : '') . '</worksheet>' }
my $P = $U->{exposurePresets}; my %by; for my $id (qw(smoking obesity)) { $by{$_->{code}}{$id} = $_ for grep { $_->{code} } @{$P->{$id}{options}} }
my %name = map { ($_->[0] => $_->[1]) } @{$B->{countries}}; my %births = map { ($_->[0] => $_->[2]) } @{$B->{countries}};
for my $c (keys %by) { $name{$c} //= ($by{$c}{smoking} || $by{$c}{obesity})->{label} }
my @reg = ((map { ['Smoking', $_] } grep { !$_->{code} } @{$P->{smoking}{options}}), map { ['Pre-gestational diabetes', $_] } @{$P->{diabetes}{options}});
my @H = map { [$_, $BOLD] } 'Country or area', "Projected births, $B->{year}", 'Smoking during pregnancy (%)', '95% low', '95% high', 'Smoking estimate', 'Obesity, all women 18+ (%)', '95% low', '95% high';
my @rows = (\@H, map { my $c = $_; my ($s, $o) = @{$by{$c} || {}}{qw(smoking obesity)}; [$name{$c}, [$births{$c}, $INT], $s ? ((map { [$_, $DEC] } @$s{qw(prev lo hi)}), $s->{modelled} ? 'modelled' : 'pooled from studies') : (undef) x 4, $o ? (map { [$_, $DEC] } @$o{qw(prev lo hi)}) : ()] } sort { $name{$a} cmp $name{$b} } keys %name);
my $nc2 = @rows - 1; my $n0 = @rows + 2;
push @rows, [], [['Regional estimates', $BOLD]], [map { [$_, $BOLD] } 'Region', 'Risk factor', 'Prevalence (%)', '95% low', '95% high'], (map { [$_->[1]{label}, $_->[0], map { [$_, $DEC] } @{$_->[1]}{qw(prev lo hi)}] } @reg), [], [['Using these figures, and sources', $BOLD]];
my @merge; for my $t ('To use a figure, type it in the "data entry DASHBOARD" sheet: births in B5; smoking, diabetes and obesity prevalence in E8, E9 and E10 as a percentage (for example 4.6%). National data on pregnant women are preferable to any figure on this sheet.',
    $B->{note}, "$P->{smoking}{note}", "$P->{obesity}{note}", "$P->{diabetes}{note} $P->{diabetes}{caution}") { push @rows, [[$t, $WRAP]]; push @merge, 'A' . @rows . ':I' . @rows }
my $est = sheet([38,25,16,10,10,20,16,10,10], 1, \@rows, \@merge);
$est =~ s{<row r="(\d+)">(?=<c r="A\d+" s="$WRAP")}{'<row r="'.$1.'" ht="'.(3 + 15.5*(1 + int(length($rows[$1-1][0][0])/165))).'" customHeight="1">'}ge; # merged cells do not grow to fit their text
my @corr = ([['PEACE workbook: corrections applied in 2026 (matching the PEACE web app, https://ldbotto.github.io/peace-tool/)', $BOLD]],
  ["Cases prevented now use the potential impact fraction: K x p x r x (RR - 1) / [1 + p(RR - 1)], where p is the adjusted exposure prevalence and r the reduction. The earlier formula, expected cases x [PAF(p) - PAF(p\x{2032})], understated cases prevented by a factor of 1 / [1 + p\x{2032}(RR - 1)]."],
  ["Odds ratios: this workbook uses each odds ratio directly as a relative risk in Levin\x{2019}s formula. The web app, by default, converts odds ratios to relative risks for the outcome and exposure prevalence entered (Zhang\x{2013}Yu), which lowers the estimates for common outcomes (10% or more) and leaves rare outcomes such as congenital anomalies practically unchanged. With the conversion switched off, the app gives the same results as this workbook."],
  ['Births and exposure prevalence by country or region, as offered in the web app, are on the "Country estimates" sheet.'], [], [map { [$_, $BOLD] } 'Sheet', 'Cell', 'Previous value', 'New value'],
  map { my $l = $_; [map { [defined $_ && length $_ ? $_ : '(empty)', $WRAP] } $NAME{$l->[0]} // $l->[0], @$l[1..3]] } @LOG);
spew("$D/xl/worksheets/sheet10.xml", $est); spew("$D/xl/worksheets/sheet11.xml", sheet([26,14,70,70], 0, \@corr));

{ my $u = @SI; $sst =~ s{(<sst[^>]*>).*</sst>}{$1 . join('', @SI) . '</sst>'}se; $sst =~ s/ count="\d+"//; $sst =~ s/uniqueCount="\d+"/uniqueCount="$u"/; spew("$D/xl/sharedStrings.xml", $sst) }

sub edit { my ($f, @r) = @_; my $t = slurp("$D/$f"); while (my ($a, $b) = splice @r, 0, 2) { my $i = index $t, $a; die "$f: $a not found\n" if $i < 0; substr($t, $i, length $a) = $b } spew("$D/$f", $t) }
my $R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet';
{ my $t = slurp("$D/xl/_rels/workbook.xml.rels"); $t =~ s{<Relationship [^>]*Target="calcChain\.xml"/>}{}; spew("$D/xl/_rels/workbook.xml.rels", $t); $t = slurp("$D/[Content_Types].xml"); $t =~ s{<Override PartName="/xl/calcChain\.xml"[^>]*/>}{}; spew("$D/[Content_Types].xml", $t); unlink "$D/xl/calcChain.xml" }
edit('xl/_rels/workbook.xml.rels', '</Relationships>', qq(<Relationship Id="rId98" Type="$R" Target="worksheets/sheet10.xml"/><Relationship Id="rId99" Type="$R" Target="worksheets/sheet11.xml"/></Relationships>));
edit('[Content_Types].xml', '</Types>', join('', map { qq(<Override PartName="/xl/worksheets/sheet$_.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>) } 10, 11) . '</Types>');
edit('xl/workbook.xml', '<calcPr calcId="191029"/>', '<calcPr calcId="191029" fullCalcOnLoad="1"/>', '</sheets>', '<sheet name="Country estimates" sheetId="37" r:id="rId98"/><sheet name="Corrections 2026" sheetId="38" r:id="rId99"/></sheets>');

my @f; find({no_chdir=>1, wanted=>sub { push @f, substr($_, length($D)+1) if -f }}, $D); @f = ('[Content_Types].xml', grep { $_ ne '[Content_Types].xml' } sort @f);
my $z = IO::Compress::Zip->new($out, Name=>$f[0], Method=>ZIP_CM_DEFLATE) or die $ZipError;
for my $i (0..$#f) { $z->newStream(Name=>$f[$i], Method=>ZIP_CM_DEFLATE) if $i; open my $h, '<:raw', "$D/$f[$i]" or die; local $/; $z->print(scalar <$h>) } $z->close;
print scalar(@LOG), " cell changes; $nc2 countries and areas; written $out\n";
