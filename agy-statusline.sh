#!/bin/bash
input=$(cat)
if [ -z "$input" ]; then
  exit 0
fi

# printf '%s\n' "$input" > /tmp/agy-statusline-debug.json

MARGIN=2

fallback_cols="${COLUMNS:-0}"
if [ "$fallback_cols" -le 0 ] 2>/dev/null; then
  tty_cols=$(stty size </dev/tty 2>/dev/null | awk '{print $2}')
  fallback_cols="${tty_cols:-0}"
fi
case "$fallback_cols" in
  ''|*[!0-9]*) fallback_cols=0 ;;
esac

printf '%s' "$input" | /usr/bin/jq -r --argjson fallback_cols "$fallback_cols" --argjson margin "$MARGIN" '
  "\u001b[0m" as $rst |
  "\u001b[2m" as $dim |
  "\u001b[36m" as $cyan |
  "\u001b[32m" as $green |
  "\u001b[33m" as $yellow |
  "\u001b[1;31m" as $red |
  ($dim + " · " + $rst) as $sep |

  (.cycle_mode // .execution_mode // .agent_mode // .mode // null) as $mode |
  (if (.model | type) == "object" then (.model.display_name // .model.id // null)
   elif (.model | type) == "string" then .model
   else null end) as $model_name |
  (if (.model | type) == "object" then (.model.effort // .effort // null)
   else (.effort // null) end) as $effort |
  (((.orchestrator | type) == "object" and .orchestrator.enabled == true)
   or ((.orchestrator | type) == "boolean" and .orchestrator == true)) as $is_orch |
  ($is_orch and ((($model_name // "") | test("orchestrator"; "i")) | not)) as $show_orch |

  ([
    (if ($mode | type) == "string" and ($mode | length) > 0 then ($cyan + $mode + $rst) else null end),
    (if $show_orch then "Orchestrator" else null end),
    (if ($model_name | type) == "string" and ($model_name | length) > 0 then $model_name else null end),
    (if ($effort | type) == "string" and ($effort | length) > 0 then ($dim + $effort + $rst) else null end)
  ] | map(select(. != null))) as $status_parts |

  ((($model_name // "") + " " + (if (.model | type) == "object" then (.model.id // "") else "" end))
    | test("claude|gpt|sonnet|opus|3p"; "i")) as $is_3p |
  ((if (.quota | type) == "object" then .quota else {} end)
    | to_entries
    | map(select(
        (.value | type) == "object"
        and .value.disabled != true
        and (
          (.value.remaining_fraction | type) == "number"
          or (.value.remaining_percentage | type) == "number"
          or (.value.used_percentage | type) == "number"
        )
      ))
  ) as $all_buckets |
  (if $is_3p then
    ($all_buckets | map(select(.key | test("3p|claude|gpt"; "i"))))
  else
    ($all_buckets | map(select(.key | test("gemini"; "i"))))
  end) as $preferred_buckets |
  (if ($preferred_buckets | length) > 0 then $preferred_buckets else $all_buckets end) as $selected_buckets |

  ($selected_buckets
    | sort_by([
        (if (.key | test("5h|five_hour"; "i")) then 0
         elif (.key | test("weekly|7d|seven_day"; "i")) then 1
         else 2 end),
        .key
      ])
    | map(
        (if (.key | test("5h|five_hour"; "i")) then "5h"
         elif (.key | test("weekly|7d|seven_day"; "i")) then "weekly"
         else .key end) as $label |
        (if (.value.remaining_fraction | type) == "number" then
           (.value.remaining_fraction * 100)
         elif (.value.remaining_percentage | type) == "number" then
           .value.remaining_percentage
         else
           (100 - .value.used_percentage)
         end | round | if . < 0 then 0 elif . > 100 then 100 else . end) as $pct |
        (if ($label == "weekly" or $label == "5h") then
           (if (.value.reset_in_seconds | type) == "number" then
              .value.reset_in_seconds
            elif (.value.reset_time | type) == "string" then
              (try (.value.reset_time | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601 - now) catch null)
            elif (.value.resets_at | type) == "number" then
              (.value.resets_at - now)
            else null end)
         else null end) as $reset_sec |
        (if ($reset_sec | type) == "number" and $reset_sec > 0 then
           ($reset_sec | floor) as $s |
           if $label == "weekly" then
             (($s / 86400) | floor) as $d |
             ((($s - ($d * 86400)) / 3600) | floor) as $h |
             if $d > 0 then ($dim + " (\($d)d\($h)h)" + $rst)
             elif $h > 0 then ($dim + " (\($h)h)" + $rst)
             else ($dim + " (<1h)" + $rst)
             end
           else
             (($s / 3600) | floor) as $h |
             ((($s - ($h * 3600)) / 60) | floor) as $m |
             if $h > 0 then ($dim + " (\($h)h\($m)m)" + $rst)
             elif $m > 0 then ($dim + " (\($m)m)" + $rst)
             else ($dim + " (<1m)" + $rst)
             end
           end
         else "" end) as $reset_suffix |
        if $pct >= 50 then
          ($dim + $label + " " + $rst + $green + "\($pct)%" + $rst + $reset_suffix)
        elif $pct >= 20 then
          ($dim + $label + " " + $rst + $yellow + "\($pct)%" + $rst + $reset_suffix)
        else
          ($red + $label + " \($pct)%" + $rst + $reset_suffix)
        end
      )
  ) as $quota_parts |

  (($status_parts + $quota_parts) | join($sep)) as $right |
  (if (.agent_state == "working" or .agent_state == "tool_use" or .agent_state == "reviewing") then
     ($dim + "esc to cancel" + $rst)
   else
     ($dim + "? for shortcuts" + $rst)
   end) as $left |

  ($left | gsub("\u001b\\[[0-9;]*m"; "") | length) as $left_len |
  ($right | gsub("\u001b\\[[0-9;]*m"; "") | length) as $right_len |

  ((.terminal_width // .width // .columns // 0) | if (type == "number" and . > 0) then . else $fallback_cols end) as $raw_width |
  (if $raw_width > $margin then ($raw_width - $margin) else 0 end) as $avail_width |

  if $right == "" then
    $left
  elif $avail_width > ($left_len + $right_len + 1) then
    $left + (" " * ($avail_width - $left_len - $right_len)) + $right
  elif $avail_width > $right_len then
    (" " * ($avail_width - $right_len)) + $right
  elif $avail_width > 0 then
    $right
  else
    $left + "  " + $right
  end
' 2>/dev/null || true
