#!/usr/bin/env bash
# SPDX-License-Identifier: CC-BY-SA-3.0
# License: Creative Commons Attribution-ShareAlike 3.0 Unported
#          https://creativecommons.org/licenses/by-sa/3.0/
# Copyright: 2012, Bernhard Tittelbach <xro@realraum.at>
# Modifications: 2026, Fabian Hausmann and contributors
# Thanks to malenki on #osm-de@oftc.net for constructive input and nagging me into making this thing useable in the first place
# Thanks to Thomas Friebel who fixed some typos and noted that in some extracted openmtbmaps the numbered image files start with 0001 instead of 0000

# Required software:
# - bash
# - 7z  (debian/ubuntu: apt-get install p7zip-full)
# - mkgmap (preferred) [http://www.mkgmap.org.uk/download/mkgmap.html] OR wine
# - optionally: gmt Linux version [ http://www.gmaptool.eu/pl/content/wersja-dla-linuksa ] OR wine
#

set -o pipefail
shopt -s nullglob

SCRIPT_NAME=${0##*/}
SCRIPT_VERSION="1.1"
ORIG_PWD=$PWD
TMPDIR=""
TMPDIR_CREATED=0
BUILD_DONE=0
OMTBORVELO=""

cleanup()
{
    local rc=$?
    trap - EXIT INT TERM
    if [[ -n $ORIG_PWD && -d $ORIG_PWD ]]; then
        cd -- "$ORIG_PWD" || true
    fi
    if [[ -n $TMPDIR && $TMPDIR != / && -d $TMPDIR ]]; then
        if (( TMPDIR_CREATED )) || (( BUILD_DONE )); then
            rm -rf -- "$TMPDIR"
        elif (( rc != 0 )); then
            printf '\nKept temporary directory for resume: %s\n' "$TMPDIR" >&2
        fi
    fi
    exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

abspath()
{
    if [[ -d $1 ]]; then
        (cd -- "$1" && pwd -P)
    else
        local d b
        d=$(dirname -- "$1")
        b=$(basename -- "$1")
        printf '%s/%s\n' "$(cd -- "$d" && pwd -P)" "$b"
    fi
}

confirm()
{
    local reply
    read -r -n 1 -p "$1 [y/N] " reply
    printf '\n'
    [[ $reply == [yY] ]]
}

usage()
{
    printf '\nUsage: %s [options] <mtb*.exe|velo*.exe> <TYP-file or TYP-style>\n' "$SCRIPT_NAME" >&2
    printf '   as TYP-style you can choose:\n' >&2
    if [[ $OMTBORVELO != openvelomap ]]; then
    printf '   For OpenMTB-maps:\n' >&2
    printf '     clas: Classic layout - optimized for Vista/Legend series.\n' >&2
    printf '     thin: Thinner tracks and pathes - optimized for Gpsmap60/76 series.\n' >&2
    printf '     wide: High contrast layout, like classic but with white forest - optimized for Oregon/Colorado displays.\n' >&2
    printf '     hike: Like classic layout - but optimized for hiking (does not show mtb/bicycle informations).\n' >&2
    printf '     easy: Similar to classic layout - focused on easy readability, not showing mtb/bicycle information except routes.\n' >&2
    fi
    if [[ $OMTBORVELO != openmtbmap ]]; then
    printf '   For OpenVelo-maps:\n' >&2
    printf '     velo: Layout optimized for small GPS screen\n' >&2
    printf '     velw: Wide layout optimized for high DPI screens like Oregon\n' >&2
    printf '     race: Clean layout for road biking. No buildings or features.\n' >&2
    fi
    printf '   or give the path to your own .TYP style file\n' >&2
    printf '\nOptions:\n' >&2
    printf '   -g <path/to/gmt>\n' >&2
    printf '   -m <path/to/mkgmap.jar>\n' >&2
    printf '   -o <path/to/outputdir>\n' >&2
    printf '   -V, --version          Print version and exit\n' >&2
    printf '   -h, --help             Show this help and exit\n\n' >&2
    exit "${1:-1}"
    # descriptions taken from openmtbmap.org  batch files
}

for arg in "$@"; do
    case $arg in
        -h|--help) usage 0 ;;
        -V|--version) printf '%s %s\n' "$SCRIPT_NAME" "$SCRIPT_VERSION"; exit 0 ;;
    esac
done

# convert decimal number to octal number and output as ascii character
chr()
{
    printf "\\$(printf '%03o' "$1")"
}

# use linux-gmt or wine-gmt or set manually
# thanks to luhk @ github for pioniering this
# depends on global array GMT_CMD
setFID()
{
    local fid=$(( $1 ))
    local fidfile=$2
    if (( ${#GMT_CMD[@]} )); then
        "${GMT_CMD[@]}" -wy "$fid" "$fidfile"
    else
        #DIY
        #This is adapted from http://pinns.co.uk/osm/typformat.html
        local high_byte=$(( fid / 256 ))
        local low_byte=$(( fid % 256 ))
        chr "$high_byte" | dd of="$fidfile" bs=1 seek=48 count=1 conv=notrunc &> /dev/null
        chr "$low_byte" | dd of="$fidfile" bs=1 seek=47 count=1 conv=notrunc &> /dev/null
    fi
}

OPT_G=""
OPT_M=""
OPT_O=""
while getopts ":g:m:o:hV" opt; do
    case $opt in
        g) OPT_G=$OPTARG ;;
        m) OPT_M=$OPTARG ;;
        o) OPT_O=$OPTARG ;;
        h) usage 0 ;;
        V) printf '%s %s\n' "$SCRIPT_NAME" "$SCRIPT_VERSION"; exit 0 ;;
        :) printf '\nERROR: Option -%s requires an argument.\n' "$OPTARG" >&2; usage ;;
        *) printf '\nERROR: Unknown option -%s.\n' "$OPTARG" >&2; usage ;;
    esac
done
shift $((OPTIND - 1))

OMTB_EXE=${1:-}
TYPFILE=${2:-}

if (( $# < 2 )); then
    usage
elif [[ ! -f $OMTB_EXE ]]; then
    printf 'ERROR: Input map file does not exist (or is not a file)!\n' >&2
    exit 2
fi

base=${OMTB_EXE##*/}
root=${base%.*}
if [[ $base == mtb* ]]; then
    OMTBORVELO=openmtbmap
    OMTB_NAME=${root#mtb}
elif [[ $base == velo* ]]; then
    OMTBORVELO=openvelomap
    OMTB_NAME=${root#velo}
else
    printf '\nERROR: Not a openmtbmap.org or openvelomap.org file ?\n' >&2
    usage
fi

GMT_CMD=()
if [[ -n $OPT_G ]]; then
    GMT_CMD=( "$(abspath "$OPT_G")" )
elif command -v gmt >/dev/null 2>&1; then
    GMT_CMD=( "$(command -v gmt)" )
fi
# if wine exists, this resolves to the executable that a call to wine on the CL would actually use
WINE_EXE=$(command -v wine 2>/dev/null || true)

# NB: If mkgmap is not found, we fall back to using gmt later.
MKGMAP=""
for candidate in "$OPT_M" \
                 /usr/share/mkgmap/mkgmap.jar \
                 /usr/local/share/mkgmap/mkgmap.jar \
                 /usr/share/java/mkgmap.jar \
                 /usr/share/java/mkgmap/mkgmap.jar \
                 "$(command -v mkgmap.jar 2>/dev/null || true)"; do
    if [[ -n $candidate && -f $candidate ]]; then
        MKGMAP=$(abspath "$candidate")
        break
    fi
done

if ! command -v 7z >/dev/null 2>&1; then
    printf '\nERROR: 7z is not installed, but needed to extract openmtbmap downloads !\n' >&2
    exit 3
fi


DESC="${OMTBORVELO}_${OMTB_NAME}"
OMTB_EXE_ABS=$(abspath "$OMTB_EXE")
OMTB_DIR=$(dirname -- "$OMTB_EXE_ABS")
if [[ -n $OPT_O && -d $OPT_O ]]; then
    OUT_DIR=$(abspath "$OPT_O")
    DSTFILENAME="${OUT_DIR}/${DESC}.img"
    TMPDIR="${OUT_DIR}/OMTB_tmp"
else
    DSTFILENAME="${OMTB_DIR}/${DESC}.img"
    TMPDIR="${OMTB_DIR}/OMTB_tmp"
    if [[ -n $OPT_O ]]; then
        printf '\nWarning: -o given but %s is not a directory.\n         Using %s instead..\n\n' "$OPT_O" "$OMTB_DIR"
    fi
fi

if ! { [[ -n $MKGMAP ]] && command -v java >/dev/null 2>&1; } && [[ -z $WINE_EXE ]]; then
    printf '\nERROR: either mkgmap (+java) or wine are required!\n' >&2
    exit 4
fi



if [[ -e $DSTFILENAME ]]; then
    printf '\nWarning: The script will create (overwrite) %s\n' "$DSTFILENAME"
    printf '         but %s already exists.\n' "$DSTFILENAME"
    confirm "Continue and overwrite ?" || exit 0
fi

if [[ -e $TMPDIR ]] ; then
    printf '\nWarning: The script wants to create directory %s, but it already exists.\n' "$TMPDIR"
    if [[ -d $TMPDIR ]] ; then
        printf '         If you press [y], %s will be extracted\n' "$OMTB_EXE"
        printf '         to %s regardless of its contents.\n' "$TMPDIR"
        printf "         That's fine if it was created during a previous abortet run of this script.\n"
        printf '         Otherwise you should say [n] and move %s into a clean directory.\n' "$OMTB_EXE"
        confirm "Continue ?" || exit 0
    else
        printf '         Please use another output directory and try again.\n'
        exit 1
    fi
else
    mkdir -p -- "$TMPDIR" || exit 1
    TMPDIR_CREATED=1
fi

#Check if extracted files are already present.
FIMG_a=( "$TMPDIR"/[67][0-9]*.img )
if (( ${#FIMG_a[@]} == 0 )); then
    printf 'Extracting %s ...\n' "$OMTB_EXE"
    7z e -y -o"$TMPDIR" "$OMTB_EXE" &>/dev/null || exit 1
    #Check if extraction files are there
    FIMG_a=( "$TMPDIR"/[67][0-9]*.img )
    if (( ${#FIMG_a[@]} == 0 )); then
        printf '\nERROR: Could not find [67]*.img file after extracting %s\n' "$OMTB_EXE" >&2
        exit 1
    fi
fi
if [[ -f $TYPFILE ]] ; then
    TYPFILE=$(abspath "$TYPFILE")
else
    mapfile -t TYP_MATCHES < <(find "$TMPDIR" -maxdepth 1 -type f -iname "${TYPFILE}*.typ" | sort)
    TYPFILE=${TYP_MATCHES[0]:-}
fi

cd -- "$TMPDIR" || exit 5

if [[ -z $TYPFILE ]] ; then
    printf '\nERROR: TYP-file or -style not found\n' >&2
    printf '       Please choose your own file or one of these styles:'
    while IFS= read -r style; do
        style=${style##*/}
        printf ' %s' "${style%.*}"
    done < <(find "$TMPDIR" -maxdepth 1 -type f -iname '*.typ' | sort)
    printf '\n' >&2
    exit 2
fi

printf 'Using display-TYP-file: %s\n' "$TYPFILE"
cp -- "$TYPFILE" 01002468.TYP || exit 4
FID=${FIMG_a[0]##*/}
FID=${FID:0:4}
if [[ ! $FID =~ ^[0-9]{4}$ ]]; then
    printf '\nERROR: Could not determine a numeric FID from %s\n' "${FIMG_a[0]##*/}" >&2
    exit 2
fi
printf 'Using FID %s\n' "$FID"

if (( ${#GMT_CMD[@]} == 0 )) || [[ ! -x ${GMT_CMD[0]} ]] ; then
    #linux gmt not found, looking for alternatives
    if [[ -n $WINE_EXE && -f gmt.exe ]] ; then
        GMT_CMD=( "$WINE_EXE" gmt.exe )
    else
        GMT_CMD=()
    fi
fi

setFID "$FID" 01002468.TYP

if [[ -n $MKGMAP ]]; then
    printf 'Using mkgmap, building address search index...\n'
    if [[ -z ${MKGMAP_XMX:-} ]]; then
        MEM_KB=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null || true)
        if [[ -n $MEM_KB ]] && (( MEM_KB > 1024*1024*3 )); then
            MKGMAP_XMX=3000M
        else
            MKGMAP_XMX=1000M
        fi
    fi
    printf 'Using -Xmx%s for mkgmap (override with MKGMAP_XMX).\n' "$MKGMAP_XMX"
    java "-Xmx${MKGMAP_XMX}" -jar "$MKGMAP" --family-id="$FID" --index --description="$DESC" --series-name="$DESC" --family-name="$DESC" --show-profiles=1 --product-id=1 --gmapsupp [67][0-9]*.img 01002468.TYP || exit 7
    mv -f -- gmapsupp.img "$DSTFILENAME" || exit 7
    BUILD_DONE=1
else
    printf 'mkgmap not found, using gmt...\n'
    if (( ${#GMT_CMD[@]} == 0 )); then
        printf 'Error: gmt not found either.\n' >&2
        exit 3
    fi
    "${GMT_CMD[@]}" -j -o "$DSTFILENAME" -f "$FID" -m "$DESC" [67][0-9]*.img 01002468.TYP || exit 7
    BUILD_DONE=1
fi
printf '\nSuccessfully created %s\n' "$DSTFILENAME"
