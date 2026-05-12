#!/bin/bash
# Report the number of completed pipeline samples over rolling time windows.
# Counts sacct jobs named 'report_pcgr' or 'linx_plot' in COMPLETED state.
# Useful for a quick throughput summary across the last day, week, and month.

counter () {
  N=$(sacct -XS "now-${2}days" -E "now-${1}days" --allusers --format=jobname%104 -s COMPLETED -n | grep -c "report_pcgr\|linx_plot")
  echo "$N samples processed $3"
}


counter 0 1 " in the last 24 hours"
counter 0 7 "in the last week"
counter 7 14 "a week ago"
counter 14 21 "two weeks ago"
counter 21 28 "three weeks ago"

counter 0 30 "in the last month"
counter 30 60 "a month ago"
counter 60 90 "two months ago"



