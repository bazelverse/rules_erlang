set -euo pipefail

# The escript is a header followed by a zip archive. unzip reads it, but warns
# about the header and exits 1, so a missing listing is checked explicitly.
archive="$1"

names="$(unzip -Z1 "$archive" 2>/dev/null || true)"
if [ -z "$names" ]; then
    echo "could not list the entries of $archive" >&2
    exit 1
fi

# Entries must be in a fixed order.
sorted="$(printf '%s\n' "$names" | LC_ALL=C sort)"
if [ "$names" != "$sorted" ]; then
    echo "archive entries are not sorted:" >&2
    echo "$names" >&2
    exit 1
fi

# Entries must not carry the build time. unzip prints times in the local time
# zone, so pin it to the one the archive is built in.
times="$(TZ=UTC unzip -Z -T "$archive" 2>/dev/null | awk '$3 == "unx" {print $7}' | sort -u || true)"
if [ "$times" != "19800101.000000" ]; then
    echo "archive entries do not have the fixed timestamp:" >&2
    echo "$times" >&2
    exit 1
fi
