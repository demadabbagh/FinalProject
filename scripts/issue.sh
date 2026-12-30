#!/usr/bin/env bash
# Change the status of an issue on the board, and show who works on what.
#
#   scripts/issue.sh start 12    In progress, assigned to me
#   scripts/issue.sh review 12   In review (the PR is open, CI checks are running)
#   scripts/issue.sh todo 12     back to To do, without an assignee
#   scripts/issue.sh add 12      put a new issue on the board as To do
#   scripts/issue.sh sub 12 130  make #130 a sub-issue of #12 (same milestone, To do)
#   scripts/issue.sh list        who works on what, and which PRs are open
#
# Done is automatic: "start" and "list" move every closed issue to Done.
# An issue with open sub-issues is never Done: .github/workflows/keep-parent-open.yml opens it again.
# Needs the GitHub CLI (gh) with access to projects: gh auth refresh -s project
set -euo pipefail

REPO="demadabbagh/FinalProject"
BOARD_OWNER="Alishabany565"
BOARD_NUMBER=2

usage() { sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }
fail() { echo "Error: $*" >&2; exit 1; }

load_board() {
  local data
  data=$(gh api graphql -F number="$BOARD_NUMBER" -f owner="$BOARD_OWNER" -f query='
    query($owner: String!, $number: Int!) { user(login: $owner) { projectV2(number: $number) {
      id field(name: "Status") { ... on ProjectV2SingleSelectField { id options { id name } } } } } }' \
    --jq '.data.user.projectV2 | .id, .field.id, (.field.options[] | "\(.name)=\(.id)")') ||
    fail "cannot open the board. Ask for access to it, or run: gh auth refresh -s project"
  BOARD_ID=$(sed -n 1p <<<"$data")
  FIELD_ID=$(sed -n 2p <<<"$data")
  OPTIONS=$(sed 1,2d <<<"$data")
}

set_item_status() { # <item id> <status name>
  local option
  option=$(grep "^$2=" <<<"$OPTIONS" | cut -d= -f2-) || fail "the board has no status \"$2\""
  gh project item-edit --id "$1" --project-id "$BOARD_ID" --field-id "$FIELD_ID" \
    --single-select-option-id "$option" >/dev/null
}

set_issue_status() { # <issue number> <status name>
  local node item
  node=$(gh issue view "$1" -R "$REPO" --json id --jq .id)
  # Adding an issue that is already on the board returns its existing item.
  item=$(gh api graphql -f board="$BOARD_ID" -f node="$node" -f query='
    mutation($board: ID!, $node: ID!) {
      addProjectV2ItemById(input: {projectId: $board, contentId: $node}) { item { id } } }' \
    --jq .data.addProjectV2ItemById.item.id)
  set_item_status "$item" "$2"
  echo "#$1 is now: $2"
}

link_sub_issue() { # <parent number> <sub-issue number>
  local parent state milestone sub
  [[ $1 != "$2" ]] || fail "an issue cannot be its own sub-issue"
  parent=$(gh issue view "$1" -R "$REPO" --json id,state,milestone --jq '.id, .state, (.milestone.title // "")')
  state=$(sed -n 2p <<<"$parent")
  milestone=$(sed -n 3p <<<"$parent")
  [[ $state == OPEN ]] || fail "#$1 is closed. Open it again first, or create a normal issue."
  sub=$(gh issue view "$2" -R "$REPO" --json id --jq .id)
  gh api graphql -f parent="$(sed -n 1p <<<"$parent")" -f sub="$sub" -f query='
    mutation($parent: ID!, $sub: ID!) {
      addSubIssue(input: {issueId: $parent, subIssueId: $sub}) { issue { number } } }' >/dev/null
  [[ -z $milestone ]] || gh issue edit "$2" -R "$REPO" --milestone "$milestone" >/dev/null
  echo "#$2 is now a sub-issue of #$1"
}

open_sub_issues() { # <issue number>: prints "#130 #131", or nothing
  gh api --paginate "repos/$REPO/issues/$1/sub_issues?per_page=100" \
    --jq '.[] | select(.state == "open") | "#\(.number)"' | paste -sd' ' -
}

board_items() { # item id, issue number, state, status, assignees, open sub-issues, title (tab separated)
  gh api graphql --paginate -f board="$BOARD_ID" -f query='
    query($board: ID!, $endCursor: String) { node(id: $board) { ... on ProjectV2 {
      items(first: 100, after: $endCursor) { pageInfo { hasNextPage endCursor } nodes {
        id
        fieldValueByName(name: "Status") { ... on ProjectV2ItemFieldSingleSelectValue { name } }
        content { ... on Issue { number state title assignees(first: 5) { nodes { login } }
          subIssuesSummary { total completed } } } } } } } }' \
    --jq '.data.node.items.nodes[] | select(.content.number) | [.id, .content.number, .content.state,
      (.fieldValueByName.name // "none"), ([.content.assignees.nodes[].login] | join(",") | if . == "" then "nobody" else . end),
      (.content.subIssuesSummary | .total - .completed), .content.title] | @tsv'
}

close_finished() { # move closed issues to Done
  local item number state status people open_subs title
  while IFS=$'\t' read -r item number state status people open_subs title; do
    if [[ $state == CLOSED && $open_subs -gt 0 ]]; then
      echo "Warning: #$number is closed, but $open_subs of its sub-issues are still open."
    elif [[ $state == CLOSED && $status != Done ]]; then
      set_item_status "$item" "Done"
      echo "#$number is now: Done"
    fi
  done <<<"$1"
}

command=${1:-}
issue=${2:-}
case "$command" in
  start | review | todo | add) [[ $issue =~ ^[0-9]+$ ]] || usage ;;
  sub) [[ $issue =~ ^[0-9]+$ && ${3:-} =~ ^[0-9]+$ ]] || usage ;;
  list) ;;
  *) usage ;;
esac

load_board
case "$command" in
  start)
    me=$(gh api user --jq .login)
    info=$(gh issue view "$issue" -R "$REPO" --json state,assignees,body --jq "
      .state,
      ([.assignees[].login | select(. != \"$me\")] | join(\", \")),
      ((.body | split(\"## Depends on\")[1] // \"\") | split(\"\n## \")[0] // \"\" |
        [scan(\"- #([0-9]+)\")] | flatten | join(\" \"))")
    [[ $(sed -n 1p <<<"$info") == OPEN ]] || fail "#$issue is closed"
    others=$(sed -n 2p <<<"$info")
    [[ -z $others ]] || fail "#$issue already belongs to $others. Talk to them first."
    items=$(board_items)
    close_finished "$items"
    for needed in $(sed -n 3p <<<"$info"); do
      if awk -F'\t' -v n="$needed" '$2 == n && $3 == "OPEN" { found = 1 } END { exit !found }' <<<"$items"; then
        echo "Warning: #$issue depends on #$needed, which is not finished yet."
      fi
    done
    gh issue edit "$issue" -R "$REPO" --add-assignee @me >/dev/null
    set_issue_status "$issue" "In progress"
    echo "Assigned to $me"
    ;;
  review)
    set_issue_status "$issue" "In review"
    open=$(open_sub_issues "$issue")
    [[ -z $open ]] || echo "Warning: #$issue has open sub-issues ($open). It cannot close before them."
    ;;
  sub)
    link_sub_issue "$issue" "$3"
    set_issue_status "$3" "To do"
    ;;
  add) set_issue_status "$issue" "To do" ;;
  todo)
    gh issue edit "$issue" -R "$REPO" --remove-assignee @me >/dev/null
    set_issue_status "$issue" "To do"
    ;;
  list)
    items=$(board_items)
    close_finished "$items"
    for status in "In progress" "In review"; do
      echo "$status:"
      awk -F'\t' -v s="$status" '$4 == s && $3 == "OPEN" {
        printf "  #%s %s (%s)%s\n", $2, $7, $5, ($6 > 0 ? " - open sub-issues: " $6 : ""); n++ }
        END { if (!n) print "  nothing" }' <<<"$items"
    done
    ;;
esac
