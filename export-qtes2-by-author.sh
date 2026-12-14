#!/usr/bin/env bash
# Run in Git Bash inside the company clone. Alternatively paste this whole block.
(
set -euo pipefail
export LC_ALL=C TZ=HKT-8 GIT_OPTIONAL_LOCKS=0
repo=$(git rev-parse --show-toplevel)
cd "$repo"
if [[ $(git rev-parse --is-shallow-repository) == true ]]; then
  printf '这是浅克隆。请先用完整历史的 QTES2 clone。\n' >&2; exit 1
fi
printf '当前分支和提交：'; git rev-parse --abbrev-ref HEAD; git log -1 --oneline
read -r -p '已测 QTES2 的分支或 SHA（当前就是已测版本可直接回车）: ' ref
ref=${ref:-HEAD}
sha=$(git rev-parse --verify --end-of-options "${ref}^{commit}")
read -r -p '开始日期 YYYY-MM-DD（香港）: ' start
read -r -p '结束日期 YYYY-MM-DD（含当天）: ' end
if [[ ! $start =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ || ! $end =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ || $end < $start ]]; then
  printf '请按 YYYY-MM-DD 填写有效的起止日期。\n' >&2; exit 1
fi
for day in "$start" "$end"; do
  # Git for Windows ships GNU date. BSD date is used on macOS.
  actual=$(date -d "$day" +%F 2>/dev/null || date -j -f %Y-%m-%d "$day" +%F 2>/dev/null || true)
  [[ $actual == "$day" ]] || { printf '无效日期 %s\n' "$day" >&2; exit 1; }
done
out=$(mktemp -d "$(dirname "$repo")/qtes2-author-${start}_${end}.XXXXXX")
fmt='%H%x09%cd%x09%aI%x09%cI%x09%an%x09%ae%x09%aN%x09%aE%x09%cn%x09%ce%x09%P%x09%s'
header='sha\tcommitted_day_HK\tauthor_time\tcommitter_time\tauthor_name\tauthor_email\tmapped_author_name\tmapped_author_email\tcommitter_name\tcommitter_email\tparents\tsubject\n'
printf "$header" > "$out/date-index.tsv"
git log --topo-order --reverse --date=format-local:%Y-%m-%d --format="$fmt" "$sha" -- |
  awk -F '\t' -v a="$start" -v b="$end" '$2>=a && $2<=b' >> "$out/date-index.tsv"
awk -F '\t' 'NR>1 {print $5 " <" $6 ">\t" $7 " <" $8 ">"}' "$out/date-index.tsv" | sort | uniq -c | sort -nr > "$out/authors.txt"
printf '这段时间内的 Git 作者（次数、原始身份、映射身份）\n'; cat "$out/authors.txt"
read -r -p '输入账号、邮箱或姓名；多人或别名用 | 隔开（回车用 ledp505|ledp507）: ' people
people=${people:-ledp505|ledp507}
printf "$header" > "$out/commits.tsv"
# Exact case-insensitive matches against raw/mapped names, emails and email local parts.
awk -F '\t' -v people="$people" 'BEGIN {n=split(people,v,/[|]/); for(i=1;i<=n;i++){gsub(/^[[:space:]]+|[[:space:]]+$/,"",v[i]);if(v[i]!="")wanted[tolower(v[i])]=1}} NR>1 {for(i=5;i<=8;i++){x=tolower($i); if(x in wanted){print;next} if(i==6 || i==8){sub(/@.*/,"",x);if(x in wanted){print;next}}}}' "$out/date-index.tsv" >> "$out/commits.tsv"
mkdir "$out/patches"
count=0
while IFS= read -r id; do
  count=$((count+1))
  dir="$out/patches/$(printf '%05d' "$count")-$id"; mkdir "$dir"
  git show -s --format=raw "$id" > "$dir/commit.txt"
  parents=$(git show -s --format=%P "$id")
  opts=(--binary --full-index --find-renames --no-ext-diff --no-textconv --no-color)
  if [[ -z $parents ]]; then
    git show --root --format= "${opts[@]}" "$id" -- > "$dir/root.diff"
    git diff-tree --root -r --no-commit-id --find-renames --name-status "$id" > "$dir/root.files.txt"
  else
    i=0
    for parent in $parents; do
      i=$((i+1)); prefix="$dir/parent-$i-$parent"
      git diff "${opts[@]}" "$parent" "$id" -- > "$prefix.diff"
      git diff --find-renames --name-status "$parent" "$id" -- > "$prefix.files.txt"
    done
  fi
done < <(awk -F '\t' 'NR>1 {print $1}' "$out/commits.tsv")
printf 'revision=%s\ncommit=%s\nstart=%s\nend=%s\ndate_field=committer date in Hong Kong (inclusive)\nauthor_aliases=%s\nmatched_commits=%s\n' "$ref" "$sha" "$start" "$end" "$people" "$count" > "$out/selection.txt"
tar -czf - -C "$(dirname "$out")" "$(basename "$out")" > "$out.tar.gz.part"
mv "$out.tar.gz.part" "$out.tar.gz"
printf '\n命中 %s 个提交。可筛选清单：%s/commits.tsv\n导出包：%s.tar.gz\n' "$count" "$out" "$out"
if [[ $count == 0 ]]; then printf '零命中：请对照 authors.txt 核对姓名、邮箱别名、日期和所选分支，再运行一次。\n'; fi
)
