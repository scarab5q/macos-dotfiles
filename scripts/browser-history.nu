# Visits from every local browser between two local times, oldest first.
# Usage: browser-history "2026-10-11 20:30" "2026-10-11 20:40"
def browser-history [from: string, to: string] {
  let a = (to-epoch $from)
  let b = (to-epoch $to)
  let support = $"($env.HOME)/Library/Application Support"

  # Chromium family: microseconds since 1601-01-01
  let chromium = ([
    "Google/Chrome*/*/History" "BraveSoftware/Brave-Browser*/*/History" "Microsoft Edge*/*/History"
    "Arc/User Data/*/History" "Chromium/*/History" "Vivaldi/*/History" "com.operasoftware.Opera*/History"
  ] | each {|g| glob $"($support)/($g)" } | flatten
    | each {|f| history-query $f (label $f $support) $"select v.visit_time/1000000-11644473600 as t, u.url from visits v join urls u on u.id = v.url where t between ($a) and ($b)" }
    | flatten)

  # Firefox family: microseconds since 1970
  let firefox = (["Firefox/Profiles/*/places.sqlite" "zen/Profiles/*/places.sqlite"]
    | each {|g| glob $"($support)/($g)" } | flatten
    | each {|f| history-query $f (label $f $support) $"select v.visit_date/1000000 as t, p.url from moz_historyvisits v join moz_places p on p.id = v.place_id where t between ($a) and ($b)" }
    | flatten)

  # Safari: seconds since 2001-01-01
  let safari = (history-query $"($env.HOME)/Library/Safari/History.db" "Safari" $"select cast\(v.visit_time + 978307200 as integer\) as t, i.url from history_visits v join history_items i on i.id = v.history_item where t between ($a) and ($b)")

  $chromium | append $firefox | append $safari
  | update t {|r| $r.t * 1_000_000_000 | into datetime | date to-timezone local }
  | rename time
  | sort-by time
  | select time browser url
}

def to-epoch [s: string] {
  ($s | into datetime --timezone local | into int) // 1_000_000_000
}

def label [f: string, support: string] {
  $f | str replace $"($support)/" "" | path dirname
}

# Query a copy, so a running browser's lock never blocks the read.
# Empty, missing or unreadable databases give no rows rather than an error.
def history-query [src: string, browser: string, sql: string] {
  if not ($src | path exists) { return [] }
  let dir = (mktemp -d)
  let db = $"($dir)/h.sqlite"
  cp $src $db
  if ($"($src)-wal" | path exists) { cp $"($src)-wal" $"($db)-wal" }
  let rows = (try { open $db | query db $sql | insert browser $browser } catch { [] })
  rm -rf $dir
  $rows
}
