#!/usr/bin/env bash
# Git Bash: bash export-qtes2-by-author-keyword.sh START END AUTHOR [KEYWORD] [REF]
set -euo pipefail
export LC_ALL=C TZ=HKT-8 GIT_OPTIONAL_LOCKS=0

usage() {
  echo "用法：bash export-qtes2-by-author-keyword.sh 开始日期 结束日期 '账号或邮箱' [关键词] [分支或SHA]"
  echo "日期格式 YYYY-MM-DD，香港时间，含起止日。关键词默认 hth，版本默认 HEAD。"
  echo "也可不带参数按提示输入。同一人的多个 Git 别名用 | 隔开。"
}

if [[ ${1:-} == --help || ${1:-} == -h ]]; then usage; exit 0; fi
if (( $# != 0 && ($# < 3 || $# > 5) )); then usage >&2; exit 2; fi
repo=$(git rev-parse --show-toplevel)
cd "$repo"
if [[ $(git rev-parse --is-shallow-repository) == true ]]; then
  echo '当前是浅克隆，请使用有完整 QTES2 历史的仓库。' >&2
  exit 1
fi

if (( $# == 0 )); then
  git log -1 --oneline --decorate
  read -r -p '开始日期 YYYY-MM-DD：' start
  read -r -p '结束日期 YYYY-MM-DD（含当天）：' end
  read -r -p '这位同事的 Git 账号、邮箱或姓名（别名用 | 分隔）：' actor
  read -r -p '提交标题或正文的关键词 [hth]：' keyword
  read -r -p '已测 QTES2 分支或 SHA [HEAD]：' ref
else
  start=$1; end=$2; actor=$3; keyword=${4-}; ref=${5-}
fi
keyword=${keyword:-hth}
ref=${ref:-HEAD}
sha=$(git rev-parse --verify --end-of-options "${ref}^{commit}")
if [[ ! $actor =~ [^[:space:]\|] || ! $keyword =~ [^[:space:]] || $keyword == *$'\n'* ]]; then
  echo '请填写有效的作者及单行关键词。' >&2
  exit 2
fi
for day in "$start" "$end"; do
  actual=$(date -d "$day" +%F 2>/dev/null || date -j -f %Y-%m-%d "$day" +%F 2>/dev/null || true)
  if [[ ! $day =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ || $day != "$actual" ]]; then
    echo "无效日期：$day" >&2; exit 2
  fi
done
if [[ $end < $start ]]; then echo '结束日期早于开始日期。' >&2; exit 2; fi

out=$(mktemp -d "$(dirname "$repo")/qtes2-keyword-${start}_${end}.XXXXXX")
mkdir "$out/patches"
printf 'sha\tcommitted_day_HK\tauthor_time\tcommitter_time\tauthor_name\tauthor_email\tmapped_author_name\tmapped_author_email\tparents\tsubject\n' > "$out/commits.tsv"
fmt='%H%x09%cd%x09%aI%x09%cI%x09%an%x09%ae%x09%aN%x09%aE%x09%P%x09%s'
# Traverse all parents, including merged branches. Check the local calendar day after traversal.
git log --no-notes --no-show-signature --reverse --topo-order --date=format-local:%Y-%m-%d \
  --format="$fmt" -i -F --grep="$keyword" "$sha" -- |
  QTES_AUTHOR_ALIASES="$actor" awk -F '\t' -v start="$start" -v end="$end" '
  BEGIN {
    n = split(ENVIRON["QTES_AUTHOR_ALIASES"], aliases, /[|]/)
    for (i=1; i<=n; i++) {
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", aliases[i])
      if (aliases[i] != "") wanted[tolower(aliases[i])] = 1
    }
  }
  $2 >= start && $2 <= end {
    for (i=5; i<=8; i++) {
      value = tolower($i)
      if (value in wanted) { print; next }
      if (i==6 || i==8) {
        sub(/@.*/, "", value)
        if (value in wanted) { print; next }
      }
    }
  }' >> "$out/commits.tsv"

count=0
opts=(--binary --full-index --find-renames --no-ext-diff --no-textconv --no-color)
while IFS= read -r id; do
  count=$((count+1))
  dir="$out/patches/$(printf '%05d' "$count")-$id"; mkdir "$dir"
  git show -s --format=raw "$id" > "$dir/commit.txt"
  parents=$(git show -s --format=%P "$id")
  if [[ -z $parents ]]; then
    git show --root --format= "${opts[@]}" "$id" -- > "$dir/root.diff"
    git diff-tree --root -r --no-commit-id --find-renames --name-status "$id" -- > "$dir/root.files.txt"
  else
    number=0
    for parent in $parents; do
      number=$((number+1))
      prefix="$dir/parent-$number-$parent"
      git diff "${opts[@]}" "$parent" "$id" -- > "$prefix.diff"
      git diff --find-renames --name-status "$parent" "$id" -- > "$prefix.files.txt"
    done
  fi
done < <(awk -F '\t' 'NR>1 {print $1}' "$out/commits.tsv")

printf 'ref=%s\nhead=%s\nstart_HK=%s\nend_HK=%s\nauthor_aliases=%s\nmessage_keyword=%s\nmatched_commits=%s\n' \
  "$ref" "$sha" "$start" "$end" "$actor" "$keyword" "$count" > "$out/selection.txt"
# Stream to a local file so GNU tar never interprets a Windows drive letter as a remote host.
tar -czf - -C "$(dirname "$out")" "$(basename "$out")" > "$out.tar.gz.part"
mv "$out.tar.gz.part" "$out.tar.gz"
printf '命中 %s 条提交\n清单：%s/commits.tsv\n压缩包：%s.tar.gz\n' "$count" "$out" "$out"
