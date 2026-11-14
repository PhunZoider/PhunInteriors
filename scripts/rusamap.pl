#!/usr/bin/perl
# Build the Real USA copy of the map from the real one.
#
#   perl scripts/rusamap.pl <phuninteriors map dir> <output dir>
#
# Real USA (workshop 3829712469) is a world of its own and has land on our
# cells, so its players get the same lotpacks renamed SHIFT_CELLS cells south,
# clear of it, with lots=Real USA Country. The why is in
# shared/PhunInteriors/site.lua, which is also where the shift is stated: this
# reads it from there, so the map and the registry cannot disagree.
#
# A cell's position is in its FILE NAMES only. Everything inside a lotheader,
# lotpack and chunkdata is relative to the cell (scripts/tiles.pl and rooms.pl
# both take the cell from the name), which is what makes a move a rename. The
# RV Interior patch for Real USA (3834461809) relocates that mod the same way.
#
# objects.lua is the one file with world coordinates in it, and every `y =`
# there is shifted. roomtones.lua is copied as it is.
#
# The output is GENERATED. deploy.cmd writes it into the deployed
# PhunInteriorsRealUSA mod on every deploy and it is not tracked; edit the real
# map and redeploy.
use strict;
use warnings;
use File::Copy qw(copy);
use File::Path qw(make_path remove_tree);

my ($src, $dst) = @ARGV;
die "usage: rusamap.pl <map dir> <output dir>\n" unless $src && $dst;
# deploy.cmd hands over Windows paths, and the perl it finds is usually Git's
# msys one, which does not take a backslash as a separator.
s{\\}{/}g for $src, $dst;
die "$src is not a map folder (no map.info)\n" unless -f "$src/map.info";

# Find site.lua relative to this script, not the working directory, so the
# deploy wrapper can call it from anywhere.
(my $here = $0) =~ s{[\\/][^\\/]*$}{};
$here = '.' if $here eq $0;
my $site = "$here/../Contents/mods/PhunInteriors/common/media/lua/shared/PhunInteriors/site.lua";
open(my $s, '<', $site) or die "cannot read $site: $!\n";
my $cells;
while (<$s>) {
    if (/^Site\.SHIFT_CELLS\s*=\s*(\d+)/) { $cells = $1; last }
}
close $s;
die "no Site.SHIFT_CELLS line in $site\n" unless defined $cells;
my $dy = $cells * 256;

remove_tree($dst) if -d $dst;
make_path($dst);
die "cannot create $dst\n" unless -d $dst;

opendir(my $dh, $src) or die "cannot list $src: $!\n";
my ($moved, $maxY) = (0, 0);
for my $f (sort readdir $dh) {
    next if $f =~ /^\./;
    my $out;
    if ($f =~ /^(world_)(\d+)_(\d+)(\.lotpack)$/
        || $f =~ /^()(\d+)_(\d+)(\.lotheader)$/
        || $f =~ /^(chunkdata_)(\d+)_(\d+)(\.bin)$/) {
        my $y = $3 + $cells;
        $maxY = $y if $y > $maxY;
        $out = "$1$2_$y$4";
        $moved++;
    } elsif ($f eq 'map.info' || $f eq 'objects.lua') {
        next;    # written below
    } elsif (-f "$src/$f") {
        $out = $f;
    } else {
        warn "skipping $f: not a file\n";
        next;
    }
    copy("$src/$f", "$dst/$out") or die "copy $f: $!\n";
}
closedir $dh;
die "no cells found in $src\n" unless $moved;

open(my $mi, '>', "$dst/map.info") or die "map.info: $!\n";
print $mi "title=PhunInteriors (Real USA)\n";
print $mi "lots=Real USA Country\n";
print $mi "fixed2x=true\n";
print $mi "description=Instanced vehicle interiors, moved $cells cells south for Real USA\n";
close $mi;

if (-f "$src/objects.lua") {
    open(my $in, '<', "$src/objects.lua") or die "objects.lua: $!\n";
    local $/;
    my $text = <$in>;
    close $in;
    my $n = ($text =~ s/\by\s*=\s*(\d+)/'y = ' . ($1 + $dy)/ge);
    open(my $out, '>', "$dst/objects.lua") or die "objects.lua: $!\n";
    print $out $text;
    close $out;
    print "rusamap: shifted $n zone(s) in objects.lua by $dy\n";
}

printf "rusamap: %d cell file(s) moved %d cells south into %s (southmost cell row %d)\n",
    $moved, $cells, $dst, $maxY;
